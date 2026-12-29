# OpenDisplay 維護

上游為 [peetzweg/opendisplay](https://github.com/peetzweg/opendisplay)。[VERSION](VERSION) 記錄正式標籤與完整 commit。v0.7.0 使用 v1.37.1，對應協定版本 3。

| 位置 | 作用 |
| --- | --- |
| `Upstream/opendisplay/` | 獨立完整 Git 倉庫，包含所有平台、標籤與歷史。由本專案的 .gitignore 排除，無須跟著 App 出貨。 |
| `Vendor/OpenDisplay/Mac`、`Shared` | 本專案實際編譯的傳送端原始碼。隨專案納入版本控制，不依賴上游倉庫存在。 |
| `Sources/DisplaySender.swift` | Objective-C 與 Swift 的連線橋接，管理已登錄裝置、設定與狀態。 |
| `Sources/DisplaySettings.swift` | 八語設定、權限和顯示器控制。 |
| `Sources/Localization.swift`、`Resources/*.lproj` | 選單與串流介面共用的語系資源。調整狀態文字後執行 `make check-localizations`。 |
| `Sources/SenderLog.swift` | 以系統私密除錯訊息取代上游文字日誌。 |

## 手動檢查

在主專案根目錄執行下列任一指令。

```sh
make check-opendisplay
./Scripts/check-opendisplay.sh --offline
```

第一個指令在倉庫缺少時會完整複製，之後只更新上游的 Git 遠端參照和標籤。第二個指令只讀取本機資料。兩者都用 `origin/main` 比對鎖定的 commit。上游的工作目錄保留目前 checkout，不執行 pull、切換版本或修改內建原始碼。沒有背景排程。

報告列出目前基準、最新的正式版本標籤、近期提交及受影響的檔案。若同一列出現「上游」和「本機」，升級時要同時保留兩邊的修改。可在主專案根目錄進一步檢查。

```sh
read -r version base < Vendor/OpenDisplay/VERSION
git -C Upstream/opendisplay log --oneline "$base..origin/main" -- Mac Shared iOS
git -C Upstream/opendisplay diff "$base" origin/main -- Mac/MacSender.swift Shared/Protocol.swift
git -C Upstream/opendisplay show "$base:Mac/MacSender.swift" | diff -u - Vendor/OpenDisplay/Mac/MacSender.swift
```

最後一個指令若發現本機調整會以狀態碼 1 結束。

## 更新時要保留的差異

- `Mac/Usbmux.swift` 每次連線都要唯一匹配登錄裝置的指定路徑（預設 USB，使用者同意且已配對時才可切換到 Network），容許識別碼大小寫和連字號的差異。找不到時不可連到清單第一台。連線建立時只允許完成回呼一次。
- `Mac/MacSender.swift` 保留串流生命週期回報、取消與失效回呼防護、第一個影格送出判斷及本機模擬測試入口。省略 Android 專用連線、跨 Mac 鍵鼠操作及測試畫面。正式介面以 USB 優先，無線也經過系統 usbmuxd，不接受任意主機。保留 `switchTransport(to:)` 在切換時重建連線、重置影格回報並沿用既有虛擬顯示器。
- 鏡像初次擷取和接收端重新協商時都要用指定顯示器 ID，禁止在來源消失時選取清單第一台。保留 `MacSender.extendedDisplay` 及 `VirtualDisplay.place(at:)`，手動移動要同步更新位置記憶和自動還原目標。
- 本工具有自己的選單與設定。不要將上游 `OpenSidecarMacApp.swift`、Sparkle、上游更新程序或第二個 App 入口加入建置。檢查上游的連線管理、顯示器識別、設定及權限是否有要移植的新行為。
- 依新標籤檢查 `LICENSE`、`project.yml`、`PROTOCOL.md`、`COMPATIBILITY.md`、iOS 與 Shared 的變更。逐檔合併後再更新 VERSION、授權聲明、設定頁版本及文件。
- 執行 `make test`、`make test-video`、`make test-ui` 和 `make universal`。核對實機的 USB、畫面、觸控、接收端版本和模式切換，並提供與二進位檔同版的完整原始碼。
