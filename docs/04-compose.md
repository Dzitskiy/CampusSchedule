# 04. Docker Compose и nginx

Цель: перейти от ручного `docker run` к декларативному описанию нескольких сервисов и поставить перед приложением reverse proxy. Compose поднимает всё одной командой, сам создаёт сеть и DNS-имена.

## 4.1. Зачем прокси

`docker run -p ...` удобен для одного контейнера, но:

- порт приложения публикуется наружу напрямую, без единой точки входа;
- при добавлении сервисов (кэш, БД, второй экземпляр) нужно вручную создавать сеть и связывать контейнеры;
- параметры запуска живут в истории команд, а не в файле.

Compose решает это: сеть создаётся автоматически, сервисы обращаются друг к другу **по имени сервиса**, а наружу публикуется только nginx.

## 4.2. Файлы

[`docker-compose.yaml`](../docker-compose.yaml:1):

```yaml
services:
  campus:
    build: .
    image: campus-schedule:compose
    environment:
      CAMPUS_VERSION: "1.0"
    expose:
      - "8080"
    restart: unless-stopped
  proxy:
    image: nginx:alpine
    ports:
      - "127.0.0.1:8081:80"
    volumes:
      - ./nginx.conf:/etc/nginx/conf.d/default.conf:ro
    depends_on:
      - campus
    restart: unless-stopped
```

| Ключ | Смысл |
|---|---|
| `build: .` | собрать из [`Dockerfile`](../Dockerfile:1) в текущем каталоге; `image:` фиксирует имя и тег результата |
| `environment.CAMPUS_VERSION` | версия приложения; строки в кавычках обязательны, иначе YAML может прочитать `1.0` как число |
| `expose: "8080"` | порт **внутри** сети compose, наружу не публикуется — снаружи в campus попасть нельзя, только через proxy |
| `ports: "127.0.0.1:8081:80"` | единственная публикация: nginx на loopback, 8081 на хосте → 80 в контейнере |
| `volumes: ./nginx.conf:/etc/nginx/conf.d/default.conf:ro` | конфиг монтируется только для чтения; правка файла не требует пересборки образа |
| `depends_on` | порядок **запуска**, не готовности |

[`nginx.conf`](../nginx.conf:1):

```nginx
server {
  listen 80;
  server_name _;
  location / {
    proxy_pass http://campus:8080;
    proxy_http_version 1.1;
    proxy_set_header Host $host;
    proxy_set_header X-Real-IP $remote_addr;
    proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
    proxy_set_header X-Forwarded-Proto $scheme;
    proxy_connect_timeout 3s;
    proxy_read_timeout 30s;
  }
}
```

Ключевая строка — `proxy_pass http://campus:8080`. `campus` — это **DNS-имя контейнера** в сети compose: Docker поднимает встроенный DNS на `127.0.0.11`, и имя сервиса становится резолвимым адресом. Порт 8080 — тот, что слушает Kestrel (`ASPNETCORE_HTTP_PORTS=8080` из [`Dockerfile:9`](../Dockerfile:9)).

## 4.3. Проверка конфигурации до запуска

```bash
docker compose config
```

Compose нормализует YAML и показывает итоговый вид: имя проекта (по умолчанию — имя каталога, здесь `campusschedule`), сеть `campusschedule_default`, разрешённые пути к `nginx.conf`. Ошибку в отступах или неизвестный ключ команда покажет сразу — это дешевле, чем разбирать падение контейнера.

Проверка синтаксиса nginx без запуска всего проекта:

```bash
docker run --rm --network campusschedule_default \
  -v "$PWD/nginx.conf:/etc/nginx/conf.d/default.conf:ro" \
  nginx:alpine nginx -t
```

`--network` нужен, потому что `nginx -t` проверяет и резолв `upstream`: без сети с именем `campus` получите `host not found in upstream "campus"`. Если сеть ещё не создана, создайте её под этим именем один раз (`docker network create campusschedule_default`) или пропустите шаг — при запуске через `up` конфиг всё равно будет проверен.

