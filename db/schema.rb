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

ActiveRecord::Schema[8.1].define(version: 2026_12_30_160000) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"

  create_table "addresses", force: :cascade do |t|
    t.string "city"
    t.string "country_code", default: "UK", null: false
    t.float "latitude"
    t.float "longitude"
    t.bigint "neighbourhood_id"
    t.string "postcode", null: false
    t.string "street_address", null: false
    t.string "street_address2"
    t.string "street_address3"
    t.index ["neighbourhood_id"], name: "index_addresses_on_neighbourhood_id"
  end

  create_table "article_partners", force: :cascade do |t|
    t.bigint "article_id", null: false
    t.datetime "created_at", null: false
    t.bigint "partner_id", null: false
    t.datetime "updated_at", null: false
    t.index ["article_id", "partner_id"], name: "index_article_partners_on_article_id_and_partner_id", unique: true
    t.index ["partner_id"], name: "index_article_partners_on_partner_id"
  end

  create_table "article_tags", force: :cascade do |t|
    t.bigint "article_id", null: false
    t.datetime "created_at", null: false
    t.bigint "tag_id", null: false
    t.datetime "updated_at", null: false
    t.index ["article_id", "tag_id"], name: "index_article_tags_article_id_tag_id", unique: true
    t.index ["tag_id"], name: "index_article_tags_on_tag_id"
  end

  create_table "articles", force: :cascade do |t|
    t.string "article_image"
    t.bigint "author_id", null: false
    t.text "body", null: false
    t.string "body_html"
    t.datetime "created_at", null: false
    t.string "image_credit"
    t.boolean "is_draft", default: true, null: false
    t.date "published_at"
    t.text "pull_quote"
    t.string "slug"
    t.text "title", null: false
    t.datetime "updated_at", null: false
    t.index ["author_id"], name: "index_articles_on_author_id"
    t.index ["slug"], name: "index_articles_on_slug", unique: true
  end

  create_table "calendars", force: :cascade do |t|
    t.string "api_token"
    t.string "calendar_state", default: "idle"
    t.datetime "checksum_updated_at"
    t.datetime "created_at", precision: nil, null: false
    t.text "critical_error"
    t.datetime "feed_empty_since"
    t.bigint "import_job_id"
    t.datetime "import_started_at"
    t.string "importer_mode", default: "auto"
    t.string "importer_used"
    t.string "last_checksum"
    t.datetime "last_import_at", precision: nil
    t.string "name", null: false
    t.integer "notice_count"
    t.jsonb "notices"
    t.bigint "organiser_id", null: false
    t.bigint "place_id"
    t.string "public_contact_email"
    t.string "public_contact_name"
    t.string "public_contact_phone"
    t.string "source", null: false
    t.string "strategy"
    t.datetime "updated_at", precision: nil, null: false
    t.text "default_description"
    t.index ["calendar_state"], name: "index_calendars_on_calendar_state"
    t.index ["organiser_id"], name: "index_calendars_on_organiser_id"
    t.index ["place_id"], name: "index_calendars_on_place_id"
    t.index ["source"], name: "index_calendars_source", unique: true
  end

  create_table "change_log_entries", force: :cascade do |t|
    t.string "item_type", null: false
    t.bigint "item_id", null: false
    t.string "event", null: false
    t.bigint "whodunnit"
    t.boolean "names_removed", default: false, null: false
    t.string "request_id"
    t.jsonb "object_changes", default: {}, null: false
    t.datetime "created_at", null: false
    t.index ["created_at"], name: "index_change_log_entries_on_created_at"
    t.index ["item_type", "item_id", "created_at"], name: "index_change_log_entries_on_item"
  end

  create_table "delayed_jobs", force: :cascade do |t|
    t.integer "attempts", default: 0, null: false
    t.datetime "created_at", precision: nil
    t.datetime "failed_at", precision: nil
    t.text "handler", null: false
    t.text "last_error"
    t.datetime "locked_at", precision: nil
    t.string "locked_by"
    t.integer "priority", default: 0, null: false
    t.string "queue"
    t.datetime "run_at", precision: nil
    t.datetime "updated_at", precision: nil
    t.index ["priority", "run_at"], name: "delayed_jobs_priority"
  end

  create_table "email_subscription_events", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.string "list_key", null: false
    t.boolean "old_subscribed"
    t.boolean "new_subscribed", null: false
    t.string "source", null: false
    t.bigint "actor_id"
    t.datetime "created_at", null: false
    t.index ["actor_id"], name: "index_email_subscription_events_on_actor_id"
    t.index ["user_id"], name: "index_email_subscription_events_on_user_id"
  end

  create_table "email_subscriptions", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.string "list_key", null: false
    t.boolean "subscribed", null: false
    t.string "source", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id", "list_key"], name: "index_email_subscriptions_on_user_id_and_list_key", unique: true
  end

  create_table "events", force: :cascade do |t|
    t.bigint "address_id"
    t.bigint "calendar_id"
    t.datetime "created_at", precision: nil, null: false
    t.text "description"
    t.string "description_html"
    t.datetime "dtend", precision: nil
    t.datetime "dtstart", precision: nil, null: false
    t.text "footer"
    t.string "image"
    t.string "image_source_url"
    t.boolean "is_active", default: true, null: false
    t.bigint "online_address_id"
    t.bigint "organiser_id", null: false
    t.bigint "place_id"
    t.string "publisher_url"
    t.text "raw_location_from_source"
    t.jsonb "rrule"
    t.text "summary", null: false
    t.string "summary_html"
    t.string "uid"
    t.datetime "updated_at", precision: nil, null: false
    t.jsonb "source_categories"
    t.string "source_organiser"
    t.string "status", default: "scheduled", null: false
    t.string "ticket_url"
    t.decimal "price_from", precision: 10, scale: 2
    t.string "price_currency"
    t.boolean "sold_out"
    t.index ["address_id"], name: "index_events_address_id"
    t.index ["calendar_id", "dtstart"], name: "index_events_calendar_id_dtstart"
    t.index ["calendar_id", "uid", "dtstart", "dtend"], name: "index_events_unique_per_calendar", unique: true, nulls_not_distinct: true
    t.index ["dtstart"], name: "index_events_dtstart"
    t.index ["online_address_id"], name: "index_events_on_online_address_id"
    t.index ["organiser_id", "dtstart"], name: "index_events_on_organiser_id_and_dtstart"
    t.index ["place_id"], name: "index_events_on_place_id"
    t.index ["uid"], name: "index_events_uid"
    t.check_constraint "price_from >= 0::numeric", name: "events_price_from_not_negative"
  end

  create_table "import_run_events", force: :cascade do |t|
    t.bigint "import_run_id", null: false
    t.string "uid", null: false
    t.string "title"
    t.text "location"
    t.string "location_result", null: false
    t.text "reason"
    t.integer "occurrences", default: 0, null: false
    t.index ["import_run_id"], name: "index_import_run_events_on_import_run_id"
  end

  create_table "import_runs", force: :cascade do |t|
    t.bigint "calendar_id", null: false
    t.datetime "started_at", null: false
    t.datetime "finished_at"
    t.string "outcome"
    t.string "importer"
    t.text "error"
    t.jsonb "notices", default: [], null: false
    t.integer "events_added", default: 0, null: false
    t.integer "events_changed", default: 0, null: false
    t.integer "events_removed", default: 0, null: false
    t.integer "events_skipped", default: 0, null: false
    t.index ["calendar_id", "started_at"], name: "index_import_runs_on_calendar_id_and_started_at"
  end

  create_table "neighbourhoods", force: :cascade do |t|
    t.string "ancestry"
    t.integer "level"
    t.string "name"
    t.string "name_abbr"
    t.string "parent_name"
    t.integer "partners_count", default: 0, null: false
    t.datetime "release_date", precision: nil
    t.string "unit", default: "ward"
    t.string "unit_code_key", default: "WD19CD"
    t.string "unit_code_value"
    t.string "unit_name"
    t.index ["ancestry"], name: "index_neighbourhoods_on_ancestry"
    t.index ["level"], name: "index_neighbourhoods_on_level"
    t.index ["partners_count"], name: "index_neighbourhoods_on_partners_count"
  end

  create_table "neighbourhoods_users", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "neighbourhood_id", null: false
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.index ["neighbourhood_id", "user_id"], name: "index_neighbourhoods_users_neighbourhood_id_user_id", unique: true
    t.index ["user_id"], name: "index_neighbourhoods_users_on_user_id"
  end

  create_table "online_addresses", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "link_type"
    t.datetime "updated_at", null: false
    t.string "url"
  end

  create_table "partner_consents", force: :cascade do |t|
    t.bigint "partner_id", null: false
    t.string "basis", null: false
    t.bigint "recorded_by_id"
    t.datetime "created_at", null: false
    t.index ["partner_id"], name: "index_partner_consents_on_partner_id"
    t.index ["recorded_by_id"], name: "index_partner_consents_on_recorded_by_id"
  end

  create_table "partner_tags", force: :cascade do |t|
    t.bigint "partner_id", null: false
    t.bigint "tag_id", null: false
    t.index ["partner_id", "tag_id"], name: "index_partner_tags_partner_id_tag_id", unique: true
    t.index ["tag_id", "partner_id"], name: "index_partner_tags_on_tag_id_and_partner_id"
  end

  create_table "partners", force: :cascade do |t|
    t.text "accessibility_info"
    t.string "accessibility_info_html"
    t.bigint "address_id"
    t.string "admin_email"
    t.string "admin_name"
    t.text "booking_info"
    t.string "calendar_email"
    t.string "calendar_name"
    t.string "calendar_phone"
    t.boolean "can_be_assigned_events", default: true, null: false
    t.datetime "created_at", precision: nil, null: false
    t.text "description"
    t.string "description_html"
    t.string "facebook_link"
    t.boolean "hidden", default: false, null: false
    t.integer "hidden_blame_id"
    t.text "hidden_reason"
    t.string "hidden_reason_html"
    t.string "image"
    t.string "instagram_handle"
    t.boolean "is_a_place", default: false, null: false
    t.string "name", null: false
    t.jsonb "opening_times"
    t.bigint "parent_id"
    t.string "partner_email"
    t.string "partner_name"
    t.string "partner_phone"
    t.string "public_email"
    t.string "public_name"
    t.string "public_phone"
    t.string "slug"
    t.string "summary"
    t.string "summary_html"
    t.string "twitter_handle"
    t.datetime "updated_at", precision: nil, null: false
    t.string "url"
    t.jsonb "social_links", default: [], null: false
    t.datetime "info_confirmed_at"
    t.string "info_confirmed_source"
    t.bigint "info_confirmed_by_id"
    t.datetime "verification_invite_sent_at"
    t.string "verification_invite_email"
    t.datetime "verified_at"
    t.index "lower((name)::text)", name: "index_partners_lower_name_", unique: true
    t.index ["address_id"], name: "index_partners_on_address_id"
    t.index ["hidden"], name: "index_partners_hidden"
    t.index ["info_confirmed_by_id"], name: "index_partners_on_info_confirmed_by_id"
    t.index ["parent_id"], name: "index_partners_on_parent_id"
    t.index ["slug"], name: "index_partners_on_slug", unique: true
  end

  create_table "partners_users", id: :serial, force: :cascade do |t|
    t.integer "partner_id"
    t.integer "user_id"
    t.index ["partner_id", "user_id"], name: "index_partners_users_partner_id_user_id", unique: true
    t.index ["user_id", "partner_id"], name: "index_partners_users_user_id_partner_id"
  end

  create_table "partnership_broadcasts", force: :cascade do |t|
    t.bigint "partnership_id", null: false
    t.bigint "sender_id"
    t.string "subject", null: false
    t.text "body", null: false
    t.integer "recipient_count", default: 0, null: false
    t.integer "excluded_count", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["partnership_id"], name: "index_partnership_broadcasts_on_partnership_id"
    t.index ["sender_id"], name: "index_partnership_broadcasts_on_sender_id"
  end

  create_table "service_areas", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "neighbourhood_id", null: false
    t.bigint "partner_id", null: false
    t.datetime "updated_at", null: false
    t.index ["neighbourhood_id", "partner_id"], name: "index_service_areas_on_neighbourhood_id_and_partner_id", unique: true
    t.index ["partner_id"], name: "index_service_areas_on_partner_id"
  end

  create_table "sites", force: :cascade do |t|
    t.string "badge_zoom_level"
    t.string "contact_email"
    t.datetime "created_at", precision: nil, null: false
    t.text "description"
    t.string "description_html"
    t.string "domain"
    t.integer "events_count", default: 0, null: false
    t.string "footer_logo"
    t.string "hero_alttext"
    t.string "hero_image"
    t.string "hero_image_credit"
    t.string "hero_text"
    t.boolean "is_published", default: false, null: false
    t.string "logo"
    t.string "name", null: false
    t.integer "partners_count", default: 0, null: false
    t.string "place_name"
    t.bigint "site_admin_id"
    t.string "slug", null: false
    t.string "tagline"
    t.string "theme", default: "pink"
    t.datetime "updated_at", precision: nil, null: false
    t.string "url"
    t.index ["domain"], name: "index_sites_on_domain", unique: true, where: "(domain IS NOT NULL)"
    t.index ["events_count"], name: "index_sites_on_events_count"
    t.index ["is_published"], name: "index_sites_is_published"
    t.index ["partners_count"], name: "index_sites_on_partners_count"
    t.index ["slug"], name: "index_sites_slug", unique: true
    t.index ["url"], name: "index_sites_url"
  end

  create_table "sites_neighbourhoods", force: :cascade do |t|
    t.datetime "created_at", precision: nil, null: false
    t.bigint "neighbourhood_id", null: false
    t.string "relation_type"
    t.bigint "site_id", null: false
    t.datetime "updated_at", precision: nil, null: false
    t.index ["neighbourhood_id", "site_id"], name: "index_sites_neighbourhoods_neighbourhood_id_site_id", unique: true
    t.index ["site_id"], name: "index_sites_neighbourhoods_site_id"
  end

  create_table "sites_supporters", id: false, force: :cascade do |t|
    t.bigint "site_id", null: false
    t.bigint "supporter_id", null: false
    t.index ["site_id", "supporter_id"], name: "index_sites_supporters_site_id_supporter_id", unique: true
    t.index ["supporter_id", "site_id"], name: "index_sites_supporters_on_supporter_id_and_site_id"
  end

  create_table "sites_tags", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "site_id", null: false
    t.bigint "tag_id", null: false
    t.datetime "updated_at", null: false
    t.index ["site_id", "tag_id"], name: "index_sites_tags_on_site_id_and_tag_id", unique: true
    t.index ["tag_id"], name: "index_sites_tags_on_tag_id"
  end

  create_table "solid_cache_entries", force: :cascade do |t|
    t.integer "byte_size", null: false
    t.datetime "created_at", null: false
    t.binary "key", null: false
    t.bigint "key_hash", null: false
    t.binary "value", null: false
    t.index ["byte_size"], name: "index_solid_cache_entries_on_byte_size"
    t.index ["key_hash", "byte_size"], name: "index_solid_cache_entries_on_key_hash_and_byte_size"
    t.index ["key_hash"], name: "index_solid_cache_entries_on_key_hash", unique: true
  end

  create_table "solid_queue_batch_executions", force: :cascade do |t|
    t.bigint "job_id", null: false
    t.bigint "batch_id", null: false
    t.datetime "created_at", null: false
    t.index ["batch_id"], name: "index_solid_queue_batch_executions_on_batch_id"
    t.index ["job_id"], name: "index_solid_queue_batch_executions_on_job_id", unique: true
  end

  create_table "solid_queue_batches", force: :cascade do |t|
    t.string "active_job_batch_id"
    t.string "description"
    t.text "on_finish"
    t.text "on_success"
    t.text "on_failure"
    t.text "metadata"
    t.integer "total_jobs", default: 0, null: false
    t.integer "completed_jobs", default: 0, null: false
    t.integer "failed_jobs", default: 0, null: false
    t.datetime "enqueued_at"
    t.datetime "finished_at"
    t.datetime "failed_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["active_job_batch_id"], name: "index_solid_queue_batches_on_active_job_batch_id", unique: true
    t.index ["finished_at"], name: "index_solid_queue_batches_on_finished_at"
  end

  create_table "solid_queue_blocked_executions", force: :cascade do |t|
    t.bigint "job_id", null: false
    t.string "queue_name", null: false
    t.integer "priority", default: 0, null: false
    t.string "concurrency_key", null: false
    t.datetime "expires_at", null: false
    t.datetime "created_at", null: false
    t.index ["concurrency_key", "priority", "job_id"], name: "index_solid_queue_blocked_executions_for_release"
    t.index ["expires_at", "concurrency_key"], name: "index_solid_queue_blocked_executions_for_maintenance"
    t.index ["job_id"], name: "index_solid_queue_blocked_executions_on_job_id", unique: true
  end

  create_table "solid_queue_claimed_executions", force: :cascade do |t|
    t.bigint "job_id", null: false
    t.bigint "process_id"
    t.datetime "created_at", null: false
    t.index ["job_id"], name: "index_solid_queue_claimed_executions_on_job_id", unique: true
    t.index ["process_id", "job_id"], name: "index_solid_queue_claimed_executions_on_process_id_and_job_id"
  end

  create_table "solid_queue_failed_executions", force: :cascade do |t|
    t.bigint "job_id", null: false
    t.text "error"
    t.datetime "created_at", null: false
    t.index ["job_id"], name: "index_solid_queue_failed_executions_on_job_id", unique: true
  end

  create_table "solid_queue_jobs", force: :cascade do |t|
    t.string "queue_name", null: false
    t.string "class_name", null: false
    t.text "arguments"
    t.integer "priority", default: 0, null: false
    t.string "active_job_id"
    t.datetime "scheduled_at"
    t.datetime "finished_at"
    t.string "concurrency_key"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "batch_id"
    t.index ["active_job_id"], name: "index_solid_queue_jobs_on_active_job_id"
    t.index ["batch_id"], name: "index_solid_queue_jobs_on_batch_id"
    t.index ["class_name"], name: "index_solid_queue_jobs_on_class_name"
    t.index ["finished_at"], name: "index_solid_queue_jobs_on_finished_at"
    t.index ["queue_name", "finished_at"], name: "index_solid_queue_jobs_for_filtering"
    t.index ["scheduled_at", "finished_at"], name: "index_solid_queue_jobs_for_alerting"
  end

  create_table "solid_queue_pauses", force: :cascade do |t|
    t.string "queue_name", null: false
    t.datetime "created_at", null: false
    t.index ["queue_name"], name: "index_solid_queue_pauses_on_queue_name", unique: true
  end

  create_table "solid_queue_processes", force: :cascade do |t|
    t.string "kind", null: false
    t.datetime "last_heartbeat_at", null: false
    t.bigint "supervisor_id"
    t.integer "pid", null: false
    t.string "hostname"
    t.text "metadata"
    t.datetime "created_at", null: false
    t.string "name", null: false
    t.index ["last_heartbeat_at"], name: "index_solid_queue_processes_on_last_heartbeat_at"
    t.index ["name", "supervisor_id"], name: "index_solid_queue_processes_on_name_and_supervisor_id", unique: true
    t.index ["supervisor_id"], name: "index_solid_queue_processes_on_supervisor_id"
  end

  create_table "solid_queue_ready_executions", force: :cascade do |t|
    t.bigint "job_id", null: false
    t.string "queue_name", null: false
    t.integer "priority", default: 0, null: false
    t.datetime "created_at", null: false
    t.index ["job_id"], name: "index_solid_queue_ready_executions_on_job_id", unique: true
    t.index ["priority", "job_id"], name: "index_solid_queue_poll_all"
    t.index ["queue_name", "priority", "job_id"], name: "index_solid_queue_poll_by_queue"
  end

  create_table "solid_queue_recurring_executions", force: :cascade do |t|
    t.bigint "job_id", null: false
    t.string "task_key", null: false
    t.datetime "run_at", null: false
    t.datetime "created_at", null: false
    t.index ["job_id"], name: "index_solid_queue_recurring_executions_on_job_id", unique: true
    t.index ["task_key", "run_at"], name: "index_solid_queue_recurring_executions_on_task_key_and_run_at", unique: true
  end

  create_table "solid_queue_recurring_tasks", force: :cascade do |t|
    t.string "key", null: false
    t.string "schedule", null: false
    t.string "command", limit: 2048
    t.string "class_name"
    t.text "arguments"
    t.string "queue_name"
    t.integer "priority", default: 0
    t.boolean "static", default: true, null: false
    t.text "description"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["key"], name: "index_solid_queue_recurring_tasks_on_key", unique: true
    t.index ["static"], name: "index_solid_queue_recurring_tasks_on_static"
  end

  create_table "solid_queue_scheduled_executions", force: :cascade do |t|
    t.bigint "job_id", null: false
    t.string "queue_name", null: false
    t.integer "priority", default: 0, null: false
    t.datetime "scheduled_at", null: false
    t.datetime "created_at", null: false
    t.index ["job_id"], name: "index_solid_queue_scheduled_executions_on_job_id", unique: true
    t.index ["scheduled_at", "priority", "job_id"], name: "index_solid_queue_dispatch_all"
  end

  create_table "solid_queue_semaphores", force: :cascade do |t|
    t.string "key", null: false
    t.integer "value", default: 1, null: false
    t.datetime "expires_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["expires_at"], name: "index_solid_queue_semaphores_on_expires_at"
    t.index ["key", "value"], name: "index_solid_queue_semaphores_on_key_and_value"
    t.index ["key"], name: "index_solid_queue_semaphores_on_key", unique: true
  end

  create_table "supporters", force: :cascade do |t|
    t.datetime "created_at", precision: nil, null: false
    t.string "description"
    t.boolean "is_global", default: false, null: false
    t.string "logo"
    t.string "name", null: false
    t.datetime "updated_at", precision: nil, null: false
    t.string "url"
    t.integer "weight"
  end

  create_table "tags", force: :cascade do |t|
    t.datetime "created_at", precision: nil, null: false
    t.text "description"
    t.string "name", null: false
    t.string "slug", null: false
    t.boolean "system_tag", default: false, null: false
    t.string "type", null: false
    t.datetime "updated_at", precision: nil, null: false
    t.index ["name", "type"], name: "index_tags_name_type", unique: true
    t.index ["slug", "type"], name: "index_tags_slug_type", unique: true
  end

  create_table "tags_users", force: :cascade do |t|
    t.bigint "tag_id", null: false
    t.bigint "user_id", null: false
    t.index ["tag_id", "user_id"], name: "index_tags_users_tag_id_user_id", unique: true
    t.index ["user_id", "tag_id"], name: "index_tags_users_on_user_id_and_tag_id"
  end

  create_table "users", force: :cascade do |t|
    t.string "access_token"
    t.string "access_token_expires_at"
    t.string "avatar"
    t.datetime "created_at", precision: nil, null: false
    t.datetime "current_sign_in_at", precision: nil
    t.inet "current_sign_in_ip"
    t.string "email", default: "", null: false
    t.string "encrypted_password", default: ""
    t.string "first_name"
    t.datetime "invitation_accepted_at", precision: nil
    t.datetime "invitation_created_at", precision: nil
    t.integer "invitation_limit"
    t.datetime "invitation_sent_at", precision: nil
    t.string "invitation_token"
    t.integer "invited_by_id"
    t.string "invited_by_type"
    t.string "last_name"
    t.datetime "last_sign_in_at", precision: nil
    t.inet "last_sign_in_ip"
    t.string "phone"
    t.datetime "remember_created_at", precision: nil
    t.datetime "reset_password_sent_at", precision: nil
    t.string "reset_password_token"
    t.string "role", null: false
    t.integer "sign_in_count", default: 0, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.datetime "partner_digest_last_sent_at"
    t.index ["email"], name: "index_users_on_email", unique: true
    t.index ["invitation_token"], name: "index_users_on_invitation_token", unique: true
    t.index ["reset_password_token"], name: "index_users_on_reset_password_token", unique: true
  end

  create_table "versions", force: :cascade do |t|
    t.datetime "created_at", precision: nil
    t.string "event", null: false
    t.bigint "item_id", null: false
    t.string "item_type", null: false
    t.jsonb "object"
    t.jsonb "object_changes"
    t.string "whodunnit"
    t.index ["item_type", "item_id"], name: "index_versions_on_item_type_and_item_id"
  end

  add_foreign_key "addresses", "neighbourhoods"
  add_foreign_key "article_partners", "articles"
  add_foreign_key "article_partners", "partners"
  add_foreign_key "article_tags", "articles"
  add_foreign_key "article_tags", "tags"
  add_foreign_key "articles", "users", column: "author_id"
  add_foreign_key "calendars", "partners", column: "organiser_id"
  add_foreign_key "calendars", "partners", column: "place_id"
  add_foreign_key "email_subscription_events", "users"
  add_foreign_key "email_subscription_events", "users", column: "actor_id"
  add_foreign_key "email_subscriptions", "users"
  add_foreign_key "events", "addresses"
  add_foreign_key "events", "calendars"
  add_foreign_key "events", "online_addresses"
  add_foreign_key "events", "partners", column: "organiser_id"
  add_foreign_key "events", "partners", column: "place_id"
  add_foreign_key "import_run_events", "import_runs", on_delete: :cascade
  add_foreign_key "import_runs", "calendars", on_delete: :cascade
  add_foreign_key "neighbourhoods_users", "neighbourhoods"
  add_foreign_key "neighbourhoods_users", "users"
  add_foreign_key "partner_consents", "partners"
  add_foreign_key "partner_consents", "users", column: "recorded_by_id"
  add_foreign_key "partner_tags", "partners"
  add_foreign_key "partner_tags", "tags"
  add_foreign_key "partners", "addresses"
  add_foreign_key "partners", "partners", column: "parent_id"
  add_foreign_key "partners", "users", column: "info_confirmed_by_id"
  add_foreign_key "partners_users", "partners"
  add_foreign_key "partners_users", "users"
  add_foreign_key "partnership_broadcasts", "tags", column: "partnership_id"
  add_foreign_key "partnership_broadcasts", "users", column: "sender_id"
  add_foreign_key "service_areas", "neighbourhoods"
  add_foreign_key "service_areas", "partners"
  add_foreign_key "sites", "users", column: "site_admin_id"
  add_foreign_key "sites_neighbourhoods", "neighbourhoods"
  add_foreign_key "sites_neighbourhoods", "sites"
  add_foreign_key "sites_supporters", "sites"
  add_foreign_key "sites_supporters", "supporters"
  add_foreign_key "sites_tags", "sites"
  add_foreign_key "sites_tags", "tags"
  add_foreign_key "solid_queue_batch_executions", "solid_queue_batches", column: "batch_id", on_delete: :cascade
  add_foreign_key "solid_queue_batch_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_blocked_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_claimed_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_failed_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_ready_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_recurring_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_scheduled_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "tags_users", "tags"
  add_foreign_key "tags_users", "users"
end
