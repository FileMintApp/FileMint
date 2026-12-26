# FileMint acceptance history

Observations below apply to the revisions and environments stated in each entry.
Use [HARNESS](../specs/HARNESS.md) to select present-day verification.

## Native Finder path bar command — 2026-12-26

On the worktree based on `5c84e4b` (arm64 macOS 27.3.1, Xcode 27.2),
quiet run `run.gpqcsjxy` verified menu icons, settings search and private
path bar tickets. An in-memory Apple event receiver checked both toggle
directions, external changes, rejection, fresh consent, stale windows
and a lost write reply. The background check passed again in `run.h_rqpz40`
after removing a mutable test capture. No real Finder permission or display changed.
Signed installed delivery, actual Finder behavior and macOS 13/14 remain
unverified. See [task evidence](tasks/finder-path-bar.md).

## Finder workflows and quiet native checks — 2026-12-26

On the 1.1.0 worktree based on `5bd0616` (arm64 macOS 27.3.1, Xcode 27.2),
the signed Design QA host ran with activation prohibited. It verified filters,
selected identities, ordered collection handoff, copy collisions, private
clipboard image creation and stale Quick Search requests, then confirmed it
had no visible windows or key window (`run.k6or4728`). Run `run.e1d6h4ho`
also verified selection after cancelling a move and clearing a stale result
when a search has no matches. Earlier checks of
the same changes included successful native rename and creation runs, and
failed foreground keyboard scenarios for the drawer and Quick Search.
Those focus checks remain separate from the background result. Alternate
display placement was tested with synthetic geometry only. See the
[release record](tasks/release-1.1.1.md) for details and limitations.

After switching collection sort to a key-path binding for the 1.1.1
candidate, `run.5lmaygsu` passed the background workflows on the same
Mac without a visible window or keyboard focus. The signed foreground
keyboard scenarios were not repeated.

## Image export limits, presets and retry — 2026-12-25

On arm64 macOS 27.3.1 with Xcode 27.2, `make verify-native-affected` passed
the isolated resource suite on the working tree based on `1636ccb` after
unlock (run `run.yk90gy2l`). Both languages passed JPEG limits, preset reload,
selective retry and window focus checks. Minimum-size captures confirmed
the revised layout. Installed Finder and persistent access remain untested.
See [evidence and earlier focus and capture failures](tasks/2026-12-25-image-exports.md).

After review fixes on the same base, run `run.al4ivhqh` passed the new
mixed-export controller scenario, including rejection of stale Finder paths.
The locked desktop blocked the later window captures with error -3811.
After unlock, run `run.6mciz8me` passed the complete resource-tools fixture
in both languages. Finder selection was checked through the controller and
publication identities without opening real user files.

## FileDraw keyboard navigation after Trash — 2026-12-15

The primary checkout based on `968033a` passed `make verify` and the unsigned
Release build on arm64 macOS 27.2.1 with Xcode 27.2. Logs are in
`build/filedraw-trash-navigation-verify.log` and `build/filedraw-trash-navigation-build.log`.

`make verify-native-affected` passed the drawer suite with signed Design QA
build `run.ZbkXnX` in `build/native-checks.noindex/run.0gbi_p2g/`. Moving a
temporary file out of the filtered compact list simulated a successful Trash
handoff. The production refresh selected index 3 after removing index 4.
Separate Down and Up key events reached the new index 4 and index 2 respectively.
The native confirmation checks covered cancellation and a rejected replacement.
The successful handoff did not use system Trash or an installed app.

## FileMint and FileDraw appearance — 2026-12-14

The primary working tree based on `938e725` passed offline verification,
the unsigned Release build and local website checks on arm64 macOS 27.2.1
with Xcode 27.2. Ten native suites passed in `run.27yxkr5k`. Following
intermittent focus failures and a locked-session diagnostic, FileDraw and
Quick Search passed separately after unlock in `run.zeuua8zr`. These are
isolated fixture results. Installed Finder and persistent access remain
unverified. See [visual review and earlier failures](tasks/native-visual-refresh.md).

## FileMint 1.0.0 distribution — 2026-12-14

