<a id="readme-top"></a>

<div align="center">
  <img src="Brand/AppIcon-1024.png" alt="Cloudie app icon" width="128" height="128">

  <h1>Cloudie</h1>

  <p><strong>Your cloud companion. Made for Mac.</strong></p>

  <p>
    A small cloud in your macOS menu bar that shows how much of your AI coding quota is used,
    and when it resets.
  </p>

  <p>
    <img src="https://img.shields.io/badge/macOS-13%2B-0F172A?style=flat-square&logo=apple&logoColor=white" alt="macOS 13+">
    <img src="https://img.shields.io/badge/Swift-5.9-1D4ED8?style=flat-square&logo=swift&logoColor=white" alt="Swift 5.9">
    <img src="https://img.shields.io/badge/SwiftUI-native-38BDF8?style=flat-square" alt="SwiftUI">
  </p>

  <p>
    <a href="https://github.com/khgngx/Cloudie/issues/new?labels=bug">Report a bug</a>
    &middot;
    <a href="https://github.com/khgngx/Cloudie/issues/new?labels=enhancement">Request a feature</a>
  </p>
</div>

<details>
  <summary>Contents</summary>
  <ol>
    <li><a href="#about">About</a></li>
    <li><a href="#features">Features</a></li>
    <li><a href="#how-it-reads-your-usage">How it reads your usage</a></li>
    <li><a href="#getting-started">Getting started</a></li>
    <li><a href="#usage">Usage</a></li>
    <li><a href="#development">Development</a></li>
    <li><a href="#brand">Brand</a></li>
    <li><a href="#roadmap">Roadmap</a></li>
    <li><a href="#contributing">Contributing</a></li>
    <li><a href="#contact">Contact</a></li>
  </ol>
</details>

## About

![Cloudie brand kit](Brand/BrandKit.png)

Cloudie is a menu-bar-only app: it has no Dock icon and no main window. The menu bar shows the
cloud mascot and the percent used of your fullest quota window. Click it to see every window,
its reset time, and switch between providers.

The cloud's face follows usage:

| Face | Mood | Used |
|---|---|---|
| Smile | On track | below 75% |
| Flat mouth | High | 75–89% |
| Open mouth | Near limit | 90% and up |

<p align="right">(<a href="#readme-top">back to top</a>)</p>

## Features

- **Claude Code**: 5-hour session and weekly usage, with reset countdowns.
- **Antigravity**: 5-hour and weekly quotas for each model family (Gemini, Claude / GPT), on
  separate pages.
- **Codex**: the usage windows of your plan, read through the Codex CLI's own `app-server`. On by
  default when the CLI is installed.
- **Forecast**: "Full ~14:20" when the session quota would run out before it resets at the recent pace.
- **Global shortcut**: ⌃⌥C opens the panel from any app; change it or turn it off in Settings.
- **Menu bar icon**: cloud plus percent, drawn as a template image so it follows light and dark
  menu bars.
- **Popover**: opens like the Wi-Fi menu and closes when you click outside, switch apps or
  spaces, press Esc, or click the icon again.
- **Navigation**: a segmented switcher between providers. Swipe on the trackpad or press ← / →
  to turn pages, then move to the next provider.
- **Auto refresh**: refreshes on a timer and right after a window resets.
- **Notifications**: at 80% and 95% of a window, and when that window resets.
- **Settings** (gear button): launch at login, which number the menu bar shows, warning and
  critical levels, refresh interval, and which providers are on.
- **History**: a chart of percent used over 24 hours, 7 days or 14 days, stored only on your Mac.
- **Instant start**: shows the last numbers, marked as out of date, until the first refresh.

<p align="right">(<a href="#readme-top">back to top</a>)</p>

## How it reads your usage

Cloudie never changes settings, spends quota, or uses your refresh token itself.

**Claude Code**
1. Reads the OAuth token that Claude Code stores in your login Keychain
   (item `Claude Code-credentials`) through `/usr/bin/security`, the same tool Claude Code
   uses to write it.
2. Calls `GET https://api.anthropic.com/api/oauth/usage` with that token.

The token lasts about 8 hours. When it has expired, Cloudie runs `claude -p "/usage"` in the
background so Claude Code renews its own sign-in. That is a local command: it calls no model.

Because the item already trusts `security`, macOS doesn't ask for your password, not even when
Claude Code refreshes its token and rewrites the item.

**Antigravity**
1. Finds the running Antigravity language server through its discovery file in
   `~/.gemini/antigravity/daemon/`.
2. Calls `RetrieveUserQuotaSummary` on `127.0.0.1`, the same local server the Antigravity app
   uses.

If Antigravity is not running, Cloudie says so and shows no numbers.

