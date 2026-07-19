final List<InterviewScenario> scenarios = [
  InterviewScenario(
    id: 'bytedance_url_shortener',
    title: 'Design a URL Shortener (like bit.ly)',
    company: 'ByteDance',
    category: TopicCategory.systemDesign,
    initialPrompt: 'Design a URL shortening service like bit.ly. It should generate a short URL for any given long URL, redirect users to the original URL, and handle billions of requests per day.',
    requirements: 'Functional:
- Generate unique short URL for any long URL
- Redirect short URL to original URL
- Custom aliases (optional)
- URL expiration (optional)

Non-functional:
- 10B+ short URLs generated
- 100K+ redirects/second
- 99.99% availability
- Latency under 50ms for redirects
- Short URL length max 8 chars',
    drillQuestions: [
      DrillQuestion(
        id: 'bd_url_1',
        question: 'How would you generate the short URL? What encoding scheme would you use?',
        hint: 'Think about base encoding, collision handling, and whether to use random vs sequential IDs.',
        expectedKeywords: ['base62', 'base64', 'hash', 'collision', 'sequential', 'random', 'uuid'],
        depth: 1,
        explanation: 'Base62 encoding (a-z, A-Z, 0-9) is standard. With 8 chars you get 62^8 = about 218 trillion unique URLs. Use an auto-incrementing ID from a database, encode it to base62. This guarantees uniqueness without collision checks. For custom aliases, store separately and check uniqueness.',
        followUpQuestion: 'What if two users request the same long URL? Should they get the same short URL?',
        commonMistakes: ['Using MD5/SHA without collision handling', 'Not considering URL length constraint', 'Using UUID directly as short URL'],
      ),
      DrillQuestion(
        id: 'bd_url_2',
        question: 'How do you handle the read:write ratio? The system is read-heavy (100:1).',
        hint: 'Caching strategy matters here. What gets cached? How do you handle cache misses?',
        expectedKeywords: ['cache', 'redis', 'cdn', 'ttl', 'cache miss', 'hot key'],
        depth: 2,
        explanation: 'Use Redis/Memcached as a distributed cache. Cache shortURL to longURL mappings with TTL (e.g., 24h). On redirect: check cache first, then DB. For viral URLs (hot keys), use cache replication or local in-memory cache on app servers. Consider CDN for static assets.',
        followUpQuestion: 'What happens if the cache goes down? How do you prevent cache stampede?',
        commonMistakes: ['No cache at all', 'Caching everything without TTL', 'Not handling cache stampede'],
      ),
      DrillQuestion(
        id: 'bd_url_3',
        question: 'Design the database schema. One table or multiple? What indexes?',
        hint: 'Consider the access patterns. Writes happen during creation, reads during redirect.',
        expectedKeywords: ['index', 'partition', 'sharding', 'b-tree', 'hash index', 'nosql'],
        depth: 3,
        explanation: 'Single table: id (PK), short_code (unique index), long_url, created_at, expires_at, user_id, click_count. Use short_code as the lookup key (indexed). For scale, shard by short_code hash or range. Consider separate analytics table for click tracking to avoid write amplification on main table.',
        followUpQuestion: 'How would you handle analytics? Every redirect generates a write for click tracking.',
        commonMistakes: ['No index on short_code', 'Storing analytics in same table', 'Not considering sharding'],
      ),
      DrillQuestion(
        id: 'bd_url_4',
        question: 'How do you handle a viral URL that gets millions of redirects per second?',
        hint: 'Think about read replicas, edge caching, and rate limiting.',
        expectedKeywords: ['read replica', 'edge cache', 'rate limit', 'cdn', 'local cache', 'circuit breaker'],
        depth: 4,
        explanation: 'Multi-layer caching: 1) Browser cache (HTTP 301 with long Cache-Control), 2) CDN edge cache, 3) App server local cache (Guava/Caffeine), 4) Redis cluster. Use read replicas for DB. Rate limit to prevent abuse. Consider pre-computing popular URLs and pushing to edge locations.',
        followUpQuestion: 'What if the original URL is malicious? How do you detect and handle it?',
        commonMistakes: ['Single point of failure on cache', 'No rate limiting', 'Ignoring edge caching'],
      ),
      DrillQuestion(
        id: 'bd_url_5',
        question: 'Design for global deployment. Users are worldwide. How do you minimize latency?',
        hint: 'Multi-region, data replication, and consistency trade-offs.',
        expectedKeywords: ['multi-region', 'replication', 'eventual consistency', 'geo-dns', 'conflict resolution'],
        depth: 5,
        explanation: 'Deploy in multiple regions (US, EU, Asia). Use geo-DNS to route users to nearest region. Replicate short_code to long_url mappings across regions (eventual consistency is fine here). Writes (URL creation) can go to primary region and replicate. Use CRDTs or last-write-wins for conflict resolution if needed.',
        followUpQuestion: 'What consistency model do you need for URL creation vs redirects?',
        commonMistakes: ['Strong consistency everywhere', 'No multi-region strategy', 'Ignoring cross-region latency'],
      ),
    ],
    solution: 'High-Level Architecture:
1. API Gateway -> Load Balancer -> App Servers
2. App Servers -> Cache (Redis) -> Database (PostgreSQL/MySQL with sharding)
3. Analytics pipeline: Kafka -> Flink/Spark -> Data Warehouse
4. Global: Multi-region with async replication

Key Numbers:
- 62^8 = 218T unique URLs
- 100K redirects/sec = about 8.6B/day
- Cache hit ratio target: 95%+
- Storage: about 100 bytes/URL * 10B = about 1TB',
    keyTakeaways: ['Base62 encoding for short URLs', 'Multi-layer caching for read-heavy workload', 'Separate analytics to avoid write amplification', 'Eventual consistency is acceptable for redirects'],
  ),

  InterviewScenario(
    id: 'alibaba_flash_sale',
    title: 'Design a Flash Sale System (like Taobao Double 11)',
    company: 'Alibaba',
    category: TopicCategory.distributedSystems,
    initialPrompt: 'Design a flash sale system for an e-commerce platform like Taobao. During Double 11, millions of users try to buy limited inventory items simultaneously. How do you handle the traffic spike, prevent overselling, and ensure fairness?',
    requirements: 'Functional:
- Display flash sale items and remaining inventory
- Allow users to place orders during flash sale window
- Prevent overselling (inventory >= 0)
- Fair ordering (first-come-first-served)

Non-functional:
- 100M+ concurrent users
- 1M+ orders/second at peak
- Inventory accuracy: 100%
- Latency under 200ms for inventory check
- Handle DDoS-like traffic from bots',
    drillQuestions: [
      DrillQuestion(
        id: 'ab_flash_1',
        question: 'How do you prevent overselling when 1M users try to buy 10K items simultaneously?',
        hint: 'Database row-level locking is too slow. What alternatives exist?',
        expectedKeywords: ['redis', 'decr', 'lua script', 'atomic', 'pre-deduct', 'queue'],
        depth: 1,
        explanation: 'Use Redis INCR/DECR (atomic operations) for inventory pre-deduction. Lua script ensures atomic check-and-decrement. If inventory > 0, decrement and grant purchase token. Only users with tokens proceed to order creation. This prevents overselling at the gate.',
        followUpQuestion: 'What if Redis crashes after decrementing but before order is created?',
        commonMistakes: ['Database locking for inventory', 'No pre-deduction', 'Race conditions in application layer'],
      ),
      DrillQuestion(
        id: 'ab_flash_2',
        question: 'How do you handle the massive read traffic for product pages during the flash sale?',
        hint: 'CDN, static pages, and read replicas. Think about what can be pre-computed.',
        expectedKeywords: ['cdn', 'static page', 'edge cache', 'read replica', 'preheat', 'es'],
        depth: 2,
        explanation: 'Pre-generate static product pages and push to CDN. Cache product details (price, description) on CDN edges. Use read replicas for dynamic content. Preheat cache before flash sale starts. Separate flash sale page from main site to isolate traffic.',
        followUpQuestion: 'How do you show real-time remaining inventory without hitting the database?',
        commonMistakes: ['Hitting database for every product view', 'No CDN usage', 'Not preheating cache'],
      ),
      DrillQuestion(
        id: 'ab_flash_3',
        question: 'Design the order creation flow after inventory pre-deduction. Async or sync?',
        hint: 'Consider what the user needs immediately vs what can happen later.',
        expectedKeywords: ['async', 'queue', 'kafka', 'message queue', 'eventual consistency', 'saga'],
        depth: 3,
        explanation: 'Async flow: 1) User gets token from Redis, 2) Token is validated, 3) Order creation request goes to Kafka queue, 4) Consumer processes: create order, deduct inventory (confirm), process payment. User gets order submitted immediately, actual confirmation comes via push notification. Use Saga pattern for distributed transactions.',
        followUpQuestion: 'How do you handle payment failures? Do you restore inventory?',
        commonMistakes: ['Synchronous order creation', 'No queue for peak traffic', 'Not handling payment failures'],
      ),
      DrillQuestion(
        id: 'ab_flash_4',
        question: 'How do you detect and mitigate bot traffic during flash sales?',
        hint: 'Rate limiting, CAPTCHA, device fingerprinting, and behavioral analysis.',
        expectedKeywords: ['rate limit', 'captcha', 'bot detection', 'fingerprint', 'waf', 'behavioral'],
        depth: 4,
        explanation: 'Multi-layer defense: 1) WAF rules for obvious bots, 2) Rate limiting per IP/user (token bucket), 3) CAPTCHA for suspicious behavior, 4) Device fingerprinting to detect automated browsers, 5) Behavioral analysis (mouse movement, typing patterns), 6) Account reputation scoring. Use challenge-response for high-risk users.',
        followUpQuestion: 'What if bots use residential proxies to rotate IPs?',
        commonMistakes: ['Only IP-based rate limiting', 'No CAPTCHA', 'Ignoring behavioral signals'],
      ),
      DrillQuestion(
        id: 'ab_flash_5',
        question: 'Design the inventory reconciliation system. How do you ensure 100% accuracy?',
        hint: 'Consider distributed transactions, idempotency, and periodic reconciliation jobs.',
        expectedKeywords: ['reconciliation', 'idempotency', 'cron job', 'checksum', 'audit log', 'compensating transaction'],
        depth: 5,
        explanation: 'Three layers: 1) Idempotency keys on all operations prevent duplicates, 2) Event sourcing: log every inventory change, 3) Periodic reconciliation job (every 5 min during flash sale) compares Redis inventory + pending orders vs actual DB inventory. Compensating transactions restore inventory for failed payments. Audit log for forensic analysis.',
        followUpQuestion: 'How do you handle the reconciliation job without impacting live traffic?',
        commonMistakes: ['No reconciliation', 'No idempotency', 'Reconciliation impacting live traffic'],
      ),
    ],
    solution: 'Architecture:
1. CDN -> WAF -> API Gateway -> Rate Limiter
2. Flash Sale Service -> Redis (inventory) -> Kafka (order queue)
3. Order Service (consumer) -> Database (order table)
4. Payment Service -> Payment Gateway
5. Reconciliation Service (periodic)

Key Techniques:
- Redis Lua scripts for atomic inventory ops
- Async order processing via Kafka
- Multi-layer bot detection
- Event sourcing for audit trail',
    keyTakeaways: ['Redis atomic ops for inventory', 'Async processing for order creation', 'Multi-layer bot defense', 'Reconciliation for 100% accuracy'],
  ),

  InterviewScenario(
    id: 'llm_serving',
    title: 'Design LLM Serving Infrastructure',
    company: 'OpenAI / Anthropic',
    category: TopicCategory.llmOps,
    initialPrompt: 'Design a system to serve large language models (like GPT-4, Claude) to millions of users. The system must handle variable request lengths, batch requests efficiently, and minimize latency while maximizing GPU utilization.',
    requirements: 'Functional:
- Accept text prompts and stream generated tokens
- Support multiple model sizes (7B to 175B params)
- Handle concurrent requests from many users
- Support fine-tuned model variants

Non-functional:
- P50 latency under 100ms (time to first token)
- P99 latency under 500ms
- Support 100K+ concurrent requests
- GPU utilization > 80%
- Cost-efficient (use spot/preemptible instances)',
    drillQuestions: [
      DrillQuestion(
        id: 'llm_1',
        question: 'How do you batch requests to maximize GPU utilization while keeping latency low?',
        hint: 'Static batching vs dynamic batching vs continuous batching (inflight batching).',
        expectedKeywords: ['continuous batching', 'inflight', 'dynamic batching', 'static batching', 'vllm', 'tensorrt'],
        depth: 1,
        explanation: 'Continuous batching (vLLM, TensorRT-LLM) is the state-of-the-art. Instead of waiting for all requests in a batch to finish, new requests join the batch as others complete. This maximizes GPU utilization. Static batching wastes GPU cycles waiting for slow requests. Dynamic batching improves on static but still has gaps.',
        followUpQuestion: 'What are the memory implications of continuous batching with KV cache?',
        commonMistakes: ['Static batching only', 'Not considering KV cache memory', 'Ignoring token generation phase'],
      ),
      DrillQuestion(
        id: 'llm_2',
        question: 'How do you handle the KV cache memory bottleneck for long contexts?',
        hint: 'KV cache grows with sequence length. A 175B model with 128K context needs massive memory.',
        expectedKeywords: ['kv cache', 'pagedattention', 'vllm', 'memory management', 'offload', 'quantization'],
        depth: 2,
        explanation: 'PagedAttention (vLLM) treats KV cache like virtual memory: allocate in fixed-size blocks (pages), share blocks between sequences (for beam search), and evict least recently used blocks. This reduces memory fragmentation and enables higher batch sizes. For very long contexts, consider KV cache offloading to CPU/SSD or quantization (INT8/INT4).',
        followUpQuestion: 'How does PagedAttention handle prefix sharing between multiple requests with the same system prompt?',
        commonMistakes: ['No KV cache optimization', 'Allocating contiguous memory per sequence', 'Ignoring memory fragmentation'],
      ),
      DrillQuestion(
        id: 'llm_3',
        question: 'Design the request routing layer. How do you route requests to the right GPU cluster?',
        hint: 'Different models need different GPU types. Some requests need A100, others H100.',
        expectedKeywords: ['router', 'load balancer', 'gpu type', 'model shard', 'scheduler', 'priority queue'],
        depth: 3,
        explanation: 'Model-specific routing: Router inspects request -> determines model -> routes to appropriate GPU pool (A100 for 7B-70B, H100 for 175B+). Within pool, use least-loaded scheduler considering: queue depth, KV cache pressure, and estimated token count. Support priority queues (paid users vs free). Pre-warm GPU clusters for popular models.',
        followUpQuestion: 'How do you handle a model that is too large for a single GPU?',
        commonMistakes: ['Round-robin routing', 'No model-specific routing', 'Ignoring GPU memory pressure'],
      ),
      DrillQuestion(
        id: 'llm_4',
        question: 'How do you implement token streaming to the client? What protocol?',
        hint: 'SSE vs WebSocket vs HTTP/2 server push. Consider connection overhead and client compatibility.',
        expectedKeywords: ['sse', 'websocket', 'http2', 'server sent events', 'streaming', 'grpc'],
        depth: 4,
        explanation: 'Server-Sent Events (SSE) over HTTP/2 is the industry standard. Simplex streaming (server to client only), works over HTTP, auto-reconnects, low overhead. WebSocket is overkill (duplex not needed). gRPC streaming is good for internal services but harder for browser clients. Implement token-level streaming: generate token -> immediately push to client via SSE.',
        followUpQuestion: 'How do you handle backpressure if the client reads slower than tokens are generated?',
        commonMistakes: ['WebSocket for simple streaming', 'Buffering all tokens before sending', 'No reconnection handling'],
      ),
      DrillQuestion(
        id: 'llm_5',
        question: 'Design auto-scaling for GPU clusters. How do you scale up/down based on demand?',
        hint: 'GPU instances are expensive and have long cold-start times. Spot instances are cheaper but can be preempted.',
        expectedKeywords: ['auto scaling', 'spot instance', 'preemptible', 'warm pool', 'cold start', 'checkpoint'],
        depth: 5,
        explanation: 'Hybrid approach: 1) Maintain warm pool of GPU instances with models pre-loaded (reduces cold start from minutes to seconds), 2) Use reserved instances for baseline load, 3) Use spot/preemptible instances for burst (with checkpointing to resume quickly), 4) Scale based on queue depth and P99 latency, 5) Preemptive scaling: predict traffic patterns (e.g., morning spike) and warm up before demand hits.',
        followUpQuestion: 'How do you handle a spot instance preemption mid-request?',
        commonMistakes: ['No warm pool', 'Reactive scaling only', 'Not using spot instances for cost savings'],
      ),
    ],
    solution: 'Architecture:
1. API Gateway -> Request Router -> Load Balancer
2. vLLM/TGI Inference Servers (GPU clusters)
3. Model Registry (S3 + local cache)
4. Metrics -> Auto-scaler -> K8s GPU operator
5. Monitoring: Prometheus + Grafana

Key Technologies:
- vLLM with PagedAttention
- TensorRT-LLM for optimized inference
- Triton Inference Server for multi-model serving
- K8s with GPU operator for orchestration',
    keyTakeaways: ['Continuous batching maximizes GPU utilization', 'PagedAttention solves KV cache memory', 'SSE over HTTP/2 for token streaming', 'Hybrid reserved + spot instances for cost'],
  ),

  InterviewScenario(
    id: 'mlops_feature_store',
    title: 'Design a Real-Time Feature Store',
    company: 'Meta / Netflix',
    category: TopicCategory.mlOps,
    initialPrompt: 'Design a feature store for a recommendation system that serves 1B+ users. Features include user behavior (clicks, views), item features (content embeddings), and real-time context (time of day, device). Features must be available for both training and online serving with low latency.',
    requirements: 'Functional:
- Store and serve features for model inference
- Support batch features (updated hourly/daily) and real-time features (updated in seconds)
- Feature versioning and lineage tracking
- Point-in-time correctness for training data

Non-functional:
- Online serving P99 under 10ms
- Support 1M+ feature lookups/second
- Training data generation: TB scale
- Feature consistency between training and serving',
    drillQuestions: [
      DrillQuestion(
        id: 'fs_1',
        question: 'How do you handle the dual requirement: batch features for training vs real-time features for serving?',
        hint: 'Think about the storage layer. One system or two? How do you keep them consistent?',
        expectedKeywords: ['online store', 'offline store', 'dual write', 'lambda architecture', 'kappa'],
        depth: 1,
        explanation: 'Dual-store architecture: 1) Online store (Redis/DynamoDB) for low-latency serving (under 10ms), 2) Offline store (Hive/S3/Delta Lake) for training data generation. Use a unified ingestion pipeline: Kafka -> Flink -> writes to both stores. This ensures feature consistency. Point-in-time joins for training use the offline store with event time.',
        followUpQuestion: 'What if the online and offline stores get out of sync? How do you detect it?',
        commonMistakes: ['Single store for both', 'No consistency mechanism', 'Ignoring point-in-time correctness'],
      ),
      DrillQuestion(
        id: 'fs_2',
        question: 'How do you implement point-in-time correctness for training data?',
        hint: 'You cannot use future data to predict the past. Every training example needs features as they existed at that exact moment.',
        expectedKeywords: ['point in time', 'event time', 'as of join', 'temporal join', 'feature log'],
        depth: 2,
        explanation: 'Log every feature update with event timestamp. For training, perform temporal (AS OF) join: for each label at time T, find the latest feature value where feature_timestamp <= T. Use windowed aggregations (e.g., count clicks in last 30 min as of time T). Store features in time-series format (e.g., Apache Iceberg with time travel) to enable efficient point-in-time queries.',
        followUpQuestion: 'How do you handle late-arriving events in the feature pipeline?',
        commonMistakes: ['Using current feature values for training', 'No event timestamping', 'Ignoring data leakage'],
      ),
      DrillQuestion(
        id: 'fs_3',
        question: 'Design the feature computation pipeline. Batch vs streaming vs on-demand?',
        hint: 'Some features are pre-computable (user age), some need streaming (last 5 clicks), some are on-demand (distance to nearest store).',
        expectedKeywords: ['batch', 'streaming', 'on demand', 'pre compute', 'flink', 'spark', 'materialized view'],
        depth: 3,
        explanation: 'Three-tier computation: 1) Batch (Spark): pre-compute slow-changing features daily (user demographics, item embeddings), 2) Streaming (Flink): compute near-real-time features (click count in last hour, session length), 3) On-demand: compute at request time for features that cannot be pre-computed (geolocation-based, real-time pricing). Materialized views for frequently accessed aggregations.',
        followUpQuestion: 'How do you decide which features to pre-compute vs compute on-demand?',
        commonMistakes: ['All batch or all streaming', 'No on-demand computation', 'Not considering computation cost'],
      ),
      DrillQuestion(
        id: 'fs_4',
        question: 'How do you handle feature versioning and backward compatibility when models are updated?',
        hint: 'Model v1 uses feature set A, Model v2 uses feature set A+B. Both must be served simultaneously during rollout.',
        expectedKeywords: ['versioning', 'backward compatibility', 'feature schema', 'protobuf', 'avro', 'feature registry'],
        depth: 4,
        explanation: 'Feature registry (Feast/Tecton pattern): 1) Define feature schemas with versions, 2) Store feature definitions in a registry (Git-backed), 3) Feature serving API accepts model version -> returns correct feature set, 4) Support multiple feature versions simultaneously, 5) Deprecation policy: mark old features as deprecated, monitor usage, remove after N days. Use schema evolution (Avro/Protobuf) for backward compatibility.',
        followUpQuestion: 'What happens if a feature is removed but an old model still needs it?',
        commonMistakes: ['No versioning', 'Breaking changes without migration', 'No feature registry'],
      ),
      DrillQuestion(
        id: 'fs_5',
        question: 'Design monitoring for the feature store. How do you detect feature drift and serving issues?',
        hint: 'Training-serving skew, feature distribution drift, and latency spikes are all critical.',
        expectedKeywords: ['drift detection', 'distribution', 'skew', 'monitoring', 'alerting', 'data quality'],
        depth: 5,
        explanation: 'Multi-layer monitoring: 1) Data quality: null rate, range checks, schema validation on ingestion, 2) Distribution drift: compare online feature distributions vs training distributions (KS test, PSI), 3) Training-serving skew: log features used in serving, compare with training batch, 4) Latency/availability: P50/P99 latency, error rate, cache hit ratio, 5) Feature freshness: time since last update per feature. Alert on anomalies.',
        followUpQuestion: 'How do you handle a detected feature drift? Auto-roll back model or alert human?',
        commonMistakes: ['No monitoring', 'Only latency monitoring', 'No drift detection'],
      ),
    ],
    solution: 'Architecture:
1. Feature Sources -> Kafka -> Flink (stream processing)
2. Flink -> Online Store (Redis) + Offline Store (S3/Delta)
3. Feature Registry (Git + metadata DB)
4. Feature Serving API -> Model Inference
5. Monitoring: Prometheus + custom drift detection

Key Technologies:
- Feast / Tecton for feature store framework
- Redis Cluster for online serving
- Apache Flink for stream processing
- Delta Lake for offline store with time travel',
    keyTakeaways: ['Dual-store for online/offline', 'Point-in-time joins prevent data leakage', 'Three-tier computation: batch/streaming/on-demand', 'Feature registry for versioning'],
  ),

  InterviewScenario(
    id: 'cloud_multiregion',
    title: 'Design Multi-Region Microservices on Cloud',
    company: 'AWS / Azure',
    category: TopicCategory.cloudArchitecture,
    initialPrompt: 'Design a cloud-native application deployed across 3 regions (US, EU, Asia). The application consists of 50+ microservices. How do you handle service discovery, inter-service communication, data replication, and disaster recovery?',
    requirements: 'Functional:
- Deploy microservices across multiple regions
- Service-to-service communication
- Regional data residency compliance (GDPR)
- Cross-region failover

Non-functional:
- RPO under 1 minute, RTO under 5 minutes
- 99.999% availability
- Cross-region latency under 100ms
- Cost optimization',
    drillQuestions: [
      DrillQuestion(
        id: 'cloud_1',
        question: 'How do you handle service discovery in a multi-region setup? Centralized or per-region?',
        hint: 'Think about split-brain scenarios and network partitions between regions.',
        expectedKeywords: ['consul', 'etcd', 'zookeeper', 'dns', 'health check', 'split brain'],
        depth: 1,
        explanation: 'Per-region service discovery with cross-region awareness. Each region runs its own Consul/etcd cluster. Services register locally. Cross-region lookups use cached service catalogs with TTL. Health checks are local (fast) + cross-region (eventual). Avoid global consensus to prevent split-brain during inter-region network partitions.',
        followUpQuestion: 'What happens if a service in Region A needs to call a service only in Region B?',
        commonMistakes: ['Single global service registry', 'No health check isolation', 'Not handling network partitions'],
      ),
      DrillQuestion(
        id: 'cloud_2',
        question: 'Design inter-service communication. REST, gRPC, or message queues? Sync or async?',
        hint: 'Different patterns for different use cases. Consider the trade-offs.',
        expectedKeywords: ['grpc', 'rest', 'message queue', 'async', 'sync', 'circuit breaker', 'retry'],
        depth: 2,
        explanation: 'Hybrid approach: 1) gRPC for internal sync calls (low latency, binary protocol), 2) Message queues (Kafka/SQS) for async/event-driven flows, 3) REST for external/public APIs. Use circuit breakers (Resilience4j) on all sync calls. Retry with exponential backoff + jitter. Dead letter queues for failed async messages.',
        followUpQuestion: 'How do you handle cascading failures when one service is down?',
        commonMistakes: ['Only REST everywhere', 'No circuit breakers', 'Synchronous chains for everything'],
      ),
      DrillQuestion(
        id: 'cloud_3',
        question: 'How do you replicate data across regions while respecting GDPR data residency?',
        hint: 'EU user data must stay in EU. But some data needs global replication. How do you partition?',
        expectedKeywords: ['data residency', 'gdpr', 'replication', 'partition', 'pii', 'anonymization'],
        depth: 3,
        explanation: 'Data classification: 1) PII/sensitive data: stays in user home region (EU data in EU), 2) Non-sensitive aggregated data: replicated globally for analytics, 3) Reference data (products, configs): global replication. Use data masking/anonymization before cross-border transfer. Implement data access policies at the API gateway level.',
        followUpQuestion: 'How do you handle a user who moves from EU to US? Do you migrate their data?',
        commonMistakes: ['Replicating all data everywhere', 'No data classification', 'Ignoring GDPR requirements'],
      ),
      DrillQuestion(
        id: 'cloud_4',
        question: 'Design the disaster recovery strategy. How do you achieve RPO under 1 min and RTO under 5 min?',
        hint: 'Active-active vs active-passive. Consider data replication lag and failover automation.',
        expectedKeywords: ['active active', 'active passive', 'replication', 'failover', 'rpo', 'rto', 'pilot light'],
        depth: 4,
        explanation: 'Active-active for critical services: run in all regions simultaneously, route traffic to healthy regions. Async replication with under 1s lag. For RPO under 1 min: use synchronous replication for critical data (accept higher latency), async for everything else. RTO under 5 min: automated failover with health checks, DNS switch (Route 53 health checks), and pre-warmed standby capacity (pilot light pattern).',
        followUpQuestion: 'What if the primary region fails during a write? How do you prevent data loss?',
        commonMistakes: ['Active-passive only', 'Manual failover', 'No replication monitoring'],
      ),
      DrillQuestion(
        id: 'cloud_5',
        question: 'How do you optimize costs while maintaining high availability across 3 regions?',
        hint: 'Not everything needs to run hot in all regions. Think about compute, storage, and network costs.',
        expectedKeywords: ['spot instance', 'reserved', 'savings plan', 'cold storage', 'cdn', 'traffic shaping'],
        depth: 5,
        explanation: 'Cost optimization: 1) Compute: use spot instances for non-critical workloads (saves 70%+), reserved instances for baseline, 2) Storage: tiered storage (hot in primary, warm in secondary, cold archive in S3 Glacier), 3) Network: use CDN for static content, compress payloads, 4) Traffic shaping: route users to nearest healthy region (reduces cross-region data transfer), 5) Right-sizing: auto-scale down during low traffic, use serverless (Lambda) for spiky workloads.',
        followUpQuestion: 'How do you decide which services run in all regions vs just one?',
        commonMistakes: ['Running everything hot everywhere', 'No spot instances', 'Ignoring data transfer costs'],
      ),
    ],
    solution: 'Architecture:
1. Global Load Balancer (Route 53 / Cloudflare) -> Regional ALB
2. K8s clusters per region with Istio service mesh
3. Per-region databases (Aurora Global / CockroachDB)
4. Kafka MirrorMaker for cross-region event replication
5. Monitoring: Datadog / New Relic per region + global dashboard

Key Patterns:
- Service mesh for mTLS and traffic management
- Active-active for critical path
- Data residency at API gateway
- Automated failover with health checks',
    keyTakeaways: ['Per-region service discovery', 'Hybrid sync/async communication', 'Data classification for residency', 'Active-active for sub-5-min RTO'],
  ),
]);

