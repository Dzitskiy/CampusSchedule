# 05. Kubernetes: Pod, Deployment, Service

Цель: пройти путь от `docker run` к декларативному описанию приложения и управляемому обновлению. Только `kubectl` и один узел из Docker Desktop. Никаких скриптов, никакого `kind`.

## 5.0. Исходные условия

- В Docker Desktop включён Kubernetes: **Settings → Kubernetes → Enable Kubernetes → Apply & Restart**.
- `kubectl` настроен на этот кластер.
- Образы `campus-schedule:1.0`, `:2.0`, `:3.0` собраны локально ([03. Docker](03-docker.md#33-сборка-образа)).

Проверка — первое, что делаем в новом терминале:

```bash
kubectl config current-context
kubectl get nodes
```

Ожидается контекст `docker-desktop` и один узел в статусе `Ready`. У кластера Docker Desktop ровно **один** узел — это важно для дальнейших примеров.

### Как образ попадает в кластер

Docker Desktop использует общий образный кэш: образ, собранный через `docker build` на вашей машине, **сразу виден** единственному узлу. Загружать образ никуда не нужно.

Если что-то пошло не так, признак проблемы — Pod в статусе `ErrImagePull` / `ImagePullBackOff`, в `kubectl describe pod` событие `Failed to pull image`. Тогда проверьте, что образ собран:

```bash
docker image ls campus-schedule
```

---

## 5.1. Deployment: желаемое состояние

[`deployment.yaml`](../deployment.yaml:1):

```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: campus
spec:
  replicas: 1
  selector:
    matchLabels:
      app: campus
  template:
    metadata:
      labels:
        app: campus
    spec:
      containers:
        - name: campus
          image: campus-schedule:1.0
          imagePullPolicy: IfNotPresent
          ports:
            - containerPort: 8080
```

| Поле | Смысл |
|---|---|
| `replicas: 1` | желаемое число копий; контроллер будет его поддерживать |
| `selector.matchLabels` | какие Pod «принадлежат» этому Deployment; **неизменяемо** после создания |
| `template.metadata.labels` | метки создаваемых Pod; обязаны совпадать с селектором |
| `image` | для 1.0 — `campus-schedule:1.0` |
| `imagePullPolicy: IfNotPresent` | не тянуть образ, если он уже есть на узле |
| `containerPort: 8080` | порт, который слушает Kestrel |

Применение и ожидание готовности:

```bash
kubectl apply -f deployment.yaml
kubectl rollout status deployment/campus --timeout=120s
kubectl get deployment,rs,pods -o wide
```

Ожидаемый вывод (имена хешированные, у вас будут другими):

```text
deployment.apps/campus   1/1     1            1           5s
replicaset.apps/campus-6b8c9f7d5   1         1         1     5s
pod/campus-6b8c9f7d5-x2v7q   1/1   Running   0     5s   docker-desktop
```

**Цепочка владения** — Deployment → ReplicaSet → Pod:

```bash
kubectl get pods -l app=campus \
  -o custom-columns=NAME:.metadata.name,OWNER:.metadata.ownerReferences[0].name
```

У Pod владелец — ReplicaSet, у ReplicaSet — Deployment. Поэтому удаление Pod не «ломает» желаемое состояние: ReplicaSet замечает расхождение и создаёт замену.

---

## 5.2. Service: стабильный адрес

IP Pod меняется при каждом пересоздании. Клиенту нужен постоянный адрес — это Service.

[`service.yaml`](../service.yaml:1):

```yaml
apiVersion: v1
kind: Service
metadata:
  name: campus
spec:
  selector:
    app: campus
  ports:
    - port: 80
      targetPort: 8080
```

| Поле | Смысл |
|---|---|
| `selector.app: campus` | Service направляет трафик в Pod **с этой меткой** |
| `port: 80` | порт самого Service (ClusterIP) |
| `targetPort: 8080` | порт контейнера, куда перенаправляется запрос |
| нет `type:` | по умолчанию `ClusterIP` — адрес доступен только внутри кластера |

```bash
kubectl apply -f service.yaml
kubectl get service campus
kubectl get endpointslices -l kubernetes.io/service-name=campus
```

Ожидается ClusterIP, например `10.96.45.13:80`, и EndpointSlice с IP Pod и портом `8080`.

**Проверка через временный Pod с curl.** Отдельный Pod нужен, чтобы проверить DNS и маршрутизацию так, как это делают реальные клиенты внутри кластера:

```bash
kubectl run client --rm -it --restart=Never --image=curlimages/curl:8.12.1 -- \
  curl -fsS http://campus/api/info
```

Команда создаёт Pod, выполняет в нём `curl` по имени `campus` и удаляет Pod (`--rm`). Ожидается JSON с `version: 1.0`. Проверка остальных маршрутов:

```bash
kubectl run client --rm -it --restart=Never --image=curlimages/curl:8.12.1 -- \
  curl -sS -o /dev/null -w "%{http_code}\n" http://campus/health
```

`/health` и `/ready` вернут `200`, несуществующий путь `/nope` — `404`.

---

## 5.3. Доступ из браузера: port-forward

`ClusterIP` снаружи недоступен. Для просмотра страницы — временный туннель к Service:

```bash
kubectl port-forward --address 127.0.0.1 service/campus 8080:80
```

Откройте <http://localhost:8080/>. `Ctrl+C` останавливает туннель; Podы продолжают работать.

`port-forward service/campus` выбирает **один конкретный Pod** и держит туннель к нему. Для браузера этого достаточно, но по нему нельзя судить о балансировке между репликами — для этого используйте `kubectl run ... curl` из 5.2.

---

## 5.4. Масштабирование

```bash
kubectl scale deployment campus --replicas=3
kubectl rollout status deployment/campus --timeout=120s
kubectl get pods -l app=campus -o wide
kubectl get endpointslices -l kubernetes.io/service-name=campus
```

Ожидается `3/3` и три Pod `1/1 Running`. Все три окажутся на единственном узле `docker-desktop` — это нормально для однонодного кластера.

Пакет запросов через Service:

```bash
kubectl run client --rm -it --restart=Never --image=curlimages/curl:8.12.1 -- sh -c \
  'for i in 1 2 3 4 5 6 7 8 9 10; do curl -fsS http://campus/api/info; echo; done'
```

Ожидаются разные значения `instance`: Service распределяет запросы между репликами. Распределение вероятностное, строгого round-robin не ждите.

---

## 5.5. Отказ одной реплики

Удалим ровно один Pod, не трогая `replicas`:

```bash
kubectl get pods -l app=campus
kubectl delete pod $(kubectl get pods -l app=campus -o jsonpath='{.items[0].metadata.name}')
kubectl rollout status deployment/campus --timeout=120s
kubectl get pods -l app=campus
```

Снова три Pod, одно имя новое. Желаемое состояние не менялось — ReplicaSet просто компенсировал потерю.

Наблюдать переходные статусы удобно так:

```bash
kubectl get pods -l app=campus -w
```

`Ctrl+C` для выхода.

---

## 5.6. Пробы и RollingUpdate

[`rolling.yaml`](../rolling.yaml:1) — тот же Deployment, но с политикой обновления и проверками:

```yaml
spec:
  replicas: 3
  minReadySeconds: 5
  strategy:
    type: RollingUpdate
    rollingUpdate:
      maxUnavailable: 0
      maxSurge: 1
  ...
          readinessProbe:
            httpGet:
              path: /ready
              port: 8080
            initialDelaySeconds: 3
            periodSeconds: 2
          livenessProbe:
            httpGet:
              path: /health
              port: 8080
            initialDelaySeconds: 10
            periodSeconds: 5
```

| Поле | Смысл |
|---|---|
| `minReadySeconds: 5` | Pod считается доступным, только если пробы проходят 5 секунд подряд |
| `maxUnavailable: 0` | при обновлении ни одна готовая реплика не выводится из строя до появления замены |
| `maxSurge: 1` | разрешено временно иметь на одну реплику больше (3 → 4) |
| `readinessProbe /ready` | определяет, попадёт ли Pod в EndpointSlice Service. Падение readiness **не** перезапускает контейнер |
| `livenessProbe /health` | определяет, жив ли процесс. Повторяющиеся отказы → перезапуск контейнера |

Именно разделение этих проверок делает версию 3.0 безопасной: контейнер жив (`/health` 200), но не готов (`/ready` 503), поэтому в трафик не попадает.

Применение (добавление проб меняет шаблон Pod и **запускает rollout ещё на версии 1.0**):

```bash
kubectl apply -f rolling.yaml
kubectl rollout status deployment/campus --timeout=120s
kubectl get deployment campus
```

### Обновление 1.0 → 2.0

```bash
kubectl set image deployment/campus campus=campus-schedule:2.0
kubectl rollout status deployment/campus --timeout=120s
kubectl get pods -l app=campus \
  -o custom-columns=NAME:.metadata.name,IMAGE:.spec.containers[0].image
```

Ход обновления в другом терминале:

```bash
kubectl get pods -l app=campus -w
```

При `maxSurge: 1` и `maxUnavailable: 0` сначала появляется четвёртый Pod, и только после его готовности удаляется один старый. Итог: `3/3`, все Pod — `campus-schedule:2.0`. Аудитории видны на <http://localhost:8080/> через `port-forward` из 5.3.

---

## 5.7. Неудачное обновление: версия 3.0

Версия 3.0 запускается, но `/ready` возвращает 503.

```bash
kubectl set image deployment/campus campus=campus-schedule:3.0
kubectl get pods -l app=campus -o wide
```

Не ждите успешного `rollout status` — обновление не завершится:

```bash
kubectl get deployment campus
kubectl get pods -l app=campus \
  -o custom-columns=NAME:.metadata.name,IMAGE:.spec.containers[0].image,READY:.status.containerStatuses[0].ready
```

Ожидается три Pod 2.0 с `ready=true` и один Pod 3.0: `Running`, `READY=false` (`0/1` в `kubectl get pods`). Диагностика нового Pod:

```bash
kubectl describe pod -l app=campus | grep -A2 "Readiness probe"
kubectl logs -l app=campus --tail=20
```

В Events — `Readiness probe failed: HTTP probe failed with statuscode: 503`. В логах:

```text
CampusSchedule 3.0: invalid room catalogue. /ready will return 503.
```

В EndpointSlice у Pod 3.0 — `conditions.ready: false`, у трёх старых — `true`. Запросы через Service (`kubectl run ... curl` из 5.2) всегда возвращают версию 2.0: неготовая реплика исключена из маршрутизации.

Kubernetes **не** откатывает автоматически. Он лишь помечает rollout как `ProgressDeadlineExceeded`; решение об откате принимает оператор.

---

## 5.8. Откат

```bash
kubectl rollout history deployment/campus
kubectl rollout undo deployment/campus
kubectl rollout status deployment/campus --timeout=120s
kubectl get pods -l app=campus \
  -o custom-columns=NAME:.metadata.name,IMAGE:.spec.containers[0].image
```

Ожидается `3/3` и три Pod `2.0`. Если старый Pod ещё в `Terminating` — дождитесь завершения.

Резервный вариант, если `undo` вернул не ту версию — явно выставить образ:

```bash
kubectl set image deployment/campus campus=campus-schedule:2.0
kubectl rollout status deployment/campus --timeout=120s
```

---

## 5.9. Итоговая проверка и очистка

```bash
kubectl get deployment,rs,pods,service
kubectl get endpointslices -l kubernetes.io/service-name=campus
```

Один процесс → один контейнер → один Pod → три Pod → замена удалённого Pod → выпуск 2.0 → защита от неготовой 3.0 → откат.

Очистка (удаляем только объекты приложения):

```bash
kubectl delete deployment/campus service/campus --ignore-not-found
kubectl get pods
```

Сам кластер Docker Desktop выключается в **Settings → Kubernetes → Enable Kubernetes** — отдельного удаления кластера не требуется.

---

## 5.10. Шпаргалка по порядку

```bash
# 5.1 Deployment
kubectl apply -f deployment.yaml
kubectl rollout status deployment/campus --timeout=120s

# 5.2 Service
kubectl apply -f service.yaml
kubectl get endpointslices -l kubernetes.io/service-name=campus

# 5.3 браузер
kubectl port-forward --address 127.0.0.1 service/campus 8080:80   # Ctrl+C

# 5.4 масштаб
kubectl scale deployment campus --replicas=3
kubectl rollout status deployment/campus --timeout=120s

# 5.5 отказ
kubectl delete pod $(kubectl get pods -l app=campus -o jsonpath='{.items[0].metadata.name}')

# 5.6 пробы и 2.0
kubectl apply -f rolling.yaml
kubectl set image deployment/campus campus=campus-schedule:2.0
kubectl rollout status deployment/campus --timeout=120s

# 5.7 3.0
kubectl set image deployment/campus campus=campus-schedule:3.0
kubectl get pods -l app=campus -o wide

# 5.8 откат
kubectl rollout undo deployment/campus
kubectl rollout status deployment/campus --timeout=120s

# 5.9 очистка
kubectl delete deployment/campus service/campus --ignore-not-found
```

Дальше — [06. Диагностика](06-troubleshooting.md).
