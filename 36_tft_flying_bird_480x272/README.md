# Flying Bird · 霓虹飞行

野火征途 Pro（EP4CE10F17C8）和 4.3 英寸 480×272 电容触控 TFT。将排线朝上、红色按键朝下，竖屏游玩。背景、动画和界面都在 FPGA 内部生成，不需要 TF 卡。

![标题画面](doc/title.png) ![穿越能量门](doc/play.png)

## 电脑键盘 · USB-Blaster

接好板卡电源和 USB-Blaster，双击 [键盘启动游戏.cmd](键盘启动游戏.cmd)。该脚本将游戏重新下载到 FPGA，当前局与临时最高分会清零，启动 Flash 不变。若键盘版游戏已在运行，直接打开 [BirdKeys.exe](keyboard/BirdKeys.exe) 即可连接并保留分数。只连接一块开发板，控制窗口只开一个。无需串口线。

| 键 | 动作 |
|---|---|
| 空格、↑ | 标题起飞，游戏中抬升一次，暂停时继续，结算后重开 |
| Enter | 开始、继续或重开，飞行中忽略 |
| P | 暂停或继续 |
| Esc | 返回标题并保留最高分 |

让“霓虹飞行”窗口保持前台。按住不连跳，松开再按。切换到其他应用前先按 P 暂停。关闭控制窗口后触摸和实体键仍可用，重新下载前请先关闭窗口释放 JTAG。若连接失败，检查供电及下载器，关闭其他 Programmer，必要时拔插 USB-Blaster 后重新启动。原“加载游戏.cmd”只下载游戏。

[Windows 控制端](keyboard/BirdKeys.cs) 通过标准输入向常驻的 [Quartus STP 脚本](keyboard/bridge.tcl) 传递四种游戏指令，不获取全局键盘输入。每次写入后读取一次状态以提交缓存指令。[虚拟 JTAG 模块](rtl/bird_link.sv) 在像素时钟域同步并锁存动作，下一帧生效。控制端可在本机用 [build.cmd](keyboard/build.cmd) 重新构建。

实板自测用 PowerShell 在工程目录运行 `.\keyboard\BirdKeys.exe --test`，请先关闭控制窗口并加载新版 SOF。测试会中断当前游戏，自动发送操作并读回模式、纵坐标、帧计数及接收计数，结束后返回标题。该测试不模拟物理键盘按键。

## 直接试玩

1. 给开发板供电，接好屏幕和 USB-Blaster。双击 [加载游戏.cmd](加载游戏.cmd)，脚本使用本机 Quartus 和 USB-Blaster [USB-1]，将 [flying_bird.sof](quartus_prj/output_files/flying_bird.sof) 临时加载到 FPGA。当前运行的逻辑会被替换，启动 Flash、RTC 和 TF 卡内容保留。断电再上电后恢复原启动程序。
2. 若下载器名称不同或有多个下载器，在 Quartus 的 Tools → Programmer 中选择实际的 USB-Blaster 和 JTAG 模式，添加上述 SOF，选中 Program/Configure，按 Start。
3. 出现标题后，轻点屏幕起飞。松手后再点可再次抬升，长按只触发一次。避开上下边界，穿过青色能量门。小鸟完全越过门后得 1 分。

| 操作 | 触摸 | 实体键 |
|---|---|---|
| 开始、抬升 | 点一下屏幕 | KEY1（M2） |
| 结算后返回标题并保留最高分 | 点左侧“返回标题” | KEY2（M1） |
| 结算后直接重开 | 点右侧“再次起飞” | KEY1（M2） |
| 暂停 | 飞行时点右上角双竖线 | KEY2（M1） |
| 继续 | 暂停时点任意位置 | KEY1 或 KEY2 |
| 返回标题并清空最高分 | — | RESET（M15） |

顶部四格指示难度。达到 5、12、25 分后各提速一档，后续生成的门逐渐变窄。撞击后约 0.37 秒内忽略返回和重开操作，避免误触。暂停时画面和物理状态冻结，恢复时不额外起跳。最高分显示为 BEST，刷新纪录后变为金色，最多 999 分，复位或断电后清零。

