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

## 5. monitor.sh 관제 결과

대상 프로세스의 CPU·물리 메모리(RSS)를 남기도록 [bin/monitor.sh](../bin/monitor.sh)를 고쳐, 2026-12-12에 같은 조건으로 다시 실행했다. 전체 기록은 `evidence/monitor/`에 있다.

Before (`MEMORY_LIMIT=100`): 15초 만에 종료, 종료 코드 137

```text
[2026-12-12 13:01:33] PROCESS:agent-leak-app PID:49 CPU:11.0% RSS_MB:70.0 SYS_CPU:4.2% SYS_MEM:20.7% DISK_USED:1% FIREWALL:inactive
[2026-12-12 13:01:36] PROCESS:agent-leak-app PID:49 CPU:12.0% RSS_MB:95.0 SYS_CPU:6.2% SYS_MEM:22.0% DISK_USED:1% FIREWALL:inactive
[2026-12-12 13:01:39] PROCESS:agent-leak-app PID:49 CPU:0.0% RSS_MB:103.9 SYS_CPU:5.1% SYS_MEM:22.2% DISK_USED:1% FIREWALL:inactive
[2026-12-12 13:01:42] PROCESS:agent-leak-app PID:49 CPU:0.0% RSS_MB:120.0 SYS_CPU:4.4% SYS_MEM:22.8% DISK_USED:1% FIREWALL:inactive
```

After (`MEMORY_LIMIT=512`): 메모리가 547.5MB까지 오른 뒤 캐시를 비워 다시 내려갔고 프로세스는 살아 있었다.

```text
[2026-12-12 13:02:43] PROCESS:agent-leak-app PID:675 CPU:13.0% RSS_MB:472.5 SYS_CPU:7.1% SYS_MEM:23.4% DISK_USED:1% FIREWALL:inactive
[2026-12-12 13:02:46] PROCESS:agent-leak-app PID:675 CPU:16.0% RSS_MB:497.5 SYS_CPU:4.2% SYS_MEM:24.1% DISK_USED:1% FIREWALL:inactive
[2026-12-12 13:02:49] PROCESS:agent-leak-app PID:675 CPU:27.0% RSS_MB:522.5 SYS_CPU:7.4% SYS_MEM:25.1% DISK_USED:1% FIREWALL:inactive
[2026-12-12 13:02:52] PROCESS:agent-leak-app PID:675 CPU:15.0% RSS_MB:547.5 SYS_CPU:4.9% SYS_MEM:25.2% DISK_USED:1% FIREWALL:inactive
[2026-12-12 13:02:55] PROCESS:agent-leak-app PID:675 CPU:5.0% RSS_MB:47.4 SYS_CPU:6.3% SYS_MEM:26.4% DISK_USED:1% FIREWALL:inactive
[2026-12-12 13:02:58] PROCESS:agent-leak-app PID:675 CPU:0.0% RSS_MB:47.4 SYS_CPU:7.1% SYS_MEM:19.9% DISK_USED:1% FIREWALL:inactive
[2026-12-12 13:03:01] PROCESS:agent-leak-app PID:675 CPU:14.0% RSS_MB:72.4 SYS_CPU:6.5% SYS_MEM:21.1% DISK_USED:1% FIREWALL:inactive
```

## 6. 재수행과 개선 (2026-12-16)

AI(Claude)가 [monitor_v2.sh](../bin/monitor_v2.sh)로 다시 실행했다. 원본: [evidence/rerun](../evidence/rerun).

**RSS와 종료 시점 한 줄 비교:** RSS 44.9 → 69.9 → 94.9 → 119.9MB(Heap 25 → 75MB)로 오르다가, 75% 경보(11:08:14) **4초 뒤** 11:08:18에 종료(14초, 종료 코드 137).

| MEMORY_LIMIT | 100MB | 256MB | 300MB | 512MB |
| --- | --- | --- | --- | --- |
| 결과 | ❌ 14초 종료 | ❌ 35초 종료 | ✅ 82초 생존, 캐시 비움 | ✅ 생존(앞 실험) |

**권장값:** 부팅 화면의 `Recommend Over 256MB`는 "256 **초과**"다. 256으로는 `275MB >= 256MB`로 종료됐고 300은 캐시를 비우며 살아남았다. 여유를 두고 512를 쓰되, 누수를 고치기 전까지의 임시 조치다.

**코드 수준 개선(예시):** 제공 앱의 코드는 보지 않았다. 같은 증상을 흉내 낸 [examples/leak_fix.py](../examples/leak_fix.py)에서 계속 쌓는 `list`는 100MB까지 늘고, 크기를 제한한 `deque(maxlen=20)`은 20MB를 유지했다.
