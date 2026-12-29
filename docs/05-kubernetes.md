# Kubernetes

[Проект](../README.md) · [Все разделы](README.md)

<a id="sec-6"></a>

## 6. Включение Kubernetes и проверка kubectl

### Одноузловой кластер Docker Desktop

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

### Создайте отдельное пространство имён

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

### Подготовьте клиента для запросов

```powershell
kubectl apply -f k8s/core/client.yaml
kubectl wait --for=condition=Ready pod/client --timeout=120s
kubectl get pod client -o wide
kubectl exec client -- curl --version
```

Клиент должен остаться запущенным до конца занятия. Он нужен для проверки внутреннего маршрута через Service. Включение клиента в число реплик исключается меткой app=campus.

![Учебный пример вывода PowerShell](images/terminal-6.png)

Проверьте STATUS. Версия Kubernetes зависит от установки Docker Desktop.

[← 5. Готовые образы GHCR и публикация в Docker Hub](03-docker.md#sec-5) · [Оглавление](README.md) · [7. Установка Kubernetes Dashboard →](05-kubernetes.md#sec-7)

<a id="sec-7"></a>

## 7. Установка Kubernetes Dashboard

### Дополнительная настройка для локального кластера

Dashboard v2.7.0 — последняя стабильная версия с отдельным файлом recommended.yaml. Проект архивирован. Используйте панель только в локальном учебном кластере без реальных данных.

Панель необязательна. Если она не нужна, перейдите к пункту «Проверка стенда» в разделе 8.

### Проверьте контекст и установите Dashboard v2.7.0

Из корня проекта проверьте контекст и наличие пространства имён. Продолжайте только в docker-desktop. Если пространство уже существует, не заменяйте чужую установку.

```powershell
kubectl config current-context
kubectl get namespace kubernetes-dashboard
```

При первом запуске ожидается NotFound. Примените [локальную копию](../k8s/dashboard/recommended.yaml) [официального манифеста v2.7.0](https://raw.githubusercontent.com/kubernetes/dashboard/v2.7.0/aio/deploy/recommended.yaml) из репозитория.

```powershell
kubectl apply -f k8s/dashboard/recommended.yaml
kubectl -n kubernetes-dashboard rollout status deployment/kubernetes-dashboard --timeout=180s
kubectl -n kubernetes-dashboard get pods
kubectl -n kubernetes-dashboard get svc
```

Убедитесь, что Pod панели готов, а Service kubernetes-dashboard слушает порт 443. При тайм-ауте посмотрите события и адреса готовых экземпляров.

```powershell
kubectl -n kubernetes-dashboard get events --sort-by=.metadata.creationTimestamp
kubectl -n kubernetes-dashboard get endpointslices
```

Если панель не запустилась, продолжайте через kubectl. Установка Dashboard не требуется для запуска CampusSchedule.

[← 6. Включение Kubernetes и проверка kubectl](05-kubernetes.md#sec-6) · [Оглавление](README.md) · [8. Доступ к Dashboard и проверка стенда →](05-kubernetes.md#sec-8)

<a id="sec-8"></a>

## 8. Доступ к Dashboard и проверка стенда

### Учётная запись для просмотра

Примените два файла. ServiceAccount campus-viewer получает роль view только в campus через RoleBinding. Проверьте права на просмотр и удаление Pod.

```powershell
kubectl apply -f k8s/dashboard/create-service-account.yaml
kubectl apply -f k8s/dashboard/create-role-binding.yaml
kubectl -n campus auth can-i list pods --as=system:serviceaccount:campus:campus-viewer
kubectl -n campus auth can-i delete pods --as=system:serviceaccount:campus:campus-viewer
```

Ожидайте yes и no. Если удаление разрешено, остановитесь. В окне C запустите локальный прокси. Оставьте его открытым до конца работы с панелью.

```powershell
kubectl proxy
```

Откройте в браузере полный адрес с завершающим слешем.

<http://localhost:8001/api/v1/namespaces/kubernetes-dashboard/services/https:kubernetes-dashboard:/proxy/>

В окне A скопируйте токен командой ниже. Вставьте его в поле Token, войдите и очистите буфер обмена.

```powershell
kubectl -n campus create token campus-viewer --duration=2h | Set-Clipboard
```

Выберите campus. Если список недоступен, добавьте к адресу после последнего слеша #/workloads?namespace=campus. При ошибке 404 или 503 проверьте готовность Pod и EndpointSlice из раздела 7.

### Проверка стенда

Убедитесь, что активен docker-desktop, а в пространстве campus запущен client со статусом Ready. Если остались ресурсы от предыдущего запуска, обратитесь к заданию 10. Не удаляйте чужие объекты.

```powershell
kubectl config current-context
kubectl -n campus get pods
kubectl -n campus get deployment,service
```

Откройте вкладки PowerShell в папке проекта. В A вводите команды, в B наблюдайте за Pod, в C оставьте kubectl proxy, если он используется, в D запускайте проброс порта приложения.

![Вход в Dashboard](https://raw.githubusercontent.com/kubernetes/dashboard/master/docs/images/signin.png)

Экран входа Dashboard. Вставьте временный токен в поле Enter token и нажмите Sign in. Снимок из репозитория kubernetes/dashboard, docs/images/signin.png.

[← 7. Установка Kubernetes Dashboard](05-kubernetes.md#sec-7) · [Оглавление](README.md) · [Задание 1. Запуск CampusSchedule →](00-practicum.md#sec-9)

