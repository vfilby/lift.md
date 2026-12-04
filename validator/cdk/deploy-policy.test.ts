import { describe, it, expect } from 'vitest';
import * as fs from 'node:fs';
import * as path from 'node:path';

/**
 * Static checks on the scoped CFN exec policies applied by
 * iam/refresh-deploy-policy.sh. See spec/services/lmwf-validator.md.
 */
interface Statement {
  Sid?: string;
  Action: string | string[];
  Resource: string | string[];
}

function load(file: string): Statement[] {
  return JSON.parse(fs.readFileSync(path.join(__dirname, file), 'utf8')).Statement;
}

const asList = (v: string | string[]) => (Array.isArray(v) ? v : [v]);

describe.each(['deploy-policy.json', 'deploy-policy-extra.json'])('%s', (file) => {
  it('has unique statement IDs (IAM rejects duplicates)', () => {
    const sids = load(file).map((s) => s.Sid).filter(Boolean);
    expect(sids.length).toBe(new Set(sids).size);
  });
});

describe('BucketDeployment AWS CLI layer', () => {
  it('lets the exec role publish, read and delete the layer versions', () => {
    const all = [...load('deploy-policy.json'), ...load('deploy-policy-extra.json')];
    const layerArn = 'arn:aws:lambda:us-west-2:123456789012:layer:SiteContentsAwsCliLayer38510B37';
    const grants = (action: string, arn: string) =>
      all.some(
        (s) =>
          asList(s.Action).includes(action) &&
          asList(s.Resource).some((r) =>
            new RegExp(`^${r.replace(/[.+?^${}()|[\]\\]/g, '\\$&').replace(/\*/g, '.*')}$`).test(arn),
          ),
      );
    expect(grants('lambda:PublishLayerVersion', layerArn)).toBe(true);
    expect(grants('lambda:GetLayerVersion', `${layerArn}:3`)).toBe(true);
    expect(grants('lambda:DeleteLayerVersion', `${layerArn}:3`)).toBe(true);
  });
});
