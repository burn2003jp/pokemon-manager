# 認証: ログイン時に発行する署名付きトークンを Authorization: Bearer で受け取る。
# フロントと API は別ドメインなので Cookie ではなくトークンを使う。
class ApplicationController < ActionController::API
  SESSION_TTL = 30.days

  before_action :authenticate!

  private

  def self.session_verifier = Rails.application.message_verifier(:session)

  def self.issue_session_token(user) = session_verifier.generate(user.id, expires_in: SESSION_TTL, purpose: :session)

  def current_user
    return @current_user if defined?(@current_user)
    token = request.authorization.to_s[/\ABearer (.+)\z/, 1]
    user_id = token && self.class.session_verifier.verified(token, purpose: :session)
    @current_user = user_id && User.find_by(id: user_id)
  end

  def authenticate!
    render json: { error: "ログインが必要です" }, status: :unauthorized unless current_user
  end
end
