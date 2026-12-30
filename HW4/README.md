# HW4 雙人 LED 乒乓球

以 VHDL 在 EGO-XZ7 開發板上實作雙人乒乓球。八顆 LED 顯示球的位置與得分，兩位玩家各用一顆按鍵發球和回擊。專案使用 Vivado 2026.1，目標晶片為 `xc7z020clg484-1`。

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
| [`src/button_debounce.vhd`](src/button_debounce.vhd) | 按鍵兩級同步及 20 ms 消抖 |
| [`sim/HW4_tb_V3.vhd`](sim/HW4_tb_V3.vhd) | 模擬左右發球與回擊、得分、加速和勝利 |
| [`constraints/HW4_EGO_XZ7_V3.xdc`](constraints/HW4_EGO_XZ7_V3.xdc) | EGO-XZ7 時脈、按鍵、開關與 LED 腳位 |
| [`scripts/create_project.tcl`](scripts/create_project.tcl) | 建立 Vivado 專案並設定主模組與模擬模組 |

## 在 Vivado 開啟

- 下載 Release 的 **HW4_LED_PING_PONG_V3_Fixed.zip**，解壓縮後開啟 `vivado_project/HW4_LED_PING_PONG_PRO_V3.xpr`。
- 從 Git 倉庫重建時，在倉庫根目錄開啟 Vivado Tcl Console，執行下方指令。建立後，主模組為 `HW4_V3`，模擬模組為 `HW4_tb_V3`。

```tcl
source HW4/scripts/create_project.tcl
```

在 **Flow Navigator → Run Simulation → Run Behavioral Simulation** 執行模擬。全部斷言通過時，Tcl Console 會顯示 `HW4 simulation passed`。

## 上板

用 USB-JTAG 連接 EGO-XZ7，在 Vivado 的 **Hardware Manager → Open Target → Auto Connect → Program Device** 選擇 Release 提供的 `HW4_V3.bit`。修改 VHDL 後，可以透過 **Generate Bitstream** 產生新版上板檔。

Vivado 2026.1 行為模擬、合成、實作與 100 MHz 時序檢查均已通過。實體板卡試玩待完成。

## 專有名詞註解

| 專有名詞 | 意思與本作業的用法 |
|---|---|
| LED / LD0～LD7 | LED 是發光二極體，LD0 到 LD7 是板上八顆燈的編號。比賽中亮燈的位置代表球在哪一格，右端是 LD0，左端是 LD7。 |
| FSM（有限狀態機） | 電路依目前狀態與輸入決定下一步。程式把遊戲分成選單（MENU）、發球（SERVE）、來回擊球（PLAY）、得分（POINT）與勝利（VICTORY）。 |
| 每格時間 | 球從一顆 LED 移到下一顆所需的時間。數值越小，球移動得越快。 |
| 動態加速 | 打開 SW0 後，每次成功回擊會把每格時間縮短 25 ms。例如 350 ms 變成 325 ms，最短為 100 ms。 |
| 空揮與回擊時限 | 接球方在球抵達前按鍵算空揮。球抵達後有 300 ms 可以回擊，這段時間和球移動一格的時間分開計算。 |
| 兩級同步（Two-stage Synchronizer） | 讓外部按鍵訊號依序通過兩個暫存器，降低按鍵剛好在時脈邊緣變動時，訊號不穩定而影響後續電路的機率。 |
| 消抖（Debounce） | 確認按鍵訊號穩定 20 ms 才接受狀態改變，避免一次按壓因接點跳動而被誤判為多次揮拍。 |
| VHDL（硬體描述語言） | 用來描述數位電路的行為與連接方式。`.vhd` 是這類原始碼的副檔名。 |
| Testbench（測試平台） | 在模擬中產生時脈、按鍵等輸入，觀察待測電路的輸出是否符合預期。 |
| 斷言（Assertion） | 測試程式中用來自動檢查條件的敘述。條件不成立時，模擬器會依設定回報訊息或停止。 |
| 行為模擬（Behavioral Simulation） | 在電腦上用測試平台檢查程式描述的電路行為。實作後的時序檢查另行確認訊號能否及時到達。 |
| 合成與實作（Synthesis / Implementation） | 合成將硬體描述轉成邏輯電路，實作再決定這些元件放在晶片的哪裡、彼此如何布線。 |
| XDC（Xilinx Design Constraints） | 限制檔，用來指定訊號對應的實體腳位、電氣標準與時脈週期等條件。 |
| Tcl Console（指令主控台） | Vivado 中執行 Tcl 指令的視窗。用 `source` 讀取腳本，就能依序執行建立專案等步驟。 |
| Vivado 專案檔（`.xpr`） | 記錄專案設定與原始檔位置。開啟它可以編輯設計，上板時則選用 `.bit` 檔。 |
| USB-JTAG | 電腦透過 USB 連到板上的 JTAG 介面，讓 Vivado 的 Hardware Manager 能找到晶片並載入上板檔。 |
| Bitstream（位元流，`.bit`） | 記錄 FPGA 邏輯與連線設定的檔案。把它載入板上的 FPGA，就是這裡所說的「上板」。 |
