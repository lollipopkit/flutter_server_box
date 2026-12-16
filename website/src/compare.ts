import { hydrate, mount } from 'svelte'
import './app.css'
import ComparePage from './ComparePage.svelte'

const target = document.getElementById('app')

if (!target) {
  throw new Error('Compare mount target #app was not found')
}

export default target.firstElementChild
  ? hydrate(ComparePage, { target })
  : mount(ComparePage, { target })
