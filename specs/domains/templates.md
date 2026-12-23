# File types and templates

Load for: Preset/custom types, ordering, restoration, migration and template rendering.

Part of the [FileMint SPEC](../SPEC.md). This file owns the behavior below; other documents link here.

## File types

- Presets: txt, md, swift, json, html, css, sh, csv, yaml, xml, js, ts, py, sql,
  plus blank Word (.docx) and Excel (.xlsx) documents. The original seven text
  presets and the two Office presets are enabled on new installs; the other
  text presets can be enabled. Existing installations append new presets disabled.
- Settings → File Types can add/edit/remove saved custom types, including a
  display name, suffix, default filename and optional initial template content.
  Multiple templates may share a suffix; stable IDs identify templates. Changes persist and refresh Finder without
  restarting the app. Enabled types are shared by quick actions and the picker.
- Users can enable/disable, reorder, edit and remove every type, including built-in
  templates. Built-in templates retain stable IDs when edited. A removed built-in
  stays removed across relaunch and settings import until the user explicitly
  restores built-ins. Restoring built-ins preserves custom types and requires a
  confirmation. Template selection uses a quiet adaptive mint treatment rather
  than the system's saturated blue list selection; drag reordering still shows
  an exact insertion boundary and a restrained row-settling animation that
  respects Reduce Motion.
- Older preferences retain language, folder selection, template customizations,
  enabled state and order; newly added presets are appended disabled.
- Do not expose nonfunctional favorites, icon toggles, themes or dashboards.
- Every saved type has a default SF Symbol based on its file suffix (a generic
  document symbol for unknown suffixes) for Finder New File choices. The library
  uses a format glyph for built-in appearance and shows custom symbols when set.
  The type editor can select another available system
  symbol and primary/secondary colors or reset to the suffix default. A custom
  icon belongs to the stable template ID, persists with built-in and user types,
  and survives ordinary edits, ordering and settings import. Changing a suffix
  recomputes only an uncustomized default. Restoring built-ins restores their
  default icons while retaining custom types and their chosen icons.

## Finder placement and editing

- Each template has an independent Finder placement (Hidden / Main menu /
  Submenu), editable in the selection inspector. Icon editing stays in the
  template editor. Disabled templates retain placement and disable the inspector's
  placement control; hiding an enabled template never disables it.
- Single-click selects; double-click on the name/details/blank selection area
  opens the same ID-based editor as the keyboard-accessible Edit action. Drag
  handles do not trigger row editing.
  Keep hover state local to each row and the list lazy; compute default-template
  markers once per list snapshot. Ordinary scrolling must not animate the whole
  list or repeatedly sort templates for each visible row.
- Text and Office editors always show placement as part of the unsaved draft,
  including for disabled templates. Save commits it with the other fields; Cancel
  or Escape leaves settings unchanged; failed saves keep the draft. New drafts
  default to submenu, copies capture the source placement, edits retain identity
  and enablement. Do not add a cross-page shortcut to configure creation actions.
- Placement is local preference metadata, excluded from template-package V1.
  Skipped imports retain local positions; accepted/new copied imports use submenu.
  Copy within the app inherits placement; built-in restoration resets only built-in
  positions, and deletion cleans the corresponding local mapping.

## Multiple templates and defaults

- Each template stores an explicit suffix independently of its default filename.
  Decode older templates by preserving ID/name/content/order and deriving their
  legacy suffix once, including compound suffixes after `Untitled.`.
- Both Finder and the creation panel choose exact template IDs, with localized
  name and suffix visible. Search matches template names and suffixes.
- A user may choose one enabled default template for each suffix. Without a valid
  default, use the first enabled template by saved rank, then stable ID. Removing,
  disabling or changing a template's suffix invalidates its old default reference.
- Explicit template selection wins. Entering a complete name with the same suffix
  retains the selected template; changing suffix selects its default. Unsaved name
  and content edits survive same-format template switches. Unedited fields adopt
  the selected template's defaults; an explicit format change updates the suffix.
- Template changes, defaults and removal persist atomically; a failed save keeps
  the prior saved template configuration. Built-in restoration preserves custom
  templates and valid defaults. New preferences add no arbitrary defaults.

## Office document templates

- FileMint bundles an empty Word document and an Excel workbook with one empty
  worksheet. They have stable template and versioned asset identities, contain
  no personal metadata, and work offline without an Office installation or import.
  They use the same selection, naming, collision and editing rules as imported
  documents. They can be renamed, enabled, reordered, chosen as a suffix default
  or removed; explicit built-in restoration restores them and preserves custom
  templates and valid defaults. Upgrade never replaces a saved customization or
  revives a removed built-in.
- Bundled document references are distinct from managed imports and resolve only
  to known read-only package resources. Verify their format, byte count and
  digest before creation. Removing a bundled template changes preferences only,
  never deletes an asset or creates a private imported copy. Missing or damaged
  bundled resources produce no output and advise restoring built-ins or
  reinstalling FileMint; imported-asset errors retain their re-import guidance.
