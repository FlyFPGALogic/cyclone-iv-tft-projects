# 霓虹掌机 43

![桌面第一页](doc/home.png) ![桌面第二页](doc/tools.png)

开机显示山湖时钟，轻触一次进入桌面。第一页从左到右为时钟、飞鸟、坦克和视频。第二页保留日期、秒表和显示。视频播放时保持亮屏，暂停后约 30 秒无操作回到时钟。

## 直接用键盘

键盘助手不会随 Windows 登录启动。使用 43 号工程时，双击工程目录里的「启动触屏键盘助手.lnk」一次，开启托盘检测。GameWatch.exe 每隔约 2 秒通过 USB-Blaster 查询一次，并在等待前断开设备。识别到飞鸟或坦克后才启动 PhoneKeys.exe，返回桌面后自动退出该进程，检测程序继续等待下次游戏。板子需要供电，通过 USB-Blaster 连接本机。点飞鸟或坦克后等待控制窗出现即可操作。切走窗口会松开按键，游戏仍继续，建议先按 P。切回可点击窗口或双击托盘图标。只有控制窗有焦点时才处理游戏按键，不采集其他程序的键盘输入。

| 操作 | 飞鸟 | 坦克 |
|---|---|---|
| 开始、继续或重开 | Enter | Enter |
| 主操作 | 空格或 ↑ 抬升，松开再按 | WASD 或方向键移动，空格开火，按住连发 |
| 选择难度 | — | 标题页 W/S 或 ↑/↓ |
| 暂停或继续 | P | P |
| 回游戏标题 | Esc | Esc |
| 退出到待机时钟 | F10、关控制窗、KEY4 或点底部白条 | 同左 |

两款游戏约 30 秒无键盘、按键或触摸输入后回待机，轻触时钟再进桌面。飞鸟仍可触屏游玩。坦克按原作使用电脑键盘移动。没有电脑连接时也能进入游戏。RESET 后回到待机时钟。

## 启动和维护

- 若移动工程，可在新目录运行 `./keyboard/install.ps1` 重建手动快捷方式。仅点击开发板触屏无法唤醒已退出的电脑程序。如需完全停止访问 JTAG，右键「触屏游戏检测」托盘图标选择「停止检测并退出」。只退出游戏控制窗不会停止检测。
- 电脑端依赖本机 Quartus 25.1 的 quartus_stp.exe。只连一块板，避免同时启动旧游戏键盘程序。重新烧录前可停止检测，避免短暂查询与下载碰巧重叠。可用 [build.cmd](keyboard/build.cmd) 重新编译助手。
- [Flash 分区](flash/phone_epcs16.map) 分别存放桌面、飞鸟、时钟图片和坦克。通过 FPGA 内部重新配置切换，切换时会短暂黑屏，控制窗可能要等约两秒出现，不写入 Flash 或 TF 卡。游戏切换会重置易失状态，包括游戏进度、最高分、显示设置和秒表，RTC 保留。
- [正式镜像](flash/phone_epcs16.jic) 和 [41 号回退镜像](flash/previous_41.jic) 均可通过 Quartus Programmer 写入 EPCS16。要重新打包，分别在 quartus_prj、bird/quartus_prj 和 tank/quartus_prj 下执行 `quartus_sh --flow compile` 加对应工程名 phone、flying_bird、neon_tank。随后在 flash 下执行 `quartus_cpf -c phone.cof`。回到工程根目录执行 `python sim/check_image.py` 检查分区。单独下载 SOF 无法替换 Flash 内的其他游戏。
- [仿真记录](sim/test.log) · [烧录校验](flash/program.log) · [游戏实板测试](keyboard/hardware-test.log) · [控制窗测试](keyboard/control-test.log)。硬件测的是通过虚拟 JTAG 切换游戏及发送控制指令，图标触摸使用仿真输入。


