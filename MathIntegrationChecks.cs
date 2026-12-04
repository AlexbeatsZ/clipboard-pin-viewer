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
        <img src="https://example.invalid/" onerror="window.injected=true">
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
                    document.querySelector('img') === null && !window.injected &&
                    document.getElementById('content').textContent.includes('notARealCommand') &&
                    document.fonts.check('16px KaTeX_Main') && document.fonts.status === 'loaded'
                    """);
                if (valid != "true") throw new InvalidOperationException("Layout/font/text isolation check failed.");
                var edge = NativeMethods.SendMessage(form.Handle, 0x0084, 0,
                    (IntPtr)((form.Left + 3) | ((form.Top + 3) << 16)));
                if (edge != HitTestValues.TopLeft) throw new InvalidOperationException("Math resize band failed.");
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
}
