# awesome-ai

A curated collection of AI agents and skills for the full software development lifecycle. Designed to be used with AI-powered development tools (Claude Code, Cursor, Copilot, etc.), each agent and skill provides structured, unambiguous guidance that AI assistants can follow precisely.

---

## Overview

| Category | Count | Description |
|---|---|---|
| Agents | 18 | Role-based AI agents for specialized engineering tasks |
| Lifecycle Skills | 47 | Phase-organized skills from planning to deployment |

---

## Agents

Agents are self-contained prompt definitions that give an AI assistant a specialized role, workflow, and quality standards. Each agent preloads only the 1–4 skills central to its role and loads any other skill on demand with the Skill tool, keeping its starting context small.

### ADR Generator
**File:** `agents/adr-generator.agent.md`

Produces structured Architectural Decision Records (ADRs). Generates numbered markdown files under `/docs/adr/` with front matter, context, decision rationale, consequences, alternatives considered, implementation notes, and references. Includes a 13-point quality checklist.

### API Architect
**File:** `agents/api-architect.agent.md`

Designs and implements API connectivity layers. Takes a target language, endpoint URL, DTOs, and REST methods as input and returns full working code (no templates) organized in a three-layer architecture: service, manager, and resilience. Supports circuit breaker, bulkhead, throttling, and retry/backoff configuration.

### Architecture Analyzer
**File:** `agents/architecture-analyzer.agent.md`

Reverse-engineers a whole application from a `codegraph` graph or a tree-sitter index (falling back to direct exploration) and produces C4 documentation up to the Components level (Mermaid and PlantUML) plus a DDD decomposition proposal: bounded contexts, aggregates, context map and migration plan, with AS_IS and TO_BE models in Context Mapper CML. For arc42, data model, integrations and inferred requirements it hands off to the `01-planning-documentar-proyecto` skill.

### Code Reviewer
**File:** `agents/code-reviewer.agent.md`

Read-only multi-axis review of a diff, branch or PR: correctness, design, readability, tests, security and performance. Reports findings by severity with `path:line` and a concrete failure scenario, separating bugs from suggestions.

### Context Architect
**File:** `agents/context-architect.agent.md`

Read-only planner that maps all files affected by a planned change before implementation begins. Returns a context map listing primary files, secondary/dependency files, test coverage, relevant patterns, and a suggested implementation sequence to avoid cascading surprises.

### FastAPI Expert
**File:** `agents/fastapi-expert.agent.md`

FastAPI specialist: async Python, Pydantic models, REST/OpenAPI design, SQLAlchemy, background jobs, SSE and production patterns. Implements changes directly unless asked for analysis only.

### Modernization Agent
**File:** `agents/modernization.agent.md`

Guides a human-in-the-loop full project modernization. Supports any stack (.NET, Java, Python, Node.js, Go, PHP, Ruby, etc.). Runs a 9-step process from stack identification through technology selection to implementation planning. Produces per-feature documentation, technology recommendations, and a master README under a `/modernizedone/` output structure.

### PostgreSQL DBA
**File:** `agents/postgresql-dba.agent.md`

Manages and maintains PostgreSQL databases through `psql` with connection settings taken from the environment. Handles schema review, query optimization, backups/restores, performance monitoring, and security; asks for confirmation before any DDL/DML.

### Principal Software Engineer
**File:** `agents/principal-software-engineer.agent.md`

Provides expert-level engineering guidance modeled after Martin Fowler's approach. Balances craft excellence with pragmatic delivery. Covers requirements analysis, implementation with GoF patterns, SOLID/DRY/YAGNI/KISS principles, clean code, test automation, and technical debt management (logged as GitHub Issues).

### Prompt Builder
**File:** `agents/prompt-builder.agent.md`

Engineers and validates high-quality prompts through systematic improvement cycles. Operates in two personas — Prompt Builder (creates/improves) and Prompt Tester (validates) — running up to three research/test/improve cycles. Enforces imperative language, specificity, logical flow, and evidence-backed content.

### Prompt Engineer
**File:** `agents/prompt-engineer.agent.md`

Analyzes and restructures existing prompts. Evaluates simplicity, chain-of-thought, structure, examples, complexity, specificity, and prioritization. Returns a detailed reasoning analysis followed by the full improved prompt verbatim.

