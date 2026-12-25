# Image export options and recovery

Status: complete
Next action: None for isolated native acceptance. Installed Finder testing
remains separate.

## Objective and scope

Add per-image JPEG size limits, personal presets and retry for unfinished
image exports. Keep ordinary compression and original files unchanged.

## Selected context

- [Resource tools](../../specs/domains/resource-tools.md), [startup](../../specs/domains/startup.md),
  [shared preset storage](../../specs/domains/file-tools.md#reusable-rename-presets).
- FileMintCore export options, FileMintImages engine, ResourceToolsController and view.
- [Harness](../../specs/HARNESS.md), [native checks](../../specs/verification/native-qa.md).

## Decisions and progress

Use the existing Compress entry, separate the optional cap from ordinary
compression and keep per-output retry state only while the panel is open.

## Evidence

Primary worktree based on `1636ccb`, arm64 macOS 27.3.1, Xcode 27.2.

- `make verify` passed with 44 image tests, 530 Core tests, 5/5 JSON
  cases and the offline regression checks. Local log
  `build/image-export-20261225-verify.log`.
- `CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO make build` passed.
  The Release bundle contains the main executable and Finder extension.
  Local log `build/image-export-20261225-build.log`.
- The unit tests check the actual JPEG size and dimensions, an unattainable
  quality floor, source replacement, revoked scope, preset storage and retry
  after a partial resize or a rejected destination.
- `make native-qa-plan` selected resource-tools. This fixture is needed for
  controller reuse, native panels and output authorization. In the initial
  `make verify-native-affected` run, both languages completed the new JPEG
  export, preset reload and selective retry checks. The English ordinary
  compression window later lost focus. See
  `build/native-checks.noindex/run.x03a8q46/resource-tools.log`.
- The minimum-size captures showed a repeated error and a retry editor below
  the fold. The revision moves export results and editing to the top, keeps
  a persistent edge label, and avoids duplicating the per-image message.
  The updated fixture built but ScreenCaptureKit could not start capture
  (SCStreamErrorDomain -3811). The desktop was locked when checked. See
  `build/native-checks.noindex/run.0s4pdv4q/resource-tools.log`.
- After unlock, `make verify-native-affected` passed in
  `build/native-checks.noindex/run.yk90gy2l/` (report.json and resource-tools.log).
  The runner reused signed build `run.lLwj3K` with fresh synthetic inputs.
  All seven panels passed in Chinese/light and English/dark, including
  English compression focus and explicit resize destination reselection.
- In each language the fixture reloaded the saved preset, exported the
  small image under 5 KB and rejected the larger image at 90% minimum quality.
  Retrying with a 500 KB cap and 320 px edge kept the 773-byte small copy
  and added only one 320 × 120 JPEG (7,439 bytes). The original was unchanged.
  Inspected six 820 × 560 content-area captures (failure, adjusted options and
  resize in both languages). The retry controls and edge labels are visible
  without scrolling and the selected image's error appears once. Captures
  are in `build/resource-tools-harness.noindex/run.lLwj3K/invocation-1104A9DD-3314-451E-AAD5-AC1B66877882/`.

## Review fixes

Mixed exports keep empty, oversized and replaced inputs in the failure list
without decoding them or blocking later images. Finder tickets still require
the original ordered paths. Publication receipts bind the output folder and
file to the completed export, including the exclusive-copy fallback. Retry
keeps completed counts even if Finder reveal is no longer safe.

On the updated worktree based on `1636ccb` in the same environment:

- `make verify` passed with 47 image tests, 530 Core tests, all five JSON
  cases and offline regressions. The new tests cover mixed inputs, Finder
  identity changes, selective retry and substituted output paths.
  Local log `build/image-review-verify.log`.
- `CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO make build` passed.
  The unsigned Release bundle contains executable arm64 binaries for both
  the app and Finder extension. Local log `build/image-review-build.log`.
- `make native-qa-plan` selected resource-tools. The first
  `make verify-native-affected` run passed the new mixed-export controller
  check, then failed at window capture with ScreenCaptureKit error -3811
  while the session was locked. See
  `build/native-checks.noindex/run.al4ivhqh/resource-tools.log`.
- After unlock, `make verify-native-affected` passed with fresh inputs and
  verified QA build `run.DjZOwi`. The mixed export preserved the substituted
  output and disabled reveal on retry. All seven panels passed in Chinese
  and English. See `build/native-checks.noindex/run.6mciz8me/report.json`.

## Handoff

The main app and Finder integration were not installed. Native fixture checks
use synthetic data. Installed Finder callback delivery, persistent grants
and older macOS versions remain unverified. No release or publication.
