# WidgetKit Widgets Design (#9)

## Overview
SwiftPM alone cannot build macOS WidgetKit app extensions (`.appex`). Adding widgets requires an Xcode project wrapping the existing `CloudieCore` and `CloudieUI` Swift packages alongside a new `CloudieWidgets` extension target.

## Data Sharing
- Enable an **App Group** (for example `group.com.khgngx.cloudie`) on both the main `Cloudie` app target and `CloudieWidgets`.
- On each successful or failed refresh, the main app writes `[WidgetProviderSnapshot]` to `widget-snapshot.json` inside the shared container using `WidgetSnapshotStore.save(_:to:)`.
- `isStale` is set to `true` when the latest refresh failed so the widget can clearly mark stale data.

## Widget Families
- **Small (`systemSmall`)**: Shows the headline provider, percent used, reset countdown, and a stale badge when `isStale == true`.
- **Medium (`systemMedium`)**: Shows both Claude and Antigravity side by side with percent used, window title, reset time, and stale indicator.

## Refresh Policy
- Call `WidgetCenter.shared.reloadAllTimelines()` after saving a new snapshot from the main app.
- Schedule a fallback `TimelineProvider` refresh every 15 minutes so stale timestamps update even if the main app is quit.
