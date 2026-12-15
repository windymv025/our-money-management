// Small helpers for the prices of `market_prices/latest`: every price is a
// decimal string (AD-10, AD-31), read from the text of a source.

/** Digits kept after the decimal point of a stored price. */
const PRICE_DIGITS = 4;

/**
 * Reads a price written with `,` as thousands separator and `.` as decimal
 * point ("25,870.00", "132,000,000"); `null` when it is not a finite number.
 */
export function readPrice(text: unknown): number | null {
  if (typeof text === 'number') return Number.isFinite(text) ? text : null;
  if (typeof text !== 'string') return null;
  const cleaned = text.trim().replaceAll(',', '');
  if (!/^\d+(\.\d+)?$/.test(cleaned)) return null;
  const value = Number(cleaned);
  return Number.isFinite(value) ? value : null;
}

/** [value] as a plain decimal string with at most four digits, no trailing zeros. */
export function toDecimalString(value: number): string {
  const text = value.toFixed(PRICE_DIGITS);
  return text.includes('.') ? text.replace(/0+$/, '').replace(/\.$/, '') : text;
}

/** A time written in Vietnam time (UTC+7) as a `Date`. */
export function vietnamTime(parts: {
  year: number;
  month: number;
  day: number;
  hour: number;
  minute: number;
  second?: number;
}): Date | null {
  const { year, month, day, hour, minute, second = 0 } = parts;
  const date = new Date(Date.UTC(year, month - 1, day, hour - 7, minute, second));
  return Number.isNaN(date.getTime()) ? null : date;
}
