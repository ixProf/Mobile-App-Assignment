using System.Collections.Concurrent;
using PerfServer.Data;
using PerfServer.Models;
using SixLabors.ImageSharp;
using SixLabors.ImageSharp.Formats.Jpeg;
using SixLabors.ImageSharp.Processing;

namespace PerfServer.Services;

public interface IImageService
{
    Task<byte[]?> GetAsync(Item item, int size);
}

public sealed class ImageService : IImageService
{
    private static readonly string[] Extensions = { ".jpg", ".jpeg", ".png" };

    private readonly string _dir;
    private readonly ConcurrentDictionary<(string Path, int Size), byte[]> _cache = new();

    public ImageService(IWebHostEnvironment env)
    {
        _dir = Path.Combine(env.ContentRootPath, "images");
    }

    public async Task<byte[]?> GetAsync(Item item, int size)
    {
        size = Math.Clamp(size, 16, 1024);
        var folder = Path.Combine(_dir, item.Category);
        var files = ListSourceFiles(folder);
        if (files.Length == 0)
        {
            Console.WriteLine($"No photos found in images/{item.Category}/. Searched: {Path.GetFullPath(folder)}");
            return null;
        }

        var path = files[(item.Id / ItemSeeder.Categories.Length) % files.Length];
        var key = (path, size);
        if (_cache.TryGetValue(key, out var cached))
            return cached;

        using var img = await Image.LoadAsync(path);
        img.Mutate(x => x.Resize(new ResizeOptions
        {
            Size = new Size(size, size),
            Mode = ResizeMode.Crop            // قص من النص بدل ما الصورة تتمط
        }));

        using var ms = new MemoryStream();
        await img.SaveAsJpegAsync(ms, new JpegEncoder { Quality = 80 });

        return _cache.GetOrAdd(key, ms.ToArray());
    }

    private static string[] ListSourceFiles(string folder) =>
        Directory.Exists(folder)
            ? Directory.EnumerateFiles(folder)
                .Where(f => Extensions.Contains(Path.GetExtension(f), StringComparer.OrdinalIgnoreCase))
                .OrderBy(f => Path.GetFileName(f), StringComparer.Ordinal)
                .ToArray()
            : Array.Empty<string>();
}
