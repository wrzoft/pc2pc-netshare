# pc2pc-netshare

[English](#english) | [Русский](#русский)

---

## English

Single-file bilingual (`EN`/`RU`) Batch/PowerShell CLI wrapper (`internet_share.cmd`) for sharing an internet connection from one Windows host to another directly over an RJ-45 Ethernet cable — no router, switch, or third-party software required.

Built to automate native Windows Internet Connection Sharing (ICS) over USB tethering (RNDIS) and bypass common failures on stripped or custom Windows 10/11 builds.

### Under the Hood

Configuring ICS via `ncpa.cpl` or standard PowerShell networking cmdlets frequently breaks on modern and debloated Windows builds:

1. **Zero WMI/CIM dependency.** Lite Windows 10/11 builds (including 26H2) often strip networking WMI providers, causing `Get-NetAdapter` and `New-NetNat` to throw `Invalid class`. This script queries NICs directly via .NET (`System.Net.NetworkInformation`) and configures IPv4 via `netsh`.
2. **Fixes `0x8000FFFF (E_UNEXPECTED)`.** The Windows Mobile Hotspot service (`icssvc`) locks internal ICS registry state and causes `EnableSharing()` on `HNetCfg.HNetShare` COM objects to fail. Before enabling ICS, the script stops `icssvc` and resets the target LAN interface to clean DHCP.
3. **Eliminates stuck link-local (`169.254.x.x`) on the client.** Once `192.168.137.1` is assigned and `SharedAccess` is running, the script briefly bounces the LAN interface (`admin=disable` → `admin=enable`), forcing the client PC to trigger a fresh `DHCP Discover` without replugging the cable.

### Usage

Ensure the client PC (PC2) has IPv4 and DNS set to **Obtain automatically** (Windows default).

1. Connect the internet source to the host (e.g., Android/iOS USB tethering) and link both PCs with a standard RJ-45 patch cord (Auto-MDI/MDIX handles straight-through cables).
2. Run `internet_share.cmd` (UAC elevation is requested automatically; UI language is auto-detected and can be toggled in the menu).
3. Menu options:
   - `1` — Select the WAN adapter (internet source) and LAN adapter (Ethernet port to PC2) to start ICS.
   - `2` — Stop `SharedAccess`, disable ICS flags, and revert the host LAN interface back to DHCP.
   - `3` — List active interfaces and their current IPv4 addresses.
   - `4` — Switch CLI language (`EN` / `RU`).

Once ICS is enabled, you can close the console window — `SharedAccess` continues routing traffic in the background until disabled or rebooted.

### Host-Side Verification

Windows assigns direct PC-to-PC Ethernet links to the `Public` firewall profile by default and drops inbound ICMP, so `ping` from host to client will time out even when internet works. Verify connectivity from the host via ARP and IP forwarding counters:

```cmd
arp -a
netstat -s -p ip
```

- In `arp -a`, look for a `dynamic` entry under `192.168.137.1` (e.g., `192.168.137.2`).
- In `netstat -s -p ip`, a rising `Forwarded Datagrams` counter confirms active NAT routing.

### License

Distributed under the [MIT](LICENSE) License.

---

## Русский

Однофайловая двуязычная (`EN`/`RU`) CLI-обёртка на Batch/PowerShell (`internet_share.cmd`) для раздачи интернета с одного Windows-хоста на другой напрямую по витой паре (RJ-45) без роутера, свитча и стороннего софта.

Скрипт автоматизирует поднятие штатного Internet Connection Sharing (ICS) при раздаче с USB-модема (RNDIS) и обходит типовые ошибки на урезанных сборках Windows 10/11.

### Как это работает

Настройка ICS через `ncpa.cpl` или стандартные командлеты PowerShell регулярно ломается на кастомных сборках Windows:

1. **Без зависимости от WMI/CIM.** В lite-сборках Windows 10/11 (включая 26H2) часто вырезаны сетевые WMI-провайдеры, из-за чего `Get-NetAdapter` и `New-NetNat` падают с `Invalid class`. Скрипт опрашивает интерфейсы напрямую через .NET (`System.Net.NetworkInformation`) и настраивает IPv4 через `netsh`.
2. **Обход ошибки `0x8000FFFF (E_UNEXPECTED)`.** Служба мобильного хот-спота (`icssvc`) занимает внутренние ключи реестра ICS и блокирует вызов `EnableSharing()` в COM-интерфейсе `HNetCfg.HNetShare`. Перед запуском раздачи скрипт останавливает `icssvc` и сбрасывает целевой LAN-порт в чистый DHCP.
3. **Сброс зависшего link-local (`169.254.x.x`) на клиенте.** После назначения `192.168.137.1` и запуска `SharedAccess` скрипт кратковременно перезапускает LAN-интерфейс (`admin=disable` → `admin=enable`), чтобы клиентский ПК сразу отправил `DHCP Discover` и получил IP без перетыкания кабеля.

### Использование

На клиентском ПК (ПК2) в свойствах IPv4 должно стоять автоматическое получение IP и DNS (стандартные настройки Windows).

1. Подключите интернет к хосту (например, USB-модем смартфона) и соедините оба ПК патч-кордом RJ-45 (Auto-MDI/MDIX поддерживает прямой обжим).
2. Запустите `internet_share.cmd` (права администратора запрашиваются автоматически; язык интерфейса определяется по системе и переключается в меню).
3. Пункты меню:
   - `1` — выбрать WAN-адаптер (источник интернета) и LAN-адаптер (порт на второй ПК) для запуска ICS.
   - `2` — остановить `SharedAccess`, снять флаги ICS и вернуть сетевую карту хоста в режим DHCP.
   - `3` — вывести список активных адаптеров и текущих IPv4-адресов.
   - `4` — переключить язык интерфейса (`RU` / `EN`).

После включения раздачи окно скрипта можно закрыть — служба `SharedAccess` продолжит маршрутизировать трафик в фоне.

### Проверка со стороны хоста

Windows на клиентском ПК по умолчанию назначает прямому кабельному линку профиль `Public` и отбрасывает входящий ICMP, поэтому обычный `ping` с хоста до клиента не пройдёт. Проверить работу можно по ARP-таблице и счётчикам NAT:

```cmd
arp -a
netstat -s -p ip
```

- В `arp -a` под интерфейсом `192.168.137.1` должна появиться динамическая запись клиента (например, `192.168.137.2`).
- В `netstat -s -p ip` рост значения `Направлено датаграмм` (`Forwarded Datagrams`) подтверждает активную пересылку пакетов через NAT.

### Лицензия

Проект распространяется под лицензией [MIT](LICENSE).
