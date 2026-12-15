class GoDexSnapshot < ApplicationRecord
  validates :dex_numbers, :source, presence: true
end
