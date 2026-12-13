#!/bin/bash
# 4-4 관제 스크립트: 4-3 의 monitor.sh 를 바탕으로, 대상 프로세스(agent-leak-app)의
# CPU 와 물리 메모리(RSS)를 시스템 전체 값과 함께 한 줄로 남긴다.
# 사용법: monitor.sh [로그파일]     (한 번 점검. 반복은 while 루프나 cron 으로 한다)
PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
APP="agent-leak-app"
APP_PATH="/home/agent-admin/agent-app/$APP"
PORT=15034
LOG_FILE="${1:-/var/log/agent-app/monitor.log}"

now() { date '+%Y-%m-%d %H:%M:%S'; }
read_cpu() { awk '/^cpu /{ t = 0; for (i = 2; i <= 9; i++) t += $i; print t, $5 + $6 }' /proc/stat; }
ticks() { sed 's/^.*) //' "/proc/$1/stat" 2>/dev/null | awk '{print $12 + $13}'; }

# 실행 파일이 부모·자식 두 개로 뜨므로 메모리를 가장 많이 쓰는 쪽을 고른다.
PID=$(for p in $(pgrep -f "^(/usr/bin/qemu-x86_64 )?$APP_PATH"); do
    echo "$(awk '/^VmRSS:/{print $2}' /proc/$p/status 2>/dev/null) $p"
done | sort -nr | awk 'NR == 1 {print $2}')

if [ -z "$PID" ]; then
    echo "[$(now)] [WARNING] process not found: $APP"
    exit 1
fi
ss -tlnH | awk '{print $4}' | grep -q ":$PORT\$" || echo "[$(now)] [WARNING] port $PORT is not listening"

read -r total1 idle1 <<< "$(read_cpu)"; p1=$(ticks "$PID")
sleep 1
read -r total2 idle2 <<< "$(read_cpu)"; p2=$(ticks "$PID")
[ -n "$p2" ] || { echo "[$(now)] [WARNING] process exited: $APP"; exit 1; }

SYS_CPU=$(awk -v t=$((total2 - total1)) -v i=$((idle2 - idle1)) 'BEGIN { printf "%.1f", (t > 0) ? (t - i) * 100 / t : 0 }')
SYS_MEM=$(awk '/^MemTotal:/{t=$2} /^MemAvailable:/{a=$2} END { printf "%.1f", (t - a) * 100 / t }' /proc/meminfo)
PROC_CPU=$(awk -v d=$((p2 - p1)) -v hz="$(getconf CLK_TCK)" 'BEGIN { printf "%.1f", d * 100 / hz }')
RSS=$(awk '/^VmRSS:/ { printf "%.1f", $2 / 1024 }' /proc/$PID/status)
DISK=$(df -P / | awk 'NR == 2 { sub("%", "", $5); print $5 }')
FW=$(command -v ufw > /dev/null && ufw status 2>/dev/null | grep -q '^Status: active' && echo active || echo inactive)

echo "[$(now)] PROCESS:$APP PID:$PID CPU:$PROC_CPU% RSS_MB:$RSS SYS_CPU:$SYS_CPU% SYS_MEM:$SYS_MEM% DISK_USED:$DISK% FIREWALL:$FW" | tee -a "$LOG_FILE"
