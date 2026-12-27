---
name: use-antigravity
description: Delegate a task to Google Antigravity CLI (agy, Gemini models) and report the answer with the remaining quota. Use when the user asks for Antigravity or Gemini, or when user or project instructions allow delegating to it as needed. Antigravity(구글·Gemini) 위임·남은 사용량 확인.
---

# use-antigravity

이 `SKILL.md`가 있는 폴더의 `scripts/antigravity.sh`로 실행한다. `agy`를 직접 조립하지 않는다. 기본 설정의 `agy -p`는 승인 없이 파일을 쓰고 명령을 실행한다.

```sh
sh "<스킬 폴더>/scripts/antigravity.sh" -C "<작업 폴더>" --prompt-file "<요청 파일>"
```

Windows PowerShell에서는 `sh` 대신 `& "$env:ProgramFiles\Git\bin\sh.exe"`로 실행한다. `bash`는 WSL이 잡히므로 쓰지 않는다.

- **요청**: 대화 맥락이 전달되지 않으므로 목적, 대상 파일, 완료 조건을 요청 파일에 적는다.
- **권한**: 기본은 읽기 전용이다. 파일 수정을 맡길 때만 `--write`를 붙인다. 두 모드 모두 명령 실행과 MCP는 금지되므로 테스트·빌드는 요청한 쪽에서 한다. `--write`는 작업 폴더 밖에 새 파일을 만드는 것까지 막지 못하므로 끝난 뒤 변경을 확인한다.
- **모델**: 지정이 없으면 CLI 기본 모델과 `medium`을 쓴다. 사용자가 말한 값만 `--model`, `--effort`로 바꾼다.

답변과 함께 모델과 남은 한도를 알린다. `NEEDS_APPROVAL`과 직접 승인 안내가 나오면 승인할 내용과 명령을 사용자에게 전달한다.
