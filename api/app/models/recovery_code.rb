# 復旧コード: メールもパスキーも使えないときの最後の手段。
# 登録時ではなく本人が発行し、一度だけ画面に表示する(DB にはハッシュだけを保存)。
# 1回使うと無効になる(使い捨て)。再発行すると古いコードは全部無効になる。
class RecoveryCode < ApplicationRecord
  COUNT = 10
  # 紛らわしい文字 (0/O, 1/I) を除いた32文字。10文字 = 50bit で、総当たりは現実的でない
  ALPHABET = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789".chars.freeze
  LENGTH = 10

  belongs_to :user

  scope :unused, -> { where(used_at: nil) }

  # 古いコードを全部消して新しく COUNT 個発行し、平文のコード(表示用 "ABCDE-FGHIJ")を返す
  def self.regenerate!(user)
    codes = Array.new(COUNT) { Array.new(LENGTH) { ALPHABET[SecureRandom.random_number(ALPHABET.size)] }.join }
    transaction do
      where(user_id: user.id).delete_all
      codes.each { |c| create!(user: user, code_digest: digest(user.id, c)) }
    end
    codes.map { |c| "#{c[0, 5]}-#{c[5, 5]}" }
  end

  # 正しい未使用コードなら使用済みにして true。
  # 「未使用のものを使用済みにする」を1回の UPDATE で行うので、同じコードを同時に2回使うことはできない
  def self.consume(user, input)
    code = input.to_s.upcase.gsub(/[^A-Z0-9]/, "") # ハイフン・空白・大文字小文字の違いは無視
    return false unless code.length == LENGTH
    unused.where(user_id: user.id, code_digest: digest(user.id, code)).update_all(used_at: Time.current) == 1
  end

  def self.digest(user_id, code)
    OpenSSL::HMAC.hexdigest("SHA256", Rails.application.secret_key_base, "recovery:#{user_id}:#{code}")
  end
end
