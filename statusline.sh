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

STATUSLINE_VERSION="1.0.0"


# ╔══════════════════════════════════════════════════════════════════╗
# ║  1. 기본값                                                        ║
# ║     비워둔 값은 THEME 이 결정합니다.                              ║
# ║     ~/.claude/statusline.conf 에서 지정하면 그쪽이 항상 이깁니다. ║
# ╚══════════════════════════════════════════════════════════════════╝

# 테마: simple = 꼭 필요한 것만 / full = 전부 / minimal = 모델+컨텍스트만
THEME="simple"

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

# 색 (ANSI)
C_MODEL=$'\033[1;95m'
C_BAR_OK=$'\033[38;5;155m'
C_BAR_WARN=$'\033[38;5;227m'
C_BAR_CRIT=$'\033[1;31m'
C_DIR=$'\033[38;5;111m'
C_GIT=$'\033[38;5;180m'
C_COST=$'\033[38;5;150m'
C_DIM=$'\033[90m'
C_OFF=$'\033[0m'


# ╔══════════════════════════════════════════════════════════════════╗
# ║  2. 사용자 설정 불러오기                                          ║
# ╚══════════════════════════════════════════════════════════════════╝

STATUSLINE_CONF="${STATUSLINE_CONF:-$HOME/.claude/statusline.conf}"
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

# 아이콘 — 이모지를 끄면 글자로 대체합니다
if [ "$USE_EMOJI" = 1 ]; then
  I_DIR="📁 " I_GIT="⎇ " I_COST="💰 " I_5H="🕐 " I_7D="📅 " I_LIMIT="🧠 " I_FX="🖋 "
  BAR_FULL="${BAR_FULL:-▓}" BAR_EMPTY="${BAR_EMPTY:-░}"
else
  I_DIR="" I_GIT="git:" I_COST="" I_5H="5h " I_7D="7d " I_LIMIT="" I_FX="fx "
  BAR_FULL="${BAR_FULL:-#}" BAR_EMPTY="${BAR_EMPTY:-.}"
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
# ║  4. 입력 읽기                                                     ║
# ╚══════════════════════════════════════════════════════════════════╝

JQ=$(command -v jq || echo /usr/bin/jq)
if [ ! -x "$JQ" ]; then
  printf 'jq 없음 — 상태줄을 그릴 수 없습니다. --doctor 를 실행해 보세요.\n'
  exit 0
fi

input=$(cat)

# 디버그: ~/.claude/scripts/.statusline-debug 가 있으면 원본 payload 를 남깁니다
[ -f "$HOME/.claude/scripts/.statusline-debug" ] && \
  printf '%s' "$input" > "$HOME/.claude/scripts/statusline-payload.json" 2>/dev/null

# jq 호출 1회로 필요한 값 전부 추출.
# 한 줄에 값 하나 → while-read 로 담습니다.
# (탭 구분 + read 는 빈 값이 있을 때 칸이 밀리므로 쓰지 않습니다)
F=()
while IFS= read -r __line; do
  F[${#F[@]}]="$__line"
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

draw_bar() {  # $1 = 퍼센트(정수)
  local pct=$1 filled i out=""
  [ "$pct" -gt 100 ] && pct=100
  [ "$pct" -lt 0 ] && pct=0
  filled=$(( pct * BAR_WIDTH / 100 ))
  for ((i=0; i<BAR_WIDTH; i++)); do
    if [ "$i" -lt "$filled" ]; then out="${out}${BAR_FULL}"; else out="${out}${BAR_EMPTY}"; fi
  done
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

fmt_short() {  # $1 = 초 → "4h31m" / "15m"
  local h=$(( $1 / 3600 )) m=$(( ($1 % 3600) / 60 ))
  if [ "$h" -gt 0 ]; then printf '%dh%dm' "$h" "$m"; else printf '%dm' "$m"; fi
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
  add context "$(pct_color "$CTX_INT")$(draw_bar "$CTX_INT") ${CTX_INT}%${C_OFF}"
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
  r=$(printf '%.0f' "$R5_PCT" 2>/dev/null || echo 0)
  seg="${I_5H}${r}%"
  left=$(secs_left "$R5_RESET")
  [ "$left" -gt 0 ] && seg="${seg} → $(fmt_short "$left")"
  add rate5h "$(pct_color "$r")${seg}${C_OFF}"
fi

# 7. 7일 한도
if [ "$SHOW_RATE_7D" = 1 ] && [ -n "$R7_PCT" ]; then
  r=$(printf '%.0f' "$R7_PCT" 2>/dev/null || echo 0)
  seg="${I_7D}${r}%"
  if [ -n "$R7_RESET" ]; then
    e=$(printf '%.0f' "$R7_RESET" 2>/dev/null || echo 0)
    [ "$e" -gt 0 ] && seg="${seg} → $(fmt_date "$e" '%m-%d')"
  fi
  add rate7d "$(pct_color "$r")${seg}${C_OFF}"
fi

# 8. 모델별 한도 (seven_day_opus 등) — payload 에 있을 때만
if [ "$SHOW_RATE_MODEL" = 1 ] && [ -n "$RATE_EXTRA" ]; then
  OLD_IFS="$IFS"; IFS=';'
  for entry in $RATE_EXTRA; do
    IFS="$OLD_IFS"
    key="${entry%%|*}"; rest="${entry#*|}"
    pct="${rest%%|*}"; reset="${rest#*|}"
    [ -z "$pct" ] && { IFS=';'; continue; }
    r=$(printf '%.0f' "$pct" 2>/dev/null || echo 0)
    # seven_day_opus → opus, seven_day_fable → fable (키 이름을 몰라도 됩니다)
    seg="${I_LIMIT}${key##*_} ${r}%"
    left=$(secs_left "$reset")
    if [ "$left" -gt 86400 ]; then
      e=$(printf '%.0f' "$reset" 2>/dev/null || echo 0)
      seg="${seg} → $(fmt_date "$e" '%m-%d')"
    elif [ "$left" -gt 0 ]; then
      seg="${seg} → $(fmt_short "$left")"
    fi
    add ratemodel "$(pct_color "$r")${seg}${C_OFF}"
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
      [ -f "$src" ] && title=$("$JQ" -r --arg id "$SESSION_ID" '.[$id] // ""' "$src" 2>/dev/null)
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
