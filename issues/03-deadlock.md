# [Bug] Deadlock - 두 스레드가 서로의 자원을 기다리며 프로세스가 멈춤

> ⚠️ 제출 전에 지울 안내: 아래 기록은 AI(Claude)가 실행해 얻은 것입니다. 본인이 다시 실행해 바꿔 넣고, 원인 분석은 본인 말로 고쳐 쓰세요.

## 1. Description (현상 설명)
- `MULTI_THREAD_ENABLE=true`로 실행하면 시작 약 9초 뒤부터 로그가 더 이상 나오지 않는다.
- 프로세스는 종료되지 않고 PID가 남아 있지만 CPU는 0%이고 메모리도 변하지 않는다. 150초 동안 지켜본 뒤 직접 중지했다.

## 2. Evidence & Logs (증거 자료)

프로그램 로그의 마지막 부분:

```text
 [ THREAD ] Concurrency: True   [ WARNING ]
 >>> SYSTEM WARNING: POTENTIAL DEADLOCK IN CONCURRENT MODE.
2026-12-10 15:22:25,342 [WARNING] [AgentWorker] Initializing concurrent transaction processors...
2026-12-10 15:22:30,371 [INFO] [Worker-Thread-1] Process Started. Attempting to lock [Shared_Memory_A]...
2026-12-10 15:22:30,377 [INFO] [AgentWorker][Worker-Thread-2] Process Started. Attempting to lock [Socket_Pool_B]...
2026-12-10 15:22:30,378 [INFO] [AgentWorker][Worker-Thread-1] LOCK ACQUIRED: [Shared_Memory_A]. (Holding...)
2026-12-10 15:22:30,379 [INFO] [AgentWorker] Waiting for worker threads to complete transactions...
2026-12-10 15:22:30,380 [INFO] [AgentWorker][Worker-Thread-2] LOCK ACQUIRED: [Socket_Pool_B]. (Holding...)
2026-12-10 15:22:30,381 [INFO] [AgentWorker][Worker-Thread-1] Processing critical data in Memory A...
2026-12-10 15:22:30,384 [INFO] [AgentWorker][Worker-Thread-2] Establishing network connections in Pool B...
2026-12-10 15:22:32,386 [INFO] [AgentWorker][Worker-Thread-1] Need resource [Socket_Pool_B] to finish job.
2026-12-10 15:22:32,388 [INFO] [AgentWorker][Worker-Thread-2] Need resource [Shared_Memory_A] to write logs.
2026-12-10 15:22:32,388 [INFO] [AgentWorker][Worker-Thread-1] WAITING for [Socket_Pool_B]... (Status: BLOCKED)
2026-12-10 15:22:32,389 [INFO] [AgentWorker][Worker-Thread-2] WAITING for [Shared_Memory_A]... (Status: BLOCKED)
```

PID와 스레드 상태 (`ps -ef`, `ps -L`, `top -H`). 이전 실험에서 남은 종료된 프로세스(defunct) 줄은 뺐다.

