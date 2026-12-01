# Goal

Maintain Clipboard Pin Viewer for Windows and native macOS: F1 displays the
newest clipboard text/image not already pinned, in borderless always-on-top
windows. Preserve the Windows implementation while maintaining Mac parity.

# Current State

- macOS 0.2.0, Swift/AppKit, Apple Silicon; fixed bundle ID
  `com.alexbeats.clipboard-pin-viewer`, local certificate `Local Development Code Signing`.
- Mac installed at `/Users/meta/Applications/Clipboard Pin Viewer.app` and login
  LaunchAgent `~/Library/LaunchAgents/com.alexbeats.clipboard-pin-viewer.plist`.
  This installation state belongs to the Mac only.
- Mac history: 30 distinct supported items, 64 MiB total, 16 MiB per item including
  decoded image size; memory only. Hidden text scrollers use explicit clip scrolling.
- Mac pins: 8-point resize edges, drag contents to move, Shift/Ctrl drag selects
  text, Command-C copies, Escape closes. Images preserve aspect ratio and corner
  resizing follows the dominant axis. Initial text size cap is 1/3 of work area.
- Windows 0.1.5 unchanged. On 2026-12-01 OMEN ran
  `C:/Users/Meta/AppData/Local/Programs/ClipboardPinViewer/ClipboardPinViewer.exe`,
  ProductVersion `0.1.5+4f271698395f911f3c2bb13082e4ea6e36a5929b`.
- Repository belongs to AlexbeatsZ; origin main. Do not infer Windows installation
  paths from historical docs; inspect the device before deployment.

# Active Work

- User confirmed installed desktop pins appeared on 2026-12-01; two native
  floating pin windows were also observed on the resident process. Preserve
  those open pins; do not restart it for deployment. Modifier text selection,
  multi-monitor and full-screen manual acceptance remain open.
- Fresh login/reboot startup has not been exercised; LaunchAgent is enabled,
  loaded, RunAtLoad=true, and running the installed executable.
- Windows historical issues remain: corner resizing ignores horizontal movement
  when height is unchanged; hover wheel requires focus. Do not claim these are
  repaired by the separate Mac implementation.

# Build / Run / Test

- Read `docs/design/macos.md` before Mac interaction/packaging changes; read
  `docs/design/distribution.md` before Windows distribution changes.
- Mac: `arch -arm64 swift test --package-path macos`; `bash macos/build.sh`.
- Stop the resident app before hotkey self-test:
  `'artifacts/macos/Clipboard Pin Viewer.app/Contents/MacOS/ClipboardPinViewer' --self-test`.
  It uses a unique pasteboard and native panels; general clipboard is untouched.
- Mac install: `bash macos/install.sh`. Quit from menu first; do not replace a
  mapped executable or discard user pins. No global dependency installation.
- Signing is part of build. Require strict verification AND `codesign -d -r-`
  containing `certificate leaf`; no ad-hoc signatures.
- Windows: `.NET 10 SDK`, `dotnet build`; PowerShell 7
  `pwsh -NoProfile -File scripts/publish.ps1`. Published EXE needs the .NET 10
  Desktop Runtime but bundles all app/WinRT dependencies. Artifact dependency
  check must pass; never distribute a small build apphost as the release.
- Windows real-window validation: probe child edge hit testing, drag, wheel,
  text cap and WM_SIZING. Manual interactions still need device acceptance.

# Durable Lessons

- Mac default NSScrollView wheel behavior did not scroll with both scrollers
  disabled despite correct document layout. Explicit clip scrolling is required
  and tested with actual native views, including precise wheel deltas.
- On this Mac a plain `swift test` chose an x86_64 XCTest host for an arm64 bundle;
  `arch -arm64 swift test` executes the five tests correctly.
- A child filling a borderless window consumes hit tests and mouse down. Handle
  edges and plain-text dragging in the actual child, not only the parent.
- Windows hidden-scrollbar Edit ignores WM_MOUSEWHEEL but EM_LINESCROLL works.
- .NET missing WinRT assemblies may fail during JIT before an inner catch runs.
  The published-artifact dependency check must stay behind Main's non-inline call.
- SDK 10.0.400 rejects compression for framework-dependent single-file publish.

# Docs Index

- `docs/design/macos.md`: native history, panels, interactions, fixed signing,
  installation and tests. Re-review before reusing in another project.
- `docs/design/distribution.md`: Windows single-file publishing and deployment.
