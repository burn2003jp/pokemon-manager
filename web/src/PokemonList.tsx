import { useEffect, useState } from 'react'
import { api } from './api'
import type { Pokemon } from './types'

const TYPES = ['normal', 'fire', 'water', 'electric', 'grass', 'ice', 'fighting', 'poison', 'ground',
  'flying', 'psychic', 'bug', 'rock', 'ghost', 'dragon', 'dark', 'steel', 'fairy']

type Props = { onSelect: (p: Pokemon) => void; onNew: () => void }

export function PokemonList({ onSelect, onNew }: Props) {
  const [items, setItems] = useState<Pokemon[] | null>(null)
  const [q, setQ] = useState('')
  const [type, setType] = useState('')
  const [flag, setFlag] = useState('')
  const [sort, setSort] = useState('newest')
  const [error, setError] = useState('')

  // 検索条件が変わるたびに API へ問い合わせ直す（絞り込み・並べ替えは Rails 側で実行）
  useEffect(() => {
    api.list({ q, type, flag, sort }).then(setItems).catch(() => setError('一覧の取得に失敗しました'))
  }, [q, type, flag, sort])

  return (
    <section>
      <div className="toolbar">
        <input placeholder="名前で検索" aria-label="検索" value={q} onChange={(e) => setQ(e.target.value)} />
        <select aria-label="タイプ" value={type} onChange={(e) => setType(e.target.value)}>
          <option value="">すべてのタイプ</option>
          {TYPES.map((t) => <option key={t} value={t}>{t}</option>)}
        </select>
        <select aria-label="種別" value={flag} onChange={(e) => setFlag(e.target.value)}>
          <option value="">すべて</option>
          <option value="shiny">色違い</option>
          <option value="lucky">ラッキー</option>
          <option value="shadow">シャドウ</option>
        </select>
        <select aria-label="並べ替え" value={sort} onChange={(e) => setSort(e.target.value)}>
          <option value="newest">新しい順</option>
          <option value="cp_desc">CP 高い順</option>
          <option value="cp_asc">CP 低い順</option>
          <option value="iv_desc">個体値 高い順</option>
          <option value="dex">図鑑番号順</option>
        </select>
        <button onClick={onNew}>＋ 登録</button>
      </div>
      {error && <p className="error" role="alert">{error}</p>}
      {items && items.length === 0 && <p>該当するポケモンがいません。</p>}
      <ul className="cards">
        {items?.map((p) => (
          <li key={p.id}>
            <button className="card" onClick={() => onSelect(p)}>
              <img src={p.species.image_url} alt="" width={96} height={96} />
              <strong>{p.nickname || p.species.name_ja || p.species.name}</strong>
              <span>
                {p.shiny && '✨'}{p.species.name_ja ?? p.species.name} CP{p.cp}
              </span>
              <span>
                IV {p.iv_percent}%{p.iv_percent === 100 && ' 💯'}
                {p.lucky && ' 🍀'}{p.shadow && ' 👿'}
              </span>
              <span>{p.species.types.join(', ')}</span>
            </button>
          </li>
        ))}
      </ul>
    </section>
  )
}
