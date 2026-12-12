# Open with App

Load for: Configured applications, their Finder menu placement and opening selections.

## Settings and persistence

- Open with App / 使用 App 打开 is a separate page under Extensions. The list
  starts empty, including when older preferences are loaded. Adding an application
  enables its entry immediately; there is no additional module switch.
- Add App opens a native application picker, initially at Applications, allowing
  one or more application bundles. Validate real application bundles and store
  their display name, bundle identifier, URL and read-only security-scoped bookmark.
  Do not crawl Applications or launch an app while adding it.
- Bound each application Info.plist read to 1 MiB and perform bundle validation away from the
  main UI thread; a malformed or unusually large Info.plist fails validation
  without hanging the settings panel.
- Preserve the saved list order and reject duplicates by bundle identifier or
  canonical URL. Users can drag rows to reorder them; each menu level follows
  that relative order. During a drag, show a high-contrast insertion line at the
  exact boundary where the app will land; animate the guide and row settling,
  respecting Reduce Motion. Clear the guide when the drag leaves or ends.
  Choosing an existing app refreshes its location/bookmark
  while preserving its stable ID, order and placement. Malformed entries must not
  discard valid neighbors.
  Keep terminal mode for the same bundle identifier. When a different app
  replaces it at the same path, use the new app's default mode.
- Each row shows the native app icon, name, location, menu-position picker and
  remove action, with a visible drag handle and keyboard-accessible reorder
  controls. New entries default to Submenu / 二级菜单; Main menu / 一级菜单 is
  independently configurable. Removal changes configuration only.
- Match existing adaptive surfaces, spacing and mint accents. Include a concise
  empty state with Add App and explain where entries appear. Support Chinese,
  English, keyboard/accessibility navigation, light/dark appearance and minimum
  window size. An unavailable app remains removable and can be re-added to repair
  its location; never silently launch a different app as a fallback. Keep menu
  placement in the application rows; omit the simulated Finder menu preview and
  its context switch from settings.

## Finder and opening

The same configured App list and Finder group also serve a background container menu. A background action passes Finder's captured directory, while an item action preserves the complete selected item list and its order. A single selected ordinary folder uses the folder itself as a directory target; packages, symlinks, aliases, files and multiple selections keep the ordinary selection action. The menu never reuses a later Finder selection. Toolbar and sidebar menus do not gain this action. Directory targets must be local, within configured and resolved folder scope and still exist as directories when used.

Terminal, iTerm2 Stable, Ghostty, Warp Stable and Otty are recognized terminal identities. Recognition is by validated bundle identity and a supported adapter, never by display name. Adding an identified terminal defaults to New Tab; older saved entries and malformed mode values use Follow App. Terminal, iTerm2, Ghostty and Warp offer Follow App, New Tab and New Window. Otty offers Follow App and New Tab; New Window is unavailable. An unsupported saved mode remains visible until changed, but cannot be dispatched. Mode affects directory actions only; file selections retain the existing opening behavior. Each App still has one Finder menu item and one placement. A directory menu title shows the chosen terminal mode. An old menu whose saved mode changed must not silently perform the new mode.

Terminal, iTerm2 and Ghostty use their published macOS folder Services with a private pasteboard. Warp uses its published action URL sent to the configured application. Otty's New Tab sends the folder directly to the configured application through NSWorkspace; its Follow App mode keeps the ordinary application opening behavior. Otty's socket-based CLI is not used: it cannot connect across the app sandbox, and its folder service does not specify a window mode. No shell command, simulated keystroke, user clipboard write or silent mode fallback is permitted. A successful dispatch is not proof that the terminal opened the requested folder; the actual working directory and window/tab mode require native acceptance for each adapter.

- Offer entries for a nonempty, complete item selection of local files/folders
  in configured scope and for an in-scope background container. Toolbar and sidebar
  contexts never reuse a previous selection. Files, folders and mixed selections
  are passed together in Finder order; the chosen app decides supported types.
