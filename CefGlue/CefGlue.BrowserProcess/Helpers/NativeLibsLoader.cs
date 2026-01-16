using System;
using System.IO;
using System.Linq;
using System.Runtime.InteropServices;
using System.Runtime.Loader;

namespace Xilium.CefGlue.BrowserProcess.Helpers
{
    internal static class NativeLibsLoader
    {
        /// <summary>
        /// Installs a native lib loader for loading cef native libs from their right location.
        /// </summary>
        public static void Install()
        {
#if NET5_0_OR_GREATER
            string extension = null;
            var basePath = Path.GetFullPath(Path.Combine(AppDomain.CurrentDomain.BaseDirectory, ".."));

            switch (CefRuntime.Platform)
            {
                case CefRuntimePlatform.MacOS:
                    extension = "dylib";
                    break;

                case CefRuntimePlatform.Windows:
                    extension = "dll";
                    break;

                case CefRuntimePlatform.Linux:
                    extension = "so";
                    break;
            }

            AssemblyLoadContext.Default.ResolvingUnmanagedDll += (_, libName) =>
            {
                var libFileName = libName + "." + extension;

                // First try the direct path (original behavior)
                var libPath = Path.Combine(basePath, libFileName);
                if (File.Exists(libPath))
                {
                    return NativeLibrary.Load(libPath);
                }

                // Search recursively in base path and subdirectories
                try
                {
                    var foundLib = Directory.EnumerateFiles(basePath, libFileName, SearchOption.AllDirectories).FirstOrDefault();
                    if (foundLib != null)
                    {
                        return NativeLibrary.Load(foundLib);
                    }
                }
                catch { /* Ignore search errors */ }

                // Fallback: search from AppDomain base directory and subdirectories
                try
                {
                    var foundLib = Directory.EnumerateFiles(AppDomain.CurrentDomain.BaseDirectory, libFileName, SearchOption.AllDirectories).FirstOrDefault();
                    if (foundLib != null)
                    {
                        return NativeLibrary.Load(foundLib);
                    }
                }
                catch { /* Ignore search errors */ }

                // On macOS, also search in the CEF subdirectory which is common for the framework
                if (CefRuntime.Platform == CefRuntimePlatform.MacOS)
                {
                    // Search upward from base directory for CEF folder
                    var searchDir = AppDomain.CurrentDomain.BaseDirectory;
                    for (int i = 0; i < 5; i++) // Search up to 5 levels up
                    {
                        var cefDir = Path.Combine(searchDir, "CEF");
                        var cefLibPath = Path.Combine(cefDir, libFileName);
                        if (File.Exists(cefLibPath))
                        {
                            return NativeLibrary.Load(cefLibPath);
                        }

                        var parent = Directory.GetParent(searchDir);
                        if (parent == null) break;
                        searchDir = parent.FullName;
                    }
                }

                // Return IntPtr.Zero to let the default resolution continue
                return IntPtr.Zero;
            };
#endif
        }

    }
}
