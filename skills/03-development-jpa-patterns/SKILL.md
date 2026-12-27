---
name: jpa-patterns
description: JPA/Hibernate patterns for entity design, relationships, query optimization, transactions, auditing, indexing, pagination, and pooling in Spring Boot.
metadata:
  version: "1.3.0"
  domain: backend
  triggers: JPA, Hibernate, entity design, Spring Data, repository, N+1, fetch strategy, transactions, auditing, HikariCP, pagination, keyset, Window, ScrollPosition, Pageable, partitioning
  role: specialist
  scope: implementation
---

# JPA/Hibernate Patterns

Use for data modeling, repositories, and performance tuning in Spring Boot.

## When to Use

- Designing JPA entities and table mappings
- Defining relationships (@OneToMany, @ManyToOne, @ManyToMany)
- Optimizing queries (N+1 prevention, fetch strategies, projections)
- Configuring transactions, auditing, or soft deletes
- Setting up pagination, sorting, or custom repository methods
- Tuning connection pooling (HikariCP) or second-level caching

## Entity Design

```java
@Entity
@Table(name = "markets", indexes = {
  @Index(name = "idx_markets_slug", columnList = "slug", unique = true)
})
@EntityListeners(AuditingEntityListener.class)
public class MarketEntity {
  @Id @GeneratedValue(strategy = GenerationType.IDENTITY)
  private Long id;

  @Column(nullable = false, length = 200)
  private String name;

  @Column(nullable = false, unique = true, length = 120)
  private String slug;

  @Enumerated(EnumType.STRING)
  private MarketStatus status = MarketStatus.ACTIVE;

  @CreatedDate private Instant createdAt;
  @LastModifiedDate private Instant updatedAt;
}
```

Enable auditing:
```java
@Configuration
@EnableJpaAuditing
class JpaConfig {}
```

## Relationships and N+1 Prevention

```java
@OneToMany(mappedBy = "market", cascade = CascadeType.ALL, orphanRemoval = true)
private List<PositionEntity> positions = new ArrayList<>();
```

- Default to lazy loading; use `JOIN FETCH` in queries when needed
- Avoid `EAGER` on collections; use DTO projections for read paths

```java
@Query("select m from MarketEntity m left join fetch m.positions where m.id = :id")
Optional<MarketEntity> findWithPositions(@Param("id") Long id);
```

## Repository Patterns

```java
public interface MarketRepository extends JpaRepository<MarketEntity, Long> {
  Optional<MarketEntity> findBySlug(String slug);

  @Query("select m from MarketEntity m where m.status = :status")
  Page<MarketEntity> findByStatus(@Param("status") MarketStatus status, Pageable pageable);
}
```

- Use projections for lightweight queries:
```java
public interface MarketSummary {
  Long getId();
  String getName();
  MarketStatus getStatus();
}
Page<MarketSummary> findAllBy(Pageable pageable);
```

## Transactions

- Annotate service methods with `@Transactional`
- Use `@Transactional(readOnly = true)` for read paths to optimize
- Choose propagation carefully; avoid long-running transactions

```java
@Transactional
public Market updateStatus(Long id, MarketStatus status) {
  MarketEntity entity = repo.findById(id)
      .orElseThrow(() -> new EntityNotFoundException("Market"));
  entity.setStatus(status);
  return Market.from(entity);
}
```

## Pagination

Choose the strategy from the table's expected volume, not its current one. Size it at the planned retention horizon (rows today + growth).

| Table volume | Strategy | Spring Data type | Why |
|---|---|---|---|
| < 1M rows and bounded growth (catalogs, configuration, admin back-offices) | Offset | `Page<T>` + `Pageable` | Total count and jump-to-page are cheap at this size |
| ≥ 1M rows, or unbounded growth (movements, orders, events, audit, logs) | Keyset | `Window<T>` + `ScrollPosition` | `OFFSET n` reads and discards n rows and `count(*)` scans the whole filtered set; keyset costs the same on page 1 and page 10,000 |
| Hundreds of millions of rows / tens of GB, time-based retention, or slow `VACUUM` and reindex | Keyset on a partitioned table | `Window<T>` + `ScrollPosition` | Partition pruning limits each page to the partitions the cursor reaches, and retention becomes dropping a partition instead of a mass `DELETE` |

