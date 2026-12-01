# Changelog

## Unreleased

### Bugfixes
- The gallery stayed empty for up to minutes on a project on a network share, as it read the photos one by one before showing any. It now reads 8 photos at a time and shows a loading indicator meanwhile

## 0.18.0

### Breaking changes
- The printer, media size, grid and margin settings on the Hardware page are replaced by print routing. They are not migrated and have to be set up again on the Print routing page

### New features
- Print routing: a node editor on the new Print routing settings page decides which printer prints which print size, on which media, with which margins and in which tile layout. Native and CUPS printers can be combined, round-robin nodes distribute copies over printers and duplicate nodes print a photo on several printers at once. When a printer fails, the other printers of a round-robin or duplicate node take over
- Windows: native printers offer the papers of their driver, such as 4x6 with and without border
- A project can now disable printing, also with a quick action
- Print routing: a stack node puts the copies of a print together on as few sheets as possible, so a regular A4 or Letter printer can be used and the prints cut apart afterwards
- Print routing: margins describe the visible part of the paper, and a _Borderless_ switch per printer decides what happens with the collage padding. On a borderless printer the padding is printed beyond the margins, so the printer cuts it off; otherwise the collage is printed with its padding within the margins, to cut out by hand. In a stack, the padding of each copy lies in the gap around it. This holds for every print size: small and tiny prints no longer compensate the padding separately
- Print routing: a ruler button on a printer node prints a calibration page, with a ruler from every edge to read the margins from, and control lines to check the margins that are set. On Windows, the page also shows the margins the printer driver reports
- Print routing: a printer node can move its margins to a new margins node, to share them with other printers
- Print routing: a stack can fill its sheets in rows from the left instead of columns from the top
- Print routing: a stack can collect the copies of several prints and only print a sheet once it is full. The waiting copies are kept in the project folder, so they survive a restart. A sheet that is not full is printed after an idle time set per stack, or with the new _Print collected sheets_ quick action. Waiting copies can be thrown away with the _Discard collected copies_ quick action. Copies that were already waiting when the project was opened are held until the next print. Guests are told when their print comes out later
- Settings backups: MomentoBooth backs up its settings when a new version is started, before settings that this version does not use are removed, when the settings file cannot be read, before an import or restore, and on request. The backups are listed on the Import & backups settings page, where they can be restored after reviewing the changes. The newest 30 are kept. Project settings are backed up in the same cases into the `Backups/ProjectSettings` folder of the project, without a restore option in the app

### Changes
- Photos are now turned to match the orientation of the media or tile they are printed on, instead of assuming portrait media
- `latest-print.pdf` and the `PrintJobs` folder of the extensive print job log moved from the `Output` folder to a new `Prints` folder in the project
- The Import settings page is renamed to Import & backups
- The settings import dialog lists changed settings with their old and new value, warns about settings that this version does not use and ignores, and collapses unchanged settings

### Bugfixes
- Importing settings from the settings panel or the onboarding crashed before the import dialog opened

### Dev changes
- Debug setting to skip sending print jobs to the printers, to test the print routing without printing
- The application data directory can be overridden with `--data-dir` or the `MOMENTOBOOTH_DATA_DIR` environment variable, e.g. to keep settings apart per branch or worktree. A new directory starts with a copy of `Settings.toml` and `Projects.toml`
- Documentation: Mermaid is no longer kept in the repository, but installed by mdbook-mermaid before building. Its version is set in the documentation workflows and the justfile (mdbook-mermaid 0.17.1, Mermaid 11.6.0, was 9.2.2)

## 0.17.0

### New features
- MomentoBooth checks GitHub for newer releases on startup and shows the changelog of every newer version during onboarding
- Added a "Releases" item to the Help menu
- The About screen now shows which version was taken into use on which date
- The About screen now lists the licenses of all open source software MomentoBooth is built with
- Statistics are now also tracked per project, stored in a `Stats.toml` file in the project directory, and shown in the settings
- First time selection of a gPhoto2 camera now prompts a dialog with a warning about possible data corruption that needs to be confirmed before use
- (experimental) Video message mode, in which guests record a short video message for their hosts. Requires gPhoto2 camera. Can be enabled in the new Experimental settings tab
- (experimental) Audio of video messages can be recorded through FFmpeg, then transcribed and summarized through configurable OpenAI-compatible endpoints (including local servers)
- (experimental) The summary of a video message can be printed together with a snapshot on an ESC/POS receipt printer (currently fixed to the Wincor Nixdorf TH230+)

