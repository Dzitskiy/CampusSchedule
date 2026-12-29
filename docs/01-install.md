# Подготовка Windows

[Проект](../README.md) · [Все разделы](README.md)

<a id="sec-2"></a>

## 2. Установка инструментов на Windows

### Шаг 1. Подготовьте Docker Desktop

На личном учебном компьютере откройте PowerShell от имени администратора. Если WSL уже установлен, первую команду пропустите. После установки перезагрузите Windows, если система попросит.

```powershell
wsl --install --no-distribution
wsl --update
wsl --status
```

Установите Docker Desktop для Windows c https://docs.docker.com/desktop/setup/install/windows-install/ . При запуске выберите движок WSL 2 и Linux containers. Дождитесь запуска Docker Engine. Дальше используйте обычный Windows PowerShell, без входа в Linux. На корпоративной машине используйте согласованный способ установки.

### Шаг 2. Установите .NET 10 SDK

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

### Шаг 3. Получите проект из GitHub

Установите Git с https://git-scm.com/download/win и откройте PowerShell. Если каталог C:\SGTU уже есть, пропустите mkdir. Выполняйте команды из корня репозитория.

```powershell
git --version
mkdir C:\SGTU
cd C:\SGTU
git clone https://github.com/Dzitskiy/CampusSchedule.git
```

```powershell
cd C:\SGTU\CampusSchedule
dir src/CampusSchedule
dotnet restore src/CampusSchedule
dotnet build src/CampusSchedule --no-restore
```

В k8s/core/ находятся манифесты заданий 4–10. Варианты из k8s/alternatives/ применяются отдельно. Dockerfile и docker-compose.yaml остаются в корне.

В src/CampusSchedule/ найдите Program.cs, CampusSchedule.csproj, appsettings.json и wwwroot. Если сборка не удалась, проверьте доступ к NuGet и вывод dotnet --info.

[← 1. Что вы сделаете на практикуме](README.md#sec-1) · [Оглавление](README.md) · [3. Первый запуск проекта и Docker →](02-local-run.md#sec-3)

