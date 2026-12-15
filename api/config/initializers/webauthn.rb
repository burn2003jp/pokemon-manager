# パスキー(WebAuthn)の設定。rp_id / origin は「フロントの URL」で決まる (API の URL ではない)。
#   本番例: WEBAUTHN_RP_ID=pokemon-web-xxxx.onrender.com
#           WEBAUTHN_ORIGINS=https://pokemon-web-xxxx.onrender.com
WebAuthn.configure do |config|
  config.rp_id = ENV.fetch("WEBAUTHN_RP_ID", "localhost")
  config.allowed_origins = ENV.fetch("WEBAUTHN_ORIGINS", "http://localhost:5173").split(",")
  config.rp_name = "所持ポケモン管理"
end
