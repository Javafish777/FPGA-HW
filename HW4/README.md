# HW4 雙人 LED 乒乓球

以 [VHDL](https://zh.wikipedia.org/zh-tw/VHDL) 在 EGO-XZ7 開發板上實作雙人乒乓球。八顆 [LED](https://zh.wikipedia.org/zh-tw/發光二極管) 顯示球的位置與得分，兩位玩家各用一顆按鍵發球和回擊。專案使用 [Vivado](https://en.wikipedia.org/wiki/Vivado) 2026.1，目標晶片為 `xc7z020clg484-1`。

[下載完整 Vivado 專案與上板檔](https://github.com/Javafish777/FPGA-HW/releases/tag/hw4-v3)

## Demo

[觀看 EGO-XZ7 雙人 LED 乒乓球實機展示（YouTube）](https://youtu.be/JarNBwVU7fg)

## 遊戲操作

| 按鍵／開關 | 選單 | 比賽中 |
|---|---|---|
| BTNL | 切換難度 | 左方發球或回擊 |
| BTNR | 切換初速 | 右方發球或回擊 |
| BTNC | 開始比賽 | 回到選單，保留難度與初速 |
| SW0 | 開關動態加速 | 開啟時，成功回擊會讓球速加快 |

1. 按 **BTNC** 開始。右端 **LD0** 亮起後，右方按 **BTNR** 發第一球。
2. 球到左端 **LD7** 時按 **BTNL** 回擊。球到右端 **LD0** 時按 **BTNR** 回擊。放開按鍵後才能揮下一拍。
3. 接球方提早揮拍，或球到端點後 300 ms 內沒有回擊，對手得一分。LED 顯示得分方的分數，接著由**這一球的得分方**發球。
4. 先拿五分的人獲勝，勝方四顆 LED 持續閃爍。按 **BTNC** 回選單，再按一次開新局。

難度為 EASY／NORMAL／HARD，使用預設初速時每格分別為 500／350／200 ms。選擇 SLOW 會增加 150 ms，FAST 會減少 50 ms。開啟 SW0 時，每次成功回擊將每格時間縮短 25 ms，最低為 100 ms。

## 檔案

| 檔案 | 用途 |
|---|---|
| [`src/HW4_V3.vhd`](src/HW4_V3.vhd) | 主程式，處理球的位置、發球、計分與 LED 顯示 |
| [`src/button_debounce.vhd`](src/button_debounce.vhd) | 按鍵[兩級同步](https://en.wikipedia.org/wiki/Metastability_%28electronics%29)及 20 ms [消抖](https://en.wikipedia.org/wiki/Switch#Contact_bounce) |
| [`sim/HW4_tb_V3.vhd`](sim/HW4_tb_V3.vhd) | 模擬左右發球與回擊、得分、加速和勝利 |
| [`constraints/HW4_EGO_XZ7_V3.xdc`](constraints/HW4_EGO_XZ7_V3.xdc) | EGO-XZ7 [時脈](https://en.wikipedia.org/wiki/Clock_signal)、按鍵、開關與 LED 腳位 |
| [`scripts/create_project.tcl`](scripts/create_project.tcl) | 建立 Vivado 專案並設定主模組與模擬模組 |

## 在 Vivado 開啟

- 下載 Release 的 **HW4_LED_PING_PONG_V3_Fixed.zip**，解壓縮後開啟 `vivado_project/HW4_LED_PING_PONG_PRO_V3.xpr`。
- 從 [Git](https://zh.wikipedia.org/zh-tw/Git) 倉庫重建時，在倉庫根目錄開啟 Vivado [Tcl](https://zh.wikipedia.org/zh-tw/Tcl) Console，執行下方指令。建立後，主模組為 `HW4_V3`，模擬模組為 `HW4_tb_V3`。

```tcl
source HW4/scripts/create_project.tcl
```

在 **Flow Navigator → Run Simulation → Run Behavioral Simulation** 執行模擬。全部[斷言](https://en.wikipedia.org/wiki/Assertion_%28software_development%29)通過時，Tcl Console 會顯示 `HW4 simulation passed`。

## 上板

用 USB-[JTAG](https://zh.wikipedia.org/zh-tw/JTAG) 連接 EGO-XZ7，在 Vivado 的 **Hardware Manager → Open Target → Auto Connect → Program Device** 選擇 Release 提供的 `HW4_V3.bit`。修改 VHDL 後，可以透過 **Generate [Bitstream](https://en.wikipedia.org/wiki/Bitstream)** 產生新版上板檔。

Vivado 2026.1 [行為模擬](https://en.wikipedia.org/wiki/Logic_simulation)、[合成](https://zh.wikipedia.org/zh-tw/逻辑综合)、實作與 100 MHz [時序檢查](https://en.wikipedia.org/wiki/Static_timing_analysis)均已通過。實體板卡試玩待完成。
