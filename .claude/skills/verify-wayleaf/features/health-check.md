# Health check

`GET /up` returns 200 when the app booted and 500 when boot raised. Load balancers and monitors use it.

## Sub-features

- `health-up` returns 200 with a green page.

## How to get to it (user POV)

- Request `/up`. It's the only entry point.

## Driving it with http.sh

- Run `scripts/http.sh /up health-check`. `http.txt` shows `HTTP/1.1 200 OK` and `status=200`.
- The proof is `tmp/verify-evidence/health-check/http.txt`.

## Gotchas

- A 200 means Rails booted. It doesn't touch the database, which `doctor.sh` checks.
- The page has no text, so a screenshot adds nothing. Assert on the status code.