// ==================== HOME SCREEN ====================

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  TopicCategory? selectedCategory;
  List<UserProgress> progressList = [];

  @override
  void initState() {
    super.initState();
    _loadProgress();
  }

  Future<void> _loadProgress() async {
    final prefs = await SharedPreferences.getInstance();
    final progressJson = prefs.getStringList('userProgress') ?? [];
    setState(() {
      progressList = progressJson.map((p) => UserProgress.fromJson(jsonDecode(p))).toList();
    });
  }

  Future<void> _saveProgress() async {
    final prefs = await SharedPreferences.getInstance();
    final progressJson = progressList.map((p) => jsonEncode(p.toJson())).toList();
    await prefs.setStringList('userProgress', progressJson);
  }

  List<InterviewScenario> get filteredScenarios {
    if (selectedCategory == null) return scenarios;
    return scenarios.where((s) => s.category == selectedCategory).toList();
  }

  UserProgress? getProgress(String scenarioId) {
    try {
      return progressList.firstWhere((p) => p.scenarioId == scenarioId);
    } catch (e) {
      return UserProgress(
        scenarioId: scenarioId,
        currentDrillIndex: 0,
        drillCompleted: List<bool>.filled(
          scenarios.firstWhere((s) => s.id == scenarioId).drillQuestions.length,
          false,
        ),
        totalScore: 0,
        lastAccessed: DateTime.now(),
      );
    }
  }

  String _categoryLabel(TopicCategory cat) {
    switch (cat) {
      case TopicCategory.systemDesign: return 'System Design';
      case TopicCategory.llmOps: return 'LLM Ops';
      case TopicCategory.mlOps: return 'MLOps';
      case TopicCategory.cloudArchitecture: return 'Cloud';
      case TopicCategory.distributedSystems: return 'Distributed';
      case TopicCategory.databaseDesign: return 'Database';
      case TopicCategory.caching: return 'Caching';
      case TopicCategory.messaging: return 'Messaging';
      case TopicCategory.security: return 'Security';
      case TopicCategory.observability: return 'Observability';
    }
  }

  IconData _categoryIcon(TopicCategory cat) {
    switch (cat) {
      case TopicCategory.systemDesign: return Icons.architecture;
      case TopicCategory.llmOps: return Icons.psychology;
      case TopicCategory.mlOps: return Icons.model_training;
      case TopicCategory.cloudArchitecture: return Icons.cloud;
      case TopicCategory.distributedSystems: return Icons.hub;
      case TopicCategory.databaseDesign: return Icons.storage;
      case TopicCategory.caching: return Icons.speed;
      case TopicCategory.messaging: return Icons.message;
      case TopicCategory.security: return Icons.security;
      case TopicCategory.observability: return Icons.visibility;
    }
  }

  Color _categoryColor(TopicCategory cat) {
    switch (cat) {
      case TopicCategory.systemDesign: return const Color(0xFF6366F1);
      case TopicCategory.llmOps: return const Color(0xFFEC4899);
      case TopicCategory.mlOps: return const Color(0xFF8B5CF6);
      case TopicCategory.cloudArchitecture: return const Color(0xFF06B6D4);
      case TopicCategory.distributedSystems: return const Color(0xFFF59E0B);
      case TopicCategory.databaseDesign: return const Color(0xFF10B981);
      case TopicCategory.caching: return const Color(0xFFF97316);
      case TopicCategory.messaging: return const Color(0xFF84CC16);
      case TopicCategory.security: return const Color(0xFFEF4444);
      case TopicCategory.observability: return const Color(0xFF14B8A6);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFF6366F1).withOpacity(0.15),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.architecture, color: Color(0xFF6366F1), size: 24),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'System Design Trainer',
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                            letterSpacing: -0.5,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'Real interview scenarios from top tech companies',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),

              SizedBox(
                height: 44,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    _buildCategoryChip(null, 'All', Icons.apps, Colors.grey),
                    ...TopicCategory.values.map((cat) => _buildCategoryChip(
                      cat,
                      _categoryLabel(cat),
                      _categoryIcon(cat),
                      _categoryColor(cat),
                    )),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              Row(
                children: [
                  _buildStatCard(scenarios.length.toString(), 'Scenarios', const Color(0xFF6366F1)),
                  const SizedBox(width: 12),
                  _buildStatCard(
                    scenarios.fold<int>(0, (sum, s) => sum + s.drillQuestions.length).toString(),
                    'Drill Questions',
                    const Color(0xFF10B981),
                  ),
                  const SizedBox(width: 12),
                  _buildStatCard(
                    progressList.isEmpty ? '0%' :
                    '${(progressList.fold<double>(0, (sum, p) => sum + p.totalScore) / max(progressList.length * 100, 1) * 100).toStringAsFixed(0)}%',
                    'Avg Score',
                    const Color(0xFFF59E0B),
                  ),
                ],
              ),
              const SizedBox(height: 20),

              Expanded(
                child: filteredScenarios.isEmpty
                  ? Center(
                      child: Text(
                        'No scenarios in this category yet',
                        style: TextStyle(color: Colors.grey[700]),
                      ),
                    )
                  : ListView.builder(
                      itemCount: filteredScenarios.length,
                      itemBuilder: (context, index) => _buildScenarioCard(filteredScenarios[index]),
                    ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCategoryChip(TopicCategory? cat, String label, IconData icon, Color color) {
    final isSelected = selectedCategory == cat;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: GestureDetector(
        onTap: () => setState(() => selectedCategory = isSelected ? null : cat),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: isSelected ? color.withOpacity(0.2) : const Color(0xFF1A1A2E),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isSelected ? color : const Color(0xFF2A2A3E),
              width: 1.5,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 14, color: isSelected ? color : Colors.grey[600]),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: isSelected ? color : Colors.grey[500],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStatCard(String value, String label, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: const Color(0xFF1A1A2E),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFF2A2A3E)),
        ),
        child: Column(
          children: [
            Text(
              value,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                fontSize: 10,
                color: Colors.grey[600],
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildScenarioCard(InterviewScenario scenario) {
    final progress = getProgress(scenario.id);
    final completedDrills = progress?.drillCompleted.where((c) => c).length ?? 0;
    final totalDrills = scenario.drillQuestions.length;
    final completionPercent = totalDrills > 0 ? completedDrills / totalDrills : 0.0;
    final color = _categoryColor(scenario.category);

    return GestureDetector(
      onTap: () => _startScenario(scenario),
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0xFF13131F),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFF2A2A3E)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: color.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    scenario.company,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: color,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: const Color(0xFF2A2A3E),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    _categoryLabel(scenario.category),
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: Colors.grey[500],
                    ),
                  ),
                ),
                const Spacer(),
                if (completedDrills > 0)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: const Color(0xFF10B981).withOpacity(0.15),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      '$completedDrills/$totalDrills',
                      style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF10B981),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              scenario.title,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              scenario.initialPrompt,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                color: Colors.grey[600],
                height: 1.4,
              ),
            ),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: completionPercent,
                backgroundColor: const Color(0xFF2A2A3E),
                valueColor: AlwaysStoppedAnimation<Color>(color),
                minHeight: 4,
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _startScenario(InterviewScenario scenario) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ScenarioScreen(
          scenario: scenario,
          onProgressUpdate: (progress) {
            setState(() {
              final idx = progressList.indexWhere((p) => p.scenarioId == progress.scenarioId);
              if (idx >= 0) {
                progressList[idx] = progress;
              } else {
                progressList.add(progress);
              }
            });
            _saveProgress();
          },
        ),
      ),
    );
  }
}



