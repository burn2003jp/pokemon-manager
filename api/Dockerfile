# 開発用 Rails API イメージ（本番用ではない）
FROM ruby:3.4-slim
RUN apt-get update -qq && apt-get install -y -qq build-essential libyaml-dev default-libmysqlclient-dev git curl \
    && rm -rf /var/lib/apt/lists/*
WORKDIR /app
COPY Gemfile Gemfile.lock* ./
RUN bundle install
COPY . .
EXPOSE 3000
CMD ["bash", "-c", "rm -f tmp/pids/server.pid && bin/rails db:prepare && bin/rails s -b 0.0.0.0 -p 3000"]
