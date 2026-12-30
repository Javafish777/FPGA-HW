# FPGA 作業整理專案（FPGA-HW）

這個倉庫用來整理 FPGA 課程的 HW1～HW6 程式、模擬檔與硬體腳位設定。主要開發環境為 **Vivado 2026.1**，目標板卡為 **EGO-XZ7 V1.2（XC7Z020-CLG484-1）**。

## 作業總覽

| 作業 | 主題 | 目前整理狀態 |
|---|---|---|
| HW1 | FPGA 第一題 | 原始 VHDL 尚未找回，已建立說明與待補資料夾 |
| [HW2](HW2/) | PWM 呼吸燈與三種 LED 燈效 | 優化 1 kHz PWM 與按鍵消抖、修正腳位，附生成的架構圖與燈效示意 |
| [HW3](HW3/HDMI/) | HDMI 影像輸出與三色／六色色條 | HDMI V9 原始碼、測試平台、Vivado 腳本、生成的架構圖與畫面示意 |
| [HW4](HW4/) | 雙人 LED 乒乓球 | 已整理 VHDL、Testbench、XDC 與 Vivado 腳本，附完整專案 ZIP 和上板檔 |
| [HW5](HW5/) | 雙人乒乓球與 HDMI 顯示 | 640×480 VGA 時序、板上 LED、比分與發球提示，附完整 Vivado 專案 |
| [HW6](HW6/) | 雙板 HDMI 乒乓球與 RGB 三球獨立計分 | 720p60、單線 UART、共用燒錄檔、調速與五分制，[下載完整專案](HW6/downloads/HW6.zip) |

## 資料夾結構

```text
FPGA-HW/
├── README.md
├── .gitignore
├── HW1/
│   └── README.md
├── HW2/
│   ├── src/HW2.vhd
│   ├── sim/HW2_tb.vhd
│   ├── constraints/HW2.xdc
│   ├── scripts/
│   ├── docs/images/
│   └── README.md
├── HW3/
│   └── HDMI/
│       ├── src/HW3_HDMI_TOP.vhd
│       ├── src/ADV7511_INIT.vhd
│       ├── sim/HW3_HDMI_TOP_tb.vhd
│       ├── constraints/EGO_XZ7_HDMI.xdc
│       ├── scripts/
│       ├── docs/images/
│       └── README.md
├── HW4/
│   ├── src/
│   ├── sim/HW4_tb_V3.vhd
│   ├── constraints/HW4_EGO_XZ7_V3.xdc
│   ├── scripts/create_project.tcl
│   └── README.md
├── HW5/
│   ├── src/
│   ├── sim/
│   ├── constraints/
│   ├── scripts/
│   ├── docs/
│   ├── downloads/HW5.zip
│   └── README.md
└── HW6/
    ├── rtl/
    ├── sim/tb_pong.sv
    ├── constraints/ego_xz7.xdc
    ├── scripts/
    ├── downloads/HW6.zip
    └── README.md
```

## 各作業在做什麼？

### HW1：第一題

目前找回的歷史資料中，HW1 資料夾沒有可用的 VHDL 程式，原本的 FPGA 程式尚未成功還原。因此這裡先保留資料夾與說明文件，等找到原始檔後再補上，不會拿其他課程的程式代替。

### HW2：PWM 呼吸燈與多種 LED 效果

以 1 kHz PWM 控制 EGO-XZ7 的 LED0，提供呼吸、閃爍、漸亮常亮三種燈效，以及三段速度和暫停／繼續。 [作業說明、架構圖與燈效示意](HW2/)

