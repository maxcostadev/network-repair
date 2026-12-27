. "$PSScriptRoot\..\src\setup.ps1"

function Use-FakeWindows {
    $script:calls = @(); $script:taskExists = $false; $script:registered = @()
    $script:ProgramDir = Join-Path $TestDrive "$([guid]::NewGuid())"
    $script:LogDir = Join-Path $TestDrive "$([guid]::NewGuid())"
    Mock Get-ScheduledTask { if ($script:taskExists) { [pscustomobject]@{ TaskName = 'NetworkRepair' } } }
    Mock Stop-ScheduledTask { $script:calls += "stop:$TaskName" }
    Mock Unregister-ScheduledTask { $script:calls += "unregister:$TaskName"; $script:taskExists = $false }
    Mock Register-ScheduledTask {
        $script:calls += "register:$TaskName"; $script:taskExists = $true
        $script:registered += [pscustomobject]@{ Action = $Action; Trigger = $Trigger; Principal = $Principal; Settings = $Settings }
    }
    Mock Start-ScheduledTask { $script:calls += "start:$TaskName" }
    Mock Get-MonitorProcess { }
    Mock Protect-LogDir { }
}

Describe 'install registers and starts' {
    Use-FakeWindows
    It 'copies the program, registers the task, then starts it' {
        Install-Monitor
        $script:calls -join ' ' | Should Be 'register:NetworkRepair start:NetworkRepair'
        (Get-ChildItem $script:ProgramDir | ForEach-Object { $_.Name }) -join ',' | Should Be 'core.ps1,monitor.ps1'
        Test-Path $script:LogDir | Should Be $true
        $script:registered[0].Action.Arguments | Should Match ([regex]::Escape("-File `"$(Join-Path $script:ProgramDir 'monitor.ps1')`""))
    }
}

Describe 'task runs at startup' {
    Use-FakeWindows
    Install-Monitor
    $task = $script:registered[0]
    It 'has a startup trigger' { @($task.Trigger | Where-Object { $_.CimClass.CimClassName -eq 'MSFT_TaskBootTrigger' }).Count | Should Be 1 }
    It 'runs as SYSTEM, which needs no signed-in user' {
        # The account name is localized (SISTEMA); its SID is not.
        (New-Object Security.Principal.NTAccount $task.Principal.UserId).Translate([Security.Principal.SecurityIdentifier]).Value | Should Be 'S-1-5-18'
        "$($task.Principal.LogonType)" | Should Be 'ServiceAccount'
    }
    It 'hides the window' { $task.Action.Arguments | Should Match '-WindowStyle Hidden' }
    It 'has no time limit and runs on battery' {
        $task.Settings.ExecutionTimeLimit | Should Be 'PT0S'
        $task.Settings.DisallowStartIfOnBatteries | Should Be $false
        $task.Settings.StopIfGoingOnBatteries | Should Be $false
    }
}

Describe 'restarts within a minute' {
    Use-FakeWindows
    Install-Monitor
    $task = $script:registered[0]
    It 'fires every minute and is ignored while the monitor runs' {
        @($task.Trigger | Where-Object { $_.Repetition.Interval -eq 'PT1M' -and -not $_.Repetition.Duration }).Count | Should Be 1
        "$($task.Settings.MultipleInstances)" | Should Be 'IgnoreNew'
    }
}

Describe 'declined prompt' {
    It 'says nothing was installed' {
        Mock Test-Admin { $false }
        Mock Start-Process { throw (New-Object ComponentModel.Win32Exception 1223) }
        $script:said = @()
        Mock Write-Host { $script:said += "$Object" }
        Invoke-Setup 'Install' | Should Be 1
        $script:said -join ' ' | Should Match 'Nada foi instalado'
    }
}

Describe 'reinstall' {
    Use-FakeWindows
    It 'stops the old monitor before registering the only task' {
        $script:taskExists = $true
        $script:old = $true
        Mock Get-MonitorProcess { if ($script:old) { [pscustomobject]@{ ProcessId = 999999 } } }
        Mock Stop-Process { $script:calls += "kill:$Id"; $script:old = $false }
        Install-Monitor
        $script:calls -join ' ' | Should Be 'stop:NetworkRepair unregister:NetworkRepair kill:999999 register:NetworkRepair start:NetworkRepair'
    }
}

Describe 'uninstall' {
    Use-FakeWindows
    It 'removes the task and the program and keeps the log' {
        Install-Monitor
        Set-Content (Join-Path $script:LogDir 'monitor.log') 'history'
        $script:calls = @()
        Uninstall-Monitor
        $script:calls -join ' ' | Should Be 'stop:NetworkRepair unregister:NetworkRepair'
        Test-Path $script:ProgramDir | Should Be $false
        Get-Content (Join-Path $script:LogDir 'monitor.log') | Should Be 'history'
    }
}

Describe 'program folder' {
    . "$PSScriptRoot\..\src\setup.ps1"
    It 'is inside Program Files' { $script:ProgramDir | Should Be 'C:\Program Files\NetworkRepair' }
}
