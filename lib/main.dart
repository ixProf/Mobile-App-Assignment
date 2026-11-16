import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;

part 'post_widgets.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  final _themeMode = ValueNotifier(ThemeMode.system);

  @override
  void dispose() {
    _themeMode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: _themeMode,
      builder: (context, mode, child) => MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'Items from an API',
        theme: ThemeData(colorSchemeSeed: Colors.indigo, useMaterial3: true),
        darkTheme: ThemeData(
          colorSchemeSeed: Colors.indigo,
          brightness: Brightness.dark,
          useMaterial3: true,
        ),
        themeMode: mode,
        home: child,
      ),
      child: ItemsPage(
        onToggleTheme: (isDark) {
          _themeMode.value = isDark ? ThemeMode.light : ThemeMode.dark;
        },
      ),
    );
  }
}

/// Which field the search looks in.
enum SearchField {
  all('All'),
  userId('User ID'),
  postId('Post ID'),
  title('Title'),
  body('Body');

  final String label;
  const SearchField(this.label);
}

class Item {
  final int userId;
  final int id;
  final String title;
  final String body;

  const Item({
    required this.userId,
    required this.id,
    required this.title,
    required this.body,
  });

  factory Item.fromJson(Map<String, dynamic> json) {
    return Item(
      userId: json['userId'] as int,
      id: json['id'] as int,
      title: json['title'] as String,
      body: json['body'] as String,
    );
  }

  bool matches(String query, SearchField field) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return true;

    switch (field) {
      case SearchField.userId:
        return userId.toString() == q; // exact user id match
      case SearchField.postId:
        return id.toString() == q; // exact post id match
      case SearchField.title:
        return title.toLowerCase().contains(q);
      case SearchField.body:
        return body.toLowerCase().contains(q);
      case SearchField.all:
        return userId.toString().contains(q) ||
            id.toString().contains(q) ||
            title.toLowerCase().contains(q) ||
            body.toLowerCase().contains(q);
    }
  }
}

enum ServerMode { normal, slow, flaky, hangs }

class ServerResponse {
  final int statusCode;
  final String body;
  const ServerResponse(this.statusCode, this.body);
}

/// Serves the bundled posts and simulates unreliable network responses.
class FakeServer {
  int _flakyCalls = 0;
  Timer? _responseTimer;
  Completer<void>? _responseDelay;

  void reset() => _flakyCalls = 0;

  void cancelPendingResponse() {
    _responseTimer?.cancel();
    _responseTimer = null;
    final delay = _responseDelay;
    _responseDelay = null;
    delay?.completeError(const _RequestCancelled());
  }

  Future<ServerResponse> get(ServerMode mode) async {
    switch (mode) {
      case ServerMode.normal:
        break;
      case ServerMode.slow:
        await _waitForResponse(const Duration(seconds: 2));
      case ServerMode.flaky:
        if (++_flakyCalls <= 2) {
          return const ServerResponse(503, 'Service Unavailable');
        }
      case ServerMode.hangs:
        await _waitForResponse(const Duration(seconds: 60));
    }
    return ServerResponse(
      200,
      await rootBundle.loadString('assets/posts.json'),
    );
  }

  Future<void> _waitForResponse(Duration duration) {
    final delay = _responseDelay = Completer<void>();
    _responseTimer = Timer(duration, () {
      _responseDelay = null;
      _responseTimer = null;
      delay.complete();
    });
    return delay.future;
  }
}

class _RequestCancelled implements Exception {
  const _RequestCancelled();
}

class NetError implements Exception {
  final String message;
  final bool offline;
  final bool retryable;

  const NetError(this.message, {this.offline = false, this.retryable = false});
}

NetError mapError(Object error) {
  if (error is NetError) return error;
  if (error is TimeoutException) {
    return const NetError('The server is taking too long.', retryable: true);
  }
  if (error is SocketException) {
    return const NetError("Can't reach the server.", retryable: true);
  }
  return const NetError('Something went wrong. Please try again.');
}

class ItemsPage extends StatefulWidget {
  const ItemsPage({super.key, this.onToggleTheme});

  final ValueChanged<bool>? onToggleTheme;

  @override
  State<ItemsPage> createState() => _ItemsPageState();
}

class _ItemsPageState extends State<ItemsPage> {
  static const int pageSize = 5;
  static const int maxAttempts = 3;
  static const Duration requestTimeout = Duration(seconds: 5);

  final _searchController = TextEditingController();
  final _scrollController = ScrollController();
  String _query = '';
  SearchField _searchField = SearchField.all;
  int _currentPage = 0;

