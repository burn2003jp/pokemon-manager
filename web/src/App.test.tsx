import { render, screen } from '@testing-library/react'
import { beforeEach, expect, it, vi } from 'vitest'
import App from './App'

beforeEach(() => {
  localStorage.clear()
  vi.stubGlobal('PublicKeyCredential', class {})
})

it('未ログインならログイン画面(パスキー + 復旧コード)だけ表示する', () => {
  render(<App />)
  expect(screen.getByRole('button', { name: 'パスキーでログイン' })).toBeInTheDocument()
  expect(screen.getByRole('button', { name: '復旧コードでログイン' })).toBeInTheDocument()
  expect(screen.queryByText('ログアウト')).not.toBeInTheDocument()
})
