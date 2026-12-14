using System.ComponentModel.DataAnnotations;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.ModelBinding;
using PerfServer.Models;
using PerfServer.Services;

namespace PerfServer.Controllers;

[ApiController]
[Route("likes")]
public class LikesController : ControllerBase
{
    private readonly IItemService _items;
    private readonly IStatsService _stats;

    public LikesController(IItemService items, IStatsService stats)
    {
        _items = items;
        _stats = stats;
    }

    // Naive: like واحد في كل request
    [HttpPost]
    public IActionResult Like([FromBody(EmptyBodyBehavior = EmptyBodyBehavior.Allow), Required] LikeRequest body)
    {
        if (!_items.Exists(body.ItemId))
            return BadRequest(new { error = "unknown itemId" });

        _stats.AddLikes(1);
        return Ok(new { received = 1, totalLikes = _stats.TotalLikes });
    }

    // Optimized: batch (5 likes أو كل 5 ثواني)
    [HttpPost("batch")]
    public IActionResult LikeBatch([FromBody(EmptyBodyBehavior = EmptyBodyBehavior.Allow), Required] LikeBatchRequest body)
    {
        if (body.ItemIds.Length == 0 || body.ItemIds.Length > 100)
            return BadRequest(new { error = "itemIds must contain 1..100 ids" });

        if (body.ItemIds.Any(id => !_items.Exists(id)))
            return BadRequest(new { error = "unknown itemId in batch" });

        _stats.AddLikes(body.ItemIds.Length);
        return Ok(new { received = body.ItemIds.Length, totalLikes = _stats.TotalLikes });
    }
}
