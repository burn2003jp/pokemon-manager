require "rails_helper"

RSpec.describe "GoDex API", type: :request do
  let(:user) { User.create!(username: "taro", webauthn_id: WebAuthn.generate_user_id) }
  let(:headers) { { "Authorization" => "Bearer #{ApplicationController.issue_session_token(user)}" } }
  let(:json) { JSON.parse(response.body) }

  it "ログインしていなければ 401" do
    post "/api/go_dex/refresh"
    expect(response).to have_http_status(:unauthorized)
  end

  it "更新すると DB に保存され、GoDex がそれを使う" do
    allow(GoDex).to receive(:fetch_numbers).and_return((1..600).to_a)
    post "/api/go_dex/refresh", headers: headers
    expect(response).to have_http_status(:ok)
    expect(JSON.parse(response.body)).to include("refreshed" => true, "count" => 600)
    expect(GoDex.available?(600)).to be true
    expect(GoDex.available?(601)).to be false
  end

  it "直近1時間以内なら再取得しない" do
    allow(GoDex).to receive(:fetch_numbers).and_return((1..600).to_a)
    post "/api/go_dex/refresh", headers: headers
    post "/api/go_dex/refresh", headers: headers
    expect(JSON.parse(response.body)["refreshed"]).to be false
    expect(GoDex).to have_received(:fetch_numbers).once
  end

  it "取得に失敗したら 502 で、既存データは変わらない" do
    allow(GoDex).to receive(:fetch_numbers).and_raise(GoDex::Error, "down")
    post "/api/go_dex/refresh", headers: headers
    expect(response).to have_http_status(:bad_gateway)
    expect(GoDexSnapshot.count).to eq 0
    expect(GoDex.available?(25)).to be true # 同梱ファイルにフォールバック
  end

  it "状態を返す" do
    get "/api/go_dex", headers: headers
    expect(json["count"]).to be > 1000
  end
end
