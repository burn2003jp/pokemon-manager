import type { FieldErrors, PasskeyInfo, Pokemon, PokemonInput, SpeciesOption, User } from './types'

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

// ログイン後に発行されるトークン。リロードしても維持するため localStorage に保存する
const TOKEN_KEY = 'session_token'
export const getToken = () => localStorage.getItem(TOKEN_KEY)
export const setToken = (token: string | null) =>
  token ? localStorage.setItem(TOKEN_KEY, token) : localStorage.removeItem(TOKEN_KEY)

// トークンが無効・期限切れ(401)になったときに呼ばれる (App がログイン画面に戻す)
let onUnauthorized: () => void = () => {}
export const setUnauthorizedHandler = (fn: () => void) => { onUnauthorized = fn }

async function request<T>(path: string, init?: RequestInit): Promise<T> {
  const token = getToken()
  const res = await fetch(`${BASE}${path}`, {
    headers: { 'Content-Type': 'application/json', ...(token ? { Authorization: `Bearer ${token}` } : {}) },
    ...init,
  })
  if (res.status === 401 && token && !path.startsWith('/api/auth/')) {
    setToken(null)
    onUnauthorized()
  }
  if (res.status === 422) {
    // Rails 側の検証エラーを React 側で表示できるよう取り出す
    throw new ValidationError((await res.json()).errors)
  }
  if (!res.ok) throw new Error(`API error: ${res.status}`)
  return res.status === 204 ? (undefined as T) : res.json()
}

export type ListQuery = { q: string; type: string; flag: string; sort: string }

export type Session = { token: string; user: User }
export type EmailVerified = { email_token: string; account_exists: boolean }
export type CeremonyOptions = { options: Record<string, unknown>; challenge_token: string }

export type GoDexInfo = { updated_at: string | null; count: number; refreshed?: boolean }

export const api = {
  goDex: () => request<GoDexInfo>('/api/go_dex'),
  refreshGoDex: () => request<GoDexInfo>('/api/go_dex/refresh', { method: 'POST' }),
  me: () => request<User>('/api/me'),
  // --- メール本人確認 (登録・復旧で共通) ---
  emailCode: (email: string) =>
    request<void>('/api/auth/email_code', { method: 'POST', body: JSON.stringify({ email }) }),
  emailVerify: (email: string, code: string) =>
    request<EmailVerified>('/api/auth/email_verify', { method: 'POST', body: JSON.stringify({ email, code }) }),
  emailLogin: (email_token: string) =>
    request<Session>('/api/auth/email_login', { method: 'POST', body: JSON.stringify({ email_token }) }),
  // --- 復旧コード (メールを使わない復旧手段) ---
  recoveryLogin: (username: string, code: string) =>
    request<Session>('/api/auth/recovery_login', { method: 'POST', body: JSON.stringify({ username, code }) }),
  recoveryCodes: () => request<{ remaining: number }>('/api/recovery_codes'),
  createRecoveryCodes: () => request<{ codes: string[] }>('/api/recovery_codes', { method: 'POST' }),
  // --- パスキーでの新規登録 (本人確認済みメールが必要) ---
  registerOptions: (email_token: string, username: string) =>
    request<CeremonyOptions>('/api/auth/register_options', { method: 'POST', body: JSON.stringify({ email_token, username }) }),
  register: (challenge_token: string, credential: unknown) =>
    request<Session>('/api/auth/register', { method: 'POST', body: JSON.stringify({ challenge_token, credential }) }),
  // --- アカウント管理 (ログイン後) ---
  setEmail: (email_token: string) =>
    request<User>('/api/me/email', { method: 'POST', body: JSON.stringify({ email_token }) }),
  passkeys: () => request<PasskeyInfo[]>('/api/passkeys'),
  passkeyOptions: () => request<CeremonyOptions>('/api/passkeys/options', { method: 'POST' }),
  addPasskey: (challenge_token: string, credential: unknown) =>
    request<PasskeyInfo>('/api/passkeys', { method: 'POST', body: JSON.stringify({ challenge_token, credential }) }),
  removePasskey: (id: number) => request<void>(`/api/passkeys/${id}`, { method: 'DELETE' }),
  loginOptions: () => request<CeremonyOptions>('/api/auth/login_options', { method: 'POST' }),
  login: (challenge_token: string, credential: unknown) =>
    request<Session>('/api/auth/login', { method: 'POST', body: JSON.stringify({ challenge_token, credential }) }),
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
