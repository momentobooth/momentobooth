# Changelog

## Unreleased

### New features
- Control API: external applications can control the booth through MQTT, for example for voice control. The app publishes the actions of the current screen or dialog and executes the ones it receives. It ignores them for a short time after someone touched the screen. Disabled by default, see the Control section of the general settings
- Control API: external applications can show a notification on screen. Notifications are hidden while pictures are taken
- Home Assistant: with the control API enabled, the actions and notifications are available as entities

### Changes
- Documentation updated with roadmap

### Bugfixes
- The gallery stayed empty for up to minutes on a project on a network share, as it read the photos one by one before showing any. It now reads 8 photos at a time and shows a loading indicator meanwhile
- The progress ring of the QR code dialog stayed empty during the upload, as it reached at most 1%
- After the connection to the MQTT server was lost, the app kept showing it as connected and did not publish its state again. Opening another screen in the meantime caused an error
- Tapping Continue again while a collage was being made opened the share screen too early
- Text with accents or emoji was not sent correctly through MQTT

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

## 0.9.4

### Bugfixes
- Webcam JPEG decoding works again
- Fix errors in live view after capturing with Nikon cameras

## 0.9.3

### Changes
- Settings screen: the Debug and Stats tabs are now separate tabs
- Added a button to test audio playback in the debug settings
- Replaced the deprecated media libraries on Windows and Linux (on Linux libmpv is now expected to be installed)

### Dev changes
- Upgraded Flutter to 3.24.0 and flutter_rust_bridge to 2.2.0
- Updated Dart and Rust dependencies

## 0.9.2

### Bugfixes
- Fix a libgphoto2 library loading error

## 0.9.1

### Dev changes
- Release builds now enforce the Dart and Rust lock files
- Minor pipeline fixes

## 0.9.0

### New features
- New print dialog on the Share screen to select the print size and the number of copies
- Support for printing split images, which are spread over multiple pages (grid printing, with padding compensation)
- Print sizes can be disabled individually in the printer settings
- Statistics for the other print sizes and for collage changes

### Changes
- The printer settings are reorganized and use the media sizes reported by the printer
- Documentation: added a guide for designing templates and updated the printer settings documentation

### Dev changes
- Number types in the Rust API use u32 where possible to avoid BigInt in Dart
- Updated Dart and Rust dependencies and simplified the Windows pipelines

## 0.8.5

### Changes
- Added a toggle to the template preview to hide the photos
- Improved styling of the log viewer
- Photos in the manual collage screen use less memory

### Bugfixes
- Possibly fixed errors caused by missing QR codes

### Dev changes
- Replaced the logging library by talker
- Added a justfile with commonly used development commands
- Added an explicit build_runner step to the pipelines

## 0.8.4

### Bugfixes
- Fix a compile error on Windows by disabling the webcam decoding capabilities for now

## 0.8.3

### Changes
- The Gallery uses less memory by caching images at their displayed size

### Dev changes
- Upgraded packages

## 0.8.2

### New features
- The capture mode is now stored in the EXIF data of photos

### Dev changes
- Upgraded Dart and Rust packages and fixed an analyzer warning

## 0.8.1

### New features
- The Sentry DSN can be overridden using a file

### Changes
- Auto focus before capture is now disabled by default (value 0) and the setting has a clearer explanation

### Bugfixes
- Fix the EXIF creation date being off by the timezone offset
- Photos are written to disk with a lock, so incompletely written files are no longer read
- Fix several possible null check errors, for example when pressing the print button and navigating quickly
- Fix fallback and error images not loading correctly in some places

### Dev changes
- Updated the README and dependencies

## 0.8.0

### New features
- Direct printing using CUPS (IPP) with printer enumeration and printer selection independent of the print backend
- The printer issue dialog can release stuck CUPS jobs
- Setting to ignore TLS errors of the IPP client
- Files are uploaded to ffsend with the original or a unique filename

### Changes
- A loading screen is shown while checking printers on the Start screen to avoid unwanted extra dialogs
- The printer status dialog is disabled for now

## 0.7.4

### New features
- Find my face: guests can take a photo of themselves to find the photos they are in, using a face recognition server
- Filtering, sorting and grouping by number of people in the Gallery
- Settings for face recognition

### Bugfixes
- Fix a macOS build issue

## 0.7.3

### New features
- The MQTT password is now stored in secure storage

### Bugfixes
- Fix reading back EXIF data when it is partly broken
- MakerNote EXIF data is written as the correct type

## 0.7.2

### Dev changes
- Windows builds are forced to use the stable-gnu toolchain
- Upgraded Dart and Rust packages

## 0.7.1

### New features
- Color picker for the theme primary color, which is also used as accent color, for confetti and for the QR code animation
- New QR code sharing dialog and new modal dialogs
- Printer checks (CUPS) with printer issue dialog and warnings on the Share screen
- The Gallery groups photos by date and hour, and has a draggable scrollbar with smooth scrolling
- Source image file names and hashes are written to the EXIF data of collages
- Setting to allow scroll gestures with a mouse
- Setting for the timeout before returning to the Start screen

