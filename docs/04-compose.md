# Docker Compose

[Проект](../README.md) · [Все разделы](README.md)

<a id="sec-4"></a>

## 4. Docker Compose и Nginx

### Проверьте два файла в корне проекта

В docker-compose.yaml сервис campus собирается из текущего каталога. Сервис proxy публикует порт 8081 и монтирует конфигурацию Nginx только для чтения. Посмотрите содержимое перед запуском.

```powershell
Get-Content docker-compose.yaml
Get-Content nginx.conf
docker compose config
docker compose config --services
```

Ожидаются campus и proxy. В nginx.conf строка proxy_pass http://campus:8080; использует DNS-имя сервиса внутри сети Compose. Указывать localhost здесь нельзя, иначе Nginx будет обращаться к себе.

### Соберите и запустите оба сервиса

```powershell
docker compose pull proxy
docker compose up --build -d
docker compose ps
docker compose logs --tail=15
curl.exe --fail --retry 15 --retry-all-errors --retry-delay 1 http://127.0.0.1:8081/ready
curl.exe -i http://127.0.0.1:8081/api/info
```

В браузере откройте http://127.0.0.1:8081/ и обновите расписание. В списке контейнеров найдите отображение 127.0.0.1:8081 → 80. У приложения нет опубликованного порта на хосте. Образ, собранный Compose, может иметь другое имя. 

### Если вместо расписания отображается 502

Проверьте запуск ASP.NET Core. depends_on определяет порядок старта. Чтобы убедиться в готовности сервиса, дождитесь ответа API. Если после пересоздания приложения изменился его адрес, перезапустите proxy.

```powershell
docker compose logs --tail=30 campus
docker compose logs --tail=30 proxy
docker compose restart proxy
curl.exe -i http://127.0.0.1:8081/ready
```

### Завершите проверку

```powershell
docker compose down
docker compose ps
```

Проверьте, что список контейнеров проекта пуст. Образы понадобятся в задании 3.

![Учебный пример вывода PowerShell](images/terminal-4.png)

Фрагмент списка сервисов. На ноутбуке опубликован только порт Nginx.

[← 3. Первый запуск проекта и Docker](02-local-run.md#sec-3) · [Оглавление](README.md) · [5. Готовые образы GHCR и публикация в Docker Hub →](03-docker.md#sec-5)

