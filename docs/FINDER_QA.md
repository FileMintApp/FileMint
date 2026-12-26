# Finder and native UI acceptance

Use a disposable folder and the exact signatures shipped in the DMG (Developer
ID and Apple notarization starting with 0.5.3).
Do not treat a menu click or a successful build as evidence of a created file.
Record actual results in ACCEPTANCE.md.

## Creation

- Enter `demo.js`, paste multiline Unicode including `{{year}}`, create with
  Command-Return; inspect the resulting filename and exact UTF-8 bytes.
- Change a selected format; verify filename synchronization and preserved edits.
- Type an unknown suffix; verify it is used verbatim without being registered.
- Cancel the destination picker; verify the previous location and draft remain.
- Return in the editor inserts a newline; paste, select-all and undo work.
- Without changing system keyboard settings, Tab/Shift-Tab cycles through name,
  format, destination, content, Paste, Cancel and Create with visible focus.
  Tab from the content editor must not insert text or submit. Image drafts
  include the format menu and skip absent text controls. Verify forward and reverse wrap.
- Existing-name confirmation defaults to Cancel. Cancelling preserves the file;
  confirming replaces only the selected file.
- Clipboard images: use an owned PNG/TIFF fixture with transparency. Check
  the pixel dimensions, PNG default, JPEG white background and matching suffix
  after toggling the format and typing .png, .jpg and .jpeg. Change the clipboard
  after opening. Verify the captured image, PNG alpha, JPEG white background,
  numbered collisions, preserved original bytes and untouched new clipboard.
  Cancel writes nothing. An existing draft remains unchanged.
- Office templates: import owned DOCX/XLSX files through the picker, then create
  with both Finder quick actions and the panel. Compare bytes with the source and
  managed asset; remove the source and repeat. Missing/damaged assets must not
  create a file. Text already entered in a draft must survive attempted document
  selection. No Office app is launched by creating a copy.
- Built-in Word and Excel: with fresh isolated settings and no imported assets,
  create each blank document from both routes, including a repeated name. Verify
  exact bundled bytes, no private template copy, and no output on unavailable
  resources. Open, edit and save with Word/Excel; check for repair prompts.

## Types and preferences

- Save two same-suffix templates with different default filenames and contents.
  Select each by name, change the format default, disable/remove that default,
  restart and check fallback and migration. Imported document templates retain
  their format/content while display name and default filename remain editable.
- Office presets are enabled on new installations and appended disabled on
  upgrade. Preserve custom defaults and order; rename, disable, remove, relaunch
  and restore a built-in. Restoration retains imported documents and defaults.

- Confirm File Creation (Templates & Types / Creation), Extensions (file tools /
  resources / Open with App / Favorite Locations), and Preferences (General / Finder & Folders / File Access / About) remain distinct
  at 840×600. Sidebar arrow navigation follows this visual ordering.

- Navigate General, Creation, Templates & Types, Finder & Folders and About
  using the sidebar and Up/Down keys. Verify selection and keyboard focus remain
  distinguishable in light/dark mode, without a bright solid selection block.
- At 1040×720 and 960×680, inspect every settings page in both languages and
  appearances. Scroll long pages to the end and confirm the shared 30-point
  bottom inset remains visible, including below the Templates & Types actions;
  lower controls remain reachable and unclipped.
- At the 840×600 minimum content size, check both languages, list actions, editor
  sheets and the saved folder list. New File remains accessible from each page.
  About menu commands reuse the same settings window.
- With the Finder extension disabled, open General in both languages and confirm
  the setup card and manual Settings button are visible at 840×600. Open system
  settings from the button; return without enabling and confirm the card remains.
  Enable FileMint there, return to the app and confirm its actual status refreshes
  and the card disappears. Disable it again and confirm the card returns.
- Add `.toml` with starter content; verify it appears in the selector and Finder.
- Edit, disable, reorder and remove that custom type. Select a built-in template:
  its selection should use the muted accent surface and its Edit and Remove actions
  should be available. Edit its name/content, relaunch and verify they persist.
  Remove it, relaunch and verify it stays absent from settings and creation.
