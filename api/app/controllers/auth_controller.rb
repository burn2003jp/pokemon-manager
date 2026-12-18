# 登録・ログイン。
#   通常: パスキーでログイン
#   新規登録: メールの確認コードで本人確認 → パスキーを作成
#   復旧(端末紛失など): メールの確認コードで本人確認 → ログイン → 新しい端末のパスキーを追加
class AuthController < ApplicationController
  include WebauthnChallenge

  skip_before_action :authenticate!
  # 確認コードメールの大量送信(迷惑メール化)を防ぐ: 同一IPから1時間に10回まで
  rate_limit to: 10, within: 1.hour, only: :email_code,
             with: -> { render json: { error: "送信回数が多すぎます。しばらくしてからお試しください" }, status: :too_many_requests }

  # 復旧コードの総当たり対策: 同一IPから15分に10回まで
  rate_limit to: 10, within: 15.minutes, only: :recovery_login,
             with: -> { render json: { error: "試行回数が多すぎます。しばらくしてからお試しください" }, status: :too_many_requests }

  # ---- メール本人確認 -------------------------------------------------

  # 1. 確認コードをメールで送る (アカウントの有無に関係なく同じ応答 = メールアドレスの存在を推測させない)
  def email_code
    email = normalize_email(params[:email])
    return render json: { errors: { email: [ "メールアドレスの形式が正しくありません" ] } }, status: :unprocessable_content if email.nil?

    code = EmailCode.issue!(email)
    begin
      VerificationMailer.code(email, code).deliver_now
    rescue StandardError => e # SMTP 設定不備・接続失敗など。詳細はログにだけ残す
      Rails.logger.error("確認コードメールの送信に失敗: #{e.class}: #{e.message}")
      return render json: { error: "メールを送信できませんでした" }, status: :bad_gateway
    end
    head :no_content
  rescue EmailCode::TooSoon
    render json: { error: "1分ほど待ってからもう一度お試しください" }, status: :too_many_requests
  end

  # 2. コードを検証し、本人確認済みトークンを返す。account_exists で「登録済み(→復旧)か新規か」を伝える
  def email_verify
    email = normalize_email(params[:email])
    if email && EmailCode.verify(email, params[:code])
      render json: { email_token: self.class.issue_email_token(email), account_exists: User.exists?(email: email) }
    else
      render json: { errors: { code: [ "確認コードが正しくないか、期限切れです" ] } }, status: :unprocessable_content
    end
  end

  # 3. 復旧: 本人確認済みメールでログイン(パスキーが使えない端末・紛失時)
  def email_login
    email = self.class.verified_email(params[:email_token])
    user = email && User.find_by(email: email)
    return render json: { error: "ログインに失敗しました" }, status: :unauthorized unless user
    render json: session_json(user)
  end

  # 復旧コードでログイン(メールもパスキーも使えないとき)。ユーザー名 + コード。
  # ユーザーが居ない場合も、コードが違う場合も、同じエラーを返す(ユーザーの有無を推測させない)
  def recovery_login
    user = User.find_by(username: params[:username].to_s.strip)
    return render json: { error: "ユーザー名か復旧コードが正しくありません" }, status: :unauthorized unless user && RecoveryCode.consume(user, params[:code])
    render json: session_json(user)
  end

  # ---- パスキーでの新規登録 -------------------------------------------

  # 1. 登録開始: 本人確認済みメール + ユーザー名 を受け取り、ブラウザに渡す作成オプションを返す
  def register_options
    email = self.class.verified_email(params[:email_token])
    return render json: { error: "メールの確認が必要です" }, status: :unauthorized unless email

    username = params[:username].to_s.strip
    user = User.new(username: username, email: email, webauthn_id: WebAuthn.generate_user_id)
    user.validate
    errors = user.errors.to_hash.slice(:username, :email)
    return render json: { errors: errors }, status: :unprocessable_content if errors.any?

    options = WebAuthn::Credential.options_for_create(
      user: { id: user.webauthn_id, name: email, display_name: username },
      authenticator_selection: { resident_key: "required", user_verification: "preferred" }
    )
    render json: { options: options,
                   challenge_token: sign_challenge(options.challenge, username: username, email: email, webauthn_id: user.webauthn_id) }
  end

  # 2. 登録完了: 作成された公開鍵を検証してユーザーとパスキーを保存する
  def register
    data = read_challenge
    credential = WebAuthn::Credential.from_create(credential_params)
    credential.verify(data["challenge"])

    user = User.new(username: data["username"], email: data["email"], webauthn_id: data["webauthn_id"])
    User.transaction do
      user.save!
      user.passkeys.create!(external_id: credential.id, public_key: credential.public_key, sign_count: credential.sign_count)
    end
    render json: session_json(user), status: :created
  rescue ActiveRecord::RecordInvalid => e
    render json: { errors: e.record.errors.to_hash }, status: :unprocessable_content
  rescue ActiveSupport::MessageVerifier::InvalidSignature, WebAuthn::Error
    render json: { error: "パスキーの登録に失敗しました" }, status: :unauthorized
  end

  # ---- パスキーでのログイン -------------------------------------------

  # 3. ログイン開始: ユーザー名なし(端末に保存されたパスキーを選ぶ方式)
  def login_options
    options = WebAuthn::Credential.options_for_get(user_verification: "preferred")
    render json: { options: options, challenge_token: sign_challenge(options.challenge) }
  end

  # 4. ログイン完了: 署名を公開鍵で検証してセッショントークンを返す
  def login
    data = read_challenge
    credential = WebAuthn::Credential.from_get(credential_params)
    passkey = Passkey.find_by!(external_id: credential.id)
    credential.verify(data["challenge"], public_key: passkey.public_key, sign_count: passkey.sign_count)
    passkey.update!(sign_count: credential.sign_count)
    render json: session_json(passkey.user)
  rescue ActiveRecord::RecordNotFound, ActiveSupport::MessageVerifier::InvalidSignature, WebAuthn::Error
    render json: { error: "ログインに失敗しました" }, status: :unauthorized
  end

  private

  def normalize_email(raw)
    email = raw.to_s.strip.downcase
    email if email.match?(URI::MailTo::EMAIL_REGEXP) && email.length <= 254
  end

  def session_json(user)
    { token: self.class.issue_session_token(user), user: { id: user.id, username: user.username, email: user.email } }
  end
end
