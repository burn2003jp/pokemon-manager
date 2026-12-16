class CreateEmailCodes < ActiveRecord::Migration[8.1]
  def change
    # メール本人確認用のワンタイムコード。平文では保存せず、ハッシュだけを持つ
    create_table :email_codes do |t|
      t.string :email, null: false
      t.string :code_digest, null: false
      t.integer :attempts, null: false, default: 0
      t.datetime :expires_at, null: false
      t.timestamps
    end
    add_index :email_codes, :email
  end
end
