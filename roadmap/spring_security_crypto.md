# spring_security_crypto (planned: the release after 0.12.0)

Decided by the owner on 11 December 2026. It is built after passkeys, in
the same release. The aim is the strongest protection of users' data
the framework can give, on our own servers and on others' ones, on the
server and in the apps. Spring has only pieces of this:
`spring-security-crypto`, Spring Vault's transit operations, and Spring
Data MongoDB's `@Encrypted` / `@ExplicitEncrypted` / `@Queryable`. Spring
Data JDBC has no field encryption at all.

## Layer 1: the core package `spring_security_crypto` (this release)

- **Spring's primitives:**
  - `Encryptors` (AES-256-GCM: `stronger`, `delux`);
  - `KeyGenerators`, `BytesEncryptor`, `TextEncryptor`;
  - `RsaSecretEncryptor`;
  - HKDF and HMAC (for blind indexes).
- **Where the cryptography comes from** (decided): we write no
  cryptography of our own; our code only joins calls to the platform.
  - Web and edge functions: WebCrypto.
  - Native platforms: `dart:ffi` to the OS's crypto library (CommonCrypto
    on Apple, CNG on Windows, libcrypto on Linux and Android).
- **Envelope encryption:**
  - `EnvelopeEncryptor`: a DEK per record, tenant or user;
  - a cache of unwrapped DEKs with a TTL;
  - rotation by rewrapping the DEKs (the data is never re-encrypted);
  - an open, versioned envelope format (version, algorithm, key id,
    wrapped DEK), so another server can read it.
- **Key management:** an abstraction with `wrap`, `unwrap`, `rewrap` and
  `rotate`. Providers plug in through a chain or factory, with no
  if-branches over kinds:
  - local key: for development and tests, refused in production by
    default;
  - HashiCorp Vault transit (Spring Vault parity);
  - then Google Cloud KMS and AWS KMS;
  - several providers at once: every DEK is wrapped by each of them, so
    losing one KMS loses no data.
- **API:** a programmatic API for everything, with the annotations
  compiled onto it. A build switch leaves the code out when nothing uses
  it. Every default is secure (keys are never logged, and any risky mode
  must be turned on explicitly).

## Layer 2: entities in spring_boot_starter_data (this release)

- `@Encrypted(keyAltName: ...)` on a property; `keyAltName` is SpEL
  (`#root.tenantId`), compiled like the rest.
- `@Queryable()` adds an HMAC blind index:
  - derived finds on equality (`findByEmail`) compute it themselves;
  - `LIKE`, ranges and sorting on an encrypted property are build
    errors, all reported at once.
- The generator writes the converters. More build errors:
  - `@Encrypted` without a configured key management service;
  - `@Queryable` on a property with few values.

## Layer 3: end-to-end in the apps (the release after)

- **The model:** the same annotations on shared `@Introspected` models.
  The Flutter client encrypts before it sends, and computes the blind
  index itself; the server stores only ciphertext.
- **Keys in the app:** `SecretStore`, or the PRF secret of a passkey
  (WebAuthn `prf`).
- **Sharing:** the DEK of a shared record is wrapped with each
  recipient's public key (ECDH P-256 or X25519).
- **Other servers:** the client works with another server through the
  same envelope format.
- **On the server:** the build checks that a field encrypted on the
  client is read only by an equality search on its index.
