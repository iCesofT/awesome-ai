# Performance Review Checklist

Load this file when the Performance axis of a review needs more depth than the
one-paragraph summary in the main skill. Language-agnostic; annotate with
stack-specific tools where noted.

For deep profiling and optimization work (not just review), pair this with
`performance-optimization` (`03-development-performance-optimization`).
For Java-specific smells (stream misuse, boxing, regex compilation), pair with
`performance-smell-detection` (`03-development-performance-smell-detection`).

---

## Database Access

- [ ] No N+1 query pattern — a loop that issues one query per iteration instead
      of a single batched/joined query
- [ ] List endpoints paginate; nothing returns an unbounded result set
- [ ] Queries used in hot paths have a supporting index (check the query plan,
      not just assume the index exists)
- [ ] No `SELECT *` where only a few columns are needed on a wide table
- [ ] Transactions are as short as possible — no external I/O (HTTP calls,
      email sends) held inside a DB transaction
- [ ] Connection pool usage is bounded; no unbounded connection creation per request

## Caching

- [ ] Expensive, repeatable computations (external API calls, heavy queries,
      re-parsed config) are cached rather than recomputed per request
- [ ] Cache entries have an explicit TTL or invalidation path — no cache that
      can only grow or never refresh
- [ ] Cache keys include every dimension that affects the cached value (tenant
      ID, locale, permission level) — a missing dimension is a data-leak bug,
      not just a performance one

## Concurrency & Async

- [ ] I/O-bound work (network calls, file access, DB queries) uses
      async/non-blocking APIs where the runtime supports it, instead of blocking
      a thread that could serve other requests
- [ ] Independent I/O operations run concurrently (parallel fetch/gather)
      rather than sequentially awaited one after another
- [ ] No synchronous call to a slow external service on a path that blocks the
      main/UI thread or a request-handling thread pool

## Hot Path Discipline

- [ ] No large object allocation, regex compilation, or JSON
      (de)serialization of large payloads inside a loop that runs per-request
      or per-item — hoist it out or cache it
- [ ] Logging in hot paths uses lazy/guarded evaluation (don't build an
      expensive log message string when the log level would discard it)
- [ ] No unnecessary data copying (full-array copies, deep clones) when a
      view/slice/reference would do

## Frontend / Client-Side (when applicable)

- [ ] No unnecessary re-renders — memoization or equivalent applied where a
      component re-renders on every parent update despite unchanged props
- [ ] Bundle size impact of new dependencies is checked, not assumed negligible
- [ ] Images and static assets are sized/compressed appropriately for their
      largest rendered size
- [ ] Above-the-fold content doesn't wait on non-critical JS/CSS

## Load & Scale Sanity Check

- [ ] The change was reasoned about at expected production scale, not just
      the size of the local dev dataset
- [ ] Any new synchronous fan-out (one request triggering N downstream calls)
      has a bound on N or runs concurrently with a timeout
- [ ] Background jobs / batch processing have a way to run incrementally
      rather than loading an entire table into memory at once

## Severity Guide for Performance Findings

| Finding | Severity |
|---|---|
| N+1 query on a list endpoint with unbounded pagination | Important — fix before merge |
| Missing index causing a full table scan on a hot query | Important — fix before merge |
| Synchronous external call blocking a request thread | Important, unless the endpoint is genuinely low-traffic |
| Missing memoization on an infrequently-rendered component | Nit/Consider |
| Slightly larger bundle from a well-justified new dependency | Consider — note it, don't necessarily block |

## Quantifying Findings

Prefer a number over a feeling: "this N+1 adds one query per item — at 200
items in the list that's 200 extra round-trips, roughly 50ms each" is more
actionable than "this could be slow." When the cost is genuinely unknown,
say so explicitly rather than guessing a number.
