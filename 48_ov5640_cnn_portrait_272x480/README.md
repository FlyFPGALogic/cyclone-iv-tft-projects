# 48 · OV5640 竖屏手写数字识别

野火征途 Pro，Cyclone IV E EP4CE10F17C8，50 MHz 晶振，OV5640，板载 SDRAM 和 4.3 英寸 480×272 RGB565 TFT。一次识别白纸上的一个黑色手写数字。FPGA 完成取图、预处理、卷积、分类和显示，下载后无需电脑推理或 TF 卡。

[Quartus 工程](quartus_prj/portrait.qpf) · [直接下载用的 SOF](quartus_prj/output_files/portrait.sof) · [资源报告](quartus_prj/output_files/portrait.fit.summary) · [时序摘要](quartus_prj/output_files/portrait.sta.summary)

## 开发板实拍

竖屏界面上方的取景框对准手写 **2**，下方显示模型输入和识别结果 **2**。本次识别的置信度为 **99.6%**。

<a href="doc/board-2.jpg"><img src="doc/board-2.jpg" width="480" alt="野火征途 Pro 实拍，48 号竖屏界面识别出手写数字 2，置信度为 99.6%"></a>

## 仿真预览

![Questa 仿真导出的 272×480 竖屏画面](doc/tft.png)

图中是仿真生成的带明暗变化的纸面和一张 MNIST 样本。竖屏版从 47 号工程独立复制，保留原摄像头方向。将 TFT 排线朝上、板载按键朝下放置。

## 首次上板

1. 断电接好 OV5640 和 480×272 TFT，保持与已跑通的野火 54 号工程相同的接法。确认屏幕和芯片版本。800×480 屏需另外适配。
2. 开发板供电后，打开 Quartus Programmer，选择 USB-Blaster 和 JTAG，点 Auto Detect。检测到 EP4CE10 后给它关联 `quartus_prj/output_files/portrait.sof`，勾选 Program/Configure，点 Start。SOF 临时加载，重新断电后失效。
3. 等待摄像头完成配置。上方预览中央有 112×112 取景框。先用黑色粗笔在无横线的白纸上写一个 7 或 8，让纸面铺满框，数字约占框高的 60%～80%，笔画和框之间留出白边。避免手指、阴影和纸边进入框内。
4. 观察左下方的「模型输入」，正确的输入应是黑底、居中、正立的白字。右下方的「识别结果」在两次有效预测相同后显示数字。蓝框表示未通过取景检查，黄框表示有输入但结果尚未稳定，绿框表示已有结果。换空白纸后应恢复横杠。画面、缩略图与结果分时更新，移动时会有短暂延迟。

| 看到的现象 | 优先检查 |
|---|---|
| USB-Blaster 可见，提示 JTAG chain broken | 确认板上电源开关、供电指示、下载线方向与连接，重新 Auto Detect。先排除下载链问题，再检查设计。 |
| 取景框可见，摄像头无画面 | 用原 54 号的 480×272 SOF 对照确认摄像头、排线、复位和 SDRAM。 |
| 模型输入 一直黑屏 | 增加照明，避开反光，让笔迹更大更粗。框内不要出现文字、阴影或黑边。 |
| 模型输入 左右镜像或上下颠倒 | 先使取景中的数字正立。必要时在 [digit_roi.v](rtl/digit_roi.v) 把 FLIP_X 或 FLIP_Y 改为 1 后重新编译。它们只校正模型和缩略图，原始画面保持原方向。 |
| 模型输入 正常，识别结果 一直为横杠 | 稳住纸张，避免笔画断裂。若仍不稳定可调整 [digit_overlay.v](rtl/digit_overlay.v) 的 MIN_MARGIN，降低门槛会增加误判。 |

本模型只分 0～9。空白和触边检查能过滤部分无效画面，复杂场景、多个数字和字母仍可能被误判。绿框也可能给出错误数字。

## 竖屏与置信度

面板仍按 480×272 扫描，逻辑坐标为 u=y、v=479−x。上方展示摄像头中心 192×192 区域，保留 112×112 取景范围。为适应片上存储容量，[预览模块](rtl/digit_view.v) 交替读写两块 96×96 RGB333 缓存并放大两倍，预览比采集晚一帧，画面精细度和色阶会降低。识别始终读取原始 RGB565 数据。

[置信度模块](rtl/digit_confidence.v) 读取全部十类的定点分数，先减去最高分，再用指数查找表近似 softmax。若分数为 z，最高类别的输出为 1 / Σ exp((zᵢ − max(z)) / 1530)，显示到 0.1%。低于分差门槛或连续两次结果不一致时，数字和置信度均显示横杠。指示条与百分比在帧边界同步刷新。该数值代表模型对本次输入的偏好，未经实拍数据校准，即便四舍五入到 100.0% 也可能识错。用 MNIST 的 10,000 组定点分数复核，查表和显示舍入得到的百分比与浮点 softmax 最大相差约 0.171 个百分点。

## 电路与编译

