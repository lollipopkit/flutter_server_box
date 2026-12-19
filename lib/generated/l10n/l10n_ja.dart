// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'l10n.dart';

// ignore_for_file: type=lint

/// The translations for Japanese (`ja`).
class AppLocalizationsJa extends AppLocalizations {
  AppLocalizationsJa([String locale = 'ja']) : super(locale);

  @override
  String get crashCollect => '診断データ';

  @override
  String get crashCollectIntro => 'ServerBox は実行中の情報を記録し、問題の調査と修正に役立てます。';

  @override
  String get crashCollectNone => '送信しない';

  @override
  String get crashCollectNoneTip => 'レポートはこの端末にのみ保存されます。クラッシュ後、手動で送信できます。';

  @override
  String get crashCollectBasic => '基本情報';

  @override
  String get crashCollectBasicTip =>
      'クラッシュ情報のみを含み、ログやパフォーマンスデータは含みません。**アプリの改善やバグ修正に役立ちます。**';

  @override
  String get crashCollectFooter =>
      '選択したレベルにかかわらず、記録時に既知のサーバー名、アドレス、ユーザー名はプレースホルダーに置き換えられます。収集レベルは後から設定で変更できます。';

  @override
  String get privacy => 'プライバシー';

  @override
  String get privacyPolicy => 'プライバシーポリシー';

  @override
  String get crashLastRunFailed => 'ServerBox は前回の実行中に予期せず終了しました。';

  @override
  String get crashReportTitle => 'クラッシュレポート';

  @override
  String get crashReportHint =>
      'これは前回の実行ログです。既知のサーバー名とアドレスはプレースホルダーに置き換えられていますが、他の情報が残っている場合があります。送信する前によく読んでください。';

  @override
  String get crashReportSubmit => 'コピーして報告';

  @override
  String get preReleaseUpdates => 'プレリリース版の更新を受け取る';

  @override
  String get addSystemPrivateKeyTip =>
      '現在秘密鍵がありません。システムのデフォルト(~/.ssh/id_rsa)を追加しますか？';

  @override
  String get added2List => 'タスクリストに追加されました';

  @override
  String get askAi => 'AI に質問';

  @override
  String get askAiInsertTerminal => 'ターミナルに挿入';

  @override
  String get remoteDesktop => 'リモートデスクトップ';

  @override
  String get askAiRiskReadOnly => '読み取り専用';

  @override
  String get askAiRiskCaution => 'システムを変更';

  @override
  String get askAiRiskUnvetted => '未確認のホスト';

  @override
  String get askAiRiskDestructive => '高リスク';

  @override
  String get askAiHistory => '会話履歴';

  @override
  String get askAiNewConversation => '新しい会話';

  @override
  String get askAiUntitledConversation => '無題';

  @override
  String get askAiRenameConversation => '会話の名前を変更';

  @override
  String get askAiDeleteConversationTitle => 'この会話を削除しますか？';

  @override
  String get askAiDeleteConversationTip => 'この端末から削除します。元に戻せません。';

  @override
  String get agentNoConversations => '保存された会話はありません';

  @override
  String get agentClearTerminalHistoryTitle => 'このターミナルの会話を消去しますか？';

  @override
  String get agentClearTerminalHistoryTip =>
      'このサーバーのターミナル内の会話がこの端末から削除されます。元に戻せません。';

  @override
  String get agentClearAllHistoryTitle => 'この端末のすべての会話を消去しますか？';

  @override
  String get agentClearAllHistoryTip =>
      '各サーバーのターミナル内を含め、この端末上のすべての Agent 会話が削除されます。元に戻せません。';

  @override
  String get agentTransfer => 'インポート / エクスポート';

  @override
  String get agentExportMarkdown => 'Markdown としてエクスポート';

  @override
  String get agentExportJson => 'JSON としてエクスポート';

  @override
  String get agentExportListMarkdown => '一覧を Markdown としてエクスポート';

  @override
  String get agentExportListJson => '一覧を JSON としてエクスポート';

  @override
  String get agentExportAll => 'すべての会話をエクスポート';

  @override
  String get agentImport => '会話をインポート';

  @override
  String get agentImportInvalid => 'このファイルは Agent 会話のエクスポートではありません。';

  @override
  String get agentImportNone => 'インポートする新しい会話はありません。';

  @override
  String agentImportResult(int imported, int skipped) {
    return '$imported 件インポートしました。既存の $skipped 件はスキップしました。';
  }

  @override
  String get agentSshTerminal => 'ターミナル';

  @override
  String get agentCommandMayStillRun => '停止したコマンドはサーバー上でまだ実行中の可能性があります。';

  @override
  String get agentToolShell => 'シェル';

  @override
  String get agentToolReadFile => 'ファイルを読む';

  @override
  String get agentToolWriteFile => 'ファイルを書く';

  @override
  String get floatOverTabs => '他のタブの上に浮かべる';

  @override
  String get agentToolSshConnect => 'SSH 接続';

  @override
  String get agentToolSshDisconnect => 'SSH 切断';

  @override
  String get agentSshConnectTitle => '新しいホストに接続';

  @override
  String get agentAuthMethod => '認証方式';

  @override
  String get agentSshConnectTip => 'Agent が SSH 接続を要求しています。ここにパスワードを入力してください。';

  @override
  String get agentAdHocSessions => '一時的な接続';

  @override
  String get agentSaveServerTitle => 'サーバーとして保存';

  @override
  String get agentSaveServerTip => 'このホストの情報と入力したパスワードは、この端末に保存されます。';

  @override
  String get agentMonitorOptional => 'Monitor（任意）';

  @override
  String get authFailTip => '認証に失敗しました。情報を確認してください';

  @override
  String get autoConnect => '自動接続';

  @override
  String get autoRun => '自動実行';

  @override
  String get autoUpdateHomeWidget => 'ホームウィジェットを自動更新';

  @override
  String get availableTabs => '利用可能なタブ';

  @override
  String get backupEncrypted => 'バックアップは暗号化されています';

  @override
  String get backupPassword => 'バックアップパスワード';

  @override
  String get backupPasswordRemoveSynced =>
      '同じ iCloud キーチェーンを使用しているすべての端末からバックアップパスワードを削除します。パスワードを再設定するまで同期は一時停止されます。';

  @override
  String get backupPasswordRemoved => 'バックアップパスワードが削除されました';

  @override
  String get backupPasswordSet => 'バックアップパスワードが設定されました';

  @override
  String get backupPasswordTip =>
      'バックアップと同期データの暗号化に使用します。すべての端末で同じパスワードを使用するため、変更した場合は他の端末でも新しいパスワードを入力してください。';

  @override
  String get backupPasswordRequired => 'バックアップにはバックアップパスワードが必要です';

  @override
  String get backupPasswordWrong => 'バックアップパスワードが間違っています';

  @override
  String get connectAll => 'すべて接続';

  @override
  String get disconnectAll => 'すべて切断';

  @override
  String get distIcon => 'ディストリビューション標識';

  @override
  String get distIconIntroLegal =>
      'マークは、この端末がリモートシステムから読み取った内容を示すだけで、その情報は誤っていたり古かったりすることがあり、派生版・再構築版・特定のバージョンを表すものでもありません。判別できない場合は汎用のアイコンを表示します。\n\n各マークはそれぞれの所有者の商標であり、ここではそれが指すシステムを示す目的にのみ使用しています。';

  @override
  String get distIconTip => '各サーバーの横に、動作していると思われるシステムの小さな標識を表示します';

  @override
  String get distNameMap => '名前の対応付け';

  @override
  String get distNameMapTip =>
      'ディストリビューションのアイコンファイル名が、ホスト先でアプリの使用する名前と異なる場合にのみ設定してください。キーにはアプリ内の名前、値には実際のファイル名を指定します。アイコンが欠けていなければ空欄のままにしてください。';

  @override
  String get logoUrl => 'ロゴの URL';

  @override
  String get logoUrlTip => 'サーバー詳細ページの上部に出る大きな画像。元の色のまま表示します。';

  @override
  String get globe => '地球儀';

  @override
  String get locationTip =>
      '地球儀上でこのサーバーを描く位置。緯度、経度の順に度単位で入力します。例: 39.9042, 116.4074';

  @override
  String get markUrl => 'マークの URL';

  @override
  String get markUrlTip => '一覧でサーバー名の横に出る小さなマーク。空なら表示しません。\n\nロゴとは別の画像です';

  @override
  String get navTabMenuTip =>
      'タブを長押しするか右クリックすると、そのタブ内のすべてのサーバーを一度に接続または切断できます。';

  @override
  String nTags(int count) {
    return '$count 個のタグ';
  }

  @override
  String get remoteBackupPasswordRequired => 'リモートバックアップには空でないバックアップパスワードが必要です';

  @override
  String get monitorHttpsRequired =>
      'リモートの Monitor には HTTPS が必要です（HTTP を許可した場合を除く）。';

  @override
  String get monitorAllowInsecureHttp => 'HTTP を許可';

  @override
  String get plainHttpTitle => 'この Monitor は暗号化されていない HTTP で提供されています';

  @override
  String get plainHttpTip =>
      'パスワードとアプリが要求するすべてのデータは暗号化されずに送信されます。接続を許可するまではデータは送信されません。';

  @override
  String get allowForThisServer => 'このサーバーにだけ許可';

  @override
  String get viewError => 'エラーを見る';

  @override
  String get copyConnectionTrace => '接続トレースをコピー';

  @override
  String get monitorAllowInsecureHttpTip =>
      'HTTP 以外で通信自体が暗号化される信頼できるプライベートネットワークでのみ。たとえば Tailscale';

  @override
  String monitorHttpTip(String url) {
    return 'SSH でコマンドを実行する代わりに、**Monitor** の HTTP API からこのサーバーの状態を取得します。\n\nまずサーバーに Monitor をインストールしてください。推移グラフ、Watch アプリ、ホーム画面のウィジェットは Monitor によって使えるようになります。\n\n[Monitor の導入方法]($url)';
  }

  @override
  String get backupThemesNotRestored =>
      '復元しましたが、これらのテーマは復元されませんでした。テーマストアまたは元のファイルから再インストールしてください。';

  @override
  String get icloudBackupStateConflict => '競合を検出';

  @override
  String get bgRun => 'バックグラウンド実行';

  @override
  String get bgRunTip =>
      'このスイッチはプログラムがバックグラウンドで実行を試みることを意味しますが、実際にバックグラウンドで実行できるかどうかは、権限が有効になっているかに依存します。AOSPベースのAndroid ROMでは、このアプリの「バッテリー最適化」をオフにしてください。MIUIでは、省エネモードを「無制限」に変更してください。';

  @override
  String get trayReadings => '測定値';

  @override
  String get trayChart => 'グラフ';

  @override
  String get trayChartNone => 'なし';

  @override
  String get trayCompact => 'コンパクトな行';

  @override
  String get trayCompactTip =>
      'グラフなしで、サーバーごとに1行で表示します。Linux はパネルメニューを D-Bus 経由で送信し、カスタムレイアウトではなくラベルを渡すため、常に1行レイアウトになりますが、選択したグラフを画像として含めることはできます。';

  @override
  String get trayKeepRunning => 'トレイで実行し続ける';

  @override
  String get trayKeepRunningTip =>
      'ウィンドウを閉じてもアプリはメニューバーまたは通知領域に残り、サーバーの監視を続けます。オフにすると、閉じるボタンでアプリを終了します。';

  @override
  String get desktopStartup => '起動';

  @override
  String get launchAtLogin => 'ログイン時に起動';

  @override
  String get startMinimized => 'トレイに最小化して起動';

  @override
  String get bgRunNeedsNotification =>
      'バックグラウンド実行には常駐通知が必要ですが、このアプリには通知の許可がありません。タップして通知を許可してください。';

  @override
  String get clearAllStatsContent => 'すべてのサーバー接続統計を削除してもよろしいですか？この操作は元に戻せません。';

  @override
  String get clearAllStatsTitle => 'すべての統計をクリア';

  @override
  String get clearAllSettings => 'すべての設定を消去';

  @override
  String clearServerStatsContent(String serverName) {
    return 'サーバー\"$serverName\"の接続統計を削除してもよろしいですか？この操作は元に戻せません。';
  }

  @override
  String clearServerStatsTitle(String serverName) {
    return '$serverNameの統計をクリア';
  }

  @override
  String get clearThisServerStats => 'このサーバーの統計をクリア';

  @override
  String get closeAfterSave => '保存して閉じる';

  @override
  String get collapseUITip => 'UIの長いリストをデフォルトで折りたたむかどうか';

  @override
  String get connectionDetails => '接続の詳細';

  @override
  String get connectionStats => '接続統計';

  @override
  String get connectionStatsDesc => 'サーバー接続成功率と履歴を表示';

  @override
  String get containerTrySudoTip =>
      'たとえば、アプリのユーザーを aaa に設定している一方、Docker が root ユーザーでインストールされている場合は、このオプションを有効にしてください。';

  @override
  String get containerSudoPasswordRequired =>
      'Docker にアクセスするには sudo パスワードが必要です。パスワードを入力してください。';

  @override
  String get containerSudoPasswordIncorrect =>
      'sudo パスワードが正しくないか、このアカウントに sudo の使用が許可されていません。もう一度お試しください。';

  @override
  String get copyPath => 'パスをコピー';

  @override
  String get customCmd => 'カスタムコマンド';

  @override
  String get deleteServers => 'サーバーを一括削除';

  @override
  String get deleteDirRecursive => 'フォルダーとその中身をすべて削除';

  @override
  String get dirEmpty => 'フォルダーが空であることを確認してください';

  @override
  String get discoverSshServers => 'SSH サーバーを検出';

  @override
  String get discoveryFailed => '発見に失敗';

  @override
  String get distro => 'ディストリビューション';

  @override
  String get diskHealth => 'ディスクの健康状態';

  @override
  String dl2Local(String fileName) {
    return '$fileNameをローカルにダウンロードしますか？';
  }

  @override
  String get dockerEmptyRunningItems =>
      '実行中のコンテナがありません。\nこれは次の理由による可能性があります：\n- Dockerのインストールユーザーとアプリ内の設定されたユーザー名が異なる\n- 環境変数DOCKER_HOSTが正しく読み込まれていない。ターミナルで`echo \$DOCKER_HOST`を実行して取得できます。';

  @override
  String get dockerProjectOther => 'その他';

  @override
  String get dockerPruneTip => '未使用のデータを削除してディスク容量を解放します';

  @override
  String get editVirtKeys => '仮想キー';

  @override
  String get editorHighlightTip =>
      '現在のコードハイライトのパフォーマンスはかなり悪いため、改善するために無効にすることを選択できます。';

  @override
  String get envVars => '環境変数';

  @override
  String get extraArgs => '追加引数';

  @override
  String fileTooLarge(String file, String size, String sizeMax) {
    return 'ファイル「$file」のサイズ $size は上限 $sizeMax を超えています。';
  }

  @override
  String changedElsewhereOverwrite(String name) {
    return '\'$name\' は開いた後に別の場所で変更されました。上書きしますか？';
  }

  @override
  String fileChangedOverwrite(String file) {
    return '\'$file\' は開いた後にサーバー上で変更されました。上書きしますか？';
  }

  @override
  String get fileDirGone => 'このフォルダはもうありません';

  @override
  String get fileDirGoneTip => '削除または名前変更されました';

  @override
  String get fullScreen => 'フルスクリーン';

  @override
  String get fullScreenAllServers => 'すべてのサーバー';

  @override
  String get fullScreenOneServer => '1 台のサーバー';

  @override
  String fullScreenConnectedFmt(int connected, int total) {
    return '$connected / $total 台接続中';
  }

  @override
  String get fullScreenExit => '全画面表示を終了';

  @override
  String get fullScreenJitter => '焼き付き防止';

  @override
  String get fullScreenTip =>
      'デバイスが横向きに回転したときにフルスクリーンモードを有効にしますか？このオプションはサーバータブにのみ適用されます。';

  @override
  String get goto => '移動';

  @override
  String get homeTabs => 'ホームタブ';

  @override
  String get homeTabsCustomizeDesc => 'ホームページに表示するタブとその順序をカスタマイズします';

  @override
  String get image => 'イメージ';

  @override
  String get macDmgImportDenied => 'macOS が以前のバージョンのデータの読み取りを許可しませんでした';

  @override
  String get macDmgImported => '以前のバージョンのデータをインポートしました';

  @override
  String get macDmgImportFailed => '以前のバージョンのデータを読み取れませんでした';

  @override
  String get macDmgTitle => 'DMG 版';

  @override
  String get showHiddenFiles => '隠しファイルを表示';

  @override
  String get sshKeyAlgorithm => 'アルゴリズム';

  @override
  String get sshKeyComment => 'コメント';

  @override
  String get sshKeyGenerate => '鍵ペアを生成';

  @override
  String get sshKeyGenerating => '生成中…';

  @override
  String sshKeyLockedFmt(String name) {
    return '秘密鍵 [$name] のロックが解除されていません。';
  }

  @override
  String get sshKeyPassphraseTip =>
      '任意。パスフレーズを設定すると秘密鍵は暗号化して保存され、接続でこの鍵を最初に使うときに入力を求められます。';

  @override
  String get sshKeyPassphraseWrong => 'パスフレーズが違います。';

  @override
  String get sshKeyPublicKey => '公開鍵';

  @override
  String get sshKeyPublicKeyTip =>
      'この行をサーバーの ~/.ssh/authorized_keys に追記してください。';

  @override
  String get sshKeyRecommended => '推奨';

  @override
  String get rememberKeyPassphrase => '鍵のパスフレーズを記憶';

  @override
  String get rememberKeyPassphraseTip =>
      '暗号化された秘密鍵のパスフレーズを保存し、再起動時の再入力を省略します。オフにすると、この端末に保存されているパスフレーズが削除されます。';

  @override
  String sshKeyUnlockTip(String name) {
    return '秘密鍵 [$name] のパスフレーズを入力してください。';
  }

  @override
  String get ungrouped => '未分類';

  @override
  String get containerReclaimable => '回収可能';

  @override
  String get unused => '未使用';

  @override
  String get dangling => '未タグ';

  @override
  String get pruneUnusedImages => '未使用イメージをクリーンアップ';

  @override
  String get pruneDanglingImages => '未タグイメージをクリーンアップ';

  @override
  String get pruneImages => 'イメージをクリーンアップ';

  @override
  String get unusedTaggedImages => '未使用タグ付き';

  @override
  String get pruneDanglingImagesTip => 'ダングリングイメージのみ削除します。';

  @override
  String get pruneUnusedImagesTip => 'どのコンテナからも使用されていないタグ付きイメージも削除します。';

  @override
  String get includeUnusedVolumesTip => 'どのコンテナからも使用されていないボリュームも削除します。';

  @override
  String get pruneCommandPreview => 'コマンドプレビュー';

  @override
  String get pruneForceSshTip => '-f は対話確認を省略し、SSH 実行では常に有効になります。';

  @override
  String get pruneVolumes => 'ボリュームをクリーンアップ';

  @override
  String get pruneUnusedData => '未使用データをクリーンアップ';

  @override
  String get pull => 'プル';

  @override
  String get invalidHostFormat => 'ホストの形式が無効です。IPv4、IPv6、ドメインで使える文字のみ利用できます。';

  @override
  String nameAlreadyExistsFmt(String name) {
    return '「$name」は既に存在します';
  }

  @override
  String get noJumpServerAvailable => '利用できる踏み台サーバーがありません。';

  @override
  String get keepForeground => 'アプリを前面に保ってください！';

  @override
  String get keepStatusWhenErr => 'エラー時に前回のサーバーステータスを保持';

  @override
  String get keepStatusWhenErrTip => 'スクリプトの実行エラーに限ります';

  @override
  String get keyAuth => 'キー認証';

  @override
  String get lastFailure => '最後の失敗';

  @override
  String get lastSuccess => '最後の成功';

  @override
  String get letterCache => '通常キーボード入力';

  @override
  String get letterCacheTip =>
      '有効にすると入力内容は通常のIMEを経由し、一部のシステムでターミナルにセキュアキーボードの案内が表示されるのを避けられます。';

  @override
  String get linuxShellTip => 'ターミナルを起動するシェル。空にすると /bin/sh に戻ります。';

  @override
  String get linuxDnsTip => 'DNS サーバー。空欄にすると既定の設定を使用します。';

  @override
  String get linuxMirrorTip => '選択したディストリビューションのパッケージミラー。空欄にすると既定のミラーを使用します。';

  @override
  String linuxMirrorOf(String distro) {
    return '$distro ミラー';
  }

  @override
  String madeWithLove(String myGithub) {
    return '$myGithub が ❤️ を込めて作成';
  }

  @override
  String get maxRetryCount => 'サーバーへの再接続試行回数の上限';

  @override
  String get mirror => 'ミラー';

  @override
  String get needRestart => 'アプリを再起動する必要があります';

  @override
  String get newContainer => '新しいコンテナを作成';

  @override
  String get noConnectionStatsData => '接続統計データがありません';

  @override
  String get noPrivateKeyTip => '秘密鍵が存在しません。削除されたか、設定ミスがある可能性があります。';

  @override
  String get noPromptAgain => '再度確認しない';

  @override
  String get openLastPath => '最後のパスを開く';

  @override
  String get openLastPathTip => '異なるサーバーには異なる記録があり、記録されているのは退出時のパスです';

  @override
  String get parseContainerStatsTip => 'Dockerの使用状況の解析は比較的遅いです';

  @override
  String get privateKey => '秘密鍵';

  @override
  String privateKeyNotFoundFmt(String keyId) {
    return '秘密鍵 [$keyId] が見つかりません。';
  }

  @override
  String get bmcPowerOnAction => '電源オン';

  @override
  String get bmcShutdown => 'シャットダウン';

  @override
  String get bmcForceOff => '強制電源オフ';

  @override
  String get restart => '再起動';

  @override
  String get bmcPowerCycle => '電源の入れ直し';

  @override
  String bmcPowerConfirm(String server, String resetType) {
    return '$server に実行しますか？サービスには \"$resetType\" を送ります';
  }

  @override
  String get bmcPowerDone => '電源状態が変わりました';

  @override
  String get bmcPowerAccepted =>
      '受け付けられましたが、電源状態はまだ変わっていません。graceful な操作は OS 次第です';

  @override
  String get bmcPowerUnsupported => 'このサービスはこの種類の操作に対応していません。';

  @override
  String get bmcUnauthorized => 'BMC がこのアカウントを拒否しました';

  @override
  String get bmcAccountMissing => 'この BMC にアカウントが設定されていません';

  @override
  String get bmcPowerOn => '電源オン';

  @override
  String get bmcPowerOff => '電源オフ';

  @override
  String get bmcCertRejected => '証明書が拒否されました — サーバー設定で確認してください';

  @override
  String get bmcNotAService => 'このアドレスに Redfish サービスがありません';

  @override
  String get bmcNoSystem => 'サービスからシステム情報が報告されていません。';

  @override
  String get bmcSensorsTruncated => '先頭のセンサーのみ表示しています';

  @override
  String get bmcMultipleSystems => '最初のシステムのみ表示しています';

  @override
  String get bmcTip =>
      'BMC はマザーボード上の独立したコンピューターで、ホスト OS が応答しないときも到達できます。ここで設定すると、サーバーが停止していても電源状態とハードウェアセンサーを読めます。Redfish が必要で、おおむね 2016 年以降のエンタープライズ機材なら備えています。';

  @override
  String get bmcCert => '証明書';

  @override
  String get bmcCertPinned => '確認済み・固定済み';

  @override
  String get bmcCertUnreviewed => '未確認 — タップして証明書を表示';

  @override
  String get bmcCertExpired => '期限切れです。';

  @override
  String get bmcAddrInvalid => 'BMC のアドレスは URL である必要があります(例: https://10.0.0.9)';

  @override
  String privateKeyFileUnreadable(String path, String reason) {
    return '秘密鍵ファイル $path を読み込めません: $reason';
  }

  @override
  String get pushToken => 'プッシュトークン';

  @override
  String get liveActivity => 'ライブアクティビティ';

  @override
  String get liveActivityTip =>
      'ロック画面と Dynamic Island にターミナルセッションを表示します。デバイスのロックを解除しなくても、サーバー名と接続状態を確認できます。';

  @override
  String get liveActivitySystemDisabled =>
      'iOS が許可していません。スイッチは「設定 › ServerBox › ライブアクティビティ」と「設定 › Face ID とパスコード › ライブアクティビティ」にあります。';

  @override
  String get proxyCommandNeedsLinux =>
      'ProxyCommand はこの端末の Linux 環境で実行されます。先に Linux システムをインストールしてください。';

  @override
  String get pvePasswordRequired => 'PVE のパスワードが必要です。サーバー設定で指定してください。';

  @override
  String get pveOtpRequired => 'この PVE サーバーでは二要素認証が有効です。OTP コードを入力してください。';

  @override
  String get pveOtpCodeRequired => 'OTP コードが必要です。';

  @override
  String get pveOtpVerificationFailed => 'OTP の検証に失敗しました。新しいコードでやり直してください。';

  @override
  String get pveOtpTitle => 'OTP 検証';

  @override
  String get pveOtpLabel => 'OTP コード';

  @override
  String get pveInvalidResponseBody => 'PVE のログインが無効なレスポンス本文を返しました。';

  @override
  String get pveInvalidResponseData => 'PVE のログイン応答に有効な data フィールドがありません。';

  @override
  String get pveMissingAuthTicket => 'PVE のログインには成功しましたが、認証チケットが返されませんでした。';

  @override
  String get pveLoadingConnect => '接続中…';

  @override
  String get pvePassword => 'PVE パスワード';

  @override
  String get pvePasswordHint => 'SSH 鍵認証を使用する場合も必要です。';

  @override
  String get read => '読み取り';

  @override
  String get recentConnections => '最近の接続';

  @override
  String get rememberPwdInMem => 'メモリにパスワードを記憶する';

  @override
  String get rememberPwdInMemTip => 'このパスワードは、コンテナの操作やサスペンドなどに使用します。';

  @override
  String get remotePath => 'リモートパス';

  @override
  String rootfsUpdateTip(
    String distro,
    String installed,
    String latest,
    String pm,
  ) {
    return '$distro $installed がインストールされています。$latest に更新できます。更新するとコンテナ全体が再ダウンロードされて置き換えられ、$pm のデータは失われます。';
  }

  @override
  String linuxSystemInUse(String name) {
    return '$name のターミナルを閉じてから削除してください';
  }

  @override
  String get rootfsSubtitle => 'この端末上の Linux ユーザーランド';

  @override
  String rootfsInstallTip(String distro, String version, int size) {
    return '$distro $version（約 $size MB）をダウンロードして端末に展開します。';
  }

  @override
  String get sameIdServerExist => '同じ ID のサーバーがすでに存在します。';

  @override
  String get second => '秒';

  @override
  String get serverFilesUnavailableTip =>
      'このサーバーへの SSH 接続が必要です。または、Monitor をインストールしてファイル API を有効にしてください。';

  @override
  String get back => '戻る';

  @override
  String get history => '履歴';

  @override
  String get homeDir => 'ホーム';

  @override
  String selected(int count) {
    return '$count 件選択';
  }

  @override
  String get sendTo => '送信先…';

  @override
  String get serverFuncBtns => 'サーバー機能ボタン';

  @override
  String get serverOrder => 'サーバー順序';

  @override
  String get serverOverview => 'サーバー概要';

  @override
  String get serverOverviewTip => 'サーバー一覧の上部に概要を、開いているサーバーの上部にサーバー切り替えバーを表示します';

  @override
  String get serverTabEmpty => 'サーバーはまだありません';

  @override
  String get serverTabConnBadge => 'サーバータブに表示する接続数';

  @override
  String get serverTabConnBadgeTip => '接続中のサーバー数（例: 2/4）。';

  @override
  String get serverTabRequired => 'サーバータブは削除できません';

  @override
  String get shareCodeHint => 'この数字は別の方法で受信者に伝えてください。QR コードには含まれていません。';

  @override
  String get shareCodePrompt => '6 桁のコード';

  @override
  String get shareCodeTitle => 'ワンタイムコード';

  @override
  String get shareExpired => 'この共有データは期限切れです。新しい共有データを依頼してください。';

  @override
  String get shareImportFile => '共有ファイルから';

  @override
  String get shareImportTitle => '共有サーバーをインポート';

  @override
  String get shareIncludesKey => '共有データに秘密鍵が含まれています。';

