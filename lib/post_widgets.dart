part of 'main.dart';

const _postCardShape = RoundedRectangleBorder(
  borderRadius: BorderRadius.all(Radius.circular(20)),
);

String _clockTime(DateTime time, {bool showSeconds = false}) {
  String twoDigits(int value) => value.toString().padLeft(2, '0');
  final hoursAndMinutes = '${twoDigits(time.hour)}:${twoDigits(time.minute)}';
  return showSeconds
      ? '$hoursAndMinutes:${twoDigits(time.second)}'
      : hoursAndMinutes;
}

class _PostEntry extends StatelessWidget {
  const _PostEntry({
    super.key,
    required this.item,
    required this.index,
    required this.query,
    required this.searchField,
  });

  final Item item;
  final int index;
  final String query;
  final SearchField searchField;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final titleQuery = switch (searchField) {
      SearchField.all || SearchField.title => query,
      _ => '',
    };
    final bodyQuery = switch (searchField) {
      SearchField.all || SearchField.body => query,
      _ => '',
    };
    final delay = index * 42;
    final duration = 300 + delay;
    final card = Card(
      elevation: 0,
      color: theme.colorScheme.surfaceContainerLow,
      shape: _postCardShape,
      clipBehavior: Clip.antiAlias,
      margin: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        onTap: () => Navigator.of(context).push<void>(
          MaterialPageRoute(
            builder: (context) => DetailPage(
              item: item,
              titleQuery: titleQuery,
              bodyQuery: bodyQuery,
            ),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _PostAvatar(item: item, radius: 21),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _HighlightedText(
                      item.title,
                      query: titleQuery,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                      maxLines: 2,
                    ),
                    const SizedBox(height: 5),
                    _HighlightedText(
                      item.body,
                      query: bodyQuery,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                      maxLines: 2,
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Icon(
                          Icons.person_outline,
                          size: 15,
                          color: theme.colorScheme.primary,
                        ),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            'User ${item.userId}',
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: theme.colorScheme.primary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                Icons.chevron_right,
                size: 20,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
    if (MediaQuery.disableAnimationsOf(context)) return card;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: duration),
      curve: Interval(delay / duration, 1, curve: Curves.easeOutCubic),
      child: card,
      builder: (context, progress, child) => Opacity(
        opacity: progress,
        child: Transform.translate(
          offset: Offset(0, 12 * (1 - progress)),
          child: child,
        ),
      ),
    );
  }
}

class DetailPage extends StatelessWidget {
  const DetailPage({
    super.key,
    required this.item,
    this.titleQuery = '',
    this.bodyQuery = '',
  });

