import { hydrate, mount } from 'svelte'
import './app.css'
import App from './App.svelte'

const target = document.getElementById('app')

if (!target) {
  throw new Error('App mount target #app was not found')
}

const app = target.firstElementChild
  ? hydrate(App, { target })
  : mount(App, { target })

export default app
