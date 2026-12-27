. "$PSScriptRoot\..\src\core.ps1"

# Simulated PC: each test moves the clock and says whether the internet is up.
function Reset-Pc {
    $script:LogPath = Join-Path $TestDrive "$([guid]::NewGuid()).log"
    $script:tick = 1000.0; $script:slept = 0.0; $script:up = $true; $script:admin = 1
    $script:restarts = @(); $script:enables = @()
    $script:state = New-MonitorState
}
function Step-Check([double]$Seconds = 10) { $script:tick += $Seconds; Invoke-MonitorCheck $script:state }
function Skip-Grace { Step-Check 60 }
function Read-Log { if (Test-Path $script:LogPath) { @(Get-Content $script:LogPath -Encoding UTF8) } else { @() } }
$stamp = '^\d{4}-\d\d-\d\d \d\d:\d\d:\d\d '

function Use-FakePc {
    Mock Get-Tick { $script:tick }
    Mock Get-SleptSeconds { $script:slept }
    Mock Test-Internet { $script:up }
    Mock Get-RouterStatus { 'não respondeu' }
    Mock Get-NetAdapter { [pscustomobject]@{ Name = 'Ethernet'; InterfaceAdminStatus = $script:admin; DriverVersionString = '1168.30.508.2026' } }
    Mock Restart-NetAdapter { $script:restarts += [pscustomobject]@{ Name = "$Name"; Tick = $script:tick } }
    Mock Enable-NetAdapter { $script:enables += "$Name" }
}

Describe 'first failure' {
    Use-FakePc
    It 'restarts once on the first failed check and not on the next ones' {
        Reset-Pc; Skip-Grace
        $script:up = $false
        Step-Check; $script:restarts.Count | Should Be 1
        Step-Check; Step-Check; $script:restarts.Count | Should Be 1
    }
    It 'does not restart while the internet is up' {
        Reset-Pc; Skip-Grace; Step-Check; Step-Check
        $script:restarts.Count | Should Be 0
    }
}

Describe 'ten minute wait' {
    Use-FakePc
    It 'restarts again 600 seconds after the last restart, not at 599' {
        Reset-Pc; Skip-Grace; $script:up = $false
        Step-Check
        Step-Check 599; $script:restarts.Count | Should Be 1
        Step-Check 1; $script:restarts.Count | Should Be 2
        Step-Check 599; $script:restarts.Count | Should Be 2
        Step-Check 1; $script:restarts.Count | Should Be 3
    }
}

Describe 'new outage after recovery' {
    Use-FakePc
    It 'restarts without the wait' {
        Reset-Pc; Skip-Grace; $script:up = $false; Step-Check
        $script:up = $true; Step-Check
        $script:up = $false; Step-Check
        $script:restarts.Count | Should Be 2
    }
}

Describe 'grace period' {
    Use-FakePc
    It 'leaves the adapter alone for 60 seconds after the monitor starts' {
        Reset-Pc; $script:up = $false
        Step-Check 59; $script:restarts.Count | Should Be 0
        Step-Check 1; $script:restarts.Count | Should Be 1
    }
    It 'leaves the adapter alone for 60 seconds after the PC wakes' {
        Reset-Pc; Skip-Grace
        $script:up = $false; $script:slept += 30
        Step-Check 30; $script:restarts.Count | Should Be 0
        Step-Check 59; $script:restarts.Count | Should Be 0
        Step-Check 1; $script:restarts.Count | Should Be 1
    }
}

Describe 'sleep during a check' {
    Use-FakePc
    It 'leaves the adapter alone for 60 seconds after a wake in the middle of the probe' {
        Reset-Pc; Skip-Grace
        Mock Test-Internet { if (-not $script:napped) { $script:napped = $true; $script:tick += 3600; $script:slept += 3600 }; $false }
        $script:napped = $false
        Step-Check; $script:restarts.Count | Should Be 0
        Step-Check 59; $script:restarts.Count | Should Be 0
        Step-Check 1; $script:restarts.Count | Should Be 1
    }
}

Describe 'only Ethernet' {
    Use-FakePc
    It 'names Ethernet in every restart' {
        Reset-Pc; Skip-Grace; $script:up = $false; Step-Check; Step-Check 600
        ($script:restarts | ForEach-Object { $_.Name }) -join ',' | Should Be 'Ethernet,Ethernet'
    }
}

Describe 'outage start log' {
    Use-FakePc
    It 'writes one line with date, time and router status' {
        Reset-Pc; Skip-Grace; $script:up = $false; Step-Check; Step-Check
        $lines = @(Read-Log | Where-Object { $_ -match 'Internet caiu' })
        $lines.Count | Should Be 1
        $lines[0] | Should Match ($stamp + 'Internet caiu\. Roteador: não respondeu\.$')
    }
    It 'marks an outage seen right after start or wake' {
        Reset-Pc; $script:up = $false; Step-Check
        @(Read-Log)[0] | Should Match 'Roteador: não respondeu\. O PC acabou de ligar ou acordar\.$'
    }
}

Describe 'restart log' {
    Use-FakePc
    It 'writes the result of a restart that worked' {
        Reset-Pc; Skip-Grace; $script:up = $false; Step-Check
        @(Read-Log)[1] | Should Match ($stamp + 'Placa reiniciada: ok\.$')
    }
}

