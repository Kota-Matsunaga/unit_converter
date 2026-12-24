#!/bin/bash
# SPDX-FileCopyrightText: 2026 Kota Matsunaga
# SPDX-License-Identifier: BSD-3-Clause

set -eo pipefail

export PYTHONUNBUFFERED=1

dir=~
[ "$1" != "" ] && dir="$1"

if [ ! -f /opt/ros/jazzy/setup.bash ]; then
    echo "NG: /opt/ros/jazzy/setup.bash not found"
    exit 1
fi
source /opt/ros/jazzy/setup.bash

if [ ! -f "$dir/ros2_ws/install/setup.bash" ]; then
    echo "NG: $dir/ros2_ws/install/setup.bash not found (run colcon build first)"
    exit 1
fi
source "$dir/ros2_ws/install/setup.bash"

res=0
tmpdir=$(mktemp -d)
NODE_PID=""
ECHO_PID=""

ng() {
    echo "NG at line $1: $2"
    res=1
}

stop_proc() {
    local pid="$1"
    if [ -n "$pid" ] && kill -0 "$pid" 2>/dev/null; then
        kill -INT -- -"$pid" 2>/dev/null || kill -INT "$pid" 2>/dev/null || true
        sleep 1
        kill -TERM -- -"$pid" 2>/dev/null || kill -TERM "$pid" 2>/dev/null || true
        wait "$pid" 2>/dev/null || true
    fi
}

cleanup() {
    stop_proc "$ECHO_PID"
    stop_proc "$NODE_PID"
    rm -rf "$tmpdir"
}
trap cleanup EXIT

wait_for_pattern() {
    local file="$1"
    local pattern="$2"
    local tries="${3:-10}"
    for _ in $(seq 1 "$tries"); do
        if grep -Fq "$pattern" "$file" 2>/dev/null; then
            return 0
        fi
        sleep 0.5
    done
    return 1
}

wait_for_output_ready() {
    for _ in $(seq 1 20); do
        local info
        info=$(ros2 topic info /output_value 2>/dev/null || true)
        if echo "$info" | grep -q 'Publisher count: [1-9]' && \
           echo "$info" | grep -q 'Subscription count: [1-9]'; then
            sleep 0.5
            return 0
        fi
        sleep 0.5
    done
    return 1
}

# --- Test 1: all conversion modes, negative value, and non-finite inputs ---
node_log="$tmpdir/node.log"
echo_log="$tmpdir/echo.log"
touch "$node_log" "$echo_log"

setsid ros2 run unit_converter unit_converter > "$node_log" 2>&1 &
NODE_PID=$!
setsid ros2 topic echo /output_value > "$echo_log" 2>&1 &
ECHO_PID=$!

wait_for_pattern "$node_log" "Started with mode: deg_to_rad" 20 \
    || ng "$LINENO" "node failed to start"
wait_for_output_ready || ng "$LINENO" "/output_value pub/sub not ready"

# deg_to_rad (default mode)
timeout 10 ros2 topic pub --once /input_value std_msgs/msg/Float64 "{data: 180.0}" > /dev/null \
    || ng "$LINENO" "failed to publish 180.0"
wait_for_pattern "$echo_log" "data: 3.14159" 10 \
    || ng "$LINENO" "deg_to_rad(180.0) failed"

# Negative value
timeout 10 ros2 topic pub --once /input_value std_msgs/msg/Float64 "{data: -90.0}" > /dev/null \
    || ng "$LINENO" "failed to publish -90.0"
wait_for_pattern "$echo_log" "data: -1.57079" 10 \
    || ng "$LINENO" "deg_to_rad(-90.0) failed"

# Non-finite values (should warn and not publish)
timeout 10 ros2 topic pub --once /input_value std_msgs/msg/Float64 "{data: .nan}" > /dev/null \
    || ng "$LINENO" "failed to publish .nan"
timeout 10 ros2 topic pub --once /input_value std_msgs/msg/Float64 "{data: .inf}" > /dev/null \
    || ng "$LINENO" "failed to publish .inf"
timeout 10 ros2 topic pub --once /input_value std_msgs/msg/Float64 "{data: -.inf}" > /dev/null \
    || ng "$LINENO" "failed to publish -.inf"
