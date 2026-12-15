import { render, screen } from '@testing-library/react'
import userEvent from '@testing-library/user-event'
import { PokemonList } from './PokemonList'

const pika = { id: 1, nickname: 'ピカ', cp: 1234, level: 30, iv_attack: 15, iv_defense: 15, iv_stamina: 15, iv_percent: 100,
  gender: 'male', shiny: true, lucky: false, shadow: false, fast_move: null, charged_move: null, memo: null,
  species: { id: 25, name: 'pikachu', name_ja: 'ピカチュウ', types: ['electric'], image_url: 'x.png' } }

describe('PokemonList', () => {
  beforeEach(() => {
    globalThis.fetch = vi.fn(async () => new Response(JSON.stringify([pika]), { status: 200 })) as unknown as typeof fetch
  })

  it('一覧を表示する', async () => {
    render(<PokemonList onSelect={vi.fn()} onNew={vi.fn()} />)
    expect(await screen.findByText('ピカ')).toBeInTheDocument()
    expect(screen.getByText(/CP1234/)).toBeInTheDocument()
    expect(screen.getByText(/IV 100%/)).toBeInTheDocument()
  })

  it('検索すると q 付きで API を呼ぶ', async () => {
    const user = userEvent.setup()
    render(<PokemonList onSelect={vi.fn()} onNew={vi.fn()} />)
    await screen.findByText('ピカ')
    await user.type(screen.getByLabelText('検索'), 'x')
    expect(vi.mocked(globalThis.fetch)).toHaveBeenLastCalledWith(expect.stringContaining('q=x'), expect.anything())
  })
})
