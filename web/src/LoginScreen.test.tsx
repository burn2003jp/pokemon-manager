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

const user = { id: 1, username: 'taro' }

beforeEach(() => {
  localStorage.clear()
  vi.stubGlobal('PublicKeyCredential', class {})
})

it('ユーザー名だけで登録でき、登録直後の画面(復旧コード発行を促す)へ進む', async () => {
  const fn = mockApi({
    '/api/auth/register_options': { body: { options: {}, challenge_token: 'c' } },
    '/api/auth/register': { status: 201, body: { token: 't', user } },
  })
  vi.stubGlobal('PublicKeyCredential', Object.assign(class {}, { parseCreationOptionsFromJSON: () => ({}) }))
  vi.stubGlobal('navigator', { credentials: { create: async () => ({ toJSON: () => ({ id: 'cred' }) }) } })
  const onLoggedIn = vi.fn()
  const u = userEvent.setup()
  render(<LoginScreen onLoggedIn={onLoggedIn} />)
  expect(screen.getByRole('button', { name: 'パスキーを作成して登録' })).toBeDisabled() // 名前が空のうちは押せない
  await u.type(screen.getByLabelText('ユーザー名'), 'taro')
  await u.click(screen.getByRole('button', { name: 'パスキーを作成して登録' }))

  await waitFor(() => expect(onLoggedIn).toHaveBeenCalledWith(user, { registered: true }))
  expect(JSON.parse(String(fn.mock.calls[0][1]?.body))).toEqual({ username: 'taro' })
})

it('メールアドレスの入力欄は無い', () => {
  render(<LoginScreen onLoggedIn={vi.fn()} />)
  expect(screen.queryByLabelText('メールアドレス')).not.toBeInTheDocument()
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
