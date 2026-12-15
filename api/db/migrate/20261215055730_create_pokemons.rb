class CreatePokemons < ActiveRecord::Migration[8.1]
  def change
    create_table :pokemons do |t|
      t.references :species, null: false, foreign_key: true
      t.string :nickname
      t.integer :cp, null: false, default: 10                 # 戦闘力 (Combat Power)
      t.decimal :level, precision: 3, scale: 1, null: false, default: 1.0 # GOレベル 1〜50 (0.5刻み)
      t.integer :iv_attack, null: false, default: 0           # 個体値 こうげき 0〜15
      t.integer :iv_defense, null: false, default: 0          # 個体値 ぼうぎょ 0〜15
      t.integer :iv_stamina, null: false, default: 0          # 個体値 HP 0〜15
      t.string :gender, null: false, default: "unknown"
      t.boolean :shiny, null: false, default: false           # 色違い
      t.boolean :lucky, null: false, default: false           # ラッキーポケモン
      t.boolean :shadow, null: false, default: false          # シャドウポケモン
      t.string :fast_move                                     # 通常わざ
      t.string :charged_move                                  # スペシャルわざ
      t.text :memo

      t.timestamps
    end
  end
end
