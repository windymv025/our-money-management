// The sources of `refreshMarketPrices` (Story 16.3, AD-31). Each source is a
// pure `parse` of the text it serves plus a small description of how to fetch
// it; `refresh.ts` does the fetching, the checks and the writing.
//
// Terms of use (checked 13/12/2026, see the spec of Story 16.3 and
// `docs/market-prices.md`):
// - Vietcombank exchange-rate page: public, "for reference only, one request
//   every 5 minutes"; no written permission. On `prod` by Vuong's decision
//   (31/12/2026).
// - ExchangeRate-API Open Access: free, needs attribution ("Rates By
//   Exchange Rate API") with a link, no key; updates once a day.
// - SJC price service: public data the website itself loads; no written
//   permission. `dev` only; it now answers automated requests with a check
//   for browsers, which we do not work around.
// - PNJ price service (backup seller): public data the website itself
//   loads; no written permission. On `prod` by Vuong's decision (31/12/2026).
// None needs an API key, so no Secret Manager secret is bound yet.
import { readPrice, toDecimalString, vietnamTime } from './decimal.ts';

/** One gold price, in VND for 1 chi. */
export interface GoldQuote {
  readonly kind: 'gold';
  readonly key: string;
  readonly labelVi: string;
  readonly labelEn: string;
  readonly buy: number;
  readonly sell: number;
  readonly sourceTime: Date | null;
}

/** One exchange rate, in VND for 1 unit of the currency [key] (ISO 4217). */
export interface FxQuote {
  readonly kind: 'fx';
  readonly key: string;
  readonly vndPerUnit: number;
  readonly sourceTime: Date | null;
}

export type Quote = GoldQuote | FxQuote;

/** How a source is fetched and read. */
export interface PriceSource {
  readonly id: string;
  readonly kind: 'gold' | 'fx';
  /** Sources of the same kind are tried in this order; a key a better one filled is skipped. */
  readonly priority: number;
  readonly url: string;
  readonly method: 'GET' | 'POST';
  readonly body?: string;
  /** False until Vuong accepts the terms for `prod`: runs on `dev` only. */
  readonly termsVerified: boolean;
  /** Reads the text of the answer; throws when the format is not the expected one. */
  readonly parse: (text: string) => readonly Quote[];
}

/** The currencies kept from the exchange-rate sources. */
export const FX_CODES = ['USD', 'EUR', 'JPY', 'GBP', 'AUD', 'CAD', 'CHF', 'CNY', 'KRW', 'SGD', 'THB', 'HKD'] as const;

const CHI_PER_LUONG = 10;

function fail(message: string): never {
  throw new Error(message);
}

/** Parses "12/13/2026 1:04:18 PM" (month first, Vietnam time). */
function parseVietcombankTime(text: string): Date | null {
  const match = /^(\d{1,2})\/(\d{1,2})\/(\d{4}) (\d{1,2}):(\d{2}):(\d{2}) (AM|PM)$/.exec(text.trim());
  if (match === null) return null;
  const hour12 = Number(match[4]) % 12;
  return vietnamTime({
    year: Number(match[3]),
    month: Number(match[1]),
    day: Number(match[2]),
    hour: hour12 + (match[7] === 'PM' ? 12 : 0),
    minute: Number(match[5]),
    second: Number(match[6]),
  });
}

/** Vietcombank: the buy-by-transfer rate ("Transfer") is the rate of OurMoney (AD-31). */
export function parseVietcombank(text: string): readonly Quote[] {
  if (!text.includes('<ExrateList')) fail('not a Vietcombank rate list');
  const timeText = /<DateTime>([^<]*)<\/DateTime>/.exec(text)?.[1];
  const sourceTime = timeText === undefined ? null : parseVietcombankTime(timeText);
  const quotes: Quote[] = [];
  for (const match of text.matchAll(/<Exrate\s+([^>]*?)\/>/g)) {
    const attributes = new Map<string, string>();
    for (const attribute of (match[1] ?? '').matchAll(/(\w+)="([^"]*)"/g)) {
      attributes.set(attribute[1] ?? '', attribute[2] ?? '');
    }
    const code = attributes.get('CurrencyCode') ?? '';
    const rate = readPrice(attributes.get('Transfer'));
    if (!(FX_CODES as readonly string[]).includes(code) || rate === null) continue;
    quotes.push({ kind: 'fx', key: code, vndPerUnit: rate, sourceTime });
  }
  if (quotes.length === 0) fail('no rate in the Vietcombank list');
  return quotes;
}

