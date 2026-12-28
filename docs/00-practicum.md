# CampusSchedule. Практикум для Windows

Выполните команды последовательно в PowerShell. Иллюстрации и форма отчёта доступны в пособии.

```powershell
wsl --install --no-distribution
wsl --update
wsl --status
```

Установите Docker Desktop для Windows c https://docs.docker.com/desktop/setup/install/windows-install/ . При запуске выберите движок WSL 2 и Linux containers. Дождитесь запуска Docker Engine. Дальше используйте обычный Windows PowerShell, без входа в Linux. На корпоративной машине используйте согласованный способ установки.

## Шаг 2. Установите .NET 10 SDK

Загрузите SDK для архитектуры ноутбука с https://dotnet.microsoft.com/download/dotnet/10.0 . Выберите именно SDK для Windows. После установки откройте новый PowerShell. Проверьте каждую строку отдельно.

```powershell
dotnet --list-sdks
docker version
docker info --format '{{.OSType}}'
docker compose version
kubectl version --client
curl.exe --version
```

Нужна строка 10.0.x, обе части Client и Server, тип linux, версия Compose и клиент kubectl. Если нет Server, запустите Docker Desktop. Если не найден kubectl, проверьте where.exe kubectl и установите клиент по инструкции https://kubernetes.io/docs/tasks/tools/install-kubectl-windows/

## Шаг 3. Получите проект из GitHub

Установите Git с https://git-scm.com/download/win и откройте PowerShell. Если C:\SGTU уже существует, пропустите создание каталога. Клонируйте в свободную папку. Для уже клонированной ветки sgtu-practicum используйте git status, затем git pull --ff-only при отсутствии локальных изменений.

```powershell
cd C:\SGTU\CampusSchedule
dir
dotnet restore
dotnet build --no-restore
```

Проверьте наличие Program.cs, CampusSchedule.csproj, Dockerfile, wwwroot и файлов YAML. При ошибке восстановления проверьте доступ к NuGet и вывод dotnet --info. Не переходите к контейнеру до успешной сборки.

## 3. Первый запуск проекта и Docker

## Проверка приложения на ноутбуке

В окне A откройте проект, в B разместите запросы. Запуск занимает терминал до нажатия Ctrl+C. При первом запуске убедитесь, что никто другой не слушает порт 5080.

```powershell
dotnet run --no-launch-profile --urls http://localhost:5080
```

Откройте http://localhost:5080/ в браузере. В окне B проверьте сервер напрямую.

```powershell
curl.exe -i http://localhost:5080/api/info
curl.exe -i http://localhost:5080/api/schedule
curl.exe -i http://localhost:5080/health
curl.exe -i http://localhost:5080/ready
```

Должны прийти четыре ответа 200. В поле instance указано имя компьютера. Поле time содержит метку UTC. В 1.0 поля room пустые. В A нажмите Ctrl+C.

## Сборка и запуск контейнера

Откройте Dockerfile. Первая стадия публикует проект в /out. Вторая получает готовую сборку, передаёт VERSION приложению через CAMPUS_VERSION и запускает процесс от пользователя app.

```powershell
docker build -t campus-schedule:1.0 .
docker run -d --name campus -p 127.0.0.1:8080:8080 campus-schedule:1.0
docker ps
docker logs campus
curl.exe -i http://127.0.0.1:8080/api/info
```

Точка в конце build означает каталог сборки. Левая часть пары 8080:8080 относится к ноутбуку, правая — к контейнеру. Имя экземпляра теперь соответствует контейнеру. Если сервер ещё не ответил, дождитесь Now listening on в журнале.

## Освободите имя контейнера

```powershell
docker stop campus
docker rm campus
docker image ls campus-schedule
```

Образ 1.0 остаётся локально. Если имя занято ещё до запуска, сначала проверьте docker ps -a и убедитесь, что это ваш остановленный учебный контейнер.

Код 200 и ответ ready подтверждают готовность приложения.

## 4. Docker Compose и Nginx

## Проверьте два файла в корне проекта

