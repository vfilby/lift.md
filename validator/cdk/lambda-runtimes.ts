/**
 * Guard against Lambda runtimes AWS is deprecating. CDK-internal handlers
 * (crossRegionReferences export writer/reader, BucketDeployment) get their
 * runtime from the aws-cdk-lib version, not from our code — so this checks
 * the synthesized templates rather than stack.ts. See issue #518 and
 * spec/services/lmwf-validator.md (Deployment).
 */

/** Minimum supported major (Node) / minor (Python 3.x) per runtime family. */
export const MIN_NODEJS_MAJOR = 24;
export const MIN_PYTHON3_MINOR = 12;

export interface RuntimeViolation {
  stack: string;
  logicalId: string;
  runtime: string;
}

/** True when `runtime` is a Lambda runtime at or above the supported floor. */
export function isSupportedRuntime(runtime: string): boolean {
  const node = /^nodejs(\d+)\.x$/.exec(runtime);
  if (node) return Number(node[1]) >= MIN_NODEJS_MAJOR;
  const python = /^python3\.(\d+)$/.exec(runtime);
  if (python) return Number(python[1]) >= MIN_PYTHON3_MINOR;
  // provided.al2023 etc. are OS-only runtimes with no language EOL to track.
  return /^provided\./.test(runtime);
}

/**
 * Returns every AWS::Lambda::Function in a CloudFormation template whose
 * Runtime is unsupported. CloudFront Functions (cloudfront-js-*) are a
 * different resource type and are ignored.
 */
export function findRuntimeViolations(stack: string, template: unknown): RuntimeViolation[] {
  const resources = (template as { Resources?: Record<string, any> })?.Resources ?? {};
  const violations: RuntimeViolation[] = [];
  for (const [logicalId, resource] of Object.entries(resources)) {
    if (resource?.Type !== 'AWS::Lambda::Function') continue;
    const runtime = resource.Properties?.Runtime;
    // Container-image functions have no Runtime; nothing to check.
    if (runtime === undefined) continue;
    if (typeof runtime !== 'string' || !isSupportedRuntime(runtime)) {
      violations.push({ stack, logicalId, runtime: String(runtime) });
    }
  }
  return violations;
}
