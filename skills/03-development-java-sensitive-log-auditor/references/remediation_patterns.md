# Remediation patterns

Ready-to-use snippets for findings, organized by problem type and framework.

## Table of contents

1. [Masking utilities](#masking-utilities)
2. [Lombok — Safe ToString](#lombok)
3. [Jackson — JSON serialization without PII](#jackson)
4. [Logback — Filters and pattern layouts](#logback)
5. [Log4j2 — RewriteAppenders and replacements](#log4j2)
6. [Spring Boot — Leak-free error handling](#spring-boot)
7. [JPA/Hibernate — Queries without visible parameters](#jpahibernate)
8. [Safe MDC](#mdc)

---

## Masking utilities

A utility class worth keeping centralized and reusable:

```java
public final class SensitiveDataMask {

    private SensitiveDataMask() {}

    /** ES9121000418450200051332 -> ES**...**1332 */
    public static String maskIban(String iban) {
        if (iban == null || iban.length() < 8) return "***";
        String clean = iban.replaceAll("\\s", "");
        return clean.substring(0, 2) + "**...**" + clean.substring(clean.length() - 4);
    }

    /** 4539148803436467 -> 453914******6467 (PCI-DSS: BIN + last 4) */
    public static String maskPan(String pan) {
        if (pan == null) return "***";
        String clean = pan.replaceAll("[\\s-]", "");
        if (clean.length() < 10) return "***";
        return clean.substring(0, 6) + "*".repeat(clean.length() - 10) + clean.substring(clean.length() - 4);
    }

    /** 12345678A -> *****678A */
    public static String maskDni(String dni) {
        if (dni == null || dni.length() < 4) return "***";
        return "*****" + dni.substring(dni.length() - 4);
    }

    /** john.doe@example.com -> j***@example.com */
    public static String maskEmail(String email) {
        if (email == null) return "***";
        int at = email.indexOf('@');
        if (at <= 1) return "***" + email.substring(Math.max(0, at));
        return email.charAt(0) + "***" + email.substring(at);
    }

    /** Never log CVVs, passwords or keys — only return a placeholder */
    public static String redact() {
        return "[REDACTED]";
    }
}
```

## Lombok

Selective exclusion of sensitive fields from `toString()`:

```java
// Option 1: exclude (legacy, still valid)
@Data
@ToString(exclude = {"iban", "dni", "password"})
public class Customer {
    private Long id;
    private String name;
    private String iban;
    private String dni;
    private String password;
}

// Option 2: onlyExplicitlyIncluded + @ToString.Include per field (more explicit)
@Data
@ToString(onlyExplicitlyIncluded = true)
public class Customer {
    @ToString.Include private Long id;
    @ToString.Include private String name;
    private String iban;      // not in toString()
    private String dni;       // not in toString()
    private String password;  // not in toString()
}

// Option 3: @ToString.Exclude per field
@Data
public class Customer {
    private Long id;
    private String name;
    @ToString.Exclude private String iban;
    @ToString.Exclude private String dni;
    @ToString.Exclude private String password;
}
```

Lombok does not apply to Java 14+ records. Override `toString()` by hand:

```java
public record Customer(Long id, String name, String iban, String dni) {
    @Override
    public String toString() {
        return "Customer[id=%d, name=%s, iban=%s, dni=%s]"
            .formatted(id, name,
                SensitiveDataMask.maskIban(iban),
                SensitiveDataMask.maskDni(dni));
    }
}
```

## Jackson

Keep sensitive fields out of JSON responses:

```java
public class Customer {
    private Long id;
    private String name;

    @JsonIgnore
    private String iban;

    @JsonIgnore
    private String password;
}
```

Alternative with views (useful if some endpoints may return the field):

```java
public class Views {
    public interface Public {}
    public interface Internal extends Public {}
}

public class Customer {
    @JsonView(Views.Public.class)
    private Long id;

    @JsonView(Views.Internal.class)
    private String iban;
}

// In the controller:
@JsonView(Views.Public.class)
public Customer getPublic(...) { ... }
```

Custom serializer that masks automatically:

```java
public class IbanMaskingSerializer extends JsonSerializer<String> {
    @Override
    public void serialize(String value, JsonGenerator gen, SerializerProvider sp) throws IOException {
        gen.writeString(SensitiveDataMask.maskIban(value));
    }
}

public class Customer {
    @JsonSerialize(using = IbanMaskingSerializer.class)
    private String iban;
}
```

## Logback

Filter that strips sensitive patterns from the whole log line. Add it to `logback-spring.xml`:

```xml
<configuration>
    <appender name="CONSOLE" class="ch.qos.logback.core.ConsoleAppender">
        <encoder class="ch.qos.logback.core.encoder.LayoutWrappingEncoder">
            <layout class="ch.qos.logback.classic.PatternLayout">
                <pattern>%d %-5level %logger - %replace(%replace(%msg){'\b[A-Z]{2}\d{2}[A-Z0-9]{11,30}\b', '[IBAN]'}){'\b\d{8}[A-HJ-NP-TV-Z]\b', '[DNI]'}%n</pattern>
            </layout>
        </encoder>
    </appender>
</configuration>
```

Better still: a custom `CompositeConverter`:

```java
public class MaskingConverter extends CompositeConverter<ILoggingEvent> {
    private static final Pattern IBAN = Pattern.compile("\\b[A-Z]{2}\\d{2}[A-Z0-9]{11,30}\\b");
    private static final Pattern DNI = Pattern.compile("\\b\\d{8}[A-HJ-NP-TV-Z]\\b");
    private static final Pattern PAN = Pattern.compile("\\b(?:\\d[ -]?){13,19}\\b");

    @Override
    protected String transform(ILoggingEvent event, String in) {
        String out = IBAN.matcher(in).replaceAll("[IBAN_REDACTED]");
        out = DNI.matcher(out).replaceAll("[DNI_REDACTED]");
        out = PAN.matcher(out).replaceAll("[PAN_REDACTED]");
        return out;
    }
}
```

Register it in `logback-spring.xml`:
```xml
<conversionRule conversionWord="maskedMsg" converterClass="com.example.MaskingConverter"/>

<pattern>%d %-5level %logger - %maskedMsg(%msg)%n</pattern>
```

**Warning**: global filters are the last line of defense, **not** the first. They are expensive (a regex on every log), can produce false positives that break valid messages, and give a false sense of security. Fix the code first and use the filter as a safety net.

## Log4j2

Use a `RewritePolicy`:

```xml
<Configuration>
    <Appenders>
        <Rewrite name="Masked">
            <AppenderRef ref="Console"/>
            <PropertiesRewritePolicy>
                <Property name="iban">[IBAN_REDACTED]</Property>
            </PropertiesRewritePolicy>
        </Rewrite>
    </Appenders>
</Configuration>
```

Or a `RegexReplacement` in the pattern:

```xml
<PatternLayout>
    <Pattern>%d %-5p %c{1} - %replace{%m}{\b[A-Z]{2}\d{2}[A-Z0-9]{11,30}\b}{[IBAN]}%n</Pattern>
</PatternLayout>
```

## Spring Boot

A `@RestControllerAdvice` that does **not** leak the raw exception message:

```java
@RestControllerAdvice
public class GlobalExceptionHandler {

    // BAD: returns ex.getMessage(), which may contain the IBAN
    @ExceptionHandler(PaymentException.class)
    public ResponseEntity<String> handlePaymentBad(PaymentException ex) {
        return ResponseEntity.badRequest().body(ex.getMessage());
    }

    // GOOD: returns a generic message + correlation id
    @ExceptionHandler(PaymentException.class)
    public ResponseEntity<ErrorResponse> handlePaymentGood(PaymentException ex) {
        String correlationId = UUID.randomUUID().toString();
        log.error("Payment failure [{}]", correlationId, ex);  // logged internally
        return ResponseEntity.badRequest().body(
            new ErrorResponse("PAYMENT_FAILED", "The payment could not be processed", correlationId)
        );
    }
}
```

Disable the stack trace in 500 responses (`application.properties`):

```properties
server.error.include-message=never
server.error.include-stacktrace=never
server.error.include-exception=false
server.error.include-binding-errors=never
```

## JPA/Hibernate

Never enable in production:

```properties
# ❌ FORBIDDEN IN PROD — logs parameters with real data
spring.jpa.show-sql=true
logging.level.org.hibernate.SQL=DEBUG
logging.level.org.hibernate.type.descriptor.sql.BasicBinder=TRACE
logging.level.org.hibernate.orm.jdbc.bind=TRACE
```

Alternative for development with sanitization: use [P6Spy](https://github.com/p6spy/p6spy) with a custom `MessageFormattingStrategy` that masks values.

## MDC

The MDC ends up in **every log line** of the current thread. The rules:

```java
// ❌ BAD
MDC.put("userDni", dni);
MDC.put("userEmail", email);
MDC.put("authToken", token);

// ✅ GOOD — opaque identifiers, not PII
MDC.put("userId", userUuid.toString());
MDC.put("traceId", traceId);
MDC.put("requestId", requestId);

// Always clear at the end of the request (filter or interceptor)
try {
    MDC.put("traceId", traceId);
    chain.doFilter(req, res);
} finally {
    MDC.clear();
}
```

---

## Recurring anti-patterns

These patterns show up again and again. When you find them, copy the fix:

### 1. "Log the entire object for debugging"

```java
// ❌
log.debug("Processing customer: {}", customer);  // toString() includes iban, dni...

// ✅
log.debug("Processing customer id={} type={}", customer.getId(), customer.getType());
```

### 2. "Exception message with the offending value"

```java
// ❌
throw new ValidationException("Invalid IBAN: " + iban);

// ✅
throw new ValidationException("Invalid IBAN (length=" + (iban == null ? 0 : iban.length()) + ")");
```

### 3. "Log the request/response for audit"

```java
// ❌
log.info("Request received: {}", new ObjectMapper().writeValueAsString(request));

// ✅ Use an ObjectMapper with MixIns that ignore sensitive fields
private static final ObjectMapper AUDIT_MAPPER = new ObjectMapper()
    .addMixIn(PaymentRequest.class, PaymentRequestAuditView.class);

log.info("Request received: {}", AUDIT_MAPPER.writeValueAsString(request));
```

### 4. "System.out in production"

```java
// ❌
System.out.println("Error processing " + user);

// ✅
log.error("Error processing user={}", user.getId(), exception);
```

### 5. "printStackTrace"

```java
// ❌
} catch (Exception e) {
    e.printStackTrace();
}

// ✅
} catch (Exception e) {
    log.error("Operation X failed", e);
    // Or, if recoverable:
    log.warn("Recoverable failure: {}", e.getMessage());
}
```
