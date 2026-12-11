/// One icon of the category icon catalog (Story 4.9, UX-DR407).
///
/// The catalog is a constant map from key to [CategoryIconEntry], so a
/// release build keeps only these glyphs (tree-shaking). A key is stored in
/// the `icon` field of a category and never changes meaning; an app that does
/// not know a key shows the first letter of the category name.
///
/// The glyphs are Phosphor duotone icons. The Dart code of `phosphor_flutter`
/// 2.1.0 does not compile with Dart 3.14 (`IconData` is final), so the app
/// depends on the package only for its `PhosphorDuotone` font and builds each
/// glyph as a const `IconData` from the package's code points: a duotone
/// icon is two glyphs, the main strokes and the lighter layer below them.
library;

import 'package:flutter/widgets.dart';

const String _family = 'PhosphorDuotone';
const String _package = 'phosphor_flutter';

/// The two layers of one Phosphor duotone icon.
class DuotoneGlyph {
  /// Creates a glyph from its two layers.
  const new(this.primary, this.secondary);

  /// The main strokes.
  final IconData primary;

  /// The lighter layer, drawn under [primary].
  final IconData secondary;
}

/// One icon of the catalog.
class CategoryIconEntry {
  /// Creates an entry.
  const new(this.glyph, this.nameVi, this.nameEn);

  /// The duotone glyph.
  final DuotoneGlyph glyph;

  /// The name in Vietnamese, for the search and the screen reader.
  final String nameVi;

  /// The name in English, for the search and the screen reader.
  final String nameEn;
}

/// The groups of the picker, in order.
enum CategoryIconGroup {
  /// Ăn uống (food and drink).
  food,

  /// Đi lại (transport).
  transport,

  /// Nhà cửa (home).
  home,

  /// Mua sắm (shopping).
  shopping,

  /// Sức khoẻ (health).
  health,

  /// Giáo dục (education).
  education,

  /// Giải trí (entertainment).
  fun,

  /// Gia đình (family).
  family,

  /// Thu nhập (income).
  income,

  /// Khác (other).
  other,
}

/// The nine colour families of category icons (Story 4.21, DESIGN
/// `category-colors`). The [name] is the token name of the family.
enum CategoryIconFamily {
  /// Ăn uống.
  amber,

  /// Mua sắm, Gia đình.
  sand,

  /// Nhà cửa.
  teal,

  /// Đi lại.
  sky,

  /// Giáo dục.
  indigo,

  /// Giải trí.
  violet,

  /// Sức khoẻ, làm đẹp.
  pink,

  /// Thu nhập; income categories only.
  green,

  /// Khác, Chuyển khoản, no icon.
  slate,
}

