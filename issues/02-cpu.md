# [Bug] CPU 과점유 - CPU 사용률이 임계치를 넘자 프로세스가 종료됨

> ⚠️ 제출 전에 지울 안내: 아래 기록은 AI(Claude)가 실행해 얻은 것입니다. 본인이 다시 실행해 바꿔 넣고, 원인 분석은 본인 말로 고쳐 쓰세요.

## 1. Description (현상 설명)
- `CPU_MAX_OCCUPY=100`으로 실행하면 CPU 부하가 5%에서 계속 올라가다가 57.45%에서 `CPU Threshold Violated!`가 찍히고 39초 만에 종료된다(종료 코드 143 = SIGTERM).

## 2. Evidence & Logs (증거 자료)

프로그램 로그 (`CPU_MAX_OCCUPY=100`):

```text
 [ CPU    ] Limit: 100%    [ WARNING: Recommend Under 50% ]
2026-12-10 15:18:01,493 [INFO] [CpuWorker] Started. Maximum CPU Limit: 100%
2026-12-10 15:18:01,497 [INFO] [CpuWorker] Current Load: 5.00%
2026-12-10 15:18:04,606 [INFO] [CpuWorker] Current Load: 10.55%
2026-12-10 15:18:07,722 [INFO] [CpuWorker] Current Load: 16.73%
2026-12-10 15:18:10,829 [INFO] [CpuWorker] Current Load: 22.38%
2026-12-10 15:18:13,939 [INFO] [CpuWorker] Current Load: 26.54%
2026-12-10 15:18:17,045 [INFO] [CpuWorker] Current Load: 31.60%
2026-12-10 15:18:20,152 [INFO] [CpuWorker] Current Load: 38.90%
2026-12-10 15:18:23,261 [INFO] [CpuWorker] Current Load: 39.49%
2026-12-10 15:18:26,369 [INFO] [CpuWorker] Current Load: 40.44%
2026-12-10 15:18:29,474 [INFO] [CpuWorker] Current Load: 48.67%
2026-12-10 15:18:32,580 [INFO] [CpuWorker] Current Load: 49.95%
2026-12-10 15:18:35,698 [INFO] [CpuWorker] Current Load: 57.45%
2026-12-10 15:18:35,812 [CRITICAL] [CpuWorker] CPU Threshold Violated! (57.45%).
Terminated
```

프로세스별 관제 기록:

```text
[2026-12-10 15:18:03] PID:9115 CPU:0.7% MEM:0.6% RSS_MB:45.0 THREADS:2 STATE:S
[2026-12-10 15:18:07] PID:9115 CPU:1.3% MEM:0.6% RSS_MB:45.0 THREADS:2 STATE:S
[2026-12-10 15:18:11] PID:9115 CPU:1.0% MEM:0.6% RSS_MB:45.0 THREADS:2 STATE:S
[2026-12-10 15:18:14] PID:9115 CPU:0.7% MEM:0.6% RSS_MB:45.0 THREADS:2 STATE:S
[2026-12-10 15:18:18] PID:9115 CPU:1.3% MEM:0.6% RSS_MB:45.0 THREADS:2 STATE:S
[2026-12-10 15:18:22] PID:9115 CPU:1.7% MEM:0.6% RSS_MB:45.0 THREADS:2 STATE:S
[2026-12-10 15:18:26] PID:9115 CPU:3.0% MEM:0.6% RSS_MB:45.0 THREADS:2 STATE:S
[2026-12-10 15:18:29] PID:9115 CPU:1.7% MEM:0.6% RSS_MB:45.0 THREADS:2 STATE:S
[2026-12-10 15:18:33] PID:9115 CPU:2.3% MEM:0.6% RSS_MB:45.0 THREADS:2 STATE:S
[2026-12-10 15:18:37] PID:9115 EXITED
[2026-12-10 15:18:40] NOT_RUNNING: /home/agent-admin/agent-app/agent-leak-app
```

- 운영체제에서 측정한 이 프로세스의 CPU는 0.7%에서 최고 3.0%로, 앱이 로그에 적은 부하(57%)보다 훨씬 낮다. 이 실험은 ARM PC에서 x86을 흉내 내어(에뮬레이션) 12코어 환경에서 실행했다. 로그의 `Current Load`는 앱이 자체적으로 계산한 값으로 추정한다.

