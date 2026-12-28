# Задание 11. Отдельный Pod и проверки
Все дополнительные задания выполняйте из корня проекта в PowerShell. Нужен docker-desktop. Основные объекты campus можно оставить или удалить по разделу 18. Здесь используйте отдельное пространство campus-labs. При первом запуске создайте его, затем указывайте -n campus-labs в каждой команде.
```
kubectl config current-context
kubectl create namespace campus-labs
kubectl -n campus-labs get all
```
Примеры используют локальный образ campus-schedule:1.0 из раздела 3. Если он недоступен узлу и возникает ImagePullBackOff, в используемых файлах deploy замените image: campus-schedule:1.0 на полный адрес вашего опубликованного образа 1.0. Удалите неготовый Pod и повторите шаг. Не применяйте весь каталог разом.
## Как отличить Pod от Deployment
```
kubectl -n campus-labs apply -f deploy/2.deployments/1.pods/pod.yml
kubectl -n campus-labs wait --for=condition=Ready pod/campus-schedule --timeout=90s
kubectl -n campus-labs get pods
kubectl -n campus-labs delete pod campus-schedule
kubectl -n campus-labs get pods
```
Ожидается пустой список. Кто создавал замену в задании 6?
## HTTP и exec
Применяйте варианты по одному. В каждом случае дождитесь готовности и найдите в describe строки Liveness и Readiness. Если Pod не готов, изучите Events до удаления.
```
kubectl -n campus-labs apply -f deploy/2.deployments/1.pods/pod-w-probes-http.yml
kubectl -n campus-labs wait --for=condition=Ready pod/campus-schedule --timeout=90s
kubectl -n campus-labs describe pod campus-schedule
kubectl -n campus-labs delete pod campus-schedule
kubectl -n campus-labs apply -f deploy/2.deployments/1.pods/pod-w-probes-exec.yml
kubectl -n campus-labs wait --for=condition=Ready pod/campus-schedule --timeout=90s
kubectl -n campus-labs describe pod campus-schedule
kubectl -n campus-labs delete pod campus-schedule
```
HTTP проверяет /health и /ready. Exec проверяет наличие DLL и каталога wwwroot. Объясните, почему наличие файлов не гарантирует готовность API.
# Задание 12. Deployment, NodePort и HPA
## Доступ к двум репликам
```
kubectl -n campus-labs apply -f deploy/2.deployments/deployment.yml
kubectl -n campus-labs rollout status deployment/campus-schedule --timeout=120s
kubectl -n campus-labs apply -f deploy/3.services/service.yml
kubectl -n campus-labs get pods -o wide
kubectl -n campus-labs get svc campus-schedule-service
kubectl -n campus-labs get endpointslices
```
В столбце PORT(S) найдите пару 80:NNNNN/TCP. Справа расположен назначенный NodePort. Если Docker Desktop публикует его на localhost, подставьте номер вместо NNNNN.
```
curl.exe http://localhost:NNNNN/api/info
```
Если порт недоступен с хоста, в отдельном окне выполните команду ниже. Откройте http://localhost:8083/api/info и завершите туннель Ctrl+C. Это проверяет приложение через проброс порта. Доступность NodePort таким способом не подтверждается.
```
kubectl -n campus-labs port-forward service/campus-schedule-service 8083:80
```
## Проверьте автоматическое масштабирование
```
kubectl -n campus-labs top pods
kubectl -n campus-labs apply -f deploy/2.deployments/hpa.yml
kubectl -n campus-labs get hpa
kubectl -n campus-labs describe hpa campus-schedule-hpa
```
HPA управляет числом реплик от 1 до 4. Цель 90% относится к запросу CPU 100m на контейнер. При доступных метриках сравните текущее значение с целевым. Рост числа реплик без нагрузки не ожидается. Если top сообщает Metrics API not available, запишите причину отсутствия данных. Без источника метрик оценить изменение числа реплик по CPU нельзя.
## Удалите контроллеры перед следующим опытом
```
kubectl -n campus-labs delete -f deploy/2.deployments/hpa.yml
kubectl -n campus-labs delete -f deploy/3.services/service.yml
kubectl -n campus-labs delete -f deploy/2.deployments/deployment.yml
kubectl -n campus-labs get pods
```
# Задание 13. Срок жизни данных
Используйте только тестовый файл marker.txt. После каждого создания Pod выполняйте проверку готовности перед exec.
## Временный том emptyDir
```
kubectl -n campus-labs apply -f deploy/4.storages/storage.yml
kubectl -n campus-labs wait --for=condition=Ready pod/campus-schedule --timeout=90s
kubectl -n campus-labs exec campus-schedule -- touch /campus-data/marker.txt
kubectl -n campus-labs exec campus-schedule -- ls /campus-data
kubectl -n campus-labs delete pod campus-schedule
kubectl -n campus-labs apply -f deploy/4.storages/storage.yml
kubectl -n campus-labs wait --for=condition=Ready pod/campus-schedule --timeout=90s
kubectl -n campus-labs exec campus-schedule -- ls /campus-data
kubectl -n campus-labs delete pod campus-schedule
```
Убедитесь, что после замены Pod файл исчез. Перезапуск контейнера в пределах того же Pod сохраняет emptyDir.
## Постоянный том через PVC
```
kubectl get storageclass
kubectl -n campus-labs apply -f deploy/4.storages/persistent-volume.yml
kubectl -n campus-labs get pvc
kubectl -n campus-labs wait --for=condition=Ready pod/campus-schedule --timeout=90s
kubectl -n campus-labs exec campus-schedule -- touch /campus-data/marker.txt
kubectl -n campus-labs exec campus-schedule -- ls /campus-data
kubectl -n campus-labs delete pod campus-schedule
kubectl -n campus-labs apply -f deploy/4.storages/persistent-volume.yml
kubectl -n campus-labs wait --for=condition=Ready pod/campus-schedule --timeout=90s
kubectl -n campus-labs exec campus-schedule -- ls /campus-data
```
Файл должен сохраниться. Если PVC остаётся Pending, проверьте kubectl -n campus-labs describe pvc campus-schedule-data и наличие подходящего StorageClass. При Permission denied проверьте поддержку fsGroup драйвером. Запишите результат до удаления тестовых данных.
```
kubectl -n campus-labs delete -f deploy/4.storages/persistent-volume.yml
```
Эта команда удаляет и Pod, и заявку на том. Данные могут быть удалены.
# Задание 14. Конфигурация через ConfigMap
## Один ключ
```
kubectl -n campus-labs apply -f deploy/5.configmap/configmap.yml
kubectl -n campus-labs apply -f deploy/5.configmap/pod-w-one-env.yml
kubectl -n campus-labs wait --for=condition=Ready pod/campus-schedule --timeout=90s
kubectl -n campus-labs exec campus-schedule -- printenv CAMPUS_VERSION
kubectl -n campus-labs delete pod campus-schedule
```
В pod-w-one-env.yml найдите связь между campusVersion и CAMPUS_VERSION. Сравните значение с данными ConfigMap. В учебном файле указана версия 2.0, хотя тег образа остался 1.0.
## Все ключи через envFrom
```
kubectl -n campus-labs apply -f deploy/5.configmap/pod-w-many-env.yml
kubectl -n campus-labs wait --for=condition=Ready pod/campus-schedule --timeout=90s
kubectl -n campus-labs exec campus-schedule -- printenv campusVersion logLevelDefault
kubectl -n campus-labs exec campus-schedule -- printenv CAMPUS_VERSION
kubectl -n campus-labs delete pod campus-schedule
```
Ожидайте 2.0 и Information, затем 1.0 из образа. envFrom сохраняет имена ключей. Приложение читает CAMPUS_VERSION. Каким должно быть имя ключа, чтобы изменить версию через envFrom?
## Настройки как файл
```
kubectl -n campus-labs apply -f deploy/5.configmap/configmap-file.yml
kubectl -n campus-labs apply -f deploy/5.configmap/pod-w-settings.yml
kubectl -n campus-labs wait --for=condition=Ready pod/campus-schedule --timeout=90s
kubectl -n campus-labs exec campus-schedule -- cat /app/config/appsettings.json
```
Второй ConfigMap заменяет содержимое объекта с тем же именем. Найдите уровень журналирования в JSON. Монтирование файла само по себе не подключает этот путь к конфигурации ASP.NET Core.
```
kubectl -n campus-labs delete pod campus-schedule
kubectl -n campus-labs delete -f deploy/5.configmap/configmap-file.yml
```
# Задание 15. Secret как переменная и файл
Используйте только фиктивные данные из примера. Не сохраняйте реальные пароли в Git и не прикладывайте к отчёту значения Secret. Приложение не использует токен для авторизации. Цель задания — проверить способ передачи данных контейнеру.
## Проверка переменной без вывода значения
```
kubectl -n campus-labs apply -f deploy/6.secrets/secret-opaque.yml
kubectl -n campus-labs describe secret campus-schedule-secret
kubectl -n campus-labs apply -f deploy/6.secrets/pod-w-one-env.yml
kubectl -n campus-labs wait --for=condition=Ready pod/campus-schedule --timeout=90s
kubectl -n campus-labs exec campus-schedule -- printenv CAMPUS_API_TOKEN | Out-Null
$LASTEXITCODE
kubectl -n campus-labs delete pod campus-schedule
```
В describe видны имена ключей и размеры. Нулевой код завершения printenv означает, что переменная задана. Команда Out-Null скрывает вывод в консоли. Не снимайте полный список переменных окружения.
## Проверка файлов
```
kubectl -n campus-labs apply -f deploy/6.secrets/pod-w-settings.yml
kubectl -n campus-labs wait --for=condition=Ready pod/campus-schedule --timeout=90s
kubectl -n campus-labs exec campus-schedule -- ls /app/secrets
```
Найдите api-token и admin-password. Почему при первом варианте контейнер получает один выбранный ключ, а при втором видны два файла? Сравните env.valueFrom и volumes в манифестах.
## Завершение
```
kubectl -n campus-labs delete pod campus-schedule
kubectl -n campus-labs delete -f deploy/6.secrets/secret-opaque.yml
kubectl -n campus-labs get all,configmap,secret,pvc,hpa
```
Удаляйте пространство только если вы создали его сами и в нём не осталось нужных ресурсов. Перед удалением проверьте текущий контекст.
```
kubectl config current-context
kubectl delete namespace campus-labs
```
Для отчёта запишите способы передачи параметров и код проверки. Значения секретов не нужны.
