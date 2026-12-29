# Манифесты Kubernetes

[Проект](../README.md) · [Все разделы](README.md)

<a id="sec-19"></a>

## Задание 11. Отдельный Pod и проверки

Все дополнительные задания выполняйте из корня проекта в PowerShell. Нужен docker-desktop. Основные объекты campus можно оставить или удалить по заданию 10. Здесь используйте отдельное пространство campus-labs. При первом запуске создайте его, затем указывайте -n campus-labs в каждой команде.

```powershell
kubectl config current-context
kubectl create namespace campus-labs
kubectl -n campus-labs get all
```

Все примеры используют публичный образ ghcr.io/dzitskiy/campus-schedule:1.0. При ImagePullBackOff проверьте сеть, доступность GHCR и события Pod. Не применяйте весь каталог k8s разом.

### Как отличить Pod от Deployment

```powershell
kubectl -n campus-labs apply -f k8s/pods/pod.yml
kubectl -n campus-labs wait --for=condition=Ready pod/campus-schedule --timeout=90s
kubectl -n campus-labs get pods
kubectl -n campus-labs delete pod campus-schedule
kubectl -n campus-labs get pods
```

Ожидается пустой список. Кто создавал замену в задании 6?

### HTTP и exec

Применяйте варианты по одному. В каждом случае дождитесь готовности и найдите в describe строки Liveness и Readiness. Если Pod не готов, изучите Events до удаления.

```powershell
kubectl -n campus-labs apply -f k8s/pods/pod-w-probes-http.yml
kubectl -n campus-labs wait --for=condition=Ready pod/campus-schedule --timeout=90s
kubectl -n campus-labs describe pod campus-schedule
kubectl -n campus-labs delete pod campus-schedule
kubectl -n campus-labs apply -f k8s/pods/pod-w-probes-exec.yml
kubectl -n campus-labs wait --for=condition=Ready pod/campus-schedule --timeout=90s
kubectl -n campus-labs describe pod campus-schedule
kubectl -n campus-labs delete pod campus-schedule
```

HTTP проверяет /health и /ready. Exec проверяет наличие DLL и каталога wwwroot. Объясните, почему наличие файлов не гарантирует готовность API.

