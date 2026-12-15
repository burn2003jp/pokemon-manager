# ユーザーが登録したパスキー(公開鍵)。秘密鍵は端末側にあり、サーバーには保存されない。
class Passkey < ApplicationRecord
  belongs_to :user

  validates :external_id, :public_key, presence: true
  validates :external_id, uniqueness: true
end
