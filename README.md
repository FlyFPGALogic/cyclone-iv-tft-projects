# 野火征途 Pro · FPGA 触屏实验集

这里收录了 14 个独立的 Quartus 工程。它们共用一块 480×272 TFT 屏，涵盖日历时钟、TF 卡视频播放、触屏桌面、游戏切换、实时动画和 CNN 手写数字识别。

第一次上板建议从 **[44 彩色水母](44_tft_jellyfish_480x272/README.md)** 开始。只需加载一个 SOF，屏幕就会自动播放动画。确认显示正常后，可以用 **[45 赛博炮塔](45_tft_cyber_cannon_480x272/README.md)** 测试触摸，用 **[35 视频播放器](35_tft_video_480x272/README.md)** 测试读卡。

| 日历时钟 | 霓虹飞行 | 触屏桌面 | 赛博炮塔 |
|:---:|:---:|:---:|:---:|
| ![山湖时钟](34_tft_char_480x272/doc/alpine_preview.png) | ![飞鸟穿越能量门](36_tft_flying_bird_480x272/doc/play.png) | ![掌机首页](43_tft_phone_480x272/doc/home.png) | ![首领战](45_tft_cyber_cannon_480x272/boss.png) |

## 工程导航

点击名称查看各工程的操作说明。工程文件位于对应目录的 `quartus_prj/` 下。多个桌面版本都叫 `phone.qpf`，打开前先核对目录编号。

| 编号 | 工程说明 | Quartus 入口 | 主要功能与区别 |
|---|---|---|---|
| 34 | [竖屏日历时钟](34_tft_char_480x272/时钟使用说明.md) | tft_char.qpf | 山湖背景、日期、时间与触摸手势 |
| 35 | [Bad Apple!! 播放器](35_tft_video_480x272/README.md) | tft_video.qpf | 从 FAT32 卡读取 VIDEO.BIN，使用 V3 播放器 |
| 36 | [霓虹飞行](36_tft_flying_bird_480x272/README.md) | flying_bird.qpf | 触屏控制飞鸟穿越障碍，支持电脑键盘 |
| 37 | [山湖时钟桌面](37_tft_phone_480x272/README.md) | phone.qpf | 两页触摸界面，集成时钟、游戏和秒表 |
| 38 | [霓虹之城](38_tft_phone_480x272/README.md) | phone.qpf | 霓虹主题桌面，提供上电启动镜像 |
| 39 | [横竖屏视频版](39_tft_phone_480x272/README.md) | phone.qpf | 在桌面内切换视频显示方向 |
| 40 | [山湖待机版](40_tft_phone_480x272/README.md) | phone.qpf | 上电进入待机时钟，轻触进入桌面 |
| 41 | [时钟恢复版](41_tft_phone_480x272/README.md) | phone.qpf | 复位或退出播放器时从配置 Flash 恢复时钟画面 |
| 42 | [霓虹坦克](42_tft_neon_tank_480x272/README.md) | neon_tank.qpf | FPGA 运行游戏，电脑通过 USB-Blaster 传送按键 |
| 43 | [霓虹掌机](43_tft_phone_480x272/README.md) | phone.qpf | 桌面、飞鸟和坦克共用一份多镜像启动配置 |
| 44 | [彩色水母](44_tft_jellyfish_480x272/README.md) | jellyfish.qpf | FPGA 实时生成动画，无需 TF 卡或电脑推送画面 |
| 45 | [赛博炮塔](45_tft_cyber_cannon_480x272/README.md) | cyber_cannon.qpf | 触屏拖动炮塔，射击强化门，挑战五波敌人与首领 |
| 47 | [横屏手写数字识别](47_ov5640_cnn_480x272/README.md) | digit.qpf | OV5640 实时取景，FPGA 运行定点 CNN，显示模型输入和识别结果 |
| 48 | [竖屏手写数字识别](48_ov5640_cnn_portrait_272x480/README.md) | portrait.qpf | 排线朝上、按键朝下，中文界面显示实时预览、识别结果和置信度 |

## 准备硬件与工具

- **开发板**　野火征途 Pro，Cyclone IV E `EP4CE10F17C8`，板载 50 MHz 时钟。换板前逐项核对 QSF 中的器件、引脚和 I/O 电平，以及 SDC 中的时钟约束。
- **显示屏**　4.3 英寸 480×272 RGB565 TFT。竖屏工程将排线放在上方、红色按键放在下方。扫描时序仍为 480×272，应用坐标为 272×480。例如 45 号使用 `u = pix_y`、`v = 479 - pix_x`。
- **下载与编译**　USB-Blaster、对应驱动和 Quartus Prime，编译时安装 Cyclone IV E 器件支持。可参考工程记录的 25.1 Lite 版本。Windows 脚本中的工具路径可能需要按本机安装目录调整。
- **可选工具**　仿真使用 Questa，素材处理使用 Python 3。视频转换需要 NumPy。使用现成 SOF 体验水母动画可跳过这些工具。

## 获取完整文件

安装 Git 和 Git LFS，使用有仓库访问权限的账号执行以下命令。

```shell
git lfs install
git clone https://github.com/FlyFPGALogic/cyclone-iv-tft-projects.git
cd cyclone-iv-tft-projects
git lfs ls-files
```