### Changes
- The Gallery background live view is hidden while in the Gallery
- The activity monitor timer also resets on scrolling and keyboard input
- Lottie animations play at the maximum frame rate
- Larger image loader animation

### Bugfixes
- Fix a crash when opening the photo details screen
- Fix a memory leak in the image widget
- Fix autofocus being fired when it should not be active
- Fix closing the gPhoto2 camera handle when closing the window

### Dev changes
- Upgraded flutter_rust_bridge to v2 and refactored the Rust API into separate files
- Added Widgetbook for developing widgets
- Cleanup of CI and build scripts

## 0.7.0

### New features
- Live view and captured photos can be rotated, flipped and cropped, and use a custom aspect ratio, honored everywhere in the UI
- Background blur setting for live view
- Automatic autofocus before capture
- Extra files offered by a camera (e.g. a RAW image) can be ignored
- Photo transforms and crop are applied to collages
- New loader animation

### Changes
- Live view image processing is partly moved to the CPU for a higher FPS
- Default live view filter quality is medium to work around a Flutter bug
- macOS: the sandbox is disabled to allow access to USB cameras

### Dev changes
- Upgraded to Flutter 3.19
- PR CI only runs for non draft PRs

## 0.6.10

### Dev changes
- Dependabot now also updates and groups GitHub Actions dependencies

## 0.6.9

### Dev changes
- Upgraded Flutter to 3.16.4 and updated Dart and Rust dependencies
- Enabled more analysis rules

## 0.6.8

### Dev changes
- Fixed the Windows release pipeline paths for Flutter 3.16

## 0.6.7

### New features
- MQTT: the app publishes its version and settings, and settings can be changed using the update_settings topic
- Options for the manual collage creation screen, with support for shift and ctrl + click

### Bugfixes
- Fix retained MQTT messages for topics we are not subscribed to
- Fix the locale not being updated when changing the language

### Dev changes
- Reconfigured routing: Settings is now a separate route
- Upgraded to Flutter 3.16.0 and updated dependencies
- Added development scripts

## 0.6.6

### New features
- FPS counter

### Changes
- Duplicate gPhoto2 live view frames are detected and skipped

## 0.6.5

### New features
- Click sound effect
- Lottie animations can be added to the Start screen
- Upload progress for ffsend is shown

### Bugfixes
- Fix a capture error when the output folder does not exist
- Fix the click sound not working when clicking fast

## 0.6.4

### New features
- Audio support (with settings): a sound is played when the Share screen opens
- Audio on Linux using just_audio_mpv

## 0.6.3

### Bugfixes
- Removed routes are no longer published to MQTT

### Dev changes
- Updated packages

## 0.6.2

### Bugfixes
- Fix the current route being reported to MQTT as 'Widget' instead of the actual screen
- Fix a macOS build issue

## 0.6.1

### Changes
- The MQTT password field now hides the password
- Added a Verify Server Certificate setting for MQTT

### Bugfixes
- Fix settings not being saved when closing the settings while a text field has focus
- Fix settings being saved after every typed character
- Fix the MQTT secure flag setting not being applied

## 0.6.0

### New features
- MQTT integration with Home Assistant, including settings, a connection indicator, automatic discovery and publishing of the current screen, capture state and statistics
- Captured images are stored to disk, with settings for photo persistence
- Sony Imaging Edge Desktop path setting is only shown when that capture method is selected

### Changes
- Missing settings keys are always recreated with their defaults
- Simplified hotkey configuration

### Bugfixes
- Previous gPhoto2 events are cleared after capturing to prevent lag during the next capture

### Dev changes
- Upgraded Flutter to 3.13.6 and flutter_rust_bridge to 1.82.1

## 0.5.3

### Bugfixes
- The helper library is now initialized before the camera and webcam implementations use it

## 0.5.2

### Bugfixes
- GTK print backends are included in Linux builds

## 0.5.1

### Changes
- Adjusted the row sizes of the single-photo layout

## 0.5.0

### Bugfixes
- Clear camera events before capturing with libgphoto2 to load the right file when using JPEG+RAW capturing

## 0.4.17

### Dev changes
- The Linux AppImage release file now includes the version number
- Added rust-cache and PR CI for the Linux and macOS pipelines

## 0.4.16

### New features
- Setting for the gPhoto2 capture target

### Changes
- Improved logging of gPhoto2 photo downloads

### Dev changes
- Added rust-cache to the Windows pipelines

## 0.4.15

### Dev changes
- Bundled Linux dependencies ignore glibc libraries for compatibility with newer distributions
- Dependabot groups its pull requests per ecosystem

## 0.4.12

### Dev changes
- Fix the execute permission of AppRun in the Linux AppImage

## 0.4.11

### Dev changes
- Fix the .desktop file of the Linux AppImage

## 0.4.10

### Dev changes
- Linux releases are now built as AppImage, bundling the dynamic libraries

## 0.4.8

### New features
- Documentation website (mdBook) with a getting started guide, settings overview, camera, printer, template and event checklist pages and connection diagrams

