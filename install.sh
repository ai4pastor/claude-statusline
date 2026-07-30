#!/bin/bash
# ══════════════════════════════════════════════════════════════════════
#  A4P statusline — 설치
#
#  이 스크립트가 하는 일은 아래 세 가지뿐입니다.
#    1. ~/.claude/scripts/statusline.sh  파일을 놓습니다
#    2. ~/.claude/statusline.conf        설정 파일을 놓습니다 (있으면 그대로 둡니다)
#    3. ~/.claude/settings.json 에 statusLine 4줄을 넣습니다 (넣기 전 백업합니다)
#
#  하지 않는 일: 파일 삭제 · 데이터 수집 · 외부 전송 · 관리자 권한 요구
#
#  사용법
#    bash install.sh              보통 설치
#    bash install.sh --dry-run    무엇이 바뀔지만 보여주고 끝냅니다
#    bash install.sh --yes        확인 질문 없이 진행합니다
# ══════════════════════════════════════════════════════════════════════

REPO_RAW="https://raw.githubusercontent.com/ai4pastor/claude-statusline/main"
CLAUDE_DIR="${CLAUDE_DIR:-$HOME/.claude}"
SCRIPTS_DIR="$CLAUDE_DIR/scripts"
TARGET="$SCRIPTS_DIR/statusline.sh"
CONF="$CLAUDE_DIR/statusline.conf"
SETTINGS="$CLAUDE_DIR/settings.json"
SKILL_DIR="$CLAUDE_DIR/skills/a4p-statusline"

ASSUME_YES=0
DRY_RUN=0
for a in "$@"; do
  case "$a" in
    --yes|-y)   ASSUME_YES=1 ;;
    --dry-run)  DRY_RUN=1 ;;
    --help|-h)  sed -n '2,20p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) printf '알 수 없는 옵션: %s\n' "$a"; exit 1 ;;
  esac
done

say()  { printf '%s\n' "$1"; }
ok()   { printf '  \033[32m✅\033[0m %s\n' "$1"; }
warn() { printf '  \033[33m⚠️\033[0m  %s\n' "$1"; }
die()  { printf '\n  \033[31m❌ %s\033[0m\n\n' "$1"; exit 1; }
step() { printf '\n\033[1m%s\033[0m\n' "$1"; }

ask() {  # $1 = 질문 → 예면 0
  [ "$ASSUME_YES" = 1 ] && return 0
  local ans=""
  if [ ! -r /dev/tty ]; then
    warn "확인 질문을 할 수 없는 환경입니다 (--yes 를 붙여 다시 실행하세요)"
    return 1
  fi
  printf '  %s [Y/n] ' "$1" > /dev/tty
  # 응답을 못 받으면(EOF) "예" 로 간주하지 않습니다 — 안전 우선
  if ! read -r ans < /dev/tty; then
    warn "응답을 받지 못했습니다 — 안전하게 중단합니다 (--yes 를 붙이면 강제 진행)"
    return 1
  fi
  case "$ans" in n|N|no|No|NO) return 1 ;; *) return 0 ;; esac
}

case "$(uname -s 2>/dev/null)" in
  Darwin) OS=mac ;;
  Linux)  OS=linux ;;
  MINGW*|MSYS*|CYGWIN*) OS=windows ;;
  *) OS=unknown ;;
esac

printf '\n\033[1mA4P statusline 설치\033[0m\n'
printf '\033[90m네트워크 전송·데이터 수집 없음 · 설정 변경 전 자동 백업 · 언제든 되돌리기 가능\033[0m\n'
[ "$DRY_RUN" = 1 ] && printf '\033[33m[미리보기 모드] 실제로는 아무것도 바꾸지 않습니다\033[0m\n'

# ── 1. 준비물 확인 ───────────────────────────────────────────────
step "1. 준비물 확인"

