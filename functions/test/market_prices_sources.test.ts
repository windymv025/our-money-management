// Tests of the pure `parse` of every price source (Story 16.3, AD-31) on
// the recorded files in `test/fixtures/market-prices/` (real answers of the
// sources on 12-13/12/2026, trimmed). Nothing here uses the network.
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { describe, it } from 'node:test';

import { readPrice, toDecimalString } from '../src/market-prices/decimal.ts';
import {
  parseExchangeRateApi,
  parsePnj,
  parseSjc,
  parseVietcombank,
  type FxQuote,
  type GoldQuote,
  type Quote,
} from '../src/market-prices/sources.ts';

const fixture = (name: string): string =>
  readFileSync(new URL(`./fixtures/market-prices/${name}`, import.meta.url), 'utf8');

const gold = (quotes: readonly Quote[], key: string): GoldQuote => {
  const quote = quotes.find((candidate) => candidate.key === key);
  assert.ok(quote !== undefined && quote.kind === 'gold', `gold ${key}`);
  return quote;
};
const fx = (quotes: readonly Quote[], key: string): FxQuote => {
  const quote = quotes.find((candidate) => candidate.key === key);
  assert.ok(quote !== undefined && quote.kind === 'fx', `fx ${key}`);
  return quote;
};

describe('decimal helpers', () => {
  it('reads prices with thousands separators and rejects the rest', () => {
    assert.equal(readPrice('132,000,000'), 132_000_000);
    assert.equal(readPrice('25,870.00'), 25_870);
    assert.equal(readPrice(13200), 13200);
    for (const bad of ['-', '', 'abc', '1e9', null, undefined, Number.NaN]) assert.equal(readPrice(bad), null);
  });

  it('writes a plain decimal string without trailing zeros', () => {
    assert.equal(toDecimalString(13_200_000), '13200000');
    assert.equal(toDecimalString(26075.178322), '26075.1783');
    assert.equal(toDecimalString(0.5), '0.5');
  });
});

describe('parseVietcombank', () => {
  it('reads the transfer rate of the kept currencies and the time of the source', () => {
    const quotes = parseVietcombank(fixture('vietcombank.xml'));
    assert.equal(fx(quotes, 'USD').vndPerUnit, 25_870);
    assert.equal(fx(quotes, 'EUR').vndPerUnit, 27_762.91);
    assert.equal(fx(quotes, 'JPY').vndPerUnit, 157.4);
    // 12/13/2026 1:04:18 PM in Vietnam time.
    assert.equal(fx(quotes, 'USD').sourceTime?.toISOString(), '2026-12-13T06:04:18.000Z');
    // Currencies the app does not keep are left out.
    assert.equal(quotes.some((quote) => quote.key === 'KWD' || quote.key === 'DKK'), false);
  });

  it('throws on a page that is not the rate list', () => {
    assert.throws(() => parseVietcombank(fixture('vietcombank_bad.xml')));
    assert.throws(() => parseVietcombank('<ExrateList></ExrateList>'));
  });
});

describe('parseExchangeRateApi', () => {
  it('turns rates per US dollar into VND for 1 unit', () => {
    const quotes = parseExchangeRateApi(fixture('exchangerate_api.json'));
    assert.equal(fx(quotes, 'USD').vndPerUnit, 26075.1783);
    assert.equal(fx(quotes, 'EUR').vndPerUnit, Number((26075.178322 / 0.926458).toFixed(4)));
    assert.equal(fx(quotes, 'GBP').key, 'GBP');
    assert.equal(fx(quotes, 'USD').sourceTime?.toISOString(), '2026-12-13T00:02:32.000Z');
  });

  it('throws on an error answer, a missing VND rate or text that is not JSON', () => {
    assert.throws(() => parseExchangeRateApi(fixture('exchangerate_api_bad.json')));
    assert.throws(() => parseExchangeRateApi('{"result":"success","rates":{"USD":1}}'));
    assert.throws(() => parseExchangeRateApi('<html></html>'));
  });
});

describe('parseSjc', () => {
  it('turns the price of 1 luong into the price of 1 chi', () => {
    const quotes = parseSjc(fixture('sjc.json'));
    const bar = gold(quotes, 'sjc_bar');
    assert.equal(bar.buy, 13_200_000);
    assert.equal(bar.sell, 13_600_000);
    assert.equal(bar.labelEn, 'SJC gold bar');
    assert.equal(gold(quotes, 'sjc_ring').buy, 13_180_000);
    // 08:35 12/12/2026 in Vietnam time.
    assert.equal(bar.sourceTime?.toISOString(), '2026-12-12T01:35:00.000Z');
  });

  it('throws when the format changed', () => {
    assert.throws(() => parseSjc(fixture('sjc_bad.json')));
    assert.throws(() => parseSjc('<html></html>'));
    assert.throws(() => parseSjc('{"success":true,"data":[]}'));
  });
});

describe('parsePnj', () => {
  it('turns thousand VND per chi into VND per chi', () => {
    const quotes = parsePnj(fixture('pnj.json'));
    assert.equal(gold(quotes, 'sjc_bar').buy, 13_200_000);
    assert.equal(gold(quotes, 'sjc_bar').sell, 13_600_000);
    assert.equal(gold(quotes, 'pnj_ring_9999').buy, 12_900_000);
    // Rows the app does not keep, or without a sell price, are left out.
    assert.equal(quotes.some((quote) => quote.key === 'RAW_9999'), false);
    assert.equal(gold(quotes, 'sjc_bar').sourceTime?.toISOString(), '2026-12-12T01:58:47.000Z');
  });

  it('throws when the format changed', () => {
    assert.throws(() => parsePnj(fixture('pnj_bad.json')));
    assert.throws(() => parsePnj('{"data":[{"masp":"X","giamua":1,"giaban":2}]}'));
  });
});
