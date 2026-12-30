# Encar Stays

[![CI](https://github.com/noguerajulioces/encarstay/actions/workflows/ci.yml/badge.svg)](https://github.com/noguerajulioces/encarstay/actions/workflows/ci.yml)
![Ruby](https://img.shields.io/badge/Ruby-4.0.10-CC342D?logo=ruby&logoColor=white)
![Rails](https://img.shields.io/badge/Rails-8.1-CC0000?logo=rubyonrails&logoColor=white)
![SQLite](https://img.shields.io/badge/SQLite-3-003B57?logo=sqlite&logoColor=white)
![Hotwire](https://img.shields.io/badge/Hotwire-Turbo%20%2B%20Stimulus-5CD8E5?logoColor=black)
![Tailwind CSS](https://img.shields.io/badge/Tailwind-4-38BDF8?logo=tailwindcss&logoColor=white)

Encar Stays helps guests compare places to stay in Encarnación in Spanish,
Portuguese and English. Each reservation button opens the individual public
Airbnb listing. Airbnb handles prices, availability, payment and booking changes.
Old checkout endpoints discard personal fields and redirect without creating
records. Previous reservations remain available in the read-only host archive.

The host dashboard brings together arrivals, departures, cleaning windows,
Airbnb calendar imports, TV status and guest guides. A screen can show a first
name only when a recent calendar entry matches a verified confirmation.

See [the catalog, host panel and integrations](docs/INTEGRACION_TV.md) and
[TV setup and daily use](docs/TELEVISORES.md). Both guides are in Spanish.

Hosts can open **Equipo de bots** at `/harness` to research local events,
write blog drafts and review content for search engines and AI answers.
Open **Claves de API** in the sidebar to add an encrypted, shared credential.
Each host chooses a credential and model per bot. The [setup and usage
guide](docs/BOTS.md) covers RubyLLM, web search with Anthropic or OpenAI,
text models from Gemini and OpenRouter, and how to review drafts.

## Stack

Ruby 4.0.10 · Rails 8.1 · SQLite · Hotwire (Turbo + Stimulus) · Tailwind ·
Propshaft · Solid Queue/Cache/Cable · Kamal for deployment.

## Getting started

Requirements: **Ruby 4.0.10** (see `.ruby-version`) and SQLite.

```bash
bin/setup      # installs gems, prepares the database, and boots the app
```

Or step by step:

```bash
bundle install
bin/rails db:prepare   # creates, migrates, and seeds the database (idempotent)
bin/dev                # boots the server + Tailwind watcher (Procfile.dev)
```

The app runs at http://localhost:3000. Open `/admin` and add a public Airbnb
listing URL to a property before it can appear in the catalog. The sample data
intentionally ships without live calendar credentials or listing IDs.

**Development admin** (created by `db/seeds.rb`):

```
email:    admin@reservas.test
password: password
```

## Configuration

- **Database:** SQLite in `storage/`. Production uses separate databases for the
  app, cache, job queue, and cable (`config/database.yml`).
- **Languages:** `es` by default (no prefix), `en` (`/en`), `pt` (`/pt`).
  UI translations live in `config/locales/`.
- Airbnb determines the currency and price. The older currency and amount fields
  remain available for historic records.
- Host setup instructions are in [INTEGRACION_TV.md](docs/INTEGRACION_TV.md).

## Background services

Production uses Solid Queue for periodic work. The schedules in
`config/recurring.yml` refresh calendars every 30 minutes, check Gmail every
five minutes when connected and refresh listing covers daily. Local use works
with manual synchronization and the TV preview.

## Tests and quality

```bash
bin/rails test              # test suite (test/)
bundle exec rubocop         # style (rubocop-rails-omakase)
bundle exec brakeman        # security analysis
bundle exec bundler-audit   # dependency audit
```

## Deployment

With **Kamal** (Docker). Configuration in `config/deploy.yml` and `.kamal/`:

```bash
bin/kamal deploy
```

Merges to `main` are deployed automatically by
`.github/workflows/deploy.yml` after the complete `CI` workflow passes. The
workflow can also be started manually from GitHub Actions. Production
credentials are stored as GitHub Actions secrets and never in the repository.

## Structure

```
app/
  models/            Property, AirbnbAgenda, AirbnbReservation, Screen, Welcome,
                     ExternalEvent, GuideEntry, Category, Post, Search, User…
  models/concerns/   OccupiesDates, Monetizable, Translatable
  controllers/       public catalog, redirects, guest guides, TV and admin/
  javascript/        Stimulus controllers (trip_links, search_range, area_map, gallery…)
  jobs/              Airbnb calendar, email and cover imports
  mailers/           calendar alerts and newsletters
db/schema.rb         database schema
config/routes.rb     public (multilingual) and admin routes
docs/                project documentation
```

## Documentation

- [UIArc components and blocks for the admin panel and bot workspace](vendor/uiarc/README.md)
- [Operations and integration](docs/INTEGRACION_TV.md)
- [TV setup](docs/TELEVISORES.md)
- [Historical architecture](docs/DOCUMENTATION.md)
- [Original database design](docs/DATABASE.md) and [current schema](db/schema.rb)
