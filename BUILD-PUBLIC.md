# 公開測試版建置 · Building the public app

## 繁體中文

在 Mac 上安裝包含 macOS SDK、Swift、Clang 和 Python 3 的 Xcode。另需 Rust stable、Cargo 及兩個目標（`rustup target add aarch64-apple-darwin x86_64-apple-darwin`）。首次建置需連網。發行前請確認開發者映像的取得授權與第三方授權聲明。App 不打包映像或個人票證。在原始碼根目錄執行以下指令。

```sh
./Scripts/public-app.sh
```

指令會檢查所有語系，編譯 arm64 和 x86_64，並建立獨立的 Universal App。腳本會移除主程式及 PreviewInput 的除錯資訊，驗證兩種架構的臨時簽章，若仍偵測到本機使用者或建置路徑就停止。輸出位於新的 `build/public.XXXXXX/` 目錄，最後一行會印出 App 路徑。這個流程不讀取個人簽署設定，也不覆蓋已安裝的 App。此版本未經 Apple 公證。

製作發行映像時，將這份 App、指向 `/Applications` 的捷徑、相同版本的完整原始碼 ZIP、`LICENSE`、`LICENSE-MIT` 和 `ThirdPartyNotices.txt` 一起放入唯讀 DMG。將 `.github/assets/first-launch-zh-Hant.png` 和 `.github/assets/first-launch-en.png` 複製到映像檔根目錄，分別命名為 `01 首次安裝.png` 和 `02 Install JAiPad.png`，方便離線閱讀。編譯器、SDK 和簽署差異可能導致檔案校驗碼不同。

## English

Install Xcode with the macOS SDK, Swift, Clang and Python 3. Install stable Rust and Cargo with both targets (`rustup target add aarch64-apple-darwin x86_64-apple-darwin`). The initial build requires internet access. Verify image sourcing rights and third-party notices before distribution. Developer images and personal tickets are not bundled. Run the following command from the source root.

```sh
./Scripts/public-app.sh
```

The script checks all languages, builds arm64 and x86_64, and assembles a separate Universal app. It strips debug information from the main executable and PreviewInput, verifies ad hoc signing for both architectures, and stops if it detects local user or build paths in either executable. The final line prints the app path in a new `build/public.XXXXXX/` directory. It leaves your installed app and personal signing configuration untouched. The public build is unnotarized.

Include this app, a symlink to `/Applications`, a ZIP of the complete matching source, `LICENSE`, `LICENSE-MIT` and `ThirdPartyNotices.txt` in a read-only DMG. Copy `.github/assets/first-launch-zh-Hant.png` and `.github/assets/first-launch-en.png` to the root of the image as `01 首次安裝.png` and `02 Install JAiPad.png` for offline viewing. Compiler, SDK and signing differences may change the file checksums.
