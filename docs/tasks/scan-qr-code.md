# Task: Scan QR Code from Finder

Status: complete
Next action: At installed-build acceptance, check visible Finder delivery and a saved read grant after relaunch.

## Objective and scope

Right-click selected images in Finder, choose Scan QR Code in File & Folder
Tools and see decoded results directly. Support separate, explicit copies of
multiple codes. Keep image data local and leave the originals untouched.

## Selected context

- [File tools](../../specs/domains/file-tools.md#scan-qr-code),
  [read access](../../specs/domains/finder-permissions.md#file-information-authorization),
  [image validation](../../specs/domains/resource-tools.md),
  [startup](../../specs/domains/startup.md) and [presentation](../../specs/domains/presentation.md).
- FileTools, FileOperationTicket, FinderSync, FileOperationCoordinator,
  FileInfoReadAccess, FileMintImages and the file tools settings view.
- [Harness](../../specs/HARNESS.md), [Core](../../specs/verification/core.md),
  [Finder](../../specs/verification/finder.md) and [native QA](../../specs/verification/native-qa.md).

## Decisions and progress

- Use the existing file tools menu, independent of Resource Tools. Use the
  file information read path and the app-only image decoder. No camera, screen
  capture, automatic link handling or clipboard monitoring.
- The Finder action starts scanning immediately. Its switch defaults off and
  its placement defaults to the submenu. Quick Search terms lead to the settings
  page. One panel groups codes by source and supports per-code copy.
- A transparent PNG with dark modules produced no result in the focused test.
  The scanner now tries a white background in memory when the first pass on an
  alpha image finds nothing. The transparent fixture and Code 128 negative passed.
- Check selection shape once at intake and recheck the switches, captured
  scope and individual file identities as each image is processed.

## Evidence

Primary checkout based on `416e450`, arm64 macOS 27.2.1, Xcode 27.2,
2026-12-12. Local native logs and renders are under `build/native-checks.noindex/`.

| Check | Status | Observation |
| --- | --- | --- |
| Initial `make verify` | failed | The final restricted fixture compared the raw and standardized URLs of an existing temporary file. Foundation maps its /private/tmp prefix to /tmp. |
| `make verify-file-info-capture` | passed | The corrected assertion checks the standardized selection and validates file and parent identities with content and folder reads denied. |
| Final `make verify` | passed | 486 Core and 32 image tests, 5 shared JSON cases and offline checks. Rotated JPEG/PNG double codes preserved order and literal text. |
| `CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO make build` | passed | Both Release executables were present. Only the main executable links Vision. The existing asynchronous API suggestion in TemplatePreviewView remained. |
| `make verify-native-affected NATIVE_QA_SUITES=file-info` | passed | Initial `run.gq52xhqr` and final `run.8guhtrix`. The latter verified ticket admission, automatic scanning, private pasteboard copy, Escape, no code vs invalid data, mid-batch scope withdrawal, a disabled child and quit during intake. |
| Native `batch-rename,open-with,file-tools-settings,file-info` | passed | `run.zaa5xm_y` covered shared coordinator compilation, request handling, menu icons and panel behavior before the final scan-only scope optimization. |
| Native `quick-search` | failed | In `run.zaa5xm_y`, the four QR alias assertions and local navigation passed. The following global Control-Option-K test reported `eventHotKeyExistsErr` (−9878). No user binding was changed. |
| Installed Finder and saved access across relaunch | not-run | [Installed scenario](../FINDER_QA.md#file-and-folder-tools) needs an installed build with the new extension. |

## Handoff

The application was not installed or published. The global registration check
can be repeated when the suggested shortcut is available. See the
[acceptance entry](../ACCEPTANCE.md#scan-qr-code--2026-12-12) for the native boundary.
