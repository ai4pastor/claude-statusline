#!/bin/bash
# ══════════════════════════════════════════════════════════════════════
#  A4P statusline — 자동 검증
#
#  실제 ~/.claude 는 절대 건드리지 않습니다. 전부 임시 폴더에서 돌립니다.
#
#  사용법:  bash test.sh          (실패가 하나라도 있으면 종료코드 1)
#           bash test.sh -v       실패 상세 출력
# ══════════════════════════════════════════════════════════════════════

ROOT=$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")" && pwd)
SL="$ROOT/statusline.sh"
INSTALL="$ROOT/install.sh"
UNINSTALL="$ROOT/uninstall.sh"

VERBOSE=0
[ "${1:-}" = "-v" ] && VERBOSE=1
vlog() { [ "$VERBOSE" = 1 ] && printf '      %s\n' "$1"; return 0; }

WORK=$(mktemp -d) || { echo "임시 폴더 생성 실패"; exit 1; }
cleanup() { [ -n "$WORK" ] && [ -d "$WORK" ] && rm -rf "$WORK"; }
trap cleanup EXIT

PASS=0; FAIL=0; N=0
pass() { N=$((N+1)); PASS=$((PASS+1)); printf '  \033[32m✓\033[0m %s\n' "$1"; }
fail() { N=$((N+1)); FAIL=$((FAIL+1)); printf '  \033[31m✗\033[0m %s\n' "$1"
         [ -n "${2:-}" ] && printf '      %s\n' "$2"; }
eq()   { if [ "$2" = "$3" ]; then pass "$1"; else fail "$1" "기대[$3] 실제[$2]"; fi; }
group(){ printf '\n\033[1m%s\033[0m\n' "$1"; }

strip() { sed $'s/\033\[[0-9;]*m//g'; }
newhome() { local d="$WORK/h$1/.claude"; mkdir -p "$d"; printf '%s' "$d"; }

payload() {  # 인자를 그대로 jq 에 넘깁니다 (없으면 그대로 출력)
  local now; now=$(date +%s)
  [ "$#" -eq 0 ] && set -- '.'
  cat <<JSON | jq -c "$@"
{"model":{"id":"claude-opus-5","display_name":"Opus 5 (1M context)"},
 "workspace":{"current_dir":"$WORK","project_dir":"$WORK"},
 "context_window":{"context_window_size":1000000,"used_percentage":23,
                   "total_input_tokens":230000,
                   "current_usage":{"cache_read_input_tokens":200000,
                                    "cache_creation_input_tokens":20000,
                                    "input_tokens":10000}},
 "cost":{"total_cost_usd":3.42},
 "rate_limits":{"five_hour":{"used_percentage":9,"resets_at":$((now+16260))},
                "seven_day":{"used_percentage":11,"resets_at":$((now+300000))}},
 "effort":{"level":"high"},
 "transcript_path":"",
 "session_name":"test"}
JSON
}

# 호출할 때마다 새 파일. 카운터를 쓰면 $(conf ...) 가 서브셸이라 증가가 안 남으므로
# mktemp 로 매번 고유 경로를 만듭니다.
conf() { local f; f=$(mktemp "$WORK/conf.XXXXXX")
         printf '%s\n' "$@" > "$f"; printf '%s' "$f"; }
render() { STATUSLINE_CONF="$1" "$SL" | strip; }

printf '\nA4P statusline 자동 검증\n'
printf '작업 폴더: %s\n' "$WORK"
vlog "uname=$(uname -s) bash=$BASH_VERSION"

# ── 0. 준비물 ────────────────────────────────────────────────────
group "0. 준비물"
if command -v jq >/dev/null 2>&1; then pass "jq 있음 ($(jq --version))"
else fail "jq 없음 — 이 테스트는 jq 가 필요합니다"; printf '\n실패 1건\n'; exit 1; fi
eq "statusline.sh 존재" "$([ -f "$SL" ] && echo y || echo n)" "y"

# ── 1. bash 3.2 호환 (macOS 기본 bash) ───────────────────────────
group "1. bash 3.2 호환"
for f in "$SL" "$INSTALL" "$UNINSTALL" "$ROOT/test.sh"; do
  n=$(basename "$f")
  if bash -n "$f" 2>/dev/null; then pass "$n 문법"; else fail "$n 문법"; fi
