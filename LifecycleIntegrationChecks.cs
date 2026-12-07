namespace ClipboardPinViewer;

internal static class LifecycleIntegrationChecks
{
    internal static int Run()
    {
        var failed = false;
        using var context = new ApplicationContext();
        ThreadExceptionEventHandler failure = (_, args) =>
        {
            failed = true;
            Console.Error.WriteLine(args.Exception);
        };
        Application.ThreadException += failure;
        EventHandler? start = null;
        start = async (_, _) =>
        {
            Application.Idle -= start;
            try
            {
                foreach (var delay in new[] { 0, 10, 100, 500, 1500 })
                {
                    using var form = ViewerForm.Create(new ClipboardItem("text", "# Lifecycle\n\n| A | B |\n|---|---|\n|1|2|\n\n\\(x^2\\)", null, "lifecycle-test"), "Lifecycle self-test");
                    form.Show();
                    await Task.Delay(delay);
                    form.Close();
                    await Task.Delay(1000);
                    if (failed) break;
                }
            }
            catch (Exception error) { failed = true; Console.Error.WriteLine(error); }
            finally { context.ExitThread(); }
        };
        Application.Idle += start;
        Application.Run(context);
        Application.ThreadException -= failure;
        if (!failed) Console.WriteLine("PASS: close pins before/during/after WebView initialization without UI thread exceptions.");
        return failed ? 1 : 0;
    }
}
