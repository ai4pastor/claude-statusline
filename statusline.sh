#!/bin/bash
# ══════════════════════════════════════════════════════════════════════
#  Claude Code 상태줄  (A4P statusline)
#
#  이 파일은 "본체" 입니다. 업데이트할 때 통째로 교체됩니다.
#  ★ 설정은 여기서 고치지 마세요 → ~/.claude/statusline.conf 를 고치세요.
#    (본체를 고치면 업데이트할 때 전부 날아갑니다)
#
#  의존성: bash + jq
#    · macOS 15+ 는 jq 가 기본 탑재 (/usr/bin/jq, Apple 서명)
#    · node·npm·nvm 필요 없음 / 네트워크 접속 없음 / 데이터 수집 없음
#
#  지원: macOS · Linux · Windows(Git Bash / WSL)
# ══════════════════════════════════════════════════════════════════════

STATUSLINE_VERSION="1.3.0"


# ╔══════════════════════════════════════════════════════════════════╗
# ║  1. 기본값                                                        ║
# ║     비워둔 값은 THEME 이 결정합니다.                              ║
# ║     ~/.claude/statusline.conf 에서 지정하면 그쪽이 항상 이깁니다. ║
# ╚══════════════════════════════════════════════════════════════════╝

# 테마: full = 전부(기본) / simple = 꼭 필요한 것만 / minimal = 모델+컨텍스트만
THEME="full"

# 표시 항목 (빈 값이면 THEME 이 결정, 1=켬 0=끔)
SHOW_MODEL=""
SHOW_CONTEXT=""
SHOW_DIR=""
SHOW_GIT=""
SHOW_COST=""
SHOW_RATE_5H=""
SHOW_RATE_7D=""
SHOW_RATE_MODEL=""
SHOW_EFFORT=""

# 줄 나누기
TWO_LINES=""          # 빈 값이면 THEME 이 결정
LINE2_ITEMS="cost rate5h rate7d ratemodel effort"

# 한도를 "막대 + 속도 마커" 로 볼 항목 (나머지는 "9% → 4h31m" 글자로)
#   막대 안의 │ 는 "지금쯤이면 여기까지 써도 되는 위치"(경과 시간)입니다.
#   채운 칸이 │ 를 넘어섰다 = 예산보다 빨리 쓰는 중.
PACE_BAR="rate7d ratemodel"
PACE_TOL=10           # 경과보다 이 %p 이상 앞서면 '빠름'(▲), 뒤지면 '여유'(▼) — 한도 색도 이 기준
RATE_ETA=1            # 한도 뒤에 "→ 3d5h" (리셋까지 남은 시간) 표시. 0 이면 숨김

# 한도(5시간·주간·모델별) 색을 정하는 기준
#   pace  = 리셋까지 남은 시간에 견준 속도 (기본)
#           빨강 = 시간보다 빨리 쓰는 중 / 노랑 = 시간과 거의 같은 속도 / 초록 = 더 써도 됨
#           90%를 넘었어도 리셋이 곧이면 노랑, 100%(한도 도달)는 언제나 빨강입니다.
#   level = 사용률 % 만으로 (WARN_AT·CRIT_AT — 1.3.0 까지의 방식)
RATE_COLOR="pace"

# 이모지 (터미널 폰트에 따라 □ 로 깨지면 0 으로)
USE_EMOJI=1

# 컨텍스트 알림
ENABLE_ALERT=1
ALERT_1=80
ALERT_2=90
ALERT_ACTION="/compact"

# 모양
BAR_WIDTH=10
BAR_FULL=""           # 빈 값이면 USE_EMOJI 에 따라 자동
BAR_EMPTY=""
SEP=" · "
DIR_STYLE="base"      # base = 폴더명만 / full = 전체 경로
WARN_AT=60            # 이 % 넘으면 노랑
CRIT_AT=80            # 이 % 넘으면 빨강

# 색 구성: dark = 어두운 배경용(기본) / light = 밝은 배경용
#          universal = 밝은 배경·어두운 배경 어디서나 읽히는 중간 톤
#   터미널이 배경색을 알려주지 않으므로 자동 감지가 안 됩니다. 직접 골라주세요.
#   흰 배경인데 글자가 흐릿하면 light, 배경을 자주 바꾸면 universal 로 두세요.
COLOR_SCHEME="dark"

# 개별 색 (비워두면 COLOR_SCHEME 이 결정). ANSI 코드를 직접 넣어도 됩니다.
C_MODEL="" C_BAR_OK="" C_BAR_WARN="" C_BAR_CRIT=""
C_DIR="" C_GIT="" C_COST="" C_DIM="" C_BAR_EMPTY=""
C_OFF=$'\033[0m'


# ╔══════════════════════════════════════════════════════════════════╗
# ║  2. 사용자 설정 불러오기                                          ║
# ╚══════════════════════════════════════════════════════════════════╝

STATUSLINE_CONF="${STATUSLINE_CONF:-$HOME/.claude/statusline.conf}"
export STATUSLINE_CONF   # --config 가 자기 자신을 다시 부를 때 같은 파일을 보게
[ -f "$STATUSLINE_CONF" ] && . "$STATUSLINE_CONF" 2>/dev/null

