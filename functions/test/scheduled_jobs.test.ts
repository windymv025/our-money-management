// Tests of which scheduled functions each project deploys.
import assert from 'node:assert/strict';
import { describe, it } from 'node:test';

import { omitsJob } from '../src/command/scheduled_jobs.ts';

describe('omitsJob', () => {
  it('leaves every job out on dev', () => {
    assert.equal(omitsJob('refreshMarketPrices', 'ourmoney-dev'), true);
    assert.equal(omitsJob('expireProposals', 'ourmoney-dev'), true);
  });

  it('leaves only the unused jobs out on prod', () => {
    assert.equal(omitsJob('refreshMarketPrices', 'ourmoney-prod'), false);
    assert.equal(omitsJob('aggregateAdminStats', 'ourmoney-prod'), false);
    assert.equal(omitsJob('cleanupMcpOAuth', 'ourmoney-prod'), true);
    assert.equal(omitsJob('expireProposals', 'ourmoney-prod'), true);
    assert.equal(omitsJob('sendDueReminders', 'ourmoney-prod'), true);
  });

  it('keeps every job on the Emulator', () => {
    assert.equal(omitsJob('expireProposals', 'demo-ourmoney'), false);
    assert.equal(omitsJob('expireProposals', undefined), false);
  });
});
