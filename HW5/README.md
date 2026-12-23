# HW5 雙人乒乓球與 HDMI 顯示

HW5 將 HW4 的雙人 LED 乒乓球接到 EGO-XZ7 的 HDMI 輸出。板載 ADV7511 使用 **VGA 640×480、約 60 Hz** 時序，讓螢幕顯示球場、球的位置、左右比分和發球方。八顆板上 LED 也會顯示遊戲狀態。

[下載完整 Vivado 專案與上板檔 HW5.zip](https://github.com/Javafish777/FPGA-HW/raw/refs/heads/main/HW5/downloads/HW5.zip)

## Demo

[觀看 HW5 乒乓球 HDMI 實機展示（YouTube）](https://youtu.be/2mpb7GrwT60)

![Vivado 模擬擷取的 HW5 乒乓球畫面](docs/HW5_preview.png)

## 開啟與上板

1. 解壓縮後開啟 `vivado_project/HW5.xpr`。從 GitHub 原始碼重建時，請在倉庫根目錄的 Vivado Tcl Console 執行下方指令。
2. 把螢幕接到 EGO-XZ7 的 **HDMI OUT**，切到對應的 HDMI 輸入，再用 USB-JTAG 連接電腦。
3. 在 Vivado 的 **Hardware Manager → Open Target → Auto Connect → Program Device** 載入解壓縮資料夾內的 `HW5.bit`。上板檔沿用同一份已產生的 HDMI 設計，Vivado 的主模組名稱仍為 `HW4_HDMI_TOP`。

```tcl
source HW5/scripts/create_project.tcl
```

## 玩法

| 控制 | 選單中 | 比賽中 |
|---|---|---|
| BTNL | 切換難度 | 左方發球和回擊 |
| BTNR | 切換初速 | 右方發球和回擊 |
| BTNC | 開局 | 回選單 |
| BTNU | 重新初始化 HDMI | 重新初始化 HDMI，遊戲照常運作 |
| SW0 | 設定動態加速 | 開啟後，成功回擊會讓球加速 |

右方先發。球到自己的拍子時再按鍵回擊。提早揮拍或球到拍子後 300 ms 內沒回擊，對手得一分。**上一球得分的人發下一球，先拿五分的人獲勝。**

## 程式與測試

- `src/HW4_V3.vhd` 是共用的 HW4 遊戲邏輯。`src/HW4_HDMI_TOP.vhd` 將它接到 HDMI 顯示，比分和球的位置在每幀的垂直空白期間更新。
- `src/HW4_HDMI_VIDEO.vhd` 產生 VGA 同步時序與 YCbCr 4:2:2 影像，`src/ADV7511_INIT.vhd` 沿用 HW3 的 HDMI 晶片初始化。
- `sim/HW4_HDMI_TOP_tb.vhd` 測試掃描時序、球的位置、左右比分及得分方的下一次發球。用 Vivado 的 **Run Behavioral Simulation** 執行。
- 目標晶片為 `xc7z020clg484-1`。Vivado 2026.1 行為模擬與實作後時序檢查均通過，實體板卡與螢幕試玩待確認。