- Restore built-ins after confirmation; verify removed presets return with their
  original content while custom types remain. Drag a template and inspect the
  insertion line, then check the animated final order. Repeat with Reduce Motion.
- In File Access, authorize the real home folder and a separate QA working
  folder. Check reuse after relaunch and remove each authorization. Finder
  menu locations and the selected folders' contents stay independent. Add and
  remove a Finder menu location and verify the saved grants stay independent.
- Switch Follow System/English/Chinese; verify settings, Finder menus and panel labels agree.
- In General, Appearance Mode, Accent Color and Interface Language share the
  switches' trailing edge in both languages. Check the same alignment in Creation
  and tool settings.
- Switch Appearance Mode between Follow System, Light and Dark. Verify the sidebar, native
  controls, title bar, open creation/resource panels and sheets update immediately.
  Relaunch and import settings to check persistence. Return to Follow System and
  change the system appearance; FileMint follows without rewriting the saved choice.
  Finder and the system appearance remain independently controlled by macOS.
- Select another Accent Color with an open creation draft. Verify that the swatch,
  app-owned selections and primary action update, and that the draft remains editable.
  Switch appearance modes and relaunch to verify that the selected color persists.
- Open Choose Color, edit the color with the picker or the hex field, then cancel
  and verify the active preset stays selected. Reopen, apply a custom color and
  inspect its global effect in light and dark. Switch to a preset, then select
  Custom and verify that Choose Color shows the same original RGB value.
- Toggle Show in menu bar off/on, relaunch, and verify the choice survives.
- Install in Applications; verify default login registration and the actual
  ServiceManagement status. Disable/re-enable through both app and macOS
  settings; confirm the app never silently re-registers an externally disabled item.
- With settings closed and the menu bar hidden, test both Finder creation routes.
- File Access lists saved directory grants and older Finder folder bookmarks.
  Finder & Folders lists menu locations and links to File Access. Confirm the
  picker explains access to the selected folder and its subfolders, and that the
  saved record identifies its source.
- Confirm no file-icon setting is exposed. Favorite Locations has its own page,
  search, group/type filters, bulk actions, pin reorder, and separate Finder
  add/list switches at 840×600 in both languages and appearances.
- Legacy development JSON/plist settings import through the File menu; protected
  App Group directories are never accessed automatically.

## Image resource tools

- With Finder resource integration off, choose an image through the main app's
  Use Tools tab and process it. The explicit app entry must work while Finder
  switches and monitored-folder scope remain unchanged. Cancelling the system
  picker creates nothing; all selected-file grants end when the panel closes.
- Inspect the preview/inspector/footer layout at 820×560 in both appearances and
  languages. Selecting a later batch image loads a bounded preview without growing
  the cache past 20. Changing parameters reuses previews rather than decoding again.
- Edit OCR text, including clearing all of it and typing again. Copy/Save use the
  edited literal text; smart quotes/replacement remain disabled. Results disappear
  on panel close.

Build `bash scripts/build_resource_tools_harness.sh` for an isolated native fixture.
Its app automatically exercises all seven production panels in Chinese/light and
English/dark and processes only its synthetic images. Inspect visible windows
with native screenshots; AppKit view-cache renders omit SwiftUI drawing layers.
It neither loads owner preferences nor proves installed Finder or sandbox grants.
The fixture also cancels an in-flight preview and reuses the same production
controller for automatic metadata removal. Launch it with
`FILEMINT_RESOURCE_REGRESSION_ONLY=1` to run just this bounded lifecycle regression.
`FILEMINT_RESOURCE_TOOLS=compress` limits subsequent panel checks to compression;
it verifies actual source/output byte counts for both selected images in both
languages. Add `FILEMINT_RESOURCE_INSPECT=1` to leave each completed compression
panel visible until Close for visual inspection. Equal-size and larger outputs
remain successful; size feedback must not prevent publication.

- Use only a disposable image folder. Old preferences leave Resource Tools off;
  toggling off/on preserves child choices and never changes file-tool settings.
