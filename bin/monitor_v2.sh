#!/bin/bash
# monitor.sh 개선판: 1초 간격으로 대상 프로세스를 지켜보고 장애 징후를 바로 알린다.
# 사용법: monitor_v2.sh <앱 출력 로그> [관제 로그]
# 환경 변수: MEMORY_LIMIT(MB) INTERVAL(초) MAX_SECONDS STALL_SECONDS CPU_WARN(%)
# 더한 것: 메모리 증가량(ΔRSS), 스레드 수·상태, 앱 로그의 Heap·Load, 로그 정지 시간, 종료 감지와 경보
PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
APP_PATH="${APP_PATH:-/home/agent-admin/agent-app/agent-leak-app}"
APP_LOG="${1:?앱 출력 로그 경로를 주세요}"
OUT="${2:-/var/log/agent-app/monitor_v2.log}"
INTERVAL="${INTERVAL:-1}"
MAX_SECONDS="${MAX_SECONDS:-300}"
STALL_SECONDS="${STALL_SECONDS:-15}"
CPU_WARN="${CPU_WARN:-40}"   # 권장 상한 50% 의 80%. 45 로는 41→51% 로 뛸 때 경보가 울리지 않았다
MEMORY_LIMIT="${MEMORY_LIMIT:-512}"

find_pid() { # 부모·자식 중 메모리를 가장 많이 쓰는 쪽
    local p
    for p in $(pgrep -f "^(/usr/bin/qemu-x86_64 )?$APP_PATH"); do
        echo "$(awk '/^VmRSS:/{print $2}' /proc/$p/status 2>/dev/null) $p"
    done | sort -nr | awk 'NR == 1 {print $2}'
}
ticks() { sed 's/^.*) //' "/proc/$1/stat" 2>/dev/null | awk '{print $12 + $13}'; }
last() { grep -ao "$1: [0-9.]*" "$APP_LOG" 2>/dev/null | tail -n 1 | awk '{print $NF}'; }
say() { echo "[$(date '+%H:%M:%S')] $*" | tee -a "$OUT"; }

HZ=$(getconf CLK_TCK); start=$(date +%s); seen=""; prev_rss=""; prev_t=""; grow=0; a_mem=""; a_cpu=""; a_stall=""
while [ $(( $(date +%s) - start )) -lt "$MAX_SECONDS" ]; do
    pid=$(find_pid)
    if [ -z "$pid" ]; then
        [ -n "$seen" ] && { say "[ALERT][EXIT] 프로세스 종료됨. 마지막 RSS=${prev_rss}MB"; exit 0; }
        sleep "$INTERVAL"; continue
    fi
    [ "$pid" = "$seen" ] || { seen=$pid; prev_t=""; prev_rss=""; }
    t=$(ticks "$pid"); rss=$(awk '/^VmRSS:/ {printf "%.1f", $2/1024}' /proc/$pid/status 2>/dev/null)
    [ -n "$rss" ] || { sleep "$INTERVAL"; continue; }
    threads=$(awk '/^Threads:/{print $2}' /proc/$pid/status 2>/dev/null); state=$(awk '/^State:/{print $2}' /proc/$pid/status 2>/dev/null)
    cpu=$(awk -v d=$(( ${t:-0} - ${prev_t:-${t:-0}} )) -v hz="$HZ" -v i="$INTERVAL" 'BEGIN{printf "%.1f", d*100/hz/i}')
    delta=$(awk -v a="$rss" -v b="${prev_rss:-$rss}" 'BEGIN{printf "%+.1f", a-b}')
    heap=$(last "Current Heap"); load=$(last "Current Load")
    idle=$(( $(date +%s) - $(stat -c %Y "$APP_LOG" 2>/dev/null || date +%s) ))
    say "PID:$pid CPU:$cpu% RSS_MB:$rss dRSS:$delta THREADS:$threads STATE:$state HEAP_MB:${heap:--} APP_LOAD:${load:--} LOG_IDLE_S:$idle"

    awk -v d="$delta" 'BEGIN{exit !(d > 0)}' && grow=$((grow + 1))
    if [ -z "$a_mem" ] && [ -n "$heap" ] && [ $((heap * 100)) -ge $((MEMORY_LIMIT * 75)) ]; then
        a_mem=1; say "[ALERT][MEMORY] Heap ${heap}MB 가 한도 ${MEMORY_LIMIT}MB 의 75% 이상 (RSS 증가 ${grow}회)"
    fi
    if [ -z "$a_cpu" ] && [ -n "$load" ] && awk -v l="$load" -v w="$CPU_WARN" 'BEGIN{exit !(l >= w)}'; then
        a_cpu=1; say "[ALERT][CPU] 앱 부하 ${load}% 가 경보 기준 ${CPU_WARN}% 이상 (권장 상한 50%)"
    fi
    if [ -z "$a_stall" ] && [ "$idle" -ge "$STALL_SECONDS" ] && awk -v c="$cpu" 'BEGIN{exit !(c < 5)}' && [ "$delta" = "+0.0" ]; then
        a_stall=1; say "[ALERT][DEADLOCK?] 로그 ${idle}초 정지, CPU ${cpu}%, 메모리 변화 없음. ps -L 로 스레드 확인"
    fi
    prev_t=$t; prev_rss=$rss
    sleep "$INTERVAL"
done
say "[INFO] 관찰 시간 ${MAX_SECONDS}초 종료 (프로세스는 살아 있음)"
