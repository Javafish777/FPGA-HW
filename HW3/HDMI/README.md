# HW3｜HDMI 三色／六色色條（V9）

在 EGO-XZ7 V1.2 上以 [VHDL](https://zh.wikipedia.org/zh-tw/VHDL) 產生 640 × 480 的全高直向色條，透過板載 ADV7511 輸出至 [HDMI](https://zh.wikipedia.org/zh-tw/HDMI) 螢幕。上電或按下 `BTNC` 後顯示紅、綠、藍三色，按 `BTNU` 在三色與六色之間切換。

## Demo

[觀看 HW3 HDMI 色條實機展示（YouTube）](https://youtu.be/oaAjtu6Z2sU)

![三色模式依序顯示紅綠藍，六色模式依序顯示紅橙黃綠青藍](docs/images/hdmi-color-bars.png)

*圖一　以 ImageGen 生成的預期畫面示意。左為三色模式，右為六色模式。*

## 系統架構

![100 MHz 時脈經 MMCM 驅動掃描計數器，色條查表與插值後打包為 YCbCr 4:2:2，由 ADV7511 送至螢幕。BTNU 控制色條模式，I2C 初始化 ADV7511。](docs/images/hdmi-architecture.png)

*圖二　以 ImageGen 生成的 V9 架構圖。上排為影像路徑，下方分別為按鍵控制和 [I²C](https://zh.wikipedia.org/zh-tw/I²C) 初始化。*

| 功能 | 實作 |
|---|---|
| [像素時脈](https://en.wikipedia.org/wiki/Clock_signal)與掃描 | 板上 100 MHz [時脈](https://en.wikipedia.org/wiki/Clock_signal)經 [MMCM](https://en.wikipedia.org/wiki/Digital_clock_manager)／[BUFG](https://en.wikipedia.org/wiki/Clock_distribution_network) 產生約 25.1553 MHz 的像素時脈。水平、垂直[計數器](https://en.wikipedia.org/wiki/Counter_%28digital%29)在像素時脈下降緣更新，輸出[低電位](https://en.wikipedia.org/wiki/Logic_level)有效的 [`HSYNC`](https://en.wikipedia.org/wiki/Video_Graphics_Array) 和 [`VSYNC`](https://en.wikipedia.org/wiki/Video_Graphics_Array)。像素時脈、同步訊號與平行影像資料一同送至 ADV7511。 |
| 色條查表與插值 | `base_bar_ycbcr` 依水平座標與顯示模式查出 [BT.709](https://en.wikipedia.org/wiki/Rec._709) limited-range 的 Y、Cb、Cr。`bar_ycbcr` 在每個交界左右各 24 [像素](https://zh.wikipedia.org/zh-tw/像素)做[線性插值](https://zh.wikipedia.org/zh-tw/线性插值)，共 48 像素跨度、49 個取樣位置。 |
| [YCbCr](https://zh.wikipedia.org/zh-tw/YCbCr) [4:2:2](https://en.wikipedia.org/wiki/Chroma_subsampling) Style 1 | `HDMI_D[23:16]` 在偶數像素傳送一對像素的平均 Cb，奇數像素傳送平均 Cr。`HDMI_D[15:8]` 傳送目前像素的 Y，`HDMI_D[7:0]` 固定為 0。 |
| ADV7511 | `ADV7511_INIT` 以[開汲極](https://en.wikipedia.org/wiki/Open_collector) I²C 寫入初始化[暫存器](https://zh.wikipedia.org/zh-tw/寄存器)，先試 7-bit 位址 `0x39`，首次位址 [NACK](https://zh.wikipedia.org/zh-tw/I²C) 時改試 `0x3D`。ADV7511 依同步訊號產生 DE，將 YCbCr 轉為 [RGB](https://zh.wikipedia.org/zh-tw/RGB)，再輸出 HDMI。 |
| 模式切換 | `BTNU` 經[雙暫存器同步](https://en.wikipedia.org/wiki/Metastability_%28electronics%29)和 20 ms [消抖](https://en.wikipedia.org/wiki/Switch#Contact_bounce)後翻轉模式。長按一次只切換一次。 |

## 影像規格

| 掃描方向 | 有效 | [前肩](https://en.wikipedia.org/wiki/Horizontal_blanking_interval) | 同步 | [後肩](https://en.wikipedia.org/wiki/Horizontal_blanking_interval) | 總計 |
|---|---:|---:|---:|---:|---:|
| 水平（像素） | 640 | 16 | 96 | 48 | 800 |
| 垂直（掃描線） | 480 | 10 | 2 | 33 | 525 |

硬體像素時脈約為 25.1553 MHz，每秒約 59.89 [幀](https://en.wikipedia.org/wiki/Film_frame)。模擬模式以 100 MHz 除以 4 產生 25 MHz 像素時脈。

| 模式 | 基準色條的 X 座標（從 0 開始） |
|---|---|
| 三色 | 紅 0–212、綠 213–426、藍 427–639 |
| 六色 | 紅 0–105、橙 106–212、黃 213–319、綠 320–426、青 427–532、藍 533–639 |

## 建立與操作

Release 提供完整專案 ZIP 與可單獨下載的 `HW3_HDMI_TOP.bit`。解壓縮後可直接開啟 `HW3/HDMI/vivado_project/HW3_HDMI_EGO_XZ7_RGB_BARS_V9.xpr`。 [下載 HW3 HDMI V9](https://github.com/Javafish777/FPGA-HW/releases/tag/hw3-hdmi-v9)

若從倉庫建立專案，使用 [Vivado](https://en.wikipedia.org/wiki/Vivado) 2026.1，在倉庫根目錄的 [Tcl](https://zh.wikipedia.org/zh-tw/Tcl) Console 執行下列指令。目標器件為 `xc7z020clg484-1`，Synthesis Top 為 `HW3_HDMI_TOP`。

```tcl
source HW3/HDMI/scripts/create_project.tcl
```

[行為模擬](https://en.wikipedia.org/wiki/Logic_simulation)的頂層是 `HW3_HDMI_TOP_tb`。啟動 Behavioral Simulation 後執行 `run all`，測試完成會自行停止。

也可以在倉庫根目錄以 Vivado 批次模式完成[合成](https://zh.wikipedia.org/zh-tw/逻辑综合)、實作與 [bitstream](https://en.wikipedia.org/wiki/Bitstream) 產生。

```powershell
vivado -mode batch -source HW3/HDMI/scripts/build_bitstream.tcl
```

bitstream 位於 `HW3/HDMI/vivado_project/HW3_HDMI_EGO_XZ7_RGB_BARS_V9.runs/impl_1/HW3_HDMI_TOP.bit`。

| 板上介面 | 用途 |
|---|---|
| `BTNC`（P16） | 重置影像時序和初始化，並恢復三色模式。 |
| `BTNU`（T18） | 在三色與六色模式間切換。 |
| `LED0` | ADV7511 暫存器初始化完成。 |
| `LED1` | I²C 初始化錯誤。 |

腳位限制依 EGO-XZ7 V1.2 設定。下載 bitstream 前確認 JP1／VADJ 符合 [XDC](https://en.wikipedia.org/wiki/Vivado) 中按鍵腳位的 [`LVCMOS25`](https://en.wikipedia.org/wiki/LVCMOS) 設定，並將螢幕切換至對應的 HDMI 輸入。

## 驗證

- Vivado 2026.1 行為模擬已通過。測試涵蓋 HSYNC／VSYNC 脈寬與週期、三色／六色模式切換、短脈衝過濾、長按防連續切換、偶數／奇數像素的 Style 1 資料排列，以及 I²C 無 [ACK](https://zh.wikipedia.org/zh-tw/I²C) 時的錯誤指示。
- Release 使用本機 V9 專案以 Vivado 2026.1 建置的 bitstream。該次[布線](https://en.wikipedia.org/wiki/Place_and_route)報告中的 [WNS](https://en.wikipedia.org/wiki/Static_timing_analysis) 為 +4.529 ns，已設定的時序約束皆通過。
- EGO-XZ7 接 HDMI 螢幕的實體驗證待完成。兩張圖片均為生成示意圖。

## 專案檔案

| 路徑 | 內容 |
|---|---|
| [src/HW3_HDMI_TOP.vhd](src/HW3_HDMI_TOP.vhd) | HDMI 頂層、掃描時序、色條與按鍵處理 |
| [src/ADV7511_INIT.vhd](src/ADV7511_INIT.vhd) | ADV7511 I²C 初始化 |
| [sim/HW3_HDMI_TOP_tb.vhd](sim/HW3_HDMI_TOP_tb.vhd) | [HDL](https://zh.wikipedia.org/zh-tw/硬件描述语言) [測試平台](https://en.wikipedia.org/wiki/Test_bench) |
| [constraints/EGO_XZ7_HDMI.xdc](constraints/EGO_XZ7_HDMI.xdc) | EGO-XZ7 腳位與時脈限制 |
| [scripts/](scripts/) | Vivado 專案建立及 bitstream 建置腳本 |
| [docs/images/](docs/images/) | 生成的架構圖和顯示示意圖 |
