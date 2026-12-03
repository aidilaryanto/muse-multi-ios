# Muse Multi — iOS Port (v1.3.1)

SwiftUI + WKWebView port of the Android app **Muse Multi** (`com.museai.container`),
a multi-account container for `https://muse.ai` with fully isolated sessions per profile.
Ported from Android v1.3.1 (Kotlin + Jetpack Compose, `androidx.webkit` ProfileStore).

> **UNVERIFIED — NOT COMPILED.** There is no Xcode or Swift toolchain in the VM
> where this was written (`swift` and `xcodebuild` are both absent), so this project
> has **never been built or run**. Byte counts below are file sizes only, never proof
> of compilation. Build it on a Mac with Xcode and report the first errors back.

## What was ported

Every feature from Android v1.3.1:

- **Multi-profile isolation** — one persistent `WKWebsiteDataStore(forIdentifier:)`
  (iOS 17+) + one `WKProcessPool` per account. Cookies, localStorage and cache are
  isolated per profile, exactly like Android's `ProfileStore`.
- **Home, 3 tabs** — Akun / Monitor / Sesi with the floating dark nav dock
  (badges: account count, muse.ai OK/!, warm count) and the yellow "Tambah" FAB
  on the Akun tab only.
- **Account cards** — initials tile, detected name, status badge, unread ✉ pill,
  approvals pill, VM pill incl. "Sesi Kedaluwarsa", Cookie Tersimpan, RAM Aktif,
  Weekly + Additional quota bars with reset text and "Permanen", opens count,
  compact duration, last-opened line, Buka button, usage-ratio bottom bar,
  rename / reset / delete with the exact Indonesian copy from Android.
- **Monitor** — meta strip, session-summary donut, MUSE OPS card (VM Live,
  Unread, Approval, expired, scheduled tasks per account), 7-day activity card
  (distribution bar + sparkline bars), telemetry KPI grid (probe tile is
  tappable to re-probe), quota summary per synced account.
- **Sessions** — RAM summary + "Bebaskan", warm tab cards (open + close),
  cookie-login cards (Reset), isolation footer.
- **Add account sheet** — label field (max 32 chars), 6 accent circles with
  check on the selected one, lock info box, "Buat & Buka Muse AI" button
  (disabled while the label is empty).
- **WebView workspace** — per-account isolated `WKWebView`, mint progress bar,
  draggable floating pill (collapsed: drag dot + accent dot + "Label • NN%",
  max 165 pt) expanding to the quick-bar (drag handle, back, label + muse.ai,
  account switcher menu, sync-quota, reload, collapse; second row Chats /
  Search / Settings chips that click `hatch-chat-switcher-trigger`,
  `hatch-nav-search`, `hatch-dock-more`). Pill position persists as x/y
  fractions in UserDefaults. Back goes back in the web view, otherwise home.
  Web-content-process termination drops that web view and bumps the render
  epoch so it is recreated.
- **Warm pool** — max 3 web views, LRU eviction, `__museSyncUsageNow(false)`
  on reuse of a warm web view.
- **Quota auto-sync** — `Resources/MuseObserver.js` is a faithful port of
  Android's `USAGE_OBSERVER_JS`: subscription RSC parsing, fallback action id
  `406cd44441421b58cea8309747129141947de9f499`, `/api/session` fetch hook,
  DOM fallback, MutationObservers, identity / approvals / scheduled-tasks
  detection, Notification hook, initial sync at 1400 ms. The only adaptation
  is the bridge: Android's `MuseContainerBridge` JavaScript interface is
  replaced by a shim at the top of the file that posts
  `window.webkit.messageHandlers.MuseContainerBridge.postMessage({type, ...})`
  to the native `WKScriptMessageHandler`. Manual sync shows the toast
  "Kuota \<label\> tersimpan: Weekly N% • Extra N%".
- **Notifications** — permission requested on first launch; local
  notifications "Pesan Masuk Muse" (only when that account is not in the
  foreground, increments `unreadCount`) and "Persetujuan Muse" (count > 0).
  Tapping one opens that account.
- **Telemetry** — app memory via `mach_task_basic_info`, device RAM via
  `ProcessInfo.physicalMemory` + `os_proc_available_memory()`, profile
  storage by summing Library/WebKit + Caches, free disk via
  `volumeAvailableCapacityForImportantUsageKey`, muse.ai probe with HEAD
  (fallback GET `Range: bytes=0-0` on 405/501), 4.5 s timeouts, online =
  200..<500, refresh every 5 s while on the Monitor/Sessions tabs.
