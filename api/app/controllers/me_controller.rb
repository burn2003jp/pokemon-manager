class MeController < ApplicationController
  def show
    render json: { id: current_user.id, username: current_user.username }
  end
end
