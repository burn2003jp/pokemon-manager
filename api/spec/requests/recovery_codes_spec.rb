require "rails_helper"

# 復旧コード: メールもパスキーも使えないときの復旧手段
RSpec.describe "復旧コード", type: :request do
  let(:user) { User.create!(username: "taro", webauthn_id: WebAuthn.generate_user_id) } # メール未登録
  let(:headers) { { "Authorization" => "Bearer #{ApplicationController.issue_session_token(user)}" } }
  def json = JSON.parse(response.body)

  def issue_codes
    post "/api/recovery_codes", headers: headers
    json["codes"]
  end

  def recovery_login(username, code) = post("/api/auth/recovery_login", params: { username: username, code: code })

  describe "発行" do
    it "10個発行され、形式は XXXXX-XXXXX。DB には平文を保存しない" do
      codes = issue_codes
      expect(response).to have_http_status(:created)
      expect(codes.size).to eq 10
      expect(codes.uniq.size).to eq 10
      expect(codes).to all(match(/\A[A-HJ-NP-Z2-9]{5}-[A-HJ-NP-Z2-9]{5}\z/))
      stored = RecoveryCode.pluck(:code_digest).join
      codes.each { |c| expect(stored).not_to include(c.delete("-")) }
    end

    it "残りの個数が分かる" do
      issue_codes
      get "/api/recovery_codes", headers: headers
      expect(json).to eq("remaining" => 10)
    end

    it "再発行すると古いコードは使えなくなる" do
      old = issue_codes.first
      new_codes = issue_codes
      recovery_login("taro", old)
      expect(response).to have_http_status(:unauthorized)
      recovery_login("taro", new_codes.first)
      expect(response).to have_http_status(:ok)
    end

    it "ログインしていないと発行・確認できない" do
      post "/api/recovery_codes"
      expect(response).to have_http_status(:unauthorized)
      get "/api/recovery_codes"
      expect(response).to have_http_status(:unauthorized)
    end
  end

  describe "復旧コードでログイン" do
    it "ユーザー名 + コードでログインでき、データにアクセスできる" do
      species = Species.create!(id: 25, name: "pikachu", name_ja: "ピカチュウ", types: [ "electric" ], image_url: "x")
      user.pokemons.create!(species: species, nickname: "守りたいピカ", cp: 1500)
      code = issue_codes.first

      recovery_login("taro", code)
      expect(response).to have_http_status(:ok)
      token = json["token"]
      get "/api/pokemons", headers: { "Authorization" => "Bearer #{token}" }
      expect(json.map { |p| p["nickname"] }).to eq [ "守りたいピカ" ]
    end

    it "ハイフン・小文字・空白があっても通る" do
      code = issue_codes.first
      recovery_login("taro", " #{code.delete('-').downcase} ")
      expect(response).to have_http_status(:ok)
    end

    it "使い捨て: 同じコードは2回使えない。他のコードは使える" do
      codes = issue_codes
      recovery_login("taro", codes[0])
      expect(response).to have_http_status(:ok)
      recovery_login("taro", codes[0])
      expect(response).to have_http_status(:unauthorized)
      recovery_login("taro", codes[1])
      expect(response).to have_http_status(:ok)
      get "/api/recovery_codes", headers: headers
      expect(json["remaining"]).to eq 8
    end

    it "他人のコードでは入れない / ユーザー名が違う・存在しない場合も同じエラー" do
      codes = issue_codes
      hanako = User.create!(username: "hanako", webauthn_id: WebAuthn.generate_user_id)
      recovery_login("hanako", codes.first)
      expect(response).to have_http_status(:unauthorized)
      message = json["error"]
      recovery_login("nobody", codes.first)
      expect(response).to have_http_status(:unauthorized)
      expect(json["error"]).to eq message
      expect(hanako.recovery_codes.unused.count).to eq 0
    end

    it "間違ったコード・空は 401" do
      issue_codes
      recovery_login("taro", "AAAAA-AAAAA")
      expect(response).to have_http_status(:unauthorized)
      recovery_login("taro", "")
      expect(response).to have_http_status(:unauthorized)
    end

    it "同時に同じコードを使っても、成功するのは1回だけ (原子的に使用済みにする)" do
      normalized = issue_codes.first.delete("-")
      # 1回目が最初に recovery_codes へ発行した SQL の直後に、2回目の使用が割り込む状況を再現する。
      # (「読む → 書く」の2段階だと両方成功してしまう。1回の UPDATE なら片方だけが成功する)
      results = []
      interrupted = false
      subscriber = ActiveSupport::Notifications.subscribe("sql.active_record") do |*, payload|
        next if interrupted || payload[:sql] !~ /recovery_codes/
        interrupted = true
        results << RecoveryCode.consume(user, normalized)
      end
      results << RecoveryCode.consume(user, normalized)
      ActiveSupport::Notifications.unsubscribe(subscriber)

      expect(results.size).to eq 2
      expect(results.count(true)).to eq 1
    end
  end

  describe "最後のパスキーの削除" do
    let!(:passkey) { user.passkeys.create!(external_id: "abc", public_key: "pk", sign_count: 0) }

    it "メールも復旧コードも無いと削除できない" do
      delete "/api/passkeys/#{passkey.id}", headers: headers
      expect(response).to have_http_status(:unprocessable_content)
    end

    it "未使用の復旧コードがあれば削除できる" do
      issue_codes
      delete "/api/passkeys/#{passkey.id}", headers: headers
      expect(response).to have_http_status(:no_content)
    end
  end
end
