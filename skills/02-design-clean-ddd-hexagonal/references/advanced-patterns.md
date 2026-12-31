# Advanced Patterns — Bounded Contexts, ACL, Onion Architecture

Load this file when the main skill's single-service walkthrough isn't
enough: multiple bounded contexts, context mapping between them, an
Anti-Corruption Layer implementation, or comparing Onion Architecture to
Clean/Hexagonal. Examples use Python; the patterns are language-agnostic —
see `ddd-strategic-design` (`01-planning-ddd-strategic-design`) for the
strategic-design vocabulary this file assumes (bounded context, ubiquitous
language, context map).

---

## DDD Bounded Context Mapping

A **context map** documents how bounded contexts relate and depend on each
other. Pick the relationship deliberately — it determines how much
coordination cost and coupling each context pair carries.

| Pattern | When | Coupling |
|---|---|---|
| **Shared Kernel** | Two teams jointly own a small, stable shared model (e.g., `Money`, `CustomerId`) | High — changes require both teams' agreement |
| **Customer-Supplier** | Upstream context's team prioritizes downstream's needs in planning | Medium — downstream has influence, not veto |
| **Conformist** | Downstream simply adopts the upstream model as-is, no translation | Low effort, high coupling to upstream's model |
| **Anti-Corruption Layer (ACL)** | Downstream needs to protect its own model from an upstream (or legacy/external) model it doesn't control | Low — translation layer absorbs upstream changes |
| **Open Host Service (OHS)** | Upstream publishes a stable, well-documented API/protocol for many consumers | Low — consumers depend on the published contract, not internals |
| **Published Language** | A shared, well-documented interchange format (e.g., a versioned event schema) mediates integration | Low — both sides depend on the schema, not each other |
| **Separate Ways** | No integration is worth the cost; duplicate the small amount of shared logic | None — full independence |

### Example Context Map (e-commerce)

```
┌──────────────┐   OHS / Published Language   ┌──────────────┐
│   Catalog    │ ────────────────────────────▶│   Ordering    │
│  (upstream)  │   ProductListedEvent v2        │ (downstream) │
└──────────────┘                                └──────┬───────┘
                                                         │ ACL
                                                         ▼
┌──────────────┐   Conformist                  ┌──────────────┐
│   Legacy      │ ─────────────────────────────▶│   Ordering    │
│   ERP (SOAP)  │   (translated at the ACL)      │ (downstream) │
└──────────────┘                                └──────┬───────┘
                                                         │ Customer-Supplier
                                                         ▼
                                                 ┌──────────────┐
                                                 │   Shipping    │
                                                 └──────────────┘
```

`Ordering` conforms to `Catalog`'s published event schema directly (low
coupling, no translation needed — the schema is designed to be stable), but
wraps the legacy ERP behind an ACL because the ERP's SOAP/XML model doesn't
map cleanly onto `Ordering`'s domain language.

---

## Full Multi-Service Project Tree

Each bounded context gets its own Clean/Hexagonal internal structure. A
shared kernel, if any, is a separate, deliberately small package — not a
place to dump "common" code that hasn't earned cross-context sharing.

```
services/
├── catalog/
│   ├── domain/
│   │   ├── entities/product.py
│   │   ├── value_objects/sku.py
│   │   └── interfaces/product_repository.py
│   ├── use_cases/publish_product.py
│   ├── adapters/
│   │   ├── repositories/postgres_product_repository.py
│   │   └── events/product_listed_publisher.py
│   └── infrastructure/
│
├── ordering/
│   ├── domain/
│   │   ├── entities/order.py
│   │   ├── value_objects/order_line.py
│   │   └── interfaces/order_repository.py
│   ├── use_cases/place_order.py
│   ├── adapters/
│   │   ├── repositories/postgres_order_repository.py
│   │   ├── acl/                       # Anti-Corruption Layer
│   │   │   ├── legacy_erp_client.py    # speaks SOAP/XML
│   │   │   └── erp_inventory_translator.py  # SOAP model → domain model
│   │   └── events/
│   │       ├── product_listed_consumer.py   # consumes Catalog's OHS event
│   │       └── order_placed_publisher.py
│   └── infrastructure/
│
├── shipping/
│   ├── domain/
│   ├── use_cases/
│   ├── adapters/
│   └── infrastructure/
│
└── shared_kernel/          # Deliberately minimal — cross-team agreement required to change
    ├── money.py
    └── customer_id.py
```

