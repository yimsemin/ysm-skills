---
name: use-codex
description: Delegate a task to Codex, on the default or the second account, and report the answer with the remaining quota. Use when the user asks to hand work to Codex (“Codex에게 맡겨”, “2번째 계정으로 해줘”). Use the second account only when the user explicitly asks for it. Codex 위임·2번째 계정·남은 사용량 확인.
---

# use-codex

이 `SKILL.md`가 있는 폴더의 `scripts/codex.sh`로 실행한다. `codex exec`를 직접 조립하지 않는다.

```sh
sh "<스킬 폴더>/scripts/codex.sh" -C "<작업 폴더>" --prompt-file "<요청 파일>"
```

Windows PowerShell에서는 `sh` 대신 `& "$env:ProgramFiles\Git\bin\sh.exe"`로 실행한다. `bash`는 WSL이 잡히므로 쓰지 않는다.

- **계정**: 사용자가 2번째 계정을 지정한 요청에만 `--account second`를 붙인다. 지정하지 않은 작업에서는 2번째 계정의 폴더를 찾거나 로그인을 확인·안내하지 않는다.
- **요청**: 대화 맥락이 전달되지 않으므로 목적, 대상 파일, 완료 조건, 하지 말 일을 요청 파일에 적는다.
- **권한**: 기본은 읽기 전용이다. 파일 수정을 맡길 때만 `--write`를 붙이고, 커밋은 요청한 쪽에서 한다. 샌드박스 밖 실행은 Codex의 자동 검토가 판단하며, 승인되면 읽기 전용에서도 실행된다. 샌드박스를 끄는 옵션은 쓰지 않는다.
- **Chrome 조작**: `codex exec`는 Chrome에 연결되지 않으므로([openai/codex#70056](https://github.com/openai/codex/issues/70056), 2026-12-29 Windows·0.180.0 확인) 맡기지 말고 요청한 쪽의 브라우저 도구나 Codex 데스크톱 앱을 쓴다. CLI 버전이 올랐거나 사용자가 해결됐다고 하면 아래 문장을 먼저 맡겨 `OK`일 때만 맡긴다.
  `Chrome 플러그인으로만 열린 탭 수를 세라. 다른 방법을 쓰지 말고 제목과 URL은 출력하지 마라. "OK <탭 수>" 또는 "FAIL <오류>" 한 줄로 답하라.`
- **모델**: 지정이 없으면 버전이 가장 높은 `sol`과 `medium`을 쓴다. 사용자가 말한 값만 `--model`, `--effort`로 바꾼다.
- **Codex 안에서 호출**: 네트워크와 계정 폴더 쓰기가 필요하므로 샌드박스 밖 실행 승인을 받는다.

실행은 몇 분 이상 걸릴 수 있으므로 백그라운드로 돌린다. `codex 알림:`으로 시작하는 줄은 끝나기 전에도 나온다.

과부하(`Selected model is at capacity`)로 실패하면 몇 분 뒤 같은 모델로 한 번 다시 맡긴다. 또 실패하면 다음 시도를 걸어 둔 채 사용자에게 상황을 알린다. 모델은 사용자 지시 없이 바꾸지 않는다. `--write`였다면 다시 맡기기 전에 중간까지 바뀐 파일을 확인한다.

답변과 함께 계정, 모델, 남은 한도를 알린다. `NEEDS_APPROVAL`과 직접 승인 안내가 나오면 승인할 내용과 명령을 사용자에게 전달한다.

`codex` 명령이 없으면 직접 설치 방법을 고르지 말고 `setup-machine`의 개발 도구 기준을 따른다.

종료 코드 3은 로그인이 필요하다는 뜻이다. `--check`는 로그인 여부만 확인하며 어느 ChatGPT 계정인지는 알려 주지 않는다. 2번째 계정은 `--account second --setup`으로 폴더를 준비하고 출력된 명령을 전달한다. 로그인은 사용자가 하며 `auth.json`은 복사하지 않는다. 새 폴더에는 전역 지침이 없으므로 `setup-machine`으로 점검한다.
