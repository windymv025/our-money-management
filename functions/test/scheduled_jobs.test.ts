// Tests of which scheduled functions each project deploys.
import assert from 'node:assert/strict';
import { describe, it } from 'node:test';

import { omitsJob } from '../src/command/scheduled_jobs.ts';

describe('omitsJob', () => {
  it('leaves jobs out on dev only', () => {
    assert.equal(omitsJob('ourmoney-dev'), true);
    assert.equal(omitsJob('ourmoney-prod'), false);
    assert.equal(omitsJob('demo-ourmoney'), false);
    assert.equal(omitsJob(undefined), false);
  });
});
