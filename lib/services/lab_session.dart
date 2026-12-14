import 'dart:async';

import 'package:flutter/foundation.dart';

import '../config/app_config.dart';
import '../models/item.dart';
import '../models/run_options.dart';
import '../models/run_result.dart';
import '../models/stats.dart';
import 'api_client.dart';
import 'likes_batcher.dart';

class LabSession extends ChangeNotifier {
  LabSession({
    required String baseUrl,
    required void Function(String) onError,
    ApiClient? api,
  }) : _baseUrl = baseUrl,
       _onError = onError,
       _api = api ?? ApiClient() {
    _batcher.addListener(_changed);
  }

  final ApiClient _api;
  final void Function(String) _onError;
  late final LikesBatcher _batcher = LikesBatcher(_api);
  final _items = <int, Item>{};
  final _likes = <int, int>{};
  final _runs = <RunResult>[];
  String _baseUrl;
  Uri? _itemsBase;
  RunOptions _options = const RunOptions.naive();
  Stats? _stats;
  Future<void>? _active;
  bool _resetting = false;
  bool _disposed = false;
  bool _hasMore = false;
  bool _loadingNextPage = false;
  int? _totalItems;
  int _offset = 0;
  int _run = 0;

  RunOptions get options => _options;
  Stats? get stats => _stats;
  List<Item> get items => _items.values.toList(growable: false);
  List<RunResult> get runs => List.unmodifiable(_runs);
  int get pendingLikes => _batcher.pendingCount;
  bool get busy => _active != null;
  bool get sendingLikes => _batcher.isSending;
  bool get resetting => _resetting;
  bool get hasMore => _hasMore;
  bool get loadingNextPage => _loadingNextPage;
  int? get totalItems => _totalItems;
  bool get canLoadNext => !busy && hasMore;

  int likesFor(int id) => _likes[id] ?? 0;
  Uri imageUrl(int id) => ApiClient.imageUrl(_itemsBase!, id, _options);

  void setBaseUrl(String value) {
    if (busy || value == _baseUrl) return;
    _baseUrl = value;
    _clearRun();
    _changed();
  }

  void selectPreset(Preset preset) {
    if (busy || preset == _options.preset || preset == Preset.custom) return;
    _setOptions(
      preset == Preset.naive
          ? const RunOptions.naive()
          : const RunOptions.optimized(),
    );
  }

  void setOptimization(Optimization feature, bool enabled) {
    if (busy || enabled == _options.enabled(feature)) return;
    _setOptions(_options.toggle(feature, enabled));
  }

  void _setOptions(RunOptions options) {
    final stoppedBatching =
        _options.enabled(Optimization.batchLikes) &&
        !options.enabled(Optimization.batchLikes);
    _options = options;
    _clearRun();
    if (stoppedBatching) _batcher.flush();
    _changed();
  }

  Future<void> loadItems() => _load(firstPage: true);

  Future<void> loadNextPage() async {
    if (!canLoadNext) return;
    _loadingNextPage = true;
    try {
      await _load(firstPage: false);
    } finally {
      _loadingNextPage = false;
      _changed();
    }
  }

  Future<void> _load({required bool firstPage}) => _perform(() async {
    final base = AppConfig.parseBaseUrl(_baseUrl);
    final offset = firstPage ? 0 : _offset;
    final page = await _api.fetchItems(base, _options, offset: offset);
    if (firstPage) _items.clear();
    _itemsBase = base;
    for (final item in page.items) {
      _items.putIfAbsent(item.id, () => item);
    }
    _offset = offset + page.items.length;
    _totalItems = page.total;
    _hasMore =
        _options.enabled(Optimization.pagination) &&
        page.hasMore &&
        page.items.isNotEmpty;
    _stats = await _api.fetchStats(base);
  });

  Future<void> refreshStats() => _perform(() async {
    _stats = await _api.fetchStats(AppConfig.parseBaseUrl(_baseUrl));
  });

  Future<void> reset(VoidCallback clearImageCache) => _perform(() async {
    final base = AppConfig.parseBaseUrl(_baseUrl);
    _resetting = true;
    _clearRun();
    _batcher.dropPending();
    try {
      await _batcher.waitForDelivery();
      await _api.reset(base);
      clearImageCache();
      _stats = const Stats.zero();
    } finally {
      _resetting = false;
    }
  });

  Future<void> like(int id) async {
    final base = _itemsBase;
    if (base == null || _resetting) return;
    final run = _run;
    _likes[id] = likesFor(id) + 1;
    _changed();
    try {
      await _batcher.add(
        base,
        id,
        batch: _options.enabled(Optimization.batchLikes),
      );
    } on ApiException catch (error) {
      if (run == _run) {
        _likes[id] = likesFor(id) - 1;
        _changed();
      }
      _report(error.message);
    }
  }

  void saveRun() {
    final stats = _stats;
    if (stats == null || busy) return;
    _runs.add(RunResult(label: _options.label, stats: stats));
    _changed();
  }

  void _clearRun() {
    _run++;
    _items.clear();
    _likes.clear();
    _itemsBase = null;
    _stats = null;
    _hasMore = false;
    _totalItems = null;
    _offset = 0;
  }

  Future<void> _perform(Future<void> Function() action) async {
    if (busy) return;
    final done = Completer<void>();
    _active = done.future;
    _changed();
    try {
      await action();
    } on ApiException catch (error) {
      _report(error.message);
    } on FormatException catch (error) {
      _report(error.message);
    } finally {
      _active = null;
      done.complete();
      _changed();
    }
  }

  void _changed() {
    if (!_disposed) notifyListeners();
  }

  void _report(String message) {
    if (!_disposed) _onError(message);
  }

  @override
  void dispose() {
    _disposed = true;
    _batcher.removeListener(_changed);
    unawaited(
      Future.wait([_batcher.close(), ?_active]).whenComplete(_api.close),
    );
    super.dispose();
  }
}
