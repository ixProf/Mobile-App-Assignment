class Stats {
  const Stats({
    required this.requests,
    required this.totalKB,
    required this.imageKB,
    required this.likesReceived,
  });

  const Stats.zero()
    : requests = 0,
      totalKB = 0,
      imageKB = 0,
      likesReceived = 0;

  factory Stats.fromJson(Map<String, dynamic> json) {
    if (json case {
      'requests': final int requests,
      'totalKB': final num total,
      'imageKB': final num images,
      'likesReceived': final int likes,
    }) {
      return Stats(
        requests: requests,
        totalKB: total.toDouble(),
        imageKB: images.toDouble(),
        likesReceived: likes,
      );
    }
    throw const FormatException('Invalid stats.');
  }

  final int requests;
  final double totalKB;
  final double imageKB;
  final int likesReceived;
}
