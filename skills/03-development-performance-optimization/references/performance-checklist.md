# Performance Checklist, Commands & Anti-Pattern Reference

Load this file for the checklist form of the optimization workflow, quick
profiling commands per stack, and a scannable anti-pattern table — the main
skill file (`SKILL.md`) has the narrative walkthrough and worked examples.

---

## Pre-Optimization Checklist

Before touching code:

- [ ] A baseline measurement exists (specific numbers, not a feeling)
- [ ] The bottleneck has been identified with profiling data, not assumed
- [ ] The performance requirement is explicit (an SLA, a budget, a Core Web
      Vitals threshold) — "make it faster" without a target never finishes
- [ ] It's confirmed this isn't premature optimization (no evidence of a
      problem yet = don't optimize yet)

## Profiling Commands by Stack

### Node.js / TypeScript

```bash
# CPU profile
node --prof app.js
node --prof-process isolate-*.log > processed.txt

# Flame graph
npx clinic flame -- node app.js

# Bundle analysis
npx vite-bundle-visualizer
npx webpack-bundle-analyzer stats.json
```

### Java / JVM

```bash
# Async-profiler flame graph
./profiler.sh -d 30 -f flamegraph.html <pid>

# JFR (Java Flight Recorder) — low overhead, safe for production
java -XX:+FlightRecorder -XX:StartFlightRecording=duration=60s,filename=recording.jfr -jar app.jar

# Heap dump on demand
jcmd <pid> GC.heap_dump heap.hprof

# GC pause analysis
java -Xlog:gc*:file=gc.log -jar app.jar
```

### Python

```bash
# CPU profile
python -m cProfile -o profile.out app.py
python -m pstats profile.out

# Line-level profiling
pip install line_profiler
kernprof -l -v app.py

# Memory profiling
pip install memory_profiler
python -m memory_profiler app.py
```

### Database (PostgreSQL / MySQL)

```sql
-- Query plan (Postgres)
EXPLAIN (ANALYZE, BUFFERS) SELECT ...;

-- Query plan (MySQL)
EXPLAIN ANALYZE SELECT ...;

-- Slow query log (MySQL)
SET GLOBAL slow_query_log = 'ON';
SET GLOBAL long_query_time = 0.2;  -- log queries over 200ms
```

### Frontend

```bash
# Lighthouse CLI
npx lighthouse https://example.com --view

# Lighthouse CI (for regression gating)
npx lhci autorun

# Bundle size gate
npx bundlesize --config bundlesize.config.json
```

## Anti-Pattern Quick Reference

| Anti-Pattern | Where It Hides | Fix |
|---|---|---|
| N+1 query | Loop issuing one query per iteration | Batch query / join / `include` / `JOIN FETCH` |
| Unbounded fetch | `findMany()` / `SELECT *` with no limit | Pagination, `LIMIT`/`OFFSET` or cursor-based paging |
| Missing index | Query plan shows a sequential/full scan on a filtered or joined column | Add an index matching the query's WHERE/JOIN/ORDER BY |
| Synchronous I/O on a hot path | Blocking HTTP/DB call inside a request handler thread | Async/non-blocking client, or move off the request thread |
| No caching on expensive reads | Recomputing or refetching the same rarely-changing data every call | `@Cacheable`, in-memory TTL cache, HTTP `Cache-Control` |
| Unmemoized derived UI state | Recomputed on every render regardless of inputs | `useMemo`/`React.memo`, computed properties with memoization |
| Render-blocking resources | Synchronous `<script>`/`<link>` in `<head>` | `defer`/`async`, critical CSS inline, code splitting |
| Unsized images | `<img>` without `width`/`height` | Set explicit dimensions to reserve layout space (fixes CLS) |
| Regex/JSON work in a loop | Recompiling a regex or reparsing JSON per iteration | Hoist compilation out of the loop, parse once |
| GC pressure from short-lived objects | Large object churn in a hot path (JVM, Node) | Reuse buffers/objects, reduce allocation in the loop body |
| Chatty network calls | Many small sequential requests instead of one batched call | Batch endpoint, GraphQL/BFF aggregation, `Promise.all`/`TaskGroup` |

## Post-Optimization Checklist

- [ ] After-measurement exists and is compared against the baseline
      (specific numbers: "340ms → 85ms p95", not "feels faster")
- [ ] The fix targets the bottleneck that was actually measured, not a
      guessed one
- [ ] No behavioral regression — existing tests still pass
- [ ] A regression guard is in place where practical: a performance test,
      a CI budget check, or a monitoring alert on the metric that regressed
- [ ] The change was profiled again after the fix to confirm no new
      bottleneck was introduced (fixing one bottleneck often surfaces the next)

## Backend Latency Budget Template

```
p50 target: <  50ms
p95 target: < 200ms
p99 target: < 500ms

Breakdown for a typical read endpoint:
  Network/TLS handshake  ~5-20ms   (amortized by keep-alive/HTTP2)
  App routing/middleware ~1-5ms
  DB query               ~5-50ms   (needs an index; watch this first)
  Serialization          ~1-5ms
  ─────────────────────────────────
  Total (p50)            ~15-80ms
```

Use this as a starting shape for a budget conversation, not a universal
target — actual numbers depend on the service's SLA and traffic profile.
