// Small checks shared by the `parse` functions of the Commands. Each returns
// a boolean, so a Command throws its own fixed `invalid-argument` message
// and the request data never goes back into an error.

/** Whether [value] is a plain object (not `null`, not an array). */
export function isPlainObject(value: unknown): value is Record<string, unknown> {
  return typeof value === 'object' && value !== null && !Array.isArray(value);
}

/** Whether [value] has exactly the [keys], no more and no fewer. */
export function hasExactKeys(value: Record<string, unknown>, keys: readonly string[]): boolean {
  const expected = [...keys].sort();
  const actual = Object.keys(value).sort();
  return actual.length === expected.length && actual.every((key, index) => key === expected[index]);
}

/** Whether [value] is one of the strings [values]. */
export function isOneOf<T extends string>(values: readonly T[], value: unknown): value is T {
  return typeof value === 'string' && (values as readonly string[]).includes(value);
}

/** Number of Unicode code points ("runes") in [text]. */
export function runeLength(text: string): number {
  return [...text].length;
}

/** The first [max] code points of [text]. */
export function takeRunes(text: string, max: number): string {
  return [...text].slice(0, max).join('');
}