- Each configured entry appears exactly once as Open with <App> / 使用「App」打开,
  at its configured level. The Open with App group is a sibling of New File and
  is hidden when no submenu entries remain, including an empty application list.
  Main-menu entries remain visible when the submenu group is hidden.
- Capture the selected URLs and the configured app identity at menu construction.
  Recheck current app configuration and whole-selection scope on click and again
  in the main app after any authorization. Removing or replacing the app rejects
  its old menu; later Finder selections never replace the captured selection.
- Use the existing private, single-use, expiring operation ticket transport.
  A bare URL cannot name an app or files to open. The main app resolves the saved
  app bookmark, validates bundle identity, obtains exact-parent read access only
  when needed, and calls native NSWorkspace opening for the entire selection.
  Hold access and the busy/restart guard until the completion callback.
- When Open with App needs folder access, use the shared
  [authorization picker](finder-permissions.md#authorization-for-file-operations).
  Authorize only the captured
  directory or exact selection parent. Save a read-only security-scoped bookmark
  in a private, bounded, atomically replaced Open with App access store; reuse it
  after relaunch for that folder and its descendants while the saved grant and
  requested target remain in configured, resolved scope. Never add observation
  roots or write permissions as a side effect. Compare the bookmark's saved file
  identity, volume and creation date with fresh directory metadata. Revalidate
  and refresh still-valid stale bookmarks. A replacement or unusable grant needs
  explicit authorization unless another valid folder grant covers the current
  target. A separately authorized ancestor provides that authority.
  Cancellation, choosing a different folder or failed post-authorization checks
  must neither dispatch the request nor save new grants. Release restored access
  at request completion, including failures. Storage errors must be visible.
- Open with App settings explain when initial folder authorization may be
  required and that saved access is reused. Link to File Access for users who
  want to authorize a working directory in advance.
- Report missing apps, changed configuration, missing files and native open
  failures clearly. Do not change default file associations, clipboard, selected
  file contents, settings-window ownership or existing creation behavior. No shell
  commands, AppleScript, directory crawling, or path/content logging.
  [Change Default App](file-tools.md#change-the-default-app) is a separate Finder command.

## Drawer Open With

The drawer offers Open With for a complete, nonempty file or folder selection. Its own browsing grant authorizes the selected directory. Keep the configured app order, then show the applications LaunchServices recommends for every selected URL, deduplicated by app location and bundle identity. Other Application accepts a real application bundle for this invocation. Looking up candidates does not scan Applications, save a new app or set a file association.

Resolve the exact chosen app and validate the captured directory and every item again before handing the ordered URLs to macOS. Reject an app bundle replaced after listing or selection, including a replacement at the same path with the same bundle identifier. Retain the drawer grant and any app scope until dispatch completes. A single ordinary folder sent to a configured terminal uses its saved directory mode. All other choices deliver the original item URLs to the chosen app. Report invalid, replaced or inaccessible objects and respect the drawer's root boundary for links.

## Creation application registry

- Template post-creation applications are selected explicitly and stored in a
  separate registry; selection never exposes a Finder menu entry or changes file
  associations. Reuse bounded capture/bookmark/bundle validation helpers.
- Imported bundle/name hints are inert unless they match an already selected,
  freshly validated local reference. No application crawling or implicit grant.
- Creation uses the receipt executor described in
  [Creation](creation.md#frozen-content-and-post-creation-actions). Explicit local
  application selections use bookmark/bundle validation, and system-default
  opening goes directly through the native default-application API. Neither
  route has a FileMint editor/type/publisher allowlist. Finder selection opening
  retains its own existing tickets and menu behavior.

## Working context

- Core: `OpenWithApplication.swift`, `Preferences.swift`, `FileMenuAction.swift`,
  `FileOperationTicket.swift`. Native: `OpenWithApplicationAccess.swift`,
  `OpenWithSettingsView.swift`, `PreferencesModel.swift`, `FinderSync.swift`,
  `FileOperationCoordinator.swift`.
- Related contracts: [Finder](finder-permissions.md), [startup](startup.md),
  [presentation](presentation.md). Checks: [Core](../verification/core.md) and
  [Finder/native](../verification/finder.md).
