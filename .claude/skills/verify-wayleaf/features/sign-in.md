# Sign in and the library

Every page but [the landing page](./landing.md) requires a signed-in grown-up. Signed-out visitors are redirected to `/sign_in`, which has a "Sign in with Google" button that POSTs to `/auth/google_oauth2`. `DELETE /sign_out` clears the session.

## Sub-features

- `signed-out-redirect` returns 302 to `/sign_in` for `GET /settings`.
- `sign-in-page` shows the "Sign in with Google" button.
- `empty-library` shows "Your library is empty" and the grown-up's name in the header after signing in.
- `not-invited` a Google account that isn't on `WAYLEAF_ALLOWED_EMAILS` lands on `/sign_in`, and the message names the account and where to ask for an invite. Development lets everyone in, so set `Rails.configuration.x.allowed_emails` in the server's process to see it.

## How to get to it (user POV)

- Launch with `WAYLEAF_FAKE_GOOGLE=true` exported. Only development honours it, and it makes Google sign in as "Alex Rivera" (`grown-up@example.com`) without leaving the app.
- Open `/sign_in`, click "Sign in with Google", land on the library.

## Driving it

- Run `scripts/http.sh /settings sign-in`. `http.txt` shows `status=302` and `location: .../sign_in`.
- Run `scripts/sign_in.sh sign-in`. It saves `sign-in.png`, `library.png` and `library.txt`, and fails unless the library shows "Alex Rivera".

## Gotchas

- Without `WAYLEAF_FAKE_GOOGLE=true`, the button goes to real Google and needs `GOOGLE_CLIENT_ID` and `GOOGLE_CLIENT_SECRET` in `.env`.
- The server reads the variable at boot, so export it before `launch.sh`.