These thresholds are indicative; confirm them with `EXPLAIN (ANALYZE, BUFFERS)` on production-like data.

Both strategies are invalid without the index described for them below: an unindexed sort is a full scan plus an in-memory sort, whichever API wraps it.

### Page (< 1M rows)

```java
public interface MarketRepository extends JpaRepository<MarketEntity, Long> {
  Page<MarketEntity> findByStatus(MarketStatus status, Pageable pageable);
}

Page<MarketEntity> markets = repo.findByStatus(
    MarketStatus.ACTIVE,
    PageRequest.of(pageNumber, pageSize, Sort.by(Sort.Order.desc("createdAt"), Sort.Order.desc("id"))));
```

- Always sort by a unique tiebreaker (`id`) last, or rows repeat or vanish between pages
- Cap the page size: `spring.data.web.pageable.max-page-size=100`
- With `@Query` and joins, provide an explicit `countQuery` without fetch joins
- Required index: equality filters first, then the sort columns

```sql
CREATE INDEX idx_markets_status_created_id ON markets (status, created_at, id);
```

### Keyset (≥ 1M rows)

```java
public interface MovementRepository extends JpaRepository<MovementEntity, Long> {
  Window<MovementSummary> findFirst50ByAccountIdOrderByBookedAtDescIdDesc(
      Long accountId, ScrollPosition position);
}
```

```java
public record MovementCursor(Instant bookedAt, Long id) {

  public static ScrollPosition toPosition(String token) {
    if (token == null || token.isBlank()) {
      return ScrollPosition.keyset();
    }
    String[] parts = new String(Base64.getUrlDecoder().decode(token), StandardCharsets.UTF_8).split("\\|");
    return ScrollPosition.forward(Map.of("bookedAt", Instant.parse(parts[0]), "id", Long.parseLong(parts[1])));
  }

  public String encode() {
    return Base64.getUrlEncoder().withoutPadding()
        .encodeToString((bookedAt + "|" + id).getBytes(StandardCharsets.UTF_8));
  }
}
```

```java
@Transactional(readOnly = true)
public CursorPage<MovementSummary> list(Long accountId, String cursor) {
  Window<MovementSummary> window = repo.findFirst50ByAccountIdOrderByBookedAtDescIdDesc(
      accountId, MovementCursor.toPosition(cursor));
  String next = window.hasNext() && !window.isEmpty()
      ? new MovementCursor(window.getContent().getLast().getBookedAt(), window.getContent().getLast().getId()).encode()
      : null;
  return new CursorPage<>(window.getContent(), next);
}

public record CursorPage<T>(List<T> items, String nextCursor) {
  public <R> CursorPage<R> map(Function<? super T, ? extends R> mapper) {
    return new CursorPage<>(items.stream().<R>map(mapper).toList(), nextCursor);
  }
}
```

- The sort key must be unique: end it with `id`. Sort columns must be `NOT NULL`
- No total count and no jump to page N; expose an opaque `nextCursor` to clients
- A malformed cursor is a client error: map its decoding exceptions to `400` in the `@RestControllerAdvice`
- Dynamic filters: `JpaSpecificationExecutor.findBy(spec, q -> q.sortBy(sort).limit(50).scroll(position))`
- String `@Query` cannot return `Window`; write the predicate by hand, with the same index:

```java
@Query("""
    select m from MovementEntity m
    where m.accountId = :accountId
      and (m.bookedAt < :bookedAt or (m.bookedAt = :bookedAt and m.id < :id))
    order by m.bookedAt desc, m.id desc
    """)
List<MovementEntity> findNextPage(Long accountId, Instant bookedAt, Long id, Limit limit);
```

- Required index: equality filters first, then the sort columns in the same order and direction as the `ORDER BY`, ending with `id`

```sql
CREATE INDEX idx_movements_account_booked_id ON movements (account_id, booked_at DESC, id DESC);
```

