# AGENTS.md

This file provides guidance to AI coding agents (such as Claude Code) when working with code in this repository.

## Markdown Style

Do not hard-wrap prose lines in Markdown files (e.g. at 80/100 characters). Write each paragraph as a single line and let the editor's word-wrap handle display. Line breaks should only occur between actual block elements (paragraphs, list items, headings), not inside a sentence or paragraph.

## Project Overview

MomentoBooth is a cross-platform photo booth application (Windows, Linux, macOS) built with **Flutter (Dart)** for the UI and **Rust** for performance-critical hardware control, image processing, and native integrations. The two layers communicate via **flutter_rust_bridge v2**.

## Commands

All build tasks use `just` (see `justfile`). Flutter commands use `fvm flutter` (Flutter Version Manager).

| Task | Command |
|------|---------|
| Install dependencies | `just` (default recipe) |
| Get Flutter deps | `just get-deps` |
| All PR checks (regenerate code, analyze, Flutter and Rust tests) | `just check` |
| Quick check (analyze and Flutter tests, no codegen) | `just check-quick` |
| Run tests | `just test` |
| Run Rust unit tests | `just test-rust` |
| Lint (Dart analysis) | `just lint` |
| Build release | `just build-release` |
| Single test file | `fvm flutter test test/path/to/file_test.dart` |

### Code Generation

Generated files (`*.freezed.dart`, `*.g.dart`, `lib/src/rust/`) are not committed and must be regenerated after model or Rust API changes:

| Task | Command |
|------|---------|
| Generate Rust↔Dart bridge | `just gen-bridge` |
| Generate Freezed/MobX/JSON | `just gen-code` |
| Generate localizations | `just gen-l10n` |
| Generate license overview | `just gen-licenses` |
| Watch bridge changes | `just watch-bridge` |
| Watch Dart gen changes | `just watch-code` |

After pulling changes that modify `rust/src/api/**/*.rs` or any `*.dart` model files, run `just gen-bridge` and/or `just gen-code` before building.

## Architecture

### Flutter Side (`lib/`)

```
lib/
├── main.dart                  # Entry point
├── momento_booth_app.dart     # Root widget + go_router routing
├── views/                     # UI screens (Fluent UI widgets)
├── managers/                  # MobX stores — all app state lives here
├── models/                    # Freezed immutable data classes
├── repositories/              # Persistence (TOML config, encrypted storage)
├── hardware_control/          # Camera/printer abstractions (Dart side)
├── l10n/                      # ARB localization files (en, nl, fr, de)
└── src/rust/                  # Auto-generated Rust↔Dart FFI bindings
```

**Before adding a new widget**, check `documentation/src/widget_overview.md` — a grep-friendly catalog of every reusable widget under `lib/views/`, organized by folder, to avoid duplicating an existing one. **After adding, removing, renaming, or moving a widget**, update `documentation/src/widget_overview.md` to match — it must stay in sync with the actual widgets under `lib/views/`.

**UI framework:** `fluent_ui` (Windows design language)
**Routing:** `go_router`
**State management:** MobX (`mobx` + `flutter_mobx`) — managers are MobX stores observed by views
**Models:** `freezed` for immutability and serialization

### Rust Side (`rust/src/`)

```
rust/src/
├── api/           # Functions exposed to Dart via flutter_rust_bridge
│   ├── nokhwa.rs  # Webcam capture
│   ├── gphoto2.rs # Digital camera (libgphoto2)
│   ├── cups.rs    # Printing (CUPS / IPP)
│   ├── ffsend.rs  # Photo sharing (Firefox Send)
│   ├── images.rs  # Image processing
│   └── sfx.rs     # Sound effects
├── hardware_control/
│   └── live_view/ # Live camera feed streaming
├── models/        # Shared data structures
└── utils/         # Image utilities, network clients
```

### Flutter↔Rust Bridge

- Config: `flutter_rust_bridge.yaml` maps `rust/src/api/**/*.rs` → `lib/src/rust/`
- To add a new Rust function callable from Dart: add it to a file under `rust/src/api/`, then run `just gen-bridge`
- Generated Dart bindings land in `lib/src/rust/api/` and `lib/src/rust/frb_generated.dart`

### Running the App During Development

