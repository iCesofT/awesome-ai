---
name: caching-patterns
description: Caching patterns with Spring Cache abstraction, Caffeine (local/L1) and Redis or Hazelcast (distributed/L2) for Spring Boot 4 microservices. Covers configuration, annotations, eviction, TTL, and when and how to combine L1 and L2 caches with cross-instance invalidation.
metadata:
  version: "1.4.0"
  domain: backend
  triggers: cache, Redis, Caffeine, Hazelcast, near cache, two-level cache, L1 cache, L2 cache, Spring Cache, @Cacheable, @CacheEvict, distributed cache, in-memory cache, performance
  role: specialist
  scope: implementation
---

# Caching Patterns Skill

Caching strategies with Spring Cache, Redis, and Caffeine in Spring Boot 4 microservices.

## When to Use
- Low-volatility reference data (catalogs, enumerations)
- Frequent queries with stable results
- Reducing database load
- High read latency on frequently accessed operations
- Several instances reading the same hot keys: see [Two-Level Cache](#two-level-cache-l1-local--l2-distributed) to decide between L1, L2 or both

## Reference Stack

| Component | Version |
|-----------|---------|
| Spring Boot Starter Cache | 4.0.x |
| Spring Data Redis | 4.0.x |
| Lettuce (Redis client) | 6.x |
| Caffeine | 3.2.3 |
| Redis | 7.x / 8.x |
| Jackson (Redis JSON serialization) | 3.x (`tools.jackson`) |
| Hazelcast (optional L2 with near cache) | 5.x |

---

## Spring Boot Configuration

### application.yaml — Redis as primary cache

```yaml
spring:
  cache:
    type: redis   # Spring Boot will use Redis as the default CacheManager
  data:
    redis:
      host: ${REDIS_HOST:localhost}
      port: ${REDIS_PORT:6379}
      lettuce:
        pool:
          max-active: ${REDIS_MAX_ACTIVE:50}
          max-idle: ${REDIS_MAX_IDLE:10}
          min-idle: ${REDIS_MIN_IDLE:10}
          max-wait: ${REDIS_MAX_WAIT:5000}  # ms
```

### @EnableCaching

```java
@Configuration
@EnableCaching
public class CacheConfig {

    // Redis Cache Manager bean with TTL and JSON serialization
    @Bean
    public RedisCacheManagerBuilderCustomizer redisCacheManagerBuilderCustomizer() {
        return builder -> builder
            .withCacheConfiguration("products",
                RedisCacheConfiguration.defaultCacheConfig()
                    .entryTtl(Duration.ofMinutes(30))
                    .serializeValuesWith(
                        RedisSerializationContext.SerializationPair.fromSerializer(
                            GenericJacksonJsonRedisSerializer.builder()
                                .enableDefaultTyping(BasicPolymorphicTypeValidator.builder()
                                    .allowIfSubType("com.example.")
                                    .allowIfSubType("java.util.")
                                    .allowIfSubType("java.math.")
                                    .build())
                                .build()
                        )
                    )
            )
            .withCacheConfiguration("categories",
                RedisCacheConfiguration.defaultCacheConfig()
                    .entryTtl(Duration.ofHours(24))  // More stable data
            )
            .withCacheConfiguration("provinces",
                RedisCacheConfiguration.defaultCacheConfig()
                    .entryTtl(Duration.ofDays(7))    // Static geographic data
            );
    }
}
```

---

## Spring Cache Annotations

### @Cacheable — Store Result

```java
@Service
@Transactional(readOnly = true)
public class ProductQueryService {

    // ✅ Cache query result
    @Cacheable(value = "products", key = "#id")
    public Optional<Product> findById(Long id) {
        return productRepository.findById(new ProductId(id));
    }

    // ✅ Cache entire list
    @Cacheable(value = "products", key = "'all-active'")
    public List<Product> findAllActive() {
        return productRepository.findByStatus(ProductStatus.ACTIVE);
    }

    // ✅ Conditional cache (only cache if result is non-empty)
    @Cacheable(value = "products", key = "#status", condition = "#status != null",
               unless = "#result.isEmpty()")
    public List<Product> findByStatus(String status) {
        return productRepository.findByStatus(ProductStatus.valueOf(status));
    }
}
```

### @CacheEvict — Invalidate Cache

```java
@Service
public class ProductCommandService {

    // ✅ Evict specific entry on update
    @CacheEvict(value = "products", key = "#product.id.value")
    @Transactional
    public Product update(Product product) {
        return productRepository.save(product);
    }

    // ✅ Clear entire cache on delete
    @CacheEvict(value = "products", allEntries = true)
    @Transactional
    public void delete(Long id) {
        productRepository.deleteById(new ProductId(id));
    }
}
```

### @CachePut — Update Cache Without Skipping

```java
// ✅ Always executes the method AND updates the cache
// (unlike @Cacheable which may return directly from cache)
@CachePut(value = "products", key = "#result.id.value")
@Transactional
public Product create(CreateProductCommand command) {
    var product = new Product(command.name(), command.price());
    return productRepository.save(product);
}
```

### @Caching — Multiple Operations

```java
// ✅ Combine multiple cache annotations
@Caching(evict = {
    @CacheEvict(value = "products", key = "#id"),
    @CacheEvict(value = "products", key = "'all-active'"),
    @CacheEvict(value = "categories", allEntries = true)
})
@Transactional
public void deleteProduct(Long id) {
    productRepository.deleteById(new ProductId(id));
}
```

---

## Caffeine: Local Cache (L1)

Caffeine is an in-process Java cache: the right choice on its own for a single instance, and the L1 layer of a two-level cache.

### Caffeine Configuration

```yaml
spring:
  cache:
    type: caffeine
    caffeine:
      spec: maximumSize=500,expireAfterWrite=10m
```

### Programmatic Configuration

```java
@Configuration
@EnableCaching
public class CaffeineConfig {

    @Bean
    public CacheManager cacheManager() {
        CaffeineCacheManager cacheManager = new CaffeineCacheManager();
        cacheManager.setCaffeine(Caffeine.newBuilder()
            .maximumSize(1000)                     // Maximum 1000 entries
            .expireAfterWrite(10, TimeUnit.MINUTES) // TTL from write
            .expireAfterAccess(5, TimeUnit.MINUTES) // TTL from last access
            .recordStats()                          // Enable hit/miss statistics
        );
        return cacheManager;
    }
}
```

---

## Two-Level Cache (L1 local + L2 distributed)

L1 is an in-process cache (Caffeine) in every instance; L2 is a shared cache (Redis, Hazelcast, Infinispan) that all instances read before hitting the database. A read goes L1 → L2 → source, and fills each level on the way back.

### When It Makes Sense

Two levels add a second consistency problem: every instance holds its own copy, so an update must also reach the L1 of every other pod. Only pay that cost when the gain is measurable.

| Scenario | Recommendation |
|----------|----------------|
| Single instance, or data that may differ briefly per pod | **L1 only** (Caffeine). No network, no serialization. |
| Several instances, data must look the same on every pod, moderate read rate | **L2 only** (Redis/Hazelcast). One copy, one invalidation. |
| Several instances, very hot keys (thousands of reads/s per key), the L2 round trip (0.3-2 ms + deserialization) dominates latency, or Redis CPU/bandwidth/hot-key limits show up | **L1 + L2** |
| L2 outages must not hit the database with the full read load | **L1 + L2**: L1 absorbs the hot set while L2 recovers |
| Strong consistency required: balances, stock, prices at checkout, permissions/token revocation | **No L1** (and often no cache): an L1 is always stale by up to its TTL |
| Write-heavy or high-cardinality data (per-user, per-session, search results) | **L2 only** or no cache: L1 hit ratio stays low and invalidation traffic grows with writes |
| Large values or an unbounded working set | **L2 only**: L1 multiplies heap use by the number of pods and adds GC pressure |

Apply L1 + L2 when all of these hold:

- Read/write ratio is high (reads outnumber writes by two orders of magnitude or more).
- The hot working set is small and fits in heap with `maximumSize`/`maximumWeight`.
- The business accepts a bounded staleness window equal to the L1 TTL.
- Cached values are immutable DTOs/records (L1 returns the same instance to every caller).
- Metrics show the L2 round trip or L2 load is the bottleneck. Without that evidence, start with one level.

### Design Rules

- **L1 TTL ≪ L2 TTL** (e.g. 30 s-2 min vs. 30 min-24 h). The L1 TTL is the worst-case staleness when an invalidation message is lost.
- **Bound L1 by size**, never by TTL alone: `maximumSize` or `maximumWeight`.
- **Broadcast invalidations**: on put/evict/clear, write L2 first, then tell every instance to drop its L1 entry (Redis Pub/Sub, Hazelcast near-cache invalidation, Redis client-side tracking). Pub/Sub is fire-and-forget: reconnecting instances may miss messages, which the short L1 TTL covers.
- **Apply after commit**: wrap the cache in `TransactionAwareCacheDecorator` so a rollback never publishes an eviction and other pods don't reload the old row before commit.
- **Prevent stampedes**: `@Cacheable(sync = true)` on hot keys so one caller per instance loads a missing entry.
- **Measure per level**: L1 hit ratio tells whether L1 earns its heap; L2 hit ratio tells whether the shared cache earns its infrastructure.

### Choosing the L2 Technology

| Option | Invalidation of L1 | Fits when |
|--------|--------------------|-----------|
| Caffeine + Redis (Spring Data Redis) | Hand-written: Redis Pub/Sub channel (below) | Redis already exists or is the managed option available; most common choice |
| Redis client-side caching (RESP3 `CLIENT TRACKING`, Lettuce `ClientSideCaching`) | Server-assisted: Redis notifies the client when a tracked key changes | Redis 6+ and low-level access through Lettuce; not integrated with Spring Cache annotations |
| Redisson `RLocalCachedMap` | Built in (`SyncStrategy.INVALIDATE`/`UPDATE`) | Redisson is already used; the Spring Cache manager with local cache is part of Redisson PRO |
| Hazelcast near cache | Built in (`invalidate-on-change`) | An in-JVM or client-server data grid is acceptable; no custom invalidation code |
| Infinispan near cache (Hot Rod client) | Built in | Infinispan/Red Hat Data Grid is the platform standard |

`CompositeCacheManager` is **not** a two-level cache: it returns the cache from the first manager that knows the name, so a cache is either local or remote, never both.

### Caffeine + Redis with Pub/Sub Invalidation

```java
public record CacheEviction(String cache, Object key) implements Serializable {}
```

```java
public final class TwoLevelCache implements Cache {

    private final Cache local;
    private final Cache remote;
    private final Consumer<Object> broadcastEviction;

    public TwoLevelCache(Cache local, Cache remote, Consumer<Object> broadcastEviction) {
        this.local = local;
        this.remote = remote;
        this.broadcastEviction = broadcastEviction;
    }

    @Override
    public String getName() {
        return remote.getName();
    }

    @Override
    public Object getNativeCache() {
        return remote.getNativeCache();
    }

    @Override
    public ValueWrapper get(Object key) {
        ValueWrapper hit = local.get(key);
        if (hit != null) {
            return hit;
        }
        ValueWrapper remoteHit = remote.get(key);
        if (remoteHit != null) {
            local.put(key, remoteHit.get());
        }
        return remoteHit;
    }

    @Override
    public <T> T get(Object key, Class<T> type) {
        ValueWrapper hit = get(key);
        return hit == null ? null : type.cast(hit.get());
    }

    @Override
    public <T> T get(Object key, Callable<T> valueLoader) {
        return local.get(key, () -> remote.get(key, valueLoader));
    }

    @Override
    public void put(Object key, Object value) {
        remote.put(key, value);
        local.put(key, value);
        broadcastEviction.accept(key);
    }

    @Override
    public void evict(Object key) {
        remote.evict(key);
        local.evict(key);
        broadcastEviction.accept(key);
    }

    @Override
    public void clear() {
        remote.clear();
        local.clear();
        broadcastEviction.accept(null);
    }

    void evictLocal(Object key) {
        if (key == null) {
            local.clear();
        } else {
            local.evict(key);
        }
    }
}
```

```java
public final class TwoLevelCacheManager implements CacheManager {

    public static final String EVICTION_CHANNEL = "cache-evictions";

    private final CacheManager local;
    private final CacheManager remote;
    private final RedisTemplate<String, CacheEviction> publisher;
    private final ConcurrentMap<String, TwoLevelCache> caches = new ConcurrentHashMap<>();

    public TwoLevelCacheManager(CacheManager local, CacheManager remote,
                                RedisTemplate<String, CacheEviction> publisher) {
        this.local = local;
        this.remote = remote;
        this.publisher = publisher;
    }

    @Override
    public Cache getCache(String name) {
        return new TransactionAwareCacheDecorator(caches.computeIfAbsent(name, n -> new TwoLevelCache(
            local.getCache(n),
            remote.getCache(n),
            key -> publisher.convertAndSend(EVICTION_CHANNEL, new CacheEviction(n, key)))));
    }

    @Override
    public Collection<String> getCacheNames() {
        return Collections.unmodifiableSet(caches.keySet());
    }

    public void onEviction(CacheEviction eviction) {
        TwoLevelCache cache = caches.get(eviction.cache());
        if (cache != null) {
            cache.evictLocal(eviction.key());
        }
    }
}
```

```java
@Configuration
@EnableCaching
public class TwoLevelCacheConfig {

    @Bean
    public CaffeineCacheManager localCacheManager() {
        var manager = new CaffeineCacheManager();
        manager.setCaffeine(Caffeine.newBuilder()
            .maximumSize(1_000)
            .expireAfterWrite(Duration.ofMinutes(1))
            .recordStats());
        return manager;
    }

    @Bean
    public RedisCacheManager remoteCacheManager(RedisConnectionFactory factory) {
        return RedisCacheManager.builder(factory)
            .cacheDefaults(RedisCacheConfiguration.defaultCacheConfig()
                .entryTtl(Duration.ofMinutes(30))
                .disableCachingNullValues())
            .build();
    }

    @Bean
    public RedisTemplate<String, CacheEviction> cacheEvictionTemplate(RedisConnectionFactory factory) {
        var template = new RedisTemplate<String, CacheEviction>();
        template.setConnectionFactory(factory);
        template.setKeySerializer(RedisSerializer.string());
        template.setValueSerializer(RedisSerializer.java());
        return template;
    }

    @Bean
    @Primary
    public TwoLevelCacheManager cacheManager(CaffeineCacheManager localCacheManager,
                                             RedisCacheManager remoteCacheManager,
                                             RedisTemplate<String, CacheEviction> cacheEvictionTemplate) {
        return new TwoLevelCacheManager(localCacheManager, remoteCacheManager, cacheEvictionTemplate);
    }

    @Bean
    public RedisMessageListenerContainer cacheEvictionListener(RedisConnectionFactory factory,
                                                               TwoLevelCacheManager cacheManager) {
        var container = new RedisMessageListenerContainer();
        container.setConnectionFactory(factory);
        container.addMessageListener(
            (message, pattern) -> cacheManager.onEviction(
                (CacheEviction) RedisSerializer.java().deserialize(message.getBody())),
            new ChannelTopic(TwoLevelCacheManager.EVICTION_CHANNEL));
        return container;
    }
}
```

The eviction channel uses JDK serialization so keys keep their type (`Long`, `SimpleKey`) across instances; it only carries cache names and keys between instances of the same service. The publishing instance also receives its own message and drops the entry it just wrote, which costs one extra L2 read.

### Hazelcast Near Cache (built-in invalidation)

With `com.hazelcast:hazelcast-spring` on the classpath and a client configuration, Spring Boot wraps the `HazelcastInstance` in a `CacheManager`; the near cache is the L1 and Hazelcast invalidates it across members.

```yaml
hazelcast-client:
  cluster-name: ${HAZELCAST_CLUSTER:dev}
  network:
    cluster-members:
      - ${HAZELCAST_MEMBER:localhost:5701}
  near-cache:
    products:
      in-memory-format: OBJECT
      invalidate-on-change: true
      time-to-live-seconds: 60
      eviction:
        eviction-policy: LRU
        max-size-policy: ENTRY_COUNT
        size: 1000
```

`in-memory-format: OBJECT` avoids deserializing on every L1 hit; use it only with immutable values.

---

## Advanced Redis Cache Manager

```java
@Configuration
@EnableCaching
public class RedisCacheConfig {

    private static final PolymorphicTypeValidator CACHE_TYPES = BasicPolymorphicTypeValidator.builder()
        .allowIfSubType("com.example.")
        .allowIfSubType("java.util.")
        .allowIfSubType("java.math.")
        .build();

    @Bean
    public RedisCacheManager redisCacheManager(RedisConnectionFactory factory) {
        RedisCacheConfiguration defaultConfig = RedisCacheConfiguration
            .defaultCacheConfig()
            .entryTtl(Duration.ofMinutes(30))
            .disableCachingNullValues()
            .serializeKeysWith(
                RedisSerializationContext.SerializationPair.fromSerializer(new StringRedisSerializer())
            )
            .serializeValuesWith(
                RedisSerializationContext.SerializationPair.fromSerializer(
                    GenericJacksonJsonRedisSerializer.builder()
                        .enableDefaultTyping(CACHE_TYPES)
                        .build()
                )
            );

        return RedisCacheManager.builder(factory)
            .cacheDefaults(defaultConfig)
            // Cache-specific TTL overrides
            .withCacheConfiguration("products",
                defaultConfig.entryTtl(Duration.ofMinutes(30)))
            .withCacheConfiguration("provinces",
                defaultConfig.entryTtl(Duration.ofDays(7)))  // Static geographic data
            .withCacheConfiguration("categories",
                defaultConfig.entryTtl(Duration.ofHours(24)))
            .build();
    }
}
```

### JSON Serialization with Jackson 3

Spring Data Redis 4 uses Jackson 3 (`tools.jackson.*`). The Jackson 2 serializers are deprecated for removal since 4.0:

| Jackson 2 (deprecated) | Jackson 3 |
|------------------------|-----------|
| `GenericJackson2JsonRedisSerializer` | `GenericJacksonJsonRedisSerializer` |
| `Jackson2JsonRedisSerializer` | `JacksonJsonRedisSerializer` |
| `Jackson2HashMapper` | `JacksonHashMapper` |

- `GenericJacksonJsonRedisSerializer` does **not** enable default typing on its own. Without type information a cached value comes back as a `LinkedHashMap` and the cached method fails with `ClassCastException`. Enable it with `builder().enableDefaultTyping(validator)`.
- Restrict the `PolymorphicTypeValidator` (`tools.jackson.databind.jsontype.BasicPolymorphicTypeValidator`) to your own packages plus the JDK types that carry type information (`java.util.` collections, `java.math.BigDecimal`). `enableUnsafeDefaultTyping()` and `RedisSerializer.json()` accept any class: deserializing untrusted data with them allows arbitrary code execution.
- Use `enableSpringCacheNullValueSupport()` only when null values are cached; the examples above call `disableCachingNullValues()` or `unless = "#result == null"` instead.
- Use `customize(builder -> ...)` to change the underlying `JsonMapper.Builder`; Jackson 3 supports `java.time` without registering extra modules.
- Jackson 3 can write JSON that differs from Jackson 2. When upgrading, clear the cache or change the key prefix (`RedisCacheConfiguration.prefixCacheNameWith("v2:")`) instead of reading old entries with the new serializer.

---

## Redis Connection Pool (Lettuce)

```yaml
spring:
  data:
    redis:
      host: ${REDIS_HOST:localhost}
      port: ${REDIS_PORT:6379}
      lettuce:
        pool:
          max-active: ${REDIS_MAX_ACTIVE:50}   # Max active connections
          max-idle: ${REDIS_MAX_IDLE:10}        # Max idle connections
          min-idle: ${REDIS_MIN_IDLE:10}        # Min idle connections (warm pool)
          max-wait: ${REDIS_MAX_WAIT:5000}      # Connection acquisition timeout (ms)
```

---

## DTO Serialization for Redis

Objects cached in Redis must be serializable. Use simple DTOs (not JPA entities):

```java
// ✅ Serializable DTO for Redis cache
public record ProductCacheDto(
    Long id,
    String name,
    BigDecimal price,
    String status
) implements Serializable {}  // Or Jackson annotations only (without implements Serializable)

// Mapper
@Mapper(componentModel = "spring")
public interface ProductCacheMapper {
    ProductCacheDto toCacheDto(Product product);
    Product fromCacheDto(ProductCacheDto dto);
}
```

---

## docker-compose Redis

```yaml
redis:
  image: redis:8.0-alpine
  ports:
    - "6379:6379"
  volumes:
    - redis_data:/data
  healthcheck:
    test: ["CMD", "redis-cli", "ping"]
    interval: 10s
    timeout: 3s
    retries: 5
  command: redis-server
    --maxmemory 256mb
    --maxmemory-policy allkeys-lru   # Evict least recently used entries
    --save ""                        # Disable RDB persistence (pure cache mode)
    --appendonly no                  # Disable AOF persistence
```

---

## Observability: Cache Hit/Miss

With Spring Actuator and Micrometer, cache metrics are exposed automatically:

```
cache.gets{cache="products",cacheManager="cacheManager",result="hit"}
cache.gets{cache="products",cacheManager="cacheManager",result="miss"}
cache.puts{cache="products"}
cache.evictions{cache="products"}
```

With Caffeine `recordStats()` enabled:

```java
@Component
public class CacheMetricsLogger {

    @Autowired
    private CacheManager cacheManager;

    @Scheduled(fixedDelay = 60_000)
    public void logStats() {
        if (cacheManager instanceof CaffeineCacheManager ccm) {
            ccm.getCacheNames().forEach(name -> {
                var cache = ccm.getCache(name);
                // Log hit rate, miss rate, eviction count
            });
        }
    }
}
```

---

## Cache Tests

```java
@SpringBootTest
class ProductCachingTest {

    @Autowired
    private ProductQueryService queryService;

    @Autowired
    private ProductRepository productRepository;

    @Test
    @DirtiesContext  // Resets Spring context (and cache) between tests
    void findById_cachedOnSecondCall() {
        // First call: miss → DB
        queryService.findById(1L);
        // Second call: hit → cache
        queryService.findById(1L);

        // Verify DB was queried only once
        verify(productRepository, times(1)).findById(any());
    }
}
```

---

## Best Practices

### DO
- Cache only serializable DTOs/records, not JPA entities
- Define TTL per data type based on its volatility
- Invalidate cache on mutations (`@CacheEvict`)
- Use `unless = "#result == null"` to avoid caching null results
- Use JSON serialization (not native Java) for cross-version compatibility
- Monitor hit/miss rate — if hit rate < 70%, the cache is not adding value

### DON'T
- Cache JPA entities with lazy collections (`LazyInitializationException` + serialization issues)
- Set long TTLs on data that changes frequently
- Cache write operations (`@CachePut` on volatile `save()` calls)
- Forget `@EnableCaching` on the configuration class
- Implement cache-aside manually when Spring Cache annotations are sufficient
- Add an L1 in front of L2 without measuring: it adds a staleness window and per-pod heap cost

### When NOT to Cache
- Data that changes on every request (real-time)
- User-personalized data (use session cache instead)
- Data where temporary inconsistency is unacceptable

---

## Related Skills

- `spring-boot` — Redis configuration, application.yaml setup, and dependency management
- `jpa-patterns` — Avoid caching JPA entities directly; use DTOs as cache values
- `observability` — Cache hit/miss metrics with Micrometer and Spring Actuator
- `performance-optimization` — Caching is one of several performance strategies
- `spring-boot-testing` — Testing cache behavior with `@SpringBootTest` and `@DirtiesContext`
