# パスキーで登録・ログインするユーザー。
class User < ApplicationRecord
  has_many :passkeys, dependent: :destroy
  has_many :pokemons, dependent: :destroy

  validates :username, presence: true, length: { maximum: 20 }, uniqueness: true
  validates :webauthn_id, presence: true, uniqueness: true
end
