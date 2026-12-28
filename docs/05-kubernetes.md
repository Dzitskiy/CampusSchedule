# 05. Kubernetes: Deployment и Service

Цель: пройти путь от `docker run` к декларативному описанию приложения и управляемому обновлению. Никаких вспомогательных скриптов и `kind` — только `kubectl` против кластера, к которому у вас уже есть доступ.

## 5.0. Исходные условия

- Кластер доступен, `kubectl` настроен (см. [01. Установка](01-install.md)).
- Образы `campus-schedule:1.0`, `:2.0`, `:3.0` собраны локально ([03. Docker](03-docker.md#33-сборка-образа)).

Проверка контекста — **первое**, что делаем в каждом новом терминале:

```bash
kubectl config current-context
kubectl config view --minify -o jsonpath='{.contexts[0].context.namespace}'
kubectl get nodes
```

Вторая команда показывает namespace по умолчанию (пусто = `default`). `kubectl get nodes` должен вернуть хотя бы один узел в статусе `Ready`.

### Как образ попадает в кластер

Это самое частое место сбоя. Образ, собранный через `docker build` на вашей машине, виден **только** локальному Docker daemon. Kubernetes на узлах о нём не знает.

| Ситуация | Что делать |
|---|---|
| Docker Desktop с включённым Kubernetes | узлы используют тот же образный кэш — образ доступен сразу |
| minikube | `minikube image load campus-schedule:1.0` |
| k3d / k3s | `k3d image import campus-schedule:1.0 -c <cluster>` либо загрузка в containerd узла |
| remote-кластер (kubeadm, managed) | опубликовать образ в реестр и указывать в манифесте полное имя с реестром |
| любая среда, проверка | `kubectl run --rm -it imgtest --image=<образ> --restart=Never -- true` — если образ не найден, Pod уйдёт в `ErrImagePull` |

Признак проблемы: Pod в статусе `ErrImagePull` / `ImagePullBackOff`, в `kubectl describe pod` событие `Failed to pull image ... not found`. Настройка `imagePullPolicy: IfNotPresent` в манифестах означает «не ходить в реестр, если образ есть локально» — при загрузке в узлы этого достаточно.

Для дальнейших шагов удобно работать в отдельном namespace, чтобы не задеть чужие объекты:

```bash
kubectl create namespace campus-demo
kubectl config set-context --current --namespace=campus-demo
kubectl config view --minify -o jsonpath='{.contexts[0].context.namespace}'; echo
```

Ожидается `campus-demo`. Все последующие команды выполняются в этом namespace. Вернуть `default`:

```bash
kubectl config set-context --current --namespace=default
```

Удалить namespace в конце (вместе со всеми объектами внутри):

```bash
kubectl config set-context --current --namespace=default
kubectl delete namespace campus-demo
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
      automountServiceAccountToken: false
      topologySpreadConstraints:
        - maxSkew: 1
          topologyKey: kubernetes.io/hostname
          whenUnsatisfiable: ScheduleAnyway
          labelSelector:
            matchLabels:
              app: campus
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
| `template.metadata.labels` | метки создаваемых Pod; обязаны совпадать с селектором, иначе `selector does not match template labels` |
| `automountServiceAccountToken: false` | приложению не нужен токен ServiceAccount — не подключаем его |
| `topologySpreadConstraints` | предпочтительно распределять реплики по разным узлам; `ScheduleAnyway` — мягкое требование, планировщик не заблокирует Pod при нехватке узлов |
| `image` | для 1.0 — `campus-schedule:1.0` |
| `imagePullPolicy: IfNotPresent` | не тянуть образ, если он уже есть на узле |
| `containerPort: 8080` | порт, который слушает Kestrel; на маршрутизацию напрямую не влияет, но документирует контракт |

Применение и ожидание готовности:

```bash
kubectl apply -f deployment.yaml
kubectl rollout status deployment/campus --timeout=120s
kubectl get deployment,rs,pods -o wide
kubectl get pods -l app=campus --show-labels
```

Ожидаемый вывод (имена хешированные, у вас будут другими):

```text
deployment.apps/campus   1/1     1            1           5s
replicaset.apps/campus-6b8c9f7d5   1         1         1     5s
pod/campus-6b8c9f7d5-x2v7q   1/1   Running   0     5s   10.244.0.12   node-1
```

Разбор `deployment.apps/campus 1/1 1 1`: `READY` — отношение готовых реплик к желаемым, далее `UP-TO-DATE` и `AVAILABLE`.

**Цепочка владения** — Deployment → ReplicaSet → Pod:

```bash
kubectl get pods -l app=campus \
  -o custom-columns=NAME:.metadata.name,OWNER_KIND:.metadata.ownerReferences[0].kind,OWNER:.metadata.ownerReferences[0].name,NODE:.spec.nodeName
```

У Pod владелец — ReplicaSet, у ReplicaSet — Deployment. Это объясняет, почему удаление Pod не «ломает» желаемое состояние: ReplicaSet замечает расхождение и создаёт замену.

Полезно посмотреть на желаемое состояние глазами самого кластера:

```bash
kubectl get deployment campus -o jsonpath='{.spec.replicas}{" желаем, "}{.status.readyReplicas}{" готово\n"}'
kubectl describe deployment campus | sed -n '/Conditions/,/Events/p'
```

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
| `selector.app: campus` | Service направляет трафик в Pod **с этой меткой** — селектор Deployment и Service независимы, но должны указывать на одни и те же Pod |
| `port: 80` | порт самого Service (ClusterIP) |
| `targetPort: 8080` | порт контейнера, куда перенаправляется запрос |
| нет `type:` | по умолчанию `ClusterIP` — адрес доступен только внутри кластера |

```bash
kubectl apply -f service.yaml
kubectl get service campus
kubectl get endpointslices -l kubernetes.io/service-name=campus
```

Ожидается ClusterIP, например `10.96.45.13:80`, и EndpointSlice с адресом `10.244.0.12` (IP Pod) и портом `8080`.

**Проверка изнутри кластера.** Сервисный Pod `client` с curl описан в [`k8s/client.yaml`](../k8s/client.yaml:1) — он нужен, чтобы проверить DNS и маршрутизацию так, как это делают реальные клиенты.

```bash
kubectl apply -f k8s/client.yaml
kubectl wait --for=condition=Ready pod/client --timeout=90s
```

Если `curlimages/curl:8.12.1` отсутствует на узлах и нет доступа в реестр, используйте любой доступный образ с curl или создайте Pod с `busybox` и `wget`. Дальше команды используют `kubectl exec client -- curl ...`.

```bash
kubectl exec client -- curl -fsS -m 5 http://campus/api/info
echo
```

При первом запросе к только что созданному Pod возможен разовый отказ — повторите. Ожидается JSON с `version: 1.0`. Сопоставьте `instance` из ответа с именем Pod: `instance` — это hostname контейнера, он не всегда равен имени Pod, но в этом образе совпадает с коротким идентификатором контейнера.

Проверка DNS внутри кластера:

```bash
kubectl exec client -- nslookup campus
```

`nslookup` может отсутствовать в образе; тогда достаточно успешного `curl` по имени `campus` — резолв уже сработал.

Проверка маршрутов приложения через Service:

| Команда | Ожидание |
|---|---|
| `kubectl exec client -- curl -sS -o /dev/null -w "%{http_code}\n" http://campus/health` | `200` |
| `kubectl exec client -- curl -sS -o /dev/null -w "%{http_code}\n" http://campus/ready` | `200` |
| `kubectl exec client -- curl -sS -o /dev/null -w "%{http_code}\n" http://campus/nope` | `404` |

---

## 5.3. Доступ из браузера: port-forward

`ClusterIP` снаружи недоступен. Для просмотра страницы — временный туннель к Service:

```bash
kubectl port-forward --address 127.0.0.1 service/campus 8080:80
```

Ожидается `Forwarding from 127.0.0.1:8080 -> 8080`. Откройте <http://localhost:8080/>. `Ctrl+C` останавливает туннель; контейнеры и Podы продолжают работать.

Особенность, важная для дальнейших разделов: `port-forward service/campus` выбирает **один конкретный Pod** и держит туннель к нему. Такой туннель удобен для браузера, но по нему нельзя судить о балансировке между репликами. Для проверки распределения используйте запросы через Pod `client`.

Альтернатива для постоянного доступа — Service типа `NodePort` или `LoadBalancer`, но в учебной среде достаточно `port-forward`.

---

## 5.4. Масштабирование

```bash
kubectl scale deployment campus --replicas=3
kubectl rollout status deployment/campus --timeout=120s
kubectl get pods -l app=campus -o wide
kubectl get endpointslices -l kubernetes.io/service-name=campus
```

Ожидается `3/3` и три Pod `1/1 Running`. `topologySpreadConstraints` старается разнести их по разным узлам, но `ScheduleAnyway` не гарантирует этого — при трёх узлах обычно получается по одному.

Пакет запросов через Service:

```bash
for i in 1 2 3 4 5 6 7 8 9 10; do
  kubectl exec client -- curl -fsS -m 3 http://campus/api/info
  echo
done
```

Ожидаются разные значения `instance`. Не обещайте строгий round-robin: балансировка kube-proxy/iptables вероятностная, на десяти запросах распределение может быть неравномерным.

`topologySpreadConstraints` можно наблюдать:

```bash
kubectl get pods -l app=campus -o custom-columns=NAME:.metadata.name,NODE:.spec.nodeName,IP:.status.podIP
```

---

## 5.5. Отказ одной реплики

Удалим ровно один Pod, не трогая `replicas`:

```bash
kubectl get pods -l app=campus -o name > /tmp/campus-before.txt
cat /tmp/campus-before.txt

VICTIM="$(kubectl get pods -l app=campus --field-selector=status.phase=Running \
  -o jsonpath='{.items[0].metadata.name}')"
printf '%s\n' "$VICTIM"
kubectl get pod "$VICTIM"
```

Проверьте имя глазами, затем:

```bash
kubectl delete pod "$VICTIM" --wait=false
```

Сравнение:

```bash
kubectl rollout status deployment/campus --timeout=120s
kubectl get pods -l app=campus -o wide
kubectl get pods -l app=campus -o name > /tmp/campus-after.txt
diff -u /tmp/campus-before.txt /tmp/campus-after.txt || true
```

Снова три Pod, одно имя новое. Желаемое состояние не менялось — ReplicaSet просто компенсировал потерю.

Во время удаления можно наблюдать переходные статусы:

```bash
kubectl get pods -l app=campus -w
```

`Ctrl+C` для выхода.

Проверка, что Service перестал слать трафик на удалённый Pod, — смотрим EndpointSlice:

```bash
kubectl get endpointslices -l kubernetes.io/service-name=campus -o yaml
```

В `endpoints` остаются только живые адреса с `conditions.ready: true`.

---

## 5.6. Пробы и RollingUpdate

[`k8s/rolling.yaml`](../k8s/rolling.yaml:1) — тот же Deployment, но с политикой обновления и проверками:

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
| `minReadySeconds: 5` | Pod считается доступным, только если пробы проходят 5 секунд подряд — сглаживает «мигающие» старты |
| `maxUnavailable: 0` | при обновлении ни одна готовая реплика не выводится из строя до появления замены |
| `maxSurge: 1` | разрешено временно иметь на одну реплику больше (3 → 4) |
| `readinessProbe /ready` | определяет, попадёт ли Pod в EndpointSlice Service. Падение readiness **не** перезапускает контейнер |
| `livenessProbe /health` | определяет, жив ли процесс. Повторяющиеся отказы → перезапуск контейнера |

Именно разделение этих двух проверок и делает версию 3.0 безопасной для остальных реплик: контейнер жив (`/health` 200), но не готов (`/ready` 503), поэтому в трафик не попадает.

`startupProbe` в манифесте отсутствует — для этого приложения старт мгновенный. В общем случае startupProbe защищает медленно стартующие приложения от преждевременного liveness-убийства.

Применение. Учтите: добавление проб меняет шаблон Pod и **запускает rollout ещё на версии 1.0**.

```bash
kubectl apply -f k8s/rolling.yaml
kubectl rollout status deployment/campus --timeout=120s
kubectl get deployment campus
```

```bash
kubectl exec client -- curl -sS -i -m 5 http://campus/health
kubectl exec client -- curl -sS -i -m 5 http://campus/ready
```

Обе — `HTTP/1.1 200 OK`.

Проверка, что сами пробы видны кластеру:

```bash
kubectl get pod -l app=campus -o jsonpath='{range .items[*]}{.metadata.name}{"\tready="}{.status.containerStatuses[0].ready}{"\n"}{end}'
```

### Обновление 1.0 → 2.0

```bash
kubectl set image deployment/campus campus=campus-schedule:2.0
kubectl rollout status deployment/campus --timeout=120s
kubectl get rs
kubectl get pods -l app=campus \
  -o custom-columns=NAME:.metadata.name,IMAGE:.spec.containers[0].image,PHASE:.status.phase
kubectl exec client -- curl -fsS http://campus/api/schedule
echo
```

Наблюдение за ходом обновления в другом терминале:

```bash
kubectl get pods -l app=campus -w
```

При `maxSurge: 1` и `maxUnavailable: 0` сначала появляется четвёртый Pod, и только после его готовности удаляется один старый. Проверка количества во времени:

```bash
kubectl get deployment campus -w
```

Ожидаемый итог: `3/3`, все Pod — `campus-schedule:2.0`, в JSON `room` заполнены (`Б-204`, `А-310`, `В-115`, `А-401`). Старый ReplicaSet остаётся в истории — это важно для отката:

```bash
kubectl get rs -o custom-columns=NAME:.metadata.name,DESIRED:.spec.replicas,READY:.status.readyReplicas,IMAGE:.spec.template.spec.containers[0].image
```

Показать страницу с аудиториями:

```bash
kubectl port-forward --address 127.0.0.1 service/campus 8080:80
```

Откройте <http://localhost:8080/>, затем `Ctrl+C`.

---

## 5.7. Неудачное обновление: версия 3.0

Версия 3.0 запускается, но `/ready` возвращает 503. Проверим, что кластер ведёт себя корректно.

```bash
kubectl set image deployment/campus campus=campus-schedule:3.0
kubectl get pods -l app=campus -o wide
```

Не ждите успешного `rollout status` — обновление не завершится. Через ~10 секунд:

```bash
kubectl get deployment campus
kubectl get rs
kubectl get pods -l app=campus \
  -o custom-columns=NAME:.metadata.name,IMAGE:.spec.containers[0].image,READY:.status.containerStatuses[0].ready,PHASE:.status.phase
```

Ожидается три Pod 2.0 с `ready=true` и один Pod 3.0: `PHASE=Running`, `READY=false`. Панель `kubectl get pods` покажет для него `0/1`:

```text
NAME                      READY   STATUS    RESTARTS
campus-5b7d4c8f9-2qk7m    1/1     Running   0
campus-5b7d4c8f9-8xk2p    1/1     Running   0
campus-5b7d4c8f9-l9t4n    1/1     Running   0
campus-7f9c2d1a3-z4w8r    0/1     Running   0
```

Найти Pod 3.0 без хрупких JSONPath (устойчиво к экранированию):

```bash
BAD_POD="$(kubectl get pods -l app=campus --no-headers \
  -o custom-columns=NAME:.metadata.name,IMAGE:.spec.containers[0].image \
  | awk '$2=="campus-schedule:3.0"{print $1;exit}')"
printf '%s\n' "$BAD_POD"
```

Если переменная пуста — новая реплика ещё не создана; повторите список. Диагностика:

```bash
kubectl describe pod "$BAD_POD" | sed -n '/Events/,$p'
kubectl logs "$BAD_POD" --tail=30
```

В Events — `Readiness probe failed: HTTP probe failed with statuscode: 503`. В логах:

```text
CampusSchedule 3.0: invalid room catalogue. /ready will return 503.
```

Прямая проверка обеих точек конкретного Pod (через Service в 3.0 попасть нельзя гарантированно):

```bash
BAD_IP="$(kubectl get pod "$BAD_POD" -o jsonpath='{.status.podIP}')"
printf '%s\n' "$BAD_IP"
kubectl exec client -- curl -sS -i -m 3 "http://$BAD_IP:8080/health"
kubectl exec client -- curl -sS -i -m 3 "http://$BAD_IP:8080/ready"
```

Ожидается `200 OK` для health и `503 Service Unavailable` для ready. `curl -i` без `-f` позволяет увидеть тело ответа 503.

Сравнение с трафиком через Service:

```bash
kubectl get endpointslices -l kubernetes.io/service-name=campus -o yaml
for i in 1 2 3 4 5; do
  kubectl exec client -- curl -fsS -m 3 http://campus/api/info
  echo
done
```

В EndpointSlice у Pod 3.0 — `conditions.ready: false`, у трёх старых — `true`. Все запросы возвращают версию 2.0: неготовая реплика исключена из маршрутизации.

Отдельно стоит проговорить: Kubernetes **не** откатывает автоматически. `progressDeadlineSeconds` (по умолчанию 600) лишь помечает rollout как `ProgressDeadlineExceeded`; решение об откате принимает оператор.

```bash
kubectl get deployment campus -o jsonpath='{.status.conditions[?(@.type=="Progressing")].reason}{"\n"}'
```

---

## 5.8. Откат

История ревизий шаблона Pod:

```bash
kubectl rollout history deployment/campus
kubectl rollout history deployment/campus --revision=2
```

`--revision` удобно использовать с `--change-cause`, но здесь причина не записывалась; ориентируйтесь по образу в шаблоне.

Откат на предыдущую ревизию:

```bash
kubectl rollout undo deployment/campus
kubectl rollout status deployment/campus --timeout=120s
```

Явный откат на конкретную ревизию (номер сначала проверьте в истории):

```bash
kubectl rollout undo deployment/campus --to-revision=2
```

Проверка результата:

```bash
kubectl get deployment campus
kubectl get pods -l app=campus \
  -o custom-columns=NAME:.metadata.name,IMAGE:.spec.containers[0].image,PHASE:.status.phase
kubectl exec client -- curl -fsS http://campus/api/info; echo
kubectl exec client -- curl -fsS http://campus/api/schedule; echo
```

Ожидается `3/3`, три Pod `2.0`, отсутствие работающего Pod 3.0, версия 2.0 и заполненные аудитории. Если старый Pod ещё в `Terminating` — дождитесь завершения.

Резервный вариант, если история изменилась и `undo` вернул не ту версию — явно выставить проверенный образ. Это **новый** rollout, а не возврат ревизии:

```bash
kubectl set image deployment/campus campus=campus-schedule:2.0
kubectl rollout status deployment/campus --timeout=120s
```

Не выполняйте несколько `undo` подряд: порядок ревизий легко перепутать.

---

## 5.9. Итоговая проверка

```bash
kubectl get deployment,rs,pods,service
kubectl get endpointslices -l kubernetes.io/service-name=campus
kubectl exec client -- curl -fsS http://campus/api/schedule; echo
```

Соотнесите с началом занятия: один процесс → один контейнер → один Pod → три Pod → замена удалённого Pod → выпуск 2.0 → защита от неготовой 3.0 → откат.

### Самостоятельная работа

1. Уменьшить число реплик до двух, удалить одну, наблюдать замену.
2. Оставить одну реплику, объяснить, почему вторая не появляется.

```bash
kubectl scale deployment campus --replicas=2
kubectl rollout status deployment/campus --timeout=120s
kubectl get pods -l app=campus -o wide

VICTIM="$(kubectl get pods -l app=campus --field-selector=status.phase=Running \
  -o jsonpath='{.items[0].metadata.name}')"
kubectl get pod "$VICTIM"
kubectl delete pod "$VICTIM" --wait=false

kubectl rollout status deployment/campus --timeout=120s
kubectl scale deployment campus --replicas=1
kubectl rollout status deployment/campus --timeout=120s
kubectl get deployment campus
```

Возврат к состоянию показа:

```bash
kubectl scale deployment campus --replicas=3
kubectl rollout status deployment/campus --timeout=120s
```

Финальный вопрос для обсуждения: если все Pod `Ready`, но номер аудитории неверен, исправит ли это Kubernetes? Нет — нужна проверка бизнес-данных. Доступность и корректность результата — разные свойства системы.

## 5.10. Очистка

Удалить только объекты приложения:

```bash
kubectl delete deployment/campus service/campus pod/client --ignore-not-found
kubectl get pods
```

Или удалить namespace целиком (см. [5.0](#50-исходные-условия)). Не удаляйте чужие объекты и не переключайтесь на незнакомый контекст.

---

## 5.11. Шпаргалка по порядку

```bash
# контекст
kubectl config current-context
kubectl config set-context --current --namespace=campus-demo

# 5.1 Deployment
kubectl apply -f deployment.yaml
kubectl rollout status deployment/campus --timeout=120s
kubectl get deployment,rs,pods -o wide

# 5.2 Service
kubectl apply -f service.yaml
kubectl get service campus
kubectl get endpointslices -l kubernetes.io/service-name=campus
kubectl apply -f k8s/client.yaml
kubectl exec client -- curl -fsS http://campus/api/info

# 5.3 браузер
kubectl port-forward --address 127.0.0.1 service/campus 8080:80   # Ctrl+C

# 5.4 масштаб
kubectl scale deployment campus --replicas=3
kubectl rollout status deployment/campus --timeout=120s

# 5.5 отказ
VICTIM="$(kubectl get pods -l app=campus --field-selector=status.phase=Running -o jsonpath='{.items[0].metadata.name}')"
kubectl delete pod "$VICTIM" --wait=false

# 5.6 пробы и 2.0
kubectl apply -f k8s/rolling.yaml
kubectl set image deployment/campus campus=campus-schedule:2.0
kubectl rollout status deployment/campus --timeout=120s

# 5.7 3.0
kubectl set image deployment/campus campus=campus-schedule:3.0
kubectl get pods -l app=campus -o wide

# 5.8 откат
kubectl rollout history deployment/campus
kubectl rollout undo deployment/campus
kubectl rollout status deployment/campus --timeout=120s

# 5.10 очистка
kubectl delete deployment/campus service/campus pod/client --ignore-not-found
```

Дальше — [06. Диагностика](06-troubleshooting.md).
