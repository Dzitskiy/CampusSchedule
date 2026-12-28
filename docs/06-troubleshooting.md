# 06. Диагностика

Справочник на время занятия. Порядок разбора: **сначала факты, потом гипотезы**. Не предполагайте причину — смотрите статусы, события и логи.

## 6.1. Поиск причины по симптому

| Симптом | Что проверить | Действие |
|---|---|---|
| `docker: command not found` | `which -a docker` / `docker version` | [01](01-install.md), перезапустить терминал |
| `Cannot connect to the Docker daemon` | `docker info` | Linux: `sudo systemctl start docker`; Windows: запустить Docker Desktop |
| `permission denied ... docker.sock` | `id` — есть ли группа `docker` | `sudo usermod -aG docker $USER`, перезайти |
| `port is already allocated` | `docker ps --filter publish=8080` | освободить порт или взять 8082 |
| `The container name "/campus" is already in use` | `docker ps -a --filter name=campus` | `docker rm -f campus` |
| `curl: (7) Failed to connect` сразу после старта | `docker logs campus` / лог `dotnet` | дождаться `Now listening on`, повторить |
| `curl: (52) Empty reply from server` | `docker logs campus` | контейнер падает при старте; проверить образ и архитектуру |
| `502 Bad Gateway` из nginx | `docker compose logs campus` | приложение не поднялось; либо `docker compose restart proxy` |
| `504 Gateway Time-out` | `proxy_read_timeout`, логи campus | приложение не отвечает; проверить `/health` |
| `host not found in upstream "campus"` | `docker compose exec proxy getent hosts campus` | proxy в неправильной сети; поднимать через `docker compose up` |
| Изменения кода не видны | `docker compose ps`, время образа | `docker compose up --build -d` |
| `no configuration file provided` | `pwd` | запускать из корня проекта |
| `yaml: line N: did not find expected key` | `docker compose config` | исправить отступы (только пробелы) |
| PowerShell: `curl` просит URL | `Get-Command curl` → `Alias` | `curl.exe` или `Remove-Item Alias:curl -Force` |
| Pod `Pending` | `kubectl describe pod <имя>` раздел Events | не хватает ресурсов, taints, или PVC не готов |
| Pod `ImagePullBackOff` / `ErrImagePull` | `kubectl describe pod <имя>`, `docker image ls` | образ не собран локально: см. [5.0](05-kubernetes.md#как-образ-попадает-в-кластер) |
| Pod `0/1 Running`, версия 3.0 | `kubectl describe pod`, `kubectl logs` | ожидаемо: `/ready` 503. Выполнить откат |
| Pod `CrashLoopBackOff` | `kubectl logs <имя> --previous` | проверка `ENTRYPOINT`, конфигурации, переменных |
| Pod `Terminating` не исчезает | `kubectl describe pod <имя>` | финализаторы, `terminationGracePeriodSeconds`; не удалять принудительно без понимания |
| Pod `Running`, но не в EndpointSlice | `kubectl get pod <имя> -o jsonpath='{.status.containerStatuses[0].ready}'` | readiness не проходит: смотреть `/ready` напрямую |
| Service не отвечает изнутри кластера | `kubectl get pods --show-labels`, `kubectl get endpointslices` | селектор не совпадает с метками Pod, или Pod не готов |
| Deployment `1/2` или `2/3` | `kubectl get rs`, `kubectl describe deployment` | пробы не проходят либо не хватает ресурсов |
| `rollout status` висит | `kubectl get pods`, `kubectl get events --sort-by=.metadata.creationTimestamp` | ждать или откатывать; `progressDeadlineSeconds` = 600 |
| `selector does not match template labels` | манифест | метки `spec.selector` и `spec.template.metadata.labels` должны совпадать |
| `field is immutable` при `apply` | изменение `spec.selector` | удалить и создать Deployment заново |
| `port-forward` обрывается | выбрать заново | после rollout Pod сменился, туннель к старому закрылся |
| Браузер через `port-forward` показывает одну реплику | по устройству туннеля | для распределения использовать временный Pod с `curl` (см. 6.2) |
| `kubectl: connection refused` | `kubectl config current-context` | Kubernetes выключен в Docker Desktop: Settings → Kubernetes |
| Объекты «не там» | `kubectl config view --minify -o jsonpath='{.contexts[0].context.namespace}'` | задать namespace: `--namespace` или `config set-context` |

## 6.2. Универсальный набор команд

### Docker

```bash
docker version
docker info | sed -n '1,40p'
docker ps -a
docker compose ps
docker compose config
docker logs --tail=100 campus
docker events --since 10m
```

### Контейнер жив, но что-то не так

```bash
docker inspect campus | head -40
docker exec campus printenv CAMPUS_VERSION
docker exec campus /bin/sh -c 'echo test'    # доступен ли shell в образе
docker stats --no-stream campus
```

### Compose-сеть

```bash
docker network ls
docker network inspect campusschedule_default
docker compose exec proxy getent hosts campus
docker compose exec proxy wget -qO- http://campus:8080/health
```

Третья и четвёртая команды разделяют две гипотезы: «DNS в порядке, но прокси-конфиг плох» и «DNS не резолвит `campus`».

### Kubernetes — общий снимок

```bash
kubectl config current-context
kubectl get nodes -o wide
kubectl get deployment,rs,pods,service -o wide
kubectl get events --sort-by=.metadata.creationTimestamp | tail -30
```

### Конкретный Deployment

```bash
kubectl describe deployment campus
kubectl get deployment campus -o yaml | sed -n '/status/,/^$/p'
kubectl rollout history deployment/campus
```

### Конкретный Pod

```bash
kubectl get pods -l app=campus -o wide
kubectl describe pod <ИМЯ> | sed -n '/Events/,$p'
kubectl logs <ИМЯ> --tail=50
kubectl logs <ИМЯ> --previous           # если контейнер перезапускался
```

### Готовность и трафик

```bash
kubectl get pods -l app=campus \
  -o custom-columns=NAME:.metadata.name,READY:.status.containerStatuses[0].ready,RESTARTS:.status.containerStatuses[0].restartCount,PHASE:.status.phase
kubectl get endpointslices -l kubernetes.io/service-name=campus -o yaml
kubectl run client --rm -it --restart=Never --image=curlimages/curl:8.12.1 -- \
  curl -sS -i -m 5 http://campus/health
kubectl run client --rm -it --restart=Never --image=curlimages/curl:8.12.1 -- \
  curl -sS -o /dev/null -w "%{http_code}\n" http://campus/api/info
```

### Проверка образа, версии и реального источника ответа

```bash
kubectl get pods -l app=campus \
  -o custom-columns=NAME:.metadata.name,IMAGE:.spec.containers[0].image,IP:.status.podIP,NODE:.spec.nodeName
kubectl run client --rm -it --restart=Never --image=curlimages/curl:8.12.1 -- \
  curl -fsS http://campus/api/info
```

Сопоставьте `version` из JSON с тегом образа: если они расходятся, в кластере остались старые Pod или Service указывает на другой набор.

## 6.3. Как читать события Pod

`kubectl describe pod` печатает события в конце. Типичные записи:

| Событие | Значение |
|---|---|
| `Scheduled` | планировщик назначил узел |
| `Pulling` → `Pulled` | образ загружается/загружен |
| `Failed to pull image` | образа нет на узле и в реестре — см. [5.0](05-kubernetes.md#как-образ-попадает-в-кластер) |
| `Created`, `Started` | контейнер запущен |
| `Readiness probe failed: ... 503` | приложение живо, но не готово — это версия 3.0 |
| `Liveness probe failed` | процесс не отвечает на `/health`, контейнер будет перезапущен |
| `Back-off restarting failed container` | `CrashLoopBackOff`, смотреть `logs --previous` |
| `OOMKilled` в `Last State` | превышен лимит памяти |

## 6.4. Порядок разбора «сайт не открывается»

1. **Где открываем?** `localhost:5080` (dotnet), `localhost:8080` (контейнер или port-forward), `127.0.0.1:8081` (nginx) — разные точки входа с разными владельцами.
2. **Кто должен слушать порт?** `netstat -ano | findstr :8080` (Windows) или `ss -ltnp | grep 8080` (Linux).
3. **Процесс/контейнер жив?** `docker ps`, `kubectl get pods`.
4. **Приложение отвечает внутри?** `docker exec campus ...`, `kubectl run ... curl ...` (см. 6.2).
5. **Маршрутизация?** EndpointSlice, селектор Service, метки Pod.
6. **Готовность?** `conditions.ready` в EndpointSlice, `READY` в `kubectl get pods`.
7. **Логи.** Только после шагов 1–6 — иначе легко «исправить» не ту причину.

## 6.5. Что делать, если нет времени исправлять

- Покажите подготовленный результат предыдущего успешного прогона и проговорите команды, но **не** утверждайте, что команда только что выполнилась.
- Не выполняйте `docker system prune -a`, `kubectl delete namespace` на незнакомом контексте, `rm -rf` в домашнем каталоге.
- Если проблема в сети до реестра — используйте образы, уже загруженные в узлы, и `imagePullPolicy: IfNotPresent`.

## 6.6. Официальные источники

- Docker — <https://docs.docker.com/>
- Docker Compose — <https://docs.docker.com/compose/>
- nginx proxy_pass — <https://nginx.org/ru/docs/http/ngx_http_proxy_module.html#proxy_pass>
- Deployments — <https://kubernetes.io/docs/concepts/workloads/controllers/deployment/>
- Probes — <https://kubernetes.io/docs/tasks/configure-pod-container/configure-liveness-readiness-startup-probes/>
- Service — <https://kubernetes.io/docs/concepts/services-networking/service/>
- `kubectl port-forward` — <https://kubernetes.io/docs/reference/kubectl/generated/kubectl_port-forward/>

Вернуться к [оглавлению](README.md).