done
if grep -nE '^\s*(mapfile|readarray)\b|declare -A' "$SL" "$INSTALL" "$UNINSTALL" >/dev/null 2>&1; then
  fail "bash4 전용 문법 사용됨" "$(grep -nE '^\s*(mapfile|readarray)\b|declare -A' "$SL" "$INSTALL" "$UNINSTALL")"
else
  pass "bash4 전용 문법(mapfile/declare -A) 없음"
fi

# ── 2. 명령 모드 ─────────────────────────────────────────────────
group "2. 명령 모드"
eq "--version 형식" "$("$SL" --version | cut -d' ' -f1-2)" "A4P statusline"
eq "--help 종료코드" "$("$SL" --help >/dev/null 2>&1; echo $?)" "0"
eq "알 수 없는 옵션 → 1" "$("$SL" --nope >/dev/null 2>&1; echo $?)" "1"
eq "--preview 출력 있음" "$([ -n "$("$SL" --preview 2>/dev/null)" ] && echo y || echo n)" "y"
eq "--dump-config 키 개수" "$(STATUSLINE_CONF="$WORK/no-such.conf" "$SL" --dump-config | wc -l | tr -d ' ')" "27"
eq "RATE_ETA 기본값" "$(STATUSLINE_CONF="$WORK/no-such.conf" "$SL" --dump-config | sed -n 's/^RATE_ETA=//p')" "1"

# ── 3. 입력 방어 ─────────────────────────────────────────────────
group "3. 입력 방어"
eq "깨진 JSON → 종료 0"  "$(printf 'not json' | "$SL" >/dev/null 2>&1; echo $?)" "0"
eq "빈 입력 → 종료 0"    "$(printf '' | "$SL" >/dev/null 2>&1; echo $?)" "0"
eq "깨진 JSON → 출력 없음" "$(printf 'not json' | "$SL" 2>/dev/null | wc -l | tr -d ' ')" "0"
out=$(printf '{"model":{"display_name":"Sonnet 5"},"workspace":{"current_dir":"/tmp"}}' | "$SL" | strip)
eq "최소 payload 렌더" "$([ -n "$out" ] && echo y || echo n)" "y"

# ── 4. 설정 계층 ─────────────────────────────────────────────────
group "4. 설정 계층"
c=$(conf 'THEME="full"')
eq "THEME=full → 두 줄"  "$(payload | render "$c" | wc -l | tr -d ' ')" "2"
c=$(conf 'THEME="minimal"')
eq "THEME=minimal → 한 줄" "$(payload | render "$c" | wc -l | tr -d ' ')" "1"
eq "THEME=minimal → 폴더 없음" "$(payload | render "$c" | grep -c '📁')" "0"
c=$(conf 'THEME="full"' 'SHOW_COST=0')
eq "개별설정이 full 을 이김" "$(payload | render "$c" | grep -c '💰')" "0"
c=$(conf 'THEME="simple"' 'SHOW_COST=1')
eq "개별설정이 simple 을 이김" "$(payload | render "$c" | grep -c '💰')" "1"
c=$(conf 'THEME="full"' 'USE_EMOJI=0')
eq "USE_EMOJI=0 → 이모지 없음" "$(payload | render "$c" | grep -c '📁\|💰\|🕐')" "0"
eq "USE_EMOJI=0 → 글자 대체"   "$(payload | render "$c" | grep -c '5h ')" "1"
# git 브랜치 — 검사용 저장소를 직접 만듭니다.
#   $ROOT 를 쓰면 CI 가 태그를 체크아웃했을 때 detached HEAD 라 브랜치 이름이 없어
#   (branch --show-current 가 빈 문자열) 태그 푸시마다 실패했습니다.
#   커밋은 필요 없습니다 — init 직후에도 HEAD 가 브랜치를 가리킵니다.
GITREPO="$WORK/gitrepo"; mkdir -p "$GITREPO"
git -C "$GITREPO" init -q >/dev/null 2>&1
GITBR=$(git -C "$GITREPO" branch --show-current 2>/dev/null)
if [ -n "$GITBR" ]; then
  gc=$(conf 'THEME="full"')
  eq "git 저장소에서 브랜치 표시" \
     "$(payload --arg d "$GITREPO" '.workspace.current_dir=$d' | render "$gc" | grep -c '⎇')" "1"
  gc=$(conf 'THEME="full"' 'USE_EMOJI=0')
  eq "이모지 끄면 브랜치도 글자로" \
     "$(payload --arg d "$GITREPO" '.workspace.current_dir=$d' | render "$gc" | grep -c 'git:')" "1"
