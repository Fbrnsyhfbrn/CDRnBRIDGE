param([string]$CorelPrograms = '', [string]$EngineExe = '', [switch]$Deploy, [string]$Payload = '')
$ErrorActionPreference='Stop'
 . (Join-Path $PSScriptRoot 'discovery.ps1')
$targets=@(Get-CorelTargets $CorelPrograms)
$eligible=@($targets|Where-Object Eligible|Sort-Object Major,Programs -Unique)
if(!$eligible.Count){$targets|Format-Table Major,Version,Machine,Programs; throw 'No eligible CorelDRAW x64 installation. Use -CorelPrograms with the executable directory.'}
if($CorelPrograms -or $Deploy){$selected=$eligible[0]} else {
 $ready=@(); $skipped=@()
 foreach($target in $eligible){
  try {
   $null=Get-CorelSdkFile $target.Programs 'Corel.Interop.VGCore.dll'
   $null=Get-CorelSdkFile $target.Programs 'VGCoreAuto.tlb'
   $ready+=$target
  } catch {
   $skipped+=$target.Programs
   Write-Host ('[SKIP] SDK v'+$target.Major+' | '+$target.Programs+' | '+$_.Exception.Message) -ForegroundColor Yellow
  }
 }
 if(!$ready.Count){throw 'No complete CorelDRAW SDK found. Check installed SDK files.'}
 for($i=0;$i -lt $ready.Count;$i++){Write-Host ("[{0}] SDK v{1} | {2}" -f ($i+1),$ready[$i].Major,$ready[$i].Programs)}
 $answer=Read-Host 'Select version number (A = all available versions, including 2026; Enter = all)'
 if([string]::IsNullOrWhiteSpace($answer) -or $answer -match '^[aA]$'){
  $ok=@(); $failed=@()
  foreach($target in $ready){
   Write-Host ("[TRY] SDK v{0} | {1}" -f $target.Major,$target.Programs)
   $arguments=@('-NoProfile','-ExecutionPolicy','Bypass','-File',$PSCommandPath,'-CorelPrograms',$target.Programs)
   if($EngineExe){$arguments+=@('-EngineExe',$EngineExe)}
   try {
    & powershell.exe @arguments
    if($LASTEXITCODE -ne 0){throw "Child installer exit code $LASTEXITCODE"}
    $ok+=$target.Programs
   } catch {
    $failed+=$target.Programs
    Write-Host ('[FAILED] '+$target.Programs+' | '+$_.Exception.Message+' | Continuing.') -ForegroundColor Yellow
   }
  }
  Write-Host ("Summary: installed={0}; skipped={1}; failed={2}" -f $ok.Count,$skipped.Count,$failed.Count)
  foreach($path in $ok){Write-Host "[INSTALLED] $path" -ForegroundColor Green}
  foreach($path in $skipped){Write-Host "[SKIPPED] $path" -ForegroundColor Yellow}
  foreach($path in $failed){Write-Host "[FAILED] $path" -ForegroundColor Yellow}
  if(!$ok.Count){throw 'No target installed successfully. Check installed SDK files.'}
  exit 0
 }
 $index=0; if(![int]::TryParse($answer,[ref]$index) -or $index -lt 1 -or $index -gt $ready.Count){throw 'Invalid selection.'}; $selected=$ready[$index-1]
}
$programs=$selected.Programs
$major=$selected.Major
Write-Host "Target SDK v$major ($($selected.Version)) x64"
if(Get-Process CorelDRW -ErrorAction SilentlyContinue){throw 'Close CorelDRAW completely and run installer again.'}
$dest=Join-Path $programs 'Addons\CDRnBRIDGE'
if($Deploy){
 if(!(Test-Path (Join-Path $Payload 'engine\cdrnbridge_engine.exe')) -or !(Test-Path (Join-Path $Payload 'CDRnBRIDGE.cpg')) -or !(Test-Path (Join-Path $Payload 'CDRnBRIDGE.Addon.dll'))){throw 'Incomplete payload.'}
 $backup=$null
 if(Test-Path $dest){
  if(!(Test-Path (Join-Path $dest 'Coreldrw.addon')) -or !(Test-Path (Join-Path $dest 'CDRnBRIDGE.cpg'))){throw 'Existing folder is not a recognized CDRnBRIDGE installation.'}
  $backup=Join-Path $env:LOCALAPPDATA ('CDRnBRIDGE\backup-v'+$major+'-'+[guid]::NewGuid().ToString('N'))
  New-Item -ItemType Directory -Path (Split-Path $backup -Parent) -Force | Out-Null
  Move-Item -LiteralPath $dest -Destination $backup
 }
 try {
  New-Item -ItemType Directory -Path $dest -Force | Out-Null
  Copy-Item -Path (Join-Path $Payload '*') -Destination $dest -Recurse -Force
  Get-ChildItem $dest -Recurse -File | Unblock-File
  Write-Host "Installed: $dest"
  if($backup){Write-Host "Previous installation backed up: $backup"}
 } catch {
  if(Test-Path $dest){Remove-Item -LiteralPath $dest -Recurse -Force}
  if($backup){Move-Item -LiteralPath $backup -Destination $dest}
  throw
 }
 exit 0
}
Write-Host "Detected: $programs"
$interop=Get-CorelSdkFile $programs 'Corel.Interop.VGCore.dll'
$tlb=Get-CorelSdkFile $programs 'VGCoreAuto.tlb'
$framework=Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319'
$csc=Join-Path $framework 'csc.exe'
if(!(Test-Path $csc)){throw '.NET Framework C# compiler missing.'}
$build=Join-Path $env:LOCALAPPDATA ('CDRnBRIDGE\addon-build-v'+$major+'-'+[guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path (Join-Path $build 'engine') -Force | Out-Null
$references=@($interop.FullName,(Join-Path $framework 'System.Xaml.dll'),(Join-Path $framework 'System.IO.Compression.dll'),(Join-Path $framework 'System.IO.Compression.FileSystem.dll'),(Join-Path $framework 'WPF\WindowsBase.dll'),(Join-Path $framework 'WPF\PresentationCore.dll'),(Join-Path $framework 'WPF\PresentationFramework.dll'))
foreach($r in $references){if(!(Test-Path $r)){throw "Missing assembly: $r"}}
$compilerArgs=@('/nologo','/target:library','/platform:x64','/optimize+','/langversion:5',('/out:'+(Join-Path $build 'CDRnBRIDGE.Addon.dll')))+@($references | ForEach-Object { '/reference:'+$_ })+@(Join-Path $PSScriptRoot 'host\DockerUI.cs')
& $csc @compilerArgs
if($LASTEXITCODE -ne 0){throw 'Add-on compilation failed. Send compiler output.'}
# Build native startup host against the installed Corel type library.
$vswhere=Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio\Installer\vswhere.exe'
$vc=$null
if(Test-Path $vswhere){
 $vs=& $vswhere -latest -products '*' -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath | Select-Object -First 1
 if($vs){$vc=Join-Path $vs 'VC\Auxiliary\Build\vcvars64.bat'}
}
if(!$vc -or !(Test-Path $vc)){throw 'Native auto-start requires MSVC x64. Open Visual Studio Installer > Modify > Desktop development with C++ and Windows SDK. No files deployed.'}
if(!$EngineExe){ . (Join-Path $PSScriptRoot 'engine\bootstrap.ps1') }
Write-Host "Interop: $($interop.FullName)"
Write-Host "Type library: $($tlb.FullName)"
Copy-Item $tlb.FullName (Join-Path $build 'VGCoreAuto.tlb')
Copy-Item (Join-Path $PSScriptRoot 'host\startup.cpp') $build
# Keep native stderr inside CMD, not PowerShell 5.1's error stream.
$nativeLog=Join-Path $build 'native-build.log'
@"
@echo off
setlocal
 echo [STEP] Initializing MSVC: "$vc"
call "$vc"
if errorlevel 1 exit /b 11
cd /d "%~dp0"
if errorlevel 1 exit /b 16
 echo [STEP] Verifying compiler and SDK tools
where cl.exe
if errorlevel 1 exit /b 12
where link.exe
if errorlevel 1 exit /b 13
 echo [STEP] Build directory: "%CD%"
if not exist startup.cpp exit /b 14
if not exist VGCoreAuto.tlb exit /b 15
 echo [STEP] Compiling CPG against selected SDK
cl /nologo /std:c++17 /EHsc /O2 /MT /DUNICODE /D_UNICODE /LD startup.cpp /link /OUT:CDRnBRIDGE.cpg ole32.lib oleaut32.lib comsuppw.lib uuid.lib
exit /b %errorlevel%
"@ | Set-Content (Join-Path $build 'build-native.cmd') -Encoding Default
# Use a relative batch path and disable CMD AutoRun to avoid nested quoting.
Write-Host "Native build directory: $build"
Write-Host "Full native log: $nativeLog"
Push-Location -LiteralPath $build
try {
 $nativeExit=-1
 $previousPreference=$ErrorActionPreference
 try {
  $ErrorActionPreference='Continue'
  & $env:ComSpec /d /c 'build-native.cmd > native-build.log 2>&1'
  $nativeExit=$LASTEXITCODE
 } finally { $ErrorActionPreference=$previousPreference }
} finally { Pop-Location }
if(Test-Path -LiteralPath $nativeLog){Get-Content -LiteralPath $nativeLog | ForEach-Object {Write-Host $_}}
Write-Host "Native build exit code: $nativeExit"
if($nativeExit -ne 0 -or !(Test-Path (Join-Path $build 'CDRnBRIDGE.cpg'))){throw "Native startup compilation failed (exit $nativeExit). Full log: $nativeLog"}
Copy-Item (Join-Path $PSScriptRoot 'host\*.xslt') $build
Copy-Item (Join-Path $PSScriptRoot 'host\Coreldrw.addon') $build
# Build the independent engine after MSVC is verified. Cargo uses the installed MSVC toolchain.
$enginePath=Join-Path $build 'engine\cdrnbridge_engine.exe'
if($EngineExe){Copy-Item -LiteralPath $EngineExe -Destination $enginePath -Force} else {
 & (Join-Path $PSScriptRoot 'engine\build-engine.ps1') -Output $enginePath
}
if(!(Test-Path $enginePath)){throw 'TraceDraw engine not built.'}
# Deploy only runtime files.
$payloadDir=Join-Path $build 'payload'; New-Item -ItemType Directory -Path $payloadDir | Out-Null
foreach($name in @('CDRnBRIDGE.Addon.dll','CDRnBRIDGE.cpg','Coreldrw.addon','AppUI.xslt','UserUI.xslt')){Copy-Item -LiteralPath (Join-Path $build $name) -Destination $payloadDir -Recurse}
Copy-Item -LiteralPath (Join-Path $build 'engine') -Destination $payloadDir -Recurse
[ordered]@{sdkMajor=$major; corelVersion=$selected.Version; programs=$programs; interop=$interop.FullName; typeLibrary=$tlb.FullName; release='0.7.2-diagnostics'; builtAt=(Get-Date -Format o)} | ConvertTo-Json | Set-Content (Join-Path $payloadDir 'build-info.json') -Encoding UTF8
$argsLine='-NoProfile -ExecutionPolicy Bypass -File "'+$PSCommandPath+'" -Deploy -CorelPrograms "'+$programs+'" -Payload "'+$payloadDir+'"'
$p=Start-Process powershell.exe -ArgumentList $argsLine -Verb RunAs -Wait -PassThru
if($p.ExitCode -ne 0){throw 'Elevated installation failed.'}
Write-Host 'Installed. Restart CorelDRAW. Check startup log and Window > Dockers > CDRnBRIDGE.' -ForegroundColor Green
