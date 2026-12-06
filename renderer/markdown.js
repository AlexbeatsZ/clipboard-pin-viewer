import MarkdownIt from 'markdown-it';
import { tex } from '@mdit/plugin-tex';
import footnote from 'markdown-it-footnote';
import taskLists from 'markdown-it-task-lists';
import mark from 'markdown-it-mark';
import sub from 'markdown-it-sub';
import sup from 'markdown-it-sup';
import deflist from 'markdown-it-deflist';
import hljs from 'highlight.js/lib/common';
import katex from 'katex';
import 'katex/contrib/mhchem';

export const markdown = new MarkdownIt({
  html: false, linkify: true, breaks: true,
  highlight(code, language) {
    return hljs.getLanguage(language) ? hljs.highlight(code, { language }).value : '';
  }
}).use(footnote).use(taskLists).use(mark).use(sub).use(sup).use(deflist);

const escape = markdown.utils.escapeHtml;
function renderMath(content, displayMode, env) {
  try {
    return katex.renderToString(content, {
      displayMode, throwOnError: true, trust: false, strict: 'ignore',
      maxExpand: 1000, maxSize: 20, output: 'htmlAndMathml'
    });
  } catch {
    env.errors = (env.errors || 0) + 1;
    return `<span class="math-error">${escape((displayMode ? '$$' : '$') + content + (displayMode ? '$$' : '$'))}</span>`;
  }
}
markdown.use(tex, { delimiters: 'all', mathFence: true, render: renderMath });

// Keep legacy double-backslash delimiters and display math within paragraphs.
// The normal dollar/bracket/block/fence grammar belongs to @mdit/plugin-tex.
markdown.inline.ruler.before('escape', 'compatible_math', (state, silent) => {
  const pairs = [['$$', '$$', true], ['\\\\[', '\\\\]', true],
    ['\\\\(', '\\\\)', false], ['\\[', '\\]', true]];
  for (const [left, right, display] of pairs) {
    if (!state.src.startsWith(left, state.pos)) continue;
    let end = state.src.indexOf(right, state.pos + left.length);
    while (end >= 0 && state.src[end - 1] === '\\') end = state.src.indexOf(right, end + right.length);
    if (end < 0 || end >= state.posMax || end === state.pos + left.length) continue;
    if (!silent) {
      const token = state.push(display ? 'math_block_inline' : 'math_inline', 'math', 0);
      token.content = state.src.slice(state.pos + left.length, end);
      token.markup = left;
    }
    state.pos = end + right.length;
    return true;
  }
  return false;
});
markdown.renderer.rules.math_block_inline = (tokens, index, options, env) =>
  renderMath(tokens[index].content, true, env);

// In a clipboard viewer links are visible/selectable, never navigation targets.
markdown.renderer.rules.link_open = (tokens, index, options, env, self) => {
  tokens[index].attrSet('tabindex', '-1');
  return self.renderToken(tokens, index, options);
};
markdown.renderer.rules.image = (tokens, index) =>
  `<span class="image-reference">🖼 ${escape(tokens[index].content || tokens[index].attrGet('src') || '图片')}</span>`;

const fence = markdown.renderer.rules.fence;
markdown.renderer.rules.fence = (tokens, index, options, env, self) => {
  if (tokens[index].info.trim() === 'mermaid')
    return `<pre class="mermaid-source">${escape(tokens[index].content)}</pre>`;
  return fence(tokens, index, options, env, self);
};

export function renderMarkdown(source) {
  const env = { errors: 0 };
  return { html: markdown.render(source, env), errors: env.errors };
}
