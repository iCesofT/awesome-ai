---
name: documentar-proyecto
description: Analiza el código fuente de un proyecto (uno o varios repositorios, cualquier lenguaje — Java/Spring, JS/TS, Python, .NET, PHP, COBOL, PL/SQL...) y genera documentación de levantamiento en Markdown con diagramas Mermaid embebidos - arc42 completo, modelo C4 (contexto, contenedores, componentes), modelo de datos, diagramas de secuencia, integraciones con terceros, casos de uso y criterios de aceptación funcionales y no funcionales. Úsala siempre que el usuario pida documentar un proyecto o repositorio, hacer un levantamiento del estado de un proyecto, generar documentación de arquitectura (arc42, C4), extraer requisitos del código, documentar un sistema legado, o preparar documentación para un traspaso, auditoría técnica, due diligence, onboarding o migración. Actívala incluso con frases genéricas como "documenta este repo", "genera la documentación del proyecto", "necesito entender este código heredado" o "haz un análisis de arquitectura".
---

# Documentar Proyecto

Genera documentación de levantamiento del estado de un proyecto software a partir de su código fuente: arquitectura (arc42 + C4), modelo de datos, integraciones, flujos clave y requisitos (casos de uso + criterios de aceptación). Salida en Markdown con diagramas Mermaid embebidos, en español.

## Principios

1. **Evidencia primero.** Cada afirmación de la documentación debe estar respaldada por algo observado en el código (fichero, clase, configuración). No inventes arquitectura que "debería" existir.
2. **Los huecos se marcan, no se rellenan.** Lo que no sea deducible del código (NFRs de negocio, actores externos, motivación de decisiones) se documenta como `TODO: confirmar — <suposición hecha>`. La suposición siempre va explícita para que un humano pueda validarla o corregirla. No detengas el flujo para preguntar: genera todo en una pasada.
3. **Agnóstico al lenguaje.** El flujo funciona con cualquier stack. Los casos más comunes (Java/Spring, JS/TS) tienen recetas concretas en las referencias; para lenguajes sin receta (COBOL, PL/SQL, PHP legado...) aplica los mismos principios leyendo el código directamente.
4. **Tooling opcional.** Si hay tree-sitter CLI o un MCP de análisis de código disponible (p. ej. codebase-memory), aprovéchalos para mapear símbolos y dependencias más rápido. Si no, Glob/Grep/Read son suficientes. Nunca falles ni te detengas por falta de tooling.
5. **Documentación en español**, con términos técnicos en inglés donde sea lo natural (endpoint, listener, pipeline...).

## Estructura de salida

Todo se genera bajo `docs/` en la raíz del proyecto (o donde indique el usuario):

```
docs/
├── arquitectura.md          # arc42 completo (12 secciones), con diagramas mermaid embebidos
└── requisitos.md            # casos de uso + criterios de aceptación F y NF
```

Los diagramas van **embebidos directamente** en el Markdown como bloques ` ```mermaid ` — sin ficheros separados ni renderizador externo. GitHub, GitLab, VS Code, MkDocs y la mayoría de visores Markdown los renderizan de forma nativa. Esto simplifica el flujo respecto a AsciiDoc/PlantUML: no hay `include::` que mantener ni fichero fuente separado del documento que lo usa — el bloque ` ```mermaid ` dentro del `.md` es el único artefacto.

## Flujo de trabajo

Antes de la fase 2, lee `references/analisis.md` (recetas de detección por tecnología). Antes de la fase 7, lee `references/mermaid.md` y las plantillas en `assets/`.

### Fase 0 — Alcance y modo

- Determina el alcance: ¿un repo, un monorepo, varios repos que forman un sistema? Si el usuario menciona varios repos, pide sus rutas si no las tienes; cada repo será normalmente un "contenedor" en el C4.
- Comprueba si ya existe `docs/` generado por esta skill (busca los marcadores `<!-- gen: -->` descritos en `references/incremental.md`). Si existe, trabaja en **modo incremental**: lee `references/incremental.md` antes de escribir nada.

### Fase 1 — Inventario

Objetivo: mapa de alto nivel sin leer aún código en detalle.

- Lenguajes y volumen (extensiones de fichero, `cloc` si está disponible).
- Sistemas de build y manifiestos: `pom.xml`, `build.gradle`, `package.json`, `*.csproj`, `composer.json`, `requirements.txt`... De ellos extrae módulos, dependencias y versiones.
- Puntos de entrada: main classes, servidores, `Dockerfile`/`docker-compose`, definiciones CI, scripts de arranque.
- Documentación existente (README, ADRs, wikis en el repo): úsala como fuente, pero verifícala contra el código — la documentación previa suele estar desactualizada.
- Estructura de módulos/paquetes: esto alimenta el C4 de componentes y la sección 5 de arc42 (vista de bloques).

### Fase 2 — Análisis por módulo

Para cada módulo/repo identifica: responsabilidad, capas internas, dependencias entrantes/salientes, tecnologías. Aplica las recetas de `references/analisis.md` según el stack.