JQ_FALLBACK="${JQ_FALLBACK:-/usr/bin/jq}"   # macOS 는 PATH 가 이상해도 여기 있습니다
if ! command -v jq >/dev/null 2>&1 && [ ! -x "$JQ_FALLBACK" ]; then
  printf '\n  \033[31m❌ jq 가 없습니다\033[0m — 이것 없이는 상태줄을 만들 수 없습니다.\n\n'
  case "$OS" in
    mac)     printf '  아래를 터미널에 붙여넣어 설치한 뒤, 이 설치를 다시 실행해 주세요:\n\n    brew install jq\n\n' ;;
    windows) printf '  아래를 터미널에 붙여넣어 설치한 뒤, 이 설치를 다시 실행해 주세요:\n\n    winget install jqlang.jq\n\n' ;;
    *)       printf '  아래를 터미널에 붙여넣어 설치한 뒤, 이 설치를 다시 실행해 주세요:\n\n    sudo apt install jq\n\n' ;;
  esac
  exit 1
fi
JQ=$(command -v jq || echo "$JQ_FALLBACK")
ok "jq 있음 ($("$JQ" --version 2>/dev/null))"
ok "운영체제: $OS"

[ -d "$CLAUDE_DIR" ] || die "$CLAUDE_DIR 폴더가 없습니다. Claude Code 를 한 번 실행한 뒤 다시 시도해 주세요."
ok "Claude Code 폴더 확인: $CLAUDE_DIR"

# ── 2. 본체 파일 확보 ────────────────────────────────────────────
step "2. 상태줄 파일 준비"

HERE=$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")" 2>/dev/null && pwd)
SRC_SH=""; SRC_CONF=""; SRC_SKILL=""
if [ -n "$HERE" ] && [ -f "$HERE/statusline.sh" ]; then
  SRC_SH="$HERE/statusline.sh"
  SRC_CONF="$HERE/statusline.conf.example"
  SRC_SKILL="$HERE/skills/a4p-statusline/SKILL.md"
  ok "내려받은 폴더에서 찾았습니다"
else
  TMPD=$(mktemp -d 2>/dev/null) || die "임시 폴더를 만들지 못했습니다"
  fetch() {  # $1 = URL, $2 = 저장 경로
    if command -v curl >/dev/null 2>&1; then curl -fsSL "$1" -o "$2"
    elif command -v wget >/dev/null 2>&1; then wget -qO "$2" "$1"
    else return 1; fi
  }
  fetch "$REPO_RAW/statusline.sh" "$TMPD/statusline.sh" || die "내려받기에 실패했습니다. 인터넷 연결을 확인해 주세요."
  fetch "$REPO_RAW/statusline.conf.example" "$TMPD/statusline.conf.example" || true
  fetch "$REPO_RAW/skills/a4p-statusline/SKILL.md" "$TMPD/SKILL.md" || true
  SRC_SH="$TMPD/statusline.sh"
  SRC_CONF="$TMPD/statusline.conf.example"
  SRC_SKILL="$TMPD/SKILL.md"
  ok "내려받기 완료"
fi

bash -n "$SRC_SH" 2>/dev/null || die "받은 파일이 손상되었습니다. 다시 시도해 주세요."
VER=$(bash "$SRC_SH" --version 2>/dev/null | tr -d '\r' | awk '{print $3}')
ok "버전 ${VER:-?} 확인"

# ── 3. 기존 설정 점검 ────────────────────────────────────────────
step "3. 기존 설정 점검"

if [ -f "$SETTINGS" ]; then
  "$JQ" -e . "$SETTINGS" >/dev/null 2>&1 || \
    die "settings.json 이 올바른 JSON 이 아닙니다. 이 파일을 먼저 고친 뒤 다시 실행해 주세요:
     $SETTINGS"
  ok "settings.json 정상"
  OLD=$("$JQ" -r '.statusLine.command // ""' "$SETTINGS" 2>/dev/null | tr -d '\r')
  if [ -n "$OLD" ]; then
    warn "이미 상태줄이 설정되어 있습니다:"
    printf '       %s\n' "$(printf '%s' "$OLD" | cut -c1-70)"
    printf '     (백업해 두므로 언제든 되돌릴 수 있습니다)\n'
    if [ "$DRY_RUN" = 0 ] && ! ask "이 설정을 A4P statusline 으로 바꿀까요?"; then
      say ""; say "  설치를 취소했습니다. 아무것도 바꾸지 않았습니다."; say ""
      exit 0
    fi
  fi
else
  warn "settings.json 이 없습니다 — 새로 만듭니다"
fi

if [ -f "$CONF" ]; then
  ok "설정 파일이 이미 있습니다 — 그대로 둡니다 ($CONF)"
  KEEP_CONF=1
