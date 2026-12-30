# Contributing to CamPreflight

For a bug report, include the macOS and Xcode versions, steps to reproduce, what you expected and what happened. For format issues, the requested and delivered dimensions and rates are useful. Leave out device identifiers, local paths, personal footage, credentials and unredacted logs. Never post sensitive details in a public issue.

## Working on a change

1. Fork the repository and create a branch for one change. Use a local Mac with Xcode 26 or newer and the macOS 26 SDK or later.
2. Keep capture opt-in. Stop the session on cancellation, failure, dismissal of its owning surface and quit. Keep media, raw device identifiers and personal information out of exports.
3. Add a focused regression test with synthetic input. The test suite uses generated timestamps, in-memory buffers and a fake device provider. No live camera is required.
4. Run `./script/check-privacy.sh` and `swift test`. For a complete check, commit your changes and run `./script/verify.sh "$(git rev-parse HEAD)"` in a clean checkout. See the [build guide](README.md#build-and-open) and [operator checklist](Docs/Validation.md).
5. In the pull request describe the change, tests run, results and any untested hardware or accessibility cases. Add user-facing changes under [Unreleased](CHANGELOG.md#unreleased).

Stage only intended files. Leave out build folders, generated apps, signing material, recordings, diagnostic exports and machine-specific settings. Include only code or material you have the right to contribute under the [MIT License](LICENSE).

## Where things live

- `Sources/PreflightCore` handles formats, measurement, power evidence and reporting.
- `Sources/CameraKit` manages authorization, AVFoundation sessions and the run controller.
- `Sources/CamPreflight` contains the SwiftUI views, menu-bar popover and diagnostics window.
- `Tests/PreflightTests` contains the synthetic fixtures and regression tests.
