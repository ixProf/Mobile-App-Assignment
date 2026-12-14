import 'dart:io';

import 'package:week12_performance/models/run_options.dart';
import 'package:week12_performance/services/api_client.dart';

void main(List<String> args) {
  final base = Uri.parse(args.isEmpty ? 'http://127.0.0.1:5080' : args.single);
  final features = Optimization.values;
  stdout.writeln(
    '| Switches | GET items | GET next page | GET image 1 | POST likes |',
  );
  stdout.writeln('| --- | --- | --- | --- | --- |');
  for (var mask = 0; mask < (1 << features.length); mask++) {
    final options = RunOptions([
      for (var i = 0; i < features.length; i++)
        if ((mask & (1 << i)) != 0) features[i],
    ]);
    final next = options.enabled(Optimization.pagination)
        ? '`${ApiClient.itemsUrl(base, options, offset: 10)}`'
        : '—';
    final likes = ApiClient.likesUrl(
      base,
      batch: options.enabled(Optimization.batchLikes),
    );
    stdout.writeln(
      '| ${options.label} | `${ApiClient.itemsUrl(base, options)}` | $next | '
      '`${ApiClient.imageUrl(base, 1, options)}` | `$likes` |',
    );
  }
}