### Changes
- Added a setting to enable or disable the check for new versions
- Swapped the delete and keep buttons in the retake dialog, so keep is the rightmost button
- macOS: MomentoBooth now requires macOS 15 (Sequoia) or newer on a Mac with Apple Silicon. Intel Macs are no longer supported
- macOS: releases are now notarized by Apple, so macOS no longer refuses to open MomentoBooth after downloading it
- Linux: MomentoBooth is now distributed as a Flatpak for x86_64 and arm64 (e.g. a Raspberry Pi with a 64-bit OS), replacing the AppImage. Settings are stored in `~/.var/app/io.github.momentobooth.MomentoBooth`. Recording video message audio through FFmpeg is not available in the Flatpak. The ping health check only works when the system allows ping for regular users, see the installation documentation

### Bugfixes
- Smaller print sizes were not logged in the statistics
- The gallery crashed when the output folder contained images without EXIF data, such as PNG exports
- CUPS: the list of paper sizes failed to load for printers whose driver has several sizes with the same paper, such as the cutting modes of many dye-sublimation printers (DNP, Citizen, HiTi, Mitsubishi and others with Gutenprint), and could send a print job with the media of another size. Paper sizes are now sent with the keyword of the driver, so cutting modes like 2x6*2 reach the printer. Selected paper sizes are taken over where the printer has only one size with those dimensions; otherwise they need to be selected again

