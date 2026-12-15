# ポケモンGO に存在する図鑑番号。config/go_dex.json は `bin/rails go:update_dex` で更新する。
# ゲームデータ(コミュニティ提供)由来なので、実装直後・データ追加前のポケモンは前後することがある。
module GoDex
  PATH = Rails.root.join("config/go_dex.json")

  module_function

  def available?(dex_number)
    numbers.include?(dex_number)
  end

  def numbers
    @numbers ||= PATH.exist? ? JSON.parse(PATH.read)["dex_numbers"].to_set : Set.new
  end
end