![暂停](doc/pause.png) ![结束](doc/lost.png)

**可选固化**　[启动镜像](quartus_prj/output_files/flying_bird_epcs16.jic) 按原例程的 EP4CE10 和 EPCS16 配置生成。写入 JIC 会覆盖原有上电程序，建议先用 SOF 测试并核实 Flash 型号。本工程的两个脚本均不执行固化。

## 工程和修改

用 Quartus 打开 [flying_bird.qpf](quartus_prj/flying_bird.qpf)，或者双击 [重新编译.cmd](重新编译.cmd) 生成 SOF 和 JIC。ROM 文件已经随工程提供。命令行编译时在 quartus_prj 目录执行 `quartus_sh --flow compile flying_bird`。

| 文件 | 作用 |
|---|---|
| [flying_bird.sv](rtl/flying_bird.sv) | 顶层、50 MHz 转 9 MHz PLL、复位同步和帧脉冲 |
| [game.sv](rtl/game.sv) | 运动、碰撞、分数、随机门位和四档难度。速度采用 6 位小数，BOOST、GRAVITY、FALL 分别控制起跳、重力、下落限速 |
| [controls.sv](rtl/controls.sv) | 单指按下检测、右上角暂停、按键消抖和帧间输入锁存 |
| [scene.sv](rtl/scene.sv) | 逐像素合成城市、机械鸟、尾迹、能量门、分数和菜单 |
| [tft_ctrl.v](rtl/tft_ctrl.v) | 沿用野火屏幕扫描时序，预取提前至三拍，配合索引、调色板与合成 |
| [touch_panel.v](rtl/touch_panel.v) 和 [touch_bus.v](rtl/touch_bus.v) | 来自同目录下的 34 号例程，匹配 ID 1158 的 480×272 触摸控制器，SCL、SDA、INT、RST_N 使用 N1、N2、P1、P2 |
| [build_rom.py](tools/build_rom.py) | 重新绘制城市、姿势、标题及字模。仅修改美术时需要 Python、Pillow 13 和 Windows 微软雅黑、Arial 字体 |

屏幕按 525×286 总时序扫描，刷新率约 59.94 Hz。显示映射为 x = pix_y、y = 479 − pix_x。游戏在场消隐期间统一更新，画面不需要整帧缓存。按键可独立于触摸芯片使用。

## 验证范围

Quartus Prime Lite 25.1 编译通过。[资源报告](quartus_prj/output_files/flying_bird.fit.summary) 显示逻辑单元 2,958 / 10,320，存储 347,136 / 423,936 位。[时序报告](quartus_prj/output_files/flying_bird.sta.summary) 中已约束内部路径满足要求。编译仍有 ROM 未用写端口、工具许可、3.3 V 接口及 TFT 时钟非专用布线等告警，外部屏幕 I/O 时序未完整约束。新版 SOF 已通过 USB-Blaster 临时加载成功，尚未目视核验显示及实际点按，未写启动 Flash。

从工程根目录用 PowerShell 运行 `./sim/run.ps1`，需要 Questa 及其 FPGA 仿真库。四项测试均已通过。

- [游戏测试](sim/tb_game.sv) 从按键脉冲模拟飞行，连续通过 105 道门，覆盖提速、计分进位、上下边界和障碍物碰撞、暂停、重开与最高分。
- [触摸测试](sim/tb_touch.sv) 模拟触控 I²C 应答、读取和清除状态，检查长按、松手、暂停区、多指及按键消抖。
- [画面测试](sim/tb_screen.sv) 向渲染器输入指定游戏状态，抓取四种界面的 TFT RGB565 输出，逐帧检查 130,560 个有效像素及消隐。运行 `python sim/frames.py` 可从仿真结果生成上面的 PNG。图中 016 是测试分数。
- [顶层测试](sim/tb_top.sv) 使用实际 PLL 仿真模型检查锁定、背光、初始状态及五行扫描。



