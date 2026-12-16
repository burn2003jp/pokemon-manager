# メールアドレスの本人確認コード (6桁, 10分有効, 5回まで試行可)。
# DB にはハッシュだけを保存する(漏れても使えない)。
class EmailCode < ApplicationRecord
  TTL = 10.minutes
  MAX_ATTEMPTS = 5
  RESEND_INTERVAL = 60.seconds

  class TooSoon < StandardError; end

  # コードを発行して平文を返す。連続送信(1分以内)は TooSoon
  def self.issue!(email)
    raise TooSoon if where(email: email).where("created_at > ?", RESEND_INTERVAL.ago).exists?
    where(email: email).delete_all # 古いコードは無効にする
    code = format("%06d", SecureRandom.random_number(1_000_000))
    create!(email: email, code_digest: digest(email, code), expires_at: TTL.from_now)
    code
  end

  # 正しければ true (コードは使い捨てなので削除)。間違いは試行回数を増やす
  def self.verify(email, code)
    record = where(email: email).where("expires_at > ?", Time.current).order(:id).last
    return false if record.nil? || record.attempts >= MAX_ATTEMPTS
    if ActiveSupport::SecurityUtils.secure_compare(record.code_digest, digest(email, code.to_s.strip))
      record.destroy
      true
    else
      record.increment!(:attempts)
      false
    end
  end

  def self.digest(email, code)
    OpenSSL::HMAC.hexdigest("SHA256", Rails.application.secret_key_base, "#{email}:#{code}")
  end
end
