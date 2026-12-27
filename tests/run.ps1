param([string]$Name = '*')
[Console]::OutputEncoding = [Text.Encoding]::UTF8
Import-Module Pester -RequiredVersion 3.4.0
$result = Invoke-Pester -Script $PSScriptRoot -TestName $Name -PassThru
"$($result.PassedCount) passed, $($result.FailedCount) failed"
if ($result.FailedCount -gt 0 -or $result.PassedCount -eq 0) { exit 1 }
