# 01. Установка инструментов

Нужны три инструмента: **Docker Desktop** (движок, CLI, Compose и Kubernetes), **kubectl** и — только для локального запуска без контейнера — **.NET 10 SDK** ([раздел 02](02-local-run.md)).

Кластер Kubernetes мы **не создаём вручную**: он включается в Docker Desktop и состоит из одного узла. Никакие `kind`, `minikube` и конфигурационные файлы не нужны.

---

## 1.1. WSL2

Docker Desktop на Windows работает через WSL2. PowerShell **от администратора**:

```powershell
wsl --install
wsl --set-default-version 2
```

Перезагрузитесь, если установщик попросит. Проверка:

```powershell
wsl -l -v
```

Ожидается `VERSION 2` у дистрибутива.

## 1.2. Docker Desktop

1. Скачайте установщик: <https://docs.docker.com/desktop/install/windows-install/>.
2. Запустите его, оставив включённым **WSL 2 based engine**.
3. Перезайдите в систему, запустите Docker Desktop и дождитесь статуса **Engine running**.
4. **Settings → General** → включён **Use the WSL 2 based engine**, режим контейнеров — **Linux containers**.

Проверка:

```powershell
docker version
docker info
docker compose version
```

В `docker info` обязательно `OSType: linux` — [`Dockerfile`](../Dockerfile:1) описывает Linux-образ.

## 1.3. Kubernetes в Docker Desktop

**Settings → Kubernetes**:

1. Отметьте **Enable Kubernetes**.
2. Нажмите **Apply & Restart** и дождитесь, пока иконка Kubernetes в левом нижнем углу станет зелёной.

Больше ничего включать не нужно: `kubectl` автоматически получит kubeconfig с контекстом `docker-desktop`.

## 1.4. kubectl

`kubectl` можно поставить отдельно, чтобы не зависеть от версии из Desktop:

```powershell
winget install --id Kubernetes.kubectl --accept-source-agreements
```

Проверка — в **новом** терминале:

```powershell
kubectl version --client
kubectl config current-context
kubectl get nodes
```

Ожидается `Client Version: v1.xx`, контекст `docker-desktop` и **один** узел `docker-desktop` в статусе `Ready`.

## 1.5. .NET 10 SDK (для локального запуска)

```powershell
winget install --id Microsoft.DotNet.SDK.10 --accept-source-agreements
```

Затем в новом терминале:

```powershell
dotnet --list-sdks
```

Ожидается строка с `10.0.` в начале.

---

## 1.6. Проверка окружения целиком

Из корня проекта:

```bash
ls
docker version
docker info
docker compose version
kubectl version --client
kubectl get nodes
```

| Команда | Что должно быть в выводе |
|---|---|
| `ls` | `Dockerfile`, `Program.cs`, `CampusSchedule.csproj`, `deployment.yaml`, `service.yaml`, `rolling.yaml`, `docker-compose.yaml`, `docs` |
| `docker version` | блоки `Client:` и `Server:` без ошибок |
| `docker info` | `OSType: linux` |
| `docker compose version` | `Docker Compose version v2.x` |
| `kubectl version --client` | `Client Version: v1.xx` |
| `kubectl get nodes` | один узел `docker-desktop`, статус `Ready` |

---

## 1.7. Частые проблемы

| Симптом | Причина | Решение |
|---|---|---|
| `Cannot connect to the Docker daemon` | Docker Desktop не запущен | запустить Docker Desktop, дождаться **Engine running** |
| `kubectl: The connection to the server ... was refused` | Kubernetes выключен | Settings → Kubernetes → **Enable Kubernetes** |
| `kubectl get nodes`: узел `NotReady` | кластер ещё стартует | подождать 1–2 минуты, повторить |
| `OSType: windows` | включён режим Windows-контейнеров | переключить на Linux containers (иконка Docker в трее) |
| `docker build` падает по сети | нет доступа к `mcr.microsoft.com` | настроить прокси в Docker Desktop |
| PowerShell: `curl` просит URL | `curl` — алиас `Invoke-WebRequest` | использовать `curl.exe` |

Дальше — [02. Локальный запуск приложения](02-local-run.md).
