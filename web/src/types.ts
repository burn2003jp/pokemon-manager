// Rails API が返す JSON の型定義
export type Species = {
  id: number // 全国図鑑番号
  name: string // 英語名 (例: pikachu)
  name_ja: string | null // 日本語名 (例: ピカチュウ)
  types: string[] // 例: ["electric"]
  image_url: string
}

export type Gender = 'male' | 'female' | 'unknown'

export type Pokemon = {
  id: number
  nickname: string | null
  cp: number // 戦闘力
  level: number // GOレベル 1〜50 (0.5刻み)
  iv_attack: number // 個体値 0〜15
  iv_defense: number
  iv_stamina: number
  iv_percent: number // 個体値の割合(%) — Rails が計算して返す
  gender: Gender
  shiny: boolean // 色違い
  lucky: boolean // ラッキーポケモン
  shadow: boolean // シャドウポケモン
  fast_move: string | null
  charged_move: string | null
  memo: string | null
  species: Species
}

// フォームで入力する値（species_id は図鑑番号）
export type PokemonInput = {
  species_id: number | ''
  nickname: string
  cp: number | ''
  level: number | ''
  iv_attack: number | ''
  iv_defense: number | ''
  iv_stamina: number | ''
  gender: Gender
  shiny: boolean
  lucky: boolean
  shadow: boolean
  fast_move: string
  charged_move: string
  memo: string
}

export type SpeciesOption = { id: number; name: string; name_ja?: string | null; go?: boolean }

// Rails の検証エラー: { level: ["は 1 以上..."], ... }
export type FieldErrors = Record<string, string[]>

export type User = { id: number; username: string; email: string | null }
export type PasskeyInfo = { id: number; created_at: string }
