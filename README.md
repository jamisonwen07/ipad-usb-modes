# iPad USB 模式切換

<img src="Resources/AppIconPreview.png" alt="iPad USB 模式切換圖示" width="104">

iPad USB 模式切換是一款 macOS 選單列小工具，讓透過 USB 連接且已信任這部 Mac 的 iPad，在 OpenDisplay 延伸螢幕與 Apple 通用控制之間切換。選單列圖示會顯示目前選取的模式。iPad 解鎖後，小工具才會準備所選模式的連線。

**v0.3.0** 內建 [OpenDisplay v1.37.1](https://github.com/peetzweg/opendisplay/tree/v1.37.1) 的 Mac 傳送端。Mac 只需安裝這一個 App。選單與傳送端設定採用繁體中文，iPad 繼續使用官方 [OpenDisplay 接收端](https://apps.apple.com/app/id6780264891)，其語言由官方 App 決定。

## 安裝與升級

1. 結束舊版小工具。如果 Mac 已經開啟獨立版 OpenDisplay，請先結束它，以免兩個傳送端同時嘗試連上同一台 iPad。新版不會控制或移除獨立版。
2. 打開 `iPad-USB-Mode-Switch-v0.3.0-universal.dmg`，把 **iPad USB 模式切換.app** 拖入「應用程式」，再從該處開啟。新版保留原本的 App 識別碼，沿用 iPad 登錄、USB 亮屏、自動開啟、模式和提示偏好。
3. 在選單列選 **OpenDisplay 設定…**，按 **系統權限 → 螢幕錄製 → 允許…**。請授權「iPad USB 模式切換」本身。若系統要求重新開啟，請結束後再啟動。只有要從 iPad 觸控操作延伸桌面時，才需要授予 **輔助使用**。
4. 用資料線連接 iPad，信任 Mac 並解鎖。首次使用請選 **登錄 iPad…**，再選 **延伸螢幕**，讓 iPad 上的 OpenDisplay 保持在前景。一般使用不需要 Xcode。

這個預覽版未經 Apple 公證，第一次開啟時 macOS 可能會要求在「系統設定 → 隱私權與安全性」中確認。 [Apple 的開啟 App 說明](https://support.apple.com/zh-tw/102445)

## 支援版本與實測環境

| 項目 | 最低需求或驗證範圍 |
| --- | --- |
| Mac | macOS 14 Sonoma 或更新版本。Universal 安裝包包含 Apple Silicon（arm64）和 Intel（x86_64）。 |
| iPad 延伸螢幕 | OpenDisplay 接收端需要 iPadOS 15 或更新版本，只須在 iPad 另外安裝 OpenDisplay。 [OpenDisplay 安裝需求](https://github.com/peetzweg/opendisplay#install) |
| iPad 通用控制 | iPadOS 15.4 或更新版本，Mac 和 iPad 均需符合 Apple 列出的機型與接續互通條件。 [Apple 通用控制需求](https://support.apple.com/zh-tw/102459) |
| v0.1.3 實機紀錄 | Mac mini（Apple M4）、macOS 27.3.1、iPad（第 6 代）、iPadOS 17.7.12。已用 USB 實測解鎖後自動開啟 OpenDisplay、延伸桌面、通用控制與 USB 亮屏。自動開啟測試使用 Xcode 27.3。 |

v0.3.0 沿用 v0.2.0 的內建傳送端與偏好設定。登入啟動、全域快捷鍵、額外的自動重試預設關閉。若升級後 macOS 要求重新授權螢幕錄製，請依提示允許並重啟本 App。

## 從原始碼建置

1. 請使用含 Swift、clang 及 macOS SDK 的 Xcode 工具鏈。本版在 Xcode 27.3 的 Swift 5 語言模式建置，傳送核心仍有 Swift 6 並行檢查警告。
2. 在這個儲存庫的根目錄執行 `make`，再從 Finder 開啟 `build/iPad USB 模式切換.app`。建置時會在本機進行臨時簽署（ad hoc signing）。`make universal` 會產生 arm64 與 x86_64 通用版。所需上游原始碼已納入專案，可離線建置。
3. 用支援資料傳輸的 USB 線接上一台 iPad，在 iPad 上信任這部 Mac 並解鎖，然後選擇 **登錄 iPad**。要更換 iPad 時，可在選單列面板選擇 **登錄 iPad…**。

## 選單列面板

點選 Mac 選單列的圖示，即可查看 iPad 的 USB 連線與鎖定狀態、切換模式，並看到目前要做的下一步。可用 `Tab` 和 `Shift+Tab` 在控制項間移動，按 `Esc` 關閉面板。

- **延伸螢幕（OpenDisplay）**。只連接已登錄、已解鎖的 USB iPad。成功送出第一個影格後，面板顯示傳輸解析度與編碼。接收端旋轉時會更新桌面方向。切換模式、鎖定或拔線時，工具會停止自己的串流。
- **OpenDisplay 設定…**。選擇最佳畫質、平衡或低延遲。連線後可調整桌面大小、開啟系統的排列顯示器設定，或改為鏡像輸出。鏡像會傳送 Mac 螢幕上的內容。調整畫質或切換顯示方式會重建連線。若從 macOS 停止分享，可在此按 **重新連線**。
- **用 Mac 操作 iPad（通用控制）**。確認兩部裝置符合 [Apple 的通用控制系統需求](https://support.apple.com/zh-tw/102459)，並在 Mac 的 **系統設定 → 顯示器 → 進階⋯** 裡開啟自動重新連接。切回此模式時，由 macOS 負責重連。小工具無需操作控制中心或取得控制中心的輔助使用權限。

在提示勾選 **未來不再提示** 後，App 會記住這項選擇。需要再看到提醒時，可在選單列面板重新勾選 **切換延伸螢幕時顯示提示**。

執行期間，小工具會依照已登錄 iPad 的連線與解鎖狀態，管理這部 Mac 的通用控制開關。這項設定會影響目前使用者的通用控制，也會影響其他鄰近裝置。選擇 **結束 iPad USB 模式切換** 時會還原先前設定。若強制結束後發現通用控制仍關閉，可到 **系統設定 → 顯示器 → 進階⋯** 重新開啟。

### v0.3.0 的 OpenDisplay 設定

- **顯示器**　連線後選擇相鄰的 Mac 螢幕，再點左方、右方、上方或下方。被占用的方向會停用。在同一頁可以還原上次移動，或按「排列顯示器…」到系統設定微調。切到鏡像前，可先選擇鏡像來源。預設使用主要顯示器，指定的顯示器若離線，請重新選擇來源。
- **畫質與效能**　保留最佳畫質、平衡、低延遲，另顯示擷取比例與目標位元率。
- **連線資訊**　顯示串流上限、送出影格率、傳輸量、本次串流時間及傳輸重連次數。送出速率以 Mac 的成功傳送數計算，接收端的實際播放速度可能不同。桌面靜止時速率可能很低，超過三秒無新樣本會顯示「—」。複製診斷資訊不會包含裝置識別碼、桌面內容或日誌。
- **自動化**　可設定登入啟動與接上已登錄裝置時的動作。預設沿用上次模式，亦可指定延伸螢幕、通用控制，或等待手動選擇。動作在下次接線或啟動時生效，鎖定與解鎖不會覆蓋手動選擇。插線動作本身不會觸發 USB 亮屏。
- **連線失敗處理**　在「自動化」選擇 1 至 5 次重試和間隔。底層的短暫斷線恢復機制仍會運作。連線失敗或連續準備超過 35 秒後，才在下次符合間隔的 USB 檢查時重試。可選擇重試用盡後切回通用控制。在 macOS 主動停止分享、缺少錄製權限、指定鏡像來源離線或 iPad 鎖定時不會強制重試。
- **快捷鍵**　可選用 Control + Option + Command 加 I、D、U 或 M 切換模式。快捷鍵和選單列共用切換流程，若已啟用 USB 亮屏，鎖定時使用同樣會嘗試喚醒。關閉時不註冊組合鍵。
- **系統權限、關於**　可查看螢幕錄製、輔助使用權限、App 與內建 OpenDisplay 版本及授權聲明。

### 選用的 OpenDisplay 自動開啟

**自動開啟 iPad 上的 OpenDisplay** 預設關閉。使用前請安裝並開啟完整的 Xcode，在 Device Hub 透過 USB 配對已登錄的 iPad，並在 iPad 上啟用開發者模式。請先在 iPad 安裝 OpenDisplay，並完成本 App 的螢幕錄製授權。 [Apple 的 Xcode 裝置指令說明](https://developer.apple.com/documentation/xcode/interacting-with-devices-using-the-command-line)

勾選後，在選單列選 **延伸螢幕**。保持 USB 接著，並在 iPad 上自行解鎖。工具會確認有線配對及解鎖狀態，再使用 Xcode 的 `devicectl` 開啟已登錄 iPad 上的 OpenDisplay。若啟動失敗或延伸桌面未出現，可以在 iPad 上手動開啟。登錄另一台 iPad 後，需要為該裝置重新啟用。

## 選用的 USB 自動亮屏

自動亮屏**預設關閉**。使用前請另外安裝 [uhubctl](https://github.com/mvp/uhubctl#installing)。使用 Homebrew 時可執行 `brew install uhubctl`。小工具會在 Homebrew 或 MacPorts 的標準安裝路徑尋找它，並以目前使用者的權限執行。

1. 在面板的 **USB 自動亮屏** 一列選擇 **測試並啟用…**。
2. 確認測試視窗顯示的是 iPad 目前所在的實體 USB 埠。保持 USB 線插在原埠，鎖定 iPad，等螢幕熄滅後，按下 **測試**。
3. 小工具會再次確認已登錄的 iPad、對應的 USB 2 和 USB 3 控制器，以及要操作的單一實體埠。接著短暫斷電後復電，並驗證兩個控制器都已恢復供電。
4. 確認 iPad 的鎖定畫面確實自行亮起，再按 **有，啟用**。

啟用後，只要在 iPad 鎖定時選擇任一模式，就可喚醒螢幕。請自行解鎖 iPad。要停用這項功能，可在 **USB 自動亮屏** 一列選擇 **關閉**。換 USB 埠會停用亮屏，需重新測試成功才能啟用。更換集線器或斷電復電失敗時，也需要重新測試。

本預覽版支援可對單一埠斷電、可用相同序號唯一配對 USB 2／USB 3 控制器，且同一實體埠在另一個控制器上沒有連接其他裝置的集線器。小工具確認埠的範圍後，才會操作 USB 供電。部分集線器回報埠已關閉，實際上仍在供電，因此設定時必須親眼確認鎖定畫面亮起。測試和後續亮屏時，iPad 的 USB 資料連線都會短暫中斷。請避開備份、同步或更新期間進行測試。 [uhubctl 相容性說明](https://github.com/mvp/uhubctl#usb-30-duality-note)

## 隱私與相容性

小工具會把已登錄的 iPad 識別碼、已驗證的 USB 埠、畫質、桌面大小及顯示器位置儲存在本機 macOS 偏好設定。iPad 識別碼只用於辨識連線裝置，診斷紀錄中不會顯示。小工具不會傳送遙測資料。虛擬顯示器、iPad 鎖定狀態和通用控制開關的讀寫依賴 macOS 未公開的介面，系統更新後可能需要重新驗證。

若要解除安裝，請先結束選單列小工具，再移除 App。結束後可執行 `defaults delete io.github.jamisonwen07.ipad-usb-modes` 刪除本機偏好設定。

## 開發與診斷

| 指令 | 檢查範圍 |
| --- | --- |
| `make test` | USB 拓撲與插入動作、協定、桌面尺寸、排列與鏡像選擇、畫質、串流統計、重試、取消和過期回呼 |
| `make test-video` | 以合成影格測試 VideoToolbox，並用 Python 3 在本機回送介面模擬接收端，驗證握手、H.264 影格及斷線。無須分享真實桌面。 |
| `make test-ui` | 在圖形工作階段繪製選單和設定測試圖，輸出至 `build/panel.png` 及 `build/settings.png`，檢查鍵盤焦點順序。 |
| `make check-opendisplay` | 手動下載上游 Git 資訊，列出新提交、影響範圍與本專案改過的檔案。 |

建置後的執行檔支援 `--status` 和 `--usb-wake-check`，兩個指令都只讀取狀態。USB 檢查會列出候選連線路徑與埠號，並省略裝置識別碼。

實機驗收請依序確認螢幕權限、指定 iPad 畫面、旋轉與觸控、切回通用控制、拔線及重新接線。選用的自動開啟和 USB 亮屏請依前述條件分開測試。

## 上游維護與授權

[上游維護說明](Vendor/OpenDisplay/README.md) 記錄完整倉庫、基準版本和本機調整。僅手動檢查更新，不會定期連線或自動合併。

本整合版採用 [GPL 第 3 版](LICENSE)。OpenDisplay © 2026 Philip Poloczek。原有程式碼保留 [MIT 聲明](LICENSE-MIT)。詳見 [第三方聲明](ThirdPartyNotices.txt)。散布二進位檔時請一併提供對應的完整原始碼與建置檔。
