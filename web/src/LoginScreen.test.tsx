import { render, screen, waitFor } from '@testing-library/react'
import userEvent from '@testing-library/user-event'
import { beforeEach, expect, it, vi } from 'vitest'
import { LoginScreen } from './LoginScreen'

// URL ごとに Rails の返事を差し替える fetch モック
function mockApi(routes: Record<string, { status?: number; body?: unknown }>) {
  const fn = vi.fn(async (url: string, _init?: RequestInit) => {
    const path = new URL(String(url)).pathname
    const r = routes[path]
    if (!r) return new Response('{}', { status: 404 })
    return new Response(r.status === 204 ? null : JSON.stringify(r.body ?? {}), { status: r.status ?? 200 })
  })
  globalThis.fetch = fn as unknown as typeof fetch
  return fn
}

const user = { id: 1, username: 'taro', email: 'taro@example.com' }

beforeEach(() => {
  localStorage.clear()
  vi.stubGlobal('PublicKeyCredential', class {})
})

async function enterEmailAndCode(u: ReturnType<typeof userEvent.setup>) {
  await u.type(screen.getByLabelText('メールアドレス'), 'taro@example.com')
  await u.click(screen.getByRole('button', { name: '確認コードを送る' }))
  await u.type(await screen.findByLabelText('確認コード'), '123456')
  await u.click(screen.getByRole('button', { name: '確認する' }))
}

it('登録済みメールなら、確認後に自動でログインする(復旧)', async () => {
  mockApi({
    '/api/auth/email_code': { status: 204 },
    '/api/auth/email_verify': { body: { email_token: 'tok', account_exists: true } },
    '/api/auth/email_login': { body: { token: 'session', user } },
  })
  const onLoggedIn = vi.fn()
  render(<LoginScreen onLoggedIn={onLoggedIn} />)
  await enterEmailAndCode(userEvent.setup())
  await waitFor(() => expect(onLoggedIn).toHaveBeenCalledWith(user, { recovered: true }))
  expect(localStorage.getItem('session_token')).toBe('session')
})

it('未登録メールなら、ユーザー名入力(新規登録の続き)に進む', async () => {
  mockApi({
    '/api/auth/email_code': { status: 204 },
    '/api/auth/email_verify': { body: { email_token: 'tok', account_exists: false } },
  })
  const onLoggedIn = vi.fn()
  render(<LoginScreen onLoggedIn={onLoggedIn} />)
  await enterEmailAndCode(userEvent.setup())
  expect(await screen.findByLabelText('ユーザー名')).toBeInTheDocument()
  expect(screen.getByRole('button', { name: 'パスキーを作成して登録' })).toBeDisabled() // 名前が空の間は押せない
  expect(onLoggedIn).not.toHaveBeenCalled()
})

it('コードが違うとエラーを表示する', async () => {
  mockApi({
    '/api/auth/email_code': { status: 204 },
    '/api/auth/email_verify': { status: 422, body: { errors: { code: ['確認コードが正しくないか、期限切れです'] } } },
  })
  render(<LoginScreen onLoggedIn={vi.fn()} />)
  await enterEmailAndCode(userEvent.setup())
  expect(await screen.findByRole('alert')).toHaveTextContent('確認コードが正しくない')
})

it('復旧コードでログインでき、復旧扱いでアカウント画面へ進む', async () => {
  const fn = mockApi({ '/api/auth/recovery_login': { body: { token: 't', user } } })
  const onLoggedIn = vi.fn()
  const u = userEvent.setup()
  render(<LoginScreen onLoggedIn={onLoggedIn} />)
  await u.type(screen.getByLabelText('ユーザー名（復旧用）'), 'taro')
  await u.type(screen.getByLabelText('復旧コード'), 'abcde-fghjk')
  await u.click(screen.getByRole('button', { name: '復旧コードでログイン' }))

  await waitFor(() => expect(onLoggedIn).toHaveBeenCalledWith(user, { recovered: true }))
  expect(JSON.parse(String(fn.mock.calls[0][1]?.body))).toEqual({ username: 'taro', code: 'abcde-fghjk' })
})

it('復旧コードが違うとエラーを表示し、ログインしない', async () => {
  mockApi({ '/api/auth/recovery_login': { status: 401, body: { error: 'x' } } })
  const onLoggedIn = vi.fn()
  const u = userEvent.setup()
  render(<LoginScreen onLoggedIn={onLoggedIn} />)
  await u.type(screen.getByLabelText('ユーザー名（復旧用）'), 'taro')
  await u.type(screen.getByLabelText('復旧コード'), 'wrong')
  await u.click(screen.getByRole('button', { name: '復旧コードでログイン' }))
  expect(await screen.findByRole('alert')).toHaveTextContent('ユーザー名か復旧コードが正しくありません')
  expect(onLoggedIn).not.toHaveBeenCalled()
})
