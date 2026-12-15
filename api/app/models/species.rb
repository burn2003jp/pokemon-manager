# 図鑑データ（PokéAPI から取得した内容を DB にキャッシュしたもの）。
# id は全国図鑑番号と同じ値を使う（例: 25 = ピカチュウ）。
class Species < ApplicationRecord
  has_many :pokemons, dependent: :restrict_with_error

  validates :name, :image_url, presence: true
  validates :types, presence: true
end
