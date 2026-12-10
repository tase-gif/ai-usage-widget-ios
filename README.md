# AIUsageWidget

AIUsageWidget is a native iPhone app and Home Screen widget for remaining Muse and Codex usage and FreeLLMAPI Pool status. It supports iOS 17 and later.

## Install with SideStore

1. From a successful **Build unsigned IPA** Actions run, download the **AIUsageWidget-unsigned** artifact and extract the IPA. You can also download **AIUsageWidget-unsigned.ipa** directly from a GitHub Release tagged `build-<run>-<attempt>`.
2. Open the IPA in SideStore and keep the widget extension when prompted.
3. Touch and hold the Home Screen, choose **Edit → Add Widget**, and search for **AI Usage**. Choose small for compact rows or medium for reset times and the Pool note.

## Data and refresh

The app and widget fetch the same [public Google Drive JSON](https://drive.google.com/uc?export=download&id=1acQn8ToYKEuA4Ef1znuCQh_tzqE5OCpi). The app shows cached data on launch and fetches immediately. You can also pull to refresh or use the toolbar button.

The widget fetches independently and requests a new timeline for the next 07:10, 13:10, or 19:10 JST slot, bounded to 30 minutes through three hours from the current time. iOS controls when WidgetKit actually runs the refresh.

Both targets cache the last successful payload and its local fetch time in App Group preferences. If the signed installation lacks access to the group, each target uses its own preferences. A failed fetch displays the last cached payload with its original update time. A missing cache shows “No data yet — open app to fetch”.

## Build

GitHub Actions generates the Xcode project with XcodeGen on macOS, runs the parser and scheduling checks, and packages the Release build as an unsigned IPA. On a Mac with Xcode and XcodeGen installed, generate the project with `xcodegen generate`. Run the standalone checks from the repository root with:

```sh
swiftc Shared/UsagePayload.swift Shared/RefreshSchedule.swift Tests/ParserChecks.swift -o /tmp/AIUsageParserChecks
/tmp/AIUsageParserChecks
```

The small widget shows needle meters for Muse, Codex, and Pool.
