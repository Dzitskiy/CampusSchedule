# Диагностика и справочник

[Проект](../README.md) · [Все разделы](README.md)

<a id="sec-24"></a>

## Диагностика ошибок

| Симптом | Что проверить | Как продолжить |
|---|---|---|
| 5080 занят | Get-NetTCPConnection -LocalPort 5080 | Остановите свой процесс или используйте 5081 в команде запуска и браузере. |
| Docker недоступен | docker version | Дождитесь запуска Linux Engine. Если сеть недоступна, используйте локальный кеш. |
| Compose вернул 502 | docker compose logs campus | Дождитесь запуска API, затем повторите запрос и проверьте имя upstream. |
| denied при push | docker login и адрес тега | Проверьте владельца Docker Hub и право записи. |
| Нет ресурсов | kubectl config current-context | Убедитесь в docker-desktop и проверьте kubectl get pods -n campus. |
| Pending | kubectl describe pod POD_NAME | В Events найдите причину. При нехватке памяти освободите ресурсы Docker Desktop. |
| ImagePullBackOff | kubectl describe pod POD_NAME | Сверьте адрес, тег и публичный доступ. Исправьте image через kubectl set image. |
| Нет адресов Service | kubectl get pods --show-labels | Сравните метку app=campus, selector и READY. |
| client не найден | kubectl get pod client | Повторите kubectl apply -f k8s/core/client.yaml в campus. |
| Панель вернула 403 | Срок токена, роль и namespace | Выберите campus. Покажите kubectl get k8s,rs,pods,svc. |
| Проброс завершился | Выбранный Pod был заменён | Повторите port-forward после обновления. |
| 3.0 стала Ready | kubectl describe pod BAD_POD | Проверьте VERSION при сборке, readinessProbe и тег. Верните 2.0. |

### Как найти причину ошибки

Сравните ожидаемый и фактический результат команды. Найдите соответствующее событие в Events или запись в журнале. После исправления повторите исходный запрос.

### Контрольный вопрос

Чем ошибка соединения после остановки Docker-контейнера отличается от ответа HTTP 503 в задании 8? Объясните, какой компонент сформировал ответ в каждом случае.

[← Задание 15. Secret как переменная и файл](07-deploy.md#sec-23) · [Оглавление](README.md) · [Справочник команд PowerShell →](06-troubleshooting.md#sec-25)

<a id="sec-25"></a>

## Справочник команд PowerShell

После подготовки. Замените POD_NAME и BAD_POD реальными значениями. Строки с ожиданием выполняйте по одной. Вынесите watch и port-forward в отдельные окна.

### Docker и Compose

```powershell
dotnet run --project src/CampusSchedule --no-launch-profile --urls http://localhost:5080
```

После проверки нажмите Ctrl+C.

```powershell
docker build -t campus-schedule:1.0 .
docker run -d --name campus -p 127.0.0.1:8080:8080 campus-schedule:1.0
curl.exe --fail --retry 15 --retry-all-errors --retry-delay 1 http://127.0.0.1:8080/ready
curl.exe http://127.0.0.1:8080/api/info
docker stop campus
docker rm campus
docker compose up -d
docker compose ps
curl.exe --fail --retry 15 --retry-all-errors --retry-delay 1 http://127.0.0.1:8081/ready
curl.exe http://127.0.0.1:8081/api/info
docker compose down
```

### Kubernetes

```powershell
kubectl config current-context
kubectl apply -f k8s/core/practicum.yaml
kubectl apply -f k8s/core/service.yaml
kubectl rollout status deployment/campus --timeout=120s
kubectl exec client -- curl -sS http://campus/api/info
kubectl scale deployment campus --replicas=3
kubectl rollout status deployment/campus --timeout=120s
kubectl get pods -l app=campus
kubectl delete pod POD_NAME --wait=false
kubectl get pods -l app=campus
```

Дождитесь трёх готовых реплик. После успешного выпуска 2.0 запишите номер ревизии. После 3.0 дождитесь 0/1 и найдите имя нового Pod.

```powershell
kubectl set image deployment/campus campus=ghcr.io/dzitskiy/campus-schedule:2.0
kubectl rollout status deployment/campus --timeout=120s
kubectl rollout history deployment/campus
kubectl set image deployment/campus campus=ghcr.io/dzitskiy/campus-schedule:3.0
kubectl get pods -l app=campus
kubectl describe pod BAD_POD
kubectl rollout undo deployment/campus
kubectl rollout status deployment/campus --timeout=120s
kubectl exec client -- curl -sS http://campus/api/schedule
```

### Официальные инструкции

- https://docs.docker.com/desktop/use-desktop/kubernetes/

- https://docs.docker.com/get-started/docker-concepts/building-images/build-tag-and-publish-an-image/

- https://kubernetes.io/docs/tasks/access-application-cluster/web-ui-dashboard/

- https://kubernetes.io/docs/concepts/workloads/controllers/deployment/

[← Диагностика ошибок](06-troubleshooting.md#sec-24) · [Оглавление](README.md) · [Вопросы для самопроверки →](06-troubleshooting.md#sec-26)

<a id="sec-26"></a>

## Вопросы для самопроверки

Сначала ответьте без подсказок. Для каждого ответа подберите команду или наблюдение из практикума, которое поможет его проверить.

### Контейнеры и образы

1.  Контейнер удалён, но образ остался. Как снова запустить приложение? Чем отличаются docker start и docker run?

2.  Почему новый тег образа сам по себе не меняет версию в ответе /api/info?

3.  Как запрос с порта 8081 попадает в приложение? Почему в конфигурации Nginx используется campus, а не localhost?

### Развёртывание и доступ

4.  Чем отличается удаление отдельного Pod от удаления Pod, которым управляет ReplicaSet?

5.  Service создан, но приложение недоступно. Как проверить метки, готовность Pod и адреса EndpointSlice?

6.  Почему запросы через port-forward не позволяют оценить распределение подключений между репликами?

### Масштабирование и обновления

7.  Какую неисправность переживут три реплики на одной ноде? Что произойдёт при отказе самой ноды?

8.  Откуда HPA получает сведения о загрузке CPU и что означает целевое значение 90%?

9.  Почему Pod версии 3.0 остаётся в состоянии Running при READY 0/1? Что вернут /health и /ready?

10.  Как убедиться, что после отката пользователи снова получают расписание с аудиториями?

### Данные и конфигурация

11.  Что произойдёт с файлом в emptyDir и на томе с PVC после замены Pod?

12.  Почему Campus__Site меняет значение Campus:Site? Как проверить, какой источник настроек получил приоритет?

13.  Как проверить наличие переменной из Secret, не выводя её значение? Когда удобнее смонтировать Secret как файлы?

[← Справочник команд PowerShell](06-troubleshooting.md#sec-25) · [Оглавление](README.md)

