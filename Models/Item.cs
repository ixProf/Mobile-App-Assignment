namespace PerfServer.Models;

public sealed record Item(int Id, string Title, string Category, string Description)
{
    /// <summary>بيرجّع الحقول المطلوبة بس (?fields=id,title,category).</summary>
    public Dictionary<string, object> Pick(IEnumerable<string> fields)
    {
        var d = new Dictionary<string, object>();
        foreach (var f in fields)
        {
            switch (f.ToLowerInvariant())
            {
                case "id": d["id"] = Id; break;
                case "title": d["title"] = Title; break;
                case "category": d["category"] = Category; break;
                case "description": d["description"] = Description; break;
            }
        }
        return d;
    }
}
