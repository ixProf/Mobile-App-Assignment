import 'dart:async';

import 'package:flutter/foundation.dart';

import 'api_client.dart';

typedef _Like = ({int id, Completer<void> result});

class LikesBatcher extends ChangeNotifier {
  LikesBatcher(this._api);

  final ApiClient _api;
  final _queued = <_Like>[];
  final _deliveries = <Future<void>>{};
  Uri? _queuedBase;
  Timer? _timer;
  int _sending = 0;

  int get pendingCount => _queued.length + _sending;
  bool get isSending => _deliveries.isNotEmpty;

  Future<void> add(Uri base, int id, {required bool batch}) {
    final like = (id: id, result: Completer<void>());
    if (batch) {
      if (_queued.isNotEmpty && _queuedBase != base) flush();
      _queuedBase = base;
      _queued.add(like);
      if (_queued.length == 5) {
        flush();
      } else {
        _timer ??= Timer(const Duration(seconds: 5), flush);
        notifyListeners();
      }
    } else {
      _deliver([like], () => _api.sendLike(base, id));
    }
    return like.result.future;
  }

  void flush() {
    _cancelTimer();
    if (_queued.isEmpty) return;
    final base = _queuedBase!;
    final likes = _takeQueue();
    _deliver(
      likes,
      () => _api.sendLikes(base, likes.map((like) => like.id).toList()),
    );
  }

  void dropPending() {
    _cancelTimer();
    for (final like in _takeQueue()) {
      like.result.complete();
    }
    notifyListeners();
  }

  List<_Like> _takeQueue() {
    final likes = List<_Like>.of(_queued);
    _queued.clear();
    _queuedBase = null;
    return likes;
  }

  void _cancelTimer() {
    _timer?.cancel();
    _timer = null;
  }

  void _deliver(List<_Like> likes, Future<void> Function() send) {
    final finished = Completer<void>();
    _deliveries.add(finished.future);
    _sending += likes.length;
    notifyListeners();
    unawaited(_completeDelivery(likes, send, finished));
  }

  Future<void> _completeDelivery(
    List<_Like> likes,
    Future<void> Function() send,
    Completer<void> finished,
  ) async {
    try {
      await send();
      for (final like in likes) {
        like.result.complete();
      }
    } catch (error, stack) {
      for (final like in likes) {
        like.result.completeError(error, stack);
      }
    } finally {
      _sending -= likes.length;
      _deliveries.remove(finished.future);
      finished.complete();
      notifyListeners();
    }
  }

  Future<void> waitForDelivery() async {
    await Future.wait(_deliveries.toList());
  }

  Future<void> close() async {
    flush();
    await waitForDelivery();
    dispose();
  }
}
