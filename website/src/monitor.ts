import { hydrate, mount } from 'svelte'
import './app.css'
import MonitorPage from './MonitorPage.svelte'

const target = document.getElementById('app')

if (!target) {
  throw new Error('ServerBox Monitor mount target #app was not found')
}

export default target.firstElementChild
  ? hydrate(MonitorPage, { target })
  : mount(MonitorPage, { target })
