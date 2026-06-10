# fleetcommandcenter.pro — Landing Page SEO & Conversion Audit
*Audited 2026-06-10 against the live site.*

## What's already strong (keep it)

- **Meta layer is genuinely good.** Title, meta description, canonical, robots meta, full Open Graph and Twitter Card sets are all present and well-written.
- **Five JSON-LD blocks** — Organization, Person (founder), SoftwareApplication *with offers*, FAQPage, BreadcrumbList. FAQPage targeting "Is Turo worth it in 2026…" is exactly right for rich results.
- **Programmatic SEO pages exist**: `/best-turo-fleet-software`, five competitor `-alternative` pages, four blog posts, and `/calc` (a free tool = natural link magnet). This is the right strategy.
- **Headline is differentiated** ("Turo is worth it on four levels. Most hosts only see one.") — it targets the highest-volume question in the niche ("is Turo worth it") while framing the product.
- Security headers, HSTS, CSP, Cloudflare — all solid.

---

## P0 — Broken things costing you traffic today

### 1. og-image.png and logo.png don't exist
`https://fleetcommandcenter.pro/og-image.png` and `/logo.png` both return **the 2MB HTML page** (status 200, `text/html`) instead of an image. Every link shared on X, LinkedIn, iMessage, Slack, or Facebook shows a **blank/broken preview card**, and the Organization schema's logo is invalid.

**Fix:** Create a real 1200×630 PNG for OG and a square logo PNG, serve them at those exact paths, and verify:
```bash
curl -sI https://fleetcommandcenter.pro/og-image.png   # must say image/png
```
Then re-scrape with [X Card Validator](https://cards-dev.twitter.com/validator) and [LinkedIn Post Inspector](https://www.linkedin.com/post-inspector/).

### 2. The entire app ships inside the landing page (2MB HTML, 1.47MB inline JS)
The homepage is a single 2,026KB document containing the full SPA: 45 inline `<script>` blocks, 15 inline `<style>` blocks, ~551KB over the wire even with Brotli. Three consequences:

- **Core Web Vitals**: parsing/executing 1.5MB of JS on first paint wrecks LCP and INP — a confirmed ranking factor and a real bounce driver on mobile.
- **Index pollution**: Google sees ~80 headings that belong to the app UI, including extra `<h1>`s ("Command Center", "Access revoked", "Invoice", "${bizName}") and **raw JS template literals as page text** (e.g. `H2: ' + c.flag + ' ' + m.name + ' — Turo Tax Estimator'`). This dilutes the topical signal of your actual landing copy.
- **Crawl/render cost**: Googlebot has a render budget; a 2MB page with heavy JS gets rendered less often and less completely.

**Fix (the single highest-leverage change):** split the site.
- `/` → a lean static landing page (~100–200KB, zero app JS, one `<h1>`, all the current copy/schema).
- `/app` (or post-login route) → the SPA, with `<meta name="robots" content="noindex">`.
- Keep `/demo` linking into the app.
This alone fixes heading structure, CWV, and crawl budget simultaneously.

### 3. Your money pages are orphaned
The homepage links to none of your SEO pages. `/best-turo-fleet-software`, all five competitor-alternative pages, and the individual blog posts receive **zero internal links from `/`** — they're sitemap-only, which is the weakest possible signal. Internal links from the homepage are how authority flows.

**Fix:** add a footer block to the landing page:
- **Compare:** Best Turo Fleet Software · FleetIQO Alternative · FleetBold Alternative · Launch The Fleet Alternative · StandardFleet Alternative · Pocket Drives Alternative
- **Learn:** Turo Tax Strategy · Turo Bookkeeping App · Turo Fleet Management Software · Operating System for Turo Hosts
Also drop 1–2 contextual links in body copy (e.g., the bonus-depreciation section → `/blog/turo-tax-strategy`).

---

## P1 — Fix soon

4. **robots.txt sitemap URL is on the wrong domain**: it points to `https://fkcommandcenter.pro/sitemap.xml` (typo domain). It 301s to the right place, so it works, but make it exact: `Sitemap: https://fleetcommandcenter.pro/sitemap.xml`.
5. **www doesn't resolve.** `www.fleetcommandcenter.pro` has no DNS record — anyone typing `www.` gets an error. Add a DNS record + 301 to the apex in Cloudflare.
6. **Duplicate URL forms linked inconsistently**: the page links both `/terms` and `/terms.html`, `/privacy` and `/privacy.html`, plus `/disclaimer.html`. Pick the extensionless form, 301 the `.html` variants, update the links.
7. **5 `<img>` tags missing `alt`** (mostly app-side; goes away with the split, but fix the landing's founder photo at minimum: `alt="Maurice Goring, founder of FK Command Center, with his 22-vehicle Turo fleet"`).
8. **`cache-control: no-cache` on everything.** Fine for HTML; after the split, give static assets (`/js/*`, `/css/*`, images) `max-age=31536000, immutable` — you already version with `?v=1.0.135`.

---

## Making it exceptional (content & conversion)

9. **Social proof is the biggest conversion gap.** The founder story is excellent, but there are no customer voices. Add 2–3 real host testimonials with fleet size and a concrete number ("found $4,200 in missed deductions"). Once you have genuine reviews, add `aggregateRating` to the SoftwareApplication schema (don't fake it — Google penalizes review markup without visible reviews).
10. **Add VideoObject schema** for the 1-minute founder demo video — eligible for video rich results on "is turo worth it" queries.
11. **Title tag test**: current is brand-first. Consider front-loading the category keyword: `Turo Host Tax & Fleet Software — FK Command Center` or keep the question hook: `Is Turo Worth It? The Tax-Strategic OS for Turo Hosts`. Your `/calc` page already does this well.
12. **LCP element**: after the split, make sure the hero headline (text) is the LCP, founder photo gets explicit `width`/`height` and `loading="lazy"` if below the fold, and Google Fonts are loaded with `font-display: swap` + preconnect.
13. **Urgency mechanics**: the "21 days only / $497 lifetime" deadline (July 24) is good — make sure the date actually expires server-side; evergreen fake countdowns get screenshotted on Reddit in this exact niche.
14. **Measure**: after the split, run PageSpeed Insights and watch Search Console → Core Web Vitals + the Page Indexing report for the alternative pages.

## Suggested order of work
1. Fix og-image.png + logo.png (30 min, immediate visible win)
2. Fix robots.txt sitemap line + www DNS redirect (15 min)
3. Split landing from app (the big one)
4. Footer internal-link blocks to the 10 SEO pages
5. Testimonials + VideoObject schema
6. URL canonicalization (.html variants), alt text, asset caching