  @override
  String get shareOmittedBmc => 'BMC の認証情報。アドレスは含まれますが、認証情報は含まれません。';

  @override
  String get shareOmittedJump => '踏み台サーバー。この端末では別のサーバーとして保存されているためです。';

  @override
  String get shareOmittedKeyPath => '鍵ファイル。そのパスはこの端末でのみ有効なためです。';

  @override
  String get shareOmittedMissingKey => '秘密鍵。この端末の鍵ストアに保存されていないためです。';

  @override
  String get shareOmittedTip => '次の項目は含まれません。受信者側で設定してください：';

  @override
  String get sharePassphraseTip =>
      'このパスフレーズでファイルを暗号化します。サーバーのインポート時に必要となり、復元することはできません。';

  @override
  String shareQrTip(int minutes) {
    return 'この QR コードの接続情報は暗号化されています。共有データは $minutes 分後に期限切れになります。';
  }

  @override
  String get shareScanQr => 'QR コードをスキャン';

  @override
  String shareServerExists(String name) {
    return 'この端末の「$name」はすでに同じアドレスを使用しています。それでもインポートしますか？';
  }

  @override
  String get shareTooBigForQr => 'QR コードに収まりません。代わりにファイルとして共有してください。';

  @override
  String get shareTooNew =>
      'この共有データは新しいバージョンの ServerBox で作成されています。アプリを更新してから開いてください。';

  @override
  String get shareUnreadable => '有効な ServerBox 共有データではありません。';

  @override
  String get shareVia => '共有方法';

  @override
  String get sftpDlPrepare => 'サーバーへの接続を準備中...';

  @override
  String get sftpEditorTip =>
      '空欄の場合はアプリ内蔵エディターを使用します。`vim` などのエディターも指定できます（環境変数 `EDITOR` から取得する方法を推奨）。';

  @override
  String get sftpRmrDirSummary => 'SFTPで`rm -r`を使用してフォルダーを削除';

  @override
  String get sftpSSHConnected => 'SFTPに接続されました...';

  @override
  String get sftpShowFoldersFirst => 'フォルダーを先に表示';

  @override
  String get sftpUnavailableUseScp =>
      '多くの組み込み機器のようにこのホストに SFTP サブシステムがない場合は、サーバー設定でファイル転送を SCP に変更してください。';

  @override
  String get sshFileTransportTip =>
      '最近の機器なら SFTP。SSH サーバーに SFTP サブシステムがない古い機器や組み込み機器では SCP を選んでください。`scp` コマンドと、`find`・`stat`・`mv`・`chmod` など一般的なファイル操作コマンドが揃った shell 環境が必要です。';

  @override
  String get specifyDev => 'デバイスを指定';

  @override
  String get specifyDevTip => 'ネットワーク流量は既定で全デバイスを合算します。ここで指定できます';

  @override
  String get tempIsCelsiusTip =>
      '有効にすると、温度をミリ度 Celsius ではなく度 Celsius として扱います。温度が正しく表示されない場合（例: 58 °C ではなく 0.1 °C と表示される場合）にのみ有効にしてください。';

  @override
  String get diskCountsNetwork => 'ネットワークファイルシステムを合計に含める';

  @override
  String get diskCountsNetworkTip =>
      'NFS、SMB などのネットワークマウントは常に一覧に表示されます。容量は別のマシンのものなので、既定ではディスク合計に含まれません。この設定は SSH で状態を収集する場合に適用されます。Monitor 経由の場合は Monitor 自身の設定が使われます。';

  @override
  String get diskCountsNetworkAgentTip =>
      'NFS、SMB などのネットワークマウントは常に一覧に表示されます。容量は別のマシンのものなので、既定ではディスク合計に含まれません。Monitor はこの合計を履歴に記録し、ディスクアラートの判定にも使用します。';

  @override
  String spentTime(String time) {
    return '費した時間: $time';
  }

  @override
  String get sshConfigFound => 'システムに SSH 設定が見つかりました。';

  @override
  String get sshConfigImport => 'SSH設定のインポート';

  @override
  String get sshConfigImportPermission =>
      '~/.ssh/config の読み取りと、そこにあるサーバー設定の自動インポートを許可しますか？';

  @override
  String get sshConfigImportTip => '初回サーバー作成時に~/.ssh/configの読み取りを促す';

  @override
  String sshHostKeyChangedDesc(String serverName) {
    return '$serverName の SSH ホスト鍵が変更されました。このサーバーを信頼できる場合にのみ接続を続けてください。';
  }

  @override
  String get sshHostKeyType => 'SSH ホストキーの種類';

  @override
  String get sshKnownHostKeys => '既知のホスト';

  @override
  String get sshKnownHostKeysTip => 'このアプリが受け入れたホスト鍵';

  @override
  String sshHostKeyNewDesc(String serverName) {
    return '$serverName から新しい SSH ホスト鍵を受信しました。信頼する前にフィンガープリントを確認してください。';
  }

  @override
  String sshHostKeyStoredFingerprint(String fingerprint) {
    return '保存済みフィンガープリント: $fingerprint';
  }

  @override
  String get sshVerificationCode => '確認コード';

  @override
  String get sshConfigManualSelect => 'SSH設定ファイルを手動で選択しますか？';

  @override
  String get sshConfigPermissionDenied => 'macOSの権限により、SSH設定ファイルにアクセスできません。';

  @override
  String get sshTermHelp =>
      'ターミナルがスクロール可能な場合、横にドラッグするとテキストを選択できます。キーボードボタンをクリックするとキーボードのオン/オフが切り替わります。ファイルアイコンは現在のパスSFTPを開きます。クリップボードボタンは、テキストが選択されているときに内容をコピーし、テキストが選択されておらずクリップボードに内容がある場合には、その内容をターミナルに貼り付けます。コードアイコンは、コードスニペットをターミナルに貼り付けて実行します。';

  @override
  String get sshVirtualKeyAutoOff => '仮想キーの自動オフ';

  @override
  String get supportFmtArgs => '以下のフォーマット引数がサポートされています：';

  @override
  String get suspendTip => 'suspend 機能には root 権限と systemd のサポートが必要です。';

  @override
  String switchTo(String val) {
    return '$valに切り替える';
  }

  @override
  String get syncedData => '同期するデータ';

  @override
  String get syncSecrets => 'sudo パスワードと API キー';

  @override
  String get keyPassphrases => '鍵のパスフレーズ';

  @override
  String get syncFiles => 'フォント、画像、Skills';

  @override
  String get syncRemoteTooNew =>
      'より新しいバージョンの ServerBox で作成された同期データです。同期を続けるにはアプリをアップデートしてください。';

  @override
  String get syncPasswordMismatch =>
      '同期データが別のバックアップパスワードで暗号化されています。他の端末で使用しているバックアップパスワードを入力してください。';

  @override
  String get syncUnreachable => '同期サーバーに接続できませんでした。ネットワーク接続を確認してもう一度お試しください。';

  @override
  String get termFontSizeTip =>
      'この設定は端末のサイズ（幅と高さ）に影響します。現在のセッションのフォントサイズを調整するために、端末ページを拡大縮小できます。';

  @override
  String get textScalerTip =>
      '1.0 => 100%（デフォルトサイズ）。サーバーページの一部のテキストにのみ適用されます。変更をお勧めしません。';

  @override
  String get times => '回';

  @override
  String get trySudo => 'sudoを試みる';

  @override
  String get sudoPromptNotFound => 'sudo のパスワード入力プロンプトがありません。';

  @override
  String get updateServerStatusInterval => 'サーバー状態の更新間隔';

  @override
  String get useNoPwd => 'パスワードを使用しない';

  @override
  String get usePodmanByDefault => 'デフォルトでPodmanを使用';

  @override
  String get priority => '優先度';

  @override
  String get used => '使用済み';

  @override
  String get viewDetails => '詳細を表示';

  @override
  String get virtKeyHelpIME => 'キーボードのオン/オフ';

  @override
  String get virtKeyHelpSFTP => '現在のパスでSFTPを開く。';

  @override
  String get virtKeyHelpSnippet => 'スニペットを選んで、このターミナルで実行します。';

  @override
  String get virtKeyHelpTmux => 'tmux のセッションとウィンドウを切り替えます。';

  @override
  String get virtKeyIntroActions => 'ショートカット';

  @override
  String get virtKeyIntroActionsTip => 'これらは文字を入力せず、機能を開きます。長押しすると説明を読めます。';

  @override
  String get virtKeyIntroCustomizeTip =>
      'ターミナル設定で並べ替えたり、キーを追加したり（ファイル、sudo、F1–F12 など）、使わないキーを隠したりできます。';

  @override
  String get virtKeyIntroModifiers => '修飾キー';

  @override
  String get virtKeyIntroModifiersTip =>
      'タップして有効にしてから、キーボードの文字をタップします。有効なのは次の 1 キーだけです。';

  @override
  String get virtKeyIntroNav => 'カーソル移動';

  @override
  String get virtKeyIntroNavTip => 'これらはカーソルを動かします。矢印キーは長押しで連続入力できます。';

  @override
  String get virtKeyIntroSelect =>
      'ターミナルにスクロールできる内容があるときは、横にドラッグするとテキストを選択できます。';

  @override
  String get virtKeyRows => '同時に表示する行数';

  @override
  String get virtKeyRowsTip => '残りは別のページに置かれ、横にスワイプして切り替えます。';

  @override
  String get waitConnection => '接続の確立を待ってください';

  @override
  String get wakeLock => '起動を保つ';

  @override
  String get watchNotPaired => 'ペアリングされたApple Watchがありません';

  @override
  String get webdavSettingEmpty => 'Webdavの設定が空です';

  @override
  String get whenOpenApp => 'アプリを開くとき';

  @override
  String get wolTip => 'WOL（Wake-on-LAN）を設定した後、サーバーに接続するたびにWOLリクエストが送信されます。';

  @override
  String get write => '書き込み';

  @override
  String get writeScriptFailTip =>
      'スクリプトの書き込みに失敗しました。権限がないかディレクトリが存在しない可能性があります。';

  @override
  String get sshPasswordChangeRequiredTip =>
      'パスワードの有効期限が切れています。ターミナルを開いて変更し、保存済みのパスワードを更新してください。';

  @override
  String get writeScriptTip =>
      'SSHで接続したサーバーのみ：接続後、システムステータスを監視するスクリプトが `~/.config/server_box` \n | `/tmp/server_box` に書き込まれます。スクリプトの内容を確認できます。';

  @override
  String get menuGitHubRepository => 'GitHub リポジトリ';

  @override
  String get podmanDockerEmulationDetected =>
      'Podman Docker エミュレーションが検出されました。設定で Podman に切り替えてください。';

  @override
  String get betaTip => 'この機能はまだベータ版です。動作は保証されません。';

  @override
  String get portForward_startPrompt => 'ポート転送のルールを追加して始めましょう';

  @override
  String get portForward_localHost => 'ローカルホスト';

  @override
  String get portForward_localPort => 'ローカルポート';

  @override
  String get portForward_remoteHost => 'リモートホスト';

  @override
  String get portForward_remotePort => 'リモートポート';

  @override
  String portForward_deleteConfirmFmt(String name) {
    return '$name を削除しますか？';
  }

  @override
  String get sponsor => 'スポンサー';

  @override
  String get sortByJoinTime => '追加した順';

  @override
  String get tmuxAutoAttach => 'tmux に自動アタッチ';

  @override
  String get tmuxAuto => '自動 tmux';

  @override
  String get tmuxAutoTip => 'SSH 接続時に tmux を自動で開始またはアタッチします';

  @override
  String get tmuxSessionSelector => 'セッション選択';

  @override
  String get tmuxSessionSelectorTip => '接続時にセッション選択画面を表示します';

  @override
  String get tmuxDefaultSessionName => '既定のセッション名';

  @override
  String get tmuxSessionName => 'セッション名';

  @override
  String get tmuxNewSession => '新しいセッション';

  @override
  String get tmuxNewWindow => '新しいウィンドウ';

  @override
  String get tmuxNoWindowsFound => 'ウィンドウが見つかりません';

