# CampusSchedule

**Kubernetes на практике. От первого контейнера до отказоустойчивого приложения**

Учебный веб-сервис расписания для студентов СГТУ. В 15 заданиях вы запустите приложение, распределите запросы между репликами, удалите один Pod и проверите, как вернуть рабочую версию после неудачного выпуска.

Telegram-канал Виктора Дзицкого · [@dzitskiy_dev](https://t.me/dzitskiy_dev)

[Начать практикум](docs/README.md) · [Установить инструменты](docs/01-install.md) · [Найти ошибку](docs/06-troubleshooting.md#sec-24) · [Команды PowerShell](docs/06-troubleshooting.md#sec-25) · [Самопроверка](docs/06-troubleshooting.md#sec-26)

## Запуск на компьютере

Для первого запуска нужны Git и .NET 10 SDK. Откройте PowerShell в папке, где хотите сохранить проект.

```powershell
git clone https://github.com/Dzitskiy/CampusSchedule.git
cd CampusSchedule
dotnet run --project src/CampusSchedule --no-launch-profile --urls http://localhost:5080
```

Откройте [расписание](http://localhost:5080/) и [сведения об экземпляре](http://localhost:5080/api/info). На странице четыре занятия, в JSON — версия 1.0 и имя компьютера. Остановите сервер сочетанием Ctrl+C.

## Запуск через Docker Compose

Из каталога проекта выполните команды при запущенном Docker Desktop в режиме Linux containers.

```powershell
docker compose up --build -d
docker compose ps
curl.exe http://127.0.0.1:8081/api/schedule
```

[Браузер](http://127.0.0.1:8081/) → Nginx на порту 8081 хоста → сервис campus на порту 8080. После проверки выполните `docker compose down`.

## Что меняется между версиями

| Версия | Что проверить | /health | /ready |
|---|---|---|---|
| 1.0 | Поле room в /api/schedule пустое | 200 | 200 |
| 2.0 | У занятий появились номера аудиторий | 200 | 200 |
| 3.0 | Намеренный сбой каталога аудиторий | 200 | 503 |

[Program.cs](src/CampusSchedule/Program.cs) возвращает учебные данные из памяти. [Веб-интерфейс](src/CampusSchedule/wwwroot/index.html) запрашивает расписание у API. Нажмите **Обновить**. Один запрос к `/api/schedule` возвращает расписание, версию, имя экземпляра, Site и признак наличия токена. Значение токена не передаётся. Страница сравнивает два последних успешных ответа и показывает, сменился ли экземпляр.

При `kubectl port-forward` соединение привязано к одному Pod. Для проверки распределения запросов используйте отдельные подключения через Service из задания 5. Повторный ответ той же реплики возможен. База данных не требуется.

## Как проверить конфигурацию

[appsettings.json](src/CampusSchedule/appsettings.json) задаёт начальные значения. Приложение при запуске читает поверх них `config/appsettings.json`, затем переменные окружения и аргументы командной строки. Файлы в образе при этом не меняются. Пересоздайте Pod после изменения конфигурации.

Проверьте `GET /api/config` в [задании 14](docs/07-deploy.md#sec-22) и [задании 15](docs/07-deploy.md#sec-23).

| Источник для образа 1.0 | version | site | tokenConfigured |
|---|---|---|---|
| Без дополнительных настроек | 1.0 | Local | false |
| ConfigMap, один ключ | 2.0 | Local | false |
| ConfigMap через envFrom | 2.0 | Environment | false |
| ConfigMap как JSON | 1.0 | File | false |
| Secret через переменную или файл | 1.0 | Local | true |

Токен поступает из `CAMPUS_API_TOKEN` или файла `/app/secrets/api-token`. В Git хранится только учебная заглушка. Не записывайте реальные секреты в JSON или манифесты.

## Готовые образы и автоматическая сборка

[GitHub Actions](https://github.com/Dzitskiy/CampusSchedule/actions/workflows/images.yml) собирает версии 1.0, 2.0 и 3.0 при изменении приложения, Dockerfile, .dockerignore или самого workflow в master. Перед публикацией проверяются версия, /health и /ready каждого контейнера. Для учебной версии 3.0 ожидается HTTP 503 на /ready.

Все три образа опубликованы и доступны анонимно. Платформа Linux/amd64. Проверьте загрузку:

```powershell
docker pull ghcr.io/dzitskiy/campus-schedule:1.0
docker pull ghcr.io/dzitskiy/campus-schedule:2.0
docker pull ghcr.io/dzitskiy/campus-schedule:3.0
```

[Публикация через Docker CLI и выбор реестра](docs/03-docker.md#sec-5)

## Какие файлы использовать

| Задача | Файлы |
|---|---|
| Собрать контейнер и запустить прокси | [Dockerfile](Dockerfile), [Compose](docker-compose.yaml), [Nginx](nginx.conf) |
| Выполнить задания 4–10 в campus | [k8s/core/practicum.yaml](k8s/core/practicum.yaml), [k8s/core/service.yaml](k8s/core/service.yaml), [k8s/core/client.yaml](k8s/core/client.yaml) |
| Выполнить задания 11–15 в campus-labs | [Каталог k8s](k8s) и [порядок применения](docs/07-deploy.md) |

Все манифесты уже используют опубликованный образ GHCR. Для собственного зеркала используйте копии манифестов с адресом вашего реестра. Работайте в отдельном учебном кластере. Файлы `k8s/alternatives/deployment.yaml` и `k8s/alternatives/rolling.yaml` описывают альтернативный вариант того же Deployment. Не применяйте их поверх практикума. Манифесты из `k8s` запускайте по одному, поскольку несколько примеров создают Pod с одинаковым именем.

## Все разделы практикума

### Подготовка стенда

- [1. Что вы сделаете на практикуме](docs/README.md#sec-1)
- [2. Установка инструментов на Windows](docs/01-install.md#sec-2)
- [3. Первый запуск проекта и Docker](docs/02-local-run.md#sec-3)
- [4. Docker Compose и Nginx](docs/04-compose.md#sec-4)
- [5. Готовые образы GHCR и публикация в Docker Hub](docs/03-docker.md#sec-5)
- [6. Включение Kubernetes и проверка kubectl](docs/05-kubernetes.md#sec-6)
- [7. Установка Kubernetes Dashboard](docs/05-kubernetes.md#sec-7)
- [8. Доступ к Dashboard и проверка стенда](docs/05-kubernetes.md#sec-8)

### От приложения до отката

- [Задание 1. Запуск CampusSchedule](docs/00-practicum.md#sec-9)
- [Задание 2. Один Docker-контейнер](docs/00-practicum.md#sec-10)
- [Задание 3. Docker Compose и Nginx](docs/00-practicum.md#sec-11)
- [Задание 4. Развёртывание в Kubernetes](docs/00-practicum.md#sec-12)
- [Задание 5. От одной реплики к трём](docs/00-practicum.md#sec-13)
- [Задание 6. Потеря одной реплики](docs/00-practicum.md#sec-14)
- [Задание 7. Выпуск версии 2.0](docs/00-practicum.md#sec-15)
- [Задание 8. Неудачный выпуск 3.0](docs/00-practicum.md#sec-16)
- [Задание 9. Откат к рабочей версии](docs/00-practicum.md#sec-17)
- [Задание 10. Сколько копий нужно?](docs/00-practicum.md#sec-18)

### Дополнительные задания

- [Задание 11. Отдельный Pod и проверки](docs/07-deploy.md#sec-19)
- [Задание 12. Deployment, NodePort и HPA](docs/07-deploy.md#sec-20)
- [Задание 13. Срок жизни данных](docs/07-deploy.md#sec-21)
- [Задание 14. Конфигурация через ConfigMap](docs/07-deploy.md#sec-22)
- [Задание 15. Secret как переменная и файл](docs/07-deploy.md#sec-23)

### Справочные материалы

- [Диагностика ошибок](docs/06-troubleshooting.md#sec-24)
- [Справочник команд PowerShell](docs/06-troubleshooting.md#sec-25)
- [Вопросы для самопроверки](docs/06-troubleshooting.md#sec-26)

---

Виктор Дзицкий · СГТУ · АО «Центр развития экономики»