35 号的 `sdcard/VIDEO.BIN` 和随附的 Windows FFmpeg 可执行文件由 LFS 管理。如果文件只有几行文本，在仓库根目录运行 `git lfs pull`。上板播放优先使用下文指定的 `board/VIDEO.BIN`。

## 第一次上板

1. 断电接好 TFT 排线和 USB-Blaster，再给开发板上电。打开 Quartus Programmer。
2. 在 **Hardware Setup** 选择 USB-Blaster，模式选 **JTAG**。用 **Auto Detect** 核对器件，给对应的 FPGA 指定 [jellyfish.sof](44_tft_jellyfish_480x272/quartus_prj/output_files/jellyfish.sof)。
3. 勾选 **Program/Configure**，点击 **Start**。进度到 100% 后观察水母动画，按复位键可重新开始。
4. 换成 [cyber_cannon.sof](45_tft_cyber_cannon_480x272/quartus_prj/output_files/cyber_cannon.sof) 即可体验射击游戏。进入战斗后左右拖动控制炮塔，结算时点击 RESTART 或按 KEY3。

**SOF 掉电失效。** 重新上电后，开发板会按原有 Flash 内容启动。写入 JIC 会改变后续启动内容，操作前请确认配置芯片型号并保存可用的回退镜像。

## 视频与掌机

### 35 号播放器

1. 准备 FAT32 格式的 microSDHC 卡，建议容量 4–32 GB，逻辑扇区为 512 字节。若要格式化，先备份。
2. 将 [board/VIDEO.BIN](35_tft_video_480x272/board/VIDEO.BIN) 直接复制到卡的根目录，保留文件名。安全弹出后插入板载卡座。
3. 加载 [V3 播放器](35_tft_video_480x272/quartus_prj/output_files_v3/tft_video.sof)。如果屏幕只显示色块，对照[播放器说明](35_tft_video_480x272/README.md)检查错误码、卡格式和固件版本。
4. 要换成自己的素材，在 35 号目录运行 `python tools/convert.py input.mp4 -o other/VIDEO.BIN`，再将生成文件复制到卡根目录。直接修改 MP4 扩展名无法转换视频格式。

### 43 号掌机

完整切换需要将[组合镜像](43_tft_phone_480x272/flash/phone_epcs16.jic)写入 EPCS16。只加载桌面 SOF 会保留 Flash 中原有的游戏。启动后轻触时钟进入桌面，选择飞鸟、坦克或视频。

使用电脑键盘时保持 USB-Blaster 连接。若快捷方式失效，在 43 号目录运行 `./keyboard/install.ps1` 重建快捷方式，再启动键盘助手。控制窗获得焦点后，按 Enter 开始，空格让飞鸟抬升或让坦克开火，方向键移动坦克，P 暂停，F10 返回时钟。重新下载前先退出托盘检测程序，释放 JTAG。

## 修改、编译与仿真

大多数工程的 `rtl/` 存放 Verilog 或 SystemVerilog 源码，`quartus_prj/` 存放工程、约束、IP 和存储器初始化文件，`sim/` 存放测试平台与结果，`tools/` 存放素材生成或检查脚本。保留相对目录结构，尤其是 PLL、ROM 和 `.mem`、`.mif` 文件。

以 45 号为例，在 Quartus 中打开 [cyber_cannon.qpf](45_tft_cyber_cannon_480x272/quartus_prj/cyber_cannon.qpf)，选择 **Processing → Start Compilation**。也可在已配置 Quartus 环境的 PowerShell 中从仓库根目录执行以下命令。

```powershell
Set-Location .\45_tft_cyber_cannon_480x272\quartus_prj
quartus_sh --flow compile cyber_cannon
Set-Location ..
.\sim\run.ps1
```

编译后检查 Fitter 资源占用和 Timing Analyzer 时序报告，再加载 `output_files/cyber_cannon.sof`。[仿真脚本](45_tft_cyber_cannon_480x272/sim/run.ps1)默认运行 `tb_game` 和 `tb_screen`。运行前核对脚本中的 Questa 路径，结果写入 `sim/results/`。

修改 43 号时，需要分别编译桌面、飞鸟和坦克，再使用 `flash/phone.cof` 打包。按[维护说明](43_tft_phone_480x272/README.md)运行 `python sim/check_image.py` 检查分区后再烧录。

## 常见问题

| 现象 | 优先检查 |
|---|---|
| Programmer 找不到板卡 | 电源、USB-Blaster 驱动与接线，关闭正在访问 JTAG 的键盘助手 |
| 下载成功但黑屏 | 断电检查排线方向，核对屏幕型号、时钟和引脚，用 44 号排除读卡与触控因素 |
| 换电脑后编译失败 | 检查器件支持包、脚本绝对路径和 ROM 文件，确认打开了正确编号的工程 |
| 桌面可用但游戏版本没变 | 检查是否只下载了桌面 SOF，核对 43 号组合镜像及其分区 |

仓库保留原工程说明、预览、下载镜像和部分历史测试记录，忽略 Quartus 数据库、仿真工作库和 Python 缓存。子目录中的上板记录对应当时的板卡和存储卡。视频、第三方工具及图形素材的来源和许可请分别核对，彩色水母的公式与移植来源见 [44 号说明](44_tft_jellyfish_480x272/README.md)。
