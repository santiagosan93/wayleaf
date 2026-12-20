# Health check

`GET /up` tells a load balancer or monitor whether the app booted: 200 when it did, 500 when boot raised.

## Sub-features

- `health-up` returns 200 with a green page when the app is booted.

## How to get to it (user POV)

- Request `http://127.0.0.1:3101/up` from a browser or `curl`. This is the only entry point.

## Driving it with http.sh and browse.rb

Preconditions: baseline instance is up and `scripts/doctor.sh` exits 0.

- **Request it.** Run `scripts/http.sh /up health-check`. `http.txt` shows `HTTP/1.1 200 OK`, `content-type: text/html`, and `status=200`.
- **See it.** Run `bundle exec ruby scripts/browse.rb /up health-check-browser`. `page.png` is a solid green page (Rails' health page has no text, so `page.txt` is empty); `meta.txt` shows url `http://127.0.0.1:3101/up`.
- **Proof.** `tmp/verify-evidence/health-check/http.txt` with status 200 plus the screenshot.

## Gotchas

- 200 only says Rails booted; it does not touch the database. Use `scripts/doctor.sh` (which queries `wayleaf_verify`) for readiness.
- The page body has no text, so assert on the status code and the screenshot, not on `page.txt`.
