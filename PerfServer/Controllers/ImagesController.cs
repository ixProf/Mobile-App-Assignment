using Microsoft.AspNetCore.Mvc;
using PerfServer.Services;

namespace PerfServer.Controllers;

[ApiController]
[Route("images")]
public class ImagesController : ControllerBase
{
    private readonly IItemService _items;
    private readonly IImageService _images;

    public ImagesController(IItemService items, IImageService images)
    {
        _items = items;
        _images = images;
    }

    // Naive: /images/5?size=400   |   Optimized: /images/5?size=64
    [HttpGet("{id:int}")]
    public async Task<IActionResult> Get(int id, [FromQuery] int size = 400)
    {
        var item = _items.Find(id);
        if (item is null) return NotFound();

        var bytes = await _images.GetAsync(item, size);
        if (bytes is null)
            return NotFound(new { error = $"No photos found in images/{item.Category}/" });

        return File(bytes, "image/jpeg");
    }
}
