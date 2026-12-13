# [Analysis] 로그 패턴으로 추론한 스케줄링 방식 (보너스)

> ⚠️ 제출 전에 지울 안내: 아래 기록은 AI(Claude)가 실행해 얻은 것입니다. 본인이 다시 실행해 바꿔 넣고, 추론은 본인 말로 고쳐 쓰세요.

## 1. 로그 관찰 개요

`agent-leak-app`은 시작할 때 작업 세 개(`Thread-A`, `Thread-B`, `Thread-C`)를 등록하고 실행한다. 이 구간의 로그로 실행 순서와 교체 주기를 살폈다.

## 2. 증거 자료

`evidence/monitor/oom-after/app.log`에서 뽑은 줄:

```text
2026-12-12 13:01:50,860 [INFO] [Scheduler] Task Scheduler Initialized.
2026-12-12 13:01:50,864 [INFO] [Scheduler] Registered Tasks: ['Thread-A', 'Thread-B', 'Thread-C']
2026-12-12 13:01:50,867 [INFO] [Scheduler] Starting task execution...
2026-12-12 13:01:50,868 [INFO] [Thread-A] Task Started. Calculating... (20%)
2026-12-12 13:01:50,919 [INFO] [Thread-A] Calculating... (40%)
2026-12-12 13:01:50,971 [INFO] [Thread-A] Preempted. Progress saved at (40%)
2026-12-12 13:01:51,023 [INFO] [Thread-B] Task Started. Calculating... (20%)
2026-12-12 13:01:51,075 [INFO] [Thread-B] Calculating... (40%)
2026-12-12 13:01:51,126 [INFO] [Thread-B] Preempted. Progress saved at (40%)
2026-12-12 13:01:51,178 [INFO] [Thread-C] Task Started. Calculating... (20%)
2026-12-12 13:01:51,229 [INFO] [Thread-C] Calculating... (40%)
2026-12-12 13:01:51,281 [INFO] [Thread-C] Preempted. Progress saved at (40%)
2026-12-12 13:01:51,332 [INFO] [Thread-A] Resumed. Calculating... (60%)
2026-12-12 13:01:51,384 [INFO] [Thread-A] Calculating... (80%)
2026-12-12 13:01:51,435 [INFO] [Thread-A] Preempted. Progress saved at (80%)
2026-12-12 13:01:51,489 [INFO] [Thread-B] Resumed. Calculating... (60%)
2026-12-12 13:01:51,541 [INFO] [Thread-B] Calculating... (80%)
2026-12-12 13:01:51,593 [INFO] [Thread-B] Preempted. Progress saved at (80%)
2026-12-12 13:01:51,646 [INFO] [Thread-C] Resumed. Calculating... (60%)
2026-12-12 13:01:51,698 [INFO] [Thread-C] Calculating... (80%)
2026-12-12 13:01:51,750 [INFO] [Thread-C] Preempted. Progress saved at (80%)
2026-12-12 13:01:51,802 [INFO] [Thread-A] Resumed. Calculating... (100%)
2026-12-12 13:01:51,855 [INFO] [Thread-B] Resumed. Calculating... (100%)
2026-12-12 13:01:51,908 [INFO] [Thread-C] Resumed. Calculating... (100%)
2026-12-12 13:01:51,960 [INFO] [Scheduler] All tasks completed.
```

## 3. 패턴 분석

| 차례 | 실행한 작업 | 진행률 | 끝날 때 |
| --- | --- | --- | --- |
| 1 | A | 0 → 40% | Preempted |
| 2 | B | 0 → 40% | Preempted |
| 3 | C | 0 → 40% | Preempted |
| 4 | A | 40 → 80% | Preempted |
| 5 | B | 40 → 80% | Preempted |
| 6 | C | 40 → 80% | Preempted |
| 7~9 | A, B, C | 80 → 100% | 완료 |

- 한 번 차례를 잡으면 20%씩 두 단계(약 0.1초)를 하고 자리를 내준다.
- 순서는 항상 A → B → C이고, 진행률은 저장했다가 이어서 한다(`Resumed`).
- **FCFS(선착순)가 아니다.** A가 끝나기 전에 B와 C가 실행됐다.
- **우선순위 방식으로 보이지 않는다.** 어느 작업도 더 자주 또는 더 오래 실행되지 않았다.

**추론: 시간 할당량이 고정된 라운드 로빈(Round-Robin)** 이다. 로그만 보고 추론한 것이며 코드는 확인하지 않았다.

## 4. 장단점과 어울리는 서비스

> ✏️ 초안입니다. 본인 말로 고쳐 쓰세요.

| 항목 | 내용 |
| --- | --- |
| 장점 | 모든 작업이 곧 첫 차례를 받아 응답이 빠르고, 한 작업이 혼자 차지하지 못한다 |
| 단점 | 자주 바꾸는 만큼 교체 비용이 든다. 모두 함께 늦게 끝나 평균 완료 시간이 길어질 수 있다 |
| 어울리는 곳 | 여러 요청에 빨리 반응해야 하는 웹 서버, 대화형 프로그램 |
| 덜 어울리는 곳 | 처리량이 중요한 배치 작업. 하나씩 끝내는 FCFS가 교체 비용이 적다 |