- Select PNG/JPEG/HEIC files in scope: Resource Tools is a sibling root. Mixed
  images/PDF/WebP, out-of-scope selections and background/toolbar contexts have no
  resource entries. Opening a menu does not decode images or run Vision.
- Open each of the seven production panels; verify Chinese/light and
  English/dark at minimum size, list order, labels, scrolling and Run/Cancel.
- Cancel a folder picker and confirm no outputs. Check parent-folder authorization
  separately from source reads; select another output folder without changing menu scope.
- Convert transparent PNG to JPEG: white background; PNG preserves transparency.
  Compression retains format; resize honors longest edge without enlargement.
- ICNS/ICO contain all advertised resolutions; PNG icons create a complete new
  folder. Repeat operations and include existing names/dangling links: no overwrite.
- Stitch two visibly different images, change order and orientation, and inspect
  actual pixels. Oversized canvas fails before allocation with an actionable message.
- OCR fixture text remains local; no clipboard change before Copy. Cancel Save
  without writing; TXT bytes match the displayed text. Empty text is not an error.
- Cancel a batch; finished outputs remain and no partial file is published. Closing
  or quitting during processing cannot interrupt a committed output or release grants early.
- For Remove Private Metadata, a Finder click starts processing without another
  Run. Check `-clean` sibling copies, unchanged originals, orientation/dimensions,
  readback with GPS/EXIF/IPTC/XMP fixtures, and a rejected over-limit input.
- Verify Finder callbacks on the installed signed build, source/output sandbox grants
  and macOS 13 separately from isolated native fixtures.

## File and folder tools

For Scan QR Code, leave Resource Tools off. Enable the File & Folder Tools
child and right-click synthetic PNG/JPEG fixtures in scope. Check each menu
position and confirm there is no action for a background, a link or a mixed
image/text selection. A single click must show the result panel without a Run
step. Verify multiple codes, an empty image, a corrupt file, long URLs and
literal multiline text. Check that links stay inert, the clipboard changes only
after Copy, and Close clears results. Test a read-only file grant, cancellation
and saved access after relaunch separately on the installed build.

For Change Default App, enable the child in File & Folder Tools. Check that the
command appears once at the chosen menu level for one supported file in a
configured folder and is absent for a link, unknown type, mixed selection and
background. Open the picker from the visible Finder menu, check complete results,
current default, keyboard search and Cancel. With a disposable type and dedicated
test viewers, check that one click on a replacement's Set as Default action
starts the change, and that search/Return and Other Apps use the same explicit
action. Verify any system consent, the new default on a second file of that type,
and the unchanged sample bytes.

For batch rename, use synthetic items in a configured local folder without a
saved parent grant. Invoke the actual Finder action and explicitly reopen
FileMint while its native parent picker is active: the picker must remain
focused, with settings behind it. Cancel and verify no source/operation changes,
then retry, grant only that exact parent, rename and undo. A successful retry and
normal quit verify that cancellation released operation ownership; unchanged
files alone do not establish that the modal session finished.

After granting an eligible batch parent, cancel preview and quit completely.
Start a new batch from Finder: it must restore the independent grant without a
picker. Rename/undo, confirm the receipt is consumed, quit and repeat another
new batch; authorization must still be reused. With synthetic fixtures only,
replace the parent object at the same pathname: require renewed exact-parent
selection, preserve the old grant on cancellation, then save and cold-reuse the
new identity after explicit confirmation. Keep menu roots/preferences unchanged.

For isolated settings regression checks, build with
`bash scripts/build_file_tools_settings_harness.sh` and open its printed QA app.
It uses the production settings view and icons with disposable preferences;
`last-state.json` beside the app supports readback after disabled-control attempts.
The QA toolbar changes only fixture language/appearance/icon style and exposes
native icon menus. `FileMintToolsUIQA --verify-icons` checks default and custom
symbols, logo assets, template entries and unavailable-symbol fallbacks in both
Colored and System Monochrome. It validates nonempty raster output and template
status; default Colored tool icons must retain their palette. Monochrome menu
images also need readable light/dark pixels at 1x and 2x after a TIFF round trip
that discards template metadata. The fixture's native menus use the production
menu-image renderer and an explicit fixture appearance.
This fixture does not prove that Finder has loaded the new extension.

