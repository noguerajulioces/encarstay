# Original database design — Encar Stays

The current [schema](../db/schema.rb) also includes the TV, guest guide, cover and Airbnb synchronization records. Existing local booking and price records are retained as history.

The [bot workspace](BOTS.md) shares `harness_credentials` across administrators.
Only `encrypted_api_key` holds the provider secret. Revoking a credential clears
this field but keeps the row for historical references. Each user's
`harness_bots` stores the selected credential and model. A `harness_turns` row
records the credential ID, version and model at submission. Older turns can
have all three fields empty. Conversations belong to one user and proposals
belong to turns. Saving a proposal creates or updates a shared draft.

`harness_routines` stores scheduled tasks. A turn started by a task keeps its
`routine_id` without a foreign key, so drafts outlive the task.
`harness_usages` is a separate ledger: deleting a chat does not lower the month's
spending, which `harness_budgets` limits per administrator.
`harness_metric_sources` holds one shared connection per source, Plausible or
Search Console, with its secret encrypted. `harness_turns.metrics` keeps the
numbers an SEO answer was based on.

The database schema (SQLite). Source of truth: [db/schema.rb](../db/schema.rb). All
amounts are stored in **cents** (`*_cents`, minor units). The `*_es` / `*_en` /
`*_pt` columns are translatable content; blog article bodies are **Action Text** rich
text (`action_text_rich_texts`), one record per locale. Occupancy date ranges are
**half-open** `[from, to)`: the check-out day stays free.

## Entity-relationship diagram

```mermaid
erDiagram
    USER {
        string email UK
        string name
        string password_digest
    }

    PROPERTY {
        string  name
        string  slug UK
        boolean active
        integer capacity
        integer base_price_cents
        integer cleaning_fee_cents
        integer min_nights
        string  currency
        decimal latitude
        decimal longitude
        string  calendar_token UK
        string  airbnb_listing_url
    }

    PHOTO {
        integer property_id FK
        string  caption
        integer position
    }

    SEASONAL_RATE {
        integer property_id FK
        string  name
        date    starts_on
        date    ends_on
        integer price_per_night_cents
        integer min_nights
    }

    BLOCK {
        integer property_id FK
        date    starts_on
        date    ends_on
        string  reason
    }

    BOOKING {
        integer property_id FK
        string  code UK
        string  status
        string  source
        date    check_in
        date    check_out
        string  guest_name
        string  guest_email
        integer guests_count
        integer subtotal_cents
        integer cleaning_fee_cents
        integer total_cents
        string  currency
        string  locale
    }

    CALENDAR_SOURCE {
        integer  property_id FK
        string   name
        string   ical_url
        boolean  active
        datetime last_synced_at
        string   last_status
    }

    EXTERNAL_EVENT {
        integer calendar_source_id FK
        string  uid
        date    starts_on
        date    ends_on
        string  summary
        text    raw_payload
    }

    CATEGORY {
        string  slug UK
        string  name_es
        string  name_en
        string  name_pt
        integer position
    }

    GUIDE_ENTRY {
        string   kind
        integer  category_id FK
        string   slug UK
        string   title_es
        boolean  published
        boolean  featured
        datetime starts_at
        datetime ends_at
    }

    PROPERTY_RECOMMENDATION {
        integer guide_entry_id FK
        integer property_id FK
        integer position
    }

    POST {
        integer  category_id FK
        string   slug UK
        string   title_es
        string   excerpt_es
        string   meta_description_es
        boolean  published
        boolean  featured
        datetime published_at
    }

    PROPERTY ||--o{ PHOTO : "has"
    PROPERTY ||--o{ SEASONAL_RATE : "prices"
    PROPERTY ||--o{ BLOCK : "blocks"
    PROPERTY ||--o{ BOOKING : "receives"
    PROPERTY ||--o{ CALENDAR_SOURCE : "syncs"
    CALENDAR_SOURCE ||--o{ EXTERNAL_EVENT : "imports"
    CATEGORY ||--o{ GUIDE_ENTRY : "groups"
    CATEGORY ||--o{ POST : "groups"
    GUIDE_ENTRY ||--o{ PROPERTY_RECOMMENDATION : "recommends"
    PROPERTY ||--o{ PROPERTY_RECOMMENDATION : "is recommended"
```

## Flow: what occupies a property's calendar

Three distinct sources take dates off the market. `Property#available?` is free only
when **none** of them overlap the stay.

