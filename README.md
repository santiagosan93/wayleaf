# Wayleaf

Wayleaf is a reading companion for families. A grown-up reads a book aloud, and Wayleaf gives the listening kids short activities and pictures for each chapter, pitched at their age. The book stays exactly as the author wrote it. Wayleaf adds material around it and never rewrites the text.

Wayleaf is in early development. Nothing below is built yet.

## How a reading works

1. Pick a book. Search the free Project Gutenberg classics other families already added, or upload an EPUB or PDF. When search finds nothing, Wayleaf links to Gutenberg so you can download the book's EPUB and upload it. Gutenberg books are shared with every family, and any other upload stays private to your account.
2. Create a reading group for that book: give it a name and pick an age range, such as 6 to 7 or 11 to 13. A book can have several reading groups.
3. Pick a chapter. Wayleaf makes that chapter's pack and you print it. Nothing in it comes from later chapters, so nobody meets a spoiler.
4. Read the chapter aloud, with the pack on the table.

## What each chapter gives you

Every chapter has a pack of quick activities. None of them takes more than a few minutes.

- Between 3 and 5 pictures of the chapter's places and characters, drawn as the book describes them.
- Listen-for cues, such as "clap when the Scarecrow speaks".
- One coloring page for ages 4 to 7, with each character's name printed underneath.
- One "what happens next?" question for the end of the chapter.

You can read the pack on screen or print it as a PDF.

## Pictures that match the age

Each age range has its own art style. Younger kids get soft, simple pictures. Older kids get more detailed illustrations.

Kids recognise a character by colours and props, not by a detailed face. A character keeps the same clothing colours, the same prop, and the same shape in every picture. In The Wonderful Wizard of Oz, Dorothy always wears her blue gingham dress and her silver shoes.

## Who Wayleaf is for

Wayleaf starts with parents who read to their kids at home. Classrooms and teachers come later.

## Planned later

- Upload a PDF book.
- Put kids of different ages in one reading group.
- Add tools for teachers and classrooms.

## Run it locally

You need the Ruby version in `.ruby-version` and a running PostgreSQL.

```sh
bundle install
bin/rails db:prepare
WAYLEAF_FAKE_GOOGLE=true bin/dev
```

Then open http://localhost:3000.

`bin/dev` starts three processes: the web server, the Tailwind watcher and `bin/jobs`, which runs background jobs with Solid Queue. Job logs show in the same terminal on the `jobs` lines, and in `log/development.log`. Jobs and live page updates keep their tables in the app's own database. A queued job stays queued until a jobs process runs it, so `bin/rails server` on its own runs no jobs. Restart `bin/dev` after changing `.env`.

### Signing in without Google credentials

Wayleaf only signs in with Google. With `WAYLEAF_FAKE_GOOGLE=true`, the "Sign in with Google" button signs you in as a test grown-up, Alex Rivera, without leaving the app, so you don't need a Google client ID or secret. It works only in development and only for the exact value `true`. To keep it on, add `WAYLEAF_FAKE_GOOGLE=true` to `.env` and restart the server.

To sign in with a real Google account, leave the variable out and put `GOOGLE_CLIENT_ID` and `GOOGLE_CLIENT_SECRET` in `.env`. They come from an OAuth client in Google Cloud Console whose authorized redirect URI is `http://localhost:3000/auth/google_oauth2/callback`.

## Deploy

Wayleaf runs on Heroku. `docs/deploy.md` has the steps, the settings and the monthly cost.
