/**
 * Fails (exit 1) if any synthesized stack in a cdk.out directory contains a
 * Lambda on an unsupported runtime. Run after `cdk synth`:
 *   npx tsx cdk/check-lambda-runtimes.ts cdk/cdk.out
 */
import * as fs from 'node:fs';
import * as path from 'node:path';
import { findRuntimeViolations } from './lambda-runtimes';

const outDir = process.argv[2] ?? path.join(__dirname, 'cdk.out');
const templates = fs.readdirSync(outDir).filter((f) => f.endsWith('.template.json'));
if (templates.length === 0) {
  console.error(`no *.template.json in ${outDir} — run cdk synth first`);
  process.exit(1);
}

const violations = templates.flatMap((file) =>
  findRuntimeViolations(
    file.replace(/\.template\.json$/, ''),
    JSON.parse(fs.readFileSync(path.join(outDir, file), 'utf8')),
  ),
);

if (violations.length > 0) {
  console.error('Unsupported Lambda runtimes (see spec/services/lmwf-validator.md, Deployment):');
  for (const v of violations) console.error(`  ${v.stack}/${v.logicalId}: ${v.runtime}`);
  console.error('CDK-internal handlers take their runtime from aws-cdk-lib — upgrade it.');
  process.exit(1);
}
console.log(`Lambda runtimes OK across ${templates.length} stack(s).`);