  final Item item;
  final String titleQuery;
  final String bodyQuery;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Post details')),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
          children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 680),
                child: Card(
                  elevation: 0,
                  color: theme.colorScheme.surfaceContainerLow,
                  shape: _postCardShape,
                  margin: EdgeInsets.zero,
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _PostAvatar(item: item, radius: 34),
                        const SizedBox(height: 16),
                        Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          children: [
                            Chip(
                              avatar: const Icon(
                                Icons.person_outline,
                                size: 16,
                              ),
                              label: Text('User ${item.userId}'),
                            ),
                            Chip(
                              avatar: const Icon(
                                Icons.article_outlined,
                                size: 16,
                              ),
                              label: Text('Post ${item.id}'),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        SelectionArea(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _HighlightedText(
                                item.title,
                                query: titleQuery,
                                style: theme.textTheme.headlineSmall?.copyWith(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 16),
                              const Divider(height: 1),
                              const SizedBox(height: 16),
                              _HighlightedText(
                                item.body,
                                query: bodyQuery,
                                style: theme.textTheme.bodyLarge?.copyWith(
                                  height: 1.6,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PostAvatar extends StatelessWidget {
  const _PostAvatar({required this.item, required this.radius});

  final Item item;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final hue = ((item.userId * 47) % 360).toDouble();
    return Hero(
      tag: 'post-avatar-${item.id}',
      child: CircleAvatar(
        radius: radius,
        backgroundColor: HSLColor.fromAHSL(
          1,
          hue,
          0.55,
          dark ? 0.25 : 0.89,
        ).toColor(),
        foregroundColor: HSLColor.fromAHSL(
          1,
          hue,
          0.45,
          dark ? 0.90 : 0.24,
        ).toColor(),
        child: Text(
          '${item.id}',
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
    );
  }
}

class _HighlightedText extends StatelessWidget {
  const _HighlightedText(
    this.text, {
    required this.query,
    this.style,
    this.maxLines,
  });

  final String text;
  final String query;
  final TextStyle? style;
  final int? maxLines;

  @override
  Widget build(BuildContext context) {
    final overflow = maxLines == null ? null : TextOverflow.ellipsis;
    if (query.isEmpty) {
      return Text(text, style: style, maxLines: maxLines, overflow: overflow);
    }
    final colors = Theme.of(context).colorScheme;
    final highlight = TextStyle(
      color: colors.onTertiaryContainer,
      backgroundColor: colors.tertiaryContainer,
    );
    final spans = <TextSpan>[];
    var cursor = 0;
    for (final match in RegExp(
      RegExp.escape(query),
      caseSensitive: false,
    ).allMatches(text)) {
      if (match.start > cursor) {
        spans.add(TextSpan(text: text.substring(cursor, match.start)));
      }
      spans.add(
        TextSpan(
          text: text.substring(match.start, match.end),
          style: highlight,
        ),
      );
      cursor = match.end;
    }
    if (cursor < text.length) spans.add(TextSpan(text: text.substring(cursor)));
    return Text.rich(
      TextSpan(children: spans),
      style: style,
      maxLines: maxLines,
      overflow: overflow,
    );
  }
}

class _SkeletonCards extends StatefulWidget {
  const _SkeletonCards({required this.count});

  final int count;

  @override
  State<_SkeletonCards> createState() => _SkeletonCardsState();
}

class _SkeletonCardsState extends State<_SkeletonCards>
    with SingleTickerProviderStateMixin {
  late final _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 780),
    lowerBound: 0.48,
    upperBound: 0.95,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _pulse.stop();
      _pulse.value = _pulse.upperBound;
    } else if (!_pulse.isAnimating) {
      _pulse.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return ExcludeSemantics(
      child: FadeTransition(
        opacity: _pulse,
        child: Column(
          children: List.generate(widget.count, (index) {
            return Card(
              elevation: 0,
              color: colors.surfaceContainerLow,
              shape: _postCardShape,
              margin: const EdgeInsets.only(bottom: 10),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CircleAvatar(
                      radius: 21,
                      backgroundColor: colors.surfaceContainerHighest,
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _SkeletonLine(fraction: 0.73, height: 15),
                          SizedBox(height: 10),
                          _SkeletonLine(fraction: 0.96),
                          SizedBox(height: 8),
                          _SkeletonLine(fraction: 0.84),
                          SizedBox(height: 12),
                          _SkeletonLine(fraction: 0.27),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          }),
        ),
      ),
    );
  }
}

class _SkeletonLine extends StatelessWidget {
  const _SkeletonLine({required this.fraction, this.height = 10});

  final double fraction;
  final double height;

  @override
  Widget build(BuildContext context) {
    return FractionallySizedBox(
      widthFactor: fraction,
      child: Container(
        height: height,
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(8),
        ),
      ),
    );
  }
}

class _OfflineBanner extends StatelessWidget {
  const _OfflineBanner();

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return MaterialBanner(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      backgroundColor: colors.errorContainer,
      leading: Icon(Icons.wifi_off, color: colors.onErrorContainer, size: 20),
      content: Text(
        "You're offline",
        style: TextStyle(
          color: colors.onErrorContainer,
          fontWeight: FontWeight.w600,
        ),
      ),
      actions: const [SizedBox.shrink()],
    );
  }
}

class _LoadingStatus extends StatelessWidget {
  const _LoadingStatus({
    required this.text,
    required this.currentAttempt,
    required this.maxAttempts,
  });

  final String text;
  final int currentAttempt;
  final int maxAttempts;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 4),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.secondaryContainer,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(
            children: [
              Icon(Icons.sync, size: 20, color: colors.onSecondaryContainer),
              const SizedBox(width: 10),
              Expanded(
                child: Semantics(
                  liveRegion: true,
                  child: Text(
                    text,
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: colors.onSecondaryContainer,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Semantics(
                label: '$currentAttempt of $maxAttempts attempts started',
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var attempt = 1; attempt <= maxAttempts; attempt++)
                      Padding(
                        padding: const EdgeInsets.only(left: 4),
                        child: Icon(
                          attempt <= currentAttempt
                              ? Icons.circle
                              : Icons.radio_button_unchecked,
                          size: 10,
                          color: colors.onSecondaryContainer,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LoadErrorCard extends StatelessWidget {
  const _LoadErrorCard({
    required this.error,
    required this.showingEarlierData,
    required this.onRetry,
  });

  final String error;
  final bool showingEarlierData;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Card(
      elevation: 0,
      color: colors.errorContainer,
      shape: _postCardShape,
      margin: const EdgeInsets.fromLTRB(16, 6, 16, 4),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 4, 6, 4),
        child: Row(
          children: [
            Icon(Icons.error_outline, size: 20, color: colors.onErrorContainer),
            const SizedBox(width: 8),
            Expanded(
              child: Semantics(
                liveRegion: true,
                child: Text(
                  showingEarlierData ? '$error\nShowing earlier data.' : error,
                  style: TextStyle(color: colors.onErrorContainer),
                ),
              ),
            ),
            TextButton(
              onPressed: onRetry,
              style: TextButton.styleFrom(
                foregroundColor: colors.onErrorContainer,
              ),
              child: const Text('Try again'),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircleAvatar(
              radius: 38,
              backgroundColor: theme.colorScheme.primaryContainer,
              foregroundColor: theme.colorScheme.onPrimaryContainer,
              child: Icon(icon, size: 36),
            ),
            const SizedBox(height: 16),
            Text(
              title,
              style: theme.textTheme.titleLarge,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 6),
            Text(
              subtitle,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

enum _NetworkEventKind {
  info(Icons.send_outlined),
  failure(Icons.error_outline),
  waiting(Icons.timer_outlined),
  success(Icons.check_circle_outline),
  offline(Icons.wifi_off);

  const _NetworkEventKind(this.icon);
  final IconData icon;

  Color color(ThemeData theme) => switch (this) {
    info => theme.colorScheme.primary,
    failure || offline => theme.colorScheme.error,
    waiting => theme.colorScheme.tertiary,
    success =>
      theme.brightness == Brightness.dark
          ? const Color(0xFF8FD8AE)
          : const Color(0xFF236742),
  };
}

class _NetworkEvent {
  const _NetworkEvent(this.time, this.message, this.kind);

  final DateTime time;
  final String message;
  final _NetworkEventKind kind;
}

class _NetworkLogSheet extends StatelessWidget {
  const _NetworkLogSheet({required this.events});

  final ValueListenable<List<_NetworkEvent>> events;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.58,
      child: SafeArea(
        top: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 12, 6),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Network log',
                      style: theme.textTheme.titleLarge,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close network log',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: ValueListenableBuilder<List<_NetworkEvent>>(
                valueListenable: events,
                builder: (context, entries, child) {
                  if (entries.isEmpty) {
                    return const Center(child: Text('No network events yet.'));
                  }
                  return ListView.separated(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    itemCount: entries.length,
                    separatorBuilder: (context, index) =>
                        const Divider(height: 1, indent: 68, endIndent: 16),
                    itemBuilder: (context, index) {
                      final event = entries[index];
                      final color = event.kind.color(theme);
                      return ListTile(
                        leading: Icon(event.kind.icon, color: color),
                        title: Text(event.message),
                        subtitle: Text(
                          _clockTime(event.time, showSeconds: true),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