wait_for_pattern "$node_log" "Ignored non-finite value: nan" 10 \
    || ng "$LINENO" "nan warning missing"
wait_for_pattern "$node_log" "Ignored non-finite value: inf" 10 \
    || ng "$LINENO" "inf warning missing"
wait_for_pattern "$node_log" "Ignored non-finite value: -inf" 10 \
    || ng "$LINENO" "-inf warning missing"

# rad_to_deg
timeout 10 ros2 param set /unit_converter mode rad_to_deg > /dev/null \
    || ng "$LINENO" "failed to set mode rad_to_deg"
timeout 10 ros2 topic pub --once /input_value std_msgs/msg/Float64 "{data: 3.141592653589793}" > /dev/null \
    || ng "$LINENO" "failed to publish pi"
wait_for_pattern "$echo_log" "data: 180.0" 10 \
    || ng "$LINENO" "rad_to_deg(pi) failed"

# kmh_to_ms
timeout 10 ros2 param set /unit_converter mode kmh_to_ms > /dev/null \
    || ng "$LINENO" "failed to set mode kmh_to_ms"
timeout 10 ros2 topic pub --once /input_value std_msgs/msg/Float64 "{data: 36.0}" > /dev/null \
    || ng "$LINENO" "failed to publish 36.0"
wait_for_pattern "$echo_log" "data: 10.0" 10 \
    || ng "$LINENO" "kmh_to_ms(36.0) failed"

# ms_to_kmh
timeout 10 ros2 param set /unit_converter mode ms_to_kmh > /dev/null \
    || ng "$LINENO" "failed to set mode ms_to_kmh"
timeout 10 ros2 topic pub --once /input_value std_msgs/msg/Float64 "{data: 10.0}" > /dev/null \
    || ng "$LINENO" "failed to publish 10.0"
wait_for_pattern "$echo_log" "data: 36.0" 10 \
    || ng "$LINENO" "ms_to_kmh(10.0) failed"

sleep 1

msg_count=$(grep -c '^data: ' "$echo_log" || true)
if [ "$msg_count" != "5" ]; then
    ng "$LINENO" "expected 5 published messages, got $msg_count"
fi

stop_proc "$ECHO_PID"
stop_proc "$NODE_PID"
ECHO_PID=""
NODE_PID=""

if [ "$res" != "0" ]; then
    echo "=== node.log (Test 1) ==="
    cat "$node_log"
    echo "=== echo.log (Test 1) ==="
    cat "$echo_log"
fi

# --- Test 2: unknown mode ---
res2=0
invalid_node_log="$tmpdir/invalid_node.log"
invalid_echo_log="$tmpdir/invalid_echo.log"
touch "$invalid_node_log" "$invalid_echo_log"

setsid ros2 run unit_converter unit_converter --ros-args -p mode:=invalid_mode > "$invalid_node_log" 2>&1 &
NODE_PID=$!
setsid ros2 topic echo /output_value > "$invalid_echo_log" 2>&1 &
ECHO_PID=$!

wait_for_pattern "$invalid_node_log" "Unknown mode: invalid_mode" 20 \
    || { ng "$LINENO" "unknown mode error log missing"; res2=1; }
wait_for_output_ready || { ng "$LINENO" "/output_value pub/sub not ready (Test 2)"; res2=1; }

timeout 10 ros2 topic pub --once /input_value std_msgs/msg/Float64 "{data: 10.0}" > /dev/null \
    || { ng "$LINENO" "failed to publish 10.0 (Test 2)"; res2=1; }
sleep 1

if grep -q '^data: ' "$invalid_echo_log" 2>/dev/null; then
    ng "$LINENO" "unknown mode should not publish output"
    res2=1
fi

stop_proc "$ECHO_PID"
stop_proc "$NODE_PID"
ECHO_PID=""
NODE_PID=""

if [ "$res2" != "0" ]; then
    echo "=== invalid_node.log (Test 2) ==="
    cat "$invalid_node_log"
    echo "=== invalid_echo.log (Test 2) ==="
    cat "$invalid_echo_log"
fi

if [ "$res" != "0" ]; then
    echo "NG"
    exit 1
fi

echo "OK"