  final _server = FakeServer();
  final _connectivity = Connectivity();
  final _networkLog = ValueNotifier<List<_NetworkEvent>>(const []);
  List<Item> _allItems = [];
  ServerMode _mode = ServerMode.normal;
  bool _loading = false;
  bool _stillWorking = false;
  bool _offline = false;
  bool _outdated = false;
  int _connectivityRevision = 0;
  int _attempt = 0;
  int? _retrySeconds;
  NetError? _error;
  DateTime? _lastUpdated;
  Timer? _slowTimer;
  Timer? _backoffTimer;
  Completer<void>? _backoff;
  StreamSubscription<List<ConnectivityResult>>? _connectionSubscription;

  @override
  void initState() {
    super.initState();
    _connectionSubscription = _connectivity.onConnectivityChanged.listen(
      (results) {
        _connectivityRevision++;
        _updateOffline(_isNone(results));
      },
      onError: (Object error) {
        _log('Connectivity updates unavailable', _NetworkEventKind.failure);
      },
    );
    unawaited(_load());
  }

  @override
  void dispose() {
    _slowTimer?.cancel();
    _backoffTimer?.cancel();
    _backoff?.complete();
    _server.cancelPendingResponse();
    _connectionSubscription?.cancel();
    _networkLog.dispose();
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  bool _isNone(List<ConnectivityResult> results) =>
      results.isEmpty ||
      results.every((result) => result == ConnectivityResult.none);

  void _log(String message, _NetworkEventKind kind) {
    if (!mounted) return;
    _networkLog.value = [
      _NetworkEvent(DateTime.now(), message, kind),
      ..._networkLog.value.take(99),
    ];
  }

  void _updateOffline(bool offline) {
    if (!mounted || _offline == offline) return;
    setState(() => _offline = offline);
    if (offline) {
      _log('Connection lost', _NetworkEventKind.offline);
      return;
    }
    _log('Connection restored', _NetworkEventKind.success);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text('Back online'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    if (_error?.offline == true) unawaited(_load());
  }

  Future<List<Item>?> _fetchWithRetry(ServerMode mode) async {
    for (var attempt = 1; attempt <= maxAttempts; attempt++) {
      // Check before each request. An interface alone does not prove reachability.
      final revision = _connectivityRevision;
      final results = await _connectivity.checkConnectivity().catchError((
        Object error,
      ) {
        _log('Connectivity check failed', _NetworkEventKind.failure);
        throw error;
      });
      if (!mounted) return null;
      if (revision == _connectivityRevision) _updateOffline(_isNone(results));
      if (_offline) {
        _log('Offline: request not sent', _NetworkEventKind.offline);
        throw const NetError(
          "You're offline. Turn off airplane mode and try again.",
          offline: true,
        );
      }
      setState(() {
        _attempt = attempt;
        _retrySeconds = null;
      });
      _log('Attempt $attempt started', _NetworkEventKind.info);

      try {
        // Bound each request independently so a hang cannot stall the load.
        final response = await _server.get(mode).timeout(requestTimeout);
        if (!mounted) return null;
        return _decodeResponse(response, attempt);
      } catch (cause) {
        if (!mounted) return null;
        final error = mapError(cause);
        if (cause is! NetError) {
          final failure = switch (cause) {
            TimeoutException() => 'request timed out',
            SocketException() => 'connection failed',
            _ => 'unexpected error',
          };
          _log('Attempt $attempt → $failure', _NetworkEventKind.failure);
        }
        if (!error.retryable) throw error;
        if (attempt == maxAttempts) {
          _log('Giving up after $attempt attempts', _NetworkEventKind.failure);
          throw error;
        }
      } finally {
        _server.cancelPendingResponse();
      }

      // Wait 1s, then 2s. The same timer drives the visible countdown.
      await _waitBeforeRetry(1 << (attempt - 1));
      if (!mounted) return null;
    }
    return null;
  }

  List<Item> _decodeResponse(ServerResponse response, int attempt) {
    final code = response.statusCode;
    if (code >= 200 && code < 300) {
      try {
        final data = jsonDecode(response.body) as List<dynamic>;
        final items = data
            .map((entry) => Item.fromJson(entry as Map<String, dynamic>))
            .toList();
        _log(
          'Attempt $attempt → $code OK (${items.length} items)',
          _NetworkEventKind.success,
        );
        return items;
      } on FormatException {
        throw _invalidResponse(attempt, code);
      } on TypeError {
        throw _invalidResponse(attempt, code);
      }
    }
    if (code >= 500 && code < 600) {
      _log('Attempt $attempt → $code server error', _NetworkEventKind.failure);
      throw const NetError(
        'The server had a problem. Try again later.',
        retryable: true,
      );
    }
    _log('Attempt $attempt → $code', _NetworkEventKind.failure);
    if (code == 401) throw const NetError('Please log in again.');
    if (code >= 400 && code < 500) {
      throw const NetError('The request was rejected.');
    }
    throw const NetError('Something went wrong. Please try again.');
  }

  NetError _invalidResponse(int attempt, int code) {
    _log('Attempt $attempt → $code invalid data', _NetworkEventKind.failure);
    return const NetError('The data was not in the expected format.');
  }

  Future<void> _waitBeforeRetry(int seconds) {
    final backoff = _backoff = Completer<void>();
    setState(() => _retrySeconds = seconds);
    _log('Waiting ${seconds}s before retry', _NetworkEventKind.waiting);
    _backoffTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      final remaining = seconds - timer.tick;
      if (remaining <= 0) {
        timer.cancel();
        _backoffTimer = null;
        _backoff = null;
        if (mounted) setState(() => _retrySeconds = null);
        backoff.complete();
      } else if (mounted) {
        setState(() => _retrySeconds = remaining);
      }
    });
    return backoff.future;
  }