else
  ok "설정 파일을 새로 놓습니다 ($CONF)"
  KEEP_CONF=0
fi

# ── 4. 적용 ──────────────────────────────────────────────────────
step "4. 적용"

STAMP=$(date +%Y%m%d_%H%M%S)

# settings.json 에 적을 경로는 홈을 ~ 로 줄여서 (다른 맥으로 옮겨도 동작하도록).
# 미리보기가 실제 기록값과 같아야 하므로 여기서 미리 정합니다.
CMD_PATH="$TARGET"
case "$TARGET" in "$HOME"/*) CMD_PATH="~${TARGET#"$HOME"}" ;; esac

if [ "$DRY_RUN" = 1 ]; then
  say "  [미리보기] 아래 작업을 하게 됩니다:"
  say "    · $TARGET  ← 상태줄 본체 복사"
  [ "$KEEP_CONF" = 0 ] && say "    · $CONF  ← 설정 파일 생성"
  [ -f "$SRC_SKILL" ] && say "    · $SKILL_DIR/SKILL.md  ← Claude 스킬 설치"
  [ -f "$SETTINGS" ] && say "    · $SETTINGS.bak.$STAMP  ← 백업"
  say "    · settings.json 의 statusLine 을 \"$CMD_PATH\" 로 지정"
  say ""
  say "  실제로 설치하려면 --dry-run 을 빼고 다시 실행하세요."
  say ""
  exit 0
fi

mkdir -p "$SCRIPTS_DIR" || die "$SCRIPTS_DIR 를 만들지 못했습니다"
cp "$SRC_SH" "$TARGET" || die "본체 복사에 실패했습니다"
chmod +x "$TARGET"
ok "본체 설치: $TARGET"

if [ "$KEEP_CONF" = 0 ] && [ -f "$SRC_CONF" ]; then
  cp "$SRC_CONF" "$CONF" && ok "설정 파일 생성: $CONF"
fi

# Claude 스킬 — "상태줄에서 비용 빼줘" 처럼 말로 설정할 수 있게 해줍니다
if [ -f "$SRC_SKILL" ]; then
  mkdir -p "$SKILL_DIR" 2>/dev/null
  if cp "$SRC_SKILL" "$SKILL_DIR/SKILL.md" 2>/dev/null; then
    ok "Claude 스킬 설치: $SKILL_DIR/SKILL.md"
  else
    warn "스킬 설치를 건너뛰었습니다 (상태줄 자체는 정상 동작합니다)"
  fi
fi

if [ -f "$SETTINGS" ]; then
  cp "$SETTINGS" "$SETTINGS.bak.$STAMP" || die "백업에 실패해 중단했습니다"
  ok "백업: $SETTINGS.bak.$STAMP"
else
  printf '{}\n' > "$SETTINGS"
fi

TMPJ="${SETTINGS}.new.$$"
if "$JQ" --indent 2 --arg cmd "$CMD_PATH" '.statusLine = {type:"command", command:$cmd}' \
     "$SETTINGS" 2>/dev/null | tr -d '\r' > "$TMPJ" && "$JQ" -e . "$TMPJ" >/dev/null 2>&1; then
  mv "$TMPJ" "$SETTINGS"
  ok "settings.json 에 상태줄 연결 완료"
else
  rm -f "$TMPJ" 2>/dev/null
  die "settings.json 수정에 실패했습니다. 백업본이 그대로 남아 있습니다."
fi

# ── 5. 확인 ──────────────────────────────────────────────────────
step "5. 확인"
printf '\n  설치된 상태줄은 이렇게 보입니다:\n\n'
"$TARGET" --preview 2>/dev/null | sed 's/^/    /'

printf '
──────────────────────────────────────────────────────────────
 설치가 끝났습니다. \033[1mClaude Code 를 새로 열면\033[0m 상태줄이 보입니다.

 설정 바꾸기      %s --config
                  또는 Claude 에게 "상태줄에서 비용 빼줘" 라고 말하세요
 안 보일 때       %s --doctor
 되돌리기         bash uninstall.sh
 설정 파일        %s
──────────────────────────────────────────────────────────────

' "$CMD_PATH" "$CMD_PATH" "$CONF"
exit 0
