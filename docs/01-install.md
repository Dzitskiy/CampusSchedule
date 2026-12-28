# 01. Установка инструментов

Три инструмента нужны обязательно: **Docker** (движок и CLI), **Docker Compose** (плагин `docker compose`), **kubectl**. Четвёртый — **.NET 10 SDK** — только для локального запуска без контейнера ([раздел 02](02-local-run.md)); для сборки образа SDK не нужен, его содержит [`Dockerfile`](../Dockerfile:1).

Проверка после установки — одна команда на каждый инструмент:

```bash
docker version
docker info
docker compose version
kubectl version --client
dotnet --list-sdks
```

---

## 1. Windows

Рекомендуемый путь — **Docker Desktop** с backend WSL2. Он даёт Docker Engine внутри Linux-дистрибутива, `docker compose` и (опционально) Kubernetes.

### 1.1. WSL2

PowerShell **от администратора**:

```powershell
wsl --install
wsl --set-default-version 2
wsl --status
```

Перезагрузитесь, если установщик попросит. Затем проверьте:

```powershell
wsl -l -v
```

Ожидается `VERSION 2` у дистрибутива. Если дистрибутив версии 1, обновите его:

```powershell
wsl --set-version Ubuntu 2
```

### 1.2. Docker Desktop

1. Скачайте установщик: <https://docs.docker.com/desktop/install/windows-install/>.
2. Запустите `Docker Desktop Installer.exe`. Оставьте включёнными оба пункта: **WSL 2 based engine** и **Add shortcut**.
3. Если используется не root-пользователь, при установке выберите «Add user to the docker-users group» — иначе понадобится `runas`.
4. Перезайдите в систему, запустите Docker Desktop, дождитесь статуса **Engine running** в левом нижнем углу.
5. Настройки → **Resources → WSL Integration** → включите интеграцию для нужного дистрибутива (например, Ubuntu).
6. Настройки → **General** → убедитесь, что стоит **Use the WSL 2 based engine**; режим контейнеров — **Linux containers** (переключение — правый клик по иконке в трее).

Проверка в PowerShell и в WSL:

```powershell
docker version
docker info
docker compose version
```

В выводе `docker info` ищите:

```text
Server:
  Operating System: Docker Desktop
  OSType: linux
  ...
```

`OSType: linux` обязателен — [`Dockerfile`](../Dockerfile:1) описывает Linux-образ (`mcr.microsoft.com/dotnet/aspnet:10.0`).

### 1.3. Ресурсы Docker Desktop

Настройки → **Resources → Advanced**: для комфортной работы с несколькими образами и кластером выделите **8 ГБ RAM** и **4 CPU**, если позволяет машина. Меньше 4 ГБ приводит к `OOMKilled` и долгим сборкам.

Диск: настройки → **Resources → Disk image location** — убедитесь, что на диске не меньше 20 ГБ свободно.

### 1.4. kubectl отдельно от Docker Desktop

Docker Desktop умеет включать встроенный Kubernetes (настройки → **Kubernetes → Enable Kubernetes**), но для этой документации достаточно **любого** рабочего кластера. Установите `kubectl` независимо, чтобы не зависеть от версии из Desktop.

Вариант A — winget (встроен в Windows 10/11):

```powershell
winget install --id Kubernetes.kubectl --accept-source-agreements
```

Вариант B — Chocolatey:

```powershell
choco install kubernetes-cli -y
```

Вариант C — прямая загрузка:

```powershell
curl.exe -LO "https://dl.k8s.io/release/v1.32.0/bin/windows/amd64/kubectl.exe"
```

Положите `kubectl.exe` в каталог из `PATH`, например `C:\Users\<вы>\bin`, и добавьте его:

```powershell
[Environment]::SetEnvironmentVariable(
  "Path",
  [Environment]::GetEnvironmentVariable("Path","User") + ";C:\Users\$env:USERNAME\bin",
  "User")
```

Проверка:

```powershell
kubectl version --client
```

Ожидается строка вида `Client Version: v1.32.0`. Версия клиента может отличаться от версии сервера на ±1 минорную версию.

### 1.5. .NET 10 SDK (для локального запуска)

