using Microsoft.AspNetCore.Mvc;
using PerfServer.Models;
using PerfServer.Services;

namespace PerfServer.Controllers;

[ApiController]
[Route("items")]
public class ItemsController : ControllerBase
{
    private readonly IItemService _items;

    public ItemsController(IItemService items) => _items = items;

    // Naive:     GET /items?mode=naive
    // Optimized: GET /items?offset=0&limit=10&fields=id,title,category
    [HttpGet]
    public ActionResult<PagedResponse> Get([FromQuery] ItemsQuery q) =>
        q.IsNaive
            ? _items.GetAllFull()
            : _items.GetPage(q.Offset, q.Limit, q.Fields);
}
