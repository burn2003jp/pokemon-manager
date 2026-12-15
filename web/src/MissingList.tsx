import { useEffect, useState } from 'react'
import { api } from './api'
import type { SpeciesOption } from './types'

// 図鑑(全国 1〜1025)のうち、まだ持っていないポケモンの一覧。
// 所持の判定は「自分の所持ポケモンの図鑑番号」との差分をフロントで取る。
const sprite = (id: number) =>
  `https://raw.githubusercontent.com/PokeAPI/sprites/master/sprites/pokemon/${id}.png`

export function MissingList() {
  const [species, setSpecies] = useState<SpeciesOption[] | null>(null)
  const [owned, setOwned] = useState<Set<number>>(new Set())
  const [goOnly, setGoOnly] = useState(true)
  const [q, setQ] = useState('')
  const [error, setError] = useState('')

  useEffect(() => {
    Promise.all([api.species(), api.list({ q: '', type: '', flag: '', sort: 'newest' })])
      .then(([all, mine]) => {
        setSpecies(all)
        setOwned(new Set(mine.map((p) => p.species.id)))
      })
      .catch(() => setError('図鑑の取得に失敗しました'))
  }, [])

  if (error) return <p className="error" role="alert">{error}</p>
  if (!species) return <p>読み込み中...</p>

  const target = goOnly ? species.filter((s) => s.go) : species
  const ownedCount = target.filter((s) => owned.has(s.id)).length
  const keyword = q.trim().toLowerCase()
  const missing = target.filter((s) =>
    !owned.has(s.id) && (!keyword || `${s.name_ja ?? ''} ${s.name}`.toLowerCase().includes(keyword)))

  return (
    <section>
      <div className="toolbar">
        <input placeholder="名前で検索" aria-label="検索" value={q} onChange={(e) => setQ(e.target.value)} />
        <label>
          <input type="checkbox" checked={goOnly} onChange={(e) => setGoOnly(e.target.checked)} />
          ポケモンGO未実装を除く
        </label>
      </div>
      <p>所持 {ownedCount} / {target.length} 種（未所持 {target.length - ownedCount} 種）</p>
      {missing.length === 0 && <p>該当するポケモンはいません。</p>}
      <ul className="cards">
        {missing.map((s) => (
          <li key={s.id}>
            <div className="card">
              <img src={sprite(s.id)} alt="" width={96} height={96} loading="lazy" />
              <strong>{s.name_ja ?? s.name}</strong>
              <span>No.{String(s.id).padStart(3, '0')}</span>
            </div>
          </li>
        ))}
      </ul>
    </section>
  )
}
