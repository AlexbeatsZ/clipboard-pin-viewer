# Clipboard Pin Viewer

A small Windows tray / native macOS menu bar app for pinning clipboard text and images in borderless, always-on-top viewers.

- Press **F1** or double-click the tray icon to display the newest clipboard item that is not already visible.
- Uses Windows clipboard history when available, with current-clipboard/session fallback.
- Drag text or images normally to move the pin. Select text in either rendered
  or source mode with **Option + drag** on Mac / **Alt + drag** on Windows.
  Resize from the edges.
- Text pins render Markdown offline: tables, headings, lists/tasks, quotes and
  foldable Callouts, code highlighting, footnotes, links, formatting and Mermaid.
- Math supports `$...$`, `$$...$$`, `\(...\)`, `\[...\]`, doubled bracket
  delimiters, math fences and mhchem. Invalid formulas remain readable as source.
- Hover a pin to reveal the floating **copy** and **source (`<>`)** Shale icons in
  its upper-right corner. The source icon toggles the unchanged clipboard text;
  both views support selecting and copying. Copy uses the selected text, or the
  whole original when there is no selection. No toolbar row consumes content space.

## macOS (Apple Silicon)

Download `ClipboardPinViewer-macos-arm64.zip` from Releases and move the app to
`~/Applications`. The native AppKit version uses **F1**, supports both text and
images, and runs in the menu bar without a Dock icon. Press Escape to close a
pin, scroll long text with the wheel/trackpad, or right-click to copy/close.
Image resizing preserves aspect ratio. If your keyboard uses F1 for brightness,
press **Fn+F1**.

Mac history consists of the most recent 30 distinct items captured during this
app session, bounded to 64 MiB total / 16 MiB per item. It is never saved to disk.
It excludes clipboard items marked concealed or transient by the source app.

Build, verify, and install with the existing Xcode Swift toolchain. For renderer
changes first run `npm ci`, `npm run build:renderer` and `npm run test:renderer`:

```bash
arch -arm64 swift test --package-path macos
bash macos/build.sh
'artifacts/macos/Clipboard Pin Viewer.app/Contents/MacOS/ClipboardPinViewer' --math-self-test
'artifacts/macos/Clipboard Pin Viewer.app/Contents/MacOS/ClipboardPinViewer' --self-test
bash macos/install.sh
```

Build requires the local `Local Development Code Signing` identity. The install
script registers a per-user LaunchAgent to start the installed app at login.
Quit the running app before updating or running the hotkey self-test.
See [macOS design](docs/design/macos.md) for behavior, signing and installation.

The Mac artifact is signed with the developer's local certificate, not an Apple
Developer ID/notarization intended for other Macs.

## Download

Get `ClipboardPinViewer.exe` from [GitHub Releases](https://github.com/AlexbeatsZ/clipboard-pin-viewer/releases). Windows x64, the **.NET 10 Desktop Runtime** and **Microsoft Edge WebView2 Runtime** are required. The single EXE bundles application/WinRT/WebView2 SDK dependencies and offline formula resources; no adjacent DLLs or JSON files are needed. If the browser runtime cannot initialize, text pins retain their native plain-text view.

## Build

Use the .NET 10 SDK and PowerShell 7:

```powershell
pwsh -NoProfile -File scripts/publish.ps1
```

The verified distributable is `artifacts/publish/ClipboardPinViewer.exe`. The script also executes the artifact's `--check-dependencies` mode, which checks bundled assemblies and Windows API availability without reading clipboard contents or registering F1.

See [distribution design](docs/design/distribution.md) for packaging, verification, and deployment details.
See [formula rendering](docs/design/formula-rendering.md) for shared assets,
native browser hosts, text handling and formula self-tests. Version 0.3.0 also
uses the user-provided Clipcard Pixel 2026 icon, with distinct native Mac and
Windows files.
