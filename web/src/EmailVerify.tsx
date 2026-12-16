import { useState } from 'react'
import { api, ValidationError, type EmailVerified } from './api'

// メールアドレスの本人確認 (確認コードを送る → コードを入力する)。
// 新規登録・復旧(端末紛失)・メール登録で共通して使う。
type Props = {
  buttonLabel?: string
  onVerified: (email: string, result: EmailVerified) => void
}

export function EmailVerify({ buttonLabel = '確認コードを送る', onVerified }: Props) {
  const [email, setEmail] = useState('')
  const [code, setCode] = useState('')
  const [sent, setSent] = useState(false)
  const [error, setError] = useState('')
  const [busy, setBusy] = useState(false)

  async function guarded(action: () => Promise<void>) {
    setError('')
    setBusy(true)
    try {
      await action()
    } catch (e) {
      if (e instanceof ValidationError) setError(Object.values(e.errors).flat().join(' / '))
      else setError(e instanceof Error && e.message.includes('429') ? '送信が多すぎます。1分ほど待ってからお試しください' : '失敗しました。もう一度お試しください')
    } finally {
      setBusy(false)
    }
  }

  const send = () => guarded(async () => {
    await api.emailCode(email.trim())
    setSent(true)
  })
  const verify = () => guarded(async () => onVerified(email.trim(), await api.emailVerify(email.trim(), code.trim())))

  return (
    <div>
      <label>
        メールアドレス
        <input type="email" value={email} disabled={sent} autoComplete="email" onChange={(e) => setEmail(e.target.value)} />
      </label>
      {!sent && (
        <p><button type="button" onClick={send} disabled={busy || !email.trim()}>{buttonLabel}</button></p>
      )}
      {sent && (
        <>
          <p>{email} に6桁の確認コードを送りました（10分間有効）。</p>
          <label>
            確認コード
            <input inputMode="numeric" maxLength={6} value={code} autoComplete="one-time-code" onChange={(e) => setCode(e.target.value)} />
          </label>
          <p>
            <button type="button" onClick={verify} disabled={busy || code.trim().length !== 6}>確認する</button>{' '}
            <button type="button" onClick={() => { setSent(false); setCode(''); setError('') }}>メールアドレスを直す</button>
          </p>
        </>
      )}
      {error && <p role="alert">{error}</p>}
    </div>
  )
}