```powershell
winget install --id Microsoft.DotNet.SDK.10 --accept-source-agreements
```

Либо установщик с <https://dotnet.microsoft.com/download/dotnet/10.0>. Затем **новый** терминал:

```powershell
dotnet --list-sdks
```

Ожидается строка с `10.0.` в начале.

### 1.6. Если `curl` ведёт себя странно

В Windows PowerShell 5.1 `curl` — это алиас `Invoke-WebRequest`, а не настоящий curl. Признак: `curl --version` падает с «Невозможно разрешить удаленное имя: '--version'».

Используйте явное имя бинарника:

```powershell
curl.exe --version
```

Либо уберите алиас в текущей сессии:

```powershell
Remove-Item Alias:curl -Force
```

Постоянно — добавьте эту строку в профиль `$PROFILE.CurrentUserAllHosts`. В Windows 10/11 `curl.exe` уже входит в состав системы (`C:\Windows\System32\curl.exe`). В cmd.exe проблемы нет: там `curl` и есть `curl.exe`.

---

## 2. Linux

Два равноправных варианта: Docker Engine из репозитория (сервер, CI, «как в продакшене») и Docker Desktop (удобная графика). Не ставьте оба одновременно.

### 2.1. Docker Engine — Debian / Ubuntu

```bash
# 1. Убираем старые пакеты и конфликтующие обёртки
sudo apt-get remove -y docker.io docker-doc docker-compose podman-docker containerd runc || true

# 2. Ключ и репозиторий Docker
sudo apt-get update
sudo apt-get install -y ca-certificates curl gnupg
sudo install -m 0755 -d /etc/apt/keyrings
sudo curl -fsSL https://download.docker.com/linux/ubuntu/gpg -o /etc/apt/keyrings/docker.asc
sudo chmod a+r /etc/apt/keyrings/docker.asc

echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.asc] \
https://download.docker.com/linux/ubuntu $(. /etc/os-release && echo "$VERSION_CODENAME") stable" \
| sudo tee /etc/apt/sources.list.d/docker.list > /dev/null

# 3. Установка
sudo apt-get update
sudo apt-get install -y docker-ce docker-ce-cli containerd.io \
  docker-buildx-plugin docker-compose-plugin
```

Для Debian замените `ubuntu` на `debian` в URL ключа и в строке репозитория.

### 2.2. Docker Engine — Fedora / RHEL / CentOS Stream

```bash
sudo dnf -y install dnf-plugins-core
sudo dnf config-manager --add-repo https://download.docker.com/linux/fedora/docker-ce.repo
sudo dnf -y install docker-ce docker-ce-cli containerd.io \
  docker-buildx-plugin docker-compose-plugin
sudo systemctl enable --now docker
```

Для RHEL/CentOS Stream используйте `https://download.docker.com/linux/centos/docker-ce.repo` и пакет `podman` удалять не обязательно, но `docker` будет использоваться явно.

### 2.3. Запуск и права

```bash
sudo systemctl enable --now docker
sudo usermod -aG docker "$USER"
```

После `usermod` **перезайдите в сессию** (или `newgrp docker`), иначе получите `permission denied while trying to connect to the Docker daemon socket`.

Проверка:

```bash
docker version
docker info
docker compose version
```

Если `docker info` показывает `Server: ERROR: permission denied`, значит группа ещё не применилась — перезайдите.

### 2.4. Docker Compose

Плагин `docker-compose-plugin` из шагов выше даёт команду `docker compose` (обратите внимание — через пробел). Именно она используется в [разделе 04](04-compose.md).

Проверка:

```bash
docker compose version
```

Отдельный бинарник `docker-compose` (через дефис) — устаревший v1. Если он у вас стоит, обновитесь до плагина v2: разница в поведении команд и в синтаксисе `depends_on.condition`.

### 2.5. kubectl

```bash
# 1. Последняя стабильная версия
KUBECTL_VERSION="$(curl -L -s https://dl.k8s.io/release/stable.txt)"

# 2. Бинарник
curl -LO "https://dl.k8s.io/release/${KUBECTL_VERSION}/bin/linux/amd64/kubectl"
curl -LO "https://dl.k8s.io/release/${KUBECTL_VERSION}/bin/linux/amd64/kubectl.sha256"

# 3. Проверка контрольной суммы
echo "$(cat kubectl.sha256)  kubectl" | sha256sum --check

# 4. Установка
sudo install -o root -g root -m 0755 kubectl /usr/local/bin/kubectl
rm -f kubectl kubectl.sha256
```