Describe 'recovery log' {
    Use-FakePc
    It 'writes the outage duration in seconds' {
        Reset-Pc; Skip-Grace; $script:up = $false; Step-Check; Step-Check 25
        $script:up = $true; Step-Check 12; Step-Check
        $lines = @(Read-Log | Where-Object { $_ -match 'Internet voltou' })
        $lines.Count | Should Be 1
        $lines[0] | Should Match ($stamp + 'Internet voltou\. Duração da queda: 37 segundos\.$')
    }
}

Describe 'disabled by the user' {
    Use-FakePc
    It 'leaves the adapter disabled' {
        Reset-Pc; Skip-Grace; $script:admin = 2; $script:up = $false
        Step-Check; Step-Check 600
        $script:restarts.Count | Should Be 0
        $script:enables.Count | Should Be 0
    }
}

Describe 'enabled again by the user' {
    Use-FakePc
    It 'waits 60 seconds from the last time the adapter was seen disabled' {
        Reset-Pc; Skip-Grace; $script:admin = 2; $script:up = $false
        1..12 | ForEach-Object { Step-Check }
        $script:admin = 1
        Step-Check 59; $script:restarts.Count | Should Be 0
        Step-Check 1; $script:restarts.Count | Should Be 1
    }
}

Describe 'missing adapter' {
    Use-FakePc
    It 'logs once and keeps checking' {
        Mock Get-NetAdapter { }
        Reset-Pc; Skip-Grace; $script:up = $false; Step-Check; Step-Check
        @(Read-Log | Where-Object { $_ -match 'Placa "Ethernet" não encontrada' }).Count | Should Be 1
        $script:up = $true; Step-Check
        @(Read-Log | Where-Object { $_ -match 'Internet voltou' }).Count | Should Be 1
    }
}

Describe 'failed restart' {
    Use-FakePc
    Mock Restart-NetAdapter { $script:restarts += 1; throw 'driver ocupado' }
    It 'enables the adapter and logs the error' {
        Reset-Pc; Skip-Grace; $script:up = $false; Step-Check
        $script:enables -join ',' | Should Be 'Ethernet'
        @(Read-Log)[1] | Should Match ($stamp + 'Placa reiniciada: falhou \(driver ocupado\)')
    }
    It 'tries to enable again when its own restart left the adapter disabled' {
        Mock Enable-NetAdapter { $script:enables += "$Name"; throw 'ainda ocupado' }
        Reset-Pc; Skip-Grace; $script:up = $false; Step-Check
        $script:admin = 2; Step-Check 600
        $script:enables.Count | Should Be 2
    }
    # Leaves a failed restart behind: the adapter is disabled and the monitor knows it was its own doing.
    function Fail-RestartAndEnable {
        Mock Enable-NetAdapter { $script:enables += "$Name"; throw 'ainda ocupado' }
        Reset-Pc; Skip-Grace; $script:up = $false; Step-Check
        $script:admin = 2; $script:enables = @(); $script:restarts = @()
    }
    It 'restarts in a new outage after the adapter came back another way' {
        Fail-RestartAndEnable
        $script:admin = 1; $script:up = $true; Step-Check
        $script:up = $false; Step-Check
        $script:restarts.Count | Should Be 1
    }
    It 'respects an adapter the user disabled after the internet returned' {
        Fail-RestartAndEnable
        $script:admin = 1; $script:up = $true; Step-Check
        $script:admin = 2; $script:up = $false; Step-Check
        $script:enables.Count | Should Be 0
    }
    It 'respects an adapter the user disabled after it was seen enabled in the same outage' {
        Fail-RestartAndEnable
        $script:admin = 1; Step-Check
        $script:admin = 2; Step-Check 600
        $script:enables.Count | Should Be 0
    }
    It 'respects an adapter the user disabled right after the monitor enabled it' {
        Fail-RestartAndEnable
        Mock Enable-NetAdapter { $script:enables += "$Name" }
        Step-Check 600; $script:enables.Count | Should Be 1
        Step-Check 600; $script:enables.Count | Should Be 1
    }
}

Describe 'start log' {
    Use-FakePc
    It 'writes the driver version' {
        Reset-Pc
        Start-Monitor -MaxChecks 0
        @(Read-Log)[0] | Should Match ($stamp + 'Monitor iniciado\. Driver da placa "Ethernet": 1168\.30\.508\.2026\.$')
    }
}

Describe 'check interval' {
    Use-FakePc
    It 'starts checks 10 seconds apart, probe time included' {
        Reset-Pc
        $script:starts = @()
        Mock Test-Internet { $script:starts += $script:tick; $script:tick += 3; $true }
        Mock Start-Sleep { $script:tick += $Milliseconds / 1000 }
        Start-Monitor -MaxChecks 3
        ($script:starts | ForEach-Object { $_ - $script:starts[0] }) -join ',' | Should Be '0,10,20'
    }
    It 'survives an unexpected error in one check' {
        Reset-Pc
        $script:calls = 0
        Mock Test-Internet { $script:calls++; if ($script:calls -eq 1) { throw 'boom' }; $true }
        Mock Start-Sleep { $script:tick += 10 }
        Start-Monitor -MaxChecks 2
        $script:calls | Should Be 2
    }
}