**Rule of thumb:** if two contexts need to share more than a handful of
small, stable value objects, that's a signal the boundary is drawn wrong —
reconsider whether they're really one context split in two.

---

## Anti-Corruption Layer — Implementation

The ACL has two parts: a **client** that speaks the external system's
protocol, and a **translator** that converts the external model into the
downstream context's own domain model. The downstream domain and use cases
never see the external shape.

```python
# adapters/acl/legacy_erp_client.py
class LegacyErpClient:
    """Speaks the legacy ERP's SOAP/XML protocol. Nothing outside
    the ACL package should import this directly."""

    def __init__(self, soap_client: "SoapClient"):
        self._soap = soap_client

    def fetch_inventory_record(self, sku: str) -> dict:
        response = self._soap.call("GetInventoryBySku", {"SKU": sku})
        return response  # raw ERP shape: {"SKU_CODE": ..., "QTY_ON_HAND": ..., "WH_ID": ...}


# adapters/acl/erp_inventory_translator.py
from domain.value_objects.sku import Sku
from domain.entities.inventory_snapshot import InventorySnapshot

class ErpInventoryTranslator:
    """Anti-Corruption Layer: translates the ERP's model into our domain
    model. This is the only place that understands both shapes."""

    def __init__(self, client: LegacyErpClient):
        self._client = client

    def get_inventory_snapshot(self, sku: Sku) -> InventorySnapshot:
        raw = self._client.fetch_inventory_record(str(sku))
        return InventorySnapshot(
            sku=sku,
            quantity_on_hand=int(raw["QTY_ON_HAND"]),
            warehouse_id=raw["WH_ID"],
        )


# use_cases/check_availability.py
class CheckAvailabilityUseCase:
    """Depends on the ACL's translator output (our domain model),
    never on LegacyErpClient or the raw SOAP shape."""

    def __init__(self, inventory_source: ErpInventoryTranslator):
        self._inventory_source = inventory_source

    def execute(self, sku: Sku) -> bool:
        snapshot = self._inventory_source.get_inventory_snapshot(sku)
        return snapshot.quantity_on_hand > 0
```

**Why this matters:** when the ERP changes its SOAP schema (it will), only
`LegacyErpClient` and `ErpInventoryTranslator` change. `CheckAvailabilityUseCase`
and everything in `domain/` are untouched — the corruption stops at the
ACL boundary.

---

## Onion Architecture vs Clean vs Hexagonal

All three enforce the same dependency rule (dependencies point inward) and
are largely interchangeable in practice; teams pick one vocabulary and
stick with it. The differences are in how many named rings/layers they
prescribe and where they draw the port/adapter line explicitly.

| Aspect | Onion Architecture | Clean Architecture | Hexagonal (Ports & Adapters) |
|---|---|---|---|
| Core idea | Concentric rings, domain model at the center | Concentric rings + explicit use-case layer | Application core with explicit ports; adapters plug into ports |
| Named layers | Domain Model → Domain Services → Application Services → Infrastructure | Entities → Use Cases → Interface Adapters → Frameworks/Drivers | Application Core (domain + use cases) → Ports (interfaces) → Adapters |
| Where "use cases" live | Application Services ring | Explicit Use Cases ring (its defining feature) | Inside the Application Core, alongside domain |
| Where ports are named | Implicit — interfaces defined in Domain Services | Implicit — "Interface Adapters" ring | Explicit — "ports" is the core vocabulary |
| Best fit | Domain-heavy systems where the ring metaphor helps communicate layering to a team | Systems where the use-case/interactor boundary needs to be explicit (e.g., many entry points sharing logic) | Systems with many symmetric entry/exit points (API, CLI, message queue, tests) where "swap the adapter" is a common operation |
| Practical takeaway | Don't debate ring-count vocabulary with a team already using one of the other two — the dependency rule is what matters, not the diagram's name | | |

**In this repo's skill set:** the main `SKILL.md` uses Clean Architecture's
directory naming (`domain/`, `use_cases/`, `adapters/`, `infrastructure/`)
combined with Hexagonal's port/adapter vocabulary — this is the most common
convention in practice and the one `clean-ddd-hexagonal`
(`02-design-clean-ddd-hexagonal`) also follows. Prefer consistency with the
existing codebase's naming over switching vocabularies mid-project.
