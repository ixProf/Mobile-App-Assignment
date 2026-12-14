import 'package:flutter/material.dart';

import '../models/item.dart';

class ItemTile extends StatelessWidget {
  const ItemTile({
    super.key,
    required this.item,
    required this.imageUrl,
    required this.likes,
    required this.onLike,
  });

  final Item item;
  final Uri imageUrl;
  final int likes;
  final VoidCallback? onLike;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      elevation: 0,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: ColoredBox(
                color: theme.colorScheme.surfaceContainerHighest,
                child: Image.network(
                  imageUrl.toString(),
                  width: 64,
                  height: 64,
                  fit: BoxFit.cover,
                  semanticLabel: 'Photo for ${item.title}',
                  errorBuilder: (context, error, stack) =>
                      const SizedBox.square(
                        dimension: 64,
                        child: Icon(
                          Icons.broken_image_outlined,
                          semanticLabel: 'Photo unavailable',
                        ),
                      ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(item.title, style: theme.textTheme.titleMedium),
                  Text(item.category, style: theme.textTheme.labelMedium),
                  if (item.description case final description?)
                    Text(
                      description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            TextButton.icon(
              onPressed: onLike,
              icon: const Icon(Icons.favorite_border, size: 18),
              label: Text('Like $likes'),
            ),
          ],
        ),
      ),
    );
  }
}