// ==================== SCENARIO SCREEN ====================

class ScenarioScreen extends StatefulWidget {
  final InterviewScenario scenario;
  final Function(UserProgress) onProgressUpdate;

  const ScenarioScreen({
    super.key,
    required this.scenario,
    required this.onProgressUpdate,
  });

  @override
  State<ScenarioScreen> createState() => _ScenarioScreenState();
}

class _ScenarioScreenState extends State<ScenarioScreen> {
  int currentStep = 0;
  bool showHint = false;
  bool showExplanation = false;
  late UserProgress progress;

  @override
  void initState() {
    super.initState();
    progress = UserProgress(
      scenarioId: widget.scenario.id,
      currentDrillIndex: 0,
      drillCompleted: List<bool>.filled(
        widget.scenario.drillQuestions.length,
        false,
      ),
      totalScore: 0,
      lastAccessed: DateTime.now(),
    );
  }

  Color _depthColor(int depth) {
    switch (depth) {
      case 1: return const Color(0xFF10B981);
      case 2: return const Color(0xFF06B6D4);
      case 3: return const Color(0xFF6366F1);
      case 4: return const Color(0xFF8B5CF6);
      case 5: return const Color(0xFFEC4899);
      default: return Colors.grey;
    }
  }

  void _nextStep() {
    setState(() {
      showHint = false;
      showExplanation = false;
      currentStep++;
    });
  }

