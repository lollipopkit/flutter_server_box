import type { Translation } from '../i18n-types.js'

const it: Translation = {
  meta: {
    lang: 'it',
    title: 'ServerBox — Monitoraggio server, SSH e operazioni in un’unica app',
    description:
      'Gestisci server Linux, Unix e Windows con grafici in tempo reale, terminale SSH touch, SFTP, Docker, systemd, S.M.A.R.T., widget e agente IA.',
  },
  nav: {
    features: 'Funzionalità',
    capabilities: 'Capacità',
    download: 'Scarica',
    docs: 'Docs',
    themes: 'Temi',
    monitor: 'ServerBox Monitor',
    plugins: 'Plugin',
    otherApps: 'Altro',
    signIn: 'Accedi',
    languageLabel: 'Lingua',
  },
  hero: {
    titlePrefix: 'Ogni tuo server,',
    titleSuffix: 'sempre in tasca.',
    subtitle:
      'Telemetria in tempo reale, terminale SSH ottimizzato per il touch, SFTP, container e operazioni assistite dall’IA in un unico workspace nativo per mobile e desktop.',
    primaryAction: 'Scarica ServerBox',
    secondaryAction: 'Esplora le funzioni',
  },
  screenshots: {
    label: 'Screenshot interattivi di ServerBox',
    one: 'Screenshot panoramica server ServerBox',
    two: 'Screenshot grafici ServerBox',
    three: 'Screenshot terminale ServerBox',
    four: 'Screenshot del browser file di ServerBox',
  },
  features: {
    title: 'Progettato per l’operatività reale.',
    subtitle:
      'Controlli rapidi ed emergenze risolte senza dover aprire il portatile.',
    list: {
      title: 'Panoramica server',
      description:
        'Stato di connessione e carico di CPU, memoria, disco e rete a colpo d’occhio. Filtra per tag o visualizza i nodi sul globo 3D.',
    },
    charts: {
      title: 'Telemetria in tempo reale',
      description:
        'Grafici live e storici per CPU, memoria, swap, I/O disco, rete, GPU, sensori e salute S.M.A.R.T.',
    },
    terminal: {
      title: 'Terminale SSH touch',
      description:
        'Tasti virtuali dedicati per usare vim, tmux e htop comodamente dal telefono. Supporto nativo per jump host e ProxyCommand.',
    },
    files: {
      title: 'File manager SFTP',
      description:
        'Sfoglia, trasferisci e modifica i file remoti sul posto con anteprima Markdown formattata.',
    },
    containers: {
      title: 'Docker & Podman',
      description:
        'Container raggruppati per progetto Compose con metriche live, riavvio rapido, streaming dei log e shell interna.',
    },
    processes: {
      title: 'Gestione processi',
      description:
        'Ordina per CPU o memoria, cerca per nome, utente o PID e termina all’istante i processi fuori controllo.',
    },
    services: {
      title: 'Servizi systemd',
      description:
        'Le unità in errore vengono fissate automaticamente in cima alla lista per leggere i log e riavviare il servizio con un tocco.',
    },
    users: {
      title: 'Utenti e gruppi',
      description:
        'Verifica account di sistema, login shell e permessi sudo. Gestisci utenti e gruppi senza ricordare la sintassi da terminale.',
    },
    agent: {
      title: 'Agente IA integrato',
      description:
        'Collega i tuoi provider LLM, server MCP e skill per delegare diagnosi dei log e manutenzione ordinaria.',
    },
    bench: {
      title: 'Benchmark in un tocco',
      description:
        'Esegui YABS per misurare disco, rete e CPU e archivia i risultati per confrontare i tuoi server nel tempo.',
    },
    virt: {
      title: 'Virtualizzazione',
      description:
        'Controlla VM e container su Proxmox VE e libvirt: alimentazione, vCPU, memoria, dischi e console integrata.',
    },
    themes: {
      title: 'Store dei temi',
      description:
        'Personalizza palette, icone, sfondi e schermate di avvio dallo store integrato oppure crea il tuo tema.',
    },
    workspace: {
      title: 'Workspace multipannello',
      description:
        'Affianca terminali, gestori file e stato live degli host in layout divisi salvati per ogni flusso di lavoro.',
    },
    remoteDesktop: {
      title: 'Desktop remoto',
      description:
        'Collegati a desktop grafici tramite RDP e VNC con profili salvati, tunnel SSH e ridimensionamento adattivo.',
    },
    storage: {
      title: 'Archiviazione e S.M.A.R.T.',
      description:
        'Controlla dischi, partizioni, mount, array RAID mdadm, pool ZFS e stato di salute da un’unica vista.',
    },
    shares: {
      title: 'Condivisioni di rete',
      description:
        'Gestisci condivisioni SMB e NFS, regole di accesso client e password senza modificare manualmente i file di configurazione.',
    },
    firewall: {
      title: 'Gestione firewall',
      description:
        'Ispeziona e gestisci le regole su UFW e firewalld con filtri chiari per porta, protocollo e sorgente.',
    },
    scheduledTasks: {
      title: 'Attività pianificate',
      description:
        'Visualizza, crea, modifica e attiva job crontab utente con pianificazioni leggibili e anteprima della prossima esecuzione.',
    },
    monitor: {
      title: 'ServerBox Monitor',
      description:
        'Abbina ServerBox Monitor via HTTPS senza mantenere SSH aperto per notifiche push, metriche storiche e gestione web.',
    },
    snippets: {
      title: 'Snippet di comandi',
      description:
        'Salva script riutilizzabili con variabili, organizzali per tag ed eseguili su uno o più server.',
    },
    portForward: {
      title: 'Port forwarding',
      description:
        'Configura tunnel SSH locali, remoti e SOCKS5 con indicatori di stato live e riconnessione rapida.',
    },
    globe: {
      title: 'Globo 3D dei server',
      description:
        'Visualizza ogni nodo su un globo 3D interattivo con raggiungibilità e carico in tempo reale.',
    },
    settings: {
      title: 'Impostazioni e sincronizzazione',
      description:
        'Configura aspetto, terminale, chiavi SSH e sincronizzazione crittografata end-to-end tra tutti i tuoi dispositivi.',
    },
  },
  capabilities: {
    title: 'Un unico flusso di lavoro nativo.',
    subtitle:
      'Basta passare continuamente tra client SSH, tool SFTP e dashboard di monitoraggio.',
    installIosPrompt: '# iOS',
    installReleasePrompt: '# Android, Linux e Windows',
  },
  monitor: {
    metaTitle: 'ServerBox Monitor — Il compagno lato server di ServerBox',
    metaDescription:
      'ServerBox Monitor porta sul tuo server un desktop nel browser, oltre 40 app Docker in un clic, gestione ZFS/RAID, modalità Agent IA, avvisi e backup cifrati.',
    heroTitle: 'ServerBox Monitor',
    navPreview: 'Demo',
    navInstall: 'Installa',
    navApp: 'App ServerBox',
    tagline: 'Il tuo server, nel browser e nell’app.',
    subtitle:
      'Un singolo demone leggero che offre a qualsiasi macchina Linux un desktop completo nel browser, oltre 40 app self-hosted e sincronizzazione HTTPS con ServerBox.',
    installAction: 'Installa su Linux',
    previewAction: 'Guarda la demo',
    previewTitle: 'Guardalo in azione',
    previewSubtitle:
      'Breve tour su un server reale: desktop nel browser, app in un clic e modalità Agent IA.',
    previewPlay: 'Riproduci il tour di ServerBox Monitor',
    previewYoutube: 'Guarda su YouTube',
    featuresTitle: 'Tutto ciò che serve lato server',
    featuresSubtitle: 'Un solo binario sulla macchina, accessibile da qualsiasi browser o dall’app ServerBox.',
    desk: {
      title: 'Desktop nel browser',
      description:
        'Apri l’URL del server per gestire stato, file, terminale, container, processi e servizi in finestre indipendenti.',
    },
    apps: {
      title: 'App Store in un clic',
      description:
        'Distribuisci oltre 40 servizi Docker Compose (Immich, Jellyfin, Gitea, Home Assistant) più Tailscale, reverse proxy e modelli IA locali.',
    },
    storage: {
      title: 'Storage e condivisione NAS',
      description:
        'Partiziona e monta dischi, crea array RAID e pool ZFS, controlla S.M.A.R.T. e condividi cartelle via SMB e NFS.',
    },
    agent: {
      title: 'Modalità Agent autonoma',
      description:
        'Affida un compito all’agente IA: pianifica i passaggi, chiede conferma per i comandi rischiosi, usa sudo solo col tuo permesso e dialoga via MCP.',
    },
    alerts: {
      title: 'Avvisi multicanale',
      description:
        'Regole su CPU, memoria, dischi e servizi con notifiche su app, Telegram, Discord, ntfy, Bark, ServerChan, e-mail o webhook.',
    },
    backups: {
      title: 'Backup cifrati',
      description:
        'Configurazione salvata su WebDAV con cifratura age; volumi dei container salvati automaticamente sul disco scelto.',
    },
    security: {
      title: 'Cifrato e tracciato',
      description:
        'Accesso a singolo account, HTTPS obbligatorio per le modifiche, credenziali cifrate a riposo e audit log completo.',
    },
    app: {
      title: 'Sincronizzazione con l’app',
      description:
        'Aggiungi il server via HTTPS in ServerBox al posto o insieme a SSH per grafici storici, notifiche push, widget e task Agent.',
    },
    installTitle: 'Installa su Linux',
    installSubtitle: 'Installa ServerBox Monitor come servizio sul tuo server Linux con un solo comando.',
    promptUser: '# systemd: servizio utente con il tuo account',
    promptOpenrc: '# OpenRC (Alpine): registrato da root, eseguito col tuo utente',
    promptRoot: '# systemd o OpenRC: servizio di sistema come root',
    linuxNote:
      'I permessi dipendono dall’account di esecuzione. Sostituisci install con upgrade o uninstall per aggiornare o rimuovere.',
    copy: 'Copia comando',
    note: 'ServerBox Monitor è open source con licenza AGPLv3, proprio come l’app.',
    docs: 'Docs Monitor',
    appAction: 'Scarica l’app',
  },
  themes: {
    title: 'Fallo tuo.',
    subtitle:
      'Prova in anteprima i temi ufficiali qui sotto. Installali da Impostazioni → Aspetto → Negozio temi o importa un file .fsbt.',
    empty:
      'Nessun tema ufficiale presente. Consulta la guida per creare e inviare il tuo.',
    note:
      'Ogni pacchetto viene verificato tramite checksum SHA-256 prima dell’installazione.',
    authoring: 'Guida ai temi',
    download: 'Scarica .fsbt',
    source: 'Sorgente',
    light: 'Chiaro',
    dark: 'Scuro',
    search: 'Cerca temi o icone',
    modeLabel: 'Modalità',
    all: 'Tutti',
    sortLabel: 'Ordina',
    sortName: 'Nome',
    sortUpdated: 'Recenti',
    noMatch: 'Nessun tema trovato. Prova un altro termine o modalità.',
    storeTitle: 'Negozio temi',
    storeSubtitle:
      'Esplora tutti i temi e i pacchetti di icone ufficiali renderizzati dal vivo con colori, componenti e icone reali.',
    browse: 'Apri il Negozio temi',
    back: 'Tutti i temi',
    details: 'Dettagli',
    icons: 'Icone',
    tabIcons: 'Schede e stato attivo',
    navIcons: 'Simboli di navigazione',
    palette: 'Palette colori',
    components: 'Componenti',
    splash: 'Schermata iniziale',
    install: 'Installazione',
    installSteps:
      'Nell’app apri Impostazioni → Aspetto → Negozio temi e scegli {name}, oppure scarica il file .fsbt e seleziona Installa tema → File.',
    base: 'Normale',
    hovered: 'Al passaggio',
    pressed: 'Premuto',
    disabled: 'Disattivato',
    loadFailed: 'Impossibile caricare l’anteprima del tema.',
    retry: 'Riprova',
    iconPacks: 'Pacchetti di icone',
    iconPacksSubtitle:
      'Combina liberamente i pacchetti di icone con qualsiasi tema da Impostazioni → Aspetto → Negozio temi → Pacchetti di icone.',
  },
  plugins: {
    title: 'Estendi ServerBox',
    subtitle:
      'Aggiungi nuove funzionalità con i plugin ufficiali.',
    empty: 'Nessun plugin ufficiale disponibile.',
    download: 'Scarica',
  },
  download: {
    title: 'Nativo su ogni piattaforma.',
    subtitle:
      'Scegli il tuo sistema operativo e il canale di distribuzione preferito.',
    copied: 'Comando copiato',
    copyPrompt: 'Copia questo comando:',
    note:
      'Consiglio: abbina ServerBox Monitor sul server per sbloccare notifiche push, widget e grafici storici.',
  },
  cta: {
    title: 'Gratuito e open source sotto AGPLv3.',
    subtitle:
      'Esplora il codice su GitHub o scarica l’ultima versione per il tuo dispositivo.',
    appStoreAction: 'App Store',
    githubAction: 'GitHub Releases',
  },
  pride: {
    badge: 'LGBTQ+ Friendly',
    title: 'Creato con Orgoglio.',
    description:
      'ServerBox sostiene con orgoglio la comunità LGBTQ+. Il tema ufficiale Pride nello store include le varianti Rainbow, Trans e Nonbinary.',
    rainbow: 'Rainbow',
    trans: 'Trans',
    nonbinary: 'Nonbinary',
  },
  otherApps: {
    title: 'Altri servizi e app.',
    subtitle:
      'Servizi cloud e app native realizzati con la stessa attenzione a velocità, pulizia e praticità.',
    servicesHeading: 'Servizi',
    appsHeading: 'App',
    llmapi: {
      title: 'LLM API',
      description:
        'Gateway API unificato per i principali modelli LLM, pronto per l’agente IA di ServerBox, LLMBox o i tuoi strumenti.',
    },
    uptimer: {
      title: 'Uptimer',
      description:
        'Monitoraggio leggero dell’uptime e pagine di stato per siti web, API e server con avvisi immediati.',
    },
    llmbox: {
      title: 'LLMBox',
      tag: 'iOS · Android · macOS · Linux · Windows',
      description:
        'Client nativo e veloce per le API OpenAI e modelli compatibili, con cronologia locale, tool calling ed endpoint personalizzati.',
      action: 'GitHub',
    },
    mfuse: {
      title: 'MFuse',
      tag: 'macOS · File Provider',
      description:
        'Monta SFTP, S3, WebDAV e storage remoti direttamente nel Finder di macOS tramite il File Provider nativo, senza estensioni del kernel.',
      action: 'mfuse.lollipopkit.com',
    },
  },
  compare: {
    metaTitle: 'ServerBox vs Termius, ServerCat e JuiceSSH',
    metaDescription:
      'Confronta ServerBox con Termius, ServerCat e JuiceSSH su licenza open source, prezzi, piattaforme, terminale SSH/Mosh, SFTP, monitoraggio live e Docker.',
    title: 'ServerBox vs Termius, ServerCat e JuiceSSH',
    subtitle:
      'Un confronto oggettivo su licenza, piattaforme, terminale, SFTP, telemetria in tempo reale, Docker e gestione self-hosted.',
    capability: 'Funzionalità',
    rows: {
      license: {
        label: 'Licenza',
        serverbox: 'Open source (AGPL-3.0)',
        termius: 'Proprietaria',
        servercat: 'Proprietaria',
        juicessh: 'Proprietaria',
      },
      pricing: {
        label: 'Prezzi',
        serverbox: 'Gratuito',
        termius: 'Freemium (abbonamento per sync, port forwarding, team)',
        servercat: 'Freemium (monitoraggio gratis; Pro abbonamento o a vita)',
        juicessh: 'Freemium (sblocco Pro una tantum)',
      },
      platforms: {
        label: 'Piattaforme',
        serverbox: 'iOS, Android, macOS, Windows, Linux',
        termius: 'iOS, Android, macOS, Windows, Linux',
        servercat: 'iOS, iPadOS, macOS',
        juicessh: 'Solo Android',
      },
      terminal: {
        label: 'Terminale SSH e Mosh',
        serverbox: 'Sì',
        termius: 'Sì',
        servercat: 'SSH (Pro); senza Mosh',
        juicessh: 'Sì',
      },
      sftp: {
        label: 'SFTP ed editor integrati',
        serverbox: 'Sì (incluso)',
        termius: 'Sì (incluso in Starter)',
        servercat: 'SFTP (Pro)',
        juicessh: 'Via plugin / limitato',
      },
      monitoring: {
        label: 'Monitoraggio server live',
        serverbox: 'Sì (CPU, RAM, disco, rete, GPU, temp., S.M.A.R.T.)',
        termius: 'No',
        servercat: 'Sì (CPU, RAM, disco, rete, GPU)',
        juicessh: 'No',
      },
      containers: {
        label: 'Docker e Podman',
        serverbox: 'Sì',
        termius: 'No',
        servercat: 'Docker (vista gratis, gestione Pro)',
        juicessh: 'No',
      },
      hostOps: {
        label: 'systemd, processi, firewall e cron',
        serverbox: 'Sì',
        termius: 'No',
        servercat: 'Vista base host e processi',
        juicessh: 'No',
      },
      virt: {
        label: 'Proxmox VE / libvirt e BMC',
        serverbox: 'Sì',
        termius: 'No',
        servercat: 'No',
        juicessh: 'No',
      },
      webDesktop: {
        label: 'Monitor self-hosted e desktop web',
        serverbox: 'Sì (ServerBox Monitor)',
        termius: 'No',
        servercat: 'No',
        juicessh: 'No',
      },
      sync: {
        label: 'Sync crittografato tra dispositivi',
        serverbox: 'Sì (WebDAV / iCloud, E2E)',
        termius: 'Abbonamento cloud',
        servercat: 'iCloud (Pro, solo Apple)',
        juicessh: 'Cloud sync (Pro)',
      },
      widgets: {
        label: 'Widget schermata Home',
        serverbox: 'Sì (iOS, Android, macOS)',
        termius: 'No',
        servercat: 'Sì (iOS, macOS)',
        juicessh: 'No',
      },
    },
    fitServerboxTitle: 'Quando scegliere ServerBox',
    fitServerbox1:
      'Un’unica app nativa su iOS, Android, macOS, Windows e Linux per telemetria live, SSH/Mosh, SFTP, Docker/Podman, systemd, S.M.A.R.T. e Proxmox VE senza abbonamenti.',
    fitServerbox2:
      'Software open source AGPL-3.0 in cui credenziali e backup crittografati restano sotto il tuo controllo su WebDAV o iCloud.',
    fitServerbox3:
      'ServerBox Monitor opzionale per desktop web, app Docker con un clic, metriche storiche e notifiche.',
    fitOthersTitle: 'Quando un altro strumento può andare meglio',
    fitTermius:
      'Termius è adatto ai team che richiedono vault commerciali gestiti, SSO/SCIM e supporto SaaS a pagamento.',
    fitServerCat:
      'ServerCat è adatto a chi usa solo dispositivi Apple (iPhone, iPad, Mac) per monitoraggio SSH e Docker senza Android, Windows, Linux, Podman o Proxmox VE.',
    fitJuiceSSH:
      'JuiceSSH resta un client leggero solo per Android se ti serve unicamente un terminale SSH essenziale.',
    ctaTitle: 'Prova ServerBox sui tuoi dispositivi.',
    ctaSubtitle: 'Gratuito e open source sotto AGPL-3.0. Scarica l’app o leggi la documentazione.',
    ctaDownload: 'Scarica ServerBox',
    ctaMonitor: 'Scopri Monitor',
  },
  footer: {
    features: 'Funzionalità',
    capabilities: 'Capacità',
    compare: 'Confronto',
    releases: 'Release',
  },
}

export default it
