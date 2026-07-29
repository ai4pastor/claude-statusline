#!/bin/bash
# ══════════════════════════════════════════════════════════════════════
#  내 설정 → 배포 기본값 동기화
#
#  ~/.claude/statusline.conf 를 쓰면서 손본 값을 그대로
#  statusline.conf.example (수강생이 받는 기본값) 으로 옮깁니다.
#
#  개인 전용 값은 배포용으로 자동 치환하고,
#  개인정보(절대경로·이메일·키)가 섞여 있으면 중단합니다.
#
#  사용법
#    bash sync-my-config.sh            차이를 보여주고 물어봅니다
#    bash sync-my-config.sh --yes      묻지 않고 반영
#    bash sync-my-config.sh --check    차이만 확인 (CI·습관 점검용, 변경 없음)
# ══════════════════════════════════════════════════════════════════════

ROOT=$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")" && pwd)
SRC="${STATUSLINE_CONF:-$HOME/.claude/statusline.conf}"
DST="$ROOT/statusline.conf.example"
SL="$ROOT/statusline.sh"

MODE="ask"
for a in "$@"; do
  case "$a" in
    --yes|-y)  MODE="apply" ;;
    --check)   MODE="check" ;;
    --help|-h) sed -n '2,18p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) printf '알 수 없는 옵션: %s\n' "$a"; exit 1 ;;
  esac
done

ok()   { printf '  \033[32m✅\033[0m %s\n' "$1"; }
warn() { printf '  \033[33m⚠️\033[0m  %s\n' "$1"; }
die()  { printf '\n  \033[31m❌ %s\033[0m\n\n' "$1"; exit 1; }

printf '\n\033[1m내 설정 → 배포 기본값 동기화\033[0m\n'
printf '\033[90m%s\n  → %s\033[0m\n\n' "${SRC/#$HOME/\~}" "${DST/#$ROOT\//}"

[ -f "$SRC" ] || die "내 설정 파일이 없습니다: $SRC"
bash -n "$SRC" 2>/dev/null || die "내 설정 파일에 문법 오류가 있습니다. 먼저 고쳐 주세요."

# ── 개인 전용 값 → 배포용으로 치환 ────────────────────────────────
#    왼쪽 키를 오른쪽 값으로 바꿔서 내보냅니다. 새 개인 설정이 생기면 여기 추가.
scrub() {
  sed -e 's|^ALERT_ACTION=.*|ALERT_ACTION="/compact"|' \
      -e 's|^#  Claude Code 상태줄 — 내 설정|#  Claude Code 상태줄 — 설정 파일|'
}

TMP=$(mktemp) || die "임시 파일 생성 실패"
scrub < "$SRC" > "$TMP"

# ── 개인정보 점검 ─────────────────────────────────────────────────
#    원본과 치환본을 모두 봅니다. 치환으로 사라진 것은 알려만 주고,
#    치환본에까지 남아 있으면 배포되면 안 되므로 중단합니다.
PII='/Users/|/home/|@[a-zA-Z0-9.-]+\.(com|org|net|kr)|sk-[a-zA-Z0-9]|AIza[0-9A-Za-z]'
SRC_LEAK=$(grep -nE "$PII" "$SRC")
OUT_LEAK=$(grep -nE "$PII" "$TMP")

if [ -n "$OUT_LEAK" ]; then
  printf '  \033[31m❌ 배포본에 개인정보가 남아 중단합니다:\033[0m\n\n'
  printf '%s\n' "$OUT_LEAK" | sed 's/^/     /'
  printf '\n  내 설정에서 이 줄을 지우거나, 이 스크립트의 scrub() 에 치환 규칙을 추가하세요.\n\n'
  rm -f "$TMP"
  exit 1
fi
if [ -n "$SRC_LEAK" ]; then
  warn "내 설정에 있던 아래 내용은 치환되어 배포본에는 들어가지 않습니다:"
  printf '%s\n' "$SRC_LEAK" | sed 's/^/       /'
else
  ok "개인정보 없음"
fi

# ── 차이 ──────────────────────────────────────────────────────────
if diff -q "$DST" "$TMP" >/dev/null 2>&1; then
  ok "이미 같습니다 — 반영할 변경이 없습니다"
  rm -f "$TMP"
  exit 0
fi

printf '\n\033[1m바뀌는 내용\033[0m  (- 현재 배포본 / + 내 설정)\n\n'
diff -u "$DST" "$TMP" | tail -n +3 | grep -E '^[-+]' | grep -vE '^[-+][-+]' | sed 's/^/    /'
printf '\n'

if [ "$MODE" = "check" ]; then
  warn "차이가 있습니다. 반영하려면 --yes 없이 다시 실행하세요."
  rm -f "$TMP"
  exit 1
fi

if [ "$MODE" = "ask" ]; then
  if [ ! -r /dev/tty ]; then die "확인 질문을 할 수 없습니다 (--yes 를 붙이세요)"; fi
  printf '  배포 기본값에 반영할까요? [Y/n] ' > /dev/tty
  if ! read -r ans < /dev/tty; then die "응답을 받지 못해 중단합니다"; fi
  case "$ans" in n|N|no|No|NO) printf '\n  취소했습니다.\n\n'; rm -f "$TMP"; exit 0 ;; esac
fi

mv "$TMP" "$DST"
ok "반영 완료"

# ── 검증: 치환한 키를 빼고 두 설정의 '적용값' 이 같은지 ───────────
if [ -x "$SL" ]; then
  a=$(STATUSLINE_CONF="$SRC" "$SL" --dump-config | grep -v '^ALERT_ACTION=')
  b=$(STATUSLINE_CONF="$DST" "$SL" --dump-config | grep -v '^ALERT_ACTION=')
  if [ "$a" = "$b" ]; then
    ok "검증: 내 화면과 수강생 기본 화면이 동일합니다 (ALERT_ACTION 제외)"
  else
    warn "검증: 적용값이 다릅니다 — 아래를 확인하세요"
    diff <(printf '%s\n' "$a") <(printf '%s\n' "$b") | sed 's/^/     /'
  fi
fi

printf '\n  다음: git diff 로 확인한 뒤 커밋·푸시하면 수강생에게 반영됩니다.\n\n'
exit 0
