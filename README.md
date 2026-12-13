# 장애 원인 분석: OOM, CPU 과점유, 교착상태

제공 앱 `agent-leak-app`에서 세 가지 장애를 재현하고 GitHub Issue 형식으로 정리했습니다.

| 보고서 | 현상 | 조치 | 결과 |
| --- | --- | --- | --- |
| [OOM](issues/01-oom.md) | 14초 만에 강제 종료 | MEMORY_LIMIT 100 → 512 | 200초 넘게 생존 |
| [CPU 과점유](issues/02-cpu.md) | 39초 만에 종료 | CPU_MAX_OCCUPY 100 → 40 | 200초 넘게 생존 |
| [Deadlock](issues/03-deadlock.md) | 프로세스는 있는데 멈춤 | MULTI_THREAD_ENABLE true → false | 계속 진행 |

## 실행 환경

- Docker 컨테이너 Ubuntu 24.04, x86_64 에뮬레이션 (앱이 x86용이고 GLIBC 2.38 이상이 필요함)
- 일반 계정 `agent-admin`으로 실행
- 관제는 프로세스별 CPU·메모리를 기록하는 `4-4_proc_monitor.sh`를 사용 (`evidence/*/proc.log`)

## 앱 실행 조건

`AGENT_HOME`, `AGENT_PORT=15034`, `AGENT_UPLOAD_DIR`, `AGENT_KEY_PATH`, `AGENT_LOG_DIR`, `MEMORY_LIMIT`(50~512), `CPU_MAX_OCCUPY`(10~100), `MULTI_THREAD_ENABLE`와 키 파일 `$AGENT_KEY_PATH/secret.key`가 필요합니다.

## 보너스와 관제 스크립트

- [스케줄링 방식 추론](issues/04-scheduling.md)
- [bin/monitor.sh](bin/monitor.sh): 대상 프로세스의 CPU·메모리 기록. `while true; do bash monitor.sh; sleep 1; done`

## 발표 자료

- 발표자료: [docs/발표자료.md](docs/발표자료.md)
- 시연 시나리오: [docs/시연시나리오.md](docs/시연시나리오.md)
