# JAiPad Agent 指令 · Agent commands

[繁體中文](#繁體中文) · [English](#english)

## 繁體中文

先按[使用指南](../README.md#安裝與登錄)登錄並解鎖 iPad，在「通用控制」開啟 **允許 Agent 操作 iPad**。選 **前景預覽** 方便觀察，選 **背景執行** 則不顯示視窗。兩者使用同一份畫面。**僅供預覽** 時仍能讀取畫面，送出操作需要[開發者設定](../README.md#開發者設定)。

> [!IMPORTANT]
> 指令透過本機 Unix socket 連到執行中的 JAiPad。同一 Mac 帳號的其他程式也能存取。請只交由可信任的工具操作，避免把畫面或辨識結果寫入日誌。關閉視窗仍保留存取權。完成後請關閉 **允許 Agent 操作 iPad**。

### 確認連線與讀取畫面

以下指令查詢狀態並在 Mac 上辨識最新畫面，不會送出觸控或按鍵。若裝在個人的「應用程式」，請把第一行的 `/Applications` 改成 `$HOME/Applications`。

```sh
app="/Applications/JAiPad.app/Contents/MacOS/JAiPad"
"$app" --agent status
"$app" --agent ocr
```

`status` 的 `transport` 顯示目前使用 `usb` 或 `wifi`。`capture` 顯示逐張取圖 `idevice` 或流暢擷取 `system`。兩者都不代表通用控制的鍵鼠連線路徑。

### 指令與回傳值

| `--agent` 後的指令 | 輸入與輸出 |
| --- | --- |
| `status` | 回傳顯示模式、視窗是否可見、影格序號、尺寸及 `input` 狀態。 |
| `ocr` | 用本機 Vision 辨識最新影格。JSON 包含 `items` 中的文字與中心點、`width`、`height`、`processingMs` 和單次操作票號 `ticket`。 |
| `frame` | 將原尺寸 JPEG 寫到標準輸出，含 `ticket` 的 JSON 寫到標準錯誤。請用程式接收二進位資料。 |
| `tap TICKET X Y` | 點按指定位置。 |
| `swipe TICKET X Y X2 Y2` | 從第一點滑到第二點。 |
| `text TICKET` | 先選好輸入欄位，再從標準輸入讀取 1 至 16 個小寫英文字母、數字或空格，不加換行。 |
| `home TICKET` | 回到 iPad 主畫面。重新讀取畫面後，可點選其他 App。 |

### 確認每次操作

**每次操作都先讀取畫面，確認目標，送出一次指令，再讀取畫面確認結果。** 座標以目前取得的 iPad 影像左上角為原點，單位為像素。縮放預覽視窗不會改變這套座標。`sent: true` 表示已送出指令，仍需確認 iPad 的實際反應。

`TICKET` 來自最近一次 `ocr` 或 `frame`，從開始處理畫面起算，最長有效 20 秒且只能用一次。重新讀取、手動輸入、切換連線或預覽模式、影像尺寸變更或關閉存取都會使舊票號失效。畫面內容可能在期限內改變。收到 `read a fresh frame` 或 `interrupted` 時，先重新辨識，避免重複操作。

**第一次試用**　先在 iPad 打開「時鐘 → 世界時鐘」，選擇前景預覽，再把下列任務交給能執行 Mac 本機指令的 Agent。

> 請依照 這份指令指南讀取 iPad 畫面。確認在「世界時鐘」後，切到「碼錶」，再切回「世界時鐘」。每一步都重新讀取畫面確認結果。不要啟動計時或儲存截圖。看不清目標時請停止。

## English

[Register and unlock the iPad](../README.en.md#install-and-register), then turn on **Allow Agent to control iPad** in Universal Control. **Show Preview** and **Run in Background** use the same screen source. **View only** allows screen reads. Sending input requires [developer setup](../README.en.md#developer-setup).

> [!IMPORTANT]
> The CLI connects to the running JAiPad app over a local Unix socket. Other programs under the same Mac account can also use it. Choose a trusted client and keep screen data and recognized text out of logs. Closing the window leaves access on. Turn off **Allow Agent to control iPad** when finished.

### Check the connection and read the screen

These commands check status and recognize text locally without sending input. If you installed the app in your personal Applications folder, replace `/Applications` on the first line with `$HOME/Applications`.

```sh
app="/Applications/JAiPad.app/Contents/MacOS/JAiPad"
"$app" --agent status
"$app" --agent ocr
```

In the `status` response, `transport` reports `usb` or `wifi`. The `capture` field reports `idevice` for individual frames or `system` for Smooth. Neither field identifies the Universal Control keyboard and mouse route.

### Commands and output

| Command after `--agent` | Input and output |
| --- | --- |
| `status` | Returns display mode, window visibility, frame number, dimensions and `input` availability. |
| `ocr` | Runs Vision locally on the latest frame. JSON includes text and center points in `items`, plus `width`, `height`, `processingMs` and a single-use `ticket`. |
| `frame` | Writes a full-size JPEG to stdout and JSON with a `ticket` to stderr. Use a client that accepts binary output. |
| `tap TICKET X Y` | Taps a point. |
| `swipe TICKET X Y X2 Y2` | Swipes from the first point to the second. |
| `text TICKET` | Focus a text field first. Reads 1 to 16 lowercase English letters, digits or spaces from stdin without a trailing newline. |
| `home TICKET` | Returns to the iPad Home Screen. Read the screen again before tapping another app. |

### Verify each action

**Read the screen, confirm the target, send one action and read again to verify the result.** Coordinates are pixels from the top-left corner of the current iPad image. Resizing the preview leaves these coordinates unchanged. A response of `sent: true` confirms dispatch. Check the iPad screen for the outcome.

Replace `TICKET` with the value from the most recent `ocr` or `frame`. Each ticket is valid once for up to 20 seconds from the start of frame processing. Reading a new image, sending manual input, switching connections or capture modes, changing frame dimensions or revoking access invalidates the old ticket. Screen content can still change within that time. If you receive `read a fresh frame` or `interrupted`, check the screen before trying again to avoid repeating an action.

**Try it with Clock** — Open Clock → World Clock on your iPad, choose Show Preview and give this task to an Agent that can run commands on the Mac.

> Use this command guide to read the iPad screen. If World Clock is visible, switch to Stopwatch and then back to World Clock. Read the screen after each step to verify the result. Do not start the stopwatch or save screenshots. Stop if you cannot identify the target.
