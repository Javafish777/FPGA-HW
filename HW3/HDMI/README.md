# HW3｜HDMI 三色／六色色條（V9）

在 EGO-XZ7 V1.2 上以 VHDL 產生 640 × 480 的全高直向色條，透過板載 ADV7511 輸出至 HDMI 螢幕。上電或按下 `BTNC` 後顯示紅、綠、藍三色，按 `BTNU` 在三色與六色之間切換。

## Demo

[觀看 HW3 HDMI 色條實機展示（YouTube）](https://youtu.be/oaAjtu6Z2sU)

![三色模式依序顯示紅綠藍，六色模式依序顯示紅橙黃綠青藍](docs/images/hdmi-color-bars.png)

*圖一　以 ImageGen 生成的預期畫面示意。左為三色模式，右為六色模式。*

## 系統架構

![100 MHz 時脈經 MMCM 驅動掃描計數器，色條查表與插值後打包為 YCbCr 4:2:2，由 ADV7511 送至螢幕。BTNU 控制色條模式，I2C 初始化 ADV7511。](docs/images/hdmi-architecture.png)

*圖二　以 ImageGen 生成的 V9 架構圖。上排為影像路徑，下方分別為按鍵控制和 I²C 初始化。*

| 功能 | 實作 |
|---|---|
| 像素時脈與掃描 | 板上 100 MHz 時脈經 MMCM／BUFG 產生約 25.1553 MHz 的像素時脈。水平、垂直計數器在像素時脈下降緣更新，輸出低電位有效的 `HSYNC` 和 `VSYNC`。像素時脈、同步訊號與平行影像資料一同送至 ADV7511。 |
| 色條查表與插值 | `base_bar_ycbcr` 依水平座標與顯示模式查出 BT.709 limited-range 的 Y、Cb、Cr。`bar_ycbcr` 在每個交界左右各 24 像素做線性插值，共 48 像素跨度、49 個取樣位置。 |
| YCbCr 4:2:2 Style 1 | `HDMI_D[23:16]` 在偶數像素傳送一對像素的平均 Cb，奇數像素傳送平均 Cr。`HDMI_D[15:8]` 傳送目前像素的 Y，`HDMI_D[7:0]` 固定為 0。 |
| ADV7511 | `ADV7511_INIT` 以開汲極 I²C 寫入初始化暫存器，先試 7-bit 位址 `0x39`，首次位址 NACK 時改試 `0x3D`。ADV7511 依同步訊號產生 DE，將 YCbCr 轉為 RGB，再輸出 HDMI。 |
| 模式切換 | `BTNU` 經雙暫存器同步和 20 ms 消抖後翻轉模式。長按一次只切換一次。 |

## 影像規格

| 掃描方向 | 有效 | 前肩 | 同步 | 後肩 | 總計 |
|---|---:|---:|---:|---:|---:|
| 水平（像素） | 640 | 16 | 96 | 48 | 800 |
| 垂直（掃描線） | 480 | 10 | 2 | 33 | 525 |

硬體像素時脈約為 25.1553 MHz，每秒約 59.89 幀。模擬模式以 100 MHz 除以 4 產生 25 MHz 像素時脈。

| 模式 | 基準色條的 X 座標（從 0 開始） |
|---|---|
| 三色 | 紅 0–212、綠 213–426、藍 427–639 |
| 六色 | 紅 0–105、橙 106–212、黃 213–319、綠 320–426、青 427–532、藍 533–639 |

## 建立與操作

Release 提供完整專案 ZIP 與可單獨下載的 `HW3_HDMI_TOP.bit`。解壓縮後可直接開啟 `HW3/HDMI/vivado_project/HW3_HDMI_EGO_XZ7_RGB_BARS_V9.xpr`。 [下載 HW3 HDMI V9](https://github.com/Javafish777/FPGA-HW/releases/tag/hw3-hdmi-v9)

若從倉庫建立專案，使用 Vivado 2026.1，在倉庫根目錄的 Tcl Console 執行下列指令。目標器件為 `xc7z020clg484-1`，Synthesis Top 為 `HW3_HDMI_TOP`。

```tcl
source HW3/HDMI/scripts/create_project.tcl
```

行為模擬的頂層是 `HW3_HDMI_TOP_tb`。啟動 Behavioral Simulation 後執行 `run all`，測試完成會自行停止。

也可以在倉庫根目錄以 Vivado 批次模式完成合成、實作與 bitstream 產生。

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

腳位限制依 EGO-XZ7 V1.2 設定。下載 bitstream 前確認 JP1／VADJ 符合 XDC 中按鍵腳位的 `LVCMOS25` 設定，並將螢幕切換至對應的 HDMI 輸入。

## 驗證

- Vivado 2026.1 行為模擬已通過。測試涵蓋 HSYNC／VSYNC 脈寬與週期、三色／六色模式切換、短脈衝過濾、長按防連續切換、偶數／奇數像素的 Style 1 資料排列，以及 I²C 無 ACK 時的錯誤指示。
- Release 使用本機 V9 專案以 Vivado 2026.1 建置的 bitstream。該次布線報告中的 WNS 為 +4.529 ns，已設定的時序約束皆通過。
- EGO-XZ7 接 HDMI 螢幕的實體驗證待完成。兩張圖片均為生成示意圖。

## 專案檔案

| 路徑 | 內容 |
|---|---|
| [src/HW3_HDMI_TOP.vhd](src/HW3_HDMI_TOP.vhd) | HDMI 頂層、掃描時序、色條與按鍵處理 |
| [src/ADV7511_INIT.vhd](src/ADV7511_INIT.vhd) | ADV7511 I²C 初始化 |
| [sim/HW3_HDMI_TOP_tb.vhd](sim/HW3_HDMI_TOP_tb.vhd) | HDL 測試平台 |
| [constraints/EGO_XZ7_HDMI.xdc](constraints/EGO_XZ7_HDMI.xdc) | EGO-XZ7 腳位與時脈限制 |
| [scripts/](scripts/) | Vivado 專案建立及 bitstream 建置腳本 |
| [docs/images/](docs/images/) | 生成的架構圖和顯示示意圖 |

## 專有名詞註解

| 專有名詞 | 意思與本作業的用法 |
|---|---|
| HDMI（高畫質多媒體介面） | 傳送數位影像與聲音的介面。本作業使用它將 FPGA 產生的畫面送到螢幕。 |
| ADV7511 | 板上的 HDMI 發射晶片。它接收 FPGA 的像素資料與同步訊號，完成色彩轉換後輸出 HDMI。 |
| 像素時脈（Pixel Clock） | 決定每秒掃描多少個像素位置，包含空白區。約 25.1553 MHz 除以每幀的 800 × 525 個位置，得到每秒約 59.89 幀。 |
| MMCM / BUFG | MMCM 是混合模式時脈管理器，負責把 100 MHz 調成所需頻率。BUFG 是全域時脈緩衝器，負責把時脈送往晶片各區。 |
| 下降緣與低電位有效 | 下降緣指訊號從 1 變成 0 的瞬間。低電位有效表示訊號維持在 0 時，對應功能正在作用。 |
| HSYNC / VSYNC | 水平同步脈衝標記每一列的掃描節奏，垂直同步脈衝標記每一幀的掃描節奏。 |
| 前肩與後肩（Front Porch / Back Porch） | 有效影像結束到同步脈衝開始之間稱為前肩。同步脈衝結束到下一段有效影像開始之間稱為後肩。 |
| DE（Data Enable） | 指出哪些時段的資料屬於可見畫面。本設計由 ADV7511 根據同步訊號產生 DE。 |
| RGB / BT.709 limited-range | RGB 以紅、綠、藍三種分量表示顏色。這裡依 BT.709 的色彩轉換規則，用有限數值範圍表示 YCbCr 色條資料。 |
| YCbCr 4:2:2（色度次取樣） | Y 表示亮度資訊，Cb、Cr 分別表示藍色差與紅色差。水平相鄰的兩個像素各有自己的 Y，共用一組 Cb 和 Cr。 |
| Style 1 | 本設計送進 ADV7511 的資料排列方式。每個像素都送 Y，偶數位置搭配 Cb，奇數位置搭配 Cr。 |
| 線性插值（Linear Interpolation） | 依像素與兩端的距離混合兩種顏色。交界正中央各取一半，越靠近某一側，該側顏色的比例越高。 |
| I²C（雙線式序列匯流排） | 用時脈線 SCL 和資料線 SDA 傳送設定。FPGA 透過它寫入 ADV7511 的控制暫存器。 |
| 開汲極（Open Drain） | 裝置只主動拉低線路或放開線路。所有裝置都放開時，由上拉電阻把線路拉高。 |
| ACK / NACK | ACK 表示接收端已應答，NACK 表示未應答。這裡若首次送出位址 0x39 未獲應答，就改試 0x3D。 |
| JP1 / VADJ / LVCMOS25 | JP1 是板上的跳線，VADJ 是可調電源電壓，LVCMOS25 則是對應 2.5 V 的數位輸入輸出標準。 |
| 頂層模組（Top） | 整合各子電路並連接外部腳位的最上層設計。模擬時通常另選測試平台作為頂層。 |
| XDC（Xilinx Design Constraints） | 限制檔，用來指定訊號對應的實體腳位、電氣標準與時脈週期等條件。 |
| Tcl Console（指令主控台） | Vivado 中執行 Tcl 指令的視窗。用 `source` 讀取腳本，就能依序執行建立專案等步驟。 |
| 行為模擬（Behavioral Simulation） | 在電腦上用測試平台檢查程式描述的電路行為。實作後的時序檢查另行確認訊號能否及時到達。 |
| 合成與實作（Synthesis / Implementation） | 合成將硬體描述轉成邏輯電路，實作再決定這些元件放在晶片的哪裡、彼此如何布線。 |
| WNS（Worst Negative Slack） | 時序報告中最小的建立時間裕量。正值表示受檢路徑中最緊的一條仍有時間餘裕，負值表示有路徑超時。 |
| Bitstream（位元流，`.bit`） | 記錄 FPGA 邏輯與連線設定的檔案。把它載入板上的 FPGA，就是這裡所說的「上板」。 |
