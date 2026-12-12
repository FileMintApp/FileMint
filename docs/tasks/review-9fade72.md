# FileMint review follow-up

Status: complete

Next action: no outstanding fixes in the 30-item review. For full shortcut
registration evidence, run the Quick Search suite in a session with the
suggested combinations free.

## Objective and scope

Address the 2026-12-12 engineering review of `9fade72` in the primary checkout.
Preserve user files and existing grants. No installation, publication, remote
workflow dispatch or changes to the user's login items.

## Selected context

- [Creation](../../specs/domains/creation.md) and [templates](../../specs/domains/templates.md) cover confirmation, rendering, package exchange and draft lifetime.
- [File tools](../../specs/domains/file-tools.md), [drawer](../../specs/domains/file-drawer.md) and [resource tools](../../specs/domains/resource-tools.md) cover file transactions and native workflows.
- [Finder](../../specs/domains/finder-permissions.md), [favorites](../../specs/domains/favorite-locations.md), [opening](../../specs/domains/open-with.md) and [startup](../../specs/domains/startup.md) cover capture, authorization and persistence.
- [Distribution](../../specs/domains/distribution.md) and [updates](../../specs/domains/updates.md) cover the release journal, checksums and release text.
- [Harness](../../specs/HARNESS.md), [Core](../../specs/verification/core.md) and [native selection](../../specs/verification/native-qa.md) govern automated checks and runtime boundaries.

## Decisions and progress

| Review items | Implemented change | Regression coverage |
| --- | --- | --- |
| 01, 03 | Bind consent to the conflicting version and directory, including absent export destinations. Use exclusive publication and recovery. | FocusedCreationTests, TemplatePackageTests |
| 02, 04 | Bind move batches to one destination and claim drawer entries before moving or renaming. | FileMoveTests, FileDrawerFilesTests |
| 05, 26 | Bound rendering and previews, reject oversized results, release drafts on finish or cancellation. | FocusedCreationTests, template-workflow |
| 06 | Remove only known alias and image outputs and empty staging directories. | DesktopAliasTests, ImageProcessorTests |
| 07, 15 | Permit exact parent reselection during recovery and preserve byte-distinct rule edits. | batch-rename |
| 08, 25, 29 | Renew unusable grants, preserve modes by app identity, validate applications off the main thread and recheck approved items. | OpenWithTests, open-with |
| 09, 10 | Limit scope migration to known legacy documents and preserve corrupt settings. | StartupPreferencesTests |
| 11, 12, 30 | Wait for startup recovery, persist the attempt before registering, retry the actual choice and exclude Debug. | StartupPreferencesTests, quick-search with injected login service |
| 13, 14 | Bind Finder favorites to captured objects and limit batch actions to the visible selection. | FavoriteLocationsTests, favorite-model |
| 16, 17 | Allow retry after no output, including cancelled authorization. Recheck Finder policy for TXT saves. | ImageProcessorTests, resource-tools |
| 18, 27 | Require opt-in for new suffix defaults and hide local Office asset IDs. | TemplatePackageTests, template-workflow |
| 19, 20 | Skip irrelevant pending reads, bound move records and set mode before private store replacement. | FileMoveTests, PrivateStoreFileTests |
| 21 | Verify the completed deployment independently of catch-up and bind tap checks to its actual site build attempt. | test_publish_release.py, test_homebrew_tap.py |
| 22, 23 | Compare full portable checksums and extract the draft text from the tagged commit. | test_release_zip.py, test_publish_release.py |
| 24 | Require the declared new entry independently of the writer's return value. | HarnessValidationTests, test_harness_cli.py |
| 28 | Defer refresh while a native menu tracks and validate its captured selection at dispatch. | file-drawer |

Compatibility choices: reject old path-only favorite-add tickets, keep existing
catalogs and private store formats, and reject over-budget template results
without truncating user edits. Pending moves allow 8 MiB including progress.
The template budget is 32 MiB with a 4 KiB inspector excerpt and a 255-byte
literal default name. A still-open descriptor can write after the final version
check. No content locks or direct reads of conflicting files were added.

## Evidence

| Check | Status | Result |
| --- | --- | --- |
| `make verify` | passed | 2026-12-12, macOS 27.2.1 arm64, Xcode 27.2, Swift 6.4.2. 484 Core and 29 image tests, 5 JSON cases, 10 CLI tests, 62 publication and 54 tap tests plus remaining offline checks. Earlier runs caught an image test macro error and incomplete release command simulation, both corrected. |
| Unsigned Release compilation | passed | `CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO make build`. App and embedded Finder extension executables were arm64, 0.9.0 (34), target 13.0. |
| Embedded compression | scoped | The unsigned build strips Headers and Modules, invalidating the input framework's resource seal. The binary matched the verified input. The app-mode verifier passed with only the framework ad hoc signed on a disposable copy. No Developer ID release or notarization claim. |
| Native selection and initial run | failed | `make native-qa-plan`, `make verify-native-affected` run.pgfuv_n7. Eight passed. Template workflow timed out, resource tools, design UI, drawer and quick search missed focus checks. |
| Focused native run | partial | run.da0y14fc, `NATIVE_QA_SUITES=template-workflow,open-with,resource-tools,design-ui,file-drawer,quick-search make verify-native-affected`. The first five listed suites passed. The Quick Search suite passed the new login tests, keyboard, focus, existing draft and modal tests, then failed to register Control-Option-K with Carbon error -9878 (eventHotKeyExistsErr). No existing binding was removed. |
| Drawer handoff | passed | `FILEMINT_TEMPLATE_QA_MODE=quick-search-drawer` with the same verified template fixture passed native Return, directory loading and file-list focus independently of global shortcut registration. |
| Registration eligibility | passed | Compiled the real LoginItemService with and without DEBUG, then checked the policy against the same simulated installed path. Only Release was eligible. No system registration was requested. |

## Handoff

Local reports are in the corresponding run directories under
`build/native-checks.noindex`. The initial run also passed batch rename,
creation opening, update scheduling, file tool settings, file info, drawer cadence
(120 Hz) and favorite model. Retained those scenario results after comparing
the fixture input manifests and toolchains. Changes between runs were confined
to opening-mode and grant validation, image staging and authorization, localized
quick creation errors, and the focused suite adapters. The design fixture's
focus diagnostic does not affect the update-summary scenario. All four focused
fixture builds matched the final source fingerprints. Neither aggregate run
was fully green.

Only isolated tests ran. Actual installed Finder delivery, saved external grants
across relaunch, a save panel granting just one external file, system login-item
changes and distribution remain outside this evidence. Quick Look reported the
DOCX and XLSX preview providers unavailable and exercised fallback and cleanup.
Physical shortcut registration and its subsequent checks still need a free
combination in the test session.
