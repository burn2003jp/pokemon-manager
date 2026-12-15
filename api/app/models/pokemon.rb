# 「自分が所持しているポケモン」1匹分（ポケモンGO 版）。図鑑データ(Species)に属する。
class Pokemon < ApplicationRecord
  GENDERS = %w[male female unknown].freeze
  IV_RANGE = 0..15

  belongs_to :user
  belongs_to :species

  # Rails 側の検証。失敗すると 422 + errors が JSON で返り、React 側で表示する。
  validates :nickname, length: { maximum: 12 }
  validates :cp, numericality: { only_integer: true, greater_than_or_equal_to: 10, less_than_or_equal_to: 6000 }
  validates :level, numericality: { greater_than_or_equal_to: 1, less_than_or_equal_to: 50 }
  validate :level_in_half_steps
  %i[iv_attack iv_defense iv_stamina].each do |iv|
    validates iv, numericality: { only_integer: true, greater_than_or_equal_to: 0, less_than_or_equal_to: 15 }
  end
  validates :gender, inclusion: { in: GENDERS }
  validates :fast_move, :charged_move, length: { maximum: 30 }
  validates :memo, length: { maximum: 200 }

  # 個体値の割合 (%)。(攻+防+HP) / 45。100% は通称「100%(hundo)」
  def iv_percent
    ((iv_attack + iv_defense + iv_stamina) * 100.0 / 45).round
  end

  # 一覧の絞り込み: 名前(ニックネーム/図鑑名) と タイプ
  scope :search, lambda { |q|
    next all if q.blank?
    like = "%#{sanitize_sql_like(q)}%"
    joins(:species).where("pokemons.nickname ILIKE :l OR species.name_ja ILIKE :l OR species.name ILIKE :l", l: like)
  }
  scope :of_type, lambda { |type|
    next all if type.blank?
    joins(:species).where("species.types @> ?::jsonb", [ type ].to_json) # jsonb の配列包含 (PostgreSQL)
  }
  # 色違いだけ / シャドウだけ 等
  scope :flagged, lambda { |flag|
    flag.in?(%w[shiny lucky shadow]) ? where(flag => true) : all
  }

  private

  # GO のレベルは 0.5 刻み（例: 25.5 はOK、25.3 はNG）
  def level_in_half_steps
    return if level.nil? || (level * 2) % 1 == 0
    errors.add(:level, "は0.5刻みで入力してください")
  end
end