[← Задание 10. Сколько копий нужно?](00-practicum.md#sec-18) · [Оглавление](README.md) · [Задание 12. Deployment, NodePort и HPA →](07-deploy.md#sec-20)

<a id="sec-20"></a>

## Задание 12. Deployment, NodePort и HPA

### Доступ к двум репликам

```powershell
kubectl -n campus-labs apply -f k8s/deployments/deployment.yml
kubectl -n campus-labs rollout status deployment/campus-schedule --timeout=120s
kubectl -n campus-labs apply -f k8s/services/service.yml
kubectl -n campus-labs get pods -o wide
kubectl -n campus-labs get svc campus-schedule-service
kubectl -n campus-labs get endpointslices
```

В столбце PORT(S) найдите пару 80:NNNNN/TCP. Справа расположен назначенный NodePort. Если Docker Desktop публикует его на localhost, подставьте номер вместо NNNNN.

```powershell
curl.exe http://localhost:NNNNN/api/info
```

Если порт недоступен с хоста, в отдельном окне выполните команду ниже. Откройте http://localhost:8083/api/info и завершите туннель Ctrl+C. Это проверяет приложение через проброс порта. Доступность NodePort таким способом не подтверждается.

```powershell
kubectl -n campus-labs port-forward service/campus-schedule-service 8083:80
```

### Проверьте автоматическое масштабирование

```powershell
kubectl -n campus-labs top pods
kubectl -n campus-labs apply -f k8s/deployments/hpa.yml
kubectl -n campus-labs get hpa
kubectl -n campus-labs describe hpa campus-schedule-hpa
```

HPA управляет числом реплик от 1 до 4. Цель 90% относится к запросу CPU 100m на контейнер. При доступных метриках сравните текущее значение с целевым. Рост числа реплик без нагрузки не ожидается. Если top сообщает Metrics API not available, запишите причину отсутствия данных. Без источника метрик оценить изменение числа реплик по CPU нельзя.

### Удалите контроллеры перед следующим опытом

```powershell
kubectl -n campus-labs delete -f k8s/deployments/hpa.yml
kubectl -n campus-labs delete -f k8s/services/service.yml
kubectl -n campus-labs delete -f k8s/deployments/deployment.yml
kubectl -n campus-labs get pods
```

[← Задание 11. Отдельный Pod и проверки](07-deploy.md#sec-19) · [Оглавление](README.md) · [Задание 13. Срок жизни данных →](07-deploy.md#sec-21)

<a id="sec-21"></a>

## Задание 13. Срок жизни данных

Используйте только тестовый файл marker.txt. После каждого создания Pod выполняйте проверку готовности перед exec.

### Временный том emptyDir

```powershell
kubectl -n campus-labs apply -f k8s/storage/storage.yml
kubectl -n campus-labs wait --for=condition=Ready pod/campus-schedule --timeout=90s
kubectl -n campus-labs exec campus-schedule -- touch /campus-data/marker.txt
kubectl -n campus-labs exec campus-schedule -- ls /campus-data
kubectl -n campus-labs delete pod campus-schedule
kubectl -n campus-labs apply -f k8s/storage/storage.yml
kubectl -n campus-labs wait --for=condition=Ready pod/campus-schedule --timeout=90s
kubectl -n campus-labs exec campus-schedule -- ls /campus-data
kubectl -n campus-labs delete pod campus-schedule
```

Убедитесь, что после замены Pod файл исчез. Перезапуск контейнера в пределах того же Pod сохраняет emptyDir.

### Постоянный том через PVC

```powershell
kubectl get storageclass
kubectl -n campus-labs apply -f k8s/storage/persistent-volume.yml
kubectl -n campus-labs get pvc
kubectl -n campus-labs wait --for=condition=Ready pod/campus-schedule --timeout=90s
kubectl -n campus-labs exec campus-schedule -- touch /campus-data/marker.txt
kubectl -n campus-labs exec campus-schedule -- ls /campus-data
kubectl -n campus-labs delete pod campus-schedule
kubectl -n campus-labs apply -f k8s/storage/persistent-volume.yml
kubectl -n campus-labs wait --for=condition=Ready pod/campus-schedule --timeout=90s
kubectl -n campus-labs exec campus-schedule -- ls /campus-data
```

Файл должен сохраниться. Если PVC остаётся Pending, проверьте kubectl -n campus-labs describe pvc campus-schedule-data и наличие подходящего StorageClass. При Permission denied проверьте поддержку fsGroup драйвером. Запишите результат до удаления тестовых данных.

```powershell
kubectl -n campus-labs delete -f k8s/storage/persistent-volume.yml
```

Эта команда удаляет и Pod, и заявку на том. Данные могут быть удалены.

[← Задание 12. Deployment, NodePort и HPA](07-deploy.md#sec-20) · [Оглавление](README.md) · [Задание 14. Конфигурация через ConfigMap →](07-deploy.md#sec-22)

<a id="sec-22"></a>

## Задание 14. Конфигурация через ConfigMap

### Один ключ

```powershell
kubectl -n campus-labs apply -f k8s/configmaps/configmap.yml
kubectl -n campus-labs apply -f k8s/configmaps/pod-w-one-env.yml
kubectl -n campus-labs wait --for=condition=Ready pod/campus-schedule --timeout=90s
kubectl get --raw /api/v1/namespaces/campus-labs/pods/campus-schedule:8080/proxy/api/config
kubectl -n campus-labs delete pod campus-schedule
```

В pod-w-one-env.yml один ключ ConfigMap заменяет CAMPUS_VERSION из образа. Через прокси API Kubernetes вы получите version «2.0» и site «Local». Тег образа остался 1.0.

### Все ключи через envFrom

```powershell
kubectl -n campus-labs apply -f k8s/configmaps/pod-w-many-env.yml
kubectl -n campus-labs wait --for=condition=Ready pod/campus-schedule --timeout=90s
kubectl get --raw /api/v1/namespaces/campus-labs/pods/campus-schedule:8080/proxy/api/config
kubectl -n campus-labs delete pod campus-schedule
```

Проверьте version «2.0» и site «Environment». Через envFrom Pod получил оба ключа. ASP.NET Core преобразует двойное подчёркивание в Campus__Site в разделитель вложенного ключа Campus:Site.

### Настройки как файл

```powershell
kubectl -n campus-labs apply -f k8s/configmaps/configmap-file.yml
kubectl -n campus-labs apply -f k8s/configmaps/pod-w-settings.yml
kubectl -n campus-labs wait --for=condition=Ready pod/campus-schedule --timeout=90s
kubectl get --raw /api/v1/namespaces/campus-labs/pods/campus-schedule:8080/proxy/api/config
```

Ожидайте site «File» и version «1.0». Program.cs загружает config/appsettings.json поверх базового JSON. Переменные окружения имеют более высокий приоритет. После изменения настроек пересоздайте Pod.

```powershell
kubectl -n campus-labs delete pod campus-schedule
kubectl -n campus-labs delete -f k8s/configmaps/configmap-file.yml
```

[← Задание 13. Срок жизни данных](07-deploy.md#sec-21) · [Оглавление](README.md) · [Задание 15. Secret как переменная и файл →](07-deploy.md#sec-23)

<a id="sec-23"></a>

## Задание 15. Secret как переменная и файл

Используйте только учебные значения. Не помещайте реальные токены в Git или appsettings.json. API показывает только признак наличия токена. Авторизация в этом примере не реализована.

### Проверка переменной без вывода значения

```powershell
kubectl -n campus-labs apply -f k8s/secrets/secret-opaque.yml
kubectl -n campus-labs describe secret campus-schedule-secret
kubectl -n campus-labs apply -f k8s/secrets/pod-w-one-env.yml
kubectl -n campus-labs wait --for=condition=Ready pod/campus-schedule --timeout=90s
kubectl get --raw /api/v1/namespaces/campus-labs/pods/campus-schedule:8080/proxy/api/config
kubectl -n campus-labs delete pod campus-schedule
```

В describe видны имена и размеры ключей. Приложение получает api-token через CAMPUS_API_TOKEN. Проверьте, что tokenConfigured равно true. Не выводите содержимое Secret.

### Проверка файлов

```powershell
kubectl -n campus-labs apply -f k8s/secrets/pod-w-settings.yml
kubectl -n campus-labs wait --for=condition=Ready pod/campus-schedule --timeout=90s
kubectl get --raw /api/v1/namespaces/campus-labs/pods/campus-schedule:8080/proxy/api/config
```

Теперь переменная отсутствует. Приложение читает /app/secrets/api-token при запуске. Убедитесь, что tokenConfigured снова равно true. Какой из двух файлов Secret приложение не использует?

### Завершение

```powershell
kubectl -n campus-labs delete pod campus-schedule
kubectl -n campus-labs delete -f k8s/secrets/secret-opaque.yml
kubectl -n campus-labs get all,configmap,secret,pvc,hpa
```

Удаляйте пространство только если вы создали его сами и в нём не осталось нужных ресурсов. Перед удалением проверьте текущий контекст.

```powershell
kubectl config current-context
kubectl delete namespace campus-labs
```

[← Задание 14. Конфигурация через ConfigMap](07-deploy.md#sec-22) · [Оглавление](README.md) · [Диагностика ошибок →](06-troubleshooting.md#sec-24)

