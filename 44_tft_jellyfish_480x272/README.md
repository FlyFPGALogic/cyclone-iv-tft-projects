# Colorful Jellyfish · 彩色水母

公式来自 @yuruyurau，MATLAB 改编来自 @slandarer。此工程按用户提供的 MATLAB 代码移植。沿用 42_tft_neon_tank_480x272 的 PLL、TFT 控制器和显示引脚。

## 上板

1. 核对板卡为 Cyclone IV E EP4CE10F17C8，50 MHz 输入、低有效复位，480×272 RGB565 屏，引脚见 quartus_prj/jellyfish.qsf。屏幕从横向逆时针旋转 90°。
2. 接好 USB-Blaster 并上电。在 Quartus Programmer 中选择 USB-Blaster 和 JTAG，核对目标器件，添加 quartus_prj/output_files/jellyfish.sof，勾选 Program/Configure 后点击 Start。
3. 动画自动播放，复位可重新开始。SOF 掉电失效，不改写配置 Flash。无需外接帧存或电脑推送图像。

## 画面和实现

- 9 MHz 像素时钟，525 × 286 总时序，约 59.94 Hz。每帧 t 增加 π/45，1080 帧循环，约 18 秒。原 MATLAB 的实际帧率随电脑变化。
- 逻辑竖屏坐标为 (pix_y, 479 - pix_x)。中心 (136,240)，每个公式单位对应 1184/1024 像素。保留比例和纵向黑边，避免横向裁剪。
- 每帧 20000 个散点。将 q 化简为 70 + 6k/d - e sin(k) - 4k sin(d² - t + sin(e)/2)/3。使用定点流水线和查表。以单像素代替 MATLAB 圆点，用插值近似 Turbo，按 i 递增在 RGB666 缓存中以 13/32 的不透明度混色，最后输出 RGB565。
- 17 个 16 行分块，双缓冲。每块重算全部散点，仅写入本块。每块可用约 46667 个 50 MHz 周期，清屏和绘制约占 45648 个周期。垂直消隐前提前准备下一帧首块。
- preview.png 为 Questa 首帧输出。motion.gif 是浮点公式生成的 20 fps 动作预览，每三帧抽一帧，颜色和像素细节以 RTL 输出为准。

## 复现

Quartus Prime Lite 25.1 打开 quartus_prj/jellyfish.qpf 编译，保留 QSF 的 SYNTHESIS 宏和四个 hexdata 文件。重新生成查找表可运行 python tools/rom.py。以下命令从 quartus_prj 目录执行，需要 Questa FPGA Edition 和装有 NumPy、Pillow 的 Python。

~~~text
vlib work
vlog -sv +define+SYNTHESIS ../rtl/jellyfish.sv ../rtl/tft_ctrl.v ../tools/tb.sv
vsim -batch -L altera_mf_ver tb -do "run -all; quit -f"
python ../tools/check.py
python ../tools/motion.py
~~~

仿真使用独立的 50 MHz 和 9 MHz 时钟以及 Intel RAM 模型。首帧坐标对照浮点公式，平均欧氏误差 0.435 像素，最大 1.203 像素。根据 RTL 坐标独立混色，130560 个输出像素全部匹配。编译占用 2906 个逻辑单元、334848 个 RAM 位和全部 46 个 9 位乘法器单元。内部时序通过，外部屏幕时序未实测。沿用原工程的非专用 TFT 时钟输出引脚，Quartus 有时钟路由抖动提示。
