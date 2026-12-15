require "net/http"
require "json"

# ポケモンGO に存在する図鑑番号。
# 最新の DB スナップショット(画面から更新)を優先し、無ければ同梱の config/go_dex.json を使う。
# ゲームデータ(コミュニティ提供)由来なので、実装直後・データ追加前のポケモンは前後することがある。
module GoDex
  class Error < StandardError; end

  SOURCE = "https://pokemon-go-api.github.io/pokemon-go-api/api/pokedex.json".freeze
  FILE = Rails.root.join("config/go_dex.json")
  COOLDOWN = 1.hour # 連打で外部サービスに負荷をかけない

  module_function

  def numbers
    snapshot = GoDexSnapshot.order(:id).last
    return snapshot.dex_numbers.to_set if snapshot
    FILE.exist? ? JSON.parse(FILE.read)["dex_numbers"].to_set : Set.new
  end

  def available?(dex_number) = numbers.include?(dex_number)

  # 最終更新日時 (スナップショットが無ければ同梱ファイルの日時)
  def updated_at
    GoDexSnapshot.order(:id).last&.created_at || (FILE.exist? && Time.zone.parse(JSON.parse(FILE.read)["updated_at"]))
  end

  # 外部から取得して DB に保存する。直近 COOLDOWN 以内に更新済みなら何もしない(false)
  def refresh!(force: false)
    last = GoDexSnapshot.order(:id).last
    return false if !force && last && last.created_at > COOLDOWN.ago
    list = fetch_numbers
    GoDexSnapshot.create!(dex_numbers: list, source: SOURCE)
    GoDexSnapshot.where.not(id: GoDexSnapshot.order(:id).last(3).map(&:id)).delete_all # 古い履歴は3件だけ残す
    true
  end

  def fetch_numbers
    res = Net::HTTP.get_response(URI(SOURCE))
    raise Error, "取得に失敗しました (#{res.code})" unless res.is_a?(Net::HTTPSuccess)
    list = JSON.parse(res.body).map { |e| e["dexNr"] }.compact.uniq.sort
    raise Error, "データが空です" if list.size < 500 # 想定外のレスポンスで上書きしない
    list
  rescue SocketError, Net::OpenTimeout, Net::ReadTimeout, JSON::ParserError, NoMethodError => e
    raise Error, e.message
  end
end
