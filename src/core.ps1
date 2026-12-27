$script:AdapterName = 'Ethernet'
$script:LogPath = Join-Path $env:ProgramData 'NetworkRepair\monitor.log'
$script:MaxLogBytes = 1MB

function Write-MonitorLog([string]$Message) {
    # A log problem must never stop the monitor.
    try {
        $file = Get-Item -LiteralPath $script:LogPath -ErrorAction SilentlyContinue
        if ($file -and $file.Length -ge $script:MaxLogBytes) {
            $old = Join-Path (Split-Path $script:LogPath) 'monitor.old.log'
            Move-Item -LiteralPath $script:LogPath -Destination $old -Force -ErrorAction Stop
        }
        $line = '{0:yyyy-MM-dd HH:mm:ss} {1}' -f (Get-Date), $Message
        Add-Content -LiteralPath $script:LogPath -Value $line -Encoding UTF8 -ErrorAction Stop
    } catch { }
}

function Test-Internet {
    param(
        [string[]]$Endpoints = @('1.1.1.1:443', '8.8.8.8:443'),
        [int]$TimeoutMs = 3000
    )
    $clients = @()
    $pending = @()
    try {
        foreach ($endpoint in $Endpoints) {
            $address, $port = $endpoint -split ':'
            $client = New-Object Net.Sockets.TcpClient
            $clients += $client
            try { $pending += $client.ConnectAsync($address, [int]$port) } catch { }
        }
        $watch = [Diagnostics.Stopwatch]::StartNew()
        while ($pending.Count -gt 0) {
            $left = $TimeoutMs - $watch.ElapsedMilliseconds
            if ($left -le 0) { return $false }
            $done = [Threading.Tasks.Task]::WaitAny([Threading.Tasks.Task[]]$pending, [int]$left)
            if ($done -lt 0) { return $false }
            if ($pending[$done].Status -eq 'RanToCompletion') { return $true }
            $finished = $pending[$done]
            $pending = @($pending | Where-Object { $_ -ne $finished })
        }
        return $false
    } finally {
        foreach ($client in $clients) { $client.Close() }
    }
}

function Get-RouterStatus {
    $route = Get-NetRoute -InterfaceAlias $script:AdapterName -DestinationPrefix '0.0.0.0/0' -ErrorAction SilentlyContinue |
        Sort-Object RouteMetric | Select-Object -First 1
    if (-not $route) { return 'sem rota' }
    $ping = New-Object Net.NetworkInformation.Ping
    try {
        if ($ping.Send($route.NextHop, 1000).Status -eq 'Success') { return 'respondeu' }
    } catch { } finally { $ping.Dispose() }
    return 'não respondeu'
}

Add-Type -Namespace NetworkRepair -Name Clock -MemberDefinition @'
[DllImport("kernel32.dll")] public static extern ulong GetTickCount64();
[DllImport("kernel32.dll")] public static extern bool QueryUnbiasedInterruptTime(out ulong time);
'@

# Seconds since boot, sleep included. Unlike Get-Date, it never jumps when Windows corrects the clock.
function Get-Tick { [NetworkRepair.Clock]::GetTickCount64() / 1000 }

# Seconds the PC has spent asleep since boot: it only grows across a sleep.
function Get-SleptSeconds {
    $awake = [uint64]0
    [void][NetworkRepair.Clock]::QueryUnbiasedInterruptTime([ref]$awake)
    [NetworkRepair.Clock]::GetTickCount64() / 1000 - $awake / 10000000
}

function New-MonitorState {
    @{
        GraceUntil    = (Get-Tick) + 60
        Slept         = Get-SleptSeconds
        OutageSince   = $null   # tick of the first failed check, $null while the internet is up
        LastRestart   = $null   # tick of the last restart in this outage
        MissingLogged = $false
        EnableFailed  = $false  # our own restart left the adapter disabled
    }
}

function Restart-Ethernet($State) {
    if ($State.EnableFailed) {
        try {
            Enable-NetAdapter -Name $script:AdapterName -Confirm:$false -ErrorAction Stop
            $State.EnableFailed = $false
            Write-MonitorLog 'Placa habilitada: ok.'
        } catch { Write-MonitorLog "Placa habilitada: falhou ($($_.Exception.Message))." }
        return
    }
    try {
        Restart-NetAdapter -Name $script:AdapterName -Confirm:$false -ErrorAction Stop
        Write-MonitorLog 'Placa reiniciada: ok.'
    } catch {
        Write-MonitorLog "Placa reiniciada: falhou ($($_.Exception.Message))."
        try { Enable-NetAdapter -Name $script:AdapterName -Confirm:$false -ErrorAction Stop }
        catch {
            $State.EnableFailed = $true
            Write-MonitorLog "Placa habilitada: falhou ($($_.Exception.Message))."
        }
    }
}

function Invoke-MonitorCheck($State) {
    $up = Test-Internet
    $now = Get-Tick
    # Measured after the probe, so a sleep in the middle of it counts too.
    $slept = Get-SleptSeconds
    if ($slept - $State.Slept -gt 1) { $State.GraceUntil = $now + 60 }
    $State.Slept = $slept

    if ($up) {
        if ($null -ne $State.OutageSince) {
            Write-MonitorLog "Internet voltou. Duração da queda: $([math]::Round($now - $State.OutageSince)) segundos."
        }
        $State.OutageSince = $null
        $State.LastRestart = $null
        $State.EnableFailed = $false
        return
    }

    $inGrace = $now -lt $State.GraceUntil
    if ($null -eq $State.OutageSince) {
        $State.OutageSince = $now
        $note = if ($inGrace) { ' O PC acabou de ligar ou acordar.' } else { '' }
        Write-MonitorLog "Internet caiu. Roteador: $(Get-RouterStatus).$note"
    }
    $adapter = Get-NetAdapter -Name $script:AdapterName -ErrorAction SilentlyContinue
    if ($adapter -and $adapter.InterfaceAdminStatus -ne 2) { $State.EnableFailed = $false }
    # InterfaceAdminStatus 2 = disabled. Once the user enables it again, it gets time to connect.
    if ($adapter -and $adapter.InterfaceAdminStatus -eq 2 -and -not $State.EnableFailed) {
        $State.GraceUntil = $now + 60
        return
    }
    if ($inGrace) { return }
    if ($null -ne $State.LastRestart -and $now - $State.LastRestart -lt 600) { return }
    if (-not $adapter) {
        if (-not $State.MissingLogged) { Write-MonitorLog "Placa `"$script:AdapterName`" não encontrada." }
        $State.MissingLogged = $true
        return
    }
    $State.MissingLogged = $false

    Restart-Ethernet $State
    $State.LastRestart = Get-Tick
}

function Start-Monitor([int]$MaxChecks = -1) {
    $state = New-MonitorState
    $adapter = Get-NetAdapter -Name $script:AdapterName -ErrorAction SilentlyContinue
    $driver = if ($adapter) { $adapter.DriverVersionString } else { 'placa não encontrada' }
    Write-MonitorLog "Monitor iniciado. Driver da placa `"$script:AdapterName`": $driver."

    $lastError = $null
    for ($i = 0; $i -ne $MaxChecks; $i++) {
        $started = Get-Tick
        try { Invoke-MonitorCheck $state; $lastError = $null }
        catch {
            if ("$_" -ne $lastError) { Write-MonitorLog "Erro na verificação: $_" }
            $lastError = "$_"
        }
        $wait = 10 - ((Get-Tick) - $started)
        if ($wait -gt 0) { Start-Sleep -Milliseconds ($wait * 1000) }
    }
}
