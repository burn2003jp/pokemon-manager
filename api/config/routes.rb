Rails.application.routes.draw do
  # /api/pokemons  … 所持ポケモンの CRUD
  # /api/species   … 図鑑（選択肢）の一覧
  scope :api do
    resources :pokemons
    get "species", to: "species#index"
  end
end