```mermaid
flowchart TD
    P([Property])

    B["BOOKING<br/>status: pending / confirmed"]
    K["BLOCK<br/>manual admin block"]
    S["CALENDAR_SOURCE<br/>Airbnb iCal feed"]
    E["EXTERNAL_EVENT<br/>imported booking"]

    P --> B
    P --> K
    P --> S
    S -->|imports every 30 min| E

    B --> OCC{{"Overlaps the stay?<br/>overlapping(check_in, check_out)"}}
    K --> OCC
    E --> OCC

    OCC -->|any overlaps| BUSY["❌ Occupied"]
    OCC -->|none overlap| FREE["✅ Available"]
```

## Flow: from quote to booking

```mermaid
flowchart LR
    Q["Quote<br/>(not persisted)"]
    Q -->|"rate_for(night) × nights"| SUB[subtotal_cents]
    Q -->|cleaning_fee| CLE[cleaning_fee_cents]
    SUB --> TOT[total_cents]
    CLE --> TOT
    TOT -->|"ceil(total / 2)"| DEP["deposit_cents<br/>(down payment)"]

    TOT -.->|"before_validation :price"| BK[(BOOKING)]
    SUB -.-> BK
    CLE -.-> BK
    BK -->|frozen at creation| DONE["code RES-XXXX<br/>status: pending"]
```

> The quote (`Quote`) is calculated on the fly and has **no** table. Its amounts are
> only recorded when they turn into a `Booking`, and from then on they stay frozen:
> changing a property's rates does not re-quote existing bookings.

---

## Tables

### `properties` — Properties

The central aggregate. Each property is a rental with its own calendar, pricing, and
sync token.

| Column | Type | Notes |
|---|---|---|
| `name` | string | Required. |
| `slug` | string | Unique. Auto-generated from `name` (`parameterize`). URL param. |
| `active` | boolean | `true`. Only active ones are listed/booked. |
| `description` | text | |
| `address_area` | string | Area/neighborhood. |
| `latitude` / `longitude` | decimal(10,6) | Optional. Map pin + straight-line distance to attractions. |
| `capacity` | integer | 2. Max guests. |
| `bedrooms` / `beds` / `bathrooms` | integer | 1 / 1 / 1. |
| `base_price_cents` | integer | 0. Default per-night rate. |
| `cleaning_fee_cents` | integer | 0. One-time cleaning fee. |
| `currency` | string | `PYG`. Inclusion in `%w[PYG USD]`. |
| `min_nights` | integer | 2. Base minimum nights. |
| `calendar_token` | string | Unique. Secret token for the outbound iCal feed (`has_secure_token`). |
| `airbnb_listing_url` | string | Link to the Airbnb listing. |

Unique indexes: `slug`, `calendar_token`.

### `bookings` — Bookings

A guest's request. Occupies dates while its status is `pending` or `confirmed`.
Amounts are frozen at creation.

| Column | Type | Notes |
|---|---|---|
| `property_id` | integer | FK. |
| `code` | string | Unique. Alphanumeric `RES-XXXX`, generated on create. The booking's public key. |
| `status` | string | enum: `pending` · `confirmed` · `completed` · `cancelled`. Default `pending`. |
| `source` | string | enum: `direct` · `manual`. Default `direct`. |
| `check_in` / `check_out` | date | Required. Half-open range. |
| `guest_name` / `guest_email` | string | Required. |
| `guest_phone` | string | |
| `guests_count` | integer | 1. Validated against `capacity`. |
| `subtotal_cents` / `cleaning_fee_cents` / `total_cents` | integer | 0. Frozen quote price. |
| `currency` | string | `PYG`. |
| `locale` | string | `es`. Language they booked in → their emails go out in that language. |
| `notes` | text | |
| `confirmed_at` / `cancelled_at` | datetime | State-transition timestamps. |

Indexes: `code` (unique), `property_id`, and a composite `(property_id, status, check_in, check_out)` for overlap queries.

**Key validations:** check-out after check-in, within capacity, meets the minimum
nights, and **available dates** (on create only). Creation goes through
`Property#book!`, which wraps the availability re-check and the insert in a
`with_lock` to prevent two guests from winning the same dates in a race.

### `seasonal_rates` — Seasonal rates

Override the base price (and optionally the minimum nights) over a range.

| Column | Type | Notes |
|---|---|---|
| `property_id` | integer | FK. |
| `name` | string | Required (e.g. "High season"). |
| `starts_on` / `ends_on` | date | Required. **Inclusive** range on both ends (`covering`). |
| `price_per_night_cents` | integer | 0. |
| `min_nights` | integer | Nullable. Raises the minimum if greater than the property's. |

Scope `covering(date)`: `starts_on <= date AND ends_on >= date`.

### `blocks` — Manual blocks

