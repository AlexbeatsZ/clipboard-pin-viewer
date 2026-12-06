import { renderMarkdown } from './markdown.js';
import mermaid from 'mermaid';

const content = document.getElementById('content');
const preview = document.getElementById('preview');
const original = document.getElementById('source');
const toggle = document.getElementById('toggle-source');
const copy = document.getElementById('copy');
const menu = document.getElementById('menu');
let source = '';
let sourceMode = false;
let generation = 0;
const scrollPositions = [0, 0];
const send = (type, details = {}) => {
  const message = { type, ...details };
  if (window.webkit?.messageHandlers?.pin) window.webkit.messageHandlers.pin.postMessage(message);
  else if (window.chrome?.webview) window.chrome.webview.postMessage(message);
};
function sendRegions() {
  const regions = [...document.querySelectorAll('#actions button, summary, a, #menu:not([hidden])')]
    .filter(node => node.getClientRects().length)
    .map(node => {
      const { x, y, width, height } = node.getBoundingClientRect();
      return { x, y, width, height };
    });
  send('regions', { regions });
}
let regionFrame;
const scheduleRegions = () => {
  cancelAnimationFrame(regionFrame);
  regionFrame = requestAnimationFrame(sendRegions);
};
window.addEventListener('resize', scheduleRegions);
content.addEventListener('scroll', scheduleRegions, { passive: true });
document.addEventListener('toggle', scheduleRegions, true);
mermaid.initialize({ startOnLoad: false, theme: 'dark', securityLevel: 'strict',
  suppressErrorRendering: true, maxTextSize: 50000, flowchart: { htmlLabels: false } });

function decorateCallouts() {
  for (const quote of preview.querySelectorAll('blockquote')) {
    const paragraph = quote.firstElementChild;
    const first = paragraph?.firstChild;
    if (first?.nodeType !== Node.TEXT_NODE) continue;
    const match = first.textContent.match(/^\[!([\w-]+)\]([+-])?\s*([^\n]*)/);
    if (!match) continue;
    const title = document.createElement('div');
    title.className = 'callout-title';
    title.textContent = match[3] || match[1].toUpperCase();
    first.textContent = first.textContent.slice(match[0].length);
    if (paragraph.firstChild?.textContent === '') paragraph.firstChild.remove();
    if (paragraph.firstChild?.nodeName === 'BR') paragraph.firstChild.remove();
    quote.classList.add('callout');
    quote.dataset.kind = match[1].toLowerCase();
    if (match[2]) {
      const details = document.createElement('details');
      const summary = document.createElement('summary');
      summary.textContent = title.textContent;
      details.open = match[2] === '+';
      details.append(summary, ...quote.childNodes);
      quote.append(details);
    } else quote.prepend(title);
  }
}

function selectedText() {
  const selection = getSelection();
  if (!selection?.rangeCount || selection.isCollapsed) return '';
  const range = selection.getRangeAt(0).cloneRange();
  const active = sourceMode ? original : preview;
  if (!active.contains(range.startContainer) || !active.contains(range.endContainer)) return '';
  if (sourceMode) return selection.toString();
  const formulaAt = node => (node.nodeType === Node.ELEMENT_NODE ? node : node.parentElement)?.closest('.katex');
  const firstFormula = formulaAt(range.startContainer);
  const lastFormula = formulaAt(range.endContainer);
  if (firstFormula) range.setStartBefore(firstFormula);
  if (lastFormula) range.setEndAfter(lastFormula);
  // Avoid copying KaTeX's hidden MathML plus visual glyphs twice. A formula
  // contributes its original TeX, while ordinary text retains the actual range.
  const fragment = range.cloneContents();
  for (const formula of fragment.querySelectorAll('.katex')) {
    formula.replaceWith(document.createTextNode(formula.querySelector('annotation')?.textContent || formula.textContent));
  }
  for (const hidden of fragment.querySelectorAll('.katex-mathml')) hidden.remove();
  const container = document.createElement('div');
  container.append(fragment);
  for (const br of container.querySelectorAll('br')) br.replaceWith('\n');
  for (const block of container.querySelectorAll('p,pre,li,tr,h1,h2,h3,h4,h5,h6,blockquote')) block.append('\n');
  for (const cell of container.querySelectorAll('td,th')) cell.append('\t');
  return container.textContent.replace(/\t\n/g, '\n').trimEnd();
}

