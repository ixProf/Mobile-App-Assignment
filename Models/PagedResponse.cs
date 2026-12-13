namespace PerfServer.Models;

public sealed record PagedResponse(int Total, bool HasMore, IReadOnlyList<object> Items);
