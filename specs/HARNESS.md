# FileMint Harness

The Harness is the executable contract between SPEC and implementation.
Read this matrix when planning or performing verification. Open only the detailed
checklist for the changed surface; do not preload all checklists at task start.

## Choose checks by change

Choose by the current task's intent and actual edits, not the code mentioned in
a plan or the domains read. Reading SPEC/HARNESS, starting a task, writing a plan
or changing a future requirement does not itself trigger `make verify`.
By default, run applicable tests after completing the relevant code, logic or
runtime-flow change. There is no mandatory pre-change baseline. Run a targeted
pre-change test only to reproduce a defect, investigate an existing failure or
fulfill an explicit request, and state that purpose before running it.
For an explicit verification request or a diagnosis requiring execution, run the
requested or smallest relevant check and state why it is needed. Do not expand
a generic review/check request into the full suite automatically.

### Default acceptance

Passing applicable automated checks is the default completion evidence for the
behavior they cover. Core rule or file-transaction changes can be accepted with
SPEC-based unit/integration coverage and the required checks below when native
interactions and system boundaries are unchanged. Tests must call production code
and assert observable results against independent expectations. File operations
need real isolated fixtures and preservation/failure checks, not only mocked
success responses. Test counts or line coverage alone do not establish acceptance.

Select additional native checks only when the change affects UI interactions,
Finder delivery, authorization, cross-process/persisted access or installed-update
behavior; when diagnosing a native regression or an automation coverage gap; or
when explicitly requested. Run the smallest affected scenarios from the linked
checklist, using an existing isolated fixture where it covers that boundary.
Actual Finder callbacks, system permission persistence and installed updates need
the corresponding signed/runtime environment; an injected fixture does not prove
them. A missing required environment remains blocked, not passed.

Compiling the app is separate from packaging, installation and GUI acceptance.
Do not build an installable Debug package, replay every feature or repeat unrelated
native QA as a routine prerequisite. Release verification still follows the
distribution contract. Broaden checks only for additional affected surfaces,
new failures or a concrete unresolved concern.

### Bounded acceptance rounds

- Before involving the user, state the changed behavior, selected checks and
  completion condition. Prepare the build, synthetic examples, isolated folders
  and automatic result checks first. Ask for user actions only at a system or
  subjective interaction that automation cannot cover.
- Budget one user-assisted round for 15–30 minutes. When a tool cannot observe
  the required state or the budget is reached, preserve the evidence and isolate
  the unresolved issue for diagnosis. Do not keep extending the user's checklist,
  retry an unavailable environment repeatedly or turn an unobserved check green.
- Run automated coverage once after the relevant implementation is complete.
  Repeat only for changed inputs, an observed failure or an explicit rerun.
  Keep a failed result when a focused diagnostic later passes; do not silently
  retry until green or restart unrelated passing scenarios.
- Technical correctness, first-time-user research and publicity assets have
  separate completion states. Schedule agreed experience/material requirements
  at their phase boundary; an ordinary fix does not restart them. Signing,
  installation, publication and file/authorization safety gates still apply.
- Reuse evidence only after comparing its relevant source/configuration and
  environment with the current change. Keep its original revision and run ID;
  describe it as retained evidence, not a new execution. Fixture/screenshot-only
  fixes require their affected checks, rather than replaying unchanged product
  paths. Missing environments remain explicit gaps with their delivery impact.

