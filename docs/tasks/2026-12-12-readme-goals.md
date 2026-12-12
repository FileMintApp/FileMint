# Task: README creation workflows

Status: complete (local implementation, review and verification)
Next action: during installed-app acceptance, exercise real Finder delivery and external grant persistence.

## Objective and scope

- Implement project folder templates, library groups/pins/search, a first-file guide
  and creation recovery from both READMEs. Synchronize both languages and the site.
- Preserve input, file identity, permission boundaries and stable download claims.
  No release, installation, publication or unrelated historical QA.
- Accept each behavior against [the implementation criteria](../ROADMAP.md), with
  isolated filesystem failures, settings round trips, native fixtures and a diff review.

## Selected context

- [Templates](../../specs/domains/templates.md), [creation](../../specs/domains/creation.md),
  [Finder access](../../specs/domains/finder-permissions.md), [startup](../../specs/domains/startup.md)
  and [presentation](../../specs/domains/presentation.md).
- FileMintCore, TypesPane, PreferencesModel, GeneralPane, FolderAccess and the shared
  creation panel. No new Finder API or public creation route.
- [HARNESS](../../specs/HARNESS.md), [Core](../../specs/verification/core.md),
  [Finder](../../specs/verification/finder.md), [native QA](../../specs/verification/native-qa.md).

## Decisions and progress

- Separate library pin order from Finder ranks. Reference exact enabled templates
  for starter files. Stage only a new root, never merge into an existing project.
- Keep guide visibility separate from extension status, access and actual receipts.
- Only a sole saved grant or the explicitly chosen folder supplies a guide
  destination. Selecting a folder in the project sheet does not add a bookmark.
- Review followed settings read/write and import, stable IDs through editor,
  filters and Finder, receipt callbacks, scoped access and stage lifetime.
  In particular, revalidate directory identities before writing and publishing,
  reject extra entries in owned staging, and retain modified or substituted
  entries. A final cancellation check runs even after staging the last file.
- Bounded project creation uses local text/Office sources and explicit filenames.
  No merge, arbitrary folder import, project package format or per-file launches.
- Keep an explicitly selected folder visible through failure or removal of its
  grant. A forgotten grant and an unresolvable saved grant have different states.
  The guide names the next step and exposes the action buttons separately from
  the status row to accessibility clients.
- Pre-commit review found raw preset group keys in the Chinese library, ambiguous
  name validation, a detached Add Row button and a lost explicit destination if
  loading saved grants failed. Keep group keys independent of translated labels
  and preserve literal name collisions. The editor now has persistent column
  labels and one footer. README examples use the same relative paths as the editor.
- The combined Quick Search fixture was still filtering Settings after explicitly
  verifying that unfinished searches survive dismissal. The FileDraw action is
  outside that scope. Select All with the production Command-1 shortcut, then
  retain the native Return, dismissal, directory, focus and selection assertions.
  Production search and drawer routing are unchanged.

## Review and regressions

| Surface | Review findings and acceptance criteria |
| --- | --- |
| Project publication | [ProjectFolderTests](../../CorePackage/Tests/FileMintCoreTests/ProjectFolderTests.swift) compares exact paths, rendered bytes and Office bytes, races six publishers, changes a parent before commit, cancels at the last staged file and substitutes a link for a child. Changed and unexpected entries must survive failure. |
| Template library | [CreationWorkflowTests](../../CorePackage/Tests/FileMintCoreTests/CreationWorkflowTests.swift) covers same-suffix IDs, aliases, disabled filtering, pin boundaries, existing ranks/defaults, old settings and corrupt structure data. [Design QA](../../scripts/design_ui_smoke.swift) clicks pin/unpin, types a suffix and clears the search in the real library. |
| Guide | [Template fixture](../../scripts/template_workflow_smoke.swift) checks restore, removal, stale data, multiple grants, real directory access and draft receipts. [Opening fixture](../../scripts/creation_opening_checks.swift) checks the first quick receipt survives later saves. No completion flag or recent file path is persisted. |
| Failure recovery | Missing destinations and revoked Finder scope must not request persistent grants. A failed panel retains exact draft text. Error classification covers permission, capacity, name, scope and other failures in both languages. Replacement recovery keeps its specific location. |

The native plan includes conservative matches for shared files. The new folder
diagnostic is specific to creation. File-info, move, rename, drawer and Open With
implementations were unchanged. The new settings calls use the existing extension
status and picker APIs. An isolated check does not prove real consent, menu delivery
or behavior on older macOS releases.

## Evidence

Tested commit/worktree: main starting at 795a40b, local changes.
Environment: arm64 macOS 27.2.1, Xcode 27.2, Node 26.12.1 and pnpm 11.26.0.
Local logs below are relative to the ignored `build/` directory.

