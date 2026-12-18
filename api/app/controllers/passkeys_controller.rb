# ログイン中のユーザーが、自分のパスキー(端末)を管理する。
# 端末を替えたとき・復旧後に「この端末のパスキーを追加」するために使う。
class PasskeysController < ApplicationController
  include WebauthnChallenge

  def index
    render json: current_user.passkeys.order(:id).map { |k| serialize(k) }
  end

  # 追加開始: すでに登録済みのパスキーは exclude して、同じ端末の二重登録を防ぐ
  def options
    options = WebAuthn::Credential.options_for_create(
      user: { id: current_user.webauthn_id, name: current_user.email || current_user.username, display_name: current_user.username },
      exclude: current_user.passkeys.pluck(:external_id),
      authenticator_selection: { resident_key: "required", user_verification: "preferred" }
    )
    render json: { options: options, challenge_token: sign_challenge(options.challenge, user_id: current_user.id) }
  end

  # 追加完了
  def create
    data = read_challenge
    raise ActiveSupport::MessageVerifier::InvalidSignature unless data["user_id"] == current_user.id
    credential = WebAuthn::Credential.from_create(credential_params)
    credential.verify(data["challenge"])
    passkey = current_user.passkeys.create!(external_id: credential.id, public_key: credential.public_key, sign_count: credential.sign_count)
    render json: serialize(passkey), status: :created
  rescue ActiveRecord::RecordInvalid
    render json: { error: "このパスキーはすでに登録されています" }, status: :unprocessable_content
  rescue ActiveSupport::MessageVerifier::InvalidSignature, WebAuthn::Error
    render json: { error: "パスキーの追加に失敗しました" }, status: :unauthorized
  end

  # 削除。復旧手段(メール・未使用の復旧コード)が無いまま最後の1つを消すと、ログインできなくなるので拒否する
  def destroy
    passkey = current_user.passkeys.find(params[:id])
    if current_user.passkeys.count <= 1 && current_user.email.nil? && !current_user.recovery_codes.unused.exists?
      return render json: { error: "メールを登録するか復旧コードを発行するまで、最後のパスキーは削除できません" }, status: :unprocessable_content
    end
    passkey.destroy
    head :no_content
  end

  private

  def serialize(passkey) = { id: passkey.id, created_at: passkey.created_at }
end