```text
$ ps -ef | grep agent-leak-app
root       17896   17871  0 15:22 ?        00:00:00 /usr/bin/su su agent-admin -c cd /home/agent-admin/agent-app && AGENT_HOME=/home/agent-admin/agent-app AGENT_PORT=15034 AGENT_UPLOAD_DIR=/home/agent-admin/agent-app/upload_files AGENT_KEY_PATH=/home/agent-admin/agent-app/api_keys AGENT_LOG_DIR=/var/log/agent-app MEMORY_LIMIT=512 CPU_MAX_OCCUPY=40 MULTI_THREAD_ENABLE=true PYTHONUNBUFFERED=1 exec /home/agent-admin/agent-app/agent-leak-app
agent-a+   17902   17896  0 15:22 ?        00:00:00 /home/agent-admin/agent-app/agent-leak-app /home/agent-admin/agent-app/agent-leak-app
agent-a+   17906   17902  0 15:22 ?        00:00:00 /home/agent-admin/agent-app/agent-leak-app /home/agent-admin/agent-app/agent-leak-app
$ ps -L -p 17902 -o pid,tid,stat,%cpu,%mem,time,wchan:20,comm
    PID     TID STAT %CPU %MEM     TIME WCHAN                COMMAND
  17902   17902 Ssl   0.2  0.1 00:00:00 -                    agent-leak-app
  17902   17905 Ssl   0.0  0.1 00:00:00 -                    agent-leak-app
$ ps -L -p 17906 -o pid,tid,stat,%cpu,%mem,time,wchan:20,comm
    PID     TID STAT %CPU %MEM     TIME WCHAN                COMMAND
  17906   17906 SNl   0.5  0.5 00:00:00 -                    agent-leak-app
  17906   17908 Sl    0.0  0.5 00:00:00 -                    agent-leak-app
  17906   18099 SNl   0.0  0.5 00:00:00 -                    agent-leak-app
  17906   18100 SNl   0.0  0.5 00:00:00 -                    agent-leak-app
$ top -H -b -n 1  (agent 프로세스의 스레드)
top - 15:24:53 up  1:24,  0 user,  load average: 0.52, 0.44, 0.39
Threads:  29 total,   1 running,  19 sleeping,   0 stopped,   9 zombie
%Cpu(s): 10.7 us,  5.0 sy,  0.0 ni, 84.3 id,  0.0 wa,  0.0 hi,  0.0 si,  0.0 st 
MiB Mem :   7726.5 total,   5450.4 free,   1194.0 used,   1277.3 buff/cache     
MiB Swap:   2048.0 total,   2048.0 free,      0.0 used.   6532.5 avail Mem 

    PID USER      PR  NI    VIRT    RES    SHR S  %CPU  %MEM     TIME+ COMMAND
  17902 agent-a+  20   0  149952   8656   4448 S   0.0   0.1   0:00.39 agent-l+
  17905 agent-a+  20   0  149952   8656   4448 S   0.0   0.1   0:00.00 agent-l+
  17906 agent-a+  30  10  326172  46368  14428 S   0.0   0.6   0:00.80 agent-l+
  17908 agent-a+  20   0  326172  46368  14428 S   0.0   0.6   0:00.00 agent-l+
  18099 agent-a+  30  10  326172  46368  14428 S   0.0   0.6   0:00.01 agent-l+
  18100 agent-a+  30  10  326172  46368  14428 S   0.0   0.6   0:00.00 agent-l+
```

**위 명령을 고른 이유와 옵션의 뜻**

| 명령·옵션 | 고른 이유와 뜻 |
| --- | --- |
| `ps -ef` | **프로세스가 살아 있는지** 먼저 보려고 (꺼짐과 멈춤 구분) |
| `-e` | 내 것만이 아니라 **모든** 프로세스 |
| `-f` | 사용자, PID, 부모 PID, 전체 명령까지 **자세히** |
| `ps -L` | 프로세스 하나 안의 **스레드별** 상태를 보려고 (교착은 스레드끼리의 문제) |
| `-L` | 스레드를 한 줄씩 표시 |
| `-p PID` | **이 PID**만 |
| `-o ...` | **보고 싶은 칸만** 고름: `tid` 스레드 번호, `stat` 상태(S 대기), `%cpu`·`%mem` 사용률, `time` 누적 CPU 시간, `wchan` 커널에서 기다리는 곳, `comm` 이름 |
| `top -H` | **지금 이 순간** CPU를 쓰는 스레드가 있는지 보려고 (`ps`의 %CPU는 평균값) |
| `-H` | 프로세스가 아니라 **스레드** 단위 |
| `-b` | 화면을 갱신하지 않고 **글자로 출력** (기록·붙여넣기용) |
| `-n 1` | **한 번만** 찍고 끝 |

**이 출력의 판단:** PID 17902·17906이 있으니 꺼진 것이 아니고(`ps -ef`), 스레드가 남아 있으며(`ps -L`), CPU가 0.0%라 일하는 스레드가 없습니다(`top -H`). 여기에 로그의 `BLOCKED` 두 줄을 더해 교착상태로 판단했습니다. `wchan`은 이 실습 환경에서 `-`로만 나와 근거로 쓰지 않았습니다.

프로세스별 관제 기록 (CPU 0%, 메모리 45.3MB로 정지):