When you run the app (e.g. to verify a change), give it its own data directory with `--data-dir=.dev-data` (e.g. `fvm flutter run --dart-entrypoint-args="--data-dir=.dev-data"`), or set `MOMENTOBOOTH_DATA_DIR`. Without it, every branch and worktree shares the user's real `Settings.toml`, and a build that lacks a setting drops it on the next save. `.dev-data/` is gitignored and relative to the working directory, so each worktree gets its own. On first start, `Settings.toml` and `Projects.toml` are copied from the default data directory, so the app starts with the user's configuration (including hardware and MQTT settings, so do not run it next to the user's own instance with the same MQTT client ID). Projects are not copied: the app still opens the user's real project folders. See "Using a separate data directory per branch or worktree" in `documentation/src/dev_setup.md`.

### Verifying UI Changes Yourself

You can drive the running app to check a UI change (tap, enter text, read the widget tree, take screenshots) through the `dart` MCP server from `.mcp.json` (`fvm dart mcp-server`):

1. Make sure the generated code exists (a fresh worktree needs `just get-native-deps`, `just gen-bridge`, `just gen-code`, `just gen-l10n` and `just gen-licenses`).
2. Start the debug entrypoint `test_driver/app.dart`, which enables the Flutter Driver extension, as a background command: `fvm flutter run -d windows -t test_driver/app.dart --dart-entrypoint-args="--data-dir=.dev-data" --print-dtd` (`-d linux` or `-d macos` on those platforms, both untested). The first build compiles all Rust code and takes several minutes.
3. Wait for the line `The Dart Tooling Daemon is available at: ws://…` (printed after the build) and connect with the `dtd` tool (`connect` with that URI). `listDtdUris` also finds it; pick the instance whose workspace root is your working directory, since the user's IDE has its own instances.
4. Call `flutter_driver_command` with `set_frame_sync` and `enabled: "false"` first. With frame sync on, the driver waits for animations to stop before it looks for a widget, and the onboarding and start screens animate continuously, so `tap`, `waitFor` etc. time out.
5. The app starts in the onboarding wizard, which may stop on a page (camera, subsystem status, update available). Take a `screenshot`; tap `Next step` until the start screen with the menu bar shows.
6. Use `widget_inspector` (`get_widget_tree`) to find widgets, `flutter_driver_command` to `tap`, `enter_text`, `waitFor` and take a `screenshot`, and `get_runtime_errors` to check for exceptions.

Things that trip up the driver in this app:

- The driver cannot send key presses, so hotkeys like Ctrl+S do not work. Open the settings overlay with `tap` on `File` and then `Settings`. These menu labels follow the UI language of the copied settings (`Bestand` and `Instellingen` in Dutch, `Exit` is `Sluiten`); settings page titles and `Next step` are always English.
- `summaryOnly: true` leaves out widgets built inside fluent_ui, such as the menu titles; request the full tree when a label is missing.
- A finder must match exactly one widget, otherwise `tap` fails (e.g. `Project` and the open page's title appear twice in the settings overlay). Narrow it with a `Descendant` finder and `firstMatchOnly: "true"`.
- `ByTooltipMessage` only finds Material tooltips, not fluent_ui ones, and `ByValueKey` only String and int keys (the settings pane uses enum keys).
- A timeout (`Timed out waiting for Flutter Driver response.`, after 5 s) usually means the finder matched nothing: check the text and language in the tree. Pass `timeout` (milliseconds, as a string) for slow steps.
- `enter_text` replaces the whole content of the focused text field; tap the field first. Turning text entry emulation off makes `enter_text` fail.
- The app uses the user's real camera, printer and MQTT connection from the copied settings, and opens the user's real project folders. Do not change project settings, and do not capture or print unless the task needs it.
- The window blocks closing the usual way. When done, tap `File` and then `Exit`, stop the background `flutter run`, and check that no `photobooth.exe` from your working directory is left (other ones may be the user's own).
- If a Windows build in a worktree fails with `LNK1104` or `sccache: failed to persist temporary file`, the session lacks `CARGO_BUILD_BUILD_DIR` (`echo` it), or the `stable` toolchain is older than Cargo 1.91; see "Sharing one Cargo build directory between checkouts" in `documentation/src/dev_setup.md`.

See "Driving the running app from agents and tools" in `documentation/src/dev_setup.md` for details.

## Key Patterns

**Adding a new Dart model:** Create a Freezed class in `lib/models/`, run `just gen-code` to generate `.freezed.dart` and `.g.dart`.

**Adding a new Rust model:** Create a struct in `rust/src/models/`, run `just gen-bridge` to generate bridging code.

**Adding a new manager:** Create a MobX store in `lib/managers/` with `@observable`/`@action` annotations, run `just gen-code` to generate `.g.dart`.

**Hardware control flow:** Dart `hardware_control/` classes call generated Rust bindings in `lib/src/rust/api/` which dispatch to Rust implementations in `rust/src/api/`.

**Settings persistence:** Managed via `SettingsManager` + repositories using TOML files.

**Home Assistant integration:** `MqttManager` handles MQTT communication for automation (e.g., WLED lighting sync during countdown).

## Engineering Principles

Design decisions follow `documentation/src/engineering_principles.md`. Read it, together with the planned changes in `documentation/src/roadmap.md`, before designing a feature or changing an existing design. Each principle has a weight (rule, strong, default): a rule needs explicit agreement to deviate from, a strong preference needs a reason in the PR, and a default is only a starting point. To review whether a change goes in the right direction (rather than whether the code is correct), use the `review-direction` skill (`.agents/skills/review-direction/SKILL.md`). To let a human reviewer judge the design decisions of an issue or PR themselves, in the form of a quiz, use the `human-review` skill (`.agents/skills/human-review/SKILL.md`).

## Skills

Skills follow the [Agent Skills](https://agentskills.io) standard and live in `.agents/skills/<name>/SKILL.md`, which most coding agents read. Claude Code only reads `.claude/skills/`, so each skill also gets a stub there: `.claude/skills/<name>/SKILL.md` with the same `name` and `description` frontmatter and a body of only `@.agents/skills/<name>/SKILL.md`. When changing a skill's description, update both.

## Pull Request Checklist

- Every user-visible change gets a line in the `## Unreleased` section of `CHANGELOG.md` in the same PR, under `### Breaking changes`, `### New features`, `### Changes`, `### Bugfixes`, or `### Dev changes`.
- A change that breaks existing settings, projects, or templates (or removes behaviour users rely on) is listed under `### Breaking changes`, also when no migration is provided.
- The PR description states what was tested and what was not, including platforms and hardware.
- Unrelated reformatting stays out of the diff.
- Log through the logger, never with `print()`.
- Run `just check` before opening the PR.

## Development Setup

Requires:

- Flutter 3.47.9 via FVM (`just install-flutter`)
- Rust via rustup
- `flutter_rust_bridge_codegen` 2.13.0 (`just install-bridge-codegen`)
- `cargo-bundle-licenses` 4.2.0 (`just install-cargo-bundle-licenses`)
- **Windows:** LLVM (libclang for bindgen); libgphoto2 and its dependencies are downloaded prebuilt by `just get-native-deps`
- **Linux:** `llvm`, `libssl-dev`, `libcurl4-openssl-dev`, `libasound2-dev`, `libgphoto2-dev`, `libsecret-1-dev`, and `libusb-1.0-0-dev`. Releases are Flatpaks built from `linux/packaging/flatpak/` (see "Linux Flatpak" in `dev_setup.md`)
- **macOS:** Apple Silicon only; Homebrew `pkgconf`; libgphoto2 and its dependencies are downloaded prebuilt by `just get-native-deps`

**Shared Cargo build directory:** `CARGO_BUILD_BUILD_DIR={cargo-cache-home}/build/momentobooth` makes every checkout and worktree put Cargo's intermediate files in one shared directory (`$CARGO_HOME/build/momentobooth`, by default `~/.cargo/...`) instead of its own `build/`. Dependencies are compiled once and reused, which saves several GB and most of the first build per worktree; a new checkout compiles only our crate, and alternating builds between checkouts recompile our crate (1 to 3 s on Linux), plus the gphoto2/libusb sys crates on Windows and macOS. On Windows it also keeps worktree paths below 260 characters; without it, `LNK1104` or `sccache: failed to persist temporary file` occur. Requires Cargo 1.91+ in the `stable` toolchain. `.claude/settings.json` sets the variable, but desktop-app worktree sessions read settings from the main checkout, so the user should also set it in the main checkout's `.claude/settings.local.json` (also the place for another drive). Builds in two worktrees at the same time wait for each other (`Blocking waiting for file lock on build directory`); do not run `cargo clean`, it deletes the shared directory for all checkouts. Our crate depends on the empty crate `rust_builder/checkout_id`, whose absolute path makes our crate's artifacts unique per checkout; keep it outside `rust/` and keep the `use checkout_id as _;` in `rust/src/lib.rs`, otherwise a checkout can silently get another checkout's library. See "Sharing one Cargo build directory between checkouts" in `documentation/src/dev_setup.md`.

Full setup guide: `documentation/src/dev_setup.md`
