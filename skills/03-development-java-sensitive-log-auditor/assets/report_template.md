# Report template

Use this structure for every audit report. Adapt the sections to the actual findings.

---

# Sensitive log audit — `<project / module name>`

**Date**: `<YYYY-MM-DD>`
**Scope**: `<files / packages / branches reviewed>`
**Analyst**: Claude (java-sensitive-log-auditor skill)

## 1. Executive summary

| Severity | Findings | Affected files |
|---|---|---|
| 🔴 Critical | N | N |
| 🟠 High | N | N |
| 🟡 Medium | N | N |
| 🔵 Low | N | N |
| **Total** | **N** | **N** |

**Main risks identified:**

- `<3-5 bullet summary of the systemic problems>`

**Compliance potentially affected:**

- `<GDPR / PCI-DSS / HIPAA / LOPDGDD as applicable>`

**Verdict**: `<READY / READY WITH ACTIONS / NOT READY for production>`

---

## 2. Detailed findings

### 🔴 F-001 — `<short descriptive title>`

- **File**: `src/main/java/com/example/.../Xxx.java`
- **Line(s)**: 42-45
- **Sink**: `log.info(...)` with concatenation
- **Sensitive data**: PAN (full card number)
- **Confidence**: High
- **Compliance**: PCI-DSS 3.3, GDPR Art. 32

**Snippet (with the data masked for the report):**

```java
public void processPayment(Payment payment) {
    log.info("Processing card " + payment.getCardNumber());  // ← leak
    //                             ^^^^^^^^^^^^^^^^^^^^^^^^
    // payment.getCardNumber() returns the full PAN (16 digits)
}
```

**Why it is a problem:**

`<short explanation — why this data cannot go to the log at this level>`

**Proposed fix:**

```diff
 public void processPayment(Payment payment) {
-    log.info("Processing card " + payment.getCardNumber());
+    log.info("Processing card {}", SensitiveDataMask.maskPan(payment.getCardNumber()));
 }
```

---

### 🟠 F-002 — `<title>`

`<same format>`

---

### 🟡 F-003 — `<title>`

`<same format>`

---

## 3. Systemic patterns (suggested global refactors)

Problems that appear in several files and deserve a cross-cutting action:

### S-001 — Lombok `@Data` without exclusions on domain entities

- **Affects**: `Customer.java`, `Account.java`, `Payment.java`, `User.java` (4 files)
- **Proposal**: add `@ToString(exclude = {...})` or move to `@ToString.Exclude` per field.
- **Priority**: High — any `log.info("... {}", entity)` spreads the problem.

### S-002 — Exception messages with input data

- **Affects**: `ValidationService.java` (12 occurrences), `PaymentService.java` (7)
- **Proposal**: create a `ValidationException` with a `field` and a `reason` instead of the raw value.

### S-003 — `application-prod.properties` with DEBUG levels

- **Affects**: `application-prod.properties` line 34
- **Proposal**: `logging.level.org.hibernate.SQL=WARN`, remove `spring.jpa.show-sql=true`.

---

## 4. Discarded false positives

List the candidates you analyzed but discarded, so the reviewer can check your judgment:

| File | Line | Why it was discarded |
|---|---|---|
| `IbanValidator.java` | 15 | Regex constant, not a real value |
| `PaymentServiceTest.java` | 88 | Unit test with the Visa test PAN (`4111111111111111`) |

---

## 5. General recommendations

1. **Create a `SensitiveDataMask` utility class** if it does not exist (see `remediation_patterns.md`).
2. **Add tests that check** that certain logs do not contain sensitive patterns (e.g. `assertThat(logCapturer.getLogs()).doesNotContain(iban)`).
3. **Configure a Logback/Log4j2 filter** as a safety net (not as the primary solution).
4. **Mandatory code review** for PRs touching `*Service.java`, `*Controller.java` and entities.
5. **Consider static analysis tools**: SpotBugs with the `find-sec-bugs` plugin, PMD with a custom rule, SonarQube rule `S6437`.

---

## 6. Team checklist

- [ ] Review the critical F-001 to F-N before the next deploy.
- [ ] Apply the systemic refactors S-001 to S-N within the next 2 weeks.
- [ ] Add the rule "Do not log whole domain entities" to `CONTRIBUTING.md`.
- [ ] Short team training on secure logging (1h).

---

## Appendix A — Methodology

This audit analyzed:

- Loggers: SLF4J, Log4j, Log4j2, JUL.
- Direct output: `System.out`, `System.err`, `printStackTrace()`.
- `toString()` of entities and DTOs (Lombok `@Data`, `@ToString`, records).
- Exception messages concatenating variables.
- `MDC` / `ThreadContext`.
- Logging configuration (`application*.properties`, `logback*.xml`, `log4j2.xml`).

**Limitations**: this analysis is static and textual. It does not run the code or follow the data flow at runtime. Data stored in a variable with a neutral name ("data", "value") may contain sensitive information and go unnoticed. The findings are high-probability candidates — each one needs validation by someone with domain knowledge.
