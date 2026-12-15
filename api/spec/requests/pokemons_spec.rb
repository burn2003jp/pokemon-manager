require "rails_helper"

RSpec.describe "Pokemons API", type: :request do
  let!(:pika) { Species.create!(id: 25, name: "pikachu", name_ja: "ピカチュウ", types: [ "electric" ], image_url: "http://x/25.png") }
  let(:json) { JSON.parse(response.body) }
  let(:user) { User.create!(username: "taro", webauthn_id: WebAuthn.generate_user_id) }
  let(:headers) { { "Authorization" => "Bearer #{ApplicationController.issue_session_token(user)}" } }

  it "作成できる(キャッシュ済み図鑑を使用)" do
    post "/api/pokemons", params: { pokemon: { species_id: 25, nickname: "ピカ", cp: 100, level: 5, gender: "male", shiny: true } }, headers: headers
    expect(response).to have_http_status(:created)
    expect(json["species"]["name_ja"]).to eq "ピカチュウ"
    expect(json["shiny"]).to eq true
    expect(json["level"]).to eq 5.0
  end

  it "未キャッシュの図鑑は PokéAPI から取得して保存する" do
    allow(PokeApi).to receive(:get_json).and_call_original
    allow(PokeApi).to receive(:get_json).with(/pokemon\/4\z/).and_return(
      "id" => 4, "name" => "charmander", "types" => [ { "type" => { "name" => "fire" } } ],
      "sprites" => { "other" => { "official-artwork" => { "front_default" => "http://x/4.png" } } })
    allow(PokeApi).to receive(:get_json).with(/pokemon-species\/4\z/).and_return(
      "names" => [ { "language" => { "name" => "ja" }, "name" => "ヒトカゲ" } ])
    post "/api/pokemons", params: { pokemon: { species_id: 4, cp: 100, level: 5, gender: "female" } }, headers: headers
    expect(response).to have_http_status(:created)
    expect(Species.find(4).name_ja).to eq "ヒトカゲ"
  end

  it "不正な値は 422 とエラーメッセージを返す" do
    post "/api/pokemons", params: { pokemon: { species_id: 25, cp: 99999, level: 5, gender: "male" } }, headers: headers
    expect(response).to have_http_status(:unprocessable_content)
    expect(json["errors"]).to have_key("cp")
  end

  it "図鑑が取得できなければ 502" do
    allow(PokeApi).to receive(:get_json).and_raise(PokeApi::Error)
    post "/api/pokemons", params: { pokemon: { species_id: 7, cp: 100, level: 5, gender: "male", shiny: true } }, headers: headers
    expect(response).to have_http_status(:bad_gateway)
  end

  describe "一覧・詳細・更新・削除" do
    let!(:a) { Pokemon.create!(user: user, species: pika, nickname: "A", cp: 100, iv_attack: 15, iv_defense: 15, iv_stamina: 15, gender: "male") }
    let!(:b) { Pokemon.create!(user: user, species: pika, nickname: "B", cp: 900, gender: "female") }

    it "CP 降順に並べ替え" do
      get "/api/pokemons", params: { sort: "cp_desc" }, headers: headers
      expect(json.map { |p| p["nickname"] }).to eq %w[B A]
    end
    it "個体値の高い順に並べ替え" do
      get "/api/pokemons", params: { sort: "iv_desc" }, headers: headers
      expect(json.map { |p| p["nickname"] }).to eq %w[A B]
      expect(json.first["iv_percent"]).to eq 100
    end
    it "検索" do
      get "/api/pokemons", params: { q: "B" }, headers: headers
      expect(json.size).to eq 1
    end
    it "詳細" do
      get "/api/pokemons/#{a.id}", headers: headers
      expect(json["nickname"]).to eq "A"
    end
    it "更新" do
      patch "/api/pokemons/#{a.id}", params: { pokemon: { cp: 123 } }, headers: headers
      expect(a.reload.cp).to eq 123
    end
    it "更新の検証エラー" do
      patch "/api/pokemons/#{a.id}", params: { pokemon: { iv_attack: 99 } }, headers: headers
      expect(response).to have_http_status(:unprocessable_content)
    end
    it "削除" do
      expect { delete "/api/pokemons/#{a.id}", headers: headers }.to change(Pokemon, :count).by(-1)
      expect(response).to have_http_status(:no_content)
    end
    it "他人のポケモンは見えず、触れない" do
      other = User.create!(username: "hanako", webauthn_id: WebAuthn.generate_user_id)
      theirs = Pokemon.create!(user: other, species: pika, nickname: "X", cp: 100, gender: "male")
      get "/api/pokemons", headers: headers
      expect(json.map { |p| p["nickname"] }).not_to include("X")
      get "/api/pokemons/#{theirs.id}", headers: headers
      expect(response).to have_http_status(:not_found)
      delete "/api/pokemons/#{theirs.id}", headers: headers
      expect(response).to have_http_status(:not_found)
      expect(Pokemon.exists?(theirs.id)).to be true
    end
    it "ログインしていなければ 401" do
      get "/api/pokemons"
      expect(response).to have_http_status(:unauthorized)
    end
    it "存在しない ID は 404" do
      get "/api/pokemons/0", headers: headers
      expect(response).to have_http_status(:not_found)
    end
  end
end
