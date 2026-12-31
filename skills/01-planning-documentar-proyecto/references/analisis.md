# Recetas de análisis por tecnología

Guía de detección para las fases 1-6. No es exhaustiva: para stacks no listados, aplica los mismos principios (buscar puntos de entrada, dependencias declaradas, acceso a datos, llamadas al exterior).

## Índice

- [Aceleradores opcionales (tree-sitter, MCPs)](#aceleradores-opcionales)
- [Java / Spring](#java--spring)
- [JavaScript / TypeScript](#javascript--typescript)
- [Python](#python)
- [.NET](#net)
- [PHP](#php)
- [COBOL y legacy](#cobol-y-legacy)
- [PL/SQL y procesos almacenados](#plsql-y-procesos-almacenados)
- [Integraciones con terceros](#integraciones)
- [Fuentes del modelo de datos](#fuentes-del-modelo-de-datos)

## Aceleradores opcionales

Comprueba disponibilidad al empezar; si no están, todo se hace con Glob/Grep/Read.

- **tree-sitter CLI** (`tree-sitter --version`): útil para volcar símbolos (clases, funciones) de ficheros grandes sin leerlos enteros: `tree-sitter parse <fichero>` o queries con gramáticas instaladas. Rentable en monolitos con ficheros de miles de líneas; para COBOL/PL-SQL el soporte de gramáticas es flojo — no insistas.
- **MCPs de análisis de código** (codebase-memory u otros): si hay herramientas MCP disponibles para indexar símbolos o consultar dependencias, úsalas para el mapa inicial (fase 1-2) en lugar de grep masivo.
- **cloc / tokei**: volumetría por lenguaje para la fase 1.

## Java / Spring

- **Módulos:** `pom.xml` (multi-módulo: `<modules>`), `settings.gradle`. Dependencias → tecnologías (spring-boot-starter-web = REST, -data-jpa = persistencia, spring-kafka, spring-batch...).
- **Entradas:** `@RestController`, `@Controller`, `@RequestMapping`/`@GetMapping`..., `@KafkaListener`, `@JmsListener`, `@RabbitListener`, `@Scheduled`, `@EventListener`, endpoints SOAP (`@WebService`, `@Endpoint`).
- **Capas:** convención `controller/service/repository` o hexagonal (`domain/application/infrastructure`). Detecta cuál sigue el proyecto y documenta desviaciones.
- **Seguridad (NFR):** `SecurityFilterChain`/`WebSecurityConfigurerAdapter`, `@PreAuthorize`, filtros JWT, config OAuth en `application.yml`.
- **Resiliencia (NFR):** `@Retryable`, Resilience4j/Hystrix (`@CircuitBreaker`), timeouts en `RestTemplate`/`WebClient`, `@Cacheable`, pools (Hikari) en configuración.
- **Config:** `application.yml`/`.properties` (y sus variantes por perfil) es oro: URLs de terceros, colas, credenciales externalizadas, feature flags.

## JavaScript / TypeScript

- **Módulos:** `package.json` (workspaces = monorepo), `tsconfig.json` paths.
- **Back:** rutas Express/Fastify (`app.get(...)`, routers), controladores Nest (`@Controller`, `@Get`), resolvers GraphQL, handlers serverless (`serverless.yml`, SAM).
- **Front:** rutas (React Router, Angular Routes, Vue Router, pages/ en Next/Nuxt) ≈ pantallas → casos de uso. Llamadas a API (axios/fetch, servicios Angular, react-query) → dependencias front→back para el C4 de contenedores.
- **Async:** clientes Kafka (kafkajs), AMQP (amqplib), SQS/SNS (aws-sdk), BullMQ/colas Redis, websockets (socket.io).

## Python

- Entradas: FastAPI/Flask decoradores de ruta, Django `urls.py` + views, tareas Celery (`@task`), consumers Kafka.
- Datos: modelos Django ORM, SQLAlchemy, migraciones Alembic/Django.

## .NET

- Entradas: controladores ASP.NET (`[ApiController]`, `[HttpGet]`), Minimal APIs, servicios WCF (`.svc`, `ServiceContract`).
- Datos: Entity Framework (`DbContext`, `DbSet`), migraciones EF.
- Config: `appsettings.json`, `web.config` (legacy: connection strings, endpoints WCF).

## PHP

- Frameworks: rutas Laravel (`routes/web.php`, `api.php`), Symfony (anotaciones/atributos, `routes.yaml`). PHP legado sin framework: busca los ficheros servidos directamente (front controllers, `index.php`, includes) y formularios HTML.
- Datos: Eloquent/Doctrine, o SQL embebido (`mysqli_query`, PDO) — en legado, grep de `SELECT|INSERT|UPDATE` da el mapa real de tablas usadas.

## COBOL y legacy

No esperes tooling: lee los fuentes directamente.

- **Estructura:** un programa por fichero (`.cbl`, `.cob`); `IDENTIFICATION DIVISION` da el nombre; `CALL '<prog>'` da el grafo de dependencias entre programas — constrúyelo con grep.
- **Datos:** copybooks (`.cpy`, `COPY <nombre>`) definen las estructuras compartidas ≈ modelo de datos. `SELECT ... ASSIGN` mapea ficheros físicos; `EXEC SQL` incrusta acceso a BD (las tablas usadas salen por grep de `EXEC SQL`).
- **Flujos:** JCL (`.jcl`) define los jobs batch: orden de pasos, programas invocados, ficheros de entrada/salida. Cada job batch relevante es candidato a diagrama de secuencia/actividad y a caso de uso ("Proceso nocturno de liquidación").
- **Pantallas:** mapas CICS/BMS o SCREEN SECTION ≈ interacciones de usuario → casos de uso online.

## PL/SQL y procesos almacenados

- Inventario: packages, procedures, functions, triggers, jobs (`DBMS_SCHEDULER`, `DBMS_JOB`). Si solo hay acceso a scripts, grep de `CREATE OR REPLACE (PACKAGE|PROCEDURE|FUNCTION|TRIGGER)`.
- El grafo de llamadas entre packages + las tablas que cada uno toca es la "vista de bloques" del sistema.
- Triggers y jobs son puntos de entrada por derecho propio: documenta qué los dispara y qué cadena ejecutan (candidatos a diagrama de secuencia).
- `UTL_HTTP`, `UTL_SMTP`, `UTL_FILE`, database links (`@dblink`) son integraciones con terceros — no las pases por alto por estar "dentro de la BD".

## Integraciones

Catálogo de búsqueda sistemática (fase 3). Para cada hallazgo registra: sistema externo, protocolo, dirección, sync/async, y fichero:línea de evidencia.

| Tipo | Qué buscar |
|---|---|
| Cliente REST saliente | `RestTemplate`, `WebClient`, `@FeignClient`, `HttpClient`, `axios`, `fetch`, `requests.`, `Guzzle`, `UTL_HTTP` + URLs en configuración |
| SOAP | WSDL en el repo, `@WebService`/`@WebServiceClient`, `JAX-WS`, `zeep`, `SoapClient` (PHP), `ServiceContract` (WCF) |
| API expuesta | Controladores/rutas (ver recetas por stack), especificaciones OpenAPI/Swagger, WSDL publicado |
| Mensajería async | Kafka (producers/consumers), JMS, RabbitMQ/AMQP, SQS/SNS, Pub/Sub, MQTT; nombres de topics/colas en configuración |
| Jobs programados | `@Scheduled`, cron en CI/K8s (`CronJob`), Celery beat, `DBMS_SCHEDULER`, JCL, Quartz |
| Ficheros | FTP/SFTP (JSch, paramiko), `UTL_FILE`, directorios compartidos en config, transferencias en JCL |
| Correo/SMS/push | JavaMail, `UTL_SMTP`, SendGrid/Twilio/FCM SDKs |
| BD externas | Datasources adicionales en config, database links, réplicas |
| Webhooks | Endpoints que reciben callbacks (busca términos webhook/callback/notify en rutas) |

En configuración (`application.yml`, `.env`, `appsettings.json`...), toda URL/host/cola que no sea del propio sistema es una integración candidata. Si no puedes identificar el sistema externo por el nombre, regístrala con `TODO: confirmar — sistema desconocido tras <url>`.

## Fuentes del modelo de datos

Por orden de fiabilidad (usa la más alta disponible; contrasta si hay varias):

1. **Migraciones/DDL:** Flyway (`db/migration/*.sql`), Liquibase, Alembic, migraciones EF/Django/Laravel, scripts `CREATE TABLE`. Reconstruye el estado final aplicando las migraciones en orden mentalmente (la última versión de cada tabla).
2. **Entidades ORM:** JPA (`@Entity`, `@ManyToOne`...), EF, Django models, Eloquent, Sequelize. Las anotaciones de relación dan las cardinalidades.
3. **SQL embebido / copybooks:** en legados sin ORM, el conjunto de tablas y columnas usadas en queries es el modelo efectivo.

Para el diagrama ER limita a las entidades de negocio relevantes (≤ 25 aprox.); tablas técnicas (audit, shedlock, quartz...) se mencionan en texto, no en el diagrama. Si hay más, agrupa por área funcional y genera un ER por área.
