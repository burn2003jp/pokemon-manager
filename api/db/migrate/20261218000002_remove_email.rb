# メールを使わない方針にしたので、メール関連のテーブルと列を消す
class RemoveEmail < ActiveRecord::Migration[8.1]
  def change
    drop_table :email_codes do |t|
      t.string :email, null: false
      t.string :code_digest, null: false
      t.integer :attempts, default: 0, null: false
      t.datetime :expires_at, null: false
      t.timestamps
      t.index :email
    end
    remove_index :users, :email, unique: true
    remove_column :users, :email, :string
  end
end
