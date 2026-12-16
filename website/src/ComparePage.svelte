<script>
  import { onMount } from 'svelte'
  import { Button } from '@serverbox/webui'
  import { ExternalLink } from '@lucide/svelte'
  import LL, { setLocale } from './i18n/i18n-svelte'
  import { loadLocale } from './i18n/i18n-util.sync'
  import {
    compareHref,
    docsHref,
    getInitialLocale,
    getLocaleFromPath,
    homeHref,
    locales,
    normalizeLocale,
    persistUserLocale,
    rememberSessionLocale,
    stripLangQuery,
  } from './lib/i18n'

  let { ssrLocale = undefined } = $props()

  const pathLocale = typeof window !== 'undefined' ? getLocaleFromPath(window.location.pathname) : undefined
  // svelte-ignore state_referenced_locally
  const initialLocale = ssrLocale ?? pathLocale ?? 'en'
  loadLocale(initialLocale)
  setLocale(initialLocale)
  let locale = $state(initialLocale)

  function applyLocale(next) {
    locale = next
    loadLocale(next)
    setLocale(next)
  }

  onMount(() => {
    const params = new URLSearchParams(window.location.search)
    if (params.has('lang')) {
      const targetLocale = normalizeLocale(params.get('lang'))
      persistUserLocale(targetLocale)
      const dest = compareHref(targetLocale)
      if (window.location.pathname !== dest) {
        window.location.replace(dest)
        return
      }
      applyLocale(targetLocale)
      stripLangQuery()
      return
    }

    if (pathLocale) {
      rememberSessionLocale(pathLocale)
    } else {
      const resolved = getInitialLocale()
      if (resolved !== locale) {
        applyLocale(resolved)
      }
      rememberSessionLocale(resolved)
    }
  })

  $effect(() => {
    if (!locale) return
    document.documentElement.lang = $LL.meta.lang()
    document.title = $LL.compare.metaTitle()
    document
      .querySelector('meta[name="description"]')
      ?.setAttribute('content', $LL.compare.metaDescription())
  })

  function handleLocaleChange(event) {
    const nextLocale = event.currentTarget.value
    persistUserLocale(nextLocale)
    const dest = compareHref(nextLocale)
    if (window.location.pathname !== dest) {
      window.location.assign(dest)
      return
    }
    applyLocale(nextLocale)
    stripLangQuery()
  }

  const rowKeys = [
    'license',
    'pricing',
    'platforms',
    'terminal',
    'sftp',
    'monitoring',
    'containers',
    'hostOps',
    'virt',
    'webDesktop',
    'sync',
    'widgets',
  ]
</script>

<main class="site">
  <header class="site-nav" id="top">
    <a class="brand" href={homeHref(locale)}>
      <img src="/app_icon.png" alt="" width="26" height="26" />
      ServerBox
    </a>
    <nav>
      <a href={homeHref(locale, 'features')}>{$LL.nav.features()}</a>
      <a href="/monitor/">{$LL.nav.monitor()}</a>
      <a href="/themes/">{$LL.nav.themes()}</a>
      <a href={compareHref(locale)} aria-current="page">{$LL.footer.compare()}</a>
      <a href={docsHref(locale)}>{$LL.nav.docs()}</a>
    </nav>
    <div class="nav-actions">
      <label class="language-switcher">
        <span class="sr-only">{$LL.nav.languageLabel()}</span>
        <select aria-label={$LL.nav.languageLabel()} value={locale} onchange={handleLocaleChange}>
          {#each locales as item}
            <option value={item.code}>{item.label}</option>
          {/each}
        </select>
      </label>
      <a class="nav-cta" href="https://api.lolli.tech">{$LL.nav.signIn()}</a>
    </div>
  </header>

  <section class="page-section compare-hero">
    <h1>{$LL.compare.title()}</h1>
    <p class="hero-subtitle">{$LL.compare.subtitle()}</p>
  </section>

  <section class="page-section">
    <div class="compare-table-wrap">
      <table class="compare-table">
        <thead>
          <tr>
            <th scope="col">{$LL.compare.capability()}</th>
            <th scope="col" class="compare-col-brand">ServerBox</th>
            <th scope="col">Termius</th>
            <th scope="col">ServerCat</th>
            <th scope="col">JuiceSSH</th>
          </tr>
        </thead>
        <tbody>
          {#each rowKeys as key}
            <tr>
              <th scope="row">{$LL.compare.rows[key].label()}</th>
              <td class="compare-col-brand">{$LL.compare.rows[key].serverbox()}</td>
              <td>{$LL.compare.rows[key].termius()}</td>
              <td>{$LL.compare.rows[key].servercat()}</td>
              <td>{$LL.compare.rows[key].juicessh()}</td>
            </tr>
          {/each}
        </tbody>
      </table>
    </div>
  </section>

  <section class="page-section">
    <div class="compare-fit-grid">
      <article class="feature-card compare-fit-card compare-fit-card--brand">
        <h2>{$LL.compare.fitServerboxTitle()}</h2>
        <ul>
          <li>{$LL.compare.fitServerbox1()}</li>
          <li>{$LL.compare.fitServerbox2()}</li>
          <li>{$LL.compare.fitServerbox3()}</li>
        </ul>
      </article>
      <article class="feature-card compare-fit-card">
        <h2>{$LL.compare.fitOthersTitle()}</h2>
        <ul>
          <li>{$LL.compare.fitTermius()}</li>
          <li>{$LL.compare.fitServerCat()}</li>
          <li>{$LL.compare.fitJuiceSSH()}</li>
        </ul>
      </article>
    </div>
  </section>

  <section class="page-section">
    <div class="cta-block">
      <h2>{$LL.compare.ctaTitle()}</h2>
      <p>{$LL.compare.ctaSubtitle()}</p>
      <div class="hero-actions">
        <Button href={homeHref(locale, 'download')}>{$LL.compare.ctaDownload()}</Button>
        <Button variant="secondary" href="/monitor/">{$LL.compare.ctaMonitor()}</Button>
        <a class="download-icon-btn" href={docsHref(locale)}>
          <span>{$LL.nav.docs()}</span>
          <ExternalLink size={14} strokeWidth={1.8} aria-hidden="true" />
        </a>
      </div>
    </div>
  </section>

  <footer class="site-footer">
    <span>© 2026 lollipopkit</span>
    <div class="footer-links">
      <a href={homeHref(locale)}>ServerBox</a>
      <a href="/monitor/">{$LL.nav.monitor()}</a>
      <a href="/themes/">{$LL.nav.themes()}</a>
      <a href={docsHref(locale)}>{$LL.nav.docs()}</a>
      <a href="https://github.com/lollipopkit/flutter_server_box">GitHub</a>
    </div>
  </footer>
</main>
