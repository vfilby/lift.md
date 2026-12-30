# LMWF Validator Service

## Purpose
HTTP validation service for the LiftMark Workout Format (LMWF). Accepts markdown text and returns structured validation results. Deployed as an AWS Lambda behind API Gateway.

## Endpoints
- `POST /validate` — see [Request](#request) / [Response](#response)
- `GET /version` — see [Version](#version)
- `POST /v1/ai/plan/edit` — AI plan editing, served by the separate `ai-fn` Lambda; contract in `ai-plan-editing.md`, deployment in [`ai-fn` Lambda](#ai-fn-lambda-ai-plan-editing)

## Endpoint
`POST /validate`

## Request
Accepts either JSON or raw markdown:

**JSON (Content-Type: application/json):**
```json
{
  "markdown": "# Push Day\n@units: lbs\n\n## Bench Press\n- 225 x 5\n"
}
```

**Raw (Content-Type: text/markdown):**
```
# Push Day
@units: lbs

## Bench Press
- 225 x 5
```

## Response

### Success (200)
```json
{
  "success": true,
  "summary": {
    "workoutName": "Push Day",
    "defaultWeightUnit": "lbs",
    "tags": [],
    "exerciseCount": 1,
    "totalSetCount": 1,
    "exercises": [
      {
        "name": "Bench Press",
        "equipmentType": null,
        "notes": null,
        "setCount": 1,
        "groupType": null,
        "parentExercise": null
      }
    ]
  },
  "errors": [],
  "warnings": []
}
```

### Validation Failure (200)
```json
{
  "success": false,
  "summary": null,
  "errors": [
    {
      "line": 5,
      "message": "Exercise \"Bench Press\" has no sets",
      "code": "NO_SETS"
    }
  ],
  "warnings": []
}
```

### Bad Request (400)
Returned when the request is structurally malformed (missing body, invalid JSON,
non-string markdown field, or empty/whitespace-only markdown). Uses the same
response shape as `Validation Failure (200)` so callers can rely on a single
parse path. The `errors` array holds the bad-request reason as plain text;
`success` is always `false` and `summary` is always `null`.

```json
{
  "success": false,
  "summary": null,
  "errors": ["Missing or empty markdown field"],
  "warnings": []
}
```

Possible `errors[0]` values:
- `"Missing request body"` — JSON content-type with no body at all
- `"Invalid JSON body"` — JSON content-type with malformed JSON
- `"markdown field must be a string"` — JSON body where `markdown` is the wrong type
- `"Missing or empty markdown field"` — markdown is missing, empty, or whitespace-only

### Payload Too Large (413)
Same shape as `Bad Request (400)`. Triggered when input exceeds 1MB, 50,000 lines,
500 exercises, or 10,000 total sets.

### Response Headers
Every `/validate` response carries `X-Validator-Version: <commit-sha>` identifying
the deployed Lambda code. Useful for confirming which build a client is hitting
without an extra round trip to `/version`.

## Version
`GET /version`

Returns deploy metadata. Used by smoke tests to assert a deploy actually landed
and by humans/clients to confirm which build is live.

```json
{
  "commit": "520e85003a2b…",
  "builtAt": "2026-05-24T13:37:00Z",
  "env": "beta"
}
```

- `commit` — full git SHA of the deploy source (40 chars), or `"unknown"` if the
  Lambda was deployed without a `buildCommit` CDK context value.
- `builtAt` — ISO 8601 UTC timestamp of when CDK packaged the deploy.
- `env` — `"beta"` or `"prod"`.

Always served with `Cache-Control: no-store` to bypass any CloudFront caching.
Returns 200 even when `commit` is `"unknown"`; staleness is something callers
detect by comparing values, not an error condition.

## Error/Warning Codes
Matches the iOS parser error and warning codes exactly:
- `NO_WORKOUT_HEADER` — No valid workout header found
- `NO_SETS` — Exercise has no sets
- `INVALID_SET_FORMAT` — Set line could not be parsed
- `NEGATIVE_WEIGHT` — Weight value is negative
- `INVALID_REPS_TIME` — Reps/time value is not positive
- `INVALID_RPE` — RPE outside 1-10 range
- `INVALID_UNITS` — Unrecognized @units value
- `HIGH_REPS` (warning) — Rep count > 100
- `SHORT_REST` (warning) — Rest < 10 seconds
- `LONG_REST` (warning) — Rest > 600 seconds

## Test Parity
The TypeScript parser MUST pass the same test cases as the native iOS parser (`MarkdownParserTests.swift`). Both parsers must produce identical results for identical inputs. Any new test case added to either parser must be added to both.

## Domains & Hosting Topology

The service is fronted by CloudFront. As of the canonical-domain migration
(GH #248), **`getlift.md` is canonical and serves everything** — site, API, LMWF
spec, export schemas, and AASA — entirely from the apex (no functional
subdomains). The whole `liftmark.app` family is now **redirect-only**, kept alive
solely so old links and shipped-app deep-links don't break. Beta mirrors this:
**`beta.getlift.md`** is the all-in-one beta environment, and `beta.liftmark.app`
redirects to it.

> **Migration status (GH #248):** complete for both environments. The **prod**
> cutover (table below) is implemented — `getlift.md` serves everything;
> `liftmark.app` / `liftmd.app` / `workoutformat.liftmark.app` are redirect-only.
> The **beta** cutover is also live (`betaCutoverPhase: 'live'`): `beta.getlift.md`
> serves everything and `beta.liftmark.app` is 301/308 redirect-only (AASA
> excepted), with the e2e pipeline running against `beta.getlift.md`. The table
> rows describe the deployed end state.

The **one** exception to "liftmark.app redirects everything" is the AASA path:
Apple does NOT follow redirects when fetching `apple-app-site-association`, and
already-installed apps are pinned to `liftmark.app`, so `liftmark.app` MUST keep
serving its AASA (200) for those installs to retain Universal Links + password
autofill until they update. It is the sole thing still *served* from
`liftmark.app`.

| Domain | Role | Site pages (`/`, `/install.sh`, …) | API paths (`/validate`, `/v1/*`, `/version`) | `/.well-known/apple-app-site-association` |
|---|---|---|---|---|
| **`getlift.md`** | **Canonical (prod)** — serves everything | **Serves** (own CloudFront distribution; S3 `website/dist` + API proxy behaviors + spec/schemas) | **Serves** | **Serves** (200, `application/json`, no redirect) |
| **`liftmark.app`** | Legacy → redirect-only (AASA excepted) | **301 → `getlift.md`** (same path) | **308 → `getlift.md`** (method + body preserved; shipped apps replay then reauth) | **Serves** (200 — sole exception; Apple does NOT follow AASA redirects, old installs pinned here) |
| **`workoutformat.liftmark.app`** | Legacy spec alias → redirect | **301 → `getlift.md`** (path-preserving: `/spec.md` → `getlift.md/spec.md`) | 308 → `getlift.md` | 301 → `getlift.md` (no shipped app pins this host's AASA) |
| **`liftmd.app`** | Legacy short domain | **301 → `getlift.md`** (everything) | 301 → `getlift.md` | 301 → `getlift.md` |
| **`beta.getlift.md`** | **Beta (all-in-one)** | Serves | Serves | Serves |
| **`beta.liftmark.app`** | Legacy beta → redirect | **301 → `beta.getlift.md`** | **308 → `beta.getlift.md`** | 301 → `beta.getlift.md` (test installs only; reauth acceptable) |

### Mail for `getlift.md` (Migadu)

Mailboxes for `getlift.md` (e.g. `hello@getlift.md`) are hosted at **Migadu**;
the validator does NOT send mail as `getlift.md` (prod transactional mail goes
out via SES as `noreply@liftmark.app`, see Deployment), so Migadu is the sole
authorised sender for the apex and SPF can be strict (`-all`).

The mail records live in the `getlift.md` Route 53 zone and are published by
the `LmwfDnsFoundationStack` (`validator/cdk/dns-stack.ts`) from the `mail`
block on the domain's `VANITY_DOMAINS` entry (`validator/cdk/config.ts`). They
are the standard Migadu record set, all at TTL 3000s:

| Name | Type | Value |
|---|---|---|
| `getlift.md` | MX | `10 aspmx1.migadu.com.`, `20 aspmx2.migadu.com.` |
| `getlift.md` | TXT | `hosted-email-verify=<token>` (Migadu ownership proof) and `v=spf1 include:spf.migadu.com -all` — one record set, two values (Route 53 allows a single TXT set per name) |
| `_dmarc.getlift.md` | TXT | `v=DMARC1; p=quarantine;` |
| `key1`/`key2`/`key3._domainkey.getlift.md` | CNAME | `keyN.getlift.md._domainkey.migadu.com.` (DKIM, Migadu-rotated) |
| `autoconfig.getlift.md` | CNAME | `autoconfig.migadu.com.` (Thunderbird-style autoconfig) |
| `_autodiscover._tcp.getlift.md` | SRV | `0 1 443 autodiscover.migadu.com.` (Outlook autodiscover) |
| `_submissions._tcp.getlift.md` | SRV | `0 1 465 smtp.migadu.com.` |
| `_imaps._tcp.getlift.md` | SRV | `0 1 993 imap.migadu.com.` |
| `_pop3s._tcp.getlift.md` | SRV | `0 1 995 pop.migadu.com.` |

Invariants (covered by `validator/cdk/dns-stack.test.ts`):
- A domain with a `mail` block gets exactly this record set in its own zone;
  a domain without one gets no mail records (`liftmd.app` stays mail-less).
- The apex TXT set carries both the verify token and the SPF string, and the
  SPF string ends in `-all`.
- No mail record is ever created for a domain whose `VANITY_DOMAINS` entry
  lacks `mail` — adding Migadu to another domain is a config change only.

The DNS foundation stack is a dependency of `LmwfProdValidatorStack`, so the
`deploy-prod` CI stage rolls it out on every push to `main` (CDK deploys
dependency stacks unless `--exclusively`). Mail record changes therefore ship
through the normal PR → merge → prod deploy path; `make diff-dns` /
`make deploy-dns` (from `validator/`, prod SSO profile) exist to preview or
apply the stack on its own without bundling the app.

### CloudFront WAF (body-size policy)

The CloudFront-scoped WAFv2 web ACL (`lmwf-<env>-cloudfront`, defined in
`validator/cdk/edge-stack.ts`) runs AWS managed rule groups (CommonRuleSet,
KnownBadInputs, IpReputation) plus per-IP rate limits. Two settings exist
specifically so legitimate large request bodies are **not blocked at the edge**:

- **`SizeRestrictions_BODY` is overridden to `Count`** in the CommonRuleSet.
  Its default action blocks any body > 8 KB, which silently 403s a completed
  workout push (`POST /v1/workouts/outbox`) — a real session is ~19 KB+ — at
  CloudFront, *before* the request reaches API Gateway (so it never appears in
  the API access log, and the iOS client used to drop it as a "forbidden"
  error). The route enforces its own 1 MB body cap server-side and the
  rate-based rules still bound abuse, so demoting this rule to Count is safe.
- **`associationConfig.requestBody.CLOUDFRONT.defaultSizeInspectionLimit = KB_64`**
  so the remaining managed rules (SQLi/XSS/etc.) still inspect realistic
  payloads instead of letting large bodies past uninspected.

The matching client guard (treat an edge/WAF 403 as transient, never drop the
queued workout) is specified in [workout-outbox.md](workout-outbox.md).

The CFN execution role for the **us-east-1** edge stack therefore needs WAFv2
write permissions (`wafv2:Get/Create/Update/DeleteWebACL`, tag + logging-config
actions); these live in `LmwfCdkDeployPolicyExtra` (`deploy-policy-extra.json`),
attached to **both** region exec roles by `iam/refresh-deploy-policy.sh`.

The same extra policy grants `lambda:PublishLayerVersion` / `GetLayerVersion` /
`DeleteLayerVersion` on the `BucketDeployment`'s AWS CLI layer
(`layer:SiteContentsAwsCliLayer*`, a CFN-generated name with no stack prefix).
Every `aws-cdk-lib` upgrade that bumps the bundled AWS CLI publishes a new layer
version; without this the validator stack update fails with AccessDenied (seen on
the #518 Node 24 upgrade). `cdk/deploy-policy.test.ts` checks both policy files
for unique statement IDs (IAM rejects duplicates) and for this layer grant.

Redirect semantics:

- **Site pages** (GET) redirect **301 (permanent)** to the canonical host, path
  preserved.
- **API paths** (`/validate`, `/v1/*`, `/version`) redirect **308 (permanent,
  method + body preserved)** rather than 301/302 — a 301/302 on a `POST` lets the
  client downgrade to `GET` and drop the body, which would break a shipped app's
  workout push. With 308 the shipped iOS app replays the exact request to
  `getlift.md`; because session/refresh cookies are scoped per-host it then
  reauthenticates against the canonical host (accepted — see GH #248).
- **AASA** (`/.well-known/apple-app-site-association`) is the **one path NOT
  redirected on `liftmark.app`**: Apple does not follow redirects for it, so it
  keeps serving 200 for already-installed apps pinned to `liftmark.app`. Every
  other `liftmark.app` path — and *all* paths on `liftmd.app` / `beta.liftmark.app`
  / `workoutformat.liftmark.app` — redirects.
- Per-path redirect/exclusion is implemented as a CloudFront Function (not a
  second `BucketDeployment` / Lambda@Edge — see the BucketDeployment layer-limit
  constraint in the AASA section of `password-manager.md`).

## Deployment
- Runtime: Node.js 24 on AWS Lambda (arm64); the bundle is built with esbuild `--target=node24`
- Every Lambda in every synthesized stack — including CDK-internal handlers such as the
  `crossRegionReferences` export writer/reader — must run on a runtime AWS still supports
  (Node.js ≥ 24, Python ≥ 3.12). CDK-internal handler runtimes are pinned by the
  `aws-cdk-lib` version, so moving them means upgrading `aws-cdk-lib`. Enforced by
  `validator/cdk/lambda-runtimes.ts` (unit-tested in `lambda-runtimes.test.ts`) and run
  against the synthesized templates by `make check-runtimes` in the CI `build` job.
- Infrastructure: AWS CDK (`validator/cdk/`) — edge stack (us-east-1: hosted zone, ACM cert, CLOUDFRONT-scoped WAFv2 web ACL) + main stack (Lambda, HTTP API, DynamoDB, CloudFront, DNS, alarms). In prod the canonical `getlift.md` distribution serves the site + API + spec + schemas, while the `liftmark.app` / `liftmd.app` / `workoutformat.liftmark.app` distributions handle the redirect topology above (liftmark.app's distribution additionally serves the AASA exception). Beta serves everything from `beta.getlift.md`, with `beta.liftmark.app` redirecting to it.
- The public `/validate` and `/version` endpoints require no authentication; the `/v1/*` auth/PAT/workout routes are bearer-authenticated (session JWT or PAT)

### `ai-fn` Lambda (AI plan editing)

The API is served by **two** Lambda functions behind the same HTTP API:

| Function | Entry (bundle) | Routes | Memory / timeout | Why |
|---|---|---|---|---|
| `ValidatorFunction` | `dist/handler.js` (`src/handler.ts` → `src/app.ts`) | `/validate`, `/version`, `/v1/{proxy+}` | 256 MB / 10 s | Everything except AI. |
| `AiFunction` (`ai-fn`) | `dist/handler-ai.js` (`src/handler-ai.ts` → `src/ai-app.ts`) | `/v1/ai/{proxy+}` (+ its own `/version`) | 512 MB / 29 s | One Amazon Bedrock round trip per request (p50 ≈ 6–10 s); isolating it keeps the validator's 10 s timeout and alarms meaningful. The HTTP API integration cap is 30 s. |

- Both are built from the same source by `make bundle` (two esbuild entry points into one `dist/` asset, plus `dist/data/ai-plan-edit-system-prompt.md`). Both share `src/base-app.ts` (request-id middleware + `GET /version`) and the same environment (tables, JWT secret, SMTP, deploy metadata); `ai-fn` additionally gets `AI_MODEL_ID`, `AI_DAILY_LIMIT`, `AI_MAX_OUTPUT_TOKENS`, `AI_MODEL_TIMEOUT_MS` (CDK context `aiModelId` / `aiDailyLimit` / `aiMaxOutputTokens` / `aiModelTimeoutMs`, defaults `us.amazon.nova-2-lite-v1:0` / 20 / 4000 / 24000).
- Route precedence: HTTP API matches the most specific route, so `/v1/ai/{proxy+}` → `ai-fn` wins over `/v1/{proxy+}` → validator. CloudFront needs no change (`/v1/*` already proxies to the API origin).
- IAM: `ai-fn` may read `users` / `entitlements`, read-write `pat_tokens` (last-used stamp) and `ai_usage`, and call `bedrock:InvokeModel` + `bedrock:InvokeModelWithResponseStream` on the configured foundation model (`arn:aws:bedrock:*::foundation-model/<id>`) and, for `us.`/`eu.`/`apac.`/`global.` ids, the account's inference profile (`arn:aws:bedrock:<region>:<account>:inference-profile/<id>`). Extra ARNs via context `aiExtraModelArns=a,b`. Model access (Amazon Nova) must be enabled in the account's Bedrock console per env; the deploy does not do that.
- Observability: own log group, `AiLambdaErrorAlarm` (> 5 errors / 5 min), `AiLambdaDurationAlarm` (p95 > 20 s), `AiLambdaThrottleAlarm`; audit line `ai_plan_edit` with token counts only. Optional monthly AWS Budgets cost budget on the Bedrock service (`aiBudgetUsd` / `aiBudgetEmail` context; see `ai-plan-editing.md`).
- Locally the main app also mounts `/v1/ai` so `npm run dev` and the Vitest suite exercise the route without a second server; in production only `ai-fn` serves it.

Contract and tests: `spec/services/ai-plan-editing.md` (Cloud API, Quota, Testing → Validator, Beta smoke) and `validator/tests/ai.test.ts`.

### Edge security controls
- **CORS**: explicit origin allowlist (no wildcard), derived per-env via `corsAllowedOrigins()` in `validator/cdk/config.ts` — the canonical serving origin (prod: `getlift.md`; beta: `beta.getlift.md`) and (beta only) the local Astro dev origin. The legacy `liftmark.app` hosts are *not* in the allowlist: browser requests there get redirected (308/301) to the canonical origin before any XHR, so they never originate a cross-origin request from a legacy host. `allowCredentials: true` so the SameSite refresh-token cookie flow works.
- **Security response headers**: a CloudFront `ResponseHeadersPolicy` is attached to every behavior — strict CSP (`default-src 'self'`, no `unsafe-inline`; inline site scripts load via CSP hashes), HSTS (1y, includeSubDomains, preload), `X-Content-Type-Options: nosniff`, `X-Frame-Options: DENY` + `frame-ancestors 'none'`, `Referrer-Policy: strict-origin-when-cross-origin`.
- **WAF**: CLOUDFRONT-scoped WAFv2 web ACL (in the us-east-1 edge stack, wired to the distribution via `crossRegionReferences`) — AWS managed rule groups (Common, KnownBadInputs, AmazonIpReputationList), a broad per-IP rate limit, and a stricter per-IP rate-based rule scoped to `/v1/auth/*` to blunt credential stuffing. Per-account application lockout is a deferred follow-up (needs a DDB counter table).
- **Access logging**: the HTTP API stage writes a JSON access log (source IP, route, status, auth subject/principal) to CloudWatch Logs.
