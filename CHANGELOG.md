# Changelog

All notable changes to this project are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Added

- Hosts can work with custom bots at `/harness`. Agenda local searches for
  events with Anthropic or OpenAI, Redacción drafts articles and SEO y GEO
  reviews the site. Hosts choose what to save and publish in the admin panel.
- Administrators can share encrypted API keys and choose a key and model for
  each of their bots. Gemini and OpenRouter are also available for text tasks.
- The dashboard and bot workspace share a collapsible sidebar and optional
  dark mode. Hosts can search their chats and change models while composing.
- Hosts can schedule tasks for their bots and review the resulting drafts in an
  inbox. Failed tasks retry once, possible duplicate events are flagged and a
  monthly limit holds tasks when the estimated spending reaches it.
- Agenda local covers all of Itapúa and also proposes places to visit. Redacción
  searches the web with Anthropic or OpenAI and lists the source of each fact.
- SEO y GEO works from real numbers when Plausible and Google Search Console are
  connected. Each answer keeps the measurements it received.

### Fixed

- Structured data no longer locates every event and place in Encarnación.
- Bot requests interrupted by a restart resume on their own.
- Long excerpts and meta descriptions are shortened instead of discarding the
  whole article.
- Events saved from a bot keep a link to their source.
- In the category and administrator editors, the Save and Delete buttons
  now submit separate forms.
- Article and city guide editors only link to the public page after publication.
- The crawler instructions point to the Encar Stays sitemap. Event metadata
  omits unconfirmed organizers and unknown end times.

## [0.2.0] - 2026-07-08

### Added

- **SEO blog.** Trilingual `Post` model (es/en/pt) with per-locale Trix
  rich-text bodies, slug, published/featured flags and cover image. Admin CRUD
  at `/admin/posts` and a public `/blog` index plus article pages. Full search
  engine support: `BlogPosting` + `BreadcrumbList` JSON-LD, `Blog` schema on the
  index, `og:type=article` metadata, sitemap entries and `hreflang` alternates.
  Action Text is installed with the Trix editor CSS scoped to the admin form so
  it never loads on public pages.
- **Map-based search.** `/search` becomes an Airbnb-style split view — a results
  list beside an interactive Leaflet map (OpenStreetMap, no API key) that works
  with or without a date range. Includes toggleable layers (stays / attractions
  / events) and POI category filters.
- **Date-range availability search.** Localized check-in / check-out date range
  picker driving the availability search.
- **Airbnb-style photo gallery.** Property pages gain a photo gallery with a
  full-screen viewer, localized in all three languages.
- **File uploads on the property form.** The admin property form now supports
  multipart submissions for image uploads.

### Changed

- Serve a 1200×630 `og:image` variant instead of the full-size original.
- Demote Trix-authored `<h1>` to `<h2>` so each article keeps a single
  top-level `<h1>`; added `article:published_time`, `article:modified_time`,
  `article:section` and `og:locale:alternate` metadata site-wide.
- Documentation refreshed: `DOCUMENTATION.md` (search/map and blog sections, the
  `Post` domain concept, the Action Text pattern), `DATABASE.md` (the `posts`
  and `action_text_rich_texts` tables, ER diagram) and `README.md`.

### Tests

- Added `Post` model, search-map integration and blog SEO coverage; extended the
  admin flow and SEO integration tests.

## [0.1.0]

Baseline release: property listings, availability booking, admin panel,
trilingual guide content and internationalization (es/en/pt). Established before
this changelog was introduced.

[Unreleased]: https://github.com/noguerajulioces/encarstay/compare/v0.2.0...HEAD
[0.2.0]: https://github.com/noguerajulioces/encarstay/compare/v0.1.0...v0.2.0
[0.1.0]: https://github.com/noguerajulioces/encarstay/releases/tag/v0.1.0
