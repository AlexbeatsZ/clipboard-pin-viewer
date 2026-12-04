"use strict";
(() => {
  let source = "";
  const content = document.getElementById("content");
  const menu = document.getElementById("menu");
  const send = (type, details = {}) => {
    const message = { type, ...details };
    if (window.webkit?.messageHandlers?.pin) window.webkit.messageHandlers.pin.postMessage(message);
    else if (window.chrome?.webview) window.chrome.webview.postMessage(message);
  };
  window.pin = {
    async setText(text) {
      source = text;
      // Clipboard content is text, never executable markup.
      content.textContent = text;
      let errors = 0;
      renderMathInElement(content, {
        delimiters: [
          { left: "$$", right: "$$", display: true },
          { left: "\\\\[", right: "\\\\]", display: true },
          { left: "\\\\(", right: "\\\\)", display: false },
          { left: "\\[", right: "\\]", display: true },
          { left: "\\(", right: "\\)", display: false },
          { left: "$", right: "$", display: false }
        ],
        throwOnError: true, trust: false, strict: "ignore", maxExpand: 1000, maxSize: 20,
        errorCallback: () => { errors++; }
      });
      // Native hosts initially keep the browser hidden behind the text fallback.
      // Force layout so the font set starts loading before awaiting its readiness.
      void content.offsetHeight;
      await document.fonts.ready;
      const report = { height: content.scrollHeight, formulas: content.querySelectorAll(".katex").length, errors };
      send("ready", report);
      return report;
    }
  };
  document.addEventListener("mousedown", event => {
    if (event.target.closest("#menu")) return;
    menu.hidden = true;
    if (event.button === 0 && !event.shiftKey && !event.ctrlKey && !event.metaKey && !event.altKey) {
      event.preventDefault();
      send("drag");
    }
  });
  document.addEventListener("keydown", event => {
    if (event.key === "Escape") { event.preventDefault(); send("close"); }
    if ((event.metaKey || event.ctrlKey) && event.key.toLowerCase() === "c" && !String(getSelection())) {
      event.preventDefault(); send("copy", { text: source });
    }
  });
  document.addEventListener("contextmenu", event => {
    event.preventDefault(); menu.hidden = false;
    menu.style.left = Math.max(0, Math.min(event.clientX, innerWidth - menu.offsetWidth)) + "px";
    menu.style.top = Math.max(0, Math.min(event.clientY, innerHeight - menu.offsetHeight)) + "px";
  });
  menu.addEventListener("click", event => {
    const action = event.target.dataset.action;
    if (action === "copy") send("copy", { text: source });
    if (action === "close") send("close");
    menu.hidden = true;
  });
})();
