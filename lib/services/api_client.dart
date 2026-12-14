import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/item.dart';
import '../models/run_options.dart';
import '../models/stats.dart';

class ApiException implements Exception {
  const ApiException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

class ApiClient {
  ApiClient({http.Client? client}) : _client = client ?? http.Client();

  static const _timeout = Duration(seconds: 10);
  static const _auditNeeded = ApiException(
    'This combination needs the audited PerfServer with a limit of 100 and the gzip=on/off parameter.',
  );

  final http.Client _client;

  static Uri _endpoint(
    Uri base,
    List<String> path, [
    Map<String, String>? query,
  ]) => base.replace(
    pathSegments: [
      ...base.pathSegments.where((part) => part.isNotEmpty),
      ...path,
    ],
    queryParameters: query,
  );

  static Uri itemsUrl(Uri base, RunOptions options, {int offset = 0}) {
    final fields = options.enabled(Optimization.fields);
    final paginate = options.enabled(Optimization.pagination);
    final gzip = options.enabled(Optimization.gzip);
    if (!fields && !paginate && !gzip) {
      return _endpoint(base, ['items'], {'mode': 'naive'});
    }
    return _endpoint(
      base,
      ['items'],
      {
        'offset': '$offset',
        'limit': paginate ? '10' : '100',
        'fields': fields
            ? 'id,title,category'
            : 'id,title,category,description',
        'gzip': gzip ? 'on' : 'off',
      },
    );
  }

  static Uri imageUrl(Uri base, int id, RunOptions options) => _endpoint(
    base,
    ['images', '$id'],
    {'size': options.enabled(Optimization.thumbnails) ? '64' : '400'},
  );

  static Uri likesUrl(Uri base, {required bool batch}) =>
      _endpoint(base, ['likes', if (batch) 'batch']);

  Future<ItemsPage> fetchItems(
    Uri base,
    RunOptions options, {
    int offset = 0,
  }) async {
    final uri = itemsUrl(base, options, offset: offset);
    final expectsAll = uri.queryParameters['limit'] == '100';
    try {
      final page = await _read('GET', uri, ItemsPage.fromJson);
      if (expectsAll && (page.hasMore || page.items.length < page.total)) {
        throw _auditNeeded;
      }
      return page;
    } on ApiException catch (error) {
      if (expectsAll && error.statusCode == 400) throw _auditNeeded;
      rethrow;
    }
  }

  Future<Stats> fetchStats(Uri base) =>
      _read('GET', _endpoint(base, ['stats']), Stats.fromJson);

  Future<void> reset(Uri base) async {
    await _send('POST', _endpoint(base, ['reset']));
  }

  Future<void> sendLike(Uri base, int id) async {
    await _send('POST', likesUrl(base, batch: false), {'itemId': id});
  }

  Future<void> sendLikes(Uri base, List<int> ids) async {
    await _send('POST', likesUrl(base, batch: true), {'itemIds': ids});
  }

  Future<T> _read<T>(
    String method,
    Uri uri,
    T Function(Map<String, dynamic>) decode,
  ) async {
    final response = await _send(method, uri);
    try {
      final data = jsonDecode(utf8.decode(response.bodyBytes));
      if (data is! Map<String, dynamic>) {
        throw const FormatException('Expected an object.');
      }
      return decode(data);
    } on FormatException {
      throw ApiException('PerfServer returned invalid data for ${uri.path}.');
    }
  }

  Future<http.Response> _send(
    String method,
    Uri uri, [
    Map<String, Object>? body,
  ]) async {
    final abort = Completer<void>();
    final request = http.AbortableRequest(
      method,
      uri,
      abortTrigger: abort.future,
    );
    if (body != null) {
      request.headers['Content-Type'] = 'application/json';
      request.body = jsonEncode(body);
    }

    try {
      final response = await _client
          .send(request)
          .then(http.Response.fromStream)
          .timeout(
            _timeout,
            onTimeout: () {
              abort.complete();
              throw const ApiException(
                'The request timed out after 10 seconds. Check the server and base URL.',
              );
            },
          );
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw ApiException(
          'PerfServer returned HTTP ${response.statusCode} for ${uri.path}.',
          statusCode: response.statusCode,
        );
      }
      return response;
    } on http.ClientException {
      throw ApiException(
        'Could not reach ${uri.origin}. Check the base URL and that PerfServer is running.',
      );
    }
  }

  void close() => _client.close();
}
