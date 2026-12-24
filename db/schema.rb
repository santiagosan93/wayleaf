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

ActiveRecord::Schema[8.1].define(version: 2026_12_24_200001) do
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
    t.index ["gutenberg_id"], name: "index_books_on_gutenberg_id", unique: true, where: "(gutenberg_id IS NOT NULL)"
    t.index ["uploader_id"], name: "index_books_on_uploader_id"
  end

  create_table "chapter_packs", force: :cascade do |t|
    t.bigint "chapter_id", null: false
    t.string "age_range", null: false
    t.jsonb "scene_plan"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "requested_sections", default: [], null: false, array: true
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
  add_foreign_key "subjects", "books"
  add_foreign_key "subjects", "chapters", column: "first_chapter_id"
end
