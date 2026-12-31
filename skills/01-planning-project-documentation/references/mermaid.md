# Mermaid conventions

All diagrams are generated as ` ```mermaid ` blocks **embedded directly** in the `.md` that uses them (`architecture.md` / `arquitectura.md`) — there are no separate diagram files. GitHub, GitLab, VS Code, MkDocs and most Markdown viewers render them natively; no asciidoctor-diagram, kroki or other external renderer is needed.

General rules:

- Each block carries a `title` inside the diagram, in the output language.
- Readability first: if a diagram exceeds ~15 elements, split it (by functional area or module).
- Do not invent elements to "complete" a diagram: only what the code evidences. An unconfirmed external system is labeled `(TODO: confirm)` (Spanish: `(TODO: confirmar)`).
- Each diagram block is wrapped in its own `<!-- gen:start / gen:end -->` markers (see `references/incremental.md`), like any other generated section.
- The examples below are in English; translate labels, titles and descriptions when the output language is Spanish.

## C4 with Mermaid's C4 syntax

Mermaid supports C4 natively (`C4Context`, `C4Container`, `C4Component`) with syntax very close to C4-PlantUML — `Person`, `System`, `System_Ext`, `Container`, `Component`, `Rel`...

```mermaid
C4Context
    title System context diagram — <System>

    Person(user, "Order manager", "Internal business user")
    System(system, "<System>", "One-sentence description")
    System_Ext(erp, "Corporate ERP", "Receives confirmed orders (SOAP)")
    System_Ext(payments, "Payment gateway", "TODO: confirm - provider behind https://api.pay.example")

    Rel(user, system, "Manages orders", "HTTPS")
    Rel(system, erp, "Sends orders", "SOAP/HTTPS")
    Rel(system, payments, "Charges", "REST, synchronous")
```

- **Context** (`C4Context`): the system as a single box + actors + external systems (dump the phase 3 integration inventory here). One diagram.
- **Containers** (`C4Container`): deployable applications and data stores — each repo/service/front end/DB is usually a container. Group the system's containers in a `System_Boundary(...) { ... }`. State the technology in each `Container(...)`/`ContainerDb(...)`. One diagram; in multi-repo systems this is the consolidation diagram.
- **Components** (`C4Component`): inside a container, its main modules/layers. Group with `Container_Boundary(...) { ... }`. Only for containers with relevant logic (not the DB or trivial front ends). One per documented container.
- Do not generate level 4 (code): the code is its own documentation.

```mermaid
C4Container
    title Container diagram — <System>

    Person(user, "Order manager")
    System_Boundary(system, "<System>") {
        Container(front, "SPA front end", "React", "Web UI for order management")
        Container(api, "Orders API", "Spring Boot", "Business logic and orchestration")
        ContainerDb(db, "Orders DB", "PostgreSQL", "Orders and customers persistence")
    }
    System_Ext(erp, "Corporate ERP")

    Rel(user, front, "Uses", "HTTPS")
    Rel(front, api, "Calls", "REST/JSON")
    Rel(api, db, "Reads/writes", "JDBC")
    Rel(api, erp, "Sends orders", "SOAP")
```

**Compatibility note:** C4 support in Mermaid is newer than the other diagram types; if the target viewer does not render it (outdated tools or plugins), fall back to a `flowchart TB` with `subgraph` grouping by system/container and mention it in the final summary — the information is the same, only the notation changes.

## Data model (ER)

Native Mermaid `erDiagram` syntax:

```mermaid
erDiagram
    CUSTOMER ||--o{ ORDER : places

    ORDER {
        bigint id PK
        bigint customer_id FK
        varchar status
        timestamp created_at
    }
    CUSTOMER {
        bigint id PK
        varchar tax_id UK
        varchar name
    }
```

- Only significant attributes (PK, FK, discriminators, key business fields) — not every column.
- Cardinalities as evidenced (ORM annotations or DDL constraints): `||--o{` one-to-many, `||--||` one-to-one, `}o--o{` many-to-many, etc.

## Sequence diagrams

One ` ```mermaid ` block per key flow (phase 5), as a `### <Flow>` subsection of the architecture document:

```mermaid
sequenceDiagram
    title Confirm order
    actor user as Order manager
    participant front as SPA front end
    participant ctrl as OrderController
    participant svc as OrderService
    participant db as Orders DB (DB)
    participant kafka as Kafka: orders.confirmed (queue)

    user->>front: Confirms order
    front->>ctrl: POST /orders/{id}/confirm
    ctrl->>svc: confirm(id)
    svc->>db: UPDATE status
    svc->>kafka: OrderConfirmedEvent
    svc-->>ctrl: OrderDTO
    ctrl-->>front: 200 OK
    alt invalid order
        svc-->>ctrl: InvalidOrderException
        ctrl-->>front: 409 Conflict
    end
```

- Participants use the real class/module names (traceability to the code).
- Unlike PlantUML, Mermaid has no distinct visual stereotypes for `database`/`queue`/`actor` beyond `actor` vs `participant` — state it in the alias text itself (e.g. `Orders DB (DB)`) so the information is not lost.
- Include the relevant error branches (`alt`) — they are often the most valuable part.
- Level of detail: layers and systems, not every private method.
