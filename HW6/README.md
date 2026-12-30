# HW6｜EGO-XZ7 雙板 HDMI 乒乓球

兩塊 EGO-XZ7 透過單線半雙工 UART 一起玩同一場比賽。A 板控制左側青色球拍，B 板控制右側橘色球拍。每塊板的 HDMI 都輸出 1280×720、60 Hz 的球場和比分。先拿 5 分獲勝。第一局由 A 發球，之後由上一輪最後得分者發球。待發球時，球會跟著該玩家的球拍移動。

**[下載 Vivado 完整專案 HW6.zip](https://github.com/Javafish777/FPGA-HW/raw/refs/heads/main/HW6/downloads/HW6.zip)** · 內含共用的 `HW6.bit` 與 `HW6.xpr`。直接使用 GitHub 原始碼時，請先按下方步驟重建專案。

**驗證狀態**　Vivado 2026.1 合成、實作與指定時序檢查通過。Icarus Verilog 雙板模擬通過，實板對打尚待驗證。

## Demo

[觀看 HW6 雙板 HDMI 乒乓球實機展示（YouTube）](https://youtu.be/XmQ8WErpIrI)

## 快速開始

先將兩板斷電，依[接線表](#接線)連接 JA2，再分別供電。兩板都用 Vivado Hardware Manager → Open Target → Auto Connect → Program Device 載入同一個 **`build/HW6.bit`**。每塊板都要下載一次。兩板各自接 J1 USB-JTAG，若難以辨認目標，可以一次接一條 USB-JTAG。請先依板卡手冊設定 JTAG 模式。

| SW0（F22） | 角色 | 確認燈號 |
| --- | --- | --- |
| 1（ON） | A 左邊，主動送出球場狀態 | LED2 亮 |
| 0（OFF） | B 右邊，回傳按鍵 | LED3 亮 |

只撥其中一板的 SW0 就能讓兩板角色不同。以 LED2、LED3 確認實際方向。若兩板角色相同，無法正常連線。切換角色會重設該板的遊戲和通訊，交換角色後會從新局開始。兩板 LED0 都亮後，按 A 板中央鍵發球。

## 球速與 RGB 多球

兩板共用同一個程式。SW0 選擇玩家，只有 A 板（LED2 亮）的 SW1～SW4 控制整場比賽。交換角色後，設定跟著新的 A 板。

| A 板開關 | OFF | ON |
| --- | --- | --- |
| SW1（G22） | 正常，每幀水平移動 4 格 | 快速，每幀水平移動 6 格 |
| SW2（H22） | 每成功回擊一次，所有在場球的水平速度都加 1，最高每幀 8 格 | 固定在 SW1 選定的速度，清除累積加速 |
| SW3（F21） | 關閉綠球 | 加入綠球 |
| SW4（H19） | 關閉藍球 | 加入藍球 |

SW1、SW2 在對打中可直接切換。每次重新發球都從 SW1 的基準速度開始。想維持舊版的固定球速，請將 SW1、SW2、SW3、SW4 依序設為 OFF、ON、OFF、OFF。

紅球固定啟用。SW3、SW4 在待發球時生效，對打中切換會等下一輪。按一次中央鍵即可依紅、綠、藍順序發出所有啟用的球，相鄰兩球間隔 24 幀（約 0.4 秒）。

| SW3 | SW4 | 本輪發球 |
| --- | --- | --- |
| OFF | OFF | 紅 |
| ON | OFF | 紅、綠 |
| OFF | ON | 紅、藍 |
| ON | ON | 紅、綠、藍 |

每漏接一顆，對手立即得 1 分，該球消失，其他球繼續。全部球都計分後，由最後得分者按中央鍵發下一輪。例如 A 先得兩分、B 最後得一分，這輪雙方各加 2 分和 1 分，下一輪由 B 發球。任何一方達到 5 分就立即結束比賽，不必等剩下的球。如果同一幀有多顆球漏接，依紅、綠、藍順序計算，到 5 分就停止。

## 接線

準備兩塊 EGO-XZ7、各自的電源與 USB-JTAG 線、HDMI 線與螢幕、兩條短杜邦線。

先關閉兩塊板的電源。找到兩板的 **JA2**（Raspberry Pi 相容 40-pin 排針），以板上的 Pin 1 標記確認方向。接線如下。

| A 板 JA2 | B 板 JA2 | 用途 |
| --- | --- | --- |
| Pin 11（GPIO17，FPGA AB10） | Pin 11 | RX/TX（雙向） |
| Pin 14（GND） | Pin 14 | 共地 |

兩板各自供電，僅接表中的兩條線。舊版的 Pin 13 線與外接上拉電阻都可移除。Pin 11 使用 3.3 V GPIO，XDC 已啟用內部上拉。請將兩塊板都更新成 UART 版，並分別接上 HDMI 螢幕。

板型和 HDMI 規格見[瑞宇 EGO_XZ7 產品頁](https://www.e-elements.com.tw/en/products-en/xup-ego/ego_xz7/)。FPGA 腳位取自 [EGO-XZ7 硬體手冊 v1.2](https://www.scribd.com/document/804631016/EGO-XZ7%E7%A1%AC%E9%AB%94%E6%89%8B%E5%86%8CV1-2)表 2、14、15、17，JA2 腳位編號參考 [Raspberry Pi 40-pin 排針圖](https://pip-assets.raspberrypi.com/categories/545-raspberry-pi-4-model-b/documents/RP-008341-DS-1-raspberry-pi-4-model-b-datasheet.pdf#page=10)。上電前以手上板子的絲印、版號和手冊核對排針方向及 3.3 V 腳位。

## NO LINK 排查

請在兩板都載入這一版，新版增加了第三顆球的位置與各球在場狀態，遊戲狀態封包已改變，不能與舊版混用。兩板上電下載後會自行連線。先看板上 LED 編號，再看球場。

| 觀察結果 | 下一步 |
| --- | --- |
| LED2、LED3 | A 應亮 LED2，B 應亮 LED3。兩板亮同一號時，撥動其中一板的 SW0。 |
| A 的 LED4 暗 | A 沒開始發送。先斷電拔掉兩板間的線，重新上電並載入 HW6.bit 並確認 LED2 亮。單獨運作時 A 的 LED4 應亮。 |
| A 的 LED4 亮，B 的 LED5 暗 | B 沒偵測到起始位。斷電檢查 JA2 的 Pin 11 和 Pin 14，確認排針方向，換短線再試。 |
| B 的 LED5 亮，LED4 暗 | B 收到訊號但沒有完成有效回覆。先核對兩板都使用這個版本。 |
| B 的 LED4 亮，A 的 LED5 暗 | B 已嘗試回傳，A 沒偵測到回傳起始位。檢查接頭與共地。 |
| 兩板 LED0 都亮 | 雙向封包驗證成功。依照畫面提示發球。 |

LED4 表示最近 100 ms 有發送，LED5 表示最近 100 ms 偵測到接收起始位。從 Pin 1 這端數，Pin 11 在第 6 排的奇數側，Pin 14 在第 7 排的偶數側。

## 開啟 Vivado 專案

將下載的 HW6.zip 完整解壓到短英文路徑，例如 C:/HW6。保留原始目錄結構，用 Vivado 2026.1 開啟 **`build/vivado/HW6.xpr`**。選擇 Generate Bitstream 可產生 `build/vivado/HW6.runs/impl_1/ego_xz7_pong.bit`，兩板共用。

若從 GitHub 複製整份倉庫，請先進入 HW6 目錄，在已設定 Vivado 環境的終端機執行下列指令。第一行在專案不存在時建立專案，第二行直接從原始碼產生 `build/HW6.bit` 和時序、I/O 報告。晶片型號為 xc7z020clg484-1。

```powershell
vivado.bat -mode batch -nolog -nojournal -source scripts/create_projects.tcl
vivado.bat -mode batch -nolog -nojournal -source scripts/build.tcl
```

## 玩法

| 按鍵或指示 | 動作 |
| --- | --- |
| 兩板 **BTN↑ / BTN↓** | 按住可上下移動自己的球拍 |
| **BTN 中央** | 顯示 `A SERVE` 時只有 A 可發球，顯示 `B SERVE` 時只有 B 可發球。按住不會自動連發。先到 5 分後，勝方按一次歸零，再按一次從自己的球拍發球 |
| A 板 **BTN←** | 手動清空比分並保留原發球權 |
| 兩板 **LED0** | 板間 UART 已連線 |
| 兩板 **LED1** | 偵測到螢幕且 ADV7511 設定已寫入 |

球越過球拍而未接到時，對手加一分。斷線時畫面顯示 `NO LINK`，球在重新連線後接著移動。

## 系統架構

A 板計算碰撞、比分與發球權。B 板回傳自己的按鍵，依照 A 板送來的狀態畫出同一場比賽。兩板各自產生 HDMI 畫面，因此傳輸線只需傳送座標與遊戲狀態。

```mermaid
flowchart LR
    KA["A 板按鍵與 SW1～SW4"] --> A["A 板遊戲運算"]
    KB["B 板按鍵"] --> B["B 板接收狀態"]
    A -->|"UART 遊戲狀態"| B
    B -->|"同一條線回傳按鍵"| A
    A --> VA["A 板 720p 影像"]
    B --> VB["B 板 720p 影像"]
    VA --> DA["ADV7511 → 螢幕 A"]
    VB --> DB["ADV7511 → 螢幕 B"]
    IA["A 板 I²C 設定"] --> DA
    IB["B 板 I²C 設定"] --> DB
```

## 原始碼導覽

| 檔案 | 主要工作 |
| --- | --- |
| [ego_xz7_pong.sv](rtl/ego_xz7_pong.sv) | 頂層模組、74.25 MHz 時脈、按鍵消抖、開關及 LED |
| [pong_pkg.sv](rtl/pong_pkg.sv) | 球場尺寸、勝分 `WIN_SCORE`、96 位元遊戲狀態 |
| [pong_node.sv](rtl/pong_node.sv) | 選擇 A/B 角色、切換狀態來源與斷線偵測 |
| [pong_game.sv](rtl/pong_game.sv) | 移動、加速、發球、獨立計分及三個 `pong_step` 碰撞模組 |
| [pong_video.sv](rtl/pong_video.sv) | 球場、RGB 球、比分、點陣字型和 720p 同步訊號 |
| [uart_link.sv](rtl/uart_link.sv) | 板間單線半雙工 UART、收發切換與封包檢查 |
| [adv7511_config.sv](rtl/adv7511_config.sv) | 設定 HDMI 發射晶片並處理螢幕熱插拔 |
| [i2c_controller.sv](rtl/i2c_controller.sv) | 透過板載 I²C 讀寫 ADV7511 暫存器 |
| [i2c_target.sv](rtl/i2c_target.sv) | 在測試中模擬 I²C 裝置回應 |
| [ego_xz7.xdc](constraints/ego_xz7.xdc) | FPGA 腳位、電壓標準、上拉與時序約束 |
| [tb_pong.sv](sim/tb_pong.sv) | 驗證雙板通訊、遊戲規則與影像時序 |

### 反彈判定

`pong_step` 先預測下一幀球心的位置。碰到上下界時反轉垂直速度。球心到達左側 x = 36 或右側 x = 604 時，計算球心與球拍中心的垂直差 `offset`。

| offset（格） | 結果 |
| --- | --- |
| −31 到 −10 | 水平反向，垂直速度設為 −3 |
| −9 到 9 | 水平反向，垂直速度設為 0 |
| 10 到 31 | 水平反向，垂直速度設為 +3 |
| 小於 −31 或大於 31 | 漏接，對手加一分 |

## RTL 與模擬

- 板間使用 19200 baud、8N1 的單線 UART。A 送出 0xD3、12 位元組遊戲狀態和 XOR 檢查碼。B 驗證後等待 16 個位元時間，回傳含按鍵的位元組和反相值。雙方僅在傳送 0 時拉低訊號線，連續 40 ms 未收到有效封包即判定斷線。
- `rtl/pong_game.sv` 每幀更新球和球拍的位置與比分。`rtl/pong_video.sv` 在換幀時鎖存狀態，輸出正極性同步訊號與 YCbCr 4:2:2。
- `rtl/adv7511_config.sv` 在每塊板的板載 I²C 上偵測顯示器熱插拔並設定 ADV7511 的 720p DE 產生器及 HDMI 格式。[Analog Devices ADV7511 Programming Guide](https://www.analog.com/media/en/technical-documentation/user-guides/ADV7511_Programming_Guide.pdf)
- `sim/tb_pong.sv` 用不同時脈模擬兩塊板，檢查調速與上限、RGB 多球發射間隔、分別計分與最後得分者發球、按鍵傳遞、兩端擊球、五分勝出、發球權及新局、斷線重連、兩板同為 B 時待機、互換角色後重新傳遞按鍵、HDMI 暫存器交易與 720p 同步時序。也可用支援 SystemVerilog 的 Icarus Verilog 執行。

```powershell
./scripts/sim.ps1 -VivadoBin 'C:/AMDDesignTools/2026.1/Vivado/bin'
```

模擬結束時應顯示 `PONG_TEST_PASS`。

## 專有名詞註解

| 名詞 | 本作業中的用途 |
| --- | --- |
| RTL（暫存器傳輸層） | 使用 SystemVerilog 描述 FPGA 的數位電路 |
| UART（通用非同步收發器） | 兩板輪流在同一條訊號線上傳送資料 |
| I²C（積體電路間匯流排） | 每塊板使用自己的時脈線與資料線設定 HDMI 晶片 |
| Bitstream（位元流） | 用 Vivado Hardware Manager 載入 FPGA 的 .bit 檔 |