/// The icons by key.
const Map<String, CategoryIconEntry> categoryIcons = {
  'fork-knife': CategoryIconEntry(
    DuotoneGlyph(
      IconData(0xe263, fontFamily: _family, fontPackage: _package),
      IconData(0xe262, fontFamily: _family, fontPackage: _package),
    ),
    'Ăn uống',
    'Dining',
  ),
  'bowl-food': CategoryIconEntry(
    DuotoneGlyph(
      IconData(0xeaa5, fontFamily: _family, fontPackage: _package),
      IconData(0xeaa4, fontFamily: _family, fontPackage: _package),
    ),
    'Bữa ăn',
    'Meal',
  ),
  'hamburger': CategoryIconEntry(
    DuotoneGlyph(
      IconData(0xe791, fontFamily: _family, fontPackage: _package),
      IconData(0xe790, fontFamily: _family, fontPackage: _package),
    ),
    'Đồ ăn nhanh',
    'Fast food',
  ),
  'pizza': CategoryIconEntry(
    DuotoneGlyph(
      IconData(0xe797, fontFamily: _family, fontPackage: _package),
      IconData(0xe796, fontFamily: _family, fontPackage: _package),
    ),
    'Pizza',
    'Pizza',
  ),
  'cooking-pot': CategoryIconEntry(
    DuotoneGlyph(
      IconData(0xe765, fontFamily: _family, fontPackage: _package),
      IconData(0xe764, fontFamily: _family, fontPackage: _package),
    ),
    'Nấu ăn',
    'Cooking',
  ),
  'coffee': CategoryIconEntry(
    DuotoneGlyph(
      IconData(0xe1c3, fontFamily: _family, fontPackage: _package),
      IconData(0xe1c2, fontFamily: _family, fontPackage: _package),
    ),
    'Cà phê',
    'Coffee',
  ),
  'beer-bottle': CategoryIconEntry(
    DuotoneGlyph(
      IconData(0xe7b1, fontFamily: _family, fontPackage: _package),
      IconData(0xe7b0, fontFamily: _family, fontPackage: _package),
    ),
    'Bia',
    'Beer',
  ),
  'wine': CategoryIconEntry(
    DuotoneGlyph(
      IconData(0xe6b3, fontFamily: _family, fontPackage: _package),
      IconData(0xe6b2, fontFamily: _family, fontPackage: _package),
    ),
    'Rượu',
    'Wine',
  ),
  'orange-slice': CategoryIconEntry(
    DuotoneGlyph(
      IconData(0xed37, fontFamily: _family, fontPackage: _package),
      IconData(0xed36, fontFamily: _family, fontPackage: _package),
    ),
    'Trái cây',
    'Fruit',
  ),
  'cake': CategoryIconEntry(
    DuotoneGlyph(
      IconData(0xe781, fontFamily: _family, fontPackage: _package),
      IconData(0xe780, fontFamily: _family, fontPackage: _package),
    ),
    'Bánh',
    'Cake',
  ),
  'ice-cream': CategoryIconEntry(
    DuotoneGlyph(
      IconData(0xe805, fontFamily: _family, fontPackage: _package),
      IconData(0xe804, fontFamily: _family, fontPackage: _package),
    ),
    'Kem',
    'Ice cream',
  ),
  'bus': CategoryIconEntry(
    DuotoneGlyph(
      IconData(0xe107, fontFamily: _family, fontPackage: _package),
      IconData(0xe106, fontFamily: _family, fontPackage: _package),
    ),
    'Xe buýt',
    'Bus',
  ),
  'car': CategoryIconEntry(
    DuotoneGlyph(
      IconData(0xe113, fontFamily: _family, fontPackage: _package),
      IconData(0xe112, fontFamily: _family, fontPackage: _package),
    ),
    'Ô tô',
    'Car',
  ),
  'taxi': CategoryIconEntry(
    DuotoneGlyph(
      IconData(0xe903, fontFamily: _family, fontPackage: _package),
      IconData(0xe902, fontFamily: _family, fontPackage: _package),
    ),
    'Taxi',
    'Taxi',
  ),
  'train': CategoryIconEntry(
    DuotoneGlyph(
      IconData(0xe497, fontFamily: _family, fontPackage: _package),
      IconData(0xe496, fontFamily: _family, fontPackage: _package),
    ),
    'Tàu',
    'Train',
  ),
  'bicycle': CategoryIconEntry(
    DuotoneGlyph(
      IconData(0xe0d7, fontFamily: _family, fontPackage: _package),
      IconData(0xe0d6, fontFamily: _family, fontPackage: _package),
    ),
    'Xe đạp',
    'Bicycle',
  ),
  'motorcycle': CategoryIconEntry(
    DuotoneGlyph(
      IconData(0xe80b, fontFamily: _family, fontPackage: _package),
      IconData(0xe80a, fontFamily: _family, fontPackage: _package),
    ),
    'Xe máy',
    'Motorbike',
  ),
  'airplane': CategoryIconEntry(
    DuotoneGlyph(
      IconData(0xe003, fontFamily: _family, fontPackage: _package),
      IconData(0xe002, fontFamily: _family, fontPackage: _package),
    ),
    'Máy bay',
    'Airplane',
  ),
  'gas-pump': CategoryIconEntry(
    DuotoneGlyph(
      IconData(0xe769, fontFamily: _family, fontPackage: _package),
      IconData(0xe768, fontFamily: _family, fontPackage: _package),
    ),
    'Xăng',
    'Fuel',
  ),
  'house': CategoryIconEntry(
    DuotoneGlyph(
      IconData(0xe2c3, fontFamily: _family, fontPackage: _package),
      IconData(0xe2c2, fontFamily: _family, fontPackage: _package),
    ),
    'Nhà',
    'House',
  ),
  'couch': CategoryIconEntry(
    DuotoneGlyph(
      IconData(0xe7f7, fontFamily: _family, fontPackage: _package),
      IconData(0xe7f6, fontFamily: _family, fontPackage: _package),
    ),
    'Nội thất',
    'Furniture',
  ),
  'bed': CategoryIconEntry(
    DuotoneGlyph(
      IconData(0xe0cd, fontFamily: _family, fontPackage: _package),
      IconData(0xe0cc, fontFamily: _family, fontPackage: _package),
    ),
    'Giường',
    'Bed',
  ),
  'lightbulb': CategoryIconEntry(
    DuotoneGlyph(
      IconData(0xe2dd, fontFamily: _family, fontPackage: _package),
      IconData(0xe2dc, fontFamily: _family, fontPackage: _package),
    ),
    'Điện',
    'Electricity',
  ),
  'drop': CategoryIconEntry(
    DuotoneGlyph(
      IconData(0xe211, fontFamily: _family, fontPackage: _package),
      IconData(0xe210, fontFamily: _family, fontPackage: _package),
    ),
    'Nước',
    'Water',
  ),
  'lightning': CategoryIconEntry(
    DuotoneGlyph(
      IconData(0xe2df, fontFamily: _family, fontPackage: _package),
      IconData(0xe2de, fontFamily: _family, fontPackage: _package),
    ),
    'Năng lượng',
    'Energy',
  ),
  'wifi-high': CategoryIconEntry(
    DuotoneGlyph(
      IconData(0xe4eb, fontFamily: _family, fontPackage: _package),
      IconData(0xe4ea, fontFamily: _family, fontPackage: _package),
    ),
    'Internet',
    'Internet',
  ),
  'wrench': CategoryIconEntry(
    DuotoneGlyph(
      IconData(0xe5d5, fontFamily: _family, fontPackage: _package),
      IconData(0xe5d4, fontFamily: _family, fontPackage: _package),
    ),
    'Sửa chữa',
    'Repairs',
  ),
  'hammer': CategoryIconEntry(
    DuotoneGlyph(
      IconData(0xe80f, fontFamily: _family, fontPackage: _package),
      IconData(0xe80e, fontFamily: _family, fontPackage: _package),
    ),
    'Xây dựng',
    'Building',
  ),
  'shopping-cart': CategoryIconEntry(
    DuotoneGlyph(
      IconData(0xe41f, fontFamily: _family, fontPackage: _package),
      IconData(0xe41e, fontFamily: _family, fontPackage: _package),
    ),
    'Đi chợ',
    'Groceries',
  ),
  'shopping-bag': CategoryIconEntry(
    DuotoneGlyph(
      IconData(0xe417, fontFamily: _family, fontPackage: _package),
      IconData(0xe416, fontFamily: _family, fontPackage: _package),
    ),
    'Mua sắm',
    'Shopping',
  ),
  't-shirt': CategoryIconEntry(
    DuotoneGlyph(
      IconData(0xe671, fontFamily: _family, fontPackage: _package),
      IconData(0xe670, fontFamily: _family, fontPackage: _package),
    ),
    'Quần áo',
    'Clothes',
  ),
  'sneaker': CategoryIconEntry(
    DuotoneGlyph(
      IconData(0xe80d, fontFamily: _family, fontPackage: _package),
      IconData(0xe80c, fontFamily: _family, fontPackage: _package),
    ),
    'Giày',
    'Shoes',
  ),
  'handbag': CategoryIconEntry(
    DuotoneGlyph(
      IconData(0xe29d, fontFamily: _family, fontPackage: _package),
      IconData(0xe29c, fontFamily: _family, fontPackage: _package),
    ),
    'Túi xách',
    'Handbag',
  ),
  'basket': CategoryIconEntry(
    DuotoneGlyph(
      IconData(0xe965, fontFamily: _family, fontPackage: _package),
      IconData(0xe964, fontFamily: _family, fontPackage: _package),
    ),
    'Giỏ hàng',
    'Basket',
  ),
  'sparkle': CategoryIconEntry(
    DuotoneGlyph(
      IconData(0xe6a3, fontFamily: _family, fontPackage: _package),
      IconData(0xe6a2, fontFamily: _family, fontPackage: _package),
    ),
    'Làm đẹp',
    'Beauty',
  ),
  'scissors': CategoryIconEntry(
    DuotoneGlyph(
      IconData(0xeae1, fontFamily: _family, fontPackage: _package),
      IconData(0xeae0, fontFamily: _family, fontPackage: _package),
    ),
    'Cắt tóc',
    'Haircut',
  ),
  'tag': CategoryIconEntry(
    DuotoneGlyph(
      IconData(0xe479, fontFamily: _family, fontPackage: _package),
      IconData(0xe478, fontFamily: _family, fontPackage: _package),
    ),
    'Giảm giá',
    'Sale',
  ),
  'heartbeat': CategoryIconEntry(
    DuotoneGlyph(
      IconData(0xe2ad, fontFamily: _family, fontPackage: _package),
      IconData(0xe2ac, fontFamily: _family, fontPackage: _package),
    ),
    'Sức khoẻ',
    'Health',
  ),
  'pill': CategoryIconEntry(
    DuotoneGlyph(
      IconData(0xe701, fontFamily: _family, fontPackage: _package),
      IconData(0xe700, fontFamily: _family, fontPackage: _package),
    ),
    'Thuốc',
    'Medicine',
  ),
  'first-aid': CategoryIconEntry(
    DuotoneGlyph(
      IconData(0xe56f, fontFamily: _family, fontPackage: _package),
      IconData(0xe56e, fontFamily: _family, fontPackage: _package),
    ),
    'Sơ cứu',
    'First aid',
  ),
  'stethoscope': CategoryIconEntry(
    DuotoneGlyph(
      IconData(0xe7eb, fontFamily: _family, fontPackage: _package),
      IconData(0xe7ea, fontFamily: _family, fontPackage: _package),
    ),
    'Khám bệnh',
    'Doctor',
  ),
  'tooth': CategoryIconEntry(
    DuotoneGlyph(
      IconData(0xe9cd, fontFamily: _family, fontPackage: _package),
      IconData(0xe9cc, fontFamily: _family, fontPackage: _package),
    ),
    'Răng',
    'Dental',
  ),
  'barbell': CategoryIconEntry(
    DuotoneGlyph(
      IconData(0xe0b7, fontFamily: _family, fontPackage: _package),
      IconData(0xe0b6, fontFamily: _family, fontPackage: _package),
    ),
    'Thể thao',
    'Fitness',
  ),
  'shield': CategoryIconEntry(
    DuotoneGlyph(
      IconData(0xe40d, fontFamily: _family, fontPackage: _package),
      IconData(0xe40a, fontFamily: _family, fontPackage: _package),
    ),
    'Bảo hiểm',
    'Insurance',
  ),
  'graduation-cap': CategoryIconEntry(
    DuotoneGlyph(
      IconData(0xe62d, fontFamily: _family, fontPackage: _package),
      IconData(0xe62c, fontFamily: _family, fontPackage: _package),
    ),
    'Giáo dục',
    'Education',
  ),
  'book-open': CategoryIconEntry(
    DuotoneGlyph(
      IconData(0xe0e7, fontFamily: _family, fontPackage: _package),
      IconData(0xe0e6, fontFamily: _family, fontPackage: _package),
    ),
    'Sách',
    'Books',
  ),
  'pencil': CategoryIconEntry(
    DuotoneGlyph(
      IconData(0xe3af, fontFamily: _family, fontPackage: _package),
      IconData(0xe3ae, fontFamily: _family, fontPackage: _package),
    ),
    'Học phí',
    'Tuition',
  ),
  'backpack': CategoryIconEntry(
    DuotoneGlyph(
      IconData(0xe923, fontFamily: _family, fontPackage: _package),
      IconData(0xe922, fontFamily: _family, fontPackage: _package),
    ),
    'Đồ dùng học tập',
    'School supplies',
  ),
  'game-controller': CategoryIconEntry(
    DuotoneGlyph(
      IconData(0xe26f, fontFamily: _family, fontPackage: _package),
      IconData(0xe26e, fontFamily: _family, fontPackage: _package),
    ),
    'Trò chơi',
    'Games',
  ),
  'film-slate': CategoryIconEntry(
    DuotoneGlyph(
      IconData(0xe8c3, fontFamily: _family, fontPackage: _package),
      IconData(0xe8c2, fontFamily: _family, fontPackage: _package),
    ),
    'Phim',
    'Movies',
  ),
  'popcorn': CategoryIconEntry(
    DuotoneGlyph(
      IconData(0xeb4f, fontFamily: _family, fontPackage: _package),
      IconData(0xeb4e, fontFamily: _family, fontPackage: _package),
    ),
    'Rạp chiếu phim',
    'Cinema',
  ),
  'music-notes': CategoryIconEntry(
    DuotoneGlyph(
      IconData(0xe341, fontFamily: _family, fontPackage: _package),
      IconData(0xe340, fontFamily: _family, fontPackage: _package),
    ),
    'Âm nhạc',
    'Music',
  ),
  'ticket': CategoryIconEntry(
    DuotoneGlyph(
      IconData(0xe491, fontFamily: _family, fontPackage: _package),
      IconData(0xe490, fontFamily: _family, fontPackage: _package),
    ),
    'Vé',
    'Tickets',
  ),
  'suitcase': CategoryIconEntry(
    DuotoneGlyph(
      IconData(0xe5af, fontFamily: _family, fontPackage: _package),
      IconData(0xe5ae, fontFamily: _family, fontPackage: _package),
    ),
    'Du lịch',
    'Travel',
  ),
  'umbrella': CategoryIconEntry(
    DuotoneGlyph(
      IconData(0xe685, fontFamily: _family, fontPackage: _package),
      IconData(0xe684, fontFamily: _family, fontPackage: _package),
    ),
    'Nghỉ dưỡng',
    'Holiday',
  ),
  'users-three': CategoryIconEntry(
    DuotoneGlyph(
      IconData(0xe68f, fontFamily: _family, fontPackage: _package),
      IconData(0xe68e, fontFamily: _family, fontPackage: _package),
    ),
    'Xã giao',
    'Social life',
  ),
  'baby': CategoryIconEntry(
    DuotoneGlyph(
      IconData(0xe775, fontFamily: _family, fontPackage: _package),
      IconData(0xe774, fontFamily: _family, fontPackage: _package),
    ),
    'Em bé',
    'Baby',
  ),
  'paw-print': CategoryIconEntry(
    DuotoneGlyph(
      IconData(0xe649, fontFamily: _family, fontPackage: _package),
      IconData(0xe648, fontFamily: _family, fontPackage: _package),
    ),
    'Thú cưng',
    'Pets',
  ),
  'dog': CategoryIconEntry(
    DuotoneGlyph(
      IconData(0xe74b, fontFamily: _family, fontPackage: _package),
      IconData(0xe74a, fontFamily: _family, fontPackage: _package),
    ),
    'Chó',
    'Dog',
  ),
  'cat': CategoryIconEntry(
    DuotoneGlyph(
      IconData(0xe749, fontFamily: _family, fontPackage: _package),
      IconData(0xe748, fontFamily: _family, fontPackage: _package),
    ),
    'Mèo',
    'Cat',
  ),
  'gift': CategoryIconEntry(
    DuotoneGlyph(
      IconData(0xe277, fontFamily: _family, fontPackage: _package),
      IconData(0xe276, fontFamily: _family, fontPackage: _package),
    ),
    'Quà tặng',
    'Gift',
  ),
  'flower': CategoryIconEntry(
    DuotoneGlyph(
      IconData(0xe75f, fontFamily: _family, fontPackage: _package),
      IconData(0xe75e, fontFamily: _family, fontPackage: _package),
    ),
    'Hoa',
    'Flowers',
  ),
  'confetti': CategoryIconEntry(
    DuotoneGlyph(
      IconData(0xe81b, fontFamily: _family, fontPackage: _package),
      IconData(0xe81a, fontFamily: _family, fontPackage: _package),
    ),
    'Tiệc',
    'Party',
  ),
  'hand-heart': CategoryIconEntry(
    DuotoneGlyph(
      IconData(0xe811, fontFamily: _family, fontPackage: _package),
      IconData(0xe810, fontFamily: _family, fontPackage: _package),
    ),
    'Từ thiện',
    'Charity',
  ),
  'money': CategoryIconEntry(
    DuotoneGlyph(
      IconData(0xe589, fontFamily: _family, fontPackage: _package),
      IconData(0xe588, fontFamily: _family, fontPackage: _package),
    ),
    'Tiền',
    'Money',
  ),
  'coins': CategoryIconEntry(
    DuotoneGlyph(
      IconData(0xe78f, fontFamily: _family, fontPackage: _package),
      IconData(0xe78e, fontFamily: _family, fontPackage: _package),
    ),
    'Tiền lẻ',
    'Coins',
  ),
  'hand-coins': CategoryIconEntry(
    DuotoneGlyph(
      IconData(0xea8d, fontFamily: _family, fontPackage: _package),
      IconData(0xea8c, fontFamily: _family, fontPackage: _package),
    ),
    'Trợ cấp',
    'Allowance',
  ),
  'bank': CategoryIconEntry(
    DuotoneGlyph(
      IconData(0xe0b5, fontFamily: _family, fontPackage: _package),
      IconData(0xe0b4, fontFamily: _family, fontPackage: _package),
    ),
    'Ngân hàng',
    'Bank',
  ),
  'briefcase': CategoryIconEntry(
    DuotoneGlyph(
      IconData(0xe0ef, fontFamily: _family, fontPackage: _package),
      IconData(0xe0ee, fontFamily: _family, fontPackage: _package),
    ),
    'Công việc',
    'Work',
  ),
  'trend-up': CategoryIconEntry(
    DuotoneGlyph(
      IconData(0xe4af, fontFamily: _family, fontPackage: _package),
      IconData(0xe4ae, fontFamily: _family, fontPackage: _package),
    ),
    'Đầu tư',
    'Investment',
  ),
  'piggy-bank': CategoryIconEntry(
    DuotoneGlyph(
      IconData(0xea05, fontFamily: _family, fontPackage: _package),
      IconData(0xea04, fontFamily: _family, fontPackage: _package),
    ),
    'Tiết kiệm',
    'Savings',
  ),
  'star': CategoryIconEntry(
    DuotoneGlyph(
      IconData(0xe46b, fontFamily: _family, fontPackage: _package),
      IconData(0xe46a, fontFamily: _family, fontPackage: _package),
    ),
    'Thưởng',
    'Bonus',
  ),
  'dots-three-circle': CategoryIconEntry(
    DuotoneGlyph(
      IconData(0xe201, fontFamily: _family, fontPackage: _package),
      IconData(0xe200, fontFamily: _family, fontPackage: _package),
    ),
    'Khác',
    'Other',
  ),
  'receipt': CategoryIconEntry(
    DuotoneGlyph(
      IconData(0xe3f1, fontFamily: _family, fontPackage: _package),
      IconData(0xe3ec, fontFamily: _family, fontPackage: _package),
    ),
    'Phí',
    'Fee',
  ),
  'wallet': CategoryIconEntry(
    DuotoneGlyph(
      IconData(0xe68b, fontFamily: _family, fontPackage: _package),
      IconData(0xe68a, fontFamily: _family, fontPackage: _package),
    ),
    'Ví',
    'Wallet',
  ),
  'credit-card': CategoryIconEntry(
    DuotoneGlyph(
      IconData(0xe1d3, fontFamily: _family, fontPackage: _package),
      IconData(0xe1d2, fontFamily: _family, fontPackage: _package),
    ),
    'Thẻ',
    'Card',
  ),
  'phone': CategoryIconEntry(
    DuotoneGlyph(
      IconData(0xe3b9, fontFamily: _family, fontPackage: _package),
      IconData(0xe3b8, fontFamily: _family, fontPackage: _package),
    ),
    'Điện thoại',
    'Phone',
  ),
  'device-mobile': CategoryIconEntry(
    DuotoneGlyph(
      IconData(0xe1e1, fontFamily: _family, fontPackage: _package),
      IconData(0xe1e0, fontFamily: _family, fontPackage: _package),
    ),
    'Di động',
    'Mobile',
  ),
  'laptop': CategoryIconEntry(
    DuotoneGlyph(
      IconData(0xe587, fontFamily: _family, fontPackage: _package),
      IconData(0xe586, fontFamily: _family, fontPackage: _package),
    ),
    'Máy tính',
    'Laptop',
  ),
  'tree': CategoryIconEntry(
    DuotoneGlyph(
      IconData(0xe6db, fontFamily: _family, fontPackage: _package),
      IconData(0xe6da, fontFamily: _family, fontPackage: _package),
    ),
    'Cây',
    'Tree',
  ),
};

