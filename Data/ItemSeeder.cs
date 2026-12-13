using PerfServer.Models;

namespace PerfServer.Data;

/// <summary>
/// بيعمل الداتا الأولية: 60 item ثابتين (نفس الداتا في كل تشغيل عشان المقارنة تبقى عادلة).
/// لو ربطنا database بعدين، ده يبقى مكان الـ seeding بتاعها.
/// </summary>
public static class ItemSeeder
{
    public const int Count = 60;

    public static readonly string[] Categories = { "Tech", "Sports", "Music", "Food", "Travel", "Science" };

    private const string LongText =
        "This is a long description that the list screen does not need. ";

    public static List<Item> Seed() =>
        Enumerable.Range(1, Count)
            .Select(i => new Item(
                Id: i,
                Title: $"Item {i}",
                Category: Categories[i % Categories.Length],
                Description: $"Item {i}. " + string.Concat(Enumerable.Repeat(LongText, 12))))
            .ToList();
}
