param([string]$Output)
$ErrorActionPreference='Stop'
$commit='e0b22bb2a0d59390b594473e471eb478549b4cf8'
. (Join-Path $PSScriptRoot 'bootstrap.ps1')
$cache=Join-Path $env:LOCALAPPDATA ('CDRnBRIDGE\tracedraw-'+$commit)
$repo=Join-Path $cache 'source'
New-Item -ItemType Directory -Force -Path $cache | Out-Null
function GitRun { & git.exe @args; if($LASTEXITCODE -ne 0){throw "Git failed: $args"} }
if(!(Test-Path (Join-Path $repo '.git'))){
 New-Item -ItemType Directory -Force -Path $repo | Out-Null
 GitRun -C $repo init
 GitRun -C $repo remote add origin https://github.com/tracedraw/tracedraw.git
}
GitRun -C $repo fetch --depth=1 origin $commit
GitRun -C $repo checkout --detach $commit
$actual=(& git.exe -C $repo rev-parse HEAD).Trim()
if($actual -ne $commit){throw 'TraceDraw revision mismatch'}
$examples=Join-Path $repo 'crates\cdr\examples'
New-Item -ItemType Directory -Force -Path $examples | Out-Null
Copy-Item (Join-Path $PSScriptRoot 'bridge.rs') (Join-Path $examples 'cdrnbridge_engine.rs') -Force
$target=Join-Path $cache 'target'
Push-Location $repo
try {
 & rustup.exe run stable-x86_64-pc-windows-msvc cargo build --locked --release -p tracedraw-cdr --example cdrnbridge_engine --target x86_64-pc-windows-msvc --target-dir $target
 if($LASTEXITCODE -ne 0){throw 'TraceDraw engine build failed. Check Rust/MSVC and dependency output.'}
} finally {Pop-Location}
New-Item -ItemType Directory -Force -Path (Split-Path $Output -Parent) | Out-Null
Copy-Item (Join-Path $target 'x86_64-pc-windows-msvc\release\examples\cdrnbridge_engine.exe') $Output -Force
foreach($name in @('LICENSE-MIT','LICENSE-APACHE')){Copy-Item (Join-Path $repo $name) (Join-Path (Split-Path $Output -Parent) ('TraceDraw-'+$name)) -Force}