В docker-compose.yaml сервис campus собирается из текущего каталога. Сервис proxy публикует порт 8081 и монтирует конфигурацию Nginx только для чтения. Посмотрите содержимое перед запуском.

```powershell
Get-Content docker-compose.yaml
Get-Content nginx.conf
docker compose config
docker compose config --services
```

Ожидаются campus и proxy. В nginx.conf строка proxy_pass http://campus:8080; использует DNS-имя сервиса внутри сети Compose. Указывать localhost здесь нельзя, иначе Nginx будет обращаться к себе.

## Соберите и запустите оба сервиса

```powershell
docker compose pull proxy
docker compose up --build -d
docker compose ps
docker compose logs --tail=15
curl.exe -i http://127.0.0.1:8081/api/info
```

В браузере откройте http://127.0.0.1:8081/ и обновите расписание. В списке контейнеров найдите отображение 127.0.0.1:8081 → 80. У приложения нет опубликованного порта на хосте. Образ, собранный Compose, может иметь другое имя. Для Docker Hub используйте тег из раздела 3.

## Если вместо расписания отображается 502

Проверьте запуск ASP.NET Core. depends_on определяет порядок старта. Чтобы убедиться в готовности сервиса, дождитесь ответа API. Если после пересоздания приложения изменился его адрес, перезапустите proxy.

```powershell
docker compose logs --tail=30 campus
docker compose logs --tail=30 proxy
docker compose restart proxy
curl.exe -i http://127.0.0.1:8081/ready
```

## Завершите проверку

```powershell
docker compose down
docker compose ps
```

Проверьте, что список контейнеров проекта пуст. Образы понадобятся в задании 3.

Фрагмент списка сервисов. На ноутбуке опубликован только порт Nginx.

## 5. Публикация трёх версий в Docker Hub

## Подготовьте учебный репозиторий

Войдите на https://hub.docker.com/ и создайте отдельный публичный репозиторий campus-schedule в личном пространстве. Используйте только приложенный учебный пример без секретов и закрытого кода. Проверьте .dockerignore. Версия 3.0 намеренно неисправна, отметьте это в описании репозитория.

Во всех командах и в practicum.yaml замените YOURLOGIN на имя пространства Docker Hub строчными буквами. Например, для пользователя sgtudemo полный адрес будет sgtudemo/campus-schedule:1.0. Ниже YOURLOGIN служит меткой для замены. В манифесте оставлен специальный заполнитель, чтобы исключить случайную публикацию в чужой репозиторий.

## Соберите недостающие версии и войдите в реестр

```powershell
docker build --build-arg VERSION=2.0 -t campus-schedule:2.0 .
docker build --build-arg VERSION=3.0 -t campus-schedule:3.0 .
docker image ls campus-schedule
docker login
```

Завершите вход в браузере. Токены не включайте в отчёт. При сборке передайте VERSION, поскольку изменение тега само по себе не меняет версию приложения.

## Добавьте полные имена и отправьте образы

```powershell
docker tag campus-schedule:1.0 YOURLOGIN/campus-schedule:1.0
docker tag campus-schedule:2.0 YOURLOGIN/campus-schedule:2.0
docker tag campus-schedule:3.0 YOURLOGIN/campus-schedule:3.0
docker push YOURLOGIN/campus-schedule:1.0
docker push YOURLOGIN/campus-schedule:2.0
docker push YOURLOGIN/campus-schedule:3.0
```

Откройте вкладку Tags и найдите три версии. Для каждой операции push ожидается digest. При denied проверьте активную учётную запись и владельца репозитория. При приватном доступе кластеру потребуются отдельные права. Этот сценарий использует публичное чтение.

```powershell
notepad practicum.yaml
```

Измените только значение image, сохраните файл и проверьте результат.

```powershell
Select-String -Path practicum.yaml -Pattern 'image:'
```

## 6. Включение Kubernetes и проверка kubectl

## Одноузловой кластер Docker Desktop

