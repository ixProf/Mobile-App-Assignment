using PerfServer.Models;

namespace PerfServer.Services;

public interface IStatsService
{
    long TotalLikes { get; }
    void RecordRequest(long bytes, bool isImage);
    void AddLikes(int count);
    void Reset();
    StatsSnapshot Snapshot();
}

public sealed class StatsService : IStatsService
{
    private long _requests, _bytes, _imageBytes, _likes;

    public long TotalLikes => Interlocked.Read(ref _likes);

    public void RecordRequest(long bytes, bool isImage)
    {
        Interlocked.Increment(ref _requests);
        Interlocked.Add(ref _bytes, bytes);
        if (isImage) Interlocked.Add(ref _imageBytes, bytes);
    }

    public void AddLikes(int count) => Interlocked.Add(ref _likes, count);

    public void Reset()
    {
        Interlocked.Exchange(ref _requests, 0);
        Interlocked.Exchange(ref _bytes, 0);
        Interlocked.Exchange(ref _imageBytes, 0);
        Interlocked.Exchange(ref _likes, 0);
    }

    public StatsSnapshot Snapshot() => new(
        Requests: Interlocked.Read(ref _requests),
        TotalKB: Kb(Interlocked.Read(ref _bytes)),
        ImageKB: Kb(Interlocked.Read(ref _imageBytes)),
        LikesReceived: Interlocked.Read(ref _likes));

    private static double Kb(long bytes) => Math.Round(bytes / 1024.0, 2);
}
