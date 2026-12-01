$ErrorActionPreference='Stop'
$dir=Join-Path $env:LOCALAPPDATA 'CDRnBRIDGE\logs'
New-Item -ItemType Directory -Force -Path $dir | Out-Null
$log=Join-Path $dir ('install-'+(Get-Date -Format 'yyyyMMdd-HHmmssfff')+'-'+$PID+'.log')
$started=$false; $code=1
try {
 Start-Transcript -Path $log -ErrorAction Stop | Out-Null
 $started=$true
 Write-Host "Installer log: $log"
 & powershell.exe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot 'install.ps1')
 $code=$LASTEXITCODE
 Write-Host "Installer exit code: $code"
} catch { Write-Host $_.Exception.Message -ForegroundColor Red }
finally { if($started){Stop-Transcript | Out-Null} }
exit $code