[觀看 HW2 實機 Demo 影片（YouTube Shorts）](https://youtube.com/shorts/Kc0FocZUUUo?feature=share)

### HW3：影像輸出

HW3 HDMI V9 透過 EGO-XZ7 板載 ADV7511 輸出 640 × 480 的全高直向色條。預設顯示紅、綠、藍三色，按 BTNU 可切換六色，色條邊界以線性插值平滑過渡。 [設計說明、架構圖與畫面示意](HW3/HDMI/)

[觀看 HW3 實機 Demo 影片（YouTube）](https://youtu.be/oaAjtu6Z2sU)

### HW4 雙人 LED 乒乓球

用八顆 LED 顯示球的位置，兩位玩家分別按 BTNL 和 BTNR 回擊。上一球的得分方發球，先得五分的人獲勝。 [玩法與專案說明](HW4/)

[觀看 HW4 實機 Demo 影片（YouTube）](https://youtu.be/JarNBwVU7fg)

### HW5 雙人乒乓球與 HDMI 顯示

沿用 HW4 的發球、回擊與計分規則，在 640×480 的 HDMI 畫面顯示球場、比分和發球方。 [玩法與完整 Vivado 專案](HW5/)

[觀看 HW5 實機 Demo 影片（YouTube）](https://youtu.be/2mpb7GrwT60)

### HW6 雙板 HDMI 乒乓球

兩塊 EGO-XZ7 使用同一份燒錄檔，以 SW0 選擇玩家。兩板透過一條雙向 UART 訊號線和共地線同步比賽，各自透過 I²C 設定 HDMI 晶片。SW1～SW4 控制速度及球數，紅、綠、藍三球各自計分，先到 5 分獲勝。

[接線、操作與架構圖](HW6/) · [完整 Vivado 專案與燒錄檔](HW6/downloads/HW6.zip)

[觀看 HW6 實機 Demo 影片（YouTube）](https://youtu.be/XmQ8WErpIrI)

## 使用方式

1. 使用 Vivado 2026.1 開啟對應作業的專案，或在 Vivado Tcl Console 執行該作業資料夾內的 `scripts/create_project.tcl`（HW6 使用 `scripts/create_projects.tcl`）。
2. 確認專案中的 Top Module、Simulation Top 與 XDC 檔案均指向正確版本。
3. 先執行模擬，再執行 Synthesis、Implementation；需要實體板卡時才產生 Bitstream。
4. 燒錄前務必確認 EGO-XZ7 板卡版本、JP1／VADJ 電壓與 XDC 腳位設定。

## 開啟 Vivado 專案的 Tcl 指令

在倉庫根目錄下執行：

```tcl
source HW2/scripts/create_project.tcl
```

HW3 HDMI：

```tcl
source HW3/HDMI/scripts/create_project.tcl
```

HW4 乒乓球可用以下指令建立專案。

```tcl
source HW4/scripts/create_project.tcl
```

HW5 乒乓球 HDMI 版可用以下指令建立專案。

```tcl
source HW5/scripts/create_project.tcl
```

HW6 雙板版可用以下指令建立並開啟專案。

```tcl
source HW6/scripts/create_projects.tcl
open_project HW6/build/vivado/HW6.xpr
```

## 還原與測試狀態

- HW2 已優化 PWM 與按鍵消抖、修正 EGO-XZ7 腳位並通過行為模擬。HW3 的 V9 原始邏輯沿用自先前保存的專案。
- HW1 的 FPGA 原始程式目前尚未找回。另有一份 VLSI／Virtuoso／HSPICE 的 HW1 報告，但它不是這個 FPGA 專案的程式，因此沒有混放。
- HW4 已通過 Vivado 2026.1 行為模擬、合成、實作與 100 MHz 時序檢查，實體板卡測試待完成。
- HW6 已通過 Icarus Verilog 雙板模擬與 Vivado 2026.1 實作、指定時序檢查，尚待實板驗證。

## GitHub

遠端倉庫：<https://github.com/Javafish777/FPGA-HW>

若要從 Windows 上傳，請使用資料夾中的 `開始上傳.bat`；它會只對該次 PowerShell 程序暫時使用執行原則 Bypass，不會永久修改系統的 PowerShell 安全設定。也可以參考 `UPLOAD_TO_GITHUB.ps1`。
