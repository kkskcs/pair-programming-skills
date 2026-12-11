---
name: pp-plan
version: 0.1.0
description: pp-specify와 pp-architect 스킬을 조합하여 기획부터 설계까지 수행한다.
interaction: true
inputs:
  - name: 이름 (프로젝트/피처 식별자)
  - name: 모호성 최대 허용치
    optional: true
---

# pp-plan

pp-specify와 pp-architect 스킬을 조합하여 기획부터 설계까지 수행하는 워크플로우.

## 입력 프롬프트

```
1. 이름 (프로젝트/피처 식별자, 예: auth-refactor):
2. 모호성 최대 허용치 [미입력 시 pp-specify 기본값을 따름]:
```

- 아무것도 없으면 이름을 물어본다

## 동작

1. 입력받은 내용을 정리하여 출력한다.
2. `pp-specify` 스킬을 수행한다. (이름과 모호성 최대 허용치를 전달한다. 허용치가 미입력이면 값을 넘기지 않고 pp-specify의 기본값을 따른다. 재진입 시에도 최초 허용치를 그대로 유지한다.)
3. pp-specify가 "검토중" 또는 "미결"로 끝났으면 pp-architect로 넘어가지 않는다(규칙 참조).
4. `pp-architect` 스킬을 수행한다. (이름을 전달)
5. pp-architect가 "❌ 실현 불가"로 끝나면, 사용자에게 사유·대안을 안내하고 pp-specify로 돌아갈지 확인한다. 사용자가 동의하면 pp-specify로 돌아가고, 아니면 종료한다.
6. pp-specify가 "확정"이고 pp-architect가 "✅ 검증완료"이면 결과를 요약하고 종료한다. pp-architect가 "🔲 미결" 또는 "⚠️ 재검증 필요"로 끝났으면 해당 항목을 함께 요약하고 종료한다.

## 규칙

- 소스 코드 수정은 하지 않는다 (specs/, designs/ 산출물 작성만 허용).
- pp-specify가 "검토중" 또는 "미결" 상태로 끝났으면 pp-architect로 넘어가지 않고, 현재 상태를 요약한 뒤 plan을 종료한다.
- pp-architect ↔ pp-specify 간 동일 변경이 3회 이상 반복되거나, 변경 내용과 무관하게 왕복이 5회 이상 누적되면 사용자에게 경고하고 판단을 요청한다.
- 사용자가 중단하면 현재 단계의 결과까지 저장하고 종료한다.
