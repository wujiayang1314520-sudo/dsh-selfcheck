#!/usr/bin/env bash
# fg_guard.sh — 跳转前的前台检查
#
# 任何会让手机跳转/抢焦点的动作之前先跑它。前台在游戏里就返回非零，
# 调用方应当放弃跳转，只发通知。
#
# 用法：
#   ./fg_guard.sh            # 静默判断，退出码即结果
#   ./fg_guard.sh --verbose  # 打印前台包名和判定原因
#
# 退出码：
#   0  可以跳转（前台不是游戏）
#   1  不要跳转（前台是游戏）
#   2  adb 不可用，按"不要跳转"处理
#
# 环境变量：
#   ADB_HOST / ADB_PORT / ADB_SERIAL  同 dsh_selfcheck.sh
#   GAME_PKGS  覆盖游戏名单（空格分隔包名）

set -u

ADB_HOST="${ADB_HOST:-127.0.0.1}"
ADB_PORT="${ADB_PORT:-5037}"
ADB_SERIAL="${ADB_SERIAL:-127.0.0.1:5555}"
ADB="adb -H $ADB_HOST -P $ADB_PORT -s $ADB_SERIAL"

# 游戏名单：只放实际验证过安装的游戏包名
GAME_PKGS="${GAME_PKGS:-com.tencent.tmgp.sgame com.tencent.mf.uam com.tencent.tmgp.dfm}"

VERBOSE=0
[ "${1:-}" = "--verbose" ] && VERBOSE=1

log() { [ "$VERBOSE" = 1 ] && echo "$*" >&2; }

$ADB get-state >/dev/null 2>&1 || { log "adb 不可用"; exit 2; }

# 取顶层 activity 所属包名；多 display 时逐个看
PKGS=$($ADB shell "dumpsys activity activities 2>/dev/null | grep -E 'topResumedActivity=' " 2>/dev/null \
  | tr -d '\r' | grep -oE '\{ [^ ]+ [0-9]+ }|u0 [a-zA-Z0-9_.]+/' \
  | grep -oE '[a-zA-Z][a-zA-Z0-9_]*(\.[a-zA-Z0-9_]+)+/' | tr -d '/' | sort -u)

[ -z "$PKGS" ] && PKGS=$($ADB shell "dumpsys window 2>/dev/null | grep mCurrentFocus" 2>/dev/null \
  | tr -d '\r' | grep -oE '[a-zA-Z][a-zA-Z0-9_]*(\.[a-zA-Z0-9_]+)+/' | tr -d '/' | sort -u)

log "前台候选: ${PKGS:-<读取失败>}"

if [ -z "$PKGS" ]; then
  log "读取前台失败 → 保守判断：不跳转"
  exit 2
fi

for p in $PKGS; do
  for g in $GAME_PKGS; do
    if [ "$p" = "$g" ]; then
      log "命中游戏: $p → 不跳转"
      exit 1
    fi
  done
done

log "前台无游戏 → 可以跳转"
exit 0
