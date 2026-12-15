import { render, screen, waitFor } from '@testing-library/react'
import userEvent from '@testing-library/user-event'
import { PokemonForm } from './PokemonForm'

// fetch をモックして、Rails の返事（選択肢・422 エラー）を再現する
function mockFetch(createResponse: { status: number; body: unknown }) {
  globalThis.fetch = vi.fn(async (url: string, init?: RequestInit) => {
    if (String(url).includes('/api/species')) {
      return new Response(JSON.stringify([{ id: 25, name: 'pikachu' }]), { status: 200 })
    }
    if (init?.method === 'POST') {
      return new Response(JSON.stringify(createResponse.body), { status: createResponse.status })
    }
    return new Response('{}', { status: 404 })
  }) as unknown as typeof fetch
}

describe('PokemonForm', () => {
  it('Rails の検証エラー(422)を画面に表示する', async () => {
    mockFetch({ status: 422, body: { errors: { cp: ['は10以上6000以下で入力してください'] } } })
    const user = userEvent.setup()
    render(<PokemonForm onSaved={vi.fn()} onCancel={vi.fn()} />)
    await screen.findByText(/pikachu/)
    await user.selectOptions(screen.getByLabelText('図鑑'), '25')
    await user.click(screen.getByRole('button', { name: '保存' }))
    expect(await screen.findByRole('alert')).toHaveTextContent('10以上6000以下')
  })

  it('保存に成功すると onSaved が呼ばれる', async () => {
    const saved = { id: 1, nickname: null, cp: 10, level: 1, gender: 'unknown', memo: null, species: { id: 25 } }
    mockFetch({ status: 201, body: saved })
    const onSaved = vi.fn()
    const user = userEvent.setup()
    render(<PokemonForm onSaved={onSaved} onCancel={vi.fn()} />)
    await screen.findByText(/pikachu/)
    await user.selectOptions(screen.getByLabelText('図鑑'), '25')
    await user.click(screen.getByRole('button', { name: '保存' }))
    await waitFor(() => expect(onSaved).toHaveBeenCalledWith(saved))
  })
})
