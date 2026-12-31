<!--
Template for docs/requirements.md
Instructions for the skill (do not copy these header comments):
- Requirements INFERRED from the code: the default status is "inferred"; a human promotes them to "validated".
- Use cases in business language, grouped by actor. Criteria in Given/When/Then.
- Wrap each use case and each NFR in <!-- gen:start / gen:end --> markers.
-->
# Requirements — \<System name\>

> Requirements inferred from the source code by reverse engineering. Status `inferred` = deduced from implemented behavior, pending business validation.

## Table of contents

1. [Actors](#1-actors)
2. [Functional use cases](#2-functional-use-cases)
3. [Non-functional requirements](#3-non-functional-requirements)
4. [Requirements not derivable from the code](#4-requirements-not-derivable-from-the-code)

## 1. Actors

<!-- Table: actor | type (human/system) | description | evidence (access mechanism: role, screen, API key...)
     Configured security roles (e.g. @PreAuthorize("ROLE_X")) are the best evidence of actors. -->

| Actor | Type | Description | Evidence |
|---|---|---|---|
| \<actor\> | human / system | \<description\> | \<file or config\> |

## 2. Functional use cases

<!-- Grouped by actor or functional area. Format per use case: -->

### UC-001 — \<Name in business language\>

| Field | Value |
|---|---|
| Actor | \<actor\> |
| Goal | \<what the actor achieves\> |
| Trigger | \<user action / event / schedule\> |
| Status | inferred |
| Evidence | `<file or main endpoint>` |

\<Short description of the main flow in 2-5 sentences, in business language.\>

**Acceptance criteria**
<!-- Derived from validations, branches and handled errors in the code, and from existing tests.
     Always include the handled error scenarios: they are implemented requirements. -->
- **Given** \<context\>, **when** \<action\>, **then** \<result observed in the code\>.
- **Given** \<error context\>, **when** \<action\>, **then** \<implemented error handling\>.

## 3. Non-functional requirements

<!-- Only with evidence in code/configuration, or as TODO: confirm with an explicit assumption.
     Format per NFR: -->

### NFR-001 — \<Name\> (\<category: security | performance | availability | traceability | compliance | operability\>)

| Field | Value |
|---|---|
| Status | inferred |
| Evidence | `<configuration or code implementing it>` |

\<Description of the requirement as implemented.\>

**Acceptance criteria**
- **Given** \<context\>, **when** \<condition\>, **then** \<behavior guaranteed by the implementation\>.

## 4. Requirements not derivable from the code

<!-- List of usual NFRs with no observable evidence, each as:
     * TODO: confirm — <requirement> — current assumption: <reasonable assumption and why>.
     Typical: SLA/target availability, volumetry and peaks, RTO/RPO, data retention, applicable regulation. -->
