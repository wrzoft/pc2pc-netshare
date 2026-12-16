@echo off
chcp 65001 >nul
net session >nul 2>&1 || (powershell -NoProfile -Command "Start-Process -FilePath '%~f0' -Verb RunAs" & exit /b)
powershell -NoProfile -ExecutionPolicy Bypass -Command "$c = Get-Content -LiteralPath '%~f0' -Raw -Encoding UTF8; $p = $c -split '___PS_START___[ \t]*\r?\n', 2; if ($p.Count -lt 2) { throw 'Marker not found' }; Invoke-Expression $p[1]"
if %errorlevel% neq 0 pause
exit /b
___PS_START___
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
[Console]::InputEncoding  = [System.Text.Encoding]::UTF8

$Lang = if ((Get-UICulture).TwoLetterISOLanguageName -eq 'ru') { 'RU' } else { 'EN' }

$T = @{
    EN = @{
        Title         = "Internet Share (PC1 -> PC2 via ICS)"
        NoAdapters    = "No active network adapters found!"
        ActiveList    = "Active network adapters:"
        NoIP          = "no IP"
        NeedTwo       = "At least 2 active adapters are required (WAN internet source + LAN port to PC2)."
        PromptWan     = "Enter WAN adapter index (with internet)"
        PromptLan     = "Enter LAN adapter index (RJ-45 to PC2)"
        InvalidIdx    = "Error: invalid or identical adapter numbers."
        Step1         = "[1/4] Stopping conflicting services (icssvc) and resetting '{0}' to DHCP..."
        Step2         = "[2/4] Starting SharedAccess service..."
        Step3         = "[3/4] Enabling ICS: '{0}' -> '{1}'..."
        ErrMatch      = "Failed to match selected adapters in HNetShare."
        Step4         = "[4/4] Bouncing '{0}' interface so PC2 acquires IP immediately..."
        DoneEnable    = "DONE! ICS sharing is active. No configuration needed on PC2."
        ErrIcs        = "ICS error: {0}"
        DisStep1      = "[1/2] Disabling Internet Connection Sharing..."
        DisStep2      = "[2/2] Restoring 192.168.137.1 adapters to DHCP..."
        RestoredDhcp  = "  -> '{0}' restored to DHCP."
        DoneDisable   = "DONE! Sharing disabled."
        MenuHeader    = "   INTERNET SHARING CONTROL (PC1 -> PC2)      "
        StatusActive  = "   STATUS: ICS ACTIVE (192.168.137.1)         "
        Menu1         = "  [1] Enable internet sharing (ICS)"
        Menu2         = "  [2] Disable sharing and restore DHCP"
        Menu3         = "  [3] Show active adapters and IPs"
        Menu4         = "  [4] Language / Язык: EN -> RU"
        Menu0         = "  [0] Exit"
        PromptChoice  = "Select action"
        InvalidChoice = "Invalid option."
        PressEnter    = "Press Enter to continue..."
    }
    RU = @{
        Title         = "Раздача интернета (ПК1 -> ПК2 через ICS)"
        NoAdapters    = "Нет активных сетевых подключений!"
        ActiveList    = "Активные сетевые адаптеры:"
        NoIP          = "нет IP"
        NeedTwo       = "Нужно минимум 2 активных адаптера (источник интернета + порт на ПК2)."
        PromptWan     = "Введите номер адаптера С ИНТЕРНЕТОМ (WAN)"
        PromptLan     = "Введите номер адаптера НА ВТОРОЙ ПК (кабель RJ-45)"
        InvalidIdx    = "Ошибка: введены неверные или одинаковые номера."
        Step1         = "[1/4] Останавливаем конфликтующие службы (icssvc) и сбрасываем '{0}' в DHCP..."
        Step2         = "[2/4] Запускаем службу общего доступа SharedAccess..."
        Step3         = "[3/4] Включаем общий доступ: '{0}' -> '{1}'..."
        ErrMatch      = "Не удалось сопоставить выбранные адаптеры в HNetShare."
        Step4         = "[4/4] Переподключаем порт '{0}', чтобы ПК2 сразу получил IP..."
        DoneEnable    = "ГОТОВО! Раздача через ICS включена. Настройки на ПК2 не требуются."
        ErrIcs        = "Ошибка ICS: {0}"
        DisStep1      = "[1/2] Отключаем общий доступ к интернету..."
        DisStep2      = "[2/2] Возвращаем адаптеры с 192.168.137.1 в режим DHCP..."
        RestoredDhcp  = "  -> '{0}' возвращён в DHCP."
        DoneDisable   = "ГОТОВО! Раздача отключена."
        MenuHeader    = "   УПРАВЛЕНИЕ РАЗДАЧЕЙ ИНТЕРНЕТА (ПК1 -> ПК2) "
        StatusActive  = "   СТАТУС: ICS АКТИВЕН (192.168.137.1)        "
        Menu1         = "  [1] Включить раздачу интернета (ICS)"
        Menu2         = "  [2] Отключить раздачу и вернуть DHCP"
        Menu3         = "  [3] Показать активные адаптеры и IP"
        Menu4         = "  [4] Язык / Language: RU -> EN"
        Menu0         = "  [0] Выход"
        PromptChoice  = "Выберите действие"
        InvalidChoice = "Неверный пункт меню."
        PressEnter    = "Нажмите Enter для продолжения..."
    }
}

