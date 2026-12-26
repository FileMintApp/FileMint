# Finder and native verification

Load only for Finder, folder access or native-window changes. See the
[verification matrix](../HARNESS.md) for completion requirements.

`FocusedCreationTests.repeatedMenuCreation` exercises five fresh menu actions
through single-use tickets and filesystem creation, including name increments
after older snapshots are evicted. The native LaunchServices callback/thread and
repeated visible Finder menus require the checks in `docs/FINDER_QA.md`.
Desktop coverage keeps a background container's destination even without
filesystem metadata, rejects missing targets and unconfigured folders, and
exercises a Desktop action through ticket consumption and file creation.
Folder-scope tests distinguish Finder observation ancestors from menu/write
scope, including removed folders and similarly named siblings. Startup tests
cover dynamic home locations, old default-folder migration, saved home removal
and retention of folder bookmarks and unrelated preferences.
`scripts/verify_bundle.sh` also verifies the main app's accessory-launch
`LSUIElement` setting in the built bundle. Native checks cover showing the Dock
icon only for the settings window's lifetime.

Use only the affected sections of [Finder QA](../../docs/FINDER_QA.md).
A Core test does not prove a visible menu, native authorization, Dock state or
a successful installation. Record the tested build, environment, scenario and
observed result; mark unavailable checks as not run.

