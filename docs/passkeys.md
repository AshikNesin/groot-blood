# Passkeys

`groot.passkey` lets people sign in with a fingerprint, a face or a security key instead of a password. The kit mounts it, so an app has it without writing any code: **Settings → Security** adds, renames and deletes passkeys, and the login page has "Sign in with passkey".

## Settings

| Variable | Default | What |
| -------- | ------- | ---- |
| `ORIGIN` | `http://localhost:3000` | The full address in the browser's address bar. A response from any other origin is refused. |
| `RP_ID` | the host of `ORIGIN` | The domain passkeys belong to. Change it and every existing passkey stops working. |
| `RP_NAME` | `Groot` | The name the browser's prompt shows. |

Browsers allow passkeys on `https` addresses and on `http://localhost`.

## Routes

All under `/api/v1/passkey`.

| Route | Who | What |
| ----- | --- | ---- |
| `POST /register/options` | signed in | what the browser needs to make a passkey |
| `POST /register/verify` | signed in | `{response, credentialName?}`: checks it and saves it |
| `POST /login/options` | anyone | what the browser needs to sign in |
| `POST /login/verify` | anyone | `{response}`: signs in, with the same answer as a password |
| `GET /list` | signed in | one's own passkeys, newest first |
| `PATCH /{id}` | signed in | `{credentialName}`: renames it |
| `DELETE /{id}` | signed in | deletes it, but never the last one |

The two `login` routes count towards the same rate limit as the password form (`rate_limits.auth`).

## What is checked

- The challenge is one we made less than five minutes ago, for this purpose and (when registering) this user. It works once, even when the attempt fails.
- The origin and the domain are ours, and the person was present and verified (fingerprint, face or PIN).
- The signature matches the stored public key.
- The authenticator's counter went up. One that stands still may be a copy. Synced passkeys always report 0, which is fine.

Keys may be ES256, ES384, EdDSA (Ed25519), RS256/384/512 or PS256/384/512. ES512 isn't supported: Blood has no P-521. RSA keys need at least 2048 bits. Attestation may be `none` or `packed`; the maker's certificate isn't checked against a list of trusted makers.

## In code

`authenticate(response)` in `groot/passkey/passkey.blood` returns the account a response belongs to, and `groot.auth.start_session(user)` signs it in. `list`, `rename`, `delete` and `register` take the user they act for.
