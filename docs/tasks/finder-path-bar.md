# Task: Native Finder path bar

Status: complete

Next action: During a requested installed-app session, verify Finder delivery and Automation consent.

## Objective and scope

Help users show and hide [Finder's own path bar](https://support.apple.com/zh-cn/guide/mac-help/mchlp1774/27/mac/27)
from a FileMint context menu. Retain native navigation, keyboard shortcuts
and window ownership. The earlier floating-bar experiment was removed.

## Selected context

- [File tools](../../specs/domains/file-tools.md#finder-path-bar),
  [Finder and permissions](../../specs/domains/finder-permissions.md),
  [startup](../../specs/domains/startup.md), [appearance](../../specs/domains/presentation.md)
  and [distribution](../../specs/domains/distribution.md).
- [Playbook](../AI_PLAYBOOK.md), [HARNESS](../../specs/HARNESS.md),
  [Core](../../specs/verification/core.md), [Finder](../../specs/verification/finder.md)
  and [native QA](../../specs/verification/native-qa.md).

## Decisions and progress

- Use Finder's documented scripting dictionary (`pathbar visible`, `pbvi`).
  Keep menu construction independent of Automation and use a neutral label.
  Finder Sync provides the clicked URL. Capture the front Finder process
  and Quartz window number on click. The app verifies the front location
  again and targets the specific Finder scripting ID it resolved.
- Route through the existing file tool policy, private operation tickets and
  immediate admission. No fallback keyboard shortcut or automatic replay.
- Use the existing background QA and file tool fixtures with in-memory reply
  data. Live Automation consent and native changes require a signed Finder run.
- Find the opt-in switch in Extensions → File & Folder Tools or search for
  “path bar”. Desktop root clicks cannot be reliably distinguished from
  Finder windows browsing that folder, so the menu omits both. First-time
  consent needs a fresh click. A missing write reply never triggers a retry.

## Evidence

Working tree based on `5c84e4b`, macOS 27.3.1 arm64, Xcode 27.2.

| Check | Status | Observed result |
| --- | --- | --- |
| `make verify` | passed | 547 Core and 48 image tests, 5/5 harness cases, CLI and offline regressions including menu, ticket, entitlement and QA selection cases. Local log at `/private/tmp/filemint-path-bar-final-verify.log`. |
| `CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO make build` | passed | Release compiled both arm64 executables with macOS 13.0 minimum. Checked the app's English and Chinese usage descriptions with `plutil`. The extension lacks the usage string and its source entitlements omit Automation. Local log at `/private/tmp/filemint-path-bar-final-build.log`. |
| `make native-qa-plan` | passed | Reviewed shared-file matches. Selected file-tool icons and background dispatch only. Changes to other fixture builders only include the new sources used by the coordinator. |
| `make verify-native-affected NATIVE_QA_SUITES=file-tools-settings,background-workflows` | passed | Quiet run `run.gpqcsjxy` checked icons, bilingual settings aliases, injected live state, lost replies, one-use dispatch, busy handling and revocation. Report in `build/native-checks.noindex/run.gpqcsjxy/report.json`. |
| `make verify-native-affected NATIVE_QA_SUITES=background-workflows` | passed | After removing a mutable capture in the revocation test, `run.h_rqpz40` reran the affected fixture without the capture warning. Product and tool icon inputs were unchanged. Report in `build/native-checks.noindex/run.h_rqpz40/report.json`. |
| Installed Finder | not-run | Requires a signed install and foreground consent. The [manual scenarios](../FINDER_QA.md#file-and-folder-tools) include first grant, revocation, window switching and toggling across native shortcut changes. |
