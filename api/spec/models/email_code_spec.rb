require "rails_helper"

RSpec.describe EmailCode do
  # 同時リクエストの割り込みを再現する: 1つ目の検証が比較に入った瞬間に、2つ目の検証が走る。
  # (スレッドでは割り込みのタイミングが不安定なので、digest の呼び出しに割り込ませて決定的にする)
  it "検証の途中に別の検証が割り込んでも、試行回数は MAX_ATTEMPTS を超えない" do
    code = EmailCode.issue!("race@example.com")
    wrong = (code.to_i + 1).to_s.rjust(6, "0")
    EmailCode.where(email: "race@example.com").update_all(attempts: EmailCode::MAX_ATTEMPTS - 1)

    interrupted = false
    allow(EmailCode).to receive(:digest).and_wrap_original do |original, *args|
      unless interrupted
        interrupted = true
        EmailCode.verify("race@example.com", wrong) # 割り込み
      end
      original.call(*args)
    end

    EmailCode.verify("race@example.com", wrong)
    expect(EmailCode.find_by(email: "race@example.com").attempts).to eq EmailCode::MAX_ATTEMPTS
    expect(EmailCode.verify("race@example.com", code)).to be false # 上限後は正しいコードでも通らない
  end
end

RSpec.describe "ログのパラメータ伏せ字" do
  it "確認コード(code)はログに出ない" do
    filtered = ActiveSupport::ParameterFilter.new(Rails.application.config.filter_parameters)
                                             .filter("code" => "123456", "email" => "a@example.com")
    expect(filtered["code"]).to eq "[FILTERED]"
  end
end
