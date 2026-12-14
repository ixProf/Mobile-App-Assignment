import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:week12_performance/models/run_options.dart';
import 'package:week12_performance/screens/home_screen.dart';
import 'package:week12_performance/services/api_client.dart';
import 'package:week12_performance/services/lab_session.dart';
import 'package:week12_performance/services/likes_batcher.dart';

final _base = Uri.parse('http://127.0.0.1:5080');

http.Response _page(List<int> ids, {required int total, required bool more}) =>
    http.Response(
      jsonEncode({
        'total': total,
        'hasMore': more,
        'items': [
          for (final id in ids)
            {'id': id, 'title': 'Item $id', 'category': 'Tech'},
        ],
      }),
      200,
    );

http.Response _stats(int pages) => http.Response(
  jsonEncode({
    'requests': pages,
    'totalKB': pages * 2.5,
    'imageKB': 0,
    'likesReceived': 0,
  }),
  200,
);

void main() {
  test('item URLs keep field selection, pagination and gzip independent', () {
    for (var mask = 0; mask < 8; mask++) {
      final fields = (mask & 1) != 0;
      final paginated = (mask & 2) != 0;
      final gzip = (mask & 4) != 0;
      final options = RunOptions([
        if (fields) Optimization.fields,
        if (paginated) Optimization.pagination,
        if (gzip) Optimization.gzip,
        Optimization.thumbnails,
        Optimization.batchLikes,
      ]);
      final query = ApiClient.itemsUrl(
        _base,
        options,
        offset: paginated ? 10 : 0,
      ).queryParameters;
      expect(
        query,
        mask == 0
            ? {'mode': 'naive'}
            : {
                'offset': paginated ? '10' : '0',
                'limit': paginated ? '10' : '100',
                'fields': fields
                    ? 'id,title,category'
                    : 'id,title,category,description',
                'gzip': gzip ? 'on' : 'off',
              },
      );
      expect(
        ApiClient.imageUrl(_base, 1, options).queryParameters['size'],
        '64',
      );
    }
  });

  test('reports legacy servers that reject or silently clamp 100', () async {
    final options = RunOptions([Optimization.fields]);
    for (final response in [
      http.Response('', 400),
      _page([1], total: 60, more: true),
    ]) {
      final api = ApiClient(client: MockClient((_) async => response));
      await expectLater(
        api.fetchItems(_base, options),
        throwsA(
          isA<ApiException>().having(
            (error) => error.message,
            'message',
            contains('gzip=on/off'),
          ),
        ),
      );
      api.close();
    }
  });

  test(
    'pagination skips duplicate items and guards concurrent page requests',
    () async {
      final next = Completer<http.Response>();
      final requests = <Uri>[];
      final session = LabSession(
        baseUrl: _base.toString(),
        onError: fail,
        api: ApiClient(
          client: MockClient((request) async {
            if (request.url.path == "/stats") return _stats(requests.length);
            requests.add(request.url);
            if (request.url.queryParameters['offset'] == '10') {
              return next.future;
            }
            return _page(
              List.generate(10, (index) => index + 1),
              total: 11,
              more: true,
            );
          }),
        ),
      );
      addTearDown(session.dispose);
      session.setOptimization(Optimization.pagination, true);
      await session.loadItems();
      final pending = session.loadNextPage();
      await session.loadNextPage();
      next.complete(_page([10, 11], total: 11, more: false));
      await pending;
      await session.loadNextPage();
      expect(requests.map((uri) => uri.queryParameters['offset']), ['0', '10']);
      expect(
        session.items.map((item) => item.id),
        List.generate(11, (index) => index + 1),
      );
    },
  );

  testWidgets('scrolling loads the next page and shows the footer spinner', (
    tester,
  ) async {
    final offsets = <int>[];
    final secondPage = Completer<http.Response>();
    final api = ApiClient(
      client: MockClient((request) async {
        if (request.url.path == "/stats") return _stats(offsets.length);
        final offset = int.parse(request.url.queryParameters['offset']!);
        offsets.add(offset);
        if (offset == 10) return secondPage.future;
        return _page(
          List.generate(10, (index) => offset + index + 1),
          total: 20,
          more: offset == 0,
        );
      }),
    );

    await tester.pumpWidget(MaterialApp(home: HomeScreen(api: api)));
    await tester.tap(find.text('Optimized'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Load items'));
    await tester.pumpAndSettle();
    expect(offsets, [0]);
    expect(find.text('10 of 20 items loaded'), findsOneWidget);
    expect(find.text('2.50'), findsOneWidget);

    final scrollable = find
        .descendant(
          of: find.byType(ListView),
          matching: find.byType(Scrollable),
        )
        .first;
    final position = tester.state<ScrollableState>(scrollable).position;
    for (var step = 0; step < 20 && offsets.length < 2; step++) {
      position.jumpTo(
        (position.pixels + 100).clamp(0, position.maxScrollExtent),
      );
      await tester.pump();
    }
    await tester.pump();
    expect(offsets, [0, 10]);
    expect(find.bySemanticsLabel('Loading next page'), findsOneWidget);
    secondPage.complete(
      _page(List.generate(10, (index) => 11 + index), total: 20, more: false),
    );
    await tester.pumpAndSettle();
    expect(offsets, [0, 10]);
    expect(find.text('20 of 20 items loaded'), findsOneWidget);
    expect(find.text('5.00'), findsOneWidget);

    position.jumpTo(position.maxScrollExtent);
    await tester.pumpAndSettle();
    expect(offsets, [0, 10]);
  });

  testWidgets('pagination fills a viewport that has no room to scroll', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1200, 1800);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final offsets = <int>[];
    final api = ApiClient(
      client: MockClient((request) async {
        if (request.url.path == "/stats") return _stats(offsets.length);
        final offset = int.parse(request.url.queryParameters['offset']!);
        offsets.add(offset);
        return _page(
          List.generate(10, (index) => offset + index + 1),
          total: 20,
          more: offset == 0,
        );
      }),
    );

    await tester.pumpWidget(MaterialApp(home: HomeScreen(api: api)));
    await tester.tap(find.text('Optimized'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Load items'));
    await tester.pumpAndSettle();
    expect(offsets, [0, 10]);
    expect(find.text('20 of 20 items loaded'), findsOneWidget);
  });

  testWidgets(
    'likes flush on five taps, five seconds, and close; reset drops queued likes',
    (tester) async {
      final posts = <List<Object?>>[];
      final api = ApiClient(
        client: MockClient((request) async {
          posts.add([request.url.path, jsonDecode(request.body)]);
          return http.Response('{}', 200);
        }),
      );
      final batcher = LikesBatcher(api);
      final five = [
        for (var id = 1; id <= 5; id++) batcher.add(_base, id, batch: true),
      ];
      await tester.pump();
      await Future.wait(five);
      expect(posts.single, [
        '/likes/batch',
        {
          'itemIds': [1, 2, 3, 4, 5],
        },
      ]);

      final sixth = batcher.add(_base, 6, batch: true);
      await tester.pump(const Duration(seconds: 4));
      final seventh = batcher.add(_base, 7, batch: true);
      expect(batcher.pendingCount, 2);
      expect(posts, hasLength(1));
      await tester.pump(const Duration(seconds: 1));
      await Future.wait([sixth, seventh]);
      expect(posts.last, [
        '/likes/batch',
        {
          'itemIds': [6, 7],
        },
      ]);

      final dropped = batcher.add(_base, 8, batch: true);
      batcher.dropPending();
      await tester.pump(const Duration(seconds: 6));
      await dropped;
      expect(posts, hasLength(2));
      expect(batcher.pendingCount, 0);

      final single = batcher.add(_base, 9, batch: false);
      await tester.pump();
      await single;
      expect(posts.last, [
        '/likes',
        {'itemId': 9},
      ]);

      final closingLike = batcher.add(_base, 10, batch: true);
      final closed = batcher.close();
      await tester.pump();
      await Future.wait([closingLike, closed]);
      expect(posts.last, [
        '/likes/batch',
        {
          'itemIds': [10],
        },
      ]);
      api.close();
    },
  );
}
