class AddEmailToUsers < ActiveRecord::Migration[8.1]
  def change
    # 復旧用のメールアドレス。以前のパスキーのみのユーザーが居るため NULL を許可する
    # (PostgreSQL の一意インデックスは NULL を重複扱いしない)
    add_column :users, :email, :string
    add_index :users, :email, unique: true
  end
end
