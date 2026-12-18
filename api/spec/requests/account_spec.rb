require "rails_helper"
require "webauthn/fake_client"

# ログイン後の「アカウント」機能: パスキーの追加・削除
RSpec.describe "Account API", type: :request do
  let(:origin) { "http://localhost:5173" }
  let(:user) { User.create!(username: "taro", webauthn_id: WebAuthn.generate_user_id) }
  let(:headers) { { "Authorization" => "Bearer #{ApplicationController.issue_session_token(user)}" } }
  def json = JSON.parse(response.body)

  def add_passkey(client = WebAuthn::FakeClient.new(origin))
    post "/api/passkeys/options", headers: headers
    opts = json
    cred = client.create(challenge: opts["options"]["challenge"], rp_id: "localhost", user_verified: true)
    post "/api/passkeys", params: { challenge_token: opts["challenge_token"], credential: cred }, headers: headers
  end

  it "新しい端末のパスキーを追加でき、そのパスキーでログインできる" do
    new_device = WebAuthn::FakeClient.new(origin)
    add_passkey(new_device)
    expect(response).to have_http_status(:created)
    expect(user.passkeys.count).to eq 1

    post "/api/auth/login_options"
    opts = json
    assertion = new_device.get(challenge: opts["options"]["challenge"], rp_id: "localhost", user_verified: true)
    post "/api/auth/login", params: { challenge_token: opts["challenge_token"], credential: assertion }
    expect(response).to have_http_status(:ok)
    expect(json["user"]["username"]).to eq "taro"
  end

  it "ログインしていないと使えない" do
    post "/api/passkeys/options"
    expect(response).to have_http_status(:unauthorized)
    get "/api/passkeys"
    expect(response).to have_http_status(:unauthorized)
  end

  it "一覧を取得できる" do
    add_passkey
    get "/api/passkeys", headers: headers
    expect(json.size).to eq 1
  end

  it "他人のチャレンジトークンでは追加できない" do
    other = User.create!(username: "hanako", webauthn_id: WebAuthn.generate_user_id)
    other_headers = { "Authorization" => "Bearer #{ApplicationController.issue_session_token(other)}" }
    post "/api/passkeys/options", headers: other_headers
    opts = json
    cred = WebAuthn::FakeClient.new(origin).create(challenge: opts["options"]["challenge"], rp_id: "localhost", user_verified: true)
    post "/api/passkeys", params: { challenge_token: opts["challenge_token"], credential: cred }, headers: headers
    expect(response).to have_http_status(:unauthorized)
  end

  it "復旧コードがあれば、パスキーを全部削除できる (コードで復旧できる)" do
    add_passkey
    RecoveryCode.regenerate!(user)
    delete "/api/passkeys/#{user.passkeys.first.id}", headers: headers
    expect(response).to have_http_status(:no_content)
  end

  it "復旧コードが無いと、最後のパスキーは削除できない" do
    legacy = User.create!(username: "old", webauthn_id: WebAuthn.generate_user_id)
    legacy_headers = { "Authorization" => "Bearer #{ApplicationController.issue_session_token(legacy)}" }
    legacy.passkeys.create!(external_id: "abc", public_key: "k", sign_count: 0)
    delete "/api/passkeys/#{legacy.passkeys.first.id}", headers: legacy_headers
    expect(response).to have_http_status(:unprocessable_content)
    expect(legacy.passkeys.count).to eq 1
  end

  it "他人のパスキーは削除できない" do
    other = User.create!(username: "hanako", webauthn_id: WebAuthn.generate_user_id)
    k = other.passkeys.create!(external_id: "zzz", public_key: "k")
    delete "/api/passkeys/#{k.id}", headers: headers
    expect(response).to have_http_status(:not_found)
  end
end
