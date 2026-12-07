#!/usr/bin/env bash
# dsh_selfcheck.sh — DSH 手机端自查
#
# 检查三件事：
#   1. io.github.ccch1mneyyy.dsh_app 进程是否存活
#   2. DshService 是否在前台服务里
#   3. （可选）v31 进程是否存活（读 /data/local/tmp/.dsh_v31/running.lock）
#
# 掉了就用 am start 拉起 MainActivity。
#
# 用法：
#   ./dsh_selfcheck.sh                 # 检查，掉了自动拉起
#   ./dsh_selfcheck.sh --no-restart    # 只检查不拉起
#   ./dsh_selfcheck.sh --json          # 输出 JSON
#
# 环境变量：
#   ADB_HOST  默认 127.0.0.1
#   ADB_PORT  默认 5037
#   ADB_SERIAL 默认 127.0.0.1:5555（也可设为 emulator-5554）
#
# 依赖：adb（Termux: pkg install android-tools）

set -u

PKG="io.github.ccch1mneyyy.dsh_app"
SERVICE="$PKG/.runtime.DshService"
MAIN="$PKG/.MainActivity"
V31_LOCK="/data/local/tmp/.dsh_v31/running.lock"

ADB_HOST="${ADB_HOST:-127.0.0.1}"
ADB_PORT="${ADB_PORT:-5037}"
ADB_SERIAL="${ADB_SERIAL:-127.0.0.1:5555}"

RESTART=1
JSON=0
for arg in "$@"; do
  case "$arg" in
    --no-restart) RESTART=0 ;;
    --json)       JSON=1 ;;
    -h|--help)    sed -n '2,20p' "$0"; exit 0 ;;
  esac
done

ADB="adb -H $ADB_HOST -P $ADB_PORT -s $ADB_SERIAL"

die() {
  echo "ERROR: $*" >&2
  exit 2
}

command -v adb >/dev/null 2>&1 || die "找不到 adb，先 pkg install android-tools"

# 设备通了才算能查
$ADB get-state >/dev/null 2>&1 || die "adb 连不上 $ADB_SERIAL（先 adb connect $ADB_SERIAL）"

# ---------- 1. 进程 ----------
PROC_PID=$($ADB shell "for d in /proc/[0-9]*; do c=\$(tr '\\0' ' ' < \$d/cmdline 2>/dev/null); case \"\$c\" in $PKG*) echo \${d#/proc/};; esac; done" 2>/dev/null | head -1 | tr -d '\r')
[ -n "$PROC_PID" ] && PROC_ALIVE=true || PROC_ALIVE=false

# ---------- 2. 前台服务 ----------
SVC_OUT=$($ADB shell "dumpsys activity services $PKG 2>/dev/null" 2>/dev/null)
if echo "$SVC_OUT" | grep -q "DshService"; then
  SVC_PRESENT=true
  echo "$SVC_OUT" | grep -q "isForeground=true" && SVC_FG=true || SVC_FG=false
else
  SVC_PRESENT=false
  SVC_FG=false
fi

# 最近一次前台服务事件
LAST_EVENT=$($ADB shell "dumpsys usagestats -a 2>/dev/null | grep 'package=$PKG' | grep -E 'FOREGROUND_SERVICE' | tail -1" 2>/dev/null | sed 's/^ *//' | tr -d '\r')

# ---------- 3. v31 ----------
V31_PID=$($ADB shell "cat $V31_LOCK 2>/dev/null" 2>/dev/null | tr -d '\r')
if [ -n "$V31_PID" ] && $ADB shell "ls -d /proc/$V31_PID >/dev/null 2>&1"; then
  V31_ALIVE=true
else
  V31_ALIVE=false
fi

# ---------- 4. 拉起（跳转前先看前台，游戏里不抢焦点） ----------
STARTED=false
DEFERRED=false
if [ "$RESTART" = 1 ] && { [ "$PROC_ALIVE" = false ] || [ "$SVC_FG" = false ]; }; then
  GUARD="$(dirname "$0")/fg_guard.sh"
  if [ -x "$GUARD" ] && ! "$GUARD"; then
    # 前台是游戏：不拉起，只留通知
    DEFERRED=true
    $ADB shell "cmd notification post -S bigtext -t 'DSH 自查' tag_dshcheck 'DshService 不在前台，检测到游戏正在运行，已暂停拉起。退出游戏后再处理。'" >/dev/null 2>&1
  else
    $ADB shell "am start -n $MAIN" >/dev/null 2>&1 && STARTED=true
  fi
fi

# ---------- 输出 ----------
if [ "$JSON" = 1 ]; then
  cat <<EOF
{"device":"$ADB_SERIAL","process_alive":$PROC_ALIVE,"process_pid":${PROC_PID:-0},"service_present":$SVC_PRESENT,"service_foreground":$SVC_FG,"v31_alive":$V31_ALIVE,"v31_pid":${V31_PID:-0},"restarted":$STARTED,"deferred_in_game":$DEFERRED,"last_fg_event":"$(echo "$LAST_EVENT" | sed 's/"/\\"/g')"}
EOF
else
  echo "设备       $ADB_SERIAL"
  echo "进程       $([ "$PROC_ALIVE" = true ] && echo "存活 pid=$PROC_PID" || echo "不存在")"
  echo "DshService 存在=$SVC_PRESENT 前台=$SVC_FG"
  [ -n "$LAST_EVENT" ] && echo "最近事件   $LAST_EVENT"
  echo "v31        $([ "$V31_ALIVE" = true ] && echo "存活 pid=$V31_PID" || echo "不存活")"
  if [ "$STARTED" = true ]; then
    echo "结果       已拉起 MainActivity"
  elif [ "$DEFERRED" = true ]; then
    echo "结果       前台是游戏，已挂后台，仅发通知"
  elif [ "$PROC_ALIVE" = true ] && [ "$SVC_FG" = true ]; then
    echo "结果       正常，无需拉起"
  else
    echo "结果       异常且未拉起（--no-restart）"
  fi
fi

# 退出码：0 健康；1 异常
[ "$PROC_ALIVE" = true ] && [ "$SVC_FG" = true ]
