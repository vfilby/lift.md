import { describe, it, expect } from 'vitest';
import { findRuntimeViolations, isSupportedRuntime } from './lambda-runtimes';

function fn(runtime?: unknown) {
  return {
    Type: 'AWS::Lambda::Function',
    Properties: runtime === undefined ? {} : { Runtime: runtime },
  };
}

describe('isSupportedRuntime', () => {
  it('accepts Node.js 24 and later', () => {
    expect(isSupportedRuntime('nodejs24.x')).toBe(true);
    expect(isSupportedRuntime('nodejs26.x')).toBe(true);
  });

  it('rejects Node.js 22 and earlier (AWS end-of-support, #518)', () => {
    expect(isSupportedRuntime('nodejs22.x')).toBe(false);
    expect(isSupportedRuntime('nodejs20.x')).toBe(false);
    expect(isSupportedRuntime('nodejs18.x')).toBe(false);
  });

  it('accepts Python 3.12+ and rejects older', () => {
    expect(isSupportedRuntime('python3.13')).toBe(true);
    expect(isSupportedRuntime('python3.12')).toBe(true);
    expect(isSupportedRuntime('python3.11')).toBe(false);
    expect(isSupportedRuntime('python3.9')).toBe(false);
  });

  it('accepts OS-only runtimes and rejects unknown families', () => {
    expect(isSupportedRuntime('provided.al2023')).toBe(true);
    expect(isSupportedRuntime('java8')).toBe(false);
    expect(isSupportedRuntime('')).toBe(false);
  });
});

describe('findRuntimeViolations', () => {
  it('flags only unsupported Lambda functions', () => {
    const template = {
      Resources: {
        ValidatorFunction: fn('nodejs24.x'),
        CrossRegionWriter: fn('nodejs22.x'),
        BucketDeploymentHandler: fn('python3.13'),
        ImageFn: fn(),
        RewriteFn: { Type: 'AWS::CloudFront::Function', Properties: { FunctionConfig: { Runtime: 'cloudfront-js-1.0' } } },
        Table: { Type: 'AWS::DynamoDB::Table', Properties: {} },
      },
    };
    expect(findRuntimeViolations('LmwfBetaEdgeStack', template)).toEqual([
      { stack: 'LmwfBetaEdgeStack', logicalId: 'CrossRegionWriter', runtime: 'nodejs22.x' },
    ]);
  });

  it('flags a non-string (unresolved token) runtime', () => {
    const template = { Resources: { Fn: fn({ Ref: 'RuntimeParam' }) } };
    expect(findRuntimeViolations('S', template)).toHaveLength(1);
  });

  it('handles templates with no resources', () => {
    expect(findRuntimeViolations('S', {})).toEqual([]);
    expect(findRuntimeViolations('S', undefined)).toEqual([]);
  });
});
