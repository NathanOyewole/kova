# Contributing to KOVA

Thanks for your interest in improving KOVA. Bug fixes, documentation
improvements, accessibility feedback, and focused feature proposals are welcome.

## Before you start

- Search existing issues and pull requests before opening a new one.
- For security problems, follow [SECURITY.md](SECURITY.md); do not post
  vulnerability details in a public issue.
- For large changes, open an issue first so the approach can be discussed.

## Development setup

KOVA targets Arch Linux. The full local check suite needs `cargo`, `g++`, `jq`,
Git, and Arch's `pacman`; `rust-toolchain.toml` pins the Rust toolchain.

```bash
cargo test --locked --manifest-path kova-config-validator/Cargo.toml
cargo test --locked --manifest-path kova-scan/Cargo.toml
cargo test --locked --manifest-path kova-delta/Cargo.toml
./scripts/check.sh
```

The check script builds the packaged Rust helpers, compiles the native C++
programs, runs shell/UI/config checks, and smoke-tests the update bundle. It
does not build or boot an ISO. Changes to boot, install, or session behavior
should also be tested in a disposable virtual machine; the installer erases
the selected target disk.

## Pull requests

1. Keep changes focused and explain the user-visible or maintenance impact.
2. Update the README or other relevant documentation when behavior changes.
3. Add or adjust focused tests for changed behavior and include their results.
4. Do not include credentials, personal data, generated build outputs, or
   unlicensed third-party assets.
5. Use the repository's Conventional Commit format, such as
   `fix(shell): handle empty network state`.
6. Fill out the pull request template and disclose any test or hardware gaps.

CI runs the Rust tests and repository check suite on pull requests. Changes
that require hardware-specific validation should say what was and was not
tested.
