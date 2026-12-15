import 'package:our_money/domain/nutrition/shopping_list.dart';

/// The words of the shared shopping text, in the language of the app.
final class ShoppingShareStrings {
  /// Creates the strings.
  const new({
    required this.title,
    required this.noGroup,
    required this.readyMade,
    required this.footer,
    required this.line,
  });

  /// The first line, such as "🛒 Đi chợ: Tối T2 14/12 → Phụ T3 15/12".
  final String title;

  /// The heading of the foods without a group.
  final String noGroup;

  /// The heading of the ready-made foods, "Mua sẵn / ăn ngoài".
  final String readyMade;

  /// The last line, "— Gửi từ OurMoney".
  final String footer;

  /// The food and its quantity, "Cơm: 4,5 bát · 675 g".
  final String Function(ShoppingRow row) line;
}

/// The plain text of [list] to send in a chat (FR-76): the title, each group
/// with a line "☐ name: quantity" (☑ when bought), the ready-made foods with
/// "•", and the footer. Empty groups are left out. Pure: no network, no SDK.
String shoppingShareText({
  required ShoppingList list,
  required Set<String> boughtFoodIds,
  required ShoppingShareStrings strings,
}) {
  final blocks = <String>[strings.title];
  for (final section in list.sections) {
    if (section.rows.isEmpty) continue;
    final rows = [
      for (final row in section.rows)
        if (!boughtFoodIds.contains(row.foodId)) row,
      for (final row in section.rows)
        if (boughtFoodIds.contains(row.foodId)) row,
    ];
    final heading = section.group.isEmpty ? strings.noGroup : section.group;
    final lines = [
      for (final row in rows)
        if (boughtFoodIds.contains(row.foodId))
          '☑ ${strings.line(row)}'
        else
          '☐ ${strings.line(row)}',
    ];
    blocks.add([heading, ...lines].join('\n'));
  }
  if (list.readyMade.isNotEmpty) {
    blocks.add(
      [
        strings.readyMade,
        for (final row in list.readyMade) '• ${strings.line(row)}',
      ].join('\n'),
    );
  }
  blocks.add(strings.footer);
  return blocks.join('\n\n');
}
