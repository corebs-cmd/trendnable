// Caller check for functions that only pg_cron or another server may call.
//
// The caller must send one of this project's secret keys, either as the
// `apikey` header or as `Authorization: Bearer <key>` (pg_cron sends both).
// A JWT, the anon key or a publishable key is refused.
//
// Accepted keys:
//   - every key in SUPABASE_SECRET_KEYS (hosted: JSON object {name: key})
//   - SUPABASE_SECRET_KEY (local CLI single-key setup)
//   - SUPABASE_SERVICE_ROLE_KEY (legacy JWT). Kept so the cron rollback in
//     supabase/README-cron-auth.md keeps working. Remove this line when the
//     legacy API keys are disabled.
//
// Keys are compared as SHA-256 digests with a constant-time loop, so the
// response time does not reveal how much of a guess was right.

const encoder = new TextEncoder();

function allowedSecrets(): string[] {
  const keys: string[] = [];
  const json = Deno.env.get('SUPABASE_SECRET_KEYS');
  if (json) {
    try {
      const parsed = JSON.parse(json);
      if (parsed && typeof parsed === 'object') {
        for (const value of Object.values(parsed)) {
          if (typeof value === 'string' && value.length > 0) keys.push(value);
        }
      }
    } catch {
      // Ignore a malformed value; the other sources still apply.
    }
  }
  for (const name of ['SUPABASE_SECRET_KEY', 'SUPABASE_SERVICE_ROLE_KEY']) {
    const value = Deno.env.get(name);
    if (value) keys.push(value);
  }
  return keys;
}

async function sha256(value: string): Promise<Uint8Array> {
  return new Uint8Array(await crypto.subtle.digest('SHA-256', encoder.encode(value)));
}

function constantTimeEqual(a: Uint8Array, b: Uint8Array): boolean {
  if (a.length !== b.length) return false;
  let diff = 0;
  for (let i = 0; i < a.length; i++) diff |= a[i] ^ b[i];
  return diff === 0;
}

export async function isTrustedCaller(req: Request): Promise<boolean> {
  const presented: string[] = [];
  const auth = req.headers.get('Authorization') ?? '';
  if (auth.startsWith('Bearer ')) presented.push(auth.slice(7).trim());
  const apikey = req.headers.get('apikey');
  if (apikey) presented.push(apikey.trim());

  const allowed = allowedSecrets();
  if (allowed.length === 0 || presented.length === 0) return false;

  const allowedDigests = await Promise.all(allowed.map(sha256));
  let ok = false;
  for (const candidate of presented) {
    if (candidate.length === 0) continue;
    const digest = await sha256(candidate);
    for (const expected of allowedDigests) {
      // No early return: every pair is compared.
      if (constantTimeEqual(digest, expected)) ok = true;
    }
  }
  return ok;
}

export function unauthorized(extraHeaders: Record<string, string> = {}): Response {
  return new Response(JSON.stringify({ error: 'Unauthorized' }), {
    status: 401,
    headers: { ...extraHeaders, 'Content-Type': 'application/json' },
  });
}
