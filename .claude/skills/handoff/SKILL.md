---
name: handoff
description: 현재 작업을 다음 세션이나 다른 도구가 이어받도록 인계 문서로 요약한다.
argument-hint: "다음 세션에서 할 일"
disable-model-invocation: true
---
# handoff

현재 대화를 요약해 새 세션이 이어서 작업할 수 있는 인계 문서를 만든다. 저장소 밖 임시 디렉터리(세션 scratchpad, 없으면 `$TMPDIR`)에 저장하고 경로를 알린다. 저장소에 커밋하지 않는다.

1. 맨 위에 작성 시각(KST)을 적고, 모든 내용은 그 시각 기준이며 바뀌었을 수 있으니 행동 전에 현재 상태를 다시 확인하라고 적는다.
2. 기준 상태: 브랜치, HEAD 커밋, 작업 트리 변경 파일, 관련 기능 ID와 현재 Gate·승인 범위.
3. 한 일과 증거: 실행한 명령·결과, 통과하지 않은 상태(실패·미실행·skip·`ENVIRONMENT_ERROR`)를 그대로 옮긴다.
4. 남은 일: 다음 작업, 미검증 항목, 사용자 답을 기다리는 질문(ID·권장안·대안·영향).
5. 권장 스킬·agent: 다음 세션이 불러야 할 `.claude/skills`와 `.claude/agents` 이름.
6. 승인 문서·결정대장·커밋에 이미 있는 내용은 복제하지 않고 경로나 ID로 연결한다.
7. 비밀, 인증정보, 실제 고객·거래정보, 운영 설정은 넣지 않는다.

인자가 있으면 다음 세션의 목적으로 보고 그에 맞춰 범위를 줄인다. 인계 문서는 승인 근거가 아니다.

이 절차는 pg-lab `handoff` 스킬(Matt Pocock skills, MIT)을 FDS에 맞게 고쳐 쓴 것이다. 고지는 [LICENSE-mattpocock-skills](../LICENSE-mattpocock-skills)에 있다.
