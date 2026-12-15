# ユーザー(パスキー認証)。ポケモンはユーザーごとに持つ。
class CreateUsersAndPasskeys < ActiveRecord::Migration[8.1]
  def change
    create_table :users do |t|
      t.string :username, null: false
      t.string :webauthn_id, null: false # WebAuthn の user handle (ランダム値)
      t.timestamps
      t.index :username, unique: true
      t.index :webauthn_id, unique: true
    end

    create_table :passkeys do |t|
      t.references :user, null: false, foreign_key: true
      t.string :external_id, null: false # credential ID (base64url)
      t.string :public_key, null: false
      t.bigint :sign_count, null: false, default: 0
      t.timestamps
      t.index :external_id, unique: true
    end

    # 既存データは所有者がいないため削除してから user_id を必須にする
    reversible do |dir|
      dir.up { execute "DELETE FROM pokemons" }
    end
    add_reference :pokemons, :user, null: false, foreign_key: true
  end
end
