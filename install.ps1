# Sets up the crew on Windows: finds Git Bash, then runs install.sh in it with the same options.
#   powershell -ExecutionPolicy Bypass -File install.ps1 --graphify --browser
$ErrorActionPreference = 'Stop'

# Plain "bash" is usually the one that belongs to WSL, so look in the folder Git came from.
$bash = $env:CLAUDE_CODE_GIT_BASH_PATH
if (-not $bash -and (Get-Command git -ErrorAction SilentlyContinue)) {
  $dir = git --exec-path
  while ($dir -and -not (Test-Path "$dir/bin/bash.exe")) { $dir = Split-Path $dir }
  if ($dir) { $bash = "$dir/bin/bash.exe" }
}
if (-not $bash -or -not (Test-Path $bash)) {
  Write-Host 'Install Git for Windows first, then run this again in a new window:'
  Write-Host '  winget install --id Git.Git -e'
  exit 1
}

& $bash "$PSScriptRoot/install.sh" @args
exit $LASTEXITCODE
