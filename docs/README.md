# Документация CampusSchedule

Практическое руководство по проекту: от установки инструментов до управляемого обновления в Kubernetes. Все команды выполняются **вручную**, из корня проекта. Никаких автоматических скриптов, никакого `kind` — только `kubectl` против уже доступного кластера.

## Содержание

| Раздел | Что внутри | Время |
|---|---|---|
| [01. Установка инструментов](01-install.md) | Docker Engine / Docker Desktop, Docker Compose, kubectl — Linux и Windows | 20–30 мин |
| [02. Локальный запуск](02-local-run.md) | `dotnet run`, проверка `/api/info` и `/api/schedule` | 5 мин |
| [03. Docker: образ и контейнер](03-docker.md) | `docker build`, `docker run`, остановка, первый сбой | 10 мин |
| [04. Docker Compose и nginx](04-compose.md) | `docker-compose.yaml`, `nginx.conf`, порт 8081, логи | 10 мин |
| [05. Kubernetes: Deployment и Service](05-kubernetes.md) | манифесты, масштабирование, пробы, RollingUpdate, откат | 40 мин |
| [06. Диагностика](06-troubleshooting.md) | таблица симптомов и универсальные команды | справочно |

## Что за приложение

CampusSchedule — учебный веб-сервис расписания занятий на ASP.NET Core (.NET 10), без базы данных. Четыре занятия, фиксированный набор данных в коде.

| Версия | Поведение | `/health` | `/ready` |
|---|---|---|---|
| 1.0 | номера аудиторий скрыты (`room = null`) | 200 | 200 |
| 2.0 | номера аудиторий показаны (`Б-204`, `А-310`, …) | 200 | 200 |
| 3.0 | имитация отказа каталога аудиторий, процесс жив | 200 | **503** |

HTTP-маршруты:

- `GET /` — HTML-страница расписания ([`wwwroot/index.html`](../wwwroot/index.html)).
- `GET /api/info` — `application`, `version`, `instance`, `time`.
- `GET /api/schedule` — `version`, `instance`, `lessons[]` с полем `room`.
- `GET /health` — liveness: процесс жив.
- `GET /ready` — readiness: приложение готово принимать трафик (в 3.0 намеренно 503).

Логика задана в [`Program.cs`](../Program.cs:1), версия читается из переменной окружения `CAMPUS_VERSION` (по умолчанию `1.0`).

## Файлы проекта

| Файл | Назначение |
|---|---|
| [`Program.cs`](../Program.cs:1) | минимальный API на ASP.NET Core |
| [`CampusSchedule.csproj`](../CampusSchedule.csproj:1) | проект, `net10.0` |
| [`wwwroot/index.html`](../wwwroot/index.html) | страница расписания |
| [`Dockerfile`](../Dockerfile:1) | многоэтапная сборка: SDK 10.0 → publish → runtime ASP.NET 10.0, пользователь `app`, порт 8080 |
| [`.dockerignore`](../.dockerignore:1) | в контекст сборки попадают только исходники |
| [`docker-compose.yaml`](../docker-compose.yaml:1) | два сервиса: `campus` и `proxy` (nginx) |
| [`nginx.conf`](../nginx.conf:1) | проксирование на `http://campus:8080` |
| [`deployment.yaml`](../deployment.yaml:1) | Deployment, 1 реплика, образ `campus-schedule:1.0` |
| [`service.yaml`](../service.yaml:1) | ClusterIP Service, 80 → 8080 |
| [`k8s/rolling.yaml`](../k8s/rolling.yaml:1) | 3 реплики, `minReadySeconds`, `maxSurge`/`maxUnavailable`, readiness и liveness |
| [`k8s/client.yaml`](../k8s/client.yaml:1) | Pod `client` с curl для запросов по DNS-имени `campus` |
| [`demo.sh`](../demo.sh:1) | сценарий мастер-класса на Bash с `kind` — **в этой документации не используется** |

## Используемые порты

| Порт | Кто слушает | Где упоминается |
|---|---|---|
| 5080 | локальный `dotnet run` | [02](02-local-run.md) |
| 8080 | контейнер, затем `kubectl port-forward` | [03](03-docker.md), [05](05-kubernetes.md) |
| 8081 | nginx из compose (`127.0.0.1:8081 → 80`) | [04](04-compose.md) |

## Соглашения

- Все команды выполняются из **корня проекта** (рядом с `Program.cs` и `Dockerfile`).
- Linux/macOS — Bash. Windows — PowerShell; команды даны для обеих систем там, где синтаксис различается.
- Если используете свой кластер Kubernetes, убедитесь, что текущий контекст — именно учебный: `kubectl config current-context`. Не выполняйте удаление объектов в чужом кластере.
- Образ собирается локально. Чтобы кластер увидел его, образ должен быть доступен узлам: либо вы работаете в кластере с общим Docker daemon (Docker Desktop), либо публикуете образ в реестр, либо загружаете его в узлы средствами вашей платформы.

## Порядок прохождения

1. [Установка инструментов](01-install.md) — обязательно.
2. [02](02-local-run.md) → [03](03-docker.md) → [04](04-compose.md) — контейнеризация шаг за шагом.
3. [05. Kubernetes](05-kubernetes.md) — манифесты и жизненный цикл приложения.
4. [06. Диагностика](06-troubleshooting.md) — держать открытым во время занятия.
