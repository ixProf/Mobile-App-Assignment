using PerfServer.Data;
using PerfServer.Models;

namespace PerfServer.Services;

public interface IItemService
{
    int Count { get; }
    bool Exists(int id);
    Item? Find(int id);
    PagedResponse GetAllFull();
    PagedResponse GetPage(int offset, int limit, string? fields);
}

public sealed class ItemService : IItemService
{
    private static readonly string[] DefaultFields = { "id", "title", "category" };

    private readonly List<Item> _items = ItemSeeder.Seed();

    public int Count => _items.Count;

    public bool Exists(int id) => id >= 1 && id <= _items.Count;

    public Item? Find(int id) => Exists(id) ? _items[id - 1] : null;

    // Naive: كل الـ items بكل الحقول
    public PagedResponse GetAllFull() =>
        new(_items.Count, HasMore: false, _items.Cast<object>().ToList());

    // Optimized: صفحة واحدة + الحقول المطلوبة بس
    public PagedResponse GetPage(int offset, int limit, string? fields)
    {
        var skip = Math.Max(0, offset);
        var take = Math.Clamp(limit, 1, 100);
        var wanted = ParseFields(fields);

        var page = _items.Skip(skip).Take(take)
            .Select(i => (object)i.Pick(wanted))
            .ToList();

        return new PagedResponse(_items.Count, take < _items.Count - skip, page);
    }

    private static string[] ParseFields(string? raw) =>
        string.IsNullOrWhiteSpace(raw)
            ? DefaultFields
            : raw.Split(',', StringSplitOptions.TrimEntries | StringSplitOptions.RemoveEmptyEntries);
}