### Changes
- Hotkeys use the native Flutter Shortcuts widget instead of a package
- Replaced the file picker library by the official Flutter library

### Bugfixes
- Fix a black collage image
- Fix an issue opening the manual collage screen

### Dev changes
- Upgraded to Flutter 3.13.0 and updated packages and build files
- Enabled many new linter rules

## 0.4.7

### Dev changes
- Linux builds include the additional libgphoto2 libraries
- Upgraded Flutter and Rust packages

## 0.4.6

### Bugfixes
- Possibly fix the libgphoto2 supporting library environment variables not being found

## 0.4.5

### New features
- Templating settings page with template debug: select the template to show, toggle background and foreground, export the template

### Dev changes
- Bundled the libraries required by libgphoto2 camlibs and iolibs
- Faster Windows pipelines using sccache

## 0.4.3

### Bugfixes
- Fix dialogs not working from the Settings screen
- libgphoto2 environment variables are now set from Dart defines

## 0.4.2

### Dev changes
- Linux releases are built on Ubuntu 20.04 instead of 22.04

## 0.4.1

### New features
- Ctrl/Cmd+R hotkey to restart live view
- Loading spinner on the multi capture screen

### Changes
- Single picture layout is centered

### Bugfixes
- Fix a translation issue

## 0.4.0

### New features
- Support for digital cameras using gPhoto2: live view and capturing (tested with a Nikon D3400), with settings for capture delay and special camera handling
- App language setting, with English and Dutch translations of the end user screens
- Transition effect settings (confetti and filter quality settings moved to a new UI tab)
- Hotkey to navigate to Home
- Spinner while single photo mode loads the photo

### Bugfixes
- The gPhoto2 camera is disposed when the app is closed

### Dev changes
- Upgraded Flutter to 3.10.5 and updated packages
- Added localization generation to the build steps and CI

## 0.3.5

### Bugfixes
- Reverted the file_picker package to fix a crash on Windows

## 0.3.4

### Bugfixes
- Fix a crash in the Photos manager

## 0.3.3

### Dev changes
- Cleanup of the manager initialization

## 0.3.2

### Dev changes
- Added filter quality debug settings

## 0.3.1

### Dev changes
- Added Sentry for error reporting and upgraded packages

## 0.3.0

### New features
- Multiple printers: the printer to use is selected round robin
- Notifications for printer problems and for large print queues, with a setting for the warning threshold (Windows)
- Hero animation from the Gallery to the Photo Details screen

### Changes
- The Photo Details page is opaque to keep the Gallery image cache alive and can be dismissed easily

### Dev changes
- Enabled more linter rules and upgraded packages

## 0.2.4

### Dev changes
- Fix the Windows build command in the release pipeline

## 0.2.3

### Dev changes
- Added PR CI and fixed the Windows release pipeline

## 0.2.2

### Dev changes
- First bits of gPhoto2 initialization for Windows and Linux, with the result logged

## 0.2.1

### Dev changes
- Upgraded Flutter to 3.10.2 and switched to the gnu toolchain on Windows
- CI/CD stops when analyze finds errors

## 0.2.0

### Changes
- Webcam live view is now rendered using a texture, which is faster
- Live view stream errors, broken camera frames and a broken camera connection are detected and handled
- Added a static noise live view source for debugging

### Bugfixes
- Fix the app crashing when switching the camera input
- Fix live view breaking after a Hot Restart
- Fix error spam after a live view source is disposed

### Dev changes
- Upgraded Flutter to 3.10.1 and updated packages

## 0.1.5

### Dev changes
- Re-enabled Dart/Rust bridge code generation and upgraded packages

## 0.1.3

### New features
- Gallery screen with a photo details screen (including printing) and a manual collage creation screen

### Changes
- Missing settings are loaded with their defaults, which fixes settings being reset when the format changes
- Live view frames are processed in the correct order, frames that arrive too fast are skipped
- Dropped camera frames are counted in the stats

### Dev changes
- Upgraded to Flutter 3.10.0 and fixed CI/CD

## 0.1.0

### New features
- Statistics (including taps and retakes) shown on the Settings screen and persisted
- Settings for collage padding and collage aspect ratio
- Support for file images
- The print button gives more feedback
- Loading spinner on image widgets

### Bugfixes
- Fix memory usage while Dart code is paused

## 0.0.x

The initial versions of the app, with the main features that existed by then.

### New features
- Start screen, single and multi photo capture screens with countdown and flash animation, and a Share screen
- Photo collages with selectable layouts (1 to 4 photos), templates with background and foreground, and a collage maker screen to choose photos
- Capture using a webcam (live view, with flipping, cropping and rotation) or a Sony camera using an AutoIt script
- Printing of photos, with printer selection and printer output settings
- Sharing through ffsend with a QR code and confetti
- Settings screen (opened with Ctrl+S) with capture, output, webcam, printer, template and UI settings, and a log viewer
- Full screen mode and automatically returning to the start screen after inactivity
- Rust image pipeline for JPEG encoding and decoding, cropping and rotation
- Windows, macOS and Linux builds with CI/CD
- Rebranded as MomentoBooth
