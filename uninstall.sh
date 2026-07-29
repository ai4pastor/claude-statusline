#!/bin/bash
# ══════════════════════════════════════════════════════════════════════
#  A4P statusline — 되돌리기
#
#  하는 일: settings.json 에서 statusLine 항목만 지웁니다 (지우기 전 백업).
#  하지 않는 일: 파일 삭제. 본체와 설정 파일은 그대로 남겨두고 위치만 알려드립니다.
#              (다시 쓰고 싶어질 수 있으니, 지우는 건 직접 하시도록 남깁니다)
#
#  사용법
#    bash uninstall.sh            되돌리기
#    bash uninstall.sh --yes      확인 질문 없이
# ══════════════════════════════════════════════════════════════════════

CLAUDE_DIR="${CLAUDE_DIR:-$HOME/.claude}"
SETTINGS="$CLAUDE_DIR/settings.json"
TARGET="$CLAUDE_DIR/scripts/statusline.sh"
CONF="$CLAUDE_DIR/statusline.conf"

ASSUME_YES=0
for a in "$@"; do
  case "$a" in
    --yes|-y) ASSUME_YES=1 ;;
    --help|-h) sed -n '2,16p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) printf '알 수 없는 옵션: %s\n' "$a"; exit 1 ;;
  esac
done

ok()   { printf '  \033[32m✅\033[0m %s\n' "$1"; }
warn() { printf '  \033[33m⚠️\033[0m  %s\n' "$1"; }
die()  { printf '\n  \033[31m❌ %s\033[0m\n\n' "$1"; exit 1; }

printf '\n\033[1mA4P statusline 되돌리기\033[0m\n\n'

JQ=$(command -v jq || echo /usr/bin/jq)
[ -x "$JQ" ] || die "jq 가 없어 settings.json 을 고칠 수 없습니다."
[ -f "$SETTINGS" ] && "$JQ" -e . "$SETTINGS" >/dev/null 2>&1 || \
  die "settings.json 이 없거나 올바른 JSON 이 아닙니다: $SETTINGS"

CUR=$("$JQ" -r '.statusLine.command // ""' "$SETTINGS" 2>/dev/null | tr -d '\r')
if [ -z "$CUR" ]; then
  warn "settings.json 에 statusLine 이 없습니다 — 이미 되돌려진 상태입니다"
  printf '\n'
  exit 0
fi
printf '  현재 설정: %s\n\n' "$CUR"

if [ "$ASSUME_YES" = 0 ]; then
  if [ -r /dev/tty ]; then
    printf '  이 statusLine 설정을 지울까요? [Y/n] ' > /dev/tty
    read -r ans < /dev/tty || ans=""
    case "$ans" in n|N|no|No|NO) printf '\n  취소했습니다. 아무것도 바꾸지 않았습니다.\n\n'; exit 0 ;; esac
  else
    die "확인 질문을 할 수 없는 환경입니다 (--yes 를 붙여 다시 실행하세요)"
  fi
fi

STAMP=$(date +%Y%m%d_%H%M%S)
cp "$SETTINGS" "$SETTINGS.bak.$STAMP" || die "백업에 실패해 중단했습니다"
ok "백업: $SETTINGS.bak.$STAMP"

TMPJ="${SETTINGS}.new.$$"
if "$JQ" --indent 2 'del(.statusLine)' "$SETTINGS" 2>/dev/null | tr -d '\r' > "$TMPJ" && \
   "$JQ" -e . "$TMPJ" >/dev/null 2>&1; then
  mv "$TMPJ" "$SETTINGS"
  ok "statusLine 설정을 지웠습니다"
else
  rm -f "$TMPJ" 2>/dev/null
  die "수정에 실패했습니다. 백업본이 그대로 남아 있습니다."
fi

printf '
──────────────────────────────────────────────────────────────
 Claude Code 를 새로 열면 기본 상태줄로 돌아갑니다.

 아래 파일은 \033[1m지우지 않고 그대로 두었습니다\033[0m.
 필요 없으시면 직접 지우시거나 휴지통으로 옮기세요.

   본체      %s
   설정      %s
   백업들    %s.bak.*
──────────────────────────────────────────────────────────────

' "$TARGET" "$CONF" "$SETTINGS"
exit 0
