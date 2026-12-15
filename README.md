# ポケモンGO 所持ポケモン管理アプリ

自分が持っているポケモンを登録・一覧・編集・削除できる学習用アプリです。
**React (Vite + TypeScript)** のフロントと **Ruby on Rails (API モード)** のサーバーを、**Docker Compose** でまとめて動かします。
図鑑データ（日本語名・画像・タイプ）は [PokéAPI](https://pokeapi.co/) から取得し、DB にキャッシュします。

[![CI](https://github.com/burn2003jp/pokemon-manager/actions/workflows/ci.yml/badge.svg)](https://github.com/burn2003jp/pokemon-manager/actions/workflows/ci.yml)

## 機能

- 登録: 図鑑(全国図鑑 1〜1025)から選択、ニックネーム、CP、GOレベル(1〜50, 0.5刻み)、個体値(攻/防/HP 各0〜15)、性別、色違い/ラッキー/シャドウ、わざ、メモ
- 一覧: 名前検索、タイプ・種別(色違い等)で絞り込み、並べ替え(新しい順/CP/個体値/図鑑番号)
- 詳細・編集・削除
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
- API: http://localhost:3000 （例: `/api/pokemons`）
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
| GET | `/api/pokemons?q=&type=&flag=&sort=` | 一覧（`flag`=shiny/lucky/shadow、`sort`=newest/cp_desc/cp_asc/iv_desc/dex） |
| POST | `/api/pokemons` | 登録（`species_id` を送ると、未取得なら PokéAPI から取得） |
| GET/PATCH/DELETE | `/api/pokemons/:id` | 詳細/更新/削除 |
| GET | `/api/species` | 図鑑の選択肢 |

検証エラーは `422` で `{ "errors": { "cp": ["は6000以下にしてください"] } }` を返します。

## 補足

- 個体値の割合 = (攻 + 防 + HP) / 45。100% は「ひゃくパー」
- PokéAPI に接続できないと、新しい種類のポケモン登録は `502` になります（取得済みの種類は登録可能）

## デプロイ (Render + Neon)

構成: **Neon**（PostgreSQL）← **Render の Web Service**（Rails API）← **Render の Static Site**（React）。`render.yaml`（Blueprint）に設定を書いてあります。

1. **Neon**: プロジェクトを作成し、接続文字列（`postgresql://...?sslmode=require`）をコピーする
2. **Render**: Dashboard の *New > Blueprint* でこのリポジトリを選ぶ（GitHub への push が必要）
3. 環境変数を Dashboard で入力する（秘密の値はリポジトリに書かない）
   - `pokemon-api` の `DATABASE_URL` … 手順1の Neon の接続文字列
   - `pokemon-api` の `CORS_ORIGINS` … フロントの URL（例: `https://pokemon-web.onrender.com`）
   - `pokemon-web` の `VITE_API_URL` … API の URL（例: `https://pokemon-api.onrender.com`）
   - （`SECRET_KEY_BASE` は Render が自動生成）
4. デプロイすると、API の起動時にマイグレーション（`db:prepare`）が自動で走る
5. `VITE_API_URL` はビルド時に埋め込まれるため、変更したら Static Site を再デプロイする

メモ: 無料プランの API はアイドル後の初回アクセスが遅く（スリープ復帰）、Neon も一時停止から復帰に少しかかります。