# 테마로 빈 항목 채우기 (사용자가 지정한 값은 건드리지 않습니다)
case "$THEME" in
  full)     t_model=1 t_ctx=1 t_dir=1 t_git=1 t_cost=1 t_r5=1 t_r7=1 t_rm=1 t_fx=1 t_2l=1 ;;
  minimal)  t_model=1 t_ctx=1 t_dir=0 t_git=0 t_cost=0 t_r5=0 t_r7=0 t_rm=0 t_fx=0 t_2l=0 ;;
  *)        t_model=1 t_ctx=1 t_dir=1 t_git=1 t_cost=0 t_r5=1 t_r7=0 t_rm=1 t_fx=0 t_2l=0 ;;
esac
SHOW_MODEL="${SHOW_MODEL:-$t_model}"
SHOW_CONTEXT="${SHOW_CONTEXT:-$t_ctx}"
SHOW_DIR="${SHOW_DIR:-$t_dir}"
SHOW_GIT="${SHOW_GIT:-$t_git}"
SHOW_COST="${SHOW_COST:-$t_cost}"
SHOW_RATE_5H="${SHOW_RATE_5H:-$t_r5}"
SHOW_RATE_7D="${SHOW_RATE_7D:-$t_r7}"
SHOW_RATE_MODEL="${SHOW_RATE_MODEL:-$t_rm}"
SHOW_EFFORT="${SHOW_EFFORT:-$t_fx}"
TWO_LINES="${TWO_LINES:-$t_2l}"

# 색 채우기 — 밝은 배경에서는 진한 색을 씁니다 (연한 색은 흰 바탕에서 안 읽힘)
# k_empty = 막대의 빈 칸. 채운 칸과 같은 색이면 경계가 뭉개져 막대를 읽을 수 없습니다.
if [ "$COLOR_SCHEME" = "light" ]; then
  k_model=$'\033[1;35m'    k_ok=$'\033[38;5;28m'   k_warn=$'\033[38;5;130m'
  k_crit=$'\033[1;31m'     k_dir=$'\033[38;5;25m'  k_git=$'\033[38;5;94m'
  k_cost=$'\033[38;5;22m'  k_dim=$'\033[38;5;240m' k_empty=$'\033[38;5;247m'
elif [ "$COLOR_SCHEME" = "universal" ]; then
  # 중간 명도만 씁니다 — 흰 배경에서도 검은 배경에서도 대비가 남습니다.
  # 밝은 파스텔(155·227)과 아주 진한 색(22·28)을 모두 피하는 게 요점입니다.
  k_model=$'\033[1;38;5;134m' k_ok=$'\033[38;5;35m'   k_warn=$'\033[38;5;172m'
  k_crit=$'\033[38;5;160m'    k_dir=$'\033[38;5;33m'  k_git=$'\033[38;5;130m'
  k_cost=$'\033[38;5;29m'     k_dim=$'\033[38;5;244m' k_empty=$'\033[38;5;245m'
else
  k_model=$'\033[1;95m'    k_ok=$'\033[38;5;155m' k_warn=$'\033[38;5;227m'
  k_crit=$'\033[1;31m'     k_dir=$'\033[38;5;111m' k_git=$'\033[38;5;180m'
  k_cost=$'\033[38;5;150m' k_dim=$'\033[90m'      k_empty=$'\033[38;5;240m'
fi
C_MODEL="${C_MODEL:-$k_model}"   C_BAR_OK="${C_BAR_OK:-$k_ok}"
C_BAR_WARN="${C_BAR_WARN:-$k_warn}" C_BAR_CRIT="${C_BAR_CRIT:-$k_crit}"
C_DIR="${C_DIR:-$k_dir}"         C_GIT="${C_GIT:-$k_git}"
C_COST="${C_COST:-$k_cost}"      C_DIM="${C_DIM:-$k_dim}"
C_BAR_EMPTY="${C_BAR_EMPTY:-$k_empty}"

# 아이콘 — 이모지를 끄면 글자로 대체합니다.
# 설정 파일에서 I_GIT 등을 직접 지정하면 그 값이 이깁니다 (Nerd Font 글리프 등).
if [ "$USE_EMOJI" = 1 ]; then
  I_DIR="${I_DIR-📁 }" I_GIT="${I_GIT-⎇ }" I_COST="${I_COST-💰 }" I_5H="${I_5H-🕐 }"
  I_7D="${I_7D-📅 }" I_LIMIT="${I_LIMIT-🧠 }" I_FX="${I_FX-🖋 }"
  I_FAST="${I_FAST-▲}" I_SLOW="${I_SLOW-▼}"
  BAR_FULL="${BAR_FULL:-▓}" BAR_EMPTY="${BAR_EMPTY:-░}" BAR_MARK="${BAR_MARK:-│}"
else
  I_DIR="${I_DIR-}" I_GIT="${I_GIT-git:}" I_COST="${I_COST-}" I_5H="${I_5H-5h }"
  I_7D="${I_7D-7d }" I_LIMIT="${I_LIMIT-}" I_FX="${I_FX-fx }"
  I_FAST="${I_FAST-^}" I_SLOW="${I_SLOW-v}"
  BAR_FULL="${BAR_FULL:-#}" BAR_EMPTY="${BAR_EMPTY:-.}" BAR_MARK="${BAR_MARK:-|}"
fi


# ╔══════════════════════════════════════════════════════════════════╗
# ║  3. 플랫폼 차이 흡수                                              ║
# ║     macOS 기본 bash 는 3.2 입니다 — bash 4 문법 금지.             ║
# ╚══════════════════════════════════════════════════════════════════╝

case "$(uname -s 2>/dev/null)" in
  Darwin)                OS=mac ;;
  Linux)                 OS=linux ;;
  MINGW*|MSYS*|CYGWIN*)  OS=windows ;;
  *)                     OS=unknown ;;