/** ExchangeRate-API (Open Access, base USD): VND for 1 unit = rate of VND / rate of the unit. */
export function parseExchangeRateApi(text: string): readonly Quote[] {
  const data: unknown = JSON.parse(text);
  if (typeof data !== 'object' || data === null) fail('not an object');
  const record = data as Record<string, unknown>;
  if (record['result'] !== 'success') fail('result is not success');
  const rates = record['rates'];
  if (typeof rates !== 'object' || rates === null) fail('no rates');
  const table = rates as Record<string, unknown>;
  const vnd = readPrice(table['VND']);
  if (vnd === null) fail('no VND rate');
  const updated = record['time_last_update_unix'];
  const sourceTime = typeof updated === 'number' ? new Date(updated * 1000) : null;
  const quotes: Quote[] = [];
  for (const code of FX_CODES) {
    const rate = code === 'USD' ? 1 : readPrice(table[code]);
    if (rate === null || rate <= 0) continue;
    quotes.push({ kind: 'fx', key: code, vndPerUnit: Number(toDecimalString(vnd / rate)), sourceTime });
  }
  if (quotes.length === 0) fail('no rate kept');
  return quotes;
}

/** The SJC product lines kept, matched on the exact `TypeName` of Ho Chi Minh City. */
const SJC_PRODUCTS: ReadonlyArray<{ readonly typeName: string; readonly key: string; readonly vi: string; readonly en: string }> = [
  { typeName: 'Vàng SJC 1L, 10L, 1KG', key: 'sjc_bar', vi: 'Vàng miếng SJC', en: 'SJC gold bar' },
  { typeName: 'Vàng nhẫn SJC 99,99% 1 chỉ, 2 chỉ, 5 chỉ', key: 'sjc_ring', vi: 'Nhẫn SJC 99,99%', en: 'SJC ring 99.99%' },
  { typeName: 'Nữ trang 99,99%', key: 'sjc_jewelry_9999', vi: 'Nữ trang SJC 99,99%', en: 'SJC jewelry 99.99%' },
];

function parseSjcTime(text: unknown): Date | null {
  const match = typeof text === 'string' ? /^(\d{1,2}):(\d{2}) (\d{1,2})\/(\d{1,2})\/(\d{4})$/.exec(text.trim()) : null;
  if (match === null) return null;
  return vietnamTime({
    year: Number(match[5]),
    month: Number(match[4]),
    day: Number(match[3]),
    hour: Number(match[1]),
    minute: Number(match[2]),
  });
}

/** SJC: prices are VND for 1 luong; OurMoney keeps VND for 1 chi. */
export function parseSjc(text: string): readonly Quote[] {
  const data: unknown = JSON.parse(text);
  if (typeof data !== 'object' || data === null) fail('not an object');
  const record = data as Record<string, unknown>;
  const rows = record['data'];
  if (record['success'] !== true || !Array.isArray(rows)) fail('no price rows');
  const sourceTime = parseSjcTime(record['latestDate']);
  const quotes: Quote[] = [];
  for (const row of rows as unknown[]) {
    if (typeof row !== 'object' || row === null) continue;
    const item = row as Record<string, unknown>;
    if (item['BranchName'] !== 'Hồ Chí Minh') continue;
    const product = SJC_PRODUCTS.find((candidate) => candidate.typeName === item['TypeName']);
    const buy = readPrice(item['Buy']);
    const sell = readPrice(item['Sell']);
    if (product === undefined || buy === null || sell === null) continue;
    quotes.push({
      kind: 'gold',
      key: product.key,
      labelVi: product.vi,
      labelEn: product.en,
      buy: buy / CHI_PER_LUONG,
      sell: sell / CHI_PER_LUONG,
      sourceTime,
    });
  }
  if (quotes.length === 0) fail('no SJC product found');
  return quotes;
}

