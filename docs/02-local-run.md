# 02. Локальный запуск CampusSchedule

Цель: убедиться, что приложение работает как обычный процесс на машине разработчика — до любой контейнеризации. Здесь ещё нет Docker, нет кластера, есть только .NET SDK и веб-сервер на порту 5080.

## 2.1. Что смотреть в коде

Откройте [`Program.cs`](../Program.cs:1). Ключевые места:

| Строка | Что показывает |
|---|---|
| [`Program.cs:3`](../Program.cs:3) | версия читается из `CAMPUS_VERSION`, по умолчанию `1.0` |
| [`Program.cs:4`](../Program.cs:4) | `instance` = имя машины (`Environment.MachineName`) |
| [`Program.cs:5`](../Program.cs:5) | признак «сломанной» версии: `version == "3.0"` |
| [`Program.cs:10`](../Program.cs:10) | `/health` — всегда 200, процесс жив |
| [`Program.cs:11`](../Program.cs:11) | `/ready` — 503 для версии 3.0 |
| [`Program.cs:26`](../Program.cs:26) | `room` заполняется только для версии `2.0` |

Расписание — константа в коде, базы данных нет. Поэтому «данные» между экземплярами одинаковые, а различаться будут только `version` и `instance`.

## 2.2. Запуск

**Bash (Linux, macOS, WSL):**

```bash
CAMPUS_VERSION=1.0 dotnet run --no-launch-profile --urls http://localhost:5080
```

**PowerShell (Windows):**

```powershell
$env:CAMPUS_VERSION = "1.0"
dotnet run --no-launch-profile --urls http://localhost:5080
```

`--no-launch-profile` отключает `launchSettings.json` (его в проекте нет, но флаг снимает неопределённость), `--urls` задаёт адрес прослушивания. Kestrel слушает только loopback — снаружи машины приложение недоступно.

Дождитесь строки в выводе:

```text
info: Microsoft.Hosting.Lifetime[14]
      Now listening on: http://localhost:5080
```

Не закрывайте этот терминал до конца раздела.

## 2.3. Проверка через API

Из **второго** терминала, в корне проекта:

```bash
curl -fsS http://localhost:5080/api/info
echo
curl -fsS http://localhost:5080/api/schedule
echo
```

`-f` — падать с ненулевым кодом при HTTP ≥ 400, `-s` — без прогресс-бара, `-S` — показывать ошибки даже с `-s`.

Пример `/api/info` (имя машины и время будут другими):

```json
{"application":"CampusSchedule","version":"1.0","instance":"DEV-PC","time":"2026-12-23T00:48:22.7079636+00:00"}
```

Пример `/api/schedule` для версии 1.0 — обратите внимание на `room: null`:

```json
{"version":"1.0","instance":"DEV-PC","lessons":[
  {"time":"09:00","title":"Программирование","room":null},
  {"time":"10:45","title":"Базы данных","room":null},
  {"time":"12:30","title":"Компьютерные сети","room":null},
  {"time":"14:15","title":"DevOps","room":null}]}
```

Проверка технологических эндпоинтов:

```bash
curl -fsS -o /dev/null -w "health=%{http_code}\n" http://localhost:5080/health
curl -fsS -o /dev/null -w "ready=%{http_code}\n"  http://localhost:5080/ready
```

Ожидается `health=200` и `ready=200`.

## 2.4. Проверка в браузере

Откройте <http://localhost:5080/>. Страница запрашивает `/api/schedule` и показывает четыре занятия, версию и имя экземпляра. Аудиторий нет — это корректно для 1.0.

## 2.5. Сравнение версий без пересборки

Версия задаётся переменной окружения, поэтому один и тот же код ведёт себя по-разному. Остановите сервер (`Ctrl+C`) и запустите с другой версией.

**Bash:**

```bash
CAMPUS_VERSION=2.0 dotnet run --no-launch-profile --urls http://localhost:5080
```

**PowerShell:**

```powershell
$env:CAMPUS_VERSION = "2.0"
dotnet run --no-launch-profile --urls http://localhost:5080
```

Затем:

```bash
curl -fsS http://localhost:5080/api/schedule
echo
```

Теперь `room` заполнены: `Б-204`, `А-310`, `В-115`, `А-401`.

И «сломанная» версия:

```bash
CAMPUS_VERSION=3.0 dotnet run --no-launch-profile --urls http://localhost:5080
```

```bash
curl -sS -o /dev/null -w "health=%{http_code}\n" http://localhost:5080/health
curl -sS -o /dev/null -w "ready=%{http_code}\n"  http://localhost:5080/ready
```

Ожидается `health=200`, `ready=503`. В логе приложения появится:

```text
CampusSchedule 3.0: invalid room catalogue. /ready will return 503.
```

Ключевой момент для дальнейших разделов: **процесс жив** (liveness проходит), но **не готов** (readiness падает). В [разделе 05](05-kubernetes.md) это различие определит, как Kubernetes поведёт себя при обновлении.

## 2.6. Остановка

`Ctrl+C` в терминале с `dotnet run`. Убедитесь, что порт освободился:

```bash
curl -sS --max-time 3 http://localhost:5080/api/info
```

Ожидается ошибка соединения (`curl: (7) Failed to connect`). Порт 5080 дальше не используется, но 8080 понадобится в [разделе 03](03-docker.md).

## 2.7. Если не запускается

| Симптом | Причина | Решение |
|---|---|---|
| `dotnet: command not found` | SDK не установлен | [01. Установка](01-install.md) |
| `The current .NET SDK does not support targeting .NET 10.0` | стоит SDK 8 или 9 | установить SDK 10.0, проверить `dotnet --list-sdks` |
| `Failed to bind to address http://localhost:5080: address already in use` | порт занят | `ss -ltn \| grep 5080` (Linux) или `netstat -ano \| findstr :5080` (Windows); освободить порт или взять 5081 |
| `curl: (7) Failed to connect` сразу после старта | сервер ещё не поднялся | дождаться `Now listening on` и повторить |
| PowerShell: `curl` не понимает `-fsS` | алиас `Invoke-WebRequest` | использовать `curl.exe` или `Remove-Item Alias:curl -Force` |
| Страница пустая, в DevTools 404 на `/api/schedule` | приложение запущено не из корня проекта, статика не найдена | перейти в каталог с [`CampusSchedule.csproj`](../CampusSchedule.csproj:1) и запустить снова |

Дальше — [03. Docker: образ и контейнер](03-docker.md).
