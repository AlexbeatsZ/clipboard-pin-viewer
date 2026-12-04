using System.Reflection;
using System.Text.Json;
using System.Text.RegularExpressions;
using Microsoft.Web.WebView2.Core;
using Microsoft.Web.WebView2.WinForms;

namespace ClipboardPinViewer;

internal sealed class PinMathControl : WebView2
{
    private const string Origin = "https://pin.clipboard.invalid/";
    private readonly string _source;
    private readonly ViewerForm _owner;
    internal TaskCompletionSource<JsonElement> Ready { get; } = new(TaskCreationOptions.RunContinuationsAsynchronously);

    internal static bool ContainsCandidate(string text)
    {
        try
        {
            return Regex.IsMatch(text,
                @"(?s)\$\$.+?\$\$|\$[^\r\n$]+\$|\\{1,2}\(.+?\\{1,2}\)|\\{1,2}\[.+?\\{1,2}\]",
                RegexOptions.None, TimeSpan.FromSeconds(1));
        }
        catch (RegexMatchTimeoutException) { return false; }
    }

    internal PinMathControl(ViewerForm owner, string source)
    {
        _owner = owner;
        _source = source;
        Dock = DockStyle.Fill;
        DefaultBackgroundColor = owner.BackColor;
        CreationProperties = new CoreWebView2CreationProperties
        {
            UserDataFolder = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),
                "ClipboardPinViewer", "WebView2"),
            IsInPrivateModeEnabled = true
        };
    }

    internal async Task InitializeAsync()
    {
        try
        {
            await EnsureCoreWebView2Async();
            if (IsDisposed) return;
            var core = CoreWebView2;
            core.Settings.AreDefaultContextMenusEnabled = false;
            core.Settings.AreDevToolsEnabled = false;
            core.Settings.IsStatusBarEnabled = false;
            core.Settings.AreBrowserAcceleratorKeysEnabled = false;
            core.Settings.IsPasswordAutosaveEnabled = false;
            core.Settings.IsGeneralAutofillEnabled = false;
            core.AddWebResourceRequestedFilter("*", CoreWebView2WebResourceContext.All);
            core.WebResourceRequested += ServeResource;
            core.NavigationStarting += (_, e) => { e.Cancel = e.Uri != Origin + "index.html"; };
            core.NewWindowRequested += (_, e) => { e.Handled = true; };
            core.DownloadStarting += (_, e) => { e.Cancel = true; };
            core.WebMessageReceived += Receive;
            core.NavigationCompleted += async (_, e) =>
            {
                if (IsDisposed) return;
                if (!e.IsSuccess) { Fail(new InvalidOperationException("Math page did not load.")); return; }
                try { await core.ExecuteScriptAsync($"window.pin.setText({JsonSerializer.Serialize(_source)}); null"); }
                catch (Exception error) { Fail(error); }
            };
            core.Navigate(Origin + "index.html");
        }
        catch (Exception error) { Fail(error); }
    }

    private void ServeResource(object? sender, CoreWebView2WebResourceRequestedEventArgs e)
    {
        var uri = new Uri(e.Request.Uri);
        var path = uri.AbsolutePath.TrimStart('/');
        var assembly = Assembly.GetExecutingAssembly();
        var stream = e.Request.Uri.StartsWith(Origin, StringComparison.Ordinal)
            && !path.Contains("..")
            ? assembly.GetManifestResourceStream("PinMath/" + path)
                ?? assembly.GetManifestResourceStream("PinMath/" + path.Replace('/', '\\')) : null;
        var mime = Path.GetExtension(path) switch
        {
            ".html" => "text/html; charset=utf-8", ".js" => "text/javascript; charset=utf-8",
            ".css" => "text/css; charset=utf-8", ".woff2" => "font/woff2", _ => "application/octet-stream"
        };
        e.Response = CoreWebView2.Environment.CreateWebResourceResponse(stream ?? new MemoryStream(),
            stream is null ? 404 : 200, stream is null ? "Not Found" : "OK", "Content-Type: " + mime);
    }

    private void Receive(object? sender, CoreWebView2WebMessageReceivedEventArgs e)
    {
        if (e.Source != Origin + "index.html" || IsDisposed) return;
        using var document = JsonDocument.Parse(e.WebMessageAsJson);
        var message = document.RootElement;
        switch (message.GetProperty("type").GetString())
        {
            case "ready":
                Ready.TrySetResult(message.Clone());
                _owner.MathReady(message.GetProperty("height").GetInt32());
                break;
            case "drag":
                // Start native move outside the WebView callback to avoid reentrancy.
                _owner.BeginInvoke((Action)(() => { if (!IsDisposed) _owner.DragMathWindow(); }));
                break;
            case "close": _owner.BeginInvoke((Action)(() => _owner.Close())); break;
            case "copy":
                try { Clipboard.SetText(_source); }
                catch (System.Runtime.InteropServices.ExternalException) { }
                break;
        }
    }

    private void Fail(Exception error)
    {
        Ready.TrySetException(error);
        // Keep the existing native text box as a readable fallback.
        _owner.MathFailed();
    }
}
