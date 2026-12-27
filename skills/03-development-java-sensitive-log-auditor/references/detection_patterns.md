# Detection patterns

This document lists the concrete patterns (regex and heuristics) for detecting sinks (exit points) and sources (sensitive data) in Java code. Consult it when you need the exact pattern to validate a finding.

## Table of contents

1. [Sinks — Points where data leaves the code](#sinks)
2. [Sources — How to detect sensitive data](#sources)
3. [Patterns specific to each logging framework](#frameworks)
4. [Heuristics to reduce false positives](#false-positives)

---

## Sinks

### 1. SLF4J / Logback loggers (the most common in modern Java)

Base regex:
```
\b(log|logger|LOG|LOGGER)\s*\.\s*(trace|debug|info|warn|error)\s*\(
```

Variants to detect:
- `log.info("text " + variable)` — concatenation with `+`
- `log.info("text {}", variable)` — SLF4J placeholder
- `log.info("text {} and {}", a, b)` — multiple placeholders
- `log.info("text", throwable)` — last parameter is a Throwable
- `log.info(marker, "text", ...)` — with a marker
- `log.atInfo().log("...")` — SLF4J 2.x fluent API
- `log.atInfo().addKeyValue("dni", dni).log("...")` — fluent with key/value

### 2. Log4j / Log4j2

```
\b(log|logger)\s*\.\s*(trace|debug|info|warn|error|fatal)\s*\(
\b(log|logger)\s*\.\s*log\s*\(\s*Level\.
```

Additionally for Log4j2:
- `logger.printf(Level.INFO, "format %s", value)`
- `ThreadContext.put("key", value)` — equivalent to MDC

### 3. java.util.logging (JUL)

```
\b(log|logger)\s*\.\s*(finest|finer|fine|config|info|warning|severe)\s*\(
\b(log|logger)\s*\.\s*log\s*\(\s*Level\.
\b(log|logger)\s*\.\s*logp\s*\(
```

### 4. System.out / System.err

```
System\s*\.\s*(out|err)\s*\.\s*(print|println|printf|format)\s*\(
```

### 5. Throwable.printStackTrace

```
\.printStackTrace\s*\(
```
If called on an exception wrapping a message with sensitive data, the data ends up in stderr.

### 6. Exception messages with concatenation

```
throw\s+new\s+\w+(Exception|Error)\s*\(\s*"[^"]*"\s*\+
throw\s+new\s+\w+(Exception|Error)\s*\(\s*String\.format\s*\(
```

The typical problematic pattern:
```java
throw new IllegalArgumentException("Invalid IBAN: " + iban);
```

### 7. MDC / ThreadContext

```
MDC\s*\.\s*put\s*\(
ThreadContext\s*\.\s*put\s*\(
org\.slf4j\.MDC\.
```

### 8. HTTP / REST responses

Patterns where Spring controllers return messages with sensitive data:
```
ResponseEntity\.[a-zA-Z]+\(\)\.body\s*\(
@ExceptionHandler.*return.*\+
ResponseStatusException\s*\(\s*HttpStatus\.[A-Z_]+\s*,\s*"[^"]*"\s*\+
```

### 9. toString() — the silent sink

Detect classes with sensitive fields that:
- Have Lombok `@Data` or `@ToString` without exclusions
- Override `toString()` by hand including every field
- Are records (Java 14+) — the synthesized `toString()` includes ALL components

Dangerous examples:
```java
@Data
public class Account {
    private String iban;  // ⚠️ will appear in toString()
    private BigDecimal balance;
}

public record Customer(String dni, String name, String email) {}
// ⚠️ Customer.toString() -> "Customer[dni=12345678A, name=..., email=...]"
```

To detect: search for `@Data`, `@ToString` (without `exclude` or `onlyExplicitlyIncluded`) and records containing sensitive field names from the catalog.

### 10. Jackson/Gson serialization in logs

```java
log.info("Object: {}", objectMapper.writeValueAsString(obj));
log.info("JSON: " + new Gson().toJson(obj));
```
The JSON content will include every field not marked with `@JsonIgnore` / `transient`.

### 11. Custom auditors and tracers

Search by heuristic name:
```
\b(audit|tracer|tracker|telemetry|monitoring|metrics)[A-Z]\w*\s*\.\s*\w+\s*\(
```

---

## Sources

Two combined approaches: **by name** (fast, broad) and **by format** (precise, slower).

### By variable/field/parameter name

Names (case-insensitive) that suggest sensitive data, by category. The lists include common Spanish identifiers (`numeroCuenta`, `tarjeta`, `clave`, ...) because they are frequent in Spanish codebases.

**Financial:**
```
iban, bic, swift, accountNumber, numeroCuenta, codigoIban
cardNumber, creditCard, debitCard, pan, tarjeta, numTarjeta
cvv, cvc, cvv2, securityCode, codigoSeguridad
expirationDate, expiryDate, fechaCaducidad, validThru
```

**Personal identification:**
```
dni, nie, nif, documento, docIdentidad, identityNumber
ssn, socialSecurity, numSeguridadSocial, nss, nuss
passport, pasaporte, passportNumber
taxId, vatNumber, rfc, curp, cpf, cnpj
driverLicense, carnetConducir, permisoConducir
```

**Credentials:**
```
password, passwd, pwd, clave, contrasena, contrasenya
secret, apiKey, api_key, apiToken, accessToken, refreshToken
privateKey, claveSecreta, claveJwt
token, bearerToken, jwt, authToken
clientSecret, consumerSecret
```

**General PII:**
```
email, correo, correoElectronico, mail
phone, phoneNumber, telefono, movil, celular, mobile
birthDate, fechaNacimiento, dob, dateOfBirth
address, direccion, street, calle
zipCode, postalCode, codigoPostal
ip, ipAddress, clientIp
```

**GDPR Art. 9 special data:**
```
healthData, datosSanitarios, diagnosis, diagnostico
bloodType, grupoSanguineo
biometric, fingerprint, huellaDactilar
religion, politicalView, orientation, ethnicity
```

### By content format (regex over literals and values)

#### IBAN (ISO 13616)
```regex
\b[A-Z]{2}\d{2}[A-Z0-9]{11,30}\b
```
Additional validation: check the MOD-97 check digits. Correct length per country (ES=24, FR=27, DE=22...).

#### PAN / Credit card
```regex
\b(?:\d[ -]?){13,19}\b
```
Mandatory validation: **Luhn algorithm**. Without Luhn there are too many false positives. Known BIN ranges:
- Visa: starts with 4, length 13/16/19
- Mastercard: 51-55 or 2221-2720, length 16
- Amex: 34 or 37, length 15
- Discover: 6011/65/644-649, length 16

#### CVV
Has no unique regex-detectable pattern (3-4 digits). Detect by **variable name** only.

#### Spanish DNI
```regex
\b\d{8}[A-HJ-NP-TV-Z]\b
```
Validation: letter computed as `"TRWAGMYFPDXBNJZSQVHLCKE".charAt(number % 23)`.

#### Spanish NIE
```regex
\b[XYZ]\d{7}[A-HJ-NP-TV-Z]\b
```
Validation: replace X→0, Y→1, Z→2 and apply the same rule as the DNI.

#### Company NIF (formerly CIF)
```regex
\b[ABCDEFGHJNPQRSUVW]\d{7}[0-9A-J]\b
```

#### Spanish passport (heuristic, there is no single format)
```regex
\b[A-Z]{3}\d{6}\b
```

#### SSN (US)
```regex
\b\d{3}-\d{2}-\d{4}\b
\b\d{9}\b  (ambiguous — needs context)
```

#### Email
```regex
\b[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Z|a-z]{2,}\b
```

#### Spanish phone number
```regex
(?:\+34|0034|34)?[\s-]?[6789]\d{2}[\s-]?\d{3}[\s-]?\d{3}
```

#### IPv4
```regex
\b(?:\d{1,3}\.){3}\d{1,3}\b
```

#### JWT (3 base64 segments separated by dots)
```regex
\beyJ[A-Za-z0-9_-]+\.eyJ[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+\b
```

#### Generic API keys / tokens (high entropy)
```regex
\b(?:sk|pk|rk|AKIA|ghp|gho|ghu|ghs|ghr)_[A-Za-z0-9]{16,}\b
\b[A-Za-z0-9+/]{32,}={0,2}\b  (long base64 — may be a token)
```

---

## Frameworks

### Spring Boot — typical leak points

1. `@RestControllerAdvice` with handlers that return the exception message.
2. `application.properties` with `logging.level.root=DEBUG` and `DataSourceAutoConfiguration` logging queries with parameters.
3. `@Transactional` with `rollbackFor` logging the whole object.
4. HTTP filters logging `request.getHeader("Authorization")`.
5. `DefaultErrorAttributes` returning the full trace on 500.

### Lombok

Annotations to watch:
- `@Data` — generates `toString()` with every field
- `@ToString` without `exclude` — same
- `@Slf4j` — only adds a logger, not a sink by itself
- `@Value` — generates `toString()` including every field

### JPA / Hibernate

- `show_sql=true` + `format_sql=true` logs queries with parameters.
- `org.hibernate.SQL=DEBUG` and `org.hibernate.type.descriptor.sql.BasicBinder=TRACE` log the bound `?` values.
- `@Entity` + IDE-generated `toString()` is the same problem as with Lombok.

### Spring Security

- `DEBUG` on `org.springframework.security` can log tokens and authentication details.
- `UsernamePasswordAuthenticationToken.toString()` in older versions included the password until it was erased.

---

## False positives

Frequent patterns that look like findings but are not. Mention the suspicion in the report but mark it as "possible FP":

1. **Unit tests**: `"4111111111111111"` is Visa's universal test PAN. It is not a real leak, but it is still better not to log it at INFO in tests whose logs go to a public CI.
2. **Synthetic data in documentation**: javadoc with IBAN examples.
3. **Validation constants**: `private static final String IBAN_REGEX = "..."`.
4. **Mappers that only copy**: `dto.setIban(entity.getIban())` logs nothing by itself.
5. **Misleadingly named variables**: `passwordPolicy`, `tokenExpirationDays`, `secretQuestionId` — they are configuration, not the secret itself.
6. **Already masked logs**: `log.info("IBAN: {}", mask(iban))` is OK; treat `mask`, `masked`, `obfuscate`, `redact`, `sanitize`, `anonymize` as probably safe functions.

Rule of thumb: if the same line or the 1-2 lines above call a function whose name contains `mask|obfuscate|redact|sanitize|anonymize|hash|encrypt`, it is probably a FP.