[FileMint 1.0.0 (35)](https://github.com/FileMintApp/FileMint/releases/tag/v1.0.0)
became public Latest at 14:42:17 Asia/Shanghai. Source `9700990` passed local
release checks, Apple notarization, both source CI jobs and GitHub draft
verification. The release website deployed and the official Homebrew tap at
`7b56f17` passed its exact-commit CI. Installed upgrade, Finder callbacks
and macOS 13/14 runtime remain unverified.
[Release evidence and limits](tasks/release-1.0.0.md).

## FileMint 1.0.0 FileDraw release checks — 2026-12-14

On arm64 macOS 27.2.1 with Xcode 27.2, the checkout based on `acc385f`
passed the full drawer and cadence suites in `run.rb8us0ih` using signed
fixture `run.hghh7r`. The 36 transitions passed on a fixed 60 Hz display.
The two first right-edge openings each had a maximum interval of 33.33 ms.
Earlier 120 Hz timing and intermittent focus failures remain unexplained.
The direct drag checks used an isolated pasteboard and emitted sandbox
warnings. [Release checks](tasks/release-1.0.0.md).

## FileDraw direct dragging — 2026-12-14

On arm64 macOS 27.2.1 with Xcode 27.2, the primary checkout based on
`28623e7` passed `make verify` (518 Swift tests and five CLI cases) and the
unsigned Release build. See `build/direct-drag-row-verify.log` and
`build/direct-drag-row-build.log`.

Signed Design QA build `run.hghh7r` passed window-dispatched pickup, mixed
selection, private pasteboard file URLs, early release and Escape in all
three layouts (`build/direct-drag-window-rows.log`). The private pasteboard
read emitted sandbox extension warnings. The URLs were read back in order.
In physical trial 7, dragging Mountain.png from the drawer onto Preview's
Finder application icon opened a Preview document showing the original
fixture URL. Finder separately received a copy of Notes.txt with different
identity and identical bytes. Trial 6 moved the PNG into Nested with matching
contents and no original left at the old path. Both trials timed out on the
combined assertion requiring the copy and move in one run. Some gestures
ended during asynchronous validation, before AppKit began a session. See
`build/direct-drag-physical-6.log` and `build/direct-drag-physical-7.log`.
The user separately confirmed that a direct drop into an already open
third-party application window worked. The receiving app and build were
unspecified. Dock drops and protected-folder handoff by the installed
application remain unverified.

Earlier native reports under `build/native-checks.noindex/` include a disabled
copy button timing failure (`run.wbuhnypr`), a temporary path spelling mismatch
(`run.63057m74`), and a display-rate expectation using the previous screen
(`run.xgqp5y4q`). The checks now wait for enablement, compare standardized
paths and use the current display. Focus or settings checks timed out in
`run.l946j_ug`, `run.1ix942ql`, `run._2to3s86` and a LaunchServices diagnostic.
The first pan recognizer passed a physical copy and move once in trial 2 but
did not consistently start sessions. The mouse-event version passed the suite
in `run.tb_74ll8`. A later collection-level hit test recursed in AppKit and
crashed in `run.ksse5s5d`. The reopened fixture blocked `run.f_me2zko` until
a normal quit. The final implementation handles hit testing at the cell.
`run.3xaoxdrh` timed out restoring focus on Escape from search. The same
build in `run.qbzwevcd` timed out checking selection and focus on Escape
from the action palette. The complete final suite remains unverified.

## FileDraw current folder menu — 2026-12-14

On arm64 macOS 27.2.1 with Xcode 27.2, the primary worktree based on
`d3dc830` passed `make verify` and the unsigned Release build (local logs in
`build/filedraw-menu.5Q61ej/`). In `make verify-native-affected` run
`run.smrprwcg`, the signed drawer fixture verified all four Current Folder
commands were enabled on file and folder rows in a 51-item directory in all
three layouts. Copy returned the displayed directory and preserved selection,
including a list multi-selection. New File targeted the displayed parent of
the selected folder. A refreshed listing rejected a stale menu.

Native reports are under `build/native-checks.noindex/`. Runs `run.f5bztyv8`
and `run.yrcr1scx` exposed a fixture comparison against the unstandardized
temporary path. After correcting the expectation, `run.9zc_drqi` timed out
waiting for Command-F focus. The passing run reused the same signed build
`run.wAba4z`. The intermittent focus issue remains unexplained. The macOS 13
menu heading fallback was not exercised.

## FileMint 1.0.0 local preflight — 2026-12-13

On arm64 macOS 27.2.1 with Xcode 27.2, the primary worktree based on
`d3dc830` with version 1.0.0 (35) passed offline verification and ad hoc DMG
and ZIP checks. Native run `run.mx23zjmg` passed 15 of 16 suites. On the
120 Hz display the first right-edge solid Genie opening failed its motion
and endpoint check. The focused run `run.od3o6jq3` reused the same signed
fixture `run.EdMugi` and passed all 36 transitions. The first right-edge
glass opening still had a 175 ms frame interval. The cause remains unresolved.
The fixed 60 Hz threshold did not apply. Quick Look returned unavailable for
DOCX and XLSX. Installed Finder delivery, external drives and grants after
restart remain unverified. No production signing, notarization or publication
was performed. [Local results and limitations](tasks/release-1.0.0.md).

## FileDraw delivery, projects and batch operations — 2026-12-13

On arm64 macOS 27.2.1 with Xcode 27.2, the primary worktree based on
`b18a84e` passed offline verification and an unsigned Release build. Native
run `run.j6_7zvka` passed batch rename, template workflow, resource tools,
design UI, file drawer and favorite model. Removing or relinking a favorite
retired the drawer destination without losing independently picked sources.
After changes limited to preset locking and image output, `run.8k37ydmc`
passed those two native suites again, including replacement of a picked folder
before Run and explicit reselection. The offline preset test starts two
processes from the same snapshot and checks that only one saves. A temporary
case-sensitive APFS volume preserved two names differing only in case and
a separate hard link. The case-insensitive target rejected the conflict before
any copy.

After disabling Finder reveal for a changed output directory, the resource
fixture in `run.x3fl2ka_` lost key-window focus during the Chinese stitch
scenario. The isolated resource run `run.b1u5ulk8` passed with the same
verified build `run.UO1lRO` and new fixtures. The cause of the focus loss
was not confirmed.

The first external drag with signed Design QA build `run.SzWEig` started an
AppKit session but ended without a matching copy. The destination stayed empty.
With a fresh fixture and the Finder destination in front, a cross-window drag
from the same build completed with a matching copy operation. Finder received
three independent files with identical bytes to the three originals. The
collection retained its entries. See the [collection and project checks](tasks/2026-12-12-collection-and-projects.md#evidence)
and [batch checks](tasks/2026-12-12-file-workflows.md#evidence).
These isolated checks did not exercise installed Finder callbacks, third-party
drop targets, persisted access to real external folders or older macOS versions.

## Project folders and creation workflows — 2026-12-12

On arm64 macOS 27.2.1 with Xcode 27.2, the primary checkout based on
`795a40b` exercised project publication, library organization, the first-file
guide and recovery. The offline suite races six publishers, cancels just
before rename and verifies that substituted links and modified items survive.
The isolated template fixture saved a structure, previewed without writing,
created the expected starter bytes and preserved the draft after a missing
destination. It also checked restored, forgotten and invalid grants.

Native run `run.uye2gf3k` failed to locate the resumed guide actions.
After separating accessibility identifiers and awaiting the folder check,
`run.cghdo1yv` passed template workflow, opening, update scheduling and
design QA, including Chinese/light and English/dark settings. The initial
Quick Search run passed local navigation and draft preservation, then failed
to register Control–Option–K (`eventHotKeyExistsErr`, −9878). No change
to system shortcuts or other apps was made to free that combination.

After sharing the permission check and making the next step explicit,
`run.kcx4_zhb` passed template workflow, creation opening and design QA.

Pre-commit review localized template groups and refined the structure editor.
In `run.5ase516c`, the template checks passed with an unreadable synthetic
grant store. Design QA lost focus during a favorite search check. That check
passed in both languages in `run.8e3qrksg`, where Quick Search then lost focus.
In `run.dcbl49_x` the earlier focus and registration checks passed, but the
FileDraw test inherited a Settings-only search. Its isolated scenario passed.
After the fixture used Command-1 to return to All, `run._h0vpzbf` passed the
complete Quick Search suite including registration and the FileDraw handoff.
The final offline suite, unsigned Release build and website build passed. The
[task record](tasks/2026-12-12-readme-goals.md#evidence) lists the separate
results and scope. Installed Finder callbacks, real external
folder consent across restarts and macOS 13 remain unverified. Website checks
used the local production build, without deployment.

## Scan QR Code — 2026-12-12

On arm64 macOS 27.2.1 with Xcode 27.2, the primary checkout based on
`416e450` passed offline verification after the temporary-directory fixture
was corrected. The signed sandboxed File Info fixture in `run.8guhtrix`
exercised QR tickets, real Vision recognition, the Chinese/light and English/dark
result views, explicit copy on a named pasteboard, Escape, cancellation and
scope revocation between images. The batch kept the first completed result
and stopped when its folder was removed.

In `run.zaa5xm_y`, file tools icon checks, batch rename, Open With and file
information passed. Quick Search matched the QR settings aliases and passed
its local interactions. The subsequent global shortcut test failed because
Control-Option-K was already registered (−9878). The installed Finder callback,
external picker grants across launches and macOS 13 were not exercised.
See [task evidence](tasks/scan-qr-code.md#evidence) for scope and logs.

## Inset focus outlines — 2026-12-12

In the primary checkout based on `bc86ddd` on arm64 macOS 27.2.1 with Xcode
27.2, the isolated settings and favorite picker both filtered three samples
to one by typing “Lake”. Clearing the picker, moving down and pressing Escape
returned to the settings query. The first settings check could not confirm
focus (`run.d0fu7nut`). After activating the settings window explicitly,
`run.79jk8839` verified all four edges of the focused and unfocused field in
Chinese/light and English/dark. Its drawer check stopped at filter focus.

With the fixture waiting for the live controls after the opening animation,
`run.wge5sqoj` passed the design and full drawer suites, including Command-F,
Escape, key-window transfer, inline rename and Genie reversal. This run preceded
the multiline editor viewport sizing fix.

After that fix, unsigned Release compilation, batch rename, template workflow
and default application passed. Office preview providers were unavailable.
In `run.fzpoy9q9`, the design fixture verified the editor outline against its
viewport and the Chinese search field, then failed to obtain the key window
for English. A separate run (`run.4jkt_06z`) stopped at the dark appearance
check. Direct interaction with the final English dark 960 × 680 fixture
confirmed an intact search outline and one matching row after typing “Lake”.
The resource suite lost activation at English compression. A focused run of
compression, resize, stitch and OCR passed in both languages
(`run.fzpoy9q9/resource-focus.log`). The final full design and resource suites
remain unaccepted. Logs are under `build/native-checks.noindex/`. Installed
Finder integration was outside this check.

## Filename rules and interface refresh — 2026-12-12

In the primary checkout based on `a1a3eaa`, macOS 27.2.1 arm64 and Xcode 27.2,
offline verification, unsigned compilation and the bilingual website build passed.
The isolated template, creation and design runs verified the filename editor,
private quick ticket, missing and unsafe project, manual override and restoration,
final bytes and unchanged preferences. Office preview providers were unavailable.
See the [task record](tasks/filename-rules-native-ui.md) for scope and evidence.

Native runs `run.xxebkncj`, `run.h_3wfn7y` and `run.a8fehcik` stopped in different
FileDraw scenarios (search, setup, directory path copy and focus). A focused
240 pt layout, filter and keyboard run passed after the fixture waited for
mounted controls. Local Quick Search interactions passed, but the suggested
global hotkey was already registered (`eventHotKeyExistsErr`, -9878).
Neither full suite is accepted. Installed Finder delivery remains untested.

## FileDraw download refresh — 2026-12-11

On arm64 macOS 27.2.1 with Xcode 27.2, `make verify` and unsigned Release
compilation passed in the primary checkout based on `aaf753d` with the refresh
changes. Both signed runs verified that an open Downloads listing detected a
`.crdownload` entry created on disk and replaced it with the final filename
after inline editing ended. The filter and the selected notes file were retained.

The full native suite first stopped at search focus (`run.h46gn2iy`) and then at
Command-L opening the locations sidebar (`run.34ul6gld`). Real browser
confirmation and the installed app were outside these fixture runs. Logs are
in `build/drawer-live-refresh.vN7vYQ/` and `build/native-checks.noindex/`.

## FileDraw website demo — 2026-12-10

On the worktree based on `93e303f`, the production-base website build passed
45 tests. Chrome on arm64 macOS 27.2.1 verified the Chinese and English pages,
the 375-pixel layout, all eight drawer positions, Genie reversal, Quick Look,
and the sample path feedback. Reduced motion used a direct transition and
reduced transparency used a solid fill.

Installed FileMint 0.9.0 provided a visual reference for window proportions and
toolbar spacing. The signed native reference runs failed at action-palette focus
(`run.j4cwkglb`) and at the fixed 60 Hz cadence on the second right-edge glass
dismissal (`run.950zj_6b`).

## Drawer Trash confirmation — 2026-11-30

The signed drawer fixture on arm64 macOS 27.2.1 verified native sheet focus and
the default Move to Trash button from Command-Delete and the action panel. Escape
preserved the selection, and a separate Return reached identity validation with
an isolated fixture. Offline checks and unsigned Release compilation passed on
the worktree based on `dc036e0`. [Verification record](tasks/2026-11-20-file-drawer.md#native-sheet-focus-follow-up).

## FileMint 0.9.0 release — 2026-11-30

The signed build 34 at `2d8e199` became public Latest at 09:43:52 Asia/Shanghai.
Apple notarization, source CI, verification of both draft archives, Pages
deployment and official Homebrew tap CI passed. The FileDraw fixture covered
the new preview and move workflows across runs. Its full suite still had
window-focus failures. Installed upgrade, Finder callbacks and macOS 13/14
runtime remain unverified. [Release evidence](tasks/release-0.9.0.md).

## FileMint 0.8.4 release — 2026-11-25

The signed build 33 at `512761f` became public Latest at 15:36:38 Asia/Shanghai.
Apple notarization, source CI, draft verification, Pages deployment and official
Homebrew tap CI passed. Both live homepages included the FileDraw walkthrough,
and both guides showed the updated setup instructions. Installed upgrade and
macOS 13/14 runtime remain unverified. [Release evidence](tasks/release-0.8.4.md).

## Drawer dismissal first frame — 2026-11-25

On arm64 macOS 27.2.1 with Xcode 27.2, the signed cadence fixture reproduced the
drawer hiding its live controls before the first Genie closing frame in
`run.a6a6lsru`. The fix submits the first snapshot and the live layer swap
in one Core Animation transaction.

The worktree based on `6682712` passed `make verify` (471 Swift tests),
unsigned Release compilation and the signed `file-drawer` suite, including
reversal and composited glass at all eight positions. The same native run
(`run.9fsukyx5`) missed the 60 Hz target on one right-edge glass dismissal.
The isolated cadence rerun with the same signed build (`run.hk345kp3`) passed
all 36 transitions with 28–32 frames each and verified the first-frame swap
on 18 glass and solid dismissals. The cause of the earlier drop is unconfirmed.

Logs are in `build/drawer-close-handoff.p0n98C/` and the reports above under
`build/native-checks.noindex/`. Installed FileMint and macOS 13/14 runtime
remain unverified for this change.

## Drawer arrow-key wrapping — 2026-11-24

On arm64 macOS 27.2.1 with Xcode 27.2, the worktree based on `f1fc3fc` passed
`make verify` and unsigned Release compilation. A Swift probe ran the
production vertical-arrow branch with a test collection and verified selection
and scroll targets in 12 cases, including both wraps and filtered results.
The signed fixture stopped at settings initialization in runs `run.4ioxj2pe`
and `run.hwskejuo`. The desktop was locked. The real viewport checks in list,
icon and compact layouts remain pending. Logs are in `build/drawer-wrap.32aVBl/`.

## Drawer surface and search dismissal — 2026-11-24

On arm64 macOS 27.2.1 with Xcode 27.2, the worktree based on `f1fc3fc` passed
`make verify`, unsigned Release compilation and the signed drawer suite.
Activating each position choice left the settings responder in place. The
fixture sampled distinct fill colors before and after an AppKit key-window
transfer and matched its edge and interior samples in both states.
Command-W released the folder-search editor before Genie. Reversing the
dismissal returned keyboard input to the list and preserved the filter and
selection. The composited mid-frame captured after closing from focused
search showed the field moving with the drawer and no detached focus ring.

The first cadence run stopped at the right-top solid opening endpoint.
The isolated cadence recheck presented 27–31 frames in each of the 36
transitions on the 60 Hz display. The cause of the first incomplete sample
remains unconfirmed. Logs are in `build/drawer-surface.zzgc6B/` and native
runs `run.k8mdzvtr` and `run.ckta6x6l`.

## Drawer focus and width grip — 2026-11-24

On arm64 macOS 27.2.1 with Xcode 27.2, the worktree based on `f1fc3fc` passed
`make verify` (471 Swift tests) and unsigned Release compilation. The signed
`file-drawer` suite verified keyboard focus on individual position buttons and
measured the drawer outline before and after a real AppKit key-window transfer.
It invoked the drawer shortcut handler, checked that the pinned window kept
its folder, filter and selection, then sent Down to the file list. It also
verified that the adaptive edge has no resize hit target and that dragging in
fixed mode saves the width. The cadence suite presented 28–31 frames in each
of 36 Genie transitions on the 60 Hz display.

Logs are in `build/drawer-focus.ZscSmV/` and
`build/native-checks.noindex/run.iczycs8y/`. In the earlier run
`run.4flrhx0r`, the separate hotkey sandbox stopped when macOS reported
Control-Option-K was already registered by another process. The drawer check
observed in-app refocus. Physical cross-app key delivery remains unverified.

## Drawer keyboard navigation — 2026-11-23

On arm64 macOS 27.2.1, offline verification, unsigned Release compilation and
the signed drawer fixture passed on the worktree based on `c7daa3e`. The fixture
verified that Escape returns focus to the files from empty and filtered search,
and checked the new location and view shortcuts. See the
[drawer keyboard record](tasks/2026-11-20-file-drawer.md#drawer-keyboard-navigation--2026-11-23).

## FileMint 0.8.3 release — 2026-11-23

The replacement source at `3894a41` published as `v0.8.3` build 32 at
10:55:50 Asia/Shanghai. Source CI, Apple notarization, remote draft verification,
Pages deployment and official Homebrew tap CI passed. Both live homepages and
guides showed the six localized File Drawer screenshots and served neither
withdrawn Genie still. See the [release evidence](tasks/release-0.8.3.md#replacement-release-evidence).
Installed-upgrade and older macOS runtime acceptance remain separate checks.

## Drawer Genie on a fixed 60 Hz display — 2026-11-23

On a 5K external display in a fixed 60 Hz mode, the signed fixture on `d6856c8`
with the mask change presented 28–31 frames in each of 12 opening or closing
transitions. Median intervals were 16.7 ms, with occasional 33.3 ms intervals.
The composited outline, tint, restored file rows and handoff passed the signed
drawer suite. See the [cadence record](tasks/2026-11-20-file-drawer.md#genie-cadence-at-60-hz--2026-11-23).

The signed Debug build with the fix was installed for the owner's 60 Hz retest.
The running host and enabled Finder extension mapped the replacement binaries.

## Drawer Genie backing resolution and motion — 2026-11-22

The signed drawer fixture captured both directions on both edges at three
window sizes on a 2× display. The maximum sampled glass outline error was
0.67 pixels. A full closing and reopening recording showed the restored files
expanding with the glass. Offline verification and unsigned Release compilation
passed on the working tree based on `a139fd6`. The task records the native Dock
comparison, original frames and recording. [Genie motion verification](tasks/2026-11-20-file-drawer.md#genie-backing-pixels-and-motion--2026-11-22).

## File drawer Genie material — 2026-11-22

The worktree based on `a139fd6` passed offline verification, unsigned Release
compilation and the signed drawer suite. Both directions preserved the native
glass mask in glass mode and used an opaque system background in solid mode.
Closing cleared the animation while keeping the drawer hidden. The running
Debug app and Finder extension mapped the newly installed executables. See
the [Genie material record](tasks/2026-11-20-file-drawer.md#genie-material-in-both-directions--2026-11-22).

## File drawer animation handoff — 2026-11-22

Offline verification and unsigned Release compilation passed on the working
tree based on `a139fd6`. The signed drawer fixture rendered filled opening and
closing frames on both sides and verified that dismissal kept the live surface
hidden. The final fixture runs observed passes and reported blocked status when
temporary indexing inputs changed during execution. The signed Debug app and
Finder extension were installed and their running executables matched the new
bundle. See the [handoff repair record](tasks/2026-11-20-file-drawer.md#genie-opening-and-dismissal-handoff--2026-11-22).

## File drawer animations — 2026-11-22

The worktree based on `a139fd6` passed offline verification, unsigned Release
compilation and the signed drawer suite on arm64 macOS 27.2.1. The fixture
played Genie from the default settings, read back an explicit effect choice,
captured both edge deformations and checked reversal and Reduce Motion. See the
[drawer animation record](tasks/2026-11-20-file-drawer.md#drawer-animations--2026-11-22).

Developer ID signed Debug 0.8.2 (31) was installed at `/Applications/FileMint.app`.
The running app and Finder extension mapped the verified replacement binaries.
The [installation record](tasks/2026-11-20-file-drawer.md#installed-debug--2026-11-22)
includes the prior bundle archive and local evidence.

## App accent color — 2026-11-21

On arm64 macOS 27.2.1, the working tree based on `940d980` passed `make verify`,
an unsigned Release build and the signed `design-ui` suite. The drawer fixture
verified live recoloring while preserving selection. Two runs of the broader
drawer and Quick Search suites had interaction failures. Live Design QA showed
the Amber preset in settings, creation and Quick Search. See the
[theme verification record](tasks/global-accent-color.md#evidence).

Developer ID signed Debug 0.8.2 (31) was then installed in Applications. Both
running executables came from the verified replacement bundle. The
[installation record](tasks/global-accent-color.md#installed-debug--2026-11-21)
links the build evidence and previous bundle backup.

The expanded palette adds six presets and a custom opaque color. `make verify`,
the unsigned build and signed Design QA passed. Live interaction verified hex
entry, cancel, apply and restoration after choosing a preset. See the
[custom color verification record](tasks/global-accent-color.md#expanded-presets-and-custom-colors--2026-11-21).
The updated Developer ID signed Debug 0.8.2 (31) was installed and launched from
Applications, and the running Finder extension mapped the replacement executable.

## File drawer settings — 2026-11-21

The worktree based on `d16477c` passed offline verification, unsigned Release
compilation and the signed drawer suite on arm64 macOS 27.2.1. The fixture
verified both adaptive defaults, grant status through save and revocation, and
opening and refocusing from settings. See the [drawer settings record](tasks/2026-11-20-file-drawer.md#drawer-settings-controls--2026-11-21).

## File drawer refinements — 2026-11-20

The separated root access and location memory iteration passed 429 Swift tests, unsigned Release compilation, and signed drawer acceptance in `build/native-checks.noindex/run.pc1s5fhs/`. The fixture inspected the independent pickers and verified the settings switch, both opening modes and fallback after a folder replacement. The signed Debug host launched from Applications. The [drawer record](tasks/2026-11-20-file-drawer.md) includes the installation and backup.

The Open With and dimension-settings iteration passed 429 Swift tests, unsigned Release compilation, and signed `file-drawer` and `open-with` native suites. The drawer fixture verified actual settings edits, persisted window geometry, default activation location and app picker navigation. The sandboxed receiver verified file/folder handoff and rejection of stale selections and replaced apps. Developer ID signed Debug 0.8.2 (31) was installed and launched from Applications. The [drawer task record](tasks/2026-11-20-file-drawer.md) lists the two reports, screenshot and previous bundle backup.

The selection-actions iteration passed `make verify` (428 Swift tests), the unsigned Release build and the signed drawer fixture in `build/native-checks.noindex/run.4v_hx56k/`. The fixture exercised the dedicated breadcrumb row, collapsible sidebar, native all-locations menu, four-arrow file navigation, and a selection-bound action palette. The built Debug host and Finder extension matched their installed copies, and FileMint launched from Applications. The [drawer record](tasks/2026-11-20-file-drawer.md) includes captures, the backup and a transient AppKit layout diagnostic.

The subsequent places and inline-editing iteration passed 428 Swift tests, the unsigned Release build and the signed native drawer fixture in `build/native-checks.noindex/run.i8puendw/report.json`. The captured sidebar showed twelve default destinations and a custom folder. The fixture exercised exact-folder picker cancellation, saved access and parent navigation, location search, window shortcuts, inline rename/collision/replacement handling and centered fixed height. Wide and compact captures are beside the report. The verified Developer ID signed Debug app and extension were installed in `/Applications/FileMint.app`, and the host launched from that path. The [drawer task record](tasks/2026-11-20-file-drawer.md) includes the previous bundle backup and remaining physical-display and protected-folder boundaries.

On arm64 macOS 27.2.1, the working tree based on `53be850` passed `make verify`, the unsigned Release build and the signed drawer fixture in `build/native-checks.noindex/run.vjo62sko/report.json`. The fixture exercised unpinned draft creation and rename, root grant changes, file search, view and sort switching, and animation interruption. Physical multi-display refresh and protected-directory consent remain live acceptance boundaries. The [drawer task record](tasks/2026-11-20-file-drawer.md) records the fixture scope, earlier failure and local search measurement.

## Project review corrections — 2026-11-18

On arm64 macOS 27.2.1 with Xcode 27.2, the working tree based on `729ea04`
passed offline verification, an unsigned Release build and 12 native QA
suites. A temporary APFS source volume exercised a real cross-volume move
and restart after publication. Both preserved the original name and inode
in that volume's Trash, including data appended through a pre-existing open
descriptor. The destination retained the copied bytes. The signed installed
Finder handoff, system consent persistence, installed Sparkle replacement
and remote publication remain separate checks. See the
[task and verification record](tasks/2026-11-18-project-review.md).

## Installed Debug cross-feature acceptance — 2026-11-13

Clean source `d8e20c7b6b967d400284eca706950e9b56767347` was built as
Developer ID signed Debug 0.8.2 (31) and installed on arm64 macOS 27.2.1.
Offline verification and all 15 isolated native suites passed. Installed Finder
creation, image conversion, rename/undo, move and VS Code handoff also passed
with synthetic files. The user subsequently reported that manual Calculate and
the shortcut work. Computer Use nevertheless encountered two File Info crashes
while inspecting accessibility after Calculate, and its Finder hidden-files menu
selections produced no observed toggle. Live update success and several system
boundaries remain unverified. See the
[acceptance record](tasks/2026-11-13-debug-acceptance.md) for reproduction,
evidence and limits.

## FileMint 0.8.2 release — 2026-11-10

Source `e2884d8a64ccf39211412a19b1fd732d26bbd06c` / `v0.8.2`, build 31.
The Swift 6.1 CI repair passed both hosted macOS environments. The signed
Release build, Apple notarization and tickets, two archives and feeds, exact
draft validation, Pages deployment, and official tap CI all passed. GitHub
confirmed Latest at 11:15:22 Asia/Shanghai. See the
[release evidence](tasks/release-0.8.2.md#evidence) for the manifest and run IDs.
This standard release did not repeat installed-update or Homebrew lifecycle
acceptance on a Mac.

## Finder hidden-file display — 2026-11-10

The production Quartz sender toggled the real Finder display in both directions
using a diagnostic process with existing keystroke permission. Dot-prefixed and
BSD-hidden fixtures appeared and disappeared together, with matching identity,
flags and content before and after. The initial display was restored. Core,
signed fixture, unsigned build and website checks passed. Signed Debug 0.8.1 (30)
then launched with one enabled Finder extension from the installed bundle.
On macOS 27.2.1, the existing permission worked after relaunch. The user
confirmed that the installed Finder menu toggled hidden files. First consent
with the updated prompt still needs an installed check. See the
[live check](tasks/2026-11-10-finder-hidden-files-toggle.md#live-finder-delivery)
and [relaunch evidence](tasks/2026-11-10-finder-hidden-files-toggle.md#existing-keystroke-grant-after-relaunch).

## File access settings guidance — 2026-11-10

The signed design fixture showed the Finder extension setup in General and
the directory grant list in File Access in Chinese and English, with the old
Full Disk Access guidance removed. Bilingual folder-access search, offline
checks, unsigned compilation and the site build passed. The November 10 Debug
installation includes this cleanup. See the
[verification record](tasks/2026-11-09-file-access-authorization.md#full-disk-access-guidance-removal).

## Directory access management — 2026-11-09

On arm64 macOS 27.2, a Developer ID signed sandbox fixture exercised actual
reads and exclusive writes with and without a saved home grant and with Full
Disk Access off and on. Both probe directories required the saved grant in
these four cases. A custom directory grant also survived relaunch and stopped
working after removal. The out-of-menu sibling stayed excluded, and the QA
permission was removed from System Settings. See the
[matrix and revocation evidence](tasks/2026-11-09-file-access-authorization.md#directory-access-management-and-signed-matrix).

The signed Debug app was subsequently installed for user testing. The live
app opened File Access and Finder reloaded the one enabled extension from the
installed bundle. See the
[local installation record](tasks/2026-11-09-file-access-authorization.md#installed-debug-for-user-acceptance).

## Sparkle bookmark restoration — 2026-11-09

Signed sandbox builds 1 and 2 of the isolated UpgradeQA app established an
exact-file and a parent read grant before a real loopback Sparkle replacement.
Build 2 relaunched at the same path with identical stored bookmark bytes. The
production copy controller restored both grants through direct QA tickets and
copied exact text from the original file and the parent's nested descendant.
The upgraded QA Finder extension loaded. Automated Finder menu delivery was
blocked by window switching. See the
[Sparkle record](tasks/2026-11-09-file-access-authorization.md#sparkle-authorization-verification).

## Shared file authorization — 2026-11-09

The signed fixture observed the localized authorization button and target message,
verified nested folder bookmark reuse, and rejected a missing folder before the
picker. Offline verification and the final unsigned build passed. The signed
Debug replacement started from Applications. Native batch-rename and resource
fixtures stopped at window focus. In a separate installed run, FileMint quit and
reopened with a new PID. The real Finder menu copied exact fixture text from a
Downloads descendant without a picker, then showed an authorization panel with
an 授权 button for an ungranted Documents file. Cancelling preserved the
clipboard count. See the [task evidence](tasks/2026-11-09-file-access-authorization.md#decisions-and-evidence).

The final cross-tool authorization audit passed the six affected signed suites,
including batch rename and resource tools. A subsequent same-identity Debug
replacement preserved the signed entitlements and captured authorization digests.
After relaunch, Finder reused the existing Downloads grant to copy exact text
from a nested fixture without a picker. See the
[replacement evidence](tasks/2026-11-09-file-access-authorization.md#installed-replacement-evidence).

## Copy file contents with saved folder access — 2026-11-09

On `5c334ee` plus the local fix, the restricted file-only read, full offline
verification, unsigned app/extension compilation and signed `file-info` fixture
passed. The fixture restored a saved ancestor bookmark for a nested TypeScript
file and rejected a bookmark targeting a different directory. The signed Debug
app replaced the previous installation after backup and started successfully.
Installed Finder callbacks and existing external grants remain open for live
acceptance. See the [task evidence](tasks/2026-10-21-copy-file-contents.md#saved-folder-access--2026-11-09).

## Installed local Debug — 2026-10-31

At the user's explicit request, the feedback worktree was built as Debug with
`ENABLE_DEBUG_DYLIB=NO`, `DEBUG` and `-Onone`, then signed with the existing
Developer ID and production sandbox entitlements. The source, staged and installed
bundles passed verification. Version remains 0.8.1 (30), arm64, minimum macOS 13.0.
The old installed app was quit normally and backed up as a CRC-checked ZIP before
replacement; source and installed main/Finder executable hashes match.

The running app and default filemint URL handler resolve to
`/Applications/FileMint.app`. The installed UI shows separate Extensions entries,
script management and a leading-aligned Template Content picker; its test sheet
was cancelled. One enabled Finder plugin is registered inside that installed app;
this is not full Finder callback acceptance. User data was not changed by the
installer. No publication was performed.

Evidence: `build/local-debug-install.noindex/run.SWUw8Y/installation.json` and the
[task record](tasks/2026-10-29-shortcuts-and-launchers.md#2026-10-31-本地-debug-构建与安装).

## Launcher generator and script management — 2026-10-31

On `c36fa36` plus the uncommitted feedback changes, final offline `make verify`
and unsigned Release compilation passed on arm64 macOS 27.2 / Xcode 27.1.
The main and embedded Finder executables exist. Final design-ui report
`run.bc07jt9r` passed 12 bilingual content-picker alignment layouts, separate
Extensions pages, managed same-file repeated saves, full request preservation,
private-index reload, external-change protection, list-only removal and a real
Trash transaction followed by exact-byte restoration of its unique synthetic file.

The isolated sandbox product fixture `run.MAO4Rc` observed save-panel export,
automatic Raycast Search Script Commands handoff, list restoration after normal
quit/relaunch, editing the same script without another picker, adding an existing
script without duplication and cancelling deletion. These retained observations
belong to that immutable source snapshot; the task records the later source
comparison. They do not prove sandbox Trash commit or Raycast directory import.

The first design run's `/private/tmp` alias comparison and a later new Trash
check's query-before-create failure are retained with their corrected checks.
The complete quick-search suite failed its first hotkey-registration assertion;
a separate Carbon diagnostic returned -9878 for the occupied suggested key.
This remains environment-blocked. No user shortcut setting was changed.
Older-system, IME, VoiceOver and first-user research gaps remain open.

Details and evidence: [launcher feedback task](tasks/2026-10-29-shortcuts-and-launchers.md#2026-10-31-生成器与启动器管理反馈),
`build/launcher-settings-feedback.noindex/2026-10-31/verification-report.json`.
No commit, push, installation or publication was performed.

## Acceptance runner build reuse — 2026-10-31

On `6e936ee` plus the uncommitted workflow optimization, offline `make verify`
passed, including 35 runner regressions. Three Developer ID signed QA kinds
(file-tools-settings, resource-tools and design-ui) passed their affected modes
both freshly and by reuse. Build identities stayed fixed on reuse, while runtime
roots and report/log paths changed. Current per-kind input comparison retains the
unchanged icon/resource passes; final design/update-summary passes are bound to
`run.7r0z8mk2` and `run.8zhge10d`.

Both final design modes passed in 54.528 seconds with a fresh build and 22.003
seconds with a reused build on this arm64 macOS 27.2 / Xcode 27.1 host. This is a
single local measurement. Checks still execute and validate exit codes/markers.
Documentation changed during `run.n02jma99` without invalidating its unrelated
passing results. Initial long-path creation-width failures remain recorded;
this workflow change does not claim that product boundary passed.

Evidence and scope: [native QA follow-up](tasks/native-qa-automation.md#2026-10-31-acceptance-efficiency-verification)
and `build/acceptance-efficiency-verification.noindex/2026-10-31/verification-report.json`.
No production installation, publication or remote Actions inspection occurred.

## Launcher feature availability correction — 2026-10-31

At `6a36217` plus this uncommitted correction, restore the application, Finder
extension and Core package minimum to macOS 13.0. Only Shortcuts & Launchers
requires 13.3. On arm64 macOS 27.2 / Xcode 27.1, `make verify` and unsigned Release
compilation passed. Both app executables have Mach-O and plist minima of 13.0;
both extracted Intent availability annotations remain 13.3. The isolated product
fixture `run.HpTsJr` also builds with that split. Homebrew stays declarative at
Ventura, without an additional feature-driven installer gate.

`run.vjcrhi1_` design-ui passed with injected 13.0/13.2/13.3 versions: English and
Chinese native accessibility trees show disabled/enabled setup controls and the
requirement notice; direct requests are rejected before operation reservation or
catalog access. Ordinary shortcut settings remain enabled. This is current-host
simulation, not evidence from a Mac running 13.x.

That run's extra quick-search regression failed its Escape/query restoration
assertion. A separate unchanged-source diagnostic `run.ej9xrruc` passed all
quick-search checks; the first failure is retained and its cause remains
undetermined. No Quick Search implementation was changed for that result.

Evidence: `build/launcher-integration-verification.noindex/2026-10-31-system-requirements/verification-report.json`
and the [task correction](tasks/2026-10-29-shortcuts-and-launchers.md#2026-10-31-最低系统范围纠正).
Actual macOS 13.0/13.3 runtime remains unavailable. Full launcher experience and
publication gates remain open; no commit, production installation or publication occurred.
The older entries below retain their original build minima and observations.

## Shortcuts and launchers product — covered local checks, 2026-10-31

Resumed the explicitly paused task in the primary checkout at `f4eaa61` plus the
uncommitted integration work. Production App/SharedUI/Core sources are identical
across yesterday's final `run.GprAyE` and today's final `run.y5O1nO`; frozen
manifests differ only in the product QA fixture. Earlier real Raycast/daily-workflow
results retain their original build attribution.

Passed on arm64 macOS 27.2 / Xcode 27.1: final offline verification (402 Core tests,
23 image tests, public Harness 5/5 and script/subprocess checks), unsigned main-app
and Finder compilation, arm64/minimum-13.3 artifact metadata and production Intents
metadata. Five affected native suites passed across two rounds: template-workflow
in `run.vn5g3lgk` before that round correctly stopped for changed source, then
creation-opening, design-ui, favorite-model and quick-search together in
`run.9g1vqbzn`. This is not one new fourteen-suite pass.

Real Shortcuts in `run.B5nrJA` created an independent 32,025-byte Word document
identical to the bundled original. Manual draft name/body and native undo/redo
survived a rejected second request. Replacing the admitted directory object
blocked publication without changing either original or replacement; cancelling
reselection preserved the draft, and explicit reselection plus a second Create
produced the correct Markdown while preserving the Office original.

`run.h4wOH4` again received a real upstream text variable and created its exact
72 UTF-8 bytes after settings closed. Tab focus traversed the draft controls.
A separate test entered actual Shortcuts fullscreen through its menu, opened a
visible/key/active draft, typed a name, cancelled without writing and restored the
ordinary window. Final `run.y5O1nO` passed 12 native mappings plus 3 active missing
fields, 5 generator validation cases, and saved language/appearance changes used
by real native drafts. Pending workers were zero and normal exit was confirmed.

Fixed only QA defects: transparent PNG copy now composites source-over onto an
opaque background, and fixture language/appearance controls now save through the
production paths. Six native content-view exports were visually checked; five
main assets also passed sampled opacity checks. These exports are not continuous
screen recordings or proof of every minimum-size/display combination.

Full acceptance remains incomplete. macOS 13.3 runtime and the user-deferred
three-person onboarding/understanding study remain pending. Actual IME and
VoiceOver feedback could not be observed reliably through CUA despite explicit
temporary-setting authorization; VoiceOver was restored from on to its original
off state, its utility exited, and input-method lists/shortcuts were unchanged.
One name anomaly after input-source key probes did not recur through explicit Run
and a subsequent Command-R; marked-text handoff still needs controlled observation.
The system recording component could not launch, so no continuous bilingual video
is claimed. An additional Chrome custom-scheme recheck was rejected by the browser
protocol policy, without a workaround. Remaining matrix gaps are explicit in the
[current task](tasks/2026-10-29-shortcuts-and-launchers.md#2026-10-31-本机技术复核与剩余边界).

Local evidence: `build/launcher-integration-verification.noindex/2026-10-31/`, with
`acceptance-report.json` explicitly setting `fullAcceptanceComplete=false`.
No commit, push, release, tap publication or remote Actions inspection occurred.

## Shortcuts and launchers product — paused handoff, 2026-10-30

The user requested a pause before leaving work and will resume acceptance tomorrow.
The primary checkout remains uncommitted at `f4eaa61` plus the integration changes;
no push, release or tap publication occurred. Product code now includes native
Intents, shared typed admission/parser/writer, settings/generator/preview and
Raycast export. This is no longer a P0-only implementation.

On arm64 macOS 27.2 / Xcode 27.1 / Shortcuts 10.0 / Raycast 2.10.1.0, actual product
fixture `run.GprAyE` completed three differently named notes through each real
tool, including a genuinely exited/cold launch for each. Only a name was entered;
saved folder access, template and content were reused. Six files matched their
expected Markdown bytes. A two-action Shortcuts workflow passed its upstream
Text variable without another filename/body entry; the saved bytes preserved
spaces, LF, Chinese, emoji and literal tokens. Switching retained native text to
Empty Content produced a zero-byte file while preserving the original. Cancelling
replacement preserved the original and draft. Word plus external text was
correctly rejected; normal Office creation remains pending.

Earlier product snapshots separately passed temporary native folder access after
Intent return, search refocus/query preservation, real busy/modal rejection,
cancellation without late presentation, generator preview/configuration/focus
restoration, nonmodal export guidance, actual Raycast discovery and existing-draft
preservation. These observations retain their own run IDs in the task record.

The last full offline run passed 402 Core tests, 23 image tests, the public harness
and scripts. All 14 automatic native suites have passing evidence across reviewed
runs: 11 in `run.2dz2ayyy`, favorite-model/hotkey in `run.f7fub847`, and the original
strict quick-search checks in unlocked `run.0p1ss_qv`. Hotkey tests required a normal
temporary exit of the installed FileMint, which was subsequently restored with
its preferences unchanged. Locked-desktop focus failures are not product failures;
unconfirmed activation/fixture changes were reverted. Actual Homebrew parsing,
style and the version-only minimum gate passed six simulated version boundaries.
Simulation and a 13.3 deployment target do not prove macOS 13.3 runtime.

Two final QA-only corrections remain unbuilt: normalize the mapping fixture's
`/private/tmp` expectation to Foundation's `/tmp`, and render screenshots over the
actual window background. The prior mapping aggregate false and transparent PNG
are not passing evidence. Rebuild the product fixture and current unsigned app
before final sign-off. Remaining native interaction/appearance boundaries and
media are listed in the [current handoff](tasks/2026-10-29-shortcuts-and-launchers.md#handoff).
macOS 13.3 runtime remains blocked; three novice-user onboarding/first-glance tests
are explicitly deferred by the user, not passed. The QA app was closed normally.
Local evidence is under `build/launcher-integration-verification.noindex/2026-10-30/`,
especially `product-created-files-run.GprAyE.json`, `product-daily-*.jsonl`,
`product-pause-run.GprAyE.jsonl` and `product-make-verify-final.log`.

## Shortcuts and launchers P0 — current-host boundary checks, 2026-10-30

After manual unlock, final Developer ID sandbox build `run.JCKtYr` passed the
available P0 boundaries on arm64 macOS 27.2 / Xcode 27.1 / Shortcuts 10.0 /
Raycast 2.10.1.0. A public Apple-event activation marker separates an explicit
Finder cold launch from an Intent background host launch; the ordinary window
now appears before any observation-tool reopen. Cold draft/search/URL calls do
not open it. Native outcomes were coupled to visible, key, text-focused windows.

The same build passed selected-directory identity, post-return sentinel creation
and cleanup, picker cancellation, scope release, edited-draft preservation and
search shown/refocus/busy. Real Shortcuts cancellation produced no later outcome
over 118.893 seconds. All 30 URL cases arrived once with only the same four
upstream normalization classes. Real Raycast cold/repeat calls preserved Chinese,
reserved characters and existing edits. The final probe source snapshot and
actual sandbox entitlements were verified, `make verify` passed, and QA quit
normally. Source baseline remains `f4eaa61` plus the snapshot-bound probe changes.

This closes the current-host P0 startup failure. It does not establish macOS 13.3
runtime, a latency distribution, real IME/Spaces/fullscreen/multidisplay product
behavior, product integration or first-user acceptance. Core P1 subsequently
added typed request/parser/admission rules with 15 focused scenarios and real
file preservation checks; native product adapters and P3/P4 remain in progress.
See the [current task](tasks/2026-10-29-shortcuts-and-launchers.md#2026-10-30-解锁后的-p0-收敛与-p1)
and its `acceptance-report.json`, `p0-final-*.jsonl`, `make-verify-final.log`
and `p1-core-tests.log` evidence under
`build/launcher-integration-verification.noindex/2026-10-30/`.

## Shortcuts and launchers P0 — partial before unlock, 2026-10-30

Primary `f4eaa61` plus isolated probe changes was exercised on arm64 macOS 27.2 /
Xcode 27.1 and Shortcuts 10.0. `run.UoD2Ah` reproduced a blocked legacy foreground
continuation: no search outcome after 34.377 seconds, then explicit cancellation.
`run.zujClS` uses ForegroundContinuableIntent with `openAppWhenRun=false` and native
AppKit presentation. Real cold search, warm refocus, modal busy, delayed-request
cancellation, multiline Chinese/special-character delivery and edited-draft
preservation passed. Request-to-interactive search was 0.231 seconds; this is not
end-to-end caller latency. No ordinary control window opened in that Intent run.

The original selected directory identity independently matched on the host and
in the sandbox (device/inode). An explicit sentinel was created and removed after
the Intent returned, the fixture directory stayed empty, and draft cancellation
released its scope. These close the earlier source-directory identity gap for this
run, not for production code that has not been implemented.

Ordinary cold launch still failed: an actual Finder double-click left the fixture
waiting for activation, and only an observation-tool reopen displayed controls.
The latest signed build `run.UrOuCN` adds public untitled-open callback observations;
its runtime check was blocked when the Mac locked and Computer Use required a
manual unlock. The full offline `make verify` passed (381 Core / 23 image tests,
public Harness 5/5 and script/subprocess checks) before that final logging-only
addition. Native selection reports the manual launcher boundary as blocked.
Production minimum remains 13.0; the candidate API floor of 13.3 is not runtime
evidence for macOS 13.3. P0 and product/experience acceptance remain incomplete.
See the [current task](tasks/2026-10-29-shortcuts-and-launchers.md#2026-10-30-恢复验收仍未整体通过)
for source/build identities and evidence under
`build/launcher-integration-verification.noindex/2026-10-30/`.

## Shortcuts and launchers P0 — partial, 2026-10-29

Primary `acd6ca7` plus uncommitted isolated QA infrastructure was exercised on
arm64 macOS 27.2 / Xcode 27.1, Shortcuts 10.0 and Raycast 2.10.1.0. The Developer
ID signed sandbox fixture uses its own bundle ID, URL scheme and container;
the production app and preferences were not replaced. AppKit and GURL each
delivered all 30 synthetic URL cases, with the same four upstream normalization
differences. Invalid UTF-8, unknown/duplicate fields and over-limit data still
arrived, so production parsing must validate the received representation.

Real Raycast import/invocation preserved Chinese and URL-reserved characters;
repeat invocation preserved an edited draft. Real Shortcuts discovered and ran
the probe actions. A directory scope remained usable after Intent completion:
explicit unique sentinel creation/removal passed and the isolated directory
remained empty; cancellation released scope. The selected source directory's
identity still needs independent device/inode comparison, so an empty directory
before/after is not proof that IntentFile preserved its original location.
Stopping delayed admission prevented
a late draft. Search returned shown/alreadyVisible/busy with input preservation
and actual modal rejection. These are prototype/system-boundary results, not
production feature acceptance.

P0 is still in progress. External-session ownership fixed late-reopen focus in
the modern-API probe, but ordinary cold startup and the original macOS 13
foreground entry still have failed observations. A single macOS 13.3 continuation
candidate compiled and eventually returned, with unexplained long foreground
waits; it is not accepted as the final experience. The production minimum remains
13.0; the proposed increase to 26 was withdrawn. Xcode's extra
unsigned staging registration caused a separate cold-launch team-ID error; only
the QA staging entries were removed and its builder now unregisters staging and
registers the stable signed path. The user has moved Alfred adaptation to phase
two and asked to defer further interactive testing/acceptance until 2026-10-30.
No production integration feature has been implemented yet. First-user onboarding, single-input daily
use, first-glance comprehension and final promotional assets remain unverified.
See the [task](tasks/2026-10-29-shortcuts-and-launchers.md#p0-实施观察尚未整体通过)
for build run IDs and the locally exported evidence.

## Website build and deployment — October 2026

- [Bilingual redesign](https://github.com/FileMintApp/FileMint/blob/46882c07d1eee100cb6c200a89e72201c78a36c8/docs/tasks/2026-10-13-website-redesign.md):
  both languages deployed from `28db029`; the built homepages did not embed a release version.
- [Automatic deployment](https://github.com/FileMintApp/FileMint/blob/46882c07d1eee100cb6c200a89e72201c78a36c8/docs/tasks/2026-10-20-website-auto-deployment.md):
  the successful push build for `924b40f` triggered deployment and both homepages were checked.
- [Node 26 rollout](https://github.com/FileMintApp/FileMint/blob/46882c07d1eee100cb6c200a89e72201c78a36c8/docs/tasks/2026-10-29-website-node26.md):
  source CI, Pages build and deployment for `2a8831b` used Node 26.12.1.
- [Independent website deployment](https://github.com/FileMintApp/FileMint/blob/46882c07d1eee100cb6c200a89e72201c78a36c8/docs/tasks/2026-10-30-website-deployment-independence.md):
  the exact successful artifact for `4d512ce` deployed despite newer app source;
  both live homepages displayed the localized Quick Search capture.

These links preserve the run IDs and limits observed at the time.
The maintained procedure is [Website-only updates](DISTRIBUTION.md#website-only-updates).

## Hide and unhide selected items — 2026-10-29

Primary `a49a75a` plus the uncommitted selection-scoped implementation passed
`make verify` (381 Core, 23 image tests), unsigned App/Finder Release compilation,
and the final signed sandbox `file-visibility` check in
`build/native-checks.noindex/run.4wnlxkab/report.json` on arm64 macOS 27.2 /
Xcode 27.1 / Swift 6.4. The fixture uses the production coordinator and private
single-use tickets to hide/unhide captured files/folders and legacy FinderInfo
invisibility, preserving later selections, bytes, descendants and saved settings.
Core/subprocess checks cover explicit state-driven labels, other flags/FinderInfo
fields, dot-name rejection, replacement, revocation, partial counts, metadata-only
capture and denied-write preservation. Existing UI/icon fixture checks also passed.
Bilingual guide/privacy changes passed the local site tests/build.

The installed app and live website were not replaced. Actual Finder callbacks,
external-folder grants across relaunch and older-macOS runtime remain not run.
See the [task/evidence](tasks/2026-10-29-finder-hidden-items.md#verification).

## Initial Finder display permission repair — superseded 2026-10-29

Primary `a49a75a` plus this uncommitted repair passed `make verify` (370 Core,
23 image tests), unsigned App/Finder Release compilation and the fresh signed
`design-ui` fixture `run.6T2rFM` on arm64 macOS 27.2 / Xcode 27.1 / Swift 6.4.
Injected checks cover permission request/explicit retry, bounded Finder activation,
revocation, cancellation, focus loss, event flags and overlapping clicks. Native
accessibility assertions and inspected bilingual view-cache captures confirm one
status row and a conditional Accessibility settings button. The fixture does not
prove sandboxed event posting, real system consent or actual Finder visibility.
The user subsequently clarified the requirement as hiding/unhiding selected
files/folders. This global-toggle interface and its permission code were removed;
these observations do not validate the replacement. The installed app was not
replaced. See the [current task](tasks/2026-10-29-finder-hidden-items.md#verification).

## Silent file-content copy success — 2026-10-29

Primary `2a8831b` plus the uncommitted feedback change passed `make verify`
(370 Core, 23 image tests), unsigned App/Finder Release compilation and the fresh
signed `file-info` native fixture `run.p1WKjx` on arm64 macOS 27.2 / Xcode 27.1 /
Swift 6.4. Successful text/RTF copies have no feedback panel; delayed progress
cannot appear after completion, visible progress closes immediately on success,
failures remain dismissible and cancellation waits for cleanup without a result
prompt. Existing clipboard, source-preservation and RTF receiver checks passed.
Installed Finder and older-macOS runtime were not re-tested; the installed app
was not replaced. See the [follow-up evidence](tasks/2026-10-21-copy-file-contents.md#silent-success-feedback).

## FileMint 0.8.1 release — 2026-10-29

Source `052e35cb25efa61236083189f0769f4f9976de16` / `v0.8.1`, build 30,
includes the user-accepted creation and navigation fixes. The canonical local
release and publication commands passed: offline tests, Release compilation,
Developer ID signing, accepted Apple notarization/stapling, both archives/feeds,
exact source and candidate CI, website build/deployment and Homebrew tap CI.
Latest became public at 14:13:40 Asia/Shanghai; bilingual live guides include the
new search and file-content actions. See the [release evidence](tasks/release-0.8.1.md#evidence).
This standard release did not repeat installed-update, older-macOS or Homebrew
native lifecycle acceptance.

## Debug acceptance corrections — 2026-10-29

Primary `34372a3ab617` plus the uncommitted fixes passed offline verification,
unsigned Release compilation, creation workflow/opening checks and the final
design-ui/quick-search native suites on arm64 macOS 27.2. Tests cover direct
creation drafts, exact clipboard bytes, compact image/text/Office panel sizing,
and rapid sidebar key navigation with scroll/selection assertions.

The signed Debug 0.8.0/build 29 was installed after backing up the previous app.
CUA observed the installed New File action opening the creation panel directly,
then cancellation returning to settings. The user accepted all three reported
corrections, including keyboard smoothness, on 2026-10-29. External-folder
permission persistence and older macOS versions were not separately re-tested. See the
[task and evidence](tasks/2026-10-29-debug-acceptance-fixes.md#evidence).

## Quick Search redesign — 2026-10-29

On primary `1f9a031` plus the uncommitted redesign, arm64 macOS 27.2 /
Xcode 27.1 / Swift 6.4 passed `make verify` (370 Core, 23 Images), unsigned
App/Finder compilation, and the fresh `quick-search` native fixture
`build/native-checks.noindex/run.qm9zn8nu/report.json`.

The native checks now observe natural key-window/input focus instead of repairing
it in the test helper. They cover initial/repeated opening, immediate scope and
query edits followed by Return, hardware-style arrow modifiers, Escape reset,
and the existing IME/stale-result/modal/draft/favorite-session guards. User preview
feedback led to visible category shortcuts, full footer action labels and focus
after actual input mounting with panel ownership checks.

Live CUA checks observed Chinese/light and English/dark layouts, template browsing
and empty states. The final preview confirmed initial Down, mouse-category then
Down, Command-5 and Escape, with complete action text. Minimum-size live rendering,
older systems, actual IME candidate windows, non-US layouts and multiple displays
remain unverified. No production preferences or installed application changed.
See the [task and evidence](tasks/2026-10-29-quick-search-redesign.md#evidence).

The subsequent dismissal/restoration follow-up passed the same offline suite and
unsigned build, plus `quick-search` and `favorite-model` in
`build/native-checks.noindex/run.xxu5mbhq/report.json`. Native checks cover memory-only
query/scope/selection restoration, select-all replacement, successful reset,
global-shortcut callback toggling, outside-click delivery, modal cancellation,
menu/marked-text protection and asynchronous operation ownership across new and
reused windows. A real CUA relink picker cancellation exposed a focus handoff gap;
the final build returned to the original search with its query/category preserved.
The final template-list capture confirmed a fixed 12-point gap above the footer.
Real IME candidates and Space/fullscreen/multi-display behavior remain unverified;
simulated notifications are not evidence for those boundaries. See the task's
[follow-up evidence](tasks/2026-10-29-quick-search-redesign.md#退出恢复与底部留白验收).

## Full-review corrections — 2026-10-23

On primary `30c9267` plus the uncommitted corrections, arm64 macOS 27.2 /
Xcode 27.1 / Swift 6.4 passed `make verify` (363 Core, 23 Images) and unsigned
Release App/Finder compilation. New production-path regressions cover large
square-image OCR, exact large-template expansion and deployment identity changes
during download; deployment APIs are offline adapters.

Fresh signed native fixtures passed batch rename, template workflow, creation
opening, update scheduling, Open with App and file information. A resource panel
held the queue while the fixture clock advanced 61 seconds: accepted requests
remained FIFO, expired inbound tickets and replay stayed rejected, and busy
ownership remained active. The initial design fixture failed to compile because
its new assertion helper was in the wrong local scope; after fixing it, a fresh
design fixture passed folder/menu-bar/update setting rollback and preservation of
an already-running automatic update check when persistence fails.

No installed app or production preferences were changed. These checks do not
establish installed Finder callbacks, external-folder grants across restarts,
provider volumes, older macOS or online deployment. See the
[task and exact reports](tasks/2026-10-23-review-corrections.md#evidence).

## Copy file contents review corrections — 2026-10-22

On primary `1047205` plus the corrections, arm64 macOS 27.2 / Xcode 27.1 /
Swift 6.4 passed `make verify` (Core 361, Images 22), unsigned App/Finder
compilation and the fresh signed `file-info` fixture `run.LSferH`. Core now
independently extracts a fail-closed RTF subset; publication requires exact
UTF-8 agreement with native import while keeping original RTF bytes.
Native rich/plain receivers preserve Chinese, emoji, decomposed text, U+2028
and leading U+FEFF. Unsupported/malformed RTF leaves the previous clipboard and
source bytes unchanged. The explicit group stack accepts 128 levels and rejects
129 without recursive stack exhaustion.

Initial validation caught an unavailable decoding API, recursive-parser stack
exhaustion and native pasteboard BOM consumption; all were fixed before these
final passes. These checks do not establish installed Finder delivery, external
folder authorization, arbitrary third-party editor behavior, provider volumes or
older macOS runtime. See the [correction evidence](tasks/2026-10-21-copy-file-contents.md#correction-verification).

## Copy file contents — 2026-10-21

On primary `1475da6` plus the uncommitted implementation, arm64 macOS 27.2 /
Xcode 27.1 / Swift 6.4 passed `make verify` (Core 357, Images 22), unsigned
App/Finder compilation and the affected file-info/content-copy, file-tools-settings,
update-scheduling and open-with native fixtures. RTF admission followed exact
original-byte/plain-text assertions and actual rich/plain NSTextView paste with
font, color and paragraph checks on an isolated named pasteboard. The production
reader/controller path then passed with RTF enabled. Source/clipboard changes,
revoked policy, cancellation cleanup and rejected busy tickets preserve the
clipboard before publication; source bytes and preferences remain unchanged.

The additional batch-rename fixture initially timed out on its existing
Return-to-cancel sheet check; an unchanged standalone fresh-fixture recheck passed
155 assertions. The initial timeout cause remains unconfirmed. All changed native
builders compile, including the interactive move fixture (build only). This run
does not establish installed Finder callbacks, external-folder picker persistence,
provider-volume behavior, every third-party paste target or older-macOS runtime.
No production installation, commit, push or release was performed.
See the [task and exact reports](tasks/2026-10-21-copy-file-contents.md#evidence).

## Update summaries and online help — 2026-10-20

On primary `164bb0c` plus the recorded uncommitted implementation, arm64 macOS
27.2 / Xcode 27.1 passed `make verify` (Core 348, Images 22), unsigned Release
App/Finder compilation and the focused `update-summary` native suite. The fresh
signed design fixture uses simulated release metadata and isolated preferences;
Chinese/light and English/dark minimum-size renders cover available and missing
summaries. Native interaction confirmed sidebar navigation, language-dependent
guide URLs and complete summary text in the accessibility tree. Clicking the
Chinese guide link opened the official guide in Chrome.

The production metadata client read public 0.8.0, selected ZIP and rejected an
equal-version offer; old-format notes correctly use the summary fallback. Both
guide URLs returned matching-language HTTP 200 pages. The initial implementation
run performed no installation, version bump, public Release edit or publication.
This does not establish installed upgrades, Finder delivery, older-macOS runtime or a full VoiceOver
session. See the [task and evidence](tasks/update-summary-and-help.md).

The user subsequently requested a Debug installation for visual review and closed
their active rename preview themselves. Debug 0.8.0 (29), built with a direct
executable and signed by the original Developer ID team, was atomically installed
after normal quit, with a verified old-bundle backup. All 167 installed bundle
entries match the signed source, bundle checks pass, shared preferences remain
unchanged, and fresh main/extension processes run from `/Applications` with one
enabled extension registration. The installed About and Help menu expose the new
guide. A separate simulated-summary QA window was opened for visual review because
the public latest version is also 0.8.0. The user then confirmed “我看过了，效果没问题”
and requested ordinary commit/push without publication. Record the installed help
and simulated-summary presentation as user-accepted; no Sparkle upgrade,
publication or broader Finder/runtime coverage is inferred.

## File information menu and footer follow-up — 2026-10-19

Primary `ba4fd66` plus the uncommitted follow-up passed `make verify` (Core 337,
Images 22), unsigned App/Finder compilation and the isolated `file-info` native
fixture on arm64 macOS 27.2 / Xcode 27.1. Real fixtures cover ordinary files and
hidden directory/package/link/alias/FIFO/missing targets in both menu placements;
the restricted child sandbox confirms menu eligibility without content or directory
reads. Minimum-size Chinese/light and English/dark renders show Close beside the
calculation action at the right edge. The main app retains its independent
pre-authorization switch/scope check. That implementation run did not install the
follow-up. The user subsequently requested Debug installation: the direct Debug
0.7.0 (28) payload was signed with the existing Developer ID team, backed up and
atomically installed. Installed bytes/signatures and unchanged preferences passed;
fresh main/extension processes run from `/Applications` with one enabled extension
registration. After testing this Debug build, the user again confirmed the file
information/checksum flow had no problems and requested commit/push. Record this
follow-up's basic installed flow as user-accepted; broader resource combinations,
external authorization and compatibility checks are not inferred. Earlier installed
user acceptance below applies to the previous behavior only.
See the [follow-up task and logs](tasks/2026-10-19-file-info-checksums.md#menu-eligibility-and-footer-follow-up--2026-10-19).

## File information and checksums — 2026-10-19

On primary `e398fb5` plus the recorded uncommitted implementation, arm64 macOS
27.2 / Xcode 27.1 passed `make verify` (Core 336, Images 22), unsigned App/Finder
compilation, restricted metadata-only/read-denial checks and seven affected
native modes. The new stable read-only sandbox fixture uses production Core,
window and coordinator code with isolated preferences, files and pasteboard. It
covers five algorithm choices, exact known digests, copying/comparison, stale
result invalidation, single/multiline Return, Escape/Command-W, cancellation,
cleanup ownership, revoked policy and promptly consumed busy tickets. Existing
rename confirmation checks now explicitly obtain keyboard focus; product rename
behavior was unchanged. Deferred Sparkle callbacks passed without installation.

Independent system tools and Python hashlib agree with the four digests,
including 1 GiB / 10 GiB local sparse logical-byte samples. Extra peak RSS stayed
about 2.89 MiB for both sizes; this is not physical SSD/provider throughput or a
guarantee about system/provider cancellation latency. Minimum-size native cache
renders were visually inspected in Chinese/light and English/dark appearances.
Installed Finder callbacks, external-folder grants, real cloud placeholders,
disconnected volumes, older systems, VoiceOver/Reduce Transparency, actual quit
and installed updates remain unverified. No installation or publication evidence
was claimed by that implementation run. The user subsequently requested a Debug
installation: 0.7.0 (28), direct Debug executable, the original Developer ID team,
exact installed-payload validation and unchanged preferences before launch passed.
The old app was backed up and the new main/extension processes run from
`/Applications`. The user then explicitly confirmed that the file-information
and checksum test had no problems. Record the basic installed Finder flow as
user-accepted; broader lifecycle, authorization/provider and accessibility
coverage is not inferred from that report.
See the [task, source snapshot and exact observations](tasks/2026-10-19-file-info-checksums.md#implementation-evidence--2026-10-19).

## Batch rename confirmation, lifecycle and prominent notices — 2026-10-16

On `c97f01b` plus the recorded local changes, a signed native regression reproduced
late editor callbacks starting an ownerless checking state after panel closure.
Active-session guards, per-presentation task/confirmation ownership and no-op
input guards now prevent that state. Reassignment uses a compact owned native
sheet, with default Return and Escape cancellation. User-requested readiness,
counts, concrete issues and protected-name guidance now appear prominently above
the right-hand preview rather than in the quiet lower-left area.

Final full verification passed (Core 328, Images 22 and standard offline checks),
as did App/Finder builds and 156 signed native assertions, including five real
rename/undo cycles. The final Debug was signed with the original Developer ID,
installed and verified against all 89 built files/links. Actual Finder checks
passed default/keyboard cancellation, explicit sort reassignment, mode-return
confirmation, conflict navigation, actual rename and direct result-page undo.
The compact sheet and prominent notice were observed in the actual application.
All 22 synthetic originals, including 16 files, were restored; preferences and
scope stayed byte-identical, the operation store is empty and normal quit passed.

The earlier one-off installed stall retains its historical uncertainty; the
separate reproducible lifecycle defect and final passing checks are not an exact
reconstruction of that old accessibility event sequence. Older systems,
VoiceOver, reboot/remount and other providers were not revalidated. See the
[final source, installation and runtime evidence](tasks/evidence/2026-10-16-batch-rename-workspace-followup.md).

## Installed redesigned Debug batch rename — 2026-10-16

On clean primary revision `c97f01b`, the direct Debug build, original Developer ID
signing and installed-bundle validation passed on arm64 macOS 27.2 / Xcode 27.1.
The previous app was backed up; all 89 installed files/links match the signed
build. The affected signed native fixture passed 118 assertions. After refreshing
the existing enabled Finder extension, actual selections exercised exact-parent
cancel/retry, saved access across process exits and undo, Chinese prefix plus
numbering, mixed files/folders, protected compound suffixes, name-list swaps,
duplicate/external conflicts, first-issue details, restart/File-menu undo and a
clean result-page undo with Command-Return.

All 22 synthetic original entries, including 16 regular files, were restored with
their original identities/content; rename state is empty and saved preferences
and menu scope are byte-identical. Live name-list sorting confirmation remains
blocked in Computer Use. One earlier result-page undo checking-state anomaly did
not recur in the clean repeat and remains unconfirmed. No product source changed;
full offline verification, installed crash/recovery, other systems/providers,
VoiceOver, archive packaging and publication were not run in this acceptance.
See [the exact installation, observations and limits](tasks/evidence/2026-10-16-batch-rename-installed-debug.md).

## Batch rename workspace redesign — 2026-10-16

On primary checkout `9833b19` plus the recorded UI changes, offline verification
(Core 328, Images 22, Harness 5/5 and CLI 10), unsigned App/Finder compilation and
the affected signed batch-rename fixture passed. Its 118 assertions include the
900 × 560 minimum window, ordered rules, retained drafts, issue selection and
existing 1,000-row, keyboard, revision and sandbox-operation scenarios. Native
renders cover Chinese/light and English/dark empty, editing and conflict states.
Live Computer Use confirmed the normal controls, full-name details and disabled
submission after invalid parameters. Contextual rule removal remained unverified
after Computer Use timeouts; its menu did open. VoiceOver, older systems and
installed Finder/provider behavior were not revalidated. Production installation,
preferences migration and publication were not performed. The user subsequently
authorized a routine commit and push.
See [design task and local evidence](tasks/2026-10-16-batch-rename-design.md#evidence).

## Automatic native QA runner — 2026-10-16

On primary checkout `a0e86bf` plus local automation changes, the final offline
`make verify` passed, including 20 runner regressions. Actual local execution of
the nine selected native modes passed on arm64 macOS 27.2 / Xcode 27.1. Existing
Developer ID identities, signing requirements and stable launch paths were reused.
Repeated batch-rename, native-icon and design fixtures kept those identities while
using different build IDs and data roots. An initial design-fixture startup race
failed the run and was fixed by waiting for bounded template-recovery readiness;
the original appearance/persistence/rollback assertions remain in place.

These results cover the connected fixture scenarios, not installed Finder
callbacks, actual external authorization persistence, VoiceOver, Office-editor
rendering or installed upgrade/migration acceptance. Signing keys remained local;
production installation and publication were not changed. See the
[task and exact local evidence](tasks/native-qa-automation.md#evidence).

## Batch rename authorization review fixes — 2026-10-15

On primary checkout `aaf966e` plus the recorded changes, both reviewed P2 defects
are fixed. Persistent grants compare bookmark volume UUID and file identity,
supporting version-1 grants across simulated mount device renumbering and directory
relocation while retaining strict operation snapshots. Grant saves finish private
0600 temporary files before atomic publication; native permission failures preserve
the old readable store or its absence.

**Passed:** full `make verify` (Core 328, Images 22, Harness 5/5, CLI 10,
existing offline checks, capture 15 assertions and grant-publication 22 assertions),
unsigned App/Finder build, and the Developer ID signed sandbox fixture (75 assertions).
The fixture exercised real scoped-bookmark restoration with simulated previous
device numbers. Actual reboot/remount, installed Finder reacceptance, older OS
and VoiceOver were **not run**. Production installation and publication were not
changed. [Source, logs and limits](tasks/evidence/2026-10-15-batch-rename-authorization-review.md).

## Persistent batch rename parent access — 2026-10-15

Overall status: **passed for tested local persistent authorization reuse and
renewal**. On base `7b3ebea` plus recorded local changes, Core 325, Images 22,
the existing offline checks and restricted capture regression passed; the signed
isolated native fixture passed 69 assertions. The latest Debug is installed with
the original Developer ID and sandbox entitlements. Actual Finder cold launches
reused parent authorization after preview cancellation, after rename/undo with
no receipt remaining, and after explicit renewal. Replacing the synthetic parent
object at its pathname required fresh confirmation; cancelling preserved records
and files. Four original/replacement synthetic files retained their expected
identities and content. Preferences and menu scope stayed byte-for-byte unchanged;
the separate private grant file intentionally remains after operation cleanup.
No system privacy setting, release or publication was changed.

[Source, Debug ZIP and runtime evidence](tasks/evidence/2026-10-15-batch-rename-persistent-access.md).

## Installed Debug batch rename fixes — 2026-10-15

Overall status: **passed for the tested local rename, undo and authorization
scenarios**. On base `7b3ebea` plus the recorded local fixes, final verification
passed Core 319, Images 22, the existing offline checks and a new 15-assertion
restricted metadata-capture regression. The final signed Debug is installed at
`/Applications/FileMint.app` with the original sandbox entitlements. Native Finder
requests, exact-parent cancel / retry / grant, case-only rename with an unchanged
neighbor, normal relaunch and File-menu undo passed. The preceding candidate
also exercised four-row rule naming and a name-list swap with undo. Sixteen
synthetic regular files retained their original names, identities and content
after all undo operations; private rename state is empty and saved preferences
and menu scope are unchanged. A modal-reopen defect found during acceptance was
fixed and rechecked. Older OS, VoiceOver and other storage compatibility are not
implied; no publication ran.

[Final source, artifact, candidate boundaries and evidence](tasks/evidence/2026-10-15-batch-rename-finder-fix.md).

## Initial installed Debug batch rename — 2026-10-15

Overall status: **failed at Finder intake**. Tested primary checkout `7b3ebea`,
version 0.7.0/build 28, on macOS 27.2 arm64. Debug build, existing Developer ID
signing, installation and bundle verification passed; 83 focused rename tests
passed. The real Finder submenu appeared in a configured ordinary local scope,
but its click produced an extension alert. Matching kernel logs show a denied
parent-directory read before the main app's exact-parent authorization. Installed
preview, rename, conflict handling, recovery and undo remain blocked. All 16
synthetic source files retained their identities and content hashes; no rename
store was created. No product fix, notarization or publication ran.

[Installed Debug evidence and next action](tasks/evidence/2026-10-15-batch-rename-installed-debug.md).

## Settings bottom spacing — 2026-10-12

Tested primary checkout `a8de2a5d312a4c1981e0ffe63f0c56f62471a995` plus the
uncommitted shared 30-point settings bottom inset, on macOS 27.2 arm64 / Xcode 27.0.
Unsigned app build and context checks passed. The isolated Design UI fixture
produced 18 inspected native view-cache captures: all nine pages in Chinese/light
at 1040×720 and English/dark at 960×680. Live minimum-size checks visited every
page and scrolled available content to the end; observed Templates & Types,
General, File & Folder Tools and Resource Tools kept their lower content/actions
clear of the window edge. Production installation, macOS 13/14 and full
VoiceOver acceptance were not run.

[Verification and limits](../build/settings-spacing-qa.noindex/verification.md),
[build log](../build/settings-spacing-qa.noindex/build.log),
[UI capture log](../build/settings-spacing-qa.noindex/ui-captures.log),
[Chinese/light captures](../build/settings-spacing-qa.noindex/zh-Hans-settings-contact-sheet.png),
[English/dark captures](../build/settings-spacing-qa.noindex/en-settings-contact-sheet.png).

## Installed Debug and Finder acceptance — 2026-10-12

Overall status: **partial; native acceptance is incomplete**. Only the listed
scenarios below passed; untested scenarios remain open.

Tested primary checkout `14c825f23b8695573a10d9c81a244b9483697fa5`, version
0.6.8/build 27, on macOS 27.2 arm64 / Xcode 27.0. The user explicitly requested
Debug build, installation, real app acceptance and fixes for observed defects.

- **Passed:** Debug compilation with `ENABLE_DEBUG_DYLIB=NO`, existing Developer
  ID signing, and verification of the actual `/Applications/FileMint.app` copy:
  arm64 app/extension/Sparkle, compression load paths, nested signatures, sandbox
  entitlements and resolved Sparkle services. Previous apps remain in local ZIP
  backups. This is a local Debug installation, not a notarized release.
- **Passed after recovery:** the final bundle replacement did not automatically
  reload Finder's extension. Its existing on switch was toggled off/on in the
  visible macOS extension manager, then restored to on. The final process ran
  from `/Applications/FileMint.app`, PluginKit listed one current extension,
  and the actual background menu again showed all restored creation entries.
  No Finder restart, global registration reset or privacy-permission change was
  used. The final app launched normally after computer-use bindings were reset.
- **Passed:** live installed Finder background/item menus; mixed independent
  action/template Main menu, Hidden and Submenu positions; hidden Markdown
  remained enabled. Three fresh quick actions produced `Untitled.txt`,
  `Untitled 2.txt` and `Untitled 3.txt`, each empty, in the captured test folder.
- **Passed:** native filename-to-suffix synchronization, Command-Return creation
  and exact 58-byte UTF-8 output, including Unicode, quotes, newlines and literal
  `{{year}}`. A repeated Finder draft request retained its name. Template
  double-click opened the correct editor; Escape discarded its modified name.
  The cancelled `cancel-native-qa.txt` draft produced no file.
- **Passed:** Finder resource integration off while the app's explicit picker
  still worked. JPEG compression was 476,413 → 160,901 bytes; PNG compression
  was 164,187 → 29,341 bytes. Both kept 960×640. Native JPEG-to-PNG conversion
  kept 960×640; resize produced 480×320. Source-image hashes stayed unchanged.
  Chinese/system appearance and English/dark settings and processing surfaces
  were observed through live computer use.
- **Diagnostic:** a cold Finder URL delivered `openURLs count=1` and
  `didFinish default=false`. Cancelling alone caused no reopen; querying the
  now-windowless app's accessibility tree then caused `reopen visible=false`
  and showed settings. Exited-process inspection also produced LaunchServices
  errors and macOS alerts. Those tool actions are excluded from product
  acceptance. The inspection procedure was corrected; temporary event-only
  instrumentation was removed from source and the final installed Debug app.
- **Preserved:** original template bytes/order/enablement, language, appearance,
  startup/menu-bar choices, resource child choices, folder roots and original
  bookmark bytes. Temporary placements and the test-folder grant were restored
  through the app UI. Saving materialized default placement maps and reordered
  the encoded resource-tool set without changing their effective choices.
- **Not run:** macOS 13/14, desktop-wallpaper menus, exhaustive all-hidden menu
  combinations, full VoiceOver/focus/minimum-window coverage, remaining image
  actions/batch cancellation, FDA/Accessibility changes or update installs.
  Closed-window/Dock state is not inferred from an app-reopening inspection.

[Build log](../build/debug-build.log), [signing log](../build/debug-sign.log),
[installed-bundle check](../build/debug-acceptance.noindex/installed-bundle-check.log),
[installation identity](../build/debug-acceptance.noindex/installation.json),
[cancel-only events](../build/debug-acceptance.noindex/launch-events-cancel-only.log),
[closed-app inspection events](../build/debug-acceptance.noindex/launch-events-inspect-closed-app.log).

## FileMint 0.6.8 release — 2026-10-08

The arm64/macOS 13+ [0.6.8 release](tasks/release-0.6.8.md), build 27, was built
from `8b1a08dc20822675b0b0b6dc1384c79f9f6ce81a` on macOS 27.2 arm64 / Xcode 27.0.
The standard pipeline passed 220 Core tests, 14 image tests, 5 public Harness
cases, 10 CLI regressions, offline release checks and production Sparkle-driver
checks. The opening-chain evidence below covers the changed feature separately.

Developer ID signatures, embedded entitlements, arm64-only binaries, accepted
Apple notarization, DMG stapling and signed appcast validation passed. Published
DMG, checksum and appcast matched local bytes. Published-release verification,
release-source CI and website deployment passed; the release task records hashes,
Apple submission ID and GitHub runs. No installed FileMint was replaced.
Installed Finder, macOS 13, managed-device and old-to-new installed-update evidence
remain unverified by this standard release.

## Configured and default post-creation applications — 2026-10-08

Tested primary checkout `main`, base `e0ba136` plus these uncommitted changes,
on macOS 27.2 arm64 / Xcode 27.0.

- [The chain review](tasks/2026-10-08-creation-opening.md) covers saved template
  actions, quick tickets, the creation panel, dispatch and retry. Explicit apps
  retain bookmark/bundle validation; system-default opening directly uses the
  macOS API. Neither route has a FileMint editor, publisher or content-type
  allowlist. Recovery distinguishes unavailable apps and native opening failures.
- **Passed:** `make verify` (220 Core tests, 14 image tests, 5 public Harness
  cases, 10 CLI regressions and offline release checks), plus
  `CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO make build`.
  [Verification log](../build/opening-chain-2026-10-08.f4gv9s80.noindex/verify.log),
  [build log](../build/opening-chain-2026-10-08.f4gv9s80.noindex/build.log).
- **Passed:** real native explicit/default receipt delivery, 12 isolated
  quick/panel and selected/default combinations for JS/DOCX/XLSX, 6 collision
  receipts, temporary override, cancel, pending-work, failure and retry checks.
  A temporary fixture-specific system association is removed after the check;
  existing file associations are unchanged.
  [Native log](../build/opening-chain-2026-10-08.f4gv9s80.noindex/native.log).
- **Passed:** actual VS Code 1.141.0 displayed panel/quick JS tabs and the test
  code; WPS 12.1.26050 was launched for DOCX and reused for XLSX, displaying a
  blank Word page and Sheet1 without a repair prompt. System-default TXT opened
  in TextEdit 1.21 with the expected marker. Live CUA observations supplement
  [native callbacks](../build/opening-chain-2026-10-08.f4gv9s80.noindex/installed-apps.log).
  Test documents were closed without editing user documents.
- Installed Finder entry points and macOS 13 were **not run**. Real FileMint
  preferences and installed apps were unchanged; no release was installed or
  published, and arbitrary third-party format compatibility is not claimed.

## FileMint 0.6.7 release — 2026-10-08

The arm64/macOS 13+ [0.6.7 release](tasks/release-0.6.7.md), build 26, was built
from `747527192053d9465dd08c6b6e2fc8717b1d517c` on macOS 27.2 arm64 / Xcode 27.0.
Standard checks passed 220 Core tests, 14 image tests, 5 public Harness cases,
10 CLI regressions and offline release checks. The production-model native
fixture passed copied compound-suffix output and automatic-check deferral for
native sheets/modal windows, one-shot resumption, disabling, manual checks and
cancellation, using temporary settings and injected metadata.

Developer ID signatures, embedded entitlements, arm64-only code, production
Sparkle-driver checks, accepted Apple notarization, DMG stapling and signed
appcast validation passed. Both hosts contain exact source Office resources;
the main app declares the template-package type. Published DMG, checksum and
appcast matched local bytes. Published-release verification, release-source CI
and website deployment passed. The task records submission ID, hashes and runs.

No installed FileMint was replaced. Installed Finder, macOS 13, managed devices,
complete keyboard/VoiceOver/appearance coverage and public-feed installation
remain unverified. Earlier unavailable Office providers and rejected installed
VS Code signatures are not converted into native acceptance by these checks.

## Template import memory bound — 2026-10-08

Tested primary checkout `main`, base `fa90604` plus these uncommitted fixes,
on macOS 27.2 arm64 / Xcode 27.0.

- Import planning budgets every accepted text reference before materializing
  incoming bodies. Bounded UTF-8 chunks use the persistence encoder's escaping;
  the final budget includes existing settings, metadata and the transaction marker.
  Shared bodies decode once, and skipped rows consume no text budget.
- Four regression tests passed: escaping and UTF-8 chunk boundaries, repeated
  payload limits with unchanged stored bytes, skip/copy and successful commit,
  escaped-text expansion, and cancellation. `make verify` passed 220 Core tests,
  14 image tests, 5/5 public cases, 10 CLI regressions and offline release checks.
  The initial standard run was blocked by SwiftPM's `sandbox-exec` permission;
  the authorized retry passed. [Verification log](../build/pre-release-review-2026-10-08.noindex/verify-fix-retry.log).
- The same [isolated probe](../build/pre-release-review-2026-10-08.noindex/ImportLimitProbe.swift)
  used an archive of 547,577 bytes with 80 references to one 512 KiB text payload.
  Peak process RSS fell from 207,716,352 bytes to 13,352,960 bytes (about 198 MiB
  to 12.7 MiB); both runs rejected the oversized plan and preserved settings bytes.
  [Before](../build/pre-release-review-2026-10-08.noindex/import-limit-80.log),
  [after](../build/pre-release-review-2026-10-08.noindex/import-limit-80-fixed.log).
- These are Core and isolated resource-limit results. Installed Finder, native UI,
  macOS 13, signed updates and publication were not exercised; real preferences
  and installed applications were unchanged.

## Pre-release review fixes — 2026-10-05

Tested primary checkout `main`, base `eee6e24` plus these uncommitted fixes,
on macOS 27.2 arm64 / Xcode 27.0. Existing product contracts are unchanged.

- A present malformed template array now enters settings recovery instead of
  replacing the saved list with defaults. Regression cases cover a damaged
  record, null and an invalid container, blocked ordinary writes, preserved
  original bytes, and explicit recovery with an intact backup. Existing missing
  field migration and tolerant optional action/icon decoding still pass.
- Copies carry their original compound suffix through saving and editor preview.
  The production-model fixture changes `Untitled.d.ts` to Markdown, reloads the
  saved template and creates `Untitled.md` with the expected resolved content;
  the source template stays unchanged.
- Automatic checks defer both scheduling and execution while a native sheet or
  app-modal dialog is active. Native presentation events resume a one-shot timer.
  The fixture verifies unchanged preferences/import revisions, a sheet opened
  after scheduling, app-modal order-out, single resumption, disabling deferred
  work, explicit checks while automatic checks are off, and cancellation of an
  in-flight check. Only its startup delay and metadata transport are injected.
- `make verify` passed: 216 Core tests, 14 image tests, 5/5 public JSON cases,
  10 CLI regressions and offline release/signing checks. The final unsigned
  `CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO make build` passed, as did
  `make verify-context` and `git diff --check`.
- `bash scripts/build_template_workflow_harness.sh` followed by the fixture
  executable with `FILEMINT_TEMPLATE_QA_MODE=review-fixes` passed. Evidence is
  in `build/pre-release-fixes.noindex/{verify,build,native-build,native}.log`.
  The unchanged Quick Look callback API still has an async-alternative warning.
- These are Core/build and isolated native scheduling results. Installed Finder,
  macOS 13 runtime, public networking, signed update installation, notarization
  and publication were not exercised. No installed app or real preferences were
  modified, and version/build metadata was not advanced.

## Commit 51e49db QA — 2026-10-05

- Revalidated exact commit `51e49db28dd0e342b5c84f40bf86b4ecb5af46af` on
  macOS 27.2 arm64 / Swift 6.4: 214 Core tests, 14 image tests, 5/5 JSON cases,
  10 CLI regressions, offline release checks and unsigned app/extension build passed.
- Live isolated UI verified copy cancel/save, fixed-UTC text preview, exact UTF-8
  creation and actual TextEdit content, plus native template-package export and
  duplicate-review Save as copy import with unchanged existing rows/defaults/gates.
- The user-requested icon follow-up displays the selected application icon/name
  in template editing and creation, including temporary choices. Its build,
  regression fixture and live saved/temporary selection checks passed.
- Office providers still return unavailable and installed VS Code fails strict
  signing validation. Installed signed Finder, macOS 13, complete accessibility/
  appearance coverage and quit/updater lifecycle remain unverified. Real FileMint
  preferences were unchanged; no installed-app replacement or publication.
- Commands, logs, readbacks and precise limits are in the
  [commit QA record](tasks/2026-10-05-template-workflow.md#commit-qa-and-selected-application-icons--2026-10-05).

## Template workflow — 2026-10-05 (isolated source verification)

Primary checkout `main`, base `64820a9` plus the uncommitted
[template workflow task](tasks/2026-10-05-template-workflow.md), macOS 27.2 arm64,
Swift 6.4; minimum deployment target 13.0.

- `make verify` passed 210 Core tests, 14 image tests, 5/5 JSON cases, 10 CLI
  regressions and offline release/appcast/entitlement checks. Unsigned main app
  and Finder extension build passed.
- A disposable sandboxed fixture using production model/preview/executor code
  passed gate persistence/failure rollback, copy/reference cleanup, hidden-action
  retention, actual receiver handoff, stale gate/duplicate/replaced-file rejection
  and bounded preview cancellation/cleanup.
- DOCX/XLSX native providers returned unavailable. Metadata fallback and unchanged
  original bytes were observed; native content rendering/offline provider behavior
  remains unverified. TextEdit signing passed. Installed VS Code's sealed
  `workbench.html` is modified, so strict validation rejected its editing profile.
- Bilingual native view-cache renders were collected; incomplete AppKit cached
  rendering and unavailable desktop automation do not establish live keyboard,
  VoiceOver, editor-content or installed Finder acceptance. macOS 13 and quit/
  updater interaction remain not run. No installation or publication occurred.
- Full commands, source digest, logs and remaining acceptance IDs are recorded
  in the task. These results are source/fixture evidence, not a public release.

### Review-fix follow-up — 2026-10-05

- Fixed concurrent preferences/import overwrites, file-grant-only export failure,
  submission of stale failed-review plans, and saveable but unexportable app actions.
- `make verify` passed 214 Core tests, 14 image tests, 5/5 public cases, 10 CLI
  regressions and the existing release checks; unsigned app/extension build passed.
- The production-model fixture reproduced a real settings-limit replan failure:
  the old plan cannot commit, and correcting the choice permits a valid import.
  Busy-save rollback and invalid-app rejection preserve persisted settings.
- A file-only sandbox fixture passed both new export and atomic overwrite with
  sibling writes denied. Interactive Save-panel and installed Finder acceptance
  remain unverified; earlier editor/provider limitations are unchanged.
- Source identity, logs and exact boundaries are in the task's
  [review-fix evidence](tasks/2026-10-05-template-workflow.md#code-review-fixes--2026-10-05).

## Built-in blank Office templates — 2026-10-03

Checked on macOS 27.2, arm64, `85535ff` plus the uncommitted
[built-in Office templates task](tasks/2026-10-03-built-in-office-templates.md).

- `make verify` passed: 191 Core tests, 14 image tests, 5/5 public Harness cases,
  10 CLI regressions and offline release/appcast/entitlement checks. New coverage
  includes initialization, migration, custom defaults, removal/restoration,
  exact-byte creation and unavailable/tampered bundled resources.
- Unsigned Release main app and Finder extension builds passed. Both contain the
  exact checked-in DOCX/XLSX resources and remain arm64-only. Bilingual site build
  passed. Logs and resource audits are in `build/office-template-qa.noindex/`.
- The isolated native design fixture showed Word and Excel enabled on fresh
  settings. Word display/default filenames were edited and read back; its suffix
  remained fixed. The production creation panel created both formats with
  Cmd-Return, matching bundled bytes and creating no private template copies.
- WPS opened both generated files without a document repair prompt. Edits were
  saved locally and independently read back with python-docx/openpyxl. Excel
  retained one worksheet. Resources themselves remained unchanged.
- Evidence: [checks](../build/office-template-qa.noindex/verify.log),
  [Release build](../build/office-template-qa.noindex/release-build.log),
  [resource audit](../build/office-template-qa.noindex/resources.json),
  [native creation and WPS readback](../build/office-template-qa.noindex/native-evidence.json).
- Microsoft Word/Excel, installed signed Finder and minimum-macOS acceptance
  were not run. The installed FileMint was not replaced; this task's generated
  app registrations were removed, leaving the installed extension registered.
  No commit or publication was performed.

## Issue #6 — Open with App folder authorization — 2026-10-03

Checked on macOS 27.2, arm64, `ea46b7c` plus the uncommitted
[issue #6 task](tasks/2026-10-03-issue-6-open-with-folder-access.md).

- `make verify` passed: 186 Core tests, 14 image tests, 5/5 public Harness cases,
  10 CLI regressions and offline release/appcast/entitlement checks.
- The final unsigned Release App and Finder extension build passed.
- The isolated, ad-hoc-signed sandbox app used an actual exact-folder picker for
  a synthetic external fixture. A separate launch restored its saved read-only
  grant without a picker, read the directory and a descendant, rejected writes
  and a removed ancestor scope, then released access after the request.
- Moving the granted directory and recreating its old path initially exposed a
  path-only identity check failure. The final fresh-resource identity check
  rejected the replacement, and cancelling reauthorization preserved the store.
  Wrong-folder and cancellation checks also passed without persisting new grants.
- The production coordinator sent a real mixed selection and a directory to the
  sandbox fixture's native receiver; source bytes, general clipboard, single-use
  tickets and the busy guard remained correct.
- Native UI inspection confirmed Chinese light guidance and folder-settings
  navigation, plus final English dark layout at 960×680 without clipped text.
- Evidence: [standard checks](../build/issue-6.noindex/verify.log),
  [build](../build/issue-6.noindex/build.log),
  [first grant](../build/issue-6.noindex/grant.log),
  [restart/read-only/release](../build/issue-6.noindex/restore.log),
  [replacement rejection](../build/issue-6.noindex/moved.log),
  [native transport](../build/issue-6.noindex/transport.log),
  [UI notes](../build/issue-6.noindex/native-ui.txt).
- These fixtures did not replace the installed FileMint. Actual installed signed
  Finder → Terminal working-directory and tab/window behavior, minimum macOS,
  third-party terminals and publication remain unverified for this change.

## Code review regression fixes — 2026-09-30

Checked on macOS 27.2, arm64, `fc8b7fe` plus the uncommitted review fixes.

- `make verify` passed: 181 Core tests, 14 image tests, 5 public Harness cases,
  10 CLI regressions and the offline release/appcast/entitlement checks.
  New cases keep permission-blocked quick tickets available to the authorization
  handler without granting write scope, reject a symlink escape after access is
  restored, and deduplicate a renamed favorite after simulated device renumbering.
- Three isolated release-resume tests use a disposable Git repository and offline
  signing/network adapters. They verify that interrupted builds retain their
  original source record, matching source resumes unchanged bytes without a
  rebuild, and a different commit or missing/malformed/mismatched record stops
  before external calls while preserving the stage. No Apple submission or
  public release was performed.
- `CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO make build` passed for the
  Release App and Finder extension. `make verify-favorite-model` passed its
  isolated 1,000-entry, concurrent-edit, recovery and busy-guard checks.
- Built `scripts/build_resource_tools_harness.sh` and launched its app with
  `FILEMINT_RESOURCE_REGRESSION_ONLY=1`. A gated production preview was cancelled;
  the same controller then automatically cleaned two synthetic images, completed
  successfully and retained the original bytes. The fixture loaded only its own
  settings and exited. This is native controller evidence, not installed Finder
  callback, sandbox authorization or minimum-macOS acceptance.
- Local logs: [standard checks](../build/review-fixes.noindex/verify.log),
  [Release build](../build/review-fixes.noindex/build.log),
  [favorite model](../build/review-fixes.noindex/favorite-model.log), and
  [resource lifecycle](../build/review-fixes.noindex/resource-regression.log).
  Real Finder authorization prompts and signed/notarized artifact delivery were
  not run for these fixes. The installed app and user preferences were not replaced.

## FileMint 0.6.4 release — 2026-09-30

The arm64/macOS 13+ [0.6.4 release](RELEASE_VERIFICATION_0.6.4.md), build 23,
passed the standard local signing, notarization, stapling, mounted-DMG,
entitlement and signed-appcast gates. Published DMG, checksum and appcast bytes
matched their local originals, and the release-verification, CI and website jobs
passed. The release and fix commit associate issue #5, which is now closed.
Earlier user-confirmed real Finder acceptance of the same icon code remains
below; this publication did not repeat installation or screenshots.

## Finder monochrome system appearance fix — 2026-09-30

Checked on macOS 27.2, Apple silicon, `1dde45f` plus the uncommitted
[monochrome appearance worktree](tasks/finder-monochrome-appearance.md).

- Finder's own symbol/logo images now carry explicit white pixels for Dark Aqua
  and black pixels for Aqua as non-template 1x/2x bitmaps. Each menu reads the
  extension's effective appearance on the main thread; only the resolved tone
  crosses to the callback. Settings previews retain native template behavior.
- Final `make verify` passed 178 Core tests, 14 image tests, 5 public Harness
  cases, 10 CLI regressions and the remaining offline checks. The unsigned App
  and Finder extension built. `git diff --check` passed. Local logs/readback are
  under `build/qa-2026-09-30-monochrome/` (ignored).
- The isolated final production renderer checked 22 slots and 14 built-in
  templates, including custom symbols, unavailable-symbol fallbacks and F logos.
  In both bitmap scales and TIFF readback, visible dark-menu pixels were white
  (each RGB channel > 0.98) and light-menu pixels black (each < 0.02). Transparency
  and logical dimensions survived; menu output was non-template and Colored
  images were preserved. This exercises image transfer without relying on
  template metadata; it does not establish Finder's internal transfer format.
- A local candidate signed with the existing Developer ID identity passed nested
  signatures, arm64 bundle and sandbox-entitlement checks. It was temporarily
  installed at `/Applications/FileMint.app`; `pluginkit` and the running process
  identified the changed extension at that path. CUA observed the real Finder
  main/submenus in the owned QA folder. The user then completed visual acceptance
  and confirmed: “不用截图，我已经完成了查看验收，实现的很棒”. Additional screenshot
  attempts stopped. This visual result is user-reported; the agent did not obtain
  a floating-menu image proving every individual row's colors.
- The original App, extension and preference bytes were restored and checked
  against their saved SHA-256 values. System appearance was confirmed back at
  Light, with one enabled FileMint extension at the original install path. The
  owned Finder QA window and isolated QA app were closed. Restoration and user
  confirmation are recorded under the local evidence directory's `native/`.
- No issue reply or publication occurred. This local candidate was not a newly
  notarized release, and macOS 13 runtime/clean-install trust were not tested.

## FileMint 0.6.3 release — 2026-09-30

The user selected the standard publication workflow. The arm64/macOS 13+
[0.6.3 release](RELEASE_VERIFICATION_0.6.3.md), build 22, passed local Developer ID
signing, Apple notarization/stapling, mounted-DMG, sandbox entitlements and signed
appcast checks. The published DMG, checksum and appcast were downloaded and
compared byte for byte. Published-release verification, CI and website deployment
passed. The unfinished exhaustive QA was not repeated; earlier native observations
and the remaining installed Finder, public-feed 0.6.3 update and environment
limitations are recorded in the linked release evidence. The installed app and
owner preferences were unchanged in this publication turn.

## Background Copy Paths and global icon style QA — 2026-09-30

Checked on macOS 27.2, Apple silicon, `0409f1a` plus the uncommitted
[Finder path/icon-style worktree](tasks/2026-09-30-finder-path-and-icon-style.md).

- `make verify` passed 178 Core tests, 14 image tests, 5 public Harness cases,
  10 CLI regressions and the remaining offline checks. The unsigned Release
  app and Finder extension built. `git diff --check` passed. Local evidence is
  under `build/qa-2026-09-30-issues.DTad4B/` (ignored).
- The isolated production renderer checked 22 icon slots and 14 built-in
  templates in Colored and System Monochrome, including custom symbols,
  unavailable-symbol fallback and both F logo assets. Raster output was visible,
  Colored retained color and Monochrome had no colored pixels and was templated.
- CUA observed dark glyphs in the light monochrome settings preview and light
  glyphs in the dark preview. Monochrome disabled both color wells while allowing
  a symbol edit. Switching back restored the saved `folder.fill` symbol and
  `#00C8B3` / `#0088FF` colors and enabled both wells. Chinese/English style options
  appeared in the native picker. The QA app was closed after the checks.
- The fixture used disposable preferences, no user file operation and no general
  clipboard writes. Installed FileMint/Finder was not replaced; real Finder
  background clipboard execution and highlighted menu colors were not exercised.
  No publication occurred.

## FileMint 0.6.2 release — 2026-09-29

The arm64/macOS 13+ [0.6.2 release](RELEASE_VERIFICATION_0.6.2.md) passed local Developer ID signing, Apple notarization/stapling, mounted-DMG and appcast checks. An isolated signed sandbox Sparkle fixture replaced and relaunched build 1 with build 2 at the same path; the published DMG, checksum and appcast were downloaded and compared byte for byte. Release verification, CI and website deployment passed. This was not an installed FileMint/Finder test or a public-feed upgrade from 0.6.1.

## Clipboard text and directory opening QA — 2026-09-28

Checked on macOS 27.2, Apple silicon, `c23ffc6` plus the uncommitted
[clipboard/directory worktree](tasks/2026-09-28-clipboard-text-and-directory-tools.md).

- `make verify` passed 168 Core tests, 14 image tests, 5 public Harness cases,
  10 CLI regressions and the remaining offline checks. The unsigned Release
  app/Finder extension built, and `git diff --check` passed. Logs are under
  `build/qa-2026-09-28/` (ignored local files).
- A separate Developer ID-signed local QA DMG passed nested signature,
  entitlement, bundle, checksum and `hdiutil verify` checks. It was not
  notarized, installed or published; its SHA-256 is recorded beside the DMG.
- An isolated native UI fixture used a named pasteboard to prefill the creation
  panel. Creating `QA-clipboard.txt` wrote exactly 29 expected UTF-8 bytes,
  including CRLF, Unicode, surrounding spaces and literal `{{fileName}}`.
  A second cancelled draft created no file. The user's general pasteboard was
  not used for this test.
- The signed disposable sandbox fixture delivered a complete file/folder
  selection and a directory through the production coordinator, preserving
  the source and general pasteboard. Terminal 2.15 and Warp Stable returned
  success for both New Tab and New Window. Read-only shell inspection confirmed
  each request's actual cwd, including a path with quotes, punctuation, emoji
  and a newline. It does not establish tab/window counts or routing under
  duplicate Services registrations.
- VS Code 1.138.0 displayed the exact temporary QA folder as its workspace
  root. In the isolated settings UI, Terminal's mode and menu-position pickers
  appeared on one row, the preview updated when the mode changed, and VS Code
  had no terminal picker. Chinese/light and English/dark were inspected.
- Native QA exposed a settings-window resize from 960×680 to 960×1253 after
  changing language. Disabling `NSHostingView`'s implicit sizing in the
  product window kept the isolated regression fixture at 960×680 through
  language and appearance changes. The actual installed product window was
  not replaced or run with this change.
- Not run: current-source installed Finder callbacks, signed product-window
  behavior, iTerm2/Ghostty (not installed), tab/window counts (terminal UI
  inspection is blocked by the computer-use tool), duplicate/disabled
  Services, smaller/multiple displays, and macOS 13 runtime. The installed
  `/Applications/FileMint.app` is a different binary from this worktree; no
  install or publication was performed. The owner chose to keep the installed
  app unchanged for this round and will provide iTerm2/Ghostty, macOS 13 and
  manual tab/window-count observations later. After packaging, PluginKit still
  listed only the installed Finder extension.

## Favorite availability, Finder locate and groups — 2026-09-28

Earlier isolated favorites and private metadata checks are in the
[September 24 implementation record](https://github.com/FileMintApp/FileMint/blob/46882c07d1eee100cb6c200a89e72201c78a36c8/docs/tasks/2026-09-24-quick-finder-favorites-private-images.md#evidence-and-references).
That record predates the shipped Finder hidden-file command.

Checked on macOS 27.2, Apple silicon, `684dba2` plus the uncommitted favorite
repair worktree. Contract: [Favorite locations](../specs/domains/favorite-locations.md).

- Read-only diagnosis found an existing saved item with matching inode, creation
  time and bookmark volume UUID, but a changed device number. Its group was
  already saved. No user catalog was modified during diagnosis or verification.
- `make verify` passed 158 Core and 14 image tests plus the public Harness, CLI
  and script checks. The identity regressions cover device renumbering, a
  different/missing volume UUID, wrong kind, changed creation time, same-path
  replacement and the legacy device fallback. The unsigned app/extension built.
- `scripts/build_design_ui_harness.sh` ran production settings/model code with
  an isolated catalog and a deliberately mismatched saved device number. That
  item stayed available; the missing fixture retained its warning and group.
- Native UI checks passed: batch assignment to `*`, filtering to that group,
  returning to All Groups after moving its final item to Ungrouped, and saving
  a Chinese group through Name and Group. The saved fixture catalog was read
  back to confirm the Chinese group and successful-locate timestamp.
- Clicking Show in Finder on the device-renumbered fixture opened its parent
  with the expected file selected. The test Finder window and fixture app were
  closed afterward. Logs: `build/favorite-repair-qa/verify.log`, `build.log`, and
  `ui-build.log` (local, ignored).
- Not run: installed signed-app bookmark access, installed Finder extension
  callbacks, folder/package locate, and macOS 13 runtime. No installed app was
  replaced and nothing was published.

## Settings setup and template interaction — 2026-09-24

Checked on macOS 27.2, Apple silicon, `7a482bb` plus the uncommitted
[settings task worktree](https://github.com/FileMintApp/FileMint/blob/46882c07d1eee100cb6c200a89e72201c78a36c8/docs/tasks/2026-09-24-settings-setup-and-templates.md).

- `make verify` passed 150 Core and 13 image tests plus public Harness, CLI,
  context and release script checks. The unsigned universal app/extension built.
- In an isolated native settings fixture at 840×600, a built-in template could be
  selected with the muted mint style, edited and removed. The fixture preferences
  stored the removed stable ID. General showed both manual extension setup and
  Full Disk Access guidance without changing system permission.
- The populated Open with App fixture showed a blue insertion guide. A drag in
  the final build reordered rows with a short transition; the settled UI and
  saved preference order agreed. The fixture used its own preferences.
- Installed Finder callbacks, real permission toggles, Reduce Motion presentation,
  macOS 13 and Intel runtime were not checked. No installed app was replaced.

## Performance and security repair QA — 2026-09-23

Checked on macOS 27.2, Apple silicon, `79c2c45` plus the uncommitted
[performance/security worktree](tasks/2026-09-23-performance-security-audit-fixes.md).

- `make verify` passed after implementation: 148 Core and 13 image tests,
  public JSON Harness, CLI and script checks. The unsigned universal app and
  Finder extension built; the Pages site build and six immutable Action-pin
  assertion passed. No publication occurred.
- The disposable sandboxed Open with App app delivered a full Unicode file/folder
  batch to a native receiver, preserved source bytes/clipboard, and rejected an
  oversized application Info.plist.
- After explicit approval for only its generated `source` and `target` folders,
  the disposable sandboxed move app prepared and completed a two-item move.
  Pending count reached zero; the source was empty and target file/package bytes
  matched the original fixtures. No owner preferences or user files were used.
- A disposable HFS+ disk image on a distinct device exercised the physical
  cross-volume Core path: file, symbolic link and App package moved intact;
  occupied destination entries remained unchanged, the source was restored on
  collision, and owned staging was absent. The disk image was ejected and removed.
  This CLI observation is separate from sandboxed Finder execution.
- The isolated Resource Tools native app completed all six tools in Chinese/light
  and English/dark with two synthetic images each; original bytes and clipboard
  remained intact.
- PluginKit currently registers only the installed 0.5.9 Finder extension at
  `/Applications/FileMint.app`, while this source builds 0.5.10. A separate local
  ad-hoc 0.5.10 QA DMG and a verified backup of the installed 0.5.9 app are ready;
  the installed app has not been replaced. Actual new-code Finder callbacks,
  Intel and macOS 13 runtime remain unverified. A crash during private destructive
  staging can leave a recoverable item in that staging folder.

## FileMint 0.5.9 release — 2026-09-22

Source tag `v0.5.9`, commit `6f9c3061f671e86026cb721a539393aa9a802194`, build 17.
[Release evidence](RELEASE_VERIFICATION_0.5.9.md) records accepted notarization,
stapling, corrected embedded sandbox permissions, copied-DMG startup, published
byte comparisons and successful release/source/website checks. Confirmed affected
0.5.7/0.5.8 users need one manual installation of 0.5.9.

## Sparkle signed entitlement repair — 2026-09-22

Follow-up to the user's installed 0.5.7 → 0.5.8 failure. See
[diagnosis and evidence](tasks/sparkle-entitlements-fix.md).

- Installed 0.5.7 and published 0.5.8 both contained literal build variables in
  the signed installer Mach permissions. Unified logs confirmed sandbox denial;
  this was not caught by earlier signature/notarization/startup checks.
- Manual signing now resolves bundle IDs first. A Security-framework check reads
  the embedded entitlements, rejects unresolved variables/wrong service names,
  and preserves Finder sandbox/network boundaries. The old installed app fails
  the new gate; the complete signed 0.5.9 local candidate passes after mounting.
- Two isolated Developer ID-signed sandbox hosts completed download, extraction,
  replacement and relaunch with Sparkle. Old PID 60859 exited and new PID 60910
  launched build 2 at the same fixture path. Signature and entitlement checks
  passed after replacement. No production app/preferences were used by this test.
- The native fixture uses a minimal user driver and a local feed; the production
  driver's callback regression passed separately. Installed Finder refresh,
  production-feed/custom-driver end-to-end, Intel and macOS 13 runtime remain unrun.
- The tested local candidate was followed by the signed/notarized 0.5.9 release
  above. Old affected installations need one manual replacement; a feed cannot
  repair their current signed permissions.

## FileMint 0.5.8 release — 2026-09-22

Source tag `v0.5.8`, commit `eb487e3250dc1a7d631332cfe4500ae769b96269`, build 16.
[Release evidence](RELEASE_VERIFICATION_0.5.8.md) records accepted Apple notarization,
stapling, universal/nested-signature checks, copied-DMG launch and Gatekeeper,
published asset byte comparisons, and successful source/artifact/website CI.
Native launch was checked on macOS 27.2/Apple silicon; owner preferences were
unchanged. This does not add installed Finder, full updater replacement,
clean-Mac, Intel or macOS 13 runtime evidence to the feature checks below.

## Settings appearance and consistency — 2026-09-22

Checked on macOS 27.2 (26B5086k), Apple silicon, `e2202df` plus the uncommitted
settings worktree. See [the task](tasks/settings-appearance.md) for commands and logs.

- `make verify` passed: 139 Core and 13 image tests, 5 public cases, 10 CLI regressions,
  3 appcast tests and context checks. The final unsigned universal app/extension built.
- Inspected all eight settings pages in English/light and Chinese/dark at 840×600.
  General's Theme and Interface language controls align with switches; Creation
  and tool pickers share the trailing treatment. Native menu choices, sidebar
  Up/Down, long-page scrolling, disabled icons/controls and About links were checked.
- The isolated production model passed immediate appearance application, clearing
  the app override, store reload and failed-save rollback. Relaunching the fixture
  retained Dark and English. Follow System read back as `system` and restored the
  current system appearance. New/missing/invalid theme values have Core coverage.
- Existing creation and resource-processing windows changed light/dark without
  reopening. Template editor and creation Escape cancellation worked. Open with
  App's populated layout was checked by adding Preview to fixture preferences.
- Native tests used disposable preferences and generated images; no installed app,
  user files or owner preferences were changed. Actual OS appearance toggling,
  Intel and macOS 13 runtime remain unrun; no publication was performed.

## Open with App — 2026-09-22

Checked on macOS 27.2, Apple silicon, `55d9a1f` plus the uncommitted Open with App
worktree. See [the task](https://github.com/FileMintApp/FileMint/blob/46882c07d1eee100cb6c200a89e72201c78a36c8/docs/tasks/2026-09-22-open-with-app.md).

- `make verify` passed: 127 Core tests, 12 image tests, 5 public cases, 10 CLI
  regressions, 3 appcast tests and context checks. The unsigned universal app and
  Finder extension built after the final stack/app-icon changes.
- An isolated production settings window added VS Code through the real picker,
  defaulted to submenu, retained main placement when re-added, and removed its last
  entry. JSON readback confirmed bookmark/placement/removal persistence.
- Chinese light/dark and English dark at 840×600 were inspected through native
  screenshots. The final stack entry icon was inspected in Chinese/light. These
  fixtures used their own preferences and did not launch VS Code or run login setup.
- The ad-hoc-signed sandbox fixture ran the production operation coordinator and
  NSWorkspace opening. A separate native app received the full Unicode file/folder
  batch in order; wrong app identity and ordinary-directory app selection were
  rejected. The ticket was single-use, the busy guard released, and source bytes,
  folder and clipboard remained intact. Log: `/tmp/filemint-open-with-native.log`.
- Installed Finder callbacks, visible Finder child icons, actual third-party
  support, external-folder picker cancellation, keyboard-only navigation, Intel
  and macOS 13 runtime remain unrun. No installation, enablement or publication.

## Native UI/UX v1 and image resources — 2026-09-18

Checked on macOS 27.0 (26A428), Apple silicon, `6bf596d` plus the uncommitted
resource/UI worktree. See [the task](tasks/image-resource-tools.md) and
[the approved design](https://github.com/FileMintApp/FileMint/blob/46882c07d1eee100cb6c200a89e72201c78a36c8/docs/design/UI_UX_V1.md).

- `make verify`: 131 Swift tests (119 Core and 12 native image tests), 5 public
  Harness cases, 10 CLI regressions, 3 appcast tests and context checks passed.
  Unsigned Release app/extension build passed for arm64 and x86_64.
- Production settings/views/controllers in an isolated app and preferences store
  were inspected at 900×650 Chinese/light and 840×600 English/dark. Three sidebar
  groups, file-tool disabled states, template editing/cancellation, folder guidance
  and About retained readable controls. No login setup or automatic update task ran.
- With the fixture's Finder resource master off, the main-app picker selected its
  synthetic `Mountain.png`; the real coordinator/panel saved a 1600×1000 JPEG.
  The saved Finder resource preference remained false.
- The native New File panel accepted `界面验收.md`, multiline Chinese and literal
  `{{year}}`; Command-Return created the file and its UTF-8 bytes were verified.
- Six production image panels ran in Chinese/light and English/dark using only
  fixture images. All completed two-image batches. Oversized stitch recovery,
  OCR clear/retype, source preservation and result handling passed. Final run:
  `/private/tmp/filemint-design-resource-final.log`.
- AppKit view-cache exports miss SwiftUI layers and were not used as visual proof;
  live native screenshots and accessibility readback were used instead.
- The installed application was not replaced. Finder's installed callback, actual
  sandbox source/output grants, Intel execution and macOS 13 runtime remain unrun;
  these observations do not substitute for those scenarios. No commit or release.

## Desktop aliases — 2026-09-18

Checked on macOS 27.0 (26A428), Apple silicon, `41067c3` plus the desktop-alias
worktree. See the [task and official sources](tasks/desktop-aliases.md).

- Final automated verification passed: 112 Swift tests, 5 Harness cases, 10 CLI
  regressions and 3 appcast tests. Unsigned universal app/extension build passed.
- Production settings view: the opt-in alias checkbox, placement picker and blue
  symbol were inspected in Chinese/light and English/dark at minimum detail width.
  Main-menu placement changed successfully; master off disabled alias controls
  while preserving their values.
- An isolated, ad-hoc-signed sandbox fixture compiled the production coordinator.
  Its source and synthetic Desktop were initially inaccessible. Cancelling the
  source picker left zero outputs. Authorizing both exact fixture folders made
  two aliases. Relaunching and repeating reused saved bookmarks without pickers,
  making `Folder 2` and `报告 2.txt`; both original fixture contents were unchanged.
- Finder displayed the native arrow. Get Info identified the folder output as
  “替身” and showed the correct original; opening it displayed the original child.
- The isolated fixture did not replace the installed app. A later clean arm64
  Debug build `0.5.6 (14)` was installed at `/Applications/FileMint.app`; the
  installed settings page showed the opt-in `发送替身到桌面` switch and placement
  picker without changing preferences. The actual Finder extension callback,
  real Desktop destination and removable volumes were not exercised.
  Rollback archive: `build/local-install-backups/20260918-174004-desktop-alias-debug-clean/FileMint-before-debug.zip`.
- The four aliases created by the disposable fixture were removed from
  `build/desktop-alias-native.iS7cSz/Desktop`; no test aliases remain there.
- Logs and disposable fixture sources are in `build/desktop-alias-evidence/`.

## File tools settings polish — 2026-09-18

Checked on macOS 27.0 (26A428), Apple silicon, `559fc8f` plus the UI-polish
worktree. The isolated native fixture compiled the production settings view and
shared tool images without loading or saving the owner's preferences.

- All five expanded tool sections, native checkboxes and placement/deletion
  controls were inspected in Chinese/light and English/dark, including the
  632-point detail area corresponding to the app's 840-point minimum width.
- Module off kept every section visible and grayscale. Accessibility reported
  all child controls disabled; attempted pointer/keyboard changes to checkboxes,
  menu location and deletion mode left fixture JSON unchanged. Child-only
  disablement kept its enable checkbox available. Custom move location and
  deletion mode survived module off/on.
- All five shared symbols rendered colored, non-template images at 16 and 20
  points. The compiled Finder adapter assigns these at either menu level and
  retains the pending-move icon in its submenu. This is not installed Finder
  menu/highlight verification; the existing app/extension were not replaced.
- The follow-up Debug install at `/Applications/FileMint.app` was inspected in
  Chinese/light appearance. Menu-position values now use system control text
  color, and the selected File & Folder Tools sidebar row has a slightly stronger
  mint surface while retaining its fine outline. The previous installed package
  is recoverable from `build/local-install-backups/20260918-165507-file-tools-ui-tweak/`.
- `make verify` passed: 104 Swift tests, 5 public cases, 10 CLI regressions and
  3 appcast tests. The unsigned universal app/extension build also passed.

See [the task record](https://github.com/FileMintApp/FileMint/blob/46882c07d1eee100cb6c200a89e72201c78a36c8/docs/tasks/file-tools-ui-polish.md) for local evidence and limits.

## 0.5.5 signed and notarized release — 2026-09-18

Published FileMint 0.5.5 (13) from source tag v0.5.5 at commit
846f128ec8da4a47f0e2cd01ddd5c886f0da6a1d.

- The release process reran context, Core, harness, CLI and appcast verification:
  97 Swift tests in 9 suites, 5 JSON harness cases, 10 CLI regressions and
  3 appcast tests passed. The base-aware Chinese and English website build,
  unsigned universal candidate build and Sparkle driver verification also passed.
- The locally built universal DMG, main app, Finder extension and embedded Sparkle
  helpers passed Developer ID validation. Apple notarization submission
  12215c00-123f-4332-b449-1c3bb7c1f31e was Accepted; stapling, mounted-image
  validation, final SHA-256 and appcast signature validation passed before upload.
- GitHub Release v0.5.5 contains the notarized DMG, its checksum and appcast.
  All three downloaded assets matched the local release files byte-for-byte.
  CI, Pages deployment and the published-release verification job succeeded; both
  public website homepages returned HTTP 200.
- The signed package was not installed over the owner’s existing app, and full
  signed Finder/Sparkle runtime acceptance remains unrun. This release record
  does not represent build or artifact checks as proof of those native scenarios.

See [the 0.5.5 release record](RELEASE_VERIFICATION_0.5.5.md) for exact assets,
hashes, release links and runtime limits.

## Finder tools menu icons — 2026-09-18

Checked on macOS 27.0 (26A428), `9bbc850` plus the existing file-tools worktree
and the menu-icon changes. The tools root uses `wrench.and.screwdriver` with a
mint/blue palette; the pending-move root uses `arrow.right.square` with a
mint/teal palette. Both resolve through the actual `menuIcon` helper as 16 × 16
non-template images. An isolated AppKit rendering of both icons with their
Chinese labels was inspected in light/dark appearances.
`make verify-context` and the unsigned universal `make build` passed. This was
an appearance-only change; Core tests were not rerun at that point.

## Debug build installation and Finder menu acceptance — 2026-09-18

Built the current worktree as an arm64 Debug app with ad-hoc local signing,
`get-task-allow`, App Sandbox and Hardened Runtime disabled, then installed it
at `/Applications/FileMint.app`. The previous installation is recoverable from
`build/local-install-backups/20260918-debug-menu-icons/`.

- The installed app and embedded Finder extension passed deep strict signature
  verification and report version `0.5.4 (12)`. Their main executable bytes match
  the Debug build output.
- After restarting Finder, the Documents background context menu showed New File
  and its format entries. A selected-directory context menu showed File & Folder
  Tools with Copy Names, Copy Paths and Move File / Folder. PluginKit reports one
  FileMint extension, from `/Applications/FileMint.app`.
- The temporary Move Selected Items Here action was not prepared during this
  install check, so no pending move state was created. Its two icon symbols were
  already verified in the isolated light/dark rendering above.
- `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer make verify` passed
  97 Swift tests, 5 harness cases, 10 CLI regressions and 3 appcast tests. The
  installed app is running for manual acceptance; release signing and notarization
  are outside this Debug install.

## Colored Finder menu icons Debug update — 2026-09-18

Changed the two Finder root icons to palette-colored, non-template SF Symbols:
mint/blue for File & Folder Tools and mint/teal for Move Selected Items Here.
Both remain 16 × 16. The arm64 Debug build was installed at
`/Applications/FileMint.app`; the previous monochrome install is recoverable from
`build/local-install-backups/20260918-color-menu-icons/`.

- After restarting Finder, the actual selected-file context menu showed File &
  Folder Tools with Copy Names, Copy Paths and Move File / Folder. The installed
  FileMint extension was the only PluginKit registration.
- No pending move was prepared, so this check did not change the user's pending
  move state. The move icon was verified through the same palette helper and the
  isolated AppKit rendering.
- `make verify-context`, the arm64 Debug build, and
  `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer make verify` passed.

## Installed Debug Finder menu recovery — 2026-09-18

Checked on macOS 27.0 (26A428), with installed Debug 0.5.4 (12) at
`/Applications/FileMint.app`; source checkout was `9bbc850` plus existing
file-tools worktree changes. No build or installation was performed in this check,
so exact source-to-installed-binary correspondence was not established.

- Reproduced: the Documents background context menu had no FileMint New File
  entry. PluginKit listed exactly one enabled FileMint extension at the installed
  path, but its process was absent. Strict signature verification passed and the
  installed extension retained its App Sandbox entitlement.
- System logs showed the Finder-hosted extension received SIGTERM at 10:14:11
  and Finder lost its connection. The sender of that signal was not established.
  Separate sandbox-rejection logs referred to an unsigned Release build under
  DerivedData, not the installed Debug extension.
- Recovery passed: `killall -TERM Finder` restarted Finder; the installed
  extension process returned. The actual Documents background context menu then
  showed New File and its custom, text, Markdown, JSON, HTML, CSS and Shell items.
  PluginKit still listed exactly one enabled installed extension.
- No application code, preferences or extension enablement was changed. File
  creation, desktop menus and recurrence after another Debug replacement were
  not tested. Automated tests/build were not run for this runtime recovery.

## Settings sidebar and native layout — 2026-09-17

Subsequent local-install check on the same date: at the user's explicit request,
the arm64 Debug build was installed at `/Applications/FileMint.app` and opened.
Both app and Finder extension processes were observed at that installed path,
with exactly one enabled extension registration. Ad-hoc signatures passed strict
deep verification; both targets retain App Sandbox and get-task-allow. This
development build is signed without Hardened Runtime because its ad-hoc Debug
dylib was rejected by the release-style library validation. No system security
setting or release signing configuration was changed. The preferences JSON hash
was unchanged. The prior installed app is archived locally at
`build/local-install-backups/20260917-175149/FileMint-installed.zip`; the same
directory contains the installation record and build log. Debugger attachment,
complete Finder creation and public-release notarization were not tested.

Checked on macOS 27.0, Apple silicon, at `73e02f5` plus the settings-navigation
worktree changes. This is local development evidence, not release acceptance.

- Final `make verify` passed 83 Swift tests, 5 JSON cases, 10 CLI regressions
  and 3 appcast tests. The unsigned universal app build passed. Logs are retained
  locally under `build/settings-preview/`; no signed installer was produced.
- The actual built app was opened in Chinese/light appearance: settings pages,
  template actions and the expanded/scrollable Full Disk Access guide were
  inspected. The app's About menu selected About in the same settings window.
  The sidebar New File action opened its directory picker; cancelling returned
  to settings. No file was created and no settings toggle was changed during QA.
- An isolated native preview compiled the actual page views with in-memory
  fixture models, without preferences storage, bookmarks, Finder registration
  or network operations. At 840×600, English/dark template actions, creation
  settings, About and the editor sheet were readable; Escape cancelled editing.
- After the user's visual feedback, the final sidebar used a continuous
  background, subdued mint selection and a thin mint keyboard focus outline.
  Chinese and English dark layouts were inspected; Down moved from Creation
  to Templates & Types, and accessibility exposed the selected page button.
- The fixture is layout/interaction evidence only. Real persistence, login-item
  changes, updater installation and signed/installed Finder cold-launch/window
  isolation were not rerun. macOS 13 retains the system focus indicator and its
  native appearance was not tested on that OS. No release was published.

See [the settings task](https://github.com/FileMintApp/FileMint/blob/46882c07d1eee100cb6c200a89e72201c78a36c8/docs/tasks/2026-09-17-settings-navigation.md) for scope and
remaining release checks.

## Automatic update checks and extension guidance — 2026-09-17

Published 0.5.4 (12) subsequently passed local Developer ID signing, Apple
notarization and stapling, downloaded-asset comparison and GitHub release
verification. See [the 0.5.4 release record](RELEASE_VERIFICATION_0.5.4.md) for
the exact source commit, submission ID, checksum and runtime scope.

- General now has a default-on automatic update switch. Attempts persist across
  launches and are spaced at least seven days apart; the first overdue check
  waits at least 60 seconds. Manual checks remain usable with the switch off.
  Release discovery shows an in-app/menu indication without a download or window.
- Apple public documentation and a DTS response were reviewed; the bundled
  extension's loading and user enablement are separate. The app remains
  sandboxed and uses status plus system settings guidance. Sources and the
  supported boundary are in `FINDER_EXTENSION_ENABLEMENT.md`.
- Initial `make verify` and `make build` attempts were blocked by the machine's
  unaccepted Xcode license (exit 69). Command Line Tools also failed with a
  PackageDescription linker error. After the user completed Xcode setup,
  Xcode 27.0 (27A266a) passed its first-launch check. No system setting or license
  was changed by the agent.
- The normal `make verify` command then passed all **60 tests in 5 suites** and
  all **5 JSON harness cases** using `/Applications/Xcode.app/Contents/Developer`.
  `make build` with `CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO` succeeded.
  Both the app and Finder extension contain arm64 and x86_64; their versions
  match, and the accessory-launch flag, Finder extension metadata and bundled
  license were checked. This is an unsigned local build, not a signed release,
  notarized installer or completed installation. Global `xcode-select` still
  points to Command Line Tools; the Makefile selects Xcode for these commands.
- Independent validation used the installed Swift compiler directly with its
  matching SDK, writing artifacts to `/tmp/filemint-validation`: all Core sources
  compiled; all **60 Swift Testing tests in 5 suites** passed; all **5 JSON harness
  cases** passed. The app, shared UI and Finder status bridge passed Swift 6
  type checking. Existing download-closure capture warnings remain.
- A temporary native smoke executable compiled the actual `UpdateModel.swift`
  with in-memory preferences and a controlled mock update client. It exercised
  the real 60-second one-shot timer: no immediate request, exactly one delayed
  check, attempt recorded before completion, cancellation on disabling, manual
  checks with auto off, retained cooldown after toggling, and an in-flight manual
  check unaffected by toggling all passed. It made no network request and did
  not open an installer or change the user's preferences.
- `git diff --check` passed. Packaged-app visual inspection, a real automatic
  GitHub request, and sleep/wake behavior remain native acceptance follow-ups.
  The existing installed app was not replaced, and no release was published.

## Automated verification

Initial 0.5 baseline, 2026-09-14: macOS 26.6.2 on Apple silicon, targeting
macOS 13. Release bundles in this baseline contained arm64 and x86_64 executables.

- 54 Swift Testing tests pass, including Desktop menu destinations, installer quarantine preflight, repeated menu creation, update validation and bilingual About
  text, plus the permission-copy tests and all 5 public JSON harness cases.
- Coverage includes 40 simultaneous creations with distinct payloads, exact
  custom filenames, verbatim UTF-8 and CRLF, dangling symlinks, atomic replacement,
  template/date rendering, single-pass expansion, custom types, preference
  migration/storage, startup defaults, saved off switches, locale resolution,
  expiring one-use requests and captured Finder destinations.
- Release compilation passes. Nested code signatures, both architectures,
  app/extension versions and the bundled license are checked by verify_bundle.sh.
- The DMG passes hdiutil verification. Its SHA-256 manifest uses a portable
  basename. Packaging removes its staging app, preventing residual registrations.

## Native runtime checks

| Scenario | Observed result |
| --- | --- |
| Launch at login | FileMint appeared in macOS Login Items; app switch disabled and re-enabled registration |
| Preference persistence | Startup and menu bar switches remained off after quit/relaunch; restored to on afterwards |
| Permission guide | Button opened Privacy & Security → Full Disk Access; no full-disk permission was automatically granted |
| Folder permission | Test directory was authorized once; later creation after relaunch reused the saved access |
| Custom type | TOML type with starter content saved and appeared in Finder immediately |
| Quick creation | Created Untitled.toml and Untitled 2.toml with correctly rendered names |
| Hidden UI | Quick creation worked with the settings window closed and menu bar item hidden |
| Custom filename/content | Actual UI saved demo.js; on-disk UTF-8 bytes matched pasted Chinese, emoji, multiline JavaScript and literal {{year}} |
| Content editing | Return inserted a newline; Undo restored the prior content; suffix changes preserved edits |
| Format picker | Entering a known suffix then opening the list showed all enabled types |
| Collision confirmation | Cancel was visibly the default button; Return dismissed the confirmation, preserved the draft and left the original bytes unchanged |
| Cancel | Cancelling the remaining draft did not create demo.md |
| Language | Follow System resolved to Chinese; native menus/pickers and application labels localized correctly |
| Old registrations | Removed old 0.1.0 and staging/development copies; refreshed System Settings showed one installed FileMint entry |

## Performance and icon audit

Runtime inspection found and fixed a menu bar binding feedback loop that repeatedly
saved preferences during SwiftUI updates. The setter now rejects unchanged values
and defers system writebacks outside the render transaction. Idle observations
showed 0.0% CPU for the app and Finder extension processes after the fix. This is
an idle observation, not a benchmark for every workload.

File creation performs no background traversal of user folders and no clipboard
polling. File writes and Finder request processing run away from the main thread.
Menu snapshots are bounded; consumed request files were removed as expected.

App/Dock assets, Finder toolbar, menu bar and the colored Finder root mark use
the Folded F identity. The installed extension's real NSBundle image API loaded
the 16-point root mark and both 18-point toolbar/menu marks with alpha. The macOS
icon service returned the updated Folded F for /Applications/FileMint.app, and
no obsolete pinned FileMint path was found in Dock preferences. The application
window also displayed that icon. Direct capture of Dock/context-menu surfaces
was unavailable in the UI driver, so those checks use asset and system-icon
service evidence rather than claiming a captured Dock/menu screenshot.

## Distribution limits

For published version 0.5.1, GitHub workflows built, verified and attested the
DMG; that provenance is not Apple notarization. Future public versions use
local Developer ID signing and Apple notarization, then upload the validated
DMG to GitHub. First-launch and Finder extension approval remain subject to
macOS policy and are explained in INSTALL.md.

Intel execution, reboot/login execution and a clean-Mac first install were not
performed on this host. Universal compilation, native login registration/status,
and the actual runtime checks above are the evidence available here. The final
0.5.1 release download and its attestation were verified separately after publication.

## 0.5.3 protected-folder menus and dynamic home scope (2026-09-14)

- The first 0.5.2 candidate passed 51 core tests but failed user acceptance:
  Documents and the actual desktop background still had no FileMint menu. Its
  targetless-Desktop fallback did not address the cause and has been removed.
  That candidate is not approved for publication, regardless of its Apple result.
- Temporary native diagnostics confirmed that the running extension registered
  Desktop, Documents and Downloads, but only received Downloads observation
  events. A real Documents context menu never called FileMint's menu function.
- Adding the dynamically resolved user home as an observation ancestor produced
  Documents observation and container-menu callbacks. The native Documents menu
  then displayed New File and all enabled types. The user also confirmed that
  desktop, Documents and Downloads menus appeared; they explicitly did not test
  actual file creation. All temporary diagnostics were removed afterwards.
- Menu and quick-ticket validation share the configured folder scope, separate
  from observation roots. A native check with home excluded confirmed that its
  background did not receive a FileMint menu merely because it was observed.
- The user subsequently required menus in their home directory itself. Default
  scope now includes the OS-resolved real user home, using the existing user-ID
  lookup rather than a username, Finder display label or fixed /Users path.
  Old three-folder defaults gain home once; restricted scopes, later removal,
  language and saved bookmarks survive migration.
- The original three-folder JSON was restored before testing the migration.
  Installed 0.5.3 (11) then showed New File both on the home background and on
  a file in home without manually adding a home entry to that legacy JSON.
- Documents → New File… opened the native panel with Documents as its exact
  destination. The test draft was cancelled without writing a file. No additional
  system privacy or folder-bookmark permission was granted during these checks.
- All 54 Swift tests and 5 public harness cases passed. Tests cover different
  usernames, a relocated /Volumes home, old-settings migration and saved removal,
  out-of-scope targets, and ticket-to-file creation in a temporary Desktop.
- The universal Release build, nested Developer ID signatures and bundle checks
  passed. The installed copy is 0.5.3 (11) with one enabled PluginKit registration.
  Clean-Mac notarized-install trust and actual user-folder file creation remain
  separate acceptance items. Public release was initially planned to wait for
  Apple notarization; the owner subsequently authorized a clearly labeled
  one-time 0.5.3 release while the submission remained `In Progress`.
- About and both READMEs retain the verified Special Thanks / 特别感谢 to 阿逼,
  linking to https://github.com/bibinocode for signing and notarization help.

## 0.5.3 notarization accepted after publication (2026-09-15)

- A live `xcrun notarytool info` query using the local `FileMint` Keychain
  profile returned `Accepted` for `FileMint-0.5.3.dmg`, submission
  `11ed351a-020e-4107-bfae-72d0a8daec52`. The response identified the original
  submission creation time as `2026-09-14T09:56:50.589Z`; it did not report the
  later transition time.
- A live GitHub Release query still found the exact 4,177,677-byte asset with
  SHA-256 `712219fe3e3b163baf0fabfec16a78b305ac09311d1eba51a71010ea04c0f6ae`.
  The asset therefore remains byte-identical to the accepted submission. It was
  published before acceptance and has no stapled ticket, but Apple publishes the
  accepted ticket online for Gatekeeper, including already-downloaded copies.
  Offline first-launch behavior and a clean-Mac networked launch remain untested.
- The Release title and body still said `pending` at the start of this follow-up.
  They can be edited in place from `docs/RELEASE_NOTES.md`; the DMG and checksum
  must not be deleted, replaced or re-uploaded. A future version remains the path
  for a distribution with a locally stapled and validated ticket.

## 0.5.3 early signed GitHub release (2026-09-14)

- The owner explicitly requested publication before Apple finished processing
  the existing `notarytool` submission `11ed351a-020e-4107-bfae-72d0a8daec52`.
  Apple reported `In Progress` immediately before publication and again after
  the release checks. The published DMG has no stapled notarization ticket.
  The release title, notes, README and install guide identify this limitation;
  Gatekeeper may block the download. SHA-256 is not notarization evidence.
- The published `FileMint-0.5.3.dmg` is the exact 4,177,677-byte submitted DMG
  from binary source commit `c3d924a81eeb5e2efdb0b637eefe405947593dde`,
  SHA-256 `712219fe3e3b163baf0fabfec16a78b305ac09311d1eba51a71010ea04c0f6ae`.
  Annotated tag `v0.5.3` points to `ab4f8096c8f3796d3f3f4a1ee6c0ef8d3e83eab9`,
  which adds only release documentation and verification scripts; no app or
  package code changed. A local manifest records both commits separately.
- `make verify` passed before and after the release-description change: 54
  Swift tests and 5 public harness cases. The published DMG checksum, disk-image
  integrity, universal app/Finder extension, version/build `0.5.3 (11)`, nested
  Developer ID signatures, hardened runtime and secure timestamps passed local
  checks. The one-time 0.5.3 path explicitly detects the absence of a stapled
  ticket; later release verification still requires one.
- [GitHub Release](https://github.com/FileMintApp/FileMint/releases/tag/v0.5.3)
  is public, stable and Latest with only the DMG and portable `.sha256` assets.
  The downloaded assets matched the local bytes exactly. `make verify-updates`
  passed against the live 0.5.3 release, covering the latest-version response,
  cancellation, retry, size, SHA-256, quarantine and cleanup. It did not install
  or launch the published app.
- [Verify uploaded DMG](https://github.com/FileMintApp/FileMint/actions/runs/34835141335)
  passed after publication, checking the uploaded checksum, universal bundle and
  Developer ID signatures. The job did not claim a notarization ticket or a
  GitHub Actions build attestation. Clean-device Gatekeeper behavior and actual
  user-folder file creation remain unverified. The former automatic
  Accepted-only publisher is paused so the 0.5.3 assets cannot be silently
  replaced after Apple finishes; a newly stapled public build needs a new version.

## Developer ID release preparation (2026-09-14)

- The supplied Developer ID Application certificate for team `8S66M2ZLD5`
  matches the public key in the locally generated FileMint CSR. macOS Keychain
  reports a valid code-signing identity for this certificate and its private key.
- The local `.cer` in `Config/Signing` has the same SHA-256 as the supplied file
  and is ignored by Git. It is not a signing private key.
- `make verify` passed before the distribution workflow change: 48 Swift tests
  and all 5 public harness cases.
- A disposable `0.5.99` Release package built both architectures and passed
  `verify_bundle.sh`. The Finder extension, main app and DMG each passed strict
  Developer ID signature checks for the intended identity and team, hardened
  runtime where applicable, and secure timestamps. `hdiutil verify` accepted
  the DMG. It was submitted to Apple as `fb386d9a-0ac0-4491-9c2a-1236c2c403c9`;
  at 2026-09-14 16:44 China time, Apple still reported `In Progress`. This test
  DMG is not a public release, and its notarization has not yet been verified.
- The exact identity was exported to an encrypted local `.p12`; its generated
  password is stored in the login Keychain. No signing identity was uploaded to
  GitHub. The empty `release-signing` environment created during exploration was
  removed after the decision to build locally; it had no secrets or deployments.
- The supplied Apple Team API key was parsed locally and validated by Apple's
  notary service, then stored in a local `notarytool` Keychain profile named
  `FileMint`. No notarization credential was added to GitHub.

## Full Disk Access guidance follow-up

Checked locally on 2026-09-13 after the report that the guide did not change
after permission was enabled:

- System Settings → Privacy & Security → Full Disk Access showed FileMint.app
  switched on. No privacy switch was changed during this verification.
- The old app only displayed setup instructions; it did not query this system
  permission. The revised guide says the system switch is authoritative,
  explains both enabled and off/missing cases, and explicitly says its continued
  visibility does not mean access is denied.
- Chinese and English native UI screenshots showed the full guide, folder list
  and folder actions without clipping. Saved folder authorization has its own
  label. The original Follow System language preference was restored afterwards.
- The confirmation button opened the Full Disk Access pane. Returning to the app
  retained the neutral explanation rather than manufacturing an enabled state.
- `make verify`, universal Release compilation, nested signatures and
  `verify_bundle.sh` passed. The verified app replaced the local
  `/Applications/FileMint.app` and was reopened with the new guide visible.
  Re-entering the system privacy pane still showed FileMint.app switched on.
- Temporary build registration was removed; PluginKit reported one enabled
  FileMint Finder extension, from `/Applications/FileMint.app`.

This verifies the visible macOS switch and the app's explanatory UI, not an
in-app Full Disk Access detection API or unrestricted access to every file.
Apple describes the independent sandbox and privacy restrictions, and the lack
of a TCC API surface, in [On File System Permissions](https://developer.apple.com/forums/thread/678819).
This follow-up updated the local app only; published DMG assets were not rebuilt
or republished as part of this change.

## About, online updates and creation-window isolation

Checked locally on 2026-09-13:

- `make verify` passed before the work (35 tests and 5 harness cases) and after
  implementation (46 tests in 4 suites and 5 harness cases). New coverage checks
  numeric versions, no downgrades, stable-only releases, exact repository/asset
  URLs, redirect hosts, absent/invalid checksums, mismatches and requested credits.
- `make verify-updates` used the actual app client against the public v0.2.0
  release. It received download bytes before cancellation, removed the partial
  download, retried successfully, checked all 3,946,055 bytes and SHA-256, and
  confirmed quarantine metadata. Temporary smoke artifacts were removed.
- Native About showed the installed version/build, `© XiaoDaiGua-Ray` and
  `XiaoDaiGua-Ray · GPT-Astra`. Chinese layout was visually inspected. Both
  languages' strings are covered by unit tests. The page's update button and the
  application-menu command returned the real up-to-date result for 0.2.0.
- A temporary build numbered 0.1.99 exercised the complete UI upgrade path
  against the real 0.2.0 release: available version and size, download progress,
  verification, installation guidance and Reopen Installer. Finder visibly
  opened the DMG containing FileMint.app, Applications and LICENSE.txt. The
  published app was not installed; the test disk image was ejected afterwards.
- Settings now has an explicitly owned, non-restorable AppKit window. A real
  Finder cold launch delivered the creation URL before did-finish-launching,
  with `NSApplication.launchIsDefaultUserInfoKey == false`; only the creation
  panel opened. A request with settings already closed behaved the same way.
- Repeating New File with an existing draft preserved its filename and focused
  the same panel. Cancelling left no visible app windows. Explicit app reopening
  still opened settings. The user's existing hidden-menu-bar preference remained
  off throughout, so these checks also cover that configuration.
- The UI driver reopens apps when asked to inspect an app with no windows. A
  temporary event-only diagnostic distinguished that driver action from a Finder
  URL: it reported a reopen with no visible windows after cancellation. These
  diagnostics recorded no paths/content and were removed from the implementation.
- Final `make package` rebuilt the normal 0.3.0 (3) version, validated the universal
  app and nested signatures, created a valid DMG and passed the portable SHA-256
  manifest check. The packaging staging directory was removed. The final app
  replaced the temporary 0.1.99 build in `/Applications/FileMint.app`, passed
  `verify_bundle.sh` there and reopened on About. Startup stayed enabled, the
  menu bar stayed hidden, and the Follow System language setting was preserved.

The tagged release workflow independently rebuilds, verifies and attests the
final uploaded bytes before publishing. No clean-Mac install, Intel execution or
macOS 13 runtime was performed in this follow-up; universal compilation targets
macOS 13+. The end-to-end update check used a test version number rather than
publishing a fake remote update.

## Dock lifetime and Finder menu disappearance

Checked locally on 2026-09-13 after the user's clarification that the Dock icon
belongs only to the settings window:

- The installed app's crash report at 14:05:22 showed `EXC_BREAKPOINT` in
  `FinderActions.open(_:activate:)` on `com.apple.launchservices.open-queue`.
  The callback inherited main-actor isolation and trapped even on success,
  terminating the extension after it had handed the request to the app. It is
  now explicitly `@Sendable`; only error presentation hops to the main actor.
  Apple's [NSWorkspace callback contract](https://developer.apple.com/documentation/appkit/nsworkspace/open(_:withapplicationat:configuration:completionhandler:))
  documents execution on a concurrent queue.
- The main app now launches with `LSUIElement = true`. Opening settings or About
  switches to `.regular`, and closing the settings window switches back to
  `.accessory`. Minimizing keeps `.regular` so settings remains reachable.
  A creation panel on its own does not change the policy or open settings.
- `make verify` passed before the change (46 tests) and after it (47 tests),
  plus all 5 public harness cases. The new test runs five independent menu
  snapshots through ticket consumption and actual file creation, checking
  incremented names, no replay and request cleanup. Universal Release build,
  ad-hoc nested signatures and `verify_bundle.sh` passed; bundle verification
  now requires the main app's accessory-launch flag.
- Native Finder background and file context menus were inspected through the
  accessibility tree. A disposable directory required its first folder
  authorization; the creation panel handled that flow without opening settings.
  Subsequent quick actions created `Untitled 2.txt` through `Untitled 5.txt`.
  All five files were checked on disk, each with the expected empty content.
  Fresh context menus continued to show FileMint after each action, and the
  same Finder extension process survived all app-launch completions.
- The live macOS `NSRunningApplication.activationPolicy` was `.accessory` after
  quick creation, with only the custom creation panel, and after closing
  settings. It was `.regular` with settings open and minimized. Creating again
  after closing settings kept `.accessory`. This is system runtime state
  evidence, not a captured Dock screenshot.
- Both quick and custom Finder routes were exercised from a cold main-app
  launch. Custom cold launch showed only the creation panel; cancellation kept
  settings closed. For this check the app process was confirmed absent first,
  and its activation policy was read before selecting it in the UI driver:
  inspecting a stale app handle while launch is pending can itself reopen
  settings and must not be attributed to the Finder request.
- No new Finder extension crash report appeared. The verified bundle replaced
  `/Applications/FileMint.app`; PluginKit reported one enabled registration,
  from that installed app. The temporary test-folder authorization was removed,
  and decoded preferences exactly matched their pre-test values, including the
  hidden menu bar, enabled login item, language and original folder bookmarks.

This follow-up updates the local app and source. Existing DMG files and published
GitHub release assets were not rebuilt or republished. The native checks ran on
this Apple silicon host; no Intel, macOS 13 or clean-Mac runtime claim is made.

## 0.4.0 release preparation

Checked locally on 2026-09-13 for the 0.4.0 release:

- The source defaults are `MARKETING_VERSION = 0.4.0` and
  `CURRENT_PROJECT_VERSION = 4`. The main app and Finder extension generated
  from the Release build both report version `0.4.0`.
- `make verify` passed: 47 Swift tests across four suites, including repeated
  Finder menu creation, and all five public JSON harness cases.
- `APP_VERSION=0.4.0 BUILD_NUMBER=4 make package` built a universal,
  ad-hoc-signed DMG. Nested-code verification, both architecture checks and
  the `LSUIElement` bundle assertion passed. `hdiutil verify` accepted the
  DMG, and its portable checksum was
  `12077691867d094f18b64f563f090183cc5303e2ad33bdde372264886019f654`.
- The release tag workflow rebuilds from this committed source, creates and
  verifies a distinct final DMG, creates a GitHub artifact attestation, and
  publishes the final checksum. The published asset's checksum and attestation
  are verified after that workflow completes; local and CI DMG bytes are not
  expected to match.

## 0.4.0 published release

Verified after publication on 2026-09-13:

- [GitHub Release v0.4.0](https://github.com/FileMintApp/FileMint/releases/tag/v0.4.0)
  is a non-draft, non-prerelease latest release for commit `9f663ea`.
- The [Release workflow](https://github.com/FileMintApp/FileMint/actions/runs/34743063797)
  completed its build, attestation and publication job successfully in 2m15s.
- The published `FileMint-0.4.0.dmg` is 4,263,439 bytes and its published
  SHA-256 is `6e6595c213e0d628c2cf3834ec41c2c9b50dc237f90349061f741c2368728031`.
  A fresh release download passed `shasum -a 256 -c` and `hdiutil verify`.
- `gh attestation verify FileMint-0.4.0.dmg --repo FileMintApp/FileMint`
  completed successfully against that downloaded DMG.

## GitHub 0.4.0 reinstall and competing development registrations

Investigated on 2026-09-13 after a report that the GitHub DMG still lost its
Finder menu after creation:

- The user-provided `Downloads/FileMint-0.4.0.dmg` and a fresh GitHub download
  both matched the published SHA-256 above. The release was built with Xcode
  16.4 and reports build 3; the earlier local build used the newer local Xcode
  and build 4. Version labels alone do not identify the active extension copy.
- At 14:41:04, `launchd` explicitly reported an attempt to bootstrap the same
  Finder extension from two paths: an existing `build/DerivedData/.../FileMint.app`
  and a conflicting `/Applications/FileMint.app`. It retained the development
  path. At 14:41:12, PluginKit removed the extension instances and Finder logged
  an interrupted connection. There was no new Swift crash report for this event.
- The release preparation had created and registered another development app
  after the previous cleanup. Both that app and the standalone build extension
  were saved as ZIP backups, unregistered where present, and removed from the
  discoverable build directory. The installed app was restored from the exact
  published DMG; main-app and extension executable bytes were compared with it.
- Real Finder checks with the GitHub app created `Untitled.txt` through
  `Untitled 10.txt`, plus a custom file containing exact Unicode and literal
  `{{year}}` text. Background and file context menus remained available after
  creation. All processes inspected pointed to `/Applications/FileMint.app`,
  and PluginKit listed one installed registration. No new extension crash
  report appeared. The same installed extension instances survived the checks.
- Packaging now owns a fresh temporary build under `build/package-work.noindex`.
  Its exit handler unregisters only those temporary app/extension paths and
  removes the temporary directory. `make build` retains its separate development
  output. A full successful package and a deliberately failing signing attempt
  both left no temporary bundle or registration, while the installed app kept
  working through five more consecutive quick creations. The failure test used
  a nonexistent signing identity and failed at signing as intended.
- `make verify` passed before and after: 47 tests and 5 public harness cases.
  Release compilation and successful DMG packaging passed. Test folder access
  was removed afterwards; the decoded preferences matched the values before
  this round's folder authorization. Preferences had been removed during the
  user's uninstall, so this round began with fresh application defaults.
- In-app updates download and verify a DMG, then open it for manual replacement.
  They do not copy an app into the development directory. Their old handoff text
  omitted ejecting the installer volume; the revised Chinese and English text
  adds ejecting it and reopening the installed copy from Applications. Cache
  deletion is not an eject operation, and an open installer is not proof of a
  completed installation. This is a separate handoff gap, not the development
  path conflict proven by the system log.

The installed and tested app remains the original published 0.4.0. These build
workflow and instruction changes do not replace existing GitHub release assets
or claim to add an automatic installer. The updated in-app text will ship with
the next application release.

## 0.5.0 release preparation

Prepared on 2026-09-13:

- The application version and local packaging defaults are now `0.5.0` (build 5).
  The Release workflow continues to use its run number for the published build.
  This release includes the isolated packaging cleanup and bilingual installer
  ejection guidance described above; installation still requires manual app
  replacement.
- `make verify` passed before and after the version update: 47 Swift tests and
  all 5 public harness cases. `APP_VERSION=0.5.0 BUILD_NUMBER=5 make package`
  passed universal build, nested ad-hoc signatures, bundle checks and DMG
  verification. Its local checksum is
  `5b4acae4d6bb06f8127870cb717607f75f67b9987e56a09b4787c27286915e91`.
- Packaging removed its temporary directory and extension registration.
  PluginKit still listed only `/Applications/FileMint.app` version `0.4.0`.
  The installed main-app and extension executable SHA-256 hashes were unchanged,
  preserving the user's requested baseline for testing the online update.

## 0.5.0 published release and update-client verification

Verified on 2026-09-13:

- [Release v0.5.0](https://github.com/FileMintApp/FileMint/releases/tag/v0.5.0)
  is the latest non-draft, non-prerelease release. Tag `v0.5.0` points to
  `ca9c2a9578fe96f96c88afa2fa105657493e768c`.
- The [Release workflow](https://github.com/FileMintApp/FileMint/actions/runs/34757935781)
  completed successfully in 1m46s. The published app is `0.5.0` (build 4).
- The public DMG is 4,263,537 bytes with SHA-256
  `7b6d2d72cc95c4f09a6bf65ac72e0335ffc0faffe10a47dde9e89591d5136969`.
  A fresh download matched its checksum file and the GitHub asset digest.
  Attestation verification passed with the exact release source digest,
  `refs/tags/v0.5.0` and the repository's Release workflow as constraints.
- The downloaded DMG was mounted read-only without opening Finder or running
  its app. `verify_bundle.sh` passed the nested signatures, universal binaries,
  matching app/extension versions and accessory-launch flag. The volume was
  ejected immediately after inspection.
- The same `UpdateClient` and update policy used in 0.4.0 returned the public
  0.5.0 update when checked with current version `0.4.0`. `make verify-updates`
  then passed the live same-version check, cancellation after receiving bytes,
  partial-download cleanup, full retry, checksum/size verification, quarantine
  preservation and installer cleanup.
- No app was installed during these checks. The local GitHub 0.4.0 app and its
  extension remain the user's baseline for their manual online-update test.
  These client and artifact checks do not claim completion of the user's
  Finder replacement/ejection/relaunch flow.

## 0.5.1 sandbox download authorization fix

Investigated and checked on 2026-09-13 after the user completed a real in-app
0.4.0 → 0.5.0 download and Finder replacement:

- The installed app was version 0.5.0 (build 4), executable permissions were
  correct, and strict nested code-signature verification passed. The cached DMG
  matched the published 4,263,537-byte artifact and SHA-256. The failure was not
  damaged download bytes: the installed executable had quarantine `0387`, and
  the kernel denied execution as created without user consent. `spctl` reported
  “File created by an AppSandbox, exec/open not allowed”.
- A real sandboxed diagnostic reproduced `0086` after writing into private
  cache and `0287` after adding download metadata. Selecting the destination
  through NSSavePanel instead produced `0082` after writing and `0283` after
  download metadata, including with atomic writes. Apple's [DTS explanation](https://developer.apple.com/forums/thread/767612)
  identifies the sandbox no-user-consent bit as an execution block separate
  from ordinary Gatekeeper approval.
- The user installation was recovered by downloading the same public artifact
  with system save authorization, copying it with Finder and ejecting the
  installer. The recovered app retained internet quarantine (`0383`), matched
  the source executable bytes and opened normally. No quarantine attributes,
  sandbox restrictions or Gatekeeper protections were removed.
- The production updater now gets a save-panel destination before downloading,
  uses cache only for partial download and verification, and atomically writes
  fresh verified bytes to the authorized URL. It does not move cache quarantine
  into the user's installer. Saved installers retain their checksum proof and
  are revalidated before every open. A known execution block or changed saved
  file prevents opening; completed user-saved files are not automatically deleted.
- `make verify` passed before the change (47 tests) and after it (48 tests), plus
  all five harness cases. `make verify-updates` passed cancellation after bytes
  arrived, preservation of an existing destination, cache cleanup, full retry,
  normal quarantine and rejection of a modified saved installer on reopening.
- The new interactive sandbox harness uses the actual production UpdateClient.
  It rejected an unapproved container save, started no download after cancelling
  the system save panel, and saved/validated the public installer with quarantine
  `0283` after save-panel confirmation. It has the existing sandbox/network/
  user-selected-file permissions, with no executable-writing entitlement.
- A temporary, unpublished build numbered 0.4.99 (600) then exercised the full
  FileMint About interface against public 0.5.0. Cancelling the save panel left
  the available update intact. Confirming a destination showed progress, verified
  and opened the DMG, and offered Reopen Installer. The on-disk installer matched
  the public hash and had quarantine `0283`. Both temporary test volumes were
  ejected after the test; the 0.4.99 build is not a release.
- Local 0.5.1 (build 6) universal packaging and nested signatures passed, with
  DMG SHA-256 `c3e5ef7d7204fd77ba90ac07270d364f45b8dffcac5e90be6d5575d3b88ea783`.
  Build and staging app registrations were cleaned by the packaging exit handler.

These checks supersede the earlier assumption that non-sandboxed update smoke
tests could validate the installed application's download-to-launch behavior.
The old 0.3.0–0.5.0 updater cannot acquire this fix before replacing itself;
release/install instructions require a fresh browser download for that upgrade.

## Published 0.5.1 installation verification

- [Release v0.5.1](https://github.com/FileMintApp/FileMint/releases/tag/v0.5.1)
  was published from `47ae1ebcd7d2ed81c1f21a530cdb229dac906287` by the successful
  [Release workflow](https://github.com/FileMintApp/FileMint/actions/runs/34760784869).
  Its public DMG is 4,288,842 bytes with SHA-256
  `e03889baa63f62653ed098ef61a1d3dc835e5451d0d71599aefd7d59e029aa08`.
- The actual sandbox regression client downloaded that public release through
  a confirmed system save dialog into `Downloads/FileMint-0.5.1.dmg`. Quarantine
  was `0283`. The public checksum and an attestation constrained to the exact
  release tag, commit and Release workflow passed.
- Strict nested signatures, universal architectures and app/extension versions
  passed on the mounted public bundle. Finder then replaced the installed app;
  the installed executable matched the mounted original bytes. The volume was
  ejected before launch. No quarantine flag was removed or rewritten.
- The installed app retained normal internet quarantine (`0383`, then `03c3`
  after launch). The running LaunchServices record reported 0.5.1 (build 5),
  the process finished launching, and its native creation panel was visible.
  A user-owned draft in that panel was left untouched.
- PluginKit listed one enabled 0.5.1 extension under `/Applications/FileMint.app`.
  Diagnostic processes had exited; their temporary builds, unpublished 0.4.99
  installers and test caches were cleaned up. The public 0.5.1 installer remains
  in Downloads. Existing app settings were not reset.


## 2026-09-22 — Creation workflow implementation, isolated fixtures

Worktree based on `4788db0`, macOS 27.2 / Apple silicon, Xcode. These observations
cover the development worktree, not the installed Finder extension or a release.

- [Clipboard image task](https://github.com/FileMintApp/FileMint/blob/46882c07d1eee100cb6c200a89e72201c78a36c8/docs/tasks/2026-09-22-clipboard-image.md): native synthetic
  PNG preview, 1600×1000 output, identical numbered copy and cancel-without-write;
  real PNG/TIFF encoding and alpha/orientation regression coverage.
- [Multiple-template task](https://github.com/FileMintApp/FileMint/blob/46882c07d1eee100cb6c200a89e72201c78a36c8/docs/tasks/2026-09-22-multiple-templates.md): same-suffix
  choices, persisted format default, independent name/content, exact native
  meeting-note output. Tab/Shift-Tab cycles through text/image controls, skips
  disabled controls and preserves content; Cmd-Return still creates.
- [Office-template task](https://github.com/FileMintApp/FileMint/blob/46882c07d1eee100cb6c200a89e72201c78a36c8/docs/tasks/2026-09-22-document-templates.md): native DOCX/XLSX
  import, managed reference readback, exact-byte native creation and numbered
  output. Independent document readers verified text, formatting and a formula.
  Chinese/light and English/dark surfaces inspected; template settings fit 840×600.
- Final `make verify`: 137 Core + 13 image tests, 5 public cases, 10 CLI and 3
  appcast tests passed (`/tmp/filemint-final-verify.log`). Unsigned universal
  build passed (`/tmp/filemint-final-build.log`).
- Installed Finder callbacks, sandbox permission cancellation, macOS 13/Intel
  runtime and Microsoft Office runtime remain not run. No installation, Developer ID signing,
  commit or publication was performed.

## 2026-09-23 — Published 0.5.10

The [0.5.10 release verification](RELEASE_VERIFICATION_0.5.10.md) records the
clean tagged build, Accepted Apple notarization, stapled DMG, downloaded GitHub
asset comparison, successful CI/site/release jobs and native acceptance. An
isolated copy of public 0.5.9 upgraded through the production About UI and
public feed to 0.5.10 (18), replacing and relaunching at the same temporary
path. The user's `/Applications/FileMint.app` remained at 0.5.9; installed
Finder refresh, Intel/macOS 13 and managed-device paths remain untested.

## 2026-09-24 — Published 0.6.0

The [0.6.0 release verification](RELEASE_VERIFICATION_0.6.0.md) records the
Accepted and stapled arm64-only candidate, exact published asset comparisons,
successful source/release/Pages workflows, and public 0.5.10 → 0.6.0 update.
The original `/Applications/FileMint.app` and loaded Finder extension remained
at 0.5.10. Installed 0.6.0 Finder callbacks, Intel and macOS 13 runtime, and
managed-device authorization remain unverified.

## 2026-09-28 — Full-review fixes and isolated favorites QA

Tested `684dba2` plus the existing favorite-location repair and this worktree's
[review fixes](tasks/2026-09-28-review-fixes.md). No installed app was replaced.

- `make verify` passed: 164 Core tests, 14 image tests, 5 public Harness cases,
  10 CLI checks, and appcast/release/notarization/signing/context checks. New cases
  cover ordinary-quit busy states, preserved POSIX permission errors, extreme
  template ranks, serialized off-main catalog edits, cleared recent entries and
  notarization recovery before/after stapling. Apple commands were local stubs.
- Unsigned Release app and Finder extension build passed. Move and Open with App
  sandbox QA entrypoints compile and sign their isolated fixtures again; their
  interactive authorization/receiver flows were not rerun here.
- `make verify-favorite-model` passed with a private 1,000-entry catalog, concurrent
  edits, atomic name/group changes, policy rejection, damage backup/reset and busy
  guard release. It does not read real preferences or favorite catalogs.
- Isolated native UI (`build/design-ui-harness.noindex/run.UAlSEC`, then the final
  `run.KEV5TR`) confirmed clearing Recent preserves All, pinning updates the row,
  and name/group editing saves both values. Quick-search QA exposed position-ID
  row reuse; after switching to UUIDs, searching `Lake` showed only `Lake.png`,
  Return closed the palette and Finder selected that exact fixture file. Saved
  catalog readback confirmed its locate timestamp and subsequent name/group edit.
- Build/UI evidence is scoped to these fixtures. Installed Finder callbacks,
  macOS 13 runtime, TCC authorization prompts, actual notarization and public
  release/update acceptance were not exercised. No commit, push or publication.

## 2026-11-13 — Default-app picker interaction

Tested `fb57590` plus the default-app picker worktree changes on arm64 macOS
27.2.1 with Xcode 27.2. No installed app or system file association was changed.

- `make verify` and the unsigned Release app/extension build passed. The first
  build attempt inside the shell sandbox failed because Swift and Clang caches
  were not writable; the command-scoped retry outside that sandbox passed.
- The signed, isolated `default-application` fixture passed with injected writes
  ([report](../build/native-checks.noindex/run.6gbym62a/report.json)). It covers
  direct choice, filtering, keyboard selection, failure, success and duplicate
  submission prevention. Earlier fixture runs
  ([first](../build/native-checks.noindex/run.58lhewd2/report.json),
  [diagnostic](../build/native-checks.noindex/run.4n4z8e3s/report.json)) failed
  while an experimental in-process accessibility traversal could not descend
  into SwiftUI's nonconforming nodes; that traversal was removed.
- Computer Use on the same isolated fixture observed labeled accessible buttons,
  a single-click simulated write, search/Return, clearing stale feedback and an
  Other Apps selection that immediately reached the injected write. The injected
  write always returned an error; this check did not change the system default.
- Installed Finder menu delivery, a real macOS consent dialog and association
  readback, and macOS 13 runtime were not exercised in this interaction change.

### Requested local Debug installation

The user subsequently requested an installed build for hands-on evaluation.
The same worktree was built as Debug 0.8.2 (31), signed with the existing
Developer ID team, and installed at `/Applications/FileMint.app`. The previous
app was backed up before atomic replacement. Source, staged and installed bundle
checks passed; the installed app and Finder-extension executables match the build,
and the user's preferences checksum remained unchanged through launch. The
[installation record](../build/local-debug-install.noindex/run.o6XdP5/installation.json)
and [previous app backup](../build/local-debug-install.noindex/run.o6XdP5/previous-FileMint.app.zip)
are local ignored evidence.

One enabled Finder extension was registered and running from the installed app.
The real Finder menu delivered a selected YAML file to the new picker, where Zed
was filtered and the new direct action was visible. The panel was left open for
the user; no default association was changed. The first Computer Use launch call
timed out although the new process had launched; a subsequent explicit reopen
showed the settings window. The actual system-confirmation and association-change
result remain for the user's evaluation.

## 2026-11-16 — Otty terminal adapter

Tested `6e25b8f` plus the Otty worktree changes on arm64 macOS 27.2.1,
Xcode 27.2 and Otty 1.6.5. Ghostty was already recognized; it was not installed
for a real-app check. The installed FileMint app and its preferences were unchanged.

- `make verify`, the unsigned Release app/extension build and the bilingual site
  build passed. The signed `open-with` receiver fixture delivered the literal
  special-character directory, preserved the clipboard, and rejected Otty's
  unsupported New Window request. Its retained report is
  `build/native-checks.noindex/run.n7zotjlk/report.json`; the subsequent UI-only
  picker correction did not change the launcher or that fixture's assertions.
- The signed fixture sent a synthetic folder containing spaces, quotes, symbols,
  emoji and a newline to the running Otty app using the production New Tab path.
  Computer Use observed the new terminal tab and `pwd` returned the exact folder.
  Otty's CLI diagnostic could not connect to its external socket from the sandbox;
  the implementation uses native application opening and does not invoke the CLI.
- The isolated settings fixture showed Otty defaulting to New Tab. A first test
  found that SwiftUI did not disable the New Window item in the macOS picker; after
  hiding unsupported choices, the rebuilt UI offered Follow App and New Tab only.
  The final design fixture passed in `build/native-checks.noindex/run.txb4sjps`.
- Installed Finder delivery, Otty cold-start behavior, Ghostty's real Services,
  macOS 13 and older Otty versions were not tested. No app installation,
  publication or Finder-extension registration was performed for this change.