В Docker Desktop откройте Kubernetes и выберите создание кластера. В версиях с прежним интерфейсом откройте Settings → Kubernetes → Enable Kubernetes. Выберите способ kubeadm, примените настройки и дождитесь готовности. В терминале запускать kubeadm не требуется. Если доступен только другой способ, используйте заранее предоставленный учебный кластер с доступом через kubectl. Не сбрасывайте чужой кластер.

kubectl управляет существующим API-сервером. Сам по себе клиент не создаёт кластер. Здесь Docker Desktop отвечает за запуск одной ноды. Все последующие действия с приложением выполняются через kubectl.

```powershell
kubectl config get-contexts
kubectl config use-context docker-desktop
kubectl config current-context
kubectl get nodes
kubectl version
```

Должны отображаться docker-desktop и один узел Ready. Запомните предыдущий контекст, если потребуется вернуться к нему. Не продолжайте при другом активном контексте. В этом сценарии имитируем потерю Pod, отказ физического узла не моделируем.

## Создайте отдельное пространство имён

```powershell
kubectl get namespace campus
```

Если ответ NotFound, выполните создание. Если пространство уже существует, убедитесь, что это ваш учебный стенд. Не выполняйте задания в пространстве другого проекта.

```powershell
kubectl create namespace campus
kubectl config set-context docker-desktop --namespace=campus
kubectl config view --minify -o jsonpath="{..namespace}"
kubectl get all
```

Пространство campus сохраняется в настройках контекста. Теперь kubectl использует его по умолчанию. Для Dashboard пространство указывайте отдельно.

## Подготовьте клиента для запросов

```powershell
kubectl apply -f client.yaml
kubectl wait --for=condition=Ready pod/client --timeout=120s
kubectl get pod client -o wide
kubectl exec client -- curl --version
```

Клиент должен остаться запущенным до конца занятия. Он нужен для проверки внутреннего маршрута через Service. Включение клиента в число реплик исключается меткой app=campus.

Проверьте STATUS. Версия Kubernetes зависит от установки Docker Desktop.

## 7. Установка Kubernetes Dashboard

## Дополнительная настройка для локального кластера

Проект Kubernetes Dashboard архивирован. Если вы не устанавливаете панель, используйте kubectl для проверки ресурсов. Перейдите к подразделу «Проверка стенда» в разделе 8. Если панель уже установлена, проверьте её сервис и настройте доступ.

Для установки Dashboard нужен Helm. Для управления CampusSchedule достаточно kubectl.

## Установите Helm и пакет Dashboard

Загрузите архив Helm для Windows с https://helm.sh/docs/intro/install/ и поместите helm.exe в каталог из PATH. Откройте новое окно PowerShell и проверьте контекст.

```powershell
kubectl config current-context
helm version
helm repo add kubernetes-dashboard https://kubernetes.github.io/dashboard/
helm repo update
helm search repo kubernetes-dashboard/kubernetes-dashboard
```

Проверьте, что пакет найден. В следующей команде перенос строки на странице визуальный. Скопируйте её целиком.

```powershell
helm upgrade --install kubernetes-dashboard kubernetes-dashboard/kubernetes-dashboard --namespace kubernetes-dashboard --create-namespace --wait --timeout 5m
kubectl -n kubernetes-dashboard get pods
kubectl -n kubernetes-dashboard get svc
```

Дождитесь готовности компонентов. Нужен сервис kubernetes-dashboard-kong-proxy с портом 443. Если он называется иначе, используйте имя из списка. При ошибке загрузки проверьте доступность репозитория, версии Kubernetes и события.

```powershell
kubectl -n kubernetes-dashboard get events --sort-by=.metadata.creationTimestamp
```

Устаревший пакет может не установиться на новой версии Kubernetes. Не меняйте права доступа и не сбрасывайте кластер ради панели. В этом случае используйте команды просмотра из раздела 12.

## 8. Доступ к Dashboard и проверка стенда

## Учётная запись для просмотра

Только при первой настройке создайте ServiceAccount и привязку роли view в campus. Имя ресурса после --serviceaccount включает пространство имён. Не назначайте cluster-admin.

