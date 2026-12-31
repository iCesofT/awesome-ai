# Convenciones Mermaid

Todos los diagramas se generan como bloques ` ```mermaid ` **embebidos directamente** en el `.md` que los usa (`arquitectura.md`) — no hay ficheros de diagrama separados. GitHub, GitLab, VS Code, MkDocs y la mayoría de visores Markdown renderizan estos bloques de forma nativa: no hace falta asciidoctor-diagram, kroki ni ningún renderizador externo para verlos.

Reglas generales:

- Cada bloque lleva un `title` en español dentro del propio diagrama.
- Legibilidad ante todo: si un diagrama supera ~15 elementos, divídelo (por área funcional, por módulo).
- No inventes elementos para "completar" el diagrama: solo lo evidenciado en código. Un sistema externo no confirmado se etiqueta `(TODO: confirmar)`.
- Cada bloque de diagrama va envuelto en sus propios marcadores `<!-- gen:inicio / gen:fin -->` (ver `references/incremental.md`), igual que cualquier otra sección generada.

## C4 con la sintaxis C4 de Mermaid

Mermaid soporta diagramas C4 nativamente (`C4Context`, `C4Container`, `C4Component`) con una sintaxis muy similar a C4-PlantUML — `Person`, `System`, `System_Ext`, `Container`, `Component`, `Rel`...

```mermaid
C4Context
    title Diagrama de contexto — <Sistema>

    Person(usuario, "Gestor de pedidos", "Usuario interno de negocio")
    System(sistema, "<Sistema>", "Descripción en una frase")
    System_Ext(erp, "ERP corporativo", "Recibe pedidos confirmados (SOAP)")
    System_Ext(pagos, "Pasarela de pagos", "TODO: confirmar - proveedor tras https://api.pay.example")

    Rel(usuario, sistema, "Gestiona pedidos", "HTTPS")
    Rel(sistema, erp, "Envía pedidos", "SOAP/HTTPS")
    Rel(sistema, pagos, "Cobra", "REST, síncrono")
```

- **Contexto** (`C4Context`): el sistema como caja única + actores + sistemas externos (aquí vuelca el inventario de integraciones de la fase 3). Un solo diagrama.
- **Contenedores** (`C4Container`): aplicaciones desplegables y almacenes de datos — cada repo/servicio/front/BD suele ser un contenedor. Agrupa los contenedores del sistema en un `System_Boundary(...) { ... }`. Indica tecnología en cada `Container(...)`/`ContainerDb(...)`. Un solo diagrama; en sistemas multi-repo este es el diagrama de consolidación.
- **Componentes** (`C4Component`): dentro de un contenedor, sus módulos/capas principales. Agrupa con `Container_Boundary(...) { ... }`. Solo para los contenedores con lógica relevante (no para la BD ni fronts triviales). Uno por contenedor documentado.
- No generes el nivel 4 (código): el código ya es su propia documentación.

```mermaid
C4Container
    title Diagrama de contenedores — <Sistema>

    Person(usuario, "Gestor de pedidos")
    System_Boundary(sistema, "<Sistema>") {
        Container(front, "Front SPA", "React", "UI web de gestión de pedidos")
        Container(api, "API Pedidos", "Spring Boot", "Lógica de negocio y orquestación")
        ContainerDb(bd, "BD Pedidos", "PostgreSQL", "Persistencia de pedidos y clientes")
    }
    System_Ext(erp, "ERP corporativo")

    Rel(usuario, front, "Usa", "HTTPS")
    Rel(front, api, "Llama", "REST/JSON")
    Rel(api, bd, "Lee/escribe", "JDBC")
    Rel(api, erp, "Envía pedidos", "SOAP")
```

**Nota de compatibilidad:** el soporte de C4 en Mermaid es más reciente que el resto de tipos de diagrama; si el visor de destino no lo renderiza (herramientas o plugins desactualizados), usa como alternativa un `flowchart TB` con `subgraph` para agrupar por sistema/contenedor y anótalo en el resumen final — la información es la misma, solo cambia la notación.

## Modelo de datos (ER)

Sintaxis `erDiagram` nativa de Mermaid:

```mermaid
erDiagram
    CLIENTE ||--o{ PEDIDO : realiza

    PEDIDO {
        bigint id PK
        bigint cliente_id FK
        varchar estado
        timestamp fecha_creacion
    }
    CLIENTE {
        bigint id PK
        varchar nif UK
        varchar nombre
    }
```

- Solo atributos significativos (PK, FK, discriminadores, campos de negocio clave) — no todas las columnas.
- Cardinalidades según lo evidenciado (anotaciones ORM o constraints DDL): `||--o{` uno-a-muchos, `||--||` uno-a-uno, `}o--o{` muchos-a-muchos, etc.

## Diagramas de secuencia

Un bloque ` ```mermaid ` por flujo clave (fase 5), como sección `### <Flujo>` en `arquitectura.md`:

```mermaid
sequenceDiagram
    title Confirmar pedido
    actor Gestor as usuario
    participant "Front SPA" as front
    participant "PedidoController" as ctrl
    participant "PedidoService" as svc
    participant "BD Pedidos (DB)" as bd
    participant "Kafka: pedidos.confirmados (queue)" as kafka

    usuario->>front: Confirma pedido
    front->>ctrl: POST /pedidos/{id}/confirmar
    ctrl->>svc: confirmar(id)
    svc->>bd: UPDATE estado
    svc->>kafka: PedidoConfirmadoEvent
    svc-->>ctrl: PedidoDTO
    ctrl-->>front: 200 OK
    alt pedido no válido
        svc-->>ctrl: PedidoInvalidoException
        ctrl-->>front: 409 Conflict
    end
```

- Participantes con los nombres reales de las clases/módulos (trazabilidad al código).
- A diferencia de PlantUML, Mermaid no tiene estereotipos visuales distintos para `database`/`queue`/`actor` más allá de `actor` vs `participant` — indícalo en el propio texto del alias (p. ej. `"BD Pedidos (DB)"`) para no perder esa información.
- Incluye las ramas de error relevantes (`alt`) — suelen ser la parte más valiosa.
- Nivel de detalle: capas y sistemas, no cada método privado.
