# JAiPad 開發與發行 · Development and distribution

[繁體中文](#繁體中文) · [English](#english)

## 繁體中文

[使用指南](README.md) · [Agent 指令](docs/AGENT.md#繁體中文) · [上游維護](Vendor/OpenDisplay/README.md#繁體中文) · [本機演練](#本機演練) · [個資檢查](#發行前的個資檢查) · [正式發行](#developer-id-正式發行)

本文件適用於 `main`。若要重建 [v0.7.0 建置 20](https://github.com/jamisonwen07/ipad-usb-modes/releases/tag/v0.7.0)，請下載該版的 `JAiPad-v0.7.0-source.zip`，依封存檔內的建置文件操作。原標籤為建置 19。

### 本機開發

[USBPreview.swift](Sources/USBPreview.swift) 管理預覽與連線切換，[DeviceFrameStream.swift](Sources/DeviceFrameStream.swift) 負責相容模式與 Wi-Fi 逐張取圖，[PreviewAgent.swift](Sources/PreviewAgent.swift) 提供本機指令入口，[InputBridge](InputBridge/) 透過 idevice 傳送操作。Mac 畫面由[內建 OpenDisplay](Vendor/OpenDisplay/README.md) 傳往 iPad。系統更新可能影響虛擬顯示器、通用控制或開發者服務。

建置需要 Xcode（macOS SDK、Swift、Clang）、Python 3、Rust stable 和 Cargo。首次建置需連網取得鎖定版本的相依套件。使用 rustup 時，先加入兩種架構。下列指令可在原始碼根目錄執行，無需個人簽章。

```sh
rustup target add aarch64-apple-darwin x86_64-apple-darwin
make binary
make test
make test-input
```

`make binary` 只編譯目前架構的主程式。如需不含個人簽章的完整 App，請用[單獨建置流程](#單獨建置未公證的-app)。發行前請確認開發者映像的取得授權與第三方授權聲明。App 不打包映像或個人票證。

### 個人開發版與升級

Apple Development 簽章可能顯示姓名及帳號信箱。請將這份 App 留在本機。

1. 在 **Xcode → Settings → Apple Accounts → Manage Certificates** 建立 Apple Development 憑證。用 `security find-identity -v -p codesigning` 確認。[Apple 憑證管理說明](https://developer.apple.com/documentation/xcode/sharing-your-teams-signing-certificates)
2. 執行一次 `make pin-signing`。有多張憑證時用 `make pin-signing IDENTITY=完整指紋`。本機 `.signing-identity` 僅保存公開指紋，私鑰留在鑰匙圈。
3. 執行 `make check-signing`，再執行 `make universal`。輸出為 `build/JAiPad.app`，不會自動安裝。若只需目前架構的主程式搭配完整 App 封裝，可執行 `make`。
4. 升級前執行 `make verify-update` 和 `make test-signing`。預設比較 `~/Applications/JAiPad.app`。若裝在其他位置，建置和驗證時都加上 `INSTALLED_APP="/Applications/JAiPad.app"`，並依實際路徑調整。

目前分支的本機與公開版封裝都會為主程式及 `PreviewInput` 啟用 Hardened Runtime，並逐一驗證每個架構。本機封裝另會檢查憑證鏈、指紋、App 識別碼和雙向指定要求。若從臨時簽署轉移或更換憑證，先核對來源並保留可還原的舊版，用另行簽署的副本測試移轉。詳見 [Apple 簽署要求](https://developer.apple.com/documentation/technotes/tn3127-inside-code-signing-requirements/)。

啟用 Hardened Runtime 的版本首次使用 **流暢** 時，macOS 可能詢問是否允許使用相機。JAiPad 透過系統影像擷取介面讀取已登錄 iPad 的 USB 畫面。如果不想授權，可繼續使用 **相容**。若授權時預覽已逾時，請重新開啟預覽或 Agent。

原位更新後，檢查圖形 App 首次啟動日誌的 `screenRecording=allowed`、系統權限頁面及實際送出的影格。`--status` 無法確認圖形 App 的錄製授權。若 macOS 要求重新授權，請核對簽章與路徑，依提示操作。

### 測試與診斷

| 指令 | 檢查範圍 |
| --- | --- |
| `make check-localizations` | 八種語言的翻譯鍵、格式參數與 App 名稱。 |
| `make test` | USB、語系、座標、Agent 票號、模式、版面、串流生命週期與重試。 |
| `make test-input` | Rust 輸入程序與開發者映像相關測試。 |
| `make check-image-source` | 連網下載並驗證三個映像檔案，不連接 iPad、不申請簽發。 |
| `make test-video` | 合成影格編碼與本機接收端的握手、影格及斷線。 |
| `make test-ui` | 在圖形工作階段檢查選單、設定和鍵盤焦點。輸出 `build/panel*.png` 和 `build/settings*.png`。 |
| `make test-release` | 發行流程、憑證與附件個資檢查。模擬 Apple 回覆，不會送件。 |
| `make check-opendisplay` | 手動更新上游參照並比對差異。已有上游倉庫時可用 `./Scripts/check-opendisplay.sh --offline`，不自動合併。 |

執行檔支援唯讀的 `--status` 和 `--usb-wake-check`。`--status` 顯示連線方式與自動連線設定，`--agent status` 的 `transport` 顯示 Agent 正在使用的 `usb` 或 `wifi`，`capture` 顯示逐張取圖 `idevice` 或流暢擷取 `system`。實機驗收請分別檢查觸控與方向、實際傳送影格、實體鍵鼠跨屏及拔插重連。自動開啟和 USB 亮屏需分開測試。

[OpenDisplay 維護指南](Vendor/OpenDisplay/README.md#繁體中文)說明如何比對上游、保留本機修改及驗證更新。

### 本機資料與移除

預覽會核對 USB 埠或 Wi-Fi 配對身分。Agent 透過同一帳號的本機 Unix socket 連線，沒有網路控制埠。通用控制狀態只查詢目前服務最近 30 分鐘的連線清單事件，不保存事件或裝置名稱。

正常結束 JAiPad 後，若確定要刪除裝置登錄和所有偏好設定，可執行 `defaults delete io.github.jamisonwen07.ipad-usb-modes`。下次使用前需重新登錄。開發者映像快取位於 `~/Library/Caches/io.github.jamisonwen07.ipad-usb-modes/DDI`，可另行移除。重新準備映像時，App 會逐一核對 `27C47` 三個檔案的 SHA-256。

### 本機演練

在有圖形工作階段的 Mac 上，從乾淨的 Git 工作目錄執行 `make release`（同 `make release-dry-run`）。它不讀取個人簽署設定、不送交公證，也不會修改安裝版、標籤或 GitHub。只想驗證流程邏輯可執行 `make test-release`，測試以模擬回覆代替 Apple 服務。

流程會讀取 HEAD 的 `Info.plist`，從同一提交封存原始碼並在獨立目錄解壓。接著執行發行、裝置、串流、八語介面測試，建置臨時簽署的 Universal App，製作唯讀 DMG 並重新掛載驗證。請勿從 GitHub 自動產生的 ZIP 執行發行流程，缺少 Git 歷史時可使用下方的單獨建置指令。

每次執行會在 `build/releases/` 建立新目錄。`local-` 開頭是未公證的演練版。只有通過所有檢查才會出現 `assets/`，內含 `JAiPad-v<版本>-universal.dmg`、`JAiPad-v<版本>-source.zip` 和 `SHA256SUMS.txt`。在該目錄執行 `shasum -a 256 -c SHA256SUMS.txt` 可重新核對。上傳前確認 `build.json` 記載的提交與版本，另行檢查附件個資及授權。不要分享整個批次目錄、送件紀錄或鑰匙圈資料。

### 發行前的個資檢查

- `make release` 會檢查原始碼 ZIP、App 內的主程式、PreviewInput、資源與延伸屬性，再唯讀掛載 DMG 核對內容。演練版只接受臨時簽署的 App 及未簽署的 DMG。
- 設定下方的 `DEVELOPER_ID_SHA1` 後，執行 `make check-release-certificate` 可單獨檢查鑰匙圈中的公開憑證。只列出會公開的欄位類型，不印出原值。正式簽章會公開姓名或組織名、Team ID、憑證序號和效期，可能包含國家或地區代碼。若不接受這些揭露，請勿公開個人簽署版。
- 正式發行會先檢查指定憑證，再從兩個執行檔的各架構和 DMG 實際簽章核對憑證。遇到額外的身分欄位、信箱或主體別名就停止。送交 Apple 前以及附加票證後都會檢查附件，續跑時也會檢查最終副本。
- 重查本機已完成的批次可執行 `make check-release-privacy RUN=批次目錄名稱`。使用 `build/releases/` 下以 `local-` 或 `notarized-` 開頭的目錄名稱。正式版需指定原憑證指紋。上述兩個檢查指令都不會建置、申請憑證、送件或發布。

檢查會攔截常見的電子郵件、本機路徑、台灣手機號碼、裝置識別碼、私鑰與權杖格式，以及多餘檔案和異常連結。檢查 XML 和二進位 plist 時，會依 JAiPad 的裝置登錄、Wi-Fi 自動連線及自動開啟接收端設定鍵辨認已移除連字號的識別碼。

可選用 `PRIVACY_TERMS_FILE` 指向專案外的 UTF-8 純文字檔（可含 BOM），每行放一個需攔截的姓名、地址或其他字串，區分大小寫。若清單包含正式憑證上的姓名，正式流程也會停止。請勿把實際資料寫進測試或專案。

成功時僅在批次目錄寫入 `privacy-report.json`，記錄已檢查的項目、簽章類型和附件雜湊。檢查未通過時會停止，請先修正來源再重建。這些規則無法辨認所有姓名、圖片上的文字或編碼後的個資，發布前仍需人工檢視。只分享 `assets/` 中的三個附件。

### Developer ID 正式發行

**以下指令涉及 Apple 服務。** 確認要正式發行後才執行。個人 Developer ID 簽章可查到真實姓名。請使用既有的 Developer ID Application 憑證與私鑰，和本機開發用的 `.signing-identity` 分開。若尚無公證設定檔，用 `xcrun notarytool store-credentials JAiPad-notary` 依互動提示存入鑰匙圈。不要將密碼、金鑰或憑證檔放入專案。

1. 在本機執行 `security find-identity -v -p codesigning`，選出 **Developer ID Application** 的 40 位指紋。
2. 設定環境變數 `DEVELOPER_ID_SHA1` 為該指紋，`NOTARY_PROFILE` 為已有的鑰匙圈設定檔名稱。
3. 執行 **`make release-notarized`**。流程會依序加上安全時間戳並簽署 PreviewInput、App 和 DMG，確認身分與內容後，只將最外層的 DMG（含原始碼）送交 Apple。缺少憑證時直接停止。
4. 若已取得送件編號，等待逾時或驗證中斷時保留同樣的環境變數，執行 `make release-resume RUN=notarized-實際目錄名稱`。請使用終端機印出的完整目錄名稱，不含父路徑。此指令只查詢原送件，不重新上傳。若未取得編號，請先用 `xcrun notarytool history --keychain-profile "$NOTARY_PROFILE"` 確認是否已送出。

收到 `Accepted` 後，流程會比對送件編號、Apple 紀錄與原始 DMG 雜湊，在副本附加並驗證票證，通過 Gatekeeper 評估後重新驗證 DMG，再計算最終校驗碼。被拒時請檢查本機 `notary-log.json`，修正後重新建置。公證並不會自動發布到 GitHub。[Apple 封裝說明](https://developer.apple.com/documentation/xcode/packaging-mac-software-for-distribution) · [公證流程](https://developer.apple.com/documentation/security/customizing-the-notarization-workflow)

### 單獨建置未公證的 App

```sh
./Scripts/public-app.sh
```

指令會檢查所有語系，編譯 arm64 和 x86_64，並建立獨立的 Universal App。腳本會移除主程式及 PreviewInput 的除錯資訊，依序簽署 PreviewInput 和 App，並逐一驗證兩種架構的臨時簽章與 Hardened Runtime 旗標。若仍偵測到本機使用者或建置路徑就停止。輸出位於新的 `build/public.XXXXXX/` 目錄，最後一行會印出 App 路徑。這個流程不讀取個人簽署設定，也不覆蓋已安裝的 App。此版本未經 Apple 公證。

只有主程式使用 `JAiPad.entitlements` 的 Camera 權能，供 USB 流暢預覽使用。`PreviewInput` 不需要這項權能。可用 `./Scripts/verify-runtime.sh "/path/to/JAiPad.app"` 重新檢查兩個執行檔。

製作發行映像時，將這份 App、指向 `/Applications` 的捷徑、相同版本的完整原始碼 ZIP、`LICENSE`、`LICENSE-MIT` 和 `ThirdPartyNotices.txt` 一起放入唯讀 DMG。將 `.github/assets/first-launch-zh-Hant.png` 和 `.github/assets/first-launch-en.png` 複製到映像檔根目錄，分別命名為 `01 首次安裝.png` 和 `02 Install JAiPad.png`，方便離線閱讀。編譯器、SDK 和簽署差異可能導致檔案校驗碼不同。

## English

[User guide](README.en.md) · [Agent commands](docs/AGENT.md#english) · [Upstream maintenance](Vendor/OpenDisplay/README.md#english) · [Local rehearsal](#local-rehearsal) · [Privacy checks](#release-privacy-checks) · [Distribution](#developer-id-distribution)

This guide covers `main`. To rebuild [v0.7.0 build 20](https://github.com/jamisonwen07/ipad-usb-modes/releases/tag/v0.7.0), download `JAiPad-v0.7.0-source.zip` from that release and use the build instructions inside. The original tag points to build 19.

### Local development

[USBPreview.swift](Sources/USBPreview.swift) manages handoffs and USB video, [DeviceFrameStream.swift](Sources/DeviceFrameStream.swift) reads individual frames for USB Compatibility and Wi-Fi, [PreviewAgent.swift](Sources/PreviewAgent.swift) handles local commands and [InputBridge](InputBridge/) sends input through idevice. The [bundled OpenDisplay sender](Vendor/OpenDisplay/README.md#english) streams the Mac desktop to the iPad. OS updates may affect virtual displays, Universal Control and developer services.

Building requires Xcode with the macOS SDK, Swift and Clang, plus Python 3, stable Rust and Cargo. The first build needs internet access for pinned dependencies. If you use rustup, add both targets. Run these commands from the source root without a personal signing identity.

```sh
rustup target add aarch64-apple-darwin x86_64-apple-darwin
make binary
make test
make test-input
```

`make binary` builds just the main executable for the current architecture. For a complete app without a personal signature, use the [standalone build](#standalone-unnotarized-app). Verify image sourcing rights and third-party notices before distribution. The app does not bundle developer images or personal tickets.

### Personal development builds and upgrades

An Apple Development signature may reveal your name and account email address. Keep this build on your Mac.

1. Create an Apple Development certificate in **Xcode → Settings → Apple Accounts → Manage Certificates**. Check it with `security find-identity -v -p codesigning`. See [Apple’s certificate guide](https://developer.apple.com/documentation/xcode/sharing-your-teams-signing-certificates).
2. Run `make pin-signing` once. For multiple identities, use `make pin-signing IDENTITY=FULL_FINGERPRINT`. The local `.signing-identity` file contains only the public fingerprint. The private key stays in Keychain.
3. Run `make check-signing`, then `make universal`. The output is `build/JAiPad.app`. Installation is a separate step. Use `make` to package the app with a main executable for just the current architecture.
4. Before upgrading, run `make verify-update` and `make test-signing`. The reference app defaults to `~/Applications/JAiPad.app`. For a different location, pass `INSTALLED_APP="/Applications/JAiPad.app"` to both build and verification commands, adjusting the path as needed.

On this branch, local and public packaging enable Hardened Runtime for the main executable and `PreviewInput` and verify each architecture. Local packaging also checks the certificate chain, fingerprint, bundle identifier and designated requirements in both directions. When migrating from an ad hoc signature or changing certificates, verify the original, keep a recoverable copy and test with a separately signed copy. See [Apple’s code signing requirements](https://developer.apple.com/documentation/technotes/tn3127-inside-code-signing-requirements/).

On builds with Hardened Runtime, macOS may ask for camera access the first time you use **Smooth**. JAiPad uses the system video capture interface to read the registered iPad’s screen over USB. You can keep using **Compatibility** if you prefer not to grant access. If the preview times out during authorization, reopen the preview or turn Agent access back on.

After an in-place upgrade, check the GUI app’s first startup log for `screenRecording=allowed`, review Permissions and confirm that frames are actually sent. `--status` cannot confirm the GUI app’s recording permission. If macOS prompts again, check the signature and installation path and follow the prompt.

### Tests and diagnostics

| Command | Coverage |
| --- | --- |
| `make check-localizations` | Translation keys, format arguments and app names across eight languages. |
| `make test` | USB, localization, coordinates, Agent tickets, modes, display layout, stream lifecycle and retries. |
| `make test-input` | Rust tests for input and developer image handling. |
| `make check-image-source` | Downloads and verifies all three files without contacting an iPad or requesting a signing ticket. |
| `make test-video` | Synthetic video encoding, handshake, frames and disconnection with a local receiver. |
| `make test-ui` | Checks menus, settings and keyboard focus in a graphical session. Outputs `build/panel*.png` and `build/settings*.png`. |
| `make test-release` | Release workflow and certificate and artifact privacy checks. Uses simulated Apple responses without submitting anything. |
| `make check-opendisplay` | Manually refreshes and compares upstream references. With an existing checkout, use `./Scripts/check-opendisplay.sh --offline`. No automatic merges. |

The executable supports read-only `--status` and `--usb-wake-check` diagnostics. Use `--status` for connection and auto-connect settings. The `transport` field in `--agent status` reports the active Agent source as `usb` or `wifi`. The `capture` field reports `idevice` for individual frames or `system` for Smooth. On hardware, verify orientation and touch, actual frame transmission, physical keyboard and mouse movement between devices, and USB reconnection. Test automatic launch and USB wake separately.

The [OpenDisplay maintenance guide](Vendor/OpenDisplay/README.md#english) covers upstream comparisons, local changes to preserve and update checks.

### Local data and removal

Preview verifies the USB port or Wi-Fi pairing identity. The Agent connects through a local Unix socket for the same Mac account. The app opens no network control port. Universal Control status uses peer-list events from the current service within the last 30 minutes without saving events or device names.

Quit JAiPad normally. If you want to erase device registration and all preferences, run `defaults delete io.github.jamisonwen07.ipad-usb-modes`. You will need to register again. The developer image cache at `~/Library/Caches/io.github.jamisonwen07.ipad-usb-modes/DDI` can be removed separately. During image preparation the app checks all three `27C47` files against pinned SHA-256 digests.

### Local rehearsal

Run `make release` (alias for `make release-dry-run`) from a clean Git checkout on a Mac with a GUI session. It uses ad hoc signing, leaves personal signing settings and installed apps alone, and never submits to Apple or changes Git tags or GitHub. For offline workflow tests using simulated Apple responses, run `make test-release`.

The pipeline reads the version from the committed `Info.plist`, archives HEAD and builds from that exact ZIP in an isolated directory. It runs release, device, video and localized UI tests, builds the Universal app, creates a read-only DMG and mounts it for verification. Without a Git checkout, use the standalone app build below.

Each run creates a unique directory under `build/releases/`. The `local-` prefix identifies an unnotarized rehearsal. Only a successful run produces `assets/` containing `JAiPad-v<version>-universal.dmg`, `JAiPad-v<version>-source.zip` and `SHA256SUMS.txt`. Run `shasum -a 256 -c SHA256SUMS.txt` there to recheck the files. Confirm the commit and version in `build.json` and review the assets for privacy and licensing before publication. Keep submission records, the rest of the run directory and Keychain data private.

### Release privacy checks

- `make release` checks the source ZIP, app executables, resources and extended attributes, then mounts the DMG read-only to inspect its contents. Rehearsals require ad hoc app signatures and an unsigned DMG.
- Set `DEVELOPER_ID_SHA1` as described below and run `make check-release-certificate` to inspect the selected public certificate in Keychain. Output lists categories only. A signed release exposes the signer or organization name, Team ID, certificate serial number and validity dates, and may include a country code. Keep the signed build private if you cannot accept this disclosure.
- Formal runs check the selected certificate and the embedded certificates in both architectures of each executable and in the DMG. Extra subject fields, email addresses or subject alternative names stop the run. Checks apply before submission and after stapling, including on resume.
- Recheck a completed batch with `make check-release-privacy RUN=batch-directory-name`. Use a `local-` or `notarized-` directory name under `build/releases/`. Signed batches require the original fingerprint. Both check commands run without building, requesting certificates, submitting or publishing.

Checks cover common email addresses, local paths, Taiwanese mobile numbers, device identifiers, keys and tokens, unexpected files and unsafe links. When scanning XML and binary plists, the checker uses the JAiPad keys for device registration, Wi-Fi auto-connect and automatic receiver launch to identify device IDs stored without hyphens.

Optionally set `PRIVACY_TERMS_FILE` to a UTF-8 text file (with or without a BOM) outside the checkout with one case-sensitive value per line, for example a name or address. Listing the certificate holder's name also blocks the signed workflow. Keep private values out of the repository and tests.

A successful batch stores a local `privacy-report.json` with the checks, signature type and artifact hashes. If blocked, fix the source and rebuild. Manually review names, visible text in images and encoded data that pattern matching may miss. Only distribute the three files inside `assets/`.

### Developer ID distribution

**The following steps contact Apple.** Run them only when ready. A personal Developer ID signature reveals the signer’s name. Use an existing Developer ID Application identity separate from the local development pin. If necessary, store credentials interactively in Keychain with `xcrun notarytool store-credentials JAiPad-notary`. Keep passwords, private keys and certificates out of the project.

1. Use `security find-identity -v -p codesigning` locally to find the 40-digit fingerprint of your **Developer ID Application** identity.
2. Set `DEVELOPER_ID_SHA1` to that fingerprint and `NOTARY_PROFILE` to your existing Keychain profile name.
3. **`make release-notarized`** signs PreviewInput, the app and the DMG with secure timestamps in that order. It verifies the identity and contents before uploading only the outer DMG, including source, to Apple. A missing identity stops the run.
4. After obtaining a submission ID, resume a timeout or interrupted verification with the same environment and `make release-resume RUN=notarized-actual-directory-name`. Use the exact directory name printed by the tool, without its parent path. Resuming never resubmits. If there is no ID, check `xcrun notarytool history --keychain-profile "$NOTARY_PROFILE"` before retrying.

After `Accepted`, the workflow checks the job ID and original DMG hash against the Apple log, staples and validates a copy, checks Gatekeeper acceptance, re-verifies the image and generates the final checksums. On rejection, inspect the private `notary-log.json` before fixing and rebuilding. Publication to GitHub remains separate. [Apple packaging guide](https://developer.apple.com/documentation/xcode/packaging-mac-software-for-distribution) · [Notarization workflow](https://developer.apple.com/documentation/security/customizing-the-notarization-workflow)

### Standalone unnotarized app

```sh
./Scripts/public-app.sh
```

The script checks all languages, builds arm64 and x86_64, and assembles a separate Universal app. It strips debug information from both executables, signs PreviewInput before the app, and verifies the ad hoc signature and Hardened Runtime flag for each architecture of both executables. It stops if it detects local user or build paths. The final line prints the app path in a new `build/public.XXXXXX/` directory. It leaves your installed app and personal signing configuration untouched. The public build is unnotarized.

Only the main app uses the Camera entitlement in `JAiPad.entitlements` for Smooth USB preview. Keep it off `PreviewInput`. Run `./Scripts/verify-runtime.sh "/path/to/JAiPad.app"` to recheck both executables.

Include this app, a symlink to `/Applications`, a ZIP of the complete matching source, `LICENSE`, `LICENSE-MIT` and `ThirdPartyNotices.txt` in a read-only DMG. Copy `.github/assets/first-launch-zh-Hant.png` and `.github/assets/first-launch-en.png` to the root of the image as `01 首次安裝.png` and `02 Install JAiPad.png` for offline viewing. Compiler, SDK and signing differences may change the file checksums.
