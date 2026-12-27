param([ValidateSet('', 'Install', 'Uninstall')][string]$Action = '')

$script:TaskName = 'NetworkRepair'
$script:ProgramDir = Join-Path $env:ProgramFiles 'NetworkRepair'
$script:LogDir = Join-Path $env:ProgramData 'NetworkRepair'

function Test-Admin {
    $me = [Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()
    $me.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Get-MonitorProcess {
    $script = Join-Path $script:ProgramDir 'monitor.ps1'
    Get-CimInstance Win32_Process -Filter "Name = 'powershell.exe'" |
        Where-Object { $_.CommandLine -and $_.CommandLine.Contains($script) }
}

# SYSTEM writes here: ordinary users can read the log but not replace the folder's files.
function Protect-LogDir {
    & icacls.exe $script:LogDir /setowner '*S-1-5-32-544' | Out-Null
    & icacls.exe $script:LogDir /inheritance:r /grant:r '*S-1-5-18:(OI)(CI)F' '*S-1-5-32-544:(OI)(CI)F' '*S-1-5-32-545:(OI)(CI)RX' | Out-Null
    if ($LASTEXITCODE -ne 0) { throw 'Não foi possível proteger a pasta do log.' }
}

function Remove-Monitor {
    if (Get-ScheduledTask -TaskName $script:TaskName -ErrorAction SilentlyContinue) {
        Stop-ScheduledTask -TaskName $script:TaskName
        Unregister-ScheduledTask -TaskName $script:TaskName -Confirm:$false
    }
    foreach ($process in @(Get-MonitorProcess)) {
        Stop-Process -Id $process.ProcessId -Force -ErrorAction SilentlyContinue
    }
}

function Install-Monitor {
    $ErrorActionPreference = 'Stop'
    Remove-Monitor
    New-Item -ItemType Directory -Force $script:ProgramDir, $script:LogDir | Out-Null
    Copy-Item "$PSScriptRoot\core.ps1", "$PSScriptRoot\monitor.ps1" $script:ProgramDir -Force
    Protect-LogDir

    $file = Join-Path $script:ProgramDir 'monitor.ps1'
    $task = @{
        TaskName    = $script:TaskName
        Description = 'Reinicia a placa Ethernet quando a internet cai.'
        Action      = New-ScheduledTaskAction -Execute "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe" `
            -Argument "-NoProfile -NonInteractive -WindowStyle Hidden -ExecutionPolicy Bypass -File `"$file`""
        # The one-minute trigger brings back a monitor that stopped; IgnoreNew drops it while one runs.
        Trigger     = @(
            (New-ScheduledTaskTrigger -AtStartup),
            (New-ScheduledTaskTrigger -Once -At (Get-Date) -RepetitionInterval (New-TimeSpan -Minutes 1))
        )
        Principal   = New-ScheduledTaskPrincipal -UserId 'SYSTEM' -LogonType ServiceAccount -RunLevel Highest
        Settings    = New-ScheduledTaskSettingsSet -MultipleInstances IgnoreNew -ExecutionTimeLimit ([TimeSpan]::Zero) `
            -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries
    }
    Register-ScheduledTask @task | Out-Null
    Start-ScheduledTask -TaskName $script:TaskName
}

function Uninstall-Monitor {
    $ErrorActionPreference = 'Stop'
    Remove-Monitor
    if (Test-Path $script:ProgramDir) { Remove-Item $script:ProgramDir -Recurse -Force }
}

# Returns the exit code. Without administrator rights it runs itself again through the Windows prompt.
function Invoke-Setup([string]$Action) {
    $done, $nothing = if ($Action -eq 'Install') { 'Monitor instalado e em execução.', 'Nada foi instalado.' }
    else { "Monitor removido. O log continua em $script:LogDir.", 'Nada foi removido.' }

    if (Test-Admin) {
        try { & "$Action-Monitor" | Out-Null; return 0 }
        catch {
            Write-Host "Erro: $_"
            Read-Host 'Pressione Enter para fechar' | Out-Null
            return 1
        }
    }
    try {
        $arguments = "-NoProfile -ExecutionPolicy Bypass -File `"$PSScriptRoot\setup.ps1`" -Action $Action"
        $elevated = Start-Process powershell.exe -Verb RunAs -ArgumentList $arguments -Wait -PassThru -ErrorAction Stop
    } catch {
        Write-Host "Permissão de administrador recusada. $nothing"
        return 1
    }
    if ($elevated.ExitCode -ne 0) {
        Write-Host 'A operação falhou e pode ter ficado incompleta. Tente de novo.'
        return 1
    }
    Write-Host $done
    return 0
}

if ($Action) { exit (Invoke-Setup $Action) }
