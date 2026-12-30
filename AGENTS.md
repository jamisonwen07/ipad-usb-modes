# JAiPad｜協作指南

本專案是 macOS 14 以上的選單列 App。Mac 端只安裝一個 App，內建 OpenDisplay 傳送端。iPad 端使用官方 OpenDisplay 接收端。使用方式與相容性請見 [繁體中文說明](README.md) 和 [English guide](README.en.md)。

## 開始修改前

- 在專案根目錄執行 `git status --short --branch`，保留既有未提交變更。只處理本次需求涉及的檔案。
- 以 [Makefile](Makefile) 為建置入口，使用 Xcode 的 macOS SDK、Swift、Clang 和 Python 3。新增 Objective-C 實作檔時要更新 `SOURCES`，Swift 檔案由 Makefile 自動收集。
- 保留 App 的 Bundle ID、既有偏好設定鍵及裝置登錄。變更設定格式時，測試舊版資料能否正確讀取。

## 程式入口與連線行為

| 修改範圍 | 入口與注意事項 |
| --- | --- |
| 模式與 USB 狀態 | `Sources/main.m` 負責確認裝置、鎖定狀態和通用控制。啟動與重試都經過 `ensureDevice:`，只連線到唯一匹配、已登錄且解鎖的 USB iPad。 |
| 串流與自動化 | `Sources/DisplaySender.swift` 管理串流生命週期，`Sources/Automation.swift` 處理插入動作與重試。保留手動選擇的優先權，忽略已取消或過期的回呼。 |
| 顯示器與介面 | `Sources/DisplayLayout.swift` 處理排列，`Sources/ModePanel.m` 和 `Sources/DisplaySettings.swift` 分別負責 AppKit 面板與 SwiftUI 設定。指定的鏡像來源消失時，提示重新選擇，避免誤傳其他螢幕。 |
| USB 亮屏 | `Sources/USBWake.m` 驗證實體埠。亮屏會短暫切斷供電，只操作通過驗證的單一埠。換埠後重新驗證，備份、同步或更新裝置時不要執行斷電測試。 |

切回通用控制前先停止擷取。保留正常退出時還原通用控制偏好的邏輯，避免覆寫使用者在 App 執行期間自行做的變更。

## 語系與文件

- 介面文字使用 `L(...)`。Objective-C 中要延後顯示的狀態用 `LKey(...)` 保留鍵，繪製時才翻譯。切換語言時只更新介面，不改動系統的 `AppleLanguages`，也不重啟串流或消耗重試次數。
- 同步修改 `Resources/*.lproj/Localizable.strings`，保持鍵與 `%@` 參數一致。需要調整參數順序時使用 `%1$@` 等位置參數。App 名稱也要核對各語言的 `InfoPlist.strings`。
- 新增語言時同步更新 `Sources/Localization.swift` 的 `AppLanguage`、`Info.plist` 的 `CFBundleLocalizations`、語系資源和 `Tests/SenderTests.swift`。選單用語言原名，跟隨系統時遇到不支援的語言回退至英文。
- 使用方式、相容性或下載連結變動時，同步更新中英文 README。

## 依變更選擇驗證方式

| 變更 | 建議驗證 |
| --- | --- |
| 純文件 | 核對路徑、連結與指令，執行 `git diff --check`。 |
| 程式邏輯 | `make binary` 編譯目前架構，`make test` 驗證 USB、模式、串流、設定及語系。兩者均不需要個人簽章。 |
| 介面或翻譯 | `make check-localizations` 檢查翻譯鍵和格式。在 Mac 圖形工作階段執行 `make test-ui`，檢視 `build/panel*.png` 與 `build/settings*.png`，注意長文字及鍵盤焦點。 |
| 編碼、協定或傳輸 | 加跑 `make test-video`，以合成影格和本機接收端測試編碼、握手及斷線。 |
| 簽署或升級 | 有固定簽署身分及已安裝版本時，依序執行 `make check-signing`、`make universal`、`make verify-update`、`make test-signing`。 |

實機測試前記錄模式、語言和顯示器位置，結束後恢復原狀。延伸螢幕要確認虛擬顯示器和實際送出的影格。通用控制要區分 App 顯示「已啟用」、macOS 回報已連線、實體鍵鼠確實跨屏三種結果。回報時註明已驗證的範圍與未測項目。

## OpenDisplay 上游

實際編譯的是 `Vendor/OpenDisplay/`，基準標籤和提交記在 [VERSION](Vendor/OpenDisplay/VERSION)。`Upstream/opendisplay/` 是獨立的本機 Git 倉庫，保留完整歷史，排除於提交與封裝之外。

- 只做手動比對。執行 `make check-opendisplay` 會下載倉庫或更新上游參照。已有本機倉庫時可用 `./Scripts/check-opendisplay.sh --offline` 離線比對。兩者都不會改動內建程式碼。
- 升級前閱讀[上游維護說明](Vendor/OpenDisplay/README.md)，逐項保留本專案的 USB 裝置篩選、串流取消與鏡像來源保護，並更新版本與授權聲明。

## 安裝與公開發行

- **本機安裝**使用固定 Apple Development 身分。`make universal` 產生本機簽署版，不會自動安裝。預設安裝位置為 `~/Applications/JAiPad.app`，若位置不同，建置與驗證時都要指定 `INSTALLED_APP`。簽章不符時先查明原因，避免用臨時簽署版覆蓋。
- **升級驗證**核對圖形 App 首次啟動紀錄的 `screenRecording=allowed` 與實際傳送結果。`--status` 只能查詢裝置和模式等狀態。不要直接修改 macOS 隱私權資料庫。
- **版本更新**同步調整 `Info.plist` 的版本與建置號、`Sources/StreamDetails.swift` 的備用版號、兩份 README 的版本和下載連結。提交前檢查作者與提交者使用 GitHub noreply 信箱。
- **公開發行**依 [BUILD-PUBLIC.md](BUILD-PUBLIC.md) 在乾淨工作目錄執行 `make release`。此本機流程從提交封存檔建置，沿用 `./Scripts/public-app.sh` 並驗證兩種架構的臨時簽章。個人簽署版可能含姓名及信箱，僅留在本機。
- **公證**修改發行流程時先跑 `make test-release`。只有明確要求向 Apple 送件時才用 `make release-notarized`。已取得送件編號時用 `make release-resume` 續跑。僅 `assets/` 內的三份附件供發行，勿上傳公證紀錄。
- **發行附件**包含唯讀 DMG、對應原始碼 ZIP 和 `SHA256SUMS.txt`。DMG 內一併放入原始碼 ZIP、`LICENSE`、`LICENSE-MIT` 和 `ThirdPartyNotices.txt`。發布前核對標籤、簽章和內容，發布後從公開連結下載並比對校驗碼。
- **隱私**勿提交或公開 `.signing-identity`、私鑰、裝置識別碼、本機使用者路徑或未遮蔽的紀錄。只上傳逐項確認過的發行附件，避免打包整個工作目錄或 `build/`。