```powershell
kubectl -n campus create serviceaccount campus-viewer
kubectl -n campus create rolebinding campus-read --clusterrole=view --serviceaccount=campus:campus-viewer
kubectl -n campus auth can-i list pods --as=system:serviceaccount:campus:campus-viewer
kubectl -n campus auth can-i delete pods --as=system:serviceaccount:campus:campus-viewer
```

Ожидайте yes, затем no. Если удаление разрешено, не используйте такую учётную запись. В отдельном окне C запустите локальный туннель и оставьте окно открытым.

```powershell
kubectl -n kubernetes-dashboard port-forward svc/kubernetes-dashboard-kong-proxy 8443:443
```

Откройте https://localhost:8443/ через локальный туннель. Скопируйте временный токен командой ниже и вставьте его в форму входа. Очистите буфер обмена. При истечении срока получите новый токен. Не включайте его в снимки экрана.

```powershell
kubectl -n campus create token campus-viewer --duration=2h | Set-Clipboard
```

Выберите campus. Если список пространств недоступен, откройте /#/workloads?namespace=campus на том же сервере. Для проверки Pod используйте kubectl get pods -n campus.

## Проверка стенда

Убедитесь, что активен docker-desktop, а в пространстве campus запущен client со статусом Ready. Если остались ресурсы от предыдущего запуска, обратитесь к разделу 18. Не удаляйте чужие объекты.

```powershell
kubectl config current-context
kubectl -n campus get pods
kubectl -n campus get deployment,service
```

Откройте вкладки PowerShell в папке проекта. В A вводите команды, в B наблюдайте за Pod, в C оставьте туннель Dashboard, если он используется, в D запускайте проброс порта приложения.

Экран входа Dashboard. Вставьте временный токен в поле Enter token и нажмите Sign in. Снимок из репозитория kubernetes/dashboard, docs/images/signin.png.

## 9. Задание 1. Запуск CampusSchedule

Цель. Определить, какой экземпляр сервиса вернул расписание.

## 1. Изучите исходный код

Откройте Program.cs, найдите CAMPUS_VERSION, Environment.MachineName и MapGet. Определите, откуда приложение получает расписание и как формирует ответ /api/info.

```powershell
cd C:\SGTU\CampusSchedule
dotnet run --no-launch-profile --urls http://localhost:5080
```

## 2. Проверьте два представления

Откройте http://localhost:5080/ и найдите четыре занятия. Проверьте, указаны ли аудитории. В окне B выполните два запроса.

```powershell
curl.exe -sS http://localhost:5080/api/info
curl.exe -sS http://localhost:5080/api/schedule
```

Пример ответа первого маршрута. Имя компьютера и метка времени на стенде будут другими.

```powershell
{"application":"CampusSchedule","version":"1.0",
 "instance":"LECTURE-PC","time":"2026-12-28T10:00:00+00:00"}
```

Запишите version и instance. Какое из этих полей изменится при запуске той же версии на другом компьютере?

## 3. Остановите процесс

В A нажмите Ctrl+C. Подтвердите, что HTTP-сервер остановлен.

```powershell
curl.exe --max-time 3 http://localhost:5080/api/info
```

Критерий успеха. До остановки пришёл JSON версии 1.0, после остановки соединение не установлено. Если ответ продолжает приходить, проверьте, нет ли второго процесса на этом порту.

В локальном ответе instance совпадает с именем компьютера.

## 10. Задание 2. Один Docker-контейнер

Цель. Проверить, что происходит с образом после остановки контейнера.

## 1. Соберите образ

```powershell
Get-Content Dockerfile
docker build -t campus-schedule:1.0 .
docker image ls campus-schedule
```

Найдите FROM, COPY, USER и ENTRYPOINT. Какие слои Docker повторно использовал из кеша?

## 2. Запустите контейнер

```powershell
docker run -d --name campus -p 127.0.0.1:8080:8080 campus-schedule:1.0
docker ps
docker logs campus
curl.exe -i http://127.0.0.1:8080/api/info
```

