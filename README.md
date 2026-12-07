# dsh-selfcheck

DSH 手机 App（`io.github.ccch1mneyyy.dsh_app`）的自查脚本：确认自己还在前台跑，掉了就拉回来。

**跳转前会先看一眼前台**：如果前台是游戏，就不跳转、不抢焦点，只发一条通知。

## 文件

| 文件 | 作用 |
| --- | --- |
| `dsh_selfcheck.sh` | 查进程 / 前台服务 / v31，异常时拉起 |
| `fg_guard.sh` | 跳转前的前台检查，游戏里返回非零 |

## 查什么

| 项 | 方法 |
| --- | --- |
| 主进程 | 遍历 `/proc/*/cmdline` 找包名 |
| 前台服务 | `dumpsys activity services` 里的 `DshService` 和 `isForeground` |
| 最近事件 | `dumpsys usagestats` 里 `FOREGROUND_SERVICE_*` 最后一条 |
| v31 | 读 `/data/local/tmp/.dsh_v31/running.lock` 再 `ls /proc/<pid>` |
| 前台游戏 | `dumpsys activity activities` 的 `topResumedActivity` 比名单 |

## 游戏拦截

`fg_guard.sh` 命中名单就不跳转，调用方只发通知。名单（`GAME_PKGS` 可覆盖）：

```
com.tencent.tmgp.sgame   王者荣耀
com.tencent.tmgp.dfm     三角洲行动
com.tencent.mf.uam       暗区突围
```

这三个包是在设备上用 `dumpsys package` 抓 `tmgp`/`game` 关键词确认已安装的。vivo 的 `com.vivo.game*` 系列是系统组件，不拦。

判定原则：**拿不准就不跳**。读不到前台信息时也按不跳转处理。

## 用法

```sh
./dsh_selfcheck.sh              # 检查 + 掉了自动拉起（游戏里只发通知）
./dsh_selfcheck.sh --no-restart # 只检查
./dsh_selfcheck.sh --json       # JSON 输出

./fg_guard.sh --verbose         # 看当前前台判定
```

退出码：

- `dsh_selfcheck.sh`：`0` 健康，`1` 异常，`2` adb 不通
- `fg_guard.sh`：`0` 可跳转，`1` 前台是游戏，`2` adb 不通

## 连接参数

```sh
ADB_HOST=127.0.0.1 ADB_PORT=5037 ADB_SERIAL=127.0.0.1:5555 ./dsh_selfcheck.sh
```

`5037` 是 adb 服务端口，**不是**设备序列号。`emulator-5554` 和 `127.0.0.1:5555` 在真机上指向同一台设备。

## 定时

```sh
crontab -e
# 0 5 * * * /path/to/dsh_selfcheck.sh >> /path/to/selfcheck.log 2>&1
```

## 依赖

`adb`（Termux: `pkg install android-tools`），设备已 `adb connect` 上。
