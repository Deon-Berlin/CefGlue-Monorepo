//#define LOG_STACK
using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using Xilium.CefGlue.Common;

namespace Xilium.CefGlue.Demo.WPF
{
    internal static class Program
    {
        public static bool IsOSR { get; private set; }

        [STAThread]
        private static int Main(string[] args)
        {
#if LOG_STACK
            Directory.CreateDirectory(Path.Combine(
                Environment.GetFolderPath(Environment.SpecialFolder.Desktop), "logs"));

            WriteAllocatedStackSize($"Stack [{string.Join(",", args).Replace("--type=", "")}]");
#endif

            BrowserProcess.CefSubProcess.Run(args);

            IsOSR = args.Any(x => x == "-osr");

            // generate a unique cache path to avoid problems when launching more than one process
            // https://www.magpcss.org/ceforum/viewtopic.php?f=6&t=19665
            var cachePath = Path.Combine(Path.GetTempPath(), "CefGlue_" + Guid.NewGuid().ToString().Replace("-", null));
            var logPath = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.Desktop), "logs");
            Directory.CreateDirectory(logPath);
            
            AppDomain.CurrentDomain.ProcessExit += delegate { Cleanup(cachePath); };
            
            var settings = new CefSettings()
            {
                RootCachePath = cachePath,
                LogSeverity = CefLogSeverity.Verbose,
                LogFile = Path.Combine(logPath, "cef_debug.log"),
                WindowlessRenderingEnabled = IsOSR // its recommended to leave this off (false), since its less performant and can cause more issues
            };
            CefRuntimeLoader.Initialize(settings, [
                new KeyValuePair<string, string>("js-flags", "--stack-size=4096"),
                new KeyValuePair<string, string>("disable-gpu", "1"),
                new KeyValuePair<string, string>("disable-gpu-compositing", "1"),
                new KeyValuePair<string, string>("no-sandbox", "1")
            ]);

            var app = new App();
            app.InitializeComponent();
            app.Run();

            return 0;
        }
        
        private static void Cleanup(string cachePath)
        {
            CefRuntime.Shutdown(); // must shutdown cef to free cache files (so that cleanup is able to delete files)

            try {
                var dirInfo = new DirectoryInfo(cachePath);
                if (dirInfo.Exists) {
                    dirInfo.Delete(true);
                }
            } catch (UnauthorizedAccessException) {
                // ignore
            } catch (IOException) {
                // ignore
            }
        }

#if LOG_STACK
        [DllImport("kernel32.dll")]
        private static extern void GetCurrentThreadStackLimits(out nuint lowLimit, out nuint highLimit);

        private static void WriteAllocatedStackSize(string header)
        {
            GetCurrentThreadStackLimits(out var low, out var high);
            // Log to file so renderer subprocess output is also visible
            var msg = $"{header,-25}: {((high - low) / 1024),6} KB  [pid={Environment.ProcessId}]";
            System.Diagnostics.Debug.WriteLine(msg);
            File.AppendAllText(
                Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.Desktop), "logs", "stack.log"),
                msg + Environment.NewLine);
        }
#endif
    }
}