else
  pass "git 브랜치 검사 건너뜀 (git 없음)"
fi
printf 'THEME="full\nif then ((\n' > "$WORK/broken.conf"
eq "깨진 conf → 죽지 않음" "$(payload | STATUSLINE_CONF="$WORK/broken.conf" "$SL" >/dev/null 2>&1; echo $?)" "0"
c=$(conf 'THEME="full"' 'TWO_LINES=1' 'LINE2_ITEMS="cost"' 'SHOW_COST=0')
eq "아랫줄 항목 없으면 한 줄" "$(payload | render "$c" | wc -l | tr -d ' ')" "1"

# ── 5. 값 정확성 (칸 밀림 회귀) ──────────────────────────────────
group "5. 값 정확성"
c=$(conf 'THEME="full"')
eq "컨텍스트 %"   "$(payload | render "$c" | grep -o '23%' | head -1)" "23%"
eq "비용 표기"    "$(payload | render "$c" | grep -o '\$3\.42' | head -1)" '$3.42'
eq "비용 없으면 생략" "$(payload 'del(.cost)' | render "$c" | grep -c '\$')" "0"
eq "5시간 한도"   "$(payload | render "$c" | grep -o '🕐 9%' | head -1)" "🕐 9%"
eq "used_percentage 없으면 토큰으로 계산" \
   "$(payload 'del(.context_window.used_percentage)' | render "$c" | grep -o '23%' | head -1)" "23%"
# ratemodel 은 기본이 막대 표시라 "🧠 fable ▓▓▓▓▓▓│░░░ 63%" 형태입니다
eq "모델별 한도 자동 인식" \
   "$(payload '.rate_limits.seven_day_fable={used_percentage:63,resets_at:(now+400000|floor)}' | render "$c" | grep -c '🧠 fable .*63%')" "1"
eq "모델별 한도 없으면 미표시" "$(payload | render "$c" | grep -c '🧠')" "0"
eq "모델명 중복 제거" "$(payload | render "$c" | grep -c 'Opus 5 (1M)')" "1"

# ── 5b. 한도 막대 + 속도 마커 ────────────────────────────────────
group "5b. 속도 마커"
NOW=$(date +%s); WK=604800
wk() {  # $1 = 사용%, $2 = 경과% → 그 상황의 payload
  payload --argjson p "$1" --argjson r "$((NOW + WK - (WK * $2 / 100)))" \
          '.rate_limits.seven_day={used_percentage:$p,resets_at:$r}'
}
pc=$(conf 'THEME="full"')
eq "기본 테마는 full"        "$(STATUSLINE_CONF="$WORK/no-such.conf" "$SL" --dump-config | sed -n 's/^THEME=//p')" "full"
eq "7일 한도에 막대 표시"    "$(wk 50 50 | render "$pc" | grep -c '│')" "1"
# 칸 수는 ASCII 모드로 셉니다 (윈도우 Git Bash 는 로케일에 따라 UTF-8 을 바이트로 세어버림)
ac=$(conf 'THEME="full"' 'USE_EMOJI=0')
eq "막대 길이 = BAR_WIDTH"   "$(wk 50 50 | render "$ac" | sed -n '2p' | sed 's/.*7d //; s/ .*//' | tr -cd '#.|' | wc -c | tr -d ' ')" "10"
eq "빠르면 ▲"               "$(wk 70 40 | render "$pc" | grep -c '70%▲')" "1"
eq "느리면 ▼"               "$(wk 11 66 | render "$pc" | grep -c '11%▼')" "1"
eq "정상이면 화살표 없음"    "$(wk 50 50 | render "$pc" | grep -c '50%[▲▼]')" "0"
eq "5시간은 글자 유지"       "$(wk 50 50 | render "$pc" | grep -c '🕐 9% →')" "1"