**Proyectos grandes (monolitos de cientos de miles de líneas, o varios repos):** no analices todo secuencialmente. Lanza subagentes de exploración en paralelo, uno por módulo/repo, con un encargo concreto: "analiza el módulo X y devuelve: responsabilidad, componentes principales, dependencias, integraciones externas, entidades de datos, flujos de negocio observados". Consolida sus resultados antes de continuar. El análisis por partes + consolidación es lo que hace viable documentar sistemas grandes.

### Fase 3 — Integraciones con terceros

Fase obligatoria y explícita: busca sistemáticamente todo punto de contacto con el exterior. El catálogo de patrones a buscar (clientes REST, SOAP/WSDL, mensajería asíncrona — Kafka, JMS, RabbitMQ, SQS —, colas, webhooks, FTP/SFTP, correo, database links, jobs programados) está en `references/analisis.md#integraciones`.

Cada integración detectada debe registrar: sistema externo (o `TODO: confirmar` si solo se ve la URL/cola), protocolo, dirección (entrante/saliente), síncrona/asíncrona, y dónde está en el código. Este inventario alimenta directamente el C4 de contexto y la sección 3 (contexto) y anexos de interfaces de arc42.

### Fase 4 — Modelo de datos (si aplica)

Fuentes por orden de fiabilidad: DDL/migraciones (Flyway, Liquibase, scripts SQL) > entidades ORM (JPA, Entity Framework, Sequelize, Doctrine...) > uso en queries. Extrae entidades, atributos clave, relaciones y cardinalidades. Si el proyecto no tiene persistencia propia, omite esta fase y el diagrama ER, indicándolo en arc42.

### Fase 5 — Flujos clave

Selecciona entre 3 y 7 flujos representativos del negocio (no CRUD triviales): los casos de uso principales, los que cruzan módulos o integraciones, y los que un recién llegado necesitaría entender primero. Trázalos por el código (entrada → capas → persistencia/integraciones → respuesta) y modélalos como diagramas de secuencia.

### Fase 6 — Inferencia de requisitos

- **Casos de uso funcionales:** derívalos de las superficies de entrada (endpoints REST, pantallas/rutas de front, listeners de mensajería, jobs). Agrúpalos por actor y objetivo de negocio, en lenguaje de negocio, no técnico ("Consultar el estado de un pedido", no "GET /orders/{id}"). Cada caso de uso lleva criterios de aceptación en formato Dado/Cuando/Entonces, derivados de la lógica observada (validaciones, ramas, errores gestionados) y de los tests existentes — los tests son la mejor fuente de criterios de aceptación.
- **Requisitos no funcionales:** solo los que tengan evidencia en el código — seguridad (autenticación/autorización configurada), rendimiento (pools, caches, timeouts, paginación), disponibilidad (retries, circuit breakers, health checks), auditoría/trazabilidad (logging, eventos), cumplimiento. Los NFRs típicos sin evidencia (SLA, RTO/RPO, volumetría) van como `TODO: confirmar` con la suposición razonable.

### Fase 7 — Generación de documentos

- Lee `references/mermaid.md` (convenciones de diagramas) y usa `assets/plantilla-arquitectura.md` y `assets/plantilla-requisitos.md` como esqueleto.
- Genera cada sección con su diagrama mermaid embebido directamente en el mismo bloque — no hay paso separado de "generar diagramas y luego el documento que los incluye".
- Respeta los marcadores `<!-- gen: -->` (ver `references/incremental.md`) para que futuras re-ejecuciones puedan actualizar sin destruir ediciones manuales.
- Toda sección arc42 debe tener contenido o un `TODO: confirmar` — nunca se deja una sección vacía sin explicación.

### Fase 8 — Validación y cierre

1. Verifica que cada bloque ` ```mermaid ` tiene una sintaxis de diagrama válida (`C4Context`/`C4Container`/`C4Component`, `erDiagram`, `sequenceDiagram`) y las referencias cruzadas dentro del propio documento (anclas de sección) apuntan a encabezados existentes.
2. Si hay `mmdc` (Mermaid CLI, `@mermaid-js/mermaid-cli`) disponible, valida cada bloque renderizándolo; si no, revisa manualmente los diagramas contra las convenciones de `references/mermaid.md`.
3. Si hay un linter Markdown disponible (`markdownlint`), pásalo sobre los `.md` generados.
4. Cuenta los `TODO: confirmar` y termina con un resumen para el usuario: qué se generó, los 5-10 hallazgos más relevantes del análisis (deuda, riesgos, sorpresas), y la lista de TODOs que necesitan confirmación humana.

## Modo headless / CI

La skill funciona sin interacción: `claude -p "Usa la skill documentar-proyecto para documentar este repositorio"`. En este modo no hay usuario a quien preguntar: aplica los valores por defecto (alcance = repo actual, salida = `docs/`) y deja todo lo dudoso como `TODO: confirmar`.

## Errores a evitar

- Documentar por plantilla en vez de por evidencia (rellenar arc42 con generalidades que valdrían para cualquier proyecto).
- Casos de uso que son un volcado 1:1 de endpoints en jerga técnica.
- Diagramas C4 con decenas de cajas: el de contexto debe caber en una pantalla; el detalle va en niveles inferiores.
- Sobrescribir ediciones manuales en re-ejecuciones (por eso existen los marcadores `<!-- gen: -->`).
- Detenerse o fallar porque falta tree-sitter, un MCP o `mmdc`: son aceleradores, no requisitos.
