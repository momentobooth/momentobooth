# Setup

## Stack

* Languages: [Dart](https://dart.dev/), [Rust](https://www.rust-lang.org/), C++ (Windows, Linux), Swift (macOS)
  * Dart <-> Rust glue: [flutter_rust_bridge](https://pub.dev/packages/flutter_rust_bridge)
* UI: [Flutter](https://flutter.dev/)
  * UI kit: [fluent_ui](https://pub.dev/packages/fluent_ui)
  * Routing: [go_router](https://pub.dev/packages/go_router)
* Webcam: [Nokhwa](https://crates.io/crates/nokhwa)
* Printing: [Printing](https://pub.dev/packages/printing)
* Logging: [Talker](https://pub.dev/packages/talker)
* Data classes: [Freezed](https://pub.dev/packages/freezed)
* Firefox Send client: [ffsend-api](https://crates.io/crates/ffsend-api)
* JPEG decoding: [zune-jpeg](https://crates.io/crates/zune-jpeg), encoding: [jpeg-encoder](https://crates.io/crates/jpeg-encoder)

## Requirements

For all languages, frameworks and tools, we support the latest versions.

### For all platforms

* `flutter_rust_bridge_codegen`
  * Install using Cargo:

    ```sh
    cargo install flutter_rust_bridge_codegen --version 2.13.0
    ```

* `cargo-bundle-licenses`, used to collect the licenses of the Rust dependencies for the About screen
  * Install using Cargo:

    ```sh
    cargo install cargo-bundle-licenses --version 4.2.0
    ```

* Flutter SDK 3.47.0+
  * Be sure that the `flutter` command is available globally as `flutter_rust_bridge_codegen` needs it.\
    This is especially important when using Flutter SDK managers like `asdf` or `fvm`
* Optional: For building the documentation mdBook and some extensions for mdBook are needed
  * Install the versions the documentation workflows use with `just install-mdbook`
  * Build the documentation with `just build-docs`, which also installs Mermaid (it is not kept in the repository)

* Be sure to read the docs for troubleshooting and workarounds

### On Windows

* **Visual Studio 2026 Build Tools**
  * Optional: full Visual Studio 2026 installation
  * Select *Desktop development with C++* under the *Workloads* tab
    * Under installation details on the right panel, select the MSVC Build Tools, Windows 11 SDK, and C++ ATL (needed for Flutter secure storage plugin)
* **Rust**
  * Recommended installation via [`rustup`](https://rustup.rs/) to keep components up to date
  * Use default options (MSVC host, target, and toolchain)
* **LLVM**, needed by bindgen to generate the Rust bindings for libgphoto2
  * Install using `winget install LLVM.LLVM`, or with the installer from the [LLVM releases](https://github.com/llvm/llvm-project/releases)
  * If LLVM is not installed in the default location, set `LIBCLANG_PATH` to the folder containing `libclang.dll`
* **libgphoto2** and its dependencies are downloaded prebuilt from [momentobooth/native-deps](https://github.com/momentobooth/native-deps) by `just get-native-deps` (or run `windows/get_native_deps.ps1` directly)
  * This also writes `.cargo/config.toml`, which points Cargo to the downloaded libraries
  * The Windows build copies the libraries next to the executable, so no `PATH` changes are needed

### On macOS

* **A Mac with Apple Silicon** running macOS 15 or newer, Intel Macs are not supported
  * The Xcode project and the Rust plugin exclude `x86_64` (`EXCLUDED_ARCHS`), so `flutter build macos` only builds for Apple Silicon
* **Xcode**
  * Installing from the App Store is recommended (automatic updates)
* **Rust** (`aarch64-apple-darwin`)
  * Recommended installation via [`rustup`](https://rustup.rs/)
  * `rustup` is also available via [Homebrew](https://formulae.brew.sh/formula/rustup)
* **pkgconf**, used by the Rust build scripts to find libgphoto2
  * Install with

    ```sh
    brew install pkgconf
    ```

* **libgphoto2** and its dependencies are downloaded prebuilt from [momentobooth/native-deps](https://github.com/momentobooth/native-deps) by `just get-native-deps` (or run `macos/get_native_deps.sh` directly)
  * This also writes `.cargo/config.toml`, which points Cargo to the downloaded libraries
  * The Xcode build copies the libraries into `MomentoBooth.app/Contents/Libs`, for debug builds too, so a Homebrew installation of libgphoto2 is not needed and not used
  * The minimum macOS version is that of the downloaded libraries, see the [native-deps README](https://github.com/momentobooth/native-deps#build-configuration)

* **Code signing certificates**
  * Both debug and release builds need a certificate and provisioning profile from the MomentoBooth certificates repository, see [Code signing on macOS](#code-signing-on-macos)

### On Linux

* **System packages**
  * See the [Flutter documentation](https://docs.flutter.dev/get-started/install/linux/desktop#development-tools) for a list of required packages
  * Note: the installation command provided by Flutter may only work on Ubuntu — check your distro’s package names
* **Additional packages**

  ```
  llvm libssl-dev libdigest-sha-perl libcurl4-openssl-dev libasound2-dev libgphoto2-dev libsecret-1-dev libusb-1.0-0-dev liblzma-dev
  ```

* **Rust** (`x86_64-unknown-linux-gnu` or `aarch64-unknown-linux-gnu`, depending on your architecture)
  * Recommended installation via [`rustup`](https://rustup.rs/)

## Build steps

### Using `just` (recommended)

Please note: This method expects global [fvm](https://fvm.app/) to be available and [just](https://github.com/casey/just?tab=readme-ov-file#installation).

1. Run `just` from the root folder of the repository
2. Run `flutter run` or use your IDE to run the application

### Manually

Please note: Run all commands from the root folder of the repository, unless mentioned otherwise.

0. On Windows and macOS, download the native dependencies.

   ```
   ./windows/get_native_deps.ps1
   ```

   ```sh
   ./macos/get_native_deps.sh
   ```

1. Generate translation files.

   ```sh
   flutter gen-l10n
   ```

2. Generate Rust <-> Dart code

   ```
   flutter_rust_bridge_codegen generate
   ```

    * Note: Make sure to **re-run this command** if you changed anything in the Rust subproject.
3. Generate Dart helper code

   ```
   dart run build_runner build
   ```

4. Generate the open source license overview (optional, the About screen shows a notice when it is missing)

   ```
   dart run tool/generate_licenses.dart
   ```

    * Note: The toolchain and bundled native libraries are maintained by hand in `licenses/manual_licenses.toml`. On Windows and macOS, `libgphoto2` and its dependencies are taken from the manifest of the downloaded native dependencies instead.
5. Build and run the app with `flutter run` or use your IDE to run the application
    * Note: This will automatically build the Rust subproject before building the Flutter project, so no need to worry about that!

## Linux Flatpak

Linux releases are distributed as a Flatpak, built from `linux/packaging/flatpak/io.github.momentobooth.MomentoBooth.yml`. The whole build runs inside the GNOME SDK, so the application is built against the same libraries (glibc, GTK) as it runs with, independent of the build machine. No development environment is needed on the host, only Flatpak with the Flathub repository.

1. Install flatpak-builder and the SDK with its extensions (once):

   ```sh
   flatpak install --user flathub org.flatpak.Builder org.gnome.Sdk//51 org.gnome.Platform//51 org.freedesktop.Sdk.Extension.rust-stable//26.08 org.freedesktop.Sdk.Extension.llvm22//26.08
   ```

2. Build and install the Flatpak, from the root folder of the repository:

   ```sh
   flatpak run org.flatpak.Builder --user --install --force-clean --disable-rofiles-fuse build/flatpak linux/packaging/flatpak/io.github.momentobooth.MomentoBooth.yml
   ```

3. Run it with `flatpak run io.github.momentobooth.MomentoBooth`.

To install the result on another machine, export a single-file bundle with `flatpak build-bundle --runtime-repo=https://flathub.org/repo/flathub.flatpakrepo ~/.local/share/flatpak/repo MomentoBooth.flatpak io.github.momentobooth.MomentoBooth`.

Notes on the manifest:

* `libgphoto2` is built as a module with the same options as the prebuilt native dependencies of Windows and macOS. Its dependencies (`libusb`, `libexif`, `libltdl`) are part of the runtime.
* The build tools (`flutter_rust_bridge_codegen`, `cargo-expand`, `cargo-bundle-licenses`) and the Flutter SDK are separate modules, which flatpak-builder caches in `.flatpak-builder/` between builds and leaves out of the result. Only the application module is rebuilt when the sources change.
* The build downloads pub packages, crates and the Flutter engine artifacts, so it needs network access. This is fine for self-hosted bundles, but not allowed on Flathub.
* Cargokit runs `cargo` through `rustup`, which the SDK does not have. `linux/packaging/flatpak/rustup` is a minimal stand-in for the calls it makes.
* The CI writes the Sentry configuration to `linux/packaging/flatpak/dart-defines.json` (not committed), which the build passes to `flutter build` when it exists.
* `--disable-rofiles-fuse` is needed because flatpak-builder runs as a Flatpak itself, in which FUSE is not available.

## libgphoto2 driver locations

Camera support in `libgphoto2` is split into separate driver libraries, which it loads at runtime: camera drivers (*camlibs*, e.g. `ptp2`) and port drivers (*iolibs*, e.g. `usb1`). Each type is loaded from its own directory, which `libgphoto2` determines as follows:

1. If the environment variables `CAMLIBS` and `IOLIBS` are set, it uses those directories.
2. Otherwise it uses the directories that were configured when `libgphoto2` itself was compiled, e.g. `/usr/lib/x86_64-linux-gnu/libgphoto2/2.5.33`. These only exist on the machine where `libgphoto2` was installed to that location, so this only works for a system-wide installation, not for a copy of `libgphoto2` that is bundled with the application.

> Release builds of MomentoBooth bundle `libgphoto2` with its drivers. `libgphoto2` must be pointed *to* those bundled driver directories through the environment variables. MomentoBooth can do this itself: when the [Dart defines](https://dart.dev/libraries/core/environment-declarations) `IOLIBS` and `CAMLIBS` are set at build time (`--dart-define IOLIBS=... --dart-define CAMLIBS=...`), or on Windows and macOS by default, the app resolves these paths relative to the executable's directory and sets the environment variables of its own process before initializing `libgphoto2`. The directories must exist, otherwise initializing gPhoto2 fails.

| Platform | Release builds | Development |
| - | - | - |
| Windows | Built-in default in the app, no Dart defines needed: `libgphoto2_iolibs` and `libgphoto2_camlibs` next to the executable. `windows/CMakeLists.txt` copies them there from `.native_deps\windows-x64` (see `just get-native-deps`). | Same as release builds, as `libgphoto2` is bundled in development too. The drivers end up in `build\windows\x64\runner\Debug`. |
| macOS | Built-in default in the app, no Dart defines needed: `../Libs/Iolibs` and `../Libs/Camlibs`, relative to `MomentoBooth.app/Contents/MacOS`. The Xcode build phase *Embed native dependencies* (`macos/embed_native_deps.sh`) copies them there from `.native_deps/macos-arm64` (see `just get-native-deps`). | Same as release builds, as `libgphoto2` is bundled in development too. The drivers end up in `build/macos/Build/Products/Debug/MomentoBooth.app/Contents/Libs`. |
| Linux | Nothing needed: the Flatpak manifest builds `libgphoto2` with prefix `/app`, so its compiled-in directories (`/app/lib/libgphoto2/<version>` and `/app/lib/libgphoto2_port/<version>`) are where the drivers are inside the Flatpak. | Nothing needed, the system-wide installation of `libgphoto2` uses its compiled-in directories. |

When Dart defines are set on Windows or macOS, they take precedence over the built-in default. Because the app always sets the environment variables on these platforms, setting `IOLIBS` or `CAMLIBS` yourself has no effect there.

## Code signing on macOS

The macOS Xcode project uses **manual** code signing, so *both* debug and release builds need a certificate and a provisioning profile that are not part of this repository:

| Build configuration | Certificate | Provisioning profile |
| - | - | - |
| Debug & Profile (`flutter run`) | Apple Development | `match Development com.momentobooth.photobooth macos` |
| Release (`flutter build macos`) | Developer ID Application | `match Direct com.momentobooth.photobooth macos` |

These are shared through the private MomentoBooth certificates repository and are installed with [fastlane match](https://docs.fastlane.tools/actions/match/). You need read access to that repository — ask a maintainer if you do not have it.

### One-time setup

1. Install the Ruby dependencies (this installs fastlane in the version this repository is tested with):

   ```sh
   bundle install
   ```

2. Copy `.env.example` to `.env` in the root of the repository and fill in the values:

   ```ini
   MATCH_CERTIFICATES_GIT_URL=git@github.com:momentobooth/certificates.git
   MATCH_CERTIFICATES_GIT_FULL_NAME="Your Full Name"
   MATCH_CERTIFICATES_GIT_EMAIL=you@yourdomain.com

   APP_STORE_CONNECT_KEY_ID=ABCD123456
   APP_STORE_CONNECT_ISSUER_ID=00000000-0000-0000-0000-000000000000
   APP_STORE_CONNECT_KEY=base64-of-the-AuthKey_ABCD123456.p8-file
   ```

   * fastlane automatically picks up the `.env` in the root of the repository
   * `.env` is git ignored — never commit it
   * The match passphrase is not part of this file: fastlane asks for it the first time you run one of the lanes below and stores it in your macOS Keychain, so you only have to enter it once — ask a maintainer for it
   * The App Store Connect API key values are the same ones CI uses, see [On CI](#on-ci) for where they come from — ask a maintainer rather than creating a second key

3. Make sure the SSH key of your machine has access to the certificates repository (`ssh -T git@github.com` should greet you by name).

### Installing the certificates

```sh
bundle exec fastlane install_dev_cert      # needed to run debug builds
bundle exec fastlane install_release_cert  # needed to make release builds
```

If you have fastlane installed globally, you can leave out the `bundle exec` prefix.

Both lanes authenticate with the App Store Connect API key, so they never ask you to log in interactively. They install what is in the certificates repository into your login keychain, and create or renew a certificate when the repository does not hold a valid one.

Certificates land in your login keychain, provisioning profiles in `~/Library/Developer/Xcode/UserData/Provisioning Profiles`. To check what you have installed:

```sh
security find-identity -v -p codesigning
```

### When a certificate has expired

`install_dev_cert` renews an expired development certificate by itself: it deletes the old one from the certificates repository, creates a new one, and pushes it back, so everybody else only has to run the lane again.

Renewing the *Developer ID* certificate can not be done this way. Apple only allows that with an **Account Holder** Apple ID (username and password), an API key does not have enough access for that certificate type. Apple also limits how many Developer ID certificates a team can have, so check with the other maintainers first, then run:

```sh
bundle exec fastlane match developer_id --renew_expired_certs true
```

Note that renewing does *not* revoke the old certificate on the Apple Developer portal, so it keeps occupying a certificate slot of the team. Use `fastlane match nuke development` to free slots up, but be careful: that revokes certificates for the whole team.

### Troubleshooting

**`Service key is empty` / `Could not receive latest API key from App Store Connect`**

Apple removed the endpoint that fastlane uses to start an Apple ID login (`https://appstoreconnect.apple.com/olympus/v1/app/config` answers `404`), which breaks every interactive login, including `fastlane spaceauth`. The lanes above avoid it by using the API key.

If you do need an interactive login, hand fastlane the key it cannot fetch itself — it uses the contents of this file when it exists:

```sh
printf '%s' '<authServiceKey>' > /tmp/spaceship_itc_service_key.txt
```

You can read that value from your browser: open App Store Connect, sign out, and in the network tab of the developer tools look up the `X-Apple-Widget-Key` request header of the call to `idmsa.apple.com/appleauth/auth/signin`.

### Release builds and notarization

macOS only starts a downloaded app without warnings when Apple has *notarized* it: Apple scans the signed app and registers a ticket for it. The ticket is then *stapled* to the app and to the dmg, so that Gatekeeper also accepts them on a Mac without an internet connection.

The Xcode build of the Release configuration produces a signature that Apple accepts for this, through three build settings of the Runner target:

| Build setting | Effect |
| - | - |
| `ENABLE_HARDENED_RUNTIME = YES` | Enables the hardened runtime, which notarization requires |
| `OTHER_CODE_SIGN_FLAGS = --timestamp` | Gives every signature a secure timestamp. The scripts that embed the frameworks and the native dependencies (`macos/embed_native_deps.sh`) use this setting as well |
| `CODE_SIGN_INJECT_BASE_ENTITLEMENTS = NO` | Keeps Xcode from adding the `get-task-allow` debugging entitlement, which notarization rejects |

Things to keep in mind:

* Do not change or re-sign the app bundle after the build. Signing it again without its entitlements removes them, after which the Keychain (secure storage) no longer works.
* With the hardened runtime, access to a protected resource needs an entitlement in `macos/Runner/Release.entitlements`, like the one for the camera. Debug builds do not use the hardened runtime, so a missing entitlement only shows up in a release build.
* `macos/ci_notarize.sh <app bundle or dmg>` notarizes and staples. It uses the App Store Connect API key from the same environment variables as fastlane.
* To check a build: `spctl -a -vv MomentoBooth.app` prints `accepted` with `source=Notarized Developer ID`.

### On CI

The release workflow builds the app, notarizes it, puts it in a dmg, and signs and notarizes the dmg. As notarization takes Apple 10 to 15+ minutes per submission, the PR CI workflow only notarizes when it is started manually (*Run workflow* in the Actions tab).

CI uses the `ci_install_release_cert_using_api` lane, which is the same as `install_release_cert` but additionally runs `setup_ci` to install everything into a temporary keychain. **Do not run that lane on your own machine** — the temporary keychain disappears again, and the certificates will not be where Xcode expects them.

Its secrets are configured on the repository in GitHub. The App Store Connect API key values come from [App Store Connect](https://appstoreconnect.apple.com) → *Users and Access* → *Integrations* → *App Store Connect API* → *Team Keys*:

| Variable | Where to find it |
| - | - |
| `APP_STORE_CONNECT_KEY_ID` | The *Key ID* column of the key (10 characters) |
| `APP_STORE_CONNECT_ISSUER_ID` | The *Issuer ID* shown above the table |
| `APP_STORE_CONNECT_KEY` | The downloaded `.p8` file, base64 encoded: `base64 -i AuthKey_XXXXXXXXXX.p8` |

Note that Apple only lets you download the `.p8` file once, at the moment the key is created.

## CUPS integration tests

The functions that print through a CUPS server (`rust/src/api/cups.rs`) are tested against a real CUPS server in Docker, so that changes to the IPP code or an update of the `ipp` crate are verified without a printer. The server is the [`ydkn/cups`](https://hub.docker.com/r/ydkn/cups) image, in which `test/cups/setup.sh` creates a paused queue `MomentoBoothTest` with the driver of a DNP DS620 photo printer. Jobs stay in the paused queue, so no device is needed.

Run them with Docker running:

```sh
just test-cups
```

This starts the server on port 6310 and runs the Rust tests (`cargo test --lib`) with the `CUPS_TEST_URI`, `CUPS_TEST_USERNAME` and `CUPS_TEST_PASSWORD` environment variables. Without `CUPS_TEST_URI`, the CUPS tests return immediately, so a plain `cargo test` does not need Docker. The server keeps running afterwards; its web interface is at <http://localhost:6310> (user `admin`, password `momentobooth`), and `docker rm -f momentobooth-cups-test` removes it.

On CI, the workflow `pr-ci-cups.yml` runs the tests on pull requests that change `rust/` or `test/cups/`.

## Developing tips

### When to re-run build steps

* If you have changed any code in the **Dart** or **Rust** project that could *change the generated bridging code*, you should re-run the `flutter_rust_bridge_codegen generate` or `just gen-bridge` command
  * You can also run `flutter_rust_bridge_codegen generate --watch` or `just watch-bridge` to automatically regenerate the bridging code when you save a file
  * You might need to run `dart run build_runner build --delete-conflicting-outputs` or `just gen-code`
* If you have changed any code related to **JSON** or **TOML serialization**, or **MobX**, you should re-run the `dart run build_runner build --delete-conflicting-outputs` or `just gen-code` command
  * You can also run `dart run build_runner watch --delete-conflicting-outputs` or `just watch-code` to automatically regenerate the code when you save a file
* If you have changed any code related to the **localization**, you should re-run the `flutter gen-l10n` of `just gen-l10n` command

### Using a separate data directory per branch or worktree

All builds share the same application data directory by default, which holds `Settings.toml`, `Projects.toml`, `Stats.toml` and `VersionHistory.toml`. When you switch between branches that add or remove settings, a build that does not know a setting drops it on the next save (a backup is made when that happens, see the settings import page).

To keep the data of a branch or worktree apart, point the application to another directory, either with the `--data-dir` argument or the `MOMENTOBOOTH_DATA_DIR` environment variable. The argument takes precedence. If the directory does not contain `Settings.toml` or `Projects.toml` yet, these are copied from the default directory on startup, so you start with your current configuration.

The projects themselves are not copied: a build with another data directory still opens and saves the same project folders (the project settings are backed up when needed, see the settings import page). The copied settings also include your MQTT connection, so if the application with your normal data directory runs at the same time, change the MQTT client ID of one of them, otherwise they disconnect each other from the broker.

```sh
fvm flutter run --dart-entrypoint-args="--data-dir=.dev-data"
```

### Driving the running app from agents and tools

A running debug build can be controlled from outside the app: tap widgets, enter text, read the widget tree and take screenshots. This is mainly meant for coding agents (such as Claude Code), so they can check a UI change themselves instead of asking you to look at it. It consists of two parts:

* **`test_driver/app.dart`**: a debug entrypoint that enables the [Flutter Driver](https://api.flutter.dev/flutter/flutter_driver/flutter_driver-library.html) extension and then calls the normal `main`. Since it lives outside `lib/`, `flutter_driver` stays a dev dependency and release builds do not contain it.
* **The Dart MCP server** (`dart mcp-server`, part of the Dart SDK): it connects to the running app through the Dart Tooling Daemon (DTD) and offers the driver commands, the widget inspector, runtime errors and hot reload as tools. `.mcp.json` registers it for Claude Code (which asks you to approve it on first use).

`.mcp.json` starts the server with `fvm dart mcp-server`. If your `fvm` is a batch file (e.g. installed with `dart pub global activate fvm`), Claude Code might not be able to start it; a standalone installation of FVM (`fvm.exe`) works.

#### Starting the app

The generated code must exist first; in a fresh checkout or worktree, run `just get-native-deps`, `just gen-bridge`, `just gen-code`, `just gen-l10n` and `just gen-licenses` (`just` without a recipe does all of that, and also installs the tools). Then start the app with the driver entrypoint and its own data directory. `--print-dtd` prints the URI of the Tooling Daemon:

```sh
fvm flutter run -d windows -t test_driver/app.dart --dart-entrypoint-args="--data-dir=.dev-data" --print-dtd
```

The first build compiles all Rust code, which takes several minutes. The line `The Dart Tooling Daemon is available at: ws://…` only appears after the build, once the app runs.

Claude Code sessions compile the Rust dependencies in a build directory shared by all checkouts, set in `.claude/settings.json`, so a new worktree builds faster. On Windows, a worktree also needs it to keep file paths below 260 characters. See [Sharing one Cargo build directory between checkouts](#sharing-one-cargo-build-directory-between-checkouts).

#### Driving the app

From the MCP client:

1. Connect with the `dtd` tool, using `connect` and the URI from the line above. Or, use `listDtdUris` and pick the instance whose workspace root is your checkout (your IDE has its own instances, which may run another copy of the app).
2. Turn off frame sync with `flutter_driver_command`, command `set_frame_sync` and `enabled: "false"`. By default, the driver waits until no animation is running before it looks for a widget. The onboarding and start screens animate continuously, so `tap`, `waitFor` and other commands that look for a widget would time out. `screenshot` is not affected.
3. Get through the onboarding wizard. The app starts there and only continues to the start screen by itself when everything is fine; otherwise it stops on a page, for example when the camera is not available or an update is available. Take a `screenshot` and tap `Next step` until the start screen with the menu bar shows.
4. Use `widget_inspector` (`get_widget_tree`) to see which widgets are present, and `flutter_driver_command` to `tap`, `enter_text`, `waitFor` or take a `screenshot`. `get_runtime_errors` shows exceptions that occurred in the app.

Take, for example, opening the import page of the settings and taking a screenshot of it. These are the arguments of successive `flutter_driver_command` calls:

```text
{"command": "set_frame_sync", "enabled": "false"}
{"command": "tap", "finderType": "ByText", "text": "File"}
{"command": "tap", "finderType": "ByText", "text": "Settings"}
{"command": "tap", "finderType": "ByText", "text": "Import & backups"}
{"command": "screenshot"}
```

#### Finding widgets

Widgets are found by text (`ByText`), type (`ByType`), key (`ByValueKey`), or a combination (`Descendant`, `Ancestor`). A few things are specific to this app:

* The labels of the menu bar follow the UI language of the settings, which `--data-dir` copies from your own: in Dutch, `File`, `Settings` and `Exit` are `Bestand`, `Instellingen` and `Sluiten`. The titles of the settings pages and the onboarding's `Next step` button are always English.
* `get_widget_tree` with `summaryOnly: true` is shorter, but leaves out widgets that are built inside fluent_ui, such as the menu titles. Request the full tree when a label is missing.
* A finder must match exactly one widget, otherwise `tap` fails. In the settings overlay, for example, `Project` appears twice, and so does the title of the open page (in the pane and as the page heading). Narrow it down with a `Descendant` finder and `firstMatchOnly: "true"`.
* `ByValueKey` only supports `String` and `int` keys; the items of the settings pane use enum keys. The tooltip finder (`ByTooltipMessage`) only finds Material tooltips, not the fluent_ui ones this app uses.
* When a command times out (`Timed out waiting for Flutter Driver response.`, after 5 seconds by default), the finder usually matched nothing: check the text, and the language, in the widget tree. For slow steps, pass `timeout` in milliseconds (as a string).
* The settings pane collapses to icons when the window is narrower than about 1000 pixels, so the page titles cannot be found by text then. Keep the default window size.

#### Side effects and stopping

The copied settings include your camera, printer and MQTT connection, and the project folders are not copied (see [Using a separate data directory per branch or worktree](#using-a-separate-data-directory-per-branch-or-worktree)). A driven app therefore uses your real hardware, can disconnect your normal instance from the MQTT broker, and saves changes to project settings in your real projects. Agents should not change project settings, and should not capture or print unless that is what they are testing.

The window blocks closing the usual way. To stop the app, tap `File` and then `Exit`, and stop `flutter run`. Then check that no `photobooth.exe` from your checkout keeps running, since it locks the next build (other ones may be your own instances).

#### Limitations

* The driver cannot send key presses, so hotkeys (Ctrl+S etc.) do not work. Most of them are also available in the menu bar.
* `enter_text` replaces the whole content of the focused text field, so tap the field first. The driver extension replaces text input by an emulation, which means typing on the real keyboard into a text field does not work in this build. The `set_text_entry_emulation` command switches that off, but `enter_text` then fails until it is switched back on.
* It only works with debug builds started through `flutter run`. Linux and macOS (`-d linux`, `-d macos`) should work the same, but are untested.

### Sharing one Cargo build directory between checkouts

Most of a Rust build consists of the dependencies. A debug build produces about 4.5 GB of intermediate files (compiled dependencies, build script output, incremental data), and a checkout that has had both debug and release builds holds about 15 GB in `cargokit_build`. Every new checkout or worktree compiles all of it again from scratch. Cargo's `build-dir` setting moves these intermediate files to a separate directory, while the final libraries stay in the checkout (in `cargokit_build` on Windows and Linux, in Xcode's temporary build directory on macOS). When all checkouts share one such directory, the dependencies are compiled once and reused: a new worktree takes less disk space (about 1.3 GB for its own copy of our crate, instead of 4.5 GB), and its first build only compiles a few crates.

On Windows, there is one more reason. `link.exe` and sccache cannot open files with a path longer than 260 characters (`MAX_PATH`), even with long paths enabled in the registry. Cargokit builds each Rust library in `build\windows\x64\plugins\<plugin>\cargokit_build\`, and the paths below that add up to about 145 characters. A checkout in a deep directory (such as a Claude Code worktree in `.claude\worktrees\<name>`) therefore fails with `LNK1104: cannot open file` or `sccache: error: failed to persist temporary file`, both for our own library and for `super_native_extensions` (a dependency with its own copy of cargokit). With the intermediate files in a short directory, the paths stay below the limit. A directory junction or `subst` drive for the checkout does not help, since the build resolves it to the real (long) path.

`build-dir` requires Cargo 1.91 or newer in the `stable` toolchain, which cargokit uses (`rustup update stable`). Older versions ignore the setting without a warning.

#### Claude Code sessions

`.claude/settings.json` sets `CARGO_BUILD_BUILD_DIR` to `{cargo-cache-home}/build/momentobooth` for Claude Code sessions, on all platforms. `{cargo-cache-home}` is `CARGO_HOME`, by default `~/.cargo` (`%USERPROFILE%\.cargo` on Windows).

Worktree sessions in the Claude desktop app, however, read their settings from the **main checkout**, not from the worktree. They only get the variable when the branch checked out in the main checkout contains `.claude/settings.json`. It is therefore recommended to also set the variable in `.claude/settings.local.json` of your main checkout, which is not tracked and does not depend on the branch:

```json
{
  "env": {
    "CARGO_BUILD_BUILD_DIR": "{cargo-cache-home}/build/momentobooth"
  }
}
```

This is also the place to choose another location, e.g. `"K:/cargo-build/momentobooth"`. Put the shared directory **outside every checkout**, in a directory of its own on a drive with enough space, and not inside a checkout (such as its `build/` directory):

* All checkouts use it, so `flutter clean` or `git clean -fdx` in that one checkout would delete it for all of them, even while another worktree is building (Cargo's lock does not prevent deleting it). Removing or cloning that checkout again would take it along as well
* Outside the project directories, the several GB of build files stay out of the backups and search indexes of your projects
* A short path leaves more room below the path limit of Windows

Sessions made with `claude --worktree` may read the settings of the worktree itself instead (this has not been verified per platform). If they do not get your value, add `.claude/settings.local.json` to a `.worktreeinclude` file in the repository root, so that Claude Code copies it into each new worktree; this only works for gitignored files, which is why `.gitignore` lists it. The variable cannot go in your user-level `~/.claude/settings.json`, since the project's `.claude/settings.json` takes precedence over it. A session that was started before the setting existed does not have the variable; restart it, or set the variable in the command. On Windows, a directory junction at `%USERPROFILE%\.cargo\build` does not work to move the directory: Cargo then fails to create its subdirectories.

Our own crate gets its own artifacts in every checkout (see below), so a new checkout always compiles it once. Repeated builds in the same checkout compile nothing. When builds alternate between checkouts, however, a build compiles a few crates again, depending on the platform:

| Platform | Compiled again when switching between checkouts | Status |
| - | - | - |
| Windows | `libgphoto2_sys`, `libusb-sys`, `gphoto2` and our crate (about 20 seconds) | tested with the Flutter build |
| macOS | `libgphoto2_sys`, `libusb-sys`, `gphoto2` and our crate | untested |
| Linux | our crate (1 to 3 seconds) | tested with `cargo test` (`just test-rust`), not with the Flutter build |

On Windows, debug and release builds were tested with the default directory under `%USERPROFILE%`, whose path contains a space (from the user name). On Windows and macOS, `just get-native-deps` writes a `.cargo/config.toml` that points pkgconf to the checkout's own `.native_deps`, so the crates that find libgphoto2 and libusb through it are compiled again. On Linux, pkg-config finds the system packages, which are the same for every checkout. Our crate is compiled again on every platform, since its build script (`rust/build.rs`) is still shared between checkouts: Cargo checks it against the newest file of the package, including that file's absolute path, so it runs again after a build in another checkout, and the crate with it. This only costs time; each checkout still gets its own library. On macOS, cargokit runs as a build phase of Xcode, and whether Xcode passes the variable on to it has not been verified yet; `rust_builder/cargokit/build_pod.sh` prints its environment, so the Xcode build log shows whether `CARGO_BUILD_BUILD_DIR` arrives. Flatpak and CI builds do not get the variable and keep building in the checkout.

Our own crate needs some care. Cargo identifies a crate in the workspace by its path *relative* to the workspace root (`rust/`), so without further measures all checkouts would write the same artifact in the shared directory. A checkout whose files are older than the last build in another checkout could then silently get the library of that other checkout. To prevent this, our crate depends on `checkout_id` (`rust_builder/checkout_id/`), an empty crate outside the workspace root. Cargo identifies that one by its *absolute* path, and since a crate's identity includes that of its dependencies, our crate gets its own artifacts in every checkout, while the dependencies from crates.io and git are still shared. `checkout_id` must therefore stay outside `rust/`, and `rust/src/lib.rs` must keep using it.

Cargo locks the directory while building, so two builds at the same time (in two worktrees, or with rust-analyzer running `cargo check`) wait for each other. Cargo then prints `Blocking waiting for file lock on build directory`; for an agent, such a build can look like a hang and run into a command timeout.

#### Builds outside Claude Code

Without the variable, a build keeps all intermediate files in the checkout. If you work with several checkouts, or let Claude Code build in your own checkout (which otherwise compiles everything a second time), it is recommended to use the shared directory for your own builds too:

* **Windows and macOS**: set the user environment variable `MOMENTOBOOTH_CARGO_BUILD_DIR` to the same location as in your `.claude/settings.local.json` (outside every checkout, see above), or else to `{cargo-cache-home}/build/momentobooth`, and run `just get-native-deps` in each checkout. The script then adds `build-dir` to the checkout's `.cargo/config.toml`, so it applies to the Flutter build and to `cargo` commands in `rust/`, and to no other project
* **Linux**: `just get-native-deps` writes no `.cargo/config.toml` there, so create one in the root of each checkout yourself:

  ```toml
  [build]
  build-dir = "{cargo-cache-home}/build/momentobooth"
  ```

Do not set `CARGO_BUILD_BUILD_DIR` itself as a user environment variable, since that would put the build files of all your Rust projects in this directory. With the shared directory, `flutter clean` no longer removes the intermediate files; see below for cleaning up.

#### Existing checkouts

The `cargokit_build` directories of existing checkouts still contain the intermediate files of earlier builds. Once a checkout builds with the shared directory, these are no longer used: only the final libraries in `cargokit_build` are updated. Deleting `build\windows\x64\plugins\*\cargokit_build\` (or `build/` as a whole) is safe and frees that space; the next build creates it again. Checkouts that do not use the shared directory for your own builds keep using these files.

#### Cleaning up

The shared directory is never cleaned up by itself, and grows when:

* branches use different versions of a dependency
* a checkout builds for the first time, since it gets its own copy of our crate (about 1.3 GB for a debug build), which stays after the checkout is removed
* the Rust toolchain is updated, since every new compiler version compiles all dependencies again (about 4.5 GB for a debug build)

Removing a worktree does not shrink it. To clean up, delete the directory (`~/.cargo/build/momentobooth`, or the path you configured) while nothing builds: no Claude Code session, no `flutter run` and no rust-analyzer, since Cargo's lock does not prevent deleting it. The next build compiles all dependencies again. Note that `cargo clean` in any checkout also deletes the whole shared directory, so it affects all checkouts.

### Adding a new screen using the VS Code extension Template

1. Make sure to have the [Template extension](https://marketplace.visualstudio.com/items?itemName=yongwoo.templateplate) installed
2. Right click the `views` folder in VS Code Explorer
3. Click *Template: Create New (with rename)*, pick the `view` template
4. Pick a name, enter it in `{snake_case}_screen` format (e.g. `settings_screen` or `email_photo_screen`), press Enter
5. Your new view should be available!
