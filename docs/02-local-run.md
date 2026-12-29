# Локальный запуск

[Проект](../README.md) · [Все разделы](README.md)

<a id="sec-3"></a>

## 3. Первый запуск проекта и Docker

### Проверка приложения на ноутбуке

В окне A откройте проект, в B разместите запросы. Запуск занимает терминал до нажатия Ctrl+C. При первом запуске убедитесь, что никто другой не слушает порт 5080.

```powershell
dotnet run --project src/CampusSchedule --no-launch-profile --urls http://localhost:5080
```

Откройте http://localhost:5080/ в браузере. В окне B проверьте сервер напрямую.

```powershell
curl.exe -i http://localhost:5080/api/info
curl.exe -i http://localhost:5080/api/schedule
curl.exe -i http://localhost:5080/health
curl.exe -i http://localhost:5080/ready
```

Должны прийти четыре ответа 200. В поле instance указано имя компьютера. Поле time содержит метку UTC. В 1.0 поля room пустые. В A нажмите Ctrl+C.

### Сборка и запуск контейнера

Откройте Dockerfile. Первая стадия публикует проект в /out. Вторая получает готовую сборку, передаёт VERSION приложению через CAMPUS_VERSION и запускает процесс от пользователя app.

```powershell
docker build -t campus-schedule:1.0 .
docker run -d --name campus -p 127.0.0.1:8080:8080 campus-schedule:1.0
docker ps
docker logs campus
curl.exe --fail --retry 15 --retry-all-errors --retry-delay 1 http://127.0.0.1:8080/ready
curl.exe -i http://127.0.0.1:8080/api/info
```

Точка в конце build означает каталог сборки. Левая часть пары 8080:8080 относится к ноутбуку, правая — к контейнеру. Имя экземпляра теперь соответствует контейнеру. Если сервер ещё не ответил, дождитесь Now listening on в журнале.

### Освободите имя контейнера

```powershell
docker stop campus
docker rm campus
docker image ls campus-schedule
```

Образ 1.0 остаётся локально. Если имя занято ещё до запуска, сначала проверьте docker ps -a и убедитесь, что это ваш остановленный учебный контейнер.

![Учебный пример вывода PowerShell](images/terminal-3.png)

Код 200 и ответ ready подтверждают готовность приложения.

[← 2. Установка инструментов на Windows](01-install.md#sec-2) · [Оглавление](README.md) · [4. Docker Compose и Nginx →](04-compose.md#sec-4)

