# Задания 1–10

[Проект](../README.md) · [Все разделы](README.md)

<a id="sec-9"></a>

## Задание 1. Запуск CampusSchedule

Цель. Определить, какой экземпляр сервиса вернул расписание.

### Изучите исходный код

В src/CampusSchedule/appsettings.json найдите CAMPUS_VERSION и Campus.Site. В Program.cs проследите, как приложение читает настройки и формирует /api/info и /api/config.

```powershell
cd C:\SGTU\CampusSchedule
dotnet run --project src/CampusSchedule --no-launch-profile --urls http://localhost:5080
```

### Проверьте два представления

Откройте http://localhost:5080/ и найдите четыре занятия. Проверьте, указаны ли аудитории. В окне B выполните два запроса.

```powershell
curl.exe -sS http://localhost:5080/api/info
curl.exe -sS http://localhost:5080/api/schedule
curl.exe -sS http://localhost:5080/api/config
```

Пример ответа первого маршрута. Имя компьютера и метка времени на стенде будут другими.

```json
{"application":"CampusSchedule","version":"1.0",
 "instance":"LECTURE-PC","time":"2026-12-28T10:00:00+00:00"}
```

Сравните version и instance. Без дополнительных настроек /api/config вернёт version «1.0», site «Local» и tokenConfigured false.

### Остановите процесс

В A нажмите Ctrl+C. Подтвердите, что HTTP-сервер остановлен.

```powershell
curl.exe --max-time 3 http://localhost:5080/api/info
```

Критерий успеха. До остановки пришёл JSON версии 1.0, после остановки соединение не установлено. Если ответ продолжает приходить, проверьте, нет ли второго процесса на этом порту.

![Учебный пример вывода PowerShell](images/terminal-9.png)

В локальном ответе instance совпадает с именем компьютера.

