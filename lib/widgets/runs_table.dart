import 'package:flutter/material.dart';

import '../models/run_result.dart';

class RunsTable extends StatelessWidget {
  const RunsTable({super.key, required this.runs, required this.onCopy});

  final List<RunResult> runs;
  final VoidCallback onCopy;

  @override
  Widget build(BuildContext context) {
    if (runs.isEmpty) return const SizedBox.shrink();
    return Card(
      margin: const EdgeInsets.only(top: 8),
      elevation: 0,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  'Saved runs',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                TextButton.icon(
                  onPressed: onCopy,
                  icon: const Icon(Icons.copy),
                  label: const Text('Copy as table'),
                ),
              ],
            ),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                columnSpacing: 16,
                horizontalMargin: 8,
                columns: [
                  for (final label in RunResult.columns)
                    DataColumn(label: Text(label), numeric: label != 'Run'),
                ],
                rows: [
                  for (final run in runs)
                    DataRow(
                      cells: [
                        for (final cell in run.cells) DataCell(Text(cell)),
                      ],
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
