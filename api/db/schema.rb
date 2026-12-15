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

ActiveRecord::Schema[8.1].define(version: 2026_12_15_055730) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"

  create_table "pokemons", force: :cascade do |t|
    t.bigint "species_id", null: false
    t.string "nickname"
    t.integer "cp", default: 10, null: false
    t.decimal "level", precision: 3, scale: 1, default: "1.0", null: false
    t.integer "iv_attack", default: 0, null: false
    t.integer "iv_defense", default: 0, null: false
    t.integer "iv_stamina", default: 0, null: false
    t.string "gender", default: "unknown", null: false
    t.boolean "shiny", default: false, null: false
    t.boolean "lucky", default: false, null: false
    t.boolean "shadow", default: false, null: false
    t.string "fast_move"
    t.string "charged_move"
    t.text "memo"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["species_id"], name: "index_pokemons_on_species_id"
  end

  create_table "species", force: :cascade do |t|
    t.string "name"
    t.string "name_ja"
    t.jsonb "types"
    t.string "image_url"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  add_foreign_key "pokemons", "species"
end