/** The PNJ product lines kept (the SJC bar as the backup of `sjc_bar`). */
const PNJ_PRODUCTS: ReadonlyArray<{ readonly code: string; readonly key: string; readonly vi: string; readonly en: string }> = [
  // The same product as the SJC bar: when the SJC source fails, this price stands in for it.
  { code: 'SJC', key: 'sjc_bar', vi: 'Vàng miếng SJC', en: 'SJC gold bar' },
  { code: 'N24K', key: 'pnj_ring_9999', vi: 'Nhẫn trơn PNJ 999,9', en: 'PNJ plain ring 999.9' },
  { code: '24K', key: 'pnj_jewelry_9999', vi: 'Nữ trang PNJ 999,9', en: 'PNJ jewelry 999.9' },
];

function parsePnjTime(text: unknown): Date | null {
  const match =
    typeof text === 'string' ? /^(\d{1,2})\/(\d{1,2})\/(\d{4}) (\d{1,2}):(\d{2}):(\d{2})$/.exec(text.trim()) : null;
  if (match === null) return null;
  return vietnamTime({
    year: Number(match[3]),
    month: Number(match[2]),
    day: Number(match[1]),
    hour: Number(match[4]),
    minute: Number(match[5]),
    second: Number(match[6]),
  });
}

/** PNJ: prices are thousand VND for 1 chi. */
export function parsePnj(text: string): readonly Quote[] {
  const data: unknown = JSON.parse(text);
  if (typeof data !== 'object' || data === null) fail('not an object');
  const record = data as Record<string, unknown>;
  const rows = record['data'];
  if (!Array.isArray(rows)) fail('no price rows');
  const sourceTime = parsePnjTime(record['updateDate']);
  const quotes: Quote[] = [];
  for (const row of rows as unknown[]) {
    if (typeof row !== 'object' || row === null) continue;
    const item = row as Record<string, unknown>;
    const product = PNJ_PRODUCTS.find((candidate) => candidate.code === item['masp']);
    const buy = readPrice(item['giamua']);
    const sell = readPrice(item['giaban']);
    if (product === undefined || buy === null || sell === null) continue;
    quotes.push({
      kind: 'gold',
      key: product.key,
      labelVi: product.vi,
      labelEn: product.en,
      buy: buy * 1000,
      sell: sell * 1000,
      sourceTime,
    });
  }
  if (quotes.length === 0) fail('no PNJ product found');
  return quotes;
}

/** Every source, in the order `refreshMarketPrices` tries them. */
export const SOURCES: readonly PriceSource[] = [
  {
    id: 'vietcombank',
    kind: 'fx',
    priority: 1,
    url: 'https://portal.vietcombank.com.vn/Usercontrols/TVPortal.TyGia/pXML.aspx',
    method: 'GET',
    termsVerified: true,
    parse: parseVietcombank,
  },
  {
    id: 'exchangerate_api',
    kind: 'fx',
    priority: 2,
    url: 'https://open.er-api.com/v6/latest/USD',
    method: 'GET',
    termsVerified: true,
    parse: parseExchangeRateApi,
  },
  {
    id: 'sjc',
    kind: 'gold',
    priority: 1,
    url: 'https://sjc.com.vn/GoldPrice/Services/PriceService.ashx',
    method: 'POST',
    body: 'method=GetCurrentGoldPricesByBranch&BranchId=1',
    termsVerified: false,
    parse: parseSjc,
  },
  {
    id: 'pnj',
    kind: 'gold',
    priority: 2,
    url: 'https://edge-api.pnj.io/ecom-frontend/v1/get-gold-price?zone=00',
    method: 'GET',
    termsVerified: true,
    parse: parsePnj,
  },
];
