# HW2｜PWM 呼吸燈與三種 LED 燈效

以 [VHDL](https://zh.wikipedia.org/zh-tw/VHDL) 控制 EGO-XZ7 V1.2 的 [LED0](https://zh.wikipedia.org/zh-tw/發光二極管)。板上 100 MHz [時脈](https://en.wikipedia.org/wiki/Clock_signal)產生 1 kHz [PWM](https://zh.wikipedia.org/zh-tw/脈衝寬度調變)，預設有 256 階亮度。上電後從一般速度的呼吸燈開始。

## Demo

[觀看 HW2 PWM 呼吸燈實機展示（YouTube Shorts）](https://youtube.com/shorts/Kc0FocZUUUo?feature=share)

![三種燈效隨時間變化的亮度，從上到下為呼吸、閃爍、漸亮後常亮](docs/images/led-modes.png)

*圖一　以 ImageGen 生成的亮度變化示意。*

## 系統架構

![按鍵經兩級同步及消抖後控制燈效，PWM 依亮度驅動 LED0](docs/images/pwm-architecture.png)

*圖二　以 ImageGen 生成的架構圖。同步器、[消抖](https://en.wikipedia.org/wiki/Switch#Contact_bounce)、燈效控制和 PWM 都使用同一個 100 MHz 系統時脈。*

| 功能 | 實作 |
|---|---|
| 按鍵輸入 | 每顆按鍵先經[兩級同步](https://en.wikipedia.org/wiki/Metastability_%28electronics%29)，再以共用的 1 ms 取樣節拍確認連續 10 次新狀態。按下只觸發一次，放開後才可再觸發。 |
| 燈效控制 | 依模式與速度更新亮度。暫停會凍結目前亮度和燈效進度。 |
| PWM 輸出 | 在每個 PWM 週期開始時鎖存亮度。以[計數器](https://en.wikipedia.org/wiki/Counter_%28digital%29)產生[高電位](https://en.wikipedia.org/wiki/Logic_level)有效的 LED0 訊號，暫停時仍持續輸出 PWM。 |
| 重置 | 中央鍵觸發重置並立即關燈，重置解除同步至系統時脈。 |

## 板上操作

| EGO-XZ7 按鍵 | VHDL 訊號 | 腳位 | 動作 |
|---|---|---|---|
| 上 `BTNU` | `btn(0)` | T18 | 呼吸 → 閃爍 → 漸亮常亮 → 呼吸 |
| 右 `BTNR` | `btn(1)` | R18 | 加快一級 |
| 左 `BTNL` | `btn(2)` | N15 | 放慢一級 |
| 下 `BTND` | `btn(3)` | R16 | 暫停／繼續 |
| 中央 `BTNC` | `reset` | P16 | 重置為呼吸燈與一般速度 |

速度有慢、一般、快三級，呼吸和閃爍的一個週期約為 4、2、1 秒。漸亮模式只走上升段，達到最亮後保持常亮。LED0 使用 T22。

## 優化前後

| 項目 | 原版 | 優化版 |
|---|---|---|
| PWM 週期（100 MHz） | 每個細分時槽取 390 個時脈，合計 99,840 個時脈，約 1001.6 Hz | 256 個時槽分配 100,000 個時脈，達到 1.000 ms（1 kHz） |
| 亮度更新 | 亮度一變就影響比較器 | 每個 PWM 週期只採用一次亮度，避免中途改變同一週期的脈寬 |
| 全暗／全亮 | 0%／255 ÷ 256 ≈ 99.61% | 0%／100%，閃爍模式的全亮段及漸亮完成後可連續維持高電位 |
| 按鍵消抖 | 每 10 ms 取一次樣本 | 每顆鍵各自確認連續 10 次取樣，抑制短脈衝和長按重複觸發 |
| 腳位設定 | 上、右、下、中央的腳位和標示不一致 | 依板卡手冊表 15 修正，左右速度、上下功能與中央重置都對應實際按鍵 |

板卡[跳線](https://en.wikipedia.org/wiki/Jumper_%28computing%29) JP1 維持預設 2.5 V 時，按鍵使用 [`LVCMOS25`](https://en.wikipedia.org/wiki/LVCMOS)。下載前請依板上 JP1 設定核對。 [EGO-XZ7 V1.2 硬體手冊（表 15、表 21）](https://www.scribd.com/document/804631016/EGO-XZ7%E7%A1%AC%E9%AB%94%E6%89%8B%E5%86%8CV1-2)

## Vivado 建置

Release 提供 [Vivado](https://en.wikipedia.org/wiki/Vivado) 專案 ZIP 和可單獨下載的 `HW2.bit`。解壓縮後可開啟 `HW2/build/HW2_EGO_XZ7/HW2_EGO_XZ7.xpr`。 [下載 HW2 優化版](https://github.com/Javafish777/FPGA-HW/releases/tag/hw2-pwm-v2)

若從倉庫建立專案，在 Vivado 2026.1 的 [Tcl](https://zh.wikipedia.org/zh-tw/Tcl) Console 執行下列指令。目標器件為 `xc7z020clg484-1`，[合成](https://zh.wikipedia.org/zh-tw/逻辑综合)頂層為 `HW2`，模擬頂層為 `HW2_tb`。

```tcl
source HW2/scripts/create_project.tcl
```

選擇 **Run Behavioral Simulation** 執行測試。測試通過後會自動結束；如需從命令列建置 [bitstream](https://en.wikipedia.org/wiki/Bitstream)，在倉庫根目錄執行下列指令。

```powershell
vivado -mode batch -source HW2/scripts/build_bitstream.tcl
```

建置完成的上板檔位於 `HW2/build/HW2_EGO_XZ7/HW2_EGO_XZ7.runs/impl_1/HW2.bit`。

## 驗證

- Vivado 2026.1 [行為模擬](https://en.wikipedia.org/wiki/Logic_simulation)已確認預設 1 kHz、短脈衝消抖、長按只觸發一次、暫停[占空比](https://zh.wikipedia.org/zh-tw/占空比)固定、三種燈效和三檔速度。
- Vivado 2026.1 合成與實作通過。100 MHz [布線](https://en.wikipedia.org/wiki/Place_and_route)後 [WNS](https://en.wikipedia.org/wiki/Static_timing_analysis) 為 +3.572 ns，設計使用 141 個 [LUT](https://zh.wikipedia.org/zh-tw/查找表) 與 120 個[暫存器](https://zh.wikipedia.org/zh-tw/寄存器)。
- 實體板卡與 LED0 測試待完成。

| 檔案 | 用途 |
|---|---|
| [src/HW2.vhd](src/HW2.vhd) | 燈效、按鍵、PWM [RTL](https://zh.wikipedia.org/zh-tw/寄存器传输级) |
| [sim/HW2_tb.vhd](sim/HW2_tb.vhd) | 帶[斷言](https://en.wikipedia.org/wiki/Assertion_%28software_development%29)的自動測試 |
| [constraints/HW2.xdc](constraints/HW2.xdc) | EGO-XZ7 時脈、按鍵、LED0 腳位 |
| [scripts/](scripts/) | Vivado 專案與 bitstream 建置腳本 |
| [docs/images/](docs/images/) | 生成的燈效示意及架構圖 |
