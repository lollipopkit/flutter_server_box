import fs from 'node:fs'
import path from 'node:path'
import { fileURLToPath } from 'node:url'
import {
  getCompareMeta,
  getHomeMeta,
  getMonitorMeta,
  getThemesMeta,
  locales,
  renderCompare,
  renderHome,
  renderMonitor,
  renderThemes,
} from '../dist-ssr/entry-server.js'

const __dirname = path.dirname(fileURLToPath(import.meta.url))
const websiteDir = path.resolve(__dirname, '..')
const distDir = path.join(websiteDir, 'dist')
const ssrDir = path.join(websiteDir, 'dist-ssr')

const SITE_ORIGIN = 'https://serverbox.lollipopkit.com'
const OG_IMAGE = `${SITE_ORIGIN}/og.png`

function escapeHtml(value) {
  return String(value)
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
}

function escapeAttr(value) {
  return escapeHtml(value).replaceAll('"', '&quot;')
}

function safeJsonLd(obj) {
  return JSON.stringify(obj).replaceAll('<', '\\u003c')
}

function buildHreflangTags(subpath = '') {
  const suffix = subpath ? `${subpath.replace(/^\/+|\/+$/g, '')}/` : ''
  const tags = locales.map((item) => {
    const href = item.slug ? `${SITE_ORIGIN}/${item.slug}/${suffix}` : `${SITE_ORIGIN}/${suffix}`
    return `    <link rel="alternate" hreflang="${escapeAttr(item.hreflang)}" href="${escapeAttr(href)}" />`
  })
  tags.push(`    <link rel="alternate" hreflang="x-default" href="${SITE_ORIGIN}/${suffix}" />`)
  return tags.join('\n')
}

function buildSeoHead({
  canonical,
  title,
  description,
  ogLocale = 'en_US',
  hreflangSubpath = null,
  jsonLd,
}) {
  const lines = [
    `    <link rel="canonical" href="${escapeAttr(canonical)}" />`,
  ]
  if (hreflangSubpath !== null) {
    lines.push(buildHreflangTags(hreflangSubpath))
  }
  lines.push(
    `    <meta property="og:type" content="website" />`,
    `    <meta property="og:site_name" content="ServerBox" />`,
    `    <meta property="og:locale" content="${escapeAttr(ogLocale)}" />`,
    `    <meta property="og:title" content="${escapeAttr(title)}" />`,
    `    <meta property="og:description" content="${escapeAttr(description)}" />`,
    `    <meta property="og:url" content="${escapeAttr(canonical)}" />`,
    `    <meta property="og:image" content="${OG_IMAGE}" />`,
    `    <meta property="og:image:width" content="2400" />`,
    `    <meta property="og:image:height" content="1260" />`,
    `    <meta name="twitter:card" content="summary_large_image" />`,
    `    <meta name="twitter:site" content="@lollipopkit" />`,
    `    <meta name="twitter:title" content="${escapeAttr(title)}" />`,
    `    <meta name="twitter:description" content="${escapeAttr(description)}" />`,
    `    <meta name="twitter:image" content="${OG_IMAGE}" />`,
  )
  if (jsonLd) {
    lines.push(`    <script type="application/ld+json">${safeJsonLd(jsonLd)}</script>`)
  }
  return lines.join('\n')
}

function injectPage(template, { lang, title, description, seoHead, svelteHead, body }) {
  let html = template
  html = html.replace(/<html\s+lang="[^"]*">/, () => `<html lang="${escapeAttr(lang)}">`)
  html = html.replace(/<title>[\s\S]*?<\/title>/, () => `<title>${escapeHtml(title)}</title>`)
  html = html.replace(
    /<meta\s+name="description"[\s\S]*?\/>/,
    () => `<meta name="description" content="${escapeAttr(description)}" />`,
  )
  const extraHead = [seoHead, svelteHead?.trim()].filter(Boolean).join('\n')
  html = html.replace('</head>', () => `${extraHead}\n  </head>`)
  html = html.replace('<div id="app"></div>', () => `<div id="app">${body}</div>`)
  return html
}

