# Offline Markdown and formula rendering

Review this design and the destination platform's interaction/packaging rules
before reusing this code in another project. Do not copy these assumptions unchanged.
Shale's Material icon catalog was reviewed for this viewer; its editor, Vault,
plugin state and source-reveal rules are not imported.

## Source, grammar and packaged assets

Every text pin uses the same offline page. `renderer/markdown.js` composes
markdown-it with maintained plugins for tables, lists/task lists, footnotes,
definition lists, emphasis/strike/highlight/sub/sup, code highlighting and TeX.
`@mdit/plugin-tex` owns the math grammar; a small inline compatibility rule keeps
legacy double-backslash brackets and display formulas embedded in paragraphs.
KaTeX 0.19.1 renders `$...$`, `$$...$$`, `\(...\)`, `\[...\]` and doubled
bracket delimiters, plus math fences and mhchem. Invalid TeX remains readable.
Code spans/fences exclude math. Mermaid renders fenced diagrams using strict
security with bounded input, retaining the fence when a diagram cannot render.
Callout blockquotes support titles and `+`/`-` folding.

`renderer/pin.js` owns reversible source mode and selection/copy. Source is
retained unchanged and assigned through textContent, including CRLF, tabs and
spaces. The preview uses parser-generated HTML with raw HTML disabled. Remote
images become visible references; external links cannot navigate. No Vault
attachments, wiki-note resolution, Shale plugins or full MathJax package set are
provided by this standalone clipboard viewer. These are explicit scope limits,
not claims of complete Shale compatibility.

`npm ci && npm run build:renderer` builds the shared `Resources/math/pin.js`
with pinned package-lock dependencies. Build output and all font resources are
committed so native builds do not need Node. The bundle includes KaTeX/mhchem,
Markdown plugins, highlighting and Mermaid. `THIRD-PARTY-NOTICES.txt` records
runtime dependencies and their licenses. KaTeX CSS and WOFF2 fonts are kept
local. There is no CDN, network fetch or server dependency. CSP remains
restrictive; math trust is disabled and macros/sizes are bounded.

## Interaction and copy contract

Content fills the panel. There is no toolbar row, nested source block background
or decorative border around the document. The right-top copy and code icons
reuse the actual Material Symbols Rounded SVG paths from Shale
`web/src/lib/materialIcons.ts`. They float over content, reveal on panel hover
or keyboard focus, and have titles/accessible labels. The code icon toggles
source/rendered mode; its pressed state and label identify the active view.
Each mode retains its own scroll position. Switching clears the old selection.

Ordinary left-drag moves in both modes. Option-drag (Mac) / Alt-drag (Windows)
selects text. Images retain plain-drag movement. The invisible outer eight
points belong to native resizing. Buttons never request a window drag. Copy icon,
context menu and Command/Ctrl-C copy the selected text, or the unchanged entire
source if there is no selection. Source selections preserve exact whitespace.
Rendered formulas copy one TeX annotation, avoiding duplicate hidden MathML and
visual glyph strings; partial formula selection expands to the whole formula.
Clicking copy preserves the existing range. Escape closes the current pin.

## Native hosts

Mac uses a nonpersistent WKWebView. SwiftPM's resource bundle must be copied
into the signed app's Contents/Resources before signing. Load the local page
with read access restricted to its resource directory. Keep the native text
view underneath until ready. `PinMathView.hitTest` claims ordinary drags and delegates Option-drags,
excluding floating icons, menus and interactive Markdown controls; the parent claims the resize edges. WKWebView
accepts first mouse so a background pin's icon does not need a second click.
The shared page owns the selectable context menu and sends interactive rectangles
to AppKit after layout, scrolling, source toggles and menu visibility changes. Copy messages use their actual
selected text. Force layout before font readiness because the web view initially
loads hidden behind native fallback. Initial height is capped at one third of
the work area; source switching does not resize or move the window.

Windows uses WinForms WebView2 in private mode, runtime data under
%LOCALAPPDATA%/ClipboardPinViewer/WebView2. Resources are embedded inside the
single EXE and served for https://pin.clipboard.invalid/ without a server. The
native eight-pixel resizing band has the same background as the page. External
navigation, windows and downloads are blocked. Ordinary drag asks the host to start a
native move outside the WebView callback. A hidden fallback text box must not
consume the browser's wheel events. WebView2 Evergreen must already be installed;
never silently install a runtime.

## Validation

`npm run test:renderer` checks structures/formatting/math/code boundaries, source
round trips (CRLF/tabs/spaces), Mermaid, Callouts, hover visibility, overlay
geometry, real Chromium Option/Alt mouse selections in both modes, copy routing, independent
scroll positions, no accidental drag messages and clean formula copy.

`--math-self-test` runs real WKWebView/WebView2 without F1 registration or changing
the general clipboard. It checks six delimiter variants, display formulas,
malformed TeX, HTML isolation, fonts, Markdown/diagrams, source mode, selected/full
copy bridge, native resize edges and Escape. Windows also dispatches real
Chromium mouse input and checks the form bounds do not move. Windows tests must
run in the interactive desktop. Mac foreground native mouse dispatch is explicitly
skipped if the test process is not key/active; use `--interaction-demo` with
computer-use input for actual Mac selection/button/movement acceptance. Demo copy
uses its named test pasteboard, not the user's clipboard.

## Closing while Windows WebView initializes (2026-12-06)

A real resident F1 probe closed a pin before WebView2 initialization completed.
The late initialization failure tried to reveal a native text box after its
parent handle was destroyed, producing Win32Exception "Error creating window
handle" and a .NET dialog. IsDisposed alone is insufficient during FormClosing.
ViewerForm marks closing before events and exposes CanUpdateContent; readiness,
fallback and queued drag/close callbacks must check this state and live handles.
`--lifecycle-self-test` captures UI thread exceptions while closing at 0/10/100/
500/1500 ms. Keep this separate from the renderer test, which waits for readiness.
