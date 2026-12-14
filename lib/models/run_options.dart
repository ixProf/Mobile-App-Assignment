enum Optimization {
  fields('Fields'),
  pagination('Pagination'),
  gzip('Gzip'),
  thumbnails('Thumbnails'),
  batchLikes('Batch likes');

  const Optimization(this.label);

  final String label;
}

enum Preset {
  naive('Naive'),
  optimized('Optimized'),
  custom('Custom');

  const Preset(this.label);

  final String label;
}

class RunOptions {
  const RunOptions.naive() : _features = const {};

  const RunOptions.optimized()
    : _features = const {
        Optimization.fields,
        Optimization.pagination,
        Optimization.gzip,
        Optimization.thumbnails,
        Optimization.batchLikes,
      };

  RunOptions(Iterable<Optimization> features)
    : _features = Set.unmodifiable(features);

  final Set<Optimization> _features;

  bool enabled(Optimization feature) => _features.contains(feature);

  RunOptions toggle(Optimization feature, bool enabled) {
    final features = {..._features};
    if (enabled) {
      features.add(feature);
    } else {
      features.remove(feature);
    }
    return RunOptions(features);
  }

  Preset get preset {
    if (_features.isEmpty) return Preset.naive;
    if (_features.length == Optimization.values.length) return Preset.optimized;
    return Preset.custom;
  }

  String get label {
    if (preset != Preset.custom) return preset.label;
    final names = Optimization.values
        .where(enabled)
        .map((value) => value.label);
    return _features.length == 1 ? '${names.single} only' : names.join(' + ');
  }
}