源自 47 号工程，摄像头链路基于 YeHuoFPGA 下的 `ebf_ep4ce10_pro/54_ov5640_tft/54_ov5640_tft_480x272`。仍使用原顶层 `ov5640_tft_480x272`、77 个引脚位置、PLL、传感器寄存器表、SDRAM 乒乓缓存和 TFT 扫描时序。新工程修正了配置结束索引、SCCB 应答采样及摄像头复位释放，增加双时钟 FIFO 指针同步级数。请使用随工程提供的 FIFO 配置。

- [tft_ctrl.v](rtl/tft_ctrl.v) 从 SDRAM 读出 RGB565，用原始像素供识别，再叠加 UI，避免把取景框识别成笔画。
- [digit_roi.v](rtl/digit_roi.v) 在 9 MHz 域对 112×112 区域做 2×2 均值，得到 56×56 灰度图。用水平与垂直方向相距中心 12 个屏幕像素的两对参考点估算纸面亮度，允许少量触边。笔画稀疏时做一次 3×3 膨胀。按外接框等比归一化至 20×20 范围，四点采样，输出 28×28。默认局部灰度差门槛 20。
- [digit_cnn.v](rtl/digit_cnn.v) 复用一个乘加器。第一层 3×3 卷积产生 6 通道，ReLU 和 2×2 最大池化后为 13×13×6。第二层 4×4 卷积产生 12 通道，再次激活和池化后为 5×5×12。全连接层从 300 个特征产生 10 个分数。权重为有符号 8 位，激活为无符号 8 位，累加器为有符号 24 位。两层卷积分别舍入右移 9 位和 7 位。
- 一次推理约 16 万时钟，9 MHz 下约 17.8 ms。推理中跳过下一帧的采样，正常连续输入约每两次 TFT 刷新运行一次。实际更新还取决于摄像头出帧率。前两名分差门槛 1800，分差不是概率。

打开 QPF 执行完整编译，或在工程根目录用 PowerShell 运行以下命令。保持 weights.hex、bias.hex、exp.hex、labels.mem 和 QPF 同目录。已包含训练好的权重。

```powershell
Push-Location quartus_prj
& 'D:\quartus\quartus\bin64\quartus_sh.exe' --flow compile portrait
Pop-Location
```

Quartus Prime Lite 25.1 编译使用 5,930 / 10,320 LE、308,064 / 423,936 存储位、44 / 46 个 M9K、2 / 46 个 9 位乘法单元、1 / 2 个 PLL。0 错误、0 严重警告、84 条普通警告。SDC 按 50 MHz 输入、PLL 派生时钟、SCCB 分频以及假设最高 100 MHz 的独立 PCLK 检查，内部时序通过。外部输入输出延迟尚未按实板约束，TFT 时钟走非专用输出路径。I/O 电平保留 54 号工程的默认 2.5 V 设置，未逐脚核实板上 VCCIO。更换板卡或屏幕时须检查原理图。

## 复现验证

从本目录执行。Questa 安装路径可通过 `-Questa` 传入。仿真使用随附测试向量，无需下载训练集。

```powershell
.\sim\run.ps1
python tools/render.py
```

- tb_camera 模拟应答，比较 251 次 SCCB 写入并检查 RGB565 高低字节。
- tb_confidence 检查十组负分与并列最高分，覆盖 10.0% 至 100.0% 的显示。
- tb_cnn 取 MNIST 测试集中每类最先出现的样本，检查 100 个原始分数及十组排名、分差、置信度和十进制显示编码。均与定点参考一致，其中一个 3 被模型判成 5。
- tb_tft 模拟 FIFO 注册输出，测试偏移的 7、稳定显示和空白清除。tb_thin 还检查了阴影渐变下触边的两像素细笔画和全部 784 个归一化像素。render.py 用 NumPy 和 Pillow 将输出恢复为上图。以上仿真未覆盖真实 SDRAM 芯片、整板信号质量和镜头成像。

可选的模型验证使用 Python 3.12 和 NumPy。训练数据来自 [Keras MNIST 数据包](https://storage.googleapis.com/tensorflow/tf-keras-datasets/mnist.npz)，脚本会核对 SHA-256。已下载时直接运行两条检查命令即可。

```powershell
New-Item -ItemType Directory -Force .cache | Out-Null
if (!(Test-Path .cache/mnist.npz)) {
    Invoke-WebRequest https://storage.googleapis.com/tensorflow/tf-keras-datasets/mnist.npz -OutFile .cache/mnist.npz
}
python tools/export.py --check
python tools/check_roi.py
```

| 测试 | 10,000 张留出样本的结果 |
|---|---|
| 原始 MNIST 直接输入定点网络 | 9,877 张分类正确，准确率 98.77% |
| 理想白纸，4 倍对齐放大，含取景和分差门槛，假设连续相同帧 | 9,522 张显示正确，154 张显示错误，324 张未显示数字 |

第二项为 Python 模拟，未叠加光学模糊、曝光波动、噪声和纸张纹理。两项都不能代表实机准确率。

重新训练时依次执行 `python tools/train.py` 和 `python tools/export.py`。后者会覆盖权重、偏置和仿真向量。再运行 `python tools/portrait_rom.py` 更新指数表、中文点阵和置信度测试向量，需要 Pillow 和 Windows 微软雅黑字体。最后重新仿真和编译 SOF。


