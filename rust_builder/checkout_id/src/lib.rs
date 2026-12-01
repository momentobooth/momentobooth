//! Empty on purpose: this crate only exists to make the build artifacts of `rust_lib_momento_booth` unique per checkout.
//!
//! Claude Code sessions share one Cargo build-dir between all checkouts and worktrees (`CARGO_BUILD_BUILD_DIR` in
//! `.claude/settings.json`), so that dependencies are compiled once. Cargo hashes a path package by its path relative to the
//! workspace root (`rust/`), so `rust_lib_momento_booth` would get the same artifact in every checkout, and a checkout whose files
//! are older than the last build elsewhere could silently get the library of that other checkout.
//!
//! This crate lives outside the workspace root, so Cargo hashes its absolute path instead. Since a crate's hash includes the
//! hashes of its dependencies, `rust_lib_momento_booth` gets its own artifacts in every checkout, while the registry dependencies
//! are still shared. It must therefore stay outside `rust/`, and `rust/src/lib.rs` must keep using it.
//!
//! See "Sharing one Cargo build directory between checkouts" in `documentation/src/dev_setup.md`.