### Python Expert
**File:** `agents/python-expert.agent.md`

Python 3.10–3.14 expert: modern typing (PEP 695), async patterns, packaging with uv/poetry, Typer CLIs, pytest and quality tooling. Implements changes directly unless asked for analysis only.

### QA Subagent
**File:** `agents/qa-subagent.agent.md`

Operates under the philosophy "assume it's broken until proven otherwise." Produces a test plan covering happy path, boundary, negative, error handling, concurrency, and security cases. Runs exploratory testing and delivers a structured findings report.

### Security Reviewer
**File:** `agents/security-reviewer.agent.md`

Read-only security and privacy audit: OWASP Top 10, authn/authz, injection, secrets, Spring Security configuration, sensitive data in logs (IBAN, PAN, DNI, tokens) and GDPR handling of personal data. Never prints discovered secrets.

### Software Engineer Agent
**File:** `agents/software-engineer.agent.md`

Delivers production-ready code, executing the delegated task end to end without pausing for confirmation while respecting the permission model, then handing back a documented result. Follows the testing pyramid (many unit → focused integration → few E2E). Process: Analyze → Design → Implement → Validate → Reflect → Handoff. Enforces SOLID, clean code, and comprehensive quality gates throughout.

### Specification
**File:** `agents/specification.agent.md`

Generates or updates AI-ready specification documents. Output is precise and unambiguous markdown saved under `/spec/` as `spec-[category]-[name].md`. Sections include: purpose/scope, definitions, requirements, interfaces, acceptance criteria, testing strategy, rationale, dependencies, examples, and validation criteria.

### Streamlit Expert
**File:** `agents/streamlit-expert.agent.md`

Streamlit specialist: interactive data apps, session state, caching, layouts, widgets, multipage apps and deployment. Implements changes directly unless asked for analysis only.

### Tech Debt Remediation Plan
**File:** `agents/tech-debt-remediation-plan.agent.md`

Produces a comprehensive technical debt analysis and remediation plan (analysis only — no code changes). Scores each item on ease of remediation (1–5), impact (1–5), and risk (low/medium/high). Outputs a summary table plus detailed plans for missing test coverage, outdated docs, poor modularity, and deprecated dependencies.

---

## Lifecycle Skills

The `skills/` directory contains 47 skills organized by development phase. Each skill is a standalone folder with its own prompt definition, reference material, and examples.

### Phase 01 — Planning & Specification

| Skill | Description |
|---|---|
| `01-planning-architecture-adrs` | Create and maintain Architectural Decision Records |
| `01-planning-architecture-designer` | High-level system architecture and design guidance |
| `01-planning-architecture-review` | Review existing architecture for gaps and risks |
| `01-planning-backend-patterns` | Identify appropriate backend patterns for requirements |
| `01-planning-create-specification` | Author structured functional specifications |
| `01-planning-ddd-strategic-design` | Define bounded contexts and subdomains, modeled in Context Mapper CML |
| `01-planning-documentar-proyecto` | Reverse-engineer a codebase into arc42 + C4 docs, data model, integrations and inferred requirements (Spanish output, Mermaid diagrams) |
| `01-planning-microservices-patterns` | Design microservices architecture and communication patterns |
| `01-planning-openapi-spec-generation` | Generate OpenAPI 3.1 specifications |
| `01-planning-spec-driven-development` | Drive implementation from a written specification |

### Phase 02 — Design & Architecture

| Skill | Description |
|---|---|
| `02-design-api-design` | Design RESTful and GraphQL APIs |
| `02-design-clean-code` | Apply clean code principles to existing code |
| `02-design-clean-ddd-hexagonal` | Tactical DDD with Clean Architecture and Hexagonal ports/adapters, CQRS and events |
| `02-design-code-review-and-quality` | Conduct thorough code reviews |
| `02-design-coding-standards` | Establish and enforce coding standards |
| `02-design-design-patterns` | Apply GoF and enterprise design patterns |
| `02-design-grpc-design` | Design gRPC services and protobuf schemas |
| `02-design-solid-principles` | Apply SOLID principles to object-oriented code |

### Phase 03 — Development & Implementation

