# Filetile counters

This service retains website totals and legacy Mac clients. From 0.38.4, the shared Products Insights service receives opt-in app and daily browser channel counts. See docs/GUIDE.md for consent, data categories and limits.

The Pages entry point forwards to a Worker over a service binding. Only
the Worker has the D1 binding. There is no public read route. Neither
client contains a Cloudflare credential. The private dashboard uses an
authenticated D1 query outside this repository.

- Website: page/language, broad referrer class and explicit interactions.
  Respect the footer preference, Do Not Track and Global Privacy Control.
- Legacy Mac: disabled by default. A first opt-in or exact day-7/day-30 return
  also increments active in the same SQL statement. A failed request is
  not retried. Counts are approximate, not verified installs or people.
- Reviews: only submitted GitHub issues with the [Review] title prefix
  count as reviews. The optional first line is Rating: N/5. A review
  click only opens a draft. Obtain permission before publishing quotes.
- D1 retains aggregate counts for 400 UTC dates. A daily cron prunes old
  rows. Local aggregate exports may be kept longer.

Run `node metrics/test.mjs` with Node 22.13+ to exercise the handler
against in-memory SQLite without contacting production.

## Maintainer deployment

Use Wrangler with an authenticated account. Copy wrangler.example.json
to .build/metrics/wrangler.json and fill in the local D1 database ID.
Apply schema.sql once via D1. Deploy the Worker with that config. Copy
pages/config.example.json to pages/wrangler.json and deploy from
metrics/pages with Wrangler Pages, production branch main. Keep the
worker private and the gateway bound to the same service. Do not commit
local account settings, database exports or dashboard snapshots.

For an independent deployment, replace the client endpoint in both
docs/metrics.js and Filetile/Insights.swift and Filetile/UsageCounts.swift, update the site origin
and base path, and review the disclosures before distributing.