- Templates & Types offers New Text Template and Import Document Template. The
  native file picker accepts one regular .docx or .xlsx; folders, symlinks,
  cloud placeholders and macro-enabled formats are excluded. Read only the
  selected file while holding its picker grant, on a background worker.
- Validate the actual ZIP/Office package before saving: bounded directory and
  entry ranges, stored/deflated entries, CRC integrity, valid required XML and
  the matching non-macro main content type/relationship. Never extract paths,
  resolve XML external entities, run scripts/macros or launch an Office app.
- First-version limits: 64 MiB encoded, 4,096 ZIP entries, 64 MiB per expanded
  entry and 128 MiB total expanded bytes. Reject encrypted, split and ZIP64
  packages, malformed XML, missing primary parts and inconsistent formats.
- Store an independent private copy of imported documents in FileMint's application-owned template
  directory. Preferences hold a UUID, format, byte count and SHA-256 digest;
  no bookmark or original source path is needed after import. Old templates
  without an asset reference remain UTF-8 text templates.
- Imported templates use the selected document name initially. Users may edit
  the template display name and default filename, enable/order/default/remove it.
  Its format and contents are preserved; there is no embedded Office editor.
- Saving preferences after import is atomic. Failure removes only that new
  owned asset; removing a template deletes its asset only after configuration
  saved successfully and no remaining template references it. Never scan for
  or bulk-delete template files. Missing/damaged assets remain visible so the
  user can remove and re-import the document.
- Creation validates the stored regular file, size and digest, then publishes
  exact bytes as an independent file with no overwrite. Originals and template
  copies remain unchanged; unavailable assets create no output and give an
  actionable re-import message. Ordinary file associations are unchanged.

## Copy, preview and template exchange

