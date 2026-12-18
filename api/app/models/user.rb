# パスキーで登録・ログインするユーザー。
# メールアドレスは持たない。端末を失ったときは、パスキーの同期か「復旧コード」で復旧する。
class User < ApplicationRecord
  has_many :passkeys, dependent: :destroy
  has_many :pokemons, dependent: :destroy
  has_many :recovery_codes, dependent: :destroy

  validates :username, presence: true, length: { maximum: 20 }, uniqueness: true
  validates :webauthn_id, presence: true, uniqueness: true
end