### Dev changes
- Release notes on GitHub now contain the changelog section of the released version
- Add a debug-only mock app version setting to test the update check
- Render the in-app changelog with flutter_markdown_plus instead of a custom parser
- Fix camera config key used by the debug actions to start and stop video recording
- Add image processing operation to automatically crop black borders from an image, not used yet. Should be useful when working with HDMI capture instead of gPhoto2 liveview.
- `just gen-licenses` is now a build step
- First unit test added
- Rust tests, including integration tests of the CUPS printing functions against a CUPS server in Docker (`just test-cups`), run on CI for changes to the Rust code
- Windows: libgphoto2 and its dependencies are now downloaded prebuilt from momentobooth/native-deps (`just get-native-deps`) instead of installed through MSYS2. libgphoto2 is built without libgd and libcurl, which reduces the bundled DLLs from 57 to 13 and removes GPL licensed libraries (x265). The picture frame camlibs lose image conversion and the docupen and lumix (WiFi) camlibs are no longer included
- macOS: libgphoto2 and its dependencies are now downloaded prebuilt from momentobooth/native-deps (`just get-native-deps`) as well, instead of installed through Homebrew, and with the same changes to libgphoto2 as on Windows. The Xcode build copies them into the app bundle, so debug builds use the same libraries as releases and no longer need the `IOLIBS` and `CAMLIBS` Dart defines
- macOS: the CI no longer builds for Intel, the minimum macOS version is that of the prebuilt libraries
- macOS: the Xcode build now makes the final signature of a release build, with the hardened runtime and secure timestamps, and the CI notarizes and staples the app and the dmg (`macos/ci_notarize.sh`). The CI no longer signs the app again, as that removed its entitlements
- Linux: the release is built as a Flatpak entirely inside the GNOME SDK (`linux/packaging/flatpak`), so it no longer depends on the libraries of the build machine. libgphoto2 2.5.34 is built in the manifest with the same options as on Windows and macOS, its dependencies come from the runtime. The CI builds x86_64 and aarch64 (on GitHub's arm64 runners), the AppImage workflows and packaging files are removed
- Updated sentry_flutter to 10, which reports native crashes on Windows and Linux with Breakpad inside the app process instead of a separate Crashpad handler, and no longer needs a JDK to build on Linux
- Updated Flutter to 3.47.9 and the Dart, Rust and GitHub Actions dependencies
- CI: builds on main fill the Rust and Flutter caches that pull requests reuse, caches of closed pull requests are cleaned up daily, and cargo-binstall uses the GitHub token so it is no longer rate limited
- CI: the macOS pull request workflow is enabled again and can be run manually; it notarizes only in manual runs, releases always notarize
- CI: Windows builds work with Rust 1.100, which passes long rustc command lines through a response file that cargo-expand and sccache 0.17+ do not handle (`RUSTC_BOOTSTRAP` for the bridge codegen, sccache pinned to 0.16.0)
- CI: the Flatpak installation of the Linux CI container is on a volume, so updating the GNOME runtimes no longer fails with "Invalid cross-device link"
- Add a catalog of the reusable widgets to the documentation (`widget_overview.md`)

## 0.16.1

### New features
- A project can now hide the gallery for events where guests should not browse previously captured photos
- A project can now hide the 'Get QR' button for events where online sharing is not used

### Changes
- Details can now be shown for successful external health checks runs
- Settings screen now opens on the Quick Settings tab instead of Project settings
- Added back and close buttons to the Settings screen navigation

### Dev changes
- Updated Flutter to 3.47.2
- Updated Dart and Rust dependencies
- Removed unused dependencies (Dart: wave; Rust: num, plus the unused bindgen/pkg-config build dependencies)
- Add photos and capture section to debug panel in settings
- Add debug actions to start and stop video recording on supported cameras
- Add debug action to retrieve the list of files stored on supported cameras
- Add camera config getters and setters to debug screen
- Add debug button to dump full camera info to clipboard

## 0.16.0

### New features
- Add support for a live view overlay image
- Introduced .webp as a supported template format
- Add return to home warning overlay

### Changes
- Reworked imaging device selection with one-click device buttons (including onboarding integration) for simpler setup

### Bugfixes
- Fix cases where toggling a setting then trying to close the Settings screen could cause an overlay of a new Settings screen instance
- Fix position/size of Hollywood theme stars

### Dev changes
- Updated Flutter to 3.41.0
- Updated Dart and Rust dependencies
- Switch linker on Windows to `lld-link` to speedup build

## 0.15.7

### Bugfixes
- Fix wrong page size in print job generation causing paper layout issues

### Dev changes
- Updated Flutter to 3.38.7
- Updated Dart and Rust dependencies
- Add optional extensive print job logging

## 0.15.6

### Bugfixes
- Fix collage flow still taking one capture

## 0.15.5

### New features
- A project can now define a display language that, if set, overrides the system setting
- A project can now define a set of available languages that users can choose from themselves for multi-lingual events
- Show an optional touch indicator on the start screen
- Add option for a no border layout for single photo collages
- Add German and French translations (quality is yet to be verified!)

### Changes
- Choose capture mode screen is changed to a more general purpose navigation screen

### Dev changes
- Updated Flutter to 3.38.4
- Updated Dart and Rust dependencies
- Add color vision deficiency simulation

## 0.15.4

### Dev changes
- Updated Flutter to 3.38.3
- Updated Dart and Rust dependencies

## 0.15.3

### Bugfixes
- Fix `-f` argument not working
- Workaround full screen not working properly on Windows when window was maximized

### Dev changes
- Updated Dart and Rust dependencies

## 0.15.2

### New features
- Add setting to show a 'Open Settings' button on the Start screen
- Add Wedding theme
- Add ffsend timeout option with more sensible defaults instead of relying using the library's far too high defaults

### Dev changes
- Fix Windows release pipeline not bundling library (and yank 0.15.1 and 0.15.0 from GitHub releases due to this issue)
- Replace EXIF reading with exiv2 and gexiv2 by the native Rust crate `little_exif`

## 0.15.1

### Dev changes
- Fix Windows release workflow crashing due to missing h3xup binary

## 0.15.0

### New features
- Add themes
- Add systems health check to test if user provided external services are online
- Add settings for controlling available capture type options
- Add wakelock setting to try keeping the computer and screen awake

### Changes
- Improve print job names with naming convention
- Improve application stability and observability by showing app initialization state
- Block further usage of the application when critical issues occur during initialization
- Onboarding wizard now only appears when it has not been finished yet or when there are issues the user needs to know about
- Increase some UI scaling

### Bugfixes
- Fix collage generation issues in multi capture
- Fix (subtle but noticeable) black border around live view background
- Fix Settings overlay closing spontaneously sometimes
- Fix application not fully initializing and being mostly unusable in some cases
- Fix gallery empty screen when PNGs are present in output folder
- Fix MQTT current route reporting
- Subsystem warnings were incorrectly reported as the subsystem being busy

### Dev changes
- Updated Flutter to 3.35.4
- Updated Dart and Rust dependencies
- Updated Rust library to Rust 2024 edition
- Fix hot reload not functioning
- Revamp photo booth theming system with `theme_tailor`
- Remove obsolete external libraries naming instructions for Windows
- Replace Dart `audio_player` with Rust `cpal`
- Use `cargo-binstall` for Rust dependency installations in workflows
- Implement `h3xUpdtr` in Windows workflows for fast and easy version switching
- Enable MSVC `/MP` compiler option to speedup compilation a bit
- Fix sccache not being used by the Windows workflows

## 0.14.5

### Bugfixes
- Fix laggy rotate animation in collage creator screen
- Fix image preview issues

### Changes
- Show progress ring when collage is being generated

## 0.14.4

### Bugfixes
- Fix sound effects not working on Windows and macOS
- Fix TLS connections to IPP print servers not working anymore
- Fix progress bars being large and overflowing in the UI

### Changes
- Improved look of Settings screen

## 0.14.3

### Bugfixes
- Fix settings not being saved in some exceptional cases
- Windows installer now checks version of C++ redistributable libraries (might fix crashes due to outdated libraries)

### Changes
- About screen now shows libusb version

### Dev changes
- Updated Flutter to 3.29.2
- Updated Dart and Rust dependencies

## 0.14.2

### Bugfixes
- Fix multi capture not continuing after first capture

## 0.14.1

### Bugfixes
- Improve camera live view (re)connect stability (again)
- Fix crash when having no webcams connected on Windows

### Dev changes
- Updated Flutter to 3.29.1
- Updated Dart and Rust dependencies

## 0.14.0

### New features
- Onboarding wizard showing app status, allowing to pick the project folder, etc.
- Settings screen now has a subsystem status page showing app status
- Having an invalid setting file now results in a subsystem warning (granting the opportunity to fix the issue) instead of just writing defaults to the file
- Menu bar (hidden when full screen) showing the options that were previously only available as hotkey
- Command line options (`--fullscreen` of `-f` to open the app in full screen, `--open` or `-o` to open a project at startup)
- Settings import (to merge the provided settings with the existing settings)

### Bugfixes
- Fix animation glitchyness when opening a photo from the Gallery
- Improve camera live view (re)connect stability

### Changes
- When in Photo Details screen, don't show the live view (except the blurry background) to decrease amount of visual clutter
- App requires a project folder now (used for storing project specific settings, photos, templates, etc.)

### Dev changes
- Updated Flutter to 3.29.0
- Updated Dart and Rust dependencies

## 0.13.1

### Bugfixes
- Fix macOS release script (no effect on Windows and Linux)

## 0.13.0

### Changes
- App releases are being build for macOS now (Apple Silicon and Intel)

### Dev changes
- Updated Flutter to 3.24.3
- Updated Dart and Rust dependencies

## 0.12.1

### Bugfixes
- Workaround error spam caused by Windows printer status detection

## 0.12.0

### Changes
- Show libgphoto2, libgexiv2 and libexiv2 versions in About screen
- App now available as installer

## 0.11.0

### New features
- Allow overriding the default 'Touch to start' text
- Add About tab to Settings screen, that shows app/library/Flutter/Rust versions

### Bugfixes
- Fixed several issues with newer Sony cameras with Windows builds

### Dev changes
- Updated Flutter to 3.24.1
- Windows builds now use the latest master version of libgphoto2
- Updated Dart and Rust dependencies

## 0.10.0

### New features
- Log (accessible from Settings screen) now also includes libgphoto2 library logging (mostly camera errors)

### Bugfixes
- Any configured directories (e.g. capture output, templates) are now created to fix errors occuring due to non-existent directories
- Fix errors occuring due to asking for status updates while the camera is not ready yet
- Fix errors occuring due to printer status detection using wrong code for logging

### Changes
- Helper library now utilizes `log` crate instead of custom 'log to Dart' solution
