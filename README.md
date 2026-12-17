<a id="readme-top"></a>

[![Contributors][contributors-shield]][contributors-url]
[![Forks][forks-shield]][forks-url]
[![Stargazers][stars-shield]][stars-url]
[![Issues][issues-shield]][issues-url]

<br />
<div align="center">
  <a href="https://github.com/khgngx/Cloudie">
    <img src="Brand/AppIcon-1024.png" alt="Cloudie logo" width="120" height="120">
  </a>

<h3 align="center">Cloudie</h3>

  <p align="center">
    A cloud mascot in your macOS menu bar whose mood follows how much quota you've used.
    <br />
    <a href="https://github.com/khgngx/Cloudie"><strong>Explore the docs »</strong></a>
    <br />
    <br />
    <a href="https://github.com/khgngx/Cloudie/issues/new?labels=bug">Report Bug</a>
    &middot;
    <a href="https://github.com/khgngx/Cloudie/issues/new?labels=enhancement">Request Feature</a>
  </p>
</div>

<details>
  <summary>Table of Contents</summary>
  <ol>
    <li><a href="#about-the-project">About The Project</a></li>
    <li><a href="#built-with">Built With</a></li>
    <li><a href="#getting-started">Getting Started</a></li>
    <li><a href="#usage">Usage</a></li>
    <li><a href="#roadmap">Roadmap</a></li>
    <li><a href="#contributing">Contributing</a></li>
    <li><a href="#contact">Contact</a></li>
  </ol>
</details>

## About The Project

![Cloudie Brand Kit](Brand/BrandKit.png)

Cloudie lives in your menu bar and shows your AI usage quota at a glance (Claude, Antigravity). The cloud's face changes with usage: on track, high, near limit.

<p align="right">(<a href="#readme-top">back to top</a>)</p>

### Built With

* [![Swift][Swift-badge]][Swift-url]
* [![SwiftUI][SwiftUI-badge]][SwiftUI-url]

<p align="right">(<a href="#readme-top">back to top</a>)</p>

## Getting Started

### Prerequisites

* macOS 13+
* Xcode / Swift 5.9+

### Installation

1. Clone the repo
   ```sh
   git clone https://github.com/khgngx/Cloudie.git
   ```
2. Build the app bundle
   ```sh
   ./Scripts/build-app.sh
   ```
3. Open `build/Cloudie.app`

<p align="right">(<a href="#readme-top">back to top</a>)</p>

## Usage

Click the cloud in the menu bar to open the usage popover and see remaining quota and reset countdowns per provider.

Run tests:
```sh
swift test
```

<p align="right">(<a href="#readme-top">back to top</a>)</p>

## Roadmap

- [x] Menu bar mascot with 3 moods
- [x] Usage popover
- [ ] More providers
- [ ] Notarized releases

See the [open issues](https://github.com/khgngx/Cloudie/issues) for more.

<p align="right">(<a href="#readme-top">back to top</a>)</p>

## Contributing

1. Fork the Project
2. Create your Feature Branch (`git checkout -b feature/AmazingFeature`)
3. Commit your Changes (`git commit -m 'Add some AmazingFeature'`)
4. Push to the Branch (`git push origin feature/AmazingFeature`)
5. Open a Pull Request

<p align="right">(<a href="#readme-top">back to top</a>)</p>

## Contact

Nguyen Van Khang - [@khgngx](https://github.com/khgngx)

Project Link: [https://github.com/khgngx/Cloudie](https://github.com/khgngx/Cloudie)

<p align="right">(<a href="#readme-top">back to top</a>)</p>

[contributors-shield]: https://img.shields.io/github/contributors/khgngx/Cloudie.svg?style=for-the-badge
[contributors-url]: https://github.com/khgngx/Cloudie/graphs/contributors
[forks-shield]: https://img.shields.io/github/forks/khgngx/Cloudie.svg?style=for-the-badge
[forks-url]: https://github.com/khgngx/Cloudie/network/members
[stars-shield]: https://img.shields.io/github/stars/khgngx/Cloudie.svg?style=for-the-badge
[stars-url]: https://github.com/khgngx/Cloudie/stargazers
[issues-shield]: https://img.shields.io/github/issues/khgngx/Cloudie.svg?style=for-the-badge
[issues-url]: https://github.com/khgngx/Cloudie/issues
[Swift-badge]: https://img.shields.io/badge/Swift-F05138?style=for-the-badge&logo=swift&logoColor=white
[Swift-url]: https://swift.org
[SwiftUI-badge]: https://img.shields.io/badge/SwiftUI-0A84FF?style=for-the-badge&logo=swift&logoColor=white
[SwiftUI-url]: https://developer.apple.com/xcode/swiftui/
