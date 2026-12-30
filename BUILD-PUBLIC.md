# JAiPad 建置與發行 · Building and releasing JAiPad

## 繁體中文

在 Mac 上安裝包含 macOS SDK、Swift、Clang 和 Python 3 的 Xcode。另需 Rust stable、Cargo 及兩個目標（`rustup target add aarch64-apple-darwin x86_64-apple-darwin`）。首次建置需連網。發行前請確認開發者映像的取得授權與第三方授權聲明。App 不打包映像或個人票證。

### 本機演練

在有圖形工作階段的 Mac 上，從乾淨的 Git 工作目錄執行 `make release`（同 `make release-dry-run`）。它不讀取個人簽署設定、不送交公證，也不會修改安裝版、標籤或 GitHub。只想驗證流程邏輯可執行 `make test-release`，測試以模擬回覆代替 Apple 服務。

流程會讀取 HEAD 的 `Info.plist`，從同一提交封存原始碼並在獨立目錄解壓。接著執行發行、裝置、串流、八語介面測試，建置臨時簽署的 Universal App，製作唯讀 DMG 並重新掛載驗證。請勿從 GitHub 自動產生的 ZIP 執行發行流程，缺少 Git 歷史時可使用下方的單獨建置指令。

每次執行會在 `build/releases/` 建立新目錄。`local-` 開頭是未公證的演練版。只有通過所有檢查才會出現 `assets/`，內含 `JAiPad-v<版本>-universal.dmg`、`JAiPad-v<版本>-source.zip` 和 `SHA256SUMS.txt`。在該目錄執行 `shasum -a 256 -c SHA256SUMS.txt` 可重新核對。上傳前確認 `build.json` 記載的提交與版本，另行檢查附件個資及授權。不要分享整個批次目錄、送件紀錄或鑰匙圈資料。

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

Install Xcode with the macOS SDK, Swift, Clang and Python 3. Install stable Rust and Cargo with both targets (`rustup target add aarch64-apple-darwin x86_64-apple-darwin`). The initial build requires internet access. Verify image sourcing rights and third-party notices before distribution. Developer images and personal tickets are not bundled.

### Local rehearsal

Run `make release` (alias for `make release-dry-run`) from a clean Git checkout on a Mac with a GUI session. It uses ad hoc signing, leaves personal signing settings and installed apps alone, and never submits to Apple or changes Git tags or GitHub. For offline workflow tests using simulated Apple responses, run `make test-release`.

The pipeline reads the version from the committed `Info.plist`, archives HEAD and builds from that exact ZIP in an isolated directory. It runs release, device, video and localized UI tests, builds the Universal app, creates a read-only DMG and mounts it for verification. Without a Git checkout, use the standalone app build below.

Each run creates a unique directory under `build/releases/`. The `local-` prefix identifies an unnotarized rehearsal. Only a successful run produces `assets/` containing `JAiPad-v<version>-universal.dmg`, `JAiPad-v<version>-source.zip` and `SHA256SUMS.txt`. Run `shasum -a 256 -c SHA256SUMS.txt` there to recheck the files. Confirm the commit and version in `build.json` and review the assets for privacy and licensing before publication. Keep submission records, the rest of the run directory and Keychain data private.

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
