#!/bin/bash

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

#!/bin/bash

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

APP_NAME="hello"
APP_CMD="$SCRIPT_DIR/hello.sh"

LOG_DIR="$SCRIPT_DIR/$APP_NAME/log"
PID_DIR="$SCRIPT_DIR/$APP_NAME/pid"

APP_PID_FILE="$PID_DIR/${APP_NAME}.pid"
LOG_FILE="$LOG_DIR/${APP_NAME}.log"
MON_PID_FILE="$PID_DIR/${APP_NAME}_mon.pid"

# Create directories if they don't exist
mkdir -p "$LOG_DIR" "$PID_DIR"

is_running() {
    [ -f "$1" ] || return 1

    local pid
    pid=$(cat "$1")

    [[ "$pid" =~ ^[0-9]+$ ]] || return 1
    kill -0 "$pid" 2>/dev/null
}

start_app() {
    if is_running "$APP_PID_FILE"; then
        echo "$APP_NAME is already running"
        return 0
    fi

    echo "Starting $APP_NAME"

    nohup "$APP_CMD" >> "$LOG_FILE" 2>&1 &

    echo $! > "$APP_PID_FILE"

    local pid
    pid=$(cat "$APP_PID_FILE")

    echo "$APP_NAME started with PID $pid"
}

stop_app() {

    # Stop monitor first
    if is_running "$MON_PID_FILE"; then
        local mon_pid
        mon_pid=$(cat "$MON_PID_FILE")

        echo "Stopping monitor (PID: $mon_pid)"
        kill "$mon_pid" 2>/dev/null
    fi

    rm -f "$MON_PID_FILE"

    # Stop application
    if is_running "$APP_PID_FILE"; then

        local app_pid
        app_pid=$(cat "$APP_PID_FILE")

        echo "Stopping $APP_NAME (PID: $app_pid)"

        kill "$app_pid" 2>/dev/null

        # Wait up to 5 seconds
        local count=0

        while kill -0 "$app_pid" 2>/dev/null && \
              [ "$count" -lt 5 ]; do

            sleep 1
            count=$((count + 1))
        done

        # Force stop if still running
        if kill -0 "$app_pid" 2>/dev/null; then
            echo "Force killing $APP_NAME"
            kill -9 "$app_pid" 2>/dev/null
        fi

        rm -f "$APP_PID_FILE"

        echo "$APP_NAME stopped"

    else
        echo "$APP_NAME is not running"
        rm -f "$APP_PID_FILE"
    fi
}

status_app() {
    if is_running "$APP_PID_FILE"; then
        local pid
        pid=$(cat "$APP_PID_FILE")

        echo "$APP_NAME is running (PID: $pid)"
    else
        echo "$APP_NAME is not running"
    fi
}

restart_app() {
    echo "Restarting $APP_NAME"

    stop_app
    sleep 1
    start_app
}

case "$1" in
    start)
        start_app
        ;;
    stop)
        stop_app
        ;;
    restart)
        restart_app
        ;;
    status)
        status_app
        ;;
    *)
        echo "Usage: $0 {start|stop|restart|status}"
        exit 1
        ;;
esac
