using PerfServer.Services;

namespace PerfServer.Middleware;

/// <summary>
/// بيعدّ الـ requests والبايتات اللي السيرفر بعتها فعلاً.
/// لازم يتسجّل قبل UseResponseCompression عشان يعدّ البايتات بعد الضغط.
/// بيتعدّ بس: /items و /images و /likes (مش /stats ولا /reset).
/// </summary>
public sealed class TrafficMeterMiddleware
{
    private readonly RequestDelegate _next;
    private readonly IStatsService _stats;

    public TrafficMeterMiddleware(RequestDelegate next, IStatsService stats)
    {
        _next = next;
        _stats = stats;
    }

    public async Task InvokeAsync(HttpContext ctx)
    {
        var path = ctx.Request.Path;
        var isImage = path.StartsWithSegments("/images");
        var tracked = isImage || path.StartsWithSegments("/items") || path.StartsWithSegments("/likes");

        if (!tracked)
        {
            await _next(ctx);
            return;
        }

        var original = ctx.Response.Body;
        var counter = new CountingStream(original);
        ctx.Response.Body = counter;

        try
        {
            await _next(ctx);
            await ctx.Response.BodyWriter.FlushAsync();
        }
        finally
        {
            ctx.Response.Body = original;
            _stats.RecordRequest(counter.Bytes, isImage);

            var enc = ctx.Response.Headers.ContentEncoding.ToString();
            Console.WriteLine(
                $"{ctx.Request.Method,-4} {path}{ctx.Request.QueryString} " +
                $"-> {ctx.Response.StatusCode} | {counter.Bytes / 1024.0,8:F1} KB | enc={(enc == "" ? "none" : enc)}");
        }
    }
}
