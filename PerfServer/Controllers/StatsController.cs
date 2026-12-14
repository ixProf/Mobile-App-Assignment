using Microsoft.AspNetCore.Mvc;
using PerfServer.Models;
using PerfServer.Services;

namespace PerfServer.Controllers;

[ApiController]
public class StatsController : ControllerBase
{
    private readonly IStatsService _stats;

    public StatsController(IStatsService stats) => _stats = stats;

    [HttpGet("stats")]
    public ActionResult<StatsSnapshot> Get() => _stats.Snapshot();

    [HttpPost("reset")]
    [HttpGet("reset")]
    public IActionResult Reset()
    {
        _stats.Reset();
        return Ok(new { ok = true });
    }
}
