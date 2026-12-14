import 'package:flutter/material.dart';

import '../models/stats.dart';

class StatsCard extends StatelessWidget {
  const StatsCard({
    super.key,
    required this.stats,
    required this.pendingLikes,
    required this.loadedItems,
    required this.totalItems,
    required this.paginationEnabled,
  });

  final Stats? stats;
  final int pendingLikes;
  final int loadedItems;
  final int? totalItems;
  final bool paginationEnabled;

  @override
  Widget build(BuildContext context) {
    final values = {
      'Requests': stats?.requests.toString(),
      'Total KB': stats?.totalKB.toStringAsFixed(2),
      'Image KB': stats?.imageKB.toStringAsFixed(2),
      'Likes': stats?.likesReceived.toString(),
    };
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF113D35),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            children: [
              const Text(
                'Server traffic',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                'Pending likes: $pendingLikes',
                style: const TextStyle(color: Color(0xFFBFE3DA)),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              for (final value in values.entries)
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        value.key,
                        style: const TextStyle(
                          color: Color(0xFFBFE3DA),
                          fontSize: 12,
                        ),
                      ),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          value.value ?? '—',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          if (totalItems case final total?) ...[
            const SizedBox(height: 8),
            Text(
              '$loadedItems of $total items loaded',
              style: const TextStyle(color: Color(0xFFBFE3DA)),
            ),
            Text(
              paginationEnabled
                  ? 'Pagination on: up to 10 items per page. Scroll down to load the next page.'
                  : 'Pagination off: all items load in one request.',
              style: const TextStyle(color: Color(0xFFBFE3DA)),
            ),
            const Text(
              'Readings update after each load. Refresh stats after images and likes finish.',
              style: TextStyle(color: Color(0xFFBFE3DA)),
            ),
          ],
        ],
      ),
    );
  }
}
