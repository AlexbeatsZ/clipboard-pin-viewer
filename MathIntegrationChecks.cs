using System.Text.Json;

namespace ClipboardPinViewer;

internal static class MathIntegrationChecks
{
    private const string Sample = """
        行内 $E=mc^2$ 与中文
        $$\frac{1}{2}+\sqrt{x}$$
        括号 \(a^2+b^2=c^2\)
        \[\int_0^1 x\,dx=\frac{1}{2}\]
        双反斜杠 \\(\alpha+\beta\\)
        \\[\sum_{n=1}^{\infty}\frac{1}{n^2}=\frac{\pi^2}{6}\\]
        错误公式 $\notARealCommand{x}$
        <img src="https://example.invalid/" onerror="window.clipboardPayloadExecuted=true">

        | 名称 | 数值 |
        | --- | ---: |
        | 能量 | 42 |

        - [x] **完成**
        - [ ] 待做

        > [!note]+ 提示
        > 支持 Callout

        脚注[^a]

        [^a]: 说明

        ```js
        const literal = "$notMath$";
        ```

        ```mermaid
        flowchart LR
        A[开始] --> B[完成]
        ```
        """;

    internal static int Run()
    {
        var result = 1;
        var verified = false;
        using var form = ViewerForm.Create(new ClipboardItem("text", Sample, null, "math-self-test"), "Formula self-test");
        using var deadline = new System.Windows.Forms.Timer { Interval = 40000 };
        deadline.Tick += (_, _) => { verified = false; Console.Error.WriteLine("Escape bridge timed out."); form.Close(); };
        form.FormClosed += (_, _) => { if (verified) result = 0; };
        deadline.Start();
        form.Shown += async (_, _) =>
        {
            try
            {
                var math = form.MathContent ?? throw new InvalidOperationException("Math routing failed.");
                var report = await math.Ready.Task.WaitAsync(TimeSpan.FromSeconds(30));
                if (report.GetProperty("formulas").GetInt32() != 6 || report.GetProperty("errors").GetInt32() != 1)
                    throw new InvalidOperationException("Expected six formulas and one source fallback: " + report);
                var valid = await math.CoreWebView2.ExecuteScriptAsync("""
                    document.querySelectorAll('.katex-display').length === 3 &&
                    document.querySelectorAll('table').length === 1 &&
                    document.querySelectorAll('.task-list-item').length === 2 &&
                    document.querySelectorAll('.callout details[open]').length === 1 &&
                    document.querySelectorAll('.diagram svg').length === 1 &&
                    document.querySelectorAll('.footnote-ref').length === 1 &&
                    document.querySelectorAll('.hljs-keyword').length > 0 &&
                    document.querySelector('img') === null && window.clipboardPayloadExecuted !== true &&
                    document.getElementById('content').textContent.includes('notARealCommand') &&
                    document.fonts.check('16px KaTeX_Main') && document.fonts.status === 'loaded'
                    """);
                if (valid != "true") throw new InvalidOperationException("Layout/font/text isolation check failed.");
                var edge = NativeMethods.SendMessage(form.Handle, 0x0084, 0,
                    (IntPtr)((form.Left + 3) | ((form.Top + 3) << 16)));
                if (edge != HitTestValues.TopLeft) throw new InvalidOperationException("Math resize band failed.");
                await CheckInteraction(form, math);
                Console.WriteLine(JsonSerializer.Serialize(new { Status = "ok", Renderer = "WebView2", Report = report }));
                verified = true;
                // Exercise the real JavaScript-to-native close bridge.
                await math.CoreWebView2.ExecuteScriptAsync("document.dispatchEvent(new KeyboardEvent('keydown',{key:'Escape'})); null");
            }
            catch (Exception error) { verified = false; Console.Error.WriteLine(error); form.Close(); }
        };
        Application.Run(form);
        return result;
    }

    private static async Task CheckInteraction(ViewerForm form, PinMathControl math)
    {
        string? copied = null;
        math.CopyText = text => copied = text; // Keep the user's system clipboard unchanged.
        async Task<string> Script(string script) => await math.CoreWebView2.ExecuteScriptAsync(script);
        await Script("document.getElementById('toggle-source').click(); null");
        var original = JsonSerializer.Deserialize<string>(await Script("document.getElementById('source').textContent"));
        if (original != Sample) throw new InvalidOperationException("Source round trip changed text.");
        await Script("document.getElementById('copy').click(); null");
        await Task.Delay(100);
        if (copied != Sample) throw new InvalidOperationException("Whole-source copy failed.");
        var before = form.Bounds;
        foreach (var source in new[] { true, false })
        {
            if (!source) await Script("document.getElementById('toggle-source').click(); null");
            // Chromium input traverses real WebView hit testing and JS handlers;
            // selection is never assigned with a DOM Range in this check.
            async Task Mouse(string type, int x, int y, int buttons) =>
                _ = await math.CoreWebView2.CallDevToolsProtocolMethodAsync("Input.dispatchMouseEvent",
                    JsonSerializer.Serialize(new { type, x, y, button = "left", buttons, modifiers = 1, clickCount = 1 }));
            await Mouse("mousePressed", 10, 17, 1);
            for (var step = 1; step <= 8; step++) await Mouse("mouseMoved", 10 + step * 10, 17, 1);
            await Mouse("mouseReleased", 90, 17, 0);
            var selection = JsonSerializer.Deserialize<string>(await Script("window.pin.selectedText()"));
            if (string.IsNullOrEmpty(selection)) throw new InvalidOperationException("Mouse did not select " + (source ? "source" : "rendered") + " text.");
            if (form.Bounds != before) throw new InvalidOperationException("Text selection moved the window.");
            copied = null;
            await Script("document.getElementById('copy').click(); null");
            await Task.Delay(100);
            if (copied != selection) throw new InvalidOperationException("Selection copy failed.");
        }
        Console.WriteLine("PASS: source round trip, actual Chromium mouse selection in both modes without moving, selected/full native copy bridge.");
    }
}