For affected native surfaces, use `make native-qa-plan`, then
`make verify-native-affected`. Automatic checks default to quiet operation.
Never take keyboard focus, show windows, send input or register global hotkeys
in a quiet run. Keep builds, offline and background checks available. Report
deferred foreground checks separately as blocked, never passed. Only an explicit
request for foreground interaction enables `NATIVE_QA_FOREGROUND=1`. A release
request or a suite selection alone does not opt in. For foreground tests prefer
a display other than the user's working display when available. See
[native execution and scope selection](verification/native-qa.md#automated-local-checks)
for committed changes, explicit scopes and manual boundaries. This command is
separate from the offline `make verify`; a green source CI does not imply it ran.

| Changed surface | Automated checks | Additional evidence / load when needed |
| --- | --- | --- |
| Read-only questions, analysis, review or planning | None by default | Inspect relevant source/contracts; distinguish static findings from runtime evidence. |
| Documentation only: context routing, domain docs, agent workflow, roadmap or task plans | `make verify-context` for context-document changes; otherwise inspect changed text and local links | Check representative routes when routing changes; preserve product rules. No Swift tests, app build or full `make verify` solely for these edits. Published site content follows the website row. |
| Executable test infrastructure, Harness code/cases, verification scripts or Makefile verification targets | `make verify` after implementation | [Core checks and case format](verification/core.md) when Harness behavior changes. Editing instructions about tests is documentation only. |
| Core rules, names, templates, preferences, tickets | `make verify` after implementation | [Core checks and case format](verification/core.md); native QA for changed UI interactions. |
| App, SharedUI, Finder, login, windows or authorization | `make verify`; unsigned `CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO make build` | [Finder/native checks](verification/finder.md), only affected scenarios. A build is not runtime proof. |
| About or updater | `make verify`; unsigned app build for app-code changes | [Update checks](verification/updates.md); network smoke for client changes, sandbox flow for save/download/open changes, native scheduling checks for timer/cancellation changes. |
| Website, site dependencies, README includes | `SITE_BASE=/FileMint/ pnpm run site:build` | Inspect affected pages and base-path links. Build success is not live deployment. |
| Native appearance or icon assets | Unsigned app build; `make icon` only when icon sources change | Inspect affected native surfaces. Core tests are also needed when behavior changes. |
| Source CI workflow or app/extension compilation setup | `make verify`; unsigned `CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO make build`; workflow syntax and failure-gate checks for CI edits | Confirm the main executable and embedded Finder extension executable exist. Compilation changes alone do not require GUI QA. |
| Build, packaging, signing or release | `make verify`; Release build and applicable artifact checks | [Distribution procedure](../docs/DISTRIBUTION.md), [Finder QA distribution checks](../docs/FINDER_QA.md#distribution). Publication remains a separate action. |

The existing `make verify` runs context and compression-artifact checks, Swift tests and the public JSON
harness plus real CLI regression, fork-sync permission/merge/CI-dispatch regressions,
appcast and signing-entitlement preparation tests.
GitHub token regressions pass classic, approximately 520-character and longer
stateless fixtures through production API adapters and Git's credential protocol;
when GitHub CLI is installed, its real credential helper is also exercised offline.
`make verify-github-token-live` separately performs authenticated read-only release
and tap API requests plus a credential-helper round trip with the existing identity.
Source CI runs that live check with its job `GITHUB_TOKEN`; local OAuth success does
not prove installation-token compatibility. Token contents are never reported.
It also checks native-runner selection, subprocess failures/timeouts and reporting
without launching GUI fixtures or accessing signing credentials.
It also runs restricted subprocess regressions for batch-rename metadata capture
and private grant publication under native permission failures.
File-information metadata-only capture and denied content reads are checked in
another restricted subprocess, without GUI or user-directory access.
It stays offline and does not build the app/extension or website.
PR and main-branch CI invoke that same command and build the unsigned Release
app and embedded Finder extension independently on arm64 macOS 15 and macOS 26.
XcodeGen is ensured before the build; package resolution may use the network.
This conservative CI baseline is separate from the locally selected checks above.
Both tests and compilation in both jobs must pass the stable `Verify core behavior`
aggregate check. Runner/toolchain versions are recorded in each job; native,
signed-artifact and website checks are not implied by a green CI run. The matrix does not
exercise macOS 13/14 or installed Finder/UI behavior. Swift tests and the JSON
CLI share the JSON cases; those cases are not independent coverage counted twice.

The hosted matrix is defined in the [source CI workflow](../.github/workflows/ci.yml).
Older supported systems need separate runtime checks; setting a deployment
target of macOS 13 does not replace running on macOS 13.

Compression artifact checks validate the local source/archive hashes, framework
ABI, arm64/macOS 13 target and system-only load paths. They do not rebuild the
third-party runtime or access the network. Encoding behavior is covered by the
image tests; native UI, sandbox and macOS 13 runtime evidence remain separate.

`make verify-context` checks local context-document links, anchors and the size
budget of `AGENTS.md` plus the SPEC index. It cannot prove that an agent loaded
the right rules or that tests cover the meaning of a contract.

## Local verification permissions

Use the execution permissions already known to be necessary for a selected
standard check on its first invocation. In this macOS Codex environment,
`make verify` has a confirmed SwiftPM `sandbox-exec` startup restriction: request
the tool's command-scoped escalation directly, reusing applicable approval.
Do not repeat a known-failing sandbox attempt or ask the user to reconfirm an
already authorized verification. The active tool and platform approval policy
still applies; report an approval denial rather than bypassing it.

Keep this permission choice scoped to the current FileMint checkout and the
required verification command. Review changes to its Makefile recipe, invoked
scripts, package build steps and dependencies before execution; a familiar
command name does not make changed code trusted. Use ordinary sandbox permissions
where sufficient, including documentation checks. This rule grants no blanket
shell access, `sudo`, installation or publication, and changes neither the checks
nor FileMint's runtime sandbox entitlements or system security settings.

## Native QA application identity

- Each native GUI QA kind has a fixed bundle identifier, a fixed launch path under
  `build/native-qa.noindex`, and a stable Developer ID designated requirement.
  Reuse existing fixture identifiers where they were already stable. Each kind
  keeps its own identity; never use the production FileMint identity as a fixture.
- When rebuilding, build and sign in a fresh staging directory, then publish only the
  completed verified application to its stable QA path. Refuse replacement while
  that kind or its receiver is running, or another publisher owns its lock.
  Build/signing failures preserve the last good QA app. Do not force-quit apps.
- Automatic native checks may reuse a verified QA build when its conservative
  input fingerprint, toolchain/build environment and pinned signed artifact all
  match. Each check still executes with fresh runtime data and logs. A cache miss
  or explicit rebuild must complete a fresh build; never fall back after failure.
- Keep fixture files, preferences, pending work and sandbox event logs separate
  for each run. Retain sandbox and entitlement behavior; do not broaden folder
  grants, clear privacy databases or write the user's FileMint stores.
- QA signing uses the existing local Developer ID certificate, or an explicitly
  selected `FILEMINT_QA_CODESIGN_IDENTITY`. Reject ad-hoc signing for a persistent
  identity and reject an unrequested change of the pinned signing requirement.
  QA builds never publish releases or export signing keys to CI.
- Stable QA identity supports saved Computer Use approvals; it does not create
  them. Initial migration may require one approval per kind. Verify approval reuse
  through actual repeated access before claiming it. Never modify Codex approval
  stores or substitute blanket shell/computer access.
- The explicitly requested access-migration prototype is a separate QA kind:
  its build 27 host is sandboxed and build 28 host is not; both Finder extensions
  remain sandboxed. It never changes production entitlements or uses production
  stores. Full Disk Access is granted only by the user in System Settings.
- Detailed workflow and verification: [Native QA](verification/native-qa.md).

## Completion evidence

- Matching product behavior exists in the owning [domain SPEC](SPEC.md).
  Intentional changes update that contract first; defect fixes preserve it.
- New or changed behavior has appropriate Harness/unit coverage. Naming,
  templates, creation and preferences require Core coverage; documentation moves
  preserve rules and links without manufacturing product tests.
- Checks selected from the matrix pass after implementation. Run `make verify`
  only where the applicable row requires it; no baseline run is required. Analysis and
  documentation-only work do not inherit implementation completion gates.
  If a required toolchain is unavailable, record the command and blocking reason.
- Run all applicable rows above, including build/native/artifact checks when
  those surfaces change. A missing environment does not turn a check into a pass.
- State the changed behavior, selected checks and why any additional native
  scenario is required. Passing automation is sufficient for its covered scope;
  list uncovered boundaries without expanding unrelated acceptance work.
- Report checks as `passed`, `failed`, `not-run` or `blocked`, with the tested
  revision/worktree, command, environment and result. Keep logs outside the
  default context and link them from the task or relevant acceptance entry.
- Record Finder/runtime limitations honestly in the relevant task and
  [acceptance history](../docs/ACCEPTANCE.md) when adding native evidence. Historical
  observations do not validate new changes. Follow the [handoff workflow](../docs/AI_PLAYBOOK.md)
  for work that must continue in another session.
