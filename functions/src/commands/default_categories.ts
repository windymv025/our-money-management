// The default categories of a new household (FR-3, FR-44, D-7): the Money
// Manager defaults plus "Phí" / "Fee", in the language of the person who
// creates the household. They are stored as ordinary data and never
// translated again when the app language changes.
//
// [ASSUMPTION — Vuong to check against Money Manager 4.13.3] The planning
// documents only say "the Money Manager defaults plus Fee" without listing
// the names. This list is the English default set of Money Manager
// (Realbyte) as currently known: top-level only, no sub-categories. Each
// has an icon, set by key. This file is the one place to change once checked.
//
// `icon` is a key of the app's category icon catalog
// (`lib/presentation/categories/category_icons.dart`, Story 4.9). An app
// that does not know a key shows the first letter of the name.

/** Language of a default category set. */
export type CategoryLocale = 'vi' | 'en';

/** Kind of a category: `expense` (Chi) or `income` (Thu). */
export type CategoryKind = 'expense' | 'income';

/** One default category, before it gets an ID. */
export interface DefaultCategory {
  readonly kind: CategoryKind;
  readonly name: string;
  /** Key of the category icon catalog. */
  readonly icon: string;
}

/** Names of one default category in each language. */
interface CategoryNames {
  readonly vi: string;
  readonly en: string;
  readonly icon: string;
}

/** Expense categories, in display order. */
const EXPENSE: readonly CategoryNames[] = [
  { vi: 'Ăn uống', en: 'Food', icon: 'fork-knife' },
  { vi: 'Xã giao', en: 'Social Life', icon: 'users-three' },
  { vi: 'Thú cưng', en: 'Pets', icon: 'paw-print' },
  { vi: 'Đi lại', en: 'Transport', icon: 'bus' },
  { vi: 'Văn hoá', en: 'Culture', icon: 'film-slate' },
  { vi: 'Nhà cửa', en: 'Household', icon: 'house' },
  { vi: 'Quần áo', en: 'Apparel', icon: 't-shirt' },
  { vi: 'Làm đẹp', en: 'Beauty', icon: 'sparkle' },
  { vi: 'Sức khoẻ', en: 'Health', icon: 'heartbeat' },
  { vi: 'Giáo dục', en: 'Education', icon: 'graduation-cap' },
  { vi: 'Quà tặng', en: 'Gift', icon: 'gift' },
  { vi: 'Khác', en: 'Other', icon: 'dots-three-circle' },
  { vi: 'Phí', en: 'Fee', icon: 'receipt' },
];

/** Income categories, in display order. */
const INCOME: readonly CategoryNames[] = [
  { vi: 'Trợ cấp', en: 'Allowance', icon: 'hand-coins' },
  { vi: 'Lương', en: 'Salary', icon: 'money' },
  { vi: 'Tiền lặt vặt', en: 'Petty cash', icon: 'coins' },
  { vi: 'Thưởng', en: 'Bonus', icon: 'star' },
  { vi: 'Khác', en: 'Other', icon: 'dots-three-circle' },
];

/**
 * The default categories in [locale]: every expense category, then every
 * income category, each in display order.
 */
export function defaultCategories(locale: CategoryLocale): DefaultCategory[] {
  return [
    ...EXPENSE.map((names) => ({ kind: 'expense' as const, name: names[locale], icon: names.icon })),
    ...INCOME.map((names) => ({ kind: 'income' as const, name: names[locale], icon: names.icon })),
  ];
}
