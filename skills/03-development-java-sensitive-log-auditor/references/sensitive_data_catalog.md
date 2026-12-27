# Sensitive data catalog

Reference of the data types this skill treats as sensitive, with their format, validation, applicable regulation and recommended severity.

## Table of contents

1. [Financial data](#financial-data)
2. [Personal identification — Spain/EU](#identification-spaineu)
3. [Personal identification — International](#identification-international)
4. [Credentials and secrets](#credentials)
5. [General PII](#general-pii)
6. [GDPR Art. 9 special categories](#special-categories)

---

## Financial data

### IBAN (International Bank Account Number)

- **Format**: `[A-Z]{2}\d{2}[A-Z0-9]{11,30}` — 2 country letters + 2 check digits + BBAN.
- **Length by country**: Spain 24, France 27, Germany 22, Italy 27, United Kingdom 22...
- **Validation**: move the first 4 characters to the end, convert letters to numbers (A=10, B=11, ..., Z=35), compute `MOD 97 == 1`.
- **Severity**: 🟠 HIGH.
- **Regulation**: GDPR (identifying personal data), PSD2 (Payment Services Directive).
- **Typical masking**: show country + last 4 digits: `ES**...**1332`.

### PAN (Primary Account Number, card number)

- **Format**: 13-19 digits, possibly with spaces or dashes every 4.
- **Validation**: **the Luhn algorithm is mandatory** — without it false positives multiply.
- **BIN rules** (the first digits identify the issuer):
  - Visa: 4xxx, length 13/16/19
  - Mastercard: 51-55 or 2221-2720, length 16
  - Amex: 34 or 37, length 15
  - Discover: 6011, 65, 644-649, length 16
  - JCB: 35xx, length 16-19
- **Severity**: 🔴 CRITICAL (full PAN in a log).
- **Regulation**: PCI-DSS Requirement 3.3 (do not display the full PAN), GDPR.
- **PCI-compliant masking**: at most BIN (first 6) + last 4: `453914******6467`. If you do not need the first 6, prefer last 4 only: `************6467`.

### CVV / CVC / CVV2

- **Format**: 3 digits (Visa/MC) or 4 (Amex).
- **Validation**: by variable name only; by format it is indistinguishable.
- **Severity**: 🔴 CRITICAL always.
- **Regulation**: PCI-DSS Requirement 3.2 — **storing the CVV after authorization is forbidden**. Logging it is a direct violation.
- **Masking**: never log it. Period.

### SWIFT / BIC

- **Format**: `[A-Z]{6}[A-Z0-9]{2}([A-Z0-9]{3})?` — 8 or 11 characters.
- **Severity**: 🟡 MEDIUM (less identifying than IBAN, but sensitive when combined with an account).
- **Regulation**: GDPR.

### Card expiration date

- **Format**: MM/YY or MM/YYYY.
- **Severity**: 🟠 HIGH (combined with the PAN it increases fraud risk).
- **Regulation**: PCI-DSS — "cardholder data" category.

---

## Identification Spain/EU

### DNI (Documento Nacional de Identidad, Spain)

- **Format**: 8 digits + 1 letter. Regex: `\d{8}[A-HJ-NP-TV-Z]`.
- **Validation**: letter = `"TRWAGMYFPDXBNJZSQVHLCKE".charAt(number % 23)`.
- **Severity**: 🟠 HIGH.
- **Regulation**: GDPR, LOPDGDD (Spanish law).
- **Typical masking**: `***5678A` or `12345***A`.

### NIE (Número de Identidad de Extranjero, Spain)

- **Format**: initial letter (X, Y, Z) + 7 digits + check letter. Regex: `[XYZ]\d{7}[A-HJ-NP-TV-Z]`.
- **Validation**: X→0, Y→1, Z→2, then `MOD 23` as for the DNI.
- **Severity**: 🟠 HIGH.
- **Regulation**: GDPR, LOPDGDD.

### NIF (legal entities, formerly CIF)

- **Format**: organization letter + 7 digits + check digit/letter. Regex: `[ABCDEFGHJNPQRSUVW]\d{7}[0-9A-J]`.
- **Severity**: 🟡 MEDIUM (business data, less sensitive).

### Social Security number (Spain)

- **Format**: 12 digits grouped as `AA 12345678 CC` (province + number + check).
- **Severity**: 🟠 HIGH (gives access to employment and health history).
- **Regulation**: GDPR Art. 9 if correlated with health data.

### Spanish passport

- **Format**: 3 letters + 6 digits. Regex: `[A-Z]{3}\d{6}`.
- **Severity**: 🟠 HIGH.

---

## Identification International

### SSN (Social Security Number, US)

- **Format**: `\d{3}-\d{2}-\d{4}` or 9 digits without separators.
- **Severity**: 🔴 CRITICAL (direct identity theft in the US).
- **Regulation**: Fair Credit Reporting Act, GLBA.

### CURP (Mexico)

- **Format**: 18 alphanumeric characters with a specific structure.
- **Severity**: 🟠 HIGH.

### CPF (Brazil)

- **Format**: `\d{3}\.\d{3}\.\d{3}-\d{2}`.
- **Severity**: 🟠 HIGH.
- **Regulation**: LGPD (Brazilian law equivalent to GDPR).

### National Insurance Number (UK)

- **Format**: `[A-Z]{2}\d{6}[A-Z]`.
- **Severity**: 🟠 HIGH.

---

## Credentials

### Plain-text passwords

- **Detection**: variable name (`password`, `pwd`, `passwd`, `clave`, `contrasena`).
- **Severity**: 🔴 CRITICAL **always**, no exceptions.
- **Regulation**: all of them. Direct violation of OWASP ASVS V7.
- **Rule**: must never, under any circumstances, appear in a log, not even at DEBUG.

### Access tokens (Bearer, JWT, OAuth)

- **JWT**: `eyJ[A-Za-z0-9_-]+\.eyJ[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+`.
- **Bearer**: context `Authorization: Bearer xxxxx`.
- **Severity**: 🔴 CRITICAL (equivalent to an active credential).
- **Note**: even if signed and expiring, during their TTL they are equivalent to a password.

### API Keys

- **Known patterns**:
  - AWS: `AKIA[0-9A-Z]{16}`
  - Stripe: `sk_live_[0-9a-zA-Z]{24}`, `pk_live_...`
  - GitHub: `ghp_[A-Za-z0-9]{36}`, `gho_`, `ghu_`, `ghs_`, `ghr_`
  - Google: `AIza[0-9A-Za-z\-_]{35}`
  - Slack: `xox[baprs]-[0-9a-zA-Z-]+`
- **Severity**: 🔴 CRITICAL.

### Private keys

- **Detection**: blocks `-----BEGIN RSA PRIVATE KEY-----`, `-----BEGIN PRIVATE KEY-----`, `-----BEGIN EC PRIVATE KEY-----`.
- **Severity**: 🔴 CRITICAL.

### Client Secret / Consumer Secret

- **Detection**: by name (`clientSecret`, `consumerSecret`, `oauthSecret`).
- **Severity**: 🔴 CRITICAL.

---

## General PII

### Email

- **Format**: `[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Z|a-z]{2,}`.
- **Severity**: 🟡 MEDIUM alone, 🟠 HIGH combined with other data.
- **Regulation**: GDPR — directly identifying personal data.
- **Masking**: `j***@domain.com`.

### Phone number

- **Severity**: 🟡 MEDIUM.
- **Regulation**: GDPR.

### Postal address

- **Detection**: hard by format. Search by variable name.
- **Severity**: 🟡 MEDIUM, 🟠 HIGH if it is a private home address + name.
- **Regulation**: GDPR.

### Date of birth

- **Severity**: 🟡 MEDIUM. Combined with location and gender it allows ≈87% re-identification (Sweeney study).
- **Regulation**: GDPR.

### IP address

- **Severity**: 🔵 LOW alone, 🟡 MEDIUM combined.
- **Regulation**: GDPR (considered personal data by the CJEU in Breyer v. Germany, 2016).

### Precise geolocation (lat/lon)

- **Severity**: 🟡 MEDIUM, 🟠 HIGH if precise (>3 decimals) and persistent.
- **Regulation**: GDPR Art. 4.

---

## Special categories

GDPR Article 9 data — requires an explicit legal basis and **must never appear in logs** unless there is a documented operational need.

- **Health data**: diagnoses, medication, medical tests, blood type, disabilities.
- **Genetic and biometric data**: fingerprints, facial recognition, DNA.
- **Racial or ethnic origin**.
- **Political opinions**.
- **Religious or philosophical beliefs**.
- **Trade union membership**.
- **Sex life or sexual orientation**.

**Severity: 🔴 CRITICAL always**, regardless of the log level.

**Minors**: minors' data has reinforced protection. If you detect `age < 18` or a `birthDate` whose calculation yields a minor, raise the severity one level above normal.
