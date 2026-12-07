using System.Reflection;
using System.Runtime.CompilerServices;
using System.Text.Json;

namespace ClipboardPinViewer;

static class Program
{
    [STAThread]
    static int Main(string[] args)
    {
        if (args is ["--check-dependencies"])
        {
            try
            {
                WriteDependencyReport();
                return 0;
            }
            catch (Exception exception)
            {
                Console.Error.WriteLine(exception);
                return 1;
            }
        }

        ApplicationConfiguration.Initialize();
        if (args is ["--lifecycle-self-test"]) return LifecycleIntegrationChecks.Run();
        if (args is ["--math-self-test"]) return MathIntegrationChecks.Run();
        Application.Run(new ClipboardPinViewerApp());
        return 0;
    }

    [MethodImpl(MethodImplOptions.NoInlining)]
    private static void WriteDependencyReport()
    {
        // Keep the WinRT call outside Main so load/JIT failures reach its catch.
        var windowsSdk = Assembly.Load("Microsoft.Windows.SDK.NET");
        var winRt = Assembly.Load("WinRT.Runtime");
        var historyEnabled = Windows.ApplicationModel.DataTransfer.Clipboard.IsHistoryEnabled();
        var webView = Microsoft.Web.WebView2.Core.CoreWebView2Environment.GetAvailableBrowserVersionString();
        if (Assembly.GetExecutingAssembly().GetManifestResourceStream("PinMath/index.html") is null)
            throw new InvalidOperationException("Bundled formula assets are missing.");
        Console.WriteLine(JsonSerializer.Serialize(new
        {
            Status = "ok",
            Version = Assembly.GetExecutingAssembly().GetName().Version?.ToString(),
            WindowsSdk = windowsSdk.GetName().Version?.ToString(),
            WinRt = winRt.GetName().Version?.ToString(),
            WebView2 = webView,
            ClipboardHistoryEnabled = historyEnabled
        }));
    }
}