# 한도 색은 %가 아니라 「리셋까지 남은 시간에 견준 속도」로 정합니다 (RATE_COLOR=pace, 기본)
#   빨강 = 흘러간 시간보다 PACE_TOL 이상 앞서 씀 / 노랑 = 거의 같은 속도 / 초록 = PACE_TOL 이상 덜 씀
h5() {  # $1 = 사용%, $2 = 리셋까지 남은 초 → 5시간 한도 payload
  payload --argjson p "$1" --argjson r "$((NOW + $2))" \
          '.rate_limits.five_hour={used_percentage:$p,resets_at:$r}'
}
eq "기본 색 기준은 속도(pace)"     "$(STATUSLINE_CONF="$WORK/no-such.conf" "$SL" --dump-config | sed -n 's/^RATE_COLOR=//p')" "pace"
eq "절대치 낮아도 빠르면 빨강"     "$(wk 30 10 | STATUSLINE_CONF="$pc" "$SL" | grep -c '\[1;31m📅')" "1"
eq "시간과 같은 속도면 노랑"       "$(wk 50 50 | STATUSLINE_CONF="$pc" "$SL" | grep -c '38;5;227m📅')" "1"
eq "77%여도 리셋이 코앞이면 초록"  "$(wk 77 98 | STATUSLINE_CONF="$pc" "$SL" | grep -c '38;5;155m📅')" "1"
eq "5시간 92%여도 20분 뒤 리셋이면 노랑" "$(h5 92 1200 | STATUSLINE_CONF="$pc" "$SL" | grep -c '38;5;227m🕐')" "1"
eq "5시간도 여유 있으면 초록"      "$(h5 40 3600 | STATUSLINE_CONF="$pc" "$SL" | grep -c '38;5;155m🕐')" "1"
eq "5시간도 빨리 쓰면 빨강"        "$(h5 50 14400 | STATUSLINE_CONF="$pc" "$SL" | grep -c '\[1;31m🕐')" "1"
eq "100%(한도 도달)는 언제나 빨강" "$(h5 100 600 | STATUSLINE_CONF="$pc" "$SL" | grep -c '\[1;31m🕐')" "1"
eq "리셋이 지난 옛 값은 흐리게" \
   "$(payload --argjson r "$((NOW-100))" '.rate_limits.seven_day={used_percentage:90,resets_at:$r}' \
      | STATUSLINE_CONF="$pc" "$SL" | grep -c '\[90m📅')" "1"
lv=$(conf 'THEME="full"' 'RATE_COLOR="level"')
eq "level: 예전처럼 %로 (77%는 노랑)" "$(wk 77 98 | STATUSLINE_CONF="$lv" "$SL" | grep -c '38;5;227m📅')" "1"
eq "level: 빠르면 노랑도 그대로"   "$(wk 30 10 | STATUSLINE_CONF="$lv" "$SL" | grep -c '38;5;227m📅')" "1"

# 리셋까지 남은 시간 — 경계에서 1초만 밀려도 표기가 바뀌므로 시(hour) 한가운데 값을 씁니다
# 경과 55% → 남은 45% = 272160초 = 3d3h36m
eq "막대 뒤에 남은 시간"     "$(wk 50 55 | render "$pc" | grep -c '50% → 3d3h')" "1"
# 경과 40% → 남은 60% = 362880초 = 4d4h48m (▲ 뒤에 붙는지)
eq "속도 마커 다음에 붙음"   "$(wk 70 40 | render "$pc" | grep -c '70%▲ → 4d4h')" "1"
eq "하루 미만은 시·분 표기"  \
   "$(payload --argjson r "$((NOW+16290))" '.rate_limits.five_hour={used_percentage:9,resets_at:$r}' \
      | render "$pc" | grep -c '9% → 4h31m')" "1"
ne=$(conf 'THEME="full"' 'RATE_ETA=0')
eq "RATE_ETA=0 이면 숨김"    "$(wk 50 55 | render "$ne" | grep -c '→')" "0"
eq "RATE_ETA=0 이어도 막대는 유지" "$(wk 50 55 | render "$ne" | grep -c '│')" "1"
pc=$(conf 'THEME="full"' 'PACE_BAR="rate5h rate7d"')
eq "PACE_BAR 에 넣으면 5시간도 막대" "$(wk 50 50 | render "$pc" | grep -c '🕐 [▓░│]*')" "1"
pc=$(conf 'THEME="full"' 'USE_EMOJI=0')
eq "이모지 끄면 마커도 ASCII" "$(wk 70 40 | render "$pc" | grep -c '7d [#.|]* 70%\^')" "1"
pc=$(conf 'THEME="full"')
eq "리셋 시각 지났으면 마커 없음" \
   "$(payload --argjson r "$((NOW-100))" '.rate_limits.seven_day={used_percentage:50,resets_at:$r}' | render "$pc" | grep -c '│')" "0"