function Wait-Enter {
    Read-Host $T[$Lang].PressEnter | Out-Null
}

function Get-ActiveAdapters {
    $list = @()
    $nics = [System.Net.NetworkInformation.NetworkInterface]::GetAllNetworkInterfaces() |
        Where-Object {
            $_.OperationalStatus -eq 'Up' -and
            $_.NetworkInterfaceType -ne 'Loopback' -and
            $_.Description -notmatch 'Loopback|Pseudo|Teredo|6to4|isatap|WAN Miniport|Kernel Debug'
        }
    foreach ($nic in $nics) {
        $ipv4 = $nic.GetIPProperties().UnicastAddresses |
            Where-Object { $_.Address.AddressFamily -eq 'InterNetwork' } |
            Select-Object -First 1
        $ipStr = if ($ipv4) { $ipv4.Address.IPAddressToString } else { $T[$Lang].NoIP }
        $list += [PSCustomObject]@{
            Name        = $nic.Name
            Description = $nic.Description
            IPv4        = $ipStr
        }
    }
    return ,$list
}

function Show-Adapters {
    $adapters = Get-ActiveAdapters
    if ($adapters.Count -eq 0) {
        Write-Host $T[$Lang].NoAdapters -ForegroundColor Red
        return @()
    }
    Write-Host "`n$($T[$Lang].ActiveList)" -ForegroundColor Cyan
    Write-Host "--------------------------------------------------------------------------"
    for ($i = 0; $i -lt $adapters.Count; $i++) {
        $ad = $adapters[$i]
        Write-Host (" [{0}] {1,-16} | {2,-38} | IP: {3}" -f ($i + 1), $ad.Name, $ad.Description, $ad.IPv4)
    }
    Write-Host "--------------------------------------------------------------------------"
    return ,$adapters
}

