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

## 專有名詞註解

| 專有名詞 | 意思與本作業的用法 |
|---|---|
| HDMI（高畫質多媒體介面） | 傳送數位影像與聲音的介面。本作業使用它將 FPGA 產生的畫面送到螢幕。 |
| VGA 640 × 480 時序 | 這裡的 VGA 指掃描規格。每列顯示 640 個像素，每幀顯示 480 列，畫面經由 HDMI 輸出。 |
| 幀（Frame）與更新率（Refresh Rate） | 一幀就是一張完整畫面。約 60 Hz 表示每秒更新約 60 張畫面，平均每張約 16.7 ms。 |
| 水平與垂直同步（HSYNC / VSYNC） | 水平同步標記每列的掃描節奏，垂直同步標記每幀的掃描節奏，讓接收端能對齊畫面。 |
| 垂直空白期間（Vertical Blanking Interval） | 上一幀最後一列顯示完，到下一幀第一列開始前的空檔。此時一次更新球的位置與比分，可避免同一張畫面的上下部分顯示不同的遊戲狀態。 |
| YCbCr 4:2:2（色度次取樣） | Y 表示亮度資訊，Cb、Cr 分別表示藍色差與紅色差。水平相鄰的兩個像素各有自己的 Y，共用一組 Cb 和 Cr。 |
| ADV7511 與初始化 | ADV7511 是板上的 HDMI 發射晶片。按 BTNU 會重新寫入它的顯示設定，遊戲仍繼續計分。 |
| 頂層模組（Top） | 負責連接各子電路。HW5 沿用名稱 HW4_HDMI_TOP，把 HW4 的遊戲狀態交給影像電路繪製球場和比分。 |
| 動態加速與回擊時限 | 啟用 SW0 後，成功回擊會縮短球移動一格的時間。球到拍子後的回擊時限仍為 300 ms。 |
| Testbench（測試平台） | 在模擬中產生時脈、按鍵等輸入，觀察待測電路的輸出是否符合預期。 |
| 行為模擬（Behavioral Simulation） | 在電腦上用測試平台檢查程式描述的電路行為。實作後的時序檢查另行確認訊號能否及時到達。 |
| 時序檢查（Timing Analysis） | 依實作後的元件與布線延遲，檢查資料能否配合指定時脈，在規定時間內到達並保持穩定。 |
| Tcl Console（指令主控台） | Vivado 中執行 Tcl 指令的視窗。用 `source` 讀取腳本，就能依序執行建立專案等步驟。 |
| Vivado 專案檔（`.xpr`） | 記錄專案設定與原始檔位置。開啟它可以編輯設計，上板時則選用 `.bit` 檔。 |
| USB-JTAG | 電腦透過 USB 連到板上的 JTAG 介面，讓 Vivado 的 Hardware Manager 能找到晶片並載入上板檔。 |
| Bitstream（位元流，`.bit`） | 記錄 FPGA 邏輯與連線設定的檔案。把它載入板上的 FPGA，就是這裡所說的「上板」。 |