<p align="right">(<a href="#readme-top">back to top</a>)</p>

## Getting started

### Prerequisites

- macOS 13 or later
- Swift 5.9 or later (Xcode or the Command Line Tools)
- Claude Code signed in, and/or Antigravity installed

### Build and install

```sh
git clone https://github.com/khgngx/Cloudie.git
cd Cloudie
./Scripts/build-app.sh
cp -R build/Cloudie.app /Applications/
open /Applications/Cloudie.app
```

### Stable signing (optional)

An ad-hoc signed app gets a new identity on every build. To keep one identity across builds,
create a self-signed **Code Signing** certificate named `Cloudie Local Signing` in your login
keychain (Keychain Access → Certificate Assistant → Create a Certificate). `build-app.sh` signs
with it when it exists, and falls back to ad-hoc signing when it doesn't. To use another
identity, set `CLOUDIE_SIGN_IDENTITY`.

This only helps on your own Mac. Sharing the app with others needs a Developer ID certificate
and notarization. See [the release notes](docs/release-and-autoupdate.md).

<p align="right">(<a href="#readme-top">back to top</a>)</p>

## Usage

| Action | How |
|---|---|
| Open or close the panel | Click the cloud in the menu bar |
| Switch provider | Click Claude / Antigravity in the switcher |
| Next or previous page | Swipe left or right on the trackpad, or press → / ← |
| Refresh now | **Refresh** in the footer |
| Quit | **Quit** in the footer |

<p align="right">(<a href="#readme-top">back to top</a>)</p>

## Development

```text
Sources/
  CloudieCore/    Providers, response parsing, usage model, popover and refresh logic (no UI)
  CloudieUI/      SwiftUI views, the mascot, the menu bar icon, brand artwork
  Cloudie/        App entry point, status item and panel
  PreviewRender/  Renders the brand kit and UI previews to PNG
Tests/
  CloudieCoreTests/
  CloudieUITests/
Scripts/
  build-app.sh    Builds and signs build/Cloudie.app
  make-icon.sh    Builds Resources/AppIcon.icns from Brand/AppIcon-1024.png
Brand/            Rendered app icons and brand kit
```

Run the tests:

```sh
swift test
```

<p align="right">(<a href="#readme-top">back to top</a>)</p>

## Brand

Cloudie is a friendly cloud with a lopsided smile: light, calm, and always there when you look
up at the menu bar.

**Values**: Lightweight · Always on · Native Mac · Delightful

### Logo

| Asset | Use |
|---|---|
| App icon | Blue squircle tile with the white 3D cloud; Dock, Finder, About |
| Icon mark | The cloud alone; stickers, avatars, small spaces |
| Menu bar icon | Flat one-colour cloud plus the percent; a template image macOS tints for light and dark menu bars |
| Wordmark | "Cloudie" in deep navy with a small cyan sparkle over the i |

Give the logo clear space of at least half the cloud's height, and don't recolour, stretch or
add effects to the cloud.

### Colour

| Name | Hex | Use |
|---|---|---|
| Sky Blue | `#38BDF8` | Primary brand colour, app icon tile |
| Cyan Glow | `#06B6D4` | Highlights, sparkles |
| Royal Blue | `#1D4ED8` | Links, accents |
| Deep Navy | `#0F172A` | Wordmark, dark mode tile |
| Charcoal | `#1E293B` | Body text, the mascot's face |
| Soft White | `#F8FAFC` | Backgrounds, the cloud |

In the app, Claude uses an orange gradient and Antigravity a blue one, so the two providers
are easy to tell apart.

### Typography

