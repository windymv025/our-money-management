// Small checks shared by the `parse` functions of the Commands. Each returns
// a boolean, so a Command throws its own fixed `invalid-argument` message
// and the request data never goes back into an error.

/** A lowercase UUID v7 (version nibble 7, RFC 9562 variant), as every `hid` is (AD-7). */
export const UUID_V7 = /^[0-9a-f]{8}-[0-9a-f]{4}-7[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/;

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

/** Longest member uid a request may name (Firebase uids are at most 128). */
export const MEMBER_UID_MAX_LENGTH = 128;

/**
 * Whether [value] can name a member document: a string of 1 to
 * [MEMBER_UID_MAX_LENGTH] characters without `/`.
 */
export function isMemberUid(value: unknown): value is string {
  return (
    typeof value === 'string' &&
    value.length >= 1 &&
    value.length <= MEMBER_UID_MAX_LENGTH &&
    !value.includes('/')
  );
}