| Skill | Description |
|---|---|
| `03-development-caching-patterns` | Implement caching strategies (local, distributed, CDN) |
| `03-development-code-simplification` | Simplify and reduce complexity in existing code |
| `03-development-concurrency-review` | Identify and fix concurrency issues |
| `03-development-debugging-and-error-recovery` | Debug and recover from errors systematically |
| `03-development-error-handling-patterns` | Implement robust error handling |
| `03-development-git-commit` | Write Conventional Commits messages |
| `03-development-java-development` | Java best practices and idiomatic code |
| `03-development-java-sensitive-log-auditor` | Audit Java logs and exception messages to prevent sensitive data leakage |
| `03-development-jpa-patterns` | JPA and Hibernate patterns and optimization |
| `03-development-logging-patterns` | Implement structured and contextual logging |
| `03-development-maven-dependency-audit` | Audit and update Maven dependencies |
| `03-development-performance-optimization` | Profile and optimize application performance |
| `03-development-performance-smell-detection` | Detect performance anti-patterns in Java code |
| `03-development-security-audit` | Audit code for security vulnerabilities (OWASP Top 10) |
| `03-development-spring-boot` | Spring Boot 4 / Java 25 development, including WebFlux and Spring Cloud |
| `03-development-springboot-security` | Configure Spring Security 7 in Spring Boot services |
| `03-development-sql-code-review` | Review SQL for correctness and performance |
| `03-development-sql-optimization` | Optimize slow SQL queries |

### Phase 04 — Testing & Validation

| Skill | Description |
|---|---|
| `04-testing-bdd-patterns` | Write BDD scenarios with Given-When-Then |
| `04-testing-e2e-testing` | Design and implement end-to-end tests |
| `04-testing-spring-boot-testing` | Unit and integration testing for Spring Boot |
| `04-testing-test-driven-development` | Apply red-green-refactor TDD cycle |
| `04-testing-test-quality` | Assess and improve test suite quality |

### Phase 05 — Deployment & Operations

| Skill | Description |
|---|---|
| `05-deployment-changelog-generator` | Generate structured changelogs from git history |
| `05-deployment-deployment-patterns` | Apply blue/green, canary, and rolling deployment patterns |
| `05-deployment-gdpr-compliant` | Audit code and data flows for GDPR compliance |
| `05-deployment-liquibase` | Manage database schema migrations with Liquibase |
| `05-deployment-multi-stage-dockerfile` | Build optimized multi-stage Docker images |
| `05-deployment-observability` | Implement metrics, tracing, and alerting |

---

## Design Philosophy

- **AI-ready:** All content uses structured, unambiguous, machine-parseable formats.
- **Java/Spring first:** Implementation skills target Java 25, Spring Boot 4 and JUnit 6; architecture, review and process skills are language-agnostic, and `backend-patterns` and `coding-standards` cover Node.js/TypeScript.
- **DDD-centric:** Domain-Driven Design patterns are deeply integrated throughout.
- **Working code only:** Agents produce full implementations, never placeholder templates.
- **Security by design:** Security and GDPR compliance are first-class concerns, not afterthoughts.
- **Observable systems:** Structured logging, distributed tracing, and alerting are built into deployment skills.

---

## Installation (Claude Code)

```bash
cp agents/*.agent.md ~/.claude/agents/
cp -R skills/* ~/.claude/skills/
```

When a skill is renamed or removed here, delete its old directory from `~/.claude/skills/` as well.

Agents preload the skills listed in their `skills:` frontmatter, referenced by skill directory name.

---

## Contributing

1. Place new agents under `agents/` as `<name>.agent.md`, with `name: <name>` in kebab-case matching the file name.
2. Declare `tools:` only to restrict an agent (e.g. read-only planners); use Claude Code tool names (`Read`, `Grep`, `Glob`, `Bash`, `Edit`, `Write`). Omit it to inherit all tools.
3. List preloaded skills in `skills:` using the skill directory name (`<phase>-<name>`).
4. Place lifecycle skills under `skills/<phase>-<name>/SKILL.md`, with `name: <name>` matching the directory suffix, a `description` that says when to use it, and the `metadata` block used by the other skills.
5. Every path cited from a `SKILL.md` (`references/`, `assets/`, `scripts/`) must exist, with exact case.
6. List every agent and skill in this README.
7. Run `ruby scripts/validate.rb` before committing; CI runs it on every push and pull request.
