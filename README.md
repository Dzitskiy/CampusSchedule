# CampusSchedule
Мастер-класс Виктора Дзицкого для СГТУ. Пример расписания вымышленный. Сервис без БД, в каждой реплике один и тот же набор занятий.

## Документация

Полное пошаговое руководство — в каталоге [docs/](docs/README.md). Ручные команды, без автоматических скриптов и без kind: только dotnet, Docker, Docker Compose и kubectl.

| Раздел | Содержание |
|---|---|
| [docs/01-install.md](docs/01-install.md) | установка Docker Engine / Docker Desktop, Docker Compose и kubectl — Linux и Windows |
| [docs/02-local-run.md](docs/02-local-run.md) | локальный запуск приложения, версии 1.0 / 2.0 / 3.0 |
| [docs/03-docker.md](docs/03-docker.md) | разбор Dockerfile, сборка образа, docker run, остановка контейнера |
| [docs/04-compose.md](docs/04-compose.md) | docker-compose.yaml, nginx как reverse proxy, порт 8081, логи |
| [docs/05-kubernetes.md](docs/05-kubernetes.md) | Deployment, Service, масштабирование, пробы, RollingUpdate, откат |
| [docs/06-troubleshooting.md](docs/06-troubleshooting.md) | диагностика: симптом → проверка → действие |

Оглавление и карта портов: [docs/README.md](docs/README.md).

> Разделы ниже описывают исходный сценарий репетиции на `kind` с `demo.sh` и панелью на порту 9090. Он сохранён как есть. Вариант без скриптов и без `kind`, только с `kubectl` против готового кластера, — в каталоге [docs/](docs/README.md), начните с [docs/01-install.md](docs/01-install.md).

## Подготовка до эфира
Windows: используйте Ubuntu в WSL2 с интеграцией Docker Desktop, Linux-контейнеры. Все команды выполняйте в Bash из корня проекта. Понадобятся Docker, kind, kubectl, Python 3.10+, curl, для запуска вне контейнера — .NET 10 SDK. При первом запуске нужен интернет. Используйте отдельную машину или учебную среду. Оставьте свободными 5080, 8080 и 9090.

    bash demo.sh prepare
    export KUBECONFIG="$PWD/.campus-config"
    kubectl config current-context
    bash demo.sh check

Ожидаемый контекст kind-campus. Экспорт повторите в каждом новом терминале для ручных команд kubectl. Скрипт сам задаёт путь. Не публикуйте .campus-config, он содержит учётные данные. prepare собирает три образа, создаёт кластер campus с тремя рабочими узлами и Pod client. При повторной сборке под тем же тегом для чистой репетиции пересоздайте учебный кластер. check изменяет только учебное развёртывание, удаляет одну реплику, проверяет версии, отказ readiness и откат, затем возвращает одну реплику 1.0. При ошибке смотрите kubectl get pods и kubectl get events --sort-by=.metadata.creationTimestamp. Не запускайте check во время показа.

Если хотите начать с пустого списка приложений после проверки, выполните в учебном контексте kubectl delete deployment/campus service/campus. Клиент оставьте. Во время показа пропускайте создание namespace и загрузку образов, которые уже выполнены в prepare.

## Сценарий по слайдам

**6–15. Локальный запуск.** Выполните dotnet run --no-launch-profile --urls http://localhost:5080 и откройте http://localhost:5080/. Покажите /api/info. Из другого терминала:

    docker build -t campus-schedule:1.0 .
    docker run --rm -d --name campus -p 127.0.0.1:8080:8080 campus-schedule:1.0
    curl http://localhost:8080/api/info
    docker stop campus

Обновите страницу на 8080. На 5080 исходный процесс ещё работает. В этом варианте --rm удаляет остановленный контейнер. Если хотите показать его в docker ps -a, уберите --rm и удалите после показа командой docker rm campus.

**24–31. Первая реплика.** В терминале A выполните bash demo.sh start. Это применяет deployment.yaml и service.yaml. Покажите kubectl get deploy,rs,pods -o wide. В терминале B запустите bash demo.sh dashboard и откройте http://127.0.0.1:9090. В терминале C можно запустить kubectl port-forward service/campus 8080:80 для просмотра расписания. Остановите проброс через Ctrl+C перед удалением Pod. Для просмотра новой версии запустите его заново после обновления.

**32–38. Масштабирование.** Оставьте панель открытой. В отдельном окне запустите bash demo.sh watch. В терминале A выполняйте по одной команде:

    bash demo.sh scale
    bash demo.sh delete-one

Сначала дождитесь нескольких ответов от разных Pod. Спросите, какая реплика вернётся. Сравните имена до и после. Для текстового режима есть bash demo.sh traffic. Это отдельный поток, панель учитывает только собственные пробы.

**39–47. Обновление.** Сравните deployment.yaml и k8s/rolling.yaml. Второй файл сохраняет три реплики и добавляет проверки, minReadySeconds и стратегию обновления. Команды запускайте строго по порядку:

    bash demo.sh probes
    bash demo.sh v2
    bash demo.sh v3

В версии 2.0 проверьте /api/schedule или страницу расписания через новый проброс. После запуска 3.0 дождитесь появления четвёртого Pod и нескольких проверок. В норме три реплики 2.0 готовы, четвёртая не готова. У версии 3.0 /health отвечает 200, /ready возвращает 503. В Events найдите Readiness probe failed. В логах найдите invalid room catalogue.

    bash demo.sh diagnose
    bash demo.sh undo

Откат возвращает предыдущую ревизию шаблона Pod. Если меняли порядок, сначала проверьте kubectl rollout history deployment/campus. Для повторного показа с начала используйте bash demo.sh start. При изменении стратегии дождитесь завершения перехода.

## Что измеряет панель
Python на ноутбуке читает список Pod через kubectl, затем через kubectl exec запускает новый curl в Pod client. Запрос идёт по адресу http://campus/api/info через Service. Время в таблице измеряет curl внутри кластера. Сбои kubectl и транспорта учитываются отдельно от HTTP-кода строкой «Сбой пробы». Счётчики относятся ко всему сеансу, карточки показывают только текущие Pod. Перезапуск панели сбрасывает статистику. Данные о Pod и запросах снимаются последовательно. Между пробами возможны незамеченные ошибки. Это учебная демонстрация, а не нагрузочный тест. Панель привязана к loopback, использует локальные полномочия учебного кластера для exec. Не подключайте к рабочей инфраструктуре.

## Завершение
Закройте процессы через Ctrl+C. Можно сохранить кластер для повторения. Только если учебный кластер campus больше не нужен, удалите его вместе со всеми его данными:

    KUBECONFIG="$PWD/.campus-config" kind delete cluster --name campus
    unset KUBECONFIG

Образы останутся в локальном Docker. Для самостоятельной работы измените число реплик командой kubectl scale deployment campus --replicas=2 и сравните удаление одного Pod с уменьшением replicas до 1.
