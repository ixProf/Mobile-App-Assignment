namespace PerfServer.Models;

public sealed record StatsSnapshot(long Requests, double TotalKB, double ImageKB, long LikesReceived);
