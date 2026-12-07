#!/usr/bin/env bash
# dsh_selfcheck.sh — DSH 手机端自查
#
# 1. 进程还在不在
# 2. DshService 还在不在前台
# 3. v31 还在不在
# 掉了就拉起。拉起前先看一眼前台，是游戏就不跳。
#
#   ./dsh_selfcheck.sh              检查并拉起
#   ./dsh_selfcheck.sh --no-restart 只检查

set -u

PKG="io.github.ccch1mneyyy.dsh_app"
MAIN="$PKG/.MainActivity"
V31_LOCK="/data/local/tmp/.dsh_v31/running.lock"

ADB_HOST="${ADB_HOST:-127.0.0.1}"
ADB_PORT="${ADB_PORT:-5037}"
ADB_SERIAL="${ADB_SERIAL:-127.0.0.1:5555}"
ADB="adb -H $ADB_HOST -P $ADB_PORT -s $ADB_SERIAL"

# 游戏名单（已确认安装的）
GAMES="com.tencent.tmgp.sgame com.tencent.tmgp.dfm com.tencent.mf.uam"

RESTART=1
[ "${1:-}" = "--no-restart" ] && RESTART=0

# 前台是不是游戏：是就返回 0
in_game() {
  local fg
  fg=$($ADB shell "dumpsys activity activities 2>/dev/null | grep topResumedActivity" 2>/dev/null \
    | tr -d '\r' | grep -oE '[a-zA-Z][a-zA-Z0-9_]*(\.[a-zA-Z0-9_]+)+/' | tr -d '/')
  for p in $GAMES; do
    echo "$fg" | grep -qx "$p" && { echo "前台: $p 是游戏，不跳"; return 0; }
  done
  return 1
}

$ADB get-state >/dev/null 2>&1 || { echo "adb 连不上"; exit 2; }

PROC=$(for d in $($ADB shell "ls /proc" 2>/dev/null | grep -E '^[0-9]+$'); do
  $ADB shell "tr '\\0' ' ' < /proc/$d/cmdline 2>/dev/null | grep -q $PKG" 2>/dev/null && echo $d
done | head -1)

FG=$($ADB shell "dumpsys activity services $PKG 2>/dev/null" 2>/dev/null | grep -q "isForeground=true" && echo yes || echo no)

V31=$($ADB shell "P=\$(cat $V31_LOCK 2>/dev/null); [ -n \"\$P\" ] && ls -d /proc/\$P >/dev/null 2>&1 && echo yes" 2>/dev/null | tr -d '\r')

echo "进程       ${PROC:-不存在}"
echo "前台服务   ${FG}"
echo "v31        ${V31:-不在}"

if [ "$PROC" != "" ] && [ "$FG" = "yes" ]; then
  echo "结果       正常"
  exit 0
fi

if [ "$RESTART" = 0 ]; then
  echo "结果       异常，未拉起"
  exit 1
fi

if in_game; then
  echo "结果       异常，但前台是游戏，不拉起"
  exit 1
fi

$ADB shell "am start -n $MAIN" >/dev/null 2>&1 && echo "结果       已拉起"
exit 0