  Future<void> _load() async {
    if (!mounted || _loading) return;
    final mode = _mode;
    _server.reset();
    setState(() {
      _loading = true;
      _stillWorking = false;
      _error = null;
      _attempt = 0;
      _retrySeconds = null;
    });

    _slowTimer = Timer(const Duration(seconds: 3), () {
      if (mounted && _loading) setState(() => _stillWorking = true);
    });

    try {
      final items = await _fetchWithRetry(mode);
      if (!mounted || items == null) return;
      setState(() {
        _allItems = items;
        _lastUpdated = DateTime.now();
        _outdated = false;
        _currentPage = 0;
      });
    } catch (cause) {
      if (!mounted) return;
      setState(() {
        _error = mapError(cause);
        _outdated = _allItems.isNotEmpty;
      });
    } finally {
      _slowTimer?.cancel();
      if (mounted) setState(() => _loading = false);
    }
    // Reconnect can arrive before the offline failure has reached this load.
    if (mounted && _error?.offline == true && !_offline) unawaited(_load());
  }

  void _goToPage(int page) {
    setState(() => _currentPage = page);
    if (_scrollController.hasClients) _scrollController.jumpTo(0);
  }

  String get _hintText => switch (_searchField) {
    SearchField.userId => 'Enter user id (1 - 10)',
    SearchField.postId => 'Enter exact post id (e.g. 15)',
    SearchField.title => 'Search in title',
    SearchField.body => 'Search in body',
    SearchField.all => 'Search in ids, title, and body',
  };

  bool get _isNumericField =>
      _searchField == SearchField.userId || _searchField == SearchField.postId;