[← 8. Доступ к Dashboard и проверка стенда](05-kubernetes.md#sec-8) · [Оглавление](README.md) · [Задание 2. Один Docker-контейнер →](00-practicum.md#sec-10)

<a id="sec-10"></a>

## Задание 2. Один Docker-контейнер

Цель. Проверить, что происходит с образом после остановки контейнера.

### Соберите образ

```powershell
Get-Content Dockerfile
docker build -t campus-schedule:1.0 .
docker image ls campus-schedule
```

Найдите FROM, COPY, USER и ENTRYPOINT. Какие слои Docker повторно использовал из кеша?

### Запустите контейнер

```powershell
docker run -d --name campus -p 127.0.0.1:8080:8080 campus-schedule:1.0
docker ps
docker logs campus
curl.exe --fail --retry 15 --retry-all-errors --retry-delay 1 http://127.0.0.1:8080/ready
curl.exe -i http://127.0.0.1:8080/api/info
```

Откройте http://127.0.0.1:8080/ и сравните instance с идентификатором в docker ps и результатом задания 1. Запишите различия.

### Остановите единственную копию

```powershell
docker stop campus
curl.exe --max-time 3 http://127.0.0.1:8080/api/info
docker ps -a --filter name=campus
docker image ls campus-schedule
docker rm campus
```

Ожидается ошибка соединения. До удаления у контейнера статус Exited, образ по-прежнему присутствует. Если браузер показывает старую страницу, отправьте новый запрос через curl.exe.

Самопроверка. Как убедиться, что после удаления контейнера образ можно использовать повторно?

![Учебный пример вывода PowerShell](images/terminal-10.png)

Ожидаемая ошибка после остановки единственной копии приложения.

[← Задание 1. Запуск CampusSchedule](00-practicum.md#sec-9) · [Оглавление](README.md) · [Задание 3. Docker Compose и Nginx →](00-practicum.md#sec-11)

<a id="sec-11"></a>

## Задание 3. Docker Compose и Nginx

Цель. Проследить один HTTP-запрос через два контейнера.

### Сопоставьте схему и конфигурацию

```powershell
Get-Content docker-compose.yaml
Get-Content nginx.conf
docker compose up -d
docker compose ps
```

Если код изменился, выполните docker compose up --build -d. Найдите опубликованный порт 8081 и имя campus в nginx.conf.

### Свяжите запрос с журналом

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

### Освободите стенд

В B нажмите Ctrl+C. В A проверьте, продолжают ли работать оба сервиса. Затем удалите проект.

```powershell
docker compose ps
docker compose down
docker compose ps
```

Проследите путь запроса от браузера до приложения. Какую роль играет каждый из трёх портов?

![Учебный пример вывода PowerShell](images/terminal-11.png)

Сокращённый журнал Nginx. Найдите оба пути и коды ответа.

[← Задание 2. Один Docker-контейнер](00-practicum.md#sec-10) · [Оглавление](README.md) · [Задание 4. Развёртывание в Kubernetes →](00-practicum.md#sec-12)

<a id="sec-12"></a>

## Задание 4. Развёртывание в Kubernetes

### Проверьте контекст и клиента

Проверьте, что в A выбран docker-desktop и в campus запущен client. При необходимости вернитесь к разделу 6.

```powershell
kubectl config current-context
kubectl config view --minify -o jsonpath="{..namespace}"
kubectl get nodes
kubectl get pod client
```

### Примените Deployment

В k8s/core/practicum.yaml найдите replicas: 1, метку app: campus, адрес образа в GHCR и параметры двух проверок состояния.

```powershell
kubectl apply -f k8s/core/practicum.yaml
kubectl rollout status deployment/campus --timeout=120s
kubectl get deployment,rs,pods -o wide
```

Найдите Deployment campus, ReplicaSet с суффиксом и Pod с двумя суффиксами. Дождитесь READY 1/1. Если остался только client, проверьте сообщение apply и текущий namespace.

### Создайте Service и проверьте DNS

```powershell
kubectl apply -f k8s/core/service.yaml
kubectl get svc campus
kubectl get endpointslices -l kubernetes.io/service-name=campus
kubectl exec client -- curl -sS http://campus/api/info
```

Сравните IP из EndpointSlice с адресом Pod и значение instance с его именем. В Dashboard найдите Deployment и Pod в campus или проверьте их через kubectl. Как Service определяет, каким Pod направлять запросы?

### Откройте приложение в браузере

В D запустите проброс и откройте http://127.0.0.1:8080/ .

```powershell
kubectl port-forward service/campus 8080:80
```

Остановите проброс приложения сочетанием Ctrl+C. Он выбирает один Pod и не подходит для проверки балансировки. Если используете Dashboard, оставьте kubectl proxy в окне C.

![Учебный пример вывода PowerShell](images/terminal-12.png)

Работают приложение и отдельный клиент. Только первая строка относится к Deployment.

### Dashboard • Как найти Pod и открыть журнал

На снимках официальной документации показан другой учебный кластер. На своём стенде выберите campus. Набор кнопок и наличие графиков зависят от версии, прав и доступности метрик.

![Список Pod](https://kubernetes.io/images/docs/ui-dashboard.png)

1. Откройте Workloads → Pods. Найдите имя campus-… и сравните его с kubectl get pods. В этом примере показано пространство default.

![Журнал контейнера](https://kubernetes.io/images/docs/ui-dashboard-logs-view.png)

2. Выберите Pod, откройте Logs и проверьте имя контейнера. Для задания 8 ищите invalid room catalogue в журнале версии 3.0.

Источник снимков — https://kubernetes.io/docs/tasks/access-application-cluster/web-ui-dashboard/

[← Задание 3. Docker Compose и Nginx](00-practicum.md#sec-11) · [Оглавление](README.md) · [Задание 5. От одной реплики к трём →](00-practicum.md#sec-13)

<a id="sec-13"></a>

## Задание 5. От одной реплики к трём

Цель. Увидеть, как несколько экземпляров отвечают по одному адресу.

### Начните наблюдение до изменения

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

### Проверьте распределение запросов

В A выполните следующую строку 6–10 раз с помощью стрелки вверх и Enter. Каждый вызов создаёт новое соединение.

```powershell
kubectl exec client -- curl -sS http://campus/api/info
```

Найдите два разных значения instance и сопоставьте их с именами Pod. При повторных запросах имена могут повторяться. Строгого чередования нет.

Если пока виден один instance, проверьте три готовых Pod и адреса EndpointSlice. Повторите ещё несколько запросов. Не заменяйте этот опыт обновлением страницы через port-forward.

### Проверьте результат

Ожидайте READY 3/3 и три готовых адреса в EndpointSlice. Сравните поле NODE у всех Pod. Почему три копии на одном узле не защищают от отказа всего узла?

Запишите, какой командой вы изменили число реплик. В этом задании автоматическое масштабирование не настроено.

![Учебный пример вывода PowerShell](images/terminal-13.png)

Три готовых экземпляра. У двух новых Pod меньше возраст в колонке AGE.

[← Задание 4. Развёртывание в Kubernetes](00-practicum.md#sec-12) · [Оглавление](README.md) · [Задание 6. Потеря одной реплики →](00-practicum.md#sec-14)

<a id="sec-14"></a>

## Задание 6. Потеря одной реплики

Цель. Различить замену Pod и перезапуск контейнера.

### Выберите один из трёх Pod

В B продолжает работать наблюдение. В A убедитесь, что все три экземпляра готовы. Скопируйте полное имя одного Pod приложения. Не выбирайте client.

```powershell
kubectl get deployment campus
kubectl get pods -l app=campus
```

В следующей строке замените POD_NAME на скопированное имя. Не вводите это слово буквально. Флаг --wait=false возвращает управление сразу после принятия запроса на удаление.

```powershell
kubectl delete pod POD_NAME --wait=false
```

### Наблюдайте за заменой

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

### Объясните наблюдение

ReplicaSet восстанавливает заданное число экземпляров. Новый Pod имеет новое имя и собственный возраст. RESTARTS может оставаться нулевым. Сопоставьте это с отключением единственного контейнера в задании 2.

Критерий успеха. Старое имя исчезло, новое получило READY 1/1, Deployment вернулся к 3/3. Отдельные успешные запросы подтверждают доступность в моменты проверки. Они не доказывают отсутствие потерь за весь интервал.

![Учебный пример вывода PowerShell](images/terminal-14.png)

Фрагмент наблюдения. Суффикс j4k2p сменился на f7g3m. У замены счётчик перезапусков равен нулю.

[← Задание 5. От одной реплики к трём](00-practicum.md#sec-13) · [Оглавление](README.md) · [Задание 7. Выпуск версии 2.0 →](00-practicum.md#sec-15)

<a id="sec-15"></a>

## Задание 7. Выпуск версии 2.0

Проверьте Deployment и имя контейнера campus. Используйте опубликованный образ GHCR с тегом 2.0. В манифесте настроены readinessProbe и livenessProbe.

### Зафиксируйте исходное состояние

```powershell
kubectl get deployment campus
kubectl rollout history deployment/campus
kubectl exec client -- curl -sS http://campus/api/schedule
Get-Content k8s/core/practicum.yaml
```

Убедитесь в 3/3 и room: null. Изучите настройки. maxUnavailable равен 0, поэтому во время планового обновления нужны три доступные реплики. maxSurge равен 1 и допускает одну дополнительную реплику при замене. minReadySeconds равен 5, поэтому новый экземпляр должен пять секунд оставаться готовым, прежде чем считаться доступным.

### Выполните обновление

В B оставьте watch. В A выполните команду с образом GHCR. Не применяйте повторно исходный k8s/core/practicum.yaml, иначе вернутся одна реплика и версия 1.0.

```powershell
kubectl set image deployment/campus campus=ghcr.io/dzitskiy/campus-schedule:2.0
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

![Учебный пример вывода PowerShell](images/terminal-15.png)

Последняя строка подтверждает завершение обновления. Проверьте аудитории через API.

[← Задание 6. Потеря одной реплики](00-practicum.md#sec-14) · [Оглавление](README.md) · [Задание 8. Неудачный выпуск 3.0 →](00-practicum.md#sec-16)

<a id="sec-16"></a>

## Задание 8. Неудачный выпуск 3.0

Сравните работоспособность процесса и готовность принимать запросы. В версии 3.0 маршрут /ready намеренно возвращает ошибку. Определите, куда Service направляет запросы клиентов.

### Измените образ и ограничьте ожидание

```powershell
kubectl set image deployment/campus campus=ghcr.io/dzitskiy/campus-schedule:3.0
kubectl rollout status deployment/campus --timeout=20s
kubectl get pods -l app=campus -L pod-template-hash
kubectl get rs
```

Ожидается тайм-аут команды ожидания. Обновление продолжает существовать. Найдите новый Pod с READY 0/1 и STATUS Running. У трёх старых Pod должно быть 1/1. Если видите ImagePullBackOff, сначала решите проблему загрузки. Это другой вид ошибки.

### Найдите причину

Скопируйте имя неготового Pod вместо BAD_POD. В describe убедитесь, что поле Image заканчивается на :3.0.

```powershell
kubectl describe pod BAD_POD
kubectl logs BAD_POD --tail=30
kubectl exec client -- curl -sS http://campus/api/info
```

Ожидайте Readiness probe failed и 503 в Events. В логах найдите invalid room catalogue. Service по-прежнему возвращает 2.0. Обычный запрос через Service не проверяет неготовую версию.

### Напрямую сравните две проверки

В D запустите туннель к тому же Pod. В A выполните два запроса.

```powershell
kubectl port-forward pod/BAD_POD 8082:8080
```

```powershell
curl.exe -i http://127.0.0.1:8082/health
curl.exe -i http://127.0.0.1:8082/ready
```

Первый ответ 200, второй 503. В D нажмите Ctrl+C. Процесс жив, но Pod не получает обычный трафик. Kubernetes не откатывает этот Deployment автоматически. Оставьте состояние для следующего опыта.

![Учебный пример вывода PowerShell](images/terminal-16.png)

Последний Pod запущен, но не готов. Скопируйте его имя из своего терминала вместо BAD_POD.

[← Задание 7. Выпуск версии 2.0](00-practicum.md#sec-15) · [Оглавление](README.md) · [Задание 9. Откат к рабочей версии →](00-practicum.md#sec-17)

<a id="sec-17"></a>

## Задание 9. Откат к рабочей версии

Цель. Подтвердить восстановление по версии, данным расписания и состоянию всех экземпляров.

### Посмотрите историю перед откатом

```powershell
kubectl rollout history deployment/campus
kubectl get deployment campus -o wide
```

В обычном сценарии последним изменением образа была попытка выпуска 3.0, а предыдущей успешной ревизией была 2.0. Номер ревизии и номер версии приложения могут различаться. CHANGE-CAUSE может быть пустым.

### Выберите один способ возврата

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

### Проверьте пользовательский результат

```powershell
kubectl get deployment campus -o wide
kubectl get pods -l app=campus
kubectl exec client -- curl -sS http://campus/api/schedule
kubectl rollout history deployment/campus
```

Ожидайте READY 3/3, образ 2.0 и заполненные аудитории. После завершения удаления не должно остаться активного Pod 3.0. Откат создаёт запись в истории. Он возвращает шаблон Pod и не отменяет внешние изменения базы данных.

Самопроверка. Какие три признака подтверждают возврат именно к версии 2.0? Запишите тег образа, значение version и пример поля room.

![Учебный пример вывода PowerShell](images/terminal-17.png)

Первая команда запрашивает откат. Вторая позволяет дождаться его завершения.

[← Задание 8. Неудачный выпуск 3.0](00-practicum.md#sec-16) · [Оглавление](README.md) · [Задание 10. Сколько копий нужно? →](00-practicum.md#sec-18)

<a id="sec-18"></a>

## Задание 10. Сколько копий нужно?

Предскажите результат уменьшения числа реплик до одной. Чем этот опыт отличается от удаления отдельного Pod в задании 6? Проверьте свой прогноз.

### Измените желаемое состояние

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

### Сравните учебную и рабочую среды

В практикуме вы обращались к Service через client и использовали port-forward. Внешняя точка входа и постоянное хранилище не настроены. Что потребуется добавить, чтобы выдать доступ студентам и сохранять изменения расписания?

### Освободите ресурсы

Остановите watch и пробросы портов через Ctrl+C. Проверьте контекст docker-desktop и удалите только своё учебное приложение.

```powershell
kubectl config current-context
kubectl -n campus delete deployment/campus service/campus --ignore-not-found
kubectl -n campus get pods
```

Завершите kubectl proxy сочетанием Ctrl+C. Последние три команды выполняйте только для своей установки из разделов 7–8. Последняя удалит пространство kubernetes-dashboard со всем содержимым и общекластерные ресурсы панели. Сначала убедитесь, что они не используются другими.

```powershell
kubectl -n campus delete pod client
kubectl config set-context docker-desktop --namespace=default
kubectl delete -f k8s/dashboard/create-role-binding.yaml --ignore-not-found
kubectl delete -f k8s/dashboard/create-service-account.yaml --ignore-not-found
kubectl delete -f k8s/dashboard/recommended.yaml --ignore-not-found
```

При необходимости верните прежний контекст командой kubectl config use-context ИМЯ. Образы остаются в реестре.

![Учебный пример вывода PowerShell](images/terminal-18.png)

Одна из одной запрошенных реплик готова. После возврата к трём ожидайте 3/3.

[← Задание 9. Откат к рабочей версии](00-practicum.md#sec-17) · [Оглавление](README.md) · [Задание 11. Отдельный Pod и проверки →](07-deploy.md#sec-19)

