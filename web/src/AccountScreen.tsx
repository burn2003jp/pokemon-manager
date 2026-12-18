import { useCallback, useEffect, useState } from 'react'
import { api, ValidationError } from './api'
import type { PasskeyInfo } from './types'

// アカウント画面: パスキー(端末)の追加・削除と、復旧コードの発行。
// 端末を失ったときに備えて、復旧コードを発行して安全な場所に保管しておく。
type Props = { recovered: boolean; registered: boolean; onBack: () => void }

export function AccountScreen({ recovered, registered, onBack }: Props) {
  const [passkeys, setPasskeys] = useState<PasskeyInfo[]>([])
  const [message, setMessage] = useState('')
  const [error, setError] = useState('')
  const [remaining, setRemaining] = useState<number | null>(null) // 未使用の復旧コードの個数
  const [newCodes, setNewCodes] = useState<string[] | null>(null) // 発行直後だけ表示するコード

  const load = useCallback(() => api.passkeys().then(setPasskeys).catch(() => setError('取得に失敗しました')), [])
  useEffect(() => { load() }, [load])
  useEffect(() => { api.recoveryCodes().then((r) => setRemaining(r.remaining)).catch(() => {}) }, [])

  async function guarded(action: () => Promise<void>) {
    setError('')
    setMessage('')
    try {
      await action()
    } catch (e) {
      if (e instanceof ValidationError) setError(Object.values(e.errors).flat().join(' / '))
      else if (e instanceof DOMException && e.name === 'NotAllowedError') setError('キャンセルされました')
      else setError('失敗しました。もう一度お試しください')
    }
  }

  const addPasskey = () => guarded(async () => {
    const { options, challenge_token } = await api.passkeyOptions()
    const cred = await navigator.credentials.create({
      publicKey: PublicKeyCredential.parseCreationOptionsFromJSON(options as never),
    }) as PublicKeyCredential
    await api.addPasskey(challenge_token, cred.toJSON())
    setMessage('この端末のパスキーを追加しました')
    await load()
  })

  const remove = (id: number) => guarded(async () => {
    if (!window.confirm('このパスキーを削除しますか？')) return
    await api.removePasskey(id)
    await load()
  })

  // 復旧コードの発行(再発行)。コードは今回の1回しか表示できない
  const issueCodes = () => guarded(async () => {
    if (remaining && !window.confirm('今あるコードは使えなくなります。新しく発行しますか？')) return
    const { codes } = await api.createRecoveryCodes()
    setNewCodes(codes)
    setRemaining(codes.length)
  })

  const copyCodes = () => guarded(async () => {
    await navigator.clipboard.writeText(newCodes!.join('\n'))
    setMessage('コピーしました')
  })

  return (
    <section>
      <button type="button" onClick={onBack}>← 一覧へ</button>
      <h2>アカウント</h2>
      {registered && (
        <p role="status">登録しました。端末を失ったときに備えて、下の「復旧コード」を発行して、安全な場所に保管してください。</p>
      )}
      {recovered && (
        <p role="status">復旧コードでログインしました。次回からパスキーで入れるよう、この端末のパスキーを追加してください。</p>
      )}

      <h3>パスキー（登録済みの端末）</h3>
      <ul>
        {passkeys.map((k) => (
          <li key={k.id}>
            {new Date(k.created_at).toLocaleDateString('ja-JP')} に登録{' '}
            <button type="button" onClick={() => remove(k.id)}>削除</button>
          </li>
        ))}
        {passkeys.length === 0 && <li>パスキーがありません（復旧コードでログインできます）</li>}
      </ul>
      <button type="button" onClick={addPasskey}>この端末のパスキーを追加</button>

      <h3>復旧コード</h3>
      <p>
        パスキーが使えないときに、ユーザー名とコードでログインできます。コードを持っていないと、端末を失ったときにデータを取り戻せません。1つのコードは1回だけ使えます。
        {remaining !== null && ` 現在の残り: ${remaining} 個`}
      </p>
      {remaining === 0 && !newCodes && <p role="alert">復旧コードがありません。発行してください。</p>}
      <p>
      </p>
      <button type="button" onClick={issueCodes}>{remaining ? '復旧コードを再発行' : '復旧コードを発行'}</button>
      {newCodes && (
        <div role="region" aria-label="発行した復旧コード">
          <p><strong>このコードは今しか表示されません。</strong>印刷するか、パスワードマネージャーなど安全な場所に保管してください。</p>
          <ul>{newCodes.map((c) => <li key={c}><code>{c}</code></li>)}</ul>
          <button type="button" onClick={copyCodes}>コピー</button>{' '}
          <button type="button" onClick={() => setNewCodes(null)}>保管したので閉じる</button>
        </div>
      )}

      {message && <p role="status">{message}</p>}
      {error && <p role="alert">{error}</p>}
    </section>
  )
}
