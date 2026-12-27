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
