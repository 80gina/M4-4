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