## 3. Root Cause Analysis (원인 분석)
- 부하가 쉬지 않고 올라가서, 앱의 감시 기능(Watchdog)이 임계치(권장 50% 이하) 초과를 감지하고 SIGTERM으로 종료시켰다. 오류로 죽은 것이 아니라 보호 조치다.
- 한 프로세스가 CPU를 오래 차지하면 같은 코어를 기다리는 다른 프로세스가 늦게 실행되어 서버 전체의 응답이 느려진다.

## 4. Workaround & Verification (조치 및 검증)

`CPU_MAX_OCCUPY`를 100에서 40으로 낮춰 다시 실행했다.

| | Before | After |
| --- | --- | --- |
| CPU_MAX_OCCUPY | 100% | 40% |
| 결과 | 39초 만에 종료 (57.45%) | 200초 넘게 실행 (관찰을 위해 직접 중지) |

```text
MEMORY_LIMIT=512 CPU_MAX_OCCUPY=100 MULTI_THREAD_ENABLE=false → 39초 만에 종료, 종료 코드 143
MEMORY_LIMIT=512 CPU_MAX_OCCUPY=40 MULTI_THREAD_ENABLE=false → 200초가 지나도 실행 중 (관찰 종료를 위해 중지)
```

After 실행에서는 40%에 닿으면 부하를 낮췄다가 다시 올렸다:

```text
2026-12-10 15:19:04,345 [INFO] [CpuWorker] Current Load: 24.17%
2026-12-10 15:19:07,556 [INFO] [CpuWorker] Current Load: 31.14%
2026-12-10 15:19:10,685 [INFO] [CpuWorker] Current Load: 38.10%
2026-12-10 15:19:12,790 [INFO] [CpuWorker] Peak reached (40.00%). Starting cooldown...
2026-12-10 15:19:13,851 [INFO] [CpuWorker] Current Load: 40.00%
2026-12-10 15:19:16,985 [INFO] [CpuWorker] Current Load: 36.86%
2026-12-10 15:19:20,137 [INFO] [CpuWorker] Current Load: 29.25%
2026-12-10 15:19:23,264 [INFO] [CpuWorker] Current Load: 20.69%
2026-12-10 15:19:26,435 [INFO] [CpuWorker] Current Load: 16.45%
2026-12-10 15:19:29,682 [INFO] [CpuWorker] Current Load: 7.84%
2026-12-10 15:19:31,788 [INFO] [CpuWorker] Cooldown complete (5.00%). Resuming load increase...
2026-12-10 15:19:32,852 [INFO] [CpuWorker] Current Load: 5.00%
2026-12-10 15:19:36,026 [INFO] [CpuWorker] Current Load: 13.05%
2026-12-10 15:19:39,174 [INFO] [CpuWorker] Current Load: 16.38%
```

## 5. monitor.sh 관제 결과

[bin/monitor.sh](../bin/monitor.sh)로 2026-12-12에 같은 조건을 다시 실행했다. 전체 기록은 `evidence/monitor/`에 있다.

Before (`CPU_MAX_OCCUPY=100`): 28초 만에 종료, 종료 코드 143

