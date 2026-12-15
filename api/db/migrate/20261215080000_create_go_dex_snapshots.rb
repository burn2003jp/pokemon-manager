# ポケモンGO に存在する図鑑番号のスナップショット。
# Render の無料枠はディスクが永続しないため、画面からの更新結果は DB に保存する。
class CreateGoDexSnapshots < ActiveRecord::Migration[8.1]
  def change
    create_table :go_dex_snapshots do |t|
      t.jsonb :dex_numbers, null: false
      t.string :source, null: false
      t.timestamps
    end
  end
end
