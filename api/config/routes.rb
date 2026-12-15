Rails.application.routes.draw do
  # Render のヘルスチェック用 (起動していれば 200 を返す)
  get "up" => "rails/health#show", as: :rails_health_check

  # /api/pokemons  … 所持ポケモンの CRUD
  # /api/species   … 図鑑（選択肢）の一覧
  scope :api do
    resources :pokemons
    get "species", to: "species#index"
  end
end