/// The keys of each group, in the order the picker shows them.
const Map<CategoryIconGroup, List<String>> categoryIconGroups = {
  CategoryIconGroup.food: [
    'fork-knife',
    'bowl-food',
    'hamburger',
    'pizza',
    'cooking-pot',
    'coffee',
    'beer-bottle',
    'wine',
    'orange-slice',
    'cake',
    'ice-cream',
  ],
  CategoryIconGroup.transport: [
    'bus',
    'car',
    'taxi',
    'train',
    'bicycle',
    'motorcycle',
    'airplane',
    'gas-pump',
  ],
  CategoryIconGroup.home: [
    'house',
    'couch',
    'bed',
    'lightbulb',
    'drop',
    'lightning',
    'wifi-high',
    'wrench',
    'hammer',
  ],
  CategoryIconGroup.shopping: [
    'shopping-cart',
    'shopping-bag',
    't-shirt',
    'sneaker',
    'handbag',
    'basket',
    'sparkle',
    'scissors',
    'tag',
  ],
  CategoryIconGroup.health: [
    'heartbeat',
    'pill',
    'first-aid',
    'stethoscope',
    'tooth',
    'barbell',
    'shield',
  ],
  CategoryIconGroup.education: [
    'graduation-cap',
    'book-open',
    'pencil',
    'backpack',
  ],
  CategoryIconGroup.fun: [
    'game-controller',
    'film-slate',
    'popcorn',
    'music-notes',
    'ticket',
    'suitcase',
    'umbrella',
  ],
  CategoryIconGroup.family: [
    'users-three',
    'baby',
    'paw-print',
    'dog',
    'cat',
    'gift',
    'flower',
    'confetti',
    'hand-heart',
  ],
  CategoryIconGroup.income: [
    'money',
    'coins',
    'hand-coins',
    'bank',
    'briefcase',
    'trend-up',
    'piggy-bank',
    'star',
  ],
  CategoryIconGroup.other: [
    'dots-three-circle',
    'receipt',
    'wallet',
    'credit-card',
    'phone',
    'device-mobile',
    'laptop',
    'tree',
  ],
};

