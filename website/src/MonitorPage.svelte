<script>
  // ServerBox Monitor: the lightweight server-side daemon and web desktop for
  // ServerBox.
  import { onMount } from 'svelte'
  import { Button } from '@serverbox/webui'
  import { ExternalLink } from '@lucide/svelte'
  import LL, { setLocale } from './i18n/i18n-svelte'
  import { loadLocale } from './i18n/i18n-util.sync'
  import {
    compareHref,
    docsHref,
    getInitialLocale,
    homeHref,
    locales,
    persistUserLocale,
    stripLangQuery,
  } from './lib/i18n'

  let { ssrLocale = undefined } = $props()

  // Hydrate against prerendered English HTML first, then apply saved/browser locale onMount.
  // svelte-ignore state_referenced_locally
  const initialLocale = ssrLocale ?? 'en'
  loadLocale(initialLocale)
  setLocale(initialLocale)
  let locale = $state(initialLocale)

  function applyLocale(next, persist = true) {
    locale = next
    loadLocale(next)
    setLocale(next)
    if (persist) persistUserLocale(next)
    stripLangQuery()
  }

  onMount(() => {
    const explicitLang = new URLSearchParams(window.location.search).has('lang')
    const resolved = getInitialLocale()
    if (resolved !== locale) {
      applyLocale(resolved, explicitLang)
    } else {
      if (explicitLang) persistUserLocale(resolved)
      stripLangQuery()
    }
  })

  $effect(() => {
    document.documentElement.lang = $LL.meta.lang()
    document.title = $LL.monitor.metaTitle()
    document.querySelector('meta[name="description"]')?.setAttribute('content', $LL.monitor.metaDescription())
  })

  const releases = 'https://github.com/lollipopkit/flutter_server_box/releases'

  // Shown as its thumbnail until played, so YouTube is reached only by someone
  // who asks for the video.
  const video = 'ecMRqXkWqCg'
  let playing = $state(false)
  const script = 'https://raw.githubusercontent.com/lollipopkit/flutter_server_box/main/monitor/install.sh'

  // Each key selects its localized title and description.
  const points = ['desk', 'apps', 'storage', 'agent', 'alerts', 'backups', 'security', 'app']

  // `prompt` selects the localized comment; the commands stay as they are.
  const installs = [
    { prompt: 'promptUser', command: `curl -fsSL ${script} | sh -s -- install` },
    { prompt: 'promptOpenrc', command: `curl -fsSL ${script} | sudo sh -s -- install` },
    { prompt: 'promptRoot', command: `curl -fsSL ${script} | sudo sh -s -- install --system` },
  ]

  let copied = $state(undefined)

  async function copy(command) {
    try {
      await navigator.clipboard.writeText(command)
      copied = command
      window.setTimeout(() => {
        if (copied === command) copied = undefined
      }, 1800)
    } catch {
      window.prompt($LL.download.copyPrompt(), command)
    }
  }

  function scrollTo(event, id) {
    event.preventDefault()
    const smooth = !window.matchMedia('(prefers-reduced-motion: reduce)').matches
    document.getElementById(id)?.scrollIntoView({ behavior: smooth ? 'smooth' : 'auto', block: 'start' })
  }
</script>

