# Windows PowerShell 5.1; run in current process so PATH is immediately usable.
$ErrorActionPreference = 'Stop'
function Refresh-BridgePath {
    $cargoHome = if ($env:CARGO_HOME) { $env:CARGO_HOME } else { Join-Path $env:USERPROFILE '.cargo' }
    $candidates = @((Join-Path $cargoHome 'bin'))
    foreach ($base in @($env:ProgramFiles, ${env:ProgramFiles(x86)}, (Join-Path $env:LOCALAPPDATA 'Programs'))) {
        if ($base) { $candidates += (Join-Path $base 'Git\cmd') }
    }
    $paths = @($candidates) + @($env:Path -split ';') + @([Environment]::GetEnvironmentVariable('Path','Machine') -split ';') + @([Environment]::GetEnvironmentVariable('Path','User') -split ';')
    $env:Path = (($paths | Where-Object { $_ } | Select-Object -Unique) -join ';')
}
function Invoke-BridgeTool([string]$Exe, [string[]]$Arguments) {
    $old = $ErrorActionPreference
    try {
        $ErrorActionPreference = 'Continue'
        & $Exe @Arguments
        $code = $LASTEXITCODE
    } finally { $ErrorActionPreference = $old }
    if ($code -ne 0) { throw "$Exe failed (exit $code). See console output." }
}
Refresh-BridgePath
if (!(Get-Command git.exe -ErrorAction SilentlyContinue)) {
    Write-Host '[DEPENDENCY] Installing Git for Windows via winget...'
    if (!(Get-Command winget.exe -ErrorAction SilentlyContinue)) { throw 'Git missing and winget unavailable. Install Git from https://git-scm.com/install/windows and rerun.' }
    Invoke-BridgeTool 'winget.exe' @('install','--id','Git.Git','--exact','--source','winget','--silent','--accept-package-agreements','--accept-source-agreements','--disable-interactivity')
    Refresh-BridgePath
}
if (!(Get-Command git.exe -ErrorAction SilentlyContinue)) { throw 'Git installed but git.exe not found. Restart installer.' }
if (!(Get-Command rustup.exe -ErrorAction SilentlyContinue)) {
    Write-Host '[DEPENDENCY] Installing Rust and Cargo (official rustup x64 MSVC)...'
    $dir = Join-Path $env:TEMP ('CDRnBRIDGE-rustup-'+[guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Path $dir | Out-Null
    try {
        $file = Join-Path $dir 'rustup-init.exe'
        [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
        Invoke-WebRequest -UseBasicParsing -Uri 'https://static.rust-lang.org/rustup/dist/x86_64-pc-windows-msvc/rustup-init.exe' -OutFile $file
        Invoke-BridgeTool $file @('-y','--profile','minimal','--default-host','x86_64-pc-windows-msvc','--default-toolchain','stable','--no-modify-path')
    } finally { Remove-Item -LiteralPath $dir -Recurse -Force -ErrorAction SilentlyContinue }
    Refresh-BridgePath
}
if (!(Get-Command rustup.exe -ErrorAction SilentlyContinue)) { throw 'rustup.exe not found after installation.' }
$toolchain = 'stable-x86_64-pc-windows-msvc'
$installed = @(& rustup.exe toolchain list)
if (!($installed -match '^stable-x86_64-pc-windows-msvc(\s|$)')) {
    Invoke-BridgeTool 'rustup.exe' @('toolchain','install',$toolchain,'--profile','minimal')
}
Refresh-BridgePath
$rustVersion = & rustup.exe run $toolchain rustc --version
if ($LASTEXITCODE -ne 0 -or $rustVersion -notmatch 'rustc (\d+\.\d+\.\d+)') { throw 'Cannot verify Rust compiler version.' }
if ([version]$Matches[1] -lt [version]'1.89.0') {
    Invoke-BridgeTool 'rustup.exe' @('update',$toolchain)
}
Invoke-BridgeTool 'rustup.exe' @('run',$toolchain,'rustc','--version')
Invoke-BridgeTool 'rustup.exe' @('run',$toolchain,'cargo','--version')
Invoke-BridgeTool 'git.exe' @('--version')
Write-Host '[DEPENDENCY] Git, Rust and Cargo ready.' -ForegroundColor Green
