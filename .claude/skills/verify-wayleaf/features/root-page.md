# Root page

`GET /` has no route yet, because `root` is commented out in `config/routes.rb`. In development, Rails serves its welcome page instead. Rewrite this file when `root` is defined.

## Sub-features

- `root-renders` returns 200 and shows the Rails welcome page with version lines.

## How to get to it (user POV)

- Open `/` in a browser.

## Driving it with browse.sh

- Run `scripts/browse.sh / root-page`. The title and the `Rails version:` line match the `rails` version in `Gemfile.lock`. The `Ruby version:` line starts with the version in `.ruby-version`.
- Run `scripts/http.sh / root-page`. `http.txt` shows `status=200`.
- The proof is `tmp/verify-evidence/root-page/`, with `page.png`, `page.txt`, `meta.txt` and `http.txt`.

## Gotchas

- The welcome page exists only in development and doesn't use the app layout, so it proves nothing about Tailwind or importmap. When a real page exists, check that its CSS and JS under `/assets/` return 200.
