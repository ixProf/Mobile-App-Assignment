namespace PerfServer.Middleware;

/// <summary>
/// Disables compression in naive mode by default and supports explicit gzip overrides.
/// </summary>
public sealed class NaiveModeMiddleware
{
    private readonly RequestDelegate _next;

    public NaiveModeMiddleware(RequestDelegate next) => _next = next;

    public Task InvokeAsync(HttpContext ctx)
    {
        var gzip = ctx.Request.Query["gzip"];
        var isNaive = string.Equals(ctx.Request.Query["mode"], "naive", StringComparison.OrdinalIgnoreCase);
        var gzipOff = string.Equals(gzip, "off", StringComparison.OrdinalIgnoreCase);
        var gzipOn = string.Equals(gzip, "on", StringComparison.OrdinalIgnoreCase);

        if (gzipOff || (isNaive && !gzipOn))
            ctx.Request.Headers.Remove("Accept-Encoding");

        return _next(ctx);
    }
}
