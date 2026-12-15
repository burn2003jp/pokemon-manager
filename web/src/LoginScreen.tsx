import { useState } from 'react'
import { api, setToken, type Session } from './api'
import { ValidationError } from './api'
import type { User } from './types'

// パスキー(WebAuthn)での新規登録・ログイン画面。パスワードは使わない。
// ブラウザの JSON 変換 API (parse...FromJSON / toJSON) を使うので、比較的新しいブラウザが必要。
type Props = { onLoggedIn: (user: User) => void }

export function LoginScreen({ onLoggedIn }: Props) {
  const [username, setUsername] = useState('')
  const [error, setError] = useState('')
  const [busy, setBusy] = useState(false)

  const supported = typeof window !== 'undefined' && 'PublicKeyCredential' in window

  async function run(action: () => Promise<Session>) {
    setError('')
    setBusy(true)
    try {
      const session = await action()
      setToken(session.token)
      onLoggedIn(session.user)
    } catch (e) {
      if (e instanceof ValidationError) setError(Object.values(e.errors).flat().join(' / ') || '入力を確認してください')
      else if (e instanceof DOMException && e.name === 'NotAllowedError') setError('キャンセルされました')
      else setError('失敗しました。もう一度お試しください')
    } finally {
      setBusy(false)
    }
  }

  const register = () => run(async () => {
    const { options, challenge_token } = await api.registerOptions(username.trim())
    const cred = await navigator.credentials.create({
      publicKey: PublicKeyCredential.parseCreationOptionsFromJSON(options as never),
    }) as PublicKeyCredential
    return api.register(challenge_token, cred.toJSON())
  })

  const login = () => run(async () => {
    const { options, challenge_token } = await api.loginOptions()
    const cred = await navigator.credentials.get({
      publicKey: PublicKeyCredential.parseRequestOptionsFromJSON(options as never),
    }) as PublicKeyCredential
    return api.login(challenge_token, cred.toJSON())
  })

  if (!supported) return <p>このブラウザはパスキーに対応していません。最新の Chrome / Safari / Edge / Firefox をお使いください。</p>

  return (
    <section>
      <h2>ログイン</h2>
      <p>
        <button type="button" onClick={login} disabled={busy}>パスキーでログイン</button>
      </p>
      <h2>はじめての方</h2>
      <label>
        ユーザー名
        <input value={username} maxLength={20} onChange={(e) => setUsername(e.target.value)} />
      </label>
      <button type="button" onClick={register} disabled={busy || !username.trim()}>パスキーを作成して登録</button>
      {error && <p role="alert">{error}</p>}
    </section>
  )
}
