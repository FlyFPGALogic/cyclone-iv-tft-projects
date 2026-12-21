# Bad Apple!! ｜ 野火征途 Pro · 板载 TF 卡 · 480×272 TFT

**使用当前卡**　[无损版 VIDEO.BIN](board/VIDEO.BIN) 已经通过 USB-Blaster 和板载卡座写入，无需再拷贝。把 TF 卡留在板载 SD 卡座。开发板接通电源并连好 USB-Blaster 后，在本机双击 [加载播放器.cmd](加载播放器.cmd)。脚本用 Quartus 将 [V3 播放器 SOF](quartus_prj/output_files_v3/tft_video.sof) 加载到 FPGA，启动后可拔掉下载线，保留供电即可循环播放。它不会写 TF 卡或启动 Flash。机器上如有多个下载器，请使用 Programmer 手动选中这块板。

**断电后**　TF 卡里的视频保留。SOF 会失效，重新上电后可再次双击脚本。若需要开机自动播放，可按下方第 4 步选择固化 V3。此前版本没有探测此卡的寻址特性，即使卡中已有 VIDEO.BIN 也可能显示三个色块。

**为什么需要 V3**　通过板上引脚实测，读取地址 0 到 511 都返回同一个 FAT32 引导扇区，地址 512 返回 FSInfo。V3 会检查引导记录和 FSInfo 的两个签名，符合此特征时将逻辑扇区号乘 512 作为 SPI 地址，否则使用普通 SDHC 的扇区号。自动探测针对 FAT32 从第 0 扇区开始且 FSInfo 在第 1 扇区的布局。字节地址为 32 位，使用这个模式时相关文件和簇链需在前 4 GiB。本片的全部数据均在此范围内。

**关于这张卡**　写入原始大文件时，从逻辑扇区 242176 起的多个测试位置写后回读全零。该现象的原因尚未确定，不能仅凭标称容量判断可用空间。最终无损版只用扇区 32064 至 74088，内容与原始 6,573 帧一致。建议将这张卡专用于试播，重要数据另存。此次没有格式化或改写启动 Flash。

## 上板

1. **换新卡时**，建议用 4–32 GB microSDHC 卡，无损版至少留 22 MB 空间。支持第一个 MBR 主分区或无分区表的 FAT32 卷，逻辑扇区 512 字节。请勿使用 exFAT、NTFS、GPT 或老式 SDSC 卡。卡里可以有其他文件。若需要重新格式化，先备份，格式化会清空内容。
2. 使用读卡器时可将 [VIDEO.BIN](board/VIDEO.BIN) 复制到根目录，或运行 [复制视频到TF卡.cmd](复制视频到TF卡.cmd) 自动核对 SHA-256。保持短文件名 **VIDEO.BIN**，例如 `E:\VIDEO.BIN`。不要复制整个 board 目录，不要把 MP4 改名。卡里只需这个文件。安全弹出后再插入开发板。
3. 用 USB-Blaster 连接板子的 JTAG 接口。打开 Quartus → Tools → Programmer，在 Hardware Setup 选择 USB-Blaster，模式选 JTAG。用 Add File 加载上述 SOF，勾选 Program/Configure，点击 Start。屏上会短暂显示“正在读取 TF 卡”，随后自动循环。只要保持供电，就可以离开电脑播放。
4. **可选的断电自启动**　SOF 断电失效。先验证试播正常，再核对实物为 EP4CE10 与 W25Q16 系列配置 Flash，确认可以覆盖原启动程序后，在 Programmer 的空白 JTAG 列表中添加 [tft_video_epcs16.jic](quartus_prj/output_files_v3/tft_video_epcs16.jic)，勾选 Flash 行的 Program/Configure 和 Verify，点击 Start。完成后保留 TF 卡并重新上电。型号不同或提示 ID 不符时请停止，不要跳过 ID 校验。此文件使用板卡例程的 EPCS16 配置，未在实物上写入。

