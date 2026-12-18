# 登録・ログイン (メールは使わない)。
#   新規登録: ユーザー名を決めて、パスキーを作成
#   通常: パスキーでログイン
#   復旧(端末紛失など): パスキーの同期、または事前に発行した復旧コードでログイン → 新しい端末のパスキーを追加
class AuthController < ApplicationController
  include WebauthnChallenge

  skip_before_action :authenticate!
  # 登録は誰でもできる(メール確認が無い)ので、アカウントの大量作成を防ぐ: 同一IPから1時間に20回まで
  rate_limit to: 20, within: 1.hour, only: :register_options,
             with: -> { render json: { error: "登録の試行が多すぎます。しばらくしてからお試しください" }, status: :too_many_requests }
  # 復旧コードの総当たり対策: 同一IPから15分に10回まで
  rate_limit to: 10, within: 15.minutes, only: :recovery_login,
             with: -> { render json: { error: "試行回数が多すぎます。しばらくしてからお試しください" }, status: :too_many_requests }

  # 復旧コードでログイン(メールもパスキーも使えないとき)。ユーザー名 + コード。
  # ユーザーが居ない場合も、コードが違う場合も、同じエラーを返す(ユーザーの有無を推測させない)
  def recovery_login
    user = User.find_by(username: params[:username].to_s.strip)
    return render json: { error: "ユーザー名か復旧コードが正しくありません" }, status: :unauthorized unless user && RecoveryCode.consume(user, params[:code])
    render json: session_json(user)
  end

  # ---- パスキーでの新規登録 -------------------------------------------

  # 1. 登録開始: ユーザー名を受け取り、ブラウザに渡す作成オプションを返す
  def register_options
    username = params[:username].to_s.strip
    user = User.new(username: username, webauthn_id: WebAuthn.generate_user_id)
    user.validate
    errors = user.errors.to_hash.slice(:username)
    return render json: { errors: errors }, status: :unprocessable_content if errors.any?

    options = WebAuthn::Credential.options_for_create(
      user: { id: user.webauthn_id, name: username, display_name: username },
      authenticator_selection: { resident_key: "required", user_verification: "preferred" }
    )
    render json: { options: options,
                   challenge_token: sign_challenge(options.challenge, username: username, webauthn_id: user.webauthn_id) }
  end

  # 2. 登録完了: 作成された公開鍵を検証してユーザーとパスキーを保存する
  def register
    data = read_challenge
    credential = WebAuthn::Credential.from_create(credential_params)
    credential.verify(data["challenge"])

    user = User.new(username: data["username"], webauthn_id: data["webauthn_id"])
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

  def session_json(user)
    { token: self.class.issue_session_token(user), user: { id: user.id, username: user.username } }
  end
end
