require "rails_helper"
require "webauthn/fake_client"

RSpec.describe "Auth API (メール + パスキー)", type: :request do
  let(:origin) { "http://localhost:5173" }
  let(:client) { WebAuthn::FakeClient.new(origin) }
  def json = JSON.parse(response.body) # 毎回パースする (let だと最初の結果を使い回してしまう)
  before { ActionMailer::Base.deliveries.clear }

  # メールで届いた6桁コードを取り出す
  def last_code = ActionMailer::Base.deliveries.last.body.to_s[/\b\d{6}\b/]

  # メール本人確認を済ませて email_token を得る
  def verified_token(email)
    EmailCode.where(email: email).delete_all # 連続送信の制限を避ける
    post "/api/auth/email_code", params: { email: email }
    post "/api/auth/email_verify", params: { email: email, code: last_code }
    json["email_token"]
  end

  def register(username, email: "taro@example.com")
    token = verified_token(email)
    post "/api/auth/register_options", params: { email_token: token, username: username }
    opts = json
    return response unless response.successful?
    credential = client.create(challenge: opts["options"]["challenge"], rp_id: "localhost", user_verified: true)
    post "/api/auth/register", params: { challenge_token: opts["challenge_token"], credential: credential }
  end

  describe "メール本人確認" do
    it "確認コードがメールで届き、検証すると本人確認トークンが返る" do
      post "/api/auth/email_code", params: { email: "Taro@Example.com" }
      expect(response).to have_http_status(:no_content)
      mail = ActionMailer::Base.deliveries.last
      expect(mail.to).to eq [ "taro@example.com" ] # 小文字に正規化
      post "/api/auth/email_verify", params: { email: "taro@example.com", code: last_code }
      expect(response).to have_http_status(:ok)
      expect(json["email_token"]).to be_present
      expect(json["account_exists"]).to eq false
    end

    it "メールの形式が不正なら 422 でメールは送らない" do
      post "/api/auth/email_code", params: { email: "not-an-email" }
      expect(response).to have_http_status(:unprocessable_content)
      expect(ActionMailer::Base.deliveries).to be_empty
    end

    it "間違ったコードは 422、5回間違えると正しいコードでも使えない" do
      post "/api/auth/email_code", params: { email: "taro@example.com" }
      good = last_code
      5.times do
        post "/api/auth/email_verify", params: { email: "taro@example.com", code: "000000" }
        expect(response).to have_http_status(:unprocessable_content)
      end
      post "/api/auth/email_verify", params: { email: "taro@example.com", code: good }
      expect(response).to have_http_status(:unprocessable_content)
    end

    it "期限切れのコードは使えない" do
      post "/api/auth/email_code", params: { email: "taro@example.com" }
      code = last_code
      EmailCode.update_all(expires_at: 1.minute.ago)
      post "/api/auth/email_verify", params: { email: "taro@example.com", code: code }
      expect(response).to have_http_status(:unprocessable_content)
    end

    it "コードは使い捨て" do
      post "/api/auth/email_code", params: { email: "taro@example.com" }
      code = last_code
      post "/api/auth/email_verify", params: { email: "taro@example.com", code: code }
      post "/api/auth/email_verify", params: { email: "taro@example.com", code: code }
      expect(response).to have_http_status(:unprocessable_content)
    end

    it "1分以内の再送は 429" do
      post "/api/auth/email_code", params: { email: "taro@example.com" }
      post "/api/auth/email_code", params: { email: "taro@example.com" }
      expect(response).to have_http_status(:too_many_requests)
    end

    it "メール送信に失敗したら 502" do
      allow_any_instance_of(ActionMailer::MessageDelivery).to receive(:deliver_now).and_raise(Errno::ECONNREFUSED)
      post "/api/auth/email_code", params: { email: "taro@example.com" }
      expect(response).to have_http_status(:bad_gateway)
    end
  end

  describe "パスキーでの新規登録" do
    it "メール確認 → パスキー作成で登録でき、/api/me で自分が分かる" do
      register("taro")
      expect(response).to have_http_status(:created)
      user = User.find_by(username: "taro")
      expect(user.email).to eq "taro@example.com"
      expect(user.passkeys.count).to eq 1

      get "/api/me", headers: { "Authorization" => "Bearer #{json['token']}" }
      expect(json).to include("username" => "taro", "email" => "taro@example.com")
    end

    it "メール未確認(トークン無し・不正)では登録を始められない" do
      post "/api/auth/register_options", params: { username: "taro" }
      expect(response).to have_http_status(:unauthorized)
      post "/api/auth/register_options", params: { username: "taro", email_token: "xxx" }
      expect(response).to have_http_status(:unauthorized)
    end

    it "ユーザー名の重複・空は 422" do
      register("taro", email: "a@example.com")
      token = verified_token("b@example.com")
      post "/api/auth/register_options", params: { email_token: token, username: "taro" }
      expect(response).to have_http_status(:unprocessable_content)
      post "/api/auth/register_options", params: { email_token: token, username: "" }
      expect(response).to have_http_status(:unprocessable_content)
    end

    it "登録済みメールでは新規登録できない (復旧を使う)" do
      register("taro", email: "a@example.com")
      token = verified_token("a@example.com")
      expect(json["account_exists"]).to eq true
      post "/api/auth/register_options", params: { email_token: token, username: "other" }
      expect(response).to have_http_status(:unprocessable_content)
      expect(json["errors"]).to have_key("email")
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

  describe "復旧 (パスキーを失ったとき)" do
    it "メール確認だけでログインでき、データ(所持ポケモン)にアクセスできる" do
      register("taro")
      user = User.find_by(username: "taro")
      species = Species.create!(id: 25, name: "pikachu", name_ja: "ピカチュウ", types: [ "electric" ], image_url: "x")
      Pokemon.create!(user: user, species: species, nickname: "守りたいデータ", cp: 100, gender: "male")
      user.passkeys.destroy_all # 端末を紛失した状態

      token = verified_token("taro@example.com")
      post "/api/auth/email_login", params: { email_token: token }
      expect(response).to have_http_status(:ok)
      get "/api/pokemons", headers: { "Authorization" => "Bearer #{json['token']}" }
      expect(json.map { |p| p["nickname"] }).to eq [ "守りたいデータ" ]
    end

    it "アカウントの無いメールではログインできない" do
      token = verified_token("nobody@example.com")
      post "/api/auth/email_login", params: { email_token: token }
      expect(response).to have_http_status(:unauthorized)
    end

    it "本人確認していないトークンではログインできない" do
      register("taro")
      post "/api/auth/email_login", params: { email_token: "xxx" }
      expect(response).to have_http_status(:unauthorized)
    end
  end

  it "不正なトークンは 401" do
    get "/api/me", headers: { "Authorization" => "Bearer xxx" }
    expect(response).to have_http_status(:unauthorized)
  end
end