## 4.4. Запуск

```bash
docker compose up --build -d
```

- `--build` пересобрать образ `campus` перед запуском. Без флага сгенерированный образ используется как есть — это частая причина «я поменял код, а ничего не изменилось».
- `-d` в фоне.

Ожидаемый вывод:

```text
 Network campusschedule_default Created
 Container campusschedule-campus-1 Started
 Container campusschedule-proxy-1 Started
```

Проверка состояния:

```bash
docker compose ps
```

```text
NAME                      IMAGE                     SERVICE   STATUS         PORTS
campusschedule-campus-1   campus-schedule:compose   campus    Up 7 seconds   8080/tcp
campusschedule-proxy-1    nginx:alpine              proxy     Up 7 seconds   127.0.0.1:8081->80/tcp
```

Обратите внимание: у `campus` порт показан как `8080/tcp` без `->` — он доступен только внутри сети. Наружу смотрит только `proxy`.

## 4.5. Проверка запросов через прокси

```bash
curl -fsS http://localhost:8081/api/info
echo
curl -fsS http://localhost:8081/api/schedule
echo
```

Ожидается тот же JSON, но `instance` — hostname контейнера `campus`. Цепочка запроса: `curl → 127.0.0.1:8081 → nginx:80 → campus:8080 → Kestrel`.

| Проверка | Команда | Ожидание |
|---|---|---|
| главная страница | `curl -fsS -o /dev/null -w "%{http_code}\n" http://localhost:8081/` | `200` |
| API | `curl -fsS http://localhost:8081/api/info` | JSON, `version: 1.0` |
| health | `curl -sS -o /dev/null -w "%{http_code}\n" http://localhost:8081/health` | `200` |
| отсутствующий путь | `curl -sS -o /dev/null -w "%{http_code}\n" http://localhost:8081/nope` | `404` |

Откройте <http://127.0.0.1:8081/> в браузере — работает то же приложение, но точка входа теперь nginx.

Убедимся, что прямой доступ к `campus` снаружи закрыт:

```bash
curl -sS --max-time 3 http://localhost:8080/api/info
```

Ожидается ошибка соединения: порт 8080 на хосте никем не опубликован (именно поэтому в [разделе 03](03-docker.md) контейнер нужно было останавливать перед этим).

## 4.6. Логи и отладка

```bash
docker compose logs -f
```

Флаг `-f` — поток в реальном времени, `Ctrl+C` его завершает, контейнеры продолжают работать. Логи обоих сервисов идут с префиксом имени:

```text
campus-1  | info: Microsoft.Hosting.Lifetime[14] Now listening on: http://[::]:8080
proxy-1   | 172.18.0.1 - - [23/Dec/2026:00:48:22 +0000] "GET /api/info HTTP/1.1" 200 138
```

Только один сервис:

```bash
docker compose logs --tail=50 campus
docker compose logs --tail=20 proxy
```

Проверка DNS-разрешения изнутри сети — полезно, когда nginx отдаёт `502`:

```bash
docker compose exec proxy getent hosts campus
docker compose exec proxy wget -qO- http://campus:8080/api/info
```

Первая команда должна вернуть IP контейнера `campus`. Вторая — JSON напрямую, минуя прокси-конфиг. Если вторая работает, а через 8081 нет — проблема в [`nginx.conf`](../nginx.conf:1).

## 4.7. Две типичные ловушки

**1. Первый запрос даёт `502 Bad Gateway`.** [`depends_on`](../docker-compose.yaml:1) без `condition` ждёт только *запуска* контейнера, а Kestrel стартует на секунду-две позже. Повторите запрос. Если нужна строгая гарантия — healthcheck:

```yaml
    healthcheck:
      test: ["CMD-SHELL", "exec 3<>/dev/tcp/127.0.0.1/8080"]
      interval: 3s
      retries: 10
```
и у `proxy`:
```yaml
    depends_on:
      campus:
        condition: service_healthy
```

