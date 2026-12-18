# パスキーで登録・ログインするユーザー。
# メールアドレスは「端末を失ったときの復旧用」(確認コードで本人確認済みのものだけ登録できる)。
class User < ApplicationRecord
  has_many :passkeys, dependent: :destroy
  has_many :pokemons, dependent: :destroy
  has_many :recovery_codes, dependent: :destroy

  normalizes :email, with: ->(e) { e.strip.downcase }

  validates :username, presence: true, length: { maximum: 20 }, uniqueness: true
  validates :webauthn_id, presence: true, uniqueness: true
  validates :email, format: { with: URI::MailTo::EMAIL_REGEXP }, uniqueness: true, allow_nil: true
end
