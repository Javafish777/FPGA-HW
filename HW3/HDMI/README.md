# HW3：EGO-XZ7 HDMI RGB 色塊顯示（V8）

## 用途

以 EGO-XZ7 V1.2 FPGA 開發板搭配板載 ADV7511 HDMI 發射器，將 FPGA 產生的測試圖案輸出至 HDMI 螢幕。本作業以 RGB 色彩區塊作為顯示測試，預設為黑色背景與紅、綠、藍三色直向色塊，並以按鈕切換顯示模式。影像由 FPGA 內部產生，不需外接 VGA 轉接器。

- 目標板：e-elements EGO-XZ7 V1.2
- FPGA：Xilinx Zynq-7000，`xc7z020clg484-1`
- 輸入時脈：100 MHz PL clock
- HDMI 發射器：ADV7511
- 頂層模組：`HW3_HDMI_TOP`
- 測試平台：`HW3_HDMI_TOP_tb`（VHDL）

## 顯示規格

影像採用 640 × 480 有效解析度，水平與垂直掃描時序如下：

| 項目 | 數值 |
|---|---:|
| 水平有效像素 | 640 |
| 水平總像素 | 800 |
| 水平前肩／同步／後肩 | 16 / 96 / 48 |
| 垂直有效行數 | 480 |
| 垂直總行數 | 525 |
| 垂直前肩／同步／後肩 | 10 / 2 / 33 |
| Pixel Clock | 約 25.1553 MHz |
| HSYNC／VSYNC | 低電位有效 |
| ADV7511 輸入格式 | 24-bit YCbCr 4:2:2，Style 2 |

影像時序由水平計數器與垂直計數器共同產生。水平計數器到達每行總像素數後歸零，並使垂直計數器加一；垂直計數器到達總行數後也歸零，完成一個畫面週期。

## 顯示模式

本設計的色彩資料由 `pixel_rgb` 函數依目前像素座標決定。V8 的三色模式以紅、綠、藍為基本色彩；六色模式則在三色模式基礎上增加橙、黃、青等色彩區段。按鈕用於切換顯示模式。

| 模式 | 顯示內容 |
|---|---|
| 三色模式 | 紅、綠、藍三色區塊 |
| 六色模式 | 紅、橙、黃、綠、青、藍六色區塊 |

> 注意：目前本次檢視到的 GitHub `HW3/HDMI/src/HW3_HDMI_TOP.vhd` 是三色版程式，沒有六色切換的按鈕邏輯。V8 六色模式的實際邊界、按鈕腳位與去彈跳規格，應以你最終 V8 原始碼為準，不能直接用此三色版程式宣稱已具備六色功能。

## 架構

本設計主要分成像素時脈產生、影像掃描計數、色彩產生、色彩格式轉換與 ADV7511 初始化等部分。資料流程如下：

`100 MHz PL Clock → MMCM → Pixel Clock → H/V Counter → RGB Pattern → YCbCr 4:2:2 → ADV7511 → HDMI Monitor`

| 模組／區段 | 功能 |
|---|---|
| Pixel Clock Generator | 實際硬體模式使用 MMCM，將 100 MHz 系統時脈轉成約 25.1553 MHz 像素時脈；Testbench 模式使用簡化除頻時脈 |
| Horizontal Counter | 產生水平像素位置，範圍為 0～799 |
| Vertical Counter | 每完成一條掃描線後更新，範圍為 0～524 |
| Sync Generator | 依水平與垂直計數值產生低有效 HSYNC、VSYNC |
| RGB Pattern Generator | 依像素座標決定背景或色塊顏色 |
| RGB to YCbCr | 將 RGB888 轉換為 YCbCr 資料，供 ADV7511 使用 |
| 4:2:2 Chroma Processing | 以相鄰兩個像素的色度平均值組成 4:2:2 色彩資料 |
| ADV7511 I2C Initializer | 以 I2C 寫入 ADV7511 暫存器，完成 HDMI 發射器初始化 |
| LED Status | LED0 顯示初始化完成，LED1 顯示 I2C 初始化錯誤 |

### 色彩格式轉換

FPGA 內部先以 RGB888 表示像素色彩，再轉換成 ADV7511 使用的 YCbCr 4:2:2 格式。轉換採 BT.601 limited-range 係數，並將 8-bit 色彩分量擴展為 12-bit。4:2:2 格式中，相鄰兩個像素共用色度資訊，因此程式會對相鄰像素的 Cb 或 Cr 進行平均。

## 控制介面與狀態指示