window.pin = {
  async setText(text) {
    const version = ++generation;
    source = text;
    sourceMode = false;
    scrollPositions.fill(0);
    original.textContent = text;
    const result = renderMarkdown(text);
    preview.innerHTML = result.html;
    decorateCallouts();
    preview.hidden = false;
    original.hidden = true;
    toggle.title = '查看源码';
    toggle.setAttribute('aria-label', toggle.title);
    toggle.setAttribute('aria-pressed', 'false');
    let diagrams = 0;
    for (const node of preview.querySelectorAll('.mermaid-source')) {
      if (version !== generation) return;
      try {
        const rendered = await mermaid.render(`diagram-${version}-${diagrams}`, node.textContent);
        if (version !== generation) return;
        const figure = document.createElement('figure');
        figure.className = 'diagram';
        figure.innerHTML = rendered.svg;
        node.replaceWith(figure);
        diagrams++;
      } catch { node.classList.add('diagram-error'); }
    }
    void preview.offsetHeight;
    await document.fonts.ready;
    if (version !== generation) return;
    content.scrollTop = 0;
    const report = { height: preview.scrollHeight + 16, formulas: preview.querySelectorAll('.katex').length,
      errors: result.errors, diagrams };
    send('ready', report);
    sendRegions();
    return report;
  },
  toggleSource() {
    scrollPositions[Number(sourceMode)] = content.scrollTop;
    sourceMode = !sourceMode;
    getSelection()?.removeAllRanges();
    original.hidden = !sourceMode;
    preview.hidden = sourceMode;
    toggle.title = sourceMode ? '切换到渲染视图' : '查看源码';
    toggle.setAttribute('aria-label', toggle.title);
    toggle.setAttribute('aria-pressed', String(sourceMode));
    content.scrollTop = scrollPositions[Number(sourceMode)];
    sendRegions();
  },
  selectedText
};
toggle.addEventListener('click', () => window.pin.toggleSource());
// Clicking copy must preserve an existing text range.
copy.addEventListener('mousedown', event => event.preventDefault());
copy.addEventListener('click', () => send('copy', { text: selectedText() || source }));
document.addEventListener('copy', event => {
  event.preventDefault();
  const text = selectedText() || source;
  if (event.clipboardData) event.clipboardData.setData('text/plain', text);
  else send('copy', { text });
});
document.addEventListener('mousedown', event => {
  if (!event.target.closest('#menu')) { menu.hidden = true; scheduleRegions(); }
  if (event.button === 0 && !event.altKey && !event.target.closest('button, summary, a, #menu')) {
    event.preventDefault(); send('drag');
  }
});
document.addEventListener('keydown', event => {
  document.body.classList.toggle('selecting', event.altKey);
  if (event.key === 'Escape') { event.preventDefault(); send('close'); }
  if ((event.metaKey || event.ctrlKey) && event.key.toLowerCase() === 'c') {
    // Native bridges also handle copy when the browser's accelerators are disabled.
    event.preventDefault(); send('copy', { text: selectedText() || source });
  }
  if ((event.metaKey || event.ctrlKey) && event.key.toLowerCase() === 'a') {
    event.preventDefault();
    const range = document.createRange();
    range.selectNodeContents(sourceMode ? original : preview);
    getSelection().removeAllRanges(); getSelection().addRange(range);
  }
});
document.addEventListener('keyup', event => document.body.classList.toggle('selecting', event.altKey));
window.addEventListener('blur', () => document.body.classList.remove('selecting'));
document.addEventListener('contextmenu', event => {
  event.preventDefault(); menu.hidden = false;
  menu.querySelector('[data-action="copy"]').textContent = selectedText() ? '复制选中内容' : '复制原文';
  menu.style.left = Math.max(0, Math.min(event.clientX, innerWidth - menu.offsetWidth)) + 'px';
  menu.style.top = Math.max(0, Math.min(event.clientY, innerHeight - menu.offsetHeight)) + 'px';
  sendRegions();
});
menu.addEventListener('mousedown', event => event.preventDefault());
menu.addEventListener('click', event => {
  if (event.target.dataset.action === 'copy') send('copy', { text: selectedText() || source });
  if (event.target.dataset.action === 'close') send('close');
  menu.hidden = true;
  sendRegions();
});
preview.addEventListener('click', event => {
  const link = event.target.closest('a');
  if (!link) return;
  event.preventDefault();
  const href = link.getAttribute('href');
  if (href?.startsWith('#')) document.getElementById(href.slice(1))?.scrollIntoView();
});
