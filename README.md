# CampusSchedule

Мастер-класс Виктора Дзицкого для СГТУ. Пример расписания вымышленный. Сервис без БД, в каждой реплике один и тот же набор занятий.

## Практикум СГТУ

Используйте ветку с материалами практикума. Выполняйте команды в PowerShell.

```powershell
git clone --branch sgtu-practicum https://github.com/Dzitskiy/CampusSchedule.git
cd CampusSchedule
dotnet run --no-launch-profile --urls http://localhost:5080
```

Откройте http://localhost:5080/ и завершите процесс Ctrl+C. Для заданий 1–10 используйте [маршрут практикума](docs/00-practicum.md). [Задания 11–15](docs/07-deploy.md) охватывают все примеры в deploy. Не применяйте весь каталог одной командой.

## Дополнительная документация

Полное пошаговое руководство — в каталоге [docs/](docs/README.md). Только ручные команды: `dotnet`, Docker, Docker Compose и `kubectl` против однонодного кластера из Docker Desktop. Никаких готовых скриптов и никакого `kind`.

| Раздел | Содержание |
|---|---|
| [docs/01-install.md](docs/01-install.md) | установка Docker Desktop и kubectl, включение Kubernetes |
| [docs/02-local-run.md](docs/02-local-run.md) | локальный запуск приложения, версии 1.0 / 2.0 / 3.0 |
| [docs/03-docker.md](docs/03-docker.md) | разбор Dockerfile, сборка образа, docker run, остановка контейнера |
| [docs/04-compose.md](docs/04-compose.md) | docker-compose.yaml, nginx как reverse proxy, порт 8081, логи |
| [docs/05-kubernetes.md](docs/05-kubernetes.md) | Deployment, Service, масштабирование, пробы, RollingUpdate, откат |
| [docs/06-troubleshooting.md](docs/06-troubleshooting.md) | диагностика: симптом → проверка → действие |

Оглавление и карта портов: [docs/README.md](docs/README.md).

## Альтернативный запуск с локальными образами

Используйте отдельно от практикума. В этом варианте применяются deployment.yaml и rolling.yaml вместо practicum.yaml.

Все команды выполняются из корня проекта. Нужны Docker Desktop с включённым Kubernetes, `kubectl` и (для запуска без контейнера) .NET 10 SDK.

```bash
# 1. собрать три версии образа
docker build --build-arg VERSION=1.0 -t campus-schedule:1.0 .
docker build --build-arg VERSION=2.0 -t campus-schedule:2.0 .
docker build --build-arg VERSION=3.0 -t campus-schedule:3.0 .

# 2. проверить кластер: ожидается контекст docker-desktop и один узел Ready
kubectl config current-context
kubectl get nodes

# 3. первая реплика и Service
kubectl apply -f deployment.yaml
kubectl apply -f service.yaml
kubectl rollout status deployment/campus --timeout=120s
kubectl get deployment,rs,pods,service

# 4. страница в браузере (Ctrl+C — остановить туннель)
kubectl port-forward --address 127.0.0.1 service/campus 8080:80
```

## Сценарий по слайдам

**Локальный запуск.** `dotnet run --no-launch-profile --urls http://localhost:5080`, откройте <http://localhost:5080/>.

**Контейнер.** `docker run --rm -d --name campus -p 127.0.0.1:8080:8080 campus-schedule:1.0`, затем `curl http://localhost:8080/api/info` и `docker stop campus`.

**Первая реплика.** `kubectl apply -f deployment.yaml -f service.yaml`, покажите `kubectl get deploy,rs,pods -o wide`. Откройте страницу через `kubectl port-forward service/campus 8080:80`.

**Масштабирование.** `kubectl scale deployment campus --replicas=3`, затем удалите один Pod и покажите, что ReplicaSet создал замену.

**Обновление.** `kubectl apply -f rolling.yaml` добавляет пробы и стратегию RollingUpdate. Дальше `kubectl set image deployment/campus campus=campus-schedule:2.0`. Версия 3.0 отвечает `/health` 200, но `/ready` 503 — новая реплика не попадает в трафик, старые продолжают работать.

**Откат.** `kubectl rollout undo deployment/campus`.

Подробные команды и пояснения — в [docs/05-kubernetes.md](docs/05-kubernetes.md).

## Завершение

Закройте `port-forward` и `dotnet run` через `Ctrl+C`. Удалите только объекты приложения:

```bash
kubectl delete deployment/campus service/campus --ignore-not-found
```

Кластер Docker Desktop выключается в **Settings → Kubernetes**. Для самостоятельной работы измените число реплик командой `kubectl scale deployment campus --replicas=2` и сравните удаление одного Pod с уменьшением `replicas` до 1.
