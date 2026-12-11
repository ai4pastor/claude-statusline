# Claude Code 상태줄

![ci](https://github.com/ai4pastor/claude-statusline/actions/workflows/ci.yml/badge.svg)

Claude Code 화면 맨 아래에 **지금 무엇을 얼마나 쓰고 있는지** 한눈에 보여줍니다.

```
Opus 5 (1M) · ▓▓░░░░░░░░ 23% · 📁 claude-statusline · ⎇ main
💰 $3.42 · 🕐 9% → 4h31m · 📅 ▓░░░░│░░░░ 11%▼ → 3d11h · 🖋 high
```

`bash`와 `jq` 말고는 아무것도 필요하지 않습니다. Node·npm·nvm을 설치하지 않습니다.
**네트워크에 접속하지 않고, 아무 정보도 수집하지 않습니다.**

---

## 설치

### macOS · Linux

터미널에 아래 한 줄을 붙여넣으세요.

```bash
bash -c "$(curl -fsSL https://raw.githubusercontent.com/ai4pastor/claude-statusline/main/install.sh)"
```

### Windows

먼저 준비물 두 개를 설치합니다. **Git과 jq는 별개입니다** — Git을 깔아도 jq는 없습니다.

```
winget install Git.Git
winget install jqlang.jq
```

설치한 뒤 **Git Bash를 새로 열고** 맥과 같은 한 줄을 붙여넣으세요.

```bash
bash -c "$(curl -fsSL https://raw.githubusercontent.com/ai4pastor/claude-statusline/main/install.sh)"
```

PowerShell을 쓰신다면 (이 경우에도 Git Bash가 필요합니다):

```powershell
git clone https://github.com/ai4pastor/claude-statusline
cd claude-statusline
.\install.ps1
```

> 무엇이 바뀌는지 먼저 보고 싶으면 미리보기로 돌리세요. 아무것도 바꾸지 않고 예정된 작업만 보여줍니다.
>
> ```bash
> bash -c "$(curl -fsSL https://raw.githubusercontent.com/ai4pastor/claude-statusline/main/install.sh)" _ --dry-run
> ```
>
> 한 줄 설치 명령 끝에 `--dry-run` 만 붙이면 설치 스크립트에 전달되지 않습니다 — 그 앞의 `_` 가 꼭 있어야 합니다. PowerShell은 `.\install.ps1 -DryRun`.

설치가 끝나면 **Claude Code를 새로 열어야** 상태줄이 보입니다.

---

## 무엇이 보이나요

| 표시 | 뜻 |
|---|---|
| `Opus 5 (1M)` | 지금 쓰는 모델과 컨텍스트 창 크기 |
| `▓▓░░░░░░░░ 23%` | 이 대화가 컨텍스트를 얼마나 채웠는지 |
| `📁 claude-statusline` | 지금 작업 중인 폴더 |
| `⎇ main` | git 브랜치 (git 폴더일 때만) |
| `💰 $3.42` | 이 세션에 든 비용 |
| `🕐 9% → 4h31m` | 5시간 한도 사용률과 초기화까지 남은 시간 |
| `📅 ▓░░░░│░░░░ 11%▼ → 3d11h` | 주간 한도와 초기화까지 남은 시간(3일 11시간) — **아래 설명 참고** |
| `🖋 high` | 사고 강도(effort) |

### 📅 막대 안의 `│` 와 색이 핵심입니다

`│` 는 **"지금쯤이면 여기까지 써도 되는 위치"** 입니다. 주간 한도에서 시간이 얼마나
흘렀는지를 나타냅니다. 채워진 칸이 이 선을 넘어섰다면 예산보다 빨리 쓰고 있다는 뜻입니다.

한도의 **색은 퍼센트가 아니라 이 선에 견준 속도**로 정해집니다.

| 색 | 뜻 | 이렇게 하세요 |
|---|---|---|
| 빨강 `▲` | 시간보다 빨리 쓰는 중 — 이 속도면 리셋 전에 한도가 찹니다 | 조금 아껴 쓰기 |
| 노랑 | 시간과 거의 같은 속도 | 지금처럼 |
| 초록 `▼` | 시간보다 덜 씀 — 이대로면 리셋 때 남습니다 | 더 써도 됩니다 |

```
사용 30% / 경과 10%   📅 ▓│▓░░░░░░░ 30%▲ → 6d7h    빨강 — 몰아 쓰는 중
사용 50% / 경과 50%   📅 ▓▓▓▓▓│░░░░ 50% → 3d12h    노랑 — 딱 맞는 속도
사용 77% / 경과 98%   📅 ▓▓▓▓▓▓▓░░│ 77%▼ → 2h44m   초록 — 리셋이 코앞인데 23%가 남았습니다
```

맨 뒤의 `→ 3d12h` 는 **한도가 초기화될 때까지 남은 시간**(3일 12시간)입니다. 하루가 안 남으면
`→ 2h44m` 처럼 시·분으로 바뀝니다. 이 표시가 거추장스러우면 `RATE_ETA=0` 으로 끌 수 있습니다.

첫 줄을 보세요. **30%면 숫자만으로는 안전해 보이지만**, 주가 시작된 지 얼마 안 됐으니
이 속도로는 주말 전에 한도가 찹니다. 퍼센트만 봐서는 절대 알 수 없는 신호입니다.
반대로 셋째 줄처럼 77%여도 리셋이 코앞이면 초록입니다 — 남은 23%를 마음껏 쓰셔도 됩니다.

5시간 한도(`🕐`)도 같은 규칙입니다. 92%여도 20분 뒤 리셋이면 노랑입니다.
단, **100%(한도 도달)는 리셋까지 막히므로 언제나 빨강**이고, 리셋이 이미 지난 옛 값은 흐리게 보입니다.
예전처럼 퍼센트만으로 칠하려면(60% 노랑·80% 빨강) 설정에 `RATE_COLOR="level"` 을 넣으세요.

---

## 설정 바꾸기

세 가지 방법이 있고, 모두 같은 파일(`~/.claude/statusline.conf`)을 고칩니다.
**바꾸면 바로 반영됩니다. 다시 시작할 필요 없습니다.**

### 1. Claude에게 말하기 (가장 쉬움)

설치할 때 스킬이 함께 들어갑니다. 그냥 말하면 됩니다.

> "상태줄에서 비용 빼줘"
> "한 줄로 바꿔줘"
> "글자가 잘 안 보여요"
> "상태줄 알림 꺼줘"

### 2. 메뉴에서 고르기

```bash
~/.claude/scripts/statusline.sh --config
```

번호를 누르면 켜고 꺼지고, 바뀐 모습이 그 자리에서 바로 보입니다.

### 3. 파일 직접 고치기

`~/.claude/statusline.conf` 를 열면 무엇을 바꿀 수 있는지 한국어로 다 적혀 있습니다.

---

## 보기 방식

### 테마

```bash
THEME="full"      # 기본 — 전부 보여줍니다
THEME="simple"    # 꼭 필요한 것만
THEME="minimal"   # 모델과 컨텍스트만
```

```
full     Opus 5 (1M) · ▓▓░░░░░░░░ 23% · 📁 claude-statusline · ⎇ main
         💰 $3.42 · 🕐 9% → 4h31m · 📅 ▓░░░░│░░░░ 11%▼ → 3d11h · 🖋 high

simple   Opus 5 (1M) · ▓▓░░░░░░░░ 23% · 📁 claude-statusline · ⎇ main · 🕐 9% → 4h31m

minimal  Opus 5 (1M) · ▓▓░░░░░░░░ 23%
```

### 한 줄 / 두 줄

```bash
TWO_LINES=0                                    # 한 줄로
LINE2_ITEMS="cost rate5h rate7d ratemodel effort"   # 아랫줄에 내려보낼 항목
```

쓸 수 있는 이름: `model` `context` `dir` `git` `cost` `rate5h` `rate7d` `ratemodel` `effort`

---

## 자주 겪는 문제

### 상태줄이 안 보여요

```bash
~/.claude/scripts/statusline.sh --doctor
```

무엇이 잘못됐는지 한국어로 알려주고, 고치는 방법까지 안내합니다.

```
[환경]
  ✅ 운영체제: mac (Darwin)
  ✅ bash 3.2.57
  ✅ jq 있음: /usr/bin/jq (jq-1.7.1-apple)
[Claude Code 연결]
  ✅ statusLine 연결됨: ~/.claude/scripts/statusline.sh
[설정]
  ✅ 설정 파일 정상: ~/.claude/statusline.conf (테마 full)
✅ 이상 없습니다.
```

문의하실 때 이 결과를 그대로 복사해서 보내주시면 가장 빠릅니다.

### 글자가 □ 로 깨져 보여요

터미널 폰트에 그 아이콘이 없어서 그렇습니다. 아이콘을 끄면 글자로 대체됩니다.

```bash
USE_EMOJI=0
```
```
Opus 5 (1M) · ##........ 23% · claude-statusline · git:main
$3.42 · 5h 9% → 4h31m · 7d #....|.... 11%v → 3d11h · fx high
```

### 흰 배경이라 글자가 흐릿해요

기본 색은 어두운 배경에 맞춰져 있습니다. 밝은 배경용으로 바꾸세요.

```bash
COLOR_SCHEME="light"
```

> 터미널이 배경색을 알려주지 않아 자동으로 판단할 수 없습니다. 직접 골라주셔야 합니다.

### 폰트를 바꾸고 싶어요

폰트는 **터미널 앱 설정**이라 이 도구가 바꿀 수 없습니다.
다만 아이콘 문자는 원하는 대로 지정할 수 있습니다.

```bash
I_GIT="branch:"   I_DIR="~ "   I_7D="week "
```

### 업데이트

설치 명령을 다시 실행하면 됩니다. **설정은 그대로 유지됩니다** —
설정은 본체와 다른 파일에 있어서 덮어써지지 않습니다.

### 지우고 싶어요

```bash
bash uninstall.sh
```

`settings.json` 에서 상태줄 설정만 지웁니다(지우기 전 백업합니다).
본체와 설정 파일은 **삭제하지 않고 그대로 둡니다** — 나중에 다시 쓰실 수 있으니
지우는 건 직접 하시도록 남깁니다.

---

## 이 도구가 하는 일과 하지 않는 일

**하는 일** — 설치할 때 딱 세 가지입니다.

1. `~/.claude/scripts/statusline.sh` 파일을 놓습니다
2. `~/.claude/statusline.conf` 설정 파일을 놓습니다 (이미 있으면 건드리지 않습니다)
3. `~/.claude/settings.json` 에 상태줄 4줄을 넣습니다 (**넣기 전 자동 백업**)

**하지 않는 일**

- 네트워크 접속 (설치 파일을 내려받을 때 말고는 통신하지 않습니다)
- 정보 수집·전송
- 파일 삭제
- 관리자 권한 요구

`settings.json` 이 올바른 JSON이 아니면 **아무것도 바꾸지 않고 중단**합니다.
이미 다른 상태줄을 쓰고 계시면 그 내용을 보여주고 물어봅니다.

---

## 필요한 것

| | |
|---|---|
| **운영체제** | macOS · Linux · Windows(Git Bash / WSL) |
| **bash** | 3.2 이상 (macOS 기본 bash 로 동작합니다) |
| **jq** | macOS 15+ 는 기본 탑재. **윈도우는 직접 설치해야 합니다** — Git에 포함되어 있지 않습니다 |

---

## 만든 이유

목회자를 위한 Claude Code 강의에서 쓰려고 만들었습니다.
수강생이 터미널에 익숙하지 않아도 설치와 설정이 막히지 않도록,
안내 문구와 오류 메시지를 전부 한국어로 썼습니다.

## 라이선스

MIT
