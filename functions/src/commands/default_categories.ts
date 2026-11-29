// The default categories of a new household (FR-3, FR-44, D-7): the Money
// Manager defaults plus "Phí" / "Fee", in the language of the person who
// creates the household. They are stored as ordinary data and never
// translated again when the app language changes.
//
// [ASSUMPTION — Vuong to check against Money Manager 4.13.3] The planning
// documents only say "the Money Manager defaults plus Fee" without listing
// the names. This list is the English default set of Money Manager
// (Realbyte) as currently known: top-level only, no sub-categories, no
// icons. This file is the one place to change once checked.

/** Language of a default category set. */
export type CategoryLocale = 'vi' | 'en';

/** Kind of a category: `expense` (Chi) or `income` (Thu). */
export type CategoryKind = 'expense' | 'income';

/** One default category, before it gets an ID. */
export interface DefaultCategory {
  readonly kind: CategoryKind;
  readonly name: string;
}

/** Names of one default category in each language. */
interface CategoryNames {
  readonly vi: string;
  readonly en: string;
}

/** Expense categories, in display order. */
const EXPENSE: readonly CategoryNames[] = [
  { vi: 'Ăn uống', en: 'Food' },
  { vi: 'Xã giao', en: 'Social Life' },
  { vi: 'Thú cưng', en: 'Pets' },
  { vi: 'Đi lại', en: 'Transport' },
  { vi: 'Văn hoá', en: 'Culture' },
  { vi: 'Nhà cửa', en: 'Household' },
  { vi: 'Quần áo', en: 'Apparel' },
  { vi: 'Làm đẹp', en: 'Beauty' },
  { vi: 'Sức khoẻ', en: 'Health' },
  { vi: 'Giáo dục', en: 'Education' },
  { vi: 'Quà tặng', en: 'Gift' },
  { vi: 'Khác', en: 'Other' },
  { vi: 'Phí', en: 'Fee' },
];

/** Income categories, in display order. */
const INCOME: readonly CategoryNames[] = [
  { vi: 'Trợ cấp', en: 'Allowance' },
  { vi: 'Lương', en: 'Salary' },
  { vi: 'Tiền lặt vặt', en: 'Petty cash' },
  { vi: 'Thưởng', en: 'Bonus' },
  { vi: 'Khác', en: 'Other' },
];

/**
 * The default categories in [locale]: every expense category, then every
 * income category, each in display order.
 */
export function defaultCategories(locale: CategoryLocale): DefaultCategory[] {
  return [
    ...EXPENSE.map((names) => ({ kind: 'expense' as const, name: names[locale] })),
    ...INCOME.map((names) => ({ kind: 'income' as const, name: names[locale] })),
  ];
}
