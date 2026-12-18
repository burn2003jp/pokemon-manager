# ログイン中のユーザーが、自分の復旧コードを発行・確認する
class RecoveryCodesController < ApplicationController
  # 残りの個数だけ返す (コード本体はハッシュしか持っていないので表示できない)
  def index
    render json: { remaining: current_user.recovery_codes.unused.count }
  end

  # 発行(再発行)。平文はこのレスポンスでしか返さない
  def create
    render json: { codes: RecoveryCode.regenerate!(current_user) }, status: :created
  end
end