| Port | 方向 | 說明 |
|---|---|---|
| `CLK_100M` | in | 板上 100 MHz PL clock |
| `BTNC` | in | 高電位有效重置，重置影像時序與初始化流程 |
| `HDMI_D[23:0]` | out | ADV7511 24-bit 平行影像資料 |
| `HDMI_HSYNC` | out | 水平同步訊號，低有效 |
| `HDMI_VSYNC` | out | 垂直同步訊號，低有效 |
| `HDMI_CLK` | out | HDMI 像素時脈 |
| `HDMI_SCL` | inout | ADV7511 I2C 時脈，Open-Drain |
| `HDMI_SDA` | inout | ADV7511 I2C 資料，Open-Drain |
| `HDMI_INT` | in | ADV7511 中斷輸入，目前固定顯示模式未使用 |
| `LED0` | out | ADV7511 初始化完成指示 |
| `LED1` | out | I2C 初始化錯誤指示 |

## ADV7511 初始化

ADV7511 透過 I2C 進行初始化。FPGA 的 I2C 輸出採 Open-Drain 方式，只主動拉低訊號或釋放訊號，不主動輸出高電位，需使用板上的上拉電阻。

初始化流程先等待電源穩定，再送出 START、裝置位址、暫存器位址與資料，並在每個傳輸階段檢查 ACK。程式先使用 7-bit 位址 0x39；若第一次位址傳輸未收到 ACK，會再嘗試 0x3D。初始化完成後 LED0 亮起；若 I2C 初始化失敗則 LED1 亮起。實際位址仍需依開發板的 PD／AD Strap 設定確認。

## 檔案

| 路徑 | 內容 |
|---|---|
| `README.md` | 專案說明、設計規格、模組與操作方式 |
| `src/HW3_HDMI_TOP.vhd` | HDMI 顯示頂層、時序產生、色彩圖案與 YCbCr 資料輸出 |
| `src/ADV7511_INIT.vhd` | ADV7511 I2C 初始化控制 |
| `sim/HW3_HDMI_TOP_tb.vhd` | HDMI 時序與資料匯流排測試平台 |
| `constraints/EGO_XZ7_HDMI.xdc` | EGO-XZ7 時脈、按鈕、HDMI、I2C 與 LED 腳位限制 |
| `scripts/create_project.tcl` | 建立 Vivado 專案並加入 HDL、Testbench 及 XDC |
| `docs/REPORT.md` | 專題設計報告 |

## 驗證與目前進度

- [x] HDMI 影像時序架構：640 × 480，有效區與總掃描尺寸已寫入 RTL。
- [x] RGB 色彩產生與 YCbCr 4:2:2 格式轉換程式。
- [x] ADV7511 I2C 初始化狀態機。
- [x] EGO-XZ7 專用 XDC 腳位限制檔。
- [x] 提供 Testbench 與 Vivado 專案建立腳本。
- [ ] 以 Vivado 2026.1 實際執行完整模擬並確認所有測試項目。
- [ ] 完成 Synthesis、Implementation 與 Bitstream 產生。
- [ ] 在 EGO-XZ7 V1.2 接上 HDMI 螢幕進行實體顯示測試。
- [ ] 將最終 V8 六色切換版 RTL、按鈕控制與去彈跳程式納入此目錄並逐項核對。

目前讀到的 Testbench 會產生 100 MHz 測試時脈、解除重置後等待 3 ms，並檢查 HSYNC、VSYNC、HDMI_CLK 及 HDMI_D 是否為有效 0／1 邏輯值。這些檢查不等同於已證明畫面顏色正確，也不等同於 ADV7511 I2C 與實體螢幕已成功運作。本報告不宣稱未實際執行的模擬、綜合、實作或硬體測試已通過。

## 使用方式

在 Vivado 2026.1 Tcl Console，從 Git Repository 根目錄執行：

```tcl
source HW3/HDMI/scripts/create_project.tcl
```

確認 Synthesis Top 為 `HW3_HDMI_TOP`，Simulation Top 為 `HW3_HDMI_TOP_tb`，器件為 `xc7z020clg484-1`。實際硬體模式使用 MMCM 像素時脈；Testbench 以 `G_SIMULATION => true` 使用模擬時脈。

## 硬體注意事項

XDC 將 HDMI 訊號與 LED 設為 LVCMOS33；BTNC（P16）設定為 LVCMOS25，假設 EGO-XZ7 V1.2 的 JP1 VADJ 維持預設 2.5 V。若板上 JP1 設定不同，必須依實際 Bank 電壓調整 IOSTANDARD。下載 Bitstream 前，請確認板卡版本、腳位、Bank 電壓、HDMI 線材、螢幕輸入來源與 ADV7511 I2C ACK 狀態。
