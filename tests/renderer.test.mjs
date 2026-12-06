import { test } from 'node:test';
import assert from 'node:assert/strict';
import { renderMarkdown } from '../renderer/markdown.js';
import { chromium } from '@playwright/test';
import { pathToFileURL } from 'node:url';
import path from 'node:path';

test('Markdown structures, formatting, footnotes, fenced code and formula boundaries', () => {
  const { html, errors } = renderMarkdown(String.raw`# 标题

| 名称 | 公式 |
| :--- | ---: |
| 能量 | \(E=mc^2\) |

- [x] **完成**
- [ ] *待做* ~~删除~~ ==高亮== H~2~O x^2^

> 引用

脚注[^a]

[^a]: 说明

\[\frac{1}{2}\]

\(\ce{2H2 + O2 -> 2H2O}\)

\text

BACKTICK$unrendered$BACKTICK

~~~js
const x = "$code$";
~~~
`.replaceAll('BACKTICK', '`'));
  for (const expected of ['<h1>', '<table>', '<th style="text-align:right">', 'task-list-item-checkbox',
    '<strong>', '<em>', '<s>', '<mark>', '<sub>', '<sup>', '<blockquote>', 'footnote-ref',
    'hljs-keyword', '$unrendered$', '$code$']) assert.ok(html.includes(expected), expected);
  assert.equal((html.match(/class="katex"/g) || []).length, 3);
  assert.equal(errors, 0);
});

test('legacy math delimiters, malformed source, escaped dollars and HTML isolation', () => {
  const { html, errors } = renderMarkdown(String.raw`Inline $E=mc^2$ and \(x^2\) and \\(\alpha+\beta\\).

$$\frac12$$

\[\sqrt x\]

\\[\sum_n n\\]

Invalid $\notARealCommand{x}$ and \$5 plus \$10.

<img src="https://example.invalid/" onerror="window.injected=true">
`);
  assert.equal((html.match(/class="katex"/g) || []).length, 6);
  assert.equal(errors, 1);
  assert.ok(!html.includes('<img'));
  assert.ok(html.includes('notARealCommand'));
  assert.ok(html.includes('$5 plus $10'));
});

test('browser: source round trip, real mouse selection, copy, drag routing and diagrams', async () => {
  const browser = await chromium.launch({ executablePath: process.env.TEST_BROWSER || '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome', headless: true });
  try {
    const page = await browser.newPage({ viewport: { width: 650, height: 440 } });
    const errors = [];
    page.on('pageerror', error => errors.push(error.message));
    await page.goto(pathToFileURL(path.resolve('macos/Sources/ClipboardPinViewer/Resources/math/index.html')).href);
    await page.waitForFunction(() => !!window.pin);
    await page.evaluate(() => { window.messages = []; window.chrome = { webview: { postMessage: message => messages.push(message) } }; });
    const source = '# 标题\r\n\r\n原文可以选择  abc\tdef  \r\n\r\n| A | B |\n|---|---|\n|值|\\(x^2\\)|\n\n> [!note]+ 测试提示\n> 说明\n\n```mermaid\nflowchart LR\nA[开始] --> B[结束]\n```\n\n' + '长内容\n'.repeat(40);
    const report = await page.evaluate(text => pin.setText(text), source);
    assert.equal(report.formulas, 1);
    assert.equal(report.diagrams, 1);
    await page.mouse.move(-5, -5);
    assert.equal(await page.locator('#actions').evaluate(node => getComputedStyle(node).opacity), '0');
    await page.mouse.move(10, 50);
    assert.equal(await page.locator('#actions').evaluate(node => getComputedStyle(node).opacity), '1');
    assert.equal(await page.locator('#actions button svg').count(), 2);
    assert.equal(await page.locator('#actions').textContent(), '');
    assert.equal(await page.locator('#toolbar').count(), 0);
    assert.ok((await page.locator('h1').boundingBox()).y < 12);
    assert.equal(await page.locator('.callout details[open]').count(), 1);
    assert.equal(await page.locator('table').count(), 1);
    await page.locator('#toggle-source').click();
    assert.equal(await page.locator('#source').textContent(), source);
    assert.equal(await page.locator('#source').evaluate(node => getComputedStyle(node).backgroundColor), 'rgba(0, 0, 0, 0)');
    const bounds = await page.locator('#source').boundingBox();
    await page.mouse.move(bounds.x + 1, bounds.y + 11);
    await page.keyboard.down('Alt');
    await page.mouse.down();
    await page.mouse.move(bounds.x + 70, bounds.y + 11, { steps: 12 });
    await page.mouse.up();
    await page.keyboard.up('Alt');
    const selection = await page.evaluate(() => pin.selectedText());
    assert.ok(selection.includes('标题'), JSON.stringify(selection));
    assert.equal(await page.evaluate(() => messages.filter(m => m.type === 'drag').length), 0);
    await page.locator('#copy').click();
    assert.equal(await page.evaluate(() => messages.filter(message => message.type === 'copy').at(-1).text), selection);
    await page.keyboard.press('Meta+c');
    assert.equal(await page.evaluate(() => messages.filter(message => message.type === 'copy').at(-1).text), selection);
    await page.locator('#toggle-source').click();
    const heading = await page.locator('h1').boundingBox();
    await page.mouse.move(heading.x + 1, heading.y + heading.height / 2);
    await page.keyboard.down('Alt');
    await page.mouse.down();
    await page.mouse.move(heading.x + 65, heading.y + heading.height / 2, { steps: 12 });
    await page.mouse.up();
    await page.keyboard.up('Alt');
    assert.ok((await page.evaluate(() => pin.selectedText())).includes('标题'));
    await page.locator('#copy').click();
    assert.ok((await page.evaluate(() => messages.filter(message => message.type === 'copy').at(-1).text)).includes('标题'));
    await page.locator('h1').click({ button: 'right' });
    await page.locator('#menu [data-action="copy"]').click();
    assert.ok((await page.evaluate(() => messages.filter(message => message.type === 'copy').at(-1).text)).includes('标题'));
    await page.locator('.callout summary').click();
    assert.equal(await page.locator('.callout details[open]').count(), 0);
    await page.locator('.callout summary').click();
    assert.equal(await page.locator('.callout details[open]').count(), 1);
    assert.equal(await page.evaluate(() => messages.filter(m => m.type === 'drag').length), 0);
    await page.mouse.move(20, 90);
    await page.mouse.down(); await page.mouse.move(90, 70); await page.mouse.up();
    assert.equal(await page.evaluate(() => messages.filter(m => m.type === 'drag').length), 1);
    await page.evaluate(() => { getSelection().removeAllRanges(); document.getElementById('copy').click(); });
    assert.equal(await page.evaluate(() => messages.filter(message => message.type === 'copy').at(-1).text), source);
    await page.locator('#toggle-source').click();
    await page.locator('#content').evaluate(node => { node.scrollTop = 200; });
    await page.locator('#toggle-source').click();
    await page.locator('#toggle-source').click();
    assert.equal(await page.locator('#content').evaluate(node => node.scrollTop), 200);
    await page.evaluate(() => pin.setText('选择公式 \\(E=mc^2\\) 末尾'));
    const cleanCopy = await page.evaluate(() => {
      const range = document.createRange();
      range.selectNodeContents(document.querySelector('#preview p'));
      getSelection().removeAllRanges(); getSelection().addRange(range);
      return pin.selectedText();
    });
    assert.equal(cleanCopy, '选择公式 E=mc^2 末尾');
    assert.deepEqual(errors, []);
  } finally { await browser.close(); }
});