Для ARM (Raspberry Pi, Ampere): замените `amd64` на `arm64`. Для 32-битного ARM — `arm`.

Альтернативы: `sudo apt-get install -y kubectl` после подключения репозитория Kubernetes, либо `snap install kubectl --classic`.

Проверка:

```bash
kubectl version --client
kubectl config get-contexts
```

Вторая команда покажет, к каким кластерам вы уже подключены. Если список пуст — нужно получить kubeconfig от администратора кластера (**не** создавать кластер самостоятельно в рамках этой инструкции).

### 2.6. .NET 10 SDK (для локального запуска)

Ubuntu/Debian — через пакетный менеджер:

```bash
sudo apt-get update
sudo apt-get install -y dotnet-sdk-10.0
```

Универсальный способ — установочный скрипт:

```bash
curl -sSL https://dot.net/v1/dotnet-install.sh -o dotnet-install.sh
chmod +x dotnet-install.sh
./dotnet-install.sh --channel 10.0
rm -f dotnet-install.sh
export PATH="$HOME/.dotnet:$PATH"   # добавьте в ~/.bashrc, чтобы сохранить
```

Проверка:

```bash
dotnet --list-sdks
```

---

## 3. Проверка окружения целиком

Выполните из корня проекта:

```bash
ls
dotnet --list-sdks
docker version
docker info
docker compose version
kubectl version --client
curl --version
```

Ожидаемое состояние перед первым практическим разделом:

| Команда | Что должно быть в выводе |
|---|---|
| `ls` | `Dockerfile`, `Program.cs`, `CampusSchedule.csproj`, `deployment.yaml`, `service.yaml`, `docker-compose.yaml`, `nginx.conf`, `docs` |
| `dotnet --list-sdks` | строка с `10.0.` |
| `docker version` | блоки `Client:` и `Server:` без ошибок |
| `docker info` | `OSType: linux`, `Cgroup Version` (v2 ожидаемо) |
| `docker compose version` | `Docker Compose version v2.x` |
| `kubectl version --client` | `Client Version: v1.xx` |
| `curl --version` | `curl 8.x` |

---

## 4. Частые проблемы установки

| Симптом | Причина | Решение |
|---|---|---|
| `permission denied ... /var/run/docker.sock` | пользователь не в группе `docker` | `sudo usermod -aG docker $USER`, перезайти в сессию |
| `docker: command not found` после установки | PATH не обновлён или не та оболочка | перезапустить терминал, `which -a docker` |
| `Cannot connect to the Docker daemon` | служба не запущена | Linux: `sudo systemctl start docker`; Windows: запустить Docker Desktop |
| `docker compose` не найден, `docker-compose` есть | стоит старый v1 | установить `docker-compose-plugin`, использовать `docker compose` |
| `OSType: windows` | включён режим Windows-контейнеров | переключить на Linux containers (иконка Docker в трее) |
| `wsl --install` сообщает, что виртуализация отключена | нет VT-x/AMD-V в BIOS | включить виртуализацию в BIOS/UEFI |
| `kubectl: The connection to the server ... was refused` | нет kubeconfig или кластер выключен | `kubectl config get-contexts`, `kubectl config use-context <учебный>` |
| PowerShell: `curl` просит URL вместо версии | алиас `Invoke-WebRequest` | `curl.exe` или `Remove-Item Alias:curl -Force` |
| Ошибки сети при `docker build` (корпоративный прокси) | нет доступа к `mcr.microsoft.com`, `docker.io` | настроить proxy в Docker Desktop / `~/.docker/config.json` |

Универсальная проверка, что Docker реально работает и умеет собирать Linux-образы:

```bash
docker run --rm hello-world
docker run --rm alpine uname -a
```

Вторая команда должна напечатать строку с `Linux`.

Дальше — [02. Локальный запуск приложения](02-local-run.md).
