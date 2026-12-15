require "rails_helper"

RSpec.describe "Species API", type: :request do
  let(:user) { User.create!(username: "taro", webauthn_id: WebAuthn.generate_user_id) }
  let(:headers) { { "Authorization" => "Bearer #{ApplicationController.issue_session_token(user)}" } }

  around do |ex|
    original = Rails.cache
    Rails.cache = ActiveSupport::Cache::MemoryStore.new
    ex.run
    Rails.cache = original
  end

  it "日本語名つきの図鑑一覧を返す" do
    allow(PokeApi).to receive(:species_list).and_return([ { id: 25, name: "pikachu", name_ja: "ピカチュウ" } ])
    get "/api/species", headers: headers
    expect(response).to have_http_status(:ok)
    expect(JSON.parse(response.body)).to eq [ { "id" => 25, "name" => "pikachu", "name_ja" => "ピカチュウ", "go" => true } ]
  end

  it "PokéAPI に繋がらないとき 502 を返す" do
    allow(PokeApi).to receive(:species_list).and_raise(PokeApi::Error, "down")
    get "/api/species", headers: headers
    expect(response).to have_http_status(:bad_gateway)
  end
end