esac

fmt_date() {  # $1 = epoch, $2 = 포맷  (BSD date / GNU date 둘 다)
  date -r "$1" "+$2" 2>/dev/null || date -d "@$1" "+$2" 2>/dev/null
}

hash_str() {  # $1 = 문자열 → 짧은 해시 (md5 / md5sum / cksum 순으로 폴백)
  if command -v md5 >/dev/null 2>&1; then
    printf '%s' "$1" | md5 | cut -c1-8
  elif command -v md5sum >/dev/null 2>&1; then
    printf '%s' "$1" | md5sum | cut -c1-8
  else
    printf '%s' "$1" | cksum | tr -dc '0-9' | cut -c1-8
  fi
}

notify() {  # $1 = 제목, $2 = 본문, $3 = 소리(mac 전용)
  case "$OS" in
    mac)
      osascript -e "display notification \"$2\" with title \"$1\" sound name \"$3\"" >/dev/null 2>&1
      ;;
    windows)
      NOTIFY_TITLE="$1" NOTIFY_MSG="$2" powershell.exe -NoProfile -Command '
        [reflection.assembly]::LoadWithPartialName("System.Windows.Forms") | Out-Null
        $n = New-Object System.Windows.Forms.NotifyIcon
        $n.Icon = [System.Drawing.SystemIcons]::Information
        $n.Visible = $true
        $n.ShowBalloonTip(5000, $env:NOTIFY_TITLE, $env:NOTIFY_MSG, "Warning")
        Start-Sleep -Seconds 6
        $n.Dispose()' >/dev/null 2>&1
      ;;
    linux)
      command -v notify-send >/dev/null 2>&1 && notify-send "$1" "$2" >/dev/null 2>&1
      ;;
  esac
}

TMP="${TMPDIR:-/tmp}"
TMP="${TMP%/}"


# ╔══════════════════════════════════════════════════════════════════╗
# ║  3b. 명령 모드                                                    ║
# ║      인자 없이 호출되면(=Claude Code 가 부를 때) 그냥 통과합니다. ║
# ╚══════════════════════════════════════════════════════════════════╝

case "${1:-}" in
  --version|-v) printf 'A4P statusline %s\n' "$STATUSLINE_VERSION"; exit 0 ;;
  --help|-h)
    cat <<HELP
A4P statusline ${STATUSLINE_VERSION} — Claude Code 상태줄

사용법
  statusline.sh              Claude Code 가 자동으로 호출합니다 (직접 실행할 일 없음)
  statusline.sh --config     설정을 메뉴에서 켜고 끕니다
  statusline.sh --doctor     문제 진단 (안 보일 때 이걸 먼저)
  statusline.sh --preview    지금 설정으로 어떻게 보이는지 미리보기
  statusline.sh --version    버전
  statusline.sh --help       이 도움말

설정 파일: ${STATUSLINE_CONF}
HELP
    exit 0 ;;
  --dump-config)
    # 지금 실제로 적용된 값 (테마까지 반영된 결과). --config 와 Claude 스킬이 씁니다.
    for k in THEME SHOW_MODEL SHOW_CONTEXT SHOW_DIR SHOW_GIT SHOW_COST \
             SHOW_RATE_5H SHOW_RATE_7D SHOW_RATE_MODEL SHOW_EFFORT \
             TWO_LINES LINE2_ITEMS USE_EMOJI BAR_WIDTH SEP DIR_STYLE \
             PACE_BAR PACE_TOL RATE_ETA RATE_COLOR COLOR_SCHEME \
             WARN_AT CRIT_AT ENABLE_ALERT ALERT_1 ALERT_2 ALERT_ACTION; do
      eval "printf '%s=%s\n' \"\$k\" \"\${$k}\""
    done
    exit 0 ;;
  --doctor|--config|--preview) STATUSLINE_MODE="${1#--}" ;;
  "") STATUSLINE_MODE="render" ;;
  *) printf '알 수 없는 옵션: %s  (--help 로 사용법을 보세요)\n' "$1"; exit 1 ;;
esac


# ╔══════════════════════════════════════════════════════════════════╗
# ║  4. 입력 읽기                                                     ║
# ╚══════════════════════════════════════════════════════════════════╝

JQ=$(command -v jq || echo /usr/bin/jq)
if [ ! -x "$JQ" ] && [ "$STATUSLINE_MODE" = "render" ]; then
  printf 'jq 없음 — 상태줄을 그릴 수 없습니다. statusline.sh --doctor 를 실행해 보세요.\n'
  exit 0
fi

# 미리보기·진단용 가짜 payload (Claude Code 없이도 그려볼 수 있게)
sample_payload() {
  local now; now=$(date +%s)
  cat <<JSON
{"model":{"id":"claude-opus-5","display_name":"Opus 5 (1M context)"},
 "workspace":{"current_dir":"$PWD","project_dir":"$PWD"},
 "context_window":{"context_window_size":1000000,"used_percentage":23,
                   "total_input_tokens":230000},
 "cost":{"total_cost_usd":3.42},
 "rate_limits":{"five_hour":{"used_percentage":9,"resets_at":$((now+16260))},
                "seven_day":{"used_percentage":11,"resets_at":$((now+300000))}},
 "effort":{"level":"high"},
 "session_name":"미리보기"}
JSON
}

# ── 진단 ─────────────────────────────────────────────────────────
ok()   { printf '  \033[32m✅\033[0m %s\n' "$1"; }
warn() { printf '  \033[33m⚠️\033[0m  %s\n' "$1"; }
bad()  { printf '  \033[31m❌\033[0m %s\n' "$1"; DOCTOR_FAIL=1; }

