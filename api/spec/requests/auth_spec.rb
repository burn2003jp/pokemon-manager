require "rails_helper"
require "webauthn/fake_client"

# 登録とログイン(メールは使わない)。WebAuthn::FakeClient が「ブラウザ + 認証器」の代わりをする
RSpec.describe "Auth API (パスキー)", type: :request do
  let(:origin) { "http://localhost:5173" }
  let(:client) { WebAuthn::FakeClient.new(origin) }
  def json = JSON.parse(response.body) # 毎回パースする (let だと最初の結果を使い回してしまう)

  def register(username)
    post "/api/auth/register_options", params: { username: username }
    opts = json
    return response unless response.successful?
    credential = client.create(challenge: opts["options"]["challenge"], rp_id: "localhost", user_verified: true)
    post "/api/auth/register", params: { challenge_token: opts["challenge_token"], credential: credential }
  end

  describe "パスキーでの新規登録" do
    it "ユーザー名とパスキーだけで登録でき、/api/me で自分が分かる" do
      register("taro")
      expect(response).to have_http_status(:created)
      expect(json["user"]).to eq("id" => User.last.id, "username" => "taro")
      expect(User.last.passkeys.count).to eq 1

      get "/api/me", headers: { "Authorization" => "Bearer #{json['token']}" }
      expect(json["username"]).to eq "taro"
    end

    it "ユーザー名の重複・空は 422" do
      register("taro")
      expect(register("taro")).to have_http_status(:unprocessable_content)
      expect(json["errors"]).to have_key("username")
      expect(register("  ")).to have_http_status(:unprocessable_content)
    end

    it "改ざんしたチャレンジトークンでは登録できない" do
      post "/api/auth/register_options", params: { username: "taro" }
      opts = json
      credential = client.create(challenge: opts["options"]["challenge"], rp_id: "localhost", user_verified: true)
      post "/api/auth/register", params: { challenge_token: "x" + opts["challenge_token"], credential: credential }
      expect(response).to have_http_status(:unauthorized)
      expect(User.count).to eq 0
    end

    it "別のチャレンジに対するパスキーでは登録できない" do
      post "/api/auth/register_options", params: { username: "taro" }
      opts = json
      credential = client.create(challenge: WebAuthn.generate_user_id, rp_id: "localhost", user_verified: true)
      post "/api/auth/register", params: { challenge_token: opts["challenge_token"], credential: credential }
      expect(response).to have_http_status(:unauthorized)
      expect(User.count).to eq 0
    end
  end

  describe "パスキーでのログイン" do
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
      other.create(challenge: WebAuthn.generate_user_id, rp_id: "localhost", user_verified: true)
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
  end

  it "メール関連のエンドポイントは存在しない (メールは使わない)" do
    %w[/api/auth/email_code /api/auth/email_verify /api/auth/email_login /api/me/email].each do |path|
      post path
      expect(response).to have_http_status(:not_found)
    end
  end

  it "不正なトークンは 401" do
    get "/api/me", headers: { "Authorization" => "Bearer xxx" }
    expect(response).to have_http_status(:unauthorized)
  end
end
