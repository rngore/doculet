# Doculet Requirement Search API

Small Node.js service for retrieving document requirements from official or explicitly trusted institutional pages. It uses Node built-ins only; no dependency installation is needed.

## Run locally

Use Node.js 20.12 or newer.

```sh
cd server
cp .env.example .env
# Set BRAVE_SEARCH_API_KEY in .env; the key stays on the server.
node src/index.js
```

The API listens on `0.0.0.0:3000` by default. `GET /health` returns a basic health status.

## Search requirements

```sh
curl -sS http://localhost:3000/api/requirements/search \
  -H 'Content-Type: application/json' \
  -d '{"query":"Passport Application","country":"India","domain":"government"}'
```

For Indian passport queries the service adds `site:passportindia.gov.in` to its Brave Search query and tries the official Passport Seva pages first:

- https://www.passportindia.gov.in/psp/GettingStarted
- https://www.passportindia.gov.in/psp/ListDocuments

Passport Seva currently serves a JavaScript application shell to some non-browser page retrievers. In that case the API returns `422 REQUIREMENTS_NOT_VERIFIED` with `customCollectionAllowed: true`; it does not manufacture a checklist from a search snippet. The iOS client offers the custom requirement form from that failure state.

## Response and errors

A successful response includes `requirements`, `sources`, retrieval timestamps, `uncertainties`, `conflicts`, and `customCollectionAllowed`. Requirement document types use Doculet's Swift `DocumentType` raw values (for example `birthCertificate` and `passport`). Requirements are emitted only when a retrieved, policy-approved official source contains an explicit requirement statement and a supported document type.

The API returns `400` for malformed or empty requests, `409 CONFLICTING_REQUIREMENTS` when trusted pages disagree, `422 REQUIREMENTS_NOT_VERIFIED` when evidence is insufficient, `502` for upstream search failures, and `503 SEARCH_NOT_CONFIGURED` when the server-side search key is absent. Error bodies include `customCollectionAllowed: true` when a custom checklist is the safe next step.

The extractor is deterministic and does not use an LLM. Retrieved HTML is treated as untrusted data: scripts and embedded active content are removed, prompt-like instructions are ignored, no page text is executed, and only known document types and explicit mandatory/optional wording are structured. Page retrieval is limited to HTTPS official-domain results, checks redirects and public DNS addresses, and caps page size and fetch time. Non-government institutional domains must be explicitly added to `TRUSTED_OFFICIAL_DOMAINS` as hostnames. Search results alone are never treated as proof.

## iOS endpoint configuration

The iOS app reads `DOCULET_REQUIREMENTS_API_BASE_URL` from its Info.plist. The project defaults to `http://localhost:3000` for the iOS Simulator. For a physical device or release build, set this to a reachable HTTPS server URL; loopback on a physical device points back to that device. The app includes a local-network usage description for local development.

## Tests

```sh
node --test
```

Tests use injected search and page-retrieval functions. They do not call Brave or Passport Seva and need no secrets.
