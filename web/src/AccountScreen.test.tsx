import { render, screen } from '@testing-library/react'
import userEvent from '@testing-library/user-event'
import { beforeEach, expect, it, vi } from 'vitest'
import { AccountScreen } from './AccountScreen'

beforeEach(() => {
  localStorage.clear()
  vi.stubGlobal('PublicKeyCredential', class {})
  globalThis.fetch = vi.fn(async () =>
    new Response(JSON.stringify([{ id: 1, created_at: '2026-12-16T00:00:00Z' }]), { status: 200 })) as unknown as typeof fetch
})

it('メール未登録なら登録を促し、パスキー一覧を表示する', async () => {
  render(<AccountScreen user={{ id: 1, username: 'taro', email: null }} recovered={false} onUserChanged={vi.fn()} onBack={vi.fn()} />)
  expect(screen.getByText(/端末を失ってもデータを復旧できます/)).toBeInTheDocument()
  expect(await screen.findByRole('button', { name: '削除' })).toBeInTheDocument()
})

it('メールで復旧ログインした直後は、パスキー追加を促す', () => {
  render(<AccountScreen user={{ id: 1, username: 'taro', email: 'taro@example.com' }} recovered onUserChanged={vi.fn()} onBack={vi.fn()} />)
  expect(screen.getByRole('status')).toHaveTextContent('パスキーを追加してください')
  expect(screen.getByText('taro@example.com')).toBeInTheDocument()
})

it('パスキー削除は確認ダイアログでキャンセルすると API を呼ばない', async () => {
  vi.spyOn(window, 'confirm').mockReturnValue(false)
  render(<AccountScreen user={{ id: 1, username: 'taro', email: 'taro@example.com' }} recovered={false} onUserChanged={vi.fn()} onBack={vi.fn()} />)
  await userEvent.click(await screen.findByRole('button', { name: '削除' }))
  const calls = vi.mocked(globalThis.fetch).mock.calls.filter(([, init]) => (init as RequestInit | undefined)?.method === 'DELETE')
  expect(calls).toHaveLength(0)
})

// 復旧コード API のモック: GET は残り個数、POST は発行したコード。それ以外(パスキー一覧など)は空配列
function mockApi(remaining: number, codes: string[] = []) {
  globalThis.fetch = vi.fn(async (url: RequestInfo | URL, init?: RequestInit) => {
    if (!String(url).endsWith('/api/recovery_codes')) return new Response('[]', { status: 200 })
    return init?.method === 'POST'
      ? new Response(JSON.stringify({ codes }), { status: 201 })
      : new Response(JSON.stringify({ remaining }), { status: 200 })
  }) as unknown as typeof fetch
}

it('復旧コードを発行すると一度だけ表示され、閉じると消える', async () => {
  mockApi(0, ['ABCDE-FGHJK', 'LMNPQ-RSTUV'])
  render(<AccountScreen user={{ id: 1, username: 'taro', email: null }} recovered={false} onUserChanged={vi.fn()} onBack={vi.fn()} />)
  await userEvent.click(await screen.findByRole('button', { name: '復旧コードを発行' }))
  expect(await screen.findByText('ABCDE-FGHJK')).toBeInTheDocument()
  expect(screen.getByText(/今しか表示されません/)).toBeInTheDocument()

  await userEvent.click(screen.getByRole('button', { name: '保管したので閉じる' }))
  expect(screen.queryByText('ABCDE-FGHJK')).not.toBeInTheDocument()
  expect(screen.getByText(/現在の残り: 2 個/)).toBeInTheDocument() // 残り個数だけ表示が残る
})

it('復旧コードの再発行は確認ダイアログでキャンセルすると発行しない', async () => {
  vi.spyOn(window, 'confirm').mockReturnValue(false)
  mockApi(7)
  render(<AccountScreen user={{ id: 1, username: 'taro', email: null }} recovered={false} onUserChanged={vi.fn()} onBack={vi.fn()} />)
  await userEvent.click(await screen.findByRole('button', { name: '復旧コードを再発行' }))
  const posts = vi.mocked(globalThis.fetch).mock.calls.filter(([, init]) => (init as RequestInit | undefined)?.method === 'POST')
  expect(posts).toHaveLength(0)
})