/// The colour family of each key of [categoryIcons] (UX-DR452): the colour
/// of its picker group, with a few exceptions per icon. A constant map, like
/// the catalog, so a release build tree-shakes it.
const Map<String, CategoryIconFamily> categoryIconFamilies = {
  'fork-knife': CategoryIconFamily.amber,
  'bowl-food': CategoryIconFamily.amber,
  'hamburger': CategoryIconFamily.amber,
  'pizza': CategoryIconFamily.amber,
  'cooking-pot': CategoryIconFamily.amber,
  'coffee': CategoryIconFamily.amber,
  'beer-bottle': CategoryIconFamily.amber,
  'wine': CategoryIconFamily.amber,
  'orange-slice': CategoryIconFamily.amber,
  'cake': CategoryIconFamily.amber,
  'ice-cream': CategoryIconFamily.amber,
  'bus': CategoryIconFamily.sky,
  'car': CategoryIconFamily.sky,
  'taxi': CategoryIconFamily.sky,
  'train': CategoryIconFamily.sky,
  'bicycle': CategoryIconFamily.sky,
  'motorcycle': CategoryIconFamily.sky,
  'airplane': CategoryIconFamily.sky,
  'gas-pump': CategoryIconFamily.sky,
  'house': CategoryIconFamily.teal,
  'couch': CategoryIconFamily.teal,
  'bed': CategoryIconFamily.teal,
  'lightbulb': CategoryIconFamily.teal,
  'drop': CategoryIconFamily.teal,
  'lightning': CategoryIconFamily.teal,
  'wifi-high': CategoryIconFamily.teal,
  'wrench': CategoryIconFamily.teal,
  'hammer': CategoryIconFamily.teal,
  'shopping-cart': CategoryIconFamily.sand,
  'shopping-bag': CategoryIconFamily.sand,
  't-shirt': CategoryIconFamily.sand,
  'sneaker': CategoryIconFamily.sand,
  'handbag': CategoryIconFamily.sand,
  'basket': CategoryIconFamily.sand,
  'sparkle': CategoryIconFamily.pink,
  'scissors': CategoryIconFamily.pink,
  'tag': CategoryIconFamily.sand,
  'heartbeat': CategoryIconFamily.pink,
  'pill': CategoryIconFamily.pink,
  'first-aid': CategoryIconFamily.pink,
  'stethoscope': CategoryIconFamily.pink,
  'tooth': CategoryIconFamily.pink,
  'barbell': CategoryIconFamily.pink,
  'shield': CategoryIconFamily.pink,
  'graduation-cap': CategoryIconFamily.indigo,
  'book-open': CategoryIconFamily.indigo,
  'pencil': CategoryIconFamily.indigo,
  'backpack': CategoryIconFamily.indigo,
  'game-controller': CategoryIconFamily.violet,
  'film-slate': CategoryIconFamily.violet,
  'popcorn': CategoryIconFamily.violet,
  'music-notes': CategoryIconFamily.violet,
  'ticket': CategoryIconFamily.violet,
  'suitcase': CategoryIconFamily.violet,
  'umbrella': CategoryIconFamily.violet,
  'users-three': CategoryIconFamily.sand,
  'baby': CategoryIconFamily.indigo,
  'paw-print': CategoryIconFamily.sand,
  'dog': CategoryIconFamily.sand,
  'cat': CategoryIconFamily.sand,
  'gift': CategoryIconFamily.sand,
  'flower': CategoryIconFamily.sand,
  'confetti': CategoryIconFamily.sand,
  'hand-heart': CategoryIconFamily.sand,
  'money': CategoryIconFamily.green,
  'coins': CategoryIconFamily.green,
  'hand-coins': CategoryIconFamily.green,
  'bank': CategoryIconFamily.green,
  'briefcase': CategoryIconFamily.green,
  'trend-up': CategoryIconFamily.green,
  'piggy-bank': CategoryIconFamily.green,
  'star': CategoryIconFamily.green,
  'dots-three-circle': CategoryIconFamily.slate,
  'receipt': CategoryIconFamily.teal,
  'wallet': CategoryIconFamily.slate,
  'credit-card': CategoryIconFamily.slate,
  'phone': CategoryIconFamily.slate,
  'device-mobile': CategoryIconFamily.slate,
  'laptop': CategoryIconFamily.slate,
  'tree': CategoryIconFamily.slate,
};

/// The family of [key], or `null` for `null` or a key this app does not know.
CategoryIconFamily? categoryIconFamilyOf(String? key) =>
    key == null ? null : categoryIconFamilies[key];

/// The entry of [key], or `null` for `null` or a key this app does not know.
CategoryIconEntry? categoryIconOf(String? key) =>
    key == null ? null : categoryIcons[key];
