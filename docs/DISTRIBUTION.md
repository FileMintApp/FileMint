# Distribution

## Developer ID releases and the 0.5.3 exception

The historical 0.5.1 release uses GitHub-hosted builds, universal ad-hoc-signed
app bundles, a DMG, a portable SHA-256 checksum and GitHub artifact attestations.
It was not Apple notarized. Its installation limitations remain in the release notes and
[legacy installation guidance](INSTALL.md#旧版本兼容性--legacy-compatibility).

An ad-hoc signature validates bundle integrity but does not identify a trusted
Apple developer. GitHub provenance identifies a repository/workflow/source
commit; it does not grant Gatekeeper or Finder extension trust.

The published 0.5.1 GitHub attestation refers only to that historical Actions
build. A locally built release cannot claim GitHub Actions build provenance.

Version 0.5.3 is a one-time early release explicitly requested by the owner while
its exact signed DMG submission was still `In Progress` at Apple. The app,
Finder extension and DMG are Developer ID signed, with hardened runtime and
secure timestamps, but there was no notarization ticket at publication. A
2026-09-15 `notarytool info` query returned `Accepted` for the exact published
DMG under submission `11ed351a-020e-4107-bfae-72d0a8daec52`. Apple publishes
the resulting ticket online, so Gatekeeper can retrieve it for this unchanged
DMG when the Mac has network access, including copies downloaded before
acceptance. The published asset and portable checksum remain unchanged and the
DMG has no stapled ticket, so offline verification can still fail. Its GitHub
release notes and installation instructions must preserve this chronology.
The 0.5.3 asset is not replaced; a future version is required for a stapled,
independently verified release.

Subsequent public stable releases are built on the owner's M-series Mac with
full Xcode from a clean,
tagged commit. That Mac signs the Finder extension, app and DMG with Developer
ID Application, submits the DMG to Apple, staples its ticket, verifies the
mounted app and final checksum. It copies that same signed app from the accepted
DMG, staples the app ticket and archives it with `ditto` as a ZIP. It then uploads
both validated archives, their checksums and their separate appcasts
to a draft GitHub Release. The normal release command refuses missing credentials,
rejected notarization or a mismatched artifact. Existing release assets are
never replaced; use a fresh version for corrections. GitHub CI runs automated
tests and compiles the unsigned app and Finder extension without rebuilding the
release artifacts.
Before publication, a GitHub job downloads and checks both uploaded draft archives
without using Apple credentials or claiming it built the binary.

Local packaging also uses a temporary build directory and unregisters/removes
its own app and extension on exit. Xcode automatically registers macOS products;
leaving that development copy discoverable can make Finder load it instead of
the installed release. Do not leave packaging or mounted-image registrations
behind after installation checks.

Local `make package` still defaults to ad-hoc signing for development checks.
The main app also embeds the local `FileMintCompression.framework`; sign it
before the host and verify it with the other bundle components. Its exact
dependency sources and rebuild recipe must be present in the matching source
tag before distributing the binary. Normal builds/tests do not fetch or rebuild
this runtime. See [image compression runtime](../ThirdParty/ImageCompression/README.md)
for provenance, notices, replacement and artifact verification.

For a normal notarized public version after 0.5.3, use the following sequence
whenever the owner asks to “构建发布”. The phrase authorizes the full release; a
request only to build, commit or prepare a candidate stops at its named stage.
The stages separate local artifact preparation, draft upload, verification,
public availability and website deployment. On 2026-10-08 the owner chose to omit
local remote-asset downloads and content comparisons, verify a draft before making
it public, and deploy the verified website build afterward. The owner confirmed that the public update path
was validated across three recent small releases, so routine releases do not repeat
temporary app installation, launch/UI review, website screenshot capture or old-to-new
installation acceptance. The standalone UpgradeQA fixture is omitted from the
standard workflow; this does not skip any step of `make release-local` or
`make publish-local`. When updater, signing, packaging, installer permissions or
appcast behavior changes, select the applicable checks from
[HARNESS](../specs/HARNESS.md), including signed old-to-new runtime evidence when
installation behavior is under test. UpgradeQA remains a case-specific installer
diagnostic, not an automatic substitute for that evidence.

### 1. Prepare the source

1. Inspect the latest GitHub stable release and its appcast, the current main
   branch, and changes since the last tag. Choose a new three-component version
   and strictly higher numeric build. Set both once in `project.yml` under
   `settings.base`. `build_release.sh` and `package_release.sh` use those values;
   do not edit generated `FileMint.xcodeproj` or keep a second version default.
2. Put the current version at the **first** `# FileMint VERSION` heading in
   `docs/RELEASE_NOTES.md`. Write only verified shipped behavior and any migration
   instructions. Commit website/README copy that announces this release together
   with its release-note heading. The independent site deployer reads that heading
   and waits for the required public version.
   The first arm64-only release must state its macOS 13 minimum and that
   earlier Intel installations cannot update to it; keep older release records
   accurate to their original universal artifacts.
   The publishing script extracts only this section for the GitHub Release body.
   For versions after 0.8.0, copy [the release-note template](RELEASE_NOTES_TEMPLATE.md)
   and replace its example text. Keep all eight bilingual headings in order.
   Each summary contains one plain-text headline of at most 120 Unicode scalars
   and one to four `- ` highlights of at most 240 scalars each, on individual
   lines. Do not use HTML, links, images, emphasis or code in these summaries;
   Markdown belongs in Details. The complete current-version notes must fit in
   64 KiB UTF-8. Lead with user value, give the actual entry path and opt-in steps,
   and retain supported scope and migration limits. Metadata checks enforce this
   format before build/publication; older release records remain compatible.
   The app reads the same summary from the GitHub body, so no second app-specific
   copy or new asset is needed. Do not update public historical Release bodies.
3. Finish applicable feature verification, commit the release preparation on
   `main`, and create `vVERSION` at that exact commit. The local release command
   rejects an unclean tree, mismatched tag, stale notes, or a version/build that
   does not exceed the latest published appcast. Do not move an existing tag.

### 2. Build and inspect the candidate

Keep Apple notarization credentials in the local `FileMint` Keychain profile (or
use the supported local credential variables). Run:

```sh
make release-local
```

This runs `make verify`, builds arm64-only executables, compiles/tests the production
Sparkle driver, signs app/extension/helper contents, submits the DMG once for
Apple notarization, staples the accepted ticket, and derives the ZIP from its app
after stapling the app ticket. It verifies both apps, embedded entitlements,
checksums and signed feeds, including an identical app code hash across the two
archives. It saves the final DMG/ZIP, their `.sha256` files, both appcasts and
source manifest under `build/`. A missing Sparkle installer
configuration or feed now fails the release, even when other signatures pass.
Keep the final files intact. If notarization is pending or its wait times out,
the script retains the staging DMG, its submission ID and `source.json` recording
the original source commit, tag, version and build. Check that same ID at
Apple, then resume with `FILEMINT_RESUME_STAGE=/path/printed/by/script make
release-local`. Resume first requires the original clean tagged source to match
`source.json`; a different commit or a legacy stage without that record is rejected
without changing the retained files. Restore the original source or build a new
candidate; do not manufacture a source record for an older DMG.
This also verifies the submitted or recorded stapled DMG hash; a
pending submission waits on the same ID, while a completed ticket is revalidated
without another upload. Stapling uses a private copy and records its verified
hash before replacing the submitted file, so interruptions preserve a recoverable
stage. ZIP packaging records its source DMG and final ZIP hashes in the retained
stage; resuming checks those hashes and reuses the ZIP without replacing its bytes.
If the ZIP has not been created, derive it from the accepted DMG without another
build or notarization submission. Matching existing appcasts are verified and
reused. If Apple rejects the submission or any
other check fails, stop and diagnose before making a new candidate.

No separate UpgradeQA run is required by the standard release procedure.
`make release-local` still runs all offline tests and production Sparkle-driver
checks, then validates both signed, notarized applications, their tickets,
entitlements, architecture, checksums, code-hash equality and appcasts. Record
those results against the release commit and both final archive SHA-256 values. For changes that need native update
evidence, follow the affected checks in
[Update verification](../specs/verification/updates.md#sparkle-installation-checks);
the UpgradeQA fixture is only an optional diagnostic there. Report installed Finder,
minimum-supported-macOS and managed-device evidence separately when unavailable.

### 3. Stage and verify a draft

After local artifact checks pass, run:

```sh
make publish-local
```

This rechecks both local archives, checksums, appcasts, source commit and certificate
against the local manifest, pushes `main` and the tag, and uploads the six assets
to a **draft** Release. Draft staging is reported as not yet available for online
updates. It never uploads the local source manifest or Apple credentials, downloads
remote assets locally or compares remote bytes/hashes with local files.

The command saves `build/FileMint-VERSION.publication.json` beside the verified
candidate. This local journal binds the source manifest, Release ID, asset IDs,
required website work and exact Actions request/run IDs. Preserve it for recovery;
do not commit, upload or manufacture it for an unrelated existing Release. A lock
prevents simultaneous local publication of the same candidate. Interrupted draft
uploads can add missing assets, but never replace an existing asset.

Source CI must succeed for the exact release commit on `main`. The command explicitly
dispatches the candidate workflow against the release tag; that job reads the
draft assets with authenticated GitHub access and performs the existing complete
DMG/ZIP, Developer ID, notarization, Sparkle helper and embedded-entitlement checks.
ZIP signatures and bounded entries are checked before extraction. The two
verified app code hashes must match, and each feed must point to its own archive.
It additionally requires the expected source version/build and download sizes.
The portable checksums must match the full shasum output, including a single
final newline. Candidate verification and the promotion lease check the draft
body against the committed notes for this version. Restore the reviewed text
before resuming if someone edited the draft.
No Apple or Sparkle signing keys enter Actions. The local GitHub identity needs
release-write and Actions-dispatch/read access; missing permissions stop the draft.

When website inputs differ from the previous stable tag, a website build for this
release commit must also succeed and produce a retained Pages artifact. No matching
run does not mean the build is optional. Unchanged website inputs are explicitly
marked not applicable. Independently reviewed main-push website builds deploy
their successful static artifact even when App development has advanced beyond
the latest public stable release. New-release copy remains part of this release
workflow; release-dispatched builds never auto-deploy it before the application
is public.

### 4. Promote the verified candidate and confirm online updates

After the required Actions succeed, `make publish-local` rechecks their saved
identities and the draft asset set. It briefly reserves the canonical remote
branch `filemint-release-promotion` using a unique marker stored in the local
journal. Under this lease it rechecks Latest and promotes the same draft.
An older candidate stays a draft. If the predecessor changed to another lower
version, resume the journal to check its version, build and website inputs.
If another publisher holds the lease, finish or resume that publisher first.
A lost response is reconciled by Release ID and the lease is removed using its
exact marker. The appcast retains
the final public tag-based asset URLs throughout draft staging; clients never
receive draft URLs. Sparkle keys, signing, installer configuration and scoped Mach
permissions remain part of the mandatory artifact checks.

Only after GitHub confirms the public release, Latest identity and final download
metadata should the command report that online updates are available. If the
promotion response is lost, query the saved Release ID to reconcile the result.
If GitHub cannot be queried, report that publication status is unknown and retain
the journal; do not assume that publication failed or upload another package.

### 5. Deploy the website and finish applicable distribution work

If website work is applicable, explicitly dispatch deployment after publication.
The deployment job checks the public Release and exact successful website build,
downloads its retained Pages archive on the runner, and deploys it without rebuilding.
The journal binds a main-branch dispatch to the actual GitHub run SHA and ID.
A paused publisher can rediscover its unique request after main has advanced.
After the release website has deployed, or when it has no changes, the publisher
checks for a newer main commit. Its follow-up runs under the Pages deployment
lock and can publish the current main-push artifact that waited for this release.
It verifies the public release commit, the current head, the source workflow
and the retained artifact. A pending website build deploys on its own successful
completion. If that build failed, rerun the exact main-push build. The journal
keeps the earlier application publication intact if website follow-up fails.
Once the release website has deployed, recovery verifies its saved deployment
run and attempt and continues unfinished main-push work without requesting the
old archive again. Tap validation reads the [specific GitHub workflow run
attempt](https://docs.github.com/en/rest/actions/workflow-runs#get-a-workflow-run-attempt)
used to build that site. A later rebuild cannot change the deployment receipt.
The archive is retained for seven days. A successfully rerun website build for the
same source can supply a fresh artifact for unfinished deployment; published app
assets stay untouched. All required Actions must finish successfully before
distribution can finish. Homebrew synchronization is a default required stage;
it follows successful website completion (or its recorded not-applicable result)
and waits for the exact tap commit's CI, as described below. Only after all stages succeed does the command
report that the **release workflow is complete** and finalize evidence.

Actions waits poll every 15 seconds and are bounded to 45 minutes per wait by
default (`FILEMINT_ACTIONS_POLL_SECONDS` and `FILEMINT_ACTIONS_TIMEOUT_SECONDS`).
Missing, failed, cancelled or timed-out required checks stop before publication.
A failed website deployment after promotion reports **already published; website
follow-up failed**. For a failed run, rerun that saved run in GitHub, then resume
`make publish-local` from the original clean tagged source. The journal resumes
unfinished stages instead of adopting unrelated green runs or overwriting assets.

Routine publication does not repeat an old-to-new installed update. For changes
to updater, signing, packaging, installer permissions or appcast behavior, apply
the relevant HARNESS and update-verification checks; investigate reported
failures with tests targeted to the failure. UpgradeQA is not required for any
of these cases. `make publish-local` remains mandatory for draft upload, pre-publication
Actions, promotion, public update-discovery checks, applicable website deployment
and official Homebrew synchronization/CI. Record local
artifact results, the time online updates became available and the Actions results;
record native update results when targeted acceptance is performed.

Release evidence should include the local notarization result, both local archive checksums,
published asset names, candidate verification, website run IDs and the Homebrew
tap commit/CI run and verified attempt. Do not claim that
local/remote byte equality was checked. Earlier release records retain their
historical readback results. Include native runtime results when that targeted
acceptance is run.

### 6. Synchronize and verify the Homebrew tap

The [FileMint official tap](https://github.com/FileMintApp/homebrew-tap) is public
with a 0.8.1 Cask. This version passed local Homebrew checks and public Actions
validation. Initial 0.7.0 publication also confirmed qualified install-command
resolution in a Homebrew dry run and a DMG fetch with SHA-256 verification.
The owner has no disposable VM/test Mac, so native installation, upgrade,
migration, removal and Finder behavior remain unverified. Do not exercise those
operations against their working app.
See the [Homebrew task and acceptance gates](tasks/homebrew-tap.md).

On 2026-10-20 the owner made Homebrew synchronization part of every standard
“构建发布”. A normal `make publish-local` now includes it automatically, after
application publication and applicable website deployment. No extra environment
flag or confirmation is needed. The separate native acceptance gaps above do
not disable this authorized distribution stage.

Prepare a reviewable local tap candidate from a genuine verified stable release:

```sh
make homebrew-prepare MANIFEST=build/FileMint-VERSION.release.json OUTPUT_DIR=build/homebrew-VERSION
```

Preparation writes the Cask, repository skeleton and local receipt only. Keep
`receipt.json` local; initial tap publication contains only the Cask, bilingual
READMEs and read-only workflow. Preparation does not invoke brew. It
validates the ten-string release manifest, both local archives/checksums/feeds,
matching local and remote source tags, public Latest identity, six asset IDs,
exact successful source CI and draft candidate verification from the publication
journal. Publication additionally requires successful applicable website
deployment. Preparation reuses the local
artifact verifier, never downloads remote release archives or dispatches Actions,
and never installs FileMint. Missing journal/evidence is a blocker; do not
manufacture success for an old Release or replace its already-published bytes.

The Cask uses the existing immutable signed/notarized DMG, SHA-256, arm64 and
macOS 13 requirements, and `auto_updates true`. Sparkle and the existing
Finder/folder authorization flow remain unchanged. The Cask has no quit, signal,
installer or cleanup hooks and no `zap`. Before any brew replacement, adoption or
removal, users must save/cancel drafts, finish file operations and Sparkle updates,
manually quit FileMint and confirm exit. Homebrew does not enforce this condition.
Keep preferences, templates, bookmarks and user files; native tests must check
whether macOS permissions and Finder registration remain usable.

Use the unchanged standard release command:

```sh
make publish-local
```

The journal persists the default Homebrew requirement before remote work and
preserves completed application/website stages, including in older journals.
Synchronization validates the canonical Cask through a uniquely named temporary
Homebrew metadata tap backed by an owned local Git snapshot, then removes only
that temporary registration. The validator uses [Homebrew Cask trust](https://docs.brew.sh/Tap-Trust)
for the single reviewed Cask before loading it. The validation process uses a
temporary XDG configuration directory, retaining the user's Homebrew environment
policy while discarding the temporary trust decision at cleanup.
No app is installed and no existing tap is changed
by validation. Local online metadata audit uses
`brew audit --cask --online --strict --except=download,signing,rosetta,min_os,missing_verified,unnecessary_verified`
to prevent Homebrew's online mode from implicitly downloading release payloads.
Those payload checks are covered by the existing local `verify_release_pair.sh`
validation of the retained artifacts, including signatures, architecture and
minimum OS. The tap's GitHub Actions workflow keeps the complete online audit,
including payload downloads and checks on the disposable runner; its success
still does not establish native installation or Finder behavior.
The local Homebrew 6.0.11 additionally expects a `verified` URL parameter that
the current Actions Homebrew rejects. The two local-only exclusions above keep
the public Cask in the current format; they do not suppress the Actions audit.
Synchronization uses the existing local GitHub identity, validates the intended
tap and known Cask layout, rejects downgrades and same-version byte changes, and
uses a normal fast-forward update of `main` followed by remote commit/Cask
readback. It then requires successful `validate.yml` push CI on `main` for that
exact tap commit. The receipt and publication journal save the tap commit, CI
run ID and verified attempt; unrelated, failed, cancelled, missing or timed-out
checks cannot complete the release workflow. It never creates a missing
repository, dispatches tap workflows, bypasses protection or supplies Apple keys
to CI. Identical retries do not push again, and a completed verified tap stage
is not repeated on resume. Local builds and `release-local` never synchronize a tap.

`FILEMINT_HOMEBREW_SYNC=1` remains compatible but is unnecessary. An explicit
nonstandard app-only run may use `FILEMINT_HOMEBREW_SYNC=0`; that cannot clear a
Homebrew requirement already saved in the journal.

A failure reports **App release published and verified; Homebrew synchronization
failed** and records that outcome without altering the six public assets. Retry
only the helper from the retained manifest, or resume `publish-local`:

```sh
make homebrew-publish MANIFEST=build/FileMint-VERSION.release.json
```

Publication recovery skips completed application and website stages; it does not
rebuild, re-sign, re-upload or redeploy them to retry the tap. Readback resolves an
ambiguous push, and a concurrent remote update stops rather than resetting it.
Record the tap commit separately from app publication and website deployment.
If public tap CI fails after push, the Cask stays published. Correct the workflow
or rerun its exact failed run, then retry the same manifest; an unchanged Cask is
verified without another push. Tap CI waits use the same Actions poll/timeout
settings as the application workflow.
Local Cask checks or a green read-only tap workflow do not prove native
installation, upgrade, adoption, removal or Finder behavior.

## Standard notarytool workflow

The owner confirmed on 2026-09-17 that normal releases should use `xcrun
notarytool` with the existing local `FileMint` Keychain profile to submit the
signed DMG to Apple and wait for review. This is the standard workflow for future
release requests. Keep credentials local; routine releases do not require a new
Apple account, signing identity or credential setup.

`make release-local` submits once, saves the returned submission ID and signed
DMG hash, then runs `notarytool wait`. An `In Progress` result or wait timeout
means to retain that submitted file and resume the same ID, not upload another
copy merely to retry a status check.

After `Accepted`, staple and validate the DMG ticket, then calculate the final
SHA-256. Copy its signed app, staple and validate the app's ticket, then build the
ZIP with `ditto -c -k --sequesterRsrc --keepParent`. ZIP cannot be codesigned or
stapled directly; preserve the app's signatures and tickets inside it. Compute the
ZIP checksum, sign both final archives for Sparkle, and run the pair checks. Only
then push the source/tag and publish the validated six assets to GitHub. A pending or rejected submission
does not qualify for a normal stable release. The historical 0.5.3 exception
does not change this flow.

## Standing release policy

GitHub Releases remain the distribution channel. Public stable releases after
the explicit 0.5.3 exception require local Developer ID signing and Apple notarization.
Ordinary CI runs deterministic tests and unsigned app/extension compilation;
local development may still produce ad-hoc bundles, but they are not public
stable releases. Routine acceptance follows [HARNESS](../specs/HARNESS.md#default-acceptance).

`Config/Signing/DeveloperIDApplication-8S66M2ZLD5.cer` is the local certificate
for the authorized team. It is ignored by Git and not embedded in the app. The private key and any
encrypted `.p12` backup stay on the owner's Mac, and notarization credentials
stay in the local Keychain or another local secure store. Nothing is put in
GitHub Actions secrets. The certificate expires on 2027-02-01 UTC; arrange
renewal with the team before subsequent releases. No Developer ID Installer
certificate is needed for this DMG channel.

The Apple notarization credential is provided by the signing team, not the
GitHub organization. A dedicated App Store Connect **Team** API key consists of
a `.p8` file, Key ID and Issuer ID; an Individual API key cannot use
`notarytool`. Alternatively, an authorized team member can use an Apple Account
app-specific password. Store either option once in the local Keychain. For a
Team API key, run the following with the real key path and identifiers:

```sh
xcrun notarytool store-credentials FileMint \
  --key /local/private/AuthKey_KEYID.p8 --key-id KEYID --issuer ISSUER_ID --validate
```

No Apple Account main password or 2FA code is needed by FileMint.

The sandbox exception is limited to the application-owned FileMint support
directory. The main app owns destination bookmarks and writes. Finder uses
expiring local request tickets, with no dependency on App Group provisioning.

## In-app updates

GitHub metadata discovery and the weekly scheduler remain in FileMint. The
current client offers Update and Restart, then uses that exact release's
`appcast-zip.xml` for ZIP, or `appcast.xml` for a historical DMG-only release.
Sparkle performs signed download, installation and relaunch. Its own
background checks/downloads and system profiling are disabled. The main app and
Finder extension remain sandboxed; only the main app embeds Sparkle.

The dependency is pinned in `project.yml`. `make build` resolves it under
`build/SourcePackages`; `sign_app.sh` signs its nested XPC services and helpers,
then the framework, Finder extension and app. `release-local` signs the final
notarized/stapled DMG and final ZIP with the existing FileMint-specific EdDSA key,
generates two immutable appcasts and verifies both using the public key before
accepting the release. Both archive/feed hashes are bound into the local release
manifest. `publish-local` uploads the following exact set in a draft:

- `FileMint-VERSION.dmg` and `FileMint-VERSION.dmg.sha256`
- `appcast.xml`, continuing to point to the DMG for older clients
- `FileMint-VERSION.zip` and `FileMint-VERSION.zip.sha256`
- `appcast-zip.xml`, pointing to ZIP for new clients

Keep the legacy trio on every future Latest release; users who skipped the first
ZIP-capable version must still be able to update directly from their DMG client.
New clients prefer a complete valid ZIP set. An incomplete or malformed ZIP set
fails instead of silently falling back; releases with no ZIP assets still use DMG.
The ZIP contains `FileMint.app` and only ditto's additional resource metadata.
`make zip` packages an existing local Release app for development; `make package`
builds both development archives. Neither command publishes anything.
After candidate checks pass, the same assets become public without changing the feeds' final URLs or
signature. The stable release and Latest discovery are confirmed before reporting
online-update availability.
No new server or GitHub credential in the app
is needed. Continue using increasing numeric builds and `vMAJOR.MINOR.PATCH` tags.

The update private key remains in the local Keychain account
`io.github.daigua.filemint.updates`. Only its public key is in `project.yml` and
the generated app plist. Do not regenerate or rotate this key during ordinary
releases. A missing/mismatched key stops release preparation. Do not export
private keys to CI or publish them. Public-key signature verification uses
CryptoKit and needs no Keychain credentials. Apple notarization is unchanged.

Clients without Sparkle need one manual installation of the first enabled
release. DMG and `.sha256` assets remain for these clients. Versions 0.3.0–0.5.0
need a browser download because their private-cache download path could create
a sandbox execution block. `UpdateClient`, `make verify-updates` and the old
sandbox harness remain solely for compatibility checks, not production installs.

Released 0.5.7 and 0.5.8 contain unexpanded installer Mach service entitlements
from manual signing. Users must manually install 0.5.9 or later once; a new feed cannot
change the running old app's signed permissions. The 0.5.9 signing flow resolves
variables before codesign and reads the embedded entitlements during bundle/release
verification. See [0.5.9 release evidence](RELEASE_VERIFICATION_0.5.9.md).

No updater forcibly quits Finder or enables the extension. For changes to
installer behavior, follow the [signed runtime checks](../specs/verification/updates.md#sparkle-installation-checks).
A standard-user or managed installation may require administrator authorization.
A read-only mounted DMG cannot update in place.

## Primary references

- [Apple: clipboard strings](https://developer.apple.com/documentation/appkit/nspasteboard/string%28fortype%3A%29)
- [Apple: Finder Sync](https://developer.apple.com/library/archive/documentation/General/Conceptual/ExtensibilityPG/Finder.html)
- [Apple: notarizing macOS software](https://developer.apple.com/documentation/security/notarizing-macos-software-before-distribution)
- [GitHub: artifact attestations](https://docs.github.com/en/actions/how-tos/secure-your-work/use-artifact-attestations/use-artifact-attestations)


## Website-only updates

Every main push builds the website for its exact head, including App-only
commits that supersede a build containing website changes. Eligible builds
deploy automatically, independently of
`publish-local`, without creating an application release or moving any tag.

1. Commit and push the reviewed website changes to `main`.
2. **Build FileMint website** runs the website tests and retains its Pages archive.
3. Its successful completion automatically starts **Deploy website-only update**.
   The deployer accepts only original-repository main-push builds and discovers
   the exact build, unique unexpired artifact and current public stable Release IDs.
4. Wait for deployment success, then inspect both live homepages and live
   latest-release discovery. Record the commit, build and deployment run URLs.

The source must remain current main and descend from the public stable tag.
Push and manual website-only deployments both defer upcoming release copy
while the first committed release-notes version is newer than the public tag.
The website is a static artifact with an independent delivery cycle. App source,
dependencies, resources, configuration and other repository changes since that
tag do not block a reviewed website update. The deployer does not publish those
App changes or change the public download. Review website copy against publicly
available features; clearly label planned work, and keep new-release copy in the
release-bound workflow above. A repository-wide file diff cannot establish that
content is ready for publication.

Superseded builds are skipped with a reason before downloading. API failures,
invalid metadata and changed identities during download fail closed.
Release-dispatched builds and failed/cancelled builds never auto-deploy. The exact
successful archive is deployed without rebuilding.

For an explicit retry, manually dispatch **Deploy website-only update** on `main`
with `commit`, `build_run_id`, `artifact_id` and `release_id` pinned to the exact
current main, successful push build, retained artifact and public stable Release.
Both website deployment paths share the `pages` concurrency group. An expired
artifact requires a successful rerun of the exact build; a moved main or latest
Release requires a new identity review. Application publication still follows the
release-bound procedure above.
