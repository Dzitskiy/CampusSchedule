# 03. Docker: образ и контейнер

Цель: упаковать приложение в образ, запустить контейнер, убедиться, что данные те же, а окружение другое, и показать первый отказ — остановку единственной копии.

## 3.1. Образ и контейнер — в чём разница

| Понятие | Что это | Аналогия |
|---|---|---|
| **Образ** (image) | неизменяемый шаблон: файловая система + метаданные + команда запуска | класс в ООП, чертёж |
| **Контейнер** (container) | запущенный экземпляр образа со своим слоем записи и сетевым namespace | объект, построенный по чертежу |

Один образ может дать сколько угодно контейнеров. Изменения внутри контейнера не попадают в образ. Удаление контейнера не удаляет образ.

## 3.2. Разбор Dockerfile

[`Dockerfile`](../Dockerfile:1):

```dockerfile
FROM mcr.microsoft.com/dotnet/sdk:10.0 AS build
WORKDIR /src
COPY . .
RUN dotnet publish -c Release -o /out
FROM mcr.microsoft.com/dotnet/aspnet:10.0
WORKDIR /app
COPY --from=build /out .
ARG VERSION=1.0
ENV CAMPUS_VERSION=${VERSION} ASPNETCORE_HTTP_PORTS=8080
EXPOSE 8080
USER app
ENTRYPOINT ["dotnet", "CampusSchedule.dll"]
```

| Строка | Смысл |
|---|---|
| [`Dockerfile:1`](../Dockerfile:1) | **стадия сборки**: полный SDK (~1 ГБ), нужен только на этапе компиляции |
| [`Dockerfile:4`](../Dockerfile:4) | `dotnet publish` — самодостаточная сборка в `/out` |
| [`Dockerfile:5`](../Dockerfile:5) | **вторая стадия**: только runtime ASP.NET (~220 МБ), без компилятора |
| [`Dockerfile:7`](../Dockerfile:7) | результат публикации копируется из стадии сборки — она в итоговый образ не попадает |
| [`Dockerfile:8`](../Dockerfile:8) | `ARG VERSION` — значение подставляется при `docker build --build-arg` |
| [`Dockerfile:9`](../Dockerfile:9) | `ENV` фиксирует версию и порт внутри контейнера |
| [`Dockerfile:10`](../Dockerfile:10) | `EXPOSE` — документация порта, трафик сам не открывает |
| [`Dockerfile:11`](../Dockerfile:11) | `USER app` — непривилегированный пользователь из базового образа |
| [`Dockerfile:12`](../Dockerfile:12) | `ENTRYPOINT` в exec-форме: процесс `dotnet` получает сигналы напрямую (важно для корректного `docker stop`) |

[`.dockerignore`](../.dockerignore:1) — стандартный шаблон для .NET-проекта. Он ограничивает контекст сборки: в него не попадут `bin/`, `obj/`, `.git/`, `.vs/`, `docs/`, `deploy/`, `Dockerfile` и `docker-compose*`.

```text
**/bin
**/obj
**/.git
**/.vs
**/docs
**/deploy
**/*.md
**/Dockerfile*
**/docker-compose*
```

Результат — быстрый `COPY . .` и воспроизводимая сборка: изменение `docs/` или `README.md` не инвалидирует слой копирования исходников.

## 3.3. Сборка образа

```bash
docker build --build-arg VERSION=1.0 -t campus-schedule:1.0 .
```

- `--build-arg VERSION=1.0` — попадает в `ENV CAMPUS_VERSION`, поэтому контейнер сразу отвечает версией 1.0 без дополнительных `-e`.
- `-t campus-schedule:1.0` — имя и тег. Без тега Docker поставит `latest`, что затрудняет откат.
- `.` — контекст сборки, текущий каталог.

Проверка:

```bash
docker image ls campus-schedule
```

```text
REPOSITORY        TAG    IMAGE ID       CREATED         SIZE
campus-schedule   1.0    a1b2c3d4e5f6   5 seconds ago   ~220MB
```

Образ собран один раз. Повторная сборка с тем же кодом использует кэш слоёв и занимает секунды (`CACHED` в выводе). Изменение `Program.cs` инвалидирует слой `RUN dotnet publish`, но не слой базового образа.

Несколько версий одновременно:

```bash
docker build --build-arg VERSION=2.0 -t campus-schedule:2.0 .
docker build --build-arg VERSION=3.0 -t campus-schedule:3.0 .
docker image ls campus-schedule
```

Версии 2.0 и 3.0 понадобятся в [разделе 05](05-kubernetes.md).

## 3.4. Запуск контейнера

```bash
docker run --rm -d --name campus -p 127.0.0.1:8080:8080 campus-schedule:1.0
```

| Флаг | Зачем |
|---|---|
| `--rm` | удалить контейнер после остановки — не остаётся мусор в `docker ps -a` |
| `-d` | detach: терминал не блокируется |
| `--name campus` | предсказуемое имя для `logs`, `stop`, `exec` |
| `-p 127.0.0.1:8080:8080` | публикация **только на loopback**: `хост:контейнер`. Без `127.0.0.1` Docker слушает `0.0.0.0`, то есть открывает приложение всей сети |

