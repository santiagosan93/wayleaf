# Root page

`GET /` has no route of its own yet (`root` is commented out in `config/routes.rb`), so in development Rails serves its built-in welcome page. This is a placeholder: when `root` is defined, rewrite this file for the real home page.

## Sub-features

- `root-renders` returns 200 and shows the Rails welcome page with version info.

## How to get to it (user POV)

- Open `http://127.0.0.1:3101/` in a browser.

## Driving it with browse.rb

Preconditions: baseline instance is up and `scripts/doctor.sh` exits 0.

- **Open it.** Run `bundle exec ruby scripts/browse.rb / root-page`. Output has `title=Ruby on Rails 8.1.4.1` and body text lines `Rails version: 8.1.4.1`, `Rack version: ...`, `Ruby version: ruby 3.3.1 ...`.
- **Cross-check the transport.** Run `scripts/http.sh / root-page`. `http.txt` shows `status=200`.
- **Proof.** `tmp/verify-evidence/root-page/{page.png,page.txt,meta.txt,http.txt}`. The versions match `Gemfile.lock` and `.ruby-version`.

## Gotchas

- The welcome page only exists in development. It is not Wayleaf UI, and the layout (`app/views/layouts/application.html.erb`, Tailwind) is not involved, so this does not prove CSS or importmap work. Once a real page exists, add a check that `/assets/` CSS and JS return 200.
- The Ruby version line includes a platform string that differs per machine; assert on the `3.3.1` prefix.
