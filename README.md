<img src="Resources/AppIconPreview.png" alt="JAiPad圖示" width="88" align="right">

# JAiPad

繁體中文 · [English](README.en.md)

從 Mac 選單列切換 iPad 的用途。你可以在 Mac 上看見並操作 iPad，讓 Agent 在背景處理 iPad 上的工作，或把 iPad 當作 Mac 的第二個螢幕。

**macOS 14 以上 · Apple 晶片與 Intel · USB 優先／Wi-Fi 自動切換 · 八種介面語言**

[首次安裝](#首次安裝與開啟) · [快速開始](#快速開始) · [預覽與 Agent](#預覽與-agent) · [通用控制](#通用控制) · [延伸與鏡像](#延伸與鏡像) · [常見問題](#常見問題) · [Agent 指令](#agent-指令) · [開發與驗證](#開發與驗證)

## 版本與下載

**[v0.7.0（建置 20）](https://github.com/jamisonwen07/ipad-usb-modes/releases/tag/v0.7.0)** 內建 [idevice](https://github.com/jkcoxson/idevice)。Mac 端安裝 JAiPad 即可，只有[從原始碼建置](#開發與驗證)才需要 Xcode 和 Rust。

- **在 Mac 預覽或操作 iPad** 使用 iPad 內建服務。USB 相容預覽、Wi-Fi 預覽、手動觸控與 Agent 輸入需要[開發者模式與開發者映像](#第一次啟用輸入)。
- **把 Mac 桌面延伸或鏡像到 iPad** 需要在 iPad 安裝 [OpenDisplay 接收端](https://apps.apple.com/app/id6780264891)。

USB 預覽預設使用**相容模式**，讓聲音留在 iPad。若想提高畫面更新速度，或只想看畫面且未開啟開發者模式，可在「設定 → 裝置與連線 → USB 預覽模式」選擇**流暢**。

[下載 v0.7.0 Universal DMG](https://github.com/jamisonwen07/ipad-usb-modes/releases/download/v0.7.0/JAiPad-v0.7.0-universal.dmg) · [對應原始碼 ZIP](https://github.com/jamisonwen07/ipad-usb-modes/releases/download/v0.7.0/JAiPad-v0.7.0-source.zip) · [SHA-256 校驗碼](https://github.com/jamisonwen07/ipad-usb-modes/releases/download/v0.7.0/SHA256SUMS.txt)

**原始碼版本**　建置 20 請下載上方的 JAiPad 原始碼 ZIP。v0.7.0 標籤及 GitHub 自動產生的 Source code 封存檔保留建置 19。

## 首次安裝與開啟

公開版採臨時簽署，未經 Apple 公證。請從上方的 GitHub Release 下載 DMG，先核對檔案。更新後 macOS 可能再次要求授權。

<details>
<summary>如何核對 DMG 的 SHA-256？</summary>

若檔案在「下載項目」且未改名，打開「終端機」執行下列指令。

```sh
shasum -a 256 "$HOME/Downloads/JAiPad-v0.7.0-universal.dmg"
```

將輸出的 64 位校驗碼與同一份 Release 的 [SHA256SUMS.txt](https://github.com/jamisonwen07/ipad-usb-modes/releases/download/v0.7.0/SHA256SUMS.txt) 中 **.dmg** 那一行比對。相符只代表檔案與發行附件一致，無法保證軟體安全。

</details>

1. 打開 DMG，把 **JAiPad.app** 拖到「應用程式」，再從「應用程式」打開。若 Mac 選單列已出現 JAiPad 圖示，直接[登錄 iPad](#安裝與登錄)。
2. **僅在 Apple 提示無法驗證 App 或開發者時**，按「完成」保留 App。確認來源可信、校驗碼相符，且你願意接受風險後再繼續。
3. 前往 **系統設定 → 隱私權與安全性 → 安全性**。找到 **JAiPad**，按「**強制打開**」，依提示驗證並確認「打開」。部分版本會先顯示「打開」。這項例外只適用於 JAiPad。

![首次安裝示意圖。將 JAiPad 拖到應用程式，若無法驗證則按完成，再到隱私權與安全性找到 JAiPad 的強制打開按鈕。](.github/assets/first-launch-zh-Hant.png)

**找不到按鈕？** [Apple 說明](https://support.apple.com/zh-tw/guide/mac-help/mh40616/mac)指出，按鈕在嘗試開啟後約一小時內有效。可從「應用程式」再打開一次，然後回到設定查看。

若校驗碼不符，或 macOS 提示 App 已損壞、會損壞電腦或含有惡意軟體，**請停止安裝**。請勿強制打開或關閉 Gatekeeper。詳見 [Apple 的警告訊息說明](https://support.apple.com/zh-tw/102445)。

## 快速開始

### 先選你想做的事

| 我想要… | 選單列怎麼選 | v0.7.0 需要什麼 |
| --- | --- | --- |
| 在 Mac 看 iPad 畫面 | 通用控制 → ⋯ → 單獨開啟預覽 | 已信任、解鎖的 iPad。USB 相容模式及 Wi-Fi 另需開發者模式與映像。只看畫面可選 USB 流暢模式免開發者設定。不用開啟 QuickTime。 |
| 在預覽裡直接點按 iPad | 單獨開啟預覽 → 標題列的手指圖示 | iPad 開發者模式與開發者映像。 |
| 讓 Agent 操作 iPad | 通用控制 → 允許 Agent 操作 iPad | 可執行本機指令的 Agent。輸入操作需開發者模式與映像。 |
| 把 Mac 實體鍵鼠移到 iPad | 通用控制 | iPadOS 15.4 以上，兩台裝置均符合 [Apple 通用控制條件](https://support.apple.com/zh-tw/102459)。 |
| 將 Mac 桌面延伸或鏡像到 iPad | 延伸螢幕 | Mac 螢幕錄製權限、iPadOS 15 以上及 [OpenDisplay 接收端](https://apps.apple.com/app/id6780264891)。 |

### 安裝與登錄

1. 結束舊版和獨立執行的 Mac 版 OpenDisplay，避免兩個傳送端同時連線。新用戶請參考[首次安裝圖解](#首次安裝與開啟)。升級時請將 JAiPad 放在原本的安裝資料夾並開啟，裝置登錄與偏好設定會沿用。使用 Agent 腳本時，請一併更新[執行檔路徑](#agent-指令)。
2. 用支援資料傳輸的 USB 線接上 iPad。首次登錄時只接這一台行動裝置，解鎖 iPad 並選擇信任這部 Mac。
3. 點選 Mac 選單列圖示，選 **更多操作（⋯）→ 登錄 iPad…**。看到 **USB · 已解鎖** 後，依上表選擇模式。
4. 第一次使用可先選 **通用控制 → 更多操作（⋯）→ 單獨開啟預覽**。看到 iPad 畫面就能確認 USB 預覽正常，這一步不會開放 Agent 存取。

在 **JAiPad** 選單面板右上角，點齒輪開啟 **設定…**，點波形圖示開啟 **連線資訊**。將游標停在圖示或連線狀態上可查看說明。點 Agent 旁的 ⓘ 可展開或收合存取說明。

**設定… → 一般 → 語言** 預設跟隨系統，不支援時使用英文。可隨時切換繁體中文、简体中文、English、日本語、한국어、Español、Русский、Français。切換會立即生效並保留連線。

### USB 優先，自動切換 Wi-Fi

1. 初次設定時用 USB 接上已登錄的 iPad 並解鎖。讓兩台裝置連上同一個可信任的私人網路。在 **設定… → 裝置與連線** 開啟 **允許 Wi-Fi 自動連線**，確認後也會啟用 Finder 的「連上 Wi-Fi 時顯示此 iPad」。
2. 插著線時優先用 USB。拔線後，App 只會連回同一台已配對的 iPad。插回時自動回到 USB。可從選單列或 **連線資訊** 查看目前的連線方式。切換時畫面可能短暫停頓，無須重新選擇模式。
3. Wi-Fi 預覽、觸控和 Agent 需要先用 USB 完成[開發者設定](#第一次啟用輸入)。Wi-Fi 固定逐張取圖，插回 USB 後套用所選的預覽模式。切換後保留原本的前景或背景選擇，舊的操作憑證失效，請重新讀取畫面。通用控制的鍵鼠連線由 macOS 管理，USB 亮屏仍需接線。

**只在可信任的私人網路開啟。** OpenDisplay 的區網串流沒有加密或驗證。離開可信任網路前，請關閉自動連線。若也要停用 Finder 的無線顯示，請到 Finder 另行取消勾選。更換登錄裝置後需重新啟用。

## 預覽與 Agent

### 選擇 USB 預覽模式

在 **設定… → 裝置與連線 → USB 預覽模式** 選擇。新安裝和首次升級預設使用 **相容**，之後會記住你的選擇。

| 模式 | 適用情境 | 注意事項 |
| --- | --- | --- |
| **相容** | 希望保留 iPad 喇叭聲音，或主要讓 Agent 辨識和操作 | idevice 逐張取圖，更新較慢。需要[開發者模式與映像](#第一次啟用輸入)。 |
| **流暢** | 希望更快看到畫面變化，或只想看畫面且不想開啟開發者模式 | 使用 USB 系統擷取。iPad 可能把音訊送到「系統擷取」，導致喇叭暫時無聲。Mac 不播放該音訊。 |

啟用 Hardened Runtime 的版本首次使用 **流暢** 時，macOS 可能詢問是否允許使用相機。JAiPad 透過系統影像擷取介面讀取已登錄 iPad 的 USB 畫面。如果不想授權，可繼續使用 **相容**。若授權時預覽已逾時，請重新開啟預覽或 Agent。

切換時，現有的 USB 預覽會短暫停頓。App 保留單獨預覽、Agent 存取和前景或背景選擇，待新畫面到達後才恢復操作。切換前的操作憑證會失效。相容模式無法啟動時不會自行切到流暢模式。這項設定不影響 Wi-Fi 預覽、通用控制鍵鼠或延伸與鏡像串流。

### 只看畫面或自己操作

在 **通用控制** 模式選 **更多操作（⋯）→ 單獨開啟預覽**。拖曳視窗邊緣調整大小，按圖釘可置頂。若只看畫面且未開啟開發者模式，請先選 **流暢**。

按預覽標題列的 **手指圖示**，完成下方的首次設定。看到 **iPad · 觸控中** 後，就能直接點按、長按或拖曳滑動。單次觸控最長 4 秒。先點進輸入欄位，再用 Mac 鍵盤輸入小寫英文字母、數字或空格。實際字元由 iPad 輸入法決定。

再按一次手指圖示即可停止手動觸控。若同時開著 Agent，這個按鈕只影響你的手動操作。

### 第一次啟用輸入

USB 相容預覽、Wi-Fi 預覽、手動觸控、Agent 輸入與自動開啟 OpenDisplay 共用以下設定。這些功能仍屬實驗性質，目標為 iPadOS 17 以上，已在 iPadOS 17.7.12 實測。

1. 在 iPad 的 **設定 → 隱私權與安全性 → 開發者模式** 開啟開關，依提示重新啟動並確認。若找不到開關，在 Mac 的提示中選 **顯示開關**，再回 iPad 自行啟用。
2. 重新解鎖並保持 USB 連線，重試原來的操作。若 iPad 已掛載開發者映像，App 會直接使用。
3. 若出現 **要準備 iPad 開發者映像嗎？**，先閱讀[下載與簽發說明](#隱私與資料儲存)，同意後選 **準備映像**。首次準備可能需要網路。取消或失敗時仍可選用 USB 流暢模式觀看預覽，延伸螢幕也可手動開啟接收端。

### 讓 Agent 操作

1. 在 **通用控制** 模式開啟 **允許 Agent 操作 iPad**。這會開放[本機指令介面](#agent-指令)。請在你使用的 Agent 中下達任務，開關本身不會啟動 AI 或自動操作。
2. 選擇 **前景預覽** 或 **背景執行**。首次預設顯示預覽，之後記住上次選擇。兩者共用目前連線的畫面來源，切換時不必重新連線。從單獨預覽開啟 Agent 會保留視窗。
3. 面板顯示 **已就緒** 後，Agent 就能讀取畫面和送出操作。顯示 **僅供預覽** 時仍能讀取畫面，但無法送出觸控或鍵盤輸入。

> [!IMPORTANT]
> **關閉預覽視窗會切到背景，Agent 仍能操作實體 iPad。** 開放期間，同一 Mac 使用者帳號下的其他程式也能透過本機介面存取畫面、文字及可用的控制功能。處理敏感內容前，請先關閉 Agent。

| 想做的事 | 操作 |
| --- | --- |
| 隱藏視窗，讓 Agent 繼續 | 選 **背景執行** 或關閉預覽視窗。 |
| 重新觀看 Agent 操作 | 選 **前景預覽**。 |
| 停止 Agent，自己繼續看 | 選 **更多操作（⋯）→ 停止 Agent，改為僅預覽**。 |
| 停止擷取並撤銷存取 | 關閉 **允許 Agent 操作 iPad** 或選 **更多操作（⋯）→ 全部停止**。 |

切換到延伸螢幕、偵測到 iPad 鎖定、連線中斷且無法接手、來源驗證失敗或 Mac 睡眠時，預覽與 Agent 會停止。重新連線或啟動 App 後，需手動開啟。

**第一次試用**　先在 iPad 打開「時鐘 → 世界時鐘」，選擇前景預覽，再把下列任務交給能執行 Mac 本機指令的 Agent。

> 請依照 README 的 Agent 指令讀取 iPad 畫面。確認在「世界時鐘」後，切到「碼錶」，再切回「世界時鐘」。每一步都重新讀取畫面確認結果。不要啟動計時或儲存截圖。看不清目標時請停止。

## 通用控制

選 **通用控制**，把 Mac 滑鼠移過與 iPad 相鄰的螢幕邊緣，就能在 iPad App 中使用實體鍵盤和滑鼠。這條連線由 macOS 管理，可以和有線或無線預覽一起使用。

點波形圖示開啟 **連線資訊**，可查看 macOS 回報的鍵鼠狀態、App 與 iPad 的連線、畫面預覽和 Agent 狀態。USB 或 Wi-Fi 只表示 App 的連線方式，無法據此判斷鍵鼠的傳輸路徑。解析度、編碼和即時傳輸數據只在延伸或鏡像串流時顯示。**複製診斷資訊** 會使用目前顯示的欄位。

| 面板狀態 | 意義與下一步 |
| --- | --- |
| 通用控制已啟用 | 系統開關已開，尚未確認鍵鼠連線。先試著把游標移到 iPad。 |
| 鍵鼠尚未連線 | 最近的系統連線清單為空。按 **重新連結⋯**，到「顯示器」按 **＋ → 將鍵盤和滑鼠連結到**，選取 iPad。 |
| 通用控制已連線 | macOS 偵測到連線。按右側的鏈結圖示（**檢查連結**）查看排列。若附近有多台裝置，請實際移入目標 iPad 確認。 |

App 會依模式、裝置連線和鎖定狀態調整這個 Mac 帳號的通用控制開關，其他鄰近裝置也可能受影響。從 **更多操作（⋯）→ 結束 JAiPad** 正常退出時，App 會還原先前設定，並保留你另行做的變更。若曾強制結束，請到 **系統設定 → 顯示器 → 進階⋯** 檢查。

## 延伸與鏡像

1. 在 iPad 安裝並開啟 [OpenDisplay](https://apps.apple.com/app/id6780264891)，保持在前景。Mac 已內建 [OpenDisplay v1.37.1 傳送端](https://github.com/peetzweg/opendisplay/tree/v1.37.1)。
2. 在 Mac 開啟 **設定… → 系統權限 → 螢幕錄製 → 允許…**，授權「JAiPad」並依系統提示重啟。只有需要在 iPad 上觸控操作 Mac 延伸桌面時，才需另開 **輔助使用**。
3. 選 **延伸螢幕**。送出第一個影格後，將游標停在「延伸螢幕已連接」上，可查看傳輸解析度、編碼和畫質。打開 **連線資訊** 可查看實際送出影格率、傳輸量和重連次數。桌面靜止時，送出速率可能很低。
4. 在 **設定… → 顯示器** 調整桌面大小及相對位置，或選 **鏡像輸出** 並指定來源。鏡像會顯示該螢幕的內容。若指定來源離線，需重新選擇。切回 **通用控制** 會停止傳送。

**自動開啟接收端** 預設關閉。完成[首次輸入設定](#第一次啟用輸入)後，勾選 **設定… → 自動化 → 自動開啟 iPad 上的 OpenDisplay**。下次切換至延伸螢幕並解鎖時，App 會嘗試開啟已登錄 iPad 上的 OpenDisplay。更換登錄裝置後需重新啟用。

<details>
<summary>畫質、插線動作、重試與快捷鍵</summary>

- **顯示器** 可選相鄰螢幕與未占用的方向、還原上次移動，或按 **排列顯示器…** 微調。延伸桌面可跟隨 iPad 旋轉。
- **畫質與效能** 提供最佳畫質、平衡和低延遲。變更畫質或顯示方式會重建連線。
- **自動化** 可設定登入啟動、恢復延伸螢幕提示，或指定接線時沿用上次模式、延伸螢幕、通用控制或等待手動選擇。新設定在下次接線或啟動時生效，解鎖不會覆蓋手動選擇。
- **自動重試** 可設 1 至 5 次及重試間隔，並選擇用盡後切回通用控制。連線失敗或準備超過 35 秒後才進入重試流程。若已停止分享、缺少錄製授權、鏡像來源離線或 iPad 鎖定，App 不會強制重試。
- **快捷鍵** 可選 `Control + Option + Command` 搭配 `I`、`D`、`U` 或 `M` 切換兩種模式。登入啟動、全域快捷鍵和額外重試預設關閉。面板支援 `Tab`、`Shift + Tab` 和 `Esc`。

</details>

<details>
<summary>選用 USB 自動亮屏（另需相容的集線器和 uhubctl）</summary>

**測試和亮屏都會短暫中斷該埠的 USB 供電及資料連線。備份、同步或更新期間請勿使用。** 此功能預設關閉，僅喚醒鎖定畫面，仍需自行解鎖。

1. 確認集線器支援單埠電源切換、可依相同序號唯一配對 USB 2／3 控制器，且另一個控制器的對應埠未接其他裝置。參閱 [uhubctl 相容性說明](https://github.com/mvp/uhubctl#usb-30-duality-note)。
2. 從 Homebrew 或 MacPorts 標準路徑安裝 [uhubctl](https://github.com/mvp/uhubctl#installing)。使用 Homebrew 可執行 `brew install uhubctl`。
3. 在 **設定… → 裝置與連線 → USB 自動亮屏** 選 **測試並啟用…**。確認實體埠、保持接線、鎖定 iPad，待螢幕熄滅再按 **測試**。
4. App 會核對裝置與單一實體埠，短暫斷電並確認兩個控制器復電。親眼看到鎖定畫面自行亮起後才選 **有，啟用**。

啟用後，在鎖定時透過面板或快捷鍵選擇模式可嘗試亮屏。單純插線不會觸發。換埠、換集線器或復電失敗後，請重新測試。可在同一列選 **關閉**。

</details>

## 常見問題

| 遇到的情況 | 建議處理 |
| --- | --- |
| Apple 無法驗證 JAiPad 或開發者 | 請先核對下載來源與 SHA-256，再依[首次安裝圖解](#首次安裝與開啟)操作。 |
| 拔線後沒有接手 | 先確認兩台裝置在同一個可信任的私人網路。接回 USB 並解鎖，確認 Finder 的 Wi-Fi 顯示選項與 App 的自動連線都已開啟。如果只有無線預覽失敗，請接線確認開發者模式與映像可用。 |
| 看不到 iPad 或沒有預覽畫面 | 先解鎖並確認已信任 Mac，僅保留一台已登錄的 USB 行動裝置。確認線材可傳輸資料，重新開啟預覽。 |
| USB 預覽時 iPad 喇叭沒聲音 | 把 **USB 預覽模式** 改成 **相容**，或停止預覽與 Agent。只關閉視窗時，Agent 仍可能在背景擷取。 |
| 能看見畫面，卻無法點按 | 單獨預覽要按標題列的手指圖示。看到 **僅供預覽** 時，檢查開發者模式與映像，再按警告圖示重連。 |
| 旋轉後點不到目標 | 放開滑鼠，等預覽轉正，確認 iPad 控制中心的旋轉鎖定。App 依介面方向換算四種方向的座標，方向和影像比例不符時會暫停觸控。 |
| 預覽正常，滑鼠卻無法跨屏 | 預覽影像與實體鍵鼠連線各自運作。依[通用控制](#通用控制)的步驟重新連結，確認顯示器排列。 |
| 延伸桌面沒出現 | 確認 Mac 已允許螢幕錄製，手動把 iPad 上的 OpenDisplay 切到前景，在面板按 **重新連線**。 |
| 需要輸入中文或手寫 | `text` 只支援小寫英文字母、數字和空格。可在 iPad 切換輸入法，用預覽拖曳書寫。辨識結果由 iPad 決定。 |

## Agent 指令

先開啟 **允許 Agent 操作 iPad**。下列指令只查詢狀態和辨識畫面。若安裝在系統的「應用程式」，請將 `$HOME/Applications` 改為 `/Applications`。

```sh
app="$HOME/Applications/JAiPad.app/Contents/MacOS/JAiPad"
"$app" --agent status
"$app" --agent ocr
```

| `--agent` 後的指令 | 輸入與輸出 |
| --- | --- |
| `status` | 回傳顯示模式、視窗是否可見、影格序號、尺寸及 `input` 狀態。 |
| `ocr` | 用本機 Vision 辨識最新影格。JSON 包含 `items` 中的文字與中心點、`width`、`height`、`processingMs` 和單次操作票號 `ticket`。 |
| `frame` | 將原尺寸 JPEG 寫到標準輸出，含 `ticket` 的 JSON 寫到標準錯誤。請用程式接收二進位資料。 |
| `tap TICKET X Y` | 點按指定位置。 |
| `swipe TICKET X Y X2 Y2` | 從第一點滑到第二點。 |
| `text TICKET` | 先選好輸入欄位，再從標準輸入讀取 1 至 16 個支援字元，不加換行。 |
| `home TICKET` | 回到 iPad 主畫面。重新讀取畫面後，可點選其他 App。 |

**每次操作都先讀取畫面，確認目標，送出一次指令，再讀取畫面確認結果。** 座標以目前取得的 iPad 影像左上角為原點，單位為像素。縮放預覽視窗不會改變這套座標。`sent: true` 表示已送出指令，仍需確認 iPad 的實際反應。

`TICKET` 來自最近一次 `ocr` 或 `frame`，最長有效 20 秒且只能用一次。重新讀取、手動輸入、影像尺寸變更或關閉存取都會使舊票號失效。畫面內容可能在期限內改變。收到 `read a fresh frame` 或 `interrupted` 時，先重新辨識，避免重複操作。

## 隱私與資料儲存

- **影像與控制**　App 只接受唯一相符且已解鎖的登錄裝置。有線預覽會核對 USB 埠，無線連線會核對配對身分。預覽影格只在記憶體中處理，不錄音、不儲存影像或辨識文字。Agent 透過同一帳號的本機 Unix socket 連線，沒有網路控制埠。呼叫端可自行儲存或傳送取得的內容。
- **下載與簽發**　經同意後，App 會視需要從 GitHub 上的 [DeveloperDiskImage](https://github.com/doronz88/DeveloperDiskImage) 下載 `27C47` 的三個檔案，逐一核對預設的 SHA-256，快取至 `~/Library/Caches/io.github.jamisonwen07.ipad-usb-modes/DDI`。若裝置缺少適用的簽發資料，會透過 HTTPS 將晶片識別碼（ECID）、硬體資訊、一次性驗證值及映像摘要送交 Apple 簽發。此流程不會上傳畫面或配對檔。
- **本機紀錄**　裝置識別碼、已驗證的 USB 埠、語言和顯示設定保存在本機。通用控制狀態只查詢目前服務最近 30 分鐘的連線清單事件，不保存事件或裝置名稱。App 不傳送遙測。**複製診斷資訊** 不包含裝置識別碼、桌面內容或日誌。
- **移除**　正常結束 App 後將它移除。若要一併清除登錄和偏好設定，可執行 `defaults delete io.github.jamisonwen07.ipad-usb-modes`。開發者映像快取可另行移除。

## 開發與驗證

[USBPreview.swift](Sources/USBPreview.swift) 管理預覽與連線切換，[DeviceFrameStream.swift](Sources/DeviceFrameStream.swift) 負責相容模式與 Wi-Fi 逐張取圖，[PreviewAgent.swift](Sources/PreviewAgent.swift) 提供本機指令入口，[InputBridge](InputBridge/) 透過 idevice 傳送操作。Mac 畫面由[內建 OpenDisplay](Vendor/OpenDisplay/README.md) 傳往 iPad。系統更新可能影響虛擬顯示器、通用控制或開發者服務。

**實測範圍**　Apple 晶片 Mac 搭配第 6 代 iPad（iPadOS 17.7.12），已測試前景與背景操作、跨 App 切換、自動開啟 OpenDisplay、延伸桌面及切回通用控制。已在限制存取 Xcode 的環境下驗證控制程序能連線，並另外驗證映像下載。尚未在從未安裝 Xcode 的 Mac 搭配無簽發快取的 iPad 上，完整測試整合版的首次設定。Intel 已完成編譯和簽章檢查，尚未實機驗證。

<details>
<summary>從原始碼建置與固定簽署</summary>

建置需要 Xcode（macOS SDK、Swift、Clang）、Python 3、Rust stable 和 Cargo。首次建置需連網取得鎖定版本的相依套件。使用 rustup 時，先加入兩種架構。下列指令可在原始碼根目錄執行，無需個人簽章。

```sh
rustup target add aarch64-apple-darwin x86_64-apple-darwin
make binary
make test
make test-input
```

從乾淨的 Git 工作目錄執行 `make release` 可在本機測試、封裝並驗證 DMG、原始碼 ZIP 和 SHA-256 校驗碼，不會送交 Apple 或上傳 GitHub。正式公證使用獨立指令，詳見[自動化發行與單獨建置](BUILD-PUBLIC.md)。個人建置請依下列流程，簽章可能顯示姓名和帳號信箱，請勿公開散布。

1. 在 **Xcode → Settings → Apple Accounts → Manage Certificates** 建立 Apple Development 憑證。用 `security find-identity -v -p codesigning` 確認。[Apple 憑證管理說明](https://developer.apple.com/documentation/xcode/sharing-your-teams-signing-certificates)
2. 執行一次 `make pin-signing`。有多張憑證時用 `make pin-signing IDENTITY=完整指紋`。本機 `.signing-identity` 僅保存公開指紋，私鑰留在鑰匙圈。
3. 執行 `make check-signing`，再執行 `make universal`。輸出為 `build/JAiPad.app`，不會自動安裝。只需目前架構的主程式時可執行 `make`。
4. 升級前執行 `make verify-update` 和 `make test-signing`。預設比較 `~/Applications/JAiPad.app`。若裝在其他位置，建置和驗證時都加上 `INSTALLED_APP="/Applications/JAiPad.app"`，並依實際路徑調整。

本機與公開版封裝都會為主程式及 `PreviewInput` 啟用 Hardened Runtime，並逐一驗證每個架構。更新時可從未啟用的舊版升級。本機封裝另會檢查憑證鏈、指紋、App 識別碼和雙向指定要求。若從臨時簽署轉移或更換憑證，先核對來源並保留可還原的舊版，用另行簽署的副本測試移轉。詳見 [Apple 簽署要求](https://developer.apple.com/documentation/technotes/tn3127-inside-code-signing-requirements/)。

原位更新後，檢查圖形 App 首次啟動日誌的 `screenRecording=allowed`、系統權限頁面及實際送出的影格。`--status` 無法確認圖形 App 的錄製授權。若 macOS 要求重新授權，請核對簽章與路徑，依提示操作。

</details>

<details>
<summary>測試、診斷與手動比對上游</summary>

| 指令 | 檢查範圍 |
| --- | --- |
| `make check-localizations` | 八種語言的翻譯鍵、格式參數與 App 名稱。 |
| `make test` | USB、語系、座標、Agent 票號、模式、版面、串流生命週期與重試。 |
| `make test-input` | Rust 輸入程序與開發者映像相關測試。 |
| `make check-image-source` | 連網下載並驗證三個映像檔案，不連接 iPad、不申請簽發。 |
| `make test-video` | 合成影格編碼與本機接收端的握手、影格及斷線。 |
| `make test-ui` | 在圖形工作階段檢查選單、設定和鍵盤焦點。輸出 `build/panel*.png` 和 `build/settings*.png`。 |
| `make check-opendisplay` | 手動更新上游參照並比對差異。已有上游倉庫時可用 `./Scripts/check-opendisplay.sh --offline`，不自動合併。 |

執行檔支援唯讀的 `--status` 和 `--usb-wake-check`。`--status` 顯示連線方式與自動連線設定，`--agent status` 的 `transport` 顯示 Agent 正在使用的 `usb` 或 `wifi`，`capture` 顯示逐張取圖 `idevice` 或流暢擷取 `system`。實機驗收請分別檢查觸控與方向、實際傳送影格、實體鍵鼠跨屏及拔插重連。自動開啟和 USB 亮屏需分開測試。

</details>

## 授權與支持

本整合版採用 [GPL 第 3 版](LICENSE)，原有程式碼保留 [MIT 聲明](LICENSE-MIT)。OpenDisplay © 2026 Philip Poloczek。idevice 採 MIT 授權。詳見[第三方聲明](ThirdPartyNotices.txt)。散布二進位檔時，請一併提供完整的對應原始碼與建置檔。

如果這個工具對你有幫助，歡迎[透過 PayPal 請我喝杯咖啡](https://www.paypal.com/ncp/payment/UPGA5UCMDSC2C)，支持開發與維護。

<a href="https://www.paypal.com/ncp/payment/UPGA5UCMDSC2C"><img src=".github/assets/paypal-qr.png" alt="掃描 QR Code，透過 PayPal 贊助 JAiPad" width="156"></a>
