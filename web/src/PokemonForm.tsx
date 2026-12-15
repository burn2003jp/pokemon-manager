import { useEffect, useState } from 'react'
import { api, ValidationError } from './api'
import type { FieldErrors, Gender, Pokemon, PokemonInput, SpeciesOption } from './types'

type Props = {
  initial?: Pokemon // 渡されたら「編集」、無ければ「新規登録」
  onSaved: (p: Pokemon) => void
  onCancel: () => void
}

const GENDER_LABEL: Record<Gender, string> = { male: 'オス', female: 'メス', unknown: '不明' }

export function PokemonForm({ initial, onSaved, onCancel }: Props) {
  const [options, setOptions] = useState<SpeciesOption[]>([])
  const [errors, setErrors] = useState<FieldErrors>({})
  const [failed, setFailed] = useState('')
  const [form, setForm] = useState<PokemonInput>({
    species_id: initial?.species.id ?? '',
    nickname: initial?.nickname ?? '',
    cp: initial?.cp ?? 10,
    level: initial?.level ?? 1,
    iv_attack: initial?.iv_attack ?? 0,
    iv_defense: initial?.iv_defense ?? 0,
    iv_stamina: initial?.iv_stamina ?? 0,
    gender: initial?.gender ?? 'unknown',
    shiny: initial?.shiny ?? false,
    lucky: initial?.lucky ?? false,
    shadow: initial?.shadow ?? false,
    fast_move: initial?.fast_move ?? '',
    charged_move: initial?.charged_move ?? '',
    memo: initial?.memo ?? '',
  })

  // 図鑑の選択肢を Rails(→PokéAPI) から取得
  useEffect(() => {
    api.species().then(setOptions).catch(() => setFailed('図鑑の取得に失敗しました'))
  }, [])

  const set = <K extends keyof PokemonInput>(key: K, value: PokemonInput[K]) =>
    setForm((f) => ({ ...f, [key]: value }))

  async function submit(e: React.FormEvent) {
    e.preventDefault()
    setErrors({})
    setFailed('')
    try {
      const saved = initial ? await api.update(initial.id, form) : await api.create(form)
      onSaved(saved)
    } catch (err) {
      if (err instanceof ValidationError) setErrors(err.errors) // Rails の検証エラーを表示
      else setFailed('保存に失敗しました')
    }
  }

  // 項目ごとのエラー表示
  const fieldError = (key: string) =>
    errors[key]?.map((m) => (
      <p key={m} className="error" role="alert">
        {m}
      </p>
    ))

  const numberField = (key: 'cp' | 'level' | 'iv_attack' | 'iv_defense' | 'iv_stamina', label: string, step = 1) => (
    <>
      <label>
        {label}
        <input type="number" step={step} value={form[key]}
          onChange={(e) => set(key, e.target.value === '' ? '' : Number(e.target.value))} />
      </label>
      {fieldError(key)}
    </>
  )

  const checkbox = (key: 'shiny' | 'lucky' | 'shadow', label: string) => (
    <label className="check">
      <input type="checkbox" checked={form[key]} onChange={(e) => set(key, e.target.checked)} /> {label}
    </label>
  )

  return (
    <form onSubmit={submit} noValidate>
      <h2>{initial ? 'ポケモンを編集' : 'ポケモンを登録'}</h2>
      {failed && <p className="error" role="alert">{failed}</p>}

      <label>
        図鑑
        {/* 編集時は種類を変えられない（API 側も species_id は更新しない） */}
        <select value={form.species_id} disabled={!!initial}
          onChange={(e) => set('species_id', e.target.value ? Number(e.target.value) : '')}>
          <option value="">選択してください</option>
          {options.map((o) => (
            <option key={o.id} value={o.id}>
              {String(o.id).padStart(3, '0')} {o.name_ja ?? o.name}
            </option>
          ))}
        </select>
      </label>
      {fieldError('species')}

      <label>
        ニックネーム
        <input value={form.nickname} onChange={(e) => set('nickname', e.target.value)} />
      </label>
      {fieldError('nickname')}

      {/* 数値入力 1 項目分。空欄は '' のまま保持して、Rails に検証させる */}
      {numberField('cp', 'CP')}
      {numberField('level', 'GOレベル (1〜50, 0.5刻み)', 0.5)}
      {numberField('iv_attack', '個体値 こうげき (0〜15)')}
      {numberField('iv_defense', '個体値 ぼうぎょ (0〜15)')}
      {numberField('iv_stamina', '個体値 HP (0〜15)')}

      <label>
        性別
        <select value={form.gender} onChange={(e) => set('gender', e.target.value as Gender)}>
          {(Object.keys(GENDER_LABEL) as Gender[]).map((g) => (
            <option key={g} value={g}>{GENDER_LABEL[g]}</option>
          ))}
        </select>
      </label>
      {fieldError('gender')}

      <div className="checks">
        {checkbox('shiny', '色違い')}
        {checkbox('lucky', 'ラッキー')}
        {checkbox('shadow', 'シャドウ')}
      </div>

      <label>
        通常わざ
        <input value={form.fast_move} onChange={(e) => set('fast_move', e.target.value)} />
      </label>
      {fieldError('fast_move')}
      <label>
        スペシャルわざ
        <input value={form.charged_move} onChange={(e) => set('charged_move', e.target.value)} />
      </label>
      {fieldError('charged_move')}

      <label>
        メモ
        <textarea value={form.memo} onChange={(e) => set('memo', e.target.value)} />
      </label>
      {fieldError('memo')}

      <div className="actions">
        <button type="submit">保存</button>
        <button type="button" onClick={onCancel}>キャンセル</button>
      </div>
    </form>
  )
}