`curl` в `mcr.microsoft.com/dotnet/aspnet:10.0` отсутствует, поэтому healthcheck использует bash-редирект на `/dev/tcp` — он есть в образе `app` и не требует дополнительных пакетов.

**2. `502` после `docker compose up -d --force-recreate campus`.** `proxy_pass http://campus:8080` резолвится **один раз при старте nginx**. Пересоздание `campus` меняет IP, nginx продолжает стучаться на старый. Варианты:

- простой: `docker compose restart proxy`;
- устойчивый — резолв на каждый запрос:

```nginx
  location / {
    resolver 127.0.0.11 valid=10s ipv6=off;
    set $upstream http://campus:8080;
    proxy_pass $upstream$request_uri;
  }
```

Комбинация `resolver` + переменная в `proxy_pass` заставляет nginx переразрешать имя. `127.0.0.11` — адрес встроенного DNS Docker; вне compose-сети он не работает.

## 4.8. Остановка

```bash
docker compose down
```

Удаляет контейнеры и сеть. Образы остаются — повторный `up` не требует пересборки.

| Команда | Что делает |
|---|---|
| `docker compose stop` | останавливает, контейнеры сохраняются (`docker compose ps -a` их покажет) |
| `docker compose start` | возвращает остановленные контейнеры |
| `docker compose restart proxy` | перезапуск только nginx |
| `docker compose down --rmi local` | дополнительно удаляет образы, собранные compose |
| `docker compose down -v` | удаляет именованные тома (здесь их нет, но команда безопасна) |

## 4.9. Compose как упрощённая модель Kubernetes

Полезно проговорить соответствие — оно напрямую ведёт к [разделу 05](05-kubernetes.md):

| Compose | Kubernetes |
|---|---|
| `services.campus` | Deployment `campus` + ReplicaSet + Pod |
| `image: campus-schedule:compose` | `spec.template.spec.containers[].image` |
| `expose: 8080` | `containerPort: 8080` |
| `ports: 127.0.0.1:8081:80` | `Service` типа `NodePort`/`LoadBalancer` либо `kubectl port-forward` |
| имя сервиса как DNS | Service `campus` + CoreDNS |
| `depends_on` | отсутствует; вместо него readinessProbe и контроллеры |
| ручной `compose up` | контроллер в цикле сверяет фактическое состояние с желаемым |

Разница принципиальная: Compose выполняет команду один раз, Kubernetes **непрерывно** поддерживает заявленное состояние. Поэтому остановленный контейнер в compose никто не вернёт, а удалённый Pod в кластере будет создан заново.

## 4.10. Если что-то пошло не так

| Симптом | Причина | Решение |
|---|---|---|
| `no configuration file provided` | команда не из корня проекта | перейти в каталог с [`docker-compose.yaml`](../docker-compose.yaml:1) |
| `yaml: line N: did not find expected key` | отступы табами или неверная вложенность | `docker compose config` покажет точную строку |
| `502 Bad Gateway` | campus не поднялся, либо изменился его IP | `docker compose logs campus`; `docker compose restart proxy` |
| `504 Gateway Time-out` | приложение не ответило за `proxy_read_timeout` | `docker compose logs campus`, проверить `curl` внутри сети |
| `nginx: [emerg] host not found in upstream "campus"` | proxy стартовал в сети без сервиса `campus` | поднимать через `docker compose up`, не отдельным `docker run` |
| `permission denied` на `nginx.conf` | SELinux (Fedora/RHEL) | добавить `:z` в монтирование: `./nginx.conf:/etc/nginx/conf.d/default.conf:ro,z` |
| Порт 8081 занят | другой процесс | изменить на `127.0.0.1:8082:80` в [`docker-compose.yaml`](../docker-compose.yaml:1) |
| Изменения в `Program.cs` не видны | запуск без `--build` | `docker compose up --build -d` |

Дальше — [05. Kubernetes: Deployment и Service](05-kubernetes.md).
