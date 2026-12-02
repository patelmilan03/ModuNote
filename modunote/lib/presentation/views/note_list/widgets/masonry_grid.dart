import 'package:flutter/material.dart';

/// One tile of a [MasonryGrid]: the widget plus a rough height estimate used
/// to decide which column it goes into.
class MasonryItem {
  const MasonryItem({required this.estimate, required this.child});

  final double estimate;
  final Widget child;
}

/// Two-column masonry: each tile goes to the currently shorter column, using
/// the tiles' rough height estimates. Not lazy — fine for a personal list.
class MasonryGrid extends StatelessWidget {
  const MasonryGrid({super.key, required this.items});

  final List<MasonryItem> items;

  static const double _gap = 12;

  @override
  Widget build(BuildContext context) {
    final left = <Widget>[];
    final right = <Widget>[];
    var lh = 0.0, rh = 0.0;
    for (final item in items) {
      if (lh <= rh) {
        left.add(item.child);
        lh += item.estimate + _gap;
      } else {
        right.add(item.child);
        rh += item.estimate + _gap;
      }
    }

    Widget column(List<Widget> tiles) => Column(
          children: [
            for (final t in tiles) ...[
              t,
              const SizedBox(height: _gap),
            ],
          ],
        );

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: column(left)),
          const SizedBox(width: _gap),
          Expanded(child: column(right)),
        ],
      ),
    );
  }
}