  @override
  String tmuxWindowCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 個のウィンドウ',
    );
    return '$_temp0';
  }

  @override
  String get tmuxAttached => 'アタッチ中';

  @override
  String get tmuxSkip => 'スキップ';

  @override
  String get tmuxNotAvailable => 'tmux を利用できません';

  @override
  String containerSegmentsMismatch(int count) {
    return 'コンテナ応答のセグメント数が想定外です: $count';
  }

  @override
  String get containerOperationInProgress => '別のコンテナ操作がすでに実行中です';

  @override
  String processCount(int count) {
    return '$count 件のプロセス';
  }

  @override
  String get processParseUnsupportedOutput => 'このプロセス一覧の形式はサポートされていません。';

  @override
  String get processParseInvalidRows => '一部のプロセス項目を読み取れませんでした。';

  @override
  String get processParseInvalidWindowsJson => 'Windows のプロセス応答を読み取れませんでした。';

  @override
  String get processParseInvalidWindowsRows => '一部の Windows プロセス項目を読み取れませんでした。';

  @override
  String get processKillTargetChanged => 'プロセスが変更されたか終了しました。一覧を更新して再試行してください。';

  @override
  String get processSearchHint => '名前、ユーザー、PID';

  @override
  String processShowKernelThreads(int count) {
    return 'カーネルスレッドを $count 件表示';
  }

  @override
  String get processForceKill => '強制終了';

  @override
  String get processStarted => '開始時刻';

  @override
  String get processThreads => 'スレッド';

  @override
  String get watchServers => 'Watch に表示するサーバー';

  @override
  String get watchServersTip =>
      '時計は自分で Monitor から取得するため、Monitor が設定されたサーバーだけを選べます。';

  @override
  String get watchNoMonitorServer => 'Monitor が設定されたサーバーはありません。';

  @override
  String get legacyStatusGoneTitle => 'ステータス URL は使用できなくなりました';

  @override
  String get legacyStatusGoneBody =>
      'ウォッチ App とホーム画面ウィジェットは、手入力した `/status` アドレスを読み取っていました。このエンドポイントは削除されました。現在値をテキストで返すことしかできず、グラフを表示できなかったのはそのためです。\n\n現在は Monitor の認証付き API を読み取るため、推移を描画でき、App と自動的に同期します。App でサーバーを一度設定すれば、すべてのウォッチとウィジェットが受け取ります。';

  @override
  String get services => 'サービス';

  @override
  String get status => '状態';

  @override
  String get enable => '有効化';

  @override
  String get disable => '無効化';

  @override
  String get starting => '起動中';

  @override
  String get stopping => '停止中';

  @override
  String get serviceManagerUnsupported => '未対応のサービスマネージャー';

  @override
  String get serviceManagerUnsupportedTip =>
      'このサーバーのサービスマネージャーにはまだ対応していません。systemd、procd、OpenRC に対応しています。';

  @override
  String serviceManagerFmt(String manager) {
    return '$manager で管理';
  }

  @override
  String get serviceListFailed => 'サービスを一覧表示できませんでした';

  @override
  String get serviceDetailsUnavailable => '一部のサービス情報を取得できません';

  @override
  String get serviceDetailsUnavailableTip =>
      '一覧は利用できますが、状態または自動起動の情報がすべて返されませんでした。';

  @override
  String get systemdUserScopeMissing => 'ユーザー unit は表示されていません';

  @override
  String get systemdUserScopeMissingTip =>
      'このアカウントにはサーバー上のユーザーセッションバスがないため、システム unit のみ表示しています。';

  @override
  String get serviceSearchHint => 'ユニット名';

  @override
  String get serviceNeedsAttention => '要確認';

  @override
  String serviceOtherUnits(int count) {
    return '他 $count 件の unit';
  }

  @override
  String get serviceUnit => 'ユニット';

  @override
  String get serviceUnitType => '種類';

  @override
  String get serviceScope => 'スコープ';

  @override
  String get serviceStartup => '自動起動';

  @override
  String serviceUpFor(String duration) {
    return '稼働時間: $duration';
  }

  @override
  String serviceDownFor(String duration) {
    return '停止時間: $duration';
  }

  @override
  String serviceNextIn(String duration) {
    return '次回実行まで $duration';
  }

  @override
  String serviceStoppedAgo(String duration) {
    return '$duration 前に停止';
  }

  @override
  String serviceExitStatus(int code) {
    return '終了ステータス $code';
  }

  @override
  String get serviceFullJournal => 'すべてのログ';

  @override
  String get serviceUnitFile => 'ユニットファイル';

  @override
  String serviceJournalRecent(int count) {
    return '最近の $count 行';
  }

  @override
  String get serviceJournalUnreadable => 'このアカウントでは journal を読めません';

  @override
  String get serverUnreachable => 'このサーバーでコマンドを実行できませんでした';

  @override
  String get containerNoRuntime => 'コンテナランタイムがありません';

  @override
  String get containerNoRuntimeTip =>
      'このマシンでは `docker` も `podman` も応答しませんでした。別のアカウントにインストールされている場合は、設定で「sudoを試みる」を有効にしてください。';

  @override
  String get containerUnreadable => 'コンテナランタイムの応答を解釈できませんでした';

  @override
  String get power => '電源';

  @override
  String get fan => 'ファン';

  @override
  String get clockSpeed => 'クロック';

  @override
  String get vendor => 'ベンダー';

  @override
  String get continueInTerminal => 'ターミナルで続ける';

  @override
  String get askAiRiskUnknown => '判定不能';

  @override
  String get agentLocalExec => 'このデバイスでコマンドを実行';

  @override
  String get agentLocalExecTip =>
      'ServerBox を実行しているマシンで Agent が作業できるようにします。コマンドは権限モードに従います';

  @override
  String get agentLocalExecRootfsTip =>
      'Agent をローカルで動かします。範囲は ServerBox が入れた Linux コンテナ内に限られます';

  @override
  String get agentRedact => '送信前に秘密情報を伏せる';

  @override
  String macDmgImportedPartly(String path) {
    return '以前インストールされていたビルドのデータを取り込みました。ダウンロードしたファイルは $path に残っています。';
  }

  @override
  String get bmcAccount => 'アカウント';

  @override
  String get bmcAccountUnset => '未選択 — タップして選択または作成';

  @override
  String bmcAccountShared(int count) {
    return '$count 台のサーバーで使用中';
  }

  @override
  String get bmcAccounts => 'BMC アカウント';

  @override
  String get bmcAccountSharedTip => 'ここでの変更はすべてに反映されます。';

  @override
  String bmcAccountInUse(int count) {
    return '$count 台のサーバーが使用中です。アドレスは残り、アカウントは失われます。';
  }

  @override
  String get bmcStaleWrite => '書き込み中に BMC が変更されました。再試行してください。';

  @override
  String get bmcWriteInProgress => '別の BMC 書き込み処理がすでに進行中です。';

  @override
  String get privacyBlur => 'バックグラウンドのプライバシー';

  @override
  String get privacyBlurTip => 'Appスイッチャーで内容を隠す';

  @override
  String get floatReturnToTab => 'タブに戻す';

  @override
  String get termInFloatWindow => 'このターミナルはフローティングウィンドウにあります';

  @override
  String get globeEnabledTip =>
      'サーバーをアドレスの所在地に基づいて地球儀上に表示します。オフにするとボタンが消え、一切の照会を行いません。';

  @override
  String get geoShardsConsentAttribution =>
      'IP 位置情報は [DB-IP](https://db-ip.com) 提供、CC BY 4.0。';

  @override
  String get geoMissPrivate => 'プライベートアドレス';

  @override
  String get geoMissNoData => '位置データなし';

  @override
  String get globeGuide => 'ここをタップすると、サーバーをアドレスの所在地に基づいて地球儀上に表示します。';

  @override
  String get publicIp => 'パブリック IP';

  @override
  String get geoData => '市区レベルのデータ';

  @override
  String get geoDataTip =>
      'ダウンロード後の位置情報検索には、この端末に保存されたデータが使用されます。サーバーのアドレスや検索状況がダウンロードサービスに送信されることはありません。';

  @override
  String get geoDataMissing => '未ダウンロード';

  @override
  String get geoDataUnreachable => 'データを取得できませんでした。';

  @override
  String get geoDataRemoveFailed => 'データを削除できませんでした。';

  @override
  String geoDataCurrent(String month) {
    return 'すでに $month のデータです。';
  }

  @override
  String geoDataConsent(String download, String disk) {
    return '**ダウンロード：$download · 端末上の使用容量：$disk。** 完全なデータセットはこの端末に保存され、以後の位置情報検索はすべてローカルで行われます。サーバーのアドレスや検索状況がダウンロードサービスに送信されることはありません。\n\n毎月更新されます。新しいバージョンはインストール済みのデータを置き換え、追加のコピーは保持しません。データはいつでも削除できます。';
  }

  @override
  String get benchmark => 'ベンチマーク';

  @override
  String get benchmarkNoRuns => 'ベンチマーク結果はまだありません。';

  @override
  String get benchmarkRunning => 'ベンチマーク実行中';

  @override
  String get benchmarkStartFailed => 'ベンチマークを開始できませんでした';

  @override
  String get benchmarkCancelConfirm => 'このベンチマークを停止しますか？ここまでの測定結果は失われます。';

  @override
  String get benchmarkDeleteConfirm => 'このベンチマーク結果を削除しますか？';

  @override
  String get benchmarkNothingSelected =>
      'すべてのテスト項目がオフです。システム情報のみを収集し、数秒で完了します。';

  @override
  String get benchmarkDiskTip =>
      '4 種類のブロックサイズで fio を実行します（約 3 分）。作業ディレクトリに 2 GB のテストファイルを書き込むため、同量の空き容量が必要です。';

  @override
  String get benchmarkNetworkTip => '公開サーバーに対して iperf3 を実行します（約 4 分）。';

  @override
  String get benchmarkReducedNetwork => '測定地点を減らす';

  @override
  String benchmarkReducedNetworkTip(String full, String reduced) {
    return '測定地点を 7 か所から 3 か所に減らします。推定通信量は $full から $reduced になります。';
  }

  @override
  String get benchmarkCpuTip =>
      'プロプライエタリソフトウェアの Geekbench をダウンロードし、結果を geekbench.com の公開ページに掲載します。CPU モデル、コア数、メモリも公開されます。';

  @override
  String get benchmarkIpInfoTip =>
      'このサーバーのグローバル IP アドレスを、暗号化されていない HTTP で ip-api.com に送信します。';

  @override
  String get benchmarkIpInfo => 'IP アドレスの所有者を検索';

  @override
  String get benchmarkPreferBin => 'fio と iperf3 をダウンロード';

  @override
  String get benchmarkPreferBinTip =>
      'ホストのパッケージを使わず、GitHub からダウンロードします。ホストにどちらもインストールされていない場合にのみ有効にしてください。';

  @override
  String get benchmarkWorkDir => '作業ディレクトリ';

  @override
  String get benchmarkWorkDirTip =>
      'ディスクテストで測定するファイルシステムを決定します。空欄の場合はログインアカウントのホームディレクトリを使用します。';

  @override
  String get benchmarkAdvanced => '詳細';

  @override
  String get benchmarkCompare => '比較';

  @override
  String get benchmarkRerun => '再実行';

  @override
  String get benchmarkThroughput => 'スループット';

  @override
  String get benchmarkBlockSize => 'ブロック';

  @override
  String get benchmarkPeakDisk => '最大ディスク速度';

  @override
  String get benchmarkBestDown => '最高下り速度';

  @override
  String get benchmarkPublicBadge => 'geekbench.com に公開';

  @override
  String get benchmarkPlainHttpBadge => '平文 HTTP';

  @override
  String get benchmarkPublic => '公開';

  @override
  String get benchmarkCopySummary => 'Markdown 要約';

  @override
  String get benchmarkCopyJson => '生 JSON';

  @override
  String get benchmarkFilterIssues => '問題あり';

  @override
  String get benchmarkPickCompare => '比較する実行を選択';

  @override
  String get benchmarkNoComparable => '比較するには完了した実行が 2 件以上必要です。';

  @override
  String benchmarkEstimatedTime(int minutes) {
    return '約 $minutes 分';
  }

  @override
  String benchmarkEstimatedTraffic(String size) {
    return '通信量：約 $size';
  }

  @override
  String get benchmarkPhaseSystem => 'システム情報を取得中';

  @override
  String get benchmarkPhaseDisk => 'ディスクを測定中';

  @override
  String get benchmarkPhaseNetwork => 'ネットワークを測定中';

  @override
  String get benchmarkPhaseCpu => 'CPU を測定中';

  @override
  String get benchmarkPhaseDone => '完了処理中';

  @override
  String get benchmarkResultUnreadable =>
      'この結果を JSON として読み取れませんでした。以下に元のテキストを表示します。';

  @override
  String get benchmarkViewOnGeekbench => 'Geekbench で表示';

  @override
  String get benchmarkSingleCore => 'シングルコア';

  @override
  String get benchmarkMultiCore => 'マルチコア';

  @override
  String get benchmarkIops => 'IOPS';

  @override
  String get benchmarkSend => 'アップロード';

  @override
  String get benchmarkRecv => 'ダウンロード';

  @override
  String get benchmarkLatency => 'レイテンシ';

  @override
  String get benchmarkVirt => '仮想化';

  @override
  String get benchmarkRawLog => '実行ログ';

  @override
  String benchmarkUpstream(String version) {
    return 'Yet Another Bench Script ($version) を使用';
  }

  @override
  String get benchmarkPhaseStarting => '開始中';

  @override
  String get benchmarkNoOutputYet =>
      'まだ出力はありません。YABS は最初の行を出力する前に、google.com と icanhazip.com に接続できるか確認します。いずれかのサイトがブロックされているネットワークでは、数分かかる場合があります。';

  @override
  String get tagsEmptyTip => 'まだタグはありません。サーバーの編集中に追加すると、ここに表示されます。';

  @override
  String get benchmarkNoServers => '先にサーバーを追加してから戻ると、ベンチマークを実行できます。';

  @override
  String get schemaTooNewTitle => 'このデータはアプリより新しいバージョンで作成されています';

  @override
  String schemaTooNewBody(int stored, int supported) {
    return 'このデータは新しいバージョンの ServerBox で作成されました（保存形式 v$stored）。このバージョンで読み込めるのは v$supported までです。データは変更されていません。';
  }

  @override
  String get schemaTooNewReinstall => '新しいバージョンを再インストールすれば、すべて元どおり開けます。';

  @override
  String get schemaTooNewPwdRepeat => 'パスワードをもう一度入力';

  @override
  String get schemaTooNewPwdMismatch => 'パスワードが一致しません';

  @override
  String get schemaTooNewWipe => 'すべてのデータを削除';

  @override
  String get schemaTooNewWipeConfirm =>
      'このデバイス上のすべてのサーバー、鍵、スニペット、設定を削除します。この操作は取り消せません。ここで書き出したバックアップが残る唯一のコピーになります。';

  @override
  String get schemaTooNewWipeDone => 'データを削除しました。アプリを再度開いて最初から始めてください。';

  @override
  String get schemaTooNewWipeFailed =>
      '一部のデータを削除できなかったため、このバージョンでは残りのデータも開けません。新しいバージョンを再インストールしてアクセスしてください。';

  @override
  String get systemUsers => 'ユーザー';

  @override
  String get userManagerLinuxOnly => 'システムユーザー管理は現在 Linux サーバーにのみ対応しています。';

  @override
  String get userRegularAccount => '一般アカウント';

  @override
  String get userCurrentAccount => '現在のアカウント';

  @override
  String get userSystemAccount => 'システムアカウント';

  @override
  String get userUid => 'UID';

  @override
  String get userLoginStatus => 'ログイン状態';

  @override
  String get userLoginEnabled => 'ログイン可能';

  @override
  String get userDetailAccount => 'アカウント';

  @override
  String get userDetailSecurity => 'セキュリティ';

  @override
  String get userSshKeys => 'SSH 鍵';

  @override
  String get userExpires => '有効期限';

  @override
  String get userNever => '無期限';

  @override
  String get userPasswordSet => '設定済み';

  @override
  String get userPasswordLocked => 'ロック中';

  @override
  String get userPasswordNone => 'なし';

  @override
  String get userSuperuser => 'スーパーユーザー';

  @override
  String get userOpenShell => 'shell を開く';

  @override
  String get userRootChangesWarning => 'root への変更はすべてのセッションにすぐに反映されます。';

  @override
  String get userComment => 'コメント';

  @override
  String get userPrimaryGroup => 'プライマリグループ';

  @override
  String get userSupplementaryGroups => '補助グループ';

  @override
  String get userLoginShell => 'ログイン shell';

  @override
  String get userCreateHome => 'ホームディレクトリを作成';

  @override
  String get userMoveHome => 'パスの変更時に現在のホームディレクトリも移動';

  @override
  String get userRemoveHome => 'ホームディレクトリを削除';

  @override
  String get userPasswordCreateTip => 'パスワードを空にすると、パスワードログインが無効なアカウントを作成します。';

  @override
  String get userPasswordEditTip => '現在のパスワードを保持する場合は空のままにします。';

  @override
  String funcUnavailableFmt(String func) {
    return '$func はこのサーバーの接続方法では利用できません。';
  }

  @override
  String get rangeLive => 'リアルタイム';

  @override
  String get diskIo => 'ディスク I/O';

  @override
  String get peak => 'ピーク';

  @override
  String get hardware => 'ハードウェア';

  @override
  String get cores => 'コア数';

  @override
  String get historyNoStored =>
      '履歴を保存するのは Monitor だけです。この接続では、アプリが接続してから取得したデータのみ保持されます。';

  @override
  String get noHistoryYet => 'まだ計測データがありません';

  @override
  String get noData => 'データなし';

  @override
  String get from => '開始';

  @override
  String get to => '終了';

  @override
  String get beyondRetention => 'この Monitor の保存データ範囲外';

  @override
  String agentRetentionFmt(String kept) {
    return 'Monitor のデータ保存期間: $kept';
  }

  @override
  String get agentServerTools => 'サーバーツール';

  @override
  String get agentServerToolsTip =>
      'サーバーでコマンドを実行したり、ファイルを読み書きしたり、SSH で他のホストに接続したり、ServerBox 独自の機能を使ったりできます。';

  @override
  String get agentTerminalTools => 'ターミナル';

  @override
  String get agentTerminalToolsTip =>
      'ターミナルのセッションで、画面の内容を読み取り、対応するサーバーでコマンドを実行します。';

  @override
  String get agentToolTerminalScreen => '画面を読む';

  @override
  String get agentProviders => 'プロバイダー';

  @override
  String get agentProvidersTip => 'API キー、モデル、新しいチャットで使うモデル';

  @override
  String get agentToolsTip => 'Agent が使えるツールと MCP サーバー';

  @override
  String get agentSnippetToolsTip => 'スニペットの一覧表示、追加、編集、削除ができます。';

  @override
  String get agentVirtToolsTip => '仮想化タブが読み込んだ VM とコンテナを読み取ります。';

  @override
  String get agentBenchmarkToolsTip => 'ベンチマーク結果を読み取り、承認を得て実行または停止します。';

  @override
  String get agentRemoteDesktopToolsTip =>
      'リモートデスクトップのプロファイルを一覧し、承認を得て接続または切断します。';

  @override
  String get agentSkills => 'スキル';

  @override
  String get agentSkillsTip => '特定の作業の手順書。GitHub やリンクからインストール';

  @override
  String get agentPermissions => '権限';

  @override
  String get agentEmptyHint => 'サーバーについて質問するか、Agent にサーバー上で操作を実行させます。';

  @override
  String get agentTerminalEmptyHint =>
      'このサーバーについて質問します。Agent はこのターミナルを読み取り、ここでコマンドを実行できます。';

  @override
  String oldestSampleFmt(String time) {
    return '最も古い取得は $time';
  }

  @override
  String get rangeEndsBeforeItStarts => '範囲の終了は開始より後である必要があります。';

  @override
  String get samples => 'サンプル';

  @override
  String get unavailable => '取得できません';

  @override
  String get metricUnavailableTip =>
      'このページの他の項目には影響ありません。ホスト側でこの値を取得するコマンドを確認してください。';

  @override
  String get waitingFirstSample => '最初の取得を待っています';

  @override
  String atTimeFmt(String time) {
    return '$time 時点';
  }

  @override
  String get stored => '保存済み';

  @override
  String lastSampleFmt(String ago) {
    return '最新のサンプル: $ago';
  }

  @override
  String staleSinceFmt(String ago, String time) {
    return '以下はすべて $time 時点（$ago）の値です。';
  }

  @override
  String noDataBeforeFmt(String time) {
    return '$time より前のデータはありません';
  }

  @override
  String loadingRangeFmt(String range) {
    return '$range を読み込み中…';
  }

  @override
  String noStoredHistoryFor(String metric) {
    return '$metric の保存された履歴はありません';
  }

  @override
  String devicesFmt(int count) {
    return '$count 台のデバイス';
  }

  @override
  String devicesBusiestFmt(int count, String name) {
    return '$count 台のデバイス · 最も負荷が高いのは $name';
  }

  @override
  String devicesPlottedFmt(int plotted, int total) {
    return '$total 台中 $plotted 台';
  }

  @override
  String sensorsHottestFmt(int count, String name) {
    return 'センサー $count 個 · 最高は $name';
  }

  @override
  String get oneDeviceAtLeast => 'グラフには少なくとも 1 台を残します。';

  @override
  String showAllFmt(int count) {
    return 'すべて表示（$count）';
  }

  @override
  String shownOfFmt(int shown, int total, String what) {
    return '$what $total 件中 $shown 件';
  }

  @override
  String countOfFmt(int count, String what) {
    return '$what $count 件';
  }

  @override
  String get filesystems => 'ファイルシステム';

  @override
  String get blockDevices => 'ブロックデバイス';

  @override
  String get notMounted => '未マウント';

  @override
  String get unitDevices => 'デバイス';

  @override
  String get unitBatteries => 'バッテリー';

  @override
  String get unitCommands => 'コマンド';

  @override
  String get hottest => '最高';

  @override
  String get oldest => '最長';

  @override
  String get notApplicable => '対象外';

  @override
  String get attributes => '属性';

  @override
  String get powerOnHours => '通電時間';

  @override
  String get powerCycles => '電源投入回数';

  @override
  String get lifeLeft => '残り寿命';

  @override
  String get lifetimeWrite => '総書き込み';

  @override
  String get lifetimeRead => '総読み込み';

  @override
  String get averageErase => '平均消去回数';

  @override
  String get unsafeShutdowns => '異常終了回数';

  @override
  String get diskAllPassed => 'すべて PASSED';

  @override
  String diskWarningFmt(int count) {
    return '警告 $count 件';
  }

  @override
  String diskWrongOfFmt(int total, int wrong) {
    return '$total 台中 $wrong 台';
  }

  @override
  String get diskSmartSortedTip => '悪い順';

  @override
  String readAgoFmt(String ago) {
    return '$agoに取得';
  }

  @override
  String processesFmt(int count) {
    return '$count 個のプロセス';
  }

  @override
  String diskFailingFmt(int count) {
    return '$count 台が異常';
  }

  @override
  String get diskSmartOpenTip => 'タップすると属性を表示';

  @override
  String get cycle => 'サイクル';

  @override
  String get window => '期間';

  @override
  String ofFmt(String total) {
    return '$total 中';
  }

  @override
  String get serverDetailCards => '詳細ページのカード';

  @override
  String get connection => '接続';

  @override
  String get transportNoneOn => 'どちらも無効です — このサーバーには接続できません。';

  @override
  String get thisDevice => 'このデバイス';

  @override
  String get localServerTip =>
      'ステータススクリプトをこのデバイス上で実行して直接読み取ります。SSH と Monitorは使用せず、その設定は保持されます。';

  @override
  String get localServerUnsupported =>
      'このプラットフォームでは、このデバイスをサーバーとして読み取れません。Linux、Windows、macOS の DMG 版が対応しています。';

  @override
  String get transportSectionOff => '無効です。再び有効にするときのために、以下の項目はそのまま保持されます。';

  @override
  String get monitorAgent => 'Monitor';

  @override
  String get plainHttpEditTip =>
      '認証情報と計測値が暗号化されずにネットワークを通ります。LAN か Tailscale のアドレスに限定するか、Monitor を TLS の背後に置いてください。';

  @override
  String get behaviour => '動作';

  @override
  String get optional => '任意';

  @override
  String get sshAdvanced => 'SSH 詳細';

  @override
  String get sshAdvancedTip => 'ファイル転送、Mosh、リモートのパス、システム種別';

  @override
  String get sshLegacyAlgorithms => '古いアルゴリズム';

  @override
  String get appearanceAndPlace => '外観と場所';

  @override
  String get appearanceAndPlaceTip => 'ロゴ、座標';

  @override
  String get statusCollection => 'ステータス収集';

  @override
  String get statusCollectionTip => '実行するコマンド、カスタムコマンド、読み取るデバイス';

  @override
  String get tagNewHint => '新しいタグ';

  @override
  String tagCreateFmt(String tag) {
    return '#$tag を作成';
  }

  @override
  String get scheduledTasks => 'スケジュールタスク';

  @override
  String get scheduledTaskLinuxOnly => 'スケジュールタスク管理は現在 Linux サーバーにのみ対応しています。';

  @override
  String get scheduledTaskUnavailable => 'このサーバーでは crontab を利用できません。';

  @override
  String get scheduledTaskPreserveTip =>
      'この crontab にあるコメント、環境変数、認識できない行は保持されます。';

  @override
  String get scheduledTaskSchedule => '実行スケジュール';

  @override
  String get scheduledTaskAdd => 'タスクを追加';

  @override
  String get scheduledTaskNextRun => '次回の実行';

  @override
  String scheduledTaskNextInFmt(String time) {
    return '$time 後';
  }

  @override
  String get scheduledTaskEnabled => '有効';

  @override
  String get scheduledTaskCommentedOut => 'コメントアウト済み';

  @override
  String scheduledTaskSummaryFmt(int enabled, int total) {
    return '$total 件のタスク · $enabled 件が有効';
  }

  @override
  String get scheduledTaskFilterHint => 'タスクを絞り込む';

  @override
  String get scheduledTaskPreserved => '保持される行';

  @override
  String get scheduledTaskRaw => '元の crontab';

  @override
  String get scheduledTaskEnableNow => '今すぐ有効化';

  @override
  String get scheduledTaskEnableNowTip => 'オフにすると、この行はコメントアウトして書き込まれます。';

  @override
  String scheduledTaskEmptyFmt(String user) {
    return '$user にスケジュールタスクはありません。ここで追加した内容は、そのアカウントの crontab に書き込まれます。';
  }

  @override
  String get scheduledTaskFieldMinute => '分';

  @override
  String get scheduledTaskFieldHour => '時';

  @override
  String get scheduledTaskFieldDayOfMonth => '日';

  @override
  String get scheduledTaskFieldMonth => '月';

  @override
  String get scheduledTaskFieldDayOfWeek => '曜日';

  @override
  String get cronErrScheduleEmpty => '実行スケジュールが必要です。';

  @override
  String get cronErrCommandEmpty => 'コマンドが必要です。';

  @override
  String get cronErrLineBreak => 'crontab の 1 行に改行は含められません。';

  @override
  String get cronErrMacro => 'macro は @reboot のような 1 語で指定します。';

  @override
  String get cronErrFieldCount =>
      'cron スケジュールは 5 つのフィールド、または @reboot のような macro で指定します。';

  @override
  String get cronAtBoot => '起動時';

  @override
  String get cronEveryMin => '毎分';

  @override
  String cronEveryMinsFmt(int minutes) {
    return '$minutes 分ごと';
  }

  @override
  String cronHourlyAtFmt(String minute) {
    return '毎時 $minute 分';
  }

  @override
  String cronEveryHoursFmt(int hours) {
    return '$hours 時間ごと';
  }

  @override
  String cronEveryHoursAtFmt(int hours, String minute) {
    return '$hours 時間ごとに $minute 分';
  }

  @override
  String cronDailyAtFmt(String time) {
    return '毎日 $time';
  }

  @override
  String cronWeekdaysAtFmt(String time) {
    return '平日 $time';
  }

  @override
  String cronWeekdayAtFmt(String day, String time) {
    return '毎週$day曜日 $time';
  }

  @override
  String cronMonthlyAtFmt(int day, String time) {
    return '毎月 $day 日 $time';
  }

  @override
  String get monitorSettings => 'Monitor 設定';

  @override
  String get monitorAgentDefault => 'Monitor の初期値';

  @override
  String get monitorNeedsRestart => 'Monitor の再起動後に反映';

  @override
  String get monitorCollection => '収集';

  @override
  String get extendedInterval => '拡張収集の間隔';

  @override
  String get idlePause => '閲覧中のクライアントがないときは停止';

  @override
  String get idlePauseTip =>
      '拡張収集では smartctl、sensors、amd-smi を実行します。クライアントが取得していない間は停止し、読まれていないデータのためにディスクが起こされるのを防ぎます。';

  @override
  String get idlePauseThreshold => 'アイドルと判定するまで';

  @override
  String get monitorAlerts => 'アラート';

  @override
  String get monitoringRules => 'アラートルール';

  @override
  String get ruleMonitorType => '指標';

  @override
  String get ruleThreshold => 'しきい値';

  @override
  String get ruleMatcher => '対象';

  @override
  String get ruleTip =>
      '指標: cpu / memory / swap / disk / network / temperature。対象: CPU コアは cpu0、memory は used / free / avail、network は rx / tx。disk と temperature では無視されます。しきい値: >=80%、>=70c、>10m/s のように比較演算子と値を指定します。';

  @override
  String get pushChannels => '通知チャネル';

  @override
  String get pushType => '種類';

  @override
  String get pushRate => '送信頻度の上限';

  @override
  String get pushHeaders => 'ヘッダー';

  @override
  String get pushSecretSet => 'Monitor に設定済み（非表示）';

  @override
  String get pushSecretKeep => '空のままで現在の値を保持';

  @override
  String get pushTestTip => '保存前でも、現在表示されている設定でこのチャネルに通知を 1 件送信します。';

  @override
  String get pushTestSent => 'チャネルに受け付けられました';

  @override
  String get pushTestFailed => 'チャネルに拒否されました';

  @override
  String get pushTestMessage => 'ServerBox Monitor からのテスト通知';

  @override
  String get pushUnknownType =>
      'この Monitor はこの種類のチャネルに送信する機能がないため、設定は表示されません。ここで削除するか、Monitor の config.toml で編集できます。';

  @override
  String get pushJsonInvalid => '有効な JSON ではありません';

  @override
  String get dataRetention => 'データ保持';

  @override
  String get dataRetentionTip =>
      '無効にすると、Monitor はデータを一切削除せず、データベースは無制限に増え続けます。';

  @override
  String get retentionMetrics => '指標を保持';

  @override
  String get retentionAlerts => 'アラートを保持';

  @override
  String get retentionCleanup => 'クリーンアップの間隔';

  @override
  String get retentionMaxDbSize => 'データベース容量の上限';

  @override
  String get corsOrigins => 'CORS 許可オリジン';

  @override
  String get corsOriginsTip =>
      'ブラウザパネルからこの Monitor を呼び出せるオリジンです。空の場合は同一オリジンのみ許可します。';

  @override
  String get monitorNoRemoteAccess =>
      'この Monitor は暗号化されていない HTTP では監視以外の操作を拒否します。HTTPS で接続するか、Monitor とこのアプリの両方で HTTP を許可してください。';

  @override
  String get monitorAgentTooOld =>
      'この Monitor は、このバージョンの ServerBox がサポートするより古いバージョンです。サーバー上の Monitor を更新してください。';

  @override
  String get monitorClientTooOld =>
      'この Monitor は、このバージョンの ServerBox をサポートしていません。アプリを更新してください。';

  @override
  String get alerts => 'アラート';

  @override
  String get online => 'オンライン';

  @override
  String get densityCards => 'カード';

  @override
  String get densityRows => '行';

  @override
  String get densityGrid => 'グリッド';

  @override
  String get statusLayoutStyle => 'レイアウトスタイル';

  @override
  String get layoutStyleBento => 'Bento';

  @override
  String get layoutStyleCrisp => 'Crisp';

  @override
  String get connect => '接続';

  @override
  String get disconnect => '切断';

  @override
  String get searchServerTip => '名前とアドレスを検索します。編集画面で最初に尋ねられる2項目です。';

  @override
  String get addServerTip => '入力するか、QRコードをスキャンするか、共有されたファイルをインポートしてください。';

  @override
  String get move => '移動';

  @override
  String get moveToTop => '先頭へ移動';

  @override
  String get moveToBottom => '末尾へ移動';

  @override
  String get groupByTag => 'タグでグループ化';

  @override
  String get connecting => '接続中…';

  @override
  String get authShort => '認証';

  @override
  String get remoteDesktopFitToWindow => 'ウィンドウに合わせる';

  @override
  String get remoteDesktopActualSize => '実際のサイズ';

  @override
  String get remoteDesktopZoom => 'ズーム';

  @override
  String get remoteDesktopViewOnly => '表示のみ';

  @override
  String get remoteDesktopDisableViewOnly => '表示のみを無効にする';

  @override
  String get remoteDesktopSendClipboardText => 'クリップボードのテキストを送信';

  @override
  String get remoteDesktopShowKeyboard => 'キーボードを表示';

  @override
  String get remoteDesktopMoreControls => 'その他の操作';

  @override
  String get remoteDesktopUseDirectPointer => '直接ポインターを使う';

  @override
  String get remoteDesktopUseTouchpadPointer => 'タッチパッドポインターを使う';

  @override
  String get remoteDesktopSendCtrlAltDelete => 'Ctrl+Alt+Delete を送信';

  @override
  String get remoteDesktopReconnect => '再接続';

  @override
  String get remoteDesktopFullScreen => '全画面表示';

  @override
  String get remoteDesktopExitFullScreen => '全画面表示を終了';

  @override
  String get remoteDesktopCloseSession => 'セッションを閉じる';

  @override
  String get remoteDesktopConnected => '接続済み';

  @override
  String get remoteDesktopConnecting => '接続中';

  @override
  String get remoteDesktopReconnecting => '再接続中';

  @override
  String get remoteDesktopDisconnected => '切断';

  @override
  String get remoteDesktopGuideTouch => 'タッチパッド';

  @override
  String get remoteDesktopGuideTouchTip =>
      '1本指でタッチパッドのようにポインターを動かし、タップでクリックします。2本指タップで右クリック、2本指ドラッグでスクロール、ピンチでズームします。2回タップして指を離さずに動かすとドラッグできます。';

  @override
  String get remoteDesktopGuideKeyboardTip =>
      '画面キーボードを開きます。入力した内容はリモートデスクトップに送信されます。';

  @override
  String get remoteDesktopGuideViewOnlyTip =>
      'ポインターとキー入力の送信を止め、誤ってクリックせずに画面を確認できます。';

  @override
  String get remoteDesktopGuideMoreTip =>
      'Ctrl+Alt+Delete、再接続、ツールバーに収まらない操作はここにあります。十分な幅がある場合、全画面表示はツールバー上の独立したボタンになります。';

  @override
  String get remoteDesktopVncClipboardLatin1Only =>
      'VNC のクリップボードは Latin-1 テキストのみ対応しています。';

  @override
  String get remoteDesktopAddProfile => 'プロファイルを追加';

  @override
  String get remoteDesktopNoProfiles => 'リモートデスクトップのプロファイルがありません';

  @override
  String get remoteDesktopAdd => 'リモートデスクトップを追加';

  @override
  String get remoteDesktopEdit => 'リモートデスクトップを編集';

  @override
  String get remoteDesktopDomain => 'ドメイン（任意）';

  @override
  String get remoteDesktopPassword => 'パスワード（任意）';

  @override
  String get remoteDesktopSavePassword => 'パスワードを保存';

  @override
  String get remoteDesktopSavePasswordTip =>
      '暗号化データベースに保存されます。バックアップには保存済みのパスワードが含まれ、常に暗号化されます。';

  @override
  String get remoteDesktopShareSession => 'セッションを共有';

  @override
  String get remoteDesktopProtocol => 'プロトコル';

  @override
  String get remoteDesktopUniqueName => 'このサーバーではプロファイル名を重複させられません。';

  @override
  String get remoteDesktopNameRequired => 'プロファイル名を入力してください。';

  @override
  String get remoteDesktopHostRequired => '接続先ホストを入力してください。';

  @override
  String get remoteDesktopPortRequired => '有効なポートを入力してください。';

  @override
  String get remoteDesktopUsernameRequired => 'RDP のユーザー名を入力してください。';

  @override
  String get remoteDesktopNameInvalid => 'プロファイル名は 64 文字以内で、改行は使えません。';

  @override
  String get remoteDesktopHostInvalid => '接続先ホストに空白や改行は使えません。';

  @override
  String get remoteDesktopProtocolInvalid => 'サポートされていないプロトコルです。';

  @override
  String get remoteDesktopCredentialInvalid =>
      'ユーザー名とドメインは 256 文字以内で、改行は使えません。';

  @override
  String get remoteDesktopVncPasswordHint => '従来の VNC では最初の 8 文字のみ使用されます';

  @override
  String get remoteDesktopVncPasswordAscii =>
      '従来の VNC パスワードは ASCII 文字のみ使用できます。';

  @override
  String get remoteDesktopCertificateRequired => '証明書の確認が必要です';

  @override
  String get remoteDesktopWaiting => 'デスクトップを待機しています…';

  @override
  String get remoteDesktopFailStandardRdpSecurityOnly =>
      'サーバーは Standard RDP Security（RC4）のみを提供しており、これはサポートされていません。xrdp.ini で security_layer=tls（または negotiate）を設定し、xrdp が TLS 証明書を読み取れることを確認してください。';

  @override
  String get remoteDesktopFailServerCertificateMissing =>
      'サーバーに TLS 証明書がありません。サーバーに証明書をインストールしてください。xrdp の場合は xrdp.ini で certificate と key_file を設定してください。';

  @override
  String get remoteDesktopFailClientCertificateRequired =>
      'サーバーはクライアント証明書（スマートカードログオン）を要求していますが、これはサポートされていません。';

  @override
  String get remoteDesktopFailWrongCredentials => 'ユーザー名またはパスワードが正しくありません。';

  @override
  String get remoteDesktopFailAccountLockedOut =>
      'アカウントがロックされています。しばらくしてから再試行するか、管理者にロック解除を依頼してください。';

  @override
  String get remoteDesktopFailAccountDisabled => 'アカウントは無効になっています。';

  @override
  String get remoteDesktopFailAccountExpired => 'アカウントの有効期限が切れています。';

  @override
  String get remoteDesktopFailPasswordExpired =>
      'パスワードの有効期限が切れているか、変更が必要です。先にサーバーでパスワードを変更してください。';

  @override
  String get remoteDesktopFailLogonRestricted =>
      'このアカウントは現在の時間帯またはこのデバイスからはログオンできないか、空のパスワードではリモートログオンできません。';

  @override
  String get remoteDesktopFailRemoteLogonDenied =>
      'このアカウントはリモートデスクトップ経由でのログオンを許可されていません。サーバーで Remote Desktop Users グループに追加してください。';

  @override
  String get remoteDesktopFailFreshCredentialsRequired =>
      'サーバーは保存された資格情報を受け付けません。パスワードを再入力してください。';

  @override
  String get remoteDesktopFailIdleTimeout => 'サーバーのアイドル時間制限によりセッションが切断されました。';

  @override
  String get remoteDesktopFailSessionTimeLimit => 'セッションがサーバーの時間制限に達しました。';

  @override
  String get remoteDesktopFailReplacedByOtherConnection =>
      '別の接続がこのセッションを引き継ぎました。';

  @override
  String get remoteDesktopFailDisconnectedOnServer => 'セッションはサーバー側で切断されました。';

  @override
  String get remoteDesktopFailLoggedOffByAdministrator => '管理者がセッションをログオフしました。';

  @override
  String get remoteDesktopFailLoggedOff => 'セッションはログオフされました。';

  @override
  String get remoteDesktopFailServerShutdown => 'サーバーはシャットダウン中です。';

  @override
  String get remoteDesktopFailServerReboot => 'サーバーは再起動中です。';

  @override
  String get remoteDesktopFailServerDeniedConnection => 'サーバーが接続を拒否しました。';

  @override
  String get remoteDesktopFailLicensingFailed =>
      'サーバーのリモートデスクトップライセンスに失敗しました。ライセンスサーバーとクライアントアクセスライセンス（CAL）を確認してください。';

  @override
  String get remoteDesktopFailVncSecurityUnsupported =>
      'VNC サーバーはサポートされているセキュリティタイプを提供していません。VNC パスワードまたは認証なしのみサポートされています。TigerVNC では SecurityTypes=VncAuth を設定してください。';

  @override
  String get remoteDesktopFailPasswordRequired => 'VNC サーバーにはパスワードが必要です。';

  @override
  String get tcpTargetUnreachable =>
      'サーバーはこのアドレスに接続できませんでした。サービスが実行中で、そのポートで待ち受けているか確認してください。';

  @override
  String get sshTcpForwardingProhibited =>
      'SSH サーバーはこの接続の転送を拒否しました。sshd_config の AllowTcpForwarding と PermitOpen、および authorized_keys の鍵に付いた no-port-forwarding や permitopen オプションを確認してください。';

  @override
  String get monitorRelayForbidden =>
      'Monitor がこの接続を拒否しました。パスワードが変更されたか、暗号化されていない HTTP での接続を受け付けていません。再度サインインするか、HTTPS で接続してください。';

  @override
  String get remoteDesktopCertificateChanged => 'リモートデスクトップの証明書が変更されました';

  @override
  String get remoteDesktopTrustCertificate => '証明書を信頼しますか？';

  @override
  String get remoteDesktopCertificateChangedTip =>
      '証明書のフィンガープリントが保存された値と一致しません。信頼を置き換える前に新しいフィンガープリントを確認してください。';

  @override
  String get remoteDesktopCertificateUnverifiedTip =>
      'システムはこの証明書を検証できませんでした。続行する前に SHA-256 フィンガープリントを確認してください。';

  @override
  String get remoteDesktopReplaceTrust => '信頼を置き換える';

  @override
  String get remoteDesktopTrustReconnect => '信頼して再接続';

  @override
  String get certTrust => '信頼する';

  @override
  String remoteDesktopDeleteProfile(String name) {
    return 'リモートデスクトップのプロファイル「$name」を削除しますか？';
  }

  @override
  String remoteDesktopReconnectAttempt(int attempt) {
    return '再接続中（$attempt/3）…';
  }

  @override
  String remoteDesktopPreviousCertificate(String fingerprint) {
    return '以前に信頼したフィンガープリント\n$fingerprint';
  }

  @override
  String remoteDesktopCertificateSubject(String subject) {
    return 'サブジェクト：$subject';
  }

  @override
  String remoteDesktopCertificateIssuer(String issuer) {
    return '発行者：$issuer';
  }

  @override
  String remoteDesktopCertificateValidity(String start, String end) {
    return '有効期間：$start – $end';
  }

  @override
  String get pveAuthToken => 'API トークン';

  @override
  String get pveVersionLow => 'この機能は現在テスト段階にあり、PVE 8+でのみテストされています。ご利用の際は慎重に。';

  @override
  String get pveTokenId => 'トークン ID';

  @override
  String get pveTokenSecret => 'トークンシークレット';

  @override
  String get pveTokenTip =>
      'PVE の データセンター → 権限 → API トークン で作成します。表示するパスに VM.Audit、VM.PowerMgmt、VM.Console、VM.Snapshot、VM.Snapshot.Rollback、Datastore.Audit、Sys.Audit が必要です。権限の分離が有効な場合は、トークン自体に付与してください。';

  @override
  String pveTokenNoPrivileges(String account, String command) {
    return 'トークン $account はこのホストで何も参照できません。権限分離が有効なトークンはユーザーの権限を継承しないため、PVE ホストで権限を付与してください:\n$command\nまたはトークンの「Privilege Separation」を外してください。';
  }

  @override
  String pveUserNoPrivileges(String account, String command) {
    return '$account はこのホストで何も参照できません。PVE ホストで権限を付与してください:\n$command';
  }

  @override
  String get pveTokenIdInvalid => 'トークン ID は user@realm!tokenid の形式にしてください';

  @override
  String get pvePasswordAuthTip =>
      'SSH ユーザーとして PAM レルムにログインし、SSH パスワードを使います。SSH が鍵を使う場合は下の PVE パスワードを使います。必要に応じて二要素認証コードを求めます。';

  @override
  String get pveCertUnpinned =>
      'まだ確認されていません。信頼された CA が署名していない場合、次の接続時に証明書を表示して確認を求めます。';

  @override
  String get pveCertForget => '証明書を忘れる';

  @override
  String get pveCertForgetTip => '次の接続時に PVE の証明書を再度表示して確認を求めます。';

  @override
  String get virtualization => '仮想化';

  @override
  String get virtGuests => '仮想マシン';

  @override
  String get virtHosts => 'ホスト';

  @override
  String get virtCheckServer => 'このサーバーを確認';

  @override
  String get virtCheckAll => 'すべてのサーバーを確認';

  @override
  String get virtProbeNotChecked => '未確認';

  @override
  String get virtProbeAbsent => 'ホストではありません';

  @override
  String virtProbeContainer(String kind) {
    return '$kind コンテナ';
  }

  @override
  String get virtProbeContainerTip =>
      'このサーバーはコンテナ内で動作しているため、ホストではなくゲストです。これを実行しているホストから管理してください。';

  @override
  String get virtProbePve => 'PVE、未設定';

  @override
  String virtPveSetupTip(String version) {
    return 'このサーバーでは $version が動作しています。サーバー設定で API アクセス（API トークン推奨）を入力すると、ここで仮想マシンとコンテナを管理できます。';
  }

  @override
  String get virtNoHosts => '仮想化ホストがありません';

  @override
  String get virtNoHostsTip =>
      'Proxmox VE が動作し API アクセスが入力されたサーバーと、virsh が応答するサーバーがホストになります。その他のサーバーはホスト切り替えから確認できます。';

  @override
  String get virtNoGuests => '仮想マシンもコンテナもありません';

  @override
  String get virtPaused => '一時停止中';

  @override
  String get virtStarting => '起動中…';

  @override
  String get virtStopping => '停止中…';

  @override
  String get virtRebooting => '再起動中…';

  @override
  String get virtMigrating => '移行中…';

  @override
  String get virtBackingUp => 'バックアップ中…';

  @override
  String get virtResume => '再開';

  @override
  String get virtOverview => '概要';

  @override
  String get virtConsole => 'コンソール';

  @override
  String get virtConsoleNone => 'このゲストにはコンソールが設定されていません';

  @override
  String get virtConsoleGraphical => 'グラフィカル';

  @override
  String get virtVncPasswordNeeded => 'このディスプレイにはパスワードが必要です';

  @override
  String get virtConsoleSerialTip =>
      'ホスト上の virsh でゲストのシリアルコンソールを開きます。切断または Ctrl+] でホストのシェルに戻ります。';

  @override
  String virtConsoleVia(String transport) {
    return '$transport 経由';
  }

  @override
  String get virtConsoleEnterTip => '出力がない場合は Enter を押してください';

  @override
  String virtConsoleAutoEnter(int seconds) {
    return '$seconds 秒後に Enter を押してプロンプトを表示します';
  }

  @override
  String get virtConsoleEnterNow => '今すぐ';

  @override
  String get virtOffTip => '起動すると、CPU・メモリ・ディスク・ネットワークがここにリアルタイムで表示されます。';

  @override
  String get virtAllocated => '割り当て済み';

  @override
  String virtRunningCount(int running, int total) {
    return '$running 台実行中 · 全 $total 台';
  }

  @override
  String get virtTemplate => 'テンプレート';

  @override
  String get virtAutostart => 'ホストと同時に起動';

  @override
  String get virtErrUnreachable => 'このホストに接続できません';

  @override
  String get virtErrNotConfigured => 'このサーバーの PVE 設定が不完全です';

  @override
  String get virtErrNotConfiguredTip =>
      'サーバー設定でアドレスと、パスワードまたは API トークンを確認してください。';

  @override
  String get virtErrAuthFailed => 'ホストがログインを拒否しました';

  @override
  String get virtErrCertUnconfirmed => 'ホストの証明書を確認してください';

  @override
  String get virtErrCertChanged => 'ホストの証明書が変更されました';

  @override
  String get virtErrRelayNotGranted => 'Monitor はこの接続経由でサーバーから TCP 接続を開始しません。';

  @override
  String get virtErrExecNotGranted => 'Monitor はコマンドを実行しません';

  @override
  String get virtErrNotInstalled => 'このサーバーには virsh がインストールされていません';

  @override
  String get virtErrServerRemoved => 'このサーバーは削除されました';

  @override
  String get virtErrSudoRequired => 'libvirt にアクセスするには sudo のパスワードが必要です';

  @override
  String get virtErrSudoRejected => 'sudo がパスワードを拒否しました';

  @override
  String get virtErrInvalidResponse => 'ホストから予期しない形式の応答がありました';

  @override
  String get virtErrActionFailed => 'ホストが操作を拒否しました';

  @override
  String get remoteSessionIdleTimeout => '離れたら閉じる';

  @override
  String get remoteSessionIdleTimeoutTip =>
      'リモートデスクトップや VM コンソールから離れた後、接続を維持する時間です。閉じる前に通知が表示され、10 秒以内なら接続を維持できます。';

  @override
  String get remoteSessionKeepAlive => '維持する';

  @override
  String get remoteSessionClosedAway => 'アイドルのため閉じました';

  @override
  String remoteSessionClosingIn(int seconds) {
    return '$seconds 秒後に閉じます';
  }

  @override
  String get virtSnapshots => 'スナップショット';

  @override
  String get virtSnapshotCreate => 'スナップショットを作成';

  @override
  String get virtSnapshotNone => 'スナップショットはまだありません';

  @override
  String get virtSnapshotWithMemory => 'ディスクとメモリ';

  @override
  String get virtSnapshotDiskOnly => 'ディスクのみ';

  @override
  String get virtSnapshotParent => '親';

  @override
  String get virtSnapshotRevert => '復元';

  @override
  String get virtSnapshotMemory => 'メモリを含める';

  @override
  String get virtSnapshotMemoryTip => '復元するとこの時点から実行が再開されます。';

  @override
  String get virtSnapshotMemoryAlways => 'ここでは、実行中のゲストのスナップショットには常にメモリが含まれます。';

  @override
  String get virtSnapshotMemoryOff => 'ゲストが実行されていないため、ディスクのみ保存されます。';

  @override
  String get virtSnapshotNameInvalid => '先頭は英字、以降は英数字・-・_、2〜40 文字。';

  @override
  String get virtSnapshotNameTaken => 'この名前のスナップショットは既に存在します。';

  @override
  String get virtSnapshotRevertTip => '復元すると、スナップショット以降のすべての変更が失われます。';

  @override
  String virtSnapshotRevertAsk(String guest, String snapshot) {
    return '$guest を $snapshot に復元しますか？それ以降の変更はすべて失われます。';
  }

  @override
  String virtSnapshotRevertStops(String guest) {
    return 'このスナップショットにはメモリがありません：$guest は停止されます。';
  }

  @override
  String get virtSnapshotStartAfter => 'その後起動する';

  @override
  String get virtVolumes => 'ボリューム';

  @override
  String get virtNoPools => 'ストレージプールがありません';

  @override
  String get virtNoNetworks => 'ネットワークがありません';

  @override
  String get virtPoolInactive => 'プールがアクティブでないため、ボリュームを一覧表示できません。';

  @override
  String get virtShared => 'ノード間で共有';

  @override
  String get virtBackingFile => 'バッキングファイル';

  @override
  String get virtNetIsolated => '分離';

  @override
  String get virtNetBridged => 'ブリッジ';

  @override
  String get virtNetRouted => 'ルーティング';

  @override
  String get virtBridge => 'ブリッジ';

  @override
  String get virtPorts => 'ポート';

  @override
  String get virtAttachedGuests => '接続中のゲスト';

  @override
  String get virtNoAttachedGuests => '接続中のゲストはありません';

  @override
  String get virtCreateVm => '新しい仮想マシン';

  @override
  String get virtCreateLxc => '新しいコンテナ';

  @override
  String get virtCreateGuest => '新しい仮想マシンまたはコンテナ';

  @override
  String get virtKindVm => '仮想マシン';

  @override
  String get virtKindLxc => 'コンテナ';

  @override
  String get virtHostname => 'ホスト名';

  @override
  String get virtInstallMedia => 'インストールメディア';

  @override
  String get virtNoIsos => 'このホストに ISO イメージがありません';

  @override
  String get virtNoTemplates =>
      'このホストにコンテナテンプレートがありません。PVE のストレージの CT テンプレートからダウンロードできます。';

  @override
  String get virtNoDiskStorage => 'このホストに新しいディスクを作れるストレージがありません';

  @override
  String get virtStartAfterCreate => '作成後に起動';

  @override
  String get virtUnprivileged => '非特権コンテナ';

  @override
  String get virtUnprivilegedTip => 'コンテナ内の root はホスト上の一般ユーザーになります。';

  @override
  String get virtSshKeys => 'SSH 公開鍵';

  @override
  String get virtCredentialsTip => 'root パスワード、SSH 鍵、またはその両方。';

  @override
  String virtCreated(String name) {
    return '$name を作成しました';
  }

  @override
  String virtCreatedNotStarted(String name) {
    return '$name を作成しましたが、起動しませんでした';
  }

  @override
  String get virtErrExists => '同じ名前のゲストまたはディスクが既にあります';

  @override
  String get virtCreateNameInvalidLibvirt => '英数字、.、_、- で、先頭は英数字。63 文字まで。';

  @override
  String get virtCreateNameInvalidPve => '英数字と - で、ドットで区切った部分から成る名前。63 文字まで。';

  @override
  String get virtCreateNameTaken => '同じ名前のゲストがあります。';

  @override
  String get virtCreateVmidTaken => 'この VMID は使用中です。';

  @override
  String get virtCreateCoresInvalid => 'このホストで使えるコア数を超えています。';

  @override
  String get virtCreateMemoryInvalid => '空きメモリが不足しています。';

  @override
  String get virtCreateStorageMissing => 'ディスクの保存先を選択してください。';

  @override
  String get virtCreateDiskInvalid => '1 GiB から 64 TiB まで。';

  @override
  String get virtCreateTemplateMissing => 'テンプレートを選んでください。';

  @override
  String get virtCreateCredentialsMissing => 'root パスワードまたは SSH 公開鍵を設定してください。';

  @override
  String virtCreatePasswordShort(int min) {
    return '$min 文字以上。';
  }

  @override
  String get virtCreateSshKeysInvalid => '1 行に OpenSSH 公開鍵を 1 つ。';

  @override
  String get virtDeleteDisks => 'ディスクも削除する';

  @override
  String get virtDeleteDisksPve => 'ディスクは一緒に削除されます。インストールメディアは残ります。';

  @override
  String virtDeleted(String name) {
    return '$name を削除しました';
  }

  @override
  String get pveTokenTipCreate =>
      'ゲストの作成と削除には VM.Allocate、VM.Config.*、Datastore.AllocateSpace、SDN.Use も必要です。';

  @override
  String get pveTokenTipHardware =>
      'ハードウェアの編集には VM.Config.CPU、VM.Config.Memory、VM.Config.Disk、VM.Config.CDROM、VM.Config.Network、VM.Config.Options が必要です。ディスクやインターフェースの追加には Datastore.AllocateSpace と SDN.Use も必要です。ビデオカードと USB・PCI デバイスには VM.Config.HWType も必要です。リソースマッピング経由のデバイスにはそのマッピングの Mapping.Use、マッピングの一覧には Mapping.Audit が必要です。';

  @override
  String get pveTokenTipBackup =>
      'クローンには VM.Clone、バックアップと復元には VM.Backup、テンプレート化には VM.Allocate が必要です。バックアップジョブの読み取りには Sys.Audit、作成・編集・削除には / に対する Sys.Modify も必要で、コピーやバックアップの保存先には Datastore.AllocateSpace が要ります。';

  @override
  String get virtErrConflict => '他の場所で変更済み';

  @override
  String get virtErrConflictTip =>
      'ここで読み込んだ後にこの設定が他の誰かに変更されたため、何も変更していません。再読み込みしたので、必要なら改めて変更してください。';

  @override
  String get virtHardware => 'ハードウェア';

  @override
  String get virtHwAddDisk => 'ディスクを追加';

  @override
  String get virtHwAddMount => 'マウントポイントを追加';

  @override
  String get virtHwAddNic => 'ネットワークインターフェースを追加';

  @override
  String get virtHwAppliesOnRestart => '保存しました。次回起動時に反映されます。';

  @override
  String get virtHwAutostart => 'ホストと一緒に起動';

  @override
  String get virtHwAutostartPve => 'onboot · VMID 順に起動';

  @override
  String get virtHwBalloonLibvirt => '現在のメモリ';

  @override
  String get virtHwBalloonNote => 'メモリ不足時にホストがゲストの空きメモリを回収できるようにします';

  @override
  String get virtHwBoot => 'ブート';

  @override
  String get virtHwBootOrder => '起動順序';

  @override
  String get virtHwBootTip => '矢印で並べ替え、タップでそのデバイスから起動するかを切り替えます。';

  @override
  String get virtHwCdrom => 'CD-ROM';

  @override
  String get virtHwConfigFile => '設定ファイル';

  @override
  String get virtHwCores => 'コア';

  @override
  String get virtHwCpuTypeDefault => 'デフォルト';

  @override
  String get virtHwDeleteVolume => 'ボリュームも削除する';

  @override
  String get virtHwDetach => '切り離す';

  @override
  String get virtHwDiskHotplug => 'ホットプラグ対応: 実行中でも追加できます';

  @override
  String get virtHwDisksLxc => 'ルートディスクとマウントポイント';

  @override
  String get virtHwEject => '取り出し';

  @override
  String get virtHwEmpty => 'メディアなし';

  @override
  String get virtHwFirewall => 'ファイアウォール';

  @override
  String virtHwFree(String size) {
    return '空き $size';
  }

  @override
  String get virtHwGrow => '拡張';

  @override
  String get virtHwGrowNote => 'ディスクは現在の容量から拡張のみ可能です。';

  @override
  String get virtHwGrowNoteRunning =>
      '拡張のみ可能です。実行中に拡張した場合はゲスト内でパーティションを拡張してください。';

  @override
  String get virtHwGuestUsed => 'ゲスト使用量';

  @override
  String virtHwHostCpus(int threads, int allocated) {
    return 'ホスト $threads スレッド · 割り当て済み $allocated';
  }

  @override
  String virtHwHostMem(String total, String allocated) {
    return 'ホスト $total · 割り当て済み $allocated';
  }

  @override
  String get virtHwHotplugNow => 'ホットプラグ: すぐに反映されます。';

  @override
  String get virtHwIssueBootEmpty => '少なくとも 1 つのデバイスをチェックしてください';

  @override
  String virtHwIssueCpuCount(int max) {
    return 'vCPU の合計は 1〜$max';
  }

  @override
  String get virtHwIssueCpuOnline => 'オンライン vCPU は 1〜合計数';

  @override
  String get virtHwIssueDiskShrink => '現在より大きく: ディスクは拡張のみ可能';

  @override
  String get virtHwIssueDiskSize => '1〜65536 GiB';

  @override
  String virtHwIssueMemory(int min, int max) {
    return '$min〜$max MiB';
  }

  @override
  String get virtHwIssueMemoryMin => 'メモリ以下';

  @override
  String get virtHwIssueMountPoint => '/data のような絶対パス';

  @override
  String get virtHwIssueStorageSpace => 'ストレージの空き容量を超えています';

  @override
  String get virtHwLater => '再起動後に反映';

  @override
  String get virtHwLess => '減らす';

  @override
  String get virtHwLinkDown => '切断';

  @override
  String get virtHwLinkNote => 'オフにするとゲストからはケーブルが抜けたように見えます。再起動は不要です';

  @override
  String get virtHwLinkUp => '接続';

  @override
  String get virtHwMac => 'MAC アドレス';

  @override
  String get virtHwModel => 'モデル';

  @override
  String get virtHwMore => '増やす';

  @override
  String get virtHwMountFromPool => 'マウントポイントはストレージから直接割り当てられます';

  @override
  String get virtHwMountPoint => 'マウントポイント';

  @override
  String get virtHwMoveDown => '下へ';

  @override
  String get virtHwMoveUp => '上へ';

  @override
  String get virtHwNewDisk => '新しいディスク';

  @override
  String get virtHwNewMount => '新しいマウントポイント';

  @override
  String get virtHwNewNic => '新しいネットワークインターフェース';

  @override
  String get virtHwNicHotplug => 'virtio NIC はホットプラグ対応です';

  @override
  String get virtHwNics => 'ネットワークインターフェース';

  @override
  String get virtHwNoMedia => 'メディアなし';

  @override
  String get virtHwNoNetworks => 'ネットワークまたはブリッジがありません';

  @override
  String get virtHwNoStorage => 'ディスクを置けるストレージがありません';

  @override
  String get virtHwOnline => 'オンライン vCPU';

  @override
  String get virtHwPendingBanner => '一部のハードウェア変更は再起動後に反映されます';

  @override
  String get virtHwPickNet => 'ネットワークを選択';

  @override
  String get virtHwPickPool => 'ストレージと容量を選択';

  @override
  String get virtHwProcessor => 'プロセッサ';

  @override
  String get virtHwRemove => '削除';

  @override
  String get virtHwRemoveCdrom => 'CD-ROM を削除';

  @override
  String virtHwRemoveDiskAsk(String disk, String guest) {
    return '$guest から $disk を削除しますか？';
  }

  @override
  String virtHwRemoveNicAsk(String nic, String guest) {
    return '$guest から $nic を削除しますか？';
  }

  @override
  String get virtHwResources => 'リソース';

  @override
  String get virtHwRestartNow => '今すぐ再起動';

  @override
  String get virtHwRevert => '元に戻す';

  @override
  String get virtHwRevertAll => 'すべて元に戻す';

  @override
  String get virtSetRenameStopped =>
      '名前を変更するにはシャットダウンしてください：libvirt は停止中のゲストしか名前を変更できません。';

  @override
  String virtSetIssueDescription(int max) {
    return '$max バイト（UTF-8）まで、制御文字は使えません。';
  }

  @override
  String get virtSetManualStart => '手動で起動';

  @override
  String get virtSetProtection => '保護';

  @override
  String get virtSetProtectionNote => 'ゲストの削除とディスクの変更を禁止します';

  @override
  String get virtSetIrreversible => '元に戻せません';

  @override
  String get virtSetDeleteStopFirst => '削除する前にシャットダウンしてください。';

  @override
  String get virtSetDeleteProtected => '保護が有効です：先に「一般」でオフにしてください。';

  @override
  String get virtSetDeleteAgain => 'もう一度押して確定';

  @override
  String virtSetDeleteConfirm(String name) {
    return '$name を削除';
  }

  @override
  String get virtSetDeleteVm => '仮想マシンを削除';

  @override
  String get virtSetDeleteLxc => 'コンテナを削除';

  @override
  String get virtHwSockets => 'ソケット';

  @override
  String get virtHwSource => 'ソース';

  @override
  String get virtHwSwap => 'スワップ';

  @override
  String get virtHwTopology => 'ソケット × コア';

  @override
  String virtHwTopologyValue(int sockets, int cores, int threads) {
    return '$sockets ソケット × $cores コア × $threads スレッド';
  }

  @override
  String virtHwTotal(String size) {
    return '合計 $size';
  }

  @override
  String get virtHwVolumeKept =>
      'ディスク設定は削除されましたが、稼働中の VM がまだディスクを使用しているため、ボリュームは一時的に保持されます。VM の次回起動時に切り離されます。';

  @override
  String get virtHwBus => 'バス';

  @override
  String get virtHwCache => 'キャッシュ';

  @override
  String get virtHwBusStopped => 'バスはゲスト停止中のみ変更できます。';

  @override
  String get virtHwMacGenerate => '生成';

  @override
  String get virtHwIssueMac => 'ユニキャスト MAC アドレスを入力してください（例: 52:54:00:12:34:56）';

  @override
  String get virtHwIssueStopFirst => '先にゲストを停止してください';

  @override
  String get virtHwIssueStorageMissing => '先にストレージを選んでください';

  @override
  String get virtHwIssueDevice => '先にデバイスを選んでください';

  @override
  String get virtHwDevices => 'CD-ROM とパススルー';

  @override
  String get virtHwDevicesEmpty => 'USB と PCI のパススルー、CD-ROM、TPM';

  @override
  String get virtHwAddDevice => 'デバイスを追加';

  @override
  String get virtHwNewDevice => '新しいデバイス';

  @override
  String get virtHwUsbHotplug => 'USB パススルーはホットプラグに対応しています。';

  @override
  String get virtHwPci => 'PCI パススルー';

  @override
  String get virtHwIommuOffTitle => 'ホストに IOMMU がありません';

  @override
  String get virtHwIommuOffBody =>
      '先にホストの BIOS で VT-d または AMD-Vi を、カーネルで IOMMU を有効にしてください。それまで PCI デバイスを付けたゲストは起動しません。';

  @override
  String get virtHwPciTitle => 'ホストで IOMMU が必要です';

  @override
  String get virtHwPciBody => 'パススルーするとホストはそのデバイスを使えず、ゲストはライブマイグレーションできません。';

  @override
  String virtHwIommuGroup(int group) {
    return 'IOMMU グループ $group';
  }

  @override
  String virtHwIommuShared(int count) {
    return '同じ IOMMU グループの $count 台のデバイスが一緒にパススルーされます';
  }

  @override
  String get virtHwNoHostDevices => 'このホストにパススルーできるデバイスはありません';

  @override
  String get virtHwMappingsOnly =>
      'ここではリソースマッピングのみ使えます: PVE は生のデバイスのパススルーを、パスワードでログインした root@pam にのみ許可します。データセンター → リソースマッピング でマッピングを作成してください。';

  @override
  String get virtHwTpmNote => 'Windows 11 には TPM 2.0 が必要です。';

  @override
  String get virtHwDisplay => 'ディスプレイ';

  @override
  String get virtHwProtocol => 'プロトコル';

  @override
  String get virtHwListen => '待ち受け';

  @override
  String get virtHwGpu => 'ビデオカード';

  @override
  String get virtHwListenAllTitle => 'コンソールがネットワークに公開されています';

  @override
  String get virtHwListenAllBody =>
      'すべてのアドレスで待ち受けると、ホストに届く誰でもコンソールに接続できます。127.0.0.1 のまま SSH トンネル経由で接続してください。';

  @override
  String get virtHwFirmware => 'ファームウェア';

  @override
  String get virtHwUefiSub => 'OVMF · Secure Boot 対応、Windows 11 に必要';

  @override
  String get virtHwBiosSub => 'SeaBIOS · 古いシステムと MBR ディスク';

  @override
  String get virtHwSecureBootNote => '署名済みのカーネルとブートローダーのみ起動します';

  @override
  String get virtHwFirmwareWarnTitle => 'インストール済みシステムのファームウェアは切り替えないでください';

  @override
  String get virtHwFirmwareWarnBody =>
      'UEFI と BIOS を切り替えると、インストール済みのシステムが起動しなくなります。';

  @override
  String get virtHwFirmwareStopped => 'ファームウェアはゲスト停止中のみ変更できます。';

  @override
  String get virtHwSecureBootVars =>
      'Secure Boot のオン/オフで EFI 変数が作り直され、保存されていたブートエントリは失われます。';

  @override
  String get virtHwEfiStorage => 'EFI 変数の保存先';

  @override
  String virtHwSwitchFirmwareAsk(String guest, String firmware) {
    return '$guest を $firmware に切り替えますか？';
  }

  @override
  String get virtCloneName => '新しい名前';

  @override
  String get virtCloneFull => '完全クローン';

  @override
  String get virtCloneCopyDisks => 'ディスクの内容をコピー';

  @override
  String get virtCloneLinkedNote => 'オフ: テンプレートのディスクに依存するリンククローン';

  @override
  String get virtCloneFullOnly => 'リンククローンにできるのはテンプレートだけです';

  @override
  String get virtCloneEmptyNote => 'オフ: 同じサイズの空のディスクを新規作成';

  @override
  String get virtCloneStopFirst => 'クローンの前にシャットダウンしてください。';

  @override
  String get virtCloneFullShort => '完全';

  @override
  String get virtCloneLinkedShort => 'リンク';

  @override
  String get virtCloneEmptyShort => '空のディスク';

  @override
  String get virtCloning => 'クローン中…';

  @override
  String virtCloned(String name) {
    return '$name としてクローンしました';
  }

  @override
  String get virtBackupPlan => 'スケジュール';

  @override
  String get virtBackupPlanWhere => 'データセンター → バックアップ';

  @override
  String get virtBackupNoPlanShort => 'スケジュールなし';

  @override
  String get virtBackupNoPlan => 'このゲストを含む定期バックアップジョブはありません。';

  @override
  String get virtBackupKeep => '保持';

  @override
  String get virtBackupJobDisabled => 'このジョブは無効です。';

  @override
  String virtBackupCount(int count) {
    return '$count 件';
  }

  @override
  String virtSnapshotCount(int count) {
    return '$count 件';
  }

  @override
  String get virtBackupNoStorage => 'このノードにはバックアップを保存できるストレージがありません。';

  @override
  String get virtBackupLiveTip => 'VM 稼働中: snapshot モードで停止せずにバックアップ';

  @override
  String get virtBackupStoppedTip => '停止中: 現在の状態でバックアップ';

  @override
  String get virtBackupNow => '今すぐバックアップ';

  @override
  String get virtBackupNotes => 'メモ';

  @override
  String get virtBackupProtected => '保護中: PVE で保護を外すまで削除できません。';

  @override
  String virtBackupVerified(String state) {
    return '検証: $state';
  }

  @override
  String get virtBackupRestoreOverwrites => '復元すると現在のディスクは上書きされます';

  @override
  String get virtBackupStopFirst => '復元の前にシャットダウンしてください。';

  @override
  String get virtBackupRestoreAgain => 'ゲストのディスクと設定はバックアップのものに置き換わります。';

  @override
  String get virtBackupDeleteConfirm => 'バックアップを削除';

  @override
  String get virtBackupRestoreNew => '新規として復元';

  @override
  String get virtBackupRestoreConfirm => '上書きして復元';

  @override
  String get virtBackupDone => 'バックアップ完了';

  @override
  String get virtBackupDeleted => 'バックアップを削除しました';

  @override
  String virtBackupRestored(String time) {
    return '$time から復元しました';
  }

  @override
  String pveNeedsPrivilege(
    String account,
    String privilege,
    String path,
    String command,
  ) {
    return '$account には $path での $privilege 権限がありません。PVE ホストで付与してください:\n$command';
  }

  @override
  String get virtCanDelete => '削除できます';

  @override
  String get virtInUse => '使用中';

  @override
  String get virtOps => '操作';

  @override
  String get virtPool => 'ストレージプール';

  @override
  String get virtPoolNew => '新しいストレージプール';

  @override
  String get virtStorageAdd => 'ストレージを追加';

  @override
  String virtPoolUsedPct(String pct) {
    return '$pct% 使用';
  }

  @override
  String get virtPoolInUse => 'ここのボリュームを仮想マシンが使用中のため、プールを停止・削除できません。';

  @override
  String get virtPoolDelete => 'プールを削除';

  @override
  String get virtStorageRemove => 'ストレージを削除';

  @override
  String virtPoolDeleteAsk(String name) {
    return 'プール $name を削除しますか？定義は削除され、ボリュームはそのまま残ります。';
  }

  @override
  String virtStorageRemoveAsk(String name) {
    return 'PVE の設定からストレージ $name を削除しますか？中身は残ります。';
  }

  @override
  String virtPoolDeleteKeepsVolumes(int count) {
    return '$count 個のボリュームはディスクに残ります。';
  }

  @override
  String get virtPoolDeleteStorage => 'ディレクトリも削除する（空の場合のみ）';

  @override
  String virtPoolStopAsk(String name) {
    return 'プール $name を停止しますか？再開するまでボリュームの一覧表示や作成はできません。';
  }

  @override
  String get virtStorageClusterWide => 'この変更は、このストレージを持つクラスタ内のすべてのノードに適用されます。';

  @override
  String get virtStorageDisable => '無効化';

  @override
  String get virtStorageEnable => '有効化';

  @override
  String virtStorageDisableAsk(String name) {
    return 'ストレージ $name を無効にしますか？再度有効にするまで、ここにディスクがある仮想マシンは起動できません。';
  }

  @override
  String get virtPoolLogicalNote => '既存のボリュームグループをそのまま使用し、何もフォーマットしません。';

  @override
  String get virtPoolMountPoint => 'マウントポイント';

  @override
  String get virtPoolSourceNfs => 'ソース (host:/path)';

  @override
  String get virtPoolSourceVg => 'ボリュームグループ';

  @override
  String get virtPoolSourceThin => 'ボリュームグループ / thin pool';

  @override
  String get virtPoolSourceZfs => 'ZFS プール';

  @override
  String get virtPoolTypeVg => 'LVM ボリュームグループ';

  @override
  String get virtResNameEmpty => '名前を入力してください';

  @override
  String get virtResNotFound => 'このホストにはもうありません';

  @override
  String get virtResUnsupported => 'このホストでは行えません';

  @override
  String get virtResNameInvalid => 'このホストでは使えない名前です（英数字、. _ -）';

  @override
  String get virtResSourceInvalid => '有効なパスまたはソースではありません';

  @override
  String get virtResTargetInvalid => '絶対パスを指定してください';

  @override
  String get virtResCidrInvalid => 'プレフィックス付きアドレス（例: 192.168.150.1/24）';

  @override
  String get virtResDhcpInvalid => 'ネットワーク内の 2 つのアドレス（昇順、ホスト自身のアドレスを除く）';

  @override
  String get virtResSubnetTaken => 'このサブネットは別のネットワークが使用中です';

  @override
  String get virtResBridgeInvalid => 'インターフェース名ではありません';

  @override
  String get virtResFormat => 'このプールはこの形式に対応していません';

  @override
  String get virtVolNew => '新しいボリューム';

  @override
  String virtVolCount(int count) {
    return '$count 個のボリューム';
  }

  @override
  String get virtVolNone => 'このプールにはまだボリュームがありません。';

  @override
  String get virtVolEmptyAttach => '新しいボリュームは後で任意の仮想マシンに接続できます';

  @override
  String get virtVolEmptyUpload => 'ISO を直接アップロードすることもできます';

  @override
  String get virtVolPveName => 'PVE はボリュームを所属する仮想マシンで命名します: vm-<VMID>-disk-<N>';

  @override
  String get virtVolUsers => '使用中の仮想マシン';

  @override
  String get virtVolAllocated => '割り当て済み';

  @override
  String get virtVolGrowFromGuest => '仮想マシンが使用中です。その仮想マシンのハードウェア画面から拡張してください';

  @override
  String get virtVolInUse => 'このボリュームは仮想マシンが使用中です';

  @override
  String virtVolBackingOf(String names) {
    return '$names のバッキングファイル';
  }

  @override
  String get virtVolIsBase => 'このボリュームをベースにした他のボリュームがあり、削除するとそれらが壊れます';

  @override
  String get virtVolAttach => '仮想マシンに接続';

  @override
  String get virtVolAttachNote => '最初のディスクと同じバスに新しいディスクとして接続します';

  @override
  String virtVolAttached(String name) {
    return '$name に接続しました';
  }

  @override
  String get virtVolInsert => 'CD-ROM に挿入';

  @override
  String virtVolInserted(String name) {
    return '$name の CD-ROM に挿入しました';
  }

  @override
  String virtVolNoCdrom(String name) {
    return '$name には CD-ROM ドライブがありません';
  }

  @override
  String virtVolDeleteAsk(String name, String pool) {
    return '$pool からボリューム $name を削除しますか？中身は完全に失われます。';
  }

  @override
  String get virtUploadIso => 'ISO をアップロード';

  @override
  String virtUploadTo(String pool) {
    return '$pool にアップロード';
  }

  @override
  String virtUploadDone(String name) {
    return '$name をアップロードしました';
  }

  @override
  String get virtNetConfig => '構成';

  @override
  String get virtNetConfigFile => '設定ファイル';

  @override
  String get virtNetInternal => '内部';

  @override
  String get virtNetBridgePorts => 'ブリッジポート';

  @override
  String get virtNetHostBridge => 'ホストのブリッジ';

  @override
  String get virtNetPortsHint => 'eno2。空欄なら内部ブリッジ';

  @override
  String get virtNetDhcpRange => 'DHCP 範囲';

  @override
  String get virtNetDhcpTip => 'dnsmasq が仮想マシンにアドレスを割り当てます';

  @override
  String get virtNetVlanTip => '仮想マシンの NIC で VLAN タグを使用できます';

  @override
  String get virtNetNatTip => 'ホスト経由: 仮想マシンは外に出られますが、外部からは届きません';

  @override
  String get virtNetRoutedTip => 'NAT なしでホストがルーティング: LAN 側に戻りの経路が必要です';

  @override
  String get virtNetIsolatedTip => '仮想マシン同士とホストのみが通信できます';

  @override
  String get virtNetBridgedTip => '仮想マシンはホストのブリッジに参加し、物理ネットワークに直接つながります';

  @override
  String get virtNetNew => '新しいネットワーク';

  @override
  String get virtNetNewBridge => '新しい Linux ブリッジ';

  @override
  String get virtNetVirtual => '仮想ネットワーク';

  @override
  String get virtNetDelete => 'ネットワークを削除';

  @override
  String virtNetDeleteAsk(String name) {
    return 'ネットワーク $name を削除しますか？停止され、定義が削除されます。';
  }

  @override
  String virtNetDeleteAskPve(String name, String node) {
    return '$node からブリッジ $name を削除しますか？今は保留中の構成から外れ、適用後にホストから消えます。';
  }

  @override
  String virtNetInUse(int count) {
    return '接続中の仮想マシン: $count。削除できません。';
  }

  @override
  String virtNetStopAsk(String name, int count) {
    return '$name を停止しますか？接続中の $count 台の仮想マシンは再開するまでネットワークを失います。';
  }

  @override
  String get virtNetInactivePve => '非アクティブ: 新しいブリッジは適用されるまで保留中の構成にあります。';

  @override
  String get virtNetPveApplyNote =>
      '保留中の変更として保存され、構成を適用すると有効になります（ifreload -a）。';

  @override
  String get virtNetPendingSaved => '保留中として保存しました。構成を適用すると有効になります';

  @override
  String virtNetPendingTitle(String node) {
    return '$node の保留中のネットワーク変更';
  }

  @override
  String get virtNetPendingTip =>
      'PVE はネットワーク変更を適用されるまで interfaces.new に保持します。';

  @override
  String get virtNetPendingShow => '変更を表示';

  @override
  String get virtNetApply => '構成を適用';

  @override
  String virtNetApplyAsk(String node) {
    return '$node の保留中のネットワーク構成を適用しますか？PVE はホストのネットワークを再読み込みします（ifreload -a）。誤りがあるとホストに接続できなくなることがあります。';
  }

  @override
  String virtNetRevertAsk(String node) {
    return '$node の保留中のネットワーク構成を破棄しますか？';
  }

  @override
  String get pveTokenTipStorage =>
      'ストレージの管理には /storage での Datastore.Allocate（追加・無効化・削除）、Datastore.AllocateSpace（ボリューム）、Datastore.AllocateTemplate（アップロード）が必要です。Linux ブリッジとネットワーク構成の適用にはノードでの Sys.Modify が必要です。';

  @override
  String get virtCreateUnnamed => '名前なし';

  @override
  String get virtCreateNotChosen => '未選択';

  @override
  String get virtCreateKindVmSub => 'qm · 完全な KVM 仮想マシン';

  @override
  String get virtCreateKindLxcSub => 'pct · ホストのカーネルを共有、より軽量';

  @override
  String get virtCloudImage => 'クラウドイメージ';

  @override
  String get virtCloudImageTip =>
      'これは OS がインストール済みのディスクイメージです。VM の作成時にイメージをコピーし、「ストレージ」で指定したサイズまで拡張します。初回起動時に cloud-init が設定を行います。元のイメージは変更されません。';

  @override
  String get virtNoCloudImagesLibvirt =>
      '使用可能なクラウドイメージがありません。どの VM も使用していない qcow2 または raw イメージをストレージプールに追加してください（「ストレージ」からアップロードできます）。';

  @override
  String get virtNoCloudImagesPve =>
      '使用可能なクラウドイメージがありません。コンテンツタイプ「Import」に対応したストレージに qcow2、raw、または vmdk イメージをアップロードしてください（PVE 8.2 以降が必要です）。';

  @override
  String get virtCreateWindowsTitle => 'Windows 11 には UEFI と TPM 2.0 が必要です';

  @override
  String get virtCreateWindowsBody => '上で UEFI を選び、TPM をオンにしてください。';

  @override
  String get virtCreateWindowsNoTpm =>
      'このホストにはソフトウェア TPM (swtpm) がありません。VM に付けるにはインストールしてください。';

  @override
  String virtCreateImageSize(String size) {
    return 'イメージは $size です。ディスクは少なくともその大きさが必要です。';
  }

  @override
  String get virtCreateImageMissing => 'クラウドイメージを選んでください。';

  @override
  String get virtCreateIncomplete => 'オレンジ色で示された項目をすべて入力してください。';

  @override
  String virtCreateOn(String host) {
    return '$host に作成';
  }

  @override
  String get virtCiTip => 'sudo 権限を持つアカウントを作成します。パスワード、SSH 鍵、または両方でログインできます。';

  @override
  String get virtCiUserInvalid => '小文字、数字、_、- のみ。先頭は英字か _';

  @override
  String get virtCiCredentialsMissing => 'パスワードか SSH 鍵を設定してください。';

  @override
  String get virtCiHostnamePve => 'ホスト名は VM の名前です。';

  @override
  String get virtCiStatic => '静的';

  @override
  String get virtCiAddressInvalid => 'プレフィックス付きの IPv4 アドレス（例: 10.0.0.5/24）';

  @override
  String get virtCiGatewayInvalid => 'IPv4 アドレス（例: 10.0.0.1）';

  @override
  String get virtCiDnsFromDhcp => '空欄: DHCP から';

  @override
  String get virtCiDnsInvalid => 'IP アドレス（空白またはカンマ区切り）';

  @override
  String get virtCiSearch => '検索ドメイン';

  @override
  String get virtCiSeedNote =>
      '設定はディスクの隣にある小さな ISO ファイルに書き込まれ、CD-ROM として接続されます。VM と一緒に削除されます。保存されるのはパスワードのハッシュのみです。';

  @override
  String get virtCiNoToolTitle => 'ホストに cloud-init データを作るツールがありません';

  @override
  String virtCiNoToolBody(String tools) {
    return 'ホストに $tools のいずれかをインストールしてください。cloud-init がない場合、ログイン用アカウントなしでイメージが起動します。';
  }

  @override
  String get virtHwCloudInitNote =>
      'cloud-init が初回起動時に読むデータです。インストールメディアではないため、ここでは入れ替えません。';

  @override
  String get virtHwCdromLater => '実行中はドライブが次回起動時に追加されます（SATA と IDE はホットプラグ不可）。';

  @override
  String virtCreateDiskKept(String size) {
    return 'ディスクはイメージ自体のサイズ $size のままです（指定より大きい）。ディスクを中のシステムより小さく切り詰めることはありません。';
  }

  @override
  String get virtCiEditTip =>
      'この VM の cloud-init 設定を行います: sudo 権限のあるアカウント、ログイン方法、ホスト名、アドレス。';

  @override
  String get virtCiForeignTitle => 'この seed にはこのアプリが書かない設定があります';

  @override
  String get virtCiForeignBody =>
      '別のツールで設定された内容（パッケージ、コマンド、他のアカウント）はここに表示されません。保存すると seed はこのページに表示された設定に置き換わります。';

  @override
  String get virtCiPasswordKept => '設定済み。空欄のままなら変更しません';

  @override
  String get virtCiRemovePassword => 'パスワードを削除';

  @override
  String get virtCiRemovePasswordNote => 'SSH 鍵でのみログイン';

  @override
  String get virtCiKeysAdded =>
      '鍵はアカウントに追加されます。ここで鍵を削除してもシステムからは削除されないため、別途システム上で削除してください。ユーザー名を変更すると新しいアカウントが作成され、元のアカウントは残ります。';

  @override
  String get virtCiEffectTitle => '次回の起動時に反映';

  @override
  String get virtCiEffectLibvirt => '保存すると新しいインスタンス ID で新しい seed を書き込みます。';

  @override
  String get virtCiEffectPve =>
      'PVE は cloud-init ドライブをすぐに書き換えます。インスタンス ID はこれらの設定から生成されるため、変更するたびに新しい ID になります。';

  @override
  String get virtCiNewInstance =>
      '次回の起動時、cloud-init はシステムを新しいインスタンスとして扱います。ホスト名を設定し直し、アカウントがなければ作り、パスワードを設定し、鍵を追加し、ネットワーク設定を書き直します。SSH ホスト鍵も新しく作るため、SSH クライアントはホスト鍵の変更を警告します。その起動までは何も変わりません。';

  @override
  String get virtCiSaved => '保存しました。次回の起動時に反映されます。';

  @override
  String get virtSnapshotExternal => '起動中のままディスクのみ';

  @override
  String get virtSnapshotExternalTip =>
      'VM は稼働を続けます。選択したプールに各ディスクの qcow2 オーバーレイが作成され、VM は引き続きそのスナップショットチェーンを使用します。';

  @override
  String get virtSnapshotFormInternal => '内部（イメージ内）';

  @override
  String get virtSnapshotOverlayPool => 'オーバーレイプール';

  @override
  String get virtSnapshotOverlayBeside => '各ディスクと同じ場所';

  @override
  String get virtSnapshotExternalNoMemory =>
      '外部スナップショットはメモリを保存しません。ゲストは停止されません。';

  @override
  String get virtSnapshotChain => 'ディスクチェーン';

  @override
  String virtSnapshotChainDepth(String count) {
    return '$count 層';
  }

  @override
  String get virtSnapshotChainFile => 'ファイル';

  @override
  String get virtSnapshotChainActive => '現在使用中';

  @override
  String get virtSnapshotChainBase => 'ベースイメージ';

  @override
  String get virtSnapshotNoSupport => 'ゲストのストレージがスナップショットに対応していないため、作成できません。';

  @override
  String get virtSnapshotRevertChain =>
      'チェーン内のスナップショットを復元すると、稼働中のオーバーレイがイメージに統合され、それより後のスナップショットは使えなくなります。復元できるのは最新のスナップショットだけです。';

  @override
  String get virtSnapshotRevertHasChildren => '後続のスナップショットがこの上にある間は拒否されます。';

  @override
  String get virtSnapshotDiff => '現在との差分';

  @override
  String get virtSnapshotDiffNone => 'このスナップショット以降、構成は変わっていません。';

  @override
  String get virtSnapshotDiffShow => '現在と比較';

  @override
  String get virtSnapshotDiffGroupCpu => 'プロセッサ';

  @override
  String get virtSnapshotDiffGroupMemory => 'メモリ';

  @override
  String get virtSnapshotDiffGroupDisks => 'ディスク';

  @override
  String get virtSnapshotDiffGroupNic => 'インターフェース';

  @override
  String get virtSnapshotDiffGroupFirmware => 'ファームウェア';

  @override
  String get virtSnapshotDiffGroupBoot => '起動';

  @override
  String get virtSnapshotDiffGroupOther => 'その他';

  @override
  String virtSnapshotDiffValue(String after, String before) {
    return '$before → $after';
  }

  @override
  String get virtSnapshotDiffRemoved => '削除済み';

  @override
  String get virtSnapshotDiffAdded => '追加済み';

  @override
  String virtSnapshotDiffAsk(String snapshot) {
    return '$snapshot に戻すと変わる内容：';
  }

  @override
  String virtSnapshotDiffHost(String error) {
    return 'ホストは差分を答えられませんでした：$error';
  }

  @override
  String virtSnapshotExternalExists(String count) {
    return 'ゲストはすでに $count 層にあります。このスナップショットでさらに 1 層増えます。';
  }

  @override
  String get virtToTemplate => 'テンプレート化';

  @override
  String get virtToTemplateNote =>
      'テンプレートは起動できず、ゲストに戻すこともできません。ディスクはベースイメージになり、リンククローンがそれを共有します。';

  @override
  String virtToTemplateConfirm(String name) {
    return '$name をテンプレートにしますか？';
  }

  @override
  String get virtToTemplateIrreversible => '元に戻せません。テンプレートはゲストに戻せません。';

  @override
  String get virtToTemplateStopped => '先に停止してください。';

  @override
  String get virtToTemplateSnapshots => 'スナップショットのあるゲストはテンプレートにできません。';

  @override
  String virtTemplateCreated(String name) {
    return '$name はテンプレートになりました';
  }

  @override
  String get virtTemplateTip => 'テンプレートはクローンして初めて動作します。';

  @override
  String get virtCloneStorageSame => '元と同じ';

  @override
  String get virtCloneNodeSame => '元と同じ';

  @override
  String get virtCloneStorageContent => 'このストレージは VM ディスクを保持できません。';

  @override
  String get virtCloneStorageShared => '別ノードへのコピーには共有ストレージが必要です。';

  @override
  String get virtCloneNodeUnknown => 'このホストにそのノードはありません。';

  @override
  String get virtCloneLinkedTarget =>
      'リンククローンはテンプレートのディスクを共有するため、ストレージやノードを指定できません。';

  @override
  String get virtBackupJobs => 'バックアップジョブ';

  @override
  String get virtBackupJobsNone =>
      'スケジュールされたバックアップジョブはありません。追加すると定期的にゲストをバックアップできます。';

  @override
  String get virtBackupJobNew => '新しいジョブ';

  @override
  String get virtBackupJobRun => '今すぐ実行';

  @override
  String get virtBackupJobRunAsk => 'このバックアップジョブを今すぐ開始しますか？';

  @override
  String virtBackupJobDeleteAsk(String id) {
    return 'バックアップジョブ $id を削除しますか？作成済みのバックアップは残ります。';
  }

  @override
  String get virtBackupJobSaved => 'ジョブを保存しました';

  @override
  String get virtBackupJobDeleted => 'ジョブを削除しました';

  @override
  String get virtBackupJobStarted => 'バックアップジョブを開始しました';

  @override
  String get virtBackupSchedule => 'スケジュール';

  @override
  String get virtBackupScheduleHelp =>
      'systemd カレンダーイベントのサブセット: 02:30、mon..fri 02:30、sat 03:00、daily、hourly、*/15。';

  @override
  String get virtBackupScheduleInvalid => 'ホストが受け付けないスケジュールです。';

  @override
  String virtBackupScheduleNext(String times) {
    return '次回実行: $times';
  }

  @override
  String get virtBackupSelection => 'ゲスト';

  @override
  String get virtBackupSelectionAll => 'すべてのゲスト';

  @override
  String get virtBackupSelectionList => '選択したゲスト';

  @override
  String get virtBackupSelectionNone => '少なくとも 1 つのゲストを選んでください。';

  @override
  String get virtBackupMail => '通知';

  @override
  String get virtBackupNotesTemplate => 'バックアップのメモ';

  @override
  String virtBackupNotesTemplateTip(String vars) {
    return 'メモはジョブが作成する各バックアップに付加されます。置換されるのは $vars です。';
  }

  @override
  String get virtBackupPrune => '保持';

  @override
  String get virtBackupPruneTip =>
      'PVE の保持オプション（例: keep-last=7,keep-daily=4）。空欄ならストレージまたはノードの設定。';

  @override
  String get virtBackupJobNode => 'ノード';

  @override
  String get virtBackupJobNodeAny => 'すべてのノード';

  @override
  String get virtBackupEnabled => '有効';

  @override
  String get virtBackupOptions => 'オプション';

  @override
  String get virtBackupProtect => '保護';

  @override
  String get virtBackupProtectTip => '保護されたバックアップは整理の対象にならず、保護を解除するまで削除できません。';

  @override
  String get virtBackupEditNotes => 'メモ';

  @override
  String get virtBackupSaveNotes => '保存';

  @override
  String get virtBackupEdited => 'バックアップを更新しました';

  @override
  String get virtBackupRestoreStorage => 'ストレージへ復元';

  @override
  String get virtBackupRestoreStorageSame => 'バックアップどおり';

  @override
  String get virtCloneStorageMissing => 'このノードに VM ディスクを保持できるストレージがありません。';

  @override
  String get virtBackupCompress => '圧縮';

  @override
  String get virtBackupUnprotect => '保護を解除';

  @override
  String get virtBackupModeStops => 'suspend と stop はコピー中に稼働中のゲストを中断します。';

  @override
  String get virtBackupScheduleValidate => 'ホストで確認';

  @override
  String virtBackupSelected(int count) {
    return '$count 件選択';
  }

  @override
  String get virtBackupExcludeTip => 'ノード上のすべてのゲストが対象です。オフにすると除外されます。';

  @override
  String virtNetEditAsk(int count) {
    return '稼働中のネットワークは再起動するまで変更されません。再起動すると、このネットワークを使用する $count 台の VM が切断されます。';
  }

  @override
  String get virtNetEditAskNoGuest => '稼働中のネットワークは再起動するまで変更されません。';

  @override
  String get virtNetEditRestart => '再起動して今すぐ適用';

  @override
  String get virtNetEditRestartNote => '再起動中、接続中の仮想マシンはネットワークを失います。';

  @override
  String get virtNetEditPending => '定義に、実行中のネットワークにまだ反映されていない変更があります。';

  @override
  String get virtNetRestart => '再起動';

  @override
  String virtNetRestartAsk(String name, int count) {
    return '$name を再起動しますか？接続中の仮想マシン ($count) は復帰までネットワークを失います。';
  }

  @override
  String virtNetRestartAskNone(String name) {
    return '$name を再起動しますか？何も接続されていません。';
  }

  @override
  String get virtNetHosts => '静的アドレス';

  @override
  String get virtNetHostAdd => 'アドレスを追加';

  @override
  String get virtNetHostMac => 'MAC';

  @override
  String get virtNetHostIp => 'アドレス';

  @override
  String get virtNetHostName => '名前 (任意)';

  @override
  String get virtNetHostEmpty =>
      '固定 IP が割り当てられた MAC はありません。すべての VM は DHCP 範囲から IP アドレスを取得します。';

  @override
  String get virtNetHostOthers => 'その他の仮想マシンは DHCP 範囲からアドレスを受け取ります。';

  @override
  String get virtNetHostInvalid => 'ホストが拒否する MAC、アドレス、名前、または重複した MAC があります。';

  @override
  String get virtNetManagementIface =>
      'このインターフェースはホスト自身のアドレスを持っています。編集または適用するとホストへの接続が切れます。';

  @override
  String get virtNetManagementTip =>
      'このインターフェースはホストの管理トラフィックを運ぶか、それを運ぶインターフェースの下位にあります。アプリからは変更できません。';

  @override
  String get virtNetPhysicalTip =>
      '物理インターフェースはホスト自身のものです: アプリで編集できるのはブリッジのみです。';

  @override
  String get virtNetVlanAware => 'VLAN 対応';

  @override
  String get virtCiExpire => 'パスワードを期限切れにする';

  @override
  String get virtCiExpireNote =>
      'このパスワードでの初回ログイン時に新しいパスワードの設定が必要です。libvirt のみ: PVE は \"expire: false\" を書き込み、この設定項目はありません。';

  @override
  String get virtCiSearchHint => 'lab.example dev.lab.example';

  @override
  String get virtCiSearchTip =>
      '複数指定する場合はスペースで区切ります。resolv.conf には先頭のいくつかが残ります。';

  @override
  String virtCiNicsTip(int count) {
    return 'seed のネットワーク構成に NIC が $count 個あります。フォームでは最初の 1 つを編集します。';
  }

  @override
  String get virtUsbByVendor => 'ベンダーと製品で指定';

  @override
  String get virtUsbByAddress => 'アドレスで指定';

  @override
  String get virtUsbAddressTip =>
      'デバイスはこのアドレスに従います: そこに接続されたものが仮想マシンに渡されます。libvirt は USB hostdev をバス番号とデバイス番号で指定します。';

  @override
  String virtUsbPortNote(int bus, String port) {
    return 'バス $bus · ポート $port';
  }

  @override
  String get virtSbUnsupported =>
      'ホストのファームウェア記述子に、鍵が登録済みの Secure Boot ファームウェアがないため、これを有効にしたドメインは起動できません。';

  @override
  String get virtCreateSecureBoot => 'Secure Boot';

  @override
  String get virtCreateSecureBootNote => '署名済みのカーネルとブートローダーのみ起動します。';

  @override
  String virtUsbAddressNote(int bus, int device) {
    return 'バス $bus · デバイス $device';
  }

  @override
  String get virtHwRevertPendingTitle => '保留中の変更を破棄';

  @override
  String virtHwRevertPendingBody(String name) {
    return '$name を実行中の状態に戻します: 実行中の定義から定義を書き直し、次回起動時は現在とまったく同じ構成になります。NVRAM ファイルとファームウェアはそのままです。';
  }

  @override
  String virtHwRevertAllAsk(String name) {
    return '$name の次回起動を待っている変更をすべて破棄しますか？';
  }

  @override
  String get virtBackupPlanNew => '新しい計画';

  @override
  String get virtBackupPlanNewTip => 'このゲストだけをバックアップするスケジュール。';

  @override
  String virtBackupPlanOthers(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '他の $count 台のゲストもバックアップします',
      zero: '他のゲストはありません',
    );
    return '$_temp0';
  }

  @override
  String get reduceMotion => '視差効果を減らす';

  @override
  String get copyLink => 'リンクをコピー';

  @override
  String funcNeedsAgentHttps(String func) {
    return '$func にはこの Monitor への HTTPS 接続が必要です。または、Monitor とアプリの両方で HTTP を許可してください。';
  }

  @override
  String get monitorAccess => 'アクセス';

  @override
  String get monitorChangePassword => 'パスワードを変更';

  @override
  String get monitorNewPassword => '新しいパスワード';

  @override
  String get monitorCurrentPassword => '現在のパスワード';

  @override
  String get monitorPasswordTooShort => '8 文字以上';

  @override
  String get monitorPasswordMismatch => 'パスワードが一致しません';

  @override
  String get monitorErrReauth => 'パスワードが正しくありません。';

  @override
  String get monitorPasswordNotSaved =>
      'Monitor 上のパスワードは変更されましたが、App に保存できませんでした。このサーバーの設定で Monitor のパスワードを更新してください。';

  @override
  String get firewall => 'ファイアウォール';

  @override
  String get firewallLinuxOnly =>
      'ファイアウォール管理は ufw または firewalld を備えた Linux サーバーに対応しています。';

  @override
  String get firewallNeedsRoot =>
      'ファイアウォールのルールを読み取るには root 権限が必要です。続行するには sudo パスワードを入力してください。';

  @override
  String get firewallIncoming => '受信';

  @override
  String get firewallOutgoing => '送信';

  @override
  String get firewallRouted => '転送';

  @override
  String get firewallDefaultPolicy => 'デフォルトポリシー';

  @override
  String get firewallLogging => 'ログ';

  @override
  String get firewallRules => 'ルール';

  @override
  String get firewallRule => 'ルール';

  @override
  String get firewallAddRule => 'ルールを追加';

  @override
  String get firewallAnywhere => '任意';

  @override
  String firewallFromFmt(String source) {
    return '送信元 $source';
  }

  @override
  String get firewallFrom => '送信元';

  @override
  String get firewallTo => '宛先';

  @override
  String get firewallProtocol => 'プロトコル';

  @override
  String get firewallInterface => 'インターフェース';

  @override
  String get firewallComment => 'コメント';

  @override
  String get firewallAppProfile => 'アプリプロファイル';

  @override
  String get firewallPrepend => '他のすべてのルールより前に置く';

  @override
  String get firewallIpv6Off => 'IPv6 はオフです（IPV6=no）。v6 ルールは読み込まれません。';

  @override
  String get firewallReload => '再読み込み';

  @override
  String get firewallNothingMatched =>
      'ポート、アプリプロファイル、アドレス、またはインターフェースを入力してください。';

  @override
  String get firewallInvalidPort =>
      '無効なポートです。22、80,443、6000:6010 の形式で入力してください。';

  @override
  String get firewallTooManyPorts => 'ポートは最大 15 個までです（範囲は 2 個として数えます）。';

  @override
  String get firewallPortsNeedProtocol => 'ポートのリストや範囲には tcp または udp の指定が必要です。';

  @override
  String get firewallInvalidAddress =>
      '無効なアドレスです。IP アドレスまたは 192.168.1.0/24 のようなネットワークを入力してください。';

  @override
  String get firewallMixedIpVersions => '送信元と宛先は、両方とも IPv4 か両方とも IPv6 にしてください。';

  @override
  String get firewallInvalidInterface => '無効なインターフェース名です。';

  @override
  String get firewallInvalidComment => 'コメントに \' や改行は使用できません。';

  @override
  String get firewallInvalidProtocol => 'サポートされていないプロトコルです。';

  @override
  String get firewallInterfaceIn => '受信インターフェース';

  @override
  String get firewallInterfaceOut => '送信インターフェース';

  @override
  String get firewallSourcePort => '送信元ポート';

  @override
  String get firewallMoreOptions => 'その他のオプション';

  @override
  String get firewallNoneInstalled =>
      'このサーバーには ufw も firewalld もインストールされていません。システムのパッケージマネージャーでいずれかをインストールしてください（例: `apt install ufw`、`dnf install firewalld`）。';

  @override
  String get firewallKeepAccess => '先にこのアプリのポートを開いたままにする';

  @override
  String firewallWillRefuseFmt(String access) {
    return '$access: このアプリからの新しい接続は拒否されます。使用中の接続は切断されるまで維持されます。';
  }

  @override
  String firewallMayRefuseFmt(String access) {
    return '$access: このアプリへの新しい接続は、送信元 IP アドレスや接続先のネットワークインターフェースによって拒否される場合があります。アプリでは事前に判別できません。';
  }

  @override
  String firewallRateLimitedFmt(String access) {
    return '$access: 接続にレート制限がかかります。30 秒以内に 6 回以上接続したアドレスは拒否され、このアプリはその頻度で再接続することがあります。';
  }

  @override
  String get firewallConflict =>
      'ufw と firewalld の両方が有効です。どちらもカーネルのルールを書き込み、最後に読み込まれた方が通過可否を決めます。';

  @override
  String get firewallDefaultZone => 'デフォルト zone';

  @override
  String get firewallZone => 'ゾーン';

  @override
  String get firewallTarget => 'ターゲット';

  @override
  String get firewallMasquerade => 'マスカレード';

  @override
  String get firewallServices => 'サービス';

  @override
  String get firewallPorts => 'ポート';

  @override
  String get firewallSources => '送信元';

  @override
  String get firewallInterfaces => 'インターフェース';

  @override
  String get firewallRichRules => 'リッチルール';

  @override
  String get firewallForwardPorts => 'ポート転送';

  @override
  String get firewallRuntimeOnly => 'runtime のみ';

  @override
  String get firewallPermanentOnly => 'permanent のみ';

  @override
  String get firewallThisConnection => 'この接続';

  @override
  String get firewallDefaultTag => 'デフォルト';

  @override
  String get firewallDrift =>
      '現在有効な設定が保存済みの設定と異なります。reload または再起動すると保存済みの設定に置き換わります。';

  @override
  String firewallDriftLockoutFmt(String access) {
    return 'reload または再起動後、$access は拒否されます。保存済みの設定では許可されていません。';
  }

  @override
  String get firewallSaveRuntime => 'permanent として保存';

  @override
  String get firewallReloadLoses => 'permanent として保存されていない変更は失われます。';

  @override
  String get firewallPanic => 'panic モードがオンです。すべてのパケットが破棄されます。';

  @override
  String get firewallPanicOff => 'panic モードをオフにする';

  @override
  String get firewallStoppedNote => 'firewalld は停止しています。変更は保存され、起動時に有効になります。';

  @override
  String get firewallInvalidSource =>
      '無効な送信元です。アドレス、192.168.1.0/24 のようなネットワーク、ipset:名前、または MAC アドレスを入力してください。';

  @override
  String get firewallInvalidRichRule =>
      'rich rule は \"rule\" で始まり、1 行で記述する必要があります。';

  @override
  String get firewallInvalidForwardPort =>
      'port=80:proto=tcp:toport=8080 の形式で、toport、toaddr、またはその両方を指定してください。';

  @override
  String get virtCreateVmidInvalid => 'VMID は 100 から 999999999 までです。';

  @override
  String get virtCreateNodeOffline => 'そのノードはオンラインではありません。';

  @override
  String get virtCreateMediaMissing => 'そのインストールメディアはこのホストにありません。';

  @override
  String get virtCreateNetworkMissing => '新しい仮想マシンはそのネットワークを使えません。';

  @override
  String get virtCreateNotOffered => 'このホストは新しい VM にそれを提供していません。';

  @override
  String get virtCreateSecureBootNeedsUefi => 'Secure Boot には UEFI が必要です。';

  @override
  String get virtGuestNotStopped => '先にシャットダウンしてください。';

  @override
  String get virtGuestIsTemplate => 'すでにテンプレートです。';

  @override
  String get virtCreateImageBigger =>
      'イメージがディスクより大きいです。ディスクを少なくとも同じ大きさにしてください。';

  @override
  String get virtBackupIssueStorage => 'そのストレージはこのノードでバックアップを保持しません。';

  @override
  String get virtBackupIssueOption => 'PVE が受け付けるモードや圧縮ではありません。';

  @override
  String get virtBackupIssueNodeOffline => 'ジョブのノードはオンラインではありません。';

  @override
  String get programWaiting => '操作待ち';

  @override
  String get programWaitingPermission => '承認待ち';

  @override
  String get programWaitingQuestion => '回答待ち';

  @override
  String get programWaitingAuth => 'サインイン待ち';

  @override
  String get programStatus => 'プログラムの状態';

  @override
  String get programIdle => '待機中';

  @override
  String get programThisShell => 'この shell';

  @override
  String get programProgress => '進行状況';

  @override
  String get programCommandRunning => 'コマンドを実行中';

  @override
  String get programCommandSucceeded => '最後のコマンドは成功しました';

  @override
  String programCommandFailed(int code) {
    return '最後のコマンドは終了コード $code で終了しました';
  }

  @override
  String get programStatusAlerts => 'プログラムが応答を求めているときに通知';

  @override
  String get programStatusAlertsTip =>
      '画面に表示されていない terminal について、プログラムが自身の状態として待機・完了・失敗を報告したとき（OSC 7501、OSC 9;4）、または30秒以上実行されたコマンドが終了したとき（OSC 133）に通知します。';

  @override
  String get termLineHeight => '行の高さ';

  @override
  String get termLineHeightTip =>
      '端末の1行が占める高さを、フォントサイズの倍率（1.0～2.0）で指定します。フォントサイズと同様に、表示できる行数に影響します。';

  @override
  String get termFontTip =>
      'フォントファイルを選択していない場合、端末はシステムの等幅フォントを使用し、不足する文字には CJK と emoji のグリフを含むフォントを使用します。';

  @override
  String get termPalette => 'パレット';

  @override
  String get termPaletteLight => 'ライトパレット';

  @override
  String get termPaletteDark => 'ダークパレット';

  @override
  String get termPaletteTip =>
      'Windows Terminal、iTerm2、または ServerBox JSON パレットをインポートできます。テーマパッケージ（.fsbt）は端末の配色を変更しません。';

  @override
  String get termPaletteApplyBoth => 'ライトとダークに適用';

  @override
  String termPaletteShowAll(int count) {
    return 'すべて表示（$count）';
  }

  @override
  String get termPaletteCollapse => '折りたたむ';

  @override
  String get termPaletteDragHere => 'ここにドラッグ';

  @override
  String get termPaletteFileTooLarge => 'パレットファイルが大きすぎます。';

  @override
  String termPaletteLimitReached(int max) {
    return 'インポート可能なパレット数の上限（$max 件）に達しました。既存のカスタムパレットを削除してください。';
  }

  @override
  String get termPaletteEmptyFile => 'パレットファイルが空です。';

  @override
  String get termPaletteBinaryUnsupported =>
      'UTF-8 テキストではありません。バイナリ形式の .itermcolors は非対応です。XML 形式の .itermcolors または JSON として書き出してください。';

  @override
  String get termPaletteUnsupportedFormat =>
      '有効な ServerBox 端末パレット、Windows Terminal スキーム、または iTerm2 カラーファイルではありません。';

  @override
  String termPaletteUnsupportedVersion(String version) {
    return '非対応のパレットバージョンです（$version）。';
  }

  @override
  String get termPaletteMissingLightDark =>
      'ServerBox パレットにはダークとライトの両方のカラーマップが必要です。';

  @override
  String get termPaletteNoWtSchemes =>
      'このファイルに有効な Windows Terminal スキームが見つかりません。';

  @override
  String termPaletteInvalidColor(String key) {
    return '色「$key」が不足しているか無効です。';
  }

  @override
  String termPaletteUnsupportedColorSpace(String space) {
    return '非対応の iTerm2 色空間「$space」です。sRGB と Calibrated のみ対応しています。';
  }

  @override
  String get termFollowAppBg => 'アプリテーマの背景色に合わせる';

  @override
  String get termFollowAppBgTip =>
      'ライト／ダークモードが一致しているとき、パレットの背景色ではなくアプリテーマの背景色を使用します。';

  @override
  String get netSpeed => '通信速度';

  @override
  String get inRange => '期間内';

  @override
  String threadsFmt(int count) {
    return '$count スレッド';
  }

  @override
  String get workspace => 'ワークスペース';

  @override
  String get workspaceTroubleshoot => 'トラブルシュート';

  @override
  String workspaceNotConnected(String server) {
    return '$server は未接続です';
  }

  @override
  String get workspaceConnectHint => 'このサーバーは起動時に自動接続しない設定です。';

  @override
  String workspaceAllTabs(int count) {
    return 'すべてのタブ（$count）';
  }

  @override
  String get workspaceAsleep => '未接続';

  @override
  String workspaceClosed(String what) {
    return '$what を閉じました';
  }

  @override
  String get workspaceClosePane => 'ペインを閉じる';

  @override
  String get workspaceClosePaneHint => '中のタブをすべて閉じます。元に戻せます';

  @override
  String get workspaceDropLeft => '左';

  @override
  String get workspaceDropRight => '右';

  @override
  String get workspaceDropTop => '上';

  @override
  String get workspaceDropBottom => '下';

  @override
  String get workspaceDropMerge => 'このペインに追加';

  @override
  String get workspaceEmpty => '空のワークスペース';

  @override
  String get workspaceEmptyTemplate => '空のワークスペースには保存するレイアウトがありません';

  @override
  String workspaceFromTemplate(String template, String server) {
    return 'テンプレート「$template」から $server の新しいワークスペースを作成しました';
  }

  @override
  String get workspaceHidden => '非表示';

  @override
  String get workspaceMaximize => '最大化';

  @override
  String workspaceMaximized(int pane, int hidden) {
    return 'ペイン $pane を最大化、$hidden 個を非表示';
  }

  @override
  String workspaceMaximizeHint(String keys) {
    return '$keys、またはタブバーをダブルクリック';
  }

  @override
  String get workspaceNewEmpty => '新しい空のワークスペース';

  @override
  String get workspaceNewPane => '新しいペイン';

  @override
  String get workspaceNewTab => '新しいタブ';

  @override
  String get workspaceNewTabFocused => '新しいタブ · フォーカス中のペインに';

  @override
  String get workspaceNoMatch => '一致する項目はありません';

  @override
  String get workspaceNothingToReopen => '再度開くタブはありません';

  @override
  String workspacePane(int index) {
    return 'ペイン $index';
  }

  @override
  String get workspacePaneActions => 'ペインの操作';

  @override
  String workspacePaneCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 個のペイン',
    );
    return '$_temp0';
  }

  @override
  String get workspacePanes => 'ペイン一覧';

  @override
  String workspacePanesHead(String workspace) {
    return '$workspace · 2 つのペインを表示中。タップしたペインにフォーカスします';
  }

  @override
  String workspacePaneTabs(int index) {
    return 'ペイン $index のタブ';
  }

  @override
  String workspacePickView(String server) {
    return '新しいタブ · $server · ビューを選択';
  }

  @override
  String get workspaceQuickOpen => 'クイックオープン';

  @override
  String get workspaceQuickOpenHead => 'クイックオープン · Enter で先頭を開く';

  @override
  String get workspaceQuickOpenHint => 'サーバー、ビュー、タブ、ワークスペース（例: db docker）';

  @override
  String get workspaceRestore => '元に戻す';

  @override
  String get workspaceSaveTemplate => 'レイアウトをテンプレートとして保存';

  @override
  String get workspaceSeamTip => 'ドラッグでサイズ変更、ダブルクリックで均等に';

  @override
  String get workspaceSplitDown => '下に分割';

  @override
  String get workspaceSplitRight => '右に分割';

  @override
  String get workspaceSwitchTo => '切り替え';

  @override
  String get workspaceSwitchWorkspace => 'ワークスペースを切り替え';

  @override
  String workspaceSyncBar(int count) {
    return '入力の同期: 入力内容はこのワークスペースの $count 個のターミナルに送信されます';
  }

  @override
  String get workspaceSyncOff => '入力の同期を停止';

  @override
  String get workspaceSyncOn => 'すべてのターミナルに入力を同期';

  @override
  String get workspaceSyncOnToast =>
      '入力の同期をオンにしました: どのターミナルで入力しても、このワークスペースのすべてのターミナルに送信されます';

  @override
  String get workspaceSyncOffToast => '入力の同期をオフにしました';

  @override
  String workspaceTemplateOf(String workspace) {
    return '$workspace のレイアウト';
  }

  @override
  String workspaceTemplateSaved(String name) {
    return 'テンプレート「$name」を保存しました';
  }

  @override
  String get workspaceTemplatesHead =>
      'レイアウトテンプレート · フォーカス中のペインのサーバーで新しいワークスペースを作成';

  @override
  String get workspaceMoveTo => 'ワークスペースに移動';

  @override
  String workspaceMoved(String server, String workspace) {
    return 'ターミナル $server を「$workspace」に移動しました（接続は維持）';
  }

  @override
  String get workspaceNew => '新しいワークスペース';

  @override
  String get workspaceIntoFocused => 'フォーカス中のペインに';

  @override
  String get keybindings => 'キーボードショートカット';

  @override
  String get kbSearchHint => 'コマンド、キー、適用範囲を検索';

  @override
  String get kbOnlyModified => '変更済みのみ';

  @override
  String get kbResetAll => 'すべてデフォルトに戻す';

  @override
  String get kbResetAllAsk => 'このプラットフォームのショートカットをすべてデフォルトに戻しますか？';

  @override
  String get kbResetDone => 'デフォルトのショートカットに戻しました';

  @override
  String get kbResetOne => 'デフォルトに戻す';

  @override
  String get kbUnassigned => '未割り当て';

  @override
  String get kbFixed => '固定';

  @override
  String get kbModified => '変更済み';

  @override
  String get kbDefault => 'デフォルト';

  @override
  String get kbFixedHint => 'これらのキーは変更できません';

  @override
  String get kbNote =>
      'ワークスペース内のターミナルでは、ワークスペースとグローバルの組み合わせはアプリが処理します。ここにあるその他の組み合わせは shell に届きます。適用範囲が異なるコマンドは同じ組み合わせを共有できます。';

  @override
  String kbCurrent(String keys, String scope) {
    return '現在: $keys · 適用範囲: $scope';
  }

  @override
  String get kbPress => 'キーの組み合わせを押してください';

  @override
  String get kbRecordHint =>
      'Enter で確定、Esc でキャンセル。フォーカスが外れたら、上の枠をタップしてもう一度押してください。';

  @override
  String kbConflict(String name, String scope) {
    return '「$name」（$scope）と競合しています';
  }

  @override
  String get kbConflictNote => '確定すると、競合するコマンドからこの組み合わせが削除されます。';

  @override
  String get kbRemove => 'ショートカットを削除';

  @override
  String kbChanged(String name, String keys) {
    return '「$name」を $keys に変更しました';
  }

  @override
  String get kbScopeGlobal => 'グローバル';

  @override
  String get kbScopeSettings => '設定ページ';

  @override
  String get kbScopeServerTab => 'サーバータブ';

  @override
  String get kbWsSplitRight => 'ワークスペース: 右に分割';

  @override
  String get kbWsSplitDown => 'ワークスペース: 下に分割';

  @override
  String get kbWsFocusLeft => 'ワークスペース: 左のペインにフォーカス';

  @override
  String get kbWsFocusRight => 'ワークスペース: 右のペインにフォーカス';

  @override
  String get kbWsFocusUp => 'ワークスペース: 上のペインにフォーカス';

  @override
  String get kbWsFocusDown => 'ワークスペース: 下のペインにフォーカス';

  @override
  String get kbWsNewTab => 'ワークスペース: 新しいタブ';

  @override
  String get kbWsCloseTab => 'ワークスペース: タブを閉じる';

  @override
  String get kbWsNextTab => 'ワークスペース: 次のタブ';

  @override
  String get kbWsPrevTab => 'ワークスペース: 前のタブ';

  @override
  String get kbWsTabs => 'ワークスペース: フォーカス中のペインのタブ一覧';

  @override
  String get kbWsReopenTab => 'ワークスペース: 閉じたタブを再度開く';

  @override
  String get kbWsMaximize => 'ワークスペース: ペインを最大化 / 元に戻す';

  @override
  String get kbWsSync => 'ワークスペース: すべてのターミナルに入力を同期';

  @override
  String get kbWsQuickOpen => 'ワークスペース: クイックオープン';

  @override
  String get kbWsSwitcher => 'ワークスペース: ワークスペースを切り替え';

  @override
  String get kbHomeTab => 'ホーム: タブ 1–9 に移動';

  @override
  String get kbAppSettings => '設定を開く';

  @override
  String get kbSettingsSearch => '設定: 検索';

  @override
  String get kbServerPrev => 'サーバー: 前のサーバー';

  @override
  String get kbServerNext => 'サーバー: 次のサーバー';

  @override
  String get kbServerList => 'サーバー: サーバー一覧';

  @override
  String get kbServerClose => 'サーバー: 詳細を閉じる';

  @override
  String get storageTitle => 'ストレージ';

  @override
  String get storageLinuxOnly => 'ストレージ管理は現在 Linux サーバーのみ対応しています。';

  @override
  String get storageDisks => 'ディスク';

  @override
  String get storageRaid => 'RAID アレイ';

  @override
  String get storagePools => 'ZFS プール';

  @override
  String get storageNoFilesystem => 'ファイルシステムなし';

  @override
  String storageUsage(Object total, Object used) {
    return '$total 中 $used 使用';
  }

  @override
  String storageFree(Object size) {
    return '$size 空き';
  }

  @override
  String get storageBusyMounted => '使用中';

  @override
  String get storageBusySwap => 'スワップ';

  @override
  String get storageBusyRaid => 'RAID アレイ内';

  @override
  String get storageBusyPool => 'プール内';

  @override
  String get storageBusyVolume => 'ボリュームを保持';

  @override
  String get storageBusyReadOnly => '読み取り専用';

  @override
  String get storageBusySystem => 'システムパーティション';

  @override
  String get storageSystemMount => 'システムが使用しているマウントポイントです。マウントは維持されます。';

  @override
  String get storageNotMounted => 'ここには何もマウントされていません。';

  @override
  String get storageMount => 'マウント';

  @override
  String get storageUnmount => 'マウント解除';

  @override
  String get storageFormat => 'フォーマット';

  @override
  String get storageInitialize => '初期化';

  @override
  String get storageSmartTest => 'SMART テスト';

  @override
  String get storageFilesystem => 'ファイルシステム';

  @override
  String get storageLabel => 'ラベル';

  @override
  String get storageMountpoint => 'マウントポイント';

  @override
  String get storageMountPersist => '起動時に毎回マウント（/etc/fstab）';

  @override
  String get storageMountOwn => 'ServerBox にここへの書き込みを許可（バックアップ用）';

  @override
  String get storageName => '名前';

  @override
  String get storageLevel => 'レベル';

  @override
  String get storageLayout => 'レイアウト';

  @override
  String storagePickDevices(Object count) {
    return 'デバイスを $count 台以上選択してください。中のデータは失われます。';
  }

  @override
  String get storageCreateRaid => 'RAID アレイを作成';

  @override
  String storageCreateRaidBody(Object devices, Object level, Object name) {
    return '$devices から /dev/$name（RAID $level）を作成します。デバイス上のデータはすべて失われます。';
  }

  @override
  String get storageCreatePool => 'プールを作成';

  @override
  String storageCreatePoolBody(Object devices, Object layout, Object name) {
    return '$devices からプール $name（$layout）を作成します。デバイス上のデータはすべて失われます。';
  }

  @override
  String storageFormatBody(Object device) {
    return '$device に新しいファイルシステムを作成します。データはすべて失われます。';
  }

  @override
  String storageInitializeBody(Object device) {
    return '$device を消去し、ディスク全体を使うパーティションを 1 つ作成します。データはすべて失われます。';
  }

  @override
  String storageMountBody(Object device, Object mountpoint) {
    return '$device を $mountpoint にマウントします。';
  }

  @override
  String storageUnmountBody(Object mountpoint) {
    return '$mountpoint をマウント解除し、起動時のマウントを停止します。';
  }

  @override
  String storageSmartTestBody(Object device) {
    return '$device の短いセルフテストを開始します。数分かかり、進行状況と結果がここに表示されます。';
  }

  @override
  String get storageAddMember => 'ディスクを追加';

  @override
  String storageAddMemberBody(Object array, Object device) {
    return '$device を /dev/$array に追加します。故障したメンバーと交換するか、スペアとして待機します。データは失われます。';
  }

  @override
  String get storageRemoveMember => '取り外す';

  @override
  String storageRemoveMemberBody(Object array, Object device) {
    return '$device を故障扱いにして /dev/$array から取り外します。アレイはそのまま動作します。稼働中のメンバーだった場合は縮退状態になります。';
  }

  @override
  String get storageDeleteRaid => 'RAID アレイを削除';

  @override
  String storageDeleteRaidBody(Object array) {
    return '/dev/$array を停止し、メンバーの RAID シグネチャを消去します。データは失われます。';
  }

  @override
  String get storageDestroyPool => 'プールを破棄';

  @override
  String storageDestroyPoolBody(Object name) {
    return 'プール $name とその中のすべてを破棄します。';
  }

  @override
  String get storageScrub => 'スクラブ';

  @override
  String storageScrubBody(Object name) {
    return 'プール $name 全体を読み取り、可能な範囲で修復します。バックグラウンドで実行されます。';
  }

  @override
  String get storageState => '状態';

  @override
  String get storageHealthy => '正常';

  @override
  String get storageDegraded => '縮退';

  @override
  String storageSync(Object action) {
    return '同期（$action）';
  }

  @override
  String get storageFaulty => '故障';

  @override
  String get storageSpare => 'スペア';

  @override
  String get storageActive => '稼働中';

  @override
  String get storageScan => '最終スキャン';

  @override
  String storageErrors(Object count) {
    return '$count 件のエラー';
  }

  @override
  String get storageNoDisks => 'ディスクなし';

  @override
  String get storageNoArrays => 'アレイなし';

  @override
  String get storageNoPools => 'プールなし';

  @override
  String get storageNoMdadm => 'mdadm がインストールされていません。ここではアレイを作成・変更できません。';

  @override
  String get storageNoZfs => 'ZFS（zfsutils）がインストールされていません。';

  @override
  String storageTypeToConfirm(Object word) {
    return '確認するには $word と入力';
  }

  @override
  String get storageConfirmationMismatch => '確認テキストが一致しません。';

  @override
  String storageInUse(Object device) {
    return '$device は使用中です。';
  }

  @override
  String get storageHealthRead => 'ディスクの状態を読み取る';

  @override
  String get storageHealthWearing => '消耗中';

  @override
  String get storageHealthFailing => '故障中';

  @override
  String get storageHealthAsleep => 'スリープ中';

  @override
  String get storageHealthUnsupported => 'SMART 非対応';

  @override
  String storageTemperature(Object value) {
    return '$value °C';
  }

  @override
  String storagePowerOn(Object hours) {
    return '$hours 時間稼働';
  }

  @override
  String storageBadSectors(Object count) {
    return '$count 個の不良セクター';
  }

  @override
  String storageTesting(Object percent) {
    return 'セルフテスト：残り $percent%';
  }

  @override
  String get storageGrowPartition => 'パーティションを拡張';

  @override
  String storageGrowPartitionBody(Object device) {
    return '$device を後方の空き領域まで拡張します。その後、ファイルシステムを拡張してください。';
  }

  @override
  String get storageEncrypt => '暗号化（LUKS）';

  @override
  String get storagePassphrase => 'パスフレーズ';

  @override
  String get storagePassphraseAgain => 'もう一度入力';

  @override
  String get storagePassphraseHint => '8 文字以上。失うとデータを読み取れません。安全に保管してください。';

  @override
  String get storageInvalidPassphrase => 'パスフレーズは 1 行で 8～512 文字にしてください。';

  @override
  String get storagePassphrasesDiffer => 'パスフレーズが一致しません。';

  @override
  String get storageEncrypted => '暗号化済み';

  @override
  String get storageLocked => 'ロック中';

  @override
  String get storageUnlock => 'ロック解除';

  @override
  String storageUnlockBody(Object device) {
    return 'パスフレーズを使って $device を開きます。';
  }

  @override
  String get storageLock => 'ロック';

  @override
  String storageLockBody(Object device) {
    return '$device を閉じます。ファイルシステムをアンマウントしてください。';
  }

  @override
  String get storageReplace => '置換';

  @override
  String storageReplaceBody(Object name, Object old, Object replacement) {
    return 'プール $name の $old を $replacement に置き換えます。プールはデータをコピーし、$replacement の内容は失われます。';
  }

  @override
  String get storageAttach => 'ミラー';

  @override
  String storageAttachBody(Object existing, Object replacement) {
    return '$existing を $replacement にミラーします。$replacement の内容は失われます。';
  }

  @override
  String get storageAddSpare => 'スペアを追加';

  @override
  String storageAddSpareBody(Object devices, Object name) {
    return '$devices をプール $name にスペアとして追加します。内容は失われます。';
  }

  @override
  String get storageRemoveDevice => '削除';

  @override
  String storageRemoveDeviceBody(Object device, Object name) {
    return '$device をプール $name から取り外します。';
  }

  @override
  String get storageOnline => 'オンラインにする';

  @override
  String storageOnlineBody(Object device, Object name) {
    return '$device をプール $name に戻し、ディスク全体まで拡張します。';
  }

  @override
  String get storageDetails => '詳細';

  @override
  String get storageAttributes => '属性';

  @override
  String get storageAttrValue => '値';

  @override
  String get storageAttrWorst => '最悪値';

  @override
  String get storageAttrThresh => 'しきい値';

  @override
  String get storageSelfTests => 'セルフテスト';

  @override
  String get storageTestShort => '短時間';

  @override
  String get storageTestLong => '長時間';

  @override
  String get storageTestPassed => '合格';

  @override
  String get storageTestFailed => '失敗';

  @override
  String get storageTestAborted => '中止';

  @override
  String storageAtHours(Object hours) {
    return '$hours 時間時点';
  }

  @override
  String get storageNothingToShow => '表示する項目はありません';

  @override
  String get storageLongTest => '長時間テスト';

  @override
  String storageSmartLongTestBody(Object device) {
    return '$device の長時間セルフテストを開始します。ディスク全体を読み取るため、大容量では数時間かかります。';
  }

  @override
  String get storageMountedInside => '先にファイルシステムをアンマウントしてください。';

  @override
  String get storageNotRemovable => 'ここで取り外せるのはスペアまたはキャッシュデバイスのみです。';

  @override
  String get storageNotGrowable => 'このデバイスはここでは拡張できません。';

  @override
  String get storageOverlapping => '重複しないデバイスを選択してください。';

  @override
  String get storageInvalidDevice => 'デバイスが無効か、利用できなくなりました。';

  @override
  String get storageInvalidMountpoint => 'マウントポイントが無効です。';

  @override
  String get storageInvalidName => '名前が無効です。';

  @override
  String get storageInvalidFilesystem => 'このファイルシステムはサポートされていません。';

  @override
  String get storageInvalidLabel => 'ラベルが無効です。';

  @override
  String get storageInvalidLevel => 'RAID レベルまたはプール構成が無効です。';

  @override
  String get storageTooFewDevices => '有効なデバイスが十分に選択されていません。';

  @override
  String get storageKeyRequired => 'パスフレーズが必要です。';

  @override
  String get storageExpand => '拡張';

  @override
  String storageExpandBody(Object device) {
    return '$device 上のファイルシステムをデバイス全体まで拡張します。マウントしたまま実行します。';
  }

  @override
  String get storageGrowRaid => '拡張';

  @override
  String storageGrowRaidBody(Object array, Object device) {
    return '$device を /dev/$array の追加の稼働メンバーとして追加します。RAID 1 はミラーが 1 つ増え、RAID 5 と 6 は再構築の完了後に容量が増えます。再構築には数時間かかる場合があります。その後、ファイルシステムを拡張してください。$device のデータは失われます。';
  }

  @override
  String get storageAddToPool => 'ディスクを追加';

  @override
  String storageAddToPoolBody(Object devices, Object layout, Object name) {
    return '容量を増やすため、$devices をレイアウト $layout でプール $name に追加します。追加したディスクは取り外せず、中のデータは失われます。';
  }

  @override
  String get sharingTitle => '共有';

  @override
  String get sharingSmb => 'SMB';

  @override
  String get sharingNfs => 'NFS';

  @override
  String get sharingService => 'サービス';

  @override
  String get sharingRunning => '実行中';

  @override
  String get sharingStopped => '停止';

  @override
  String get sharingNfsServer => 'NFS サーバー';

  @override
  String get sharingNoSamba =>
      'Samba がインストールされていません。Windows、macOS、Linux から SMB 共有を開けます。';

  @override
  String get sharingNoNfs =>
      'NFS サーバーがインストールされていません。Linux と macOS では NFS エクスポートをマウントできます。';

  @override
  String get sharingInstallSamba => 'Samba をインストール';

  @override
  String get sharingInstallSambaBody => 'マシンのパッケージマネージャーを使って Samba をインストールします。';

  @override
  String get sharingInstallNfs => 'NFS サーバーをインストール';

  @override
  String get sharingInstallNfsBody => 'マシンのパッケージマネージャーを使って NFS サーバーをインストールします。';

  @override
  String get sharingAddShare => '共有を追加';

  @override
  String get sharingAddExport => 'エクスポートを追加';

  @override
  String get sharingEdit => '編集';

  @override
  String get sharingRemove => '削除';

  @override
  String get sharingSave => '保存';

  @override
  String sharingSaveSmbBody(Object name, Object path) {
    return '$path を SMB で $name として共有し、Samba を再読み込みします。';
  }

  @override
  String sharingSaveNfsBody(Object path) {
    return '$path を NFS でエクスポートし、エクスポート設定を再読み込みします。';
  }

  @override
  String sharingRemoveSmbBody(Object name) {
    return '$name の共有を停止します。フォルダーとそのファイルは残ります。';
  }

  @override
  String sharingRemoveNfsBody(Object path) {
    return '$path のエクスポートを停止します。フォルダーとそのファイルは残ります。';
  }

  @override
  String get sharingElsewhere => 'ServerBox 以外で設定';

  @override
  String get sharingNoShares => 'SMB 共有はありません';

  @override
  String get sharingNoExports => 'NFS エクスポートはありません';

  @override
  String get sharingReadOnly => '読み取り専用';

  @override
  String get sharingReadWrite => '読み取りと書き込み';

  @override
  String get sharingGuest => 'ゲスト';

  @override
  String get sharingGuestLabel => 'ネットワーク上の誰でもアカウントなしでアクセスできるようにする';

  @override
  String get sharingUsersHint =>
      'アクセスを許可するアカウント（未選択の場合：SMB パスワードを設定済みの全アカウント）：';

  @override
  String get sharingFolder => 'フォルダー';

  @override
  String get sharingFolderHint => 'サーバー上のフォルダー（ストレージにマウントしたディスクなど）。';

  @override
  String get sharingComment => '説明';

  @override
  String get sharingPasswords => 'SMB パスワード';

  @override
  String get sharingPasswordsBody =>
      'Samba は独自のパスワードを管理します。接続するアカウントごとに設定してください。';

  @override
  String get sharingSetPassword => 'パスワードを設定';

  @override
  String get sharingNewPassword => '新しい SMB パスワード';

  @override
  String get sharingNewPasswordAgain => 'もう一度入力';

  @override
  String get sharingPasswordsDiffer => '2 つのパスワードが一致しません。';

  @override
  String get sharingClientsHint =>
      'マウントできるクライアント：* は全員、ほかにホスト名、アドレス、192.168.1.0/24 のようなネットワーク。';

  @override
  String get sharingClient => 'クライアント';

  @override
  String get sharingAddClient => 'クライアントを追加';

  @override
  String get sharingSquashRoot => 'root を nobody にする';

  @override
  String get sharingSquashAll => '全員を nobody にする';

  @override
  String get sharingSquashNone => 'root を root のままにする';

  @override
  String sharingNotAFolder(Object path) {
    return '$path はサーバー上のフォルダーではありません。';
  }

  @override
  String sharingRefused(Object detail) {
    return '設定が拒否され、以前の設定に戻されました：$detail';
  }

  @override
  String get sharingDuplicate => '別の共有がこの名前またはフォルダーをすでに使用しています。';

  @override
  String get sharingInvalidName => '名前には英字、数字、_ . - を使用できます（最大 32 文字）。';

  @override
  String get sharingInvalidPath =>
      'フォルダーには、引用符、バックスラッシュ、.. を含まない絶対パスを指定してください。';

  @override
  String get sharingInvalidClient => 'クライアントには *、ホスト名、アドレス、またはネットワークを指定できます。';

  @override
  String get sharingInvalidPassword => 'このパスワードは使用できません。';

  @override
  String get sharingTimeMachineOption => 'Time Machine バックアップ（Mac）';

  @override
  String get sharingRecycleOption => '削除したファイルを .recycle に保持';

  @override
  String get sharingTimeMachine => 'Time Machine';

  @override
  String get sharingRecycle => 'ごみ箱';

  @override
  String get sharingConnectedNow => '現在の接続';

  @override
  String get sharingNobodyConnected => '接続はありません';

  @override
  String get sharingShowConnections => '接続を表示';

  @override
  String get sharingShowConnectionsBody => 'root として接続状況を読み取ります。';

  @override
  String get sharingConnectionsLinuxOnly => '共有管理は現在 Linux サーバーのみ対応しています。';

  @override
  String get agentThisDevice => 'このデバイス';

  @override
  String get agentSource => 'ソース';

  @override
  String agentDeleteRemoteTip(String server) {
    return 'タスクは $server 上で削除されます。';
  }

  @override
  String get agentPlan => '計画';

  @override
  String get agentRemoteGone => 'このタスクはサーバー上にありません。';

  @override
  String agentRemoteReplyHint(String server) {
    return '$server 上のタスクに返信';
  }

  @override
  String agentRemoteStatus(String server, String status) {
    String _temp0 = intl.Intl.selectLogic(status, {
      'queued': '待機中',
      'running': '実行中',
      'waiting': '応答待ち',
      'done': '完了',
      'failed': '失敗',
      'cancelled': '停止',
      'other': '',
    });
    return '$server · $_temp0';
  }

  @override
  String agentRemoteAlways(String rule) {
    return '$rule を常に許可';
  }

  @override
  String agentRemoteTypeToRun(String name) {
    return '実行するには $name と入力';
  }

  @override
  String get agentRemoteRunAnyway => 'それでも実行';

  @override
  String agentRemoteSudoFor(String user) {
    return '$user のパスワード';
  }

  @override
  String get agentRemoteSudoWrong => 'パスワードが違います';

  @override
  String get agentRemoteSudoRemember => '15 分間記憶する';

  @override
  String agentNewOn(String place) {
    return '$placeで新しい会話を開始';
  }

  @override
  String agentRemoteNewHint(String server) {
    return '$server の agent に質問するか、タスクを依頼してください。';
  }

  @override
  String get agentModeBypassWarn => 'すべて許可：削除、再起動、設定変更は確認なしで実行されます。';

  @override
  String get webApps => 'Web アプリ';

  @override
  String get webAppUnhealthy => '異常';

  @override
  String get webAppDown => 'ダウン';

  @override
  String get webAppInstalling => 'インストール中';

  @override
  String get webAppsEmpty =>
      'Web アプリはまだありません。Monitor パネルの App Store からデプロイしてください。';

  @override
  String get deskAppOpensInPanel => 'パネルで開きます';

  @override
  String get webAppVersion => 'バージョン';

  @override
  String get webAppHomepage => 'ホームページ';

  @override
  String webAppUpdate(String version) {
    return 'バージョン $version があります。Monitor パネルで更新してください。';
  }

  @override
  String noticeStackDown(String app) {
    return '$appは停止しています';
  }

  @override
  String noticeStackDownBody(String services) {
    return '停止中のサービス: $services。';
  }

  @override
  String get noticeStackDownBodyEmpty => '実行中のコンテナがありません。';

  @override
  String noticeStackUnhealthy(String app) {
    return '$appの状態に問題があります';
  }

  @override
  String noticeStackUnhealthyBody(String services) {
    return 'ヘルスチェックに失敗したサービス: $services。';
  }

  @override
  String noticeStackBack(String app) {
    return '$appは再び実行中です';
  }

  @override
  String get noticeStackBackBody => 'すべてのコンテナが稼働しています。';

  @override
  String noticeStackUpdate(String app) {
    return '$appの更新があります';
  }

  @override
  String noticeStackUpdateBody(String project, String version, String current) {
    return '$project $versionをインストールできます（現在: $current）。';
  }

  @override
  String noticeStorageArrayDegraded(String array) {
    return '/dev/$array は縮退しています';
  }

  @override
  String get noticeStorageArrayDegradedBody =>
      'メンバーが故障または欠落しており、アレイは冗長性のない状態で動作しています。';

  @override
  String noticeStorageArrayBack(String array) {
    return '/dev/$array は正常に戻りました';
  }

  @override
  String get noticeStorageArrayBackBody => 'すべてのメンバーが動作しています。';

  @override
  String noticeStoragePoolUnhealthy(String pool, String health) {
    return 'プール $pool の状態：$health';
  }

  @override
  String get noticeStoragePoolUnhealthyBody => 'ストレージを開いて、該当するデバイスを確認してください。';

  @override
  String noticeStoragePoolBack(String pool) {
    return 'プール $pool はオンラインに戻りました';
  }

  @override
  String get noticeStoragePoolBackBody => 'すべてのデバイスが動作しています。';

  @override
  String noticeStorageDiskFailing(String device) {
    return '$device が故障しかけています';
  }

  @override
  String get noticeStorageDiskFailingBody =>
      'SMART チェックまたはセルフテストに失敗しました。データを別の場所にコピーしてディスクを交換してください。';

  @override
  String noticeStorageDiskSectors(String device, int count) {
    return '$device に不良セクターが $count 個あります';
  }

  @override
  String noticeStorageDiskSectorsBody(int was) {
    return '以前は $was 個でした。不良セクターが増えているディスクは、まもなく故障することがあります。';
  }

  @override
  String noticeStorageMaintenanceFailed(String task) {
    return 'ストレージのメンテナンスを実行できませんでした：$task';
  }

  @override
  String get storageTaskScrub => 'プールをスクラブしてアレイを確認';

  @override
  String get storageTaskSmartShort => '短い SMART テスト';

  @override
  String get storageTaskSmartLong => '長い SMART テスト';

  @override
  String get storageNeedsSudo =>
      'sudo がパスワードを要求しました。Monitor を root として実行するか、上記のコマンドを許可してください。';

  @override
  String get monitorTab => 'Monitor';

  @override
  String get monitorOverview => '概要';

  @override
  String get monitorNotices => '通知';

  @override
  String get monitorAudit => '監査ログ';

  @override
  String get monitorLive => 'セッションとデバイス';

  @override
  String get monitorNoAgents => 'Monitor 経由で接続しているサーバーはまだありません。';

  @override
  String get monitorNotOffered =>
      'このバージョンのMonitorには、この機能がありません。Monitorを更新してください。';

  @override
  String get monitorAlertsNotOffered => 'このバージョンのMonitorはアラートを報告しません。';

  @override
  String get monitorAlertsNone => '発火中のルールはありません。';

  @override
  String monitorFiringFor(String duration) {
    return '$duration 継続中';
  }

  @override
  String monitorAgentUpdate(String version) {
    return '$version を利用可能';
  }

  @override
  String monitorUnread(int count) {
    return '未読 $count 件';
  }

  @override
  String monitorAppsUnwell(int count) {
    return '問題のあるアプリ：$count';
  }

  @override
  String monitorAppsUpdates(int count) {
    return 'アプリの更新：$count';
  }

  @override
  String get monitorUpdatesOnly => '更新のみ';

  @override
  String get monitorNoUpdates => '更新のあるアプリはありません。';

  @override
  String get monitorNoticesEmpty => '通知はありません。';

  @override
  String get monitorMarkAllRead => 'すべて既読にする';

  @override
  String get monitorAuditExec => 'コマンド';

  @override
  String get monitorAuditMachine => 'マシン管理';

  @override
  String get monitorAuditListen => '待ち受けポート';

  @override
  String get monitorAuditTicket => '接続チケット';

  @override
  String get monitorAuditPush => '通知チャネル';

  @override
  String get monitorAuditAdmin => 'アカウント';

  @override
  String get monitorAuditDenied => '拒否';

  @override
  String get monitorLoadMore => 'さらに読み込む';

  @override
  String get monitorLiveSessions => 'ターミナルセッション';

  @override
  String get monitorLiveConnections => '接続';

  @override
  String get monitorLiveWatchTokens => 'ウォッチとウィジェットのトークン';

  @override
  String get monitorLiveDevices => 'サインインしたデバイス';

  @override
  String get monitorLiveDevicesTip =>
      'デバイスを削除すると、次回のサインインはアカウント全体の失敗回数制限の対象になります。サインアウトはされません。パスワードを保存しているデバイスは再びサインインします。デバイスを締め出すにはパスワードを変更してください。';

  @override
  String get monitorLiveAttached => '接続中';

  @override
  String get monitorLiveDetached => '切断中';

  @override
  String get monitorLiveEnd => '終了';

  @override
  String get monitorLiveRevoke => '取り消す';

  @override
  String get monitorLiveForget => '削除';

  @override
  String monitorLiveEndSessionConfirm(String name) {
    return 'ターミナルセッション「$name」を終了しますか？中で動いているものは停止します。';
  }

  @override
  String monitorLiveEndConnectionConfirm(String name) {
    return '$name への接続を終了しますか？';
  }

  @override
  String monitorLiveRevokeConfirm(String name) {
    return '$name のトークンを取り消しますか？再設定するまで更新されなくなります。';
  }

  @override
  String monitorLiveForgetConfirm(String name) {
    return '$name を削除しますか？';
  }

  @override
  String monitorLiveExpires(String time) {
    return '$time に期限切れ';
  }

  @override
  String get monitorLiveStream => '中継接続';

  @override
  String get monitorLiveAccepted => '転送された接続';

  @override
  String get monitorLiveConsole => 'コンソール';

  @override
  String monitorAgentsCount(int count) {
    return 'Monitor $count 台';
  }

  @override
  String get monitorStatOnline => 'オンライン';

  @override
  String get monitorStatFiring => '発火中のアラート';

  @override
  String get monitorStatUnread => '未読';

  @override
  String get monitorStatUpdates => 'アプリの更新';

  @override
  String get monitorAuditEmpty => '一致する記録はありません。';

  @override
  String get monitorLiveNoSessions => '開いているターミナルセッションはありません。';

  @override
  String get monitorLiveNoConnections => '転送・中継中の接続はありません。';

  @override
  String get monitorLiveNoTokens => 'ペアリングされたウォッチやウィジェットはありません。';

  @override
  String get monitorLiveNoDevices => 'サインインしたデバイスはありません。';

  @override
  String get monitorUpdateAgent => 'Monitorを更新';

  @override
  String get monitorAgentTooOldTip => '更新手順は Monitor タブにあります。';

  @override
  String get monitorAgentTooOldBody =>
      'このMonitorは単一パスワード化以前のもので、このアプリからサインインできません。更新後のパスワードは、最も古い管理者アカウントのものになります。';

  @override
  String monitorAgentOutdatedBody(String latest, String running) {
    return '$latest が公開されています。このMonitorは $running です。';
  }

  @override
  String get monitorUpdateRunHint => 'サーバー上で、Monitorをインストールしたアカウントで実行します：';

  @override
  String get monitorUpdateSshHint =>
      'ターミナルで実行します。システム全体にインストールしたMonitorを SSH のターミナルで更新する場合、sudo がそこでパスワードを求めます。';

  @override
  String get monitorUpdateNoSsh =>
      'このサーバーではアプリからターミナルを開けません。サーバー上でご自身で実行してください。';

  @override
  String get monitorUpdateDocker => 'Docker の場合は、新しいイメージを取得してコンテナを作り直してください。';

  @override
  String get monitorUpdateAfter => '再起動したら Monitor タブを更新してください。';

  @override
  String get monitorUpdateInTerminal => 'ターミナルで実行';

  @override
  String get monitorHowToUpdate => '更新方法';

  @override
  String get monitorUpdateNix =>
      'NixOS モジュールでインストールされています。システム構成で更新して rebuild してください。';

  @override
  String get noticeAgentUpdate => 'Monitorの更新があります';

  @override
  String get monitorUpdateLegacyUser => 'アカウント名';

  @override
  String get monitorUpdateLegacyHint =>
      'このMonitorはまだアカウント名とパスワードでサインインします。以前このアプリで使っていた名前（多くは admin）と保存済みのパスワードを使います。';

  @override
  String get monitorUpdateNow => '今すぐ更新';

  @override
  String get monitorUpdating => '更新中…';

  @override
  String get monitorUpdateRestarting => 'Monitorを再起動しています。数秒で接続が戻ります…';

  @override
  String monitorUpdateDone(String version) {
    return '更新しました。Monitorは $version で動作しています。';
  }

  @override
  String get monitorUpdateFailed => '更新に失敗しました。出力は上にあります。';

  @override
  String get monitorUpdateAgentHint =>
      'Monitorはインストーラーを自分とは別に実行するため、再起動で更新が止まることはありません。その間Monitorへの接続は数秒切れますが、このウィンドウは再起動をまたいで進行を追います。';

  @override
  String get monitorUpdateSudoPassword => 'sudo パスワード';

  @override
  String get monitorUpdateSudoHint =>
      'ここではインストーラーに root が必要です（OpenRC サービス）。パスワードは一度だけ使い、保存しません。';

  @override
  String get monitorUpdateSudoRefused => 'sudo がこのパスワードを受け付けませんでした。';

  @override
  String get monitorUpdateNoAnswer => 'Monitorが戻りません。サーバーで確認してください。';

  @override
  String get keyArrowDown => '下矢印';

  @override
  String get keyArrowLeft => '左矢印';

  @override
  String get keyArrowRight => '右矢印';

  @override
  String get keyArrowUp => '上矢印';

  @override
  String get keyControl => 'Ctrl キー';

  @override
  String get keyEscape => 'Esc キー';

  @override
  String get keyPageDown => 'ページダウン';

  @override
  String get keyPageUp => 'ページアップ';

  @override
  String get termTextView => 'テキストで表示';

  @override
  String termTextLetGo(int count) {
    return '保持されなくなった以前の行: $count';
  }

  @override
  String get systemGroups => 'グループ';

  @override
  String get userGid => 'GID';

  @override
  String get userGroupMembers => 'メンバー';

  @override
  String get userPrimaryMembers => 'プライマリメンバー';

  @override
  String get userSystemGroup => 'システムグループ';

  @override
  String get userMembersHint => 'alice,bob';

  @override
  String get userRegularGroup => '一般グループ';

  @override
  String get termMetricsBar => 'ターミナル下部にサーバーの状態を表示';

  @override
  String get termMetricsBarTip =>
      'CPU、メモリ、ネットワーク、ディスクをサーバーカードと同じ形式で表示します。スマートフォンでは仮想キーの上に表示されます。';

  @override
  String get launchFailedTitle => 'ServerBox を起動できませんでした';

  @override
  String get launchFailedBody =>
      '下のエラーをコピーし、ログファイルと一緒に GitHub の issue で報告してください。';

  @override
  String launchFailedLogs(String path) {
    return 'ログ: $path';
  }

  @override
  String get reconnect => '再接続';

  @override
  String get reconnectEndsShell =>
      '再アタッチできる tmux セッションがないため、再接続するとこのシェルと、その中でまだ実行中のものが終了し、画面上の出力も消去されます。';

  @override
  String get handedness => '利き手';

  @override
  String get handednessLeft => '左手';

  @override
  String get handednessRight => '右手';

  @override
  String get handednessTip =>
      '持つ手の側にシステムの縦バーがあるとき、タブはステータスバーの下の縦バーに並びます。システムのバーと同じ配置です。';

  @override
  String get storeUnreadableTitle => '以前のデータを開けませんでした';

  @override
  String get storeUnreadableKeyLost =>
      'ServerBox のデータを暗号化した鍵が、システムのキーストアにありません。システムがキーストアをリセットした場合、キーリングサービスが使えない場合、または機種変更ツールなどで別の端末からアプリのデータをコピーした場合に起こります。この鍵がないとデータを復号できないため、ServerBox は空のデータで起動しました。';

  @override
  String get storeUnreadableKeyRejected =>
      'システムのキーストアにある鍵では ServerBox のデータを開けません。データが別の鍵で暗号化されているか、ファイルが破損しています。ServerBox は空のデータで起動しました。';

  @override
  String storeUnreadableKept(String path) {
    return '以前のファイルは次の場所に残してあります:\n$path\nバックアップを復元するとサーバーを取り戻せます。';
  }

  @override
  String get storeKeyLostAsk =>
      'ServerBox のデータを暗号化している鍵がシステムのキーストアにありません。キーストアやキーリングが一時的に使えないだけ（未ロック解除など）であれば、再試行してください。それ以外の場合はデータなしで起動できます。古いファイルは保持されます。';

  @override
  String get storeKeyLostStartEmpty => 'データなしで起動';

  @override
  String get storeVaultFailedAsk =>
      'システムのキーストアが ServerBox のデータを暗号化している鍵を復号できませんでした。一時的なエラーであれば、必要に応じてデバイスを再起動してから再試行してください。毎回失敗する場合はデータを復号できないため、データなしで起動できます。古いファイルは保持されます。データなしで起動すると、バックアップのパスワード、WebDAV と GitHub の認証情報、保存された sudo パスワードも消去されます。';

  @override
  String get storeVaultFailedRootHint =>
      'root 化されたデバイスでは、キーストアに介入するモジュール（TrickyStore など）が原因になります。このアプリをモジュールの対象リストから外してから、データなしで起動してください。';

  @override
  String get storeUnreadableVaultFailed =>
      'システムのキーストアが ServerBox のデータを暗号化している鍵を復号できなかったため、ServerBox はキーストアの項目をリセットしてデータなしで起動しました。バックアップのパスワード、WebDAV と GitHub の認証情報、保存された sudo パスワードを再入力する必要があります。';

  @override
  String get hostCertAuthorities => 'ホスト証明書の認証局';

  @override
  String get hostCertAuthoritiesTip =>
      'これらの認証局が署名した証明書を持つホストは、確認なしで信頼されます（OpenSSH の @cert-authority と同じ）。その他のホストは従来どおり初回接続時に確認します。ホストはカンマ区切りのパターンで、* と ? が使え、! で除外します。22 以外のポートは [host]:port で照合します。';

  @override
  String get hostCertAuthorityInvalid =>
      '対応していない SSH 公開鍵です（ssh-ed25519、ssh-rsa、ecdsa-sha2-*）';

  @override
  String get hostCertAuthorityNoHosts => '保証するホストを入力してください（例: *）';

  @override
  String get hostCertAuthorityExists => 'すでに一覧にあります';

  @override
  String get addToHomeScreen => 'ホーム画面に追加';

  @override
  String transfersActive(int count) {
    return '$count 件の転送';
  }

  @override
  String get syncKeyRotate => '同期キーを置き換える';

  @override
  String get discoverIntro => 'サーバーとして追加できるマシンを探します。';

  @override
  String get lan => 'LAN';

  @override
  String get discoveryScan => 'スキャン';

  @override
  String get discoveryScanAgain => '再スキャン';

  @override
  String get discoveryScanning => 'スキャン中…';

  @override
  String discoveryFound(int count) {
    return '$count 台見つかりました';
  }

  @override
  String discoverySelected(int count) {
    return '$count 台を選択';
  }

  @override
  String discoveryAddN(int count) {
    return '$count 台を追加';
  }

  @override
  String discoveryAddedN(int count) {
    return '$count 台を追加しました';
  }

  @override
  String get discoveryAdded => '追加済み';

  @override
  String get discoveryExists => '登録済み';

  @override
  String get localServerNoSsh => 'SSH 不要';

  @override
  String get introWelcome =>
      'SSH または Monitor 経由で、Linux・Unix・Windows サーバーのステータス、ターミナル、ファイル、コンテナを扱えます。';

  @override
  String get security => 'セキュリティ';

  @override
  String get sshConfig => 'SSH 設定';

  @override
  String get tailscaleStopped => 'Tailscale が実行されていません';

  @override
  String get tailscaleStoppedTip => 'このデバイスにインストール済みですが、tailnet に接続されていません。';

  @override
  String get cloudflareApiToken => 'API トークン';

  @override
  String get cloudflareApiTokenTip =>
      'Account · Cloudflare Tunnel · Read 権限が必要です。';

  @override
  String get discoveryChooseFile => 'ファイルを選択';

  @override
  String get discoveryOnline => 'オンライン';

  @override
  String get discoveryOffline => 'オフライン';

  @override
  String get discoverySelectAll => 'すべて選択';

  @override
  String get discoveryFilter => '名前またはアドレスで絞り込み';

  @override
  String get discoverySameMachine => '同じマシンの複数のアドレス';

  @override
  String get discoveryPrimaryAddress => 'メインのアドレス';

  @override
  String get discoveryAlternateAddress => '予備のアドレス';

  @override
  String get agentPermsGroup => 'Agent';

  @override
  String get discardUnsaved => '保存していない変更を破棄しますか？';

  @override
  String get syncAuto => '自動同期';

  @override
  String get syncOff => 'オフ';

  @override
  String get syncDone => '同期済み';

  @override
  String syncLastAt(String time) {
    return '最終同期 $time';
  }

  @override
  String get syncNow => '今すぐ同期';

  @override
  String syncSwitchBody(String name) {
    return '$name との自動同期をオフにします。$name に保存済みのバックアップは削除されません。';
  }

  @override
  String get bakPwdSet => '設定済み';

  @override
  String get bakPwdNotSet => '未設定';

  @override
  String get syncChannel => 'チャネル';

  @override
  String get syncStateFailed => '同期に失敗しました';

  @override
  String get syncStatePassword => 'パスワードが一致しません';

  @override
  String get syncStateUpdate => 'アップデートが必要です';

  @override
  String get syncStateRunning => '同期中';

  @override
  String syncRefused(String reason) {
    return 'LK Cloud が同期を拒否しました（$reason）';
  }

  @override
  String get sshAgent => 'ssh-agent';

  @override
  String get sshAgentForward => 'サーバーに転送';

  @override
  String sshAgentUnset(String name) {
    return '$name から ssh-agent のソケットが見つかりません';
  }

  @override
  String get sshAgentUnsupported => 'このデバイスでは ssh-agent を使用できません';

  @override
  String sshAgentNotPipe(String path) {
    return 'Windows では ssh-agent に named pipe で接続します。$path は named pipe ではありません';
  }

  @override
  String sshAgentUnreachable(String path, String reason) {
    return '$path の ssh-agent に接続できません: $reason';
  }

  @override
  String get bmcLocator => 'ロケーターLED';

  @override
  String get bmcBoot => 'ブートオーバーライド';

  @override
  String get bmcBootDisabled => '既定の順序';

  @override
  String get bmcBootOnce => '次回の起動のみ';

  @override
  String get bmcBootContinuous => '毎回の起動';

  @override
  String get bmcBootTarget => 'デバイス';

  @override
  String get bmcVirtualMedia => '仮想メディア';

  @override
  String get bmcInsertMedia => '挿入';

  @override
  String get bmcEjectMedia => '取り出し';

  @override
  String get bmcImageUrl => 'イメージ URL';

  @override
  String get bmcImageUrlInvalid =>
      '認証情報を含まない、イメージの http(s)、NFS、SMB の URL が必要です';

  @override
  String get bmcDrives => 'ドライブ';

  @override
  String get bmcNoStorage => 'このサービスはストレージを報告していません';

  @override
  String bmcClearLogConfirm(String log, String server) {
    return '$server の $log を消去しますか？';
  }

  @override
  String get bmcEntriesTruncated => '最新のエントリのみ表示しています';

  @override
  String get bmcDrivesTruncated => '最初のドライブのみ表示しています';

  @override
  String get shareStatus => 'ステータスを共有';

  @override
  String get hideServerName => 'サーバー名を隠す';

  @override
  String get hideSystemVersion => 'システムバージョンを隠す';

  @override
  String get average => '平均';

  @override
  String get monitorMcpAccess => 'MCP アクセス';

  @override
  String get monitorMcpEndpoint => 'エンドポイント';

  @override
  String get monitorMcpGlobalPolicy => 'グローバル権限';

  @override
  String get monitorMcpTokens => 'トークン';

  @override
  String get monitorMcpNewToken => '新しいトークン';

  @override
  String get monitorMcpDays => '日数';

  @override
  String get monitorMcpCreated => 'トークン';

  @override
  String get monitorMcpRevoke => '失効';

  @override
  String monitorMcpRevokeHint(String name) {
    return '$name を失効させますか？';
  }

  @override
  String get monitorMcpLastUsed => '最終使用';

  @override
  String get monitorMcpNeverUsed => '未使用';

  @override
  String get monitorMcpExpires => '有効期限';

  @override
  String get monitorMcpExpired => '期限切れ';

  @override
  String get monitorMcpNoTokens => 'トークンなし';

  @override
  String get monitorMcpAllScopes => 'すべての権限';

  @override
  String get monitorMcpAllowlist => '許可リスト';

  @override
  String get monitorMcpScopeRead => '読み取り';

  @override
  String get monitorMcpScopeFsRead => 'ファイル読み取り';

  @override
  String get monitorMcpScopeFsWrite => 'ファイル書き込み';

  @override
  String get monitorMcpScopeExec => 'コマンド実行';

  @override
  String get monitorMcpScopeProcess => 'プロセス';

  @override
  String get monitorMcpScopeService => 'サービス';

  @override
  String get monitorMcpScopeContainer => 'コンテナ';

  @override
  String get monitorMcpScopeCron => 'Cron';

  @override
  String get monitorMcpScopeVirt => '仮想化';

  @override
  String get monitorMcpScopeStacks => 'Web アプリ';

  @override
  String get monitorMcpScopePower => '電源';

  @override
  String get monitorMcpNameRequired => '名前を入力してください。';

  @override
  String get monitorMcpScopesRequired => '少なくとも 1 つの権限を選択してください。';

  @override
  String get monitorMcpPasswordRequired => 'パスワードを入力してください。';

  @override
  String get appMcpServer => 'MCP サーバー';

  @override
  String get appMcpClient => 'ツールと MCP クライアント';

  @override
  String get appMcpAddress => 'IPv4:ポート / [IPv6]:ポート';

  @override
  String get appMcpRegistry => 'MCP トークンの設定ファイルが無効です。';

  @override
  String get appMcpName => 'トークン名を入力してください。';

  @override
  String get appMcpBusy => '別のトークンの変更を保存中です。';

  @override
  String get appMcpProtect => 'トークンファイルを保護できませんでした。';

  @override
  String get appMcpListenBusy => 'MCP サーバーの状態を変更中です。';

  @override
  String get appMcpInvalidAddress =>
      'IP アドレスとポートを入力してください（例：0.0.0.0:49762 または [::]:49762）。';

  @override
  String get uptimer => 'Uptimer';

  @override
  String get uptimerStatusUp => '正常';

  @override
  String get uptimerStatusDown => 'ダウン';

  @override
  String get uptimerStatusMaintenance => 'メンテナンス中';

  @override
  String get uptimerStatusPaused => '一時停止中';

  @override
  String get uptimerStatusUnknown => '不明';

  @override
  String get uptimerTest => 'テスト';

  @override
  String get uptimerPause => '一時停止';

  @override
  String get uptimerResume => '再開';

  @override
  String get uptimerLatency => 'レイテンシ';

  @override
  String get uptimerOutages => '障害履歴';

  @override
  String get uptimerNoOutages => '障害履歴はありません';

  @override
  String get uptimerOngoing => '継続中';

  @override
  String get uptimerUpcoming => '予定';

  @override
  String get uptimerInterval => '監視間隔';

  @override
  String get uptimerTimeout => 'タイムアウト';

  @override
  String get uptimerGracePeriod => '猶予期間';

  @override
  String get uptimerGroup => 'グループ';

  @override
  String get uptimerDisplayUrl => '表示用 URL';

  @override
  String get uptimerTarget => '対象';

  @override
  String get uptimerType => '種類';

  @override
  String get uptimerPublic => '公開ステータスページ';

  @override
  String get uptimerActive => '有効';

  @override
  String get uptimerMethod => 'メソッド';

  @override
  String get uptimerFollowRedirects => 'リダイレクトを追跡';

  @override
  String get uptimerExpectedStatus => '期待するステータスコード';

  @override
  String get uptimerForbiddenStatus => '禁止するステータスコード';

  @override
  String get uptimerHeaders => 'ヘッダー';

  @override
  String get uptimerBody => 'ボディ';

  @override
  String get uptimerKeyword => '必須キーワード';

  @override
  String get uptimerForbiddenKeyword => '禁止キーワード';

  @override
  String get uptimerMatchContains => '含む';

  @override
  String get uptimerMatchRegex => '正規表現';

  @override
  String get uptimerPushUrl => 'プッシュ URL';

  @override
  String get uptimerRotatePushUrl => 'プッシュ URL を再生成';

  @override
  String uptimerRotatePushUrlConfirm(String name) {
    return '$name のプッシュ URL を再生成しますか？以前の URL は直ちに無効になります。';
  }

  @override
  String get uptimerPushUrlOnce => '一度しか表示されません。閉じる前にこの URL を保存してください。';

  @override
  String get uptimerDowntime => 'ダウンタイム';

  @override
  String get uptimerLoadMore => 'さらに読み込む';

  @override
  String uptimerMinIntervalHint(int sec) {
    return '最小 $sec秒';
  }

  @override
  String get uptimerSchedule => 'スケジュール';

  @override
  String get uptimerHttpRequest => 'HTTP リクエスト';

  @override
  String get uptimerResponseValidation => 'レスポンス検証';

  @override
  String get sshTooManyKeysWarning =>
      '多数の鍵を選択すると、サーバーの認証試行上限に達したり IP ブロックを引き起こす可能性があります。';

  @override
  String get webdavRemoveConfirm =>
      '保存された WebDAV の URL と認証情報を消去しますか？リモートのバックアップは削除されません。';

  @override
  String get webdavRemoveActiveConfirm =>
      '保存された WebDAV の URL と認証情報を消去し、自動同期をオフにしますか？リモートのバックアップは削除されません。';

  @override
  String get sshProxy => 'プロキシ';

  @override
  String get sshProxies => 'プロキシ';

  @override
  String get sshRouteDirect => '直接接続';

  @override
  String get sshRouteCommand => 'コマンド';

  @override
  String get sshRouteTailcat => 'Tailcat';

  @override
  String get tailcatAddress => 'Tailcat アドレス';

  @override
  String get tailcatDerpMapUrl => 'カスタム DERP マップ URL';

  @override
  String get tailcatAddressInvalid => '無効な Tailcat アドレスです（tc... が必要です）';

  @override
  String get tailcatDerpMapUrlInvalid =>
      '無効な DERP マップ URL です（https:// を使用してください。http:// はループバックまたはプライベート IP のみ許可され、認証情報は含められません）';

  @override
  String get tailcatScanQr => 'Tailcat QR をスキャン';

  @override
  String get shareOmittedMissingProxy => 'SSH プロキシ。この端末のプロキシ一覧に保存されていないためです。';

  @override
  String get shareOmittedTailscale => 'Tailscale ネットワーク紐付け。';

  @override
  String get shareOmittedCloudflareToken =>
      'Cloudflare サービストークン（まだこのデバイスに同期されていません）。';

  @override
  String get settingsCredentials => '認証情報';

  @override
  String get tray => 'トレイ';

  @override
  String get mosh => 'Mosh';

  @override
  String get moshTip =>
      'ローカルエコー予測とローミングに対応する UDP ターミナルです。mosh-server と UDP 直接接続が必要です。';

  @override
  String get moshPrediction => '予測表示';

  @override
  String get moshPredictionAdaptive => '自動調整';

  @override
  String get moshPredictionAlways => '常に';

  @override
  String get moshPredictionNever => 'なし';

  @override
  String get moshUdpPort => 'UDP ポート';

  @override
  String get moshServerPath => 'mosh-server パス';

  @override
  String get moshUnavailableViaProxy =>
      'ジャンプサーバー、プロキシ、Tailscale、Tailcat、または ProxyCommand の使用時は利用できません。';

  @override
  String moshLastContactFmt(int sec) {
    return 'Mosh · 最終通信 $sec 秒前';
  }

  @override
  String get moshUseSsh => 'SSH を使用';

  @override
  String get moshServerNotFound => 'サーバー上に mosh-server が見つかりませんでした。';

  @override
  String get moshUdpTimeout =>
      'UDP ハンドシェイクがタイムアウトしました。UDP ポート 60000–61000 が開いているか確認してください。';

  @override
  String get appleWatchApp => 'Watch アプリ';

  @override
  String get settingsGroupPreferences => '環境設定';

  @override
  String get settingsGroupDataAbout => 'データとアプリ情報';

  @override
  String get syncReset => '同期をリセット';

  @override
  String get syncResetLocal => 'ローカル状態をリセット';

  @override
  String syncResetLocalTip(String remote) {
    return 'ローカルの同期状態を消去し、$remote から再取得します。クラウドのデータは保持されます。';
  }

  @override
  String get syncResetRemote => 'クラウドデータをリセット';

  @override
  String syncResetRemoteTip(String remote) {
    return '$remote 上の同期データとキーを削除し、この端末からアップロードします。';
  }

  @override
  String syncResetRemoteConfirm(String remote) {
    return '$remote 上の同期データと同期キーを削除し、この端末から再アップロードしますか？他の端末が再同期するには現在のバックアップパスワードが必要です。';
  }

  @override
  String get aboutOtherApps => 'その他のアプリ';

  @override
  String get aboutMosaicItDesc => 'オンデバイス・オフラインのプライバシー保護モザイク';

  @override
  String get aboutLlmBoxDesc => 'クロスプラットフォーム対応マルチモデル AI クライアント';

  @override
  String get aboutMFuseDesc => '軽量なメディア・ファイルユーティリティ';

  @override
  String get aboutAcknowledgements => '謝辞';

  @override
  String get aboutContributors => '貢献者';

  @override
  String get aboutParticipants => '参加者';

  @override
  String get aboutMapData => '地図データ';

  @override
  String get tagManage => 'タグを管理';

  @override
  String get tagHidden => '非表示';

  @override
  String get tagDuplicate => 'タグはすでに存在します';

  @override
  String get tagHideInstead => '代わりに非表示にする';

  @override
  String tagDeleteInUseTip(String tag, int count) {
    return '$count 件の項目から #$tag を外します。項目自体は削除されません。';
  }

  @override
  String tagDeleteUnusedTip(String tag) {
    return '現在 #$tag を使用している項目はありません。後で使う場合は、代わりにスイッチをオフにしてください。';
  }

  @override
  String tagHiddenToast(String tag) {
    return '#$tag を非表示にしました';
  }

  @override
  String tagEnabledToast(String tag) {
    return '#$tag を有効にしました';
  }

  @override
  String get tagBuiltIn => '組み込み';

  @override
  String tagEmptyState(String tag) {
    return '#$tag に該当する項目はありません';
  }

  @override
  String tagDeleteHiddenTip(String tag) {
    return '現在 #$tag を使用している項目はありません。';
  }

  @override
  String get tagAllHidden => 'すべてのタグが非表示です';

  @override
  String get tailscaleAccount => 'Tailscale アカウント';

  @override
  String get tailscaleAccounts => 'Tailscale';

  @override
  String get tailscaleAuthMode => '認証方式';

  @override
  String get tailscaleAuthInteractive => '対話型サインイン';

  @override
  String get tailscaleAuthKey => 'Auth キー';

  @override
  String get tailscaleControlUrl => 'コントロールサーバー URL';

  @override
  String get tailscaleHostname => 'ノードホスト名';

  @override
  String get tailscaleEphemeral => '一時ノード';

  @override
  String get tailscaleSignIn => 'サインイン';

  @override
  String get tailscaleConnect => '接続';

  @override
  String get tailscaleDisconnect => '切断';

  @override
  String get tailscaleLogout => 'ログアウト';

  @override
  String get tailscaleLogoutConfirm =>
      'このデバイスを tailnet からログアウトし、ローカルの Tailscale ノード状態を削除しますか？';

  @override
  String get tailscaleStateConnected => '接続済み';

  @override
  String get tailscaleStateConnecting => '接続中';

  @override
  String get tailscaleStateNeedsLogin => 'サインインが必要';

  @override
  String get tailscaleStateNeedsApproval => '承認が必要';

  @override
  String get tailscaleStateDisconnected => '未接続';

  @override
  String get tailscaleUnavailable => 'このビルドではユーザー空間 Tailscale を利用できません。';

  @override
  String get tailscalePeers => 'ピア';

  @override
  String get tailscaleNoPeers => 'この tailnet にピアはありません。';

  @override
  String tailscalePeersOnline(int online, int total) {
    return '$online/$total オンライン';
  }

  @override
  String tailscaleViewAllPeers(int count) {
    return 'すべて表示 ($count)';
  }

  @override
  String tailscaleShowMobileDevices(int count) {
    return 'モバイルを表示 ($count)';
  }

  @override
  String get tailscaleBatchImport => '一括インポート';

  @override
  String termLiveSessions(int count) {
    return '$count 件稼働中';
  }

  @override
  String get termNewShellHere => 'このサーバーで新規端末';

  @override
  String get hideHostAndIp => 'ホストと IP を隠す';

  @override
  String get sharePlainText => 'テキスト';

  @override
  String get filePreviewHex => '16進数';

  @override
  String get filePreviewText => 'テキスト';

  @override
  String get filePreviewTree => 'ツリー';

  @override
  String get filePreviewFormatted => '整形済み';

  @override
  String get filePreviewOpenExternal => 'システムアプリで開く';

  @override
  String get filePreviewHead => '先頭';

  @override
  String get filePreviewTail => '末尾';

  @override
  String get filePreviewJumpOffset => 'オフセットへ移動';

  @override
  String filePreviewTruncated(int count) {
    return '最初の $count 件を表示';
  }

  @override
  String filePreviewDownloading(String name) {
    return '$name をダウンロード中';
  }

  @override
  String get filePreviewNotFound => '一致する項目がありません';

  @override
  String get remoteDesktopShortcuts => 'ショートカット';

  @override
  String get remoteDesktopHideToolbar => 'ツールバーを隠す';

  @override
  String get remoteDesktopDirect => '直接接続';

  @override
  String get remoteDesktopViaServer => 'サーバー経由';

  @override
  String get remoteDesktopRightClick => '右クリック';

  @override
  String get remoteDesktopMiddleClick => '中クリック';

  @override
  String get remoteDesktopHideKeyboard => 'キーボードを隠す';

  @override
  String get settingsNetwork => 'ネットワーク';

  @override
  String get settingsGroupConnections => '接続';

  @override
  String get smartNoPerm => '権限が必要です';

  @override
  String get smartStopSudo => 'パスワードなし sudo を無効にする';

  @override
  String get smartConfigure => '設定';

  @override
  String get smartPermSheetTitle => 'S.M.A.R.T. へのアクセスを設定';

  @override
  String get smartPermSheetSub =>
      'smartctl にはブロックデバイスの読み取り権限が必要です。sudo の警告メールを発生させずに権限を与える方法を選んでください:';

  @override
  String get smartPermTabDisk => 'disk グループ';

  @override
  String get smartPermTabSudo => 'NOPASSWD';

  @override
  String get smartPermDiskNote =>
      'アカウントを disk グループに追加し、SSH を再接続して新しいグループをすぐに反映します。';

  @override
  String get smartPermMonitorDiskNote =>
      'Monitor サービスのアカウントを disk グループに追加し(SATA/SCSI のみ)、Monitor サービスを再起動して新しいグループを反映してください。';

  @override
  String get smartPermSudoNote =>
      '専用の sudoers ファイル(/etc/sudoers.d/zz-serverbox-smartctl、0440)を書き込み、smartctl のパスワードなし sudo を有効にします。';

  @override
  String get smartPermMonitorSudoNote =>
      'sudoers を書き込んだ後、Monitor サービスに SBM_SMARTCTL_SUDO=1 を設定して再起動してください。';

  @override
  String get smartPermApply => '今すぐ設定';

  @override
  String get smartPermApplying => '設定中…';

  @override
  String get smartPermApplied => 'S.M.A.R.T. へのアクセスを設定しました';

  @override
  String get smartPermFailed => '設定に失敗しました';

  @override
  String get smartPermEnableRecheck => '有効にして再確認';

  @override
  String get smartPermRecheck => '再確認';

  @override
  String get smartOpenTerminal => 'SSH ターミナルを開く';

  @override
  String permGrantGroupTitle(String group) {
    return '$group グループのアクセスを付与';
  }

  @override
  String permGrantGroupSub(String group) {
    return 'このアカウントを $group グループに追加して SSH を再接続すると、毎回 sudo を求められずにアクセスできます。';
  }

  @override
  String permGrantGroupNote(String group) {
    return 'アカウントを $group グループに追加し、SSH を再接続して新しいグループをすぐに反映します。';
  }

  @override
  String permGrantGroupApplied(String group) {
    return '$group グループに追加しました';
  }

  @override
  String get routeDialMode => '接続方式';

  @override
  String get routeDialModeGlobal => 'グローバル設定に従う';

  @override
  String get routeDialModeSequential => '順次';

  @override
  String get routeDialModeRace => '並列競合';

  @override
  String get routeEditorSimple => 'シンプル';

  @override
  String get routeEditorAdvanced => '詳細';

  @override
  String get routeAddRoute => 'ルートを追加';

  @override
  String get routeHop => 'ホップ';

  @override
  String get routeHopThroughServer => 'サーバー経由';

  @override
  String get routeHopThisDeviceTailscale => 'このデバイスの Tailscale';

  @override
  String get routePromoteToShared => '共有に昇格';

  @override
  String get routeSharedBadge => '共有';

  @override
  String get routePrivateBadge => '専用';

  @override
  String get routeUseSharedCredential => '共有認証情報を使用';

  @override
  String get routeUseSharedNode => '共有ノードを使用';

  @override
  String get routePickServerNode => 'サーバーエンドポイントを選択';

  @override
  String get sharedCredentials => '共有認証情報';

  @override
  String get sharedNodes => '共有ノード';

  @override
  String routeAffectedServers(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 台のサーバーに影響',
      zero: 'どのサーバーからも未使用',
    );
    return '$_temp0';
  }

  @override
  String routeAffectedNodes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 個のノードが使用',
    );
    return '$_temp0';
  }

  @override
  String routeDeleteServerAffected(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '他に $count 台のサーバーがこのサーバーを経由しています。該当するルートは削除されます。',
    );
    return '$_temp0';
  }

  @override
  String routeDeleteServerLeftEmpty(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '次の $count 台は有効なルートがなくなります：',
    );
    return '$_temp0';
  }

  @override
  String get routeDeleteSharedInUseTitle => '使用中のため削除できません';

  @override
  String routeDeleteSharedInUseBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 台のサーバーから参照されています。先に参照を外してください。',
    );
    return '$_temp0';
  }

  @override
  String routeDeleteSharedNodesInUse(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 個のノードから参照されています。先に参照を外してください。',
    );
    return '$_temp0';
  }

  @override
  String routeDeleteKeyInUse(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 件の認証情報で使用中です。削除するとそれらから外れます。',
    );
    return '$_temp0';
  }

  @override
  String get routeErrEmpty => 'ルートを少なくとも 1 つ追加してください。';

  @override
  String get routeErrNoEnabled => 'ルートを少なくとも 1 つ有効にしてください。';

  @override
  String get routeErrNonDestination => 'ルートの宛先は SSH、Monitor、またはローカルである必要があります。';

  @override
  String get routeErrLocalNotSole => 'ローカルルートは他のルートと同時に有効にできません。';

  @override
  String get routeErrLocalAsVia => 'ローカルノードはホップにできません。';

  @override
  String get routeErrDeviceLocalHasVia =>
      'Tailscale、Tailcat、ProxyCommand にはホップを設定できません。';

  @override
  String get routeErrTailcatOnlySsh => 'Tailcat は SSH のみに対応しています。';

  @override
  String get routeErrCommandOnlySsh => 'ProxyCommand は SSH のみに対応しています。';

  @override
  String get routeErrViaCycle => 'ホップチェーンに循環があります。';

  @override
  String get routeErrMissingNode => '参照されているノードが存在しません。';

  @override
  String get routeErrMissingCredential => '参照されている認証情報が存在しません。';

  @override
  String get routeErrMissingTailscale => '参照されている Tailscale アカウントが存在しません。';

  @override
  String get routeErrPendingRef => '参照されている項目はまだ同期中です。';

  @override
  String get routeErrCredKindMismatch => '認証情報の種類がノードと一致しません。';

  @override
  String get routeErrInvalidOwnership => '共有オブジェクトは専用オブジェクトを参照できません。';

  @override
  String get routeWarnTitle => '保存前にルートを確認してください';

  @override
  String get routeWarnSaveAnyway => 'このまま保存';

  @override
  String routeWarnExcessiveDepth(int depth) {
    return 'ホップチェーンの深さ（$depth）が 8 を超えています。';
  }

  @override
  String routeWarnTailnetNoHop(String host) {
    return '$host は Tailscale アドレスのようですが、Tailscale アカウントやホップが未設定です。';
  }

  @override
  String routeWarnTailscaleNotInPeers(String host, String account) {
    return '$host は $account のピア一覧にありません。別サーバーの Tailscale 経由で到達する場合は「サーバー経由」を使ってください。';
  }

  @override
  String get routeCanvasTitle => 'トポロジー';

  @override
  String get routeCanvasFitView => '全体を表示';

  @override
  String get routeCanvasAddRouteVia => 'このホップ経由でルートを追加';

  @override
  String get routeCanvasChangeHop => 'ホップを変更';

  @override
  String get routeCanvasDeviceAnchored => 'この端末専用';

  @override
  String get routeBatchApply => '他のサーバーに適用';

  @override
  String get routeBatchApplyReplace => 'ルートを置換';

  @override
  String get routeBatchApplyAppend => 'ルートを追加';

  @override
  String get routeBatchKeepEndpoints => '各サーバーのアドレスと認証情報を保持';

  @override
  String routeBatchAppliedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count台のサーバーにルートを適用しました',
    );
    return '$_temp0';
  }

  @override
  String routeBatchSkippedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count台のサーバーをスキップしました',
    );
    return '$_temp0';
  }

  @override
  String get resolved => '解決済み';

  @override
  String get termTitleFormat => 'ターミナルタイトル形式';

  @override
  String get termTitleFormatVars => '変数';

  @override
  String get termTitleFormatPresets => 'プリセット';

  @override
  String get termTitleVarDir => '短縮ディレクトリ';

  @override
  String get termTitleVarFullDir => 'フルパス';

  @override
  String get termTitleVarBin => '実行ファイル';

  @override
  String get termTitleVarOsc => 'OSC タイトル';

  @override
  String get termTitleVarServer => 'サーバー';

  @override
  String get termTitleVarProto => 'プロトコル';

  @override
  String get termTitleModeBlocks => 'ブロック';

  @override
  String get termTitleModeTemplate => 'テンプレート';

  @override
  String get termTitleOrder => '順序';

  @override
  String get termTitleSeparator => '区切り';

  @override
  String get termTitleSepSpace => 'スペース';

  @override
  String get termTitleEmptyTrack => '下の項目をタップして追加';

  @override
  String get sshRouteCloudflare => 'Cloudflare';

  @override
  String get cloudflareHostname => 'ホスト名の上書き';

  @override
  String get cloudflareAuthBrowser => 'ブラウザでサインイン';

  @override
  String get cloudflareAuthServiceToken => 'サービストークン';

  @override
  String get cloudflareServiceTokenId => 'クライアント ID';

  @override
  String get cloudflareServiceTokenSecret => 'クライアントシークレット';

  @override
  String get cloudflareServiceTokenIncomplete =>
      'クライアント ID とクライアントシークレットの両方が必要です';

  @override
  String get cloudflareSignInTitle => 'Cloudflare Access';

  @override
  String get cloudflareOpenBrowser => 'ブラウザを開く';

  @override
  String get cloudflareBrowserNotOpened => 'ブラウザを開けませんでした';

  @override
  String get cloudflareWaitingLogin => 'サインインを待機しています...';

  @override
  String get cloudflareSignedIn => 'サインイン済み';

  @override
  String get cloudflareNotSignedIn => '未サインイン';

  @override
  String get cloudflareSignInRequired => 'Cloudflare Access へのサインインが必要です';

  @override
  String get cloudflareAccessDenied => 'Cloudflare Access によりリクエストが拒否されました';

  @override
  String get cloudflareSignOut => 'サインアウト';

  @override
  String get cloudflareNoPolicy => 'このホストには Cloudflare Access ポリシーが設定されていません';

  @override
  String get cloudflareLoginTimeout => 'Cloudflare Access のサインインがタイムアウトしました';

  @override
  String get cloudflareMetadataInvalid => 'Cloudflare Access アプリケーションを検証できません';

  @override
  String get cloudflareInvalidHost => 'Cloudflare Tunnel のホスト名が無効です';

  @override
  String get cloudflareInvalidCredential => 'Cloudflare サービストークンが無効です';

  @override
  String get cloudflareTunnelFailed => 'Cloudflare Tunnel の接続に失敗しました';

  @override
  String get routeErrCloudflareOnlySsh => 'Cloudflare Access は SSH のみに対応しています。';

  @override
  String get localShell => 'ローカルシェル';

  @override
  String get localShellNotFound => 'シェルの実行ファイルが見つかりません';

  @override
  String get hostHintTailscaleTitle => 'Tailscale アドレス';

  @override
  String get hostHintTailscaleTip =>
      '直接接続にはシステム VPN が必要です。詳細モードに切り替えて Tailscale ホップを使用できます。';

  @override
  String get hostHintCloudflareTip =>
      '詳細モードに切り替えて Cloudflare Access ホップ経由で接続してください。';

  @override
  String get hostHintTailcatTip => '詳細モードに切り替えてこのアドレスを Tailcat ホップとして設定してください。';

  @override
  String hostHintUseHop(String hop) {
    return '$hop を使用';
  }

  @override
  String get hostHintSwitchAdvanced => '詳細モードに切替';

  @override
  String get hostHintProbeCloudflare => '検出';

  @override
  String get viewConnectionTrace => 'トレースを表示';

  @override
  String get traceTopology => '経路トポロジ';

  @override
  String get traceTimeline => '段階別時間';

  @override
  String get traceThisDevice => '端末';

  @override
  String get traceNotReached => '未到達';

  @override
  String get traceCancelled => 'キャンセル';

  @override
  String get traceEmpty => 'メモリにトレースがありません';

  @override
  String get traceStageTransport => '接続';

  @override
  String get traceStageVerify => '検証';

  @override
  String get traceStageAuth => '認証';

  @override
  String get traceStageConfig => '設定';

  @override
  String get traceModeRace => '並列';

  @override
  String get traceModeSequential => '順次';

  @override
  String traceHops(int count) {
    return '$count ホップ';
  }

  @override
  String get traceOutcomeOk => '成功';

  @override
  String get traceOutcomeSkip => 'スキップ';

  @override
  String get traceNetWifi => 'Wi-Fi';

  @override
  String get traceNetCellular => 'モバイル';

  @override
  String get traceNetEthernet => 'Ethernet';

  @override
  String get traceNetVpn => 'VPN';

  @override
  String get traceNetBluetooth => 'Bluetooth';

  @override
  String get traceNetSatellite => '衛星';

  @override
  String get traceNetOther => 'その他';

  @override
  String get traceNetNone => 'オフライン';

  @override
  String get traceNetUnknown => '不明';

  @override
  String get traceFailUnreachable => '到達不可';

  @override
  String get traceFailVerifyMismatch => '鍵の不一致';

  @override
  String get traceFailFirstContact => '未検証';

  @override
  String get traceFailAuth => '認証失敗';

  @override
  String get traceFailProxyDenial => 'プロキシ拒否';

  @override
  String get traceFailUserDecision => 'キャンセル';

  @override
  String get traceFailConfig => '設定エラー';

  @override
  String get traceNodeLocal => 'ローカル';
}