```text
[2026-12-10 15:24:30] PID:17906 CPU:0.0% MEM:0.6% RSS_MB:45.3 THREADS:4 STATE:S
[2026-12-10 15:24:34] PID:17906 CPU:0.0% MEM:0.6% RSS_MB:45.3 THREADS:4 STATE:S
[2026-12-10 15:24:38] PID:17906 CPU:0.0% MEM:0.6% RSS_MB:45.3 THREADS:4 STATE:S
[2026-12-10 15:24:42] PID:17906 CPU:0.0% MEM:0.6% RSS_MB:45.3 THREADS:4 STATE:S
[2026-12-10 15:24:45] PID:17906 CPU:0.0% MEM:0.6% RSS_MB:45.3 THREADS:4 STATE:S
[2026-12-10 15:24:49] PID:17906 CPU:0.0% MEM:0.6% RSS_MB:45.3 THREADS:4 STATE:S
[2026-12-10 15:24:53] PID:17906 CPU:0.0% MEM:0.6% RSS_MB:45.3 THREADS:4 STATE:S
[2026-12-10 15:24:56] PID:17906 CPU:0.0% MEM:0.6% RSS_MB:45.3 THREADS:4 STATE:S
```

## 3. Root Cause Analysis (원인 분석)
- Worker-Thread-1은 `Shared_Memory_A`를 잡은 채 `Socket_Pool_B`를 기다린다.
- Worker-Thread-2는 `Socket_Pool_B`를 잡은 채 `Shared_Memory_A`를 기다린다.
- 서로 상대가 놓아야 진행할 수 있어서 둘 다 영원히 기다린다.

교착상태의 4가지 조건이 모두 있다:

| 조건 | 이 로그에서 |
| --- | --- |
| 상호 배제 | 자원 하나를 한 스레드만 잡을 수 있다 |
| 점유 대기 | 하나를 잡은(`Holding`) 채 다른 것을 기다린다 |
| 비선점 | 상대가 잡은 자원을 빼앗지 못한다 |
| 순환 대기 | 1은 2를, 2는 1을 기다린다 |

## 4. Workaround & Verification (조치 및 검증)

`MULTI_THREAD_ENABLE`을 `false`로 바꿔 실행했다(나머지 설정은 같음).

| | Before | After |
| --- | --- | --- |
| MULTI_THREAD_ENABLE | true | false |
| 결과 | 약 9초 뒤 멈춤 | 200초 넘게 로그가 계속 나옴 |

```text
MEMORY_LIMIT=512 CPU_MAX_OCCUPY=40 MULTI_THREAD_ENABLE=true → 150초가 지나도 실행 중 (관찰 종료를 위해 중지)
MEMORY_LIMIT=512 CPU_MAX_OCCUPY=40 MULTI_THREAD_ENABLE=false → 200초가 지나도 실행 중 (관찰 종료를 위해 중지)
```

After 실행의 로그 (계속 진행됨):

```text
2026-12-10 15:21:58,464 [INFO] [MemoryWorker] Current Heap: 450MB
2026-12-10 15:21:59,999 [INFO] [CpuWorker] Current Load: 17.81%
2026-12-10 15:22:01,631 [INFO] [MemoryWorker] Current Heap: 475MB
2026-12-10 15:22:03,103 [INFO] [CpuWorker] Current Load: 25.61%
2026-12-10 15:22:04,776 [INFO] [MemoryWorker] Current Heap: 500MB
2026-12-10 15:22:06,207 [INFO] [CpuWorker] Current Load: 30.33%
```

- 근본적인 해결: 모든 스레드가 자원을 같은 순서(A 다음 B)로 잡게 하면 순환 대기가 생기지 않는다. 일정 시간 못 잡으면 포기하고 놓는 방법도 있다.

## 5. 재수행과 개선 (2026-12-16)

AI(Claude)가 [monitor_v2.sh](../bin/monitor_v2.sh)로 다시 실행했다. 원본: [evidence/rerun](../evidence/rerun).

- 두 스레드의 `WAITING ... (Status: BLOCKED)`는 11:09:13에 찍혔고, **15초 동안** 로그·CPU·메모리 변화가 없자 11:09:28에 `[ALERT][DEADLOCK?]`가 울렸다. 기존 관제는 "프로세스가 있음"만 보여서 이 상태를 정상으로 볼 수 있다.
- 그때 `THREADS:4 STATE:S CPU:0.0% RSS_MB:45.2`.

**코드 수준 개선(예시):** 제공 앱의 코드는 보지 않았다. 같은 모양을 만든 [examples/deadlock_fix.py](../examples/deadlock_fix.py)에서 A→B와 B→A로 잠그면 한 스레드가 1초 동안 자원을 못 잡았고, 둘 다 A→B 순서로 잠그면 둘 다 끝났다. 시간 제한(`acquire(timeout=1)`)은 영원히 멈추는 것을 막는다.
