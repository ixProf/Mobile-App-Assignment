using Microsoft.AspNetCore.ResponseCompression;
using PerfServer.Middleware;
using PerfServer.Services;

var builder = WebApplication.CreateBuilder(args);

builder.WebHost.UseUrls(builder.Configuration["urls"] ?? "http://0.0.0.0:5080");

// ── Services ─────────────────────────────────────────────────
builder.Services.AddControllers();

builder.Services.AddCors(o => o.AddDefaultPolicy(p =>
    p.AllowAnyOrigin().AllowAnyHeader().AllowAnyMethod()));

builder.Services.AddResponseCompression(o =>
{
    o.Providers.Clear();
    o.Providers.Add<GzipCompressionProvider>();   // gzip بس
});

builder.Services.AddSingleton<IItemService, ItemService>();
builder.Services.AddSingleton<IImageService, ImageService>();
builder.Services.AddSingleton<IStatsService, StatsService>();

// ── Pipeline (الترتيب مهم) ───────────────────────────────────
var app = builder.Build();

app.UseCors();
app.UseMiddleware<TrafficMeterMiddleware>();   // 1) يعدّ البايتات (لازم قبل الضغط)
app.UseMiddleware<NaiveModeMiddleware>();      // 2) mode=naive => من غير ضغط
app.UseResponseCompression();                  // 3) gzip
app.MapControllers();

app.Run();
