# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.1].define(version: 2026_12_29_000009) do
  create_table "action_text_rich_texts", force: :cascade do |t|
    t.text "body"
    t.datetime "created_at", null: false
    t.string "name", null: false
    t.bigint "record_id", null: false
    t.string "record_type", null: false
    t.datetime "updated_at", null: false
    t.index ["record_type", "record_id", "name"], name: "index_action_text_rich_texts_uniqueness", unique: true
  end

  create_table "active_storage_attachments", force: :cascade do |t|
    t.bigint "blob_id", null: false
    t.datetime "created_at", null: false
    t.string "name", null: false
    t.bigint "record_id", null: false
    t.string "record_type", null: false
    t.index ["blob_id"], name: "index_active_storage_attachments_on_blob_id"
    t.index ["record_type", "record_id", "name", "blob_id"], name: "index_active_storage_attachments_uniqueness", unique: true
  end

  create_table "active_storage_blobs", force: :cascade do |t|
    t.bigint "byte_size", null: false
    t.string "checksum"
    t.string "content_type"
    t.datetime "created_at", null: false
    t.string "filename", null: false
    t.string "key", null: false
    t.text "metadata"
    t.string "service_name", null: false
    t.index ["key"], name: "index_active_storage_blobs_on_key", unique: true
  end

  create_table "active_storage_variant_records", force: :cascade do |t|
    t.bigint "blob_id", null: false
    t.string "variation_digest", null: false
    t.index ["blob_id", "variation_digest"], name: "index_active_storage_variant_records_uniqueness", unique: true
  end

  create_table "airbnb_guest_names", force: :cascade do |t|
    t.string "code", null: false
    t.string "name", null: false
    t.string "source", null: false
    t.datetime "confirmed_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["code"], name: "index_airbnb_guest_names_on_code", unique: true
  end

  create_table "airbnb_income_events", force: :cascade do |t|
    t.integer "gmail_connection_id", null: false
    t.string "message_id", null: false
    t.string "kind", null: false
    t.datetime "received_at", null: false
    t.json "details", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["gmail_connection_id"], name: "index_airbnb_income_events_on_gmail_connection_id"
    t.index ["message_id"], name: "index_airbnb_income_events_on_message_id", unique: true
  end

  create_table "airbnb_ledgers", force: :cascade do |t|
    t.date "starts_on", null: false
    t.date "ends_on", null: false
    t.json "payments", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["starts_on", "ends_on"], name: "index_airbnb_ledgers_on_starts_on_and_ends_on", unique: true
  end

  create_table "airbnb_reservations", force: :cascade do |t|
    t.string "arrival_time"
    t.datetime "cancelled_at"
    t.datetime "changed_at"
    t.string "code", null: false
    t.datetime "confirmed_at"
    t.datetime "created_at", null: false
    t.string "departure_time"
    t.date "ends_on"
    t.string "first_name"
    t.string "listing_id"
    t.date "starts_on"
    t.datetime "updated_at", null: false
    t.index ["code"], name: "index_airbnb_reservations_on_code", unique: true
    t.index ["listing_id", "starts_on", "ends_on"], name: "idx_on_listing_id_starts_on_ends_on_21fa11f768"
  end

  create_table "airbnb_statements", force: :cascade do |t|
    t.date "starts_on", null: false
    t.date "ends_on", null: false
    t.date "issued_on", null: false
    t.json "summary", null: false
    t.json "listings", null: false
    t.json "months", null: false
    t.json "types", null: false
    t.json "methods_breakdown", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["starts_on", "ends_on", "issued_on"], name: "index_airbnb_statements_on_starts_on_and_ends_on_and_issued_on", unique: true
  end

  create_table "amenities", force: :cascade do |t|
    t.string "category"
    t.datetime "created_at", null: false
    t.string "icon"
    t.string "key", null: false
    t.integer "position", default: 0, null: false
    t.datetime "updated_at", null: false
    t.index ["key"], name: "index_amenities_on_key", unique: true
  end

  create_table "blocks", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.date "ends_on", null: false
    t.integer "property_id", null: false
    t.string "reason"
    t.date "starts_on", null: false
    t.datetime "updated_at", null: false
    t.index ["property_id", "starts_on", "ends_on"], name: "index_blocks_on_property_id_and_starts_on_and_ends_on"
    t.index ["property_id"], name: "index_blocks_on_property_id"
  end

  create_table "bookings", force: :cascade do |t|
    t.string "applied_discount_code"
    t.datetime "cancelled_at"
    t.date "check_in", null: false
    t.date "check_out", null: false
    t.integer "cleaning_fee_cents", default: 0, null: false
    t.string "code", null: false
    t.datetime "confirmed_at"
    t.datetime "created_at", null: false
    t.string "currency", default: "PYG", null: false
    t.integer "discount_cents", default: 0, null: false
    t.string "guest_email", null: false
    t.string "guest_name", null: false
    t.string "guest_phone"
    t.integer "guests_count", default: 1, null: false
    t.string "locale", default: "es", null: false
    t.text "notes"
    t.integer "property_id", null: false
    t.datetime "review_requested_at"
    t.string "source", default: "direct", null: false
    t.string "status", default: "pending", null: false
    t.integer "subtotal_cents", default: 0, null: false
    t.integer "total_cents", default: 0, null: false
    t.datetime "updated_at", null: false
    t.index ["applied_discount_code"], name: "index_bookings_on_applied_discount_code"
    t.index ["code"], name: "index_bookings_on_code", unique: true
    t.index ["property_id", "status", "check_in", "check_out"], name: "idx_on_property_id_status_check_in_check_out_e998aafd96"
    t.index ["property_id"], name: "index_bookings_on_property_id"
  end

  create_table "calendar_sources", force: :cascade do |t|
    t.boolean "active", default: true, null: false
    t.datetime "created_at", null: false
    t.string "ical_url", null: false
    t.string "last_status"
    t.datetime "last_synced_at"
    t.string "name", default: "Airbnb", null: false
    t.integer "property_id", null: false
    t.datetime "updated_at", null: false
    t.index ["property_id"], name: "index_calendar_sources_on_property_id"
  end

  create_table "campaigns", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.integer "recipients_count", default: 0, null: false
    t.datetime "sent_at"
    t.string "status", default: "draft", null: false
    t.string "subject", null: false
    t.datetime "updated_at", null: false
  end

  create_table "categories", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "icon"
    t.string "name_en"
    t.string "name_es"
    t.string "name_pt"
    t.integer "position", default: 0, null: false
    t.string "slug", null: false
    t.datetime "updated_at", null: false
    t.index ["slug"], name: "index_categories_on_slug", unique: true
  end

  create_table "external_events", force: :cascade do |t|
    t.integer "calendar_source_id", null: false
    t.datetime "created_at", null: false
    t.date "ends_on", null: false
    t.text "raw_payload"
    t.date "starts_on", null: false
    t.string "summary"
    t.string "uid", null: false
    t.datetime "updated_at", null: false
    t.index ["calendar_source_id", "starts_on", "ends_on"], name: "idx_on_calendar_source_id_starts_on_ends_on_cbd0cf827a"
    t.index ["calendar_source_id", "uid"], name: "index_external_events_on_calendar_source_id_and_uid", unique: true
    t.index ["calendar_source_id"], name: "index_external_events_on_calendar_source_id"
  end

  create_table "gmail_connections", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.text "encrypted_refresh_token", null: false
    t.datetime "failed_at"
    t.string "mailbox", default: "airbnb", null: false
    t.text "page_token"
    t.datetime "started_at"
    t.datetime "synced_at"
    t.integer "unrecognized", default: 0, null: false
    t.datetime "updated_at", null: false
    t.datetime "income_started_at"
    t.datetime "income_synced_at"
    t.datetime "income_failed_at"
    t.text "income_page_token"
    t.index ["mailbox"], name: "index_gmail_connections_on_mailbox", unique: true
  end

  create_table "guide_entries", force: :cascade do |t|
    t.string "address"
    t.string "area"
    t.integer "category_id"
    t.datetime "created_at", null: false
    t.text "description_en"
    t.text "description_es"
    t.text "description_pt"
    t.datetime "ends_at"
    t.string "external_url"
    t.boolean "featured", default: false, null: false
    t.string "image_credit"
    t.string "kind", default: "attraction", null: false
    t.decimal "latitude", precision: 10, scale: 6
    t.decimal "longitude", precision: 10, scale: 6
    t.integer "position", default: 0, null: false
    t.boolean "published", default: false, null: false
    t.boolean "recurring", default: false, null: false
    t.string "schedule_note_en"
    t.string "schedule_note_es"
    t.string "schedule_note_pt"
    t.string "slug", null: false
    t.datetime "starts_at"
    t.string "summary_en"
    t.string "summary_es"
    t.string "summary_pt"
    t.string "title_en"
    t.string "title_es"
    t.string "title_pt"
    t.datetime "updated_at", null: false
    t.string "source_url"
    t.index ["category_id"], name: "index_guide_entries_on_category_id"
    t.index ["kind", "featured"], name: "index_guide_entries_on_kind_and_featured"
    t.index ["kind", "published"], name: "index_guide_entries_on_kind_and_published"
    t.index ["slug"], name: "index_guide_entries_on_slug", unique: true
    t.index ["starts_at"], name: "index_guide_entries_on_starts_at"
  end

  create_table "harness_bots", force: :cascade do |t|
    t.integer "user_id", null: false
    t.string "name", null: false
    t.string "role", null: false
    t.text "instructions", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "built_in", default: false, null: false
    t.integer "credential_id"
    t.string "model_id"
    t.index ["credential_id"], name: "index_harness_bots_on_credential_id"
    t.index ["user_id", "role"], name: "one_builtin_per_role", unique: true, where: "built_in = 1"
    t.index ["user_id"], name: "index_harness_bots_on_user_id"
    t.check_constraint "(credential_id IS NULL) = (model_id IS NULL)", name: "bot_route"
  end

  create_table "harness_budgets", force: :cascade do |t|
    t.integer "user_id", null: false
    t.integer "limit_cents", default: 1000, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id"], name: "index_harness_budgets_on_user_id", unique: true
  end

  create_table "harness_conversations", force: :cascade do |t|
    t.integer "user_id", null: false
    t.string "title", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id"], name: "index_harness_conversations_on_user_id"
  end

  create_table "harness_credentials", force: :cascade do |t|
    t.string "provider", null: false
    t.string "name", null: false
    t.text "encrypted_api_key"
    t.datetime "revoked_at"
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["provider", "name"], name: "index_harness_credentials_on_provider_and_name", unique: true
    t.check_constraint "(revoked_at IS NULL) = (encrypted_api_key IS NOT NULL)", name: "active_credential_has_key"
  end

  create_table "harness_metric_sources", force: :cascade do |t|
    t.string "name", null: false
    t.string "property", null: false
    t.text "encrypted_secret", null: false
    t.datetime "failed_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["name"], name: "index_harness_metric_sources_on_name", unique: true
  end

  create_table "harness_proposals", force: :cascade do |t|
    t.integer "turn_id", null: false
    t.string "kind", null: false
    t.json "data", null: false
    t.integer "record_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.datetime "dismissed_at"
    t.index ["turn_id"], name: "index_harness_proposals_on_turn_id"
  end

  create_table "harness_routines", force: :cascade do |t|
    t.integer "user_id", null: false
    t.integer "bot_id", null: false
    t.string "name", null: false
    t.text "prompt", null: false
    t.json "days", default: [], null: false
    t.integer "hour", null: false
    t.datetime "next_run_at", null: false
    t.datetime "paused_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["bot_id"], name: "index_harness_routines_on_bot_id"
    t.index ["next_run_at"], name: "index_harness_routines_on_next_run_at"
    t.index ["user_id"], name: "index_harness_routines_on_user_id"
  end

  create_table "harness_turns", force: :cascade do |t|
    t.integer "conversation_id", null: false
    t.integer "user_id", null: false
    t.string "request_id", null: false
    t.string "bot_key", null: false
    t.string "bot_name", null: false
    t.string "role", null: false
    t.text "instructions"
    t.text "prompt", null: false
    t.json "reference", default: {}, null: false
    t.string "status", default: "queued", null: false
    t.integer "lock_version", default: 0, null: false
    t.text "answer"
    t.string "error_message"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "credential_id"
    t.string "model_id"
    t.integer "credential_version"
    t.integer "routine_id"
    t.integer "attempts", default: 1, null: false
    t.json "metrics"
    t.index ["conversation_id"], name: "index_harness_turns_on_conversation_id"
    t.index ["conversation_id"], name: "one_active_turn_per_conversation", unique: true, where: "status IN ('queued', 'running')"
    t.index ["credential_id"], name: "index_harness_turns_on_credential_id"
    t.index ["routine_id"], name: "index_harness_turns_on_routine_id"
    t.index ["user_id", "request_id"], name: "index_harness_turns_on_user_id_and_request_id", unique: true
    t.check_constraint "(credential_id IS NULL) = (model_id IS NULL) AND (credential_id IS NULL) = (credential_version IS NULL)", name: "turn_route"
  end

  create_table "harness_usages", force: :cascade do |t|
    t.integer "user_id", null: false
    t.integer "turn_id"
    t.string "model_id", null: false
    t.integer "input_tokens"
    t.integer "output_tokens"
    t.integer "searches", default: 0, null: false
    t.integer "cost_micros"
    t.datetime "created_at", null: false
    t.index ["turn_id"], name: "index_harness_usages_on_turn_id"
    t.index ["user_id", "created_at"], name: "index_harness_usages_on_user_id_and_created_at"
  end

  create_table "photos", force: :cascade do |t|
    t.string "caption"
    t.datetime "created_at", null: false
    t.integer "position", default: 0, null: false
    t.integer "property_id", null: false
    t.datetime "updated_at", null: false
    t.index ["property_id"], name: "index_photos_on_property_id"
  end

  create_table "posts", force: :cascade do |t|
    t.integer "category_id"
    t.datetime "created_at", null: false
    t.string "excerpt_en"
    t.string "excerpt_es"
    t.string "excerpt_pt"
    t.boolean "featured", default: false, null: false
    t.string "meta_description_en"
    t.string "meta_description_es"
    t.string "meta_description_pt"
    t.integer "position", default: 0, null: false
    t.boolean "published", default: false, null: false
    t.datetime "published_at"
    t.string "slug", null: false
    t.string "title_en"
    t.string "title_es"
    t.string "title_pt"
    t.datetime "updated_at", null: false
    t.index ["category_id"], name: "index_posts_on_category_id"
    t.index ["published", "published_at"], name: "index_posts_on_published_and_published_at"
    t.index ["slug"], name: "index_posts_on_slug", unique: true
  end

  create_table "properties", force: :cascade do |t|
    t.boolean "active", default: true, null: false
    t.string "address_area"
    t.string "airbnb_listing_url"
    t.string "airbnb_public_url"
    t.string "arrival_time", default: "14:00", null: false
    t.integer "base_price_cents", default: 0, null: false
    t.decimal "bathrooms", precision: 3, scale: 1, default: "1.0", null: false
    t.integer "bedrooms", default: 1, null: false
    t.integer "beds", default: 1, null: false
    t.string "calendar_token", null: false
    t.integer "capacity", default: 2, null: false
    t.integer "cleaning_fee_cents", default: 0, null: false
    t.datetime "created_at", null: false
    t.string "currency", default: "PYG", null: false
    t.string "departure_time", default: "10:00", null: false
    t.text "description"
    t.decimal "distance_center_km", precision: 5, scale: 1
    t.decimal "distance_costanera_km", precision: 5, scale: 1
    t.string "guide_token", null: false
    t.decimal "latitude", precision: 10, scale: 6
    t.decimal "longitude", precision: 10, scale: 6
    t.integer "min_nights", default: 2, null: false
    t.string "name", null: false
    t.string "property_type"
    t.decimal "rating_cache", precision: 3, scale: 2
    t.integer "reviews_count", default: 0, null: false
    t.string "slug", null: false
    t.datetime "updated_at", null: false
    t.integer "welcome_lead_minutes", default: 90, null: false
    t.string "welcome_locale", default: "es", null: false
    t.integer "welcome_photo_id"
    t.string "welcome_text"
    t.string "wifi_name"
    t.string "income_owner"
    t.string "cleaning_recipient", default: "Julio", null: false
    t.index ["calendar_token"], name: "index_properties_on_calendar_token", unique: true
    t.index ["guide_token"], name: "index_properties_on_guide_token", unique: true
    t.index ["slug"], name: "index_properties_on_slug", unique: true
  end

  create_table "property_amenities", force: :cascade do |t|
    t.integer "amenity_id", null: false
    t.datetime "created_at", null: false
    t.integer "property_id", null: false
    t.datetime "updated_at", null: false
    t.index ["amenity_id"], name: "index_property_amenities_on_amenity_id"
    t.index ["property_id", "amenity_id"], name: "index_property_amenities_on_property_id_and_amenity_id", unique: true
    t.index ["property_id"], name: "index_property_amenities_on_property_id"
  end

  create_table "property_recommendations", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.integer "guide_entry_id", null: false
    t.integer "position", default: 0, null: false
    t.integer "property_id", null: false
    t.datetime "updated_at", null: false
    t.index ["guide_entry_id", "property_id"], name: "idx_on_guide_entry_id_property_id_9e1aa032be", unique: true
    t.index ["guide_entry_id"], name: "index_property_recommendations_on_guide_entry_id"
    t.index ["property_id"], name: "index_property_recommendations_on_property_id"
  end

  create_table "reviews", force: :cascade do |t|
    t.datetime "approved_at"
    t.text "body"
    t.integer "booking_id"
    t.datetime "created_at", null: false
    t.integer "property_id", null: false
    t.integer "rating", null: false
    t.string "reviewer_location"
    t.string "reviewer_name", null: false
    t.date "stayed_on"
    t.datetime "updated_at", null: false
    t.index ["booking_id"], name: "index_reviews_on_booking_id", unique: true
    t.index ["property_id", "stayed_on"], name: "index_reviews_on_property_id_and_stayed_on"
    t.index ["property_id"], name: "index_reviews_on_property_id"
  end

  create_table "screens", force: :cascade do |t|
    t.string "corrected_name"
    t.datetime "correction_until"
    t.datetime "created_at", null: false
    t.string "label", limit: 60
    t.datetime "last_seen_at"
    t.string "pairing_code"
    t.integer "property_id"
    t.datetime "reload_requested_at"
    t.string "token_digest", null: false
    t.datetime "updated_at", null: false
    t.string "welcome_key"
    t.index ["pairing_code"], name: "index_screens_on_pairing_code", unique: true
    t.index ["property_id"], name: "index_screens_on_property_id"
    t.index ["token_digest"], name: "index_screens_on_token_digest", unique: true
  end

  create_table "seasonal_rates", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.date "ends_on", null: false
    t.integer "min_nights"
    t.string "name", null: false
    t.integer "price_per_night_cents", default: 0, null: false
    t.integer "property_id", null: false
    t.date "starts_on", null: false
    t.datetime "updated_at", null: false
    t.index ["property_id", "starts_on", "ends_on"], name: "index_seasonal_rates_on_property_id_and_starts_on_and_ends_on"
    t.index ["property_id"], name: "index_seasonal_rates_on_property_id"
  end

  create_table "settings", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "whatsapp_number"
  end

  create_table "stay_sections", force: :cascade do |t|
    t.text "body_en"
    t.text "body_es", null: false
    t.text "body_pt"
    t.datetime "created_at", null: false
    t.string "link_url"
    t.integer "position", default: 0, null: false
    t.integer "property_id", null: false
    t.boolean "published", default: true, null: false
    t.string "title_en"
    t.string "title_es", null: false
    t.string "title_pt"
    t.datetime "updated_at", null: false
    t.index ["property_id"], name: "index_stay_sections_on_property_id"
  end

  create_table "subscribers", force: :cascade do |t|
    t.string "confirmation_token"
    t.datetime "confirmed_at"
    t.datetime "created_at", null: false
    t.string "discount_code"
    t.datetime "discount_redeemed_at"
    t.string "email", null: false
    t.string "locale", default: "es", null: false
    t.string "source"
    t.string "status", default: "pending", null: false
    t.string "unsubscribe_token"
    t.datetime "unsubscribed_at"
    t.datetime "updated_at", null: false
    t.index ["confirmation_token"], name: "index_subscribers_on_confirmation_token", unique: true
    t.index ["discount_code"], name: "index_subscribers_on_discount_code", unique: true, where: "discount_code IS NOT NULL"
    t.index ["email"], name: "index_subscribers_on_email", unique: true
    t.index ["status"], name: "index_subscribers_on_status"
    t.index ["unsubscribe_token"], name: "index_subscribers_on_unsubscribe_token", unique: true
  end

  create_table "users", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "email", null: false
    t.string "name", null: false
    t.string "password_digest", null: false
    t.datetime "updated_at", null: false
    t.json "read_sync_notifications", default: [], null: false
    t.index ["email"], name: "index_users_on_email", unique: true
  end

  add_foreign_key "active_storage_attachments", "active_storage_blobs", column: "blob_id"
  add_foreign_key "active_storage_variant_records", "active_storage_blobs", column: "blob_id"
  add_foreign_key "airbnb_income_events", "gmail_connections", on_delete: :cascade
  add_foreign_key "blocks", "properties"
  add_foreign_key "bookings", "properties"
  add_foreign_key "calendar_sources", "properties"
  add_foreign_key "external_events", "calendar_sources"
  add_foreign_key "guide_entries", "categories"
  add_foreign_key "harness_bots", "harness_credentials", column: "credential_id"
  add_foreign_key "harness_bots", "users", on_delete: :cascade
  add_foreign_key "harness_budgets", "users", on_delete: :cascade
  add_foreign_key "harness_conversations", "users", on_delete: :cascade
  add_foreign_key "harness_proposals", "harness_turns", column: "turn_id", on_delete: :cascade
  add_foreign_key "harness_routines", "harness_bots", column: "bot_id", on_delete: :cascade
  add_foreign_key "harness_routines", "users", on_delete: :cascade
  add_foreign_key "harness_turns", "harness_conversations", column: "conversation_id", on_delete: :cascade
  add_foreign_key "harness_turns", "harness_credentials", column: "credential_id"
  add_foreign_key "harness_turns", "users", on_delete: :cascade
  add_foreign_key "harness_usages", "harness_turns", column: "turn_id", on_delete: :nullify
  add_foreign_key "harness_usages", "users", on_delete: :cascade
  add_foreign_key "photos", "properties"
  add_foreign_key "posts", "categories"
  add_foreign_key "property_amenities", "amenities"
  add_foreign_key "property_amenities", "properties"
  add_foreign_key "property_recommendations", "guide_entries"
  add_foreign_key "property_recommendations", "properties"
  add_foreign_key "reviews", "bookings"
  add_foreign_key "reviews", "properties"
  add_foreign_key "screens", "properties"
  add_foreign_key "seasonal_rates", "properties"
  add_foreign_key "stay_sections", "properties"
end
