import { defineConfig } from 'vite'
import { svelte } from '@sveltejs/vite-plugin-svelte'
import tailwindcss from '@tailwindcss/vite'
import path from 'node:path'
import { fileURLToPath } from 'node:url'
import { storeData } from './store-data.js'

const __dirname = path.dirname(fileURLToPath(import.meta.url))

const localizedHomePaths = new Set(['/zh', '/ja', '/ko', '/kr', '/fr', '/it', '/es'])
const localizedComparePaths = new Set(['/zh/compare', '/ja/compare', '/ko/compare', '/kr/compare', '/fr/compare', '/it/compare', '/es/compare'])

function devLocaleFallback() {
  return {
    name: 'dev-locale-fallback',
    configureServer(server) {
      server.middlewares.use((req, _res, next) => {
        if (req.url) {
          const clean = req.url.split('?')[0].replace(/\/+$/, '')
          if (localizedHomePaths.has(clean)) {
            req.url = '/index.html'
          } else if (localizedComparePaths.has(clean)) {
            req.url = '/compare/index.html'
          }
        }
        next()
      })
    },
  }
}

// https://vite.dev/config/
export default defineConfig({
  // `virtual:store`: the themes (and plugins) in ../store, for their sections.
  plugins: [tailwindcss(), svelte(), storeData(path.resolve(__dirname, '../store')), devLocaleFallback()],
  // The site, the theme store at /themes/, and ServerBox Monitor at /monitor/.
  build: {
    rollupOptions: {
      input: {
        main: path.resolve(__dirname, 'index.html'),
        compare: path.resolve(__dirname, 'compare/index.html'),
        themes: path.resolve(__dirname, 'themes/index.html'),
        monitor: path.resolve(__dirname, 'monitor/index.html'),
      },
    },
  },
  resolve: {
    alias: {
      $lib: path.resolve(__dirname, 'src/lib'),
    },
  },
})