# ── 5c. 색 구성 / 아이콘 ─────────────────────────────────────────
group "5c. 색 구성"
dk=$(conf 'THEME="full"' 'COLOR_SCHEME="dark"')
lt=$(conf 'THEME="full"' 'COLOR_SCHEME="light"')
eq "기본은 어두운 배경용"    "$(STATUSLINE_CONF="$WORK/no-such.conf" "$SL" --dump-config | sed -n 's/^COLOR_SCHEME=//p')" "dark"
eq "dark: 연한 색 사용"      "$(payload | STATUSLINE_CONF="$dk" "$SL" | tr -d '\n' | grep -c '38;5;155m')" "1"
eq "light: 연한 색 안 씀"    "$(payload | STATUSLINE_CONF="$lt" "$SL" | tr -d '\n' | grep -c '38;5;155m\|38;5;227m\|\[90m')" "0"
eq "light: 진한 초록으로"    "$(payload | STATUSLINE_CONF="$lt" "$SL" | tr -d '\n' | grep -c '38;5;28m')" "1"
eq "light: 구분자도 진하게"  "$(payload | STATUSLINE_CONF="$lt" "$SL" | tr -d '\n' | grep -c '38;5;240m')" "1"
pk=$(conf 'THEME="full"' 'COLOR_SCHEME="light"' "C_DIR=\$'\\033[38;5;201m'")
eq "개별 색이 COLOR_SCHEME 를 이김" "$(payload | STATUSLINE_CONF="$pk" "$SL" | tr -d '\n' | grep -c '38;5;201m')" "1"

# universal = 밝은 배경·어두운 배경 어디서나 읽히는 중간 명도 팔레트.
# 배경색 자동 감지가 불가능하므로, 배경을 자주 바꾸는 사람은 이걸 쓴다.
un=$(conf 'THEME="full"' 'COLOR_SCHEME="universal"')
eq "universal: 중간 초록 사용"    "$(payload | STATUSLINE_CONF="$un" "$SL" | tr -d '\n' | grep -c '38;5;35m')" "1"
eq "universal: 양극단 색 안 씀"   "$(payload | STATUSLINE_CONF="$un" "$SL" | tr -d '\n' | grep -c '38;5;155m\|38;5;28m\|\[90m')" "0"
# 막대의 빈 칸을 채운 칸과 같은 색으로 칠하면 경계가 뭉개져 읽을 수 없다.
eq "막대 빈칸은 별도 색(dark)"    "$(payload | STATUSLINE_CONF="$dk" "$SL" | tr -d '\n' | grep -c '38;5;240m')" "1"
eq "막대 빈칸은 별도 색(light)"   "$(payload | STATUSLINE_CONF="$lt" "$SL" | tr -d '\n' | grep -c '38;5;247m')" "1"
eq "막대 빈칸 색 직접 지정"       "$(payload | STATUSLINE_CONF="$(conf 'THEME="full"' "C_BAR_EMPTY=\$'\\033[38;5;202m'")" "$SL" | tr -d '\n' | grep -c '38;5;202m')" "1"
ik=$(conf 'THEME="full"' 'I_GIT="branch:"' 'I_DIR="~ "')
if [ -n "$GITBR" ]; then
  eq "아이콘 직접 지정"      "$(payload --arg d "$GITREPO" '.workspace.current_dir=$d' | render "$ik" | grep -c 'branch:')" "1"
else
  eq "아이콘 직접 지정"      "$(payload | render "$ik" | grep -c '~ ')" "1"
fi

# ── 6. 플랫폼 이식성 ─────────────────────────────────────────────
group "6. 플랫폼 이식성"
FB="$WORK/fakebin"; mkdir -p "$FB"
cat > "$FB/date" <<'EOF'
#!/bin/bash
if [ "$1" = "-r" ]; then echo "date: no such file" >&2; exit 1; fi
if [ "$1" = "-d" ]; then v="${2#@}"; shift 2; exec /bin/date -r "$v" "$@" 2>/dev/null; fi
exec /bin/date "$@"
EOF
chmod +x "$FB/date"
if [ -x /bin/date ] && /bin/date -r 0 '+%Y' >/dev/null 2>&1; then
  got=$(payload | PATH="$FB:$PATH" STATUSLINE_CONF="$c" "$SL" | strip | grep -c '📅')
  eq "GNU date 환경에서 날짜 렌더" "$got" "1"
