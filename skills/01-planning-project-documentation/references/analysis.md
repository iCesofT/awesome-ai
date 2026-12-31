# Analysis recipes per technology

Detection guide for phases 1-6. Not exhaustive: for unlisted stacks apply the same principles (look for entry points, declared dependencies, data access, outbound calls).

## Index

- [Optional accelerators (tree-sitter, MCPs)](#optional-accelerators)
- [Java / Spring](#java--spring)
- [JavaScript / TypeScript](#javascript--typescript)
- [Python](#python)
- [.NET](#net)
- [PHP](#php)
- [COBOL and legacy](#cobol-and-legacy)
- [PL/SQL and stored procedures](#plsql-and-stored-procedures)
- [Third-party integrations](#integrations)
- [Data model sources](#data-model-sources)

## Optional accelerators

Check availability at the start; if absent, everything is done with Glob/Grep/Read.

- **tree-sitter CLI** (`tree-sitter --version`): dumps symbols (classes, functions) from large files without reading them whole: `tree-sitter parse <file>` or queries with installed grammars. Worth it for monoliths with files of thousands of lines; grammar support for COBOL/PL-SQL is weak — do not insist.
- **Code-analysis MCPs** (codebase-memory, codegraph or others): if MCP tools exist to index symbols or query dependencies, use them for the initial map (phases 1-2) instead of mass grep.
- **cloc / tokei**: volume per language for phase 1.

## Java / Spring

- **Modules:** `pom.xml` (multi-module: `<modules>`), `settings.gradle`. Dependencies → technologies (spring-boot-starter-web = REST, -data-jpa = persistence, spring-kafka, spring-batch...).
- **Entry points:** `@RestController`, `@Controller`, `@RequestMapping`/`@GetMapping`..., `@KafkaListener`, `@JmsListener`, `@RabbitListener`, `@Scheduled`, `@EventListener`, SOAP endpoints (`@WebService`, `@Endpoint`).
- **Layers:** `controller/service/repository` convention or hexagonal (`domain/application/infrastructure`). Detect which one the project follows and document deviations.
- **Security (NFR):** `SecurityFilterChain`/`WebSecurityConfigurerAdapter`, `@PreAuthorize`, JWT filters, OAuth config in `application.yml`.
- **Resilience (NFR):** `@Retryable`, Resilience4j/Hystrix (`@CircuitBreaker`), timeouts in `RestTemplate`/`WebClient`, `@Cacheable`, pools (Hikari) in configuration.
- **Config:** `application.yml`/`.properties` (and profile variants) is gold: third-party URLs, queues, externalized credentials, feature flags.

## JavaScript / TypeScript

- **Modules:** `package.json` (workspaces = monorepo), `tsconfig.json` paths.
- **Back end:** Express/Fastify routes (`app.get(...)`, routers), Nest controllers (`@Controller`, `@Get`), GraphQL resolvers, serverless handlers (`serverless.yml`, SAM).
- **Front end:** routes (React Router, Angular Routes, Vue Router, pages/ in Next/Nuxt) ≈ screens → use cases. API calls (axios/fetch, Angular services, react-query) → front→back dependencies for the C4 container diagram.
- **Async:** Kafka clients (kafkajs), AMQP (amqplib), SQS/SNS (aws-sdk), BullMQ/Redis queues, websockets (socket.io).

## Python

- Entry points: FastAPI/Flask route decorators, Django `urls.py` + views, Celery tasks (`@task`), Kafka consumers.
- Data: Django ORM models, SQLAlchemy, Alembic/Django migrations.

## .NET

- Entry points: ASP.NET controllers (`[ApiController]`, `[HttpGet]`), Minimal APIs, WCF services (`.svc`, `ServiceContract`).
- Data: Entity Framework (`DbContext`, `DbSet`), EF migrations.
- Config: `appsettings.json`, `web.config` (legacy: connection strings, WCF endpoints).

## PHP

- Frameworks: Laravel routes (`routes/web.php`, `api.php`), Symfony (annotations/attributes, `routes.yaml`). Legacy PHP without a framework: look for directly served files (front controllers, `index.php`, includes) and HTML forms.
- Data: Eloquent/Doctrine, or embedded SQL (`mysqli_query`, PDO) — in legacy code, grepping `SELECT|INSERT|UPDATE` gives the real map of tables used.

## COBOL and legacy

Do not expect tooling: read the sources directly.

- **Structure:** one program per file (`.cbl`, `.cob`); `IDENTIFICATION DIVISION` gives the name; `CALL '<prog>'` gives the program dependency graph — build it with grep.
- **Data:** copybooks (`.cpy`, `COPY <name>`) define the shared structures ≈ data model. `SELECT ... ASSIGN` maps physical files; `EXEC SQL` embeds DB access (the tables used come from grepping `EXEC SQL`).
- **Flows:** JCL (`.jcl`) defines batch jobs: step order, invoked programs, input/output files. Each relevant batch job is a candidate for a sequence/activity diagram and a use case ("Nightly settlement process").
- **Screens:** CICS/BMS maps or SCREEN SECTION ≈ user interactions → online use cases.

## PL/SQL and stored procedures

- Inventory: packages, procedures, functions, triggers, jobs (`DBMS_SCHEDULER`, `DBMS_JOB`). With script access only, grep `CREATE OR REPLACE (PACKAGE|PROCEDURE|FUNCTION|TRIGGER)`.
- The call graph between packages + the tables each touches is the system's "building block view".
- Triggers and jobs are entry points in their own right: document what fires them and what chain they run (candidates for sequence diagrams).
- `UTL_HTTP`, `UTL_SMTP`, `UTL_FILE`, database links (`@dblink`) are third-party integrations — do not overlook them because they live "inside the DB".

## Integrations

Systematic search catalog (phase 3). For each finding record: external system, protocol, direction, sync/async, and file:line evidence.

| Type | What to look for |
|---|---|
| Outbound REST client | `RestTemplate`, `WebClient`, `@FeignClient`, `HttpClient`, `axios`, `fetch`, `requests.`, `Guzzle`, `UTL_HTTP` + URLs in configuration |
| SOAP | WSDL in the repo, `@WebService`/`@WebServiceClient`, `JAX-WS`, `zeep`, `SoapClient` (PHP), `ServiceContract` (WCF) |
| Exposed API | Controllers/routes (see stack recipes), OpenAPI/Swagger specs, published WSDL |
| Async messaging | Kafka (producers/consumers), JMS, RabbitMQ/AMQP, SQS/SNS, Pub/Sub, MQTT; topic/queue names in configuration |
| Scheduled jobs | `@Scheduled`, cron in CI/K8s (`CronJob`), Celery beat, `DBMS_SCHEDULER`, JCL, Quartz |
| Files | FTP/SFTP (JSch, paramiko), `UTL_FILE`, shared directories in config, JCL transfers |
| Mail/SMS/push | JavaMail, `UTL_SMTP`, SendGrid/Twilio/FCM SDKs |
| External DBs | Additional datasources in config, database links, replicas |
| Webhooks | Endpoints receiving callbacks (look for webhook/callback/notify in routes) |

In configuration (`application.yml`, `.env`, `appsettings.json`...), any URL/host/queue not belonging to the system itself is a candidate integration. If you cannot identify the external system by name, record it as `TODO: confirm — unknown system behind <url>`.

## Data model sources

In order of reliability (use the highest available; cross-check if several):

1. **Migrations/DDL:** Flyway (`db/migration/*.sql`), Liquibase, Alembic, EF/Django/Laravel migrations, `CREATE TABLE` scripts. Rebuild the final state by mentally applying migrations in order (the latest version of each table).
2. **ORM entities:** JPA (`@Entity`, `@ManyToOne`...), EF, Django models, Eloquent, Sequelize. Relationship annotations give the cardinalities.
3. **Embedded SQL / copybooks:** in legacy systems without ORM, the set of tables and columns used in queries is the effective model.

Limit the ER diagram to the relevant business entities (≤ ~25); technical tables (audit, shedlock, quartz...) are mentioned in text, not in the diagram. If there are more, group by functional area and generate one ER per area.
