import { useEffect, useState } from 'react'
import { api, type GoDexInfo } from './api'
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
  const [goDex, setGoDex] = useState<GoDexInfo | null>(null)
  const [updating, setUpdating] = useState(false)
  const [notice, setNotice] = useState('')

  useEffect(() => {
    Promise.all([api.species(), api.list({ q: '', type: '', flag: '', sort: 'newest' }), api.goDex()])
      .then(([all, mine, info]) => {
        setSpecies(all)
        setOwned(new Set(mine.map((p) => p.species.id)))
        setGoDex(info)
      })
      .catch(() => setError('図鑑の取得に失敗しました'))
  }, [])

  // 「ポケモンGO 対応リスト」を外部データから取り直す (1時間以内に更新済みなら取り直さない)
  async function updateGoDex() {
    setUpdating(true)
    setNotice('')
    try {
      const info = await api.refreshGoDex()
      setGoDex(info)
      setSpecies(await api.species())
      setNotice(info.refreshed ? '更新しました' : '1時間以内に更新済みのため、そのまま使います')
    } catch {
      setNotice('更新に失敗しました。しばらくしてからお試しください')
    } finally {
      setUpdating(false)
    }
  }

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
      <p>
        GO 対応リスト: {goDex?.updated_at ? new Date(goDex.updated_at).toLocaleDateString('ja-JP') : '—'} 時点（{goDex?.count ?? 0} 種）{' '}
        <button type="button" onClick={updateGoDex} disabled={updating}>{updating ? '更新中...' : 'リストを更新'}</button>
        {notice && <span role="status"> {notice}</span>}
      </p>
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
