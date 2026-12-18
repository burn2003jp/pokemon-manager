Rails.application.routes.draw do
  # Render のヘルスチェック用 (起動していれば 200 を返す)
  get "up" => "rails/health#show", as: :rails_health_check

  # /api/pokemons  … 所持ポケモンの CRUD
  # /api/species   … 図鑑（選択肢）の一覧
  # /api/auth/*    … パスキーでの登録・ログイン (ログイン後は Bearer トークンで認証)
  scope :api do
    get "me", to: "me#show"
    post "me/email", to: "me#update_email"
    resources :passkeys, only: %i[index create destroy] do
      post :options, on: :collection
    end
    resources :recovery_codes, only: %i[index create]
    get "go_dex", to: "go_dex#show"
    post "go_dex/refresh", to: "go_dex#refresh"
    post "auth/email_code", to: "auth#email_code"
    post "auth/email_verify", to: "auth#email_verify"
    post "auth/email_login", to: "auth#email_login"
    post "auth/recovery_login", to: "auth#recovery_login"
    post "auth/register_options", to: "auth#register_options"
    post "auth/register", to: "auth#register"
    post "auth/login_options", to: "auth#login_options"
    post "auth/login", to: "auth#login"
    resources :pokemons
    get "species", to: "species#index"
  end
end
