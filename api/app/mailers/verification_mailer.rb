# 本人確認コードのメール
class VerificationMailer < ApplicationMailer
  def code(email, code)
    @code = code
    @ttl_minutes = EmailCode::TTL.in_minutes.to_i
    mail(to: email, subject: "【所持ポケモン管理】確認コード: #{code}")
  end
end
