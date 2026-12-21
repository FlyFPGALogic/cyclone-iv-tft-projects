# NEON TANK · 霓虹坦克

适配 36_tft_flying_bird_480x272 的 Cyclone IV E EP4CE10F17C8、50 MHz 板载时钟、9 MHz 480×272 TFT（逆时针旋转 90°，竖屏 272×480） 和 USB-Blaster。游戏和图形在 FPGA 上运行，Windows 程序只传按键。

![标题](title.png)
![战场](play.png)

## 开始游戏

1. 接好屏幕和 USB-Blaster，给开发板供电。关闭占用 JTAG 的 Programmer 或旧键盘程序。启动脚本沿用原工程的 USB-Blaster [USB-1]，桥接程序要求单个下载器和单颗目标芯片。
2. 双击 **键盘启动游戏.cmd**，下载到 FPGA 易失配置存储器，保持键盘窗口在前台。无需写 Flash 或 TF 卡。若已单独加载 SOF，直接运行 keyboard/TankKeys.exe。
3. 在标题画面按 W/S 或 ↑/↓ 选择难度，按 Enter 开始。操纵下方青色坦克，消灭每波三辆红色坦克，共三波。每波恢复掩体和短暂无敌，保留剩余装甲。橙色掩体一炮击碎，蓝色钢墙无法破坏。每辆坦克同一时间只能有一发在途炮弹。

| 按键 | 操作 |
|---|---|
| WASD / 方向键 | 四向移动并转向，同时按多个方向时以最后按下的为准 |
| 空格 | 开火，按住连发，可边走边打 |
| Enter | 开始、继续、结算后重开 |
| P | 暂停或继续 |
| Esc | 返回标题 |

失去焦点会松开所有按键，游戏继续运行，切换窗口前建议先按 P。板载 key_n[0] 可开火或开始，key_n[1] 在标题页循环切换难度，战斗中暂停或继续。移动依赖电脑键盘，触摸屏没有映射游戏操作。

## 难度

上电默认 NORMAL。按 Esc 回选单会保留当前选择，按 Enter 重开沿用当前难度。屏幕左下角显示当前档位。

| 档位 | 每次尝试移动的间隔（帧） | 最短开火间隔（帧） | 敌弹速度（像素/帧） |
|---|---|---|---|
| EASY 简单 | 30 / 26 / 22 | 60 / 54 / 48 | 3 |
| NORMAL 普通 | 22 / 18 / 14 | 46 / 40 / 34 | 4 |
| HARD 困难 | 14 / 10 / 6 | 32 / 26 / 20 | 5 |

各列依次对应第 1、2、3 波，每秒约 60 帧。开局敌人错峰启动，表中间隔从首次行动后计算。障碍、瞄准及在途炮弹会影响实际移动和开火频率。

## 开发与验证

- Quartus Prime Lite 25.1 打开 quartus_prj/neon_tank.qpf，或运行重新编译.cmd。脚本默认工具目录为 D:\quartus\quartus\bin64。加载游戏.cmd 仅加载 SOF。
- rtl/game.sv 处理帧更新、敌军和命中判定。rtl/arena.svh 为绘图和碰撞共用地图。rtl/scene.sv 用三级流水输出 RGB565。ROM 已随工程提供，重建时运行 python tools/art.py，需要 Pillow 及 Windows 字体。
- keyboard/build.cmd 用 .NET Framework 编译 TankKeys。bridge.tcl 通过 Quartus STP 虚拟 JTAG 实例 0 传送 32 位 A57C00xx。高到低的按键位依次为返回、暂停、开始、射击、移动、保留、两位方向。方向 0 至 3 为上右下左。按住时每 64 ms 刷新，断连约 0.32 秒后清除。
- PowerShell 运行 ./sim/run.ps1，需有可用的 Questa FPGA Starter Edition 许可。tb_game 验证状态和输入，tb_screen 检查完整画面，tb_top 带真实 PLL 模型验证前五行。再运行 python sim/preview.py 从仿真像素重建两张预览。Windows PowerShell 运行 ./sim/test_keys.ps1 验证键盘程序的按键编码。
- 预览来自仿真。实板显示、下载器通信与键盘手感需在板上确认。
