# Security Review Checklist

Load this file when the Security axis of a review needs more depth than the
one-paragraph summary in the main skill. Language-agnostic; annotate with
stack-specific tools where noted.

For Java/Spring-specific scanning, pair this with `security-audit`
(`03-development-security-audit`). For GDPR/personal-data handling, pair with
`gdpr-compliant` (`05-deployment-gdpr-compliant`).

---

## Input Validation & Injection

- [ ] Every external input (HTTP params, headers, cookies, file uploads, queue
      messages, CLI args) is validated at the boundary, not deep in business logic
- [ ] SQL/NoSQL queries use parameterized queries or an ORM — never string
      concatenation or interpolation of user input into a query
- [ ] Shell commands never interpolate unsanitized user input (command injection)
- [ ] File paths built from user input are canonicalized and checked against an
      allowed root (path traversal — `../../etc/passwd`)
- [ ] Deserialization of untrusted data uses a safe format/library (avoid
      native deserialization of attacker-controlled bytes: Java `ObjectInputStream`,
      Python `pickle`, PHP `unserialize` on external input)
- [ ] Regular expressions built from user input are anchored/bounded (ReDoS)

## Output Encoding & XSS

- [ ] User-controlled data rendered in HTML is escaped/encoded for the correct
      context (HTML body, HTML attribute, JS string, URL)
- [ ] Templating engine auto-escaping is enabled and not locally disabled
      (`| safe`, `dangerouslySetInnerHTML`, `{% autoescape off %}`) without a
      documented reason
- [ ] `Content-Security-Policy` header is set and doesn't allow `unsafe-inline`
      /`unsafe-eval` without justification
- [ ] JSON responses set `Content-Type: application/json` (prevents MIME sniffing
      turning a JSON response into executable content)

## Authentication & Session Management

- [ ] Passwords are hashed with a slow, salted algorithm (bcrypt, argon2,
      scrypt) — never MD5/SHA-1/SHA-256 alone
- [ ] Session tokens are generated with a cryptographically secure random
      source, sufficiently long, and rotated on privilege change (login, logout)
- [ ] Session/auth cookies set `HttpOnly`, `Secure`, and an explicit `SameSite`
- [ ] Password reset and email-verification tokens are single-use, time-limited,
      and invalidated after use
- [ ] Multi-factor / step-up auth is enforced for sensitive operations where
      the product requires it (payments, credential changes)
- [ ] Failed login attempts are rate-limited or backed off — no unlimited brute force

## Authorization

- [ ] Every endpoint/handler checks the caller is authorized for the specific
      resource, not just authenticated (object-level authorization — the classic
      IDOR: `GET /orders/123` must check the order belongs to the caller)
- [ ] Authorization checks happen server-side; a hidden UI element is not a
      security control
- [ ] Admin/privileged endpoints are covered by tests asserting a non-privileged
      caller is rejected

## Secrets Management

- [ ] No API keys, passwords, tokens, or private keys committed to the
      repository (including test fixtures and example configs)
- [ ] Secrets are loaded from environment variables or a secrets manager, not
      hardcoded or checked into config files
- [ ] `.env` files, credential files, and key material are in `.gitignore`
- [ ] Logs never contain secrets, tokens, or full credentials — see
      `java-sensitive-log-auditor` (`03-development-java-sensitive-log-auditor`)
      for a Java-specific log-leak scanner

## Dependencies & Supply Chain

- [ ] New dependencies are checked for known CVEs before being added
      (`npm audit`, `pip-audit`, OWASP Dependency-Check, `mvn versions:display-dependency-updates`)
- [ ] Dependency versions are pinned (lockfile committed) rather than open
      ranges that can silently pull a compromised release
- [ ] Transitive dependencies with known critical/high vulnerabilities are
      addressed, not silently ignored

## Data Exposure

- [ ] API responses return only the fields the client needs — no
      over-serialization of internal/sensitive fields (password hashes,
      internal IDs meant to stay opaque, other users' data)
- [ ] Error messages returned to clients don't leak stack traces, internal
      paths, SQL fragments, or dependency versions
- [ ] Debug/verbose modes, admin panels, and internal tooling are not reachable
      from the public internet without authentication

## Severity Guide for Security Findings

| Finding | Severity |
|---|---|
| Unauthenticated access to another user's data (IDOR) | Critical — blocks merge |
| SQL/command injection | Critical — blocks merge |
| Secret committed to the repo | Critical — blocks merge, rotate the secret |
| Missing rate limiting on auth endpoints | Important — fix before merge or file a tracked follow-up |
| Verbose error messages in a non-prod-only path | Nit/Consider, depending on reachability |
| Outdated dependency with no known exploit path | Consider — track, don't necessarily block |
