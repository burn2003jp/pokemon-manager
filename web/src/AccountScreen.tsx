import { useCallback, useEffect, useState } from 'react'
import { api, ValidationError } from './api'
import { EmailVerify } from './EmailVerify'
import type { PasskeyInfo, User } from './types'

// アカウント画面: 復旧用メールの登録と、パスキー(端末)の追加・削除。
// 「メール + パスキー」を両方そろえておくと、端末を失ってもメールで復旧できる。
type Props = { user: User; recovered: boolean; onUserChanged: (u: User) => void; onBack: () => void }

export function AccountScreen({ user, recovered, onUserChanged, onBack }: Props) {
  const [passkeys, setPasskeys] = useState<PasskeyInfo[]>([])
  const [message, setMessage] = useState('')
  const [error, setError] = useState('')
  const [changingEmail, setChangingEmail] = useState(false)

  const load = useCallback(() => api.passkeys().then(setPasskeys).catch(() => setError('取得に失敗しました')), [])
  useEffect(() => { load() }, [load])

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

  return (
    <section>
      <button type="button" onClick={onBack}>← 一覧へ</button>
      <h2>アカウント</h2>
      {recovered && (
        <p role="status">メールでログインしました。次回からパスキーで入れるよう、この端末のパスキーを追加してください。</p>
      )}

      <h3>復旧用メールアドレス</h3>
      {user.email && !changingEmail ? (
        <p>{user.email} <button type="button" onClick={() => setChangingEmail(true)}>変更</button></p>
      ) : (
        <>
          {!user.email && <p>メールを登録すると、端末を失ってもデータを復旧できます。</p>}
          <EmailVerify buttonLabel="確認コードを送って登録" onVerified={(_email, result) => guarded(async () => {
            onUserChanged(await api.setEmail(result.email_token))
            setChangingEmail(false)
            setMessage('メールアドレスを登録しました')
          })} />
        </>
      )}

      <h3>パスキー（登録済みの端末）</h3>
      <ul>
        {passkeys.map((k) => (
          <li key={k.id}>
            {new Date(k.created_at).toLocaleDateString('ja-JP')} に登録{' '}
            <button type="button" onClick={() => remove(k.id)}>削除</button>
          </li>
        ))}
        {passkeys.length === 0 && <li>パスキーがありません（メールでログインできます）</li>}
      </ul>
      <button type="button" onClick={addPasskey}>この端末のパスキーを追加</button>

      {message && <p role="status">{message}</p>}
      {error && <p role="alert">{error}</p>}
    </section>
  )
}
