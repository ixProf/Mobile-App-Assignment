class Item {
  const Item({
    required this.id,
    required this.title,
    required this.category,
    this.description,
  });

  factory Item.fromJson(Map<String, dynamic> json) {
    final description = json['description'];
    if (json case {
      'id': final int id,
      'title': final String title,
      'category': final String category,
    }) {
      if (description == null || description is String) {
        return Item(
          id: id,
          title: title,
          category: category,
          description: description,
        );
      }
    }
    throw const FormatException('Invalid item.');
  }

  final int id;
  final String title;
  final String category;
  final String? description;
}

class ItemsPage {
  const ItemsPage({
    required this.total,
    required this.hasMore,
    required this.items,
  });

  factory ItemsPage.fromJson(Map<String, dynamic> json) {
    if (json case {
      'total': final int total,
      'hasMore': final bool more,
      'items': final List<dynamic> values,
    }) {
      final items = values
          .map((value) {
            if (value is! Map<String, dynamic>) {
              throw const FormatException('Invalid item.');
            }
            return Item.fromJson(value);
          })
          .toList(growable: false);
      return ItemsPage(total: total, hasMore: more, items: items);
    }
    throw const FormatException('Invalid items page.');
  }

  final int total;
  final bool hasMore;
  final List<Item> items;
}
