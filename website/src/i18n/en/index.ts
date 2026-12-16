import type { BaseTranslation } from '../i18n-types.js'

const en: BaseTranslation = {
  meta: {
    lang: 'en',
    title: 'ServerBox — Server monitoring, SSH, and operations in one app',
    description:
      'Monitor and manage Linux, Unix, and Windows servers with live charts, a touch-ready SSH terminal, SFTP, Docker, systemd, S.M.A.R.T., widgets, and AI-assisted operations.',
  },
  nav: {
    features: 'Features',
    capabilities: 'Capabilities',
    download: 'Download',
    docs: 'Docs',
    themes: 'Themes',
    monitor: 'ServerBox Monitor',
    plugins: 'Plugins',
    otherApps: 'More',
    signIn: 'Sign in',
    languageLabel: 'Language',
  },
  hero: {
    titlePrefix: 'Every server,',
    titleSuffix: 'in your pocket.',
    subtitle:
      'Live telemetry, a touch-first SSH terminal, SFTP, containers, and AI-assisted ops—crafted into one fast, native workspace for mobile and desktop.',
    primaryAction: 'Download ServerBox',
    secondaryAction: 'Explore features',
  },
  screenshots: {
    label: 'Interactive ServerBox screenshots',
    one: 'ServerBox server overview screenshot',
    two: 'ServerBox status chart screenshot',
    three: 'ServerBox terminal screenshot',
    four: 'ServerBox file browser screenshot',
  },
  features: {
    title: 'Built for real-world ops.',
    subtitle:
      'Skip the laptop for routine checks and urgent fixes—every view is designed for fast, focused action.',
    list: {
      title: 'Server Overview',
      description:
        'Spot CPU, memory, disk, and network load across all nodes at a glance. Filter by tag or visualize nodes on an interactive 3D globe.',
    },
    charts: {
      title: 'Live Telemetry',
      description:
        'Real-time and historical charts for CPU, memory, swap, disk I/O, network, GPUs, sensors, and S.M.A.R.T. health.',
    },
    terminal: {
      title: 'SSH Terminal',
      description:
        'Built for touch with custom virtual keys for vim, tmux, and htop. Supports jump hosts, Agent forwarding, and ProxyCommand.',
    },
    files: {
      title: 'SFTP File Manager',
      description:
        'Browse, transfer, and edit remote configs in place with syntax highlighting and live Markdown previews.',
    },
    containers: {
      title: 'Docker & Podman',
      description:
        'Track containers grouped by Compose project. Inspect live resource usage, stream logs, open a shell, or restart services in one tap.',
    },
    processes: {
      title: 'Process Inspector',
      description:
        'Sort by CPU or memory, filter by user, name, or PID, and terminate runaway processes instantly.',
    },
    services: {
      title: 'Systemd Services',
      description:
        'Failed units are automatically pinned to the top so you can inspect journal logs and restart services immediately.',
    },
    users: {
      title: 'Users & Groups',
      description:
        'Audit system accounts, login shells, and sudo privileges. Create or remove users and groups without memorizing flags.',
    },
    agent: {
      title: 'AI Ops Agent',
      description:
        'Delegate diagnostics and routine maintenance to an integrated AI assistant connected to your own LLM providers, MCP servers, and skills.',
    },
    bench: {
      title: 'One-Tap Benchmark',
      description:
        'Run YABS to benchmark disk, network, and CPU performance and archive results to compare servers over time.',
    },
    virt: {
      title: 'Virtualization',
      description:
        'Control VMs and LXC containers on Proxmox VE and libvirt. Toggle power states, tune vCPU and memory, and open consoles.',
    },
    themes: {
      title: 'Theme Store',
      description:
        'Customize palettes, component styles, icons, and splash screens from the built-in store—or craft your own.',
    },
    workspace: {
      title: 'Multi-Pane Workspace',
      description:
        'Arrange terminals, file browsers, and live host status side by side in saved split-pane layouts.',
    },
    remoteDesktop: {
      title: 'Remote Desktop Hub',
      description:
        'Connect to graphical desktops over RDP and VNC with saved profiles, SSH tunneling, and adaptive scaling.',
    },
    storage: {
      title: 'Storage & S.M.A.R.T.',
      description:
        'Inspect disks, partitions, mounts, mdadm RAID arrays, ZFS pools, and drive health from a single view.',
    },
    shares: {
      title: 'Network Shares',
      description:
        'Manage SMB and NFS exports, client access rules, and share passwords without editing config files by hand.',
    },
    firewall: {
      title: 'Firewall Control',
      description:
        'Review and manage rules across UFW and firewalld with clear port, protocol, and source filters.',
    },
    scheduledTasks: {
      title: 'Scheduled Tasks',
      description:
        'View, create, edit, and toggle user crontab jobs with human-readable schedules and next-run previews.',
    },
    monitor: {
      title: 'Monitor Companion',
      description:
        'Pair with ServerBox Monitor over HTTPS without keeping SSH open for push alerts, historical metrics, and web management.',
    },
    snippets: {
      title: 'Command Snippets',
      description:
        'Save reusable scripts with variables, organize them by tag, and run them across one or multiple hosts.',
    },
    portForward: {
      title: 'Port Forwarding',
      description:
        'Configure local, remote, and SOCKS5 SSH tunnels with live status indicators and quick reconnect.',
    },
    globe: {
      title: '3D Server Globe',
      description:
        'Visualize every server node on an interactive 3D globe with real-time reachability and load indicators.',
    },
    settings: {
      title: 'Settings & Sync',
      description:
        'Configure appearance, terminal behavior, SSH keys, and end-to-end encrypted sync across all your devices.',
    },
  },
  capabilities: {
    title: 'One native workflow.',
    subtitle:
      'No juggling separate SSH clients, SFTP tools, and monitoring dashboards.',
    installIosPrompt: '# iOS',
    installReleasePrompt: '# Android, Linux, and Windows',
  },
  monitor: {
    metaTitle: 'ServerBox Monitor — Web panel, Docker apps and alerts for your server',
    metaDescription:
      'ServerBox Monitor brings a browser desktop, 40+ one-click Docker apps, ZFS/RAID storage, AI Agent ops, alerts, and encrypted backups to your server.',
    heroTitle: 'ServerBox Monitor',
    navPreview: 'Preview',
    navInstall: 'Install',
    navApp: 'ServerBox App',
    tagline: 'Your server, in the browser and the app.',
    subtitle:
      'A single lightweight daemon that gives any Linux machine a full browser desktop, one-click self-hosted apps, and instant HTTPS sync with the ServerBox app.',
    installAction: 'Install on Linux',
    previewAction: 'Watch the tour',
    previewTitle: 'See it in action',
    previewSubtitle:
      'A quick look at the browser desktop, one-click apps, and AI Agent mode running on a live server.',
    previewPlay: 'Play the ServerBox Monitor tour',
    previewYoutube: 'Watch on YouTube',
    featuresTitle: 'Everything on the server side',
    featuresSubtitle: 'One binary on the host—accessible from any browser or directly from the ServerBox app.',
    desk: {
      title: 'Browser Desktop',
      description:
        'Open your server URL for a windowed workspace with live metrics, files, terminal, containers, processes, and services.',
    },
    apps: {
      title: 'One-Click App Store',
      description:
        'Deploy 40+ self-hosted stacks via Docker Compose—Immich, Jellyfin, Gitea, Home Assistant—plus Tailscale, reverse proxies, and local LLMs.',
    },
    storage: {
      title: 'Storage & NAS Sharing',
      description:
        'Partition and mount disks, build RAID arrays and ZFS pools, monitor S.M.A.R.T., and share folders over SMB and NFS.',
    },
    agent: {
      title: 'Autonomous Agent Mode',
      description:
        'Assign tasks to an AI agent that plans steps, asks before risky commands, gates sudo behind your approval, and talks to apps via MCP.',
    },
    alerts: {
      title: 'Multi-Channel Alerts',
      description:
        'Push CPU, memory, disk, and service alerts to the ServerBox app, Telegram, Discord, ntfy, Bark, ServerChan, email, or webhooks.',
    },
    backups: {
      title: 'Encrypted Backups',
      description:
        'Back up settings to WebDAV with age encryption, and schedule automated container volume snapshots to local or external disks.',
    },
    security: {
      title: 'Audited & Encrypted',
      description:
        'Single-account auth with HTTPS enforcement for mutations, encrypted credentials at rest, and full audit logs for sign-ins and root actions.',
    },
    app: {
      title: 'Seamless App Sync',
      description:
        'Connect from the ServerBox app over HTTPS alongside or instead of SSH for historical charts, push alerts, Agent tasks, and web apps.',
    },
    installTitle: 'Install on Linux',
    installSubtitle: 'Deploy as a service on your existing Linux server with one command.',
    promptUser: '# systemd: user service under your own account',
    promptOpenrc: '# OpenRC (Alpine): registered by root, runs as your user',
    promptRoot: '# systemd or OpenRC: system-wide service as root',
    linuxNote:
      'Permissions match the account it runs under. Replace install with upgrade or uninstall anytime.',
    copy: 'Copy install command',
    note: 'ServerBox Monitor is free and open source under AGPLv3.',
    docs: 'Monitor docs',
    appAction: 'Get the app',
  },
  themes: {
    title: 'Make it yours.',
    subtitle:
      'Preview official themes live below. Install in one tap from Settings → Appearance → Theme Store, or import a .fsbt package.',
    empty:
      'No official themes yet. Check the theme authoring guide to build and submit your own.',
    note:
      'Every store package is verified against its SHA-256 checksum before installation.',
    authoring: 'Theme guide',
    download: 'Download .fsbt',
    source: 'Source',
    light: 'Light',
    dark: 'Dark',
    search: 'Search themes',
    modeLabel: 'Mode',
    all: 'All',
    sortLabel: 'Sort',
    sortName: 'Name',
    sortUpdated: 'Recently updated',
    noMatch: 'No matching themes. Try another keyword or mode.',
    storeTitle: 'Theme Store',
    storeSubtitle:
      'Explore official ServerBox themes and icon packs rendered live with their real palettes, components, and icons.',
    browse: 'Browse Theme Store',
    back: 'All themes',
    details: 'Details',
    icons: 'Icons',
    tabIcons: 'Tab bar & active states',
    navIcons: 'Navigation symbols',
    palette: 'Color Palette',
    components: 'Components',
    splash: 'Splash screen',
    install: 'Install',
    installSteps:
      'In ServerBox, go to Settings → Appearance → Theme Store and pick {name}, or download the .fsbt file and choose Install Theme → File.',
    base: 'Default',
    hovered: 'Hovered',
    pressed: 'Pressed',
    disabled: 'Disabled',
    loadFailed: 'Could not load theme preview.',
    retry: 'Retry',
    iconPacks: 'Icon Packs',
    iconPacksSubtitle:
      'Mix and match icon packs with any theme via Settings → Appearance → Theme Store → Icon Packs.',
  },
  plugins: {
    title: 'Extend ServerBox',
    subtitle:
      'Add new capabilities with official ServerBox plugins.',
    empty: 'No official plugins yet.',
    download: 'Download',
  },
  download: {
    title: 'Native on every platform.',
    subtitle:
      'Pick your platform and preferred package source below.',
    copied: 'Command copied',
    copyPrompt: 'Copy install command:',
    note:
      'For push notifications, home screen widgets, and historical charts without keeping SSH open, pair the app with ServerBox Monitor.',
  },
  cta: {
    title: 'Free & open source under AGPLv3.',
    subtitle:
      'Inspect the code, contribute on GitHub, or grab the latest release for your device.',
    appStoreAction: 'App Store',
    githubAction: 'GitHub Releases',
  },
  pride: {
    badge: 'LGBTQ+ Friendly',
    title: 'Built with Pride.',
    description:
      'ServerBox proudly supports the LGBTQ+ community. The official Pride theme ships in the Theme Store with Rainbow, Trans, and Nonbinary flag variants.',
    rainbow: 'Rainbow',
    trans: 'Trans',
    nonbinary: 'Nonbinary',
  },
  otherApps: {
    title: 'More from lollipopkit.',
    subtitle:
      'Companion cloud services and native apps built with the same focus on speed and clean design.',
    servicesHeading: 'Services',
    appsHeading: 'Apps',
    llmapi: {
      title: 'LLM API',
      description:
        'Unified API gateway for frontier LLMs—plug straight into ServerBox AI Agent, LLMBox, or your own tools.',
    },
    uptimer: {
      title: 'Uptimer',
      description:
        'Lightweight uptime monitoring and status pages for your websites, APIs, and servers with instant alerts.',
    },
    llmbox: {
      title: 'LLMBox',
      tag: 'iOS · Android · macOS · Linux · Windows',
      description:
        'A fast, native third-party client for OpenAI and compatible LLM APIs, featuring local-first chat history, tool calling, and custom endpoints.',
      action: 'GitHub',
    },
    mfuse: {
      title: 'MFuse',
      tag: 'macOS · File Provider',
      description:
        'Mount SFTP, S3, WebDAV, and remote storage directly inside macOS Finder through Apple’s native File Provider—no kernel extensions required.',
      action: 'mfuse.lollipopkit.com',
    },
  },
  compare: {
    metaTitle: 'ServerBox vs Termius, ServerCat & JuiceSSH',
    metaDescription:
      'Compare ServerBox with Termius, ServerCat and JuiceSSH across open-source licensing, pricing, platforms, SSH/Mosh terminal, SFTP, live monitoring, and Docker management.',
    title: 'ServerBox vs Termius, ServerCat & JuiceSSH',
    subtitle:
      'An objective comparison across licensing, platforms, terminal, SFTP, live telemetry, Docker, and self-hosted operations.',
    capability: 'Capability',
    rows: {
      license: {
        label: 'License',
        serverbox: 'Open source (AGPL-3.0)',
        termius: 'Proprietary',
        servercat: 'Proprietary',
        juicessh: 'Proprietary',
      },
      pricing: {
        label: 'Core pricing',
        serverbox: 'Free',
        termius: 'Freemium (subscription for sync, port forwarding, teams)',
        servercat: 'Freemium (monitoring free; subscription or lifetime Pro)',
        juicessh: 'Freemium (one-time Pro unlock)',
      },
      platforms: {
        label: 'Platforms',
        serverbox: 'iOS, Android, macOS, Windows, Linux',
        termius: 'iOS, Android, macOS, Windows, Linux',
        servercat: 'iOS, iPadOS, macOS',
        juicessh: 'Android only',
      },
      terminal: {
        label: 'SSH & Mosh terminal',
        serverbox: 'Yes',
        termius: 'Yes',
        servercat: 'SSH (Pro); no Mosh',
        juicessh: 'Yes',
      },
      sftp: {
        label: 'Built-in SFTP & editor',
        serverbox: 'Yes (included)',
        termius: 'Yes (included in Starter)',
        servercat: 'SFTP (Pro)',
        juicessh: 'Via plugins / limited',
      },
      monitoring: {
        label: 'Live server monitoring',
        serverbox: 'Yes (CPU, RAM, disk, net, GPU, temp, S.M.A.R.T.)',
        termius: 'No',
        servercat: 'Yes (CPU, RAM, disk, net, GPU)',
        juicessh: 'No',
      },
      containers: {
        label: 'Docker & Podman',
        serverbox: 'Yes',
        termius: 'No',
        servercat: 'Docker (view free, manage Pro)',
        juicessh: 'No',
      },
      hostOps: {
        label: 'systemd, processes, firewall & cron',
        serverbox: 'Yes',
        termius: 'No',
        servercat: 'Basic host & process views',
        juicessh: 'No',
      },
      virt: {
        label: 'Proxmox VE / libvirt & BMC',
        serverbox: 'Yes',
        termius: 'No',
        servercat: 'No',
        juicessh: 'No',
      },
      webDesktop: {
        label: 'Self-hosted Monitor & web desktop',
        serverbox: 'Yes (ServerBox Monitor)',
        termius: 'No',
        servercat: 'No',
        juicessh: 'No',
      },
      sync: {
        label: 'Encrypted cross-device sync',
        serverbox: 'Yes (WebDAV / iCloud, E2E)',
        termius: 'Cloud subscription',
        servercat: 'iCloud (Pro, Apple only)',
        juicessh: 'Cloud sync (Pro)',
      },
      widgets: {
        label: 'Home screen widgets',
        serverbox: 'Yes (iOS, Android, macOS)',
        termius: 'No',
        servercat: 'Yes (iOS, macOS)',
        juicessh: 'No',
      },
    },
    fitServerboxTitle: 'When ServerBox fits best',
    fitServerbox1:
      'One native app across iOS, Android, macOS, Windows, and Linux for live telemetry, SSH/Mosh, SFTP, Docker/Podman, systemd, S.M.A.R.T., and Proxmox VE without a recurring subscription.',
    fitServerbox2:
      'Open-source software under AGPL-3.0 where credentials and end-to-end encrypted backups stay under your control on WebDAV or iCloud.',
    fitServerbox3:
      'Optional self-hosted ServerBox Monitor for a browser desktop, one-click Docker stacks, historical metrics, and alerts.',
    fitOthersTitle: 'When another tool may fit',
    fitTermius:
      'Termius fits teams that need managed commercial vaults, SSO/SCIM administration, and paid SaaS support.',
    fitServerCat:
      'ServerCat fits Apple-only users (iPhone, iPad, Mac) who want a native Apple monitoring and Docker app without Android, Windows, Linux, Podman, or Proxmox VE.',
    fitJuiceSSH:
      'JuiceSSH fits Android-only users who only need a lightweight SSH terminal without desktop or iOS sync.',
    ctaTitle: 'Try ServerBox on your devices.',
    ctaSubtitle:
      'Free and open source under AGPL-3.0. Download the app or explore the documentation.',
    ctaDownload: 'Download ServerBox',
    ctaMonitor: 'Explore Monitor',
  },
  footer: {
    features: 'Features',
    capabilities: 'Capabilities',
    compare: 'Compare',
    releases: 'Releases',
  },
}

export default en
