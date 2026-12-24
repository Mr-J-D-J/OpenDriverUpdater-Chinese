using System.Globalization;
using Microsoft.Windows.ApplicationModel.Resources;

namespace OpenDriverUpdater.App.Localization;

/// <summary>
/// Looks up UI strings from Strings/&lt;language&gt;/Resources.resw (compiled into the app's .pri file).
/// XAML uses x:Uid for the same resource files; code-behind uses Get/Format.
/// </summary>
public static class Loc
{
    private static readonly Lazy<ResourceLoader?> DefaultLoader = new(CreateDefaultLoader);
    private static readonly Lazy<ResourceLoader?> FileLoader = new(CreateFileLoader);

    private static ResourceLoader? CreateDefaultLoader()
    {
        try
        {
            return new ResourceLoader();
        }
        catch
        {
            return null;
        }
    }

    /// <summary>
    /// Fallback for unpackaged builds: load the app's .pri file next to the executable explicitly.
    /// </summary>
    private static ResourceLoader? CreateFileLoader()
    {
        try
        {
            var baseDir = AppContext.BaseDirectory;
            var exeName = Path.GetFileNameWithoutExtension(Environment.ProcessPath ?? "OpenDriverUpdater");
            var candidates = new[]
            {
                Path.Combine(baseDir, exeName + ".pri"),
                Path.Combine(baseDir, "resources.pri"),
            };

            foreach (var path in candidates)
            {
                if (File.Exists(path))
                    return new ResourceLoader(path);
            }
        }
        catch
        {
            // Fall through to returning null.
        }

        return null;
    }

    private static string? TryGet(ResourceLoader? loader, string key)
    {
        if (loader is null)
            return null;

        try
        {
            var value = loader.GetString(key);
            return string.IsNullOrEmpty(value) ? null : value;
        }
        catch
        {
            return null;
        }
    }

    /// <summary>
    /// Returns the localized string for <paramref name="key"/>, or the key itself if no resource is available.
    /// </summary>
    public static string Get(string key)
        => TryGet(DefaultLoader.Value, key)
           ?? TryGet(FileLoader.Value, key)
           ?? key;

    /// <summary>
    /// Returns the localized format string for <paramref name="key"/> with <paramref name="args"/> applied.
    /// </summary>
    public static string Format(string key, params object?[] args)
        => string.Format(CultureInfo.CurrentCulture, Get(key), args);
}