- Start with old preferences: File & Folder Tools is off and New File is unchanged.
- Enable the module; verify its root is a sibling of New File in item context menus.
- Verify the tools root has a mint/blue wrench/screwdriver icon and the temporary
  Move Selected Items Here action has a mint/teal boxed right-arrow icon. Every
  tool has its matching settings icon in either menu location: blue names,
  indigo paths, teal move, orange deletion, purple AirDrop and blue desktop aliases. Icons remain readable
  in light, dark and highlighted menus. New-file format rows remain text-only.
- Toggle each child independently, then disable all; no empty root remains.
- Disable/re-enable the module and relaunch: child choices and placement are preserved.
- With the module off, all tool settings sections remain visible and grayscale.
  Try their checkboxes, placement pickers, move destination and deletion options
  with pointer and keyboard: none can change. The module checkbox still works.
  Re-enable and verify all previous choices return. With only one child disabled,
  its checkbox remains usable while its secondary settings are disabled.
- Set tools to all main, all submenu, and mixed placements: each enabled action
  appears exactly once, empty groups disappear, and New File remains unchanged.
  Move Selected Items Here has an independent placement and remains conditional.
- In General → Appearance, switch Finder menu icons between Colored and System
  Monochrome. Open a native main/submenu in light and dark mode; monochrome icons
  must follow the host appearance and highlighted row while Colored keeps its
  palette. Check New File's F logo, template choices, both tool modules, favorites
  and Open with App; app entries retain their native icons.
- With FileMint's own window theme forced to the opposite appearance, change the
  system theme and reopen Finder's main/submenus without relaunching either app.
  Their monochrome symbols and F logo must follow the new system theme and remain
  readable on highlighted rows. This requires the changed signed extension;
  the fixture's theme switch tests only the isolated native renderer.
- Customize a symbol and colors, switch to monochrome, relaunch/import settings,
  then switch back: symbol and color choices must survive. Icon editor previews
  must match the style, with disabled color controls and an explanation in
  monochrome; changing a symbol/reset remains available. Menus and settings
  previews refresh after a save. An unavailable symbol falls back visibly.
- Enable Permanent Delete using disposable fixtures only. Default confirmation
  has Cancel as the default; cancel preserves every item, confirm bypasses Trash.
  Silent mode skips that dialog; permissions and failures still surface. Verify
  files, nonempty folders, packages, links, multi-selection and partial failures.
- Enable AirDrop for files/folders/multiple items: the system recipient window
  opens with the captured selection. Cancel without sending, then verify the next
  tool action and normal quit work. Test unavailable AirDrop and folder access.
- Enable Send Alias to Desktop (off on migration). Select a file, a nonempty
  folder and an App bundle; verify Desktop entries are Finder aliases with the
  native arrow, double-click opens the originals, and originals are unchanged.
  Repeat to check numbered names and select items already on Desktop. Existing
  files, folders and dangling links must never be overwritten.
- Cancel source or Desktop authorization: create nothing and release the busy
  guard. Grant only the exact fixture folders, relaunch and verify saved grants
  work without another picker. Menu scope must remain unchanged. Check partial
  failures and removed/replaced originals with disposable local fixtures.
- Confirm native checkboxes, descriptions and both placement/deletion controls remain
  readable at minimum window size in both languages and appearances.
- Select files, folders and multiple items with Unicode/spaces/compound extensions;
  paste copied names and Full Path values into a scratch document and compare exact lines.
- Switch the Copy Paths format to Terminal Arguments and File URL in turn.
  Verify one quoted argument per item on a single line for zsh/bash and one
  percent-encoded file URL per line. Check an apostrophe and a literal percent
  sign. Repeat on a folder background. Copy Names and File Drawer should still
  use their original plain text. Check that the picker disables with the action
  and retains its selection. The settings fixture also verifies the three
  formats on a private pasteboard without invoking Finder.