else
  pass "GNU date 시뮬레이션 건너뜀 (이 환경은 이미 GNU date)"
fi
have=0
for h in md5 md5sum cksum; do command -v "$h" >/dev/null 2>&1 && have=$((have+1)); done
eq "해시 도구 최소 1개 존재" "$([ "$have" -ge 1 ] && echo y || echo n)" "y"

# 윈도우 네이티브 jq 는 stdout 을 텍스트 모드로 열어 모든 줄에 \r 을 붙입니다.
# 그대로 두면 "1000000\r" 이 되어 산술 계산이 전부 깨집니다. (2026-07-30 실제 발생)
REALJQ=$(command -v jq)
cat > "$FB/jq" <<EOF
#!/bin/bash
"$REALJQ" "\$@" | sed 's/\$/\r/'
EOF
chmod +x "$FB/jq"
cc=$(conf 'THEME="full"')
crlf_out=$(payload | PATH="$FB:$PATH" STATUSLINE_CONF="$cc" "$SL" 2>&1 | strip)
eq "CRLF jq: 산술 오류 없음"   "$(printf '%s' "$crlf_out" | grep -c 'arithmetic')" "0"
eq "CRLF jq: 모델명 표시됨"    "$(printf '%s' "$crlf_out" | grep -c 'Opus 5 (1M)')" "1"
eq "CRLF jq: 컨텍스트 정상"    "$(printf '%s' "$crlf_out" | grep -o '23%' | head -1)" "23%"
eq "CRLF jq: 한도 안 깨짐"     "$(printf '%s' "$crlf_out" | grep -c '🕐 9%')" "1"

# ── 7. 설치 ──────────────────────────────────────────────────────
group "7. 설치"
H=$(newhome 1)
CLAUDE_DIR="$H" bash "$INSTALL" --yes >/dev/null 2>&1
eq "신규 설치: 본체"   "$([ -x "$H/scripts/statusline.sh" ] && echo y || echo n)" "y"
eq "신규 설치: conf"   "$([ -f "$H/statusline.conf" ] && echo y || echo n)" "y"
eq "신규 설치: 스킬"   "$([ -f "$H/skills/a4p-statusline/SKILL.md" ] && echo y || echo n)" "y"
eq "신규 설치: 연결"   "$(jq -r '.statusLine.type' "$H/settings.json")" "command"

H=$(newhome 2)
printf '{"model":"opus","statusLine":{"type":"command","command":"old"}}\n' > "$H/settings.json"
CLAUDE_DIR="$H" bash "$INSTALL" --yes >/dev/null 2>&1
nbak=0; for b in "$H"/settings.json.bak.*; do [ -f "$b" ] && nbak=$((nbak+1)); done
eq "기존 설정: 백업 생성" "$nbak" "1"
eq "기존 설정: 옛 값 보존" "$(jq -r '.statusLine.command' "$H"/settings.json.bak.*)" "old"
eq "기존 설정: 다른 키 보존" "$(jq -r '.model' "$H/settings.json")" "opus"

H=$(newhome 3)
printf '{"statusLine":{"type":"command","command":"old"}}\n' > "$H/settings.json"
cp "$H/settings.json" "$WORK/orig3.json"
CLAUDE_DIR="$H" bash "$INSTALL" >/dev/null 2>&1 < /dev/null
eq "응답 없음 → 무변경" "$(cmp -s "$H/settings.json" "$WORK/orig3.json" && echo y || echo n)" "y"
eq "응답 없음 → 미설치" "$([ ! -f "$H/scripts/statusline.sh" ] && echo y || echo n)" "y"

H=$(newhome 4)
printf '{ broken json,,,\n' > "$H/settings.json"
cp "$H/settings.json" "$WORK/orig4.json"
CLAUDE_DIR="$H" bash "$INSTALL" --yes >/dev/null 2>&1
eq "깨진 settings → 무변경" "$(cmp -s "$H/settings.json" "$WORK/orig4.json" && echo y || echo n)" "y"
eq "깨진 settings → 미설치" "$([ ! -d "$H/scripts" ] && echo y || echo n)" "y"

H=$(newhome 5)
NOJQ="$WORK/nojq"; mkdir -p "$NOJQ"
for cmd in bash cat cp mv mkdir chmod date awk sed grep uname printf dirname mktemp cut wc tr ls; do
  p=$(command -v "$cmd" 2>/dev/null); [ -n "$p" ] && ln -sf "$p" "$NOJQ/$cmd" 2>/dev/null