Откройте http://127.0.0.1:8080/ и сравните instance с идентификатором в docker ps и результатом задания 1. Запишите различия.

## 3. Остановите единственную копию

```powershell
docker stop campus
curl.exe --max-time 3 http://127.0.0.1:8080/api/info
docker ps -a --filter name=campus
docker image ls campus-schedule
docker rm campus
```

Ожидается ошибка соединения. До удаления у контейнера статус Exited, образ по-прежнему присутствует. Если браузер показывает старую страницу, отправьте новый запрос через curl.exe.

Самопроверка. Как убедиться, что после удаления контейнера образ можно использовать повторно?

Ожидаемая ошибка после остановки единственной копии приложения.

## 11. Задание 3. Docker Compose и Nginx

Цель. Проследить один HTTP-запрос через два контейнера.

## 1. Сопоставьте схему и конфигурацию

```powershell
Get-Content docker-compose.yaml
Get-Content nginx.conf
docker compose up -d
docker compose ps
```

Если код изменился, выполните docker compose up --build -d. Найдите опубликованный порт 8081 и имя campus в nginx.conf.

## 2. Свяжите запрос с журналом

В B перейдите в каталог проекта и начните наблюдение.

```powershell
cd C:\SGTU\CampusSchedule
docker compose logs -f --tail=3 proxy
```

В A отправьте запрос. В браузере откройте http://127.0.0.1:8081/ и нажмите «Обновить».

```powershell
curl.exe -i http://127.0.0.1:8081/api/info
curl.exe -i http://127.0.0.1:8081/api/schedule
```

В B найдите строки GET и код 200. Браузер обращается к порту 8081 ноутбука, Docker передаёт запрос на 80 в proxy, а Nginx обращается к campus на 8080.

Самопроверка. Как Nginx находит campus в сети Compose? Что изменится, если в proxy_pass указать localhost?

## 3. Освободите стенд

В B нажмите Ctrl+C. В A проверьте, продолжают ли работать оба сервиса. Затем удалите проект.

```powershell
docker compose ps
docker compose down
docker compose ps
```

Для отчёта запишите путь запроса от браузера до приложения с указанием всех трёх портов.

Сокращённый журнал Nginx. Найдите оба пути и коды ответа.

## 12. Задание 4. Развёртывание в Kubernetes

## 1. Проверьте контекст и клиента

Проверьте, что в A выбран docker-desktop и в campus запущен client. При необходимости вернитесь к разделу 6.

```powershell
kubectl config current-context
kubectl config view --minify -o jsonpath="{..namespace}"
kubectl get nodes
kubectl get pod client
```

## 2. Примените Deployment

В practicum.yaml найдите replicas: 1, метку app: campus, адрес своего образа и параметры двух проверок состояния.

```powershell
kubectl apply -f practicum.yaml
kubectl rollout status deployment/campus --timeout=120s
kubectl get deployment,rs,pods -o wide
```

Найдите Deployment campus, ReplicaSet с суффиксом и Pod с двумя суффиксами. Дождитесь READY 1/1. Если остался только client, проверьте сообщение apply и текущий namespace.

## 3. Создайте Service и проверьте DNS

```powershell
kubectl apply -f service.yaml
kubectl get svc campus
kubectl get endpointslices -l kubernetes.io/service-name=campus
kubectl exec client -- curl -sS http://campus/api/info
```

Сравните IP из EndpointSlice с адресом Pod и значение instance с его именем. В Dashboard найдите Deployment и Pod в campus или проверьте их через kubectl. Как Service определяет, каким Pod направлять запросы?

## 4. Откройте приложение в браузере

В D запустите проброс и откройте http://127.0.0.1:8080/ .

```powershell
kubectl port-forward service/campus 8080:80
```

Остановите проброс через Ctrl+C. Он выбирает один Pod и не подходит для проверки балансировки. Туннель панели на 8443 оставьте открытым. На 99–100 достаточно один раз подвести итоги.