do_doctor() {
  DOCTOR_FAIL=0
  printf '\nA4P statusline %s — 진단\n\n' "$STATUSLINE_VERSION"

  printf '[환경]\n'
  ok "운영체제: $OS ($(uname -s 2>/dev/null))"
  ok "bash ${BASH_VERSION%%(*}"

  if [ -x "$JQ" ]; then
    ok "jq 있음: $JQ ($("$JQ" --version 2>/dev/null))"
  else
    bad "jq 없음 — 상태줄을 그릴 수 없습니다"
    case "$OS" in
      mac)     printf '     ↳ macOS 15 미만입니다. 터미널에: brew install jq\n' ;;
      windows) printf '     ↳ 터미널에: winget install jqlang.jq\n' ;;
      *)       printf '     ↳ 터미널에: sudo apt install jq (또는 배포판 패키지 관리자)\n' ;;
    esac
  fi

  printf '\n[Claude Code 연결]\n'
  local settings="$HOME/.claude/settings.json"
  if [ ! -d "$HOME/.claude" ]; then
    bad "$HOME/.claude 폴더가 없습니다 — Claude Code 를 한 번 실행해 주세요"
  elif [ ! -f "$settings" ]; then
    warn "settings.json 이 없습니다 — 설치 스크립트를 다시 실행해 주세요"
  elif [ ! -x "$JQ" ]; then
    warn "jq 가 없어 settings.json 을 확인하지 못했습니다"
  elif ! "$JQ" -e . "$settings" >/dev/null 2>&1; then
    bad "settings.json 이 올바른 JSON 이 아닙니다 — 직접 고치거나 백업본으로 되돌리세요"
  else
    local cmd; cmd=$("$JQ" -r '.statusLine.command // ""' "$settings" 2>/dev/null | tr -d '\r')
    if [ -z "$cmd" ]; then
      bad "settings.json 에 statusLine 설정이 없습니다 — 설치 스크립트를 실행하세요"
    else
      case "$cmd" in
        *statusline.sh*) ok "statusLine 연결됨: $cmd" ;;
        *) warn "statusLine 이 다른 것을 가리킵니다: $cmd" ;;
      esac
    fi
  fi

  printf '\n[설정]\n'
  if [ -f "$STATUSLINE_CONF" ]; then
    if bash -n "$STATUSLINE_CONF" 2>/dev/null; then
      ok "설정 파일 정상: $STATUSLINE_CONF (테마 $THEME)"
    else
      bad "설정 파일에 문법 오류가 있습니다: $STATUSLINE_CONF"
      printf '     ↳ 지금은 기본값으로 동작 중입니다. 아래 오류를 고치세요:\n'
      bash -n "$STATUSLINE_CONF" 2>&1 | sed 's/^/       /'
    fi
  else
    warn "설정 파일 없음 — 기본값(테마 $THEME)으로 동작합니다: $STATUSLINE_CONF"
  fi
  [ "$USE_EMOJI" = 1 ] && printf '     아이콘이 □ 로 깨져 보이면 설정에 USE_EMOJI=0 을 넣으세요\n'

  printf '\n[미리보기]\n'
  if [ -x "$JQ" ]; then
    "$0" --preview | sed 's/^/  /'
  else
    printf '  (jq 가 없어 미리보기를 만들 수 없습니다)\n'
  fi

  printf '\n'
  if [ "$DOCTOR_FAIL" = 1 ]; then
    printf '❌ 문제가 있습니다. 위의 ❌ 항목을 먼저 해결하세요.\n\n'
    return 1
  fi
  printf '✅ 이상 없습니다.\n\n'
  return 0
}

# ── 설정 메뉴 ────────────────────────────────────────────────────
conf_get() {  # $1 = 키 → 지금 적용된 값
  "$0" --dump-config 2>/dev/null | sed -n "s/^$1=//p" | head -1
}

conf_set() {  # $1 = 키, $2 = 값 — 기존 줄만 고치고, 없으면 추가합니다(주석 보존)
  local key="$1" val="$2" f="$STATUSLINE_CONF" tmp="${STATUSLINE_CONF}.tmp.$$"
  [ -f "$f" ] || { printf '# Claude Code 상태줄 설정\n' > "$f"; }
  if grep -qE "^[[:space:]]*${key}=" "$f" 2>/dev/null; then
    awk -v k="$key" -v v="$val" 'BEGIN{d=0}
      !d && $0 ~ "^[[:space:]]*" k "=" { print k "=\"" v "\""; d=1; next } {print}' "$f" > "$tmp"
  elif grep -qE "^[[:space:]]*#[[:space:]]*${key}=" "$f" 2>/dev/null; then
    awk -v k="$key" -v v="$val" 'BEGIN{d=0}
      !d && $0 ~ "^[[:space:]]*#[[:space:]]*" k "=" { print k "=\"" v "\""; d=1; next } {print}' "$f" > "$tmp"
  else
    cp "$f" "$tmp" && printf '%s="%s"\n' "$key" "$val" >> "$tmp"
  fi
  mv "$tmp" "$f"
}

