namespace PerfServer.Models;

public sealed record LikeRequest(int ItemId);
public sealed record LikeBatchRequest(int[] ItemIds);
