import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'API Items',
      theme: ThemeData(colorSchemeSeed: Colors.indigo, useMaterial3: true),
      home: const ItemsPage(),
    );
  }
}

// ===========================================================================
// Task 1 part: model + search
// ===========================================================================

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

// ===========================================================================
// Task 2 part: simulated server + error handling
// ===========================================================================

enum ServerMode { normal, slow, flaky, hangs }

class ServerResponse {
  final int statusCode;
  final String body;
  const ServerResponse(this.statusCode, this.body);
}

/// Simulated server. It serves the same assets/posts.json as before,
/// but can behave badly: slow, flaky (503 twice, then OK) or hanging.
class FakeServer {
  int _flakyCalls = 0;
  void reset() => _flakyCalls = 0;

  Future<ServerResponse> get(ServerMode mode) async {
    switch (mode) {
      case ServerMode.normal:
        return _ok();
      case ServerMode.slow:
        await Future.delayed(const Duration(seconds: 2));
        return _ok();
      case ServerMode.flaky:
        _flakyCalls++;
        if (_flakyCalls <= 2) {
          return const ServerResponse(503, 'Service Unavailable');
        }
        return _ok();
      case ServerMode.hangs:
        await Future.delayed(const Duration(seconds: 60)); // never in time
        return _ok();
    }
  }

  Future<ServerResponse> _ok() async =>
      ServerResponse(200, await rootBundle.loadString('assets/posts.json'));
}

class NetError implements Exception {
  final String message;
  final bool offline;
  NetError(this.message, {this.offline = false});
}

/// Technical cause -> human message.
NetError mapError(Object e) {
  if (e is NetError) return e;
  if (e is TimeoutException) return NetError('The server is taking too long.');
  if (e is SocketException) return NetError("Can't reach the server.");
  return NetError('Something went wrong. Please try again.');
}

// ===========================================================================
// UI
// ===========================================================================

class ItemsPage extends StatefulWidget {
  const ItemsPage({super.key});

  @override
  State<ItemsPage> createState() => _ItemsPageState();
}

class _ItemsPageState extends State<ItemsPage> {
  static const int pageSize = 5;
  static const int maxAttempts = 3;
  static const Duration requestTimeout = Duration(seconds: 5);

  // search + pagination
  final TextEditingController searchController = TextEditingController();
  final ScrollController scrollController = ScrollController();
  String query = '';
  SearchField searchField = SearchField.all;
  int currentPage = 0; // zero-based

  // network state
  final FakeServer _server = FakeServer();
  ServerMode _mode = ServerMode.normal;
  List<Item> _allItems = []; // kept on screen even after a failure
  bool _loading = false;
  bool _stillWorking = false;
  bool _offline = false;
  bool _errorWasOffline = false;
  String? _status; // "Retrying in 2s (attempt 3 of 3)..."
  String? _error;

  Timer? _slowTimer;
  StreamSubscription<List<ConnectivityResult>>? _connSub;

  @override
  void initState() {
    super.initState();
    Connectivity().checkConnectivity().then(_updateConnectivity);
    _connSub = Connectivity().onConnectivityChanged.listen((r) {
      final wasOffline = _offline;
      _updateConnectivity(r);
      // Network came back -> retry by itself
      if (wasOffline && !_offline && _errorWasOffline && !_loading) {
        _load();
      }
    });
    _load();
  }

  @override
  void dispose() {
    searchController.dispose();
    scrollController.dispose();
    _slowTimer?.cancel();
    _connSub?.cancel();
    super.dispose();
  }

  bool _isNone(List<ConnectivityResult> r) =>
      r.isEmpty || r.every((c) => c == ConnectivityResult.none);

  void _updateConnectivity(List<ConnectivityResult> r) {
    if (mounted) setState(() => _offline = _isNone(r));
  }

  Future<bool> _isOffline() async =>
      _isNone(await Connectivity().checkConnectivity());

  /// connectivity check -> timeout -> retry with exponential backoff.
  Future<List<Item>> _fetchWithRetry() async {
    NetError last = NetError('Unknown error');

    for (var attempt = 1; attempt <= maxAttempts; attempt++) {
      // 1) 'none' is a reliable offline signal
      if (await _isOffline()) {
        throw NetError(
          "You're offline. Turn off airplane mode and try again.",
          offline: true,
        );
      }

      try {
        // 2) request with a timeout
        final res = await _server.get(_mode).timeout(requestTimeout);

        if (res.statusCode >= 200 && res.statusCode < 300) {
          final List<dynamic> data = jsonDecode(res.body) as List<dynamic>;
          return data
              .map((e) => Item.fromJson(e as Map<String, dynamic>))
              .toList();
        }
        if (res.statusCode == 401) {
          throw NetError('Please log in again.'); // do not retry
        }
        if (res.statusCode >= 400 && res.statusCode < 500) {
          throw NetError('The request was rejected.'); // do not retry
        }
        last = NetError('The server had a problem. Try again later.');
      } on NetError {
        rethrow; // 4xx -> stop immediately
      } on FormatException {
        throw NetError('The data was not in the expected format.');
      } catch (e) {
        last = mapError(e); // timeout / socket -> retryable
      }

      if (attempt == maxAttempts) break; // give up

      // 3) exponential backoff: 1s, 2s, 4s ...
      final wait = 1 << (attempt - 1);
      if (mounted) {
        setState(() => _status =
        'Retrying in ${wait}s (attempt ${attempt + 1} of $maxAttempts)...');
      }
      await Future.delayed(Duration(seconds: wait));
    }
    throw last;
  }

