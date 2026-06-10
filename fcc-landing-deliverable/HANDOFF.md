# FK Command Center — Landing Page Rebuild: Handoff Instructions

**For:** Claude Code session running in `mauricegoring/fk-command-center`
**From:** SEO audit + rebuild session (June 10, 2026)
**Context:** fleetcommandcenter.pro currently serves the landing page and the entire app
as one ~2MB HTML document. This package contains a rebuilt static landing page and
fixed assets. Apply the steps below in order.

## What's in this package

| File | Purpose |
|---|---|
| `landing/index.html` | Rebuilt static landing page (~55KB, self-contained, zero external JS) |
| `landing/robots.txt` | Fixed robots.txt (corrects the `fkcommandcenter.pro` typo-domain sitemap URL, adds `/app` disallow) |
| `landing/og-image.png` | 1200×630 social share card — **currently missing in production** (the URL serves HTML) |
| `landing/logo.png` | 512×512 logo referenced by Organization JSON-LD — also currently missing |
| `SEO-AUDIT.md` | Full audit with rationale for every change |

## Step 1 — Ship the missing images (do this first, 10 min)

`https://fleetcommandcenter.pro/og-image.png` and `/logo.png` currently return the
HTML page (200, `text/html`). Every social share shows a broken card.

1. Copy `landing/og-image.png` and `landing/logo.png` into the static assets directory
   so they're served at `/og-image.png` and `/logo.png`.
2. Verify: `curl -sI https://fleetcommandcenter.pro/og-image.png` must return `image/png`.
3. These are programmatically generated placeholders in brand colors — fine to ship now,
   replace later with designed versions (keep 1200×630 for OG).

## Step 2 — Split the landing page from the app (the big one)

Goal: `/` serves the lean static landing page; the SPA moves to `/app`.

1. Serve `landing/index.html` at `/` as a static file. Do NOT inline the app into it.
2. Serve the existing SPA at `/app`. Add `<meta name="robots" content="noindex">` to the
   app's HTML — it must not compete with the landing page in the index.
3. Keep `/demo` working (it can route into the app with the sample-fleet flag).
4. **Checkout wiring:** the rebuilt landing links pricing CTAs as URL params instead of
   the app's inline `openCheckoutModal()`:
   - `/app?checkout=lifetime`
   - `/app?checkout=operator&cycle=monthly`
   - `/app?checkout=fleet_trial&cycle=monthly`, `/app?checkout=fleet&cycle=monthly`
   - `/app?checkout=empire&cycle=monthly`
   - `/app?checkout=empire_concierge`, `/app?checkout=exit_toolkit`
   On app boot, read `checkout` (+ optional `cycle`) from the query string and call
   `openCheckoutModal(plan, cycle)`. If the user isn't signed up yet, route through the
   existing signup-then-checkout flow.
5. "Sign In" on the landing nav points to `/app`.
6. Redirect any legacy anchors (e.g. `/#pricing` deep links keep working since the
   landing has its own `#pricing` section).
7. **Preserve analytics:** the static landing intentionally ships without Sentry/PostHog.
   If landing-page analytics are wanted, add ONLY the PostHog snippet (async, after load)
   — do not reintroduce the app bundle.

## Step 3 — Deploy robots.txt

Replace the current robots.txt with `landing/robots.txt`. The current one points its
Sitemap line at `fkcommandcenter.pro` (typo domain — it 301s, but should be exact).

## Step 4 — Infra fixes (Cloudflare / Railway)

1. **www:** `www.fleetcommandcenter.pro` has no DNS record. Add a Cloudflare record for
   `www` and a 301 redirect rule → apex.
2. **Duplicate URLs:** the old page links both `/terms` and `/terms.html`, `/privacy` and
   `/privacy.html`, plus `/disclaimer.html`. 301 the `.html` variants to the extensionless
   form. (The rebuilt landing already links only extensionless forms.)
3. **Caching:** after the split, set `Cache-Control: public, max-age=31536000, immutable`
   on `/js/*`, `/css/*`, and image assets (they're already version-stamped with `?v=`).
   Keep HTML at `no-cache`.

## Step 5 — Verify (after deploy)

```bash
curl -sI https://fleetcommandcenter.pro/og-image.png | grep -i content-type   # image/png
curl -s https://fleetcommandcenter.pro/ | wc -c                               # ~55-60KB, not 2MB
curl -s https://fleetcommandcenter.pro/ | grep -c '<h1'                       # exactly 1
curl -s https://fleetcommandcenter.pro/robots.txt | grep Sitemap              # fleetcommandcenter.pro
```

Then:
- Run the homepage through https://pagespeed.web.dev/ — expect a large LCP/TBT improvement.
- Validate structured data: https://search.google.com/test/rich-results (expect
  Organization, Person, SoftwareApplication, FAQPage, VideoObject, BreadcrumbList).
- Re-scrape share cards: X Card Validator + LinkedIn Post Inspector.
- In Google Search Console: request re-indexing of `/`, watch Core Web Vitals report.

## What changed vs. the old landing section (content is otherwise verbatim)

- **One `<h1>`** ("Turo is worth it on four levels...") — the old page had 8+ from app UI.
- **NEW: VideoObject JSON-LD** for the founder demo (https://youtu.be/y4_5ubDcrKA).
- **NEW: footer "Compare" + "Learn" link blocks** — the homepage previously linked to ZERO
  of the 10 SEO pages in the sitemap (competitor alternatives + blog posts). These were
  orphaned. Also added 3 contextual in-body links to blog posts.
- **NEW: `image` property** on Person JSON-LD (founder photo).
- Founder photo gets descriptive `alt`, explicit `width`/`height`, `loading="lazy"`.
- Google Fonts loaded with `display=swap` + preconnect (was missing Syne/DM Sans in the
  `<link>` — they were inlined somewhere in the 2MB bundle).
- FAQ uses native `<details>` (no JS), all 11 Q&As match the FAQPage schema verbatim.
- Countdown is 10 lines of inline JS with a static fallback ("21 days").
- All checkout CTAs are crawlable `<a>` links instead of `<button onclick>`.

## Deliberately NOT done (decisions for Maurice)

- **Testimonials:** biggest remaining conversion gap. The page has no customer voices.
  When real ones exist, add a section after "pain/fix" and ONLY then add
  `aggregateRating` to the SoftwareApplication schema.
- **Title tag A/B:** kept the existing title. Alternative worth testing:
  `Is Turo Worth It? The Tax-Strategic OS for Turo Hosts | FK Command Center`.
- The dashboard preview is a simplified static mock (matching demo numbers). If you want
  the fancier animated version, rebuild it as static HTML/CSS — never by re-including app JS.
