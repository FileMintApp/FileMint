# FileMint 0.9.0 release

FileMint 0.9.0 (build 34) became public Latest on 2026-11-30 at 09:43:52
Asia/Shanghai. GitHub release `462814417` and `v0.9.0` were verified against
candidate commit `2d8e199433eb4b71ca5c49ee43958a8bd0d52937`. The public Latest
response matched all six recorded asset IDs, names and sizes. The public bilingual
notes matched the 0.9.0 source section. [GitHub Release](https://github.com/FileMintApp/FileMint/releases/tag/v0.9.0).

## Verification

| Check | Status | Evidence |
| --- | --- | --- |
| Local build and artifact checks | passed | `make release-local` passed 25 image tests, 448 Core tests, offline Harness checks, Release compilation and the production Sparkle driver on arm64 macOS 27.2.1 with Xcode 27.2. Both archives passed the checksum, architecture, macOS 13.0 minimum, embedded entitlement and Sparkle feed checks and contained the same sealed app. |
| Apple notarization and tickets | passed | Apple accepted submission `541aba9f-e0ef-47b5-ade7-c2c50085f8dc`. Stapled tickets validated for the DMG and the app inside the ZIP. The existing `FileMint` keychain profile authenticated after the Mac was unlocked. |
| Finder registration after packaging | passed | `pluginkit` showed the same single registration at `/Applications/FileMint.app` before and after packaging. |
| Exact source CI | passed | Arm64 macOS 15 and 26 passed tests and unsigned app and Finder extension compilation on attempt 1. [Run 46335616366](https://github.com/FileMintApp/FileMint/actions/runs/46335616366). |
| Draft asset verification | passed | GitHub verified both archives, their checksums and both feeds on attempt 1 before promotion. [Run 46336444172](https://github.com/FileMintApp/FileMint/actions/runs/46336444172). |
| Website | passed | The production-base build passed all 34 local website tests. Actions built and deployed Pages artifact `15340206365` on attempt 1. Live readback confirmed both homepages and the updated Quick Search, continuous preview and rename instructions in both guides. [Build 46336523272](https://github.com/FileMintApp/FileMint/actions/runs/46336523272) · [Deploy 46336622302](https://github.com/FileMintApp/FileMint/actions/runs/46336622302). |
| Official Homebrew tap | passed | The public Cask readback matched version 0.9.0 and the DMG SHA-256. Tap `main` at `45e0bd1b17b835d0468046bc45057f022129b7eb` passed CI on attempt 1. [Run 46336831177](https://github.com/FileMintApp/homebrew-tap/actions/runs/46336831177). |

`make publish-local` exited successfully. The local journal
`build/FileMint-0.9.0.publication.json` records phase `complete`, distribution
complete and Homebrew `succeeded`. The manifest is
`build/FileMint-0.9.0.release.json`. Logs and readback are in
`build/release-runs.noindex/0.9.0-5bUBtT/`.

## Archives

| Archive | Bytes | Local SHA-256 |
| --- | ---: | --- |
| `FileMint-0.9.0.dmg` | 12,249,915 | `f9510620ef7f6566dd05ec02e7a3acf2fd5f27ec921b8976e644c61e84a15f37` |
| `FileMint-0.9.0.zip` | 11,184,392 | `7d04ff8e1e27bf5524257b52c09f166432e77b08c34658b6181bacb64ebff293` |

The DMG, DMG checksum and DMG feed asset IDs are `810625388`, `810625406` and
`810625403`. The ZIP, ZIP checksum and ZIP feed asset IDs are `810625396`,
`810625404` and `810625432`.

## Runtime evidence

The signed template, file tool settings, design and update summary fixtures passed
at the release commit in `build/native-checks.noindex/run.0ufko271/`. The image
tools fixture and the focused Quick Search-to-FileDraw handoff passed after
unlocking the Mac. See `build/native-checks.noindex/run.w5y9zbo7/` and
`quick-search-drawer-unlocked.log` in the release logs.

The full FileDraw fixture failed. The unlocked runs reached and passed the
shared authorization controls, drawer focus, batch move and continuous preview
scenarios. The first stopped at the stale-action assertion. The next advanced
beyond that assertion and stopped at the sidebar shortcut with a non-key drawer
window. Other runs observed a locked desktop or no foreground activation for
the fixture. The reports above and `build/native-checks.noindex/run.nbyjp1y5/`
preserve these results.

Installed upgrade, clean-machine installation, Finder callbacks from an installed
0.9.0 and macOS 13/14 runtime remain unverified.
