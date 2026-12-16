import { useEffect, useState } from 'react'
import { api, getToken, setToken, setUnauthorizedHandler } from './api'
import { AccountScreen } from './AccountScreen'
import { LoginScreen } from './LoginScreen'
import { PokemonDetail } from './PokemonDetail'
import { PokemonForm } from './PokemonForm'
import { MissingList } from './MissingList'
import { PokemonList } from './PokemonList'
import type { Pokemon, User } from './types'

// 画面は「どれを表示中か」の状態1つで切り替える（学習用に React Router は使わない）
type View =
  | { name: 'list' }
  | { name: 'new' }
  | { name: 'missing' }
  | { name: 'account'; recovered: boolean }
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
  if (!user) return <main><h1>所持ポケモン管理</h1><LoginScreen onLoggedIn={(u, opts) => {
    setUser(u)
    // メールで復旧ログインしたら、すぐ新しい端末のパスキー追加を促す
    setView(opts?.recovered ? { name: 'account', recovered: true } : { name: 'list' })
  }} /></main>

  return (
    <main>
      <h1>所持ポケモン管理</h1>
      <p>
        {user.username} さん{' '}
        <button type="button" onClick={() => setView({ name: 'account', recovered: false })}>アカウント</button>{' '}
        <button type="button" onClick={logout}>ログアウト</button>
      </p>
      {!user.email && view.name !== 'account' && (
        <p role="status">復旧用のメールアドレスが未登録です。端末を失うとデータにアクセスできなくなるため、<button type="button" onClick={() => setView({ name: 'account', recovered: false })}>メールを登録する</button></p>
      )}
      {(view.name === 'list' || view.name === 'missing') && (
        <nav>
          <button type="button" disabled={view.name === 'list'} onClick={toList}>所持ポケモン</button>
          <button type="button" disabled={view.name === 'missing'} onClick={() => setView({ name: 'missing' })}>持っていない図鑑</button>
        </nav>
      )}
      {view.name === 'account' && (
        <AccountScreen user={user} recovered={view.recovered} onUserChanged={setUser} onBack={toList} />
      )}
      {view.name === 'missing' && <MissingList />}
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
