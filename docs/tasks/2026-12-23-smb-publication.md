# Issue 12 · Exclusive file publication on SMB

Status: complete (implementation and offline verification)

Next action: verify on a real SMB share when available.

## Objective and scope

Support new files on shares rejecting exclusive rename and hard links without overwriting an existing entry. Preserve strict source claims, recovery, explicit replacement and local-only batch rename.

## Selected context

[Creation](../../specs/domains/creation.md), [templates](../../specs/domains/templates.md), [images](../../specs/domains/resource-tools.md), [file tools](../../specs/domains/file-tools.md), [drawer](../../specs/domains/file-drawer.md), [Finder](../../specs/domains/finder-permissions.md). Follow [HARNESS](../../specs/HARNESS.md) for Core tests and the unsigned app build.

## Decisions and progress

Use descriptor-relative exclusive publication for owned outputs. The reservation followed by plain rename in the [issue discussion](https://github.com/FileMintApp/FileMint/issues/12) could overwrite an intervening entry. Keep destructive transitions separate. No automatic discovery of network shares.

## Evidence

Base 8841887, macOS 27.2.1. The original Core returned POSIX 45 for four built-in templates with an injected unsupported rename. No SMB mount was available.

| Check | Result |
| --- | --- |
| `make verify` | Passed on the working tree, 528 Core and 41 image tests plus all 5 harness cases and remaining offline checks. The initial run stopped at a test closure compilation error, corrected before the successful runs. |
| Limited-volume CLI check | Passed with the production Core object linked to isolated test implementations returning ENOTSUP from exclusive rename and linkat. TXT, Markdown, Word and Excel each created twice with correct bytes, names and identities. New template export preserved a late conflict and a generated alias resolved correctly. Normal APFS controls also passed. |
| Source and replacement protection | Forced ENOTSUP from both exclusive rename variants. Moves, deletion, drawer rename, confirmed text replacement and package replacement stopped with original identities and bytes intact. The sandbox initially blocked file coordination with Cocoa 512. The isolated run with normal coordination reached the injected failure for all five operations. |
| `CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO make build` | Passed. Both Release executables present, arm64. |

## Remaining environment check

No menu routing, authorization, settings or panel interaction changed. No GUI replay or installed Finder acceptance. On a writable SMB test share, repeat the four Finder actions with and without pre-existing names, verify exact contents and check the saved-file action. Also check a second client taking the target name and a dropped connection. The non-atomic copy can leave a visible incomplete new file. It must never remove a replacement at that name. A server that cannot exclusively create the destination must fail safely.
