import { render } from 'svelte/server'
import App from './App.svelte'
import ComparePage from './ComparePage.svelte'
import MonitorPage from './MonitorPage.svelte'
import ThemesPage from './ThemesPage.svelte'
import { loadLocale } from './i18n/i18n-util.sync'
import { setLocale } from './i18n/i18n-svelte'
import { i18nObject } from './i18n/i18n-util'
import type { Locales } from './i18n/i18n-types'
import { locales } from './lib/i18n'

export { locales }

export function getHomeMeta(locale: Locales) {
  loadLocale(locale)
  const L = i18nObject(locale)
  return {
    lang: L.meta.lang(),
    title: L.meta.title(),
    description: L.meta.description(),
  }
}

export function getMonitorMeta(locale: Locales = 'en') {
  loadLocale(locale)
  const L = i18nObject(locale)
  return {
    lang: L.meta.lang(),
    title: L.monitor.metaTitle(),
    description: L.monitor.metaDescription(),
  }
}

export function getThemesMeta(locale: Locales = 'en') {
  loadLocale(locale)
  const L = i18nObject(locale)
  return {
    lang: L.meta.lang(),
    title: `${L.themes.storeTitle()} — ServerBox`,
    description: L.themes.storeSubtitle(),
  }
}

export function getCompareMeta(locale: Locales) {
  loadLocale(locale)
  const L = i18nObject(locale)
  return {
    lang: L.meta.lang(),
    title: L.compare.metaTitle(),
    description: L.compare.metaDescription(),
  }
}

export function renderHome(locale: Locales) {
  loadLocale(locale)
  setLocale(locale)
  return render(App, { props: { ssrLocale: locale } })
}

export function renderCompare(locale: Locales) {
  loadLocale(locale)
  setLocale(locale)
  return render(ComparePage, { props: { ssrLocale: locale } })
}

export function renderMonitor(locale: Locales = 'en') {
  loadLocale(locale)
  setLocale(locale)
  return render(MonitorPage, { props: { ssrLocale: locale } })
}

export function renderThemes(locale: Locales = 'en') {
  loadLocale(locale)
  setLocale(locale)
  return render(ThemesPage, { props: { ssrLocale: locale } })
}
