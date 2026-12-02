# Roadmap

This page lists the larger changes we plan for MomentoBooth, without dates or order of priority. A pull request in one of these areas should at least not make the planned change harder (see [engineering principles](engineering_principles.md)). Smaller features and bugs are tracked as [GitHub issues](https://github.com/momentobooth/momentobooth/issues).

## Collage layout system

Collage layouts become configurable per template, instead of fixed per number of photos (1 to 4).

What a change takes into account now:

- Changes to the current fixed layouts are fixes; new layout options wait for the new system
- New features around collages do not assume a maximum of four photos or the current positions

## Imaging system

The input, processing and output of images in Rust are extended, for example with video files, network streams, the native camera on Android and background removal. The collage itself stays in Flutter.

What a change takes into account now:

- New image processing goes to Rust, not into a separate path for one source or output
- Heavier processing stays optional, so the base keeps running on the reference hardware

## Android support

MomentoBooth on an Android tablet as a booth, with its built-in camera or a camera over USB.

What a change takes into account now:

- **New dependencies support Android**, both Dart packages and Rust crates (including their native libraries). A desktop-only dependency is only acceptable for a feature that makes no sense on Android, behind a platform check
- Hardware goes through the existing abstractions (live view sources, capture methods, printers)
- Operator functions do not depend on a keyboard, hotkeys or a mouse
- No desktop assumptions without a platform check, such as files next to the executable or window management

## Translations

The existing translations are cleaned up and checked, as a basis for more languages and possibly translated operator screens. Translations can be contributed through [Weblate](https://hosted.weblate.org/projects/momentobooth-photobooth/photobooth/), although that may change.

What a change takes into account now:

- Text that guests see goes into the ARB files in `lib/l10n/`, with a description that gives the translator enough context
- A generated translation is mentioned in the pull request, so it can be checked later

## Privacy-friendly error reporting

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