Работают приложение и отдельный клиент. Только первая строка относится к Deployment.

## Dashboard • Как найти Pod и открыть журнал

На снимках официальной документации показан другой учебный кластер. На своём стенде выберите campus. Набор кнопок и наличие графиков зависят от версии, прав и доступности метрик.

1. Откройте Workloads → Pods. Найдите имя campus-… и сравните его с kubectl get pods. В этом примере показано пространство default.

2. Выберите Pod, откройте Logs и проверьте имя контейнера. Для задания 8 ищите invalid room catalogue в журнале версии 3.0.

Источник снимков — https://kubernetes.io/docs/tasks/access-application-cluster/web-ui-dashboard/

## 13. Задание 5. От одной реплики к трём

Цель. Увидеть, как несколько экземпляров отвечают по одному адресу.

## 1. Начните наблюдение до изменения

В B выполните команду и оставьте её работающей на время следующего опыта.

```powershell
kubectl get pods -l app=campus -o wide --watch
```

Запишите имя первого экземпляра и увеличьте число реплик до трёх.

```powershell
kubectl exec client -- curl -sS http://campus/api/info
kubectl scale deployment campus --replicas=3
kubectl rollout status deployment/campus --timeout=120s
kubectl get deployment campus
kubectl get pods -l app=campus -o wide
kubectl get endpointslices -l kubernetes.io/service-name=campus
```

## 2. Проверьте распределение запросов

В A выполните следующую строку 6–10 раз с помощью стрелки вверх и Enter. Каждый вызов создаёт новое соединение.

```powershell
kubectl exec client -- curl -sS http://campus/api/info
```

Найдите два разных значения instance и сопоставьте их с именами Pod. При повторных запросах имена могут повторяться. Строгого чередования нет.

Если пока виден один instance, проверьте три готовых Pod и адреса EndpointSlice. Повторите ещё несколько запросов. Не заменяйте этот опыт обновлением страницы через port-forward.

## 3. Проверьте результат

Ожидайте READY 3/3 и три готовых адреса в EndpointSlice. Сравните поле NODE у всех Pod. Почему три копии на одном узле не защищают от отказа всего узла?

Запишите, какой командой вы изменили число реплик. В этом задании автоматическое масштабирование не настроено.

Три готовых экземпляра. У двух новых Pod меньше возраст в колонке AGE.

## 14. Задание 6. Потеря одной реплики

Цель. Различить замену Pod и перезапуск контейнера.

## 1. Выберите один из трёх Pod

В B продолжает работать наблюдение. В A убедитесь, что все три экземпляра готовы. Скопируйте полное имя одного Pod приложения. Не выбирайте client.

```powershell
kubectl get deployment campus
kubectl get pods -l app=campus
```

В следующей строке замените POD_NAME на скопированное имя. Не вводите это слово буквально. Флаг --wait=false возвращает управление сразу после принятия запроса на удаление.

```powershell
kubectl delete pod POD_NAME --wait=false
```

## 2. Наблюдайте за заменой

В B найдите старый Pod в состоянии Terminating и новое имя. Краткие стадии Pending и ContainerCreating можно пропустить. В A отправьте несколько запросов.

```powershell
kubectl exec client -- curl -sS http://campus/api/info
kubectl get pods -l app=campus
kubectl get rs
kubectl get events --sort-by=.metadata.creationTimestamp
```

Если список событий длинный, найдите SuccessfulCreate. Проверьте состояние ещё раз после завершения удаления.

```powershell
kubectl get deployment campus
kubectl get pods -l app=campus -o wide
```

## 3. Объясните наблюдение

ReplicaSet восстанавливает заданное число экземпляров. Новый Pod имеет новое имя и собственный возраст. RESTARTS может оставаться нулевым. Сопоставьте это с отключением единственного контейнера в задании 2.

Критерий успеха. Старое имя исчезло, новое получило READY 1/1, Deployment вернулся к 3/3. Отдельные успешные запросы подтверждают доступность в моменты проверки. Они не доказывают отсутствие потерь за весь интервал.

