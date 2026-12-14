import 'stats.dart';

class RunResult {
  const RunResult({required this.label, required this.stats});

  static const columns = ['Run', 'Requests', 'Total KB', 'Image KB', 'Likes'];

  final String label;
  final Stats stats;

  List<String> get cells => [
    label,
    stats.requests.toString(),
    stats.totalKB.toString(),
    stats.imageKB.toString(),
    stats.likesReceived.toString(),
  ];

  static String markdownTable(Iterable<RunResult> runs) {
    String row(Iterable<String> cells) => '| ${cells.join(' | ')} |';
    return [
      row(columns),
      row(List.filled(columns.length, '---')),
      for (final run in runs) row(run.cells),
    ].join('\n');
  }
}
