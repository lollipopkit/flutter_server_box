import type { Translation } from '../i18n-types.js'

const ja: Translation = {
  meta: {
    lang: 'ja',
    title: 'ServerBox — サーバー監視、SSH、運用をひとつにまとめたネイティブアプリ',
    description:
      'リアルタイムグラフ、タッチ対応 SSH ターミナル、SFTP、Docker、systemd、S.M.A.R.T.、ウィジェット、AI エージェントで Linux・Unix・Windows サーバーを快適に管理。',
  },
  nav: {
    features: '機能',
    capabilities: 'ツール',
    download: 'ダウンロード',
    docs: 'ドキュメント',
    themes: 'テーマ',
    monitor: 'ServerBox Monitor',
    plugins: 'プラグイン',
    otherApps: 'その他',
    signIn: 'ログイン',
    languageLabel: '言語',
  },
  hero: {
    titlePrefix: 'すべてのサーバーを、',
    titleSuffix: 'その手の中に。',
    subtitle:
      'リアルタイム監視、タッチ操作に最適化した SSH ターミナル、SFTP、コンテナ管理、AI エージェントを、軽快なネイティブワークスペースに凝縮。',
    primaryAction: 'ダウンロード',
    secondaryAction: '機能を見る',
  },
  screenshots: {
    label: 'ServerBox のインタラクティブなスクリーンショット',
    one: 'ServerBox サーバー概要のスクリーンショット',
    two: 'ServerBox 状態チャートのスクリーンショット',
    three: 'ServerBox ターミナルのスクリーンショット',
    four: 'ServerBox ファイルブラウザのスクリーンショット',
  },
  features: {
    title: '現場のサーバー運用のために。',
    subtitle:
      '日常のチェックから緊急対応まで、PC を開かずに素早く完結できます。',
    list: {
      title: 'サーバー一覧',
      description:
        '全ノードの死活状態と CPU・メモリ・ディスク・通信量をひと目で把握。タグでの絞り込みや 3D 地球儀でのロケーション表示に対応。',
    },
    charts: {
      title: 'リアルタイム＆履歴チャート',
      description:
        'CPU、メモリ、スワップ、ディスク I/O、ネットワークに加え、GPU、センサー、S.M.A.R.T. 状態をライブ表示・履歴比較。',
    },
    terminal: {
      title: 'SSH ターミナル',
      description:
        'vim、tmux、htop も快適に扱える仮想キーを搭載。踏み台サーバーや ProxyCommand にもネイティブ対応。',
    },
    files: {
      title: 'SFTP ファイル管理',
      description:
        'リモートファイルの閲覧・転送・その場での編集に対応。Markdown はリアルタイムでプレビュー表示。',
    },
    containers: {
      title: 'Docker & Podman',
      description:
        'Compose プロジェクト単位でコンテナを整理。リソース監視、ワンタップ再起動、ログ追跡、コンテナ内シェル接続が可能。',
    },
    processes: {
      title: 'プロセスマネージャー',
      description:
        'CPU・メモリ順のソートや名前・ユーザー・PID 検索で暴走プロセスを即座に特定し、その場で終了。',
    },
    services: {
      title: 'Systemd サービス',
      description:
        '異常終了したユニットを自動的に最上部へ固定。ワンタップでサービスの再起動やジャーナルログの確認が行えます。',
    },
    users: {
      title: 'ユーザーと権限',
      description:
        'アカウント一覧、ログインシェル、sudo 権限を視覚的に監査。コマンドを暗記せずにユーザーやグループを追加・編集。',
    },
    agent: {
      title: 'AI エージェント',
      description:
        '好みの LLM プロバイダー、MCP サーバー、スキルを接続し、障害調査や定型オペレーションを AI アシスタントに委任。',
    },
    bench: {
      title: 'ワンタップ・ベンチマーク',
      description:
        'YABS を実行してディスク・ネットワーク・CPU 性能を測定し、履歴として保存・比較できます。',
    },
    virt: {
      title: '仮想化基盤の管理',
      description:
        'Proxmox VE や libvirt 上の VM・コンテナを操作。電源制御、vCPU・メモリ・ディスクの調整、コンソール接続に対応。',
    },
    themes: {
      title: 'テーマストア',
      description:
        '配色・背景・アイコン・起動画面をアプリ内ストアからワンタップで着せ替え。自作テーマの作成も可能。',
    },
    workspace: {
      title: 'マルチペイン・ワークスペース',
      description:
        'ターミナル、ファイルブラウザ、リアルタイム監視を分割ペインに並べて保存し、作業ごとに切り替えられます。',
    },
    remoteDesktop: {
      title: 'リモートデスクトップ',
      description:
        'RDP や VNC で GUI デスクトップへ接続。プロファイル保存、SSH トンネル経由の接続、画面スケーリングに対応。',
    },
    storage: {
      title: 'ストレージ & S.M.A.R.T.',
      description:
        'ディスク、パーティション、マウント、mdadm RAID、ZFS プール、ドライブ健康状態をひとつの画面で確認。',
    },
    shares: {
      title: 'ネットワーク共有',
      description:
        'SMB / NFS の共有フォルダ、クライアント許可ルール、アクセスパスワードを設定ファイルを手編集せずに管理。',
    },
    firewall: {
      title: 'ファイアウォール管理',
      description:
        'UFW と firewalld のルールをポート・プロトコル・送信元ごとにわかりやすく確認・管理できます。',
    },
    scheduledTasks: {
      title: 'スケジュールタスク',
      description:
        'ユーザーの crontab ジョブをわかりやすいスケジュール表記と次回実行予定とともに閲覧・作成・編集・切り替えできます。',
    },
    monitor: {
      title: 'ServerBox Monitor 連携',
      description:
        'SSH を常時接続せずに HTTPS 経由で Monitor と連携し、プッシュ通知、履歴メトリクス、Web 管理を利用できます。',
    },
    snippets: {
      title: 'コマンドスニペット',
      description:
        '変数付きスクリプトをタグ別に保存し、単一または複数のサーバーへワンタップで実行。',
    },
    portForward: {
      title: 'ポートフォワーディング',
      description:
        'ローカル・リモート・SOCKS5 の SSH トンネルを構成し、接続状態の確認と素早い再接続が可能。',
    },
    globe: {
      title: '3D サーバー地球儀',
      description:
        'インタラクティブな 3D 地球儀上に全ノードを配置し、到達性と負荷をリアルタイムに俯瞰。',
    },
    settings: {
      title: '設定と暗号化同期',
      description:
        '外観、ターミナル設定、SSH 鍵、端末間のエンドツーエンド暗号化同期をまとめて管理。',
    },
  },
  capabilities: {
    title: 'すべての運用ツールを、ひとつに。',
    subtitle:
      'ターミナル、SFTP クライアント、監視ダッシュボードを行き来する必要はもうありません。',
    installIosPrompt: '# iOS',
    installReleasePrompt: '# Android、Linux、Windows',
  },
  monitor: {
    metaTitle: 'ServerBox Monitor — ブラウザデスクトップと監視エンジンをサーバーに',
    metaDescription:
      'ServerBox Monitor はブラウザ内デスクトップ、40 以上のワンクリック Docker アプリ、ZFS/RAID 管理、AI エージェント、通知、暗号化バックアップを提供します。',
    heroTitle: 'ServerBox Monitor',
    navPreview: 'デモ',
    navInstall: '導入',
    navApp: 'ServerBox アプリ',
    tagline: 'ブラウザでも、アプリでも使えるサーバー基盤。',
    subtitle:
      '軽量な単一バイナリを Linux サーバーに入れるだけで、ブラウザ上のマルチウィンドウデスクトップ、40 以上のセルフホストアプリ、AI エージェント、ServerBox アプリとの HTTPS 連携がすぐに使えます。',
    installAction: 'Linux にインストール',
    previewAction: 'デモを見る',
    previewTitle: '実際の動作を見る',
    previewSubtitle:
      '実機サーバーでのデモ：ブラウザ上のデスクトップ、アプリ導入、AI エージェントによる自律運用。',
    previewPlay: 'ServerBox Monitor のデモを再生',
    previewYoutube: 'YouTube で見る',
    featuresTitle: 'サーバー側で動くすべての機能',
    featuresSubtitle: 'ホスト上の 1 つのプログラムに、ブラウザからもスマートフォンからもアクセス。',
    desk: {
      title: 'ブラウザ内デスクトップ',
      description:
        'サーバーの URL を開けば、状態監視・ファイル・ターミナル・コンテナ・プロセス・サービスが独立したウィンドウとして動きます。',
    },
    apps: {
      title: 'ワンクリック・アプリストア',
      description:
        'Immich、Jellyfin、Gitea、Home Assistant など 40 以上の Docker Compose スタックや、Tailscale、リバースプロキシ、ローカル LLM を簡単導入。',
    },
    storage: {
      title: 'ストレージ & NAS 共有',
      description:
        'パーティション操作、RAID・ZFS プールの構築、S.M.A.R.T. 監視、SMB / NFS でのフォルダ共有を GUI で完結。',
    },
    agent: {
      title: '自律型 Agent モード',
      description:
        'AI が手順を計画し、危険なコマンドは事前確認、許可時のみ sudo を実行。MCP 経由で導入済みアプリとも連携します。',
    },
    alerts: {
      title: 'マルチチャネル通知',
      description:
        'CPU・メモリ・ディスク・サービスの異常を ServerBox アプリ、Telegram、Discord、ntfy、Bark、メール、Webhook へ即座に通知。',
    },
    backups: {
      title: '暗号化バックアップ',
      description:
        '設定は age で暗号化して WebDAV へ保存。コンテナデータは指定ディスクへスケジュールバックアップ。',
    },
    security: {
      title: 'セキュア認証と監査ログ',
      description:
        '変更操作には HTTPS を強制し、認証情報は暗号化保存。サインインと root 操作はすべて監査ログに記録されます。',
    },
    app: {
      title: 'アプリとのシームレス連携',
      description:
        'SSH の代わり、または併用で HTTPS 接続。履歴グラフ、プッシュ通知、ウィジェット、Agent タスクをスマホから利用可能。',
    },
    installTitle: 'Linux にインストール',
    installSubtitle: '既存の Linux サーバーへ 1 行のコマンドでサービスとして導入できます。',
    promptUser: '# systemd：現在のユーザー権限でサービス実行',
    promptOpenrc: '# OpenRC (Alpine)：root で登録し、自分のユーザーとして実行',
    promptRoot: '# systemd / OpenRC：root 権限でシステム全体として実行',
    linuxNote:
      '実行アカウントの権限で動作します。install を upgrade や uninstall に変えるだけで更新・削除できます。',
    copy: 'コマンドをコピー',
    note: 'ServerBox Monitor もアプリと同じく AGPLv3 のオープンソースです。',
    docs: 'Monitor ドキュメント',
    appAction: 'アプリを入手',
  },
  themes: {
    title: '自分好みのスタイルに。',
    subtitle:
      '公式テーマをその場でライブプレビュー。「設定 → 外観 → テーマストア」からワンタップで適用、または .fsbt パッケージを読み込めます。',
    empty:
      '公式テーマはまだありません。ガイドを参考に自作テーマを作成・投稿できます。',
    note: 'ストアの全パッケージはインストール前に SHA-256 チェックサムが検証されます。',
    authoring: 'テーマ作成ガイド',
    download: '.fsbt をダウンロード',
    source: 'ソース',
    light: 'ライト',
    dark: 'ダーク',
    search: 'テーマ・アイコンパックを検索',
    modeLabel: 'モード',
    all: 'すべて',
    sortLabel: '並び替え',
    sortName: '名前順',
    sortUpdated: '更新順',
    noMatch: '一致するテーマがありません。別のキーワードやモードをお試しください。',
    storeTitle: 'テーマストア',
    storeSubtitle:
      '公式テーマとアイコンパックを、アプリ内とまったく同じ配色・コンポーネント・アイコンでライブプレビュー。',
    browse: 'テーマストアを見る',
    back: 'すべてのテーマ',
    details: '詳細',
    icons: 'アイコン',
    tabIcons: 'タブと選択状態',
    navIcons: 'ナビゲーション記号',
    palette: 'カラーパレット',
    components: 'コンポーネント',
    splash: 'スプラッシュ画面',
    install: 'インストール',
    installSteps:
      'アプリの「設定 → 外観 → テーマストア」で {name} を選ぶか、.fsbt ファイルをダウンロードして「テーマをインストール → ファイル」から読み込みます。',
    base: '通常',
    hovered: 'ホバー',
    pressed: '押下',
    disabled: '無効',
    loadFailed: 'プレビューを読み込めませんでした。',
    retry: '再試行',
    iconPacks: 'アイコンパック',
    iconPacksSubtitle:
      'アイコンパックはどのテーマとも自由に組み合わせ可能。「設定 → 外観 → テーマストア → アイコンパック」から適用できます。',
  },
  plugins: {
    title: 'ServerBox を拡張',
    subtitle: '公式プラグインでさらに機能を追加。',
    empty: '公式プラグインはまだありません。',
    download: 'ダウンロード',
  },
  download: {
    title: 'あらゆるプラットフォームにネイティブ対応。',
    subtitle:
      'お使いの OS とお好みの配布元を選択してください。',
    copied: 'コピーしました',
    copyPrompt: 'インストールコマンドをコピー:',
    note:
      'ヒント：サーバー側に ServerBox Monitor を導入すると、プッシュ通知、ウィジェット、履歴グラフが利用できます。',
  },
  cta: {
    title: 'AGPLv3 の無料オープンソース。',
    subtitle:
      'コードの閲覧やコントリビュートは GitHub から。今すぐ最新リリースをお試しください。',
    appStoreAction: 'App Store',
    githubAction: 'GitHub Releases',
  },
  pride: {
    badge: 'LGBTQ+ フレンドリー',
    title: '誇りと多様性とともに。',
    description:
      'ServerBox は LGBTQ+ コミュニティを誇りをもって支持します。テーマストアでは Rainbow・Trans・Nonbinary の 3 バリアントを備えた公式 Pride テーマを配布しています。',
    rainbow: 'Rainbow',
    trans: 'Trans',
    nonbinary: 'Nonbinary',
  },
  otherApps: {
    title: 'その他のサービスとアプリ。',
    subtitle:
      '軽快な動作と洗練された設計思想を共有するクラウドサービスとネイティブアプリ。',
    servicesHeading: 'サービス',
    appsHeading: 'Apps',
    llmapi: {
      title: 'LLM API',
      description:
        '主要 LLM を束ねる統合 API ゲートウェイ。ServerBox の AI エージェントや LLMBox、各種開発ツールにそのまま接続できます。',
    },
    uptimer: {
      title: 'Uptimer',
      description:
        'Web サイト、API、サーバーの稼働監視と公開ステータスページを提供する軽量モニタリングサービス。',
    },
    llmbox: {
      title: 'LLMBox',
      tag: 'iOS · Android · macOS · Linux · Windows',
      description:
        'OpenAI および互換 LLM API 向けの高速なネイティブクライアント。ローカル履歴保存、ツール呼び出し、カスタムエンドポイントに対応。',
      action: 'GitHub',
    },
    mfuse: {
      title: 'MFuse',
      tag: 'macOS · File Provider',
      description:
        'macOS 標準の File Provider を通じて、カーネル拡張なしで SFTP・S3・WebDAV などのリモートストレージを Finder に直接マウント。',
      action: 'mfuse.lollipopkit.com',
    },
  },
  compare: {
    metaTitle: 'ServerBox vs Termius・ServerCat・JuiceSSH',
    metaDescription:
      'ServerBox、Termius、ServerCat、JuiceSSH をライセンス、料金、対応プラットフォーム、SSH/Mosh、SFTP、リアルタイム監視、Docker 管理で比較します。',
    title: 'ServerBox vs Termius・ServerCat・JuiceSSH',
    subtitle:
      'ライセンス、対応 OS、ターミナル、SFTP、リアルタイム監視、Docker、セルフホスト運用機能の客観的な比較です。',
    capability: '機能',
    rows: {
      license: {
        label: 'ライセンス',
        serverbox: 'オープンソース (AGPL-3.0)',
        termius: 'プロプライエタリ',
        servercat: 'プロプライエタリ',
        juicessh: 'プロプライエタリ',
      },
      pricing: {
        label: '料金',
        serverbox: '無料',
        termius: 'フリーミアム（同期・ポート転送・チーム等はサブスク）',
        servercat: 'フリーミアム（監視無料、Pro は年額/買切）',
        juicessh: 'フリーミアム（Pro 買切）',
      },
      platforms: {
        label: '対応プラットフォーム',
        serverbox: 'iOS, Android, macOS, Windows, Linux',
        termius: 'iOS, Android, macOS, Windows, Linux',
        servercat: 'iOS, iPadOS, macOS',
        juicessh: 'Android のみ',
      },
      terminal: {
        label: 'SSH / Mosh ターミナル',
        serverbox: '対応',
        termius: '対応',
        servercat: 'SSH (Pro) / Mosh 非対応',
        juicessh: '対応',
      },
      sftp: {
        label: '内蔵 SFTP・エディタ',
        serverbox: '標準搭載（無料）',
        termius: '対応（Starter 無料プランに含む）',
        servercat: 'SFTP (Pro)',
        juicessh: 'プラグイン経由 / 限定的',
      },
      monitoring: {
        label: 'リアルタイムサーバー監視',
        serverbox: '対応（CPU・メモリ・ディスク・通信・GPU・温度・S.M.A.R.T.）',
        termius: '非対応',
        servercat: '対応（CPU・メモリ・ディスク・通信・GPU）',
        juicessh: '非対応',
      },
      containers: {
        label: 'Docker / Podman 管理',
        serverbox: '対応',
        termius: '非対応',
        servercat: 'Docker（閲覧無料・操作 Pro）',
        juicessh: '非対応',
      },
      hostOps: {
        label: 'systemd・プロセス・FW・cron',
        serverbox: '対応',
        termius: '非対応',
        servercat: '基本的なホスト・プロセス表示',
        juicessh: '非対応',
      },
      virt: {
        label: 'Proxmox VE / libvirt・BMC',
        serverbox: '対応',
        termius: '非対応',
        servercat: '非対応',
        juicessh: '非対応',
      },
      webDesktop: {
        label: 'セルフホスト Monitor・Web デスクトップ',
        serverbox: '対応（ServerBox Monitor）',
        termius: '非対応',
        servercat: '非対応',
        juicessh: '非対応',
      },
      sync: {
        label: '暗号化クロスデバイス同期',
        serverbox: '対応（WebDAV / iCloud, E2E）',
        termius: 'クラウド同期（有料）',
        servercat: 'iCloud（Pro・Apple のみ）',
        juicessh: 'クラウド同期（Pro）',
      },
      widgets: {
        label: 'ホーム画面ウィジェット',
        serverbox: '対応（iOS, Android, macOS）',
        termius: '非対応',
        servercat: '対応（iOS, macOS）',
        juicessh: '非対応',
      },
    },
    fitServerboxTitle: 'ServerBox が最適なケース',
    fitServerbox1:
      'iOS・Android・macOS・Windows・Linux のすべてで、監視・SSH/Mosh・SFTP・Docker/Podman・systemd・S.M.A.R.T.・Proxmox VE をサブスクなしで 1 つのネイティブアプリにまとめたい場合。',
    fitServerbox2:
      'AGPL-3.0 のオープンソースで、認証情報や E2E 暗号化バックアップを自身の WebDAV や iCloud で管理したい場合。',
    fitServerbox3:
      '必要に応じて ServerBox Monitor を導入し、Web デスクトップや Docker アプリ管理、履歴グラフ、通知を利用したい場合。',
    fitOthersTitle: '他のツールが適しているケース',
    fitTermius:
      'Termius は、商用チームボールト、SSO/SCIM 管理、有料 SaaS サポートが必要なチームに向いています。',
    fitServerCat:
      'ServerCat は、Apple デバイス（iPhone・iPad・Mac）のみで SSH 監視と Docker 管理を行えれば十分なユーザーに向いています。',
    fitJuiceSSH:
      'JuiceSSH は、Android 単体で軽量な SSH ターミナルのみを必要とするユーザーに向いています。',
    ctaTitle: 'すべてのデバイスで ServerBox を試す。',
    ctaSubtitle: 'AGPL-3.0 の無料オープンソース。アプリをダウンロードするかドキュメントをご覧ください。',
    ctaDownload: 'ServerBox をダウンロード',
    ctaMonitor: 'Monitor を見る',
  },
  footer: {
    features: '機能',
    capabilities: 'ツール',
    compare: '比較',
    releases: 'リリース',
  },
}

export default ja
