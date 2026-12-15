require "rails_helper"

RSpec.describe Pokemon, type: :model do
  let(:species) { Species.create!(id: 25, name: "pikachu", name_ja: "ピカチュウ", types: [ "electric" ], image_url: "http://x/25.png") }
  let(:user) { User.create!(username: "taro", webauthn_id: WebAuthn.generate_user_id) }
  let(:valid) { { user: user, species: species, nickname: "ピカ", cp: 500, level: 20, iv_attack: 15, iv_defense: 15, iv_stamina: 15, gender: "male", memo: "" } }

  it("正常なら有効") { expect(Pokemon.new(valid)).to be_valid }
  it("GOレベル 51 は無効") { expect(Pokemon.new(valid.merge(level: 51))).not_to be_valid }
  it("GOレベルは 0.5 刻み") do
    expect(Pokemon.new(valid.merge(level: 25.5))).to be_valid
    expect(Pokemon.new(valid.merge(level: 25.3))).not_to be_valid
  end
  it("CP 9 は無効") { expect(Pokemon.new(valid.merge(cp: 9))).not_to be_valid }
  it("個体値 16 は無効") { expect(Pokemon.new(valid.merge(iv_attack: 16))).not_to be_valid }
  it("個体値 -1 は無効") { expect(Pokemon.new(valid.merge(iv_stamina: -1))).not_to be_valid }
  it("個体値の割合を計算する") do
    expect(Pokemon.new(valid).iv_percent).to eq 100
    expect(Pokemon.new(valid.merge(iv_attack: 0, iv_defense: 0, iv_stamina: 0)).iv_percent).to eq 0
  end
  it("性別が不正なら無効") { expect(Pokemon.new(valid.merge(gender: "x"))).not_to be_valid }
  it("ニックネーム 13 文字は無効") { expect(Pokemon.new(valid.merge(nickname: "あ" * 13))).not_to be_valid }
  it("図鑑(species)が無ければ無効") { expect(Pokemon.new(valid.merge(species: nil))).not_to be_valid }

  describe "絞り込み" do
    before do
      Pokemon.create!(valid)
      fire = Species.create!(id: 4, name: "charmander", name_ja: "ヒトカゲ", types: [ "fire" ], image_url: "http://x/4.png")
      Pokemon.create!(valid.merge(species: fire, nickname: "メラ"))
    end
    it("名前(日本語図鑑名)で検索") { expect(Pokemon.search("ヒトカ").count).to eq 1 }
    it("ニックネームで検索") { expect(Pokemon.search("ピカ").count).to eq 1 }
    it("色違いだけ絞り込み") do
      Pokemon.create!(valid.merge(shiny: true))
      expect(Pokemon.flagged("shiny").count).to eq 1
    end
    it("タイプで絞り込み") { expect(Pokemon.of_type("fire").count).to eq 1 }
  end
end
