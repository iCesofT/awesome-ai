# Troubleshooting Layered Architectures

## Use case tests require a running database

Business logic has leaked into the infrastructure layer. Move every database call behind a repository port and inject an in-memory adapter in tests. The use case constructor accepts the port, never the concrete adapter.

## Circular dependencies between layers

A use case depends on a concrete adapter instead of its port. Enforce the rule: the application layer depends only on the domain layer, never on adapters or infrastructure. In Java, guard it with ArchUnit or Maven module boundaries.

## Framework annotations in domain entities

If `@Entity`, `@Column`, `@JsonProperty` (or ORM/serialization decorators in other languages) appear on domain entities, the domain is no longer pure. Create a separate persistence model in the infrastructure adapter and map to and from the domain entity inside the repository adapter.

## All logic ending up in controllers

A controller method does three things only: parse the request, call a use case, map the response. Anything else belongs in a use case or the domain.

## Value objects failing too late

Validate invariants in the constructor (or record compact constructor) so an invalid `Email` or `Money` cannot exist. Bad data is rejected at the boundary, not deep inside business logic.

## Context bleed across bounded contexts

If the `Order` context imports `User` entities from the `Identity` context, introduce an Anti-Corruption Layer. `Order` holds its own `CustomerId` value object and calls `Identity` only through an explicit port.
