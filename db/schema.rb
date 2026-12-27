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

ActiveRecord::Schema[8.1].define(version: 2026_12_26_200000) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"

  create_table "active_storage_attachments", force: :cascade do |t|
    t.string "name", null: false
    t.string "record_type", null: false
    t.bigint "record_id", null: false
    t.bigint "blob_id", null: false
    t.datetime "created_at", null: false
    t.index ["blob_id"], name: "index_active_storage_attachments_on_blob_id"
    t.index ["record_type", "record_id", "name", "blob_id"], name: "index_active_storage_attachments_uniqueness", unique: true
  end

  create_table "active_storage_blobs", force: :cascade do |t|
    t.string "key", null: false
    t.string "filename", null: false
    t.string "content_type"
    t.text "metadata"
    t.string "service_name", null: false
    t.bigint "byte_size", null: false
    t.string "checksum"
    t.datetime "created_at", null: false
    t.index ["key"], name: "index_active_storage_blobs_on_key", unique: true
  end

  create_table "active_storage_variant_records", force: :cascade do |t|
    t.bigint "blob_id", null: false
    t.string "variation_digest", null: false
    t.index ["blob_id", "variation_digest"], name: "index_active_storage_variant_records_uniqueness", unique: true
  end

  create_table "books", force: :cascade do |t|
    t.string "title", null: false
    t.string "author"
    t.integer "gutenberg_id"
    t.bigint "uploader_id", null: false
    t.datetime "chapters_approved_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "creation_token"
    t.boolean "public", default: false, null: false
    t.index ["gutenberg_id"], name: "index_books_on_gutenberg_id", unique: true, where: "(gutenberg_id IS NOT NULL)"
    t.index ["uploader_id", "creation_token"], name: "index_books_on_uploader_id_and_creation_token", unique: true
    t.index ["uploader_id"], name: "index_books_on_uploader_id"
  end

  create_table "chapter_packs", force: :cascade do |t|
    t.bigint "chapter_id", null: false
    t.string "age_range", null: false
    t.jsonb "scene_plan"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "requested_sections", default: [], null: false, array: true
    t.datetime "out_of_service_at"
    t.string "out_of_service_reason"
    t.datetime "made_at"
    t.index ["chapter_id", "age_range"], name: "index_chapter_packs_on_chapter_id_and_age_range", unique: true
    t.index ["chapter_id"], name: "index_chapter_packs_on_chapter_id"
  end

  create_table "chapters", force: :cascade do |t|
    t.bigint "book_id", null: false
    t.integer "position", null: false
    t.string "title", null: false
    t.text "text", default: "", null: false
    t.jsonb "analysis"
    t.datetime "analyzed_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.datetime "analysis_refused_at"
    t.index ["book_id", "position"], name: "index_chapters_on_book_id_and_position", unique: true
    t.index ["book_id"], name: "index_chapters_on_book_id"
  end

  create_table "grown_up_books", force: :cascade do |t|
    t.bigint "grown_up_id", null: false
    t.bigint "book_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["book_id"], name: "index_grown_up_books_on_book_id"
    t.index ["grown_up_id", "book_id"], name: "index_grown_up_books_on_grown_up_id_and_book_id", unique: true
    t.index ["grown_up_id"], name: "index_grown_up_books_on_grown_up_id"
  end

  create_table "grown_ups", force: :cascade do |t|
    t.string "google_uid", null: false
    t.string "email", null: false
    t.string "name"
    t.string "paper_size", default: "a4", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["google_uid"], name: "index_grown_ups_on_google_uid", unique: true
  end

  create_table "left_out_pictures", force: :cascade do |t|
    t.bigint "reading_group_id", null: false
    t.bigint "picture_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["picture_id"], name: "index_left_out_pictures_on_picture_id"
    t.index ["reading_group_id", "picture_id"], name: "index_left_out_pictures_on_reading_group_id_and_picture_id", unique: true
  end

  create_table "looks", force: :cascade do |t|
    t.bigint "subject_id", null: false
    t.bigint "from_chapter_id", null: false
    t.jsonb "design_card", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["from_chapter_id"], name: "index_looks_on_from_chapter_id"
    t.index ["subject_id", "from_chapter_id"], name: "index_looks_on_subject_id_and_from_chapter_id", unique: true
    t.index ["subject_id"], name: "index_looks_on_subject_id"
  end

  create_table "pack_sections", force: :cascade do |t|
    t.bigint "chapter_pack_id", null: false
    t.string "key", null: false
    t.jsonb "activities", default: [], null: false
    t.string "status", default: "pending", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "attempts", default: 0, null: false
    t.index ["chapter_pack_id", "key"], name: "index_pack_sections_on_chapter_pack_id_and_key", unique: true
    t.index ["chapter_pack_id"], name: "index_pack_sections_on_chapter_pack_id"
  end

  create_table "pictures", force: :cascade do |t|
    t.bigint "chapter_pack_id", null: false
    t.integer "position", null: false
    t.string "kind", null: false
    t.jsonb "plan", default: {}, null: false
    t.string "status", default: "pending", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "attempts", default: 0, null: false
    t.string "retry_token"
    t.datetime "retry_started_at"
    t.string "retry_outcome"
    t.index ["chapter_pack_id", "position"], name: "index_pictures_on_chapter_pack_id_and_position", unique: true
    t.index ["chapter_pack_id"], name: "index_pictures_on_chapter_pack_id"
  end

  create_table "reading_groups", force: :cascade do |t|
    t.bigint "grown_up_book_id", null: false
    t.string "name", null: false
    t.string "age_range", null: false
    t.string "score_mode", default: "everyone", null: false
    t.string "sections", default: [], null: false, array: true
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "creation_token", null: false
    t.index ["grown_up_book_id", "creation_token"], name: "index_reading_groups_on_grown_up_book_id_and_creation_token", unique: true
    t.index ["grown_up_book_id"], name: "index_reading_groups_on_grown_up_book_id"
  end

  create_table "sheets", force: :cascade do |t|
    t.bigint "look_id", null: false
    t.string "age_range", null: false
    t.string "status", default: "pending", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "attempts", default: 0, null: false
    t.index ["look_id", "age_range"], name: "index_sheets_on_look_id_and_age_range", unique: true
    t.index ["look_id"], name: "index_sheets_on_look_id"
  end

  create_table "solid_cable_messages", force: :cascade do |t|
    t.binary "channel", null: false
    t.binary "payload", null: false
    t.datetime "created_at", null: false
    t.bigint "channel_hash", null: false
    t.index ["channel_hash"], name: "index_solid_cable_messages_on_channel_hash"
    t.index ["created_at"], name: "index_solid_cable_messages_on_created_at"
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

  create_table "subjects", force: :cascade do |t|
    t.bigint "book_id", null: false
    t.string "kind", null: false
    t.string "key", null: false
    t.string "name", null: false
    t.bigint "first_chapter_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["book_id", "key"], name: "index_subjects_on_book_id_and_key", unique: true
    t.index ["book_id"], name: "index_subjects_on_book_id"
    t.index ["first_chapter_id"], name: "index_subjects_on_first_chapter_id"
  end

  add_foreign_key "active_storage_attachments", "active_storage_blobs", column: "blob_id"
  add_foreign_key "active_storage_variant_records", "active_storage_blobs", column: "blob_id"
  add_foreign_key "books", "grown_ups", column: "uploader_id"
  add_foreign_key "chapter_packs", "chapters"
  add_foreign_key "chapters", "books"
  add_foreign_key "grown_up_books", "books"
  add_foreign_key "grown_up_books", "grown_ups"
  add_foreign_key "left_out_pictures", "pictures", on_delete: :cascade
  add_foreign_key "left_out_pictures", "reading_groups", on_delete: :cascade
  add_foreign_key "looks", "chapters", column: "from_chapter_id"
  add_foreign_key "looks", "subjects"
  add_foreign_key "pack_sections", "chapter_packs"
  add_foreign_key "pictures", "chapter_packs"
  add_foreign_key "reading_groups", "grown_up_books"
  add_foreign_key "sheets", "looks"
  add_foreign_key "solid_queue_batch_executions", "solid_queue_batches", column: "batch_id", on_delete: :cascade
  add_foreign_key "solid_queue_batch_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_blocked_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_claimed_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_failed_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_ready_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_recurring_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_scheduled_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "subjects", "books"
  add_foreign_key "subjects", "chapters", column: "first_chapter_id"
end
