import react from '@vitejs/plugin-react'
import { defineConfig } from 'vitest/config'

export default defineConfig({
  plugins: [react()],
  server: { watch: { usePolling: true } }, // Docker(Mac) 上でファイル変更を検知するため
  test: { environment: 'jsdom', globals: true, setupFiles: './src/setupTests.ts' },
})
