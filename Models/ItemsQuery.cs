namespace PerfServer.Models;

/// <summary>Query string بتاع GET /items</summary>
public sealed class ItemsQuery
{
    public string? Mode { get; set; }       // naive | optimized (الافتراضي)
    public int Offset { get; set; } = 0;
    public int Limit { get; set; } = 10;
    public string? Fields { get; set; }     // id,title,category

    public bool IsNaive => string.Equals(Mode, "naive", StringComparison.OrdinalIgnoreCase);
}
