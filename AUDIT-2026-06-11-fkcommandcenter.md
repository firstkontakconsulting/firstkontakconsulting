# FK Command Center — Production Audit (2026-06-11)

Audit of fleetcommandcenter.pro covering architecture, orchestration, code health,
and a postmortem of live errors. Sources: live site inspection, Sentry
(`firstkontak-consulting-inc/fk-command-center`), PostHog error tracking +
analytics (project 421842), and the landing-page deliverable in this repo.

The app source lives in `mauricegoring/fkcommandcenter` and was not reachable
from this session — every fix below that touches app code includes the exact
change to make there.

---

## Architecture (as observed from production)

- **Frontend:** single-document SPA at `/app` — 2.1MB HTML with ~29k lines of
  inline, unminified JS. No build pipeline, no source maps (PostHog stack
  traces show "Invalid source map" on every frame).
- **Offline/caching:** custom service worker (`/sw.js`) with manually
  version-bumped caches (v1.0.41 as of 2026-06-01); the SW comment header
  doubles as the release changelog.
- **Backend:** Node/Express (per `posthog-node` server errors) on Railway,
  Supabase (auth/data), Stripe Checkout, Cloudflare in front, plus a
  Cloudflare Worker fallback (`fkcc-fallback.mauricegoring.workers.dev`).
- **Landing:** static ~62KB page at `/` (shipped from this repo's
  `fcc-landing-deliverable/` — confirmed live), SPA at `/app`, correct
  robots.txt, og-image/logo fixed. The June 10 SEO rebuild is fully deployed. ✅
- **Observability:** Sentry + PostHog error tracking + web vitals, CSP, HSTS —
  genuinely good coverage for a product this stage.

## Postmortem — what production telemetry shows

Weekly $exception volume ramped 43 → 77 → 320 → 178 over the last month while
the app has only 2–4 logins/week. Rage clicks went from ~0 to 52 → 61/week,
**concentrated on `/`**, starting the week of May 31 — the week the
landing/app split shipped.

### P0-1 — Maintenance save throws; users click into the void
`ReferenceError: currentTab is not defined`, stack `onclick → saveMaint`
(inline script line ~28945). Recurs across 4 fingerprints, multiple users;
one authenticated user (`FK-F69E-3B61-DBB2`) hit it 4 times in 16 minutes on
2026-06-09 trying to save a maintenance record. The current production bundle
still contains the bad line:

```js
if (currentTab === 'dashboard' && typeof renderDashboard === 'function') {
```

`currentTab` is not defined in that scope, so `saveMaint()` throws — no save
confirmation, no error toast, hence the rage clicks.

**Fix (app repo):** define/import the actual current-tab state or guard it:
`if (typeof currentTab !== 'undefined' && currentTab === 'dashboard' && ...)`.
Audit the bundle for other bare `currentTab` references. Add a try/catch with
a user-visible error toast around all save handlers so a thrown refresh-step
never looks like a dead button.

### P0-2 — Stale service-worker clients are serving the OLD app at `/`
The `currentTab` errors and rage clicks report `$current_url =
fleetcommandcenter.pro/` — but `/` is now a 700-line static landing page.
Those users' service workers are serving the **cached pre-split 2MB app** at
`/`. The SW changelog itself documents the consequence: clients pinned to old
caches "keep computing the old (over-stated) numbers" — i.e. **stale clients
produce wrong tax math**, which is existential for a tax product. Sentry also
shows the SW update path failing (502 fetching sw.js, 6 days ago) — when that
happens, stale clients stay stale.

**Fix (app repo):**
1. Scope the SW to `/app` (register with `{ scope: '/app' }`, serve sw.js
   from a path that limits scope, or use the `Service-Worker-Allowed` header).
2. Ship a self-destructing update at the root scope: a root-scope sw.js that
   calls `registration.unregister()` + deletes all caches + `clients.claim()`
   so legacy clients recover on next visit.
3. Make `/sw.js` failure-proof: it must never 502 (serve it from Cloudflare /
   the Worker fallback with stale-while-revalidate).
4. Add a version handshake: app boot compares its build version against
   `/api/whoami` (or a `/version` endpoint) and force-reloads + busts caches
   on mismatch, so tax-math fixes reach clients deterministically instead of
   depending on SW luck.

### P0-3 — Bot scans turn into server errors
128+ `URIError: Failed to decode param '/.env%80'` (and `%ec` variants) from
Express: bots probing for `.env` with malformed percent-encoding crash route
decoding into 500-path errors instead of 404s. Burns error budget and pages
you for noise.

**Fix (app repo):** early middleware that catches `URIError` from
`decodeURIComponent` and returns 400/404 silently; explicitly 404 dotfile
paths (`/.env*`, `/.git*`); confirm no env file is servable. Then mark the
Sentry/PostHog issues resolved.

## P1 — fix soon

- **Demo flow bug:** `TypeError: Cannot read properties of null (reading
  'value')` in `(demo)` (Sentry FK-COMMAND-CENTER-3, Seer: high
  actionability). The no-signup demo is the top marketing CTA — a null deref
  there costs conversions. Reproduce via the sample-fleet flow.
- **file:// service-worker noise:** 383 occurrences / 3 users of SW
  registration from `file:///` — guard registration with
  `if (location.protocol === 'https:')`.
- **web-vitals crash on old browsers:** `this.o.at is not a function`
  (Array.prototype.at, web-vitals@5.1.0) — feature-detect or polyfill `.at`,
  or wrap web-vitals init in try/catch.
- **No source maps:** every PostHog stack frame fails to resolve. Even without
  a bundler, emitting the inline JS as a versioned external file + source map
  would make every future incident debuggable.
- **Noise filters:** ignore `ResizeObserver loop completed…` in
  Sentry/PostHog; it's a benign browser quirk.
- **Typo domain (`fkcommandcenter.pro`):** now serves a 65-byte stub at `/`
  but previously served the app + SW (Sentry shows a SW 502 against it).
  Make it a pure 301 to the apex on every path, and serve the
  self-destructing sw.js there too so clients that installed a SW from the
  typo domain recover.

## P2 — architecture recommendations (non-urgent, high leverage)

1. **Introduce a minimal build step** (esbuild): split the 29k-line inline
   script into modules, minify, emit source maps, version the output. This
   single change shrinks `/app`, makes errors debuggable, and ends the
   "line 28945" class of archaeology.
2. **Replace SW-comment changelog with real releases:** move the (excellent)
   wave notes into CHANGELOG.md + git tags; emit the version into Sentry
   `release` and PostHog `$exception_releases` so errors map to deploys.
3. **Error budget habit:** with traffic this small, any error with >1 user is
   a P1 by definition. The Sentry + PostHog setup is already good enough to
   run a weekly 10-minute triage: resolve, fix, or ignore-with-filter.

## Verification checklist (after fixes deploy)

```bash
curl -s https://fleetcommandcenter.pro/app | grep -c "currentTab"   # 0, or guarded
curl -sI https://fleetcommandcenter.pro/sw.js                        # 200 always
curl -sI "https://fleetcommandcenter.pro/.env%80"                    # 400/404, no 5xx
```

- PostHog: rage clicks on `/` trend to ~0; $exception weekly count back under ~50.
- Sentry: FK-COMMAND-CENTER-G/E resolved and not regressing.
- One stale client (any device that hasn't visited since May): visiting `/`
  shows the new landing, not the cached app.
