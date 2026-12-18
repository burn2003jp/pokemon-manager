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

it('復旧コードが1つも無ければ発行を促し、パスキー一覧を表示する', async () => {
  mockApi(0)
  render(<AccountScreen recovered={false} registered={false} onBack={vi.fn()} />)
  expect(await screen.findByRole('alert')).toHaveTextContent('復旧コードがありません')
  expect(await screen.findByRole('button', { name: '削除' })).toBeInTheDocument()
})

it('登録した直後は復旧コードの発行を促す', async () => {
  mockApi(0)
  render(<AccountScreen recovered={false} registered onBack={vi.fn()} />)
  expect(screen.getByRole('status')).toHaveTextContent('復旧コード')
})

it('復旧コードでログインした直後は、パスキー追加を促す', () => {
  mockApi(5)
  render(<AccountScreen recovered registered={false} onBack={vi.fn()} />)
  expect(screen.getByRole('status')).toHaveTextContent('パスキーを追加してください')
})

it('パスキー削除は確認ダイアログでキャンセルすると API を呼ばない', async () => {
  vi.spyOn(window, 'confirm').mockReturnValue(false)
  render(<AccountScreen recovered={false} registered={false} onBack={vi.fn()} />)
  await userEvent.click(await screen.findByRole('button', { name: '削除' }))
  const calls = vi.mocked(globalThis.fetch).mock.calls.filter(([, init]) => (init as RequestInit | undefined)?.method === 'DELETE')
  expect(calls).toHaveLength(0)
})

// API のモック: 復旧コードは GET が残り個数・POST が発行したコード。パスキー一覧は1件。それ以外は空配列
function mockApi(remaining: number, codes: string[] = []) {
  globalThis.fetch = vi.fn(async (url: RequestInfo | URL, init?: RequestInit) => {
    if (String(url).endsWith('/api/passkeys')) return new Response(JSON.stringify([{ id: 1, created_at: '2026-12-16T00:00:00Z' }]), { status: 200 })
    if (!String(url).endsWith('/api/recovery_codes')) return new Response('[]', { status: 200 })
    return init?.method === 'POST'
      ? new Response(JSON.stringify({ codes }), { status: 201 })
      : new Response(JSON.stringify({ remaining }), { status: 200 })
  }) as unknown as typeof fetch
}

it('復旧コードを発行すると一度だけ表示され、閉じると消える', async () => {
  mockApi(0, ['ABCDE-FGHJK', 'LMNPQ-RSTUV'])
  render(<AccountScreen recovered={false} registered={false} onBack={vi.fn()} />)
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
  render(<AccountScreen recovered={false} registered={false} onBack={vi.fn()} />)
  await userEvent.click(await screen.findByRole('button', { name: '復旧コードを再発行' }))
  const posts = vi.mocked(globalThis.fetch).mock.calls.filter(([, init]) => (init as RequestInit | undefined)?.method === 'POST')
  expect(posts).toHaveLength(0)
})
