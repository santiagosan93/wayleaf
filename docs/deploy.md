# Deploy to Heroku

Wayleaf runs on Heroku as one web dyno. Background jobs run inside the web server, and one Postgres database holds the books, the jobs and the live page updates. Uploaded books and pictures go to S3-style storage, because a dyno loses its files every time it restarts.

`Procfile` starts the web server and runs new migrations on every deploy, before the new version goes live.

## What it costs a month

| Part | Plan | Price |
|---|---|---|
| Web dyno | Basic, always on | $7 |
| Web dyno, instead of Basic | Eco, sleeps after 30 minutes without a visit | $5 |
| Postgres | Essential 0: 1 GB, 20 connections | $5 |
| Storage | any S3-style bucket | depends on the provider |

## First deploy

```sh
heroku create <app-name>
heroku addons:create heroku-postgresql:essential-0
```

Add these under Settings, Config Vars in the Heroku dashboard:

| Name | Value |
|---|---|
| `WAYLEAF_ALLOWED_EMAILS` | Google accounts that may sign in, separated by commas. Empty means nobody |
| `GOOGLE_CLIENT_ID`, `GOOGLE_CLIENT_SECRET` | from the OAuth client in Google Cloud Console |
| `ANTHROPIC_API_KEY`, `GEMINI_API_KEY` | from Anthropic and Google AI |
| `STORAGE_BUCKET` | the bucket's name |
| `STORAGE_ENDPOINT` | the provider's S3 address, such as `https://s3.us-east-1.amazonaws.com` |
| `STORAGE_REGION` | the bucket's region, or `auto` on Cloudflare R2 |
| `STORAGE_ACCESS_KEY_ID`, `STORAGE_SECRET_ACCESS_KEY` | the bucket's key pair |

`WAYLEAF_FAKE_AI=true` makes packs with stand-in text and pictures, so the whole app can be tried without paying for AI. Remove it afterwards.

In Google Cloud Console, add `https://<app address>/auth/google_oauth2/callback` to the OAuth client's authorized redirect URIs. `heroku info` shows the app's address.

Then deploy, and start the web dyno on the plan you chose:

```sh
git push heroku main
heroku ps:type web=basic
heroku open
```

## Later deploys

```sh
git push heroku main
```

`heroku logs --tail` shows the web server and the jobs together.