- In Settings, the template library and selected-template inspector follow the
  [appearance contract](presentation.md#appearance). Filtering and selecting are
  window-local and have no effect on enabled templates, order or Finder menus.
  The full preview and template editor still use the existing preview gate and
  sample context.

- Copy opens an unsaved complete draft with a new custom identity and localized
  Copy suffix. Save enables and inserts it after the source (or appends if the
  source disappeared); Cancel changes nothing. Preserve icons, group, suffix,
  content, action and immutable Office reference. Preserve explicit defaults; if
  copying an earlier disabled source would change an implicit default, pin the
  previous effective default. Copies survive restoration;
  delete managed assets only after their last saved reference is removed.
- Template Preview is an independent local default-off gate. When off, remove
  preview controls and perform no preview work. When on, the inspector shows
  an excerpt and the full text preview displays exact resolved UTF-8 with a
  labelled fixed UTC example. Office previews use
  native Quick Look with one validated, private read-only snapshot per surface.
  Selection changes, disable and close cancel work and remove owned snapshots.
  Distinguish unavailable providers from invalid assets; neither edits originals.
- Each template owns none, revealInFinder, openWithDefaultApp or
  openWithApplication. Selected apps use a separate validated local registry or
  an inert portable hint. Hidden controls must round-trip these fields. Built-in
  restoration resets only built-ins to the current basic reveal preference.
- `.filemint-templates` version 1 is a stored-entry ZIP with strict manifest.json
  (format=filemint.templates, schemaVersion=1, templates, payloads,
  defaultTemplateIDs) and digest-named payloads. Array order is relative order;
  include exact UTF-8/Office bytes, metadata, enabled state and portable action
  hints. Exclude local registry/asset IDs, paths, bookmarks, gates and preferences.
  Generate independent IDs for new document templates. Map legacy IDs derived
  from managed assets to stable portable IDs, including default references.
- Limits: 100 templates/payloads, 64 Office payloads, 4 MiB manifest, 8 MiB total
  text, 128 MiB archive/outer payload, 256 MiB combined Office expansion; retain
  each Office validator limit and 32 MiB settings cap. Before materializing
  imported text, budget every accepted reference with JSON escaping, existing
  settings, metadata and the commit marker; skipped entries consume no budget.
  When the default selection exceeds the settings budget, open review with rows
  skipped so the user can select a subset that fits.
  Reject unknown/duplicate keys, invalid references/digests, invalid UTF-8/Office,
  unreferenced entries,
  encrypted/split/ZIP64/deflated outer entries, links, unsafe names, overlapping
  ranges and header/CRC mismatches before any managed mutation. Never extract.
- Required import review offers Add, Skip or Save as copy, never replacement.
  Identical portable fields/content skip; changed ID/name conflicts copy. Suffix
  alone is no conflict. Reserved/used identities remap; copies receive unique
  localized names. Preserve local order/defaults/tombstones and append accepted
  entries. Optional default adoption fills only suffixes without valid explicit
  defaults and reviews effective changes. Only apply explicit package defaults
  when opted in, including for new suffixes. All-skipped imports change nothing.
- Validate a bounded immutable input snapshot, bind review to saved settings,
  and require renewed review if they changed. Journal fresh asset IDs before
  exclusive publication, atomically save one merged configuration plus transaction
  marker, then notify once. Roll back only transaction-owned assets. Recovery
  reads exact journal entries, retains referenced assets and preserves corrupt or
  replaced evidence; never scans. Block template mutations during commit/recovery.
  If interruption predates recording a staged asset's identity, retain unidentified
  staging bytes in their private transaction directory and release the template
  mutation blocker after reconciling all known published assets.
- Export selected/enabled/all/custom scopes through a native save panel, validating
  complete bytes on a worker before publication. For a new file follow the
  [exclusive publication rules](creation.md#safe-creation-and-performance), including
  the visible-copy limitation on volumes without atomic publication. Cancel/failure preserves
  existing destination bytes. Packages never enable features or discover/open apps.
  Capture the selected directory and absence or exact regular-file version on
  confirmation, before encoding. Publish exclusively. Verify a claimed version
  before replacing it and restore or identify its recovery location on failure.

## Library organization

- Edit a template's group in the text or Office editor, choosing an existing
  group or entering a name. Use the existing portable group field. Empty input
  returns to Custom. Keep copied groups and never add local pins to V1 packages.
  Localize preset group labels in the library and editor without rewriting saved
  keys. Preserve custom names and distinguish them from translated labels.
- Combine a group filter and local name, alias or suffix search with the enabled
  filter. Include disabled rows for management and preserve distinct stable IDs.
  No content indexing. Show each template once. Pins precede ordinary rows,
  in the user's pin order. Moving a pin changes only this order. Ordinary moves
  still change saved ranks. Never drag across the pin boundary.
- Persist enabled pins separately from rank, defaults and Finder placement.
  Remove duplicate, missing and disabled pins on load/save. Reset built-in pins
  on built-in restoration. New and copied templates start unpinned.

## Project folder templates

- Templates & Types manages named, reusable structures in local preferences.
  Add, edit and remove structures independently of file templates. Each row
  specifies a relative directory or relative filename and an exact
  enabled text or Office template ID. Include implicit parent directories once.
  Missing, ambiguous, disabled or suffix-incompatible references require repair,
  never substitute another template. No package export or Finder registration.
- Validate before saving and previewing. Limit to 64 structures, 128 entries per
  expanded structure, 12 levels, 255 UTF-8 bytes per component and 128 MiB total
  output. No absolute or empty components, traversal, separators within names,
  control characters, package directories, duplicate or case/normalization-ambiguous
  paths, or file/directory conflicts. Use [project creation](creation.md#project-creation).
  Distinguish structure-name errors from invalid project folder names. Keep
  the path, source and row actions identifiable while editing a long list.
- Structures use literal paths by default, including saved structures without
  a root pattern. An explicit per-structure switch enables a root-name pattern
  containing `{{project}}` and permits `{{client}}`, `{{project}}`, `{{date}}`
  and `{{year}}` in it and individual path components. Reject malformed or
  unsupported path tokens, unsafe components and nonliteral file suffixes.
  Keep the editor draft on errors. Explain the same variables in starter text.
  Save only the pattern and structure, never the values used for one project.

## Working context

- Implementation entry points: `CorePackage/Sources/FileMintCore/FileTemplate.swift`, `DocumentTemplateStore.swift`, `OfficeDocumentValidator.swift`, `TemplateRenderer.swift`, `CustomFileDraft.swift`; type editing in `App/FileMint/TypesPane.swift` and `PreferencesModel.swift`.
- Verification: [Core checks](../verification/core.md); native type editing in [Finder QA](../../docs/FINDER_QA.md#types-and-preferences).
- Expand context only when needed: Load [creation](creation.md) for filename, suffix, token or content semantics; [startup](startup.md) if unrelated saved preferences or migration defaults are affected.

## Filename rules

- Text and Office templates can use a filename rule in their default name. Provide
  insertion controls, an editable pattern, a live filename example with UTC date
  information and inline validation in the template editor. When the pattern uses
  `{{project}}`, offer an optional default project. Without one, label the example
  as a sample using FileMint (or X if space is limited) and request the project when creating. Never store
  a sample as a user's default.
- Keep the suffix separate and literal, append it once, and replace a previous
  complete suffix on format changes. Reject unsupported, unmatched or nested
  double-brace tokens and unsafe rule inputs before saving. Keep the draft intact.
  Use [creation](creation.md#filename-resolution) for expansion and validation.
- A missing rule means a literal filename, including in older settings, old
  packages and imported document names. A rule can be enabled for those names.
  Limit literal default filenames to 255 UTF-8 bytes including suffix on save,
  exchange and creation. Preserve existing settings for correction. Render
  inspector excerpts as bounded prefixes. Full previews and writes use the
  [creation expansion limit](creation.md#the-two-creation-paths).
  Copy, save, reload and template exchange preserve the rule and default project
  alongside the pattern. The V1 template record may include a strict optional
  `filenameRule` object with only an optional string `defaultProject`; omit it
  for literal names. Treat changed naming metadata as a template conflict.
- Filename examples are independent of the content preview switch. Gated content
  previews use that same example filename and the existing fixed UTC instant.