  void _markComplete() {
    if (currentStep >= 2) {
      final drillIdx = currentStep - 2;
      if (drillIdx < progress.drillCompleted.length) {
        progress.drillCompleted[drillIdx] = true;
        progress.totalScore += 20;
      }
    }
    widget.onProgressUpdate(progress);
    _nextStep();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0F),
      appBar: AppBar(
        backgroundColor: const Color(0xFF13131F),
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white70),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          widget.scenario.title,
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        ),
        actions: [
          TextButton(
            onPressed: _showSolution,
            child: const Text(
              'SOLUTION',
              style: TextStyle(
                color: Color(0xFF6366F1),
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
      body: _buildCurrentStep(),
    );
  }

  Widget _buildCurrentStep() {
    if (currentStep == 0) return _buildPromptCard();
    if (currentStep == 1) return _buildRequirementsCard();
    final drillIdx = currentStep - 2;
    if (drillIdx < widget.scenario.drillQuestions.length) {
      return _buildDrillCard(widget.scenario.drillQuestions[drillIdx]);
    }
    return _buildCompletionCard();
  }

  Widget _buildPromptCard() {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildCompanyBadge(),
          const SizedBox(height: 20),
          Text(
            widget.scenario.initialPrompt,
            style: const TextStyle(
              fontSize: 16,
              color: Colors.white,
              height: 1.6,
            ),
          ),
          const Spacer(),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: _nextStep,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF6366F1),
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Text(
                'SEE REQUIREMENTS',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 15,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRequirementsCard() {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Requirements',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 16),
          Expanded(
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFF13131F),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFF2A2A3E)),
              ),
              child: SingleChildScrollView(
                child: Text(
                  widget.scenario.requirements,
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 14,
                    height: 1.6,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: _nextStep,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF6366F1),
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Text(
                'START DRILLS',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 15,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDrillCard(DrillQuestion drill) {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: _depthColor(drill.depth).withOpacity(0.15),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  'DRILL ' + drill.depth.toString() + '/5',
                  style: TextStyle(
                    color: _depthColor(drill.depth),
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const Spacer(),
              if (showExplanation)
                IconButton(
                  icon: const Icon(Icons.restart_alt, color: Colors.white54),
                  onPressed: () => setState(() {
                    showHint = false;
                    showExplanation = false;
                  }),
                ),
            ],
          ),
          const SizedBox(height: 20),
          Text(
            drill.question,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: Colors.white,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 16),
          if (!showHint && !showExplanation)
            GestureDetector(
              onTap: () => setState(() => showHint = true),
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFF1A1A2E),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFF2A2A3E)),
                ),
                child: Row(
                  children: [
                    Icon(Icons.lightbulb_outline, color: Colors.amber[700], size: 20),
                    const SizedBox(width: 10),
                    Text(
                      'Need a hint?',
                      style: TextStyle(color: Colors.grey[500], fontSize: 14),
                    ),
                    const Spacer(),
                    Icon(Icons.chevron_right, color: Colors.grey[700], size: 18),
                  ],
                ),
              ),
            ),
          if (showHint && !showExplanation)
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.amber.withOpacity(0.08),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.amber.withOpacity(0.3)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.lightbulb, color: Colors.amber[700], size: 18),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      drill.hint,
                      style: TextStyle(
                        color: Colors.amber[200],
                        fontSize: 13,
                        height: 1.5,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          if (showExplanation) ...[
            Expanded(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: const Color(0xFF13131F),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: const Color(0xFF2A2A3E)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'EXPLANATION',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF6366F1),
                              letterSpacing: 1,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            drill.explanation,
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 14,
                              height: 1.6,
                            ),
                          ),
                          const SizedBox(height: 16),
                          const Text(
                            'FOLLOW-UP QUESTION',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFFEC4899),
                              letterSpacing: 1,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            drill.followUpQuestion,
                            style: TextStyle(
                              color: Colors.pink[200],
                              fontSize: 13,
                              height: 1.5,
                              fontStyle: FontStyle.italic,
                            ),
                          ),
                          const SizedBox(height: 16),
                          const Text(
                            'COMMON MISTAKES',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFFEF4444),
                              letterSpacing: 1,
                            ),
                          ),
                          const SizedBox(height: 8),
                          ...drill.commonMistakes.map((m) => Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('• ', style: TextStyle(color: Colors.red[400], fontSize: 14)),
                                Expanded(
                                  child: Text(
                                    m,
                                    style: TextStyle(
                                      color: Colors.red[200],
                                      fontSize: 13,
                                      height: 1.4,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          )),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
          const Spacer(),
          if (!showExplanation)
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => setState(() => showExplanation = true),
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: Color(0xFF6366F1)),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text(
                      'SHOW ANSWER',
                      style: TextStyle(
                        color: Color(0xFF6366F1),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton(
                    onPressed: _markComplete,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF10B981),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text(
                      'GOT IT',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          if (showExplanation)
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _markComplete,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF10B981),
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Text(
                  'NEXT DRILL',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildCompletionCard() {
    final allCompleted = progress.drillCompleted.every((c) => c);
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            allCompleted ? Icons.emoji_events : Icons.check_circle,
            size: 64,
            color: allCompleted ? const Color(0xFFF59E0B) : const Color(0xFF10B981),
          ),
          const SizedBox(height: 20),
          Text(
            allCompleted ? 'SCENARIO COMPLETE!' : 'SCENARIO FINISHED',
            style: const TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w800,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Score: ' + progress.totalScore.toString() + '/100',
            style: TextStyle(
              fontSize: 16,
              color: Colors.grey[500],
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 24),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFF13131F),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFF2A2A3E)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'KEY TAKEAWAYS',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF6366F1),
                    letterSpacing: 1,
                  ),
                ),
                const SizedBox(height: 12),
                ...widget.scenario.keyTakeaways.map((t) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('✓ ', style: TextStyle(color: Color(0xFF10B981), fontSize: 14)),
                      Expanded(
                        child: Text(
                          t,
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 13,
                            height: 1.4,
                          ),
                        ),
                      ),
                    ],
                  ),
                )),
              ],
            ),
          ),
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: () => Navigator.pop(context),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF6366F1),
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Text(
                'BACK TO SCENARIOS',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 15,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCompanyBadge() {
    final color = _categoryColor(widget.scenario.category);
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: color.withOpacity(0.15),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Text(
            widget.scenario.company,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: const Color(0xFF2A2A3E),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Text(
            _categoryLabel(widget.scenario.category),
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: Colors.grey[500],
            ),
          ),
        ),
      ],
    );
  }

  void _showSolution() {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF13131F),
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => DraggableScrollableSheet(
        initialChildSize: 0.7,
        maxChildSize: 0.95,
        minChildSize: 0.5,
        expand: false,
        builder: (context, scrollController) => Container(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey[700],
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              const Text(
                'SOLUTION',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 16),
              Expanded(
                child: SingleChildScrollView(
                  controller: scrollController,
                  child: Text(
                    widget.scenario.solution,
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 14,
                      height: 1.6,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _categoryLabel(TopicCategory cat) {
    switch (cat) {
      case TopicCategory.systemDesign: return 'System Design';
      case TopicCategory.llmOps: return 'LLM Ops';
      case TopicCategory.mlOps: return 'MLOps';
      case TopicCategory.cloudArchitecture: return 'Cloud';
      case TopicCategory.distributedSystems: return 'Distributed';
      case TopicCategory.databaseDesign: return 'Database';
      case TopicCategory.caching: return 'Caching';
      case TopicCategory.messaging: return 'Messaging';
      case TopicCategory.security: return 'Security';
      case TopicCategory.observability: return 'Observability';
    }
  }

  Color _categoryColor(TopicCategory cat) {
    switch (cat) {
      case TopicCategory.systemDesign: return const Color(0xFF6366F1);
      case TopicCategory.llmOps: return const Color(0xFFEC4899);
      case TopicCategory.mlOps: return const Color(0xFF8B5CF6);
      case TopicCategory.cloudArchitecture: return const Color(0xFF06B6D4);
      case TopicCategory.distributedSystems: return const Color(0xFFF59E0B);
      case TopicCategory.databaseDesign: return const Color(0xFF10B981);
      case TopicCategory.caching: return const Color(0xFFF97316);
      case TopicCategory.messaging: return const Color(0xFF84CC16);
      case TopicCategory.security: return const Color(0xFFEF4444);
      case TopicCategory.observability: return const Color(0xFF14B8A6);
    }
  }
}