A B-tree can be read backwards, so `ASC` columns also serve an all-`DESC` sort; mixed directions (`booked_at DESC, id ASC`) need an index declared with those directions. Check with `EXPLAIN (ANALYZE, BUFFERS)`: expect `Index Scan` / `Index Only Scan` with no `Sort` node and no `Seq Scan`. Deliver the index through `liquibase`; on a populated table use `CREATE INDEX CONCURRENTLY`.

### Partitioned Tables

Partitioning is an addition to keyset and its index, never a replacement. Partition only when queries always filter or sort by the partition key; otherwise every query visits every partition and gets slower.

- Never `Page` on a partitioned table: `count(*)` and `OFFSET` touch every partition
- Align the keyset sort key with the partition key: with `movements` range-partitioned by `booked_at`, the cursor predicate `booked_at < :bookedAt` prunes partitions at execution time and `ORDER BY booked_at DESC LIMIT 50` stops after the first partitions it needs
- Choose the partition type from the access path:

| Access path | Partitioning |
|---|---|
| Time series with retention (movements, events, audit) | `RANGE` on the date used in the keyset sort |
| Nearly every query scoped to one account or tenant | `HASH` on `account_id` / `tenant_id`; the equality filter selects one partition |

- In PostgreSQL the primary key must include the partition key: `PRIMARY KEY (id, booked_at)`. Keep `@Id` on `id` alone, generated from a global sequence, so it stays unique in practice and remains the keyset tiebreaker; foreign keys pointing at the table must reference `(id, booked_at)`

```java
@Entity
@Table(name = "movements")
public class MovementEntity {
  @Id
  @GeneratedValue(strategy = GenerationType.SEQUENCE, generator = "movements_seq")
  @SequenceGenerator(name = "movements_seq", sequenceName = "movements_seq", allocationSize = 50)
  private Long id;

  @Column(nullable = false)
  private Long accountId;

  @Column(nullable = false)
  private Instant bookedAt;
}
```

- The entity, repository and `Window` query do not change: partitioning is transparent to JPA and `ddl-auto: validate`
- The DDL, partition indexes and future partitions are delivered through `liquibase`; pruning, retention and per-engine limits are in `sql-optimization`

## Indexing and Performance

- Add indexes for common filters (`status`, `slug`, foreign keys)
- Every paginated query needs the composite index from the Pagination section
- Avoid `select *`; project only needed columns
- Batch writes with `saveAll` and `hibernate.jdbc.batch_size`

## Connection Pooling (HikariCP)

Recommended properties:
```
spring.datasource.hikari.maximum-pool-size=20
spring.datasource.hikari.minimum-idle=5
spring.datasource.hikari.connection-timeout=30000
spring.datasource.hikari.validation-timeout=5000
```

For PostgreSQL LOB handling, add:
```
spring.jpa.properties.hibernate.jdbc.lob.non_contextual_creation=true
```

## Caching

- 1st-level cache is per EntityManager; avoid keeping entities across transactions
- For read-heavy entities, consider second-level cache cautiously; validate eviction strategy

## Migrations

- Use Flyway or Liquibase; never rely on Hibernate auto DDL in production
- Keep migrations idempotent and additive; avoid dropping columns without plan

## Testing Data Access

- Prefer `@DataJpaTest` with Testcontainers to mirror production
- Assert SQL efficiency using logs: set `logging.level.org.hibernate.SQL=DEBUG` and `logging.level.org.hibernate.orm.jdbc.bind=TRACE` for parameter values

**Remember**: Keep entities lean, queries intentional, and transactions short. Prevent N+1 with fetch strategies and projections, and index for your read/write paths.

---

## Related Skills

- `clean-ddd-hexagonal` — JPA repositories implement the persistence port; entities live in the infrastructure layer
- `liquibase` — Liquibase migrations manage the schema that JPA entities map to
- `caching-patterns` — Cache DTOs (not JPA entities) to avoid LazyInitializationException in Redis
- `spring-boot-testing` — `@DataJpaTest` with Testcontainers is the canonical JPA integration test approach
- `sql-optimization` — SQL optimization (indexes, query plans) complements JPA query tuning at the persistence layer
