# 장애 원인 분석: OOM, CPU 과점유, 교착상태

제공 앱 `agent-leak-app`에서 세 가지 장애를 재현하고 GitHub Issue 형식으로 정리했습니다.

| 보고서 | 현상 | 조치 | 결과 |
| --- | --- | --- | --- |
| [OOM](issues/01-oom.md) | 14초 만에 강제 종료 | MEMORY_LIMIT 100 → 512 | 200초 넘게 생존 |
| [CPU 과점유](issues/02-cpu.md) | 39초 만에 종료 | CPU_MAX_OCCUPY 100 → 40 | 200초 넘게 생존 |
| [Deadlock](issues/03-deadlock.md) | 프로세스는 있는데 멈춤 | MULTI_THREAD_ENABLE true → false | 계속 진행 |

## 🩺 사전평가 지적별 답

평가 항목 20개의 부족한 점·보완을 번호별로 답했습니다: [docs/평가보완.md](docs/평가보완.md)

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
