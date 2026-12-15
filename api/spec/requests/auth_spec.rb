require "rails_helper"
require "webauthn/fake_client"

RSpec.describe "Auth API (パスキー)", type: :request do
  let(:origin) { "http://localhost:5173" }
  let(:client) { WebAuthn::FakeClient.new(origin) }
  def json = JSON.parse(response.body) # 毎回パースする (let だと最初の結果を使い回してしまう)

  def register(username)
    post "/api/auth/register_options", params: { username: username }
    opts = json
    credential = client.create(challenge: opts["options"]["challenge"], rp_id: "localhost", user_verified: true)
    post "/api/auth/register", params: { challenge_token: opts["challenge_token"], credential: credential }
  end

  it "パスキーで新規登録するとトークンが返り、/api/me で自分が分かる" do
    register("taro")
    expect(response).to have_http_status(:created)
    token = json["token"]
    expect(User.find_by(username: "taro").passkeys.count).to eq 1

    get "/api/me", headers: { "Authorization" => "Bearer #{token}" }
    expect(json["username"]).to eq "taro"
  end

  it "登録済みのパスキーでログインできる" do
    register("taro")
    post "/api/auth/login_options"
    opts = json
    assertion = client.get(challenge: opts["options"]["challenge"], rp_id: "localhost", user_verified: true)
    post "/api/auth/login", params: { challenge_token: opts["challenge_token"], credential: assertion }
    expect(response).to have_http_status(:ok)
    expect(json["user"]["username"]).to eq "taro"
  end

  it "未登録のパスキーではログインできない" do
    post "/api/auth/login_options"
    opts = json
    other = WebAuthn::FakeClient.new(origin)
    other.create(challenge: WebAuthn.generate_user_id, rp_id: "localhost", user_verified: true) # サーバー未登録のパスキー
    assertion = other.get(challenge: opts["options"]["challenge"], rp_id: "localhost", user_verified: true)
    post "/api/auth/login", params: { challenge_token: opts["challenge_token"], credential: assertion }
    expect(response).to have_http_status(:unauthorized)
  end

  it "別のチャレンジでは検証に失敗する" do
    register("taro")
    post "/api/auth/login_options"
    opts = json
    assertion = client.get(challenge: WebAuthn.generate_user_id, rp_id: "localhost", user_verified: true)
    post "/api/auth/login", params: { challenge_token: opts["challenge_token"], credential: assertion }
    expect(response).to have_http_status(:unauthorized)
  end

  it "ユーザー名の重複・空は 422" do
    register("taro")
    post "/api/auth/register_options", params: { username: "taro" }
    expect(response).to have_http_status(:unprocessable_content)
    post "/api/auth/register_options", params: { username: "" }
    expect(response).to have_http_status(:unprocessable_content)
  end

  it "不正なトークンは 401" do
    get "/api/me", headers: { "Authorization" => "Bearer xxx" }
    expect(response).to have_http_status(:unauthorized)
  end
end