- **Persistence** — accounts + daily opens in UserDefaults as JSON
  (Codable, same field names as Android), seed "Muse 1"
  (`muse_profile_1`, Teal, "Belum dibuka"), `muse_<12 hex>` profile ids,
  7-day activity with Indonesian day labels (id-ID, 3 letters),
  "Dibuka dd MMM, HH:mm" timestamps.

## iOS mapping

| Android | iOS (this port) |
| --- | --- |
| `ProfileStore` / `WebViewCompat.setProfile` | `WKWebsiteDataStore(forIdentifier: UUID)` per account, UUID persisted in UserDefaults |
| `WebView` + `WebSettings` | `WKWebView` + `WKWebViewConfiguration` (`allowsContentJavaScript`, inline media, no user gesture for media) |
| `addJavascriptInterface` | `WKScriptMessageHandler` named `MuseContainerBridge` + JS shim |
| `WebChromeClient.onShowFileChooser` | Native: WKWebView handles `<input type=file>` with the system picker, no code needed |
| `DownloadManager` → public Downloads | `WKDownloadDelegate`, destination `Downloads/` folder (Files app) |
| `CookieManager.flush()` | No equivalent: WKWebView persists cookies automatically; `flushAllCookies()` is a documented no-op |
| `WebView.onPause/onResume` | No equivalent on iOS; hidden web views stop painting on their own |
| `POST_NOTIFICATIONS` runtime permission | `UNUserNotificationCenter.requestAuthorization` on first launch |
| JVM heap (`Runtime`) | `mach_task_basic_info` resident size; "max" is device physical memory |
| `WebViewCompat.getCurrentWebViewPackage` version | No public WKWebView version API on iOS; shown as `iOS <systemVersion>` |
| `Toast` | Small dark banner at the bottom of the screen (3 s) |
| `ActivityManager` device RAM | `ProcessInfo.physicalMemory` + `os_proc_available_memory()` |
| SharedPreferences | UserDefaults JSON |

## Project layout

```text
MuseMulti.xcodeproj/            hand-written project, iOS 17.0, Swift 5
MuseMulti/
  MuseMultiApp.swift            @main App, scene-phase handling, toast overlay
  AppState.swift                ObservableObject: accounts, tabs, telemetry loop, session time
  Models.swift                  MuseAccount, MuseUsageQuota, AccentPreset, HomeTelemetry
  Theme.swift                   Neo-Bento palette (exact Android hex values), BentoCard, formatters
  AccountRepository.swift       UserDefaults JSON persistence, daily activity, labels
  TelemetryCollector.swift      memory / storage / probe
  MuseNotificationHelper.swift  UNUserNotificationCenter, deep-link delegate
  MuseWebViewManager.swift      warm pool, per-account config, coordinator, downloads, bridge
  SharedViews.swift             header block, pills, quota section
  HomeView.swift                home + nav dock + filter dock + account cards + dialogs
  MonitorView.swift             monitor tab
  SessionsView.swift            sessions tab
  AddAccountSheet.swift         create-account sheet
  WebViewWorkspaceView.swift    WKWebView wrapper + floating pill / quick-bar
  Resources/MuseObserver.js     observer + quota sync (faithful port, bridge shim on top)
  Assets.xcassets/              AppIcon placeholder (no binary icon yet), AccentColor
```

## Build on a Mac

Requirements: macOS with **Xcode 15+ (16 recommended)**, iOS 17+ device or
simulator, an Apple ID for signing (free account is enough for a device build).

1. Copy this folder to the Mac.
2. Open `MuseMulti.xcodeproj` in Xcode.
3. Select the "Muse Multi" target → Signing & Capabilities → pick your Team
   (bundle id is `com.museai.container`; change it if that id is taken).
4. Add an app icon: Assets → AppIcon is an empty placeholder — drop in a
   1024×1024 icon or the build will warn about a missing icon.
5. Pick a simulator (iPhone, iOS 17+) or a connected device, then Product →
   Run (⌘R).

No dependencies, no CocoaPods / SPM packages, no entitlements, no background
modes. App Transport Security defaults apply (HTTPS only, no cleartext).

## Continuous integration (GitHub Actions)

`.github/workflows/ios-build.yml` builds the project on every push / pull
request to `main` (and on manual dispatch), on a `macos-15` runner:

