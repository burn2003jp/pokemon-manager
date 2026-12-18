# ポケモンGO 所持ポケモン管理アプリ

自分が持っているポケモンを登録・一覧・編集・削除できる学習用アプリです。ログインは**パスキー + メールアドレス**（パスワードなし）で、ポケモンはユーザーごとに管理されます。パスキーを失ってもメールまたは復旧コードで復旧できます。
**React (Vite + TypeScript)** のフロントと **Ruby on Rails (API モード)** のサーバーを、**Docker Compose** でまとめて動かします。
図鑑データ（日本語名・画像・タイプ）は [PokéAPI](https://pokeapi.co/) から取得し、DB にキャッシュします。

[![CI](https://github.com/burn2003jp/pokemon-manager/actions/workflows/ci.yml/badge.svg)](https://github.com/burn2003jp/pokemon-manager/actions/workflows/ci.yml)

## 機能

- ログイン: **メール確認(6桁コード) → パスキー(WebAuthn)で新規登録**、ふだんはパスキーでログイン。**端末を失ったら、同じメールを確認するだけでログインでき、新しい端末のパスキーを追加できる**（アカウント画面で、パスキーの追加・削除、メールの登録・変更、復旧コードの発行も可能）。メールも使えないときは、事前に発行した**復旧コード**（使い捨て・10個）とユーザー名でログインできる。未ログインの間はログイン画面だけ表示される。ポケモンはユーザーごとに分かれ、他人のデータは見えない
- 登録: 図鑑(全国図鑑 1〜1025)から選択、ニックネーム、CP、GOレベル(1〜50, 0.5刻み)、個体値(攻/防/HP 各0〜15)、性別、色違い/ラッキー/シャドウ、わざ、メモ
- 一覧: 名前検索、タイプ・種別(色違い等)で絞り込み、並べ替え(新しい順/CP/個体値/図鑑番号)
- 詳細・編集・削除
- タイプは日本語で表示、図鑑の選択肢も日本語名
- 持っていない図鑑: 未所持のポケモン一覧、所持数の集計、名前検索、「ポケモンGO未実装を除く」の切り替え、GO 対応リストの更新ボタン
- Rails の検証エラー(422)を日本語で画面に表示

## 構成

| ディレクトリ | 内容 | バージョン |
|---|---|---|
| `api/` | Rails 8.1 (API) + PostgreSQL 17 + RSpec | Ruby 3.4 |
| `web/` | React 19 + Vite + TypeScript + Vitest | Node 22 |
| `docker-compose.yml` | db / api / web の3コンテナ | Docker Compose v2 |

Ruby・Node・PostgreSQL は Docker イメージ内に入っているので、手元にインストールする必要はありません（Docker Desktop のみ）。

## セットアップ・起動

```bash
docker compose up --build
```

- フロント: http://localhost:5173
- API: http://localhost:3000 （例: `/api/pokemons`。ログイン(Bearer トークン)が必要）
- 開発用メールボックス (Mailpit): http://localhost:8025 （確認コードのメールはここで見る）
- パスキーは `localhost` なら HTTP のままでも作成できる（最新の Chrome / Safari / Edge / Firefox が必要）
- 初回起動時に DB の作成・マイグレーションが自動で実行されます
- 停止: `docker compose down`（データも消すなら `-v` を付ける）

## テスト

```bash
# Rails (RSpec)
docker compose run --rm -e RAILS_ENV=test api bash -c 'bin/rails db:create db:schema:load && bundle exec rspec'

# React (Vitest)
docker compose run --rm --no-deps web npm test
```

## API

| メソッド | パス | 内容 |
|---|---|---|
| POST | `/api/auth/email_code` | 確認コードをメールで送る（同一IP 1時間10回・同じメールへは1分に1回まで） |
| POST | `/api/auth/email_verify` | コードを検証（5回まで・10分有効）。本人確認トークンと `account_exists` を返す |
| POST | `/api/auth/recovery_login` | 復旧: ユーザー名 + 復旧コードでログイン（使い捨て・同一IP 15分に10回まで） |
| GET / POST | `/api/recovery_codes` | 復旧コードの残り個数 / 発行・再発行（平文はこの応答でしか返さない） |
| POST | `/api/auth/email_login` | 復旧: 本人確認済みメールでログイン（登録済みメールのみ） |
| POST | `/api/auth/register_options` / `/api/auth/register` | 新規登録（本人確認トークン + ユーザー名 → パスキー作成） |
| POST | `/api/auth/login_options` / `/api/auth/login` | パスキーでのログイン（開始 / 完了）。完了時にトークンを返す |

以下は `Authorization: Bearer <トークン>` が必要です（なければ `401`）。自分のポケモンだけが対象で、他人のものは `404` になります。

| メソッド | パス | 内容 |
|---|---|---|
| GET | `/api/me` | ログイン中のユーザー |
| GET | `/api/go_dex` / POST `/api/go_dex/refresh` | GO 対応リストの状態 / 更新（1時間以内は再取得しない） |
| GET | `/api/pokemons?q=&type=&flag=&sort=` | 一覧（`flag`=shiny/lucky/shadow、`sort`=newest/cp_desc/cp_asc/iv_desc/dex） |
| POST | `/api/pokemons` | 登録（`species_id` を送ると、未取得なら PokéAPI から取得） |
| GET/PATCH/DELETE | `/api/pokemons/:id` | 詳細/更新/削除 |
| GET | `/api/species` | 図鑑の選択肢（日本語名と、ポケモンGO 実装済みか `go` を含む） |

検証エラーは `422` で `{ "errors": { "cp": ["は6000以下にしてください"] } }` を返します。

## 補足

- 個体値の割合 = (攻 + 防 + HP) / 45。100% は「ひゃくパー」
- ポケモンGO に実装済みかの判定は、コミュニティ提供のゲームデータ（[pokemon-go-api](https://github.com/pokemon-go-api/pokemon-go-api)）の図鑑番号で行う目安。画面の「リストを更新」で更新でき（結果は DB に保存）、同梱ファイルは `bin/rails go:update_dex` で更新する
- パスキーを失っても、登録したメールの確認コードでログインして復旧できる。**メールを登録していない古いユーザーは復旧できない**ので、アカウント画面でメールを登録しておく
- メールも使えない場合に備え、アカウント画面で**復旧コード**（10個・使い捨て）を発行して安全な場所に保管しておく。再発行すると古いコードは無効になる。DB にはハッシュだけを保存し、平文は発行時の1回しか表示できない
- 開発環境の確認コードのメールは、実際には送られず Mailpit が受け取る（http://localhost:8025 で見られる）
- PokéAPI に接続できないと、新しい種類のポケモン登録は `502` になります（取得済みの種類は登録可能）

## デプロイ (Render + Neon)

構成: **Neon**（PostgreSQL）← **Render の Web Service**（Rails API）← **Render の Static Site**（React）。`render.yaml`（Blueprint）に設定を書いてあります。

1. **Neon**: プロジェクトを作成し、接続文字列（`postgresql://...?sslmode=require`）をコピーする
2. **Render**: Dashboard の *New > Blueprint* でこのリポジトリを選ぶ（GitHub への push が必要）
3. 環境変数を Dashboard で入力する（秘密の値はリポジトリに書かない）
   - `pokemon-api` の `DATABASE_URL` … 手順1の Neon の接続文字列
   - `pokemon-api` の `CORS_ORIGINS` … フロントの URL（例: `https://pokemon-web.onrender.com`）
   - `pokemon-web` の `VITE_API_URL` … API の URL（例: `https://pokemon-api.onrender.com`）
   - `pokemon-api` の `WEBAUTHN_RP_ID` … フロントのホスト名（例: `pokemon-web.onrender.com`。`https://` や末尾の `/` は付けない）
   - `pokemon-api` の `WEBAUTHN_ORIGINS` … フロントの URL（例: `https://pokemon-web.onrender.com`）
   - `pokemon-api` の `SMTP_ADDRESS` / `SMTP_USER_NAME` / `SMTP_PASSWORD` / `MAIL_FROM`（と任意で `SMTP_PORT`） … 確認コードを送るメールサービス（Resend・SendGrid・Gmail など）の SMTP 情報。**未設定だと登録・復旧のメールが送れない**
   - （`SECRET_KEY_BASE` は Render が自動生成）
4. デプロイすると、API の起動時にマイグレーション（`db:prepare`）が自動で走る
5. `VITE_API_URL` はビルド時に埋め込まれるため、変更したら Static Site を再デプロイする

パスキーはフロントの URL に紐づくため、フロントの URL（ドメイン）が変わると登録済みのパスキーは使えなくなります。

Blueprint を使わず Dashboard で手動作成した場合は `render.yaml` が反映されないので、次を手で設定してください。

- API: Dockerfile Path `./api/Dockerfile.prod` / Docker Build Context Directory `./api` / Root Directory は空、環境変数に `SECRET_KEY_BASE`（`openssl rand -hex 64` などで生成）も追加
- Static Site: Root Directory `web` / Build Command `npm ci && npm run build` / Publish Directory `dist`
- 環境変数だけ変えて「Save and deploy」を選ぶと前回のビルドが再利用され、新しいコードは反映されません。コードを更新したいときは *Deploy latest commit*（または *Save, rebuild, and deploy*）を選ぶ

メモ: 無料プランの API はアイドル後の初回アクセスが遅く（スリープ復帰）、Neon も一時停止から復帰に少しかかります。
