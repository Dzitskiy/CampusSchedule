# Docker и Docker Hub

[Проект](../README.md) · [Все разделы](README.md)

<a id="sec-5"></a>

## 5. Готовые образы GHCR и публикация в Docker Hub

### Получите готовые образы из GHCR

GitHub Actions автоматически собирает и проверяет версии 1.0, 2.0 и 3.0. Образы публичные, для их загрузки не нужна учётная запись. Публикуется платформа Linux/amd64.https://hub.docker.com/

Манифесты уже используют GHCR. Проверьте доступность всех трёх образов. Kubernetes сам загрузит их при развёртывании.

### Проверьте загрузку

```powershell
docker pull ghcr.io/dzitskiy/campus-schedule:1.0
docker pull ghcr.io/dzitskiy/campus-schedule:2.0
docker pull ghcr.io/dzitskiy/campus-schedule:3.0
```

Для основного сценария сразу переходите к разделу 6. Следующие команды нужны только при самостоятельной публикации.

### Дополнительно. Публикация в Docker Hub

```powershell
docker build --build-arg VERSION=1.0 -t campus-schedule:1.0 .
docker build --build-arg VERSION=2.0 -t campus-schedule:2.0 .
docker build --build-arg VERSION=3.0 -t campus-schedule:3.0 .
docker login
```

Создайте публичный campus-schedule на hub.docker.com, завершите вход. Замените YOURLOGIN на имя своего пространства Docker Hub. Не публикуйте токены.

```powershell
docker tag campus-schedule:1.0 YOURLOGIN/campus-schedule:1.0
docker tag campus-schedule:2.0 YOURLOGIN/campus-schedule:2.0
docker tag campus-schedule:3.0 YOURLOGIN/campus-schedule:3.0
```

Отправьте все три образа. VERSION меняет версию приложения при сборке, тег служит именем. Успешный push возвращает digest.

```powershell
docker push YOURLOGIN/campus-schedule:1.0
docker push YOURLOGIN/campus-schedule:2.0
docker push YOURLOGIN/campus-schedule:3.0
```

Для собственного зеркала можно использовать Docker Hub: в копиях манифестов и командах обновления замените ghcr.io/dzitskiy на свой логин Docker Hub. Основной сценарий использует GHCR.

Владелец репозитория может запустить [CampusSchedule images](https://github.com/Dzitskiy/CampusSchedule/actions/workflows/images.yml) вручную с включённым docker_hub. Для этого нужны секреты DOCKERHUB_USERNAME и DOCKERHUB_TOKEN. Workflow вызывает docker login, docker tag и docker push. Для GHCR используется GITHUB_TOKEN.

[← 4. Docker Compose и Nginx](04-compose.md#sec-4) · [Оглавление](README.md) · [6. Включение Kubernetes и проверка kubectl →](05-kubernetes.md#sec-6)

