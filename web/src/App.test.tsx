import { render, screen } from '@testing-library/react'
import { beforeEach, expect, it, vi } from 'vitest'
import App from './App'

beforeEach(() => {
  localStorage.clear()
  vi.stubGlobal('PublicKeyCredential', class {})
})

it('未ログインならログイン画面だけ表示する', () => {
  render(<App />)
  expect(screen.getByRole('button', { name: 'パスキーでログイン' })).toBeInTheDocument()
  expect(screen.getByRole('button', { name: 'パスキーを作成して登録' })).toBeInTheDocument()
  expect(screen.queryByText('ログアウト')).not.toBeInTheDocument()
})
