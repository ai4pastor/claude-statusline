# ══════════════════════════════════════════════════════════════════════
#  A4P statusline — 윈도우 설치 도우미
#
#  이 파일은 직접 설치하지 않습니다. 윈도우에 이미 깔려 있는
#  Git Bash 또는 WSL 을 찾아서 install.sh 로 넘겨줄 뿐입니다.
#
#  사용법 (PowerShell 에서)
#    .\install.ps1
#    .\install.ps1 -Yes        확인 질문 없이
#    .\install.ps1 -DryRun     무엇이 바뀔지만 보기
# ══════════════════════════════════════════════════════════════════════

param(
  [switch]$Yes,
  [switch]$DryRun
)

$ErrorActionPreference = "Stop"

function Say-Ok   ($m) { Write-Host "  [OK] $m"   -ForegroundColor Green }
function Say-Warn ($m) { Write-Host "  [!]  $m"   -ForegroundColor Yellow }
function Say-Bad  ($m) { Write-Host "  [X] $m"    -ForegroundColor Red }

Write-Host ""
Write-Host "A4P statusline 설치 (윈도우)" -ForegroundColor White
Write-Host "네트워크 전송·데이터 수집 없음 · 설정 변경 전 자동 백업" -ForegroundColor DarkGray
Write-Host ""

# ── bash 찾기 ────────────────────────────────────────────────────
$bashCandidates = @(
  "$env:ProgramFiles\Git\bin\bash.exe",
  "${env:ProgramFiles(x86)}\Git\bin\bash.exe",
  "$env:LOCALAPPDATA\Programs\Git\bin\bash.exe"
)

$bash = $null
foreach ($c in $bashCandidates) {
  if (Test-Path $c) { $bash = $c; break }
}
if (-not $bash) {
  $cmd = Get-Command bash.exe -ErrorAction SilentlyContinue
  if ($cmd) { $bash = $cmd.Source }
}

if (-not $bash) {
  Say-Bad "Git Bash 를 찾지 못했습니다."
  Write-Host ""
  Write-Host "  Claude Code 상태줄은 bash 로 동작합니다."
  Write-Host "  아래 명령으로 Git for Windows 를 설치한 뒤, 이 설치를 다시 실행해 주세요:"
  Write-Host ""
  Write-Host "    winget install Git.Git" -ForegroundColor Cyan
  Write-Host ""
  exit 1
}
Say-Ok "bash 찾음: $bash"

# ── jq 확인 (없으면 안내만) ──────────────────────────────────────
$jq = Get-Command jq.exe -ErrorAction SilentlyContinue
if (-not $jq) {
  Say-Warn "jq 가 없는 것 같습니다. 없으면 설치가 중단됩니다."
  Write-Host "       설치 명령:  winget install jqlang.jq" -ForegroundColor Cyan
} else {
  Say-Ok "jq 있음"
}

# ── install.sh 넘기기 ────────────────────────────────────────────
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$installSh = Join-Path $here "install.sh"
if (-not (Test-Path $installSh)) {
  Say-Bad "install.sh 를 같은 폴더에서 찾지 못했습니다: $here"
  exit 1
}

# 윈도우 경로 → bash 경로 (C:\a\b → /c/a/b)
$shPath = $installSh -replace '\\', '/'
if ($shPath -match '^([A-Za-z]):/(.*)$') {
  $shPath = "/" + $matches[1].ToLower() + "/" + $matches[2]
}

$shArgs = @()
if ($Yes)    { $shArgs += "--yes" }
if ($DryRun) { $shArgs += "--dry-run" }

Write-Host ""
& $bash $shPath @shArgs
exit $LASTEXITCODE