  Future<void> _load() async {
    if (_loading) return;
    _server.reset();
    setState(() {
      _loading = true;
      _stillWorking = false;
      _error = null;
      _status = null;
    });

    // After a few seconds say it is slow, not dead
    _slowTimer?.cancel();
    _slowTimer = Timer(const Duration(seconds: 3), () {
      if (mounted && _loading) setState(() => _stillWorking = true);
    });

    try {
      final items = await _fetchWithRetry();
      if (!mounted) return;
      setState(() {
        _allItems = items;
        _errorWasOffline = false;
        currentPage = 0;
      });
    } catch (e) {
      final err = mapError(e);
      if (!mounted) return;
      setState(() {
        _error = err.message;
        _errorWasOffline = err.offline;
      });
    } finally {
      _slowTimer?.cancel();
      if (mounted) {
        setState(() {
          _loading = false;
          _stillWorking = false;
          _status = null;
        });
      }
    }
  }

  void goToPage(int page) {
    setState(() => currentPage = page);
    if (scrollController.hasClients) {
      scrollController.jumpTo(0);
    }
  }

  String get hintText {
    switch (searchField) {
      case SearchField.userId:
        return 'Enter user id (1 - 10)';
      case SearchField.postId:
        return 'Enter exact post id (e.g. 15)';
      case SearchField.title:
        return 'Search in title';
      case SearchField.body:
        return 'Search in body';
      case SearchField.all:
        return 'Search in ids, title, and body';
    }
  }

  bool get isNumericField =>
      searchField == SearchField.userId || searchField == SearchField.postId;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Items from an API'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: _loading ? null : _load,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: Column(
        children: [
          // Offline banner
          if (_offline)
            Container(
              width: double.infinity,
              color: cs.errorContainer,
              padding: const EdgeInsets.all(10),
              child: Row(
                children: [
                  Icon(Icons.wifi_off, color: cs.onErrorContainer),
                  const SizedBox(width: 8),
                  Text(
                    "You're offline",
                    style: TextStyle(color: cs.onErrorContainer),
                  ),
                ],
              ),
            ),

          // Server mode (for testing the lab scenarios)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
            child: Row(
              children: [
                const Text('Server mode: '),
                const SizedBox(width: 8),
                DropdownButton<ServerMode>(
                  value: _mode,
                  onChanged: _loading
                      ? null
                      : (m) => setState(() => _mode = m!),
                  items: [
                    for (final m in ServerMode.values)
                      DropdownMenuItem(value: m, child: Text(m.name)),
                  ],
                ),
              ],
            ),
          ),

          // Search box
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
            child: SearchBar(
              controller: searchController,
              hintText: hintText,
              leading: const Icon(Icons.search),
              keyboardType:
              isNumericField ? TextInputType.number : TextInputType.text,
              trailing: [
                if (query.isNotEmpty)
                  IconButton(
                    tooltip: 'Clear',
                    icon: const Icon(Icons.close),
                    onPressed: () {
                      searchController.clear();
                      setState(() {
                        query = '';
                        currentPage = 0;
                      });
                    },
                  ),
              ],
              onChanged: (value) => setState(() {
                query = value;
                currentPage = 0;
              }),
            ),
          ),

          // Search-by chips
          SizedBox(
            height: 48,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              children: [
                for (final field in SearchField.values)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(field.label),
                      selected: searchField == field,
                      onSelected: (_) => setState(() {
                        searchField = field;
                        currentPage = 0;
                      }),
                    ),
                  ),
              ],
            ),
          ),

          // Loading / error feedback
          _buildFeedback(cs),

          // Results
          Expanded(child: _buildResults()),
        ],
      ),
    );
  }

  Widget _buildFeedback(ColorScheme cs) {
    if (_loading) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
        child: Row(
          children: [
            const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                _status ?? (_stillWorking ? 'Still working...' : 'Loading...'),
              ),
            ),
          ],
        ),
      );
    }

    if (_error != null) {
      return Card(
        color: cs.errorContainer,
        margin: const EdgeInsets.fromLTRB(12, 4, 12, 8),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Icon(Icons.error_outline, color: cs.onErrorContainer),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _error! +
                      (_allItems.isNotEmpty ? '\nShowing earlier data.' : ''),
                  style: TextStyle(color: cs.onErrorContainer),
                ),
              ),
              TextButton(onPressed: _load, child: const Text('Try again')),
            ],
          ),
        ),
      );
    }

    return const SizedBox.shrink();
  }

  Widget _buildResults() {
    if (_allItems.isEmpty) {
      // Nothing to show yet: the loading / error area above explains why.
      if (_loading || _error != null) return const SizedBox.shrink();
      return const Center(child: Text('No items found.'));
    }

    final filtered =
    _allItems.where((i) => i.matches(query, searchField)).toList();

    if (filtered.isEmpty) {
      return Center(
        child: Text(
          query.isEmpty
              ? 'No items found.'
              : 'No results for "$query" in ${searchField.label}.',
        ),
      );
    }

    final totalPages = (filtered.length / pageSize).ceil();
    final page = min(currentPage, totalPages - 1);
    final start = page * pageSize;
    final end = min(start + pageSize, filtered.length);
    final pageItems = filtered.sublist(start, end);

    return Column(
      children: [
        Expanded(
          child: ListView.builder(
            controller: scrollController,
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            itemCount: pageItems.length,
            itemBuilder: (context, index) {
              final item = pageItems[index];
              return Card(
                margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                child: ListTile(
                  leading: CircleAvatar(child: Text('${item.id}')),
                  title: Text(item.title),
                  subtitle: Text(
                    'User ${item.userId}\n${item.body}',
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              );
            },
          ),
        ),
        _PaginationBar(
          page: page,
          totalPages: totalPages,
          totalItems: filtered.length,
          onPrevious: page > 0 ? () => goToPage(page - 1) : null,
          onNext: page < totalPages - 1 ? () => goToPage(page + 1) : null,
        ),
      ],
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