class MeController < ApplicationController
  def show
    render json: user_json
  end

  # メールアドレスの登録・変更(以前のパスキーのみのユーザー向け)。確認コードで本人確認済みであること
  def update_email
    email = self.class.verified_email(params[:email_token])
    return render json: { error: "メールの確認が必要です" }, status: :unauthorized unless email

    if current_user.update(email: email)
      render json: user_json
    else
      render json: { errors: current_user.errors.to_hash }, status: :unprocessable_content
    end
  end

  private

  def user_json
    { id: current_user.id, username: current_user.username, email: current_user.email }
  end
end