Фрагмент наблюдения. Суффикс j4k2p сменился на f7g3m. У замены счётчик перезапусков равен нулю.

## 15. Задание 7. Выпуск версии 2.0

Проверьте параметры Deployment. Имя объекта и контейнера — campus. Используйте адрес своего образа из Docker Hub с тегом 2.0. В манифесте настроены readinessProbe и livenessProbe.

## 1. Зафиксируйте исходное состояние

```powershell
kubectl get deployment campus
kubectl rollout history deployment/campus
kubectl exec client -- curl -sS http://campus/api/schedule
Get-Content practicum.yaml
```

Убедитесь в 3/3 и room: null. Изучите настройки. maxUnavailable равен 0, поэтому во время планового обновления нужны три доступные реплики. maxSurge равен 1 и допускает одну дополнительную реплику при замене. minReadySeconds равен 5, поэтому новый экземпляр должен пять секунд оставаться готовым, прежде чем считаться доступным.

## 2. Выполните обновление

В B оставьте watch. В A замените YOURLOGIN на свой логин и выполните строку целиком. Не применяйте повторно исходный practicum.yaml, иначе вернутся одна реплика и версия 1.0.

```powershell
kubectl set image deployment/campus campus=YOURLOGIN/campus-schedule:2.0
kubectl get rs
kubectl exec client -- curl -sS http://campus/api/info
kubectl rollout status deployment/campus --timeout=120s
```

Во время перехода запрос может попасть на старую или новую версию. После успешного завершения проверьте функциональность.

```powershell
kubectl get pods -l app=campus
kubectl exec client -- curl -sS http://campus/api/schedule
kubectl rollout history deployment/campus
```

Найдите заполненные аудитории, например Б-204. Запишите номер последней успешной ревизии для отката. При желании откройте в D kubectl port-forward service/campus 8080:80 и обновите страницу localhost:8080. Завершите проброс Ctrl+C.

Критерий успеха. Все три Pod готовы, API сообщает 2.0, расписание содержит аудитории. Только после этого переходите к выпуску 3.0.

Последняя строка подтверждает завершение обновления. Проверьте аудитории через API.

## 16. Задание 8. Неудачный выпуск 3.0

Сравните работоспособность процесса и готовность принимать запросы. В версии 3.0 маршрут /ready намеренно возвращает ошибку. Определите, куда Service направляет запросы клиентов.

## 1. Измените образ и ограничьте ожидание

```powershell
kubectl set image deployment/campus campus=YOURLOGIN/campus-schedule:3.0
kubectl rollout status deployment/campus --timeout=20s
kubectl get pods -l app=campus -L pod-template-hash
kubectl get rs
```

Ожидается тайм-аут команды ожидания. Обновление продолжает существовать. Найдите новый Pod с READY 0/1 и STATUS Running. У трёх старых Pod должно быть 1/1. Если видите ImagePullBackOff, сначала решите проблему загрузки. Это другой вид ошибки.

## 2. Найдите причину

Скопируйте имя неготового Pod вместо BAD_POD. В describe убедитесь, что поле Image заканчивается на :3.0.

```powershell
kubectl describe pod BAD_POD
kubectl logs BAD_POD --tail=30
kubectl exec client -- curl -sS http://campus/api/info
```

Ожидайте Readiness probe failed и 503 в Events. В логах найдите invalid room catalogue. Service по-прежнему возвращает 2.0. Обычный запрос через Service не проверяет неготовую версию.

## 3. Напрямую сравните две проверки

В D запустите туннель к тому же Pod. В A выполните два запроса.

```powershell
kubectl port-forward pod/BAD_POD 8082:8080
```

```powershell
curl.exe -i http://127.0.0.1:8082/health
curl.exe -i http://127.0.0.1:8082/ready
```

Первый ответ 200, второй 503. В D нажмите Ctrl+C. Процесс жив, но Pod не получает обычный трафик. Kubernetes не откатывает этот Deployment автоматически. Оставьте состояние для следующего опыта.