Dates closed by the admin (maintenance, personal use, etc.). They occupy the market.

| Column | Type | Notes |
|---|---|---|
| `property_id` | integer | FK. |
| `starts_on` / `ends_on` | date | Required. Half-open `[from, to)`. |
| `reason` | string | Optional; appears as the summary in the outbound iCal feed. |

### `calendar_sources` — Calendar sources

The iCal URL of an external calendar (typically Airbnb) to import.

| Column | Type | Notes |
|---|---|---|
| `property_id` | integer | FK. |
| `name` | string | `Airbnb`. |
| `ical_url` | string | Required. URL of the `.ics`. |
| `active` | boolean | `true`. |
| `last_synced_at` | datetime | Last import. |
| `last_status` | string | `ok` or `error: …`. Feeds the dashboard alerts. |

Scope `stale`: active and not synced for more than 2 hours.

### `external_events` — Imported events

Third-party bookings pulled from an iCal source. They occupy the market just like a
booking.

| Column | Type | Notes |
|---|---|---|
| `calendar_source_id` | integer | FK. |
| `uid` | string | Required. Unique per source (upsert by UID). |
| `starts_on` / `ends_on` | date | Required. Half-open. |
| `summary` | string | |
| `raw_payload` | text | The original iCal VEVENT. |

Unique index `(calendar_source_id, uid)`.

### `photos` — Photos

| Column | Type | Notes |
|---|---|---|
| `property_id` | integer | FK. |
| `caption` | string | |
| `position` | integer | 0. Gallery order. |

The image itself is an **Active Storage** attachment (`has_one_attached :image`), not
a column.

### `guide_entries` — Local guide (attractions and events)

Multilingual editorial content to promote the area and cross-link with properties.

| Column | Type | Notes |
|---|---|---|
| `kind` | string | `attraction` (default) or `event`. |
| `category_id` | integer | Optional FK. |
| `slug` | string | Unique. Auto-generated from `title_es`. |
| `title_*` / `summary_*` / `description_*` / `schedule_note_*` | string/text | `_es` / `_en` / `_pt`. `title_es` required. |
| `published` / `featured` | boolean | `false`. |
| `area` / `address` | string | |
| `latitude` / `longitude` | decimal(10,6) | Map. |
| `external_url` | string | |
| `starts_at` / `ends_at` | datetime | `starts_at` required if `kind = event`. |
| `recurring` | boolean | `false`. |
| `position` | integer | 0. |

Cover image via Active Storage (`has_one_attached :cover_image`).

### `categories` — Guide categories

| Column | Type | Notes |
|---|---|---|
| `slug` | string | Unique. Auto-generated from `name_es`. |
| `name_*` | string | `_es` / `_en` / `_pt`. `name_es` required. |
| `icon` | string | |
| `position` | integer | 0. |

### `property_recommendations` — Recommendations (N:M)

Joins `GuideEntry` with `Property` for curated cross-promotion. Unique
`(guide_entry_id, property_id)`, with `position` for ordering.

### `posts` — Blog articles

Multilingual SEO content about Encarnación. Slug and per-locale text columns mirror
`guide_entries`; the article body is Action Text (see infrastructure tables), not a
column.

| Column | Type | Notes |
|---|---|---|
| `category_id` | integer | Optional FK. |
| `slug` | string | Unique. Auto-generated from `title_es`. URL param. |
| `title_*` / `excerpt_*` / `meta_description_*` | string | `_es` / `_en` / `_pt`. `title_es` required. |
| `published` / `featured` | boolean | `false`. Only `published` posts are public. |
| `published_at` | datetime | Set when first published; drives ordering and JSON-LD `datePublished`. |
| `position` | integer | 0. |

Unique index `slug`; composite index `(published, published_at)`. Cover image via
Active Storage (`has_one_attached :cover_image`). The body is three Action Text records
(`body_es` / `body_en` / `body_pt`); `Post#body` returns the current locale's, falling
back to Spanish.

### `users` — Admins

| Column | Type | Notes |
|---|---|---|
| `email` | string | Unique, required. |
| `name` | string | Required. |
| `password_digest` | string | `has_secure_password` (bcrypt). |

### Infrastructure tables

- `active_storage_attachments` / `active_storage_blobs` / `active_storage_variant_records`
  — attachments (property photos, guide and blog cover images).
- `action_text_rich_texts` — rich-text bodies for blog posts (`Post#body_es` /
  `body_en` / `body_pt`), polymorphic on the record + a `name` per locale.
- Separate SQLite databases in production for Solid **Queue** (jobs), **Cache**, and
  **Cable** (see [config/database.yml](../config/database.yml)).
