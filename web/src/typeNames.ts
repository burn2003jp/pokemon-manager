// PokéAPI のタイプ名(英語) → 日本語表示
const TYPE_JA: Record<string, string> = {
  normal: 'ノーマル', fire: 'ほのお', water: 'みず', electric: 'でんき', grass: 'くさ', ice: 'こおり',
  fighting: 'かくとう', poison: 'どく', ground: 'じめん', flying: 'ひこう', psychic: 'エスパー', bug: 'むし',
  rock: 'いわ', ghost: 'ゴースト', dragon: 'ドラゴン', dark: 'あく', steel: 'はがね', fairy: 'フェアリー',
}

export const TYPES = Object.keys(TYPE_JA)
export const typeJa = (t: string) => TYPE_JA[t] ?? t
export const typesJa = (types: string[]) => types.map(typeJa).join('・')