| 按键 | 操作 |
| --- | --- |
| KEY1 · M2 | 暂停或继续，暂停时左边出现双竖线 |
| KEY2 · M1 | 冰蓝 → 黑白 → 暖金 → 淡紫 → 冰蓝 |
| KEY3 · E15 | 播放时从头播放并解除暂停，报错时重新初始化 TF 卡 |
| RESET · M15 | 重新初始化卡并恢复默认配色 |

## 画面与素材

采用你指定的 [B 站影绘版本 BV1xx411c79H](https://www.bilibili.com/video/BV1xx411c79H/) 作为参考。实际视频来自 [Internet Archive 的 sm8628149 存档](https://archive.org/details/nicovideo-sm8628149)，由あにら制作，原曲来自 ZUN，编曲 Masayoshi Minoshima，演唱 nomico。素材相关权利归原作者和权利人。本工程用于本机播放。

[本地片源](demo/sm8628149.mp4) 为 480×360、30 fps、219.10 秒。完整保留 6,573 帧。板上仅播放画面，不输出音频。以 360×270 等比居中显示，左右各 60 像素、上下各 1 像素留黑。面积缩放后每像素四级亮度，默认深蓝黑到冰白。用 KEY2 可切回黑白。9 MHz ÷ 525 ÷ 286 ÷ 2 ≈ 29.97 帧/秒，正常一轮约 219.32 秒。卡读取变慢时会保留当前画面等下一帧，实际时间可能稍长。

## 屏幕报错时

V3 直接显示中文提示，旧版色块个数和对应提示如下。按 KEY3 可以重试。如果需要拔插 TF 卡，请先断电。重新上电后，未固化的板子需要重新下载 SOF。

| 旧版色块 / 新版提示 | 含义和操作 |
| --- | --- |
| 1 · TF 卡读取失败 | 读卡失败或超时。检查卡是否插紧，确认使用 SDHC 卡，必要时换卡。 |
| 2 · 无法识别分区 | 未识别 FAT32 引导扇区。检查文件系统、第一分区和扇区大小。 |
| 3 · 未找到视频文件 | 根目录没有找到 VIDEO.BIN。检查是否多套了一层目录或隐藏扩展名重复。 |
| 4 · 视频文件异常 | 文件头、大小或 FAT 簇链异常。重新复制并核对文件哈希。 |

若一直黑屏且无提示，检查 TFT 排线方向、背光、供电和 FPGA 配置状态。按 KEY1 可检查暂停标志。原片开头有黑场。

## 工程与复现

- [Quartus 工程](quartus_prj/tft_video.qpf) 适配 Cyclone IV E EP4CE10F17C8，50 MHz 晶振。沿用原 34 工程的屏幕时序、PLL 和排线，原工程保持不变。
- [SD 读取](rtl/sd_spi.sv) 使用 SPI 模式 0，初始化约 391 kHz，读卡 12.5 MHz，只发读卡和初始化命令。引脚来自本机野火征途 Pro 教程 58_sd_tft_pic，CLK 为 J12，CS 为 K12，MOSI 为 J14，MISO 为 J16。配置 Flash 依据 2020、2023 版原理图第 8 页和教程 37、64、66 的 JIC。
- [文件读取](rtl/fat_video.sv) 遍历根目录及文件簇链，可读取碎片文件。首扇区含 TFT1 或 TFT2 标识，随后为小端 16 位帧数、宽、高。TFT1 每帧 48 扇区，前 24,300 字节按行存像素，每字节从低位开始依次存四像素。板上的 TFT2 在文件偏移 10 处存小端 32 位文件长度，每帧按扇区对齐，首字节表示扇区数，后面存游程编码的字节。在 RTL 中按需暂停 SPI，解码到同样的两帧缓存。
- [显示](rtl/display.sv) 每 9 个像素装入一个 18 位字，用 43 块 M9K 实现双缓冲。两个时钟域通过翻转信号握手，只有在一帧开头才换缓存。无需外部 SDRAM。
- [转换程序](tools/convert.py) 需要 Python 3 和 NumPy，已在 tools/vendor 放好 Windows x64 FFmpeg。现成卡文件无需运行脚本。若需重新生成，在工程目录运行 `python tools/convert.py`。转换其他本地视频可用 `python tools/convert.py input.mp4 -o other/VIDEO.BIN`，避免覆盖原数据。
- 用 Quartus 25.1 Lite 打开 QPF 后按 Ctrl+L 编译。若更改逻辑，请在 quartus_prj/output_files_v3 目录重新执行 `quartus_cpf -c -d EPCS16 -s EP4CE10 tft_video.sof tft_video_epcs16.jic` 更新可选固化文件。

## 实板验证

- [写入与回读记录](transfer/publish.log) 覆盖全部 42,025 个视频扇区。每批写入即回读校验 CRC32，传输完成后再从头按另一种分段方式检查。两份 FAT、FSInfo 和根目录项均已核对。[板载传输说明](transfer/说明.md) 记录了本次专用传输工程，日常使用不需要加载它。
- [试播记录](transfer/verification.txt) 采集了第 119 至 405 帧之间的 150 次完整扫描。每次对 FPGA 送往 TFT 的 130,560 个有效像素计算 CRC32，并用未压缩原片和默认配色独立重算，全部一致。此测试无法判断排线接触、背光和面板实际观感。

- [片尾循环实测](transfer/loop_verification.txt) 从累计第 1,701 帧抽查至第 6,801 帧，跨过 6,573 帧的片尾，进入第二轮第 228 帧。1,561 次完整扫描的 CRC32 都与预期匹配。实测屏幕扫描 59.945 Hz，视频 29.972 帧/秒。

## 编译与仿真

[编译摘要](quartus_prj/output_files_v3/tft_video.fit.summary)　3,545 / 10,320 个逻辑单元，45 / 46 块 M9K，1 个 PLL。全编译 0 错误，53 条警告，其中 43 条为双时钟 RAM 同地址读写提示，程序用双缓冲握手隔离正在显示和正在写入的像素。其余涉及字库 ROM、连线、时钟非专用布线、I/O 设置和工具许可。[内部时序](quartus_prj/output_files_v3/tft_video.sta.summary) 各模型裕量均为正。外部卡和屏幕的板级时序没有完整约束。

[Questa 自检](sim/tb_video.sv) 使用仿真 PLL 和 SPI 卡模型，选取本片连续两帧，先模拟缺文件并检查[屏幕提示](sim/missing.png)，再模拟补上文件、按 KEY3 重试，测试初始化、MBR、跨簇根目录、碎片文件、5 次全屏扫描的逐像素比对和片尾循环。[正常寻址](sim/batch.log)和[字节寻址](sim/byte_mode.log)两项测试均通过。在配置好 Questa 环境的终端进入 sim 目录运行 `run.cmd` 即可复测。

[全片校验](tools/verify.py) 独立解包 6,573 帧，和源视频缩放量化结果逐像素比较，检查补零、文件头和文件尾，[结果通过](sim/video_check.txt)。需 Python 3.11+ 和 NumPy。原始 sdcard 目录中的 TFT1 为 161,538,560 字节。[无损打包工具](transfer/compact.py) 将原片转成 board 目录的 TFT2，并逐帧解压比对。板上文件为 21,516,800 字节。可在 PowerShell 用 `Get-FileHash E:\VIDEO.BIN` 验证，盘符改为实际卡盘符。

```text
board/VIDEO.BIN   SHA256 9a1e158509d814755808dd692de4c38f6a9267bd62a4633f50c18f53acf37508
sdcard/VIDEO.BIN  SHA256 c402aae0e30f485c1202beb3647bc2085330c8b343e5fc9998900c312095533a
sm8628149   SHA256 faf50034a3f0a9bf5f4180e720ecf6aea6b21f0b64972b0104898662dec7442d
```





