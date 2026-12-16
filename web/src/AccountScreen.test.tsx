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
