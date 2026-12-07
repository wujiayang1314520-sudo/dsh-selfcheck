# dsh-selfcheck

DSH 手机 App（`io.github.ccch1mneyyy.dsh_app`）的自查脚本：确认还在前台跑，掉了就拉回来。

**拉之前先看一眼前台。是游戏就不跳。**

## 用法

```sh
./dsh_selfcheck.sh              # 检查并拉起
./dsh_selfcheck.sh --no-restart # 只检查
```

## 看什么

- 进程：`/proc/*/cmdline` 找包名
- 前台服务：`dumpsys activity services` 的 `isForeground`
- v31：`/data/local/tmp/.dsh_v31/running.lock`
- 前台是不是游戏：`dumpsys activity activities` 的 `topResumedActivity`

## 游戏名单

```
com.tencent.tmgp.sgame   王者荣耀
com.tencent.tmgp.dfm     三角洲行动
com.tencent.mf.uam       暗区突围
```

在前台就不拉起，避免打游戏时弹窗抢焦点。

## 连接

```sh
ADB_HOST=127.0.0.1 ADB_PORT=5037 ADB_SERIAL=127.0.0.1:5555 ./dsh_selfcheck.sh
```

`5037` 是 adb 服务端口。`emulator-5554` 和 `127.0.0.1:5555` 在这台机上是同一个设备。

## 定时

```sh
crontab -e
# 0 5 * * * /path/to/dsh_selfcheck.sh >> /path/to/check.log 2>&1
```