`FinderPathBarTests` covers scope, menu capture, URL matching, toolbar/sidebar
exclusion, placement and one-use routing. The quiet `background-workflows`
fixture injects Apple event replies and dispatches private tickets through
the main app coordinator. It never requests Automation or sends an event to
Finder. Live controls require [Finder QA](../../docs/FINDER_QA.md#file-and-folder-tools).

`DefaultApplicationTests` covers menu eligibility, capture and stale one-use
tickets. The signed `default-application` fixture exercises the main-app route
and picker. The [Finder QA](../../docs/FINDER_QA.md#file-and-folder-tools) check
remains the boundary for visible extension menu delivery.

`FinderHiddenFilesTests` covers context-menu parity, saved switch and placement,
and route-bound single-use tickets. The `finder-hidden-files` suite uses the
signed sandboxed template fixture to check the full Quartz key sequence and the
production dispatch gate with an injected receiver. Live Finder menu delivery,
keystroke permission and the change in Finder display need the affected signed
runtime scenario in [Finder QA](../../docs/FINDER_QA.md#file-and-folder-tools).

`make verify-file-info-capture` denies fixture content/directory reads and all
writes in a headless child sandbox. Production capture/metadata inspection still
reports file/folder/link metadata; a requested digest fails with read denial and
produces no result. The signed `file-info` native fixture covers window state,
five choices, cancellation, clipboard/comparison and coordinator ownership using
isolated stores. Installed Finder delivery, external-folder picker grants and
macOS 13 runtime behavior require their corresponding environments.

The same restricted fixture verifies that Copy File Contents can build a menu
candidate without opening content and fails when a content read is denied. A
QR image also has to be eligible and capturable with content reads denied. A
file-only profile permits the selected file while denying parent directory reads
and access to an ungranted file. Copy and checksum must still succeed for the
selected file. The signed `file-info` fixture checks file and folder authorization
labels, permission-denial classification, and that a missing folder skips the
picker. It also covers saved ancestor reuse for a nested selection, rejection of
a mismatched bookmark, persistence and reuse across file tools, and separate
read-only and write grants. It verifies private pasteboard writes, exact Unicode and whitespace,
unchanged RTF bytes, rich/plain
`NSTextView` paste and font/color/paragraph attributes, source changes, clipboard
changes, revoked policy, cancellation cleanup and busy request consumption.
It also verifies silent text/RTF success, no delayed panel after completion,
immediate progress-panel closure on success, dismissible failure feedback and
silent cancellation after worker cleanup.
These receivers do not establish compatibility with every third-party editor.

`make verify-batch-rename-capture` runs the production click-time capture and
ticket path in a headless child sandbox that denies fixture directory/content
reads and all fixture writes. It verifies complete metadata capture while normal
operation handles remain denied, plus source preservation and rejection of
symlinks and duplicate hard-link identities. It runs in `make verify`; actual
Finder delivery, the main-app authorization picker, rename and undo still need
signed installed-app acceptance.

`BatchRenameAccessStoreTests` checks bounded private grant persistence and
independence from real undo, forgotten receipts and manual recovery retirement.
It also checks version-1 bookmark volume identity across simulated device
renumbering, moved-grant deduplication, different/missing volume and changed-object
rejection, and strict legacy/operation identity checks.
`make verify-batch-rename-access` denies native permission changes in headless
subprocesses. Denying chmod on the published pathname must not break a save;
denying temporary-file permission changes must preserve the previous readable
cache or its absence, for both updates and first saves, without temporary leaks.
The same check starts two preset writers with an identical snapshot before
first save and each replacement. Require one saved edit, one stale edit and
exactly the winning names and rules in the private library.
The signed batch-rename fixture exercises the production access adapter with
isolated grant stores: valid bookmark restoration, renewal on invalid/replaced
authority and operation-bookmark access despite a damaged reusable cache. Its
real security-scoped bookmarks also exercise simulated device renumbering at
the original and moved directory paths, followed by validated grant refresh.
This does not constitute an actual reboot/remount test.
Installed checks must additionally quit the main process and invoke a new Finder
batch, both before and after undo, to distinguish saved grants from temporary
process access; see [the native checklist](../../docs/FINDER_QA.md#file-and-folder-tools).

For Open with App, `OpenWithTests` covers migration, malformed/duplicate entries,
menu partitioning, captured app/selection identity, scope and ticket replay/expiry.
`bash scripts/build_open_with_harness.sh` publishes a stable sandboxed QA app whose
production coordinator sends a real file/folder batch to a native receiver app.
It checks the received selection, source preservation, clipboard, busy guard and
single-use ticket. This does not prove installed Finder callbacks or compatibility
with every chosen application. See [Open with App QA](../../docs/FINDER_QA.md#open-with-app)
and [Native QA identity](native-qa.md) for stable paths and per-run fixtures.

`make verify-favorite-model` compiles the production favorite model against Core
and runs it with an isolated catalog. It covers asynchronous initial loading,
1,000 entries, concurrent edits, recent clearing, revoked add policy, damage
recovery and releasing the busy guard. It does not launch Finder or read real
favorite/settings files. Native UI checks also filter quick-search results from
several rows down to one, ensuring the displayed row and Return action use that
entry's stable ID; clearing history must empty Recent while preserving All.

For the optional template workflow, `bash scripts/build_template_workflow_harness.sh`
publishes a stable sandboxed fixture with production model, preview, panel and
executor code. Run the returned bundle's executable with
`FILEMINT_TEMPLATE_QA_MODE=screenshots` for bounded source/receiver/preview checks
and native view-cache renders. See the
[active task](../../docs/tasks/2026-10-05-template-workflow.md#implementation-evidence--2026-10-05)
for exact results and environment limitations. This does not replace live keyboard,
VoiceOver, actual editor rendering, working Office providers or installed Finder
acceptance. Run `bash scripts/run_creation_opening_checks.sh <bundle-path>` for
the focused post-creation checks. It temporarily registers only the disposable
receiver's unique file type and removes that app registration on exit. Explicit
applications receive text, Office and binary receipts, and a
fixture-specific macOS association exercises native default opening. Isolated
settings and tickets cover both opening actions through quick creation and the
native panel, collisions, temporary overrides, cancellation, errors and retries.
`FILEMINT_TEMPLATE_QA_MODE=opening-apps`, with exact `FILEMINT_QA_CODE_APP` and
`FILEMINT_QA_OFFICE_APP` paths, is an opt-in installed-editor check using temporary
JS/DOCX/XLSX files and a system-default TXT file. Preserve those samples for
visual inspection; callbacks alone do not prove editor rendering.
