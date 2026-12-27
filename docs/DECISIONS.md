# Decisions and surprises

Newest milestone first. Where this file and `HANDOFF.md` disagree, this file is right.

## Milestone 0

### Phase 1 checks

| Check | Result on December 27, 2026 |
| --- | --- |
| Xcode 27 on GitHub | **Works.** The first run built both apps and the widget with Xcode 27.2. The `xcode-27` image has Xcode 27.0–27.3 with iOS and watchOS 27.0 and 27.2 simulators. Its default is 27.1. |
| Device names | `iPhone 17` works. `Apple Watch Series 11 (46mm)` is not, so the default is now `Apple Watch Series 12 (46mm)`, which works. |
| Results branch | **Works.** The workflow published 11 screenshots and the build log, and `get-shots.sh` downloaded them. `get-shots.ps1` passed on Windows against a throwaway local repository. No failed build has tested the error report yet. |
| Run time | The first Mac job took 16 minutes, mostly waiting for simulators to start. It also waited 5 minutes for a Mac. The second run was cancelled after 15 minutes because no `xcode-27` Mac was free, and its rerun waited just as long. |
| Everyday builds | Now on `macos-26` with Xcode 26.6, the newest that machine has. This also tests the oldest iOS that FLEX supports. App Store uploads need Xcode 27 from April 2027, so that job must use `xcode-27`. |
| GRDB in the cloud | GRDB 7.12.1 downloads, builds and passes a test in Docker on the Windows laptop. Not yet tried in Claude's cloud environment. |
| Paired simulators | Not tested. Sending messages needs the sync code from Milestone 4. |

Runner contents come from [GitHub's image list](https://github.com/actions/runner-images/blob/main/images/macos/xcode-27-arm64-Readme.md), image 20261216.0451.1.

### Changes to the handoff's starter files

| File | Change | Reason |
| --- | --- | --- |
| `ci.yml` | Build on `macos-26` with Xcode 26.6, not `xcode-27` | See "Everyday builds" above. The first run passed on Xcode 27.2. |
| `ci.yml` | Test FlexCore and FlexStore in parallel jobs | GRDB works on Linux, so database tests need no Mac. |
| `sim.sh` | Watch Series 12, and `ARCHS=arm64` | See the check above. A generic simulator build otherwise also compiles for Intel. |
| `sim.sh` | Start both simulators while the build runs, and build the Watch app once | The iPhone build already includes the Watch app. |
| `ci.yml` | Skip builds when only documents change | Saves Mac time. |
| `test-core.sh` | Works in Git Bash on Windows, can test FlexStore, and keeps build files in a Docker volume | Git Bash rewrote the container paths. Building in a Windows folder was several times slower. |
| `get-shots.sh`, `get-shots.ps1` | Turn off `core.autocrlf` for the download | Windows changed line endings, including in the Xcode project. |
| `ci-report.sh` | `awk` instead of `head` | `head` can end the pipe early, which `pipefail` treats as a failure. |
| `project.yml` | iPhone only. All targets share one version number. | FLEX has no iPad version, and Apple requires the versions to match. |
| `tasks.json` | The logic test task uses Docker on Windows | Swift is not installed on the laptop. |
| `.gitattributes` | New file: LF line endings everywhere | Shell scripts with Windows endings do not run. |

### Notes

- XcodeGen writes each `Info.plist` and `.entitlements` file, so they are ignored by Git. Commit them when the mini replaces `project.yml`.
- `FLEXDemo` is parsed but does nothing until there is data to show.
- The tab bar is the system one. The large START button and profile picture arrive in Milestone 2.
