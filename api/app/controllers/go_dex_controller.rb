# ポケモンGO 対応リストの状態確認と、画面からの更新。
class GoDexController < ApplicationController
  def show
    render json: info
  end

  # 更新は誰でも押せるが、直近1時間以内に更新済みなら外部へは取りに行かない
  def refresh
    refreshed = GoDex.refresh!
    render json: info.merge(refreshed: refreshed)
  rescue GoDex::Error => e
    render json: { error: "更新に失敗しました: #{e.message}" }, status: :bad_gateway
  end

  private

  def info = { updated_at: GoDex.updated_at, count: GoDex.numbers.size }
end
