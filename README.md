<p align="center">
<picture>
  <source media="(prefers-color-scheme: dark)" srcset="documentation/src/imgs/MomentoBooth-combined-logo-dark.svg">
  <source media="(prefers-color-scheme: light)" srcset="documentation/src/imgs/MomentoBooth-combined-logo-light.svg">
  <img  style="max-width: 800px" alt="MomentoBooth combined logo" src="documentation/src/imgs/MomentoBooth-combined-logo-light.svg">
</picture>
</p>

<h3 align="center">Cross-platform open source photo booth software. Capture your events in an easy and fun way!</h3>

<p align="center">
<a href="https://discord.gg/mCMEv2fHSN" title="Join our Discord server!"><img src="https://img.shields.io/discord/1434316075633344643?label=Discord"></a>
<img src="https://img.shields.io/github/actions/workflow/status/momentobooth/momentobooth/release-win-x64.yml?label=Windows%20build" alt="GitHub Windows build workflow status">
<img src="https://img.shields.io/github/actions/workflow/status/momentobooth/momentobooth/release-macos-arm64.yml?label=macOS%20build" alt="GitHub macOS build workflow status">
<img src="https://img.shields.io/github/actions/workflow/status/momentobooth/momentobooth/release-linux-flatpak.yml?label=Linux%20build" alt="GitHub linux build workflow status">
<a href="https://github.com/momentobooth/momentobooth/releases"><img title="GitHub release (latest SemVer including pre-releases)" src="https://img.shields.io/github/v/release/momentobooth/momentobooth?include_prereleases&label=Latest%20version"></a>
<a href="https://hosted.weblate.org/engage/momentobooth-photobooth/"><img src="https://hosted.weblate.org/widget/momentobooth-photobooth/svg-badge.svg" alt="Translation status" /></a>
</p>
<br>

![MomentoBooth overview image](documentation/src/imgs/readme-overview-image-horizontal.webp)

## Links
- [Download the latest release from GitHub](https://github.com/momentobooth/momentobooth/releases)
- [Documentation](https://momentobooth.github.io/momentobooth/)
- Join our [Discord server](https://discord.gg/mCMEv2fHSN)!

## Features

* **Capture images and collages**
  * Single capture
  * Multi-capture
    * Fixed layout – 2, 3, or 4 photos
    * User chosen layout – shoot 4 photos and then select the ones you like to for a collage of 1, 2, 3, or 4 photos
  * Manual collage creation – process pictures after untethered handheld shooting
* **User friendly, touch-centered interface**
  * Beautiful animations
  * [Multi-language support](#translations)
    * Per project, a fixed language or a choice of languages for guests at multilingual events
  * Different UI themes available
* **Photo printing on almost any printer set-up**
  * Visual print routing editor
    * ... to decide which printer prints which print size, on what media, and in which layout
    * Tile several photos per sheet, duplicate, load-balance your printers, etc.
  * Support for native printing method (Windows, Linux, macOS) and dispatch to a CUPS server
    * Mix different back-ends and queues
  * Optimize for any printer
    * Print margin calibration to get perfect positioning
    * Options for *photo printers* (borderless prints) and *regular A4 or Letter printers* (copies stacked on as few sheets as possible)
* **Photo sharing using QR code** with [`ffsend`](https://github.com/timvisee/ffsend)
* **Theming with collage template images** (background and foreground) and a live view overlay image
* **Rich live view and capture options**
  * Select device with 1 click or select custom options & combinations
  * *Webcam*
    * You can use HDMI capture dongles that act as a webcam
  * *Digital camera*
    * Use *any camera* over USB that [supports *live view* through libgphoto2](http://www.gphoto.org/proj/libgphoto2/support.php), *capture* also required for high quality captures
    * With Sony Imaging Edge Remote using AutoIt
  * Quick debug options for when no hardware is available
* **Gallery with created images**
  * Easily re-print or -share
  * (beta) Analyse images and
    * Order by # of people on picture
    * Find your image with face recognition
* **Keeps (local) use statistics** – how many photos were taken, prints were made, …, in total and per project
* **Easy administration**
  * Clear *settings panel*
  * Keep organised with *project directories*
  * Per project options, e.g. hiding the gallery or the QR code button
  * Onboarding wizard for the first setup
  * Command line options to open a project or start in full screen
  * Health checks of external IPs/HTTP services with clear warning banners
  * Notifies you of new releases and shows what changed
* **Cross platform**
  * Windows (x64), macOS (Apple Silicon, macOS 15 or newer) and Linux (Flatpak for x86_64 and arm64, including the Raspberry Pi)
* **Open source**
  * The About screen lists the licenses of all open source software MomentoBooth is built with
* **Low system requirements**
  * Can run comfortably, even on old hardware
* **Integrates with Home Assistant**
  * State communicated over MQTT
  * Easy automation – e.g. WLED lights that respond to countdown and capture
* **(experimental) Video messages**
  * Guests record a short video message for the hosts
  * Transcription and summary through OpenAI-compatible endpoints, printed on a receipt printer


### Planned

The larger planned changes (and what a contribution has to take into account for them) and achieved milestones are described on the [roadmap](roadmap.md).

* Improve distribution options
  * [ ] Android
  * [ ] Windows arm64 distribution — once there is need
* Maturing
  * [ ] Provide choices in exception sharing
* Translate
  * … to more languages
  * … more parts of the app
* Test
  * More cameras – get in touch!
* New features
  * [ ] Backend/control API
    * [ ] Physical button control options
    * [ ] Voice/LLM control
    * [ ] Remote monitoring
  * [ ] Deep learning based background removal
  * [ ] Video capture support
  * [ ] Offer more control over collage layouts
  * [ ] Allow generating reports for easier support
  * [ ] More sharing options

## Development

For development setup instructions, see the [dev documentation](https://momentobooth.github.io/momentobooth/dev_setup.html).

## Translations

MomentoBooth [uses the awesome Weblate](https://hosted.weblate.org/engage/momentobooth-photobooth/) to manage translations. If you would like to add a new language or improve existing translations, please use Weblate to make suggestions — Weblate will automatically create a PR for you!

**Currently supported languages are**

| **Language** | **State** |
|---|---|
| 🇬🇧 English | ✅ Base language |
| 🇳🇱 Dutch | ✅ Fully checked |
| 🇫🇷 French | Mostly checked |
| 🇩🇪 German | ⚠️ Unchecked |
