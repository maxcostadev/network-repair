. "$PSScriptRoot\..\src\core.ps1"

function New-Listener {
    $l = New-Object Net.Sockets.TcpListener([Net.IPAddress]::Loopback, 0)
    $l.Start()
    $l
}

Describe 'internet targets' {
    It 'probes 1.1.1.1:443 and 8.8.8.8:443 with a 3-second timeout by default' {
        $p = (Get-Command Test-Internet).ScriptBlock.Ast.Body.ParamBlock.Parameters
        ($p | Where-Object { $_.Name.VariablePath.UserPath -eq 'Endpoints' }).DefaultValue.SafeGetValue() -join ',' | Should Be '1.1.1.1:443,8.8.8.8:443'
        ($p | Where-Object { $_.Name.VariablePath.UserPath -eq 'TimeoutMs' }).DefaultValue.SafeGetValue() | Should Be 3000
    }
    It 'gives up on unreachable targets when the timeout ends' {
        $w = [Diagnostics.Stopwatch]::StartNew()
        Test-Internet -Endpoints '192.0.2.1:443', '198.51.100.7:443' -TimeoutMs 1000 | Should Be $false
        $w.ElapsedMilliseconds | Should BeLessThan 2500
    }
}

Describe 'one target is enough' {
    $l = New-Listener
    $open = "127.0.0.1:$($l.LocalEndpoint.Port)"
    It 'is up when only the first answers' { Test-Internet -Endpoints $open, '192.0.2.1:443' -TimeoutMs 1000 | Should Be $true }
    It 'is up when only the second answers' { Test-Internet -Endpoints '192.0.2.1:443', $open -TimeoutMs 1000 | Should Be $true }
    It 'is down when both refuse' {
        $l.Stop()
        Test-Internet -Endpoints $open, $open -TimeoutMs 1000 | Should Be $false
    }
}

Describe 'router status' {
    It 'reports a router that answers' {
        Mock Get-NetRoute { [pscustomobject]@{ NextHop = '127.0.0.1'; RouteMetric = 0 } }
        Get-RouterStatus | Should Be 'respondeu'
        Assert-MockCalled Get-NetRoute -ParameterFilter { $InterfaceAlias -eq 'Ethernet' }
    }
    It 'reports a router that does not answer' {
        Mock Get-NetRoute { [pscustomobject]@{ NextHop = '192.0.2.1'; RouteMetric = 0 } }
        Get-RouterStatus | Should Be 'não respondeu'
    }
    It 'reports a missing route' {
        Mock Get-NetRoute { }
        Get-RouterStatus | Should Be 'sem rota'
    }
}

Describe 'log rotation' {
    $script:LogPath = Join-Path $TestDrive 'monitor.log'
    $old = Join-Path $TestDrive 'monitor.old.log'
    It 'keeps writing below 1 MB' {
        [IO.File]::WriteAllText($script:LogPath, 'a' * 1048000)
        Write-MonitorLog 'x'
        Test-Path $old | Should Be $false
    }
    It 'renames at 1 MB, replaces the previous old file and starts a new log' {
        [IO.File]::WriteAllText($old, 'previous')
        [IO.File]::WriteAllText($script:LogPath, 'b' * 1048576)
        Write-MonitorLog 'fresh line'
        (Get-Item $old).Length | Should Be 1048576
        $lines = @(Get-Content $script:LogPath -Encoding UTF8)
        $lines.Count | Should Be 1
        $lines[0] | Should Match '^\d{4}-\d\d-\d\d \d\d:\d\d:\d\d fresh line$'
    }
}

Describe 'log write failure' {
    It 'does not stop the caller' {
        $script:LogPath = Join-Path $TestDrive 'folder'
        New-Item -ItemType Directory $script:LogPath | Out-Null
        { Write-MonitorLog 'x' } | Should Not Throw
    }
}