do_config() {
  local keys="SHOW_MODEL SHOW_CONTEXT SHOW_DIR SHOW_GIT SHOW_COST SHOW_RATE_5H SHOW_RATE_7D SHOW_RATE_MODEL SHOW_EFFORT"
  local names="모델명|컨텍스트 막대|현재 폴더|git 브랜치|세션 비용|5시간 한도|7일 한도|모델별 한도|사고 강도"
  while :; do
    printf '\n\033[1mA4P statusline — 설정\033[0m   (파일: %s)\n\n' "$STATUSLINE_CONF"
    local i=1 k
    for k in $keys; do
      local nm; nm=$(printf '%s' "$names" | cut -d'|' -f$i)
      if [ "$(conf_get "$k")" = "1" ]; then
        printf '  %d) %-14s \033[32m켬\033[0m\n' "$i" "$nm"
      else
        printf '  %d) %-14s \033[90m끔\033[0m\n' "$i" "$nm"
      fi
      i=$((i+1))
    done
    printf '\n  t) 두 줄로 표시   %s\n' "$([ "$(conf_get TWO_LINES)" = 1 ] && printf '켬' || printf '끔')"
    printf '  e) 이모지 사용    %s\n' "$([ "$(conf_get USE_EMOJI)" = 1 ] && printf '켬' || printf '끔')"
    printf '  a) 컨텍스트 알림  %s\n' "$([ "$(conf_get ENABLE_ALERT)" = 1 ] && printf '켬' || printf '끔')"
    printf '  c) 색 구성        %s\n' "$(case "$(conf_get COLOR_SCHEME)" in
             light)     printf '밝은 배경용' ;;
             universal) printf '양쪽 겸용' ;;
             *)         printf '어두운 배경용' ;; esac)"
    printf '\n  q) 끝내기\n'
    printf '\n\033[90m지금 이렇게 보입니다:\033[0m\n'
    "$0" --preview 2>/dev/null | sed 's/^/  /'
    printf '\n번호를 누르면 켜고 끕니다 > '

    local ans; read -r ans || break
    local key=""
    case "$ans" in
      q|Q|"") printf '\n저장했습니다: %s\n상태줄이 다음에 갱신될 때 바로 반영됩니다.\n\n' "$STATUSLINE_CONF"; break ;;
      c|C) # 어두운 배경용 → 밝은 배경용 → 양쪽 겸용 → 다시 처음
           case "$(conf_get COLOR_SCHEME)" in
             light)     conf_set COLOR_SCHEME universal ;;
             universal) conf_set COLOR_SCHEME dark ;;
             *)         conf_set COLOR_SCHEME light ;;
           esac
           continue ;;
      t|T) key="TWO_LINES" ;;
      e|E) key="USE_EMOJI" ;;
      a|A) key="ENABLE_ALERT" ;;
      [1-9]) key=$(printf '%s' "$keys" | cut -d' ' -f"$ans") ;;
      *) printf '\n  ? 없는 항목입니다\n'; continue ;;
    esac
    [ -z "$key" ] && continue
    if [ "$(conf_get "$key")" = "1" ]; then conf_set "$key" 0; else conf_set "$key" 1; fi
  done
}

case "$STATUSLINE_MODE" in
  doctor) do_doctor; exit $? ;;
  config) do_config; exit 0 ;;
esac

if [ "$STATUSLINE_MODE" = "preview" ]; then
  input=$(sample_payload)
else
  input=$(cat)
fi

# 디버그: ~/.claude/scripts/.statusline-debug 가 있으면 원본 payload 를 남깁니다
[ -f "$HOME/.claude/scripts/.statusline-debug" ] && \
  printf '%s' "$input" > "$HOME/.claude/scripts/statusline-payload.json" 2>/dev/null