```text
[2026-12-12 13:03:35] PROCESS:agent-leak-app PID:4889 CPU:4.0% RSS_MB:44.9 SYS_CPU:4.8% SYS_MEM:20.9% DISK_USED:1% FIREWALL:inactive
[2026-12-12 13:03:38] PROCESS:agent-leak-app PID:4889 CPU:2.0% RSS_MB:44.9 SYS_CPU:4.9% SYS_MEM:21.2% DISK_USED:1% FIREWALL:inactive
[2026-12-12 13:03:41] PROCESS:agent-leak-app PID:4889 CPU:0.0% RSS_MB:44.9 SYS_CPU:5.1% SYS_MEM:20.8% DISK_USED:1% FIREWALL:inactive
[2026-12-12 13:03:44] PROCESS:agent-leak-app PID:4889 CPU:0.0% RSS_MB:44.9 SYS_CPU:5.7% SYS_MEM:20.7% DISK_USED:1% FIREWALL:inactive
[2026-12-12 13:03:47] PROCESS:agent-leak-app PID:4889 CPU:0.0% RSS_MB:44.9 SYS_CPU:2.4% SYS_MEM:20.2% DISK_USED:1% FIREWALL:inactive
[2026-12-12 13:03:50] PROCESS:agent-leak-app PID:4889 CPU:0.0% RSS_MB:44.9 SYS_CPU:4.8% SYS_MEM:20.3% DISK_USED:1% FIREWALL:inactive
[2026-12-12 13:03:53] PROCESS:agent-leak-app PID:4889 CPU:0.0% RSS_MB:44.9 SYS_CPU:2.0% SYS_MEM:20.1% DISK_USED:1% FIREWALL:inactive
[2026-12-12 13:03:55] PROCESS:agent-leak-app PID:4889 CPU:0.0% RSS_MB:44.9 SYS_CPU:4.5% SYS_MEM:19.4% DISK_USED:1% FIREWALL:inactive
[2026-12-12 13:03:58] PROCESS:agent-leak-app PID:4889 CPU:0.0% RSS_MB:44.9 SYS_CPU:3.8% SYS_MEM:19.2% DISK_USED:1% FIREWALL:inactive
```

After (`CPU_MAX_OCCUPY=40`): 90초가 지나도 실행 중 (관찰 종료를 위해 중지). 관제 32회 가운데 프로세스 CPU 최고값은 19.0%였다.

`top`이 잡은 순간 급상승 (After 실행 중, `agent-leak-app` 72.7%):

```text
13:05:16
%Cpu(s):  1.4 us,  1.4 sy,  2.7 ni, 94.6 id,  0.0 wa,  0.0 hi,  0.0 si,  0.0 st
    PID USER      PR  NI    VIRT    RES    SHR S  %CPU  %MEM     TIME+ COMMAND
   6254 agent-a+  30  10  326380  74148  14364 S  72.7   0.9   0:02.92 agent-l+
```

**증거의 한계:** 운영체제에서 잰 CPU는 앱이 로그에 적는 부하(`Current Load`)보다 낮다. 급상승은 짧은 순간에만 나타나 몇 초 간격의 측정에는 잘 잡히지 않았고, 종료 조건(Watchdog)은 앱이 스스로 계산한 값을 기준으로 동작하는 것으로 추정한다. x86용 앱을 ARM PC에서 흉내 내어 실행한 환경이라는 점도 영향을 줄 수 있다.

## 6. 재수행과 개선 (2026-12-16)

AI(Claude)가 [monitor_v2.sh](../bin/monitor_v2.sh)로 다시 실행했다. 원본: [evidence/rerun](../evidence/rerun).

**두 측정값은 다른 것이다**

| 구분 | 누가 잰 값 | 이번 값 |
| --- | --- | --- |
| 앱 로그 `Current Load` | 앱이 스스로 계산 (Watchdog의 판단 기준으로 추정) | 종료 직전 50.77% |
| 운영체제 프로세스 CPU | `/proc/<PID>/stat`, 1~2초 간격 | 최고 5% |

**권장값과 조정 의도:** 부팅 화면의 권장은 `Under 50%`. 100이면 부하가 50%를 넘는 순간 종료됐다. **40**은 종료 선(50%)보다 여유를 두려는 값이고, 경계인 **50**도 90초 동안 `Peak reached → cooldown`을 거치며 살아 있었다.

**개선하며 고친 것:** 처음 만든 경보 기준 45%는 부하가 41.22% → 50.77%로 바로 뛰어 **종료 전에 울리지 않았다.** 40%로 낮춰 다시 실행하니 11:12:23에 경보, 11:12:29에 종료되어 **6초 전**에 알 수 있었다.

**코드 수준 개선(제안, 실행 안 함):** 작업 반복 안에 짧은 `sleep`을 넣어 CPU를 양보하고, 동시에 도는 작업 수에 상한을 두며, `SIGTERM`을 받으면 진행 상태를 저장하고 끝낸다.
