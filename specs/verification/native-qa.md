# Native QA identity and publication

Load for native QA builders, signing, stable launch paths and per-run data.
The owning rules are in [HARNESS](../HARNESS.md#native-qa-application-identity).

## Automated local checks

By default, automatic native checks build and verify the selected fixtures
without opening any windows. Run only reviewed background checks. Record
foreground suites as blocked with their names, even with an explicit suite
selection or a cache hit. Background results cannot prove keyboard focus,
visible menus, display transitions, native dialogs or actual Finder delivery.
Do not infer permission to take focus from idle time. No keyboard, clipboard
or pointer activity needs to be monitored.

Quiet mode permits only the headless favorite model, file-tool icon and
private pasteboard checks, and `background-workflows`. The last runs with
activation prohibited. It exercises current-folder filters, selection and
collection ordering, copy collision and partial completion, private image
capture, PNG/JPEG writes, search dispatch guards and the Finder path bar
command with synthetic authorization and Apple event replies. It accompanies quiet
drawer, design and Quick Search selections. The JSON plan lists
`deferredSuites`. A deferred check leaves the run blocked (exit 2) unless
another failure takes precedence. Keep those gaps without automatically
escalating to a visible run.

When the user explicitly asks for a foreground run, select just the required
scenarios. Pass `NATIVE_QA_FOREGROUND=1` as a make command-line argument or
`--foreground` to the Python CLI. Inherited variables do not opt in.
In that mode, multi-display QA hosts
prefer an alternate screen chosen before showing the first window. Preserve
ordinary placement on one screen. Separate displays still share a single
keyboard focus. Test-only placement must never affect production windows,
sheet ownership, explicitly exercised display changes or system settings.

Use `make native-qa-plan` to select checks from tracked/untracked working changes
against HEAD. Set `NATIVE_QA_BASE=HEAD~1` for an already committed change, or
`NATIVE_QA_SUITES=batch-rename,file-tools-settings` after reviewing the actual
behavior in a shared file. `make verify-native-affected` executes that plan.
The equivalent CLI is `python3 scripts/native_checks.py plan|run`, with `--base`,
repeatable `--path` / `--suite`, and explicit `--all` for runner maintenance.

The runner reuses the existing builders, fixed identities and signed stable
paths. It runs serially and requires both exit 0 and each suite's completion
marker. Logs and a JSON report live in a unique directory under
`build/native-checks.noindex`. Every executed check gets fresh runtime data.
A previous passing log never substitutes for execution.

Build reuse requires matching conservative fixture inputs, toolchain/build
environment, pinned signing identity and complete signed application contents.
Inputs include product/shared/Core code, resources, build configuration and that
fixture's scripts; unrelated documentation and other fixture scripts do not
invalidate it. The input manifest is recorded per kind. A relevant edit during
execution blocks only affected results, retaining their observed outcome and
the unaffected suites. The report's whole-worktree state is audit metadata.

On a miss, rebuild in fresh staging and verify a new build run ID. A failed build
cannot fall back to a retained app. `--rebuild` (or `NATIVE_QA_REBUILD=1`) forces
this path for diagnosis. A reused artifact keeps its build run ID; every check
still gets a new report, runtime workspace and output. Reuse does not cover
manual Shortcuts/Raycast, installed Finder, persistent grants or update evidence.
An empty plan is `not-applicable`, not a successful native test.

Available suites include `background-workflows`, `batch-rename`, `template-workflow`, `creation-opening`,
`update-scheduling`, `open-with`, `default-application`, `file-tools-settings`, `file-info`, `resource-tools`,
`design-ui`, `file-drawer`, `update-summary`, `hotkey-sandbox`, `quick-search`, `finder-hidden-files`, and the headless `favorite-model`. Template scenarios share one
verified build in a run and each create their own runtime workspace. Design QA uses
`--verify-automation`; ordinary interactive modes remain available.
It exercises the original accent colors, an additional preset and custom colors
in light and dark. It checks persistence, custom-color reuse and save rollback in
addition to the open creation draft's text, button and caret. The drawer suite
checks that a color change repaints the selected native row without replacing it
or discarding selection.
`default-application` reuses the signed Open With fixture to open and cancel a
real one-use request, then checks complete results, search, direct choice,
keyboard selection, failure and success with an injected write. It does not
modify the host's default apps. To inspect or operate the same simulated picker,
launch its executable with `FILEMINT_DEFAULT_APPLICATION_INTERACTIVE=1` and
`--verify-default-application`; its injected writes always fail and never change
the system association. For the system-confirmation boundary, run that fixture with `--default-application-fixture`
and a registered, disposable `io.github.daigua.filemint.associationqa.*` type
whose only handlers are the two test readers. Confirm the named test extension
in the system dialog and require file and type readback to agree.
The `file-drawer` suite runs the production drawer with the Design QA preferences,
favorites and a temporary directory. It exercises location-specific consent, returning to
a place or its parent, custom sidebar folders, keyboard sidebar toggling, the native
all-locations menu and grant revocation, separate display-location and root
authorization pickers, and the saved last-location switch. It tests reopening,
restoration by a fresh controller and fallback when a remembered folder was replaced.
The download fixture creates and renames a temporary file in the open Downloads
listing, with the result applied after inline editing and the filter and selection retained.
The settings controls exercise both adaptive defaults, opening and focusing the
drawer, selecting each of the eight positions while preserving keyboard focus,
and replacing the authorization button with status until an isolated directory grant is revoked. The rename
fixture verifies that the drawer applies the latest saved position after the
editor closes and preserves its current directory and selection.
The fixture edits the width and height settings
through their native field editors and checks the open window, stored values, limits
and reopened window. It also covers system material, interrupted fade, file-list layouts,
query cancellation, kind and extension filters with native text editing at minimum
width, sort direction, the full-width breadcrumb row, and four-arrow file
navigation in each layout, including wrap and scroll in both directions and wrap within
filtered results. It measures the surface colors before and after a key-window
transfer and checks that dismissal releases the native folder-search editor before Genie.
It checks Genie opening, closing and reversal at all
eight positions, plus diagonal Slide and Scale and a corner opening transferred
between displays when two are attached. On macOS 14.4+ with glass
available, it captures its own composited adaptive drawer at every position and
repeats representative horizontal, vertical and corner motions at tall and wide
sizes. It measures the glass outline and checks that restored file icons appear
in the moving controls. On macOS 15+ it
also records a complete closing and reopening cycle for visual inspection.
`file-drawer-cadence` reuses the signed drawer fixture and prefers a display
in a fixed 60 Hz mode. It samples presented Metal frames over repeated opening
and closing motions at right, top and top-right with live glass and the solid
background. The fixture log
records the display mode, backing scale and presentation intervals. The 60 Hz
threshold applies on a display reporting a mode between 59 and 61 Hz.
The action panel fixture checks keyboard focus, current-folder and selected-item
commands, path copies into an isolated pasteboard, template drafts targeting a
selected child folder, cancellation, direct shortcuts and rejection of a
same-name replacement. Its multi-file move keeps a source filter and selection
on Escape, rejects a collision before moving either file, and retries against the
captured child folder. The Open With page covers the app list, filtering, Other
Application, cancellation and stale rows.
The Trash confirmation check opens the sheet from Command-Delete and from the
action panel. It checks native sheet focus, the primary default button, Escape
cancellation, key repeat and a fresh Return. It replaces the captured fixture
before confirming. Identity validation rejects the write before the system
Trash call. The arrow fixture simulates a successful handoff by moving a
temporary file outside the displayed folder. It checks the previous visible
selection after refresh and the first Down and Up in separate filtered runs.
The signed `open-with` suite checks delivery of file and folder URLs to a receiver.
The drawer fixture creates a file from
an unpinned drawer, edits a filename in place, checks collision and stale-identity
handling, and checks quiet automatic preview and the manual pane's keyboard
handoff between the file list and the Quick Look reader. Physical display
changes, real protected-folder consent and full-screen Spaces require live
acceptance on the corresponding setup.
The drawer suite also collects three files from separate folders, checks name,
kind and addition order against the native drag writers, rejects a replaced
source, copies the rest and tests
revocation and close. Removing or relinking a destination favorite retires
its history and blocks further copies without losing an independent picker grant.
For a physical handoff, launch the signed Design QA app
with `--verify-collection-drag`. Wait for `READY external collection drop`,
open only `FileMint-Drop-Here` under its printed disposable QA_RUNTIME_ROOT
in Finder. Use list view with the destination in front and the handle still
visible. Drag the collection handle into the empty file list. The fixture
requires an AppKit drag to begin with all three targets absent and end with
the same session number and the copy operation. It checks all three original
identities, independent copies, byte sequences and retained references, then
exits. Require `PASS external collection drop` within three minutes. Keep
actual handoff evidence separate from the automated writer checks.

In each layout the drawer suite checks direct pickup of an unselected row
and ordered file and folder URLs from a selected row, with a private pasteboard.
It also checks internal-only writers and selection invalidation. To isolate
these row checks and their keyboard navigation fixture, use
`--verify-drawer-layout --row-drag-checks` on the signed Design QA app.
For a physical check, launch it with `--verify-drawer-layout --direct-drag`.
Wait for `READY direct drag`. Open the empty `FileMint-Drop-Here` under that run's
`QA_RUNTIME_ROOT` in Finder list view alongside the pinned drawer. Drag Notes.txt
directly from its row to Finder and Mountain.png onto Nested inside the drawer.
Require `PASS direct drag` within three minutes. The fixture matches the source
sessions, copy and move results, original identity, copied and moved contents,
and empty collection. Dock and editor behavior require separate observation.

The Quick Search fixture covers the FileDraw launch command and its handoff to
the file list. With the same signed fixture, `FILEMINT_TEMPLATE_QA_MODE=quick-search-drawer`
checks that command in isolation from global shortcut registration.
The focused `update-summary` suite reuses the design fixture with `--verify-updates`,
injected release metadata and isolated preferences. It covers language switching,
missing-summary fallback, install availability and minimum-size About/sidebar
renders, without network, installation or production preference access.

The plan reports affected manual boundaries: real Finder delivery, external
folder grants, login-item registration, the interactive move/update fixtures,
isolated Sparkle installation and the access-migration experiment. Unknown
runtime paths require review. Such unresolved requirements return a nonzero
result even when the selected automatic suites pass. Explicit suite selection
is a reviewed scope choice, not proof of unrelated manual boundaries.

Local Developer ID signing and a logged-in macOS desktop are required for GUI
fixtures. Keep keys local; source CI runs only the runner's offline regressions.
Build/runtime deadlines are bounded. A timeout may stop only the process group
started by this invocation; never terminate an app discovered as already running.
If an owned process cannot stop normally, retain it as blocked and require normal
closure before rebuilding. Do not force-kill an app or manipulate permission stores.
Environment overrides that select external editors, terminals, pickers or
interactive fixture modes are removed from automatic child processes.

Selection is a conservative path-based plan, not semantic coverage analysis.
Pure Core rule and documentation changes do not start GUI QA by default. Review
shared-file changes against the owning contract before choosing a narrower set.
Runner planning/reporting/cache changes use offline subprocess regressions and
representative native runs when execution/build reuse changes; they do not select
every GUI fixture automatically. Publication/signing helper edits remain
conservative. `--all` remains available for an explicitly needed full replay.
See the [implementation task](../../docs/tasks/native-qa-automation.md) for evidence.

## Identity registry

`scripts/native_qa.py` owns the finite QA kind registry. Builders create fresh
source bundles and publish them into `build/native-qa.noindex/KIND/APP.app`.
Launch the stable path printed by the builder, rather than its staging copy.
All paths below are relative to that stable root.

| Kind | App | Bundle identifier |
| --- | --- | --- |
| template-workflow | TemplateWorkflowSmoke.app | io.github.daigua.filemint.template-workflow-smoke |
| open-with | OpenWithSmoke.app | io.github.daigua.filemint.open-with-smoke |
| file-tools-settings | FileMintToolsUIQA.app | io.github.daigua.filemint.tools-ui-qa |
| file-info | FileInfoSmoke.app | io.github.daigua.filemint.file-info-smoke |
| folder-access | FileMintFolderAccessQA.app | io.github.daigua.filemint.folder-access-qa |
| batch-rename | BatchRenameSmoke.app | io.github.daigua.filemint.batch-rename-smoke |
| move-sandbox | FileMintMoveSandboxSmoke.app | io.github.daigua.filemint.move-smoke |
| update-sandbox | FileMintUpdateSandboxSmoke.app | io.github.daigua.filemint.update-smoke |
| design-ui | FileMintDesignQA.app | io.github.daigua.filemint.design-qa |
| resource-tools | FileMintResourceQA.app | io.github.daigua.filemint.resource-qa |
| sparkle-installation | UpgradeQA.app | io.github.daigua.filemint.upgrade-qa |
| access-migration | FileMintAccessQA.app | io.github.daigua.filemint.access-qa |
| hotkey-sandbox | FileMintHotKeyQA.app | io.github.daigua.filemint.hotkey-qa |
| launcher-integration | FileMintLauncherIntegrationQA.app | io.github.daigua.filemint.launcher-integration-qa |
| launcher-product | FileMintLauncherProductQA.app | io.github.daigua.filemint.launcher-product-qa |

The `launcher-integration` P0 fixture uses only synthetic requests and its own
container/run ID. It retains App Sandbox and explicit user-selected directory
access, declares App Intents in its main app, and registers a separate QA URL
scheme. Real Shortcuts/launcher calls, folder grants after an Intent returns,
and cold-launch visibility require observed system delivery; directly invoking
an Intent or parser is not equivalent evidence. URL probes distinguish sender
text, dispatch result, raw event availability and received Foundation URL data.
They never register the production URL scheme, load production preferences or
log user input. Missing tool/OS environments remain blocked. Build with
`bash scripts/build_launcher_integration_harness.sh` and use its published stable
path; the actual probes and outcomes are recorded in the
[launcher task](../../docs/tasks/2026-10-29-shortcuts-and-launchers.md).
Its builder freezes the four probe source/configuration files and a SHA-256
manifest under the run's `source/` before generating the project. Xcode's staging
application registration is removed on build exit; only the verified, signed
stable path is then registered. This prevents Shortcuts from cold-launching an
unsigned staging copy with the same bundle ID. Neither cleanup resets the global
LaunchServices database or modifies another application's registration.

The separate `launcher-product` fixture compiles the production Intents, Core
parser/admission/writer, shared draft panel and search controller. It injects
private preferences/assets/catalog/ticket stores and the real serialized operation
guard, without loading production stores or registering the production URL scheme.
Its host folder is a fresh `/private/tmp/FileMint-Launchers-QA.*` fixture, with no
automatic grant. Choose it explicitly in the fixture/Shortcuts before external
writes. It freezes app/shared/package sources, resources, artifacts and a SHA-256
manifest per run. Build with `bash scripts/build_launcher_product_harness.sh`;
use the printed stable path. The optional 20-second next-startup delay is an
injected readiness dependency for real Shortcuts cancellation, not a production
parameter or latency result. QA Controls are available through Command-comma;
export metadata-only evidence there and quit normally after finishing/cancelling
drafts. Native caller success, user-confirmed writes and original-file preservation
need separate observations; a green compile or internal UI call proves less.

The template/opening receivers retain their own stable identifiers and sit inside
their host's Resources. The update fixture's inert extension remains separate from
the actual Finder extension. No running fixture or receiver may be overwritten.

`bash scripts/build_file_info_harness.sh` builds a sandboxed fixture using the
production information controller/view, streaming service, ticket store and file
operation coordinator. Isolated files/preferences and a named pasteboard cover
metadata-only opening, five choices, exact known digests, comparison/copy,
invalidating results, cancellation/close, busy request consumption and revoked
preferences. A synchronized read gate verifies the busy guard survives until the
real descriptor is cleaned up. Cache renders cover minimum-size light/dark views;
they are not live keyboard, VoiceOver, installed Finder or external-folder grant
evidence. The fixture requests no production preference or directory access.
The same fixture passes synthetic images through Scan QR Code tickets, the
production Vision scanner and result panel. It checks explicit copy on a private
pasteboard, empty and invalid inputs, switch revocation and read cleanup.

`bash scripts/build_batch_rename_harness.sh` builds the sandboxed batch-rename
fixture using the production Core service, controller and SwiftUI view. Launch
the printed stable application's executable. It creates a fresh invocation
directory beneath its own container and the build's `FixtureRunID`; preferences,
operation records, synthetic files/folders and screenshots stay inside that
directory. It never opens production stores or registers a Finder extension.
The fixture also drives the production operation coordinator with injected
isolated stores: busy rename requests are consumed/rejected without replacing
the current panel, other tickets retain queue timing, and expired/replayed
requests release operation ownership. Its independent grant-store scenarios
exercise real scoped-bookmark restoration, invalid/replaced grants requiring
renewal, cancelled renewal preserving records and operation bookmarks remaining
usable with a damaged cache. A simulated previous device number must not prevent
real scoped-bookmark restoration, including after moving the same parent; refresh
must replace the old path entry and preserve the current operation identity.
This simulation is separate from actual reboot/remount evidence.
All grant stores are injected per run, outside the
isolated operation directory and without production-store access. Set
`FILEMINT_BATCH_RENAME_EXPORT_ARTIFACTS=1` to emit each freshly rendered PNG as a
JSON line on stdout (`artifact` and `pngBase64`); redirect stdout to an owned
build file before decoding those artifacts. This explicit export avoids needing
host access to the QA app's private container.
Set `FILEMINT_BATCH_RENAME_INTERACTIVE=1` to keep the preview open for explicit
keyboard/accessibility inspection. Automated view renders and internal action
checks are not evidence of VoiceOver or installed Finder callbacks.
The PNGs are AppKit view-cache renders; macOS may omit composited control layers.
Use the live fixture for visual acceptance instead of treating a missing cached
layer as a product rendering defect.
`FILEMINT_BATCH_RENAME_MODE=external-export` runs an interactive manual-resolution
fixture with intentionally corrupt synthetic control bytes and both tool switches
off. Cancel the first confirmation; acknowledge the second and cancel its Save
panel; acknowledge the third and choose a unique JSON destination in a fresh
host-owned QA directory. Read back that exported envelope from the host and verify
the `index.json` bytes equal `FileMint QA corrupt control record\n`. The fixture
checks that both cancellations preserve the blocker and original bytes, and that
successful retirement preserves its separate synthetic remaining original. The
Save panel grants only the chosen evidence destination; no production or broad
home-folder grant is required.

## Global hotkey sandbox prototype

The `hotkey-sandbox` fixture validates the P0 proposal in the
[shortcut task](../../docs/tasks/2026-10-28-shortcuts-and-search.md). It does not
enable a shortcut or change preferences in the production app. Its embedded
`FileMintHotKeyPeer.app` has the separate fixed identifier
`io.github.daigua.filemint.hotkey-peer`; both use only the App Sandbox entitlement.
The peer supplies a separate-process exclusive registration and an isolated
foreground text window for keyboard, input-method and fullscreen checks.

Build with `bash scripts/build_hotkey_sandbox_harness.sh`. The automatic
`hotkey-sandbox` suite uses `scripts/hotkey_sandbox/run_checks.py` to launch the
host and peer as sibling processes with separate sandbox initialization. Its
bounded pipe protocol verifies actual Carbon registration, separate-process
conflicts, persistence rollback, suspension/resume and removal. Preferences live
inside the host's own container under the build run ID and a fresh invocation ID.
Logs contain state/counts and error codes, never entered text or unrelated keys.

Launch the stable host without arguments for interactive checks. Register the
displayed combination explicitly, then use the peer's text window to test
system delivery while another process is frontmost. Verify release-only firing,
repeat invocation, closed settings, hidden status item, recording suspension,
modal priority and IME composition. Fullscreen/Spaces, additional displays,
non-US layouts and macOS 13 require their actual environments. Automatic API
checks, synthesized composition and direct callback invocation are not evidence
of those keyboard/window boundaries; report each source of input separately.
The prototype never asks for Accessibility, Input Monitoring or Automation.

The hotkey fixture now compiles the production `GlobalShortcutService` and
`GlobalShortcutController`; its separate-process checks also cover the independent
enable switch, disabled-key retention, failed local edits, unavailable loaded
configurations and explicit retry. `quick-search` reuses the sandboxed template
fixture with isolated production settings, catalogs and window routing. It checks
failed persistence, stable/stale result dispatch, existing-draft preservation and
modal priority without accessing production stores. Batched AppKit key events
cover immediate Return after a matching or empty-result query. A controlled
favorite activation suspension covers locate and explicit file-open completion:
an old operation cannot close a reopened panel, success closes its own panel,
and failure keeps it open. The suspension does not exercise real Finder opening
or slow-volume bookmark I/O. For live General/Quick Search
interaction, launch that same stable executable with
`FILEMINT_TEMPLATE_QA_MODE=quick-search-ui`; its injected catalog and settings
window stay isolated. Existing P0 evidence remains tied to its original run.

## Build and data ownership

- Run the existing `build_*_harness.sh` for the selected kind. Developer ID signing
  is local; use the project's existing certificate or the explicit QA identity
  override. Preserve existing sandbox entitlements and runtime flags.
- Every build has a unique run root and `FixtureRunID`. Persisted sandbox data
  (including pending moves and updater events) uses that run ID. Where persistence
  is intentional, relaunches retain the same run's data; another build gets separate data.
- `FixturePath` continues to refer to the generated run's fixtures, never the
  stable app directory or production preferences. Receivers use the current host's
  bundled URL. QA application paths do not grant access to fixture folders.
- Publishing verifies the source app's identity/signature, checks stopped state,
  holds a per-kind lock, stages a complete copy, and preserves the last verified
  app on a failed replacement. The immutable identity record binds the workspace,
  bundle ID, signing identity and designated requirement, with no private keys.
- For Sparkle, set the run ID in both old/new bundles before signing. Copy the
  already-signed old host without re-signing, preserving its ephemeral update key
  and archive signature; retain the per-run server and payload directories.

## Verification

- `make verify` includes offline publication tests: fixed identities/paths, isolated
  runs, failure preservation, running/concurrent rejection, signature/requirement
  mismatch, symlink containment and already-signed installer-host preservation.
- Build affected native builders when their inputs change. For build-reuse
  changes, run at least two representative kinds freshly and then by reuse:
  bundle IDs, launch paths and designated requirements stay fixed; the reused
  build ID stays fixed while runtime data roots and report IDs differ.
- Run the affected native checks at the stable paths. For the installer fixture,
  verify build 1 → build 2 at the stable path with separate launch PIDs, using the
  per-run loopback feed and event log.
- Computer Use's saved approvals are managed by Codex. Record whether repeated
  access reuses approval; fixed ID/path/signature alone is structural evidence.
  Initial approvals remain a user action. This workflow does not set app access
  policy, remove macOS permission prompts or prove installed Finder behavior.

## Directory access matrix

Run `bash scripts/build_folder_access_harness.sh` to build the Developer ID
signed sandbox host. It compiles the production directory picker, bookmark
store/resolver, and file creation service. Read the published bundle's
`FixtureRunID`. Prepare synthetic `seed.txt` files containing
`FileMint folder access QA` and a final newline in `~/FileMint-FolderAccessQA-<run>/Included`,
`~/FileMint-FolderAccessQA-<run>/Excluded`, and `~/Documents/FileMint-FolderAccessQA-<run>`.
Use a fresh run and create these test locations exclusively.

Launch only the stable host with `open -n -W APP --args ACTION FDA LABEL`.
`FDA` is `off`, `on`, or `unknown`, observed separately in System Settings.
Record `probe` with no grant, then `authorize-custom`, `probe`, `revoke-custom`,
and `probe` again. Run `authorize-home` and probe with FDA off. The user then
enables FDA for the QA host in System Settings. Repeat the probe with the home
grant, `revoke-home`, and probe again in a new process. Remove the QA-only system
permission when finished. Do not inspect the TCC database. The probes record
actual reads and exclusive writes, separate process IDs, saved grant counts,
and the unchanged menu preference bytes. The outside-menu sibling cannot use
the grant through a Finder request even when its ancestor is authorized.
Collect the named reports from `~/Library/Application Support/FileMintFolderAccessQA/<run>`.

## Access migration prototype

`bash scripts/build_access_migration_harness.sh` builds a Developer ID signed
sandboxed build 27 and non-sandboxed build 28 using a shared fixed QA identity.
The actual QA Finder extension stays sandboxed in both. Only this experiment
changes the host sandbox; production signing requirements remain unchanged.
Both builds use a per-run directory under `Library/Application Support/FileMintAccessQA`,
matching production's shared-storage layout without opening any production store.
The baseline writes synthetic current-format preferences, a custom template,
folder bookmarks and favorites. The new build checks byte preservation, decode,
bookmark resolution and actual access after a real local Sparkle replacement.

Launch only the published stable host. Grant Full Disk Access to that QA host
manually, quit and reopen, then record the user's declared state separately from
actual probe results. Never read TCC databases or infer the switch from a probe.
Use the app's explicit local probes before and after update. They create unique
owned test directories, exercise production creation and folder-access code, and
record error codes and folder-picker counts without paths or file contents.
Finder menu checks require the user to enable the separate QA extension. The
loopback update feed uses an ephemeral in-memory key; it never contacts production.

The prototype compares local access and installer behavior for its two QA
builds. Production upgrade acceptance requires evidence from the production app.
