# iPad USB 模式切換

繁體中文 · [English](README.en.md)

<img src="Resources/AppIconPreview.png" alt="iPad USB 模式切換圖示" width="104">

iPad USB 模式切換是一款 macOS 選單列小工具，讓透過 USB 連接且已信任這部 Mac 的 iPad，在 OpenDisplay 延伸螢幕與 Apple 通用控制之間切換。選單列圖示會顯示目前選取的模式。iPad 解鎖後，小工具才會準備所選模式的連線。

**v0.4.0** 內建 [OpenDisplay v1.37.1](https://github.com/peetzweg/opendisplay/tree/v1.37.1) 的 Mac 傳送端。Mac 只需安裝這一個 App。選單與傳送端設定支援繁體中文、簡體中文、英文、日文、韓文。iPad 繼續使用官方 [OpenDisplay 接收端](https://apps.apple.com/app/id6780264891)，其語言由官方 App 決定。

## 切換語言

點選選單列的 **設定… → 一般 → 語言**。預設為「跟隨系統」，不支援的系統語言會顯示英文。也可直接依語言原名選擇 **繁體中文、简体中文、English、日本語、한국어、Español、Русский、Français**。

**西班牙文、俄文與法文**已加入 `main` 分支。若要使用這三種語言，請從目前的原始碼[建置 App](BUILD-PUBLIC.md)。下方的 v0.4.0 安裝包仍提供原有五種語言。

切換後立即更新 Mac 上的選單、設定、連線狀態、提示與診斷文字，保留目前串流、裝置登錄與快捷鍵。語言選擇會儲存在本機，離線也能使用。macOS 系統對話框和 iPad 接收端各自決定語言。

## 安裝與升級

[下載 v0.4.0 公開測試版 DMG](https://github.com/jamisonwen07/ipad-usb-modes/releases/download/v0.4.0/iPad-USB-Mode-Switch-v0.4.0-public-universal.dmg) · [完整原始碼與公開版建置步驟](https://github.com/jamisonwen07/ipad-usb-modes/releases/download/v0.4.0/iPad-USB-Mode-Switch-v0.4.0-public-source.zip) · [SHA-256 校驗碼](https://github.com/jamisonwen07/ipad-usb-modes/releases/download/v0.4.0/SHA256SUMS.txt)

公開測試版採用臨時簽署，未經 Apple 公證。macOS 可能限制開啟或在更新後再次要求授權。若目前使用自行固定簽署的版本，請沿用原簽署身分更新，以保留已有的錄製授權。 [Apple 的開啟 App 說明](https://support.apple.com/zh-tw/102445)

1. 結束舊版小工具。如果 Mac 已經開啟獨立版 OpenDisplay，請先結束它，以免兩個傳送端同時嘗試連上同一台 iPad。新版不會控制或移除獨立版。
2. 打開 `iPad-USB-Mode-Switch-v0.4.0-public-universal.dmg`，把 **iPad USB 模式切換.app** 放回原安裝位置（預設為使用者的「應用程式」資料夾），再從該處開啟。新版保留原本的 App 識別碼，沿用 iPad 登錄、USB 亮屏、自動開啟、模式和提示偏好。
3. 在選單列選 **設定… → 系統權限**。若螢幕錄製已允許，就不必調整。首次安裝或更換簽署身分後若尚未授權，請按 **螢幕錄製 → 允許…**。請授權「iPad USB 模式切換」本身。若系統要求重新開啟，請結束後再啟動。只有要從 iPad 觸控操作延伸桌面時，才需要授予 **輔助使用**。
4. 用資料線連接 iPad，信任 Mac 並解鎖。首次使用請選 **更多操作（⋯）→ 登錄 iPad…**，再選 **延伸螢幕**，讓 iPad 上的 OpenDisplay 保持在前景。一般使用不需要 Xcode。

## 支援版本與實測環境

| 項目 | 最低需求或驗證範圍 |
| --- | --- |
| Mac | macOS 14 Sonoma 或更新版本。Universal 安裝包包含 Apple Silicon（arm64）和 Intel（x86_64）。 |
| iPad 延伸螢幕 | OpenDisplay 接收端需要 iPadOS 15 或更新版本，只須在 iPad 另外安裝 OpenDisplay。 [OpenDisplay 安裝需求](https://github.com/peetzweg/opendisplay#install) |
| iPad 通用控制 | iPadOS 15.4 或更新版本，Mac 和 iPad 均需符合 Apple 列出的機型與接續互通條件。 [Apple 通用控制需求](https://support.apple.com/zh-tw/102459) |
| v0.1.3 實機紀錄 | Mac mini（Apple M4）、macOS 27.3.1、iPad（第 6 代）、iPadOS 17.7.12。已用 USB 實測解鎖後自動開啟 OpenDisplay、延伸桌面、通用控制與 USB 亮屏。自動開啟測試使用 Xcode 27.3。 |

v0.4.0 沿用 v0.3.2 的內建傳送端與偏好設定。登入啟動、全域快捷鍵、額外的自動重試預設關閉。若升級後 macOS 要求重新授權螢幕錄製，請依提示允許並重啟本 App。

## 從原始碼建置

若要重建公開測試版，請參閱[公開版建置步驟](BUILD-PUBLIC.md)。以下為個人固定簽署流程。Apple Development 簽章會包含公開的開發者憑證，可能顯示姓名與帳號信箱，請勿公開散布這份個人建置。

1. 請使用含 Swift、clang、Python 3 及 macOS SDK 的 Xcode 工具鏈。本版在 Xcode 27.3 的 Swift 5 語言模式建置，傳送核心仍有 Swift 6 並行檢查警告。
2. 在 Xcode 的 Settings → Apple Accounts 選取團隊，從 Manage Certificates 建立 Apple Development 憑證。用 `security find-identity -v -p codesigning` 確認有可用的簽署身分。[Apple 憑證管理說明](https://developer.apple.com/documentation/xcode/sharing-your-teams-signing-certificates)
3. 在專案根目錄執行一次 `make pin-signing`。若有多張 Apple Development 憑證，使用 `make pin-signing IDENTITY=完整指紋`。只將公開憑證的指紋保存在本機的 `.signing-identity`，此檔不進入 Git。私鑰保留在鑰匙圈。
4. 執行 `make` 建置當前架構，或 `make universal` 建置 arm64 和 x86_64 通用版。輸出在 `build/iPad USB 模式切換.app`。僅編譯或執行一般測試可用 `make binary`、`make test`，不需設定簽署。
5. 首次使用請接上並解鎖已信任這部 Mac 的 iPad，從 **更多操作（⋯）→ 登錄 iPad…** 登錄裝置。

### 固定簽署與升級驗證

打包時如有舊版，會核對 App 識別碼、Apple 憑證鏈、固定指紋及新舊版的雙向指定要求（Designated Requirement）。缺少簽署身分或驗證失敗會停止，不會自動改用臨時簽署。預設比較 `~/Applications/iPad USB 模式切換.app`。若安裝在其他位置，建置和驗證時均需帶入實際路徑，例如 `make universal INSTALLED_APP="/Applications/iPad USB 模式切換.app"`。[Apple 簽署身分與隱私權說明](https://developer.apple.com/documentation/technotes/tn3127-inside-code-signing-requirements/)

- 從舊版臨時簽署移轉時，原簽章無法通過固定身分檢查。請先核實舊版來源與內容，另存原備份。在 build 目錄另做一份受信任的舊版副本，對副本執行 `Scripts/signing.sh sign "副本的完整路徑"`。以這份副本作為 `INSTALLED_APP` 建置，並在開始測試前備妥還原用的原版。首次改用固定簽署時可能需要重新授權。
- 日後更新前，對準備取代的版本執行 `make verify-update`。如果已有同身分版本，請直接以目前安裝的 App 為比較基準。憑證即將到期或要換團隊時，保留原設定，另做移轉測試。新指紋不會自動覆寫既有設定。
- 簽章相容仍需實機確認。正常結束舊版，在原處換上新版並開啟。App 在開始串流前會用 `CGPreflightScreenCaptureAccess()` 唯讀檢查授權，在本機統一日誌記錄 `startup version=… build=… screenRecording=…`。核對新版首次啟動顯示 `allowed`，再確認設定頁已允許且能實際傳送影格。執行檔的終端機狀態指令無法代表圖形 App 的錄製授權。
- 若 macOS 要求再次授權，先記錄原狀並檢查簽章和安裝路徑。尊重系統提示，勿修改隱私權資料庫。開發簽章不保證系統永遠不再詢問。

## 選單列面板

點選 Mac 選單列的圖示，即可查看 iPad 的 USB 連線與鎖定狀態、切換模式，查看串流狀態。模式和狀態圖示沿用 macOS 強調色，文字與圖案會隨連線狀態改變。需要處理時，選單列圖示會出現提示標記。可用 `Tab` 和 `Shift+Tab` 在控制項間移動，按 `Esc` 關閉面板。

- **延伸螢幕（OpenDisplay）**。只連接已登錄、已解鎖的 USB iPad。成功送出第一個影格後，面板顯示傳輸解析度、編碼及畫質。按 **連線資訊** 可直接查看本次串流統計。缺少錄製權限時，按 **前往授權** 可開啟本 App 的「系統權限」頁，傳送中斷時可按 **重新連線**。接收端旋轉時會更新桌面方向。切換模式、鎖定或拔線時，工具會停止自己的串流。
- **設定…**。選擇最佳畫質、平衡或低延遲。連線後可調整桌面大小、開啟系統的排列顯示器設定，或改為鏡像輸出。鏡像會傳送 Mac 螢幕上的內容。調整畫質或切換顯示方式會重建連線。若從 macOS 停止分享，可在此按 **重新連線**。
- **用 Mac 操作 iPad（通用控制）**。確認兩部裝置符合 [Apple 的通用控制系統需求](https://support.apple.com/zh-tw/102459)，並在 Mac 的 **系統設定 → 顯示器 → 進階⋯** 裡開啟自動重新連接。切回此模式時，由 macOS 負責重連。「已啟用」只代表通用控制開關已開啟。按 **檢查連結** 可打開系統的「顯示器」查看 iPad 是否已連結。若沒有，可由「＋ → 將鍵盤和滑鼠連結到」選取 iPad。小工具無需操作控制中心或取得控制中心的輔助使用權限。

在提示勾選 **未來不再提示** 後，App 會記住這項選擇。需要再看到提醒時，可到 **設定… → 自動化** 重新勾選 **切換延伸螢幕時顯示提示**。

執行期間，小工具會依照已登錄 iPad 的連線與解鎖狀態，管理這部 Mac 的通用控制開關。這項設定會影響目前使用者的通用控制，也會影響其他鄰近裝置。選擇 **更多操作（⋯）→ 結束 iPad USB 模式切換** 時會還原先前設定。若強制結束後發現通用控制仍關閉，可到 **系統設定 → 顯示器 → 進階⋯** 重新開啟。

### v0.4.0 的設定

- **一般**　選擇語言，並確認「跟隨系統」實際使用的語言。
- **顯示器**　連線後選擇相鄰的 Mac 螢幕，再點左方、右方、上方或下方。被占用的方向會停用。在同一頁可以還原上次移動，或按「排列顯示器…」到系統設定微調。切到鏡像前，可先選擇鏡像來源。預設使用主要顯示器，指定的顯示器若離線，請重新選擇來源。
- **畫質與效能**　保留最佳畫質、平衡、低延遲，另顯示擷取比例與目標位元率。
- **連線資訊**　顯示串流上限、送出影格率、傳輸量、本次串流時間及傳輸重連次數。送出速率以 Mac 的成功傳送數計算，接收端的實際播放速度可能不同。桌面靜止時速率可能很低，超過三秒無新樣本會顯示「—」。複製診斷資訊不會包含裝置識別碼、桌面內容或日誌。
- **裝置與 USB**　登錄或更換 iPad、查看 USB 自動亮屏狀態，或測試並啟用亮屏。
- **自動化**　可設定登入啟動與接上已登錄裝置時的動作。預設沿用上次模式，亦可指定延伸螢幕、通用控制，或等待手動選擇。動作在下次接線或啟動時生效，鎖定與解鎖不會覆蓋手動選擇。插線動作本身不會觸發 USB 亮屏。
- **連線失敗處理**　在「自動化」選擇 1 至 5 次重試和間隔。底層的短暫斷線恢復機制仍會運作。連線失敗或連續準備超過 35 秒後，才在下次符合間隔的 USB 檢查時重試。可選擇重試用盡後切回通用控制。在 macOS 主動停止分享、缺少錄製權限、指定鏡像來源離線或 iPad 鎖定時不會強制重試。
- **快捷鍵**　可選用 Control + Option + Command 加 I、D、U 或 M 切換模式。快捷鍵和選單列共用切換流程，若已啟用 USB 亮屏，鎖定時使用同樣會嘗試喚醒。關閉時不註冊組合鍵。
- **系統權限、關於**　可查看螢幕錄製、輔助使用權限、App 與內建 OpenDisplay 版本及授權聲明。

### 選用的 OpenDisplay 自動開啟

**設定… → 自動化 → 自動開啟 iPad 上的 OpenDisplay** 預設關閉。使用前請安裝並開啟完整的 Xcode，在 Device Hub 透過 USB 配對已登錄的 iPad，並在 iPad 上啟用開發者模式。請先在 iPad 安裝 OpenDisplay，並完成本 App 的螢幕錄製授權。 [Apple 的 Xcode 裝置指令說明](https://developer.apple.com/documentation/xcode/interacting-with-devices-using-the-command-line)

勾選後，在選單列選 **延伸螢幕**。保持 USB 接著，並在 iPad 上自行解鎖。工具會確認有線配對及解鎖狀態，再使用 Xcode 的 `devicectl` 開啟已登錄 iPad 上的 OpenDisplay。若啟動失敗或延伸桌面未出現，可以在 iPad 上手動開啟。登錄另一台 iPad 後，需要為該裝置重新啟用。

## 選用的 USB 自動亮屏

自動亮屏**預設關閉**。使用前請另外安裝 [uhubctl](https://github.com/mvp/uhubctl#installing)。使用 Homebrew 時可執行 `brew install uhubctl`。小工具會在 Homebrew 或 MacPorts 的標準安裝路徑尋找它，並以目前使用者的權限執行。

1. 在 **設定… → 裝置與 USB → USB 自動亮屏** 選擇 **測試並啟用…**。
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
| `make check-localizations` | 比對所有語系資源、程式使用的鍵、格式參數與 App 名稱。封裝時會自動檢查。 |
| `make test` | 語言判定、選擇保存、串流中切換語言、USB 拓撲與插入動作、協定、桌面尺寸、排列與鏡像選擇、畫質、串流統計、重試、取消和過期回呼 |
| `make test-video` | 以合成影格測試 VideoToolbox，並用 Python 3 在本機回送介面模擬接收端，驗證握手、H.264 影格及斷線。無須分享真實桌面。 |
| `make test-ui` | 在圖形工作階段繪製各語言的選單和設定測試圖，輸出至 `build/panel*.png` 及 `build/settings*.png`，檢查情境按鈕、更多操作及鍵盤焦點順序。 |
| `make check-signing` | 確認本機固定的 Apple Development 憑證及其私鑰可以使用。 |
| `make verify-update` | 雙向檢查已安裝 App 與建置產物的簽章和指定要求。 |
| `make test-signing` | 驗證更新成功路徑，並用暫存副本測試錯誤指紋、檔案改動、臨時簽署、識別碼不符等拒絕情境。 |
| `make check-opendisplay` | 手動下載上游 Git 資訊，列出新提交、影響範圍與本專案改過的檔案。 |

建置後的執行檔支援 `--status` 和 `--usb-wake-check`，兩個指令都只讀取狀態。USB 檢查會列出候選連線路徑與埠號，並省略裝置識別碼。

實機驗收請依序確認螢幕權限、指定 iPad 畫面、旋轉與觸控、切回通用控制、拔線及重新接線。選用的自動開啟和 USB 亮屏請依前述條件分開測試。

## 上游維護與授權

[上游維護說明](Vendor/OpenDisplay/README.md) 記錄完整倉庫、基準版本和本機調整。僅手動檢查更新，不會定期連線或自動合併。

本整合版採用 [GPL 第 3 版](LICENSE)。OpenDisplay © 2026 Philip Poloczek。原有程式碼保留 [MIT 聲明](LICENSE-MIT)。詳見 [第三方聲明](ThirdPartyNotices.txt)。散布二進位檔時請一併提供對應的完整原始碼與建置檔。

## 支持這個專案

如果這個工具對你有幫助，歡迎[透過 PayPal 請我喝杯咖啡](https://www.paypal.com/ncp/payment/UPGA5UCMDSC2C)，支持持續開發與維護。

<a href="https://www.paypal.com/ncp/payment/UPGA5UCMDSC2C"><img src=".github/assets/paypal-qr.png" alt="掃描 QR Code，透過 PayPal 贊助 iPad USB 模式切換" width="172"></a>
