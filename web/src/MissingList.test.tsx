import { render, screen } from '@testing-library/react'
import userEvent from '@testing-library/user-event'
import { afterEach, expect, it, vi } from 'vitest'
import { MissingList } from './MissingList'

const species = [
  { id: 1, name: 'bulbasaur', name_ja: 'フシギダネ', go: true },
  { id: 25, name: 'pikachu', name_ja: 'ピカチュウ', go: true },
  { id: 902, name: 'basculegion', name_ja: 'イダイトウ', go: false },
]
const mine = [{ id: 1, species: { id: 25 } }] // ピカチュウだけ所持

afterEach(() => vi.restoreAllMocks())

it('持っていないポケモンだけを表示し、GO未実装は切り替えで出し入れできる', async () => {
  globalThis.fetch = vi.fn(async (url: RequestInfo | URL) =>
    new Response(JSON.stringify(String(url).includes('/api/species') ? species : mine), { status: 200 })) as unknown as typeof fetch
  render(<MissingList />)
  expect(await screen.findByText('フシギダネ')).toBeInTheDocument()
  expect(screen.queryByText('ピカチュウ')).not.toBeInTheDocument() // 所持済み
  expect(screen.queryByText('イダイトウ')).not.toBeInTheDocument() // GO 未実装
  expect(screen.getByText(/所持 1 \/ 2 種/)).toBeInTheDocument()

  await userEvent.click(screen.getByLabelText('ポケモンGO未実装を除く'))
  expect(screen.getByText('イダイトウ')).toBeInTheDocument()
})
