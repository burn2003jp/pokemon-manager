# WebAuthn のチャレンジを、DB に持たず署名付きトークン(5分有効)としてフロントに往復させる共通処理
module WebauthnChallenge
  extend ActiveSupport::Concern

  CHALLENGE_TTL = 5.minutes

  private

  def credential_params = params.require(:credential).to_unsafe_h

  def sign_challenge(challenge, **extra)
    ApplicationController.session_verifier.generate({ "challenge" => challenge }.merge(extra.stringify_keys),
                                                    expires_in: CHALLENGE_TTL, purpose: :webauthn)
  end

  def read_challenge
    data = ApplicationController.session_verifier.verified(params.require(:challenge_token), purpose: :webauthn)
    data or raise ActiveSupport::MessageVerifier::InvalidSignature
  end
end
