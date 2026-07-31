---
name: a4p-statusline
description: Claude Code 화면 아래 상태줄(A4P statusline)을 말로 바꿔준다. "상태줄에서 비용 빼줘", "한 줄로 바꿔줘", "글자가 □ 로 깨져요", "상태줄이 안 보여요", "git 브랜치도 보여줘", "상태줄 알림 꺼줘", "상태줄 설정 어떻게 되어 있어?" 같은 요청에 사용한다. ~/.claude/statusline.conf 만 고치고, 상태줄 본체 파일은 절대 수정하지 않는다.
---

# A4P statusline 설정 도우미

사용자가 상태줄을 바꿔달라고 하면 이 절차를 따른다. 사용자는 대부분 개발자가 아니므로
**설명은 짧게, 결과는 눈으로 보여준다.**

## 파일 위치

| 무엇 | 경로 | 고쳐도 되나 |
|---|---|---|
| 설정 | `~/.claude/statusline.conf` | ✅ 여기만 고친다 |
| 본체 | `~/.claude/scripts/statusline.sh` | ❌ 절대 고치지 않는다 (업데이트하면 날아감) |
| 연결 | `~/.claude/settings.json` | ❌ 설치·제거 때만 (install.sh/uninstall.sh 담당) |

## 순서

### 1. 지금 상태를 먼저 읽는다 (추측하지 않는다)

```bash
~/.claude/scripts/statusline.sh --dump-config
```

테마까지 반영된 **실제 적용값**이 나온다. 이걸 보고 "이미 꺼져 있다" / "켜야 한다"를 판단한다.

### 2. 요청을 설정 이름으로 옮긴다

| 사용자가 이렇게 말하면 | 이 값을 바꾼다 | 켬/끔 |
|---|---|---|
| 모델 이름 | `SHOW_MODEL` | 1 / 0 |
| 컨텍스트, 막대, 용량, 얼마나 찼는지 | `SHOW_CONTEXT` | 1 / 0 |
| 폴더, 디렉토리, 어디 있는지 | `SHOW_DIR` | 1 / 0 |
| git, 브랜치 | `SHOW_GIT` | 1 / 0 |
| 비용, 요금, 돈, 얼마 썼는지 | `SHOW_COST` | 1 / 0 |
| 5시간 한도, 사용량 | `SHOW_RATE_5H` | 1 / 0 |
| 주간 한도, 7일 | `SHOW_RATE_7D` | 1 / 0 |
| 모델별 한도 | `SHOW_RATE_MODEL` | 1 / 0 |
| 사고 강도, effort | `SHOW_EFFORT` | 1 / 0 |
| 한 줄로 / 두 줄로 | `TWO_LINES` | 0 / 1 |
| 아이콘·이모지가 깨진다, □ 로 보인다 | `USE_EMOJI` | 0 |
| **글자가 흐리다·안 보인다, 흰 배경, 라이트 모드** | `COLOR_SCHEME` | `"light"` (어두운 배경이면 `"dark"`) |
| 특정 항목 색만 바꿔줘 | `C_DIR` `C_GIT` `C_COST` `C_MODEL` `C_DIM` 등 | ANSI 코드 (`COLOR_SCHEME` 보다 우선) |
| 아이콘 모양 바꿔줘 | `I_DIR` `I_GIT` `I_5H` `I_7D` `I_LIMIT` `I_COST` `I_FX` | 원하는 문자열 |
| 알림 꺼줘 / 켜줘 | `ENABLE_ALERT` | 0 / 1 |
| 전체 경로 보여줘 | `DIR_STYLE` | `"full"` / `"base"` |
| 막대를 길게/짧게 | `BAR_WIDTH` | 숫자 (기본 10) |
| 구분자 바꿔줘 | `SEP` | 예: `" \| "` |
| 아랫줄 배치 바꿔줘 | `LINE2_ITEMS` | `model context dir git cost rate5h rate7d ratemodel effort` 중 골라 나열 |
| 간단하게 / 전부 보여줘 | `THEME` | `"full"`(기본) / `"simple"` / `"minimal"` |
| 한도를 막대로 / 글자로 | `PACE_BAR` | `rate5h rate7d ratemodel` 중 막대로 볼 것만 나열 |
| 빠름·여유 판정을 민감하게/둔감하게 | `PACE_TOL` | 숫자 %p (기본 10, 작을수록 민감) |
| 리셋까지 남은 시간 빼줘 / 보여줘 | `RATE_ETA` | 0 / 1 (기본 1 — `→ 3d5h` 표시) |
| 몇 % 부터 빨갛게 | `WARN_AT`, `CRIT_AT` | 숫자 |

**주의**: 개별 `SHOW_*` 값은 `THEME`보다 우선한다. 사용자가 "비용 빼줘"라고 하면
`THEME`을 건드리지 말고 `SHOW_COST=0` 한 줄만 넣는다.

### 3. conf 파일을 고친다

Edit 도구로 `~/.claude/statusline.conf`를 수정한다. 규칙:

- 해당 줄이 **주석 처리되어 있으면** 주석을 풀고 값을 넣는다
  (`# SHOW_COST=1` → `SHOW_COST=0`)
- **이미 살아 있는 줄이면** 값만 바꾼다
- **아예 없으면** 파일 끝에 추가한다
- 사용자가 적어둔 다른 주석·설정은 **절대 지우지 않는다**

**속도 마커 설명이 필요하면**: 한도 막대 안의 `│` 는 "지금쯤이면 여기까지
써도 되는 위치"(창에서 흘러간 시간)다. 채운 칸이 `│` 를 넘어서면 예산보다
빨리 쓰는 중이고 막대가 노랑으로 바뀌며 `▲` 가 붙는다. 못 미치면 `▼`.

### 4. 결과를 보여준다

```bash
~/.claude/scripts/statusline.sh --preview
```

바뀐 모습을 출력해서 보여주고, 한 줄로 정리한다.
**"세션을 다시 열라"고 말하지 않는다** — 설정은 상태줄이 다음에 갱신될 때 바로 반영된다.

## "상태줄이 안 보여요" 라고 하면

설정을 고치기 전에 진단부터 돌린다.

```bash
~/.claude/scripts/statusline.sh --doctor
```

- `❌ jq 없음` → 진단이 안내하는 설치 명령을 그대로 알려준다
- `❌ statusLine 설정이 없습니다` → 설치가 안 된 것. `install.sh`를 다시 실행하도록 안내
- `❌ 설정 파일에 문법 오류` → 진단이 알려주는 줄을 고쳐준다
- 보이긴 하는데 **글자가 흐리다** → 진단 문제가 아니라 배경색 문제다.
  `COLOR_SCHEME="light"` 를 넣어준다. 폰트 자체는 터미널 앱 설정이라 바꿀 수 없다.
- 전부 ✅ 인데 안 보인다 → Claude Code를 새로 열어보라고 안내

## 하지 말 것

- 상태줄 본체(`statusline.sh`) 수정 — 업데이트하면 사라진다. 필요한 기능이 없으면
  "지금 버전에는 없는 기능"이라고 솔직히 말한다.
- `settings.json` 직접 편집 — 설치/제거 스크립트가 백업까지 하며 담당한다.
- 없는 설정 이름을 지어내기 — 위 표에 없으면 `--dump-config` 출력에 있는 이름만 쓴다.
- conf를 통째로 새로 쓰기 — 사용자의 주석이 날아간다. 필요한 줄만 고친다.
