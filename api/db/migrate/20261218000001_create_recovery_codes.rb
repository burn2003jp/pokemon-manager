# 復旧コード(メールを使わない復旧手段)。平文は保存せず、ハッシュだけを持つ
class CreateRecoveryCodes < ActiveRecord::Migration[8.1]
  def change
    create_table :recovery_codes do |t|
      t.references :user, null: false, foreign_key: true
      t.string :code_digest, null: false
      t.datetime :used_at # 使用済みの日時 (NULL = 未使用)
      t.timestamps
    end
    add_index :recovery_codes, :code_digest, unique: true
  end
end
