# Offline formula rendering

Review this design and the destination platform's interaction/packaging rules
before reusing this code in another project. Do not copy these assumptions unchanged.

## Source and delimiters

Clipboard text containing a paired math delimiter uses KaTeX 0.19.1. Supported
forms are `$...$` and `\(...\)` inline, `$$...$$` and `\[...\]` in display mode.
Double-backslash bracket delimiters are accepted as a compatibility form too.
The native candidate checks only choose a viewer; KaTeX auto-render owns the
actual parsing and rendering. Invalid TeX remains as literal source. This is
KaTeX's supported TeX subset, not a full TeX engine.

Both platforms package the same directory,
`macos/Sources/ClipboardPinViewer/Resources/math/`. It includes KaTeX, auto-render,
CSS, WOFF2 fonts, license and a small shared page/bridge. The clipboard payload is
assigned through `textContent` from a JSON argument and never interpolated into
HTML. Trust is disabled; macros and size are bounded. The page has a restrictive
CSP and no external resource dependencies. Copy original returns the unchanged
clipboard source, including its delimiters.

## Native hosts

Mac uses a nonpersistent WKWebView. SwiftPM's resource bundle must be copied
into the signed app's `Contents/Resources` before signing. Load the local page
with read access limited to its resource directory. Keep the native text view
underneath until the renderer reports ready. Plain drags are claimed before
WebKit's child views; Shift/Ctrl drags reach WebKit for text selection. The
outer eight points stay with the native parent for resizing. Escape/copy are
bridged to the pin. Right-click is owned by the native view as well: an HTML
menu cannot receive ordinary clicks when the native view claims plain drags.
Force the page's layout before awaiting font readiness, because the browser
starts hidden behind the fallback. Initial height is fitted after fonts load, capped at one
third of the working area. Manual resizing remains unrestricted.

Windows uses WinForms WebView2 in private mode with its runtime data under
`%LOCALAPPDATA%/ClipboardPinViewer/WebView2`. Resources are embedded inside the
single EXE and served by a request handler for `https://pin.clipboard.invalid/`;
there is no actual server or remote request. Resource lookup accepts Windows
and portable separators for embedded font names. External navigation, windows
and downloads are blocked. A parent-owned eight-pixel padding preserves native
resizing around the child HWND; the page asks the host to start a native drag.
The native text box remains available on initialization failure. WebView2
Evergreen Runtime must already be installed; do not silently install it.

## Validation

`--math-self-test` on either executable opens only its own test window and does
not register F1 or read/write the general clipboard. It checks six delimiter
variants, three display equations, malformed TeX source fallback, literal HTML,
loaded fonts, native resize edges and the Escape bridge. Windows checks must
run in the logged-in interactive desktop, rather than the SSH window station.
Physical drag/selection and mixed DPI still require manual desktop acceptance.
