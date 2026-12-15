# パスキーでの新規登録・ログイン。
# チャレンジは DB に持たず、署名付きトークン(5分有効)としてフロントに往復させる。
class AuthController < ApplicationController
  skip_before_action :authenticate!

  CHALLENGE_TTL = 5.minutes

  # 1. 登録開始: ユーザー名を受け取り、ブラウザに渡す作成オプションを返す
  def register_options
    username = params[:username].to_s.strip
    user = User.new(username: username, webauthn_id: WebAuthn.generate_user_id)
    user.validate
    return render json: { errors: user.errors.to_hash }, status: :unprocessable_content if user.errors.include?(:username)

    options = WebAuthn::Credential.options_for_create(
      user: { id: user.webauthn_id, name: username, display_name: username },
      authenticator_selection: { resident_key: "required", user_verification: "preferred" }
    )
    render json: { options: options, challenge_token: sign_challenge(options.challenge, username: username, webauthn_id: user.webauthn_id) }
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
  rescue ActiveRecord::RecordInvalid
    render json: { errors: { username: [ "はすでに使われています" ] } }, status: :unprocessable_content
  rescue ActiveSupport::MessageVerifier::InvalidSignature, WebAuthn::Error
    render json: { error: "パスキーの登録に失敗しました" }, status: :unauthorized
  end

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

  def credential_params = params.require(:credential).to_unsafe_h

  def sign_challenge(challenge, **extra)
    self.class.session_verifier.generate({ "challenge" => challenge }.merge(extra.stringify_keys),
                                         expires_in: CHALLENGE_TTL, purpose: :webauthn)
  end

  def read_challenge
    data = self.class.session_verifier.verified(params.require(:challenge_token), purpose: :webauthn)
    data or raise ActiveSupport::MessageVerifier::InvalidSignature
  end

  def session_json(user)
    { token: self.class.issue_session_token(user), user: { id: user.id, username: user.username } }
  end
end