<main class="site">
  <header class="site-nav" id="top">
    <a class="brand" href="#top" onclick={(event) => scrollTo(event, 'top')}>
      <img src="/app_icon.png" alt="" width="26" height="26" />
      <span>{$LL.monitor.heroTitle()}</span>
    </a>
    <nav>
      <a href="#preview" onclick={(event) => scrollTo(event, 'preview')}>{$LL.monitor.navPreview()}</a>
      <a href="#features" onclick={(event) => scrollTo(event, 'features')}>{$LL.nav.features()}</a>
      <a href="#install" onclick={(event) => scrollTo(event, 'install')}>{$LL.monitor.navInstall()}</a>
      <a href={docsHref(locale, 'advanced/monitor-agent/')}>{$LL.monitor.docs()}</a>
      <a href={homeHref(locale)}>{$LL.monitor.navApp()}</a>
    </nav>
    <div class="nav-actions">
      <label class="language-switcher">
        <span class="sr-only">{$LL.nav.languageLabel()}</span>
        <select aria-label={$LL.nav.languageLabel()} value={locale} onchange={(e) => applyLocale(e.currentTarget.value)}>
          {#each locales as item}
            <option value={item.code}>{item.label}</option>
          {/each}
        </select>
      </label>
      <a class="nav-cta" href="https://api.lolli.tech">{$LL.nav.signIn()}</a>
    </div>
  </header>

  <section class="page-section monitor-hero">
    <h1>{$LL.monitor.heroTitle()}<br /><span>{$LL.monitor.tagline()}</span></h1>
    <p class="hero-subtitle">{$LL.monitor.subtitle()}</p>
    <div class="hero-actions">
      <Button href="#install" onclick={(event) => scrollTo(event, 'install')}>{$LL.monitor.installAction()}</Button>
      <Button variant="secondary" href="#preview" onclick={(event) => scrollTo(event, 'preview')}>{$LL.monitor.previewAction()}</Button>
    </div>
  </section>

  <section class="page-section" id="preview">
    <div class="section-head">
      <h2>{$LL.monitor.previewTitle()}</h2>
      <p>{$LL.monitor.previewSubtitle()}</p>
    </div>
    <div class="monitor-video">
      {#if playing}
        <iframe
          src={`https://www.youtube-nocookie.com/embed/${video}?autoplay=1&rel=0`}
          title="ServerBox Monitor"
          allow="autoplay; encrypted-media; picture-in-picture; fullscreen"
          referrerpolicy="strict-origin-when-cross-origin"
          allowfullscreen
        ></iframe>
      {:else}
        <button type="button" class="monitor-video-play" aria-label={$LL.monitor.previewPlay()} onclick={() => (playing = true)}>
          <img src={`https://i.ytimg.com/vi/${video}/maxresdefault.jpg`} alt="" loading="lazy" decoding="async" referrerpolicy="no-referrer" />
          <span class="monitor-video-icon" aria-hidden="true"></span>
        </button>
      {/if}
    </div>
    <div class="monitor-video-foot">
      <a class="download-icon-btn" href={`https://youtu.be/${video}`}>
        <span>{$LL.monitor.previewYoutube()}</span>
        <ExternalLink size={14} strokeWidth={1.8} aria-hidden="true" />
      </a>
    </div>
  </section>

  <section class="page-section" id="features">
    <div class="section-head">
      <h2>{$LL.monitor.featuresTitle()}</h2>
      <p>{$LL.monitor.featuresSubtitle()}</p>
    </div>
    <div class="monitor-grid">
      {#each points as point}
        <article class="feature-card">
          <h3>{$LL.monitor[point].title()}</h3>
          <p>{$LL.monitor[point].description()}</p>
        </article>
      {/each}
    </div>
  </section>

  <section class="page-section" id="install">
    <div class="section-head">
      <h2>{$LL.monitor.installTitle()}</h2>
      <p>{$LL.monitor.installSubtitle()}</p>
    </div>

    <div class="code-block monitor-code">
      {#each installs as item}
        <span class="prompt">{$LL.monitor[item.prompt]()}</span>
        <span class="command">{item.command}</span>
      {/each}
    </div>
    <div class="monitor-row">
      <p class="install-note">{$LL.monitor.linuxNote()}</p>
      <button class="download-icon-btn" type="button" onclick={() => copy(installs[0].command)}>
        <span>{copied === installs[0].command ? $LL.download.copied() : $LL.monitor.copy()}</span>
      </button>
    </div>
  </section>

  <section class="page-section">
    <div class="store-footer">
      <p class="download-note">{$LL.monitor.note()}</p>
      <div class="store-actions">
        <a class="download-icon-btn" href={docsHref(locale, 'advanced/monitor-agent/')}>
          <span>{$LL.monitor.docs()}</span>
          <ExternalLink size={14} strokeWidth={1.8} aria-hidden="true" />
        </a>
        <Button href={homeHref(locale, 'download')}>{$LL.monitor.appAction()}</Button>
      </div>
    </div>
  </section>

  <footer class="site-footer">
    <span>© 2026 lollipopkit</span>
    <div class="footer-links">
      <a href={homeHref(locale)}>ServerBox</a>
      <a href={compareHref(locale)}>{$LL.footer.compare()}</a>
      <a href="https://github.com/lollipopkit/flutter_server_box/tree/main/monitor">monitor/</a>
      <a href={releases}>{$LL.footer.releases()}</a>
    </div>
  </footer>
</main>
