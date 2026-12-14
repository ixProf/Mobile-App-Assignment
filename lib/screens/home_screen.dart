import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart'
    show RenderAbstractViewport, ScrollCacheExtent;
import 'package:flutter/services.dart';

import '../config/app_config.dart';
import '../models/run_options.dart';
import '../models/run_result.dart';
import '../services/api_client.dart';
import '../services/lab_session.dart';
import '../widgets/control_panel.dart';
import '../widgets/item_tile.dart';
import '../widgets/runs_table.dart';
import '../widgets/stats_card.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, this.api});

  final ApiClient? api;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _listScroll = ScrollController();
  final _itemsEnd = GlobalKey();
  late final TextEditingController _baseUrl;
  late final LabSession _session;

  @override
  void initState() {
    super.initState();
    _baseUrl = TextEditingController(text: AppConfig.defaultBaseUrl);
    _session = LabSession(
      baseUrl: _baseUrl.text,
      onError: _showMessage,
      api: widget.api,
    );
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..removeCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _copyRuns() async {
    try {
      await Clipboard.setData(
        ClipboardData(text: RunResult.markdownTable(_session.runs)),
      );
      _showMessage('Runs copied as a Markdown table.');
    } on PlatformException {
      _showMessage('Could not copy the table. Check clipboard access.');
    }
  }

  Future<void> _reset() => _session.reset(() {
    PaintingBinding.instance.imageCache
      ..clear()
      ..clearLiveImages();
  });

  Future<void> _loadItems() async {
    await _session.loadItems();
    await _fillViewport();
  }

  Future<void> _fillViewport() async {
    // A large viewport may fit a whole page and leave no room to scroll.
    while (mounted && _session.canLoadNext) {
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted ||
          !_listScroll.hasClients ||
          _listScroll.position.maxScrollExtent > 0 ||
          !_session.canLoadNext) {
        return;
      }
      final loaded = _session.items.length;
      await _session.loadNextPage();
      if (!mounted || _session.items.length == loaded) return;
    }
  }

  bool _onScroll(ScrollUpdateNotification notification) {
    if (notification.depth != 0 ||
        (notification.scrollDelta ?? 0) <= 0 ||
        !_session.canLoadNext) {
      return false;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_listScroll.hasClients || !_session.canLoadNext) return;
      final footer = _itemsEnd.currentContext?.findRenderObject();
      if (footer == null) return;
      final reveal = RenderAbstractViewport.of(
        footer,
      ).getOffsetToReveal(footer, 1);
      if (_listScroll.position.pixels >= reveal.offset - 80) {
        _session.loadNextPage();
      }
    });
    return false;
  }

  @override
  void dispose() {
    _listScroll.dispose();
    _baseUrl.dispose();
    _session.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Performance Lab')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 900),
            child: ListenableBuilder(
              listenable: _session,
              builder: (context, _) {
                final items = _session.items;
                return Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                      child: StatsCard(
                        stats: _session.stats,
                        pendingLikes: _session.pendingLikes,
                        loadedItems: items.length,
                        totalItems: _session.totalItems,
                        paginationEnabled: _session.options.enabled(
                          Optimization.pagination,
                        ),
                      ),
                    ),
                    SizedBox(
                      height: 3,
                      child: _session.busy || _session.sendingLikes
                          ? const LinearProgressIndicator()
                          : null,
                    ),
                    Expanded(
                      child: NotificationListener<ScrollUpdateNotification>(
                        onNotification: _onScroll,
                        child: ListView.builder(
                          controller: _listScroll,
                          scrollCacheExtent: const ScrollCacheExtent.pixels(0),
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                          itemCount: items.length + 2,
                          itemBuilder: (context, index) {
                            if (index == 0) {
                              return ControlPanel(
                                baseUrl: _baseUrl,
                                options: _session.options,
                                busy: _session.busy,
                                hasStats: _session.stats != null,
                                onBaseUrlChanged: _session.setBaseUrl,
                                onPresetChanged: _session.selectPreset,
                                onOptimizationChanged: _session.setOptimization,
                                onReset: _reset,
                                onLoad: _loadItems,
                                onRefresh: _session.refreshStats,
                                onSave: _session.saveRun,
                              );
                            }
                            if (index > items.length) {
                              return Column(
                                children: [
                                  SizedBox(
                                    key: _itemsEnd,
                                    height: _session.hasMore ? 40 : 0,
                                    child: _session.loadingNextPage
                                        ? const Center(
                                            child: SizedBox.square(
                                              dimension: 20,
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2,
                                                semanticsLabel:
                                                    'Loading next page',
                                              ),
                                            ),
                                          )
                                        : null,
                                  ),
                                  if (items.isEmpty && !_session.busy)
                                    const Padding(
                                      padding: EdgeInsets.all(20),
                                      child: Text('Load items to begin.'),
                                    ),
                                  RunsTable(
                                    runs: _session.runs,
                                    onCopy: _copyRuns,
                                  ),
                                ],
                              );
                            }
                            final item = items[index - 1];
                            return ItemTile(
                              key: ValueKey(item.id),
                              item: item,
                              imageUrl: _session.imageUrl(item.id),
                              likes: _session.likesFor(item.id),
                              onLike: _session.resetting
                                  ? null
                                  : () => _session.like(item.id),
                            );
                          },
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
