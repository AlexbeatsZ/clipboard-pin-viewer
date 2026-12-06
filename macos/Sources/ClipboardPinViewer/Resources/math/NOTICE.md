The offline renderer is built from pinned npm dependencies by
scripts/build-renderer.mjs. See THIRD-PARTY-NOTICES.txt for dependency versions
and license texts. KaTeX 0.19.1 CSS/WOFF2 fonts are local; JavaScript includes
KaTeX/mhchem, markdown-it/plugins, highlight.js and Mermaid.
Copy/code icons reuse Shale's Material Symbols Rounded SVG paths (Apache-2.0).
Both native applications package this directory and render offline.
