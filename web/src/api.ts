import type { FieldErrors, Pokemon, PokemonInput, SpeciesOption } from './types'

// API の URL。docker compose では環境変数 VITE_API_URL で指定する
const BASE = import.meta.env.VITE_API_URL ?? 'http://localhost:3000'

// 422 (検証エラー) のとき、エラー内容を持たせて throw するための例外
export class ValidationError extends Error {
  errors: FieldErrors
  constructor(errors: FieldErrors) {
    super('validation failed')
    this.errors = errors
  }
}

async function request<T>(path: string, init?: RequestInit): Promise<T> {
  const res = await fetch(`${BASE}${path}`, {
    headers: { 'Content-Type': 'application/json' },
    ...init,
  })
  if (res.status === 422) {
    // Rails 側の検証エラーを React 側で表示できるよう取り出す
    throw new ValidationError((await res.json()).errors)
  }
  if (!res.ok) throw new Error(`API error: ${res.status}`)
  return res.status === 204 ? (undefined as T) : res.json()
}

export type ListQuery = { q: string; type: string; flag: string; sort: string }

export const api = {
  list: ({ q, type, flag, sort }: ListQuery) =>
    request<Pokemon[]>(`/api/pokemons?${new URLSearchParams({ q, type, flag, sort })}`),
  get: (id: number) => request<Pokemon>(`/api/pokemons/${id}`),
  create: (input: PokemonInput) =>
    request<Pokemon>('/api/pokemons', { method: 'POST', body: JSON.stringify({ pokemon: input }) }),
  update: (id: number, input: PokemonInput) =>
    request<Pokemon>(`/api/pokemons/${id}`, { method: 'PATCH', body: JSON.stringify({ pokemon: input }) }),
  remove: (id: number) => request<void>(`/api/pokemons/${id}`, { method: 'DELETE' }),
  species: () => request<SpeciesOption[]>('/api/species'),
}