Проверка состояния:

```bash
docker ps --filter name=campus
docker logs campus
```

В логах ожидается `Now listening on: http://[::]:8080`.

```bash
curl -fsS http://localhost:8080/api/info
echo
curl -fsS http://localhost:8080/api/schedule
echo
```

Сравните с [разделом 02](02-local-run.md): те же четыре занятия, версия 1.0, но `instance` теперь — hostname контейнера (короткий hex-идентификатор), а не имя вашей машины.

```json
{"application":"CampusSchedule","version":"1.0","instance":"89e0fca93138","time":"..."}
```

Откройте <http://localhost:8080/> — страница работает из контейнера. Если процесс локального `dotnet run` ещё жив, <http://localhost:5080/> продолжает отвечать независимо: это два разных экземпляра приложения.

Полезные операции:

```bash
docker inspect --format '{{.State.Status}} {{.Config.Image}}' campus   # running campus-schedule:1.0
docker exec campus id                                                # uid=1654(app) — не root
docker exec campus printenv CAMPUS_VERSION                           # 1.0
docker stats --no-stream campus                                      # потребление ресурсов
```

`docker exec campus id` должен показать пользователя `app` — это следствие `USER app` в [`Dockerfile:11`](../Dockerfile:11).

## 3.5. Первый сбой: остановка единственной копии

```bash
docker stop campus
docker ps --filter name=campus
curl -v --max-time 3 http://localhost:8080/api/info
docker image ls campus-schedule
```

Ожидается:

- `docker ps` пуст — контейнера нет;
- `curl` завершается с `curl: (7) Failed to connect to localhost port 8080` — слушать порт больше некому;
- `docker image ls` по-прежнему показывает `campus-schedule:1.0` — **образ остался**.

Обновите <http://localhost:8080/> в браузере — страница недоступна. Откройте <http://localhost:5080/>, если локальный процесс ещё работает, — он отвечает. Единственная копия была точкой отказа.

Это ключевая мотивация следующего шага: нужно несколько экземпляров и механизм, который поддерживает их количество сам.

## 3.6. Переменные окружения при запуске

`ENV` в образе задаёт значение по умолчанию, но `-e` его перекрывает — образ пересобирать не нужно:

```bash
docker run --rm -d --name campus -p 127.0.0.1:8080:8080 \
  -e CAMPUS_VERSION=3.0 campus-schedule:1.0
curl -sS -o /dev/null -w "health=%{http_code}\n" http://localhost:8080/health
curl -sS -o /dev/null -w "ready=%{http_code}\n"  http://localhost:8080/ready
docker logs campus
docker stop campus
```

Ожидается `health=200`, `ready=503` и строка `CampusSchedule 3.0: invalid room catalogue`. Один и тот же образ — три разных поведения. Именно поэтому в [`deployment.yaml`](../deployment.yaml:1) версия задаётся **тегом образа**, а не переменной: в Kubernetes версию принято «зашивать» в артефакт.

## 3.7. Очистка

```bash
docker ps -a --filter name=campus
docker rm -f campus
docker image ls campus-schedule
```

Остановленные контейнеры (если запускали без `--rm`) удаляются через `docker rm`. Образы нужны дальше — не удаляйте их. При необходимости:

```bash
docker image rm campus-schedule:1.0   # только если действительно не нужен
```

Осторожно с `docker system prune -a` — он удаляет все неиспользуемые образы на машине, включая чужие.

## 3.8. Если что-то пошло не так

| Симптом | Причина | Решение |
|---|---|---|
| `port is already allocated` | 8080 занят (другой контейнер, port-forward или локальный процесс) | `docker ps`, `ss -ltn \| grep 8080`, освободить; либо `-p 127.0.0.1:8082:8080` |
| `The container name "/campus" is already in use` | остался старый контейнер | `docker ps -a --filter name=campus`, затем `docker rm -f campus` |
| `curl: (7)` сразу после `docker run` | приложение ещё стартует | `docker logs campus` до появления `Now listening on`, затем повторить |
| `curl: (52) Empty reply from server` | контейнер упал при старте | `docker logs campus`; чаще всего неверная сборка или архитектура образа |
| Сборка падает на `dotnet publish` | нет сети до NuGet или повреждён `obj/` | проверить прокси, затем `docker build --no-cache` |
| Образ собирается, но `docker run` → `exec format error` | образ под другую архитектуру (arm/amd64) | собирать на той же архитектуре; для arm64 `docker build --platform linux/arm64` |
| `docker stop` ждёт 10 секунд | процесс не обрабатывает SIGTERM | для этого образа нехарактерно (exec-форма `ENTRYPOINT`); проверить `docker logs` |

Дальше — [04. Docker Compose и nginx](04-compose.md).
