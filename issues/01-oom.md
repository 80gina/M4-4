# [Bug] OOM - 메모리가 계속 늘다가 MemoryGuard가 프로세스를 강제 종료함

> ⚠️ 제출 전에 지울 안내: 아래 기록은 AI(Claude)가 실행해 얻은 것입니다. 본인이 다시 실행해 바꿔 넣고, 원인 분석은 본인 말로 고쳐 쓰세요.

## 1. Description (현상 설명)
- `agent-leak-app`을 `MEMORY_LIMIT=100`으로 실행하면 14초 만에 `Killed`가 찍히고 종료된다(종료 코드 137 = SIGKILL).
- 그 사이 메모리 사용량은 약 3초마다 25MB씩 늘었고 줄지 않았다.

## 2. Evidence & Logs (증거 자료)

프로그램 로그 (`MEMORY_LIMIT=100`):

```text
   ... MEMORY_LIMIT=100MB, CPU_MAX_OCCUPY=50%, MULTI_THREAD_ENABLE=False
 [ MEMORY ] Limit: 100MB   [ WARNING: Recommend Over 256MB ]
2026-12-10 15:14:06,437 [INFO] [MemoryWorker] Current Heap: 25MB
2026-12-10 15:14:09,597 [INFO] [MemoryWorker] Current Heap: 50MB
2026-12-10 15:14:12,719 [INFO] [MemoryWorker] Current Heap: 75MB
2026-12-10 15:14:15,882 [INFO] [MemoryWorker] Current Heap: 100MB
2026-12-10 15:14:15,884 [CRITICAL] [MemoryGuard] Memory limit exceeded (100MB >= 100MB) / (Recommend Over 256MB)
2026-12-10 15:14:15,884 [CRITICAL] [MemoryGuard] Self-terminating process 1172 to prevent system instability.
Killed
```

프로세스별 관제 기록 (`4-4_proc_monitor.sh`, 3초 간격). `RSS_MB`가 실제로 차지한 물리 메모리다.

```text
[2026-12-10 15:14:08] PID:1172 CPU:6.0% MEM:0.9% RSS_MB:69.8 THREADS:2 STATE:S
[2026-12-10 15:14:12] PID:1172 CPU:5.3% MEM:1.2% RSS_MB:94.8 THREADS:2 STATE:S
[2026-12-10 15:14:15] PID:1172 EXITED
[2026-12-10 15:14:19] NOT_RUNNING: /home/agent-admin/agent-app/agent-leak-app
```

## 3. Root Cause Analysis (원인 분석)
- 힙(Heap) 값이 25 → 50 → 75 → 100MB로 한 방향으로만 늘었다. 프로그램이 만든 데이터를 해제하지 않고 계속 쌓는 메모리 누수로 추정한다(코드는 확인하지 않았다).
- 설정한 한도에 닿자 앱의 `MemoryGuard`가 스스로를 강제 종료했다. 운영체제의 OOM Killer가 아니라 앱 안의 보호 장치다(로그의 `Self-terminating`).
- 힙은 프로그램이 실행 중에 필요한 만큼 빌려 쓰는 메모리다. 돌려주지 않으면 물리 메모리 사용량(RSS)이 계속 커지고, 서버의 다른 프로그램이 쓸 메모리가 줄어든다.

## 4. Workaround & Verification (조치 및 검증)

`MEMORY_LIMIT`을 100에서 512로 올려 다시 실행했다.

| | Before | After |
| --- | --- | --- |
| MEMORY_LIMIT | 100MB | 512MB |
| 결과 | 14초 만에 강제 종료 | 200초 넘게 실행 (관찰을 위해 직접 중지) |

```text
MEMORY_LIMIT=100 CPU_MAX_OCCUPY=50 MULTI_THREAD_ENABLE=false → 14초 만에 종료, 종료 코드 137
MEMORY_LIMIT=512 CPU_MAX_OCCUPY=50 MULTI_THREAD_ENABLE=false → 200초가 지나도 실행 중 (관찰 종료를 위해 중지)
```

After 실행에서는 한도에 닿았을 때 종료하지 않고 캐시를 비웠다:

```text
2026-12-10 15:15:22,023 [INFO] [MemoryWorker] Current Heap: 450MB
2026-12-10 15:15:25,218 [INFO] [MemoryWorker] Current Heap: 475MB
2026-12-10 15:15:28,405 [INFO] [MemoryWorker] Current Heap: 500MB
2026-12-10 15:15:31,634 [INFO] [MemoryWorker] Current Heap: 525MB
2026-12-10 15:15:31,643 [WARNING] [MemoryWorker] Memory Usage Reached Limit (525MB). Starting cleanup...
2026-12-10 15:15:31,694 [INFO] [System] Memory Cache Flushed. Process Stabilized.
2026-12-10 15:15:36,814 [INFO] [MemoryWorker] Current Heap: 25MB
2026-12-10 15:15:39,924 [INFO] [MemoryWorker] Current Heap: 50MB
2026-12-10 15:15:43,107 [INFO] [MemoryWorker] Current Heap: 75MB
```

- 한도를 올리는 것은 임시 조치다. 근본적으로는 쌓이는 데이터를 해제하거나 크기를 제한하도록 코드를 고쳐야 한다.
