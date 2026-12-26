# 公開測試版建置 · Building the public app

## 繁體中文

在 Mac 上安裝包含 macOS SDK、Swift、Clang 和 Python 3 的 Xcode。在原始碼根目錄執行以下指令。

```sh
./Scripts/public-app.sh
```

指令會檢查五種語系，編譯 arm64 和 x86_64，建立獨立的 Universal App，再對兩種架構驗證臨時簽章。輸出位於新的 `build/public.XXXXXX/` 目錄，最後一行會印出 App 路徑。這個流程不讀取個人簽署設定，也不覆蓋已安裝的 App。此版本未經 Apple 公證。

製作發行映像時，將這份 App、相同版本的完整原始碼 ZIP、`LICENSE`、`LICENSE-MIT` 和 `ThirdPartyNotices.txt` 一起放入唯讀 DMG。編譯器、SDK 和簽署差異可能導致檔案校驗碼不同。

## English

Install Xcode with the macOS SDK, Swift, Clang and Python 3. From the root of the source archive, run the following command.

```sh
./Scripts/public-app.sh
```

The script checks the five languages, builds both arm64 and x86_64, assembles a separate Universal app and verifies ad hoc signing for both architectures. The final line prints the app path in a new `build/public.XXXXXX/` directory. It leaves your installed app and personal signing configuration untouched. The public build is unnotarized.

To distribute it, include this app, a ZIP of the complete matching source, `LICENSE`, `LICENSE-MIT` and `ThirdPartyNotices.txt` in a read-only DMG. Compiler, SDK and signing differences may change the file checksums.