- Right-click the background of Downloads and a configured root folder: Copy
  Paths copies that folder's path in the selected format, at its usual menu level.
  A stale selection must not replace the background folder. Copy Names, Move,
  Permanent Delete, AirDrop and Desktop Alias must not appear for the background.
  Disable Copy Paths or the module, or remove the folder from scope before using
  an old menu: it must not change the clipboard. Switch Finder windows/locations
  after opening a menu: its captured background path must remain the target.
- Verify sidebar, toolbar and out-of-scope menus do not expose selection tools
  or background Copy Paths. A pending move may add its separate root action to
  an in-scope background folder or one selected non-package directory.
- Open menus in two windows and execute the older one: captured items must be used.
- Check Chinese/English at minimum settings size, keyboard navigation and light/dark.
- Select a file, image, script, App bundle, folder, symlink and multiple items;
  Move File / Folder must save the selection without moving anything yet.
- Right-click the destination: Move Selected Items Here appears at its configured
  main-menu or submenu level, without a filename; multiple items show a count.
  No cancel item or expiry exists.
- Relaunch before completing the move: the pending selection and source grants
  survive. Changing selections in Finder alone must not change the pending batch.
- Prepare a new selection, then use an older open menu: it must not move the new
  batch. Reopen the menu to use the new batch.
- Disable/re-enable the master and move child switches: entries hide and restore,
  pending state stays. Existing New File actions continue working.
- Verify exact-folder authorization and closing its dialog without moving.
- Complete moves on the same volume and across volumes; check contents and source
  removal. Verify same-name conflicts never overwrite, including dangling links.
- Test partial failure: completed items stay moved, remaining items can be retried.
- Test missing/replaced sources, same-folder and descendant destinations; no wrong
  file is moved. Quit/updater restart must defer while a move is in flight.
- For isolated sandbox checks without replacing FileMint, build with
  `bash scripts/build_move_sandbox_harness.sh` and run the generated app explicitly.
  It uses synthetic external fixtures and its own preferences/container. This
  does not prove the installed Finder extension's visible menu behavior.

## Open with App

- In the Extensions settings page, add VS Code using the native picker. Check
  default submenu placement, app icon, name and location. Cancel adding and verify
  no changes. Add multiple apps; re-add one and verify no duplicate or placement reset.
- Switch entries between main/submenu; relaunch and check persistence. Remove the
  last entry and verify the empty state. Removal must not uninstall the application.
- Drag apps up and down, then check their order in each Finder menu level and after
  relaunch. Re-add a reordered app and verify it keeps its saved position. Check
  the keyboard reorder commands in each row's More menu too. While dragging, the blue insertion line must
  indicate the exact final boundary; release and check the row settles smoothly.
  Cancel a drag and ensure no guide remains. Repeat with Reduce Motion.
- Check Chinese/English, light/dark and 960×680, plus smaller-display clamping, including keyboard controls,
  long app names, unavailable apps and scrolling with a long list. Add again after
  moving an app to repair its saved location/access.
- In installed Finder, select a file, folder and mixed batch in scope. Each entry
  appears once at its configured level, using the app's native icon. The group uses
  the shared stack symbol and disappears when all entries are main-level or absent.
  A background container in scope also offers the same configured apps, once each,
  with the captured folder as target. Toolbar/sidebar and partly out-of-scope
  selections have no app entries.
- Add Terminal, iTerm2, Ghostty, Warp and Otty one at a time where installed. The
  directory mode appears beside placement as a dropdown only for a recognized
  terminal. New entries default to New Tab, older saved entries retain Follow App.
  Verify New Tab and, except for Otty, New Window in an empty and a running terminal with one/multiple
  windows; inspect the actual cwd and tab/window count. Otty must not offer New
  Window unless displaying an unsupported previously saved value. Missing service, app move,
  duplicate registration, disabled service and special-character paths must give
  a clear result without switching modes or touching the general clipboard.
- With one ordinary selected folder, the directory mode applies to that folder.
  With files, packages, links or a mixed selection, existing item opening remains
  in force. Reopen the Finder menu after changing terminal mode; an older captured
  item must not silently adopt the new mode. Check the optional menu preview and
  keyboard access to both dropdowns and More actions.
