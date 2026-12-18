import { useState } from 'react'
import { api, setToken, ValidationError, type Session } from './api'
import type { User } from './types'

// ログイン画面。パスワードもメールも使わない。
//   ・ふだん: パスキーでログイン
//   ・はじめて: ユーザー名を決めて、パスキーを作成して登録
//   ・端末を失った: パスキーが同期されていればそのまま入れる。同期されていなければ、事前に発行した復旧コードでログイン
// ブラウザの JSON 変換 API (parse...FromJSON / toJSON) を使うので、比較的新しいブラウザが必要。
type Props = { onLoggedIn: (user: User, opts?: { recovered?: boolean; registered?: boolean }) => void }

export function LoginScreen({ onLoggedIn }: Props) {
  const [username, setUsername] = useState('')
  const [recoveryUser, setRecoveryUser] = useState('')
  const [recoveryCode, setRecoveryCode] = useState('')
  const [error, setError] = useState('')
  const [busy, setBusy] = useState(false)

  const supported = typeof window !== 'undefined' && 'PublicKeyCredential' in window

  async function run(action: () => Promise<Session>, opts?: { recovered?: boolean; registered?: boolean }) {
    setError('')
    setBusy(true)
    try {
      const session = await action()
      setToken(session.token)
      onLoggedIn(session.user, opts)
    } catch (e) {
      if (e instanceof ValidationError) setError(Object.values(e.errors).flat().join(' / ') || '入力を確認してください')
      else if (e instanceof DOMException && e.name === 'NotAllowedError') setError('キャンセルされました')
      else if (e instanceof Error && e.message.includes('正しくありません')) setError(e.message)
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
  }, { registered: true })

  const login = () => run(async () => {
    const { options, challenge_token } = await api.loginOptions()
    const cred = await navigator.credentials.get({
      publicKey: PublicKeyCredential.parseRequestOptionsFromJSON(options as never),
    }) as PublicKeyCredential
    return api.login(challenge_token, cred.toJSON())
  })

  // 失敗の理由(ユーザー名違い・コード違い・使用済み)は、サーバーも区別しないので画面でも区別しない
  const recoveryLogin = () => run(
    () => api.recoveryLogin(recoveryUser.trim(), recoveryCode).catch((e) => {
      throw e instanceof Error && e.message.endsWith('401') ? new Error('ユーザー名か復旧コードが正しくありません') : e
    }),
    { recovered: true },
  )

  if (!supported) return <p>このブラウザはパスキーに対応していません。最新の Chrome / Safari / Edge / Firefox をお使いください。</p>

  return (
    <section>
      <h2>ログイン</h2>
      <p>
        <button type="button" onClick={login} disabled={busy}>パスキーでログイン</button>
      </p>

      <h2>はじめての方</h2>
      <p>ユーザー名を決めて、この端末にパスキーを作成します。登録のあと、復旧コードを必ず発行して保管してください。</p>
      <label>
        ユーザー名
        <input value={username} maxLength={20} onChange={(e) => setUsername(e.target.value)} />
      </label>{' '}
      <button type="button" onClick={register} disabled={busy || !username.trim()}>パスキーを作成して登録</button>

      <h2>パスキーが使えない方</h2>
      <p>パスキーが同期されていない端末では、発行しておいた復旧コードで入れます。</p>
      <label>
        ユーザー名（復旧用）
        <input value={recoveryUser} maxLength={20} onChange={(e) => setRecoveryUser(e.target.value)} />
      </label>{' '}
      <label>
        復旧コード
        <input value={recoveryCode} autoComplete="off" onChange={(e) => setRecoveryCode(e.target.value)} />
      </label>{' '}
      <button type="button" onClick={recoveryLogin} disabled={busy || !recoveryUser.trim() || !recoveryCode.trim()}>
        復旧コードでログイン
      </button>
      {error && <p role="alert">{error}</p>}
    </section>
  )
}