done
PATH="$NOJQ" JQ_FALLBACK="$WORK/nonexistent-jq" CLAUDE_DIR="$H" bash "$INSTALL" --yes >/dev/null 2>&1
eq "jq 없음 → 중단" "$([ ! -f "$H/settings.json" ] && echo y || echo n)" "y"

H=$(newhome 6)
CLAUDE_DIR="$H" bash "$INSTALL" --dry-run >/dev/null 2>&1
eq "--dry-run → 아무것도 안 만듦" "$([ ! -f "$H/settings.json" ] && [ ! -d "$H/scripts" ] && echo y || echo n)" "y"

H=$(newhome 7)
CLAUDE_DIR="$H" bash "$INSTALL" --yes >/dev/null 2>&1
printf 'THEME="minimal"\n# 내 메모\n' > "$H/statusline.conf"
CLAUDE_DIR="$H" bash "$INSTALL" --yes >/dev/null 2>&1
eq "재설치: 기존 conf 보존" "$(grep -c 'minimal\|내 메모' "$H/statusline.conf")" "2"

# ── 8. 되돌리기 ──────────────────────────────────────────────────
group "8. 되돌리기"
H=$(newhome 8)
printf '{"hooks":{"Stop":[]}}\n' > "$H/settings.json"
CLAUDE_DIR="$H" bash "$INSTALL" --yes >/dev/null 2>&1
CLAUDE_DIR="$H" bash "$UNINSTALL" --yes >/dev/null 2>&1
eq "statusLine 제거됨"   "$(jq -r '.statusLine // "none"' "$H/settings.json")" "none"
eq "다른 키 보존"        "$(jq -r '.hooks | type' "$H/settings.json")" "object"
eq "본체 파일은 남김"    "$([ -f "$H/scripts/statusline.sh" ] && echo y || echo n)" "y"
eq "conf 는 남김"        "$([ -f "$H/statusline.conf" ] && echo y || echo n)" "y"
eq "두 번 실행해도 안전" "$(CLAUDE_DIR="$H" bash "$UNINSTALL" --yes >/dev/null 2>&1; echo $?)" "0"

# ── 9. 내 설정 → 배포 기본값 동기화 ──────────────────────────────
group "9. 설정 동기화"
SYNC="$ROOT/sync-my-config.sh"
if [ -f "$SYNC" ]; then
  eq "동기화 스크립트 문법" "$(bash -n "$SYNC" 2>/dev/null; echo $?)" "0"
  # --check 는 절대 파일을 쓰지 않습니다 (배포본 해시로 확인)
  before=$(cksum "$ROOT/statusline.conf.example" | cut -d' ' -f1)
  same=$(sed 's|^#  Claude Code 상태줄 — 설정 파일|#  Claude Code 상태줄 — 내 설정|' \
             "$ROOT/statusline.conf.example" > "$WORK/same.conf"; \
         STATUSLINE_CONF="$WORK/same.conf" bash "$SYNC" --check >/dev/null 2>&1; echo $?)
  eq "내용이 같으면 통과(0)" "$same" "0"
  printf 'BAR_WIDTH=14\n' >> "$WORK/same.conf"
  diffrc=$(STATUSLINE_CONF="$WORK/same.conf" bash "$SYNC" --check >/dev/null 2>&1; echo $?)
  eq "달라지면 알림(1)" "$diffrc" "1"
  printf 'SEP=" /Users/someone/x "\n' >> "$WORK/same.conf"
  piirc=$(STATUSLINE_CONF="$WORK/same.conf" bash "$SYNC" --yes >/dev/null 2>&1; echo $?)
  eq "치환 안 되는 개인정보는 차단(1)" "$piirc" "1"
  after=$(cksum "$ROOT/statusline.conf.example" | cut -d' ' -f1)
  eq "차단 시 배포본 무변경" "$after" "$before"
else
  pass "동기화 스크립트 없음 — 건너뜀"
fi

# ── 결과 ─────────────────────────────────────────────────────────
printf '\n──────────────────────────────────────────\n'
if [ "$FAIL" -eq 0 ]; then
  printf '\033[32m전체 통과\033[0m  %d개\n\n' "$PASS"
  exit 0
else
  printf '\033[31m실패 %d개\033[0m / 통과 %d개 (총 %d)\n\n' "$FAIL" "$PASS" "$N"
  exit 1
fi