- Open using a configured app; observe the complete batch and settings-window
  isolation. Open an older menu after changing selection/configuration: never open
  the new selection or a removed/replaced app. Include Unicode and literal symbols.
- Remove/move the target app or source file, cancel any exact-parent authorization,
  and use an app that cannot open folders. Verify clear errors, no default-app or
  clipboard changes, and no remaining busy guard after completion/cancellation.
- Start with an unapproved in-scope folder. The picker names that folder, explains
  saved access and uses Authorize / 授权. Verify cancellation and choosing a different
  folder preserve grants and skip dispatch. Approve, quit and relaunch FileMint, then open
  the same directory and its descendants without another picker. Repeat for a
  file selection's parent. Removing a configured root must prevent its saved
  grant from restoring access, including after narrowing scope to a descendant.
  Moved/unresolvable bookmarks require authorization again. Check the folder
  settings shortcut and guidance in Chinese and English.
- The sandbox fixture supports `FILEMINT_OPEN_WITH_ACCESS_FIXTURE` pointing to a
  disposable external `filemint-folder-access-<unique>/target/child/source.txt`
  tree (`source.txt` contains `keep me\n`). Run the same fixture app in separate
  processes with `FILEMINT_OPEN_WITH_ACCESS_PHASE=grant` (choose `target` once),
  then `restore` (no picker, verifies read-only access and release). Move `target`
  aside and recreate its path, then run `moved` to reject a redirected bookmark.
  Its store is inside the fixture app's container, never FileMint preferences.
- Use `bash scripts/build_open_with_harness.sh` for the isolated sandbox transport
  and NSWorkspace check; it does not replace installed Finder or third-party QA.

## Finder

- Confirm the extension is listed and enabled in macOS settings.
- Test the actual desktop wallpaper background separately from opening Desktop
  in a Finder window. Both must show New File, and both creation routes must use
  Desktop, including when no Finder window is open. Repeat after relaunch.
- With home removed and scope restricted to Desktop, Documents must not receive
  a menu merely because the shared observation ancestor is registered. Missing
  targets must never become Desktop requests. A known Downloads target must
  remain Downloads. Default settings must show menus for the dynamically resolved
  home background and files, including after upgrading the old three-folder defaults.
- Background and file context menus within monitored folders show New File under
  its own submenu by default, with the configured root/action/template icons.
  Independently place New File… in Main menu, New File from Clipboard in Hidden,
  and Paste Image as File in Submenu. Place one enabled template in Main menu,
  another in Hidden and a third in Submenu. Confirm each visible entry appears
  once, in contract order, and hidden templates remain enabled in the app.
  Restore the original placements and relaunch to check persistence. Also hide
  every creation entry: the empty root must disappear while other modules remain.
  Other apps may contribute similarly named menus.
- Verify each quick action creates on disk, then verify automatic name increments.
- Create at least three files consecutively from fresh context menus. After each
  completed creation/reveal, right-click again and confirm FileMint is still
  present. Repeat New File… and cancellation. Check that the extension process
  survives app-launch completions and no new crash report appears.
- Move to another Finder folder after opening a menu: its action must keep its
  captured destination, not pick up the later selection.
- New File… opens the same main-app panel; repeated requests focus the same draft.
- New File from Clipboard reads only after the explicit click and prefills that
  panel. Verify literal multiline/Unicode/whitespace/template tokens, format
  switching, cancellation, clipboard changes after capture, oversized text,
  copied files/images and repeated clicks while a draft or picker is open.
- No Finder callback invokes main-actor UI directly on the XPC callback queue.
- Quick routes require a matching single-use, unexpired local ticket. The app
  validates enabled templates and monitored paths before creating anything.
- Check no temporary request tickets remain after successful consumption.
- In a configured Finder folder, select a file/folder batch and use the direct
  Add to Favorite Locations item. Check duplicate counts, main-app bookmark
  persistence, submenu length at 6 pinned + 4 recent, Search All, and that
  out-of-scope folders get no new menu. Relink a moved item; reject a replaced
  same-path item. Test the menu-bar quick panel with settings closed. A corrupt
  catalog must block writes and offer a confirmed backup-and-reset operation;
  read back the backup bytes before clearing the fixture.