# jq 호출 1회로 필요한 값 전부 추출.
# 한 줄에 값 하나 → while-read 로 담습니다.
# (탭 구분 + read 는 빈 값이 있을 때 칸이 밀리므로 쓰지 않습니다)
F=()
while IFS= read -r __line; do
  # 윈도우 네이티브 jq 는 줄 끝에 \r 을 붙입니다. 그대로 두면 "1000000\r" 이 되어
  # 산술 계산이 전부 깨집니다. 여기서 한 번 걷어냅니다.
  F[${#F[@]}]="${__line%$'\r'}"
done < <(printf '%s' "$input" | "$JQ" -r '[
  (.model.display_name // .model.id // "model"),
  (.context_window.context_window_size // 0),
  (.context_window.used_percentage // ""),
  (.workspace.current_dir // .cwd // ""),
  (.cost.total_cost_usd // ""),
  (.rate_limits.five_hour.used_percentage // ""),
  (.rate_limits.five_hour.resets_at // ""),
  (.transcript_path // ""),
  (.session_id // ""),
  (.workspace.project_dir // "."),
  (.context_window.current_usage.cache_read_input_tokens // 0),
  (.context_window.current_usage.cache_creation_input_tokens // 0),
  (.context_window.current_usage.input_tokens // 0),
  (.context_window.total_input_tokens // ""),
  (.rate_limits.seven_day.used_percentage // ""),
  (.rate_limits.seven_day.resets_at // ""),
  (.effort.level // ""),
  (.session_name // ""),
  ((.rate_limits // {}) | to_entries
     | map(select(.key != "five_hour" and .key != "seven_day"))
     | map("\(.key)|\(.value.used_percentage // "")|\(.value.resets_at // "")")
     | join(";"))
] | .[] | tostring' 2>/dev/null)

# jq 가 실패했으면 조용히 빠집니다 (상태줄이 에러로 도배되지 않게)
[ "${#F[@]}" -lt 19 ] && exit 0

MODEL="${F[0]}"       CTX_SIZE="${F[1]}"    CTX_PCT="${F[2]}"     CWD="${F[3]}"
COST="${F[4]}"        R5_PCT="${F[5]}"      R5_RESET="${F[6]}"    TRANSCRIPT="${F[7]}"
SESSION_ID="${F[8]}"  PROJECT_DIR="${F[9]}" TOK_READ="${F[10]}"
TOK_CREATE="${F[11]}" TOK_IN="${F[12]}"     TOK_TOTAL="${F[13]}"
R7_PCT="${F[14]}"     R7_RESET="${F[15]}"   EFFORT="${F[16]}"     SESSION_NAME="${F[17]}"
RATE_EXTRA="${F[18]}"   # five_hour·seven_day 외의 한도 버킷 (없으면 빈 문자열)

# 사용 토큰: total_input_tokens 우선, 없으면 current_usage 합계
USED_TOK="$TOK_TOTAL"
case "$USED_TOK" in ''|null|*[!0-9]*) USED_TOK=$(( TOK_READ + TOK_CREATE + TOK_IN )) ;; esac


# ╔══════════════════════════════════════════════════════════════════╗
# ║  5. 그리기                                                        ║
# ╚══════════════════════════════════════════════════════════════════╝

draw_bar() {  # $1 = 퍼센트(정수), $2 = 채운 칸 색 (주면 빈 칸을 따로 칠합니다)
  # 빈 칸까지 채운 칸과 같은 색으로 칠하면 어디까지 찼는지 안 보입니다.
  # $2 를 주면 빈 칸은 C_BAR_EMPTY 로 바꾸고, 막대 끝에서 원래 색으로 되돌립니다.
  local pct=$1 col="${2:-}" filled i out=""
  [ "$pct" -gt 100 ] && pct=100
  [ "$pct" -lt 0 ] && pct=0
  filled=$(( pct * BAR_WIDTH / 100 ))
  for ((i=0; i<BAR_WIDTH; i++)); do
    if [ "$i" -lt "$filled" ]; then
      out="${out}${BAR_FULL}"
    else
      if [ "$i" -eq "$filled" ] && [ -n "$col" ]; then out="${out}${C_BAR_EMPTY}"; fi
      out="${out}${BAR_EMPTY}"
    fi
  done
  # 막대 뒤에 붙는 퍼센트 숫자는 다시 채운 칸 색으로 (빈 칸 색이 새지 않게)
  if [ -n "$col" ] && [ "$filled" -lt "$BAR_WIDTH" ]; then out="${out}${col}"; fi
  printf '%s' "$out"
}

pct_color() {  # $1 = 퍼센트(정수)
  if   [ "$1" -ge "$CRIT_AT" ]; then printf '%s' "$C_BAR_CRIT"
  elif [ "$1" -ge "$WARN_AT" ]; then printf '%s' "$C_BAR_WARN"
  else printf '%s' "$C_BAR_OK"; fi
}

secs_left() {  # $1 = 리셋 epoch → 남은 초 (없거나 지났으면 0)
  local e d
  [ -z "${1:-}" ] && { printf 0; return; }
  e=$(printf '%.0f' "$1" 2>/dev/null || echo 0)
  d=$(( e - $(date +%s) ))
  [ "$d" -gt 0 ] && printf '%s' "$d" || printf 0
}

fmt_short() {  # $1 = 초 → "3d5h" / "4h31m" / "15m"
  # 주간 한도는 남은 시간이 며칠 단위라 시간으로만 쓰면 "163h20m" 처럼 읽기 나빠집니다.
  local d=$(( $1 / 86400 )) h=$(( ($1 % 86400) / 3600 )) m=$(( ($1 % 3600) / 60 ))
  if   [ "$d" -gt 0 ]; then printf '%dd%dh' "$d" "$h"
  elif [ "$h" -gt 0 ]; then printf '%dh%dm' "$h" "$m"
  else                      printf '%dm' "$m"; fi
}

draw_bar_marked() {  # $1 = 채울 %, $2 = 마커 위치 % (음수면 마커 없음), $3 = 채운 칸 색
  local pct=$1 mark=$2 col="${3:-}" filled mi i out="" inempty=0
  [ "$pct" -gt 100 ] && pct=100; [ "$pct" -lt 0 ] && pct=0
  filled=$(( pct * BAR_WIDTH / 100 ))
  mi=-1
  if [ "$mark" -ge 0 ]; then
    mi=$(( mark * BAR_WIDTH / 100 ))
    [ "$mi" -ge "$BAR_WIDTH" ] && mi=$(( BAR_WIDTH - 1 ))
  fi
  for ((i=0; i<BAR_WIDTH; i++)); do
    # 채운 구간이 끝나는 지점에서 한 번만 빈 칸 색으로 넘어갑니다
    if [ "$i" -ge "$filled" ] && [ "$inempty" = 0 ] && [ -n "$col" ]; then
      out="${out}${C_BAR_EMPTY}"; inempty=1
    fi
    if [ "$i" -eq "$mi" ]; then
      # 경과 마커는 빈 칸 안에 있어도 보여야 하므로 채운 칸 색으로 그립니다
      if [ "$inempty" = 1 ]; then out="${out}${col}${BAR_MARK}${C_BAR_EMPTY}"
      else                        out="${out}${BAR_MARK}"; fi
    elif [ "$i" -lt "$filled" ]; then out="${out}${BAR_FULL}"
    else                              out="${out}${BAR_EMPTY}"; fi
  done
  if [ "$inempty" = 1 ]; then out="${out}${col}"; fi
  printf '%s' "$out"
}

window_of() {  # $1 = 한도 키 → 그 한도의 주기(초). 모르면 0
  case "$1" in
    five_hour*) printf 18000 ;;
    seven_day*) printf 604800 ;;
    *)          printf 0 ;;
  esac
}

render_rate() {  # $1=항목키 $2=아이콘 $3=% $4=리셋epoch $5=주기(초) $6=이름표
  local key="$1" icon="$2" label="${6:-}" r left expected=-1 d seg col rs
  r=$(printf '%.0f' "$3" 2>/dev/null || echo 0)
  left=$(secs_left "$4")
  # 경과 비율 = (주기 - 남은시간) / 주기.  창이 이미 끝났거나 주기를 모르면 마커 없음
  if [ "$5" -gt 0 ] && [ "$left" -gt 0 ]; then
    expected=$(( ($5 - left) * 100 / $5 ))
    [ "$expected" -lt 0 ] && expected=0
    [ "$expected" -gt 100 ] && expected=100
  fi
  # 리셋 시각이 주어졌는가 (남은 시간 0 이 '이미 지났음'인지 '모름'인지 가르기 위해)
  rs=$(printf '%.0f' "${4:-0}" 2>/dev/null) || rs=0
  case "$rs" in ''|*[!0-9]*) rs=0 ;; esac

  d=0
  [ "$expected" -ge 0 ] && d=$(( r - expected ))
  if [ "$RATE_COLOR" = "level" ]; then
    # 1.3.0 까지의 방식 — % 로 칠하되, 절대치가 아직 안전해도 '경과보다 많이 앞섰으면' 노랑
    col=$(pct_color "$r")
    if [ "$expected" -ge 0 ] && [ "$d" -ge "$PACE_TOL" ] && [ "$r" -lt "$CRIT_AT" ]; then
      col="$C_BAR_WARN"
    fi
  elif [ "$rs" -gt 0 ] && [ "$left" -eq 0 ]; then
    col="$C_DIM"        # 리셋이 이미 지났다 — 지난 창의 값이라 지금 상태가 아닙니다
  elif [ "$r" -ge 100 ]; then
    col="$C_BAR_CRIT"   # 한도에 닿았다 — 리셋까지 막힙니다
  elif [ "$expected" -ge 0 ]; then
    # 리셋까지 남은 시간에 견준 속도 — %가 높아도 리셋이 곧이면 노랑·초록이 됩니다
    if   [ "$d" -ge "$PACE_TOL" ];         then col="$C_BAR_CRIT"  # 시간보다 빨리 쓰는 중
    elif [ "$d" -le $(( 0 - PACE_TOL )) ]; then col="$C_BAR_OK"    # 시간보다 덜 씀 — 더 써도 됨
    else                                        col="$C_BAR_WARN"  # 시간과 거의 같은 속도
    fi
  else
    col=$(pct_color "$r")   # 리셋 시각이나 주기를 모르면 % 로 대신합니다
  fi

  case " $PACE_BAR " in
    *" $key "*)
      seg="${icon}${label}$(draw_bar_marked "$r" "$expected" "$col") ${r}%"
      if [ "$expected" -ge 0 ]; then
        if   [ "$d" -ge "$PACE_TOL" ];            then seg="${seg}${I_FAST}"
        elif [ "$d" -le $(( 0 - PACE_TOL )) ];    then seg="${seg}${I_SLOW}"; fi
      fi
      ;;
    *)
      seg="${icon}${label}${r}%"
      ;;
  esac
  # 리셋까지 남은 시간 — 막대든 글자든 똑같이 뒤에 붙습니다
  if [ "$RATE_ETA" = 1 ] && [ "$left" -gt 0 ]; then
    seg="${seg} → $(fmt_short "$left")"
  fi
  printf '%s%s%s' "$col" "$seg" "$C_OFF"
}

add() {  # $1 = 항목 키, $2 = 내용 → LINE2_ITEMS 에 있으면 아랫줄로
  if [ "$TWO_LINES" = 1 ]; then
    case " $LINE2_ITEMS " in
      *" $1 "*)
        [ -n "$OUT2" ] && OUT2="${OUT2}${C_DIM}${SEP}${C_OFF}"
        OUT2="${OUT2}$2"
        return ;;
    esac
  fi
  [ -n "$OUT1" ] && OUT1="${OUT1}${C_DIM}${SEP}${C_OFF}"
  OUT1="${OUT1}$2"
}

OUT1=""
OUT2=""

# 1. 모델명 (+ 컨텍스트 창 크기)
if [ "$SHOW_MODEL" = 1 ]; then
  name="${MODEL#Claude }"
  # display_name 에 이미 "(1M context)" 가 붙어 있으면 떼어냅니다 (중복 방지)
  name=$(printf '%s' "$name" | sed -E 's/[[:space:]]*\([^)]*[Cc]ontext[^)]*\)[[:space:]]*$//')
  label=""
  if [ "${CTX_SIZE:-0}" -gt 0 ] 2>/dev/null; then
    if [ "$CTX_SIZE" -ge 1000000 ]; then label=" ($((CTX_SIZE / 1000000))M)"
    else label=" ($((CTX_SIZE / 1000))K)"; fi
  fi
  add model "${C_MODEL}${name}${label}${C_OFF}"
fi

# 2. 컨텍스트 사용률
CTX_INT=""
if [ -n "$CTX_PCT" ]; then
  CTX_INT=$(printf '%.0f' "$CTX_PCT" 2>/dev/null || echo "")
elif [ "${CTX_SIZE:-0}" -gt 0 ] 2>/dev/null; then
  CTX_INT=$(( USED_TOK * 100 / CTX_SIZE ))
fi
if [ "$SHOW_CONTEXT" = 1 ] && [ -n "$CTX_INT" ]; then
  ctxcol=$(pct_color "$CTX_INT")
  add context "${ctxcol}$(draw_bar "$CTX_INT" "$ctxcol") ${CTX_INT}%${C_OFF}"
fi

# 3. 현재 폴더
if [ "$SHOW_DIR" = 1 ] && [ -n "$CWD" ]; then
  if [ "$DIR_STYLE" = "full" ]; then d="${CWD/#$HOME/~}"; else d=$(basename "$CWD"); fi
  add dir "${C_DIR}${I_DIR}${d}${C_OFF}"
fi

# 4. git 브랜치
if [ "$SHOW_GIT" = 1 ] && [ -n "$CWD" ]; then
  if br=$(git -C "$CWD" --no-optional-locks branch --show-current 2>/dev/null) && [ -n "$br" ]; then
    add git "${C_GIT}${I_GIT}${br}${C_OFF}"
  fi
fi

# 5. 세션 비용
if [ "$SHOW_COST" = 1 ] && [ -n "$COST" ]; then
  add cost "${C_COST}${I_COST}\$$(printf '%.2f' "$COST" 2>/dev/null || printf '%s' "$COST")${C_OFF}"
fi

# 6. 5시간 한도
if [ "$SHOW_RATE_5H" = 1 ] && [ -n "$R5_PCT" ]; then
  add rate5h "$(render_rate rate5h "$I_5H" "$R5_PCT" "$R5_RESET" "$(window_of five_hour)")"
fi

# 7. 7일 한도
if [ "$SHOW_RATE_7D" = 1 ] && [ -n "$R7_PCT" ]; then
  add rate7d "$(render_rate rate7d "$I_7D" "$R7_PCT" "$R7_RESET" "$(window_of seven_day)")"
fi

# 8. 모델별 한도 (seven_day_opus 등) — payload 에 있을 때만
if [ "$SHOW_RATE_MODEL" = 1 ] && [ -n "$RATE_EXTRA" ]; then
  OLD_IFS="$IFS"; IFS=';'
  for entry in $RATE_EXTRA; do
    IFS="$OLD_IFS"
    key="${entry%%|*}"; rest="${entry#*|}"
    pct="${rest%%|*}"; reset="${rest#*|}"
    [ -z "$pct" ] && { IFS=';'; continue; }
    # seven_day_opus → opus, seven_day_fable → fable (키 이름을 몰라도 됩니다)
    add ratemodel "$(render_rate ratemodel "$I_LIMIT" "$pct" "$reset" "$(window_of "$key")" "${key##*_} ")"
    IFS=';'
  done
  IFS="$OLD_IFS"
fi

# 9. 사고 강도
if [ "$SHOW_EFFORT" = 1 ] && [ -n "$EFFORT" ]; then
  add effort "${C_DIM}${I_FX}${EFFORT}${C_OFF}"
fi

printf '%s\n' "$OUT1"
[ "$TWO_LINES" = 1 ] && [ -n "$OUT2" ] && printf '%s\n' "$OUT2"


# ╔══════════════════════════════════════════════════════════════════╗
# ║  6. 컨텍스트 알림 (백그라운드, 화면 출력 없음)                    ║
# ╚══════════════════════════════════════════════════════════════════╝

if [ "$ENABLE_ALERT" = 1 ] && [ -n "$TRANSCRIPT" ] && [ "${CTX_SIZE:-0}" -gt 0 ] 2>/dev/null; then
(
  # 자동 압축 여유분(22.5%)을 더해 실제 압축 시점 기준으로 계산합니다
  buffer=$(( CTX_SIZE * 225 / 1000 ))
  pct=$(( (USED_TOK + buffer) * 100 / CTX_SIZE ))

  h=$(hash_str "$TRANSCRIPT")
  f1="${TMP}/claude-ctx-alert-${h}-${ALERT_1}"
  f2="${TMP}/claude-ctx-alert-${h}-${ALERT_2}"

  # 알림 제목: session_name → 세션 json → 폴더명 순
  title="$SESSION_NAME"
  if [ -z "$title" ] && [ -n "$SESSION_ID" ]; then
    for src in "$HOME/.claude/session-names.json" "$HOME/.claude/session-previews.json"; do
      [ -n "$title" ] && break
      [ -f "$src" ] && title=$("$JQ" -r --arg id "$SESSION_ID" '.[$id] // ""' "$src" 2>/dev/null | tr -d '\r')
    done
  fi
  [ -z "$title" ] && title=$(basename "$PROJECT_DIR")

  if [ "$pct" -ge "$ALERT_2" ] && [ ! -f "$f2" ]; then
    touch "$f2"
    notify "🚨 ${title}" "Context ${pct}%! 지금 ${ALERT_ACTION} 실행" "Sosumi"
  elif [ "$pct" -ge "$ALERT_1" ] && [ ! -f "$f1" ]; then
    touch "$f1"
    notify "⚠️ ${title}" "Context ${pct}% | ${ALERT_ACTION} 준비" "Glass"
  fi

  [ "$pct" -lt "$ALERT_1" ] && rm -f "$f1" 2>/dev/null
  [ "$pct" -lt "$ALERT_2" ] && rm -f "$f2" 2>/dev/null
) >/dev/null 2>&1 &
fi

exit 0
