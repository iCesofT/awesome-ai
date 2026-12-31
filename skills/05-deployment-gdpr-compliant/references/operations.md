# GDPR Reference — Cloud, CI/CD, Incident Response & Architecture

Load this file when you need implementation detail on:
cloud infrastructure and data residency, CI/CD pipeline hygiene,
personal-data breach response, and architecture patterns for
privacy-by-design systems.

---

## Cloud Infrastructure & Data Residency

### MUST

- Pin storage and compute regions for personal data to the EU/EEA (or a country
  with an EU adequacy decision) unless a documented transfer safeguard exists.
- Document every cross-border transfer in the RoPA: destination country,
  legal mechanism (SCCs, adequacy decision, Binding Corporate Rules).
- Encrypt personal data at rest using provider-managed or customer-managed keys
  (AES-256 or equivalent) and in transit (TLS 1.2+).
- Restrict access to production personal data to named roles; log every access.
- Set bucket/database backup retention explicitly — do not rely on provider defaults.

### MUST NOT

- MUST NOT provision a new region, managed service, or SaaS integration that
  stores personal data outside the EEA without a signed DPA and transfer safeguard.
- MUST NOT grant broad `*` / admin access to production data stores for routine
  engineering work — use scoped, time-bound access instead.

### Data Residency Checklist (new infrastructure)

| Check | Why |
|---|---|
| Region pinned to EU/EEA or adequacy country | Avoid undocumented transfers |
| Encryption at rest enabled | Article 32 security obligation |
| DPA signed with the cloud provider | Required before processing starts |
| Sub-processor list updated | See `references/data-rights.md` |
| Backup retention matches the RoPA's retention period | Backups are still "storage" under GDPR |

---

## CI/CD Pipeline Hygiene

### MUST

- Use synthetic or anonymized data in every non-production environment
  (staging, CI, load testing, local dev). See §13 "Testing with Fake Data" in the
  main skill file for generation patterns.
- Scan CI logs and build artifacts for accidental personal-data leakage before
  they are stored (e.g., a failed test that dumps a real user record).
- Treat infrastructure-as-code (Terraform, CloudFormation, Helm) as code subject
  to the same review as application code — a misconfigured storage bucket is a
  compliance incident waiting to happen.
- Gate deployments that introduce a new processing activity behind a RoPA update
  — the RoPA entry should exist before the feature ships, not after.

### MUST NOT

- MUST NOT restore a production database snapshot into a lower environment
  without anonymizing it first.
- MUST NOT store cloud provider credentials or DPA/legal documents in the
  same repo as application secrets scanning excludes — keep them discoverable
  by the compliance team, not buried.

### Pipeline Stage Checklist

```
build      → static analysis includes secret + PII pattern scanning
test       → fixtures are synthetic (see "Testing with Fake Data")
deploy     → IaC diff reviewed like application code
post-deploy → RoPA and sub-processor list confirmed current
```

---

## Personal Data Breach Response (Articles 33–34)

A **personal data breach** is any breach of security leading to accidental or
unlawful destruction, loss, alteration, unauthorized disclosure of, or access
to personal data. This includes an engineer misconfiguring an S3 bucket, not
just external attacks.

### Timeline

| Deadline | Action |
|---|---|
| Immediately on discovery | Contain the breach (revoke credentials, take the endpoint offline, rotate keys) |
| Within 72 hours | Notify the supervisory authority, unless the breach is unlikely to risk individuals' rights |
| Without undue delay | Notify affected individuals if the breach is likely to result in **high** risk |

### MUST

- Maintain a breach response runbook naming the incident commander, the DPO
  (or privacy contact), and the communications owner.
- Log breach detection time, containment time, and root cause for every incident
  — this record is itself required evidence under Article 33(5).
- Assess severity using: what data categories were exposed, how many subjects,
  was it encrypted/pseudonymized, and what is the likely impact.
- Include engineering, security, legal, and DPO/privacy contact in the response —
  a data breach is not purely a security-team problem.

### Breach Severity Triage

| Signal | Escalation |
|---|---|
| Special category data (health, biometric, etc.) exposed | Always notify supervisory authority |
| Passwords hashed with a strong algorithm (bcrypt/argon2) exposed | Lower risk — document the hashing scheme in the assessment |
| Passwords or tokens exposed in plaintext | High risk — force rotation, notify affected users |
| Exposure limited to internal staff, contained within minutes | May qualify as "unlikely to result in risk" — document the reasoning either way |

### Post-Incident

- Run a blameless post-mortem; feed corrective actions back into the RoPA and
  the DPIA process for the affected system.
- Update the erasure/access checklists in `references/data-rights.md` if the
  incident revealed a store that was missing from them.

---

## Architecture Patterns for Privacy by Design

### Pseudonymize at the Boundary

Separate identifying data from behavioral/analytical data as early as possible:

```
Ingestion → strip/replace direct identifiers → pseudonymous ID → analytics store
                                              ↘ identity mapping table (access-restricted)
```

The mapping table between the pseudonymous ID and the real identity is a
separate store with its own, stricter access control — this is what makes
re-identification a deliberate, auditable act rather than an accident of joins.

### Data Minimization at the Schema Level

- Prefer a separate `UserProfile` / `UserContactInfo` table over a wide `Users`
  table — services that only need a user ID for foreign-key purposes should
  never need a join that exposes email or address.
- Encode retention rules as TTL columns or scheduled jobs at schema design time,
  not as a manual cleanup task added later.

### Event-Driven Systems

- Personal data in event payloads (Kafka, SNS/SQS, message buses) is subject to
  the same erasure and retention obligations as data in a database. Prefer
  publishing a pseudonymous ID and letting consumers resolve identity only if
  they need to, rather than fanning out PII to every consumer.
- Set topic/queue retention policies deliberately; an event log with unlimited
  retention silently becomes a shadow copy of personal data outside the RoPA.

### Multi-Tenant Systems

- Enforce tenant isolation at the data-access layer (row-level security or
  per-tenant schema/database), not only in application logic — a bug in a
  `WHERE tenant_id = ?` clause should not be the only thing preventing
  cross-tenant personal-data exposure.