- Enable Toggle Hidden Files in File & Folder Tools. In a disposable configured
  folder, check that the background, one selected item and a mixed selection
  all show the same single command at the configured menu level. Repeat for the
  Desktop and check menu scope and module/child disablement.
- On a signed test identity without keystroke access, invoke the command and
  cancel the explanation. The display stays in its initial state. On the next
  invocation use Open System Settings and check that it opens Device Control and
  Data Access on macOS 27 and later, or Accessibility on earlier versions. Grant
  access for the test app, then quit and reopen it. Confirm Finder changes display
  only after a fresh menu click.
- Alternate menu clicks and Finder's ⌘⇧. shortcut. Check that a dot-prefixed
  fixture and a file with the BSD hidden flag appear and disappear together.
  Compare names, metadata and contents before and after. Success stays in Finder
  with no permission or completion window. Repeat after relaunch and after
  revoking the test app's permission. Restore the initial Finder display state.

- For Show/Hide Path Bar, enable the file tools switch and command. Verify
  one entry on a folder background, a file and a selected child folder in a
  scoped Finder window. Check main/submenu placement. Exclude the Desktop
  root, sidebar, toolbar and other apps' Open panels. Opening the menu alone
  must not prompt. Decline Automation and confirm unchanged visibility, then
  allow Finder control in System Settings. On a first-time grant require a
  fresh click. Verify both directions against Finder's View menu, including
  after an external ⌥⌘P change. Check another tab, another window at the same
  path and a folder change during authorization. Never act on a stale target.
  Restore the initial Finder path bar state.

## Distribution

- `make verify`, Release build, nested signatures, arm64-only executables, matching
  app/extension versions, DMG/ZIP verification and both portable checksums all pass.
  Both appcasts bind their own archive and the two verified app code hashes match.
- Launch the copied distribution app, not only the DerivedData app. Check ZIP
  extraction preserves framework symlinks, executable permissions and the app ticket.
- Repeat Gatekeeper approval and extension activation on a clean Mac when one
  is available. A development Mac cannot prove clean-install trust behavior.
- Final GitHub asset checksum, Developer ID signatures and stapled Apple ticket
  match the exact uploaded DMG/ZIP and their own appcasts. GitHub build attestations apply only to versions
  through 0.5.1.
- About shows Special Thanks / 特别感谢, the exact nickname 阿逼, the
  `https://github.com/bibinocode` link and the localized signing acknowledgement.
## Creation window isolation

- Close settings, then Finder → New File → New File…. Only the creation panel
  should appear. Cancel it; settings must remain closed.
- Quit FileMint completely and repeat from Finder. The URL launch should open
  only the creation panel, including when Show in menu bar is disabled.
- Type a draft name, then invoke New File again. The existing draft should be
  focused with its contents preserved.
- Open the app explicitly or choose Open FileMint / About. Settings should still
  be reachable. About and the update commands should use the same settings window.
- Explicitly open settings and confirm FileMint appears in the Dock; minimizing
  keeps it reachable there. Close settings and confirm the Dock item disappears.
  Both Finder creation routes, including a cold launch and a creation panel on
  its own, must leave settings closed and add no Dock item. With the menu bar
  hidden, reopening from Applications or Spotlight must still open settings.
- When automating this check, do not treat an inspection tool's explicit app
  reopen as part of the Finder URL action. Observe the URL and reopen separately.
  After Quit, check process inventory instead of reading the exited app's UI.
  After closing the last window, do not query that app's accessibility tree to
  prove it stayed closed: the tool may issue a reopen or report a stale-process
  LaunchServices error. Observe window/Dock state without reopening FileMint;
  if that observation is unavailable, mark that part unverified. After replacing
  an installed bundle, discard old computer-use bindings before an explicit app
  launch. A macOS "cannot be opened again" alert is an automation failure to
  investigate, never an expected FileMint permission prompt or a passed check.