Rounded, bold sans-serif for headings and the wordmark. The app uses SF Pro Rounded (the
system's `.rounded` design), so it matches macOS without bundling fonts.

### Mascot moods

The same cloud appears everywhere; only its mouth changes with usage (see [About](#about)).

### Artwork in code

All artwork is drawn in code (`Sources/CloudieUI/Mascot.swift` and `BrandArt.swift`), so the
app icon, the menu bar icon and the brand kit share one cloud shape and one face. The menu bar
uses a simpler, flat-bottomed cloud (`MenuBarCloudShape`) so it stays crisp at 21pt.

To regenerate the images and the app icon after changing the artwork:

```sh
swift run PreviewRender /tmp/cloudie-renders
cp /tmp/cloudie-renders/{AppIcon-1024,AppIcon-dark-1024,BrandKit,mascot-stamp}.png Brand/
./Scripts/make-icon.sh
```

<p align="right">(<a href="#readme-top">back to top</a>)</p>

## Built With / Công nghệ

[![macOS][macOS-shield]][macOS-url]
[![Swift][Swift-shield]][Swift-url]
[![SwiftUI][SwiftUI-shield]][SwiftUI-url]

### Project Structure / Cấu trúc dự án

```text
Cloudie/
├── Package.swift       # Swift Package Manager manifest
├── Sources/            # AppKit/SwiftUI menu bar app & usage readers
├── Resources/          # Icons and bundled assets
├── Brand/              # App icon, brand kit, mascot art
├── Scripts/            # Build, install, and signing scripts
├── Tests/              # Unit tests
└── .github/assets/     # README collaborator cards and icons
```

<p align="right"><a href="#readme-top"><picture><source media="(prefers-color-scheme: dark)" srcset=".github/assets/top-dark.svg"><img src=".github/assets/top-light.svg" width="26" height="26" alt="Back to top"></picture></a></p>

## Roadmap

- [x] Menu bar mascot with three moods
- [x] Claude Code session and weekly usage
- [x] Antigravity 5-hour and weekly quotas per model family
- [x] Swipe and keyboard navigation
- [ ] More providers
- [ ] Notarized releases
- [ ] Landing page with a download
- [ ] Widget gallery

See the [open issues](https://github.com/khgngx/Cloudie/issues) for more.

<p align="right">(<a href="#readme-top">back to top</a>)</p>

## Contributing

1. Fork the project.
2. Create a branch (`git checkout -b feature/my-change`).
3. Commit using [Conventional Commits](https://www.conventionalcommits.org/) (`feat: …`, `fix: …`).
4. Push the branch and open a pull request.

<p align="right">(<a href="#readme-top">back to top</a>)</p>

## License / Giấy phép

No explicit license file is currently included in this repository. Contact the author for usage permissions. Repo chưa có file giấy phép, vui lòng liên hệ tác giả để xin phép sử dụng.

<p align="right"><a href="#readme-top"><picture><source media="(prefers-color-scheme: dark)" srcset=".github/assets/top-dark.svg"><img src=".github/assets/top-light.svg" width="26" height="26" alt="Back to top"></picture></a></p>

## Contact / Liên hệ

Nguyen Van Khang - [@khgngx](https://github.com/khgngx)

Project Link: [https://github.com/khgngx/Cloudie](https://github.com/khgngx/Cloudie)

<p align="right"><a href="#readme-top"><picture><source media="(prefers-color-scheme: dark)" srcset=".github/assets/top-dark.svg"><img src=".github/assets/top-light.svg" width="26" height="26" alt="Back to top"></picture></a></p>

<a id="collaborators"></a>

## Collaborators / Thành viên

<p>
  <a href="https://github.com/khgngx"><picture><source media="(prefers-color-scheme: dark)" srcset=".github/assets/khgngx-dark.png"><img src=".github/assets/khgngx-light.png" width="140" alt="Khang (@khgngx)"></picture></a>&nbsp;&nbsp;&nbsp;<a href="https://antigravity.google/"><picture><source media="(prefers-color-scheme: dark)" srcset=".github/assets/anti-dark.png"><img src=".github/assets/anti-light.png" width="140" alt="Anti (Antigravity)"></picture></a>&nbsp;&nbsp;&nbsp;<a href="https://claude.ai/"><picture><source media="(prefers-color-scheme: dark)" srcset=".github/assets/claude-dark.png"><img src=".github/assets/claude-light.png" width="140" alt="Claude (Claude Code)"></picture></a>
</p>

<p align="right"><a href="#readme-top"><picture><source media="(prefers-color-scheme: dark)" srcset=".github/assets/top-dark.svg"><img src=".github/assets/top-light.svg" width="26" height="26" alt="Back to top"></picture></a></p>

<a id="acknowledgments"></a>

## Acknowledgments / Lời cảm ơn

* [Best-README-Template](https://github.com/othneildrew/Best-README-Template)

<p align="right"><a href="#readme-top"><picture><source media="(prefers-color-scheme: dark)" srcset=".github/assets/top-dark.svg"><img src=".github/assets/top-light.svg" width="26" height="26" alt="Back to top"></picture></a></p>

[macOS-shield]: https://img.shields.io/badge/macOS-13%2B-0F172A?style=for-the-badge&logo=apple&logoColor=white
[macOS-url]: https://www.apple.com/macos/
[Swift-shield]: https://img.shields.io/badge/Swift-5.9-F05138?style=for-the-badge&logo=swift&logoColor=white
[Swift-url]: https://www.swift.org/
[SwiftUI-shield]: https://img.shields.io/badge/SwiftUI-Native-38BDF8?style=for-the-badge&logo=swift&logoColor=white
[SwiftUI-url]: https://developer.apple.com/xcode/swiftui/
