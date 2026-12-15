import { api } from './api'
import type { Pokemon } from './types'
import { typesJa } from './typeNames'

type Props = { pokemon: Pokemon; onEdit: () => void; onBack: () => void; onDeleted: () => void }

export function PokemonDetail({ pokemon: p, onEdit, onBack, onDeleted }: Props) {
  async function remove() {
    if (!window.confirm('本当に削除しますか？')) return
    await api.remove(p.id)
    onDeleted()
  }
  return (
    <section>
      <button onClick={onBack}>← 一覧へ</button>
      <h2>{p.nickname || p.species.name_ja || p.species.name}</h2>
      <img src={p.species.image_url} alt={p.species.name} width={200} height={200} />
      <dl>
        <dt>種類</dt><dd>{p.species.name_ja ?? p.species.name}（No.{p.species.id}）</dd>
        <dt>タイプ</dt><dd>{typesJa(p.species.types)}</dd>
        <dt>CP</dt><dd>{p.cp}</dd>
        <dt>GOレベル</dt><dd>{p.level}</dd>
        <dt>個体値</dt>
        <dd>
          こうげき {p.iv_attack} / ぼうぎょ {p.iv_defense} / HP {p.iv_stamina}（{p.iv_percent}%）
        </dd>
        <dt>状態</dt>
        <dd>{[p.shiny && '色違い', p.lucky && 'ラッキー', p.shadow && 'シャドウ'].filter(Boolean).join('・') || '—'}</dd>
        <dt>わざ</dt><dd>{[p.fast_move, p.charged_move].filter(Boolean).join(' / ') || '—'}</dd>
        <dt>性別</dt><dd>{{ male: 'オス', female: 'メス', unknown: '不明' }[p.gender]}</dd>
        <dt>メモ</dt><dd>{p.memo || '—'}</dd>
      </dl>
      <div className="actions">
        <button onClick={onEdit}>編集</button>
        <button onClick={remove}>削除</button>
      </div>
    </section>
  )
}
