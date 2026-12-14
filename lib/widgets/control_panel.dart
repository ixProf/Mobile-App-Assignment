import 'package:flutter/material.dart';

import '../models/run_options.dart';

class ControlPanel extends StatelessWidget {
  const ControlPanel({
    super.key,
    required this.baseUrl,
    required this.options,
    required this.busy,
    required this.hasStats,
    required this.onBaseUrlChanged,
    required this.onPresetChanged,
    required this.onOptimizationChanged,
    required this.onReset,
    required this.onLoad,
    required this.onRefresh,
    required this.onSave,
  });

  final TextEditingController baseUrl;
  final RunOptions options;
  final bool busy;
  final bool hasStats;
  final ValueChanged<String> onBaseUrlChanged;
  final ValueChanged<Preset> onPresetChanged;
  final void Function(Optimization, bool) onOptimizationChanged;
  final VoidCallback onReset;
  final VoidCallback onLoad;
  final VoidCallback onRefresh;
  final VoidCallback onSave;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 0,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: baseUrl,
              enabled: !busy,
              keyboardType: TextInputType.url,
              autocorrect: false,
              onChanged: onBaseUrlChanged,
              decoration: const InputDecoration(
                labelText: 'Base URL',
                helperText: 'On a real phone, use your PC’s LAN IP.',
                helperMaxLines: 2,
              ),
            ),
            const SizedBox(height: 14),
            SegmentedButton<Preset>(
              showSelectedIcon: false,
              segments: [
                for (final preset in Preset.values)
                  ButtonSegment(
                    value: preset,
                    label: Text(preset.label),
                    enabled:
                        preset != Preset.custom ||
                        options.preset == Preset.custom,
                  ),
              ],
              selected: {options.preset},
              onSelectionChanged: busy
                  ? null
                  : (value) => onPresetChanged(value.single),
            ),
            const SizedBox(height: 8),
            LayoutBuilder(
              builder: (context, constraints) {
                final columns = constraints.maxWidth >= 540 ? 2 : 1;
                return Wrap(
                  children: [
                    for (final feature in Optimization.values)
                      SizedBox(
                        width: constraints.maxWidth / columns,
                        child: SwitchListTile(
                          contentPadding: const EdgeInsets.only(right: 8),
                          dense: true,
                          title: Text(feature.label),
                          subtitle: feature == Optimization.gzip
                              ? const Text('Compresses the items JSON')
                              : null,
                          value: options.enabled(feature),
                          onChanged: busy
                              ? null
                              : (value) =>
                                    onOptimizationChanged(feature, value),
                        ),
                      ),
                  ],
                );
              },
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton(
                  onPressed: busy ? null : onReset,
                  child: const Text('Reset'),
                ),
                FilledButton(
                  onPressed: busy ? null : onLoad,
                  child: const Text('Load items'),
                ),
                OutlinedButton(
                  onPressed: busy ? null : onRefresh,
                  child: const Text('Refresh stats'),
                ),
                TextButton(
                  onPressed: busy || !hasStats ? null : onSave,
                  child: const Text('Save run'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            const Text('Press Reset before measuring a new configuration.'),
          ],
        ),
      ),
    );
  }
}
