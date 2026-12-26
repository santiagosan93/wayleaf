# The landing page

`GET /` shows a signed-out visitor what Wayleaf is, with real screenshots and printed pages. A signed-in grown-up sees the library at the same address. Every other page still sends a signed-out visitor to `/sign_in`.

## Sub-features

- `landing-page` the page, its two "Sign in with Google" buttons and the header's "Sign in" link.
- `ask-for-an-invite` the invite address (`InvitesHelper::INVITE_EMAIL`), as text and as a `mailto:` link, in three places.
- `shared-link` the description and Open Graph tags, with `landing/share.jpg` as the picture. Only this page has them.
- `every-browser` this page answers every browser, link previews included. The library at `/`, `/sign_in` and every other page still answer an old browser with 406.

## Driving it

- `scripts/landing.sh landing` prints `LANDING PASS`. It measures the page at four widths with `text_widths.sh` and every question open, checks that every picture loads, clicks each sign-in button twice and signs out again.
- `text_widths.sh` signs in first unless `SIGN_IN=false`, and then `/` is the library.

## Gotchas

- `/` has two "Sign in with Google" buttons, so `click_button` there is ambiguous. Sign in from `/sign_in`, as `LibrarySetup.sign_in` does.
- The pictures below the first screen load lazily. Set `loading` to `eager` and wait for `decode()` before a full-page screenshot.