try {
  const homeTemplate = fs.readFileSync(path.join(distDir, 'index.html'), 'utf8')

  for (const item of locales) {
    const meta = getHomeMeta(item.code)
    const canonical = item.slug ? `${SITE_ORIGIN}/${item.slug}/` : `${SITE_ORIGIN}/`
    const { head, body } = renderHome(item.code)
    const jsonLd = {
      '@context': 'https://schema.org',
      '@type': 'SoftwareApplication',
      name: 'ServerBox',
      alternateName: ['Server Box', 'flutter_server_box'],
      applicationCategory: 'DeveloperApplication',
      operatingSystem: 'iOS, Android, macOS, Windows, Linux',
      inLanguage: item.hreflang,
      url: canonical,
      image: OG_IMAGE,
      description: meta.description,
      offers: { '@type': 'Offer', price: '0', priceCurrency: 'USD' },
      author: { '@type': 'Person', name: 'lollipopkit', url: 'https://github.com/lollipopkit' },
      sameAs: [
        'https://github.com/lollipopkit/flutter_server_box',
        'https://apps.apple.com/app/id1586449703',
        'https://f-droid.org/packages/tech.lolli.toolbox',
      ],
    }
    const seoHead = buildSeoHead({
      canonical,
      title: meta.title,
      description: meta.description,
      ogLocale: item.ogLocale,
      hreflangSubpath: '',
      jsonLd,
    })
    const html = injectPage(homeTemplate, {
      lang: item.hreflang,
      title: meta.title,
      description: meta.description,
      seoHead,
      svelteHead: head,
      body,
    })
    const outPath = item.slug
      ? path.join(distDir, item.slug, 'index.html')
      : path.join(distDir, 'index.html')
    fs.mkdirSync(path.dirname(outPath), { recursive: true })
    fs.writeFileSync(outPath, html, 'utf8')
  }

  // Prerender /monitor/
  {
    const monitorPath = path.join(distDir, 'monitor', 'index.html')
    const tpl = fs.readFileSync(monitorPath, 'utf8')
    const meta = getMonitorMeta('en')
    const canonical = `${SITE_ORIGIN}/monitor/`
    const { head, body } = renderMonitor('en')
    const seoHead = buildSeoHead({
      canonical,
      title: meta.title,
      description: meta.description,
      ogLocale: 'en_US',
      jsonLd: {
        '@context': 'https://schema.org',
        '@type': 'SoftwareApplication',
        name: 'ServerBox Monitor',
        alternateName: ['Server Box Monitor'],
        applicationCategory: 'DeveloperApplication',
        operatingSystem: 'Linux',
        url: canonical,
        image: OG_IMAGE,
        description: meta.description,
        offers: { '@type': 'Offer', price: '0', priceCurrency: 'USD' },
        author: { '@type': 'Person', name: 'lollipopkit', url: 'https://github.com/lollipopkit' },
        sameAs: ['https://github.com/lollipopkit/flutter_server_box/tree/main/monitor'],
      },
    })
    fs.writeFileSync(
      monitorPath,
      injectPage(tpl, {
        lang: meta.lang,
        title: meta.title,
        description: meta.description,
        seoHead,
        svelteHead: head,
        body,
      }),
      'utf8',
    )
  }

  // Prerender /themes/
  {
    const themesPath = path.join(distDir, 'themes', 'index.html')
    const tpl = fs.readFileSync(themesPath, 'utf8')
    const meta = getThemesMeta('en')
    const canonical = `${SITE_ORIGIN}/themes/`
    const { head, body } = renderThemes('en')
    const seoHead = buildSeoHead({
      canonical,
      title: meta.title,
      description: meta.description,
      ogLocale: 'en_US',
      jsonLd: {
        '@context': 'https://schema.org',
        '@type': 'CollectionPage',
        name: meta.title,
        url: canonical,
        image: OG_IMAGE,
        description: meta.description,
        isPartOf: { '@type': 'WebSite', name: 'ServerBox', url: `${SITE_ORIGIN}/` },
      },
    })
    fs.writeFileSync(
      themesPath,
      injectPage(tpl, {
        lang: meta.lang,
        title: meta.title,
        description: meta.description,
        seoHead,
        svelteHead: head,
        body,
      }),
      'utf8',
    )
  }

  // Prerender localized /compare/ pages
  const compareTemplate = fs.readFileSync(path.join(distDir, 'compare', 'index.html'), 'utf8')
  for (const item of locales) {
    const meta = getCompareMeta(item.code)
    const canonical = item.slug ? `${SITE_ORIGIN}/${item.slug}/compare/` : `${SITE_ORIGIN}/compare/`
    const { head, body } = renderCompare(item.code)
    const seoHead = buildSeoHead({
      canonical,
      title: meta.title,
      description: meta.description,
      ogLocale: item.ogLocale,
      hreflangSubpath: 'compare',
      jsonLd: {
        '@context': 'https://schema.org',
        '@type': 'WebPage',
        name: meta.title,
        inLanguage: item.hreflang,
        url: canonical,
        image: OG_IMAGE,
        description: meta.description,
        isPartOf: { '@type': 'WebSite', name: 'ServerBox', url: `${SITE_ORIGIN}/` },
      },
    })
    const html = injectPage(compareTemplate, {
      lang: item.hreflang,
      title: meta.title,
      description: meta.description,
      seoHead,
      svelteHead: head,
      body,
    })
    const outPath = item.slug
      ? path.join(distDir, item.slug, 'compare', 'index.html')
      : path.join(distDir, 'compare', 'index.html')
    fs.mkdirSync(path.dirname(outPath), { recursive: true })
    fs.writeFileSync(outPath, html, 'utf8')
  }

  console.log(`Prerendered ${locales.length} homepages + ${locales.length} compare pages + /monitor/ + /themes/.`)
} finally {
  fs.rmSync(ssrDir, { recursive: true, force: true })
}
