<script>
  import { Button } from '@serverbox/webui'
  import {
    ExternalLink,
  } from '@lucide/svelte'
  import { spring } from 'svelte/motion'
  import { fade, scale } from 'svelte/transition'
  import { cubicOut } from 'svelte/easing'
  import { onMount, tick } from 'svelte'
  import LL, { setLocale } from './i18n/i18n-svelte'
  import { loadLocale } from './i18n/i18n-util.sync'
  import {
    docsHref,
    getLocaleFromPath,
    homeHref,
    locales,
    normalizeLocale,
    persistUserLocale,
    readStoredLocale,
    rememberSessionLocale,
    stripLangQuery,
  } from './lib/i18n'
  // store/ at build time: see store-data.js.
  import store from 'virtual:store'
  import LazyThemePreview from './lib/LazyThemePreview.svelte'

  let { ssrLocale = undefined } = $props()

  // TODO: show once the plugin system ships in the app; until then a plugin
  // listed here would be one nobody can install.
  const showPlugins = false

  // One per screenshot, in the order of the README's table. `tag` is what the
  // screen talks to on the server, so it stays untranslated. Every feature has
  // matching screenshots across Desktop, iPhone, and iPhone Duo.
  const deviceViews = [
    { key: 'mac', label: 'Desktop' },
    { key: 'iphone', label: 'iPhone' },
    { key: 'iphone-duo', label: 'iPhone Duo' },
  ]

  const features = [
    { key: 'list', shot: 'home', tag: 'ssh · monitor' },
    { key: 'charts', shot: 'server-details', tag: '/proc · /sys', doc: 'advanced/widgets/' },
    { key: 'terminal', shot: 'terminal', tag: 'ssh · mosh', doc: 'guides/ssh-terminal/' },
    { key: 'files', shot: 'files', tag: 'sftp · scp', doc: 'guides/sftp-file-manager/' },
    { key: 'workspace', shot: 'workspace', tag: 'split panes', doc: 'advanced/workspace/' },
    { key: 'remoteDesktop', shot: 'remote-desktop', tag: 'rdp · vnc', doc: 'advanced/remote-desktop/' },
    { key: 'containers', shot: 'container', tag: 'docker · podman', doc: 'guides/docker-management/' },
    { key: 'processes', shot: 'process', tag: 'ps' },
    { key: 'services', shot: 'services', tag: 'systemctl' },
    { key: 'users', shot: 'users', tag: '/etc/passwd' },
    { key: 'storage', shot: 'storage', tag: 'disks · raid · zfs', doc: 'guides/smart-disk-health/' },
    { key: 'shares', shot: 'shares', tag: 'smb · nfs' },
    { key: 'firewall', shot: 'firewall', tag: 'ufw · firewalld' },
    { key: 'scheduledTasks', shot: 'scheduled-tasks', tag: 'crontab' },
    { key: 'virt', shot: 'virt', tag: 'libvirt · pve', doc: 'guides/proxmox-ve/' },
    { key: 'bench', shot: 'bench', tag: 'yabs' },
    { key: 'agent', shot: 'agent', tag: 'llm · mcp', doc: 'advanced/agent/' },
    { key: 'monitor', shot: 'monitor', tag: 'https · alerts', doc: 'advanced/monitor-agent/' },
    { key: 'snippets', shot: 'snippets', tag: 'scripts' },
    { key: 'portForward', shot: 'port-forward', tag: 'ssh tunnels' },
    { key: 'globe', shot: 'globe', tag: '3d geo', doc: 'advanced/globe/' },
    { key: 'themes', shot: 'themes', tag: '.fsbt', doc: 'advanced/theme-packages/' },
    { key: 'settings', shot: 'settings', tag: 'sync · security' },
  ]

  // The CDN stores original PNGs and 1440px JPEGs for the web under matching
  // names, so refreshing an image does not require a source-code change.
  const shotBase = 'https://cdn.lollipopkit.com/serverbox/screenshot'

  // Bump `shotVersion` when overwriting existing CDN files in-place so edge
  // caches (Cloudflare) and browser caches pick up the new crops immediately.
  const shotVersion = '20261208'

  function shotUrl(device, name) {
    return `${shotBase}/${device}/${name}.jpg?v=${shotVersion}`
  }

  // Which feature the preview shows: the one scrolled to the middle of the
  // viewport, or the one last pressed.
  let activeFeature = $state(0)
  let featureItems = $state([])

  function syncActiveFeature() {
    // The sticky preview column is hidden below 860px; nothing to follow then.
    if (!window.matchMedia('(min-width: 861px)').matches) return
    const items = featureItems.filter(Boolean)
    if (!items.length) return
    const middle = window.innerHeight / 2
    let best = 0
    let bestDistance = Infinity
    items.forEach((item, index) => {
      const rect = item.getBoundingClientRect()
      const distance = Math.abs(rect.top + rect.height / 2 - middle)
      if (distance < bestDistance) {
        bestDistance = distance
        best = index
      }
    })
    activeFeature = best
  }

  // The item whose middle is nearest the viewport's middle, read on every
  // scroll/resize frame: a band-crossing observer missed items a fast wheel jumped.
  $effect(() => {
    const items = featureItems.filter(Boolean)
    if (!items.length) return
    let frame = 0
    const update = () => {
      frame = 0
      syncActiveFeature()
    }
    const onViewportChange = () => {
      if (!frame) frame = requestAnimationFrame(update)
    }
    window.addEventListener('scroll', onViewportChange, { passive: true })
    window.addEventListener('resize', onViewportChange, { passive: true })
    update()
    return () => {
      window.removeEventListener('scroll', onViewportChange)
      window.removeEventListener('resize', onViewportChange)
      if (frame) cancelAnimationFrame(frame)
    }
  })

  // The order matches the stack transforms below. Each key also selects its
  // localized alt text, so update all locales when changing a key's image.
  const heroShots = [
    { shot: 'home', key: 'one', x: -24, y: 8, hoverSlot: -1.5, rotate: -8, hoverRotate: -1.8, motion: 18 },
    { shot: 'server-details', key: 'two', x: -8, y: -4, hoverSlot: -0.5, rotate: -2.5, hoverRotate: -0.6, motion: 12 },
    { shot: 'terminal', key: 'three', x: 9, y: 4, hoverSlot: 0.5, rotate: 3, hoverRotate: 0.6, motion: 14 },
    { shot: 'files', key: 'four', x: 24, y: -2, hoverSlot: 1.5, rotate: 8.5, hoverRotate: 1.8, motion: 20 },
  ]

  const releases = 'https://github.com/lollipopkit/flutter_server_box/releases'
  const moreServiceList = [
    { key: 'llmapi', href: 'https://cpa.lolli.tech' },
    { key: 'uptimer', href: 'https://up.lolli.tech' },
  ]
  const otherAppList = [
    { key: 'llmbox', href: 'https://github.com/lollipopkit/llmbox' },
    { key: 'mfuse', href: 'https://mfuse.lollipopkit.com' },
  ]

  function detectPlatform() {
    if (typeof navigator === 'undefined') return undefined
    const ua = navigator.userAgent || ''
    const platform = navigator.platform || ''
    if (/iPhone|iPad|iPod/i.test(ua) || (platform === 'MacIntel' && navigator.maxTouchPoints > 1)) {
      return 'ios'
    }
    if (/Android/i.test(ua)) return 'android'
    if (/Mac/i.test(platform || ua)) return 'macos'
    if (/Win/i.test(platform || ua)) return 'windows'
    if (/Linux/i.test(platform || ua)) return 'linux'
    return undefined
  }

  function detectInitialDevice() {
    if (typeof navigator === 'undefined') return 'mac'
    const ua = navigator.userAgent || ''
    const platform = navigator.platform || ''
    const hasWindow = typeof window !== 'undefined'
    const hasViewport = hasWindow && window.innerWidth > 0 && window.innerHeight > 0
    const minSide = hasViewport ? Math.min(window.innerWidth, window.innerHeight) : 0

    const isIpad = /\biPad\b/i.test(ua) || (platform === 'MacIntel' && navigator.maxTouchPoints > 1)
    if (isIpad) return hasViewport && minSide < 540 ? 'iphone' : 'iphone-duo'

    // Tablets omit `Mobile` in Android UAs; unfolded foldables keep `Mobile`
    // but expose a shorter viewport side >= 540px (phones stay <= 480px).
    if (/\bAndroid\b/i.test(ua)) {
      return !/\bMobile\b/i.test(ua) || minSide >= 540 ? 'iphone-duo' : 'iphone'
    }

    const isMobileUa =
      /\biPhone\b|\biPod\b|\bWindows Phone\b|\bHarmonyOS\b|\bMobile\b/i.test(ua) ||
      navigator.userAgentData?.mobile === true
    if (isMobileUa) {
      return minSide >= 540 ? 'iphone-duo' : 'iphone'
    }

    if (hasViewport) {
      const isTouchOnly =
        window.matchMedia?.('(pointer: coarse)').matches &&
        !window.matchMedia?.('(any-pointer: fine)').matches
      if (isTouchOnly) {
        return minSide >= 540 ? 'iphone-duo' : 'iphone'
      }
      if (window.innerWidth < 600) {
        return 'iphone'
      }
    }

    return 'mac'
  }

  // Keep SSR and initial client hydration state identical (`mac` / no platform
  // highlight); update from navigator/viewport once mounted on the client.
  let currentPlatform = $state(undefined)
  let activeDevice = $state('mac')
  let userSelectedDevice = false
  let activeHeroShot = $state(0)
  let heroViewportEl = $state(undefined)
  let tourEl = $state(undefined)
  let heroViewportHeight = $state(undefined)
  let animateHeroHeight = $state(false)
  let heroAnimTimer = 0
  let deviceSwitchSeq = 0
  const isWideDevice = $derived(activeDevice !== 'iphone')

  async function selectDevice(device) {
    userSelectedDevice = true
    if (device === activeDevice) return

    const seq = ++deviceSwitchSeq
    const heroRect = heroViewportEl?.getBoundingClientRect()
    const heroInView = Boolean(heroRect && heroRect.top >= 0 && heroRect.bottom <= window.innerHeight + 160)

    if (heroInView && !prefersReducedMotion()) {
      animateHeroHeight = true
      if (heroAnimTimer) window.clearTimeout(heroAnimTimer)
      heroAnimTimer = window.setTimeout(() => {
        animateHeroHeight = false
        heroAnimTimer = 0
      }, 420)
      activeDevice = device
      await tick()
      if (seq === deviceSwitchSeq) syncActiveFeature()
      return
    }

    if (heroAnimTimer) {
      window.clearTimeout(heroAnimTimer)
      heroAnimTimer = 0
    }
    animateHeroHeight = false
    // Anchor to a non-sticky element inside `#features` so switching devices
    // does not shift the visible list when Hero height or grid tracks change.
    const anchor = featureItems[activeFeature] || tourEl
    const beforeTop = anchor?.getBoundingClientRect().top

    activeDevice = device
    // First tick mounts the new hero panel (which measures offsetHeight);
    // second tick flushes the updated `.hero-viewport` height to the DOM.
    await tick()
    await tick()
    if (seq !== deviceSwitchSeq) return

    if (anchor && Number.isFinite(beforeTop)) {
      const afterTop = anchor.getBoundingClientRect().top
      const delta = afterTop - beforeTop
      if (Math.abs(delta) > 0.5) {
        window.scrollBy(0, delta)
      }
    }
    syncActiveFeature()
  }

  $effect(() => {
    const syncDevice = () => {
      if (userSelectedDevice) return
      const detected = detectInitialDevice()
      if (detected !== activeDevice) activeDevice = detected
    }
    window.addEventListener('resize', syncDevice, { passive: true })
    return () => {
      window.removeEventListener('resize', syncDevice)
      if (heroAnimTimer) {
        window.clearTimeout(heroAnimTimer)
        heroAnimTimer = 0
      }
    }
  })

  // Measure the active hero panel's layout height (`offsetHeight` ignores 3D tilt
  // overflow and `in:scale` transforms) so `.hero-viewport` matches it accurately.
  function measureHeroHeight(node, deviceKey) {
    const update = () => {
      if (deviceKey !== activeDevice) return
      const next = Math.ceil(node.offsetHeight)
      if (next > 0) heroViewportHeight = next
    }
    update()
    const ro = typeof ResizeObserver !== 'undefined' ? new ResizeObserver(update) : undefined
    ro?.observe(node)
    return {
      destroy() {
        ro?.disconnect()
      },
    }
  }

  // Track the sticky `.site-nav` bottom edge in `--nav-bottom` so sticky controls
  // below it never overlap across locales or wrapped narrow-screen navbars.
  function syncNavOffset(node) {
    const update = () => {
      const top = parseFloat(getComputedStyle(node).top) || 0
      const bottom = Math.ceil(top + node.offsetHeight)
      if (bottom > 0) {
        document.documentElement.style.setProperty('--nav-bottom', `${bottom}px`)
      }
    }
    update()
    window.addEventListener('resize', update, { passive: true })
    const ro = typeof ResizeObserver !== 'undefined' ? new ResizeObserver(update) : undefined
    ro?.observe(node)
    return {
      destroy() {
        window.removeEventListener('resize', update)
        ro?.disconnect()
      },
    }
  }

  // `file` says what the source gives you; formats and commands stay untranslated.
  const downloadGroups = [
    {
      key: 'ios',
      label: 'iOS',
      sources: [
        { label: 'App Store', href: 'https://apps.apple.com/app/id1586449703' },
        // Unsigned: the user signs it themselves.
        { label: 'GitHub Releases', file: '_NoSign.ipa', href: releases },
      ],
    },
    {
      key: 'macos',
      label: 'macOS',
      sources: [
        { label: 'GitHub Releases', file: '.dmg arm64 / amd64', href: releases },
        { label: 'Homebrew Cask', file: 'brew install --cask server-box', command: 'brew install --cask server-box' },
      ],
    },
    {
      key: 'android',
      label: 'Android',
      sources: [
        { label: 'GitHub Releases', file: '.apk arm64 / arm / amd64', href: releases },
        { label: 'F-Droid', href: 'https://f-droid.org/packages/tech.lolli.toolbox' },
        { label: 'OpenAPK', href: 'https://www.openapk.net/serverbox/tech.lolli.toolbox/' },
      ],
    },
    {
      key: 'linux',
      label: 'Linux',
      sources: [
        { label: 'GitHub Releases', file: '.deb / .rpm / .AppImage / .tar.gz', href: releases },
      ],
    },
    {
      key: 'windows',
      label: 'Windows',
      sources: [
        { label: 'GitHub Releases', file: '.exe / .zip', href: releases },
        { label: 'WinGet', file: 'winget install lollipopkit.serverbox', command: 'winget install lollipopkit.serverbox' },
        { label: 'Scoop', file: 'scoop bucket add extras && scoop install extras/serverbox', command: 'scoop bucket add extras && scoop install extras/serverbox' },
      ],
    },
  ]

  const orderedDownloadGroups = $derived(
    currentPlatform
      ? [
          ...downloadGroups.filter((g) => g.key === currentPlatform),
          ...downloadGroups.filter((g) => g.key !== currentPlatform),
        ]
      : downloadGroups,
  )

  const stackMotion = spring(
    { x: 0, y: 0 },
    {
      stiffness: 0.12,
      damping: 0.38,
    },
  )

  // Resolve initial locale from SSR prop or URL path prefix so client
  // hydration matches the prerendered HTML without a mismatch.
  const pathLocale = typeof window !== 'undefined' ? getLocaleFromPath(window.location.pathname) : undefined
  // svelte-ignore state_referenced_locally
  const initialLocale = ssrLocale ?? pathLocale ?? 'en'

  loadLocale(initialLocale)
  setLocale(initialLocale)

  let locale = $state(initialLocale)
  let copiedCommand = $state(undefined)
  let copyFallbackCommand = $state(undefined)

  function applyLocale(nextLocale) {
    locale = nextLocale
    loadLocale(nextLocale)
    setLocale(nextLocale)
  }

  onMount(() => {
    currentPlatform = detectPlatform()
    const detectedDevice = detectInitialDevice()
    if (!userSelectedDevice && detectedDevice !== activeDevice) {
      activeDevice = detectedDevice
    }

    const params = new URLSearchParams(window.location.search)
    if (params.has('lang')) {
      const targetLocale = normalizeLocale(params.get('lang'))
      persistUserLocale(targetLocale)
      rememberSessionLocale(targetLocale)
      const dest = homeHref(targetLocale, window.location.hash)
      if (window.location.pathname !== dest.split('#')[0]) {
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
      // If the user explicitly saved a language earlier and landed on `/`,
      // honour their choice without overriding explicit localized paths.
      const stored = readStoredLocale()
      if (stored && stored !== locale) {
        applyLocale(stored)
      }
      rememberSessionLocale(stored ?? locale)
    }
  })

  $effect(() => {
    if (!locale) return

    document.documentElement.lang = $LL.meta.lang()
    document.title = $LL.meta.title()
    document
      .querySelector('meta[name="description"]')
      ?.setAttribute('content', $LL.meta.description())
  })

  function handleLocaleChange(event) {
    const nextLocale = event.currentTarget.value
    persistUserLocale(nextLocale)
    const dest = homeHref(nextLocale, window.location.hash)
    if (window.location.pathname !== dest.split('#')[0]) {
      window.location.assign(dest)
      return
    }
    applyLocale(nextLocale)
    stripLangQuery()
  }

  function handleStackMove(event) {
    if (prefersReducedMotion()) return
    const rect = event.currentTarget.getBoundingClientRect()
    const x = (event.clientX - rect.left) / rect.width - 0.5
    const y = (event.clientY - rect.top) / rect.height - 0.5

    stackMotion.set({ x, y })
  }

  function resetStack() {
    stackMotion.set({ x: 0, y: 0 })
  }

  // Smooth unless the reader asked for reduced motion; the CSS rule for it
  // covers transitions, not scrolling started from here.
  function prefersReducedMotion() {
    return typeof window !== 'undefined' && window.matchMedia('(prefers-reduced-motion: reduce)').matches
  }

  function scrollBehavior() {
    return prefersReducedMotion() ? 'auto' : 'smooth'
  }

  function transitionMs(ms) {
    return prefersReducedMotion() ? 0 : ms
  }

  function scrollToSection(event, id) {
    event.preventDefault()
    document.getElementById(id)?.scrollIntoView({
      behavior: scrollBehavior(),
      block: 'start',
    })
  }

  async function copyCommand(command) {
    copyFallbackCommand = undefined

    try {
      await navigator.clipboard.writeText(command)
      copiedCommand = command
      window.setTimeout(() => {
        if (copiedCommand === command) copiedCommand = undefined
      }, 1800)
    } catch {
      copiedCommand = undefined
      copyFallbackCommand = command
      window.prompt($LL.download.copyPrompt(), command)
    }
  }
</script>

{#if locale}
  <main class="site">
    <header class="site-nav" id="top" use:syncNavOffset>
      <a class="brand" href={homeHref(locale)} onclick={(event) => scrollToSection(event, 'top')}>
        <img src="/app_icon.png" alt="" width="26" height="26" />
        ServerBox
      </a>
      <nav>
        <a href="#features" onclick={(event) => scrollToSection(event, 'features')}>{$LL.nav.features()}</a>
        <a href="/monitor/">{$LL.nav.monitor()}</a>
        <a href="#themes" onclick={(event) => scrollToSection(event, 'themes')}>{$LL.nav.themes()}</a>
        {#if showPlugins}
          <a href="#plugins" onclick={(event) => scrollToSection(event, 'plugins')}>{$LL.nav.plugins()}</a>
        {/if}
        <a href="#download" onclick={(event) => scrollToSection(event, 'download')}>{$LL.nav.download()}</a>
        <a href="#other-apps" onclick={(event) => scrollToSection(event, 'other-apps')}>{$LL.nav.otherApps()}</a>
        <a href={docsHref(locale)}>{$LL.nav.docs()}</a>
      </nav>
      <div class="nav-actions">
        <label class="language-switcher">
          <span class="sr-only">{$LL.nav.languageLabel()}</span>
          <select
            id="locale"
            name="locale"
            aria-label={$LL.nav.languageLabel()}
            value={locale}
            onchange={handleLocaleChange}
          >
            {#each locales as item}
              <option value={item.code}>{item.label}</option>
            {/each}
          </select>
        </label>
        <a class="nav-cta" href="https://api.lolli.tech">{$LL.nav.signIn()}</a>
      </div>
    </header>

    <section class="hero" id="hero">
      <div class="hero-copy">
        <h1>{$LL.hero.titlePrefix()}<br /><span>{$LL.hero.titleSuffix()}</span></h1>
        <p class="hero-subtitle">
          {$LL.hero.subtitle()}
        </p>
        <div class="hero-actions">
          <Button href="#download" onclick={(event) => scrollToSection(event, 'download')}>{$LL.hero.primaryAction()}</Button>
          <Button variant="secondary" href="#features" onclick={(event) => scrollToSection(event, 'features')}>{$LL.hero.secondaryAction()}</Button>
        </div>
        <a class="hero-monitor-pill" href="/monitor/">
          <span class="hero-monitor-pill-badge">{$LL.nav.monitor()}</span>
          <span class="hero-monitor-pill-meta">{$LL.monitor.tagline()}</span>
          <span class="hero-monitor-pill-arrow" aria-hidden="true">→</span>
        </a>
      </div>

      <div class="hero-stage">
        <div
          class="hero-viewport"
          class:hero-viewport--animating={animateHeroHeight}
          bind:this={heroViewportEl}
          style={heroViewportHeight ? `height:${heroViewportHeight}px` : undefined}
        >
          {#key activeDevice}
            <div
              class="hero-panel"
              use:measureHeroHeight={activeDevice}
              in:scale={{ start: 0.96, duration: transitionMs(340), easing: cubicOut }}
              out:fade={{ duration: transitionMs(180) }}
            >
              {#if activeDevice === 'iphone'}
                <div
                  class="screenshot-stack"
                  aria-label={$LL.screenshots.label()}
                  onmousemove={handleStackMove}
                  onmouseleave={resetStack}
                  role="img"
                >
                  {#each heroShots as item, index}
                    <img
                      class="screenshot-card"
                      src={shotUrl('iphone', item.shot)}
                      alt={$LL.screenshots[item.key]()}
                      loading={index === 0 ? 'eager' : 'lazy'}
                      referrerpolicy="no-referrer"
                      style={`--base-x:${item.x}%; --base-y:${item.y}%; --hover-slot:${item.hoverSlot}; --base-r:${item.rotate}deg; --hover-r:${item.hoverRotate}deg; --move-x:${$stackMotion.x * item.motion}px; --move-y:${$stackMotion.y * item.motion}px; --tilt-x:${-$stackMotion.y * 6}deg; --tilt-y:${$stackMotion.x * 8}deg; --z:${heroShots.length - index};`}
                    />
                  {/each}
                </div>
              {:else}
                <div class="hero-gallery">
                  <div
                    class={`hero-showcase hero-showcase--${activeDevice}`}
                    role="presentation"
                    onmousemove={handleStackMove}
                    onmouseleave={resetStack}
                    style={`--tilt-x:${-$stackMotion.y * 4}deg; --tilt-y:${$stackMotion.x * 5}deg;`}
                  >
                    {#each heroShots as item, index}
                      <img
                        class="hero-showcase-img"
                        class:shown={index === activeHeroShot}
                        src={shotUrl(activeDevice, item.shot)}
                        alt={index === activeHeroShot ? $LL.screenshots[item.key]() : ''}
                        aria-hidden={index !== activeHeroShot}
                        loading={index === 0 ? 'eager' : 'lazy'}
                        referrerpolicy="no-referrer"
                      />
                    {/each}
                  </div>
                  <div class="hero-thumbs" role="group" aria-label={$LL.screenshots.label()}>
                    {#each heroShots as item, index}
                      <button
                        type="button"
                        class={`hero-thumb hero-thumb--${activeDevice}`}
                        class:active={index === activeHeroShot}
                        aria-pressed={index === activeHeroShot}
                        aria-label={$LL.screenshots[item.key]()}
                        onclick={() => {
                          activeHeroShot = index
                        }}
                      >
                        <img
                          src={shotUrl(activeDevice, item.shot)}
                          alt=""
                          loading="lazy"
                          referrerpolicy="no-referrer"
                        />
                      </button>
                    {/each}
                  </div>
                </div>
              {/if}
            </div>
          {/key}
        </div>
      </div>
    </section>

    <section class="page-section" id="features">
      <div class="section-head">
        <h2>{$LL.features.title()}</h2>
        <p>
          {$LL.features.subtitle()}
        </p>
      </div>

      <div class="tour-switcher-bar">
        <div class="device-switcher" role="group" aria-label={$LL.screenshots.label()}>
          {#each deviceViews as view}
            <button
              type="button"
              class="device-pill"
              class:active={activeDevice === view.key}
              aria-pressed={activeDevice === view.key}
              onclick={() => {
                selectDevice(view.key)
              }}
            >
              {view.label}
            </button>
          {/each}
        </div>
      </div>

      <div class="tour" class:tour--wide={isWideDevice} bind:this={tourEl}>
        <ol class="tour-list">
          {#each features as feature, index}
            <li bind:this={featureItems[index]} class={`tour-card--${activeDevice}`}>
              <div class="tour-body">
                <button
                  type="button"
                  class="tour-item"
                  class:active={index === activeFeature}
                  aria-pressed={index === activeFeature}
                  onclick={() => {
                    activeFeature = index
                    featureItems[index]?.scrollIntoView({ behavior: scrollBehavior(), block: 'center' })
                  }}
                >
                  <span class="tour-tag">{String(index + 1).padStart(2, '0')} · {feature.tag}</span>
                  <span class="tour-title">{$LL.features[feature.key].title()}</span>
                  <span class="tour-desc">{$LL.features[feature.key].description()}</span>
                </button>
                {#if feature.doc}
                  <a class="tour-doc-link" href={docsHref(locale, feature.doc)}>
                    <span>{$LL.nav.docs()}</span>
                    <ExternalLink size={12} strokeWidth={1.8} aria-hidden="true" />
                  </a>
                {/if}
              </div>
              <!-- Phones get the picture beside its text; wider screens, the
                   one device frame. -->
              <img
                class={`tour-shot-inline tour-shot-inline--${activeDevice}`}
                src={shotUrl(activeDevice, feature.shot)}
                alt=""
                loading="lazy"
                decoding="async"
                referrerpolicy="no-referrer"
              />
            </li>
          {/each}
        </ol>
        <div class="tour-device" class:tour-device--wide={isWideDevice}>
          <div class={`device-frame device-frame--${activeDevice}`}>
            {#key activeDevice}
              <div
                class="device-frame-layer"
                in:scale={{ start: 0.96, duration: transitionMs(340), easing: cubicOut }}
                out:fade={{ duration: transitionMs(180) }}
              >
                {#each features as feature, index}
                  <img
                    class:shown={index === activeFeature}
                    src={shotUrl(activeDevice, feature.shot)}
                    alt={index === activeFeature ? $LL.features[feature.key].title() : ''}
                    loading="lazy"
                    decoding="async"
                    referrerpolicy="no-referrer"
                  />
                {/each}
              </div>
            {/key}
          </div>
        </div>
      </div>
    </section>

    <section class="page-section" id="themes">
      <div class="section-head">
        <h2>{$LL.themes.title()}</h2>
        <p>{$LL.themes.subtitle()}</p>
      </div>

      {#if store.themes.length}
        <!-- A glimpse, drawn from the themes themselves; the store page has
             the rest: search, every mode, icons, components. -->
        <div class="theme-strip">
          {#each store.themes.slice(0, 4) as theme (theme.id)}
            <a class="theme-strip-item" href={`/themes/#${theme.id}`}>
              <LazyThemePreview theme={theme.variants[0]} mode={theme.modes.includes('dark') ? 'dark' : theme.modes[0]} scale={0.72} />
              <span>{theme.name}</span>
            </a>
          {/each}
        </div>
      {:else}
        <div class="store-empty">
          <p>{$LL.themes.empty()}</p>
        </div>
      {/if}

      <div class="pride-banner">
        <div class="pride-banner-copy">
          <span class="pride-badge">
            <span class="pride-dot" aria-hidden="true"></span>
            {$LL.pride.badge()}
          </span>
          <h3>{$LL.pride.title()}</h3>
          <p>{$LL.pride.description()}</p>
        </div>
        <div class="pride-variants">
          <a class="pride-chip" href="/themes/#serverbox.pride~rainbow">
            <span class="pride-swatch pride-swatch--rainbow" aria-hidden="true"></span>
            <span>{$LL.pride.rainbow()}</span>
          </a>
          <a class="pride-chip" href="/themes/#serverbox.pride~trans">
            <span class="pride-swatch pride-swatch--trans" aria-hidden="true"></span>
            <span>{$LL.pride.trans()}</span>
          </a>
          <a class="pride-chip" href="/themes/#serverbox.pride~nonbinary">
            <span class="pride-swatch pride-swatch--nonbinary" aria-hidden="true"></span>
            <span>{$LL.pride.nonbinary()}</span>
          </a>
        </div>
      </div>

      <div class="store-footer">
        <p class="download-note">{$LL.themes.note()}</p>
        <div class="store-actions">
          <a class="download-icon-btn" href={docsHref(locale, 'development/theme-authoring/')}>
            <span>{$LL.themes.authoring()}</span>
            <ExternalLink size={14} strokeWidth={1.8} aria-hidden="true" />
          </a>
          <Button href="/themes/">{$LL.themes.browse()}</Button>
        </div>
      </div>
    </section>

    {#if showPlugins}
      <section class="page-section" id="plugins">
        <div class="section-head">
          <h2>{$LL.plugins.title()}</h2>
          <p>{$LL.plugins.subtitle()}</p>
        </div>

        {#if store.plugins.length}
          <div class="store-grid">
            {#each store.plugins as plugin (plugin.id)}
              <article class="feature-card store-card">
                <h3>{plugin.name}</h3>
                {#if plugin.description}<p>{plugin.description}</p>{/if}
                <div class="store-meta">
                  <span class="protocol-badge">v{plugin.latest.version}</span>
                  {#if plugin.license}<span class="protocol-badge">{plugin.license}</span>{/if}
                </div>
                {#if plugin.latest.url}
                  <div class="store-actions">
                    <a class="download-icon-btn" href={plugin.latest.url}>
                      <span>{$LL.plugins.download()}</span>
                      <ExternalLink size={14} strokeWidth={1.8} aria-hidden="true" />
                    </a>
                  </div>
                {/if}
                {#if plugin.latest.sha256}
                  <code class="store-digest" title={plugin.latest.sha256}>SHA-256 {plugin.latest.sha256.slice(0, 16)}…</code>
                {/if}
              </article>
            {/each}
          </div>
        {:else}
          <div class="store-empty">
            <p>{$LL.plugins.empty()}</p>
          </div>
        {/if}
      </section>
    {/if}

    <section class="download-section" id="download">
      <div class="section-head">
        <h2>{$LL.download.title()}</h2>
        <p>
          {$LL.download.subtitle()}
        </p>
      </div>

      <div class="download-list">
        {#each orderedDownloadGroups as group}
          <article class="download-platform" class:current={group.key === currentPlatform}>
            <div class="download-platform-copy">
              <h3>
                {group.label}
                {#if group.key === currentPlatform}
                  <span class="platform-dot" aria-hidden="true"></span>
                {/if}
              </h3>
            </div>
            <div class="download-actions">
              {#each group.sources as source}
                {#if source.command}
                  <button
                    class="download-icon-btn"
                    type="button"
                    aria-label={`${group.label} ${source.label}`}
                    onclick={() => copyCommand(source.command)}
                  >
                    <span>
                      {#if copyFallbackCommand === source.command}
                        {source.command}
                      {:else if copiedCommand === source.command}
                        {$LL.download.copied()}
                      {:else}
                        {source.label}
                      {/if}
                    </span>
                    {#if source.file && copyFallbackCommand !== source.command}<small>{source.file}</small>{/if}
                  </button>
                {:else}
                  <a class="download-icon-btn" href={source.href} aria-label={`${group.label} ${source.label}`}>
                    <span>{source.label}</span>
                    {#if source.file}<small>{source.file}</small>{/if}
                    <ExternalLink size={14} strokeWidth={1.8} aria-hidden="true" />
                  </a>
                {/if}
              {/each}
            </div>
          </article>
        {/each}
      </div>

      <p class="download-note">{$LL.download.note()} {$LL.cta.title()}</p>
    </section>

    <section class="page-section other-apps-section" id="other-apps">
      <div class="section-head">
        <h2>{$LL.otherApps.title()}</h2>
        <p>{$LL.otherApps.subtitle()}</p>
      </div>

      <div class="more-group">
        <h3 class="more-group-title">{$LL.otherApps.servicesHeading()}</h3>
        <div class="other-apps-grid">
          {#each moreServiceList as service}
            <article class="feature-card other-app-card">
              <div class="other-app-head">
                <h4>
                  <a class="other-app-title-link" href={service.href}>
                    <span>{$LL.otherApps[service.key].title()}</span>
                    <ExternalLink size={15} strokeWidth={1.8} aria-hidden="true" />
                  </a>
                </h4>
              </div>
              <p>{$LL.otherApps[service.key].description()}</p>
            </article>
          {/each}
        </div>
      </div>

      <div class="more-group">
        <h3 class="more-group-title">{$LL.otherApps.appsHeading()}</h3>
        <div class="other-apps-grid">
          {#each otherAppList as app}
            <article class="feature-card other-app-card">
              <div class="other-app-head">
                <h4>{$LL.otherApps[app.key].title()}</h4>
                <span class="protocol-badge">{$LL.otherApps[app.key].tag()}</span>
              </div>
              <p>{$LL.otherApps[app.key].description()}</p>
              <div class="store-actions">
                <a class="download-icon-btn" href={app.href}>
                  <span>{$LL.otherApps[app.key].action()}</span>
                  <ExternalLink size={14} strokeWidth={1.8} aria-hidden="true" />
                </a>
              </div>
            </article>
          {/each}
        </div>
      </div>
    </section>

    <footer class="site-footer">
      <span>© 2026 lollipopkit</span>
      <div class="footer-links">
        <a href="#features" onclick={(event) => scrollToSection(event, 'features')}>{$LL.footer.features()}</a>
        <a href="/monitor/">{$LL.nav.monitor()}</a>
        <a href="#themes" onclick={(event) => scrollToSection(event, 'themes')}>{$LL.nav.themes()}</a>
        <a href="#other-apps" onclick={(event) => scrollToSection(event, 'other-apps')}>{$LL.nav.otherApps()}</a>
        <a href={docsHref(locale)}>{$LL.nav.docs()}</a>
        <a href="https://github.com/lollipopkit/flutter_server_box">GitHub</a>
        <a href="https://github.com/lollipopkit/flutter_server_box/releases">{$LL.footer.releases()}</a>
      </div>
    </footer>
  </main>
{/if}
