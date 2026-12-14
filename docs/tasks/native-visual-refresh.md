# FileMint and FileDraw visual refresh

Status: complete
Next action: none for the native refresh. Refresh the remaining website examples when matching fixtures are available.

## Objective and scope

Carry the FileMint site's light, tactile visual style into both native interfaces.
Preserve the working area, platform controls, file semantics, shortcuts and all
saved choices. Review a real settings window, a drawer and a search or creation
panel using isolated fixtures. Leave installed applications and releases alone.

## Selected context

- [Presentation](../../specs/domains/presentation.md), [drawer](../../specs/domains/file-drawer.md),
  [search](../../specs/domains/startup.md), [templates](../../specs/domains/templates.md),
  [drafts](../../specs/domains/creation.md), [file tools](../../specs/domains/file-tools.md),
  [image tools](../../specs/domains/resource-tools.md), [updates](../../specs/domains/updates.md),
  [favorites](../../specs/domains/favorite-locations.md)
  and [app picker](../../specs/domains/open-with.md).
- [Design system](../../App/FileMint/DesignSystem.swift), [settings](../../App/FileMint/ContentView.swift),
  [FileDraw](../../App/FileMint/FileDrawerView.swift) and [native draft](../../SharedUI/CustomFileSavePanelController.swift).
- [Harness](../../specs/HARNESS.md) and [native checks](../../specs/verification/native-qa.md).

## Decisions and progress

- Kept the existing theme, accent preferences and split window layout. The
  common palette now supplies a porcelain or graphite canvas, an accent wash,
  raised symbols, pill buttons, keycaps, file badges and layered folders.
  Increased contrast suppresses the wash. Document content keeps its own colors.
- Applied those controls to settings, template editing, quick search, favorites,
  tool windows and the AppKit draft. FileDraw keeps the native list, search
  editor, window materials and keyboard routes. Its web demo shares the header,
  search, folder and keycap treatment.
- The fixture now distinguishes a regular settings window taking focus from
  controls being absent. Quick Search checks observe completion of the settings
  handoff before opening a new search. The capture fixture waits for actual
  editors. None of these changes modify the app's focus policy.

## Evidence

Primary working tree based on `938e725`, arm64 macOS 27.2.1, Xcode 27.2,
Swift 6.4.2. Native report directories below are under `build/native-checks.noindex/`.

| Check | Result | Observation |
| --- | --- | --- |
| `make verify` | passed | 518 Swift tests across 54 suites, five CLI cases and offline checks in `build/visual-refresh-verify.log`. |
| Unsigned Release `make build` | passed | App and Finder extension executables present. Existing async API warning in TemplatePreviewView. See `build/visual-refresh-final-release.log`. |
| `make native-qa-plan`, selected suites via `make verify-native-affected` | partial | `run.fsaui2ha` passed Design UI and update summary but failed the combined drawer settings focus and controls assertion. |
| Full selection with final product code | partial | `run.27yxkr5k` passed batch rename (196 assertions), templates, opening after creation, default app, file tool settings, file info and QR, resource tools, design UI, update summary and favorites. Drawer focus failed before the position grid. Quick Search lost its window before scoped keyboard navigation. |
| Separate keyboard diagnostic | failed | `run.cz9vni4e` reached restoration after Escape but did not complete navigation to About via All. |
| Focus diagnostics with the screen locked | blocked | In `run.ggdtnwum`, the settings window and Quick Search were visible but inactive and could not become key. macOS reported a locked console. This does not establish the cause of the earlier intermittent failures. |
| `NATIVE_QA_SUITES=file-drawer,quick-search make verify-native-affected` after unlock | passed | In `run.zeuua8zr`, the drawer passed all eight positions, refocus with a filter and selection, layout, menu, keyboard, drag and animation checks. The test pasteboard emitted sandbox extension warnings. Quick Search passed scoped keyboard navigation, query restoration, modal priority and FileDraw launch. |
| Website build | passed | `SITE_BASE=/FileMint/ pnpm run site:build` passed 50 tests and the static build. Checked 12 pages and 682 internal references without broken links, missing fragments or duplicate IDs. |
| Chrome on loopback | passed | The home page loaded updated FileDraw, Quick Search and template captures. The interactive demo filtered eight sample items to one and opened its selected-file action panel. |

The focus retest used the same product sources, native resources and toolchain
as `run.27yxkr5k`. Changes since then affect only the test window setup,
observations and website capture path. The ten unaffected results above are
retained from the original run.

Reviewed the bilingual light and dark settings captures, including template
editing and a custom accent, creation, QR results and FileDraw at minimum
width. The OS denied direct inspection of the separate batch rename sandbox
artifacts. Its rendering checks are automated evidence only.

Earlier website captures lost the search or drawer window. After pinning the
sample drawer and waiting for screen capture readiness, the signed fixture
completed both languages using synthetic projects. Reviewed and replaced 19
matching images at their existing dimensions. Excluded the English Quick Search
capture because its editor contained unfinished input. Kept the previous image
for that example and the existing curated photo and app-list examples. No
live website or recording was changed.

## Handoff

No changes to file operations, shortcut bindings, grants or system menus.
The native template workflow reported DOCX and XLSX previews unavailable.
No installed app replacement, Finder callback, cross-restart grant, older OS,
physical keyboard or release testing. No upload, tag or deployment.