- `xcodebuild -list` first, so a missing scheme shows up in the log.
- `xcodebuild build -project MuseMulti.xcodeproj -scheme "Muse Multi"
  -configuration Debug -destination 'generic/platform=iOS'
  CODE_SIGNING_ALLOWED=NO` — compiles without signing; no device or
  Apple ID needed. The shared scheme lives at
  `MuseMulti.xcodeproj/xcshareddata/xcschemes/Muse Multi.xcscheme` (the
  project had no shared scheme before, so CI would not have found one).
- On failure it uploads the Xcode build log as an artifact
  (`xcodebuild-log`).

This only runs once the project is pushed to a GitHub repository — it does
not run from this workspace folder alone. It builds the app binary; it does
not run it, so the first-test checklist below still needs a Mac or device.

## First test (please report back)

1. Launch — the seeded "Muse 1" account should be listed on the Akun tab.
2. Tap "Tambah", create "Muse 2" with another accent, confirm it opens
   muse.ai in the workspace.
3. Log in to muse.ai in that account. Within a few seconds the account card
   should show the quota section (Weekly % + reset date, Additional %).
   If it does not, open the floating pill → tap the chart icon (manual sync)
   and note the toast message.
4. Drag the floating pill around, expand it, try the Chats / Search /
   Settings chips and the account switcher.
5. Go back home, open the Monitor tab — probe latency, RAM and storage
   should fill in; open the Sesi tab — the warm tab should be listed.
6. Send yourself a message in another account's Muse session (or wait for a
   reply) and check the unread badge + notification.

## APIs verified vs. uncertain

Verified against Apple Developer Documentation / WebKit blog / multiple
published Swift sources before writing (search, 2026-12-04):

- `WKWebsiteDataStore(forIdentifier: UUID)`, `.default()`, `.nonPersistent()`,
  `remove(forIdentifier:completionHandler:)`, `fetchAllDataStoreIdentifiers`
  — iOS 17+, persistent multi-profile stores.
- `WKWebsiteDataStore.allWebsiteDataTypes()`,
  `removeData(ofTypes:modifiedSince:completionHandler:)`,
  `WKHTTPCookieStore.getAllCookies` / `delete(_:)`.
- `WKScriptMessageHandler.userContentController(_:didReceive:)`,
  `WKUserContentController.add(_:name:)`,
  `removeScriptMessageHandler(forName:)`, `WKUserScript`.
- `WKNavigationDelegate` `decidePolicyFor` (navigationAction with
  `WKWebpagePreferences`, navigationResponse), `shouldPerformDownload`,
  `canShowMIMEType`, `webViewWebContentProcessDidTerminate`.
- `WKDownloadDelegate`: `download(_:decideDestinationUsing:suggestedFilename:completionHandler:)`,
  `webView(_:download:didFinishDownloadingTo:)`,
  `webView(_:download:didFailWithError:resumeData:)`,
  `webView(_:navigationAction:didBecome:)`.
- `UNUserNotificationCenter.requestAuthorization(options:completionHandler:)`
  (async form also exists), `UNNotificationRequest`,
  `UNTimeIntervalNotificationTrigger`, delegate `willPresent` / `didReceive`.
- `mach_task_basic_info` + `task_info(mach_task_self_, MACH_TASK_BASIC_INFO, …)`
  for resident memory (pattern confirmed in several Swift sources).
- `os_proc_available_memory()` — documented as the official API for available
  memory; its Swift visibility comes from Darwin headers. If Xcode reports
  it as unavailable, replace the device-RAM-used computation in
  `TelemetryCollector` with a `ProcessInfo`-only fallback.

Left uncertain (could not be compiled here — first Mac build will tell):

- Whether `WKWebsiteDataStore.remove(forIdentifier:completionHandler:)`
  succeeds immediately after the web view is destroyed, or needs a retry
  once the network process releases the store (WebKit blog notes removal
  fails while the store is in use; the code drops the cached store first).
- `WKWebViewConfiguration.defaultWebpagePreferences.allowsContentJavaScript`
  and `mediaTypesRequiringUserActionForPlayback = []` behave as on Android
  (JS enabled, autoplay without gesture).
- SwiftUI details that only a device test settles: tapping the account-card
  Menu must not also trigger the card's open tap; the collapsed pill's
  tap-vs-drag threshold (8 pt); `TextField` inside `.alert` for rename.
- The observer JS itself is untested against the live muse.ai site on
  iOS — the RSC parsing, the `fetchSubscriptionAction` id discovery and the
  `data-testid` selectors are carried over verbatim from Android v1.3.1,
  which is the best available evidence they still match the site.