| Check / command | Status | Observed result |
| --- | --- | --- |
| `make verify` | passed | `readme-goals-verify-4.log`. 499 Core and 32 image tests, 5/5 public cases, ten CLI checks and the remaining offline checks. The first run stopped on a mutating Swift Testing assertion. Run 2 passed after separating mutation and assertion. Run 3 added concurrency, final cancellation and staged link substitution. Run 4 covered the final permission changes. |
| `CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO make build` | passed | `readme-goals-build-3.log`. Both Release executables are arm64. Existing Quick Look async suggestion and extension metadata warning. |
| `make native-qa-plan` and first scoped `make verify-native-affected` | failed | `native-checks.noindex/run.uye2gf3k/report.json`. Template workflow, creation opening and update scheduling passed. Design QA could not find the guide controls after resume. Quick Search passed local keyboard, draft and modal checks, then failed to register Control–Option–K (−9878). No user shortcut changes. |
| Installed Finder and real external grant persistence | not-run | Separate installed-app checks. The isolated signed fixtures use synthetic settings, grants and tickets. No changes to Full Disk Access, login registration or installed app. |
| Second scoped native run | passed | `native-checks.noindex/run.cghdo1yv/report.json`. Template workflow, creation opening, update scheduling and design QA. Control identifiers and asynchronous grant-check timing corrected. Quick Search registration was checked separately. |
| `NATIVE_QA_SUITES=template-workflow,creation-opening,design-ui make verify-native-affected` | passed | `native-checks.noindex/run.kcx4_zhb/report.json`. Verified the explicit next step, group and pin controls, project sheet, removed-grant classification and first quick receipt. Update scheduling was unchanged by the guide, permission-message and test edits. Its earlier result is retained. |
| `SITE_BASE=/FileMint/ pnpm run site:build` | passed | `readme-goals-site-4.log`, 49 tests and production build. First test run reused a Markdown renderer without site task lists. Initializing it with production config fixed all three focused renderer tests. Verified the final six pages' 336 link/media references, README paths and guide anchors. |
| Chrome local production output | passed | Desktop and 390 px Chinese / 320 px English frames. Checked screenshot enlargement, Escape, matching guide destinations and no horizontal overflow. Corrected heading wrapping and split filename examples. The later leading-period clarification was checked in the rebuilt pages. |

### Pre-commit review

| Check / command | Status | Observed result |
| --- | --- | --- |
| `make verify` | passed | `readme-review-verify-1.log`. 500 Core and 32 image tests, five public cases and all other offline checks. Added coverage for translated group collisions and separate structure-name validation. The subsequent single alignment change affects only the SwiftUI picker. |
| `CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO make build` | passed | `readme-review-build-2.log`. Both executables present on arm64. No new compiler warnings in the changed files. |
| `NATIVE_QA_SUITES=template-workflow,design-ui make verify-native-affected` | failed | `native-checks.noindex/run.5ase516c/report.json`. Template workflow passed, including a malformed synthetic grant store with an explicit destination. Native Office previews reported unavailable. Design QA lost its key window at the favorite search focus check after the Chinese template tests. |
| Design QA after picker alignment | passed | `native-checks.noindex/run.8e3qrksg/design-ui.log`. Both appearances passed, including the original focus assertions and the new Add Row check. The six library, structure and editor captures were taken from these isolated windows. |
| Quick Search diagnostics | failed | In the same run the favorite completion fixture lost focus. In `run.dcbl49_x`, local interactions, favorite completion and shortcut registration passed. Launching FileDraw with the restored Settings scope failed. The independent `FILEMINT_TEMPLATE_QA_MODE=quick-search-drawer` scenario passed in `readme-review-search-drawer.log` before the fixture correction. |
| `NATIVE_QA_SUITES=quick-search make verify-native-affected` and `make verify` | passed | `native-checks.noindex/run._h0vpzbf/report.json` and `readme-review-verify-2.log`. After explicitly switching to All, the complete interaction, registration and FileDraw handoff checks passed. The final offline suite passed with 532 Swift tests. |
| `SITE_BASE=/FileMint/ pnpm run site:build` | passed | `readme-review-site.log`. 49 tests, production build, six bilingual pages, all 336 link/media references, README and supporting document links. All six PNGs matched the built assets. |
| Chrome production preview after recapture | passed | Checked 390 px Chinese and 320 px English layouts, single-line sample paths, both project guide links and the new screenshots, including deferred loading in the English guide. |

## Handoff

- No remaining implementation item in the four README goals. No remote delivery.
- No registration or user setting was removed to free the shortcut. Retain
  the earlier failures alongside their focused follow-ups. See
  [acceptance history](../ACCEPTANCE.md#project-folders-and-creation-workflows--2026-12-12).
