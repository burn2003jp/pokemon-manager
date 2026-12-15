import { useEffect, useState } from 'react'
import { api, getToken, setToken, setUnauthorizedHandler } from './api'
import { LoginScreen } from './LoginScreen'
import { PokemonDetail } from './PokemonDetail'
import { PokemonForm } from './PokemonForm'
import { PokemonList } from './PokemonList'
import type { Pokemon, User } from './types'

// 画面は「どれを表示中か」の状態1つで切り替える（学習用に React Router は使わない）
type View =
  | { name: 'list' }
  | { name: 'new' }
  | { name: 'detail'; pokemon: Pokemon }
  | { name: 'edit'; pokemon: Pokemon }

export default function App() {
  const [view, setView] = useState<View>({ name: 'list' })
  const toList = () => setView({ name: 'list' })
  const [user, setUser] = useState<User | null>(null)
  const [checking, setChecking] = useState(() => !!getToken()) // 保存済みトークンの確認中

  const logout = () => { setToken(null); setUser(null); setView({ name: 'list' }) }

  useEffect(() => {
    setUnauthorizedHandler(logout)
    if (getToken()) api.me().then(setUser).catch(() => setToken(null)).finally(() => setChecking(false))
  }, [])

  if (checking) return <main><p>読み込み中...</p></main>
  if (!user) return <main><h1>所持ポケモン管理</h1><LoginScreen onLoggedIn={setUser} /></main>

  return (
    <main>
      <h1>所持ポケモン管理</h1>
      <p>{user.username} さん <button type="button" onClick={logout}>ログアウト</button></p>
      {view.name === 'list' && (
        <PokemonList onNew={() => setView({ name: 'new' })} onSelect={(pokemon) => setView({ name: 'detail', pokemon })} />
      )}
      {view.name === 'new' && (
        <PokemonForm onCancel={toList} onSaved={(pokemon) => setView({ name: 'detail', pokemon })} />
      )}
      {view.name === 'detail' && (
        <PokemonDetail pokemon={view.pokemon} onBack={toList} onDeleted={toList}
          onEdit={() => setView({ name: 'edit', pokemon: view.pokemon })} />
      )}
      {view.name === 'edit' && (
        <PokemonForm initial={view.pokemon} onCancel={() => setView({ name: 'detail', pokemon: view.pokemon })}
          onSaved={(pokemon) => setView({ name: 'detail', pokemon })} />
      )}
    </main>
  )
}
