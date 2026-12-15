# 所持ポケモンの CRUD API (JSON)
class PokemonsController < ApplicationController
  SORTS = {
    "newest" => "pokemons.id DESC",
    "cp_desc" => "pokemons.cp DESC, pokemons.id DESC",
    "cp_asc" => "pokemons.cp ASC, pokemons.id DESC",
    "iv_desc" => "(pokemons.iv_attack + pokemons.iv_defense + pokemons.iv_stamina) DESC, pokemons.id DESC",
    "dex" => "pokemons.species_id ASC, pokemons.id DESC"
  }.freeze

  before_action :set_pokemon, only: %i[show update destroy]

  # GET /api/pokemons?q=ピカ&type=electric&flag=shiny&sort=cp_desc
  def index
    scope = current_user.pokemons.includes(:species).search(params[:q]).of_type(params[:type]).flagged(params[:flag])
    scope = scope.order(Arel.sql(SORTS.fetch(params[:sort], SORTS["newest"])))
    render json: scope.map { |p| serialize(p) }
  end

  def show
    render json: serialize(@pokemon)
  end

  # POST: species_id（図鑑番号）を受け取り、無ければ PokéAPI から取得して保存する
  def create
    pokemon = current_user.pokemons.build(pokemon_params.except(:species_id))
    pokemon.species = PokeApi.find_or_fetch_species(pokemon_params[:species_id]) if pokemon_params[:species_id].present?
    save_and_render(pokemon, :created) { pokemon.save }
  rescue PokeApi::Error
    render json: { errors: { species: [ "図鑑データを取得できませんでした" ] } }, status: :bad_gateway
  end

  def update
    save_and_render(@pokemon, :ok) { @pokemon.update(pokemon_params.except(:species_id)) }
  end

  def destroy
    @pokemon.destroy
    head :no_content
  end

  private

  def set_pokemon
    @pokemon = current_user.pokemons.includes(:species).find(params[:id]) # 他人のデータは 404
  end

  def pokemon_params
    params.require(:pokemon).permit(:species_id, :nickname, :cp, :level, :iv_attack, :iv_defense, :iv_stamina,
                                    :gender, :shiny, :lucky, :shadow, :fast_move, :charged_move, :memo)
  end

  # バリデーション失敗時は 422 と { errors: { 項目: [メッセージ] } } を返す
  def save_and_render(pokemon, status)
    if yield  # species 未指定は belongs_to の検証で 422 になる
      render json: serialize(pokemon), status: status
    else
      render json: { errors: pokemon.errors.to_hash }, status: :unprocessable_content
    end
  end

  def serialize(p)
    p.as_json(only: %i[id nickname cp iv_attack iv_defense iv_stamina gender shiny lucky shadow
                       fast_move charged_move memo created_at]).merge(
      level: p.level.to_f, # decimal は JSON で文字列になるので数値に変換
      iv_percent: p.iv_percent,
      species: p.species.as_json(only: %i[id name name_ja types image_url])
    )
  end
end
