# 장애 원인 분석: OOM, CPU 과점유, 교착상태

제공 앱 `agent-leak-app`에서 세 가지 장애를 재현하고 GitHub Issue 형식으로 정리했습니다.

| 보고서 | 현상 | 조치 | 결과 |
| --- | --- | --- | --- |
| [OOM](issues/01-oom.md) | 14초 만에 강제 종료 | MEMORY_LIMIT 100 → 512 | 200초 넘게 생존 |
| [CPU 과점유](issues/02-cpu.md) | 39초 만에 종료 | CPU_MAX_OCCUPY 100 → 40 | 200초 넘게 생존 |
| [Deadlock](issues/03-deadlock.md) | 프로세스는 있는데 멈춤 | MULTI_THREAD_ENABLE true → false | 계속 진행 |

## 🩺 사전평가 지적별 답

🔴 FAIL · 🟢 PASS 보완 · ✅ 답. 한 문서로 모은 것은 [docs/평가보완.md](docs/평가보완.md)입니다.

| # | 판정 | 지적·보완 | 답 | 근거 |
| --- | --- | --- | --- | --- |
| 1 | 🟢 PASS | Heap 증가를 연속 로그로 | ✅ 25→50→75→100MB 뒤 `MemoryGuard` 종료까지 한 블록에 있습니다. | 🔗 [01 OOM](issues/01-oom.md) |
| 2 | 🟢 PASS | 임시 완화와 근본 해결 구분 | ✅ 한도 100→512는 **임시 완화**입니다. 근본 해결은 코드가 쌓은 데이터를 해제하거나 상한을 두는 것입니다. | 🔗 [C](docs/미션답안.md#c-코드-수준-개선) |
| 3 | 🟢 PASS | CPU 상승과 종료를 연속으로 | ✅ 부하 5%에서 올라 57.45%에서 임계 위반, 39초에 종료(143). | 🔗 [02 CPU](issues/02-cpu.md) |
| 4 | 🟢 PASS | Before/After 한 줄 | ✅ CPU 100→40: 39초 종료 → 200초 이상 생존. | 🔗 [Before/After](docs/미션답안.md#한눈에-보는-before--after) |
| 5 | 🟢 PASS | PID·로그 정지·자원 고정의 인과 | ✅ 프로세스는 살아 있는데 두 스레드가 서로 기다려 일을 못 하므로 CPU 0%, 메모리 고정, 로그 정지가 함께 나타납니다. | 🔗 [03 Deadlock](issues/03-deadlock.md) |
| 6 | 🟢 PASS | 전후 시간 표 | ✅ true: 약 9초 뒤 멈춤 → false: 200초 이상 진행. | 🔗 [Before/After](docs/미션답안.md#한눈에-보는-before--after) |
| 7 | 🟢 PASS | 이슈 섹션 순서 | ✅ 현상 → 증거 → 원인 → 조치 순서로 읽습니다. | 🔗 [issues](issues) |
| 8 | 🟢 PASS | 로그마다 한 줄 해설 | ✅ `PID … RSS_MB`는 그 시각 실제 물리 메모리, `Current Heap`은 앱이 스스로 잰 값입니다. | 🔗 [01 OOM](issues/01-oom.md) |
| 9 | 🟢 PASS | 추출 항목과 목적 | ✅ 아래 표에 정리했습니다. | 🔗 [아래](docs/평가보완.md#더-자세히) |
| 10 | 🔴 FAIL | 도구 선택 이유와 옵션 의미 | ✅ `ps -ef` 생존 확인(`-e` 전체, `-f` 자세히), `ps -L` 스레드 확인(`-p` 대상, `-o` 칸 선택), `top -H -b -n 1` 지금의 CPU(`-H` 스레드, `-b` 글자 출력, `-n 1` 한 번). | 🔗 [옵션 표](docs/평가보완.md#더-자세히), [시연 시나리오](docs/시연시나리오.md), [실제 출력](issues/03-deadlock.md) |
| 11 | 🟢 PASS | 마지막 로그와 스레드 상태 연결 | ✅ 로그의 마지막 줄(어느 잠금을 기다리는지)과 `ps -L`의 대기 상태를 함께 봅니다. | 🔗 [G3](docs/미션답안.md#g3-교착상태의-개념과-도구로-찾는-방법) |
| 12 | 🟢 PASS | OOM Killer와 앱 보호장치 | ✅ OOM Killer는 **운영체제**가 메모리가 부족할 때 프로세스를 고르는 것이고, 이번 종료는 **앱 안의** `MemoryGuard`가 설정 한도에서 스스로 한 것입니다. | 🔗 [G1](docs/미션답안.md#g1-메모리-구조와-누수가-시스템에-주는-영향) |
| 13 | 🟢 PASS | SIGTERM의 의미 | ✅ `SIGTERM`(143)은 정리할 기회를 주는 종료 요청으로, Watchdog의 보호 조치입니다. | 🔗 [02 CPU](issues/02-cpu.md) |
| 14 | 🟢 PASS | 조건별 자원 흐름 | ✅ 상호 배제: 잠금은 한 스레드만. 점유 대기: A를 쥔 채 B를 요청. 비선점: 뺏을 수 없음. 순환 대기: 1→B(2가 점유), 2→A(1이 점유). | 🔗 [03 Deadlock](issues/03-deadlock.md) |
| 15 | 🟢 PASS | 획득 순서를 화살표로 | ✅ Thread-1: A → B 대기. Thread-2: B → A 대기. | 🔗 [03 Deadlock](issues/03-deadlock.md) |
| 16 | 🟢 PASS | 경보 전송 대상 | ✅ 지금은 화면과 관제 로그에만 남깁니다. 메일·메신저 전송은 구현하지 않았습니다. | 🔗 [monitor_v2.sh](bin/monitor_v2.sh) |
| 17 | 🟢 PASS | 판단 기준과 예방 기준 분리 | ✅ 판단: 중단 여부 → 남은 시간 → 확산. 예방: 메모리 상한과 해제, 작업 수 상한과 `sleep`, 잠금 순서 통일. | 🔗 [P](docs/미션답안.md#p-세-장애가-동시에-나면-무엇부터) |
| 18 | 🟢 PASS | 서버 전체에 번지는 조건 | ✅ CPU·메모리처럼 함께 쓰는 자원을 다 차지하면 번지고, 교착상태는 그 앱 안에 머뭅니다. | 🔗 [P](docs/미션답안.md#p-세-장애가-동시에-나면-무엇부터) |
| 19 | 🟢 PASS | CPU 수정 코드 예 | ✅ 아래 예시를 더했습니다(실행하지 않음). | 🔗 [아래](docs/평가보완.md#더-자세히) |
| 20 | 🟢 PASS | 이전과 개선 후 표 | ✅ 아래 표에 정리했습니다. | 🔗 [아래](docs/평가보완.md#더-자세히) |

## 📚 미션 답안

모든 답은 [docs/미션답안.md](docs/미션답안.md)에 모았습니다.

| 질문 | 링크 |
| --- | --- |
| 📄 Before / After 요약 | [답 보기](docs/미션답안.md#한눈에-보는-before--after) |
| ▶️ OOM은 왜 죽었나 | [답 보기](docs/미션답안.md#r2-oom-메모리-누수) |
| ▶️ CPU는 왜 종료됐나 | [답 보기](docs/미션답안.md#r3-cpu-과점유) |
| ▶️ 교착상태는 어떻게 알아냈나 | [답 보기](docs/미션답안.md#r4-교착상태) |
| ✏️ 메모리 구조와 누수의 영향 | [답 보기](docs/미션답안.md#g1-메모리-구조와-누수가-시스템에-주는-영향) |
| ✏️ CPU 과점유와 지연 | [답 보기](docs/미션답안.md#g2-cpu-과점유가-시스템-지연을-만드는-원리) |
| 🔗 monitor.sh 개선안 | [답 보기](docs/미션답안.md#m-monitorsh-개선안) |
| ✏️ 동시 장애 우선순위 | [답 보기](docs/미션답안.md#p-세-장애가-동시에-나면-무엇부터) |
| 🔗 코드 수준 개선 | [답 보기](docs/미션답안.md#c-코드-수준-개선) |
| ▶️ 재수행하며 달라진 점 | [답 보기](docs/미션답안.md#d-재수행하며-달라진-점) |
| 🩺 사전평가 보완 | [답 보기](docs/미션답안.md#e-사전평가-보완) |

## 실행 환경

- Docker 컨테이너 Ubuntu 24.04, x86_64 에뮬레이션 (앱이 x86용이고 GLIBC 2.38 이상이 필요함)
- 일반 계정 `agent-admin`으로 실행
- 관제는 프로세스별 CPU·메모리를 기록하는 `4-4_proc_monitor.sh`를 사용 (`evidence/*/proc.log`)

## 앱 실행 조건

`AGENT_HOME`, `AGENT_PORT=15034`, `AGENT_UPLOAD_DIR`, `AGENT_KEY_PATH`, `AGENT_LOG_DIR`, `MEMORY_LIMIT`(50~512), `CPU_MAX_OCCUPY`(10~100), `MULTI_THREAD_ENABLE`와 키 파일 `$AGENT_KEY_PATH/secret.key`가 필요합니다.

## 보너스와 관제 스크립트

- [스케줄링 방식 추론](issues/04-scheduling.md)
- [bin/monitor.sh](bin/monitor.sh): 대상 프로세스의 CPU·메모리 기록. `while true; do bash monitor.sh; sleep 1; done`

- [bin/monitor_v2.sh](bin/monitor_v2.sh): 1초 간격 관제와 경보(개선판)
- [scripts/재실행.sh](scripts/재실행.sh), 결과 [evidence/rerun](evidence/rerun)
- [examples/](examples): 누수·교착상태를 코드에서 고치는 예제

## 발표 자료

- 발표자료: [docs/발표자료.md](docs/발표자료.md)
- 시연 시나리오: [docs/시연시나리오.md](docs/시연시나리오.md)
