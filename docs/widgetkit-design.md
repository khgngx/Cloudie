# Widgets (#9)

**Status: built and registered, but not confirmed to load.** With the local self-signed certificate,
macOS 27 lists the extension (`pluginkit -m -i dev.cloudie.app.widget`) but `chronod` logs "Ignoring
restricted or unknown extension" and had not started it. The likely cause, not proven, is the missing
Apple team ID. Check again with a build signed by a Developer ID certificate.

## How it is built
SwiftPM has no app extension product, so `CloudieWidget` is an executable target whose entry point is
`NSExtensionMain`. `Scripts/build-app.sh` wraps it in `Cloudie.app/Contents/PlugIns/CloudieWidget.appex`.
No Xcode project is needed.

## Data
- After each change the app writes `~/Library/Application Support/Cloudie/widget-snapshot.json`
  (`WidgetUpdater`) and asks WidgetKit to reload. It holds percentages and dates, never tokens.
- The widget is sandboxed and has read-only access to that folder through a temporary-exception
  entitlement. An App Group would need a provisioning profile from a paid developer account.
- The number is the one the menu bar setting picks, from the same readings as the panel.

## Stale data
Marked "Out of date" when the last refresh failed, when the reading is over an hour old, or when the
window has reset since.

## Sizes
Small shows the first enabled provider; medium shows up to three side by side.
