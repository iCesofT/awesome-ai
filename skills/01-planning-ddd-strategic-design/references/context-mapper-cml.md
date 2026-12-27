# Context Mapper and CML

[Context Mapper](https://contextmapper.org/) is an open-source modeling framework for strategic and tactical DDD. Its **Context Mapper Language (CML)** turns the context map, bounded contexts, subdomains and aggregates into a textual, versionable, validated model from which diagrams and service contracts are generated.

Use CML as the **source of truth** for the strategic design: the Markdown catalog and glossary explain the model, the `.cml` file defines it, and diagrams are generated from it instead of drawn by hand.

## When CML adds value

- The context map has more than 3-4 contexts or relationships with roles (OHS, PL, ACL, CF)
- The model must be reviewed in pull requests and kept in sync with the code
- You need AS_IS and TO_BE maps to plan a migration
- You want generated diagrams (context map, PlantUML component/class/state) or MDSL API contracts
- You want tool-supported refactorings (split, merge, extract shared kernel) instead of ad-hoc redraws

Skip it for a single context or a throwaway workshop sketch: a Markdown table is enough.

## Tooling

| Tool | How |
|------|-----|
| VS Code | Extension `contextmapper.context-mapper-vscode-extension` (syntax, validation, generators, refactorings as code actions) |
| Eclipse | "Context Mapper" on the Eclipse Marketplace or update site `https://contextmapper.org/eclipse-update-site/` |
| Java library | `org.contextmapper:context-mapper-dsl` (parse, validate and generate from code or CI) |
| CLI | [context-mapper-cli](https://github.com/ContextMapper/context-mapper-cli): `cm validate -i model.cml`, `cm generate -i model.cml -g context-map -o out/` (check `cm --help` for the generators of your version) |
| Reverse engineering | `org.contextmapper:context-map-discovery` (prototype): discovers contexts from Spring Boot REST APIs and relationships from `docker-compose.yml` |

Requirements: JDK 8+ and Graphviz on the `PATH` for the graphical context map generator. Generated files go to `src-gen/`.

## File layout

One model per system, at root level and in this order:

```
Domain ...            subdomains and their type
ContextMap ...        contexts contained and their relationships
BoundedContext ...    one block per context, with aggregates
UseCase / UserStory   optional user requirements
```

Large models can be split with `import "other.cml"`.

## Domain and subdomains

```cml
Domain Commerce {
  domainVisionStatement = "Sell products online with personalized recommendations"

  Subdomain CatalogDomain {
    type = CORE_DOMAIN
    domainVisionStatement = "Product definitions and pricing"
  }
  Subdomain InventoryDomain {
    type = SUPPORTING_DOMAIN
  }
  Subdomain IdentityDomain {
    type = GENERIC_SUBDOMAIN
  }
}
```

Subdomain `type`: `CORE_DOMAIN`, `SUPPORTING_DOMAIN`, `GENERIC_SUBDOMAIN`.

## Context map

```cml
ContextMap CommerceContextMap {
  type = SYSTEM_LANDSCAPE
  state = TO_BE
  contains CatalogContext, OrdersContext, InventoryContext, IdentityContext
  contains RecommendationsContext, PaymentsContext

  CatalogContext [U,OHS,PL]->[D] OrdersContext {
    implementationTechnology = "RESTful HTTP"
    exposedAggregates = Products
  }

  CatalogContext [U,PL]->[D] RecommendationsContext {
    implementationTechnology = "Kafka"
  }

  IdentityContext [SK]<->[SK] OrdersContext

  InventoryContext [U,S]->[D,C] OrdersContext {
    downstreamRights = INFLUENCER
  }

  PaymentsContext [U,OHS]->[D,ACL] OrdersContext : StripeIntegration
}
```

| Attribute | Values |
|-----------|--------|
| `type` | `SYSTEM_LANDSCAPE` (default), `ORGANIZATIONAL` (team map) |
| `state` | `AS_IS`, `TO_BE` |

### Relationship notation

| Pattern | CML | Keyword form |
|---------|-----|--------------|
| Upstream/Downstream | `A [U]->[D] B` or `B [D]<-[U] A` | `A Upstream-Downstream B` |
| Customer/Supplier | `A [U,S]->[D,C] B` | `B Customer-Supplier A` / `A Supplier-Customer B` |
| Shared Kernel | `A [SK]<->[SK] B` | `A Shared-Kernel B` |
| Partnership | `A [P]<->[P] B` | `A Partnership B` |

Roles inside the brackets: upstream `OHS` (Open Host Service), `PL` (Published Language); downstream `ACL` (Anti-Corruption Layer), `CF` (Conformist). In Customer/Supplier, `OHS` and `CF` are not allowed.

Name a relationship with `: Name`. Relationship body attributes:

- `implementationTechnology = "..."`
- `exposedAggregates = AggregateA, AggregateB` (upstream aggregates)
- `downstreamRights`: `INFLUENCER`, `OPINION_LEADER`, `VETO_RIGHT`, `DECISION_MAKER`, `MONOPOLIST`

Validation rules: every context in a relationship must be in `contains`; a `TEAM` context cannot be in a `SYSTEM_LANDSCAPE` map; every context in an `ORGANIZATIONAL` map must be a `TEAM`.

## Bounded context

```cml
BoundedContext OrdersContext implements OrdersDomain {
  type = FEATURE
  domainVisionStatement = "Manages the order lifecycle from checkout to delivery confirmation"
  responsibilities = "Orders", "Checkout", "Discount application"
  implementationTechnology = "Java 25, Spring Boot 4"
  knowledgeLevel = CONCRETE
  evolution = CUSTOM_BUILT

  Aggregate Orders {
    Entity Order {
      aggregateRoot
      - OrderId orderId
      - List<OrderLine> lines
      - Money total
      - OrderStatus status
      def void confirm();
    }
    Entity OrderLine {
      - ProductSnapshot product
      int quantity
    }
    ValueObject OrderId {
      String value key
    }
    ValueObject Money {
      BigDecimal amount
      String currency
    }
    ValueObject ProductSnapshot {
      String sku
      - Money unitPrice
    }
    enum OrderStatus {
      aggregateLifecycle
      PLACED, PAID, SHIPPED, CANCELLED
    }
    DomainEvent OrderPlaced {
      - OrderId orderId
      - Money total
    }
  }
}
```

| Attribute | Values |
|-----------|--------|
| `type` | `FEATURE`, `APPLICATION`, `SYSTEM`, `TEAM` |
| `knowledgeLevel` | `CONCRETE`, `META` |
| `evolution` | `UNDEFINED`, `GENESIS`, `CUSTOM_BUILT`, `PRODUCT`, `COMMODITY` |

- `implements` takes one or more subdomains (comma separated)
- `refines` documents that a context refines another (modeling only)
- `realizes` is only valid for `type = TEAM`: `BoundedContext OrdersSquad implements OrdersDomain realizes OrdersContext { type = TEAM }`

## Tactical building blocks

Inside an `Aggregate` (Sculptor syntax):

| Element | Syntax |
|---------|--------|
| Aggregate root | `Entity X { aggregateRoot ... }` |
| Primitive attribute | `String name`, `int quantity` |
| Reference to another type | `- Money total`, `- List<OrderLine> lines` (`List`, `Set`, `Bag`) |
| Identity attribute | `String value key` |
| Operation | `def void confirm();`, parameters referencing types with `@`: `def @OrderId place(@Cart cart);` |
| Domain event | `DomainEvent OrderPlaced { ... }` (`Event` also accepted); `Command` for commands |
| Service | `Service PricingService { @Money price(@Cart cart); }` |
| Repository | inside the root entity: `Repository OrderRepository { @Order find(@OrderId id); }` |
| Lifecycle | `enum S { aggregateLifecycle A, B }` and `def void ship() : write [ PAID -> SHIPPED* ];` (`X` exclusive or, `*` end state) |

Aggregate attributes useful for decomposition: `owner` (a TEAM context), `useCases`, `userStories`, `contentVolatility` / `likelihoodForChange` (`RARELY`, `NORMAL`, `OFTEN`), `consistencyCriticality`, `availabilityCriticality`, `securityCriticality` (`LOW`, `NORMAL`, `HIGH`).

## User requirements

```cml
UserStory PlaceOrder {
  As a "Customer"
    I want to "create" an "Order" with its "lines", "shippingAddress"
  so that "I receive the products I selected"
}

UseCase CancelOrder {
  actor = "Customer"
  interactions = "cancel" an "Order"
  benefit = "Avoid paying for products I no longer want"
}
```

Reference them from aggregates (`userStories = PlaceOrder`) or subdomains (`Subdomain OrdersDomain supports PlaceOrder { ... }`). The refactoring "Split Bounded Context by Features" uses these links.

## Generators

| Generator | Output |
|-----------|--------|
| Context Map | Graphical context map (PNG/SVG) via Graphviz |
| PlantUML | Component diagram of the map, class diagram per context, state diagrams of aggregate lifecycles, use case diagrams |
| MDSL | Microservice API contracts derived from upstream contexts and `exposedAggregates` |
| Generic (Freemarker) | Any text output (Markdown glossary, JHipster JDL, ...) from a template |
| BPMN Sketch Miner / Service Cutter | Process sketches; input for Service Cutter decomposition |

## Architectural refactorings

Apply them on the model (VS Code code actions, Eclipse `Shift+Alt+T`) and commit the resulting `.cml` diff as part of the decision record:

| ID | Refactoring |
|----|-------------|
| AR-1 | Split Aggregate by Entities |
| AR-2 | Split Bounded Context by Features |
| AR-3 | Split Bounded Context by Owner |
| AR-4 | Extract Aggregates by Volatility |
| AR-5 | Extract Aggregates by Cohesion |
| AR-6 | Merge Aggregates |
| AR-7 | Merge Bounded Contexts |
| AR-8 | Extract Shared Kernel |
| AR-9 | Suspend Partnership |
| AR-10 | Change Shared Kernel to Partnership |
| AR-11 | Change Partnership to Shared Kernel |

## Reverse engineering a Spring Boot system

```java
ContextMapDiscoverer discoverer = new ContextMapDiscoverer()
    .usingBoundedContextDiscoveryStrategies(
        new SpringBootBoundedContextDiscoveryStrategy("com.example"))
    .usingRelationshipDiscoveryStrategies(
        new DockerComposeRelationshipDiscoveryStrategy(new File("./")));
ContextMap contextMap = discoverer.discoverContextMap();
new ContextMapSerializer().serializeContextMap(contextMap, new File("./src-gen/as-is.cml"));
```

The discovered model is a starting point: one context per Spring Boot application and aggregates per REST resource. Review it, rename to the ubiquitous language and save it as the `AS_IS` map.

## Workflow

1. Write or discover the `AS_IS` map and validate it (no errors in the editor or `cm validate`)
2. Copy it to the `TO_BE` model and apply refactorings or edits until it reflects the target boundaries
3. Generate the context map and PlantUML diagrams into `src-gen/` and link them from the docs
4. Record each boundary change in an ADR that references the `.cml` diff
5. Keep the `.cml` file next to the code and update it in the same pull request that moves a boundary

## Common mistakes

| Mistake | Fix |
|---------|-----|
| Relationship to a context missing from `contains` | Add it to `contains` |
| `OHS` or `CF` in a Customer/Supplier relationship | Use plain `[U]->[D]` or drop the role |
| Team contexts in a `SYSTEM_LANDSCAPE` map | Use a separate `ORGANIZATIONAL` map |
| Editing generated diagrams | Edit the `.cml`, regenerate |
| CML names that differ from the code | Use the same names as classes and packages, or record the mapping in the glossary |

## References

- [Language reference](https://contextmapper.org/docs/language-reference/)
- [Context map](https://contextmapper.org/docs/context-map/), [Bounded context](https://contextmapper.org/docs/bounded-context/), [Aggregate](https://contextmapper.org/docs/aggregate/)
- [Generators](https://contextmapper.org/docs/generators/), [Architectural refactorings](https://contextmapper.org/docs/architectural-refactorings/)
- [Reverse engineering](https://contextmapper.org/docs/reverse-engineering/)
- [Examples](https://github.com/ContextMapper/context-mapper-examples) (DDD sample, Lakeside Mutual, insurance)
