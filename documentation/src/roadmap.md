# Roadmap

This page lists the larger changes we plan for MomentoBooth, and the milestones we reached so far. The plans have no dates or order of priority. A pull request in one of these areas should at least not make the planned change harder (see [engineering principles](engineering_principles.md)). Smaller features and bugs are tracked as [GitHub issues](https://github.com/momentobooth/momentobooth/issues).

## Plans

### Collage layout system

Collage layouts become configurable per template, instead of fixed per number of photos (1 to 4).

What a change takes into account now:

- Changes to the current fixed layouts are fixes; new layout options wait for the new system
- New features around collages do not assume a maximum of four photos or the current positions

### Imaging system

The input, processing and output of images in Rust are extended, for example with video files, network streams, the native camera on Android and background removal. The collage itself stays in Flutter.

What a change takes into account now:

- New image processing goes to Rust, not into a separate path for one source or output
- Heavier processing stays optional, so the base keeps running on the reference hardware

### Android support

MomentoBooth on an Android tablet as a booth, with its built-in camera or a camera over USB.

What a change takes into account now:

- **New dependencies support Android**, both Dart packages and Rust crates (including their native libraries). A desktop-only dependency is only acceptable for a feature that makes no sense on Android, behind a platform check
- Hardware goes through the existing abstractions (live view sources, capture methods, printers)
- Operator functions do not depend on a keyboard, hotkeys or a mouse
- No desktop assumptions without a platform check, such as files next to the executable or window management

### Translations

The existing translations are cleaned up and checked, as a basis for more languages and possibly translated operator screens. Translations can be contributed through [Weblate](https://hosted.weblate.org/projects/momentobooth-photobooth/photobooth/), although that may change.

What a change takes into account now:

- Text that guests see goes into the ARB files in `lib/l10n/`, with a description that gives the translator enough context
- A generated translation is mentioned in the pull request, so it can be checked later

### Privacy-friendly error reporting

Errors are currently reported to Sentry automatically, through a DSN that is built into the release. A report can contain personal data of the people who use the app, such as user names, IP addresses and file names, without them having been asked.

The plan is to:

- Let the operator choose whether error reports are sent, for example as a step in the onboarding
- Leave personal data out of the reports
- Add a debug report that someone can share when asking for help, with hardware information (CPU, GPU, OS version, connected cameras and how they are connected) but without personal data such as user names, host names, paths or serial numbers
- Make it possible to export the log
- Reconsider which service receives the reports, so the whole team can access them

What a change takes into account now:

- Data that leaves the machine contains no personal data, such as user names, host names or paths
- Errors go through the logger and the existing error reporting

## Milestones

The full list of changes per version is in the [changelog](https://github.com/momentobooth/momentobooth/blob/main/CHANGELOG.md).

- **Print routing** — v0.18.0 @ 2026-11-25\
  A node editor decides which printer prints which print size, on which media and with which margins, and can stack copies on a sheet for a regular printer
- **Flatpak and notarized macOS releases** — v0.17.0 @ 2026-11-20\
  Linux releases are a Flatpak for x86_64 and arm64, and macOS opens a downloaded release without complaints
- **Update notifications** — v0.17.0 @ 2026-11-20\
  MomentoBooth checks for newer releases on startup and shows their changelog during onboarding
- **Multilingual events** — v0.15.5 @ 2025-12-20\
  German and French translations, and a project can let guests choose their language
- **Themes** — v0.15.2 @ 2025-10-03\
  The guest screens can be styled with a theme, such as the wedding theme
- **Projects and onboarding** — v0.14.0 @ 2025-03-02\
  Every event is a project folder with its own settings, photos and templates, and an onboarding wizard shows the status of the app on startup
- **macOS releases** — v0.13.0 @ 2024-10-08\
  MomentoBooth is released for macOS
- **Windows installer** — v0.12.0 @ 2024-09-02\
  MomentoBooth is available as an installer for Windows
- **Print sizes** — v0.9.0 @ 2024-06-05\
  Guests choose the print size and number of copies, and large prints can be spread over several sheets
- **Printing through CUPS** — v0.8.0 @ 2024-04-19\
  Direct printing over IPP to CUPS printers
- **Find my face** — v0.7.4 @ 2024-04-18\
  Guests take a photo of themselves to find the photos they are in, using a face recognition server
- **Image adjustments** — v0.7.0 @ 2024-02-24\
  Live view and captures can be rotated, flipped and cropped, for example for a camera that is mounted in portrait orientation
- **Home Assistant integration** — v0.6.0 @ 2023-10-03\
  MomentoBooth reports its state over MQTT, with auto discovery in Home Assistant
- **Digital cameras and translations** — v0.4.0 @ 2023-07-01\
  Capturing and live view with a real camera through gPhoto2, and the guest screens in English and Dutch
- **Multiple printers** — v0.3.0 @ 2023-06-11\
  Prints are distributed over several printers
- **First minor release** — v0.1.0 @ 2023-04-29\
  Capturing with a webcam, collages with templates, printing, and sharing through a QR code
- **First pre-release** — v0.0.2 @ 2023-02-27\
  Two days after the first commit
