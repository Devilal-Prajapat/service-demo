#!/bin/bash

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

APP_NAME="hello"
APP_CMD="$SCRIPT_DIR/hello.sh"

LOG_DIR="$SCRIPT_DIR/$APP_NAME/log"
PID_DIR="$SCRIPT_DIR/$APP_NAME/pid"

APP_PID_FILE="$PID_DIR/${APP_NAME}.pid"
LOG_FILE="$LOG_DIR/${APP_NAME}.log"

MON_PID_FILE="$PID_DIR/${APP_NAME}_mon.pid"
MON_LOG_FILE="$LOG_DIR/${APP_NAME}_mon.log"

MON_INTERVAL=2

mkdir -p "$LOG_DIR" "$PID_DIR" || exit 1

# -----------------------------------------
# Check process status
# -----------------------------------------
is_running() {
    [ -f "$1" ] || return 1

    local pid
    pid=$(cat "$1")

    [[ "$pid" =~ ^[0-9]+$ ]] || return 1

    # Check process exists and is not a zombie
    kill -0 "$pid" 2>/dev/null || return 1

    local state
    state=$(ps -o stat= -p "$pid" 2>/dev/null) || return 1

    [[ "$state" != Z* ]]
}

# -----------------------------------------
# Start application only
# -----------------------------------------
start_app() {

    if is_running "$APP_PID_FILE"; then
        echo "$APP_NAME is already running"
        return 0
    fi

    echo "Starting $APP_NAME"

    nohup "$APP_CMD" >> "$LOG_FILE" 2>&1 &

    local app_pid=$!
    echo "$app_pid" > "$APP_PID_FILE"

    echo "$APP_NAME started with PID $app_pid"
}

# -----------------------------------------
# Monitor loop
# -----------------------------------------
monitor_loop() {

    echo "Monitor started (PID: $$)"

    trap 'echo "Monitor stopping"; exit 0' TERM INT

    while true; do

        if ! is_running "$APP_PID_FILE"; then

            echo "$(date '+%Y-%m-%d %H:%M:%S') - $APP_NAME stopped. Restarting..."

            start_app

        fi

        sleep "$MON_INTERVAL" &
        wait $!
    done
}

# -----------------------------------------
# Start monitor
# -----------------------------------------
start_monitor() {

    if is_running "$MON_PID_FILE"; then
        echo "Monitor is already running"
        return 0
    fi

    echo "Starting monitor"

    nohup "$SCRIPT_DIR/$(basename "$0")" monitor \
        >> "$MON_LOG_FILE" 2>&1 &

    local mon_pid=$!
    echo "$mon_pid" > "$MON_PID_FILE"

    echo "Monitor started with PID $mon_pid"
}

# -----------------------------------------
# Stop monitor
# -----------------------------------------
stop_monitor() {

    if is_running "$MON_PID_FILE"; then

        local mon_pid
        mon_pid=$(cat "$MON_PID_FILE")

        echo "Stopping monitor (PID: $mon_pid)"

        kill "$mon_pid" 2>/dev/null

        local count=0

        while is_running "$MON_PID_FILE" && [ "$count" -lt 5 ]; do
            sleep 1
            count=$((count + 1))
        done

        if is_running "$MON_PID_FILE"; then
            echo "Force stopping monitor"
            kill -9 "$mon_pid" 2>/dev/null
        fi
    fi

    rm -f "$MON_PID_FILE"
}

# -----------------------------------------
# Stop application only
# -----------------------------------------
stop_app() {

    if is_running "$APP_PID_FILE"; then

        local app_pid
        app_pid=$(cat "$APP_PID_FILE")

        echo "Stopping $APP_NAME (PID: $app_pid)"

        kill "$app_pid" 2>/dev/null

        local count=0

        while is_running "$APP_PID_FILE" && [ "$count" -lt 5 ]; do
            sleep 1
            count=$((count + 1))
        done

        if is_running "$APP_PID_FILE"; then
            echo "Force stopping $APP_NAME"
            kill -9 "$app_pid" 2>/dev/null
        fi

        echo "$APP_NAME stopped"

    else
        echo "$APP_NAME is not running"
    fi

    rm -f "$APP_PID_FILE"
}

# -----------------------------------------
# Start service
# -----------------------------------------
start_service() {

    start_app
    start_monitor
}

# -----------------------------------------
# Stop service
# -----------------------------------------
stop_service() {

    # Stop monitor first to prevent auto-restart
    stop_monitor

    # Then stop application
    stop_app
}

# -----------------------------------------
# Restart service
# -----------------------------------------
restart_service() {

    echo "Restarting $APP_NAME service"

    stop_service
    sleep 1
    start_service
}

# -----------------------------------------
# Status
# -----------------------------------------
status_service() {

    if is_running "$APP_PID_FILE"; then
        echo "$APP_NAME: RUNNING (PID: $(cat "$APP_PID_FILE"))"
    else
        echo "$APP_NAME: STOPPED"
    fi

    if is_running "$MON_PID_FILE"; then
        echo "Monitor: RUNNING (PID: $(cat "$MON_PID_FILE"))"
    else
        echo "Monitor: STOPPED"
    fi
}

# -----------------------------------------
# Main
# -----------------------------------------
case "$1" in

    start)
        start_service
        ;;

    stop)
        stop_service
        ;;

    restart)
        restart_service
        ;;

    status)
        status_service
        ;;

    monitor)
        monitor_loop
        ;;

    *)
        echo "Usage: $0 {start|stop|restart|status}"
        exit 1
        ;;
esac