function Enable-ICS {
    $adapters = Show-Adapters
    if ($adapters.Count -lt 2) {
        Write-Host $T[$Lang].NeedTwo -ForegroundColor Red
        return
    }

    $srcIdx = Read-Host "`n$($T[$Lang].PromptWan)"
    $dstIdx = Read-Host $T[$Lang].PromptLan

    if (-not ($srcIdx -as [int]) -or -not ($dstIdx -as [int]) -or
        [int]$srcIdx -lt 1 -or [int]$srcIdx -gt $adapters.Count -or
        [int]$dstIdx -lt 1 -or [int]$dstIdx -gt $adapters.Count -or
        $srcIdx -eq $dstIdx) {
        Write-Host $T[$Lang].InvalidIdx -ForegroundColor Red
        return
    }

    $inet = $adapters[[int]$srcIdx - 1]
    $lan  = $adapters[[int]$dstIdx - 1]

    Write-Host ("`n" + ($T[$Lang].Step1 -f $lan.Name)) -ForegroundColor Yellow
    sc.exe stop icssvc 2>$null | Out-Null
    sc.exe stop SharedAccess 2>$null | Out-Null
    netsh interface ipv4 set address name="$($lan.Name)" source=dhcp 2>$null | Out-Null
    netsh interface ipv4 set dnsservers name="$($lan.Name)" source=dhcp 2>$null | Out-Null
    Start-Sleep -Seconds 2

    Write-Host $T[$Lang].Step2 -ForegroundColor Yellow
    sc.exe config SharedAccess start= auto 2>$null | Out-Null
    sc.exe start SharedAccess 2>$null | Out-Null
    Start-Sleep -Seconds 1

    Write-Host ($T[$Lang].Step3 -f $inet.Name, $lan.Name) -ForegroundColor Yellow
    try {
        regsvr32 /s hnetcfg.dll
        $m = New-Object -ComObject HNetCfg.HNetShare

        $srcConn = $null
        $dstConn = $null
        foreach ($conn in $m.EnumEveryConnection) {
            $cfg = $m.INetSharingConfigurationForINetConnection.Invoke($conn)
            if ($cfg.SharingEnabled) { $cfg.DisableSharing() }

            $props = $m.NetConnectionProps.Invoke($conn)
            if ($props.Name -eq $inet.Name) { $srcConn = $conn }
            if ($props.Name -eq $lan.Name)  { $dstConn = $conn }
        }

        if (-not $srcConn -or -not $dstConn) {
            throw $T[$Lang].ErrMatch
        }

        $m.INetSharingConfigurationForINetConnection.Invoke($srcConn).EnableSharing(0)
        $m.INetSharingConfigurationForINetConnection.Invoke($dstConn).EnableSharing(1)

        Write-Host ($T[$Lang].Step4 -f $lan.Name) -ForegroundColor Yellow
        netsh interface set interface name="$($lan.Name)" admin=disable 2>$null | Out-Null
        Start-Sleep -Seconds 2
        netsh interface set interface name="$($lan.Name)" admin=enable 2>$null | Out-Null
        Start-Sleep -Seconds 3

        Write-Host "`n$($T[$Lang].DoneEnable)" -ForegroundColor Green
        Show-Adapters | Out-Null
    }
    catch {
        Write-Host ("`n" + ($T[$Lang].ErrIcs -f $_.Exception.Message)) -ForegroundColor Red
    }
}

function Disable-ICS {
    Write-Host "`n$($T[$Lang].DisStep1)" -ForegroundColor Yellow
    try {
        regsvr32 /s hnetcfg.dll
        $m = New-Object -ComObject HNetCfg.HNetShare
        foreach ($conn in $m.EnumEveryConnection) {
            $cfg = $m.INetSharingConfigurationForINetConnection.Invoke($conn)
            if ($cfg.SharingEnabled) { $cfg.DisableSharing() }
        }
    } catch { }
    sc.exe stop SharedAccess 2>$null | Out-Null

    Write-Host $T[$Lang].DisStep2 -ForegroundColor Yellow
    foreach ($ad in (Get-ActiveAdapters)) {
        if ($ad.IPv4 -eq "192.168.137.1") {
            netsh interface ipv4 set address name="$($ad.Name)" source=dhcp 2>$null | Out-Null
            netsh interface ipv4 set dnsservers name="$($ad.Name)" source=dhcp 2>$null | Out-Null
            Write-Host ($T[$Lang].RestoredDhcp -f $ad.Name) -ForegroundColor Green
        }
    }
    Write-Host "`n$($T[$Lang].DoneDisable)" -ForegroundColor Cyan
}

while ($true) {
    $Host.UI.RawUI.WindowTitle = $T[$Lang].Title
    Clear-Host
    $icsActive = (Get-ActiveAdapters | Where-Object { $_.IPv4 -eq "192.168.137.1" }).Count -gt 0

    Write-Host "==============================================" -ForegroundColor Cyan
    Write-Host $T[$Lang].MenuHeader -ForegroundColor Cyan
    Write-Host "==============================================" -ForegroundColor Cyan
    if ($icsActive) {
        Write-Host $T[$Lang].StatusActive -ForegroundColor Green
        Write-Host "==============================================" -ForegroundColor Cyan
    }
    Write-Host $T[$Lang].Menu1
    Write-Host $T[$Lang].Menu2
    Write-Host $T[$Lang].Menu3
    Write-Host $T[$Lang].Menu4
    Write-Host $T[$Lang].Menu0
    Write-Host "==============================================" -ForegroundColor Cyan

    $choice = Read-Host $T[$Lang].PromptChoice
    switch ($choice) {
        "1" { Enable-ICS; Wait-Enter }
        "2" { Disable-ICS; Wait-Enter }
        "3" { Show-Adapters | Out-Null; Wait-Enter }
        "4" { $Lang = if ($Lang -eq 'EN') { 'RU' } else { 'EN' } }
        "0" { exit }
        default { Write-Host $T[$Lang].InvalidChoice -ForegroundColor Red; Start-Sleep -Seconds 1 }
    }
}
