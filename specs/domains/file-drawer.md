# File drawer

## Places and folder authorization

Enabling and opening the drawer presents Downloads, Documents, Desktop, Applications, Home, Pictures, Music, Movies, Public, Utilities, Library and Volumes as direct destinations. Use the actual user's home and the system application locations. Rendering a place requires no enumeration or authorization. A click or its keyboard shortcut enters the directory itself, including from a descendant or a filtered listing. At the browsing root, Parent Folder can open its parent through a separate explicit access check. The filesystem root has no parent.

Reuse a valid covering saved folder grant. Otherwise offer the native picker for the exact requested place or parent, remember consent in File Access and preserve the current listing on cancellation or a different selection. Neither enablement nor first use requests the disk root. Place Access Permissions above Opening Behavior in the drawer settings. The permission row uses the [shared Disk Root Access entry](finder-permissions.md#authorization-for-file-operations), including when the drawer is off. Its grant and status are independent of the drawer's chosen display location and Finder scope.

The optional **Default Drawer Location / 默认抽屉激活位置** saves the chosen display path. The picker releases its temporary access after selection. Location preferences do not create or delete saved grants. Preserve prior saved defaults and directory grants across upgrades. If the default folder lacks a usable grant, the drawer offers an explicit authorization action for that exact folder.

**Remember Last Location / 记住上次位置** defaults on for new and existing settings. Each fresh opening first tries the last displayed directory when enabled. Revalidate its directory identities and current authority. If it cannot be restored, try the default folder, then show the location chooser when no default is available. Persist the last directory snapshot locally across app launches and keep it out of settings export. A snapshot carries no permission. A session-only picker grant can be reused within that app session. Turn the switch off to clear the saved position and use the default on every fresh opening. Refocusing an already open drawer preserves its directory and interactions.

Navigation resolves saved grants and favorite identities on the directory worker. Only a still-current navigation can present its missing-grant picker. Entering an authorized breadcrumb validates its captured directory chain, including the current folder; a same-name replacement cannot redirect the action. Re-entering the current folder clears its filter and keeps its history position.

The Locations button and Command-L expand or collapse the sidebar at every drawer width. Direct location shortcuts remain available while it is collapsed. Command-0 or clicking the Locations heading opens a native Go to Location menu containing all standard places and saved folders. The menu supports arrow-key navigation, Return and Escape without requiring keyboard access to sidebar buttons. Its choices use the same folder grants as sidebar rows. Display standard and saved folders together with the Add Folder command. The locations area has no search interface.

Removing a saved grant retires the browsing history, transfers, previews and restoration records that depend on it after the current interaction finishes. Independently chosen locations retain their own authority. Changing the default leaves a browsable open location in place. Gate new access on the current grant after importing settings or reopening the drawer.

## Drawer behavior

- The main app owns one optional accessory file drawer. Enable it in Extensions → File Drawer to expose a separate command in the status menu and File menu and activate the **Open File Drawer / 打开文件抽屉** button in its settings. The button opens or focuses the drawer. New and migrated settings default off. Quick Search remains an independent command.
- An enabled drawer offers Control-Option-D by default. Reserve the Quick Search suggested and saved combinations for Quick Search even while it is disabled. On import, startup or a Quick Search reassignment, the drawer yields a conflicting key and reports its inactive state. An explicitly saved, nonconflicting drawer combination remains authoritative when the suggested default changes. Its settings let the user disable the global shortcut independently, record a combination or restore the default. Register only while the module and shortcut are enabled. Handle collisions with Quick Search, system shortcuts and other apps, preserve working registrations on failed edits, and report an unavailable combination with a retry. The key opens the drawer, focuses a visible background drawer or closes a focused one. On opening or refocusing, give the visible file list keyboard focus. Keep the current folder, filter and selection on refocus. Explain the shortcut's behavior in settings. Sheets, text composition and active file interactions retain priority.
- The absolute path occupies one dedicated full-width row above the sidebar and files. Its slash-separated components scroll horizontally and the copy button remains reachable at narrow widths. Click a component to enter that folder and clear the filter. A secondary click or the component's accessibility action offers browsing of direct children on demand. Choosing a file navigates to its parent and selects that exact file. Above-root path components need a matching grant to browse. Menu dismissal, a changed directory or stale identity cannot activate an old result.
- Present one drawer on the pointer's display at the saved appearance position. Offer the four edge centers and four corners as bilingual buttons in a spatial single-choice control. Indicate the choice with the selected button's fill. Selecting a position only changes the saved choice and leaves keyboard focus where it was. Default to the right edge center for new, missing or invalid position settings. Preserve saved left and right as their respective edge centers on upgrade and settings import. Pinning keeps the drawer up when switching apps.
- Start at the authorized root, an explicitly chosen folder or a saved favorite folder. Hold valid sandbox access while the directory, a pending operation or its preview is in use. Browse one explicitly visited directory at a time, off the main thread. Never discover a directory tree in the background or silently widen Finder scope. Show navigation history, parent/breadcrumb, refresh and single or multiple selection. Obsolete navigation and preview completions cannot replace the current selection.
- While the drawer is open, coalesce directory-entry changes and refresh the current authorized listing off the main thread. This includes a browser publishing a finished download under its final name. Keep the filter and sort order. Retain selected entries at the same paths with matching identities. Defer automatic refresh through active file interactions. Stop observing the old directory when navigation commits, its grant is retired or the drawer closes.
- Open or locate selected items, copy paths and add favorites explicitly. New File uses FileMint's existing template draft at the current directory and writes only on Create. Provide new folder, rename, copy/move to a chosen destination (including paste and dragging onto a folder), system Trash with confirmation and session restoration when supported. Use the captured objects and independently authorized destination. Reject invalid names, replacements, out-of-root symlinks, collisions and moves into descendants. Same-folder copies receive an available duplicate name. Moving across volumes is rejected before changing the selection and directs the user to copy to the other volume. Never overwrite or fall back to permanent deletion. Report partial success and refresh affected listings.
- Staged regular copies use [exclusive publication](creation.md#safe-creation-and-performance) with metadata. On filesystems without exclusive rename or hard links this can expose the new copy while it is written. Report an incomplete copy and preserve any replacement. Directory transfers, source claims and restores require exclusive rename. Clean up only identified staged copies and empty owned folders. Never enumerate staging to decide what should be removed.
- Before sending an entry to system Trash, claim it privately from the pinned directory and verify its captured identity. A failed handoff restores it exclusively or reports its recovery location. A drawer restoration receipt returns it to the original path. Without a receipt, retrieve the item manually from Finder's Trash.
- Use the same private claim, identity verification and exclusive recovery for moves and inline renames before publishing the destination name.
- Automatic preview defaults off and uses the compact inline Quick Look view. When enabled, debounce selection and auto-preview only known sizes up to 50,000,000 bytes. Use Quick Look directly for ordinary text, images, PDF and audiovisual media. For other types, automatic preview waits for a native content thumbnail. Skip unavailable automatic previews without showing an empty strip or feedback.
- Space or the Preview action opens a larger native Quick Look pane for one available regular file, beside the drawer when the display has room. Show its filename and position in the visible results. Keep keyboard focus on the files so Up/Down follows the current filter and sort through successive previews. Tab or a click enters the preview for native reading controls. Previous and Next also work from the preview. Space in the file list or Escape from the list or preview closes the manual preview, preserving the current directory, filter, selection and file-list focus. Manual preview can use installed preview-only providers and admit bigger or unknown sizes. When an item is unavailable during continuous preview, clear the old content and show a short message. Validate captured identity and read access before previewing. Close and release access on an empty or multiple selection, navigation, disable or dismissal. Ignore obsolete requests.
- Use bilingual FileMint controls and a quiet mint selection on adaptive surfaces. Preview generation and file actions are user-initiated or governed by the explicit auto-preview switch. No background filesystem indexing, clipboard observation, path logging or new filesystem entitlements.

## Direct dragging

- In icons, list and compact list, drag a file or folder directly from its row,
  including with the first gesture in a background drawer. Dragging a selected
  item takes the visible selection in display order. Dragging an unselected item
  takes just that item. Preserve ordinary clicks, double-clicks, selection
  modifiers, inline editing and empty-space selection.
- Offer one original file URL per available ordinary file or folder to other
  apps, including Dock targets. Offer copy without source move or deletion.
  The target decides whether to open, import or preview. Do not involve the
  collection, its capacity, the Paste batch or the general clipboard.
- Recheck the captured directory chain, authorization, identity and availability
  of the whole selection off the UI thread before offering any URL. Apply the
  collection's export exclusions to the entire batch. Keep existing internal
  folder moves available independently, including for internal-only selections.
  Only a drag from this browser may move items within it.
- Hold the drawer and grant through preparation and the drag. A released or
  cancelled gesture or stale snapshot cannot start a late drag. Preserve the
  directory, filter and selection on cancellation and external handoff.

## Session collection

- Add to Collection / 加入收集区 is local to the drawer (selection menu,
  actions or Command-Shift-S in the file list). Collect up to 100 ordinary
  available files and folders in visible order across explicitly opened
  directories. Skip repeated captures of the same entry. Never silently replace
  a stale entry, truncate a batch or admit links, packages, placeholders,
  protected app storage or special nodes. No file reads or directory traversal
  on collection. Keep it independent of Paste, favorites and system clipboards.
- A compact strip shows the count, expandable names with source folders,
  individual removal and Clear. Preserve the collection through filtering and
  navigation. Retain each grant only while needed. Remove dependent references
  on grant retirement. Close or disable clears the entire collection. Nothing
  persists or changes on disk by adding, removing or clearing references.
- Sort the collection by Order Added (default), Name or Kind (extension).
  Use the drawer's ascending natural name and kind rules, retaining addition
  order for ties. Apply the chosen order to new additions, Drag All and Copy
  Here. Switching back to Order Added restores the surviving captures' original
  order. Keep the file list's sort independent. An empty collection resets its
  order. Disable sorting during an active handoff or file operation.
- Drag All offers one file URL per item, copy only, to another app. Recheck
  every identity, parent chain, grant and availability before handing off any
  URL. Keep access through the drag and keep the collection after it ends.
  After handoff the receiving application controls its use of URLs.
- Copy Here preflights the complete collection against the independently
  authorized current directory before any write. Reject duplicate destination
  names, same-directory sources, descendants and collisions. Use the existing
  exclusive drawer copy, preserving originals. Keep uncompleted references on
  partial failure, remove only completed copies and report actual progress.

## Window and interaction

- Command-K or the Actions button opens a compact action palette over the lower trailing corner of the drawer. Keep the files visible behind it. Name the current directory, selected item or multi-selection and show the actions available to that context. With an empty selection in an open directory, offer New Folder, Copy Directory Path, Find in Folder and New File, together with existing applicable directory actions. New Folder requests a name before creating. Copy Path is first for a single file, and Copy N Paths and Move to Folder are first for multiple items. Copy selected paths together in current list order, one per line, and retain the selection. Match bilingual labels and common synonyms such as 复制/拷贝 and 移动/归档. Use a focused action search field and the saved hint visibility. Up/Down and Return select and run a match. Escape, a second Command-K or clicking outside the palette cancels it and restores file-list focus and selection. Text composition, rename, other menus, owning sheets and drafts keep priority.
- Use the existing drawer file operations and confirmations. Opening the palette captures the selection and directory identities. Navigation, refresh, a new selection, or dismissal invalidates it. Before executing a command, verify its captured entries off the UI thread and recheck that its session and selection are still current. A changed file leaves the replacement untouched and refreshes the listing.
- In every layout, right-clicking a file, folder, multi-selection or empty space offers a separate **Current Folder / 当前目录** section with New Folder, Copy Current Folder Path, Find in Folder and New File. These commands target the displayed directory without requiring deselection. Keep template creation inside a selected folder distinct. Put Back remains available only with a restoration receipt.
- Native file-list context menus capture the directory and selection. Defer automatic refresh during menu tracking and discard actions whose session is no longer current. Validate the displayed directory for Current Folder commands and the captured entries for selection commands.
- Move to Folder in the palette shows the selection and direct child folders from the current directory snapshot, independent of the file filter. Exclude selected folders and unavailable children. Offer the native folder picker for other destinations. The destination page supports Up/Down and explicit Return confirmation. Escape before confirming returns to the source file list and preserves the filter and selection. Keep the source open on success and report how many items moved and the target folder. Preflight collisions before the first change. Keep the destination page open for a retry where no files moved and the selection is still current. On partial completion, refresh the source and retain the remaining valid selection.
- Open With works for files of any extension, folders, packages and mixed selections. The chooser combines configured apps, common system suggestions and an explicit other-app picker. Dispatch under the existing drawer grant according to [Open with App](open-with.md#drawer-open-with).

- Rename edits the captured item's visible filename in place in all three layouts. Return and the Rename action focus the same field. Initially select the basename of a file and the full name of a folder. Return commits, Escape cancels, and moving to a different item or directory discards an uncommitted edit. Keep invalid or occupied names editable. If the source identity changed, end the obsolete edit, clear that selection, refresh the directory and explain the change. An unpinned drawer stays open during editing and the exclusive write.
- Align the chosen edge center or corner with that of the current display's usable frame inset by 6 pt where space permits. A position change moves an open drawer in place, preserving its directory, search, selection and pin. Apply the latest saved position after an active drag, inline rename, menu, picker, sheet or write finishes.
- Width and height have independent fit-to-display switches and editable minimum and maximum limits. Both switches default on for new, missing or malformed settings. Preserve explicitly saved modes and legacy custom widths saved before the width switch existed. Width limits initially span 320–640 pt, adjustable within 240–2,000 pt. Height limits initially span 480–1,100 pt, adjustable within 480–4,320 pt. Older preferences with a taller saved height receive an upper limit that accommodates it. Automatic sizing uses 520 pt width at 1,440 pt and 72% of available display height. Apply the saved limits in both automatic and fixed modes, then fit to the display without overwriting the user's preferences. An explicitly edited preferred size switches that dimension to fixed mode. Editing only bounds preserves its current mode and brings its previous preferred size into the new range. Keep invalid edits visible and explain the allowed range. Valid edits apply on Return, ending editing, or Apply, update a visible drawer, and survive reopening. Show and enable the width handle only in fixed-width mode. Drag the free horizontal side to adjust the fixed width. At the top and bottom centers the handle is on the right and the width grows or shrinks symmetrically around the center. Explain in width settings when the edge can be dragged.
- Appearance settings offer a saved opening and closing animation for all eight positions. **Genie** is the default for new, absent or invalid settings. It tapers the panel into a curved funnel and pulls it into the associated edge center or corner, then reverses that motion on opening. The effect works within the drawer's own window using an in-memory image of its upright controls. The live glass material and background tint follow the same complete moving outline in both directions. With glass disabled or Reduce Transparency enabled, warp the solid system background with the controls. **Slide and Fade** uses an 8 pt shift in the direction of the anchor, independent of drawer width. **Scale** shrinks toward that anchor. The drawer keeps its accessory window lifecycle and the user's Dock settings.
- Apply the selected effect on the next transition. Reverse an in-progress transition from its current appearance using the same effect, keeping the live drawer session. Render on the display's refresh cycle and clip all effects to the drawer's display. Honor Reduce Motion immediately. Finish a transition when its anchor, frame or backing geometry is invalidated and recalculate placement after screen reconfiguration or disconnection.
- Derive the Genie mesh from the drawer's resolved width and height and its glass mask from the current window backing pixels in every sizing mode. Closing first narrows the attached end while the body holds its position, then draws the body through a smooth curve into a thumbnail with a longest side of at most 28 pt that preserves the drawer's aspect ratio. At corners the taper narrows across the diagonal and the drawer pulls toward the corner on both axes. Opening retraces that path. Hand off a visible Genie transition after presenting its endpoint. A drawable that stops presenting can still finish after a bounded wait.
- Begin opening while the initial directory loads. If its listing becomes available during the animation, refresh the controls on the moving mesh so the restored files appear during expansion.
- Use an adaptive AppKit floating-panel material with a mint tint for the key drawer and a neutral tint for the background drawer, including when pinned. Apply the color across the surface. Use opaque versions of the same colors with glass off or Reduce Transparency enabled. Background transparency starts at 30% and never dims text or controls.
- End native folder-search editing and clear its focus ring before starting dismissal. If dismissal reverses, keep the query and selection and make the visible files ready for keyboard input.
- New File hands focus to the native draft and preserves the originating drawer through edit, creation and cancellation. Name sheets, destination pickers, confirmations, menus, dragging and in-flight writes also retain their owning window while unpinned. Explicit disable still tears down the drawer.

## Open With application picker

Every nonempty selection offers Open With in its action palette, including folders, packages, mixed selections and files with an unknown type. Choosing Open With keeps the captured selection and replaces the action rows with application choices. Support name filtering, arrow keys and Return. Back or Escape returns to actions. Other Application opens a single-application picker; cancelling returns to the application list. A changed selection, a newer picker or dismissal invalidates previous results and pending choices. Selecting an application requests a one-time open of the complete selection.

## Search within the open folder

- Search the captured names of visible direct children, including their extensions. All space-separated terms must occur, in any order. Match case, accents and character width insensitively and keep the chosen sort order. An empty search restores the listing.
- Combine name terms with `kind:file` / `类型:文件`, `kind:folder` / `类型:文件夹`
  and `ext:pdf` / `扩展名:pdf`. Accept full-width punctuation and an optional
  leading dot on the extension. Match the complete final extension of regular
  files only. Kind checks use the captured regular-file or directory flag.
  Unknown or incomplete filters remain literal name terms.
- A filter menu in the search row offers files, folders and common extensions
  from the current snapshot. Choosing or removing a filter replaces recognized
  filter terms while keeping name terms and returning focus to search. Keep the
  active filter visible as editable text and support typing other extensions.
  Disable the filter menu during inline rename, as for Clear Search.
- Keep folder search on its own full-width line below the directory heading, with sort and view controls beside the heading. A nonempty filter offers Clear Search in place of the shortcut hint. Clear restores the unfiltered listing and focuses the search field without changing the directory, sort or still-visible selection. Leave marked text to the input method. Escape retains its existing focus behavior.
- Prepare search names and sort the directory snapshot off the main thread. Reuse that snapshot between keystrokes without filesystem access or a persistent index. Cancel obsolete searches and discard completions after edits, navigation or dismissal. Selection and file actions must refer to visible, current results. Return in the search field selects the first result for that query.

## Sort order and views

Offer natural name order, file kind (grouped by filename extension), size and modification time. Mix folders and files by the active field by default. The separate Folders First switch places folders first in either direction. A newly chosen name or kind sort starts ascending, size or date descending. Equal values use natural ascending filename order with a deterministic spelling tie-break. Save the field, direction and Folders First switch. A missing or invalid switch defaults off and preserves the saved field and direction. Preserve selected identities when reordering. When sorting by modification time, give the time priority over size in a narrow list and show the time of day for today's items.

Offer icon, list and compact list views in a named view picker. The ordinary list shows metadata where space allows. Compact list rows prioritize filenames and use less vertical space. Preserve the file selection, search and folder when changing views. Remember the view and sort preferences. Older settings start in list view sorted by ascending name.

## Local keyboard controls

With keyboard focus on the file collection, plain Down and Up select the next and previous visible items in sort order in every layout. Down wraps from the last item to the first, and Up wraps from the first to the last. From an empty selection Down starts at the first item and Up at the last. Scroll the new selection into view. Right enters one selected browsable folder. Left goes to the parent through the existing folder access flow and selects the departed child if the parent listing still contains that directory identity. Option-Command-A clears the selection without changing the query. Text editing, overlays, sheets and modifier-assisted selection keep their native keys.

While the drawer owns keyboard focus, Command-K opens or closes actions for its current file selection. Keep the application's Favorite Locations shortcut available in other windows. A selected browsable folder offers FileMint's template creation draft targeting that folder. Keep the drawer at its original location and require Create to write.

In the action panel, Return runs the highlighted row. Other visible key hints invoke their corresponding actions directly. Preserve native text editing in the action search, including copy, paste and composing text.

Command-Delete in the file list and Move to Trash in the action panel open the same native confirmation sheet. Leave initial control focus to AppKit. A fresh Return activates the primary Move to Trash button, and Escape cancels while preserving the selection.

After successfully moving one item to Trash, select its preceding visible neighbor in the current filter and sort order if that same item survives the refresh. For example, deleting index 4 from 0–5 selects index 3, so Down reaches the new index 4 and Up reaches index 2. With no preceding item, leave the selection empty so Down starts at the new first item. Keep the usual refresh rules for failed or multi-item operations.

The drawer handles Command-W to close, Command-Shift-P to pin, Command-N to create a file and Command-Shift-N to create a folder while it is the key window, including when folder search has focus. Command-1 through 9 open the first nine standard places in sidebar order. In the file list, Command-Option-1, 2 and 3 switch to icons, list and compact list. Use plain Left to go to the parent, plain Right to enter a selected folder and Command-O to open a selection. Name editing, IME composition, menus, sheets and drafts retain priority. File selection, rename, preview, copy/move, copy paths, reveal, favorites, Trash and restoration remain local to the file list.

Command-F focuses folder search. Return from search selects a result and moves focus to the file list. While folder search owns focus, Escape returns focus to the file list and preserves the query and filtered results, including when the field is empty. Escape in the file list closes an open preview first, or closes the drawer when there is no preview.

Show shortcut hints by default, including on migration. A saved switch in drawer settings controls contextual key hints and the compact keyboard guide. Hiding hints keeps the same keyboard behavior.

## Sidebar and readability

Keep standard places and user-added folders accessible in a scrolling leading sidebar, including on first open. Show named rows whenever it is expanded. At narrow widths the expanded location list uses the content width. Choosing a location returns to the files. Collapsing Locations gives the file browser the full content width. The Add Folder picker writes to the existing Favorite Locations catalog. Display its saved folders across sessions and keep favorite files in their existing surfaces. Resolve a location only when activated. Use regular-size native controls, legible navigation, filename and feedback text, and larger icon targets.

Make the Locations menu discoverable with a disclosure glyph. Allow room for the full names of standard locations and their shortcut hints. Use matching hover and selection treatments in the sidebar and action pickers. Keep application search above application choices like action search. Visually separate a genuinely empty folder from no matching results and offer the existing folder picker when no location is open. At 240 pt keep the current path, copy, search, actions, shortcut guide and automatic preview accessible, shortening labels and retaining accessible names. Give list metadata clearance from the overlay scroller. Show the match count in context while filtering without a selection.
