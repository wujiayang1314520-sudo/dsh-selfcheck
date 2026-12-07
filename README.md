# dsh-selfcheck

DSH 手机 App（`io.github.ccch1mneyyy.dsh_app`）的凌晨自查脚本：确认自己还在前台跑，掉了就拉回来。

## 查什么

| 项 | 方法 |
| --- | --- |
| 主进程 | 遍历 `/proc/*/cmdline` 找包名 |
| 前台服务 | `dumpsys activity services` 里的 `DshService` 和 `isForeground` |
| 最近事件 | `dumpsys usagestats` 里 `FOREGROUND_SERVICE_*` 最后一条 |
| v31 | 读 `/data/local/tmp/.dsh_v31/running.lock` 再 `ls /proc/<pid>` |

主进程没了或前台服务不在，就 `am start -n <pkg>/.MainActivity`。

## 用法

```sh
# 检查 + 掉了自动拉起
./dsh_selfcheck.sh

# 只检查
./dsh_selfcheck.sh --no-restart

# 给定时任务用的 JSON
./dsh_selfcheck.sh --json
```

退出码：`0` 健康，`1` 异常，`2` adb 不通。

## 连接参数

默认走无线调试回环：

```sh
ADB_HOST=127.0.0.1 ADB_PORT=5037 ADB_SERIAL=127.0.0.1:5555 ./dsh_selfcheck.sh
```

`emulator-5554` 和 `127.0.0.1:5555` 在真机上通常指向同一台设备，两个都能用；ADB 服务端口是 `5037`，**不是**设备序列号。

## 定时

凌晨 5 点跑一次，结果追加到日志：

```sh
crontab -e
# 0 5 * * * /path/to/dsh_selfcheck.sh >> /path/to/selfcheck.log 2>&1
```

或者交给 App 自己的「自动化」功能按同样参数调度。

## 依赖

`adb`（Termux: `pkg install android-tools`），并且设备已 `adb connect` 上。