Последний Pod запущен, но не готов. Скопируйте его имя из своего терминала вместо BAD_POD.

## 17. Задание 9. Откат к рабочей версии

Цель. Подтвердить восстановление по версии, данным расписания и состоянию всех экземпляров.

## 1. Посмотрите историю перед откатом

```powershell
kubectl rollout history deployment/campus
kubectl get deployment campus -o wide
```

В обычном сценарии последним изменением образа была попытка выпуска 3.0, а предыдущей успешной ревизией была 2.0. Номер ревизии и номер версии приложения могут различаться. CHANGE-CAUSE может быть пустым.

## 2. Выберите один способ возврата

Если вы последовательно выпустили версии 1.0, 2.0 и 3.0, выполните следующие команды.

```powershell
kubectl rollout undo deployment/campus
kubectl rollout status deployment/campus --timeout=120s
```

Если между выпусками были дополнительные изменения, вместо предыдущего блока используйте записанную в задании 7 ревизию. Замените N числом. До undo проверьте, что выбранная ревизия действительно содержит образ 2.0. Не выполняйте оба отката подряд.

```powershell
kubectl rollout history deployment/campus --revision=N
kubectl rollout undo deployment/campus --to-revision=N
kubectl rollout status deployment/campus --timeout=120s
```

## 3. Проверьте пользовательский результат

```powershell
kubectl get deployment campus -o wide
kubectl get pods -l app=campus
kubectl exec client -- curl -sS http://campus/api/schedule
kubectl rollout history deployment/campus
```

Ожидайте READY 3/3, образ 2.0 и заполненные аудитории. После завершения удаления не должно остаться активного Pod 3.0. Откат создаёт запись в истории. Он возвращает шаблон Pod и не отменяет внешние изменения базы данных.

Самопроверка. Какие три признака подтверждают возврат именно к версии 2.0? Запишите тег образа, значение version и пример поля room.

Первая команда запрашивает откат. Вторая позволяет дождаться его завершения.

## 18. Задание 10. Сколько копий нужно?

Предскажите результат уменьшения числа реплик до одной. Чем этот опыт отличается от удаления отдельного Pod в задании 6? Проверьте свой прогноз.

## 1. Измените желаемое состояние

```powershell
kubectl scale deployment campus --replicas=1
kubectl rollout status deployment/campus --timeout=90s
kubectl get pods -l app=campus
kubectl get deployment campus
```

Дождитесь завершения Terminating. Осталась одна готовая копия. Система не создаёт ещё две, поскольку изменилось само требование. Для сравнения вернитесь к трём.

```powershell
kubectl scale deployment campus --replicas=3
kubectl rollout status deployment/campus --timeout=120s
kubectl exec client -- curl -sS http://campus/api/info
```

## 2. Сравните учебную и рабочую среды

В практикуме вы обращались к Service через client и использовали port-forward. Внешняя точка входа и постоянное хранилище не настроены. Что потребуется добавить, чтобы выдать доступ студентам и сохранять изменения расписания?

## 3. Освободите ресурсы

Сохраните результаты для отчёта. Остановите watch и пробросы портов через Ctrl+C. Проверьте контекст docker-desktop и удалите только своё учебное приложение.

```powershell
kubectl config current-context
kubectl -n campus delete deployment/campus service/campus --ignore-not-found
kubectl -n campus get pods
```

Если стенд больше не нужен, дополнительно удалите только свои учебные ресурсы. Удаление панели допустимо, только если вы установили её специально для этого занятия.

```powershell
kubectl -n campus delete pod client
kubectl -n campus delete rolebinding campus-read
kubectl -n campus delete serviceaccount campus-viewer
kubectl config set-context docker-desktop --namespace=default
helm uninstall kubernetes-dashboard -n kubernetes-dashboard
```

При необходимости верните прежний контекст командой kubectl config use-context ИМЯ. Публичные теги Docker Hub сохраняются до удаления владельцем.

Одна из одной запрошенных реплик готова. После возврата к трём ожидайте 3/3.