  void _updateQuery(String query) {
    setState(() {
      _query = query;
      _currentPage = 0;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final updated = _lastUpdated;
    final filtered = _allItems
        .where((item) => item.matches(_query, _searchField))
        .toList();
    final totalPages = (filtered.length / pageSize).ceil();
    final page = totalPages == 0 ? 0 : min(_currentPage, totalPages - 1);
    final start = page * pageSize;
    final pageItems = filtered.sublist(
      start,
      min(start + pageSize, filtered.length),
    );

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 68,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Items from an API',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            if (updated != null)
              Text(
                'Updated ${_clockTime(updated)}${_outdated ? ' (outdated)' : ''}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: _outdated ? colors.error : colors.onSurfaceVariant,
                ),
              ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Network log',
            onPressed: () => showModalBottomSheet<void>(
              context: context,
              showDragHandle: true,
              useSafeArea: true,
              isScrollControlled: true,
              builder: (context) => _NetworkLogSheet(events: _networkLog),
            ),
            icon: const Icon(Icons.receipt_long_outlined),
          ),
          if (widget.onToggleTheme != null)
            IconButton(
              tooltip: isDark
                  ? 'Switch to light theme'
                  : 'Switch to dark theme',
              onPressed: () => widget.onToggleTheme!(isDark),
              icon: Icon(
                isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
              ),
            ),
          IconButton(
            tooltip: 'Refresh',
            onPressed: _loading ? null : _load,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        bottom: totalPages == 0,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: Column(
              children: [
                if (_offline) const _OfflineBanner(),
                if (_loading || _error != null) _buildFeedback(),
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: _load,
                    child: CustomScrollView(
                      controller: _scrollController,
                      physics: const AlwaysScrollableScrollPhysics(),
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      slivers: [
                        SliverToBoxAdapter(child: _buildControls(theme)),
                        if (_loading && _lastUpdated == null)
                          const SliverPadding(
                            padding: EdgeInsets.fromLTRB(16, 6, 16, 16),
                            sliver: SliverToBoxAdapter(
                              child: _SkeletonCards(count: pageSize),
                            ),
                          )
                        else if (pageItems.isEmpty)
                          SliverFillRemaining(
                            hasScrollBody: false,
                            child: _buildEmptyState(),
                          )
                        else
                          SliverPadding(
                            padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
                            sliver: SliverList.list(
                              children: [
                                for (final (index, item) in pageItems.indexed)
                                  _PostEntry(
                                    key: ValueKey(item.id),
                                    item: item,
                                    index: index,
                                    query: _query.trim(),
                                    searchField: _searchField,
                                  ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: totalPages == 0
          ? null
          : ColoredBox(
              color: colors.surfaceContainerLow,
              child: Center(
                heightFactor: 1,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 760),
                  child: _PaginationBar(
                    page: page,
                    totalPages: totalPages,
                    totalItems: filtered.length,
                    onPrevious: page > 0 ? () => _goToPage(page - 1) : null,
                    onNext: page < totalPages - 1
                        ? () => _goToPage(page + 1)
                        : null,
                  ),
                ),
              ),
            ),
    );
  }

  Widget _buildControls(ThemeData theme) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Server mode', style: theme.textTheme.labelLarge),
          const SizedBox(height: 4),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SegmentedButton<ServerMode>(
              showSelectedIcon: false,
              style: const ButtonStyle(
                padding: WidgetStatePropertyAll(
                  EdgeInsets.symmetric(horizontal: 9),
                ),
              ),
              segments: const [
                ButtonSegment(
                  value: ServerMode.normal,
                  label: Text('Normal'),
                  icon: Icon(Icons.bolt),
                ),
                ButtonSegment(
                  value: ServerMode.slow,
                  label: Text('Slow'),
                  icon: Icon(Icons.slow_motion_video),
                ),
                ButtonSegment(
                  value: ServerMode.flaky,
                  label: Text('Flaky'),
                  icon: Icon(Icons.casino),
                ),
                ButtonSegment(
                  value: ServerMode.hangs,
                  label: Text('Hangs'),
                  icon: Icon(Icons.hourglass_empty),
                ),
              ],
              selected: {_mode},
              onSelectionChanged: _loading
                  ? null
                  : (selection) => setState(() => _mode = selection.single),
            ),
          ),
          const SizedBox(height: 12),
          SearchBar(
            controller: _searchController,
            hintText: _hintText,
            leading: const Icon(Icons.search),
            padding: const WidgetStatePropertyAll(
              EdgeInsets.symmetric(horizontal: 16),
            ),
            elevation: const WidgetStatePropertyAll(0),
            keyboardType: _isNumericField
                ? TextInputType.number
                : TextInputType.text,
            trailing: [
              if (_query.isNotEmpty)
                IconButton(
                  tooltip: 'Clear',
                  icon: const Icon(Icons.close),
                  onPressed: () {
                    _searchController.clear();
                    _updateQuery('');
                  },
                ),
            ],
            onChanged: _updateQuery,
          ),
          const SizedBox(height: 6),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final field in SearchField.values)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(field.label),
                      selected: _searchField == field,
                      onSelected: (selected) => setState(() {
                        _searchField = field;
                        _currentPage = 0;
                      }),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFeedback() {
    if (_loading) {
      final remaining = _retrySeconds;
      return _LoadingStatus(
        text: remaining != null
            ? 'Retrying in ${remaining}s (attempt ${_attempt + 1} of $maxAttempts)...'
            : (_stillWorking ? 'Still working...' : 'Loading...'),
        currentAttempt: _attempt,
        maxAttempts: maxAttempts,
      );
    }
    return _LoadErrorCard(
      error: _error!.message,
      showingEarlierData: _outdated,
      onRetry: _load,
    );
  }

  Widget _buildEmptyState() {
    if (_lastUpdated == null && _error != null) {
      return const _EmptyState(
        icon: Icons.inbox_outlined,
        title: 'No data yet',
        subtitle: 'Try again or pull down to load the posts.',
      );
    }
    if (_allItems.isEmpty) {
      return const _EmptyState(
        icon: Icons.article_outlined,
        title: 'No items',
        subtitle: 'The server returned no posts.',
      );
    }
    return _EmptyState(
      icon: Icons.search_off,
      title: 'No search results',
      subtitle: 'No matches for “${_query.trim()}” in ${_searchField.label}.',
    );
  }
}

class _PaginationBar extends StatelessWidget {
  final int page; // zero-based
  final int totalPages;
  final int totalItems;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;

  const _PaginationBar({
    required this.page,
    required this.totalPages,
    required this.totalItems,
    required this.onPrevious,
    required this.onNext,
  });

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            IconButton.filledTonal(
              tooltip: 'Previous page',
              onPressed: onPrevious,
              icon: const Icon(Icons.chevron_left),
            ),
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Page ${page + 1} of $totalPages',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                Text(
                  '$totalItems items',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
            IconButton.filledTonal(
              tooltip: 'Next page',
              onPressed: onNext,
              icon: const Icon(Icons.chevron_right),
            ),
          ],
        ),
      ),
    );
  }
}
