#!/bin/bash
# 장애 재수행: codyssey-leak 컨테이너에서 root 로 실행한다(앱은 agent-admin).
# 사용법: 재실행.sh [followup]  (monitor_v2.sh 를 /tmp 에 두고 실행) -> /tmp/rerun/<이름>/{app.log,monitor.log,result.txt}
H=/home/agent-admin/agent-app
stop() { pkill -f "$H/agent-leak-app"; sleep 2; pkill -9 -f "$H/agent-leak-app"; sleep 1; }
run_case() { # 이름 MEMORY CPU MULTI 최대초
    local d=/tmp/rerun/$1; mkdir -p $d; chmod 777 $d; stop
    : > $d/app.log; chmod 666 $d/app.log
    local envs="AGENT_HOME=$H AGENT_PORT=15034 AGENT_UPLOAD_DIR=$H/upload_files AGENT_KEY_PATH=$H/api_keys AGENT_LOG_DIR=/var/log/agent-app MEMORY_LIMIT=$2 CPU_MAX_OCCUPY=$3 MULTI_THREAD_ENABLE=$4 PYTHONUNBUFFERED=1"
    local t0=$(date +%s)
    su agent-admin -c "cd $H && $envs exec $H/agent-leak-app" >> $d/app.log 2>&1 &
    local job=$!
    MEMORY_LIMIT=$2 MAX_SECONDS=$5 bash /tmp/monitor_v2.sh $d/app.log $d/monitor.log >/dev/null
    local t1=$(date +%s)
    if kill -0 $job 2>/dev/null && [ -n "$(pgrep -f "$H/agent-leak-app")" ]; then
        echo "MEMORY_LIMIT=$2 CPU_MAX_OCCUPY=$3 MULTI_THREAD_ENABLE=$4 -> $((t1 - t0))초 관찰, 실행 중 (직접 중지)" > $d/result.txt
        stop; wait $job 2>/dev/null
    else
        wait $job; code=$?
        echo "MEMORY_LIMIT=$2 CPU_MAX_OCCUPY=$3 MULTI_THREAD_ENABLE=$4 -> $((t1 - t0))초 뒤 종료, 종료 코드 $code" > $d/result.txt
        stop
    fi
    cat $d/result.txt; grep -a ALERT $d/monitor.log
}
rm -rf /tmp/rerun; date '+%F %T'
if [ "$1" = followup ]; then  # 1차 결과를 보고 추가한 확인
    run_case cpu-warn40   512 100 false 90
    run_case mem-300      300 50  false 80
    run_case cpu-50       512 50  false 90
else
    run_case oom          100 50  false 60
    run_case cpu          512 100 false 90
    run_case deadlock     512 40  true  45
    run_case recommend    256 50  false 100
    run_case both-oom-cpu 100 100 false 60
    run_case all-three    100 100 true  45
fi
date '+%F %T'
