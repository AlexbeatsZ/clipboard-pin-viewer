# Goal

Maintain Clipboard Pin Viewer for Windows and native macOS: F1 displays the
newest clipboard text/image not already pinned, in borderless always-on-top
windows. Preserve the Windows implementation while maintaining Mac parity.

# Current State

- macOS and Windows source/build version 0.4.1; offline Markdown, KaTeX/mhchem,
  Mermaid, unchanged source mode and hover-only Shale copy/code icons.
  On 2026-12-06 the user authorized updates; Mac/OMEN/ROG were overwritten
  in place with 0.4.1 and restarted, preserving their existing login entries.
  Shared resources live under `macos/Sources/ClipboardPinViewer/Resources/math/`.
- macOS Swift/AppKit + WKWebView, Apple Silicon; fixed bundle ID
  `com.alexbeats.clipboard-pin-viewer`, local certificate `Local Development Code Signing`.
- Mac installed at `/Users/meta/Applications/Clipboard Pin Viewer.app` and login
  LaunchAgent `~/Library/LaunchAgents/com.alexbeats.clipboard-pin-viewer.plist`.
  This installation state belongs to the Mac only.
- Mac history: 30 distinct supported items, 64 MiB total, 16 MiB per item including
  decoded image size; memory only. Hidden text scrollers use explicit clip scrolling.
- Mac pins: 8-point resize edges, drag contents to move, Option drag selects
  text in either source/rendered mode, Command-C copies selected text or original, Escape closes.
  Windows uses Alt to select. Floating right-top icons reserve no toolbar row. Images preserve aspect ratio and corner
  resizing follows the dominant axis. Initial text size cap is 1/3 of work area.
- On 2026-12-04 OMEN was updated in place at
  `C:/Users/Meta/AppData/Local/Programs/ClipboardPinViewer/ClipboardPinViewer.exe`,
  Its installed dependency and formula checks passed on the interactive desktop.
- On 2026-12-04 the user requested deployment to both Windows devices and Mac.
  Mac and OMEN were overwritten again with 0.3.1. ROG had no existing process,
  executable, Run entry, scheduled task or Startup link in the inspected install
  locations; 0.3.1 was installed at the same per-user Windows path and given a
  Startup shortcut. ROG installed dependency/formula checks passed interactively.
- User-provided Clipcard Pixel 2026 icons: native `assets/app-icon.icns` for
  Mac and `assets/app-icon.ico` for Windows; retain their separate SVG sources.
- Repository belongs to AlexbeatsZ; origin main. Do not infer Windows installation
  paths from historical docs; inspect the device before deployment.

# Active Work

- Mac, OMEN and ROG are running installed 0.4.1. Preserve any future user-opened
  pins before later updates. Mac uses its existing LaunchAgent; Windows devices
  each use their installed-path Startup shortcut.
- 0.4.0 renderer/browser tests, six Mac units, native panel/renderer checks,
  signed Mac ZIP and OMEN interactive Windows single-EXE/dependency/WebView2 tests passed.
  Browser and Windows tests verify Option/Alt selection without moving; Mac
  desktop input observed default movement and source selection/copy, with
  in-process foreground mouse checks explicitly skipped when inactive.
- 0.4.1 installed Mac WKWebView check, fixed signing and Spotlight indexing
  passed; its resident app reports F1 registered. OMEN/ROG installed dependency,
  renderer and close-during-initialization checks passed on their interactive
  desktops; F1 message probes opened/closed pins and returned to tray-only state.
  Startup target/working directory/icon preserved.
- Mixed DPI, multi-monitor and full-screen manual acceptance remain open.
- Fresh login/reboot startup has not been exercised; LaunchAgent is enabled,
  loaded, RunAtLoad=true, and running the installed executable.
- Windows historical issues remain: corner resizing ignores horizontal movement
  when height is unchanged; hover wheel requires focus. Do not claim these are
  repaired by the separate Mac implementation.

# Build / Run / Test

- Read `docs/design/macos.md` before Mac interaction/packaging changes; read
  `docs/design/distribution.md` before Windows distribution changes.
- Read `docs/design/formula-rendering.md` before formula, WebView or resource
  changes. `--math-self-test` runs on either platform without claiming F1 or
  touching the general clipboard; Windows needs an interactive desktop.
  Windows `--lifecycle-self-test` closes before/during/after WebView initialization
  and captures UI-thread exceptions; run it for lifecycle/callback changes.
- Renderer changes: `npm ci`, `npm run build:renderer`, `npm run test:renderer`.
  Generated offline bundle is committed; native builds do not require Node.
- Mac: `arch -arm64 swift test --package-path macos`; `bash macos/build.sh`.
  `--panel-self-test` does not claim F1; `--interaction-demo` uses only sample
  content and a named test pasteboard for computer-use acceptance.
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
- Windows formula pins require the installed Edge WebView2 Runtime; the SDK
  loader and offline assets are bundled. Never install a runtime silently.
- Windows real-window validation: probe child edge hit testing, drag, wheel,
  text cap and WM_SIZING. Manual interactions still need device acceptance.

# Durable Lessons

- On Windows FormClosing can destroy handles before IsDisposed becomes true.
  Late WebView callbacks must check the owner closing state and live handle
  before revealing the native fallback or posting queued actions.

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
- WebView2's SDK also adds a WPF reference and documentation XML. Remove its
  unused WPF reference before assembly resolution and disable documentation
  publishing to preserve a warning-free, single-EXE WinForms artifact.
- WinRT clipboard history queries fail with 0x80070424 in the OMEN SSH session
  but succeed on its interactive desktop. Run published-artifact checks there;
  do not interpret the SSH failure as a missing app assembly.

# Docs Index

- `docs/design/macos.md`: native history, panels, interactions, fixed signing,
  installation and tests. Re-review before reusing in another project.
- `docs/design/distribution.md`: Windows single-file publishing and deployment.
- `docs/design/formula-rendering.md`: offline KaTeX, delimiters, native hosts,
  resource packaging and real browser self-tests. Re-review before reuse.
