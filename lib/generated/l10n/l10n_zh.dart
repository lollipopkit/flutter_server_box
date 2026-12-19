// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'l10n.dart';

// ignore_for_file: type=lint

/// The translations for Chinese (`zh`).
class AppLocalizationsZh extends AppLocalizations {
  AppLocalizationsZh([String locale = 'zh']) : super(locale);

  @override
  String get crashCollect => '诊断信息';

  @override
  String get crashCollectIntro => 'ServerBox 会记录运行时信息，帮助我们排查和修复问题。';

  @override
  String get crashCollectNone => '不发送';

  @override
  String get crashCollectNoneTip => '崩溃报告仅保存在本地，可在发生崩溃后手动发送。';

  @override
  String get crashCollectBasic => '基本信息';

  @override
  String get crashCollectBasicTip =>
      '只包含崩溃信息，不包含日志或性能数据。**这些信息有助于改进 App 和修复问题。**';

  @override
  String get crashCollectFooter => '所有收集级别均会自动脱敏已知的服务器名称、地址和用户名。你可随时在设置中修改此项。';

  @override
  String get privacy => '隐私';

  @override
  String get privacyPolicy => '隐私政策';

  @override
  String get crashLastRunFailed => 'ServerBox 上次运行时异常退出。';

  @override
  String get crashReportTitle => '崩溃报告';

  @override
  String get crashReportHint =>
      '以下为上次运行的日志。已知的服务器名称和地址已脱敏，但日志中仍可能包含其他敏感信息，提交前请先确认。';

  @override
  String get crashReportSubmit => '复制并反馈';

  @override
  String get preReleaseUpdates => '接收预发布版本更新';

  @override
  String get addSystemPrivateKeyTip => '检测到暂无私钥，是否添加系统默认的私钥（~/.ssh/id_rsa）？';

  @override
  String get added2List => '已添加至任务列表';

  @override
  String get askAi => '问 AI';

  @override
  String get askAiInsertTerminal => '插入终端';

  @override
  String get remoteDesktop => '远程桌面';

  @override
  String get askAiRiskReadOnly => '只读';

  @override
  String get askAiRiskCaution => '会更改系统';

  @override
  String get askAiRiskUnvetted => '未审核的主机';

  @override
  String get askAiRiskDestructive => '高风险';

  @override
  String get askAiHistory => '对话历史';

  @override
  String get askAiNewConversation => '新建对话';

  @override
  String get askAiUntitledConversation => '新对话';

  @override
  String get askAiRenameConversation => '重命名对话';

  @override
  String get askAiDeleteConversationTitle => '删除这个对话？';

  @override
  String get askAiDeleteConversationTip => '从本机删除该对话，无法撤销。';

  @override
  String get agentNoConversations => '暂无对话';

  @override
  String get agentClearTerminalHistoryTitle => '清空该终端的对话？';

  @override
  String get agentClearTerminalHistoryTip => '该服务器终端中的对话将从本机删除，无法撤销。';

  @override
  String get agentClearAllHistoryTitle => '清空此设备上的全部对话？';

  @override
  String get agentClearAllHistoryTip =>
      '此设备上的全部 Agent 对话（包括各服务器终端中的）都将被删除，无法撤销。';

  @override
  String get agentTransfer => '导入或导出';

  @override
  String get agentExportMarkdown => '导出为 Markdown';

  @override
  String get agentExportJson => '导出为 JSON';

  @override
  String get agentExportListMarkdown => '导出列表为 Markdown';

  @override
  String get agentExportListJson => '导出列表为 JSON';

  @override
  String get agentExportAll => '导出全部对话';

  @override
  String get agentImport => '导入对话';

  @override
  String get agentImportInvalid => '这个文件不是 Agent 对话导出文件。';

  @override
  String get agentImportNone => '没有可导入的新对话。';

  @override
  String agentImportResult(int imported, int skipped) {
    return '已导入 $imported 条。跳过已存在的 $skipped 条。';
  }

  @override
  String get agentSshTerminal => '终端';

  @override
  String get agentCommandMayStillRun => '已停止的命令可能仍在服务器上运行。';

  @override
  String get agentToolShell => '终端命令';

  @override
  String get agentToolReadFile => '读取文件';

  @override
  String get agentToolWriteFile => '写入文件';

  @override
  String get floatOverTabs => '在其他标签页上悬浮';

  @override
  String get agentToolSshConnect => 'SSH 连接';

  @override
  String get agentToolSshDisconnect => '断开 SSH';

  @override
  String get agentSshConnectTitle => '连接到新主机';

  @override
  String get agentAuthMethod => '认证方式';

  @override
  String get agentSshConnectTip => 'Agent 请求建立 SSH 连接。请在此输入密码。';

  @override
  String get agentAdHocSessions => '临时连接';

  @override
  String get agentSaveServerTitle => '保存为服务器';

  @override
  String get agentSaveServerTip => '这台主机的信息和你输入的密码将保存在本设备上。';

  @override
  String get agentMonitorOptional => 'Monitor（可选）';

  @override
  String get authFailTip => '认证失败，请检查信息是否正确';

  @override
  String get autoConnect => '自动连接';

  @override
  String get autoRun => '自动运行';

  @override
  String get autoUpdateHomeWidget => '自动更新桌面小部件';

  @override
  String get availableTabs => '可用标签';

  @override
  String get backupEncrypted => '备份已加密';

  @override
  String get backupPassword => '备份密码';

  @override
  String get backupPasswordRemoveSynced =>
      '这将移除同一 iCloud 钥匙串下所有设备的备份密码。重新设置密码前，这些设备将暂停同步。';

  @override
  String get backupPasswordRemoved => '备份密码已移除';

  @override
  String get backupPasswordSet => '备份密码已设置';

  @override
  String get backupPasswordTip =>
      '用于加密备份与同步数据。各设备需使用相同密码，在一台设备上修改后，请在其他设备上输入新密码。';

  @override
  String get backupPasswordRequired => '备份需要设置备份密码';

  @override
  String get backupPasswordWrong => '备份密码错误';

  @override
  String get connectAll => '全部连接';

  @override
  String get disconnectAll => '全部断开';

  @override
  String get distIcon => '发行版标识';

  @override
  String get distIconIntroLegal =>
      '系统图标仅根据从远程主机读取的系统信息推断显示，可能存在误差，也不代表具体发行版分支或版本；无法识别时将显示通用图标。\n\n各图标均为对应所有者的商标，此处仅用于标识系统类型。';

  @override
  String get distIconTip => '在服务器旁显示其操作系统图标';

  @override
  String get distNameMap => '名称映射';

  @override
  String get distNameMapTip =>
      '仅当自定义图标文件名与 App 内置发行版名称不一致时才需配置：键填写 App 识别的名称，值填写实际文件名。';

  @override
  String get logoUrl => 'Logo 地址';

  @override
  String get logoUrlTip => '显示在服务器详情页顶部的横幅图片，保持原色。';

  @override
  String get globe => '地球仪';

  @override
  String get locationTip =>
      '此服务器在地球仪上的显示位置。纬度在前、经度在后，单位为度，例如 39.9042, 116.4074。';

  @override
  String get markUrl => '标识地址';

  @override
  String get markUrlTip => '显示在服务器列表名称旁的小图标，留空则不显示（与详情页顶部大图相互独立）。';

  @override
  String get navTabMenuTip => '长按标签栏中的标签，或用鼠标右键点击，可一次性连接或断开该标签下的所有服务器。';

  @override
  String nTags(int count) {
    return '$count 个标签';
  }

  @override
  String get remoteBackupPasswordRequired => '远程备份需要非空的备份密码';

  @override
  String get monitorHttpsRequired =>
      '连接远程 Monitor 默认需要 HTTPS，除非已在设置中允许明文 HTTP。';

  @override
  String get monitorAllowInsecureHttp => '允许 HTTP';

  @override
  String get plainHttpTitle => '当前 Monitor 使用未加密的 HTTP 连接';

  @override
  String get plainHttpTip => '连接密码及所有传输数据均以明文发送。在你确认允许前，不会发送任何请求。';

  @override
  String get allowForThisServer => '仅允许此服务器';

  @override
  String get viewError => '查看错误';

  @override
  String get copyConnectionTrace => '复制诊断信息';

  @override
  String get monitorAllowInsecureHttpTip => '仅建议在已具备传输层加密的可信专网（如 Tailscale）中开启';

  @override
  String monitorHttpTip(String url) {
    return '通过 **Monitor** 的 HTTP 接口获取服务器状态，无需通过 SSH 执行采样脚本。\n\n需先在服务器上安装 Monitor；历史趋势图、Watch 应用和桌面小组件均依赖此服务。\n\n[查看部署指南]($url)';
  }

  @override
  String get backupThemesNotRestored => '已恢复，但以下主题除外。请从主题商店或原始文件重新安装。';

  @override
  String get icloudBackupStateConflict => '检测到冲突';

  @override
  String get bgRun => '后台运行';

  @override
  String get bgRunTip =>
      '此开关只代表程序会尝试在后台运行，具体能否后台运行取决于是否开启了权限。原生 Android 请关闭本 App 的“电池优化”，MIUI / HyperOS 请将省电策略改为“无限制”。';

  @override
  String get trayReadings => '读数';

  @override
  String get trayChart => '图表';

  @override
  String get trayChartNone => '无';

  @override
  String get trayCompact => '紧凑行';

  @override
  String get trayCompactTip =>
      '每台服务器仅显示单行摘要，不展开图表。Linux 系统托盘受限于 D-Bus 菜单协议，固定使用单行文本，但仍可将所选图表渲染为图片项。';

  @override
  String get trayKeepRunning => '在托盘中继续运行';

  @override
  String get trayKeepRunningTip =>
      '关闭窗口后，App 会留在菜单栏或通知区域中，并继续监控服务器。关闭此选项后，关闭按钮会退出 App。';

  @override
  String get desktopStartup => '启动';

  @override
  String get launchAtLogin => '登录时启动';

  @override
  String get startMinimized => '启动时最小化到托盘';

  @override
  String get bgRunNeedsNotification => '后台运行需要显示常驻通知，但 App 尚未获得通知权限。点击授权。';

  @override
  String get clearAllStatsContent => '确定要清空所有服务器的连接统计数据吗？此操作无法撤销。';

  @override
  String get clearAllStatsTitle => '清空所有统计';

  @override
  String get clearAllSettings => '清除所有设置';

  @override
  String clearServerStatsContent(String serverName) {
    return '确定要清空服务器 \"$serverName\" 的连接统计数据吗？此操作无法撤销。';
  }

  @override
  String clearServerStatsTitle(String serverName) {
    return '清空 $serverName 统计';
  }

  @override
  String get clearThisServerStats => '清空此服务器统计';

  @override
  String get closeAfterSave => '保存后关闭';

  @override
  String get collapseUITip => '是否默认折叠 UI 中的长列表';

  @override
  String get connectionDetails => '连接详情';

  @override
  String get connectionStats => '连接统计';

  @override
  String get connectionStatsDesc => '查看服务器连接成功率和历史记录';

  @override
  String get containerTrySudoTip =>
      '例如，应用中设置的用户名是 aaa，而 Docker 安装在 root 用户下，此时需要启用此选项。';

  @override
  String get containerSudoPasswordRequired => '访问 Docker 需要 sudo 密码。请输入密码。';

  @override
  String get containerSudoPasswordIncorrect => 'sudo 密码错误或当前账户无权使用 sudo。请重试。';

  @override
  String get copyPath => '复制路径';

  @override
  String get customCmd => '自定义命令';

  @override
  String get deleteServers => '批量删除服务器';

  @override
  String get deleteDirRecursive => '连同文件夹里的所有内容一起删除';

  @override
  String get dirEmpty => '请确保目录为空';

  @override
  String get discoverSshServers => '发现 SSH 服务器';

  @override
  String get discoveryFailed => '发现失败';

  @override
  String get distro => '发行版';

  @override
  String get diskHealth => '磁盘健康';

  @override
  String dl2Local(String fileName) {
    return '下载 $fileName 到本地？';
  }

  @override
  String get dockerEmptyRunningItems =>
      '没有正在运行的容器。\n这可能是因为：\n- Docker 安装用户与 App 内配置的用户名不同\n- 环境变量 DOCKER_HOST 没有被正确读取。可以通过在终端内运行 `echo \$DOCKER_HOST` 来获取。';

  @override
  String get dockerProjectOther => '其他';

  @override
  String get dockerPruneTip => '清理未使用的数据以释放磁盘空间';

  @override
  String get editVirtKeys => '虚拟按键';

  @override
  String get editorHighlightTip => '代码高亮功能可能影响性能，可选择关闭。';

  @override
  String get envVars => '环境变量';

  @override
  String get extraArgs => '额外参数';

  @override
  String fileTooLarge(String file, String size, String sizeMax) {
    return '文件“$file”大小为 $size，超过上限 $sizeMax。';
  }

  @override
  String changedElsewhereOverwrite(String name) {
    return '\'$name\' 在打开后已在其他地方被修改。要覆盖吗？';
  }

  @override
  String fileChangedOverwrite(String file) {
    return '\'$file\' 在打开后已被服务器上的其他操作修改。要覆盖吗？';
  }

  @override
  String get fileDirGone => '此文件夹已不存在';

  @override
  String get fileDirGoneTip => '已被删除或重命名';

  @override
  String get fullScreen => '全屏';

  @override
  String get fullScreenAllServers => '全部服务器';

  @override
  String get fullScreenOneServer => '单台服务器';

  @override
  String fullScreenConnectedFmt(int connected, int total) {
    return '$connected / $total 已连接';
  }

  @override
  String get fullScreenExit => '退出全屏';

  @override
  String get fullScreenJitter => '防烧屏';

  @override
  String get fullScreenTip => '当设备旋转为横屏时，是否开启全屏模式。此选项仅作用于服务器 Tab 页。';

  @override
  String get goto => '前往';

  @override
  String get homeTabs => '主页标签';

  @override
  String get homeTabsCustomizeDesc => '自定义主页上显示的标签及其顺序';

  @override
  String get image => '镜像';

  @override
  String get macDmgImportDenied => 'macOS 拒绝了读取旧版本数据的权限请求';

  @override
  String get macDmgImported => '已导入旧版本数据';

  @override
  String get macDmgImportFailed => '无法读取旧版本数据';

  @override
  String get macDmgTitle => 'DMG 版';

  @override
  String get showHiddenFiles => '显示隐藏文件';

  @override
  String get sshKeyAlgorithm => '算法';

  @override
  String get sshKeyComment => '备注';

  @override
  String get sshKeyGenerate => '生成密钥对';

  @override
  String get sshKeyGenerating => '生成中…';

  @override
  String sshKeyLockedFmt(String name) {
    return '私钥 [$name] 未解锁。';
  }

  @override
  String get sshKeyPassphraseTip => '可选。设置口令后，私钥将加密存储，每次连接首次使用该密钥时会要求输入。';

  @override
  String get sshKeyPassphraseWrong => '口令错误。';

  @override
  String get sshKeyPublicKey => '公钥';

  @override
  String get sshKeyPublicKeyTip => '将此行追加到服务器的 ~/.ssh/authorized_keys。';

  @override
  String get sshKeyRecommended => '推荐';

  @override
  String get rememberKeyPassphrase => '记住私钥口令';

  @override
  String get rememberKeyPassphraseTip =>
      '保存加密私钥的口令，重启应用后无需再次输入。关闭后将删除本机已保存的口令。';

  @override
  String sshKeyUnlockTip(String name) {
    return '请输入私钥 [$name] 的口令。';
  }

  @override
  String get ungrouped => '未分组';

  @override
  String get containerReclaimable => '可回收';

  @override
  String get unused => '未使用';

  @override
  String get dangling => '悬空';

  @override
  String get pruneUnusedImages => '清理未使用镜像';

  @override
  String get pruneDanglingImages => '清理悬空镜像';

  @override
  String get pruneImages => '清理镜像';

  @override
  String get unusedTaggedImages => '未使用标记';

  @override
  String get pruneDanglingImagesTip => '仅移除悬空镜像。';

  @override
  String get pruneUnusedImagesTip => '同时移除未被任何容器使用的已标记镜像。';

  @override
  String get includeUnusedVolumesTip => '同时移除未被任何容器使用的卷。';

  @override
  String get pruneCommandPreview => '命令预览';

  @override
  String get pruneForceSshTip => '远程执行始终启用 -f，以跳过无法交互的确认提示。';

  @override
  String get pruneVolumes => '清理卷';

  @override
  String get pruneUnusedData => '清理未使用数据';

  @override
  String get pull => '拉取';

  @override
  String get invalidHostFormat => '主机格式无效，仅支持 IPv4、IPv6 和域名字符。';

  @override
  String nameAlreadyExistsFmt(String name) {
    return '「$name」已存在';
  }

  @override
  String get noJumpServerAvailable => '没有可用的跳板服务器。';

  @override
  String get keepForeground => '请将应用保持在前台运行';

  @override
  String get keepStatusWhenErr => '保留上次的服务器状态';

  @override
  String get keepStatusWhenErrTip => '仅限于执行脚本出错';

  @override
  String get keyAuth => '密钥认证';

  @override
  String get lastFailure => '最后失败';

  @override
  String get lastSuccess => '最后成功';

  @override
  String get letterCache => '普通键盘输入';

  @override
  String get letterCacheTip => '开启后，输入内容会经过普通输入法，这样可避免部分系统在终端弹出安全键盘';

  @override
  String get linuxShellTip => '本机终端默认启动的 Shell，留空则使用 /bin/sh。';

  @override
  String get linuxDnsTip => 'DNS 服务器。留空则使用默认设置。';

  @override
  String get linuxMirrorTip => '所选发行版的软件包镜像。留空则使用默认镜像。';

  @override
  String linuxMirrorOf(String distro) {
    return '$distro 镜像';
  }

  @override
  String madeWithLove(String myGithub) {
    return '由 $myGithub 用 ❤️ 制作';
  }

  @override
  String get maxRetryCount => '服务器重连尝试次数上限';

  @override
  String get mirror => '镜像';

  @override
  String get needRestart => '需要重启 App';

  @override
  String get newContainer => '新建容器';

  @override
  String get noConnectionStatsData => '暂无连接统计数据';

  @override
  String get noPrivateKeyTip => '私钥不存在，可能已被删除/配置错误';

  @override
  String get noPromptAgain => '不再提示';

  @override
  String get openLastPath => '打开上次的路径';

  @override
  String get openLastPathTip => '将为每台服务器记录其最后访问路径';

  @override
  String get parseContainerStatsTip => 'Docker 解析占用状态较为缓慢';

  @override
  String get privateKey => '私钥';

  @override
  String privateKeyNotFoundFmt(String keyId) {
    return '未找到私钥 [$keyId]。';
  }

  @override
  String get bmcPowerOnAction => '开机';

  @override
  String get bmcShutdown => '关机';

  @override
  String get bmcForceOff => '强制断电';

  @override
  String get restart => '重启';

  @override
  String get bmcPowerCycle => '冷重启';

  @override
  String bmcPowerConfirm(String server, String resetType) {
    return '要对 $server 执行「$resetType」吗？';
  }

  @override
  String get bmcPowerDone => '电源状态已改变';

  @override
  String get bmcPowerAccepted => '指令已发送，正等待操作系统完成关机或重启。';

  @override
  String get bmcPowerUnsupported => '该服务不支持此类操作';

  @override
  String get bmcUnauthorized => 'BMC 拒绝了这个账号';

  @override
  String get bmcAccountMissing => '此 BMC 未设置账号';

  @override
  String get bmcPowerOn => '已开机';

  @override
  String get bmcPowerOff => '已关机';

  @override
  String get bmcCertRejected => '证书未获信任，请在服务器设置中确认';

  @override
  String get bmcNotAService => '该地址上没有 Redfish 服务';

  @override
  String get bmcNoSystem => '该服务未报告任何系统';

  @override
  String get bmcSensorsTruncated => '只显示了前面若干个传感器';

  @override
  String get bmcMultipleSystems => '仅显示第一个系统';

  @override
  String get bmcTip =>
      'BMC 是主板上的独立管理设备。即使主机已关机或操作系统无响应，它通常仍可访问。配置后，App 可以读取电源状态和硬件传感器。此功能需要 Redfish，大多数 2016 年以后的企业级硬件均支持。';

  @override
  String get bmcCert => '证书';

  @override
  String get bmcCertPinned => '已信任并固定';

  @override
  String get bmcCertUnreviewed => '尚未确认，点击查看证书';

  @override
  String get bmcCertExpired => '已过期。';

  @override
  String get bmcAddrInvalid => 'BMC 地址必须是 URL，例如 https://10.0.0.9';

  @override
  String privateKeyFileUnreadable(String path, String reason) {
    return '无法读取私钥文件 $path：$reason';
  }

  @override
  String get pushToken => '消息推送 Token';

  @override
  String get liveActivity => '实时活动';

  @override
  String get liveActivityTip => '在锁屏和灵动岛上显示终端会话。无需解锁即可看到服务器名称和连接状态。';

  @override
  String get liveActivitySystemDisabled =>
      'iOS 未允许显示。开关位于「设置 › ServerBox › 实时活动」和「设置 › 面容 ID 与密码 › 实时活动」。';

  @override
  String get proxyCommandNeedsLinux =>
      'ProxyCommand 在本机的 Linux 环境中运行，请先安装一个 Linux 系统。';

  @override
  String get pvePasswordRequired => '需要提供 PVE 密码，请在服务器设置中填写。';

  @override
  String get pveOtpRequired => '此 PVE 服务器已启用双因素认证，请输入 OTP 验证码。';

  @override
  String get pveOtpCodeRequired => '请输入 OTP 验证码。';

  @override
  String get pveOtpVerificationFailed => 'OTP 验证失败，请使用最新验证码重试。';

  @override
  String get pveOtpTitle => 'OTP 验证';

  @override
  String get pveOtpLabel => 'OTP 验证码';

  @override
  String get pveInvalidResponseBody => 'PVE 登录返回了无效的响应内容。';

  @override
  String get pveInvalidResponseData => 'PVE 登录响应中缺少有效的 data 字段。';

  @override
  String get pveMissingAuthTicket => 'PVE 登录成功，但未返回认证票据。';

  @override
  String get pveLoadingConnect => '正在连接...';

  @override
  String get pvePassword => 'PVE 密码';

  @override
  String get pvePasswordHint => '使用 SSH 密钥认证时也需要填写';

  @override
  String get read => '读取';

  @override
  String get recentConnections => '最近连接记录';

  @override
  String get rememberPwdInMem => '在内存中记住密码';

  @override
  String get rememberPwdInMemTip => '容器管理、挂起等操作需要使用此密码。';

  @override
  String get remotePath => '远端路径';

  @override
  String rootfsUpdateTip(
    String distro,
    String installed,
    String latest,
    String pm,
  ) {
    return '当前安装的是 $distro $installed，可更新到 $latest。更新会重新下载并替换整个容器，因此 $pm 中的数据会丢失。';
  }

  @override
  String linuxSystemInUse(String name) {
    return '请先关闭 $name 上的终端，再删除';
  }

  @override
  String get rootfsSubtitle => '本机上的 Linux 用户空间';

  @override
  String rootfsInstallTip(String distro, String version, int size) {
    return '下载 $distro $version(约 $size MB)并解压到本机。';
  }

  @override
  String get sameIdServerExist => '已存在 ID 相同的服务器';

  @override
  String get second => '秒';

  @override
  String get serverFilesUnavailableTip =>
      '需通过 SSH 连接此服务器，或安装并启用 Monitor 的文件 API。';

  @override
  String get back => '返回';

  @override
  String get history => '历史';

  @override
  String get homeDir => '主目录';

  @override
  String selected(int count) {
    return '已选 $count 项';
  }

  @override
  String get sendTo => '发送到…';

  @override
  String get serverFuncBtns => '服务器功能按钮';

  @override
  String get serverOrder => '服务器顺序';

  @override
  String get serverOverview => '服务器总览';

  @override
  String get serverOverviewTip => '在服务器列表顶部显示总览，并在打开的服务器上方显示服务器切换栏';

  @override
  String get serverTabEmpty => '还没有服务器';

  @override
  String get serverTabConnBadge => '服务器标签页上显示的连接数';

  @override
  String get serverTabConnBadgeTip => '已连接的服务器数量，例如 2/4。';

  @override
  String get serverTabRequired => '服务器标签不能被移除';

  @override
  String get shareCodeHint => '请将这组数字另行告知接收方；验证码不包含在二维码中。';

  @override
  String get shareCodePrompt => '6 位验证码';

  @override
  String get shareCodeTitle => '一次性验证码';

  @override
  String get shareExpired => '此分享已过期，请让分享方重新生成。';

  @override
  String get shareImportFile => '从分享文件导入';

  @override
  String get shareImportTitle => '导入共享服务器';

  @override
  String get shareIncludesKey => '分享内容包含私钥。';

  @override
  String get shareOmittedBmc => 'BMC 凭据（仅包含地址，不包含账号和密码）。';

  @override
  String get shareOmittedJump => '跳板机（它在本机保存为另一台服务器）。';

  @override
  String get shareOmittedKeyPath => '密钥文件（该路径仅在本机有效）。';

  @override
  String get shareOmittedMissingKey => '私钥（本机密钥库中没有该密钥）。';

  @override
  String get shareOmittedTip => '以下内容未包含，接收方需自行配置：';

  @override
  String get sharePassphraseTip => '此密码用于加密文件。接收方导入服务器时需要输入，且无法找回。';

  @override
  String shareQrTip(int minutes) {
    return '二维码中的连接信息已加密，此分享将在 $minutes 分钟后过期。';
  }

  @override
  String get shareScanQr => '扫描二维码';

  @override
  String shareServerExists(String name) {
    return '本机服务器“$name”已使用此地址。仍要导入吗？';
  }

  @override
  String get shareTooBigForQr => '内容过大，无法生成二维码，请改用文件分享。';

  @override
  String get shareTooNew => '此分享由较新版本的 ServerBox 创建，请升级应用后再打开。';

  @override
  String get shareUnreadable => '不是有效的 ServerBox 分享。';

  @override
  String get shareVia => '分享方式';

  @override
  String get sftpDlPrepare => '准备连接至服务器...';

  @override
  String get sftpEditorTip =>
      '留空则使用 App 内置的文件编辑器。也可以指定编辑器，例如 `vim`（建议根据 `EDITOR` 环境变量自动设置）。';

  @override
  String get sftpRmrDirSummary => '在 SFTP 中使用 `rm -r` 来删除文件夹';

  @override
  String get sftpSSHConnected => 'SFTP 已连接';

  @override
  String get sftpShowFoldersFirst => '文件夹显示在前';

  @override
  String get sftpUnavailableUseScp =>
      '如果这台设备没有 SFTP 子系统（常见于嵌入式设备），请在服务器设置中将文件传输改为 SCP。';

  @override
  String get sshFileTransportTip =>
      '普通设备建议使用 SFTP。如果老旧或嵌入式设备的 SSH 服务没有 SFTP 子系统，请选择 SCP。SCP 需要 `scp` 命令，以及提供 `find`、`stat`、`mv`、`chmod` 等常用文件命令的 shell 环境。';

  @override
  String get specifyDev => '指定设备';

  @override
  String get specifyDevTip => '网络流量默认统计所有设备，可以在这里指定特定设备';

  @override
  String get tempIsCelsiusTip =>
      '开启后，温度值会按摄氏度读取，而不是按千分之一摄氏度读取。仅当温度显示异常时再开启（例如显示 0.1°C，而实际应为 58°C）。';

  @override
  String get diskCountsNetwork => '网络文件系统计入总量';

  @override
  String get diskCountsNetworkTip =>
      'NFS、SMB 等网络挂载始终会列在明细中。它们的容量属于另一台机器，默认不计入磁盘总量。此设置仅在通过 SSH 采集状态时生效；通过 Monitor 采集时，则由 Monitor 自身的设置决定。';

  @override
  String get diskCountsNetworkAgentTip =>
      'NFS、SMB 等网络挂载始终会显示在明细中。它们的容量属于另一台机器，默认不计入磁盘总量。Monitor 记录历史数据和判断磁盘告警时使用的也是此总量。';

  @override
  String spentTime(String time) {
    return '耗时：$time';
  }

  @override
  String get sshConfigFound => '在系统中发现了 SSH 配置。';

  @override
  String get sshConfigImport => 'SSH 配置导入';

  @override
  String get sshConfigImportPermission => '是否允许读取 ~/.ssh/config 并自动导入其中的服务器设置？';

  @override
  String get sshConfigImportTip => '首次创建服务器时提示读取 ~/.ssh/config';

  @override
  String sshHostKeyChangedDesc(String serverName) {
    return '服务器 $serverName 的 SSH 主机密钥已更改。只有确认信任该服务器后，才可继续连接。';
  }

  @override
  String get sshHostKeyType => 'SSH 主机密钥类型';

  @override
  String get sshKnownHostKeys => '已信任的主机';

  @override
  String get sshKnownHostKeysTip => '本 app 已接受的主机密钥';

  @override
  String sshHostKeyNewDesc(String serverName) {
    return '收到了来自 $serverName 的新 SSH 主机密钥。请先核对指纹，再决定是否信任。';
  }

  @override
  String sshHostKeyStoredFingerprint(String fingerprint) {
    return '已存储的指纹：$fingerprint';
  }

  @override
  String get sshVerificationCode => '验证码';

  @override
  String get sshConfigManualSelect => '是否要手动选择 SSH 配置文件？';

  @override
  String get sshConfigPermissionDenied => '由于 macOS 权限限制，无法访问 SSH 配置文件。';

  @override
  String get sshTermHelp =>
      '在终端可滚动时，横向拖动可以选中文字。点击键盘按钮可以开启/关闭键盘。文件图标会打开当前路径 SFTP。剪切板按钮会在有选中文字时复制内容，在未选中并且剪切板有内容时粘贴内容到终端。代码图标会粘贴代码片段到终端并执行。';

  @override
  String get sshVirtualKeyAutoOff => '虚拟按键自动切换';

  @override
  String get supportFmtArgs => '支持以下格式化参数：';

  @override
  String get suspendTip => 'suspend 功能需要 root 权限和 systemd。';

  @override
  String switchTo(String val) {
    return '切换到 $val';
  }

  @override
  String get syncedData => '同步内容';

  @override
  String get syncSecrets => 'sudo 密码与 API 密钥';

  @override
  String get keyPassphrases => '私钥口令';

  @override
  String get syncFiles => '字体、图片与 Skills';

  @override
  String get syncRemoteTooNew => '同步数据来自更高版本的 ServerBox，请更新应用后继续同步。';

  @override
  String get syncPasswordMismatch => '同步数据使用了其他备份密码加密，请输入与其他设备一致的备份密码。';

  @override
  String get syncUnreachable => '无法连接同步服务，请检查网络后重试。';

  @override
  String get termFontSizeTip => '此设置会影响终端大小（宽和高）。可以在终端页面缩放来调整当前会话的字体大小';

  @override
  String get textScalerTip => '1.0 => 100%（原大小），仅作用于服务器页面部分字体，不建议修改。';

  @override
  String get times => '次';

  @override
  String get trySudo => '尝试使用 sudo';

  @override
  String get sudoPromptNotFound => '当前没有 sudo 密码提示。';

  @override
  String get updateServerStatusInterval => '服务器状态刷新间隔';

  @override
  String get useNoPwd => '不使用密码';

  @override
  String get usePodmanByDefault => '默认使用 Podman';

  @override
  String get priority => '优先级';

  @override
  String get used => '已用';

  @override
  String get viewDetails => '查看详情';

  @override
  String get virtKeyHelpIME => '打开/关闭键盘';

  @override
  String get virtKeyHelpSFTP => '在 SFTP 中打开当前路径。';

  @override
  String get virtKeyHelpSnippet => '选择一个代码片段并在当前终端执行。';

  @override
  String get virtKeyHelpTmux => '在 tmux 的 session 和 window 之间切换。';

  @override
  String get virtKeyIntroActions => '快捷操作';

  @override
  String get virtKeyIntroActionsTip => '这些键不输入字符，而是打开对应功能。长按可查看说明。';

  @override
  String get virtKeyIntroCustomizeTip =>
      '在终端设置里可以调整顺序、开启更多键（文件、sudo、F1–F12 等），或隐藏用不到的键。';

  @override
  String get virtKeyIntroModifiers => '修饰键';

  @override
  String get virtKeyIntroModifiersTip => '点一下开启，再按键盘上的字母。开启状态只作用于下一个键。';

  @override
  String get virtKeyIntroNav => '光标移动';

  @override
  String get virtKeyIntroNavTip => '这些键移动光标。长按方向键可连续触发。';

  @override
  String get virtKeyIntroSelect => '终端有内容可滚动时，横向拖动即可选中文字。';

  @override
  String get virtKeyRows => '同时显示的行数';

  @override
  String get virtKeyRowsTip => '超出单页的可横向滑动切换';

  @override
  String get waitConnection => '请等待连接建立';

  @override
  String get wakeLock => '保持唤醒';

  @override
  String get watchNotPaired => '没有已配对的 Apple Watch';

  @override
  String get webdavSettingEmpty => 'WebDav 设置项为空';

  @override
  String get whenOpenApp => '当打开 App 时';

  @override
  String get wolTip => '配置 WOL 后，每次连接服务器时将自动发送唤醒请求';

  @override
  String get write => '写';

  @override
  String get writeScriptFailTip => '写入脚本失败，可能是没有权限/目录不存在等';

  @override
  String get sshPasswordChangeRequiredTip => '密码已过期。请打开终端修改密码，然后更新保存的密码。';

  @override
  String get writeScriptTip =>
      '仅适用于通过 SSH 连接的服务器：连接后，会向 `~/.config/server_box` \n | `/tmp/server_box` 写入脚本来监测系统状态，你可以审查脚本内容。';

  @override
  String get menuGitHubRepository => 'GitHub 仓库';

  @override
  String get podmanDockerEmulationDetected =>
      '检测到 Podman Docker 仿真。请在设置中切换到 Podman。';

  @override
  String get betaTip => '此功能仍在测试阶段，不保证功能可用性。';

  @override
  String get portForward_startPrompt => '添加端口映射规则以开始使用';

  @override
  String get portForward_localHost => '本地主机';

  @override
  String get portForward_localPort => '本地端口';

  @override
  String get portForward_remoteHost => '远端主机';

  @override
  String get portForward_remotePort => '远端端口';

  @override
  String portForward_deleteConfirmFmt(String name) {
    return '删除 $name？';
  }

  @override
  String get sponsor => '赞助';

  @override
  String get sortByJoinTime => '按加入时间';

  @override
  String get tmuxAutoAttach => 'tmux 自动附加';

  @override
  String get tmuxAuto => '自动使用 tmux';

  @override
  String get tmuxAutoTip => '通过 SSH 连接时自动启动或附加 tmux';

  @override
  String get tmuxSessionSelector => '会话选择器';

  @override
  String get tmuxSessionSelectorTip => '连接时显示会话选择器';

  @override
  String get tmuxDefaultSessionName => '默认会话名称';

  @override
  String get tmuxSessionName => '会话名称';

  @override
  String get tmuxNewSession => '新建会话';

  @override
  String get tmuxNewWindow => '新建窗口';

  @override
  String get tmuxNoWindowsFound => '未找到窗口';

  @override
  String tmuxWindowCount(int count) {
    return '$count 个窗口';
  }

  @override
  String get tmuxAttached => '已附加';

  @override
  String get tmuxSkip => '跳过';

  @override
  String get tmuxNotAvailable => 'tmux 不可用';

  @override
  String containerSegmentsMismatch(int count) {
    return '容器响应分段数量异常：$count';
  }

  @override
  String get containerOperationInProgress => '另一个容器操作正在进行中';

  @override
  String processCount(int count) {
    return '$count 个进程';
  }

  @override
  String get processParseUnsupportedOutput => '不支持此进程列表格式。';

  @override
  String get processParseInvalidRows => '部分进程条目无法读取。';

  @override
  String get processParseInvalidWindowsJson => '无法读取 Windows 进程响应。';

  @override
  String get processParseInvalidWindowsRows => '部分 Windows 进程条目无法读取。';

  @override
  String get processKillTargetChanged => '该进程已变化或退出，请刷新后重试。';

  @override
  String get processSearchHint => '名称、用户或 PID';

  @override
  String processShowKernelThreads(int count) {
    return '显示 $count 个内核线程';
  }

  @override
  String get processForceKill => '强制结束';

  @override
  String get processStarted => '启动';

  @override
  String get processThreads => '线程';

  @override
  String get watchServers => '手表上的服务器';

  @override
  String get watchServersTip => '手表独立从 Monitor 获取数据，所以只能选择已配置 Monitor 的服务器。';

  @override
  String get watchNoMonitorServer => '没有服务器配置了 Monitor';

  @override
  String get legacyStatusGoneTitle => '状态链接已失效';

  @override
  String get legacyStatusGoneBody =>
      '旧版 Watch 应用和桌面小组件通过手动填写的 `/status` 接口获取文本状态，因此无法绘制历史曲线。\n\n新版已升级为读取 Monitor 认证接口，支持历史趋势图并与 App 自动同步。只需在 App 中为服务器配置好 Monitor，手表和小组件即可直接使用。';

  @override
  String get services => '服务';

  @override
  String get status => '状态';

  @override
  String get enable => '启用';

  @override
  String get disable => '禁用';

  @override
  String get starting => '启动中';

  @override
  String get stopping => '停止中';

  @override
  String get serviceManagerUnsupported => '不支持的服务管理器';

  @override
  String get serviceManagerUnsupportedTip =>
      '此服务器使用的服务管理器暂未受 ServerBox 支持。目前支持 systemd、procd 和 OpenRC。';

  @override
  String serviceManagerFmt(String manager) {
    return '由 $manager 管理';
  }

  @override
  String get serviceListFailed => '无法列出服务';

  @override
  String get serviceDetailsUnavailable => '部分服务详情不可用';

  @override
  String get serviceDetailsUnavailableTip => '服务列表仍可使用，但服务管理器未返回完整的状态或开机启动信息。';

  @override
  String get systemdUserScopeMissing => '未列出用户 unit';

  @override
  String get systemdUserScopeMissingTip =>
      '当前登录账户未启动 systemd 用户会话总线（user session bus），因此仅显示系统级单元。';

  @override
  String get serviceSearchHint => '单元名';

  @override
  String get serviceNeedsAttention => '需要处理';

  @override
  String serviceOtherUnits(int count) {
    return '其余 $count 个单元';
  }

  @override
  String get serviceUnit => '单元';

  @override
  String get serviceUnitType => '类型';

  @override
  String get serviceScope => '作用域';

  @override
  String get serviceStartup => '开机自启';

  @override
  String serviceUpFor(String duration) {
    return '已运行 $duration';
  }

  @override
  String serviceDownFor(String duration) {
    return '已停止 $duration';
  }

  @override
  String serviceNextIn(String duration) {
    return '下次运行：$duration 后';
  }

  @override
  String serviceStoppedAgo(String duration) {
    return '$duration前停止';
  }

  @override
  String serviceExitStatus(int code) {
    return '退出状态 $code';
  }

  @override
  String get serviceFullJournal => '完整日志';

  @override
  String get serviceUnitFile => '单元文件';

  @override
  String serviceJournalRecent(int count) {
    return '最近 $count 行';
  }

  @override
  String get serviceJournalUnreadable => '当前账户无法读取 journal';

  @override
  String get serverUnreachable => '无法在此服务器上执行命令';

  @override
  String get containerNoRuntime => '未检测到容器运行时';

  @override
  String get containerNoRuntimeTip =>
      '当前服务器上 `docker` 与 `podman` 均无响应。若容器安装在 root 账户下，请在设置中开启「尝试使用 sudo」。';

  @override
  String get containerUnreadable => '无法解析容器运行时返回的数据';

  @override
  String get power => '电源';

  @override
  String get fan => '风扇';

  @override
  String get clockSpeed => '频率';

  @override
  String get vendor => '厂商';

  @override
  String get continueInTerminal => '在终端中继续';

  @override
  String get askAiRiskUnknown => '未判定';

  @override
  String get agentLocalExec => '在本机执行命令';

  @override
  String get agentLocalExecTip => '允许 Agent 在当前设备上执行本地命令，并受权限模式控制';

  @override
  String get agentLocalExecRootfsTip =>
      '仅允许 Agent 在 ServerBox 内置的本地 Linux 容器中执行命令。';

  @override
  String get agentRedact => '发送前遮蔽机密';

  @override
  String macDmgImportedPartly(String path) {
    return '已导入此前安装版本的数据。下载的文件仍保留在 $path。';
  }

  @override
  String get bmcAccount => '账户';

  @override
  String get bmcAccountUnset => '未选择，点击选择或新建';

  @override
  String bmcAccountShared(int count) {
    return '$count 台服务器正在使用';
  }

  @override
  String get bmcAccounts => 'BMC 账户';

  @override
  String get bmcAccountSharedTip => '修改此账户将同步影响所有关联的服务器。';

  @override
  String bmcAccountInUse(int count) {
    return '正被 $count 台服务器使用。删除后这些服务器将保留 BMC 地址，但需重新绑定账户。';
  }

  @override
  String get bmcStaleWrite => 'BMC 配置在保存期间已被其他客户端修改，请刷新后重试。';

  @override
  String get bmcWriteInProgress => '另一个 BMC 写入操作正在进行中。';

  @override
  String get privacyBlur => '后台隐私保护';

  @override
  String get privacyBlurTip => '在多任务界面隐藏应用内容';

  @override
  String get floatReturnToTab => '放回标签页';

  @override
  String get termInFloatWindow => '此终端正在悬浮窗中';

  @override
  String get globeEnabledTip =>
      '根据服务器地址的地理位置，在地球仪上显示服务器。关闭后，服务器页面会隐藏该按钮，并停止所有地理位置查询。';

  @override
  String get geoShardsConsentAttribution =>
      'IP 地理位置数据由 [DB-IP](https://db-ip.com) 提供，采用 CC BY 4.0 许可。';

  @override
  String get geoMissPrivate => '非公网地址';

  @override
  String get geoMissNoData => '无可用位置数据';

  @override
  String get globeGuide => '点击这里，在地球仪上查看服务器及其地址对应的位置。';

  @override
  String get publicIp => '公网 IP';

  @override
  String get geoData => '城市级数据';

  @override
  String get geoDataTip => '下载后所有 IP 归属地查询均在本地离线完成，不会向外部服务发送服务器地址。';

  @override
  String get geoDataMissing => '未下载';

  @override
  String get geoDataUnreachable => '无法获取数据。';

  @override
  String get geoDataRemoveFailed => '无法删除数据。';

  @override
  String geoDataCurrent(String month) {
    return '已经是 $month 的数据。';
  }

  @override
  String geoDataConsent(String download, String disk) {
    return '**下载大小：$download · 本地占用：$disk。** 数据包保存在本机，后续所有地理位置查询均在本地离线完成，不会向外部发送任何服务器地址。\n\n数据库每月更新一次并自动覆盖旧版本，你可随时在设置中删除。';
  }

  @override
  String get benchmark => '性能测试';

  @override
  String get benchmarkNoRuns => '还没有测试记录。';

  @override
  String get benchmarkRunning => '正在测试';

  @override
  String get benchmarkStartFailed => '无法启动测试';

  @override
  String get benchmarkCancelConfirm => '停止此次测试？已测得的部分会丢失。';

  @override
  String get benchmarkDeleteConfirm => '删除此条测试结果？';

  @override
  String get benchmarkNothingSelected => '仅采集系统信息 · 数秒完成';

  @override
  String get benchmarkDiskTip => 'fio · 4K/64K/512K/1M · 2 GB 临时文件';

  @override
  String get benchmarkNetworkTip => 'iperf3 · 公共节点双向测速';

  @override
  String get benchmarkReducedNetwork => '减少测试节点';

  @override
  String benchmarkReducedNetworkTip(String full, String reduced) {
    return '3 节点而非 7 节点 · $full → $reduced';
  }

  @override
  String get benchmarkCpuTip => 'Geekbench 专有程序';

  @override
  String get benchmarkIpInfoTip => 'ip-api.com';

  @override
  String get benchmarkIpInfo => '查询 IP 归属';

  @override
  String get benchmarkPreferBin => '下载 fio 与 iperf3';

  @override
  String get benchmarkPreferBinTip => '从 GitHub 拉取，跳过系统软件包';

  @override
  String get benchmarkWorkDir => '工作目录';

  @override
  String get benchmarkWorkDirTip => '留空默认使用登录账户主目录';

  @override
  String get benchmarkAdvanced => '高级选项';

  @override
  String get benchmarkCompare => '对比';

  @override
  String get benchmarkRerun => '重测';

  @override
  String get benchmarkThroughput => '吞吐';

  @override
  String get benchmarkBlockSize => '块大小';

  @override
  String get benchmarkPeakDisk => '磁盘峰值';

  @override
  String get benchmarkBestDown => '网络下行';

  @override
  String get benchmarkPublicBadge => '结果公开至 geekbench.com';

  @override
  String get benchmarkPlainHttpBadge => '明文 HTTP';

  @override
  String get benchmarkPublic => '已公开';

  @override
  String get benchmarkCopySummary => 'Markdown 摘要';

  @override
  String get benchmarkCopyJson => '原始 JSON';

  @override
  String get benchmarkFilterIssues => '异常';

  @override
  String get benchmarkPickCompare => '选择对比记录';

  @override
  String get benchmarkNoComparable => '需要至少两条已完成的测试记录才能对比。';

  @override
  String benchmarkEstimatedTime(int minutes) {
    return '约 $minutes 分钟';
  }

  @override
  String benchmarkEstimatedTraffic(String size) {
    return '约 $size 流量';
  }

  @override
  String get benchmarkPhaseSystem => '读取系统信息';

  @override
  String get benchmarkPhaseDisk => '测试磁盘';

  @override
  String get benchmarkPhaseNetwork => '测试网络';

  @override
  String get benchmarkPhaseCpu => '测试 CPU';

  @override
  String get benchmarkPhaseDone => '收尾';

  @override
  String get benchmarkResultUnreadable => '此结果无法按 JSON 解析，原始文本见下方。';

  @override
  String get benchmarkViewOnGeekbench => '在 Geekbench 查看';

  @override
  String get benchmarkSingleCore => '单核';

  @override
  String get benchmarkMultiCore => '多核';

  @override
  String get benchmarkIops => 'IOPS';

  @override
  String get benchmarkSend => '上行';

  @override
  String get benchmarkRecv => '下行';

  @override
  String get benchmarkLatency => '延迟';

  @override
  String get benchmarkVirt => '虚拟化';

  @override
  String get benchmarkRawLog => '运行日志';

  @override
  String benchmarkUpstream(String version) {
    return '由 Yet Another Bench Script ($version) 提供';
  }

  @override
  String get benchmarkPhaseStarting => '正在启动';

  @override
  String get benchmarkNoOutputYet =>
      '暂时没有输出。YABS 在输出第一行前会先检查能否访问 google.com 和 icanhazip.com；如果网络屏蔽其中任一站点，可能需要等待数分钟。';

  @override
  String get tagsEmptyTip => '还没有标签，可在此新建或在编辑服务器时添加。';

  @override
  String get benchmarkNoServers => '请先添加服务器，再运行性能测试。';

  @override
  String get schemaTooNewTitle => '数据版本高于当前应用';

  @override
  String schemaTooNewBody(int stored, int supported) {
    return '当前本地数据由更高版本的 ServerBox 创建（存储格式 v$stored），而本版本最高仅支持 v$supported。现有数据完好无损。';
  }

  @override
  String get schemaTooNewReinstall => '请升级到最新版本的 ServerBox 以正常读取全部数据。';

  @override
  String get schemaTooNewPwdRepeat => '再次输入密码';

  @override
  String get schemaTooNewPwdMismatch => '两次输入的密码不一致';

  @override
  String get schemaTooNewWipe => '删除所有数据';

  @override
  String get schemaTooNewWipeConfirm =>
      '本设备上的所有服务器、密钥、代码片段和设置都将被删除，且无法撤销。此前导出的备份将成为仅存的副本。';

  @override
  String get schemaTooNewWipeDone => '数据已删除。请重新打开应用，从头开始。';

  @override
  String get schemaTooNewWipeFailed => '部分数据清理失败。请安装最新版本的 ServerBox 以正常读取数据。';

  @override
  String get systemUsers => '用户';

  @override
  String get userManagerLinuxOnly => '系统用户管理目前仅支持 Linux 服务器。';

  @override
  String get userRegularAccount => '普通用户';

  @override
  String get userCurrentAccount => '当前账户';

  @override
  String get userSystemAccount => '系统账户';

  @override
  String get userUid => 'UID';

  @override
  String get userLoginStatus => '状态';

  @override
  String get userLoginEnabled => '可登录';

  @override
  String get userDetailAccount => '账户';

  @override
  String get userDetailSecurity => '安全';

  @override
  String get userSshKeys => 'SSH 密钥';

  @override
  String get userExpires => '过期';

  @override
  String get userNever => '永不';

  @override
  String get userPasswordSet => '已设置';

  @override
  String get userPasswordLocked => '已锁定';

  @override
  String get userPasswordNone => '无';

  @override
  String get userSuperuser => '超级用户';

  @override
  String get userOpenShell => '打开 Shell';

  @override
  String get userRootChangesWarning => 'root 的改动会立即作用于所有会话。';

  @override
  String get userComment => '备注';

  @override
  String get userPrimaryGroup => '主用户组';

  @override
  String get userSupplementaryGroups => '附加用户组';

  @override
  String get userLoginShell => '登录 Shell';

  @override
  String get userCreateHome => '创建主目录';

  @override
  String get userMoveHome => '路径变化时移动现有主目录';

  @override
  String get userRemoveHome => '删除主目录';

  @override
  String get userPasswordCreateTip => '密码留空将创建一个无法使用密码登录的账户。';

  @override
  String get userPasswordEditTip => '密码留空将保留现有密码。';

  @override
  String funcUnavailableFmt(String func) {
    return '此服务器的连接方式不提供$func。';
  }

  @override
  String get rangeLive => '实时';

  @override
  String get diskIo => '磁盘读写';

  @override
  String get peak => '峰值';

  @override
  String get hardware => '硬件';

  @override
  String get cores => '核心';

  @override
  String get historyNoStored => '仅 Monitor 连接支持持久保存历史记录；当前连接仅展示本次打开应用后采集的数据。';

  @override
  String get noHistoryYet => '还没有采样';

  @override
  String get noData => '无数据';

  @override
  String get from => '起';

  @override
  String get to => '止';

  @override
  String get beyondRetention => '超出此 Monitor 已保存的数据范围';

  @override
  String agentRetentionFmt(String kept) {
    return 'Monitor 的数据保留时间：$kept';
  }

  @override
  String get agentServerTools => '服务器工具';

  @override
  String get agentServerToolsTip =>
      '在服务器上执行命令、读写文件、通过 SSH 连接其他主机，也可以使用 ServerBox 自身的功能。';

  @override
  String get agentTerminalTools => '终端';

  @override
  String get agentTerminalToolsTip => '在终端会话中读取屏幕内容，并在对应服务器上执行命令。';

  @override
  String get agentToolTerminalScreen => '读取屏幕';

  @override
  String get agentProviders => '提供商';

  @override
  String get agentProvidersTip => 'API Key、模型，以及新对话使用的模型';

  @override
  String get agentToolsTip => 'Agent 可以使用的工具，以及 MCP 服务器';

  @override
  String get agentSnippetToolsTip => '查看、创建、编辑和删除代码片段。';

  @override
  String get agentVirtToolsTip => '读取虚拟化标签页已加载的虚拟机和容器。';

  @override
  String get agentBenchmarkToolsTip => '读取性能测试结果；经你批准后运行或停止测试。';

  @override
  String get agentRemoteDesktopToolsTip => '列出远程桌面配置；经你批准后连接或断开。';

  @override
  String get agentSkills => '技能';

  @override
  String get agentSkillsTip => '特定任务的操作说明，可从 GitHub 或链接安装';

  @override
  String get agentPermissions => '权限';

  @override
  String get agentEmptyHint => '询问服务器状态，或让 Agent 协助排查与执行操作。';

  @override
  String get agentTerminalEmptyHint => '可结合当前终端上下文提问，或让 Agent 在此终端中执行命令。';

  @override
  String oldestSampleFmt(String time) {
    return '最早的采样在 $time';
  }

  @override
  String get rangeEndsBeforeItStarts => '结束时间必须晚于开始时间。';

  @override
  String get samples => '采样';

  @override
  String get unavailable => '不可用';

  @override
  String get metricUnavailableTip => '不影响页面其他指标，请在服务器上检查对应采集命令是否可用。';

  @override
  String get waitingFirstSample => '等待第一次采样';

  @override
  String atTimeFmt(String time) {
    return '$time 时';
  }

  @override
  String get stored => '已存储';

  @override
  String lastSampleFmt(String ago) {
    return '最近一次采样：$ago';
  }

  @override
  String staleSinceFmt(String ago, String time) {
    return '当前显示的是 $time（$ago）的数据。';
  }

  @override
  String noDataBeforeFmt(String time) {
    return '$time 之前没有数据';
  }

  @override
  String loadingRangeFmt(String range) {
    return '正在加载 $range…';
  }

  @override
  String noStoredHistoryFor(String metric) {
    return '没有 $metric 的存储历史';
  }

  @override
  String devicesFmt(int count) {
    return '$count 个设备';
  }

  @override
  String devicesBusiestFmt(int count, String name) {
    return '$count 个设备 · 最忙 $name';
  }

  @override
  String devicesPlottedFmt(int plotted, int total) {
    return '$total 个设备中的 $plotted 个';
  }

  @override
  String sensorsHottestFmt(int count, String name) {
    return '$count 个传感器 · 最热 $name';
  }

  @override
  String get oneDeviceAtLeast => '图表至少保留一个设备。';

  @override
  String showAllFmt(int count) {
    return '显示全部 $count 个';
  }

  @override
  String shownOfFmt(int shown, int total, String what) {
    return '$total 个$what中的 $shown 个';
  }

  @override
  String countOfFmt(int count, String what) {
    return '$count 个$what';
  }

  @override
  String get filesystems => '文件系统';

  @override
  String get blockDevices => '块设备';

  @override
  String get notMounted => '未挂载';

  @override
  String get unitDevices => '设备';

  @override
  String get unitBatteries => '电池';

  @override
  String get unitCommands => '命令';

  @override
  String get hottest => '最热';

  @override
  String get oldest => '最久';

  @override
  String get notApplicable => '不适用';

  @override
  String get attributes => '属性';

  @override
  String get powerOnHours => '通电时间';

  @override
  String get powerCycles => '通电次数';

  @override
  String get lifeLeft => '剩余寿命';

  @override
  String get lifetimeWrite => '累计写入';

  @override
  String get lifetimeRead => '累计读取';

  @override
  String get averageErase => '平均擦除次数';

  @override
  String get unsafeShutdowns => '异常断电次数';

  @override
  String get diskAllPassed => '全部 PASSED';

  @override
  String diskWarningFmt(int count) {
    return '$count 个警告';
  }

  @override
  String diskWrongOfFmt(int total, int wrong) {
    return '$total 个设备中的 $wrong 个';
  }

  @override
  String get diskSmartSortedTip => '最差的排在最前';

  @override
  String readAgoFmt(String ago) {
    return '$ago读取';
  }

  @override
  String processesFmt(int count) {
    return '$count 个进程';
  }

  @override
  String diskFailingFmt(int count) {
    return '$count 个异常';
  }

  @override
  String get diskSmartOpenTip => '点按查看该盘的属性';

  @override
  String get cycle => '循环次数';

  @override
  String get window => '窗口';

  @override
  String ofFmt(String total) {
    return '共 $total';
  }

  @override
  String get serverDetailCards => '详情页卡片';

  @override
  String get connection => '连接方式';

  @override
  String get transportNoneOn => '请至少启用一种连接方式。';

  @override
  String get thisDevice => '本机';

  @override
  String get localServerTip =>
      '直接在本机执行采集脚本获取系统状态，不使用 SSH 或 Monitor（原有连接配置仍会保留）。';

  @override
  String get localServerUnsupported =>
      '当前平台不支持添加本机作为服务器（仅支持 Linux、Windows 及 macOS DMG 版）。';

  @override
  String get transportSectionOff => '当前未启用，下方配置将保留以便日后重新开启。';

  @override
  String get monitorAgent => 'Monitor';

  @override
  String get plainHttpEditTip =>
      '密码与监控数据将以明文在网络中传输。仅建议在局域网、Tailscale 等可信网络中开启，或为 Monitor 配置 HTTPS。';

  @override
  String get behaviour => '行为';

  @override
  String get optional => '可选';

  @override
  String get sshAdvanced => 'SSH 高级';

  @override
  String get sshAdvancedTip => '文件传输、Mosh、远端路径、系统类型';

  @override
  String get sshLegacyAlgorithms => '兼容旧版算法';

  @override
  String get appearanceAndPlace => '外观与位置';

  @override
  String get appearanceAndPlaceTip => 'Logo、坐标';

  @override
  String get statusCollection => '状态采集';

  @override
  String get statusCollectionTip => '运行哪些命令、自定义命令、读取哪个设备';

  @override
  String get tagNewHint => '新标签';

  @override
  String tagCreateFmt(String tag) {
    return '新建 #$tag';
  }

  @override
  String get scheduledTasks => '计划任务';

  @override
  String get scheduledTaskLinuxOnly => '计划任务管理目前仅支持 Linux 服务器。';

  @override
  String get scheduledTaskUnavailable => '此服务器上没有可用的 crontab。';

  @override
  String get scheduledTaskPreserveTip => '保存时会保留此 crontab 中的注释、环境变量和无法识别的行。';

  @override
  String get scheduledTaskSchedule => '执行周期';

  @override
  String get scheduledTaskAdd => '添加任务';

  @override
  String get scheduledTaskNextRun => '下次运行';

  @override
  String scheduledTaskNextInFmt(String time) {
    return '$time后';
  }

  @override
  String get scheduledTaskEnabled => '已启用';

  @override
  String get scheduledTaskCommentedOut => '已注释';

  @override
  String scheduledTaskSummaryFmt(int enabled, int total) {
    return '$total 个任务 · $enabled 个已启用';
  }

  @override
  String get scheduledTaskFilterHint => '筛选任务';

  @override
  String get scheduledTaskPreserved => '保留的行';

  @override
  String get scheduledTaskRaw => '原始 crontab';

  @override
  String get scheduledTaskEnableNow => '立即启用';

  @override
  String get scheduledTaskEnableNowTip => '关闭时该行以注释写入。';

  @override
  String scheduledTaskEmptyFmt(String user) {
    return '$user 没有计划任务。在此添加的内容会写入该账户的 crontab。';
  }

  @override
  String get scheduledTaskFieldMinute => '分钟';

  @override
  String get scheduledTaskFieldHour => '小时';

  @override
  String get scheduledTaskFieldDayOfMonth => '日';

  @override
  String get scheduledTaskFieldMonth => '月';

  @override
  String get scheduledTaskFieldDayOfWeek => '星期';

  @override
  String get cronErrScheduleEmpty => '需要填写执行周期。';

  @override
  String get cronErrCommandEmpty => '需要填写命令。';

  @override
  String get cronErrLineBreak => 'crontab 中的一行不能包含换行。';

  @override
  String get cronErrMacro => '宏是一个单词，例如 @reboot。';

  @override
  String get cronErrFieldCount => 'cron 执行周期需要 5 个字段，或 @reboot 这样的宏。';

  @override
  String get cronAtBoot => '开机时';

  @override
  String get cronEveryMin => '每分钟';

  @override
  String cronEveryMinsFmt(int minutes) {
    return '每 $minutes 分钟';
  }

  @override
  String cronHourlyAtFmt(String minute) {
    return '每小时第 $minute 分钟';
  }

  @override
  String cronEveryHoursFmt(int hours) {
    return '每 $hours 小时';
  }

  @override
  String cronEveryHoursAtFmt(int hours, String minute) {
    return '每隔 $hours 小时，在第 $minute 分钟执行';
  }

  @override
  String cronDailyAtFmt(String time) {
    return '每天 $time';
  }

  @override
  String cronWeekdaysAtFmt(String time) {
    return '工作日 $time';
  }

  @override
  String cronWeekdayAtFmt(String day, String time) {
    return '每$day $time';
  }

  @override
  String cronMonthlyAtFmt(int day, String time) {
    return '每月 $day 日 $time';
  }

  @override
  String get monitorSettings => 'Monitor 设置';

  @override
  String get monitorAgentDefault => 'Monitor 默认值';

  @override
  String get monitorNeedsRestart => 'Monitor 重启后生效';

  @override
  String get monitorCollection => '采集';

  @override
  String get extendedInterval => '扩展采集周期';

  @override
  String get idlePause => '无人查看时暂停';

  @override
  String get idlePauseTip =>
      '扩展采集会调用 smartctl、sensors 和 amd-smi。无客户端查看时自动暂停，可避免频繁唤醒机械硬盘。';

  @override
  String get idlePauseThreshold => '闲置判定时长';

  @override
  String get monitorAlerts => '告警';

  @override
  String get monitoringRules => '告警规则';

  @override
  String get ruleMonitorType => '指标';

  @override
  String get ruleThreshold => '阈值';

  @override
  String get ruleMatcher => '匹配对象';

  @override
  String get ruleTip =>
      '指标：cpu / memory / swap / disk / network / temperature。匹配对象：cpu0 指定单核，memory 用 used / free / avail，network 用 rx / tx；disk 和 temperature 忽略此项。阈值：比较符加数值，例如 >=80%、>=70c 或 >10m/s。';

  @override
  String get pushChannels => '通知渠道';

  @override
  String get pushType => '类型';

  @override
  String get pushRate => '发送频率限制';

  @override
  String get pushHeaders => '请求头';

  @override
  String get pushSecretSet => '已保存在 Monitor 中（出于安全原因不回显）';

  @override
  String get pushSecretKeep => '留空则保持不变';

  @override
  String get pushTestTip => '使用当前表单填写的配置立即发送一条测试通知（无需先保存）。';

  @override
  String get pushTestSent => '测试通知已发送';

  @override
  String get pushTestFailed => '测试通知发送失败';

  @override
  String get pushTestMessage => '来自 ServerBox Monitor 的测试通知';

  @override
  String get pushUnknownType =>
      '当前版本的 Monitor 暂不支持此类型的通知渠道。你可在此将其删除，或直接编辑服务器上的 config.toml。';

  @override
  String get pushJsonInvalid => '不是合法的 JSON';

  @override
  String get dataRetention => '数据保留';

  @override
  String get dataRetentionTip => '关闭后 Monitor 将永久保留所有历史数据，数据库体积会持续增长。';

  @override
  String get retentionMetrics => '指标保留';

  @override
  String get retentionAlerts => '告警保留';

  @override
  String get retentionCleanup => '清理执行间隔';

  @override
  String get retentionMaxDbSize => '数据库体积上限';

  @override
  String get corsOrigins => 'CORS 允许来源';

  @override
  String get corsOriginsTip => '允许浏览器面板从哪些来源调用此 Monitor。留空表示仅同源。';

  @override
  String get monitorNoRemoteAccess =>
      '此 Monitor 拒绝通过明文 HTTP 执行监控以外的操作。请改用 HTTPS 连接，或在 Monitor（[remote_access] allow_insecure）和本 App 中同时允许 HTTP。';

  @override
  String get monitorAgentTooOld =>
      '此 Monitor 版本过旧，当前版本的 ServerBox 已不再支持。请在服务器上更新 Monitor。';

  @override
  String get monitorClientTooOld => '此 Monitor 已不再支持当前版本的 ServerBox。请更新 App。';

  @override
  String get alerts => '告警';

  @override
  String get online => '在线';

  @override
  String get densityCards => '卡片';

  @override
  String get densityRows => '列表';

  @override
  String get densityGrid => '方块';

  @override
  String get statusLayoutStyle => '排版风格';

  @override
  String get layoutStyleBento => '分块仪表';

  @override
  String get layoutStyleCrisp => '极简留白';

  @override
  String get connect => '连接';

  @override
  String get disconnect => '断开';

  @override
  String get searchServerTip => '按服务器名称或地址搜索';

  @override
  String get addServerTip => '手动填写连接信息、扫描二维码，或导入他人分享的配置文件。';

  @override
  String get move => '移动';

  @override
  String get moveToTop => '移到最前';

  @override
  String get moveToBottom => '移到最后';

  @override
  String get groupByTag => '按标签分组';

  @override
  String get connecting => '连接中…';

  @override
  String get authShort => '认证';

  @override
  String get remoteDesktopFitToWindow => '适合窗口';

  @override
  String get remoteDesktopActualSize => '实际大小';

  @override
  String get remoteDesktopZoom => '缩放';

  @override
  String get remoteDesktopViewOnly => '仅查看';

  @override
  String get remoteDesktopDisableViewOnly => '关闭仅查看';

  @override
  String get remoteDesktopSendClipboardText => '发送剪贴板文本';

  @override
  String get remoteDesktopShowKeyboard => '显示键盘';

  @override
  String get remoteDesktopMoreControls => '更多控制';

  @override
  String get remoteDesktopUseDirectPointer => '使用直接指针';

  @override
  String get remoteDesktopUseTouchpadPointer => '使用触控板指针';

  @override
  String get remoteDesktopSendCtrlAltDelete => '发送 Ctrl+Alt+Delete';

  @override
  String get remoteDesktopReconnect => '重新连接';

  @override
  String get remoteDesktopFullScreen => '全屏';

  @override
  String get remoteDesktopExitFullScreen => '退出全屏';

  @override
  String get remoteDesktopCloseSession => '关闭会话';

  @override
  String get remoteDesktopConnected => '已连接';

  @override
  String get remoteDesktopConnecting => '正在连接';

  @override
  String get remoteDesktopReconnecting => '正在重新连接';

  @override
  String get remoteDesktopDisconnected => '已断开连接';

  @override
  String get remoteDesktopGuideTouch => '触控板';

  @override
  String get remoteDesktopGuideTouchTip =>
      '单指像触控板一样移动指针，轻点即单击。双指轻点为右键，双指拖动为滚动，双指捏合为缩放。轻点两下且第二下不松手，即可拖动。';

  @override
  String get remoteDesktopGuideKeyboardTip => '打开屏幕键盘，输入的内容会发送到远程桌面。';

  @override
  String get remoteDesktopGuideViewOnlyTip => '停止发送指针和按键，只查看画面，不会误点。';

  @override
  String get remoteDesktopGuideMoreTip =>
      'Ctrl+Alt+Delete、重新连接以及工具栏放不下的控制项都在这里。工具栏空间充足时，全屏按钮会直接显示在工具栏上。';

  @override
  String get remoteDesktopVncClipboardLatin1Only => 'VNC 剪贴板仅支持 Latin-1 文本。';

  @override
  String get remoteDesktopAddProfile => '添加配置';

  @override
  String get remoteDesktopNoProfiles => '暂无远程桌面配置';

  @override
  String get remoteDesktopAdd => '添加远程桌面';

  @override
  String get remoteDesktopEdit => '编辑远程桌面';

  @override
  String get remoteDesktopDomain => '域（可选）';

  @override
  String get remoteDesktopPassword => '密码（可选）';

  @override
  String get remoteDesktopSavePassword => '保存密码';

  @override
  String get remoteDesktopSavePasswordTip => '保存在加密数据库中。备份会包含已保存的密码，并始终加密。';

  @override
  String get remoteDesktopShareSession => '共享会话';

  @override
  String get remoteDesktopProtocol => '协议';

  @override
  String get remoteDesktopUniqueName => '此服务器的配置名称不能重复。';

  @override
  String get remoteDesktopNameRequired => '请输入配置名称。';

  @override
  String get remoteDesktopHostRequired => '请输入目标主机。';

  @override
  String get remoteDesktopPortRequired => '请输入有效的端口。';

  @override
  String get remoteDesktopUsernameRequired => '请输入 RDP 用户名。';

  @override
  String get remoteDesktopNameInvalid => '配置名称最多 64 个字符，不能换行。';

  @override
  String get remoteDesktopHostInvalid => '目标主机不能包含空格或换行。';

  @override
  String get remoteDesktopProtocolInvalid => '不支持的协议。';

  @override
  String get remoteDesktopCredentialInvalid => '用户名和域最多 256 个字符，不能换行。';

  @override
  String get remoteDesktopVncPasswordHint => '传统 VNC 仅使用前 8 个字符';

  @override
  String get remoteDesktopVncPasswordAscii => '传统 VNC 密码只能包含 ASCII 字符。';

  @override
  String get remoteDesktopCertificateRequired => '需要确认证书';

  @override
  String get remoteDesktopWaiting => '正在等待桌面…';

  @override
  String get remoteDesktopFailStandardRdpSecurityOnly =>
      '服务器仅提供 Standard RDP Security（RC4），不受支持。请在 xrdp.ini 中设置 security_layer=tls（或 negotiate），并确保 xrdp 能读取其 TLS 证书。';

  @override
  String get remoteDesktopFailServerCertificateMissing =>
      '服务器没有 TLS 证书。请在服务器上安装证书；xrdp 请在 xrdp.ini 中设置 certificate 和 key_file。';

  @override
  String get remoteDesktopFailClientCertificateRequired =>
      '服务器要求客户端证书（智能卡登录），不受支持。';

  @override
  String get remoteDesktopFailWrongCredentials => '用户名或密码错误。';

  @override
  String get remoteDesktopFailAccountLockedOut => '账户已被锁定。请稍后再试，或请管理员解锁。';

  @override
  String get remoteDesktopFailAccountDisabled => '账户已被禁用。';

  @override
  String get remoteDesktopFailAccountExpired => '账户已过期。';

  @override
  String get remoteDesktopFailPasswordExpired => '密码已过期或必须修改。请先在服务器上修改密码。';

  @override
  String get remoteDesktopFailLogonRestricted =>
      '该账户在此时间或从此设备不允许登录，或其空密码不允许远程登录。';

  @override
  String get remoteDesktopFailRemoteLogonDenied =>
      '该账户不允许通过远程桌面登录。请在服务器上将其加入 Remote Desktop Users 组。';

  @override
  String get remoteDesktopFailFreshCredentialsRequired =>
      '服务器不接受已保存的凭据。请重新输入密码。';

  @override
  String get remoteDesktopFailIdleTimeout => '会话因达到服务器的空闲时间限制而断开。';

  @override
  String get remoteDesktopFailSessionTimeLimit => '会话已达到服务器的时间限制。';

  @override
  String get remoteDesktopFailReplacedByOtherConnection => '另一个连接接管了此会话。';

  @override
  String get remoteDesktopFailDisconnectedOnServer => '会话在服务器上被断开。';

  @override
  String get remoteDesktopFailLoggedOffByAdministrator => '管理员注销了此会话。';

  @override
  String get remoteDesktopFailLoggedOff => '会话已注销。';

  @override
  String get remoteDesktopFailServerShutdown => '服务器正在关机。';

  @override
  String get remoteDesktopFailServerReboot => '服务器正在重启。';

  @override
  String get remoteDesktopFailServerDeniedConnection => '服务器拒绝了连接。';

  @override
  String get remoteDesktopFailLicensingFailed =>
      '服务器的远程桌面授权失败。请检查其许可证服务器和客户端访问许可证（CAL）。';

  @override
  String get remoteDesktopFailVncSecurityUnsupported =>
      'VNC 服务器未提供受支持的安全类型；仅支持 VNC 密码或无认证。TigerVNC 请设置 SecurityTypes=VncAuth。';

  @override
  String get remoteDesktopFailPasswordRequired => 'VNC 服务器需要密码。';

  @override
  String get tcpTargetUnreachable => '服务器无法连接到此地址。请检查服务是否在运行并监听该端口。';

  @override
  String get sshTcpForwardingProhibited =>
      'SSH 服务器拒绝转发此连接。请检查其 sshd_config 中的 AllowTcpForwarding 和 PermitOpen，以及 authorized_keys 中该密钥的 no-port-forwarding 或 permitopen 选项。';

  @override
  String get monitorRelayForbidden =>
      'Monitor 拒绝了此连接：密码已变更，或未允许通过明文 HTTP 执行此操作。请重新验证密码或改用 HTTPS。';

  @override
  String get remoteDesktopCertificateChanged => '远程桌面证书已更改';

  @override
  String get remoteDesktopTrustCertificate => '是否信任此证书？';

  @override
  String get remoteDesktopCertificateChangedTip =>
      '证书指纹与保存的值不一致。替换信任前，请核实新的指纹。';

  @override
  String get remoteDesktopCertificateUnverifiedTip =>
      '系统无法验证此证书。继续前，请核实其 SHA-256 指纹。';

  @override
  String get remoteDesktopReplaceTrust => '替换信任';

  @override
  String get remoteDesktopTrustReconnect => '信任并重新连接';

  @override
  String get certTrust => '信任';

  @override
  String remoteDesktopDeleteProfile(String name) {
    return '是否删除远程桌面配置“$name”？';
  }

  @override
  String remoteDesktopReconnectAttempt(int attempt) {
    return '正在重新连接（$attempt/3）…';
  }

  @override
  String remoteDesktopPreviousCertificate(String fingerprint) {
    return '此前信任的指纹\n$fingerprint';
  }

  @override
  String remoteDesktopCertificateSubject(String subject) {
    return '主题：$subject';
  }

  @override
  String remoteDesktopCertificateIssuer(String issuer) {
    return '颁发者：$issuer';
  }

  @override
  String remoteDesktopCertificateValidity(String start, String end) {
    return '有效期：$start – $end';
  }

  @override
  String get pveAuthToken => 'API 令牌';

  @override
  String get pveVersionLow => '当前该功能处于测试阶段，仅在 PVE 8+ 上测试过，请谨慎使用';

  @override
  String get pveTokenId => '令牌 ID';

  @override
  String get pveTokenSecret => '令牌密钥';

  @override
  String get pveTokenTip =>
      '在 PVE 的 数据中心 → 权限 → API Tokens 中创建。需要在要显示的路径上具有 VM.Audit、VM.PowerMgmt、VM.Console、VM.Snapshot、VM.Snapshot.Rollback、Datastore.Audit 和 Sys.Audit 权限；如果启用了权限分离，需要把这些权限授予 token 本身。';

  @override
  String pveTokenNoPrivileges(String account, String command) {
    return 'token $account 在这台主机上没有任何可见的资源。开启了权限分离的 token 不继承其用户的权限，需要单独授权。在 PVE 主机上执行：\n$command\n或者取消该 token 的“权限分离”。';
  }

  @override
  String pveUserNoPrivileges(String account, String command) {
    return '$account 在这台主机上没有任何可见的资源。在 PVE 主机上为它授权：\n$command';
  }

  @override
  String get pveTokenIdInvalid => 'Token ID 的格式应为 user@realm!tokenid';

  @override
  String get pvePasswordAuthTip =>
      '以 SSH 用户身份在 PAM realm 登录，使用 SSH 密码；SSH 使用 key 时使用下方的 PVE 密码。需要时会要求输入两步验证码。';

  @override
  String get pveCertUnpinned => '尚未确认。除非证书由受信任的 CA 签发，下次连接时会显示证书以供确认。';

  @override
  String get pveCertForget => '忘记证书';

  @override
  String get pveCertForgetTip => '下次连接时会再次显示 PVE 证书以供确认。';

  @override
  String get virtualization => '虚拟化';

  @override
  String get virtGuests => '虚拟机';

  @override
  String get virtHosts => '宿主机';

  @override
  String get virtCheckServer => '检查此服务器';

  @override
  String get virtCheckAll => '检查所有服务器';

  @override
  String get virtProbeNotChecked => '尚未检查';

  @override
  String get virtProbeAbsent => '不是宿主机';

  @override
  String virtProbeContainer(String kind) {
    return '$kind 容器';
  }

  @override
  String get virtProbeContainerTip =>
      '当前服务器本身运行在容器内，无法作为虚拟化宿主机。请连接其所在的物理宿主机进行管理。';

  @override
  String get virtProbePve => 'PVE，未配置';

  @override
  String virtPveSetupTip(String version) {
    return '这台服务器运行着 $version。在服务器设置里填写 API 访问信息（推荐使用 API token）后，即可在这里管理其中的虚拟机和容器。';
  }

  @override
  String get virtNoHosts => '没有虚拟化宿主机';

  @override
  String get virtNoHostsTip =>
      '配置了 Proxmox VE API 的服务器，或安装了 virsh 的服务器会自动识别为宿主机；你也可以在宿主机列表中手动检测其他服务器。';

  @override
  String get virtNoGuests => '没有虚拟机或容器';

  @override
  String get virtPaused => '已暂停';

  @override
  String get virtStarting => '正在启动…';

  @override
  String get virtStopping => '正在关机…';

  @override
  String get virtRebooting => '正在重启…';

  @override
  String get virtMigrating => '正在迁移…';

  @override
  String get virtBackingUp => '正在备份…';

  @override
  String get virtResume => '恢复';

  @override
  String get virtOverview => '概览';

  @override
  String get virtConsole => '控制台';

  @override
  String get virtConsoleNone => '此虚拟机没有可用的控制台';

  @override
  String get virtConsoleGraphical => '图形';

  @override
  String get virtVncPasswordNeeded => '此控制台需要密码';

  @override
  String get virtConsoleSerialTip =>
      '在宿主机上用 virsh 打开虚拟机的串口控制台。断开连接或按 Ctrl+] 可返回宿主机的 shell。';

  @override
  String virtConsoleVia(String transport) {
    return '经 $transport';
  }

  @override
  String get virtConsoleEnterTip => '没有输出？按 Enter';

  @override
  String virtConsoleAutoEnter(int seconds) {
    return '$seconds 秒后自动按 Enter 唤出提示符';
  }

  @override
  String get virtConsoleEnterNow => '立即发送';

  @override
  String get virtOffTip => '启动后在这里显示实时 CPU、内存、磁盘和网络。';

  @override
  String get virtAllocated => '已分配';

  @override
  String virtRunningCount(int running, int total) {
    return '$running 运行 · 共 $total 台';
  }

  @override
  String get virtTemplate => '模板';

  @override
  String get virtAutostart => '随宿主机启动';

  @override
  String get virtErrUnreachable => '无法连接到此宿主机';

  @override
  String get virtErrNotConfigured => '此服务器的 PVE 设置不完整';

  @override
  String get virtErrNotConfiguredTip => '请在服务器设置中检查地址，以及密码或 API token。';

  @override
  String get virtErrAuthFailed => '宿主机拒绝了登录';

  @override
  String get virtErrCertUnconfirmed => '请确认宿主机的证书';

  @override
  String get virtErrCertChanged => '宿主机的证书已更改';

  @override
  String get virtErrRelayNotGranted => '当前连接不允许通过 Monitor 转发 TCP 流量';

  @override
  String get virtErrExecNotGranted => '当前连接不允许通过 Monitor 执行命令';

  @override
  String get virtErrNotInstalled => '此服务器上未安装 virsh';

  @override
  String get virtErrServerRemoved => '该服务器已被删除';

  @override
  String get virtErrSudoRequired => 'sudo 需要密码才能访问 libvirt';

  @override
  String get virtErrSudoRejected => 'sudo 拒绝了该密码';

  @override
  String get virtErrInvalidResponse => '宿主机返回了无法识别的内容';

  @override
  String get virtErrActionFailed => '宿主机拒绝了该操作';

  @override
  String get remoteSessionIdleTimeout => '离开后自动关闭';

  @override
  String get remoteSessionIdleTimeoutTip =>
      '离开远程桌面或虚拟机控制台后，连接会保持一段时间。关闭前会显示提示，你可以在 10 秒内选择继续保持连接。';

  @override
  String get remoteSessionKeepAlive => '保持连接';

  @override
  String get remoteSessionClosedAway => '已因空闲关闭';

  @override
  String remoteSessionClosingIn(int seconds) {
    return '$seconds 秒后关闭';
  }

  @override
  String get virtSnapshots => '快照';

  @override
  String get virtSnapshotCreate => '创建快照';

  @override
  String get virtSnapshotNone => '还没有快照';

  @override
  String get virtSnapshotWithMemory => '磁盘和内存';

  @override
  String get virtSnapshotDiskOnly => '仅磁盘';

  @override
  String get virtSnapshotParent => '父快照';

  @override
  String get virtSnapshotRevert => '恢复到此快照';

  @override
  String get virtSnapshotMemory => '包含内存状态';

  @override
  String get virtSnapshotMemoryTip => '恢复后回到这一刻的运行状态。';

  @override
  String get virtSnapshotMemoryAlways => '在此宿主机上，运行中的虚拟机快照总是包含内存。';

  @override
  String get virtSnapshotMemoryOff => '虚拟机未运行，只能保存磁盘。';

  @override
  String get virtSnapshotNameInvalid => '以字母开头，之后只能是字母、数字、- 或 _，长度 2 到 40。';

  @override
  String get virtSnapshotNameTaken => '已有同名快照。';

  @override
  String get virtSnapshotRevertTip => '恢复会丢弃快照之后的所有改动。';

  @override
  String virtSnapshotRevertAsk(String guest, String snapshot) {
    return '将 $guest 恢复到 $snapshot？此后的所有改动都会丢失。';
  }

  @override
  String virtSnapshotRevertStops(String guest) {
    return '此快照不含内存：$guest 将被停止。';
  }

  @override
  String get virtSnapshotStartAfter => '恢复后启动';

  @override
  String get virtVolumes => '卷';

  @override
  String get virtNoPools => '没有存储池';

  @override
  String get virtNoNetworks => '没有网络';

  @override
  String get virtPoolInactive => '存储池未激活，无法列出其中的卷。';

  @override
  String get virtShared => '节点间共享';

  @override
  String get virtBackingFile => '后备文件';

  @override
  String get virtNetIsolated => '隔离';

  @override
  String get virtNetBridged => '桥接';

  @override
  String get virtNetRouted => '路由';

  @override
  String get virtBridge => '网桥';

  @override
  String get virtPorts => '端口';

  @override
  String get virtAttachedGuests => '已连接的虚拟机';

  @override
  String get virtNoAttachedGuests => '没有虚拟机连接到此网络';

  @override
  String get virtCreateVm => '新建虚拟机';

  @override
  String get virtCreateLxc => '新建容器';

  @override
  String get virtCreateGuest => '新建虚拟机或容器';

  @override
  String get virtKindVm => '虚拟机';

  @override
  String get virtKindLxc => '容器';

  @override
  String get virtHostname => '主机名';

  @override
  String get virtInstallMedia => '安装介质';

  @override
  String get virtNoIsos => '这台主机上没有 ISO 镜像';

  @override
  String get virtNoTemplates => '这台主机上没有容器模板。可以在 PVE 中存储的 CT 模板里下载。';

  @override
  String get virtNoDiskStorage => '该主机上没有可用于创建新磁盘的存储池';

  @override
  String get virtStartAfterCreate => '创建后启动';

  @override
  String get virtUnprivileged => '非特权容器';

  @override
  String get virtUnprivilegedTip => '容器内的 root 对应宿主机上的普通用户。';

  @override
  String get virtSshKeys => 'SSH 公钥';

  @override
  String get virtCredentialsTip => 'root 密码、SSH 公钥，或两者都设置。';

  @override
  String virtCreated(String name) {
    return '已创建 $name';
  }

  @override
  String virtCreatedNotStarted(String name) {
    return '已创建 $name，但未能启动';
  }

  @override
  String get virtErrExists => '同名的虚拟机或磁盘已存在';

  @override
  String get virtCreateNameInvalidLibvirt =>
      '字母、数字、.、_ 和 -，以字母或数字开头，最多 63 个字符。';

  @override
  String get virtCreateNameInvalidPve => '字母、数字和 -，各段之间用点分隔，最多 63 个字符。';

  @override
  String get virtCreateNameTaken => '已有同名虚拟机。';

  @override
  String get virtCreateVmidTaken => '这个 VMID 已被占用。';

  @override
  String get virtCreateCoresInvalid => '超出了这台主机允许的核心数。';

  @override
  String get virtCreateMemoryInvalid => '可用内存不足。';

  @override
  String get virtCreateStorageMissing => '请选择磁盘的存放位置。';

  @override
  String get virtCreateDiskInvalid => '范围为 1 GiB 到 64 TiB。';

  @override
  String get virtCreateTemplateMissing => '选择一个模板。';

  @override
  String get virtCreateCredentialsMissing => '请设置 root 密码或 SSH 公钥。';

  @override
  String virtCreatePasswordShort(int min) {
    return '至少 $min 个字符。';
  }

  @override
  String get virtCreateSshKeysInvalid => '每行一个 OpenSSH 公钥。';

  @override
  String get virtDeleteDisks => '同时删除磁盘卷';

  @override
  String get virtDeleteDisksPve => '虚拟机的磁盘将一并删除，ISO 安装介质会保留。';

  @override
  String virtDeleted(String name) {
    return '已删除 $name';
  }

  @override
  String get pveTokenTipCreate =>
      '创建和删除虚拟机还需要 VM.Allocate、VM.Config.*、Datastore.AllocateSpace 和 SDN.Use。';

  @override
  String get pveTokenTipHardware =>
      '编辑硬件需要 VM.Config.CPU、VM.Config.Memory、VM.Config.Disk、VM.Config.CDROM、VM.Config.Network 和 VM.Config.Options；添加磁盘和网卡还需要 Datastore.AllocateSpace 和 SDN.Use。修改显卡以及 USB、PCI 设备还需要 VM.Config.HWType；通过资源映射直通设备需要该映射的 Mapping.Use，列出映射需要 Mapping.Audit。';

  @override
  String get pveTokenTipBackup =>
      '克隆需要 VM.Clone，备份与还原需要 VM.Backup，转为模板需要 VM.Allocate；备份任务还需要 Sys.Audit 才能读取，以及在 / 上的 Sys.Modify 才能新建、编辑和删除；副本或备份存放的存储上还需要 Datastore.AllocateSpace。';

  @override
  String get virtErrConflict => '已在别处修改';

  @override
  String get virtErrConflictTip => '该配置在读取后已被其他操作修改，本次更改未保存。现已刷新为最新配置，请确认后重试。';

  @override
  String get virtHardware => '硬件';

  @override
  String get virtHwAddDisk => '添加磁盘';

  @override
  String get virtHwAddMount => '添加挂载点';

  @override
  String get virtHwAddNic => '添加网卡';

  @override
  String get virtHwAppliesOnRestart => '已保存，将在下次启动时生效。';

  @override
  String get virtHwAutostart => '随宿主机开机自启';

  @override
  String get virtHwAutostartPve => 'onboot · 按 VMID 顺序启动';

  @override
  String get virtHwBalloonLibvirt => '当前内存';

  @override
  String get virtHwBalloonNote => '允许宿主机在内存紧张时回收虚拟机的空闲内存';

  @override
  String get virtHwBoot => '引导';

  @override
  String get virtHwBootOrder => '启动顺序';

  @override
  String get virtHwBootTip => '用箭头调整顺序；点按设备可切换是否从它启动。';

  @override
  String get virtHwCdrom => '光驱';

  @override
  String get virtHwConfigFile => '配置文件';

  @override
  String get virtHwCores => '核心';

  @override
  String get virtHwCpuTypeDefault => '默认';

  @override
  String get virtHwDeleteVolume => '同时删除卷';

  @override
  String get virtHwDetach => '分离';

  @override
  String get virtHwDiskHotplug => '支持热插拔，运行中也能添加';

  @override
  String get virtHwDisksLxc => '根磁盘与挂载点';

  @override
  String get virtHwEject => '弹出';

  @override
  String get virtHwEmpty => '无介质';

  @override
  String get virtHwFirewall => '防火墙';

  @override
  String virtHwFree(String size) {
    return '可用 $size';
  }

  @override
  String get virtHwGrow => '扩容';

  @override
  String get virtHwGrowNote => '只能在原容量上扩容。';

  @override
  String get virtHwGrowNoteRunning => '只能在原容量上扩容。运行中扩容后需在系统内扩展分区。';

  @override
  String get virtHwGuestUsed => '系统内已用';

  @override
  String virtHwHostCpus(int threads, int allocated) {
    return '宿主机 $threads 线程 · 已分配 $allocated';
  }

  @override
  String virtHwHostMem(String total, String allocated) {
    return '宿主机 $total · 已分配 $allocated';
  }

  @override
  String get virtHwHotplugNow => '支持热插拔，运行中立即生效。';

  @override
  String get virtHwIssueBootEmpty => '至少勾选一个设备';

  @override
  String virtHwIssueCpuCount(int max) {
    return 'vCPU 总数须在 1 到 $max 之间';
  }

  @override
  String get virtHwIssueCpuOnline => '在线 vCPU 须在 1 到总数之间';

  @override
  String get virtHwIssueDiskShrink => '须大于当前大小：磁盘只能扩大';

  @override
  String get virtHwIssueDiskSize => '须在 1 到 65536 GiB 之间';

  @override
  String virtHwIssueMemory(int min, int max) {
    return '须在 $min 到 $max MiB 之间';
  }

  @override
  String get virtHwIssueMemoryMin => '不能超过内存';

  @override
  String get virtHwIssueMountPoint => '须为绝对路径，如 /data';

  @override
  String get virtHwIssueStorageSpace => '超出了存储的可用空间';

  @override
  String get virtHwLater => '重启后生效';

  @override
  String get virtHwLess => '减少';

  @override
  String get virtHwLinkDown => '已断开';

  @override
  String get virtHwLinkNote => '断开后系统内会显示网线已拔出，无需重启';

  @override
  String get virtHwLinkUp => '已连接';

  @override
  String get virtHwMac => 'MAC 地址';

  @override
  String get virtHwModel => '型号';

  @override
  String get virtHwMore => '增加';

  @override
  String get virtHwMountFromPool => '挂载点直接从存储池分配';

  @override
  String get virtHwMountPoint => '挂载点';

  @override
  String get virtHwMoveDown => '下移';

  @override
  String get virtHwMoveUp => '上移';

  @override
  String get virtHwNewDisk => '新磁盘';

  @override
  String get virtHwNewMount => '新挂载点';

  @override
  String get virtHwNewNic => '新网卡';

  @override
  String get virtHwNicHotplug => 'virtio 网卡支持热插拔';

  @override
  String get virtHwNics => '网卡';

  @override
  String get virtHwNoMedia => '无介质';

  @override
  String get virtHwNoNetworks => '没有可用的网络或网桥';

  @override
  String get virtHwNoStorage => '没有可存放磁盘的存储';

  @override
  String get virtHwOnline => '在线 vCPU';

  @override
  String get virtHwPendingBanner => '部分硬件更改在重启后生效';

  @override
  String get virtHwPickNet => '选择网络';

  @override
  String get virtHwPickPool => '选择存储池和容量';

  @override
  String get virtHwProcessor => '处理器';

  @override
  String get virtHwRemove => '移除';

  @override
  String get virtHwRemoveCdrom => '移除光驱';

  @override
  String virtHwRemoveDiskAsk(String disk, String guest) {
    return '从 $guest 移除 $disk？';
  }

  @override
  String virtHwRemoveNicAsk(String nic, String guest) {
    return '从 $guest 移除 $nic？';
  }

  @override
  String get virtHwResources => '资源';

  @override
  String get virtHwRestartNow => '立即重启';

  @override
  String get virtHwRevert => '撤销';

  @override
  String get virtHwRevertAll => '全部撤销';

  @override
  String get virtSetRenameStopped => 'libvirt 仅支持在虚拟机关机状态下重命名。';

  @override
  String virtSetIssueDescription(int max) {
    return '最多 $max 字节（UTF-8），且不能包含控制字符。';
  }

  @override
  String get virtSetManualStart => '手动启动';

  @override
  String get virtSetProtection => '保护';

  @override
  String get virtSetProtectionNote => '禁止删除虚拟机和修改磁盘';

  @override
  String get virtSetIrreversible => '不可撤销';

  @override
  String get virtSetDeleteStopFirst => '先关机再删除。';

  @override
  String get virtSetDeleteProtected => '该虚拟机已开启保护，请先在「常规」设置中关闭保护。';

  @override
  String get virtSetDeleteAgain => '再点一次确认';

  @override
  String virtSetDeleteConfirm(String name) {
    return '确认删除 $name';
  }

  @override
  String get virtSetDeleteVm => '删除虚拟机';

  @override
  String get virtSetDeleteLxc => '删除容器';

  @override
  String get virtHwSockets => '插槽';

  @override
  String get virtHwSource => '源';

  @override
  String get virtHwSwap => '交换空间';

  @override
  String get virtHwTopology => '插槽 × 核心';

  @override
  String virtHwTopologyValue(int sockets, int cores, int threads) {
    return '$sockets 插槽 × $cores 核 × $threads 线程';
  }

  @override
  String virtHwTotal(String size) {
    return '$size 总计';
  }

  @override
  String get virtHwVolumeKept =>
      '已移除磁盘配置，但运行中的虚拟机仍在使用该磁盘，因此暂时保留对应的卷。虚拟机下次启动时，该卷会被分离。';

  @override
  String get virtHwBus => '总线';

  @override
  String get virtHwCache => '缓存';

  @override
  String get virtHwBusStopped => '关机后才能更换总线。';

  @override
  String get virtHwMacGenerate => '生成';

  @override
  String get virtHwIssueMac => '须为单播 MAC 地址，如 52:54:00:12:34:56';

  @override
  String get virtHwIssueStopFirst => '先关机';

  @override
  String get virtHwIssueStorageMissing => '先选择存放的存储';

  @override
  String get virtHwIssueDevice => '先选择一个设备';

  @override
  String get virtHwDevices => '光驱与直通';

  @override
  String get virtHwDevicesEmpty => 'USB 与 PCI 直通、光驱、TPM';

  @override
  String get virtHwAddDevice => '添加设备';

  @override
  String get virtHwNewDevice => '新设备';

  @override
  String get virtHwUsbHotplug => 'USB 直通支持热插拔。';

  @override
  String get virtHwPci => 'PCI 直通';

  @override
  String get virtHwIommuOffTitle => '宿主机没有开启 IOMMU';

  @override
  String get virtHwIommuOffBody =>
      '先在宿主机 BIOS 中开启 VT-d 或 AMD-Vi，并在内核中启用 IOMMU。在此之前，添加了 PCI 设备的虚拟机无法启动。';

  @override
  String get virtHwPciTitle => '需要宿主机开启 IOMMU';

  @override
  String get virtHwPciBody => '直通后该设备不能再给宿主机使用，虚拟机也不能在线迁移。';

  @override
  String virtHwIommuGroup(int group) {
    return 'IOMMU 组 $group';
  }

  @override
  String virtHwIommuShared(int count) {
    return '同一 IOMMU 组共 $count 个设备，会一起直通';
  }

  @override
  String get virtHwNoHostDevices => '宿主机上没有可直通的设备';

  @override
  String get virtHwMappingsOnly =>
      '当前认证方式仅支持使用资源映射（PVE 仅允许以密码登录的 root@pam 直接直通原始硬件）。请在 PVE「数据中心 → 资源映射」中创建映射。';

  @override
  String get virtHwTpmNote => 'Windows 11 需要 TPM 2.0。';

  @override
  String get virtHwDisplay => '显示';

  @override
  String get virtHwProtocol => '协议';

  @override
  String get virtHwListen => '监听';

  @override
  String get virtHwGpu => '显卡';

  @override
  String get virtHwListenAllTitle => '控制台暴露在网络上';

  @override
  String get virtHwListenAllBody =>
      '监听所有地址后任何能访问宿主机的人都能连上控制台。保持 127.0.0.1，经 SSH 隧道连接即可。';

  @override
  String get virtHwFirmware => '固件';

  @override
  String get virtHwUefiSub => 'OVMF · 支持 Secure Boot，Windows 11 需要';

  @override
  String get virtHwBiosSub => 'SeaBIOS · 旧系统和 MBR 分区';

  @override
  String get virtHwSecureBootNote => '只引导已签名的内核和引导程序';

  @override
  String get virtHwFirmwareWarnTitle => '请勿为已安装系统的虚拟机切换固件';

  @override
  String get virtHwFirmwareWarnBody => '在 UEFI 和 BIOS 之间切换会导致现有系统无法引导。';

  @override
  String get virtHwFirmwareStopped => '关机后才能切换固件。';

  @override
  String get virtHwSecureBootVars => '开关 Secure Boot 会重新生成 EFI 变量，其中保存的启动项会丢失。';

  @override
  String get virtHwEfiStorage => 'EFI 变量存放在';

  @override
  String virtHwSwitchFirmwareAsk(String guest, String firmware) {
    return '将 $guest 切换到 $firmware？';
  }

  @override
  String get virtCloneName => '新名称';

  @override
  String get virtCloneFull => '完整克隆';

  @override
  String get virtCloneCopyDisks => '复制磁盘内容';

  @override
  String get virtCloneLinkedNote => '关闭则为链接克隆，依赖原磁盘';

  @override
  String get virtCloneFullOnly => '只有模板可以链接克隆';

  @override
  String get virtCloneEmptyNote => '关闭则新建同样大小的空磁盘';

  @override
  String get virtCloneStopFirst => '克隆前需要先关机。';

  @override
  String get virtCloneFullShort => '完整';

  @override
  String get virtCloneLinkedShort => '链接';

  @override
  String get virtCloneEmptyShort => '空磁盘';

  @override
  String get virtCloning => '正在克隆…';

  @override
  String virtCloned(String name) {
    return '已克隆为 $name';
  }

  @override
  String get virtBackupPlan => '计划';

  @override
  String get virtBackupPlanWhere => '数据中心 → 备份';

  @override
  String get virtBackupNoPlanShort => '无计划';

  @override
  String get virtBackupNoPlan => '当前虚拟机未加入任何定时备份任务。';

  @override
  String get virtBackupKeep => '保留';

  @override
  String get virtBackupJobDisabled => '这个任务已停用。';

  @override
  String virtBackupCount(int count) {
    return '$count 份';
  }

  @override
  String virtSnapshotCount(int count) {
    return '$count 个';
  }

  @override
  String get virtBackupNoStorage => '这个节点上没有能存放备份的存储。';

  @override
  String get virtBackupLiveTip => '虚拟机运行时使用 snapshot 模式备份，无需停机';

  @override
  String get virtBackupStoppedTip => '已关机：按当前状态备份';

  @override
  String get virtBackupNow => '立即备份';

  @override
  String get virtBackupNotes => '备注';

  @override
  String get virtBackupProtected => '受保护：在 PVE 中取消保护之前不能删除。';

  @override
  String virtBackupVerified(String state) {
    return '校验：$state';
  }

  @override
  String get virtBackupRestoreOverwrites => '还原会覆盖当前磁盘';

  @override
  String get virtBackupStopFirst => '先关机再还原。';

  @override
  String get virtBackupRestoreAgain => '虚拟机的磁盘和配置会被备份里的替换。';

  @override
  String get virtBackupDeleteConfirm => '确认删除备份';

  @override
  String get virtBackupRestoreNew => '还原为新的';

  @override
  String get virtBackupRestoreConfirm => '确认覆盖还原';

  @override
  String get virtBackupDone => '备份完成';

  @override
  String get virtBackupDeleted => '已删除备份';

  @override
  String virtBackupRestored(String time) {
    return '已从 $time 还原';
  }

  @override
  String pveNeedsPrivilege(
    String account,
    String privilege,
    String path,
    String command,
  ) {
    return '$account 在 $path 上没有 $privilege 权限。请在 PVE 主机上授予：\n$command';
  }

  @override
  String get virtCanDelete => '可以删除';

  @override
  String get virtInUse => '使用中';

  @override
  String get virtOps => '操作';

  @override
  String get virtPool => '存储池';

  @override
  String get virtPoolNew => '新建存储池';

  @override
  String get virtStorageAdd => '添加存储';

  @override
  String virtPoolUsedPct(String pct) {
    return '已用 $pct%';
  }

  @override
  String get virtPoolInUse => '有卷正被虚拟机使用，不能停用或删除。';

  @override
  String get virtPoolDelete => '删除存储池';

  @override
  String get virtStorageRemove => '移除存储';

  @override
  String virtPoolDeleteAsk(String name) {
    return '确定删除存储池 $name？仅移除存储池定义，原有磁盘卷将保留在原位置。';
  }

  @override
  String virtStorageRemoveAsk(String name) {
    return '从 PVE 配置中移除存储 $name？其中的数据保留。';
  }

  @override
  String virtPoolDeleteKeepsVolumes(int count) {
    return '其中的 $count 个卷会保留在磁盘上。';
  }

  @override
  String get virtPoolDeleteStorage => '同时删除其目录（仅当为空时）';

  @override
  String virtPoolStopAsk(String name) {
    return '停用存储池 $name？在重新启用前无法列出或创建其中的卷。';
  }

  @override
  String get virtStorageClusterWide => '这会作用于集群中所有配置了该存储的节点。';

  @override
  String get virtStorageDisable => '停用';

  @override
  String get virtStorageEnable => '启用';

  @override
  String virtStorageDisableAsk(String name) {
    return '停用存储 $name？在重新启用前，磁盘在其上的虚拟机无法启动。';
  }

  @override
  String get virtPoolLogicalNote => '使用已有的卷组，不会格式化任何设备。';

  @override
  String get virtPoolMountPoint => '挂载点';

  @override
  String get virtPoolSourceNfs => '源 (host:/path)';

  @override
  String get virtPoolSourceVg => '卷组';

  @override
  String get virtPoolSourceThin => '卷组 / thin pool';

  @override
  String get virtPoolSourceZfs => 'ZFS 池';

  @override
  String get virtPoolTypeVg => 'LVM 卷组';

  @override
  String get virtResNameEmpty => '请输入名称';

  @override
  String get virtResNotFound => '主机上已不存在';

  @override
  String get virtResUnsupported => '此主机不支持该操作';

  @override
  String get virtResNameInvalid => '主机不接受此名称（字母、数字、. _ -）';

  @override
  String get virtResSourceInvalid => '不是有效的路径或来源';

  @override
  String get virtResTargetInvalid => '需要绝对路径';

  @override
  String get virtResCidrInvalid => '需要带前缀的地址，例如 192.168.150.1/24';

  @override
  String get virtResDhcpInvalid => '需要网段内、按顺序、且不含宿主机地址的两个地址';

  @override
  String get virtResSubnetTaken => '已有网络使用此网段';

  @override
  String get virtResBridgeInvalid => '不是有效的网络接口名';

  @override
  String get virtResFormat => '这个存储池不支持此格式';

  @override
  String get virtVolNew => '新建卷';

  @override
  String virtVolCount(int count) {
    return '$count 个卷';
  }

  @override
  String get virtVolNone => '这个存储池还没有卷。';

  @override
  String get virtVolEmptyAttach => '新卷可以之后挂载到任意虚拟机';

  @override
  String get virtVolEmptyUpload => '也可以直接上传 ISO';

  @override
  String get virtVolPveName => 'PVE 按所属虚拟机命名卷：vm-<VMID>-disk-<N>';

  @override
  String get virtVolUsers => '使用者';

  @override
  String get virtVolAllocated => '已分配';

  @override
  String get virtVolGrowFromGuest => '有虚拟机在使用：请在该虚拟机的硬件页扩容';

  @override
  String get virtVolInUse => '有虚拟机正在使用此卷';

  @override
  String virtVolBackingOf(String names) {
    return '$names 的后备文件';
  }

  @override
  String get virtVolIsBase => '有其他卷以此卷为后备文件，删除它会损坏那些卷';

  @override
  String get virtVolAttach => '挂载到虚拟机';

  @override
  String get virtVolAttachNote => '作为新磁盘挂载到其第一块磁盘所在的总线';

  @override
  String virtVolAttached(String name) {
    return '已挂载到 $name';
  }

  @override
  String get virtVolInsert => '插入光驱';

  @override
  String virtVolInserted(String name) {
    return '已插入 $name 的光驱';
  }

  @override
  String virtVolNoCdrom(String name) {
    return '$name 没有光驱';
  }

  @override
  String virtVolDeleteAsk(String name, String pool) {
    return '从 $pool 删除卷 $name？其中的数据将永久丢失。';
  }

  @override
  String get virtUploadIso => '上传 ISO';

  @override
  String virtUploadTo(String pool) {
    return '上传到 $pool';
  }

  @override
  String virtUploadDone(String name) {
    return '$name 上传完成';
  }

  @override
  String get virtNetConfig => '配置';

  @override
  String get virtNetConfigFile => '配置文件';

  @override
  String get virtNetInternal => '内部';

  @override
  String get virtNetBridgePorts => '桥接端口';

  @override
  String get virtNetHostBridge => '宿主机网桥';

  @override
  String get virtNetPortsHint => 'eno2，留空为内部网桥';

  @override
  String get virtNetDhcpRange => 'DHCP 范围';

  @override
  String get virtNetDhcpTip => 'dnsmasq 为虚拟机分配地址';

  @override
  String get virtNetVlanTip => '允许虚拟机网卡带 VLAN tag';

  @override
  String get virtNetNatTip => '经宿主机转发，虚拟机能上网但外部不可达';

  @override
  String get virtNetRoutedTip => '经宿主机路由，不做 NAT：局域网需要回程路由';

  @override
  String get virtNetIsolatedTip => '只有虚拟机之间和宿主机能通信';

  @override
  String get virtNetBridgedTip => '直接接入宿主机网桥，与物理网络同网段';

  @override
  String get virtNetNew => '新建网络';

  @override
  String get virtNetNewBridge => '新建 Linux bridge';

  @override
  String get virtNetVirtual => '虚拟网络';

  @override
  String get virtNetDelete => '删除网络';

  @override
  String virtNetDeleteAsk(String name) {
    return '删除网络 $name？它会被停止并删除定义。';
  }

  @override
  String virtNetDeleteAskPve(String name, String node) {
    return '从 $node 移除网桥 $name？它会先从待生效配置中移除，应用配置后才从宿主机上删除。';
  }

  @override
  String virtNetInUse(int count) {
    return '$count 台在使用，不能删除。';
  }

  @override
  String virtNetStopAsk(String name, int count) {
    return '停用 $name？其上的 $count 台虚拟机会断网，直到重新启用。';
  }

  @override
  String get virtNetInactivePve => '未激活：新网桥在应用配置前处于待生效状态。';

  @override
  String get virtNetPveApplyNote => '保存为待生效的变更，应用配置（ifreload -a）后生效。';

  @override
  String get virtNetPendingSaved => '已保存为待生效，应用配置后生效';

  @override
  String virtNetPendingTitle(String node) {
    return '$node 上有待生效的网络变更';
  }

  @override
  String get virtNetPendingTip => 'PVE 会把网络变更保存在 interfaces.new 中，应用后才生效。';

  @override
  String get virtNetPendingShow => '查看变更';

  @override
  String get virtNetApply => '应用配置';

  @override
  String virtNetApplyAsk(String node) {
    return '应用 $node 上待生效的网络配置？PVE 会重新加载宿主机网络（ifreload -a），配置有误可能导致宿主机断网。';
  }

  @override
  String virtNetRevertAsk(String node) {
    return '丢弃 $node 上待生效的网络配置？';
  }

  @override
  String get pveTokenTipStorage =>
      '管理存储需要 /storage 上的 Datastore.Allocate（添加、停用、移除）、Datastore.AllocateSpace（卷）和 Datastore.AllocateTemplate（上传）；Linux bridge 和应用网络配置需要节点上的 Sys.Modify。';

  @override
  String get virtCreateUnnamed => '未命名';

  @override
  String get virtCreateNotChosen => '未选择';

  @override
  String get virtCreateKindVmSub => 'qm · 完整的 KVM 虚拟机';

  @override
  String get virtCreateKindLxcSub => 'pct · 共享宿主机内核，开销更小';

  @override
  String get virtCloudImage => '云镜像';

  @override
  String get virtCloudImageTip =>
      '这是已安装系统的磁盘镜像。创建虚拟机时会先复制镜像，再扩展到「存储」中指定的容量；首次启动时由 cloud-init 完成配置。原镜像不会改变。';

  @override
  String get virtNoCloudImagesLibvirt =>
      '没有可用的云镜像。请将 qcow2 或 raw 镜像放入存储池（可在「存储」中上传），并确保没有虚拟机正在使用该镜像。';

  @override
  String get virtNoCloudImagesPve =>
      '没有可用的云镜像。请将 qcow2、raw 或 vmdk 镜像上传到内容类型包含「导入」（Import）的存储中（需要 PVE 8.2 或更高版本）。';

  @override
  String get virtCreateWindowsTitle => 'Windows 11 需要 UEFI + TPM 2.0';

  @override
  String get virtCreateWindowsBody => '在上面选 UEFI 并打开 TPM。';

  @override
  String get virtCreateWindowsNoTpm => '这台宿主机没有软件 TPM (swtpm)：安装后才能给虚拟机添加。';

  @override
  String virtCreateImageSize(String size) {
    return '镜像有 $size：磁盘至少要这么大。';
  }

  @override
  String get virtCreateImageMissing => '选择一个云镜像。';

  @override
  String get virtCreateIncomplete => '请先填写所有橙色标记的项目。';

  @override
  String virtCreateOn(String host) {
    return '将在 $host 上创建';
  }

  @override
  String get virtCiTip => '创建一个带 sudo 权限的账户，可使用密码、SSH 密钥或两者登录。';

  @override
  String get virtCiUserInvalid => '小写字母、数字、_ 和 -，以字母或 _ 开头';

  @override
  String get virtCiCredentialsMissing => '设置密码或 SSH 密钥。';

  @override
  String get virtCiHostnamePve => '主机名就是虚拟机的名称。';

  @override
  String get virtCiStatic => '静态';

  @override
  String get virtCiAddressInvalid => '带前缀的 IPv4 地址，如 10.0.0.5/24';

  @override
  String get virtCiGatewayInvalid => 'IPv4 地址，如 10.0.0.1';

  @override
  String get virtCiDnsFromDhcp => '留空：由 DHCP 提供';

  @override
  String get virtCiDnsInvalid => 'IP 地址，用空格或逗号分隔';

  @override
  String get virtCiSearch => '搜索域';

  @override
  String get virtCiSeedNote =>
      '设置会写入一个小型 ISO 文件，并作为光驱挂载；删除虚拟机时也会删除该文件。密码只保存哈希值。';

  @override
  String get virtCiNoToolTitle => '宿主机上没有制作 cloud-init 数据的工具';

  @override
  String virtCiNoToolBody(String tools) {
    return '请在宿主机上安装 $tools 中的任意一个工具。否则 cloud-init 无法生成配置，镜像启动后也不会有可登录的账户。';
  }

  @override
  String get virtHwCloudInitNote => 'cloud-init 在首次启动时读取的数据，不是安装介质，这里不能换盘。';

  @override
  String get virtHwCdromLater => '运行中添加的光驱在下次启动时生效（SATA 和 IDE 不支持热插拔）。';

  @override
  String virtCreateDiskKept(String size) {
    return '所选容量小于镜像大小，磁盘已保持为镜像原有的 $size。';
  }

  @override
  String get virtCiEditTip =>
      '配置此虚拟机的 cloud-init 设置，包括带 sudo 权限的账户、登录方式、主机名和地址。';

  @override
  String get virtCiForeignTitle => '这份 seed 包含本应用不写入的设置';

  @override
  String get virtCiForeignBody =>
      '其他工具写入的设置（例如软件包、命令和其他账户）不会显示在这里。保存后，seed 将被替换为当前页面中的设置。';

  @override
  String get virtCiPasswordKept => '已设置，留空则保持不变';

  @override
  String get virtCiRemovePassword => '移除密码';

  @override
  String get virtCiRemovePasswordNote => '只能用 SSH 密钥登录';

  @override
  String get virtCiKeysAdded =>
      '密钥会添加到账户。从此处移除密钥不会将其从系统中删除，需另行删除。更改用户名会新建账户，原账户会保留。';

  @override
  String get virtCiEffectTitle => '下次启动时生效';

  @override
  String get virtCiEffectLibvirt => '保存会写入一份新的 seed，并使用新的实例 ID。';

  @override
  String get virtCiEffectPve =>
      'PVE 会立即重写 cloud-init 驱动器。实例 ID 根据这些设置生成，因此任何改动都会生成新的实例 ID。';

  @override
  String get virtCiNewInstance =>
      '下次启动时，cloud-init 会将系统视为新实例：重新应用主机名、创建用户、设置密码与 SSH 密钥，并重写网络配置与 SSH 主机密钥（SSH 客户端连接时会提示主机密钥变更）。重启前不会产生任何影响。';

  @override
  String get virtCiSaved => '已保存，下次启动时生效。';

  @override
  String get virtSnapshotExternal => '不停机，仅磁盘';

  @override
  String get virtSnapshotExternalTip =>
      '虚拟机会继续运行。每块磁盘都会在所选存储池中创建一个 qcow2 覆盖层，虚拟机之后会继续使用这条快照链。';

  @override
  String get virtSnapshotFormInternal => '内部（镜像内）';

  @override
  String get virtSnapshotOverlayPool => '覆盖层存储池';

  @override
  String get virtSnapshotOverlayBeside => '各磁盘所在目录';

  @override
  String get virtSnapshotExternalNoMemory => '外部快照不含内存：虚拟机不会停机。';

  @override
  String get virtSnapshotChain => '磁盘链';

  @override
  String virtSnapshotChainDepth(String count) {
    return '$count 层';
  }

  @override
  String get virtSnapshotChainFile => '文件';

  @override
  String get virtSnapshotChainActive => '当前使用';

  @override
  String get virtSnapshotChainBase => '基础镜像';

  @override
  String get virtSnapshotNoSupport => '虚拟机的存储不支持快照，无法创建。';

  @override
  String get virtSnapshotRevertChain =>
      '恢复链中的快照会将运行中的覆盖层合并进镜像，并使此后创建的快照无法使用。只能恢复到最新的快照。';

  @override
  String get virtSnapshotRevertHasChildren => '后面还有快照时不可恢复。';

  @override
  String get virtSnapshotDiff => '与当前的不同';

  @override
  String get virtSnapshotDiffNone => '自该快照以来配置没有变化。';

  @override
  String get virtSnapshotDiffShow => '与当前比较';

  @override
  String get virtSnapshotDiffGroupCpu => '处理器';

  @override
  String get virtSnapshotDiffGroupMemory => '内存';

  @override
  String get virtSnapshotDiffGroupDisks => '磁盘';

  @override
  String get virtSnapshotDiffGroupNic => '网卡';

  @override
  String get virtSnapshotDiffGroupFirmware => '固件';

  @override
  String get virtSnapshotDiffGroupBoot => '启动';

  @override
  String get virtSnapshotDiffGroupOther => '其他';

  @override
  String virtSnapshotDiffValue(String after, String before) {
    return '$before → $after';
  }

  @override
  String get virtSnapshotDiffRemoved => '已移除';

  @override
  String get virtSnapshotDiffAdded => '已添加';

  @override
  String virtSnapshotDiffAsk(String snapshot) {
    return '恢复到 $snapshot 会改变：';
  }

  @override
  String virtSnapshotDiffHost(String error) {
    return '主机无法说明差异：$error';
  }

  @override
  String virtSnapshotExternalExists(String count) {
    return '虚拟机已在 $count 层链上，该快照会再增加一层。';
  }

  @override
  String get virtToTemplate => '转为模板';

  @override
  String get virtToTemplateNote => '模板无法启动，也无法还原为虚拟机。其磁盘变为基础镜像，链接克隆正是共享它。';

  @override
  String virtToTemplateConfirm(String name) {
    return '将 $name 转为模板？';
  }

  @override
  String get virtToTemplateIrreversible => '此操作无法撤销：模板无法还原为虚拟机。';

  @override
  String get virtToTemplateStopped => '请先关机。';

  @override
  String get virtToTemplateSnapshots => '含快照的虚拟机无法转为模板。';

  @override
  String virtTemplateCreated(String name) {
    return '$name 现在是模板';
  }

  @override
  String get virtTemplateTip => '模板只有在克隆后才能运行。';

  @override
  String get virtCloneStorageSame => '与源相同';

  @override
  String get virtCloneNodeSame => '与源相同';

  @override
  String get virtCloneStorageContent => '该存储不存放虚拟机磁盘。';

  @override
  String get virtCloneStorageShared => '复制到其他节点需要共享存储。';

  @override
  String get virtCloneNodeUnknown => '该宿主机没有此节点。';

  @override
  String get virtCloneLinkedTarget => '链接克隆共享模板的磁盘，因此不能指定存储或节点。';

  @override
  String get virtBackupJobs => '备份任务';

  @override
  String get virtBackupJobsNone => '没有计划备份任务。添加一个即可按计划备份虚拟机。';

  @override
  String get virtBackupJobNew => '新建任务';

  @override
  String get virtBackupJobRun => '立即运行';

  @override
  String get virtBackupJobRunAsk => '立即启动该备份任务？';

  @override
  String virtBackupJobDeleteAsk(String id) {
    return '删除备份任务 $id？已生成的备份会保留。';
  }

  @override
  String get virtBackupJobSaved => '任务已保存';

  @override
  String get virtBackupJobDeleted => '任务已删除';

  @override
  String get virtBackupJobStarted => '备份任务已启动';

  @override
  String get virtBackupSchedule => '时间表';

  @override
  String get virtBackupScheduleHelp =>
      'systemd 日历事件的子集：02:30、mon..fri 02:30、sat 03:00、daily、hourly、*/15。';

  @override
  String get virtBackupScheduleInvalid => '宿主机不接受该时间表。';

  @override
  String virtBackupScheduleNext(String times) {
    return '接下来运行：$times';
  }

  @override
  String get virtBackupSelection => '虚拟机';

  @override
  String get virtBackupSelectionAll => '所有虚拟机';

  @override
  String get virtBackupSelectionList => '选定的虚拟机';

  @override
  String get virtBackupSelectionNone => '请至少选择一台虚拟机。';

  @override
  String get virtBackupMail => '通知';

  @override
  String get virtBackupNotesTemplate => '备份备注';

  @override
  String virtBackupNotesTemplateTip(String vars) {
    return '备注会加到该任务生成的每个备份上。其中的 $vars 会被替换为实际值。';
  }

  @override
  String get virtBackupPrune => '保留';

  @override
  String get virtBackupPruneTip =>
      'PVE 的保留选项，例如 keep-last=7,keep-daily=4。留空则用存储或节点自身的设置。';

  @override
  String get virtBackupJobNode => '节点';

  @override
  String get virtBackupJobNodeAny => '所有节点';

  @override
  String get virtBackupEnabled => '启用';

  @override
  String get virtBackupOptions => '选项';

  @override
  String get virtBackupProtect => '保护';

  @override
  String get virtBackupProtectTip => '受保护的备份不会被保留策略清理，在取消保护前也无法删除。';

  @override
  String get virtBackupEditNotes => '备注';

  @override
  String get virtBackupSaveNotes => '保存';

  @override
  String get virtBackupEdited => '备份已更新';

  @override
  String get virtBackupRestoreStorage => '还原到存储';

  @override
  String get virtBackupRestoreStorageSame => '与备份一致';

  @override
  String get virtCloneStorageMissing => '该节点上没有存放虚拟机磁盘的存储。';

  @override
  String get virtBackupCompress => '压缩';

  @override
  String get virtBackupUnprotect => '取消保护';

  @override
  String get virtBackupModeStops => 'suspend 和 stop 会在复制期间中断运行中的虚拟机。';

  @override
  String get virtBackupScheduleValidate => '向宿主机校验';

  @override
  String virtBackupSelected(int count) {
    return '已选 $count 台';
  }

  @override
  String get virtBackupExcludeTip => '该节点上的所有虚拟机都会备份。关闭某个即可排除它。';

  @override
  String virtNetEditAsk(int count) {
    return '重启前，当前运行中的网络不会改变。重启会中断网络上的 $count 台虚拟机。';
  }

  @override
  String get virtNetEditAskNoGuest => '重启前，当前运行中的网络不会改变。';

  @override
  String get virtNetEditRestart => '立即重启以生效';

  @override
  String get virtNetEditRestartNote => '重启期间其上的虚拟机将断网。';

  @override
  String get virtNetEditPending => '配置中已有改动，运行中的网络尚未生效。';

  @override
  String get virtNetRestart => '重启';

  @override
  String virtNetRestartAsk(String name, int count) {
    return '重启 $name？其上的 $count 台虚拟机将断网，直到它重新启动。';
  }

  @override
  String virtNetRestartAskNone(String name) {
    return '重启 $name？其上没有虚拟机。';
  }

  @override
  String get virtNetHosts => '静态地址';

  @override
  String get virtNetHostAdd => '添加地址';

  @override
  String get virtNetHostMac => 'MAC';

  @override
  String get virtNetHostIp => '地址';

  @override
  String get virtNetHostName => '名称（可选）';

  @override
  String get virtNetHostEmpty =>
      '尚未为任何 MAC 地址分配固定 IP；所有虚拟机都会从 DHCP 地址范围中获取 IP。';

  @override
  String get virtNetHostOthers => '其余虚拟机都从 DHCP 范围中获取地址。';

  @override
  String get virtNetHostInvalid => 'MAC 地址、IP 地址或主机名格式无效，或存在重复的 MAC 地址。';

  @override
  String get virtNetManagementIface => '此网卡承载宿主机的管理连接，修改或重载配置可能导致宿主机失联。';

  @override
  String get virtNetManagementTip => '此接口承载宿主机的管理流量，或是管理接口的下层接口；应用不会修改它。';

  @override
  String get virtNetPhysicalTip => '物理网卡归属宿主机管理，此处仅支持编辑网桥。';

  @override
  String get virtNetVlanAware => 'VLAN 感知';

  @override
  String get virtCiExpire => '密码过期';

  @override
  String get virtCiExpireNote =>
      '首次用该密码登录时必须设置新密码。仅 libvirt 支持：PVE 固定写入 \"expire: false\"，没有对应选项。';

  @override
  String get virtCiSearchHint => 'lab.example dev.lab.example';

  @override
  String get virtCiSearchTip => '可填多个，用空格分隔；resolv.conf 只保留前几个。';

  @override
  String virtCiNicsTip(int count) {
    return 'seed 的 network-config 中有 $count 块网卡；表单编辑第一块。';
  }

  @override
  String get virtUsbByVendor => '按厂商和产品';

  @override
  String get virtUsbByAddress => '按地址';

  @override
  String get virtUsbAddressTip =>
      '设备跟随此地址：插在该处的设备会交给虚拟机。libvirt 用总线号和设备号标识 USB hostdev。';

  @override
  String virtUsbPortNote(int bus, String port) {
    return '总线 $bus · 端口 $port';
  }

  @override
  String get virtSbUnsupported =>
      '宿主机的固件描述文件中没有带已注册密钥的 Secure Boot 固件，开启后虚拟机无法启动。';

  @override
  String get virtCreateSecureBoot => '安全启动';

  @override
  String get virtCreateSecureBootNote => '只引导已签名的内核和引导程序。';

  @override
  String virtUsbAddressNote(int bus, int device) {
    return '总线 $bus · 设备号 $device';
  }

  @override
  String get virtHwRevertPendingTitle => '丢弃待生效的修改';

  @override
  String virtHwRevertPendingBody(String name) {
    return '将丢弃 $name 的所有待生效更改，恢复为当前运行配置。NVRAM 与固件保持不变。';
  }

  @override
  String virtHwRevertAllAsk(String name) {
    return '丢弃 $name 所有等待下次启动的修改？';
  }

  @override
  String get virtBackupPlanNew => '新建计划';

  @override
  String get virtBackupPlanNewTip => '只备份这台虚拟机的定时计划。';

  @override
  String virtBackupPlanOthers(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '还备份另外 $count 台虚拟机',
      zero: '没有其他虚拟机',
    );
    return '$_temp0';
  }

  @override
  String get reduceMotion => '减少动态效果';

  @override
  String get copyLink => '复制链接';

  @override
  String funcNeedsAgentHttps(String func) {
    return '$func 需要通过 HTTPS 连接此 Monitor，或在 Monitor 和本 App 中都允许 HTTP。';
  }

  @override
  String get monitorAccess => '访问';

  @override
  String get monitorChangePassword => '修改密码';

  @override
  String get monitorNewPassword => '新密码';

  @override
  String get monitorCurrentPassword => '你当前的密码';

  @override
  String get monitorPasswordTooShort => '至少 8 个字符';

  @override
  String get monitorPasswordMismatch => '两次输入的密码不一致';

  @override
  String get monitorErrReauth => '密码错误。';

  @override
  String get monitorPasswordNotSaved =>
      'Monitor 上的密码已修改，但 App 未能保存新密码。请在这台服务器的设置中更新 Monitor 密码。';

  @override
  String get firewall => '防火墙';

  @override
  String get firewallLinuxOnly => '防火墙管理支持装有 ufw 或 firewalld 的 Linux 服务器。';

  @override
  String get firewallNeedsRoot => '读取防火墙规则需要 root 权限。请输入 sudo 密码以继续。';

  @override
  String get firewallIncoming => '入站';

  @override
  String get firewallOutgoing => '出站';

  @override
  String get firewallRouted => '转发';

  @override
  String get firewallDefaultPolicy => '默认策略';

  @override
  String get firewallLogging => '日志';

  @override
  String get firewallRules => '规则';

  @override
  String get firewallRule => '规则';

  @override
  String get firewallAddRule => '添加规则';

  @override
  String get firewallAnywhere => '任意';

  @override
  String firewallFromFmt(String source) {
    return '来自 $source';
  }

  @override
  String get firewallFrom => '来源';

  @override
  String get firewallTo => '目标';

  @override
  String get firewallProtocol => '协议';

  @override
  String get firewallInterface => '网络接口';

  @override
  String get firewallComment => '备注';

  @override
  String get firewallAppProfile => '应用配置';

  @override
  String get firewallPrepend => '置于所有规则之前';

  @override
  String get firewallIpv6Off => 'IPv6 已关闭（IPV6=no），不加载 v6 规则。';

  @override
  String get firewallReload => '重新加载';

  @override
  String get firewallNothingMatched => '请填写端口、应用配置、地址或网络接口。';

  @override
  String get firewallInvalidPort => '端口无效。格式如 22、80,443 或 6000:6010。';

  @override
  String get firewallTooManyPorts => '最多 15 个端口，一个范围计为 2 个。';

  @override
  String get firewallPortsNeedProtocol => '端口列表或范围需要指定 tcp 或 udp。';

  @override
  String get firewallInvalidAddress => '地址无效。请填写 IP 地址或网段，例如 192.168.1.0/24。';

  @override
  String get firewallMixedIpVersions => '来源与目标必须同为 IPv4 或同为 IPv6。';

  @override
  String get firewallInvalidInterface => '网络接口名称无效。';

  @override
  String get firewallInvalidComment => '备注不能包含 \' 或换行。';

  @override
  String get firewallInvalidProtocol => '不支持的协议。';

  @override
  String get firewallInterfaceIn => '入站网络接口';

  @override
  String get firewallInterfaceOut => '出站网络接口';

  @override
  String get firewallSourcePort => '来源端口';

  @override
  String get firewallMoreOptions => '更多选项';

  @override
  String get firewallNoneInstalled =>
      '此服务器未安装 ufw 或 firewalld。可用系统的包管理器安装其中一个，例如 `apt install ufw` 或 `dnf install firewalld`。';

  @override
  String get firewallKeepAccess => '请确保当前连接所用的端口保持放行';

  @override
  String firewallWillRefuseFmt(String access) {
    return '$access：本 App 的新连接将被拒绝。当前连接在断开前不受影响。';
  }

  @override
  String firewallMayRefuseFmt(String access) {
    return '$access：本 App 的新连接可能会被拒绝，具体取决于连接的来源 IP 或入站网络接口；本 App 无法预先判断。';
  }

  @override
  String firewallRateLimitedFmt(String access) {
    return '$access：连接将被限速。同一地址 30 秒内建立 6 个及以上连接会被拒绝，本 App 可能达到这个频率。';
  }

  @override
  String get firewallConflict =>
      'ufw 与 firewalld 同时处于启用状态。两者均会写入内核防火墙规则，实际放行策略取决于最后加载的一方。';

  @override
  String get firewallDefaultZone => '默认 zone';

  @override
  String get firewallZone => '区域';

  @override
  String get firewallTarget => '目标策略';

  @override
  String get firewallMasquerade => 'IP 伪装';

  @override
  String get firewallServices => '服务';

  @override
  String get firewallPorts => '端口';

  @override
  String get firewallSources => '来源';

  @override
  String get firewallInterfaces => '网络接口';

  @override
  String get firewallRichRules => '富规则';

  @override
  String get firewallForwardPorts => '端口转发';

  @override
  String get firewallRuntimeOnly => '仅 runtime';

  @override
  String get firewallPermanentOnly => '仅 permanent';

  @override
  String get firewallThisConnection => '当前连接';

  @override
  String get firewallDefaultTag => '默认';

  @override
  String get firewallDrift => '当前运行配置与永久配置不一致，重新加载防火墙或重启系统后将恢复为已保存的永久配置。';

  @override
  String firewallDriftLockoutFmt(String access) {
    return '已保存的永久配置未放行 $access，重新加载防火墙或重启系统后该连接将被阻断。';
  }

  @override
  String get firewallSaveRuntime => '保存为 permanent';

  @override
  String get firewallReloadLoses => '未保存为 permanent 的改动将丢失。';

  @override
  String get firewallPanic => 'panic 模式已开启：所有数据包都会被丢弃。';

  @override
  String get firewallPanicOff => '关闭 panic 模式';

  @override
  String get firewallStoppedNote => 'firewalld 已停止。改动会保存，启动后生效。';

  @override
  String get firewallInvalidSource =>
      '来源无效。请填写地址、网段（如 192.168.1.0/24）、ipset:名称 或 MAC 地址。';

  @override
  String get firewallInvalidRichRule => 'rich rule 必须以 \"rule\" 开头，且只能有一行。';

  @override
  String get firewallInvalidForwardPort =>
      '格式为 port=80:proto=tcp:toport=8080，需包含 toport、toaddr 或两者。';

  @override
  String get virtCreateVmidInvalid => 'VMID 须在 100 到 999999999 之间。';

  @override
  String get virtCreateNodeOffline => '该节点不在线。';

  @override
  String get virtCreateMediaMissing => '该安装介质不在此主机上。';

  @override
  String get virtCreateNetworkMissing => '新的虚拟机不能使用该网络。';

  @override
  String get virtCreateNotOffered => '此主机不为新虚拟机提供该选项。';

  @override
  String get virtCreateSecureBootNeedsUefi => 'Secure Boot 需要 UEFI。';

  @override
  String get virtGuestNotStopped => '请先关机。';

  @override
  String get virtGuestIsTemplate => '它已经是模板。';

  @override
  String get virtCreateImageBigger => '磁盘容量不能小于镜像本身的大小。';

  @override
  String get virtBackupIssueStorage => '该存储在此节点上不存放备份。';

  @override
  String get virtBackupIssueOption => '不是 PVE 接受的模式或压缩方式。';

  @override
  String get virtBackupIssueNodeOffline => '此任务的节点不在线。';

  @override
  String get programWaiting => '等待你的操作';

  @override
  String get programWaitingPermission => '等待你批准';

  @override
  String get programWaitingQuestion => '等待你回答';

  @override
  String get programWaitingAuth => '等待你登录';

  @override
  String get programStatus => '程序状态';

  @override
  String get programIdle => '空闲';

  @override
  String get programThisShell => '此 shell';

  @override
  String get programProgress => '进度';

  @override
  String get programCommandRunning => '命令正在运行';

  @override
  String get programCommandSucceeded => '上一条命令已成功';

  @override
  String programCommandFailed(int code) {
    return '上一条命令以退出码 $code 结束';
  }

  @override
  String get programStatusAlerts => '终端等待输入或命令完成时通知';

  @override
  String get programStatusAlertsTip =>
      '当后台终端中的程序等待输入、执行完成或失败（OSC 7501、OSC 9;4），以及运行超过 30 秒的命令结束时（OSC 133）发送通知。';

  @override
  String get termLineHeight => '行高';

  @override
  String get termLineHeightTip =>
      '终端一行占用的空间，以字体大小的倍数表示，范围为 1.0 到 2.0。与字体大小一样，它会影响可显示的行数。';

  @override
  String get termFontTip =>
      '未选择字体文件时，终端会使用系统等宽字体；对于缺少的字形，则使用包含 CJK 和 emoji 字形的字体。';

  @override
  String get termPalette => '调色板';

  @override
  String get termPaletteLight => '亮色调色板';

  @override
  String get termPaletteDark => '暗色调色板';

  @override
  String get termPaletteTip =>
      '支持导入 Windows Terminal、iTerm2 或 ServerBox JSON 调色板，不受主题包（.fsbt）影响。';

  @override
  String get termPaletteApplyBoth => '同步到亮暗双槽';

  @override
  String termPaletteShowAll(int count) {
    return '展开全部（$count）';
  }

  @override
  String get termPaletteCollapse => '收起';

  @override
  String get termPaletteDragHere => '拖到此处';

  @override
  String get termPaletteFileTooLarge => '调色板文件过大。';

  @override
  String termPaletteLimitReached(int max) {
    return '已达到自定义调色板上限（$max 个），请先删除一个现有自定义调色板。';
  }

  @override
  String get termPaletteEmptyFile => '调色板文件为空。';

  @override
  String get termPaletteBinaryUnsupported =>
      '该文件不是 UTF-8 文本，暂不支持二进制 .itermcolors 文件；请导出为 XML .itermcolors 或 JSON。';

  @override
  String get termPaletteUnsupportedFormat =>
      '不是有效的 ServerBox 终端调色板、Windows Terminal 配色方案或 iTerm2 配色文件。';

  @override
  String termPaletteUnsupportedVersion(String version) {
    return '不支持的调色板版本（$version）。';
  }

  @override
  String get termPaletteMissingLightDark =>
      'ServerBox 调色板必须同时包含 dark 和 light 配色表。';

  @override
  String get termPaletteNoWtSchemes => '此文件中没有有效的 Windows Terminal 配色方案。';

  @override
  String termPaletteInvalidColor(String key) {
    return '缺少或无效的颜色 \"$key\"。';
  }

  @override
  String termPaletteUnsupportedColorSpace(String space) {
    return '不支持的 iTerm2 色彩空间 \"$space\"，仅支持 sRGB 和 Calibrated。';
  }

  @override
  String get termFollowAppBg => '跟随应用主题背景';

  @override
  String get termFollowAppBgTip => '终端与应用的亮暗模式一致时，使用应用主题背景色代替调色板自带背景色。';

  @override
  String get netSpeed => '网速';

  @override
  String get inRange => '区间内';

  @override
  String threadsFmt(int count) {
    return '$count 个线程';
  }

  @override
  String get workspace => '工作区';

  @override
  String get workspaceTroubleshoot => '排查';

  @override
  String workspaceNotConnected(String server) {
    return '$server 未连接';
  }

  @override
  String get workspaceConnectHint => '这台服务器设置为启动时不自动连接。';

  @override
  String workspaceAllTabs(int count) {
    return '全部标签（$count）';
  }

  @override
  String get workspaceAsleep => '未连接';

  @override
  String workspaceClosed(String what) {
    return '已关闭 $what';
  }

  @override
  String get workspaceClosePane => '关闭区块';

  @override
  String get workspaceClosePaneHint => '关闭其中全部标签，可以撤销';

  @override
  String get workspaceDropLeft => '左侧';

  @override
  String get workspaceDropRight => '右侧';

  @override
  String get workspaceDropTop => '上方';

  @override
  String get workspaceDropBottom => '下方';

  @override
  String get workspaceDropMerge => '并入这个区块';

  @override
  String get workspaceEmpty => '空工作区';

  @override
  String get workspaceEmptyTemplate => '空工作区没有可保存的布局';

  @override
  String workspaceFromTemplate(String template, String server) {
    return '已按模板「$template」新建工作区，服务器：$server';
  }

  @override
  String get workspaceHidden => '隐藏';

  @override
  String get workspaceMaximize => '最大化';

  @override
  String workspaceMaximized(int pane, int hidden) {
    return '区块 $pane 已最大化，其余 $hidden 个已隐藏';
  }

  @override
  String workspaceMaximizeHint(String keys) {
    return '$keys，也可双击标签栏';
  }

  @override
  String get workspaceNewEmpty => '新建空工作区';

  @override
  String get workspaceNewPane => '新区块';

  @override
  String get workspaceNewTab => '新标签';

  @override
  String get workspaceNewTabFocused => '新标签 · 放入焦点区块';

  @override
  String get workspaceNoMatch => '没有匹配的结果';

  @override
  String get workspaceNothingToReopen => '没有可重新打开的标签页';

  @override
  String workspacePane(int index) {
    return '区块 $index';
  }

  @override
  String get workspacePaneActions => '区块操作';

  @override
  String workspacePaneCount(int count) {
    return '$count 个区块';
  }

  @override
  String get workspacePanes => '区块列表';

  @override
  String workspacePanesHead(String workspace) {
    return '$workspace · 同时显示两个区块，点按的区块成为焦点';
  }

  @override
  String workspacePaneTabs(int index) {
    return '区块 $index 的标签';
  }

  @override
  String workspacePickView(String server) {
    return '新标签 · $server · 选择界面';
  }

  @override
  String get workspaceQuickOpen => '快速打开';

  @override
  String get workspaceQuickOpenHead => '快速打开 · Enter 打开第一项';

  @override
  String get workspaceQuickOpenHint => '服务器、界面、标签或工作区，例如 db docker';

  @override
  String get workspaceRestore => '还原';

  @override
  String get workspaceSaveTemplate => '把当前布局保存为模板';

  @override
  String get workspaceSeamTip => '拖动调整大小，双击恢复均分';

  @override
  String get workspaceSplitDown => '向下分屏';

  @override
  String get workspaceSplitRight => '向右分屏';

  @override
  String get workspaceSwitchTo => '切换到';

  @override
  String get workspaceSwitchWorkspace => '切换工作区';

  @override
  String workspaceSyncBar(int count) {
    return '同步输入：键入内容会发送到本工作区的 $count 个终端';
  }

  @override
  String get workspaceSyncOff => '关闭同步输入';

  @override
  String get workspaceSyncOn => '同步输入到所有终端';

  @override
  String get workspaceSyncOnToast => '同步输入已开启：在任一终端键入，会发送到本工作区的全部终端';

  @override
  String get workspaceSyncOffToast => '同步输入已关闭';

  @override
  String workspaceTemplateOf(String workspace) {
    return '$workspace 的布局';
  }

  @override
  String workspaceTemplateSaved(String name) {
    return '已保存模板「$name」';
  }

  @override
  String get workspaceTemplatesHead => '布局模板 · 按当前区块的服务器新建工作区';

  @override
  String get workspaceMoveTo => '移到工作区';

  @override
  String workspaceMoved(String server, String workspace) {
    return '终端 $server 已移到「$workspace」，连接保持';
  }

  @override
  String get workspaceNew => '新工作区';

  @override
  String get workspaceIntoFocused => '放入焦点区块';

  @override
  String get keybindings => '快捷键';

  @override
  String get kbSearchHint => '搜索命令、按键或生效范围';

  @override
  String get kbOnlyModified => '仅显示已修改';

  @override
  String get kbResetAll => '全部恢复默认';

  @override
  String get kbResetAllAsk => '把这个平台的全部快捷键恢复默认？';

  @override
  String get kbResetDone => '已恢复默认快捷键';

  @override
  String get kbResetOne => '恢复默认';

  @override
  String get kbUnassigned => '未分配';

  @override
  String get kbFixed => '固定';

  @override
  String get kbModified => '已修改';

  @override
  String get kbDefault => '默认';

  @override
  String get kbFixedHint => '这一组按键不能修改';

  @override
  String get kbNote =>
      '工作区快捷键只在工作区中生效；全局快捷键（例如打开设置）在各页面都生效。在其他终端页面中，工作区、设置页和服务器标签页对应的快捷键会传给 shell，因为这些操作在此处不可用。复制、粘贴和全选不属于可配置快捷键。';

  @override
  String kbCurrent(String keys, String scope) {
    return '当前：$keys · 生效范围：$scope';
  }

  @override
  String get kbPress => '按下组合键';

  @override
  String get kbRecordHint => 'Enter 确认，Esc 取消。焦点离开后，点按上面的框再按。';

  @override
  String kbConflict(String name, String scope) {
    return '与「$name」冲突（$scope）';
  }

  @override
  String get kbConflictNote => '确认后，冲突命令的这个组合会被移除。';

  @override
  String get kbRemove => '移除快捷键';

  @override
  String kbChanged(String name, String keys) {
    return '「$name」改为 $keys';
  }

  @override
  String get kbScopeGlobal => '全局';

  @override
  String get kbScopeSettings => '设置页';

  @override
  String get kbScopeServerTab => '服务器标签页';

  @override
  String get kbWsSplitRight => '工作区：向右分屏';

  @override
  String get kbWsSplitDown => '工作区：向下分屏';

  @override
  String get kbWsFocusLeft => '工作区：焦点移到左侧区块';

  @override
  String get kbWsFocusRight => '工作区：焦点移到右侧区块';

  @override
  String get kbWsFocusUp => '工作区：焦点移到上方区块';

  @override
  String get kbWsFocusDown => '工作区：焦点移到下方区块';

  @override
  String get kbWsNewTab => '工作区：新标签';

  @override
  String get kbWsCloseTab => '工作区：关闭标签';

  @override
  String get kbWsNextTab => '工作区：下一个标签';

  @override
  String get kbWsPrevTab => '工作区：上一个标签';

  @override
  String get kbWsTabs => '工作区：当前区块的标签列表';

  @override
  String get kbWsReopenTab => '工作区：重新打开关闭的标签';

  @override
  String get kbWsMaximize => '工作区：最大化或还原区块';

  @override
  String get kbWsSync => '工作区：同步输入到所有终端';

  @override
  String get kbWsQuickOpen => '工作区：快速打开';

  @override
  String get kbWsSwitcher => '工作区：切换工作区';

  @override
  String get kbHomeTab => '主页：切换到第 1–9 个标签页';

  @override
  String get kbAppSettings => '打开设置';

  @override
  String get kbSettingsSearch => '设置：搜索';

  @override
  String get kbServerPrev => '服务器：上一台';

  @override
  String get kbServerNext => '服务器：下一台';

  @override
  String get kbServerList => '服务器：服务器列表';

  @override
  String get kbServerClose => '服务器：关闭详情';

  @override
  String get storageTitle => '存储';

  @override
  String get storageLinuxOnly => '存储管理目前仅支持 Linux 服务器。';

  @override
  String get storageDisks => '磁盘';

  @override
  String get storageRaid => 'RAID';

  @override
  String get storagePools => 'ZFS 存储池';

  @override
  String get storageNoFilesystem => '无文件系统';

  @override
  String storageUsage(Object total, Object used) {
    return '已用 $used / $total';
  }

  @override
  String storageFree(Object size) {
    return '$size 可用';
  }

  @override
  String get storageBusyMounted => '使用中';

  @override
  String get storageBusySwap => '交换空间';

  @override
  String get storageBusyRaid => '属于阵列';

  @override
  String get storageBusyPool => '属于存储池';

  @override
  String get storageBusyVolume => '承载卷';

  @override
  String get storageBusyReadOnly => '只读';

  @override
  String get storageBusySystem => '系统分区';

  @override
  String get storageSystemMount => '系统正在使用此挂载点，不能卸载。';

  @override
  String get storageNotMounted => '该位置已没有挂载。';

  @override
  String get storageMount => '挂载';

  @override
  String get storageUnmount => '卸载';

  @override
  String get storageFormat => '格式化';

  @override
  String get storageInitialize => '初始化';

  @override
  String get storageSmartTest => 'SMART 自检';

  @override
  String get storageFilesystem => '文件系统';

  @override
  String get storageLabel => '卷标';

  @override
  String get storageMountpoint => '挂载点';

  @override
  String get storageMountPersist => '每次开机自动挂载（/etc/fstab）';

  @override
  String get storageMountOwn => '授权 ServerBox 写入（用于备份）';

  @override
  String get storageName => '名称';

  @override
  String get storageLevel => '级别';

  @override
  String get storageLayout => '布局';

  @override
  String storagePickDevices(Object count) {
    return '至少选择 $count 个设备。设备上的数据会丢失。';
  }

  @override
  String get storageCreateRaid => '创建阵列';

  @override
  String storageCreateRaidBody(Object devices, Object level, Object name) {
    return '用 $devices 创建 /dev/$name（RAID $level）。设备上的数据会全部丢失。';
  }

  @override
  String get storageCreatePool => '创建存储池';

  @override
  String storageCreatePoolBody(Object devices, Object layout, Object name) {
    return '用 $devices 创建存储池 $name（$layout）。设备上的数据会全部丢失。';
  }

  @override
  String storageFormatBody(Object device) {
    return '在 $device 上创建新的文件系统。上面的数据会全部丢失。';
  }

  @override
  String storageInitializeBody(Object device) {
    return '清空 $device，并创建一个占满整个磁盘的分区。上面的数据会全部丢失。';
  }

  @override
  String storageMountBody(Object device, Object mountpoint) {
    return '将 $device 挂载到 $mountpoint。';
  }

  @override
  String storageUnmountBody(Object mountpoint) {
    return '卸载 $mountpoint，并不再开机自动挂载。';
  }

  @override
  String storageSmartTestBody(Object device) {
    return '在 $device 上启动简短自检，需要几分钟，进度和结果显示在这里。';
  }

  @override
  String get storageAddMember => '添加磁盘';

  @override
  String storageAddMemberBody(Object array, Object device) {
    return '将 $device 加入 /dev/$array：替换故障成员，或作为热备盘。上面的数据会丢失。';
  }

  @override
  String get storageRemoveMember => '移除';

  @override
  String storageRemoveMemberBody(Object array, Object device) {
    return '将 $device 标记为故障并从 /dev/$array 移除。阵列会继续运行；如果它是工作成员，阵列会降级。';
  }

  @override
  String get storageDeleteRaid => '删除阵列';

  @override
  String storageDeleteRaidBody(Object array) {
    return '停止 /dev/$array 并清除成员上的 RAID 标记。其中的数据会丢失。';
  }

  @override
  String get storageDestroyPool => '销毁存储池';

  @override
  String storageDestroyPoolBody(Object name) {
    return '销毁存储池 $name 及其中的所有数据。';
  }

  @override
  String get storageScrub => '数据校验';

  @override
  String storageScrubBody(Object name) {
    return '读取存储池 $name 的全部数据并修复可修复的错误，在后台运行。';
  }

  @override
  String get storageState => '状态';

  @override
  String get storageHealthy => '正常';

  @override
  String get storageDegraded => '已降级';

  @override
  String storageSync(Object action) {
    return '同步（$action）';
  }

  @override
  String get storageFaulty => '故障';

  @override
  String get storageSpare => '热备';

  @override
  String get storageActive => '工作中';

  @override
  String get storageScan => '上次扫描';

  @override
  String storageErrors(Object count) {
    return '$count 个错误';
  }

  @override
  String get storageNoDisks => '没有磁盘';

  @override
  String get storageNoArrays => '没有阵列';

  @override
  String get storageNoPools => '没有存储池';

  @override
  String get storageNoMdadm => '未安装 mdadm，无法在此创建或修改阵列。';

  @override
  String get storageNoZfs => '未安装 ZFS（zfsutils）。';

  @override
  String storageTypeToConfirm(Object word) {
    return '输入 $word 以确认';
  }

  @override
  String get storageConfirmationMismatch => '输入的确认内容不匹配。';

  @override
  String storageInUse(Object device) {
    return '$device 正在使用中。';
  }

  @override
  String get storageHealthRead => '读取磁盘健康';

  @override
  String get storageHealthWearing => '有损耗';

  @override
  String get storageHealthFailing => '故障';

  @override
  String get storageHealthAsleep => '休眠中';

  @override
  String get storageHealthUnsupported => '无 SMART';

  @override
  String storageTemperature(Object value) {
    return '$value °C';
  }

  @override
  String storagePowerOn(Object hours) {
    return '通电 $hours 小时';
  }

  @override
  String storageBadSectors(Object count) {
    return '$count 个坏扇区';
  }

  @override
  String storageTesting(Object percent) {
    return '自检中：剩余 $percent%';
  }

  @override
  String get storageGrowPartition => '扩展分区';

  @override
  String storageGrowPartitionBody(Object device) {
    return '把 $device 扩展到其后的空闲空间，之后再扩展其文件系统。';
  }

  @override
  String get storageEncrypt => '加密（LUKS）';

  @override
  String get storagePassphrase => '密码短语';

  @override
  String get storagePassphraseAgain => '再次输入';

  @override
  String get storagePassphraseHint => '至少 8 个字符。没有它数据将无法读取，请妥善保管。';

  @override
  String get storageInvalidPassphrase => '密码短语需为 8 到 512 个字符，且不能换行。';

  @override
  String get storagePassphrasesDiffer => '两次输入的密码短语不一致。';

  @override
  String get storageEncrypted => '已加密';

  @override
  String get storageLocked => '已锁定';

  @override
  String get storageUnlock => '解锁';

  @override
  String storageUnlockBody(Object device) {
    return '用密码短语打开 $device。';
  }

  @override
  String get storageLock => '锁定';

  @override
  String storageLockBody(Object device) {
    return '关闭 $device。需要先卸载其文件系统。';
  }

  @override
  String get storageReplace => '替换';

  @override
  String storageReplaceBody(Object name, Object old, Object replacement) {
    return '用 $replacement 替换存储池 $name 中的 $old。存储池会把数据复制到新盘上，$replacement 上的数据会丢失。';
  }

  @override
  String get storageAttach => '镜像';

  @override
  String storageAttachBody(Object existing, Object replacement) {
    return '把 $existing 镜像到 $replacement。$replacement 上的数据会丢失。';
  }

  @override
  String get storageAddSpare => '添加热备盘';

  @override
  String storageAddSpareBody(Object devices, Object name) {
    return '把 $devices 作为热备盘加入存储池 $name。这些盘上的数据会丢失。';
  }

  @override
  String get storageRemoveDevice => '移除';

  @override
  String storageRemoveDeviceBody(Object device, Object name) {
    return '把 $device 移出存储池 $name。';
  }

  @override
  String get storageOnline => '恢复在线';

  @override
  String storageOnlineBody(Object device, Object name) {
    return '让 $device 重新加入存储池 $name，并扩展到整块硬盘。';
  }

  @override
  String get storageDetails => '详情';

  @override
  String get storageAttributes => '属性';

  @override
  String get storageAttrValue => '当前值';

  @override
  String get storageAttrWorst => '最差值';

  @override
  String get storageAttrThresh => '阈值';

  @override
  String get storageSelfTests => '自检记录';

  @override
  String get storageTestShort => '简短';

  @override
  String get storageTestLong => '完整';

  @override
  String get storageTestPassed => '通过';

  @override
  String get storageTestFailed => '失败';

  @override
  String get storageTestAborted => '已中止';

  @override
  String storageAtHours(Object hours) {
    return '于 $hours 小时';
  }

  @override
  String get storageNothingToShow => '没有可显示的内容';

  @override
  String get storageLongTest => '完整自检';

  @override
  String storageSmartLongTestBody(Object device) {
    return '在 $device 上启动完整自检，会读取整块硬盘，大容量硬盘需要几个小时。';
  }

  @override
  String get storageMountedInside => '请先卸载其文件系统。';

  @override
  String get storageNotRemovable => '此处仅支持移除热备盘或缓存盘。';

  @override
  String get storageNotGrowable => '无法在此扩容该设备。';

  @override
  String get storageOverlapping => '请选择互不重叠的设备。';

  @override
  String get storageInvalidDevice => '设备无效或已不可用。';

  @override
  String get storageInvalidMountpoint => '挂载点无效。';

  @override
  String get storageInvalidName => '名称无效。';

  @override
  String get storageInvalidFilesystem => '不支持该文件系统。';

  @override
  String get storageInvalidLabel => '卷标无效。';

  @override
  String get storageInvalidLevel => 'RAID 级别或存储池布局无效。';

  @override
  String get storageTooFewDevices => '所选的有效设备数量不足。';

  @override
  String get storageKeyRequired => '需要输入密码短语。';

  @override
  String get storageExpand => '扩展';

  @override
  String storageExpandBody(Object device) {
    return '把 $device 上的文件系统扩展到整个设备，期间保持挂载。';
  }

  @override
  String get storageGrowRaid => '扩容';

  @override
  String storageGrowRaidBody(Object array, Object device) {
    return '把 $device 作为新的工作成员加入 /dev/$array。RAID 1 会多一份镜像；RAID 5 和 6 在重塑完成后增加容量，重塑可能需要几个小时，完成后再扩展其文件系统。$device 上的数据会丢失。';
  }

  @override
  String get storageAddToPool => '添加磁盘';

  @override
  String storageAddToPoolBody(Object devices, Object layout, Object name) {
    return '把 $devices 以 $layout 加入存储池 $name 以增加容量。加入后无法移除，磁盘上的数据会丢失。';
  }

  @override
  String get sharingTitle => '共享';

  @override
  String get sharingSmb => 'SMB';

  @override
  String get sharingNfs => 'NFS';

  @override
  String get sharingService => '服务';

  @override
  String get sharingRunning => '运行中';

  @override
  String get sharingStopped => '已停止';

  @override
  String get sharingNfsServer => 'NFS 服务器';

  @override
  String get sharingNoSamba => '未安装 Samba。Windows、macOS 和 Linux 都能打开 SMB 共享。';

  @override
  String get sharingNoNfs => '未安装 NFS 服务器。Linux 和 macOS 可以挂载 NFS 导出。';

  @override
  String get sharingInstallSamba => '安装 Samba';

  @override
  String get sharingInstallSambaBody => '使用系统的包管理器安装 Samba。';

  @override
  String get sharingInstallNfs => '安装 NFS 服务器';

  @override
  String get sharingInstallNfsBody => '使用系统的包管理器安装 NFS 服务器。';

  @override
  String get sharingAddShare => '添加共享';

  @override
  String get sharingAddExport => '添加导出';

  @override
  String get sharingEdit => '编辑';

  @override
  String get sharingRemove => '移除';

  @override
  String get sharingSave => '保存';

  @override
  String sharingSaveSmbBody(Object name, Object path) {
    return '通过 SMB 以 $name 共享 $path，然后重新加载 Samba。';
  }

  @override
  String sharingSaveNfsBody(Object path) {
    return '通过 NFS 导出 $path，然后重新加载导出列表。';
  }

  @override
  String sharingRemoveSmbBody(Object name) {
    return '停止共享 $name。文件夹和其中的文件会保留。';
  }

  @override
  String sharingRemoveNfsBody(Object path) {
    return '停止导出 $path。文件夹和其中的文件会保留。';
  }

  @override
  String get sharingElsewhere => '在 ServerBox 之外设置';

  @override
  String get sharingNoShares => '没有 SMB 共享';

  @override
  String get sharingNoExports => '没有 NFS 导出';

  @override
  String get sharingReadOnly => '只读';

  @override
  String get sharingReadWrite => '读写';

  @override
  String get sharingGuest => '访客';

  @override
  String get sharingGuestLabel => '允许网络中的任何人无需账户访问';

  @override
  String get sharingUsersHint => '允许访问的账户（都不勾选：所有设置了 SMB 密码的账户）：';

  @override
  String get sharingFolder => '文件夹';

  @override
  String get sharingFolderHint => '服务器上的文件夹，例如在存储中挂载的硬盘。';

  @override
  String get sharingComment => '描述';

  @override
  String get sharingPasswords => 'SMB 密码';

  @override
  String get sharingPasswordsBody => 'Samba 使用独立的密码：为每个要连接的账户设置一个。';

  @override
  String get sharingSetPassword => '设置密码';

  @override
  String get sharingNewPassword => '新的 SMB 密码';

  @override
  String get sharingNewPasswordAgain => '再次输入';

  @override
  String get sharingPasswordsDiffer => '两次输入的密码不一致。';

  @override
  String get sharingClientsHint =>
      '允许挂载的客户端：* 表示任何人，也可以是主机名、地址或网段，例如 192.168.1.0/24。';

  @override
  String get sharingClient => '客户端';

  @override
  String get sharingAddClient => '添加客户端';

  @override
  String get sharingSquashRoot => 'root 映射为 nobody';

  @override
  String get sharingSquashAll => '所有用户映射为 nobody';

  @override
  String get sharingSquashNone => 'root 保持 root';

  @override
  String sharingNotAFolder(Object path) {
    return '$path 不是服务器上的文件夹。';
  }

  @override
  String sharingRefused(Object detail) {
    return '新配置未通过检查，已恢复原配置：$detail';
  }

  @override
  String get sharingDuplicate => '已有共享使用这个名称或文件夹。';

  @override
  String get sharingInvalidName => '名称只能包含字母、数字和 _ . -，最多 32 个字符。';

  @override
  String get sharingInvalidPath => '文件夹必须是绝对路径，不能包含引号、反斜杠或 ..';

  @override
  String get sharingInvalidClient => '客户端可以是 *、主机名、地址或网段。';

  @override
  String get sharingInvalidPassword => '不能使用这个密码。';

  @override
  String get sharingTimeMachineOption => 'Time Machine 备份（Mac）';

  @override
  String get sharingRecycleOption => '将删除的文件保留在 .recycle 中';

  @override
  String get sharingTimeMachine => 'Time Machine';

  @override
  String get sharingRecycle => '回收站';

  @override
  String get sharingConnectedNow => '当前连接';

  @override
  String get sharingNobodyConnected => '当前没有连接';

  @override
  String get sharingShowConnections => '查看连接';

  @override
  String get sharingShowConnectionsBody => '以 root 身份读取当前连接信息。';

  @override
  String get sharingConnectionsLinuxOnly => '共享管理目前仅支持 Linux 服务器。';

  @override
  String get agentThisDevice => '本机';

  @override
  String get agentSource => '来源';

  @override
  String agentDeleteRemoteTip(String server) {
    return '该任务将在 $server 上删除。';
  }

  @override
  String get agentPlan => '计划';

  @override
  String get agentRemoteGone => '服务器上已没有这个任务。';

  @override
  String agentRemoteReplyHint(String server) {
    return '回复 $server 上的任务';
  }

  @override
  String agentRemoteStatus(String server, String status) {
    String _temp0 = intl.Intl.selectLogic(status, {
      'queued': '排队中',
      'running': '运行中',
      'waiting': '等待你操作',
      'done': '已完成',
      'failed': '失败',
      'cancelled': '已停止',
      'other': '',
    });
    return '$server · $_temp0';
  }

  @override
  String agentRemoteAlways(String rule) {
    return '始终允许 $rule';
  }

  @override
  String agentRemoteTypeToRun(String name) {
    return '输入 $name 以运行';
  }

  @override
  String get agentRemoteRunAnyway => '仍然运行';

  @override
  String agentRemoteSudoFor(String user) {
    return '$user 的密码';
  }

  @override
  String get agentRemoteSudoWrong => '密码错误';

  @override
  String get agentRemoteSudoRemember => '记住 15 分钟';

  @override
  String agentNewOn(String place) {
    return '新建于 $place';
  }

  @override
  String agentRemoteNewHint(String server) {
    return '向 $server 上的 agent 提问，或交给它一个任务。';
  }

  @override
  String get agentModeBypassWarn => '全部放行：删除、重启和修改配置都会直接执行，不再询问。';

  @override
  String get webApps => 'Web 应用';

  @override
  String get webAppUnhealthy => '异常';

  @override
  String get webAppDown => '不可用';

  @override
  String get webAppInstalling => '正在安装';

  @override
  String get webAppsEmpty => '还没有 Web 应用。请在 Monitor 面板的 App Store 中部署。';

  @override
  String get deskAppOpensInPanel => '在面板中打开';

  @override
  String get webAppVersion => '版本';

  @override
  String get webAppHomepage => '主页';

  @override
  String webAppUpdate(String version) {
    return '有新版本 $version，请在 Monitor 面板中更新。';
  }

  @override
  String noticeStackDown(String app) {
    return '$app已停止运行';
  }

  @override
  String noticeStackDownBody(String services) {
    return '未运行的服务：$services。';
  }

  @override
  String get noticeStackDownBodyEmpty => '没有容器在运行。';

  @override
  String noticeStackUnhealthy(String app) {
    return '$app运行异常';
  }

  @override
  String noticeStackUnhealthyBody(String services) {
    return '健康检查失败的服务：$services。';
  }

  @override
  String noticeStackBack(String app) {
    return '$app已恢复运行';
  }

  @override
  String get noticeStackBackBody => '所有容器均已运行。';

  @override
  String noticeStackUpdate(String app) {
    return '$app有可用更新';
  }

  @override
  String noticeStackUpdateBody(String project, String version, String current) {
    return '可安装$project $version（当前版本：$current）。';
  }

  @override
  String noticeStorageArrayDegraded(String array) {
    return '/dev/$array 已降级';
  }

  @override
  String get noticeStorageArrayDegradedBody => '有成员故障或缺失，阵列当前没有冗余。';

  @override
  String noticeStorageArrayBack(String array) {
    return '/dev/$array 已恢复正常';
  }

  @override
  String get noticeStorageArrayBackBody => '所有成员都在工作。';

  @override
  String noticeStoragePoolUnhealthy(String pool, String health) {
    return '存储池 $pool 状态为 $health';
  }

  @override
  String get noticeStoragePoolUnhealthyBody => '请打开「存储」查看异常设备。';

  @override
  String noticeStoragePoolBack(String pool) {
    return '存储池 $pool 已恢复在线';
  }

  @override
  String get noticeStoragePoolBackBody => '所有设备都在工作。';

  @override
  String noticeStorageDiskFailing(String device) {
    return '$device 即将故障';
  }

  @override
  String get noticeStorageDiskFailingBody => 'SMART 健康检查或自检未通过，请尽快迁移数据并更换磁盘。';

  @override
  String noticeStorageDiskSectors(String device, int count) {
    return '$device 有 $count 个坏扇区';
  }

  @override
  String noticeStorageDiskSectorsBody(int was) {
    return '此前为 $was 个。坏扇区数量增加通常预示磁盘即将损坏，请及时备份数据。';
  }

  @override
  String noticeStorageMaintenanceFailed(String task) {
    return '存储维护未能运行：$task';
  }

  @override
  String get storageTaskScrub => '校验存储池和阵列';

  @override
  String get storageTaskSmartShort => 'SMART 简短自检';

  @override
  String get storageTaskSmartLong => 'SMART 完整自检';

  @override
  String get storageNeedsSudo =>
      '执行此操作需要免密 sudo 权限。请以 root 身份运行 Monitor，或按上方说明配置 sudoers。';

  @override
  String get monitorTab => 'Monitor';

  @override
  String get monitorOverview => '概览';

  @override
  String get monitorNotices => '通知';

  @override
  String get monitorAudit => '审计日志';

  @override
  String get monitorLive => '会话与设备';

  @override
  String get monitorNoAgents => '还没有通过 Monitor 连接的服务器。';

  @override
  String get monitorNotOffered => '此 Monitor 版本不提供该功能，请更新 Monitor。';

  @override
  String get monitorAlertsNotOffered => '此 Monitor 版本不报告告警。';

  @override
  String get monitorAlertsNone => '没有正在触发的规则。';

  @override
  String monitorFiringFor(String duration) {
    return '已持续 $duration';
  }

  @override
  String monitorAgentUpdate(String version) {
    return '可更新到 $version';
  }

  @override
  String monitorUnread(int count) {
    return '$count 条未读';
  }

  @override
  String monitorAppsUnwell(int count) {
    return '异常应用：$count';
  }

  @override
  String monitorAppsUpdates(int count) {
    return '应用更新：$count';
  }

  @override
  String get monitorUpdatesOnly => '仅看有更新';

  @override
  String get monitorNoUpdates => '没有可更新的应用。';

  @override
  String get monitorNoticesEmpty => '没有通知。';

  @override
  String get monitorMarkAllRead => '全部标为已读';

  @override
  String get monitorAuditExec => '命令';

  @override
  String get monitorAuditMachine => '主机管理';

  @override
  String get monitorAuditListen => '监听端口';

  @override
  String get monitorAuditTicket => '连接票据';

  @override
  String get monitorAuditPush => '通知渠道';

  @override
  String get monitorAuditAdmin => '账户';

  @override
  String get monitorAuditDenied => '已拒绝';

  @override
  String get monitorLoadMore => '加载更多';

  @override
  String get monitorLiveSessions => '终端会话';

  @override
  String get monitorLiveConnections => '连接';

  @override
  String get monitorLiveWatchTokens => '手表与小组件令牌';

  @override
  String get monitorLiveDevices => '已登录的设备';

  @override
  String get monitorLiveDevicesTip =>
      '移除设备记录后，该设备下次登录将重新受账户级失败次数限制；但已保存密码的客户端仍会自动重新登录。如需彻底阻止某台设备访问，请修改 Monitor 密码。';

  @override
  String get monitorLiveAttached => '已连接';

  @override
  String get monitorLiveDetached => '已断开';

  @override
  String get monitorLiveEnd => '结束';

  @override
  String get monitorLiveRevoke => '撤销';

  @override
  String get monitorLiveForget => '忘记';

  @override
  String monitorLiveEndSessionConfirm(String name) {
    return '结束终端会话“$name”？其中运行的程序会停止。';
  }

  @override
  String monitorLiveEndConnectionConfirm(String name) {
    return '结束到 $name 的连接？';
  }

  @override
  String monitorLiveRevokeConfirm(String name) {
    return '撤销 $name 的令牌？在重新设置之前它将停止更新。';
  }

  @override
  String monitorLiveForgetConfirm(String name) {
    return '忘记 $name？';
  }

  @override
  String monitorLiveExpires(String time) {
    return '$time 过期';
  }

  @override
  String get monitorLiveStream => '中转连接';

  @override
  String get monitorLiveAccepted => '转发连接';

  @override
  String get monitorLiveConsole => '控制台';

  @override
  String monitorAgentsCount(int count) {
    return '$count 个 Monitor';
  }

  @override
  String get monitorStatOnline => '在线';

  @override
  String get monitorStatFiring => '正在告警';

  @override
  String get monitorStatUnread => '未读通知';

  @override
  String get monitorStatUpdates => '应用更新';

  @override
  String get monitorAuditEmpty => '没有符合条件的记录。';

  @override
  String get monitorLiveNoSessions => '没有打开的终端会话。';

  @override
  String get monitorLiveNoConnections => '没有转发或中转的连接。';

  @override
  String get monitorLiveNoTokens => '没有配对的手表或小组件。';

  @override
  String get monitorLiveNoDevices => '没有登录过的设备。';

  @override
  String get monitorUpdateAgent => '更新 Monitor';

  @override
  String get monitorAgentTooOldTip => '更新步骤见 Monitor 标签页。';

  @override
  String get monitorAgentTooOldBody =>
      '此 Monitor 版本过旧，尚不支持单密码登录。升级后将默认使用原首个管理员账户的密码。';

  @override
  String monitorAgentOutdatedBody(String latest, String running) {
    return '已发布 $latest，此 Monitor 运行的是 $running。';
  }

  @override
  String get monitorUpdateRunHint => '在服务器上，以安装 Monitor 时所用的账户运行：';

  @override
  String get monitorUpdateSshHint =>
      '将在终端中执行升级脚本。若 Monitor 为系统级服务，请按终端提示输入 sudo 密码。';

  @override
  String get monitorUpdateNoSsh => 'App 无法在此服务器上打开终端，请自行在服务器上运行。';

  @override
  String get monitorUpdateDocker => '用 Docker 运行？请拉取新镜像并重建容器。';

  @override
  String get monitorUpdateAfter => 'Monitor 重启后，刷新 Monitor 标签页。';

  @override
  String get monitorUpdateInTerminal => '在终端中运行';

  @override
  String get monitorHowToUpdate => '如何更新';

  @override
  String get monitorUpdateNix => '通过 NixOS 模块安装：请在系统配置中更新并重新 rebuild。';

  @override
  String get noticeAgentUpdate => 'Monitor 有可用更新';

  @override
  String get monitorUpdateLegacyUser => '账户名';

  @override
  String get monitorUpdateLegacyHint =>
      '这个 Monitor 仍需账户名和密码登录：填写 App 之前使用的账户名（通常是 admin），密码使用已保存的密码。';

  @override
  String get monitorUpdateNow => '立即更新';

  @override
  String get monitorUpdating => '正在更新…';

  @override
  String get monitorUpdateRestarting => 'Monitor 正在重启，连接几秒后恢复…';

  @override
  String monitorUpdateDone(String version) {
    return '已更新：Monitor 现在运行 $version。';
  }

  @override
  String get monitorUpdateFailed => '更新失败，输出见上方。';

  @override
  String get monitorUpdateAgentHint =>
      '升级脚本在独立会话中运行，Monitor 重启不会中断升级流程。重启期间连接会短暂断开几秒，随后自动恢复。';

  @override
  String get monitorUpdateSudoPassword => 'sudo 密码';

  @override
  String get monitorUpdateSudoHint => '更新 OpenRC 服务需要 root 权限。密码仅本次使用，不会保存。';

  @override
  String get monitorUpdateSudoRefused => 'sudo 不接受这个密码。';

  @override
  String get monitorUpdateNoAnswer => 'Monitor 没有恢复，请到服务器上检查。';

  @override
  String get keyArrowDown => '下箭头';

  @override
  String get keyArrowLeft => '左箭头';

  @override
  String get keyArrowRight => '右箭头';

  @override
  String get keyArrowUp => '上箭头';

  @override
  String get keyControl => 'Ctrl 键';

  @override
  String get keyEscape => 'Esc 键';

  @override
  String get keyPageDown => '向下翻页';

  @override
  String get keyPageUp => '向上翻页';

  @override
  String get termTextView => '以文本查看';

  @override
  String termTextLetGo(int count) {
    return '更早的输出已不再保留：$count 行';
  }

  @override
  String get systemGroups => '用户组';

  @override
  String get userGid => 'GID';

  @override
  String get userGroupMembers => '成员';

  @override
  String get userPrimaryMembers => '主组成员';

  @override
  String get userSystemGroup => '系统组';

  @override
  String get userMembersHint => 'alice,bob';

  @override
  String get userRegularGroup => '普通组';

  @override
  String get termMetricsBar => '终端下方显示服务器状态';

  @override
  String get termMetricsBarTip => 'CPU、内存、网络、磁盘，与服务器卡片一致；手机上位于虚拟按键上方。';

  @override
  String get launchFailedTitle => 'ServerBox 无法启动';

  @override
  String get launchFailedBody => '请复制下方的错误信息，连同日志文件一起在 GitHub issue 中反馈。';

  @override
  String launchFailedLogs(String path) {
    return '日志：$path';
  }

  @override
  String get reconnect => '重新连接';

  @override
  String get reconnectEndsShell =>
      '未检测到可恢复的 tmux 会话，重新连接将终止当前 Shell 及其中的运行程序，并清空屏幕输出。';

  @override
  String get handedness => '惯用手';

  @override
  String get handednessLeft => '左手';

  @override
  String get handednessRight => '右手';

  @override
  String get handednessTip => '当所选惯用手一侧存在系统侧栏时，将导航栏停靠在同一侧，方便单手操作。';

  @override
  String get storeUnreadableTitle => '无法打开之前的数据';

  @override
  String get storeUnreadableKeyLost =>
      '系统密钥库中已没有用于加密 ServerBox 数据的密钥。系统重置了密钥库、密钥环服务不可用，或通过换机工具等方式从其他设备复制了应用数据时，会出现这种情况。缺少该密钥就无法解密数据，因此 ServerBox 以空数据启动。';

  @override
  String get storeUnreadableKeyRejected =>
      '系统密钥库中的密钥无法打开 ServerBox 的数据：数据由其他密钥加密，或文件已损坏。ServerBox 以空数据启动。';

  @override
  String storeUnreadableKept(String path) {
    return '旧文件保留在：\n$path\n恢复备份即可找回服务器。';
  }

  @override
  String get storeKeyLostAsk =>
      '系统密钥库中没有用于加密 ServerBox 数据的密钥。如果密钥库或密钥环只是暂时不可用（例如尚未解锁），请重试。否则可以以空数据启动，旧文件会保留。';

  @override
  String get storeKeyLostStartEmpty => '以空数据启动';

  @override
  String get storeVaultFailedAsk =>
      '系统密钥库无法解密用于加密 ServerBox 数据的密钥。如果只是密钥库这一次出错，请重试，必要时先重启设备。如果每次都失败，数据将无法解密，可以以空数据启动，旧文件会保留。以空数据启动也会清除备份密码、WebDAV 和 GitHub 凭据以及已保存的 sudo 密码。';

  @override
  String get storeVaultFailedRootHint =>
      '在已 root 的设备上，拦截系统密钥库的模块（例如 TrickyStore）会导致此问题。请把本应用移出该模块的目标列表，然后以空数据启动。';

  @override
  String get storeUnreadableVaultFailed =>
      '系统密钥库无法解密用于加密 ServerBox 数据的密钥，因此 ServerBox 重置了密钥库中的条目并以空数据启动。备份密码、WebDAV 和 GitHub 凭据以及已保存的 sudo 密码需要重新输入。';

  @override
  String get hostCertAuthorities => '主机证书颁发机构';

  @override
  String get hostCertAuthoritiesTip =>
      '由这些 CA 签发证书的主机将直接被信任，不再询问，等同于 OpenSSH 的 @cert-authority；其他主机仍在首次连接时询问。主机为逗号分隔的匹配规则，支持 * 和 ?，以 ! 排除；非 22 端口按 [host]:port 匹配。';

  @override
  String get hostCertAuthorityInvalid =>
      '不是支持的 SSH 公钥（ssh-ed25519、ssh-rsa 或 ecdsa-sha2-*）';

  @override
  String get hostCertAuthorityNoHosts => '请填写适用的主机匹配规则，例如 *';

  @override
  String get hostCertAuthorityExists => '已在列表中';

  @override
  String get addToHomeScreen => '添加到主屏幕';

  @override
  String transfersActive(int count) {
    return '$count 个传输';
  }

  @override
  String get syncKeyRotate => '更换同步密钥';

  @override
  String get discoverIntro => '找到可以添加为服务器的机器。';

  @override
  String get lan => '局域网';

  @override
  String get discoveryScan => '扫描';

  @override
  String get discoveryScanAgain => '重新扫描';

  @override
  String get discoveryScanning => '正在扫描…';

  @override
  String discoveryFound(int count) {
    return '找到 $count 台';
  }

  @override
  String discoverySelected(int count) {
    return '已选 $count 台';
  }

  @override
  String discoveryAddN(int count) {
    return '添加 $count 台';
  }

  @override
  String discoveryAddedN(int count) {
    return '已添加 $count 台';
  }

  @override
  String get discoveryAdded => '已添加';

  @override
  String get discoveryExists => '已存在';

  @override
  String get localServerNoSsh => '无需 SSH';

  @override
  String get introWelcome =>
      '通过 SSH 或 Monitor 查看 Linux、Unix 和 Windows 服务器的状态，并使用终端、文件和容器管理。';

  @override
  String get security => '安全';

  @override
  String get sshConfig => 'SSH 配置';

  @override
  String get tailscaleStopped => 'Tailscale 未运行';

  @override
  String get tailscaleStoppedTip => '本机已安装 Tailscale，但未连接到 tailnet。';

  @override
  String get cloudflareApiToken => 'API 令牌';

  @override
  String get cloudflareApiTokenTip =>
      '需要 Account · Cloudflare Tunnel · Read 权限。';

  @override
  String get discoveryChooseFile => '选择文件';

  @override
  String get discoveryOnline => '在线';

  @override
  String get discoveryOffline => '离线';

  @override
  String get discoverySelectAll => '全选';

  @override
  String get discoveryFilter => '按名称或地址筛选';

  @override
  String get discoverySameMachine => '同一台机器，多个地址';

  @override
  String get discoveryPrimaryAddress => '主地址';

  @override
  String get discoveryAlternateAddress => '备用地址';

  @override
  String get agentPermsGroup => 'Agent';

  @override
  String get discardUnsaved => '放弃未保存的修改？';

  @override
  String get syncAuto => '自动同步';

  @override
  String get syncOff => '关闭';

  @override
  String get syncDone => '已同步';

  @override
  String syncLastAt(String time) {
    return '上次同步 $time';
  }

  @override
  String get syncNow => '立即同步';

  @override
  String syncSwitchBody(String name) {
    return '将停止与 $name 自动同步，已保存在 $name 的备份不会删除。';
  }

  @override
  String get bakPwdSet => '已设置';

  @override
  String get bakPwdNotSet => '未设置';

  @override
  String get syncChannel => '渠道';

  @override
  String get syncStateFailed => '同步失败';

  @override
  String get syncStatePassword => '密码不一致';

  @override
  String get syncStateUpdate => '需要更新';

  @override
  String get syncStateRunning => '同步中';

  @override
  String syncRefused(String reason) {
    return 'LK Cloud 拒绝了同步（$reason）';
  }

  @override
  String get sshAgent => 'ssh-agent';

  @override
  String get sshAgentForward => '转发到服务器';

  @override
  String sshAgentUnset(String name) {
    return '无法从 $name 找到 ssh-agent 的 socket';
  }

  @override
  String get sshAgentUnsupported => '此设备无法使用 ssh-agent';

  @override
  String sshAgentNotPipe(String path) {
    return 'Windows 上需通过 named pipe 连接 ssh-agent，$path 不是 named pipe';
  }

  @override
  String sshAgentUnreachable(String path, String reason) {
    return '无法连接 $path 的 ssh-agent：$reason';
  }

  @override
  String get bmcLocator => '定位灯';

  @override
  String get bmcBoot => '启动覆盖';

  @override
  String get bmcBootDisabled => '默认顺序';

  @override
  String get bmcBootOnce => '仅下次启动';

  @override
  String get bmcBootContinuous => '每次启动';

  @override
  String get bmcBootTarget => '设备';

  @override
  String get bmcVirtualMedia => '虚拟介质';

  @override
  String get bmcInsertMedia => '插入';

  @override
  String get bmcEjectMedia => '弹出';

  @override
  String get bmcImageUrl => '镜像 URL';

  @override
  String get bmcImageUrlInvalid => '需要镜像的 http(s)、NFS 或 SMB 地址，且不含凭据';

  @override
  String get bmcDrives => '硬盘';

  @override
  String get bmcNoStorage => '该服务未提供存储信息';

  @override
  String bmcClearLogConfirm(String log, String server) {
    return '清空 $server 上的 $log？';
  }

  @override
  String get bmcEntriesTruncated => '仅显示最新的条目';

  @override
  String get bmcDrivesTruncated => '仅显示前面的几块硬盘';

  @override
  String get shareStatus => '分享状态';

  @override
  String get hideServerName => '隐藏服务器名称';

  @override
  String get hideSystemVersion => '隐藏系统版本';

  @override
  String get average => '平均';

  @override
  String get monitorMcpAccess => 'MCP 访问';

  @override
  String get monitorMcpEndpoint => '端点';

  @override
  String get monitorMcpGlobalPolicy => '全局权限';

  @override
  String get monitorMcpTokens => 'Token';

  @override
  String get monitorMcpNewToken => '新建 token';

  @override
  String get monitorMcpDays => '天数';

  @override
  String get monitorMcpCreated => 'Token';

  @override
  String get monitorMcpRevoke => '撤销';

  @override
  String monitorMcpRevokeHint(String name) {
    return '撤销 $name？';
  }

  @override
  String get monitorMcpLastUsed => '最后使用';

  @override
  String get monitorMcpNeverUsed => '从未使用';

  @override
  String get monitorMcpExpires => '到期';

  @override
  String get monitorMcpExpired => '已过期';

  @override
  String get monitorMcpNoTokens => '暂无 token';

  @override
  String get monitorMcpAllScopes => '全部权限';

  @override
  String get monitorMcpAllowlist => '仅白名单';

  @override
  String get monitorMcpScopeRead => '状态读取';

  @override
  String get monitorMcpScopeFsRead => '读取文件';

  @override
  String get monitorMcpScopeFsWrite => '写入文件';

  @override
  String get monitorMcpScopeExec => '运行命令';

  @override
  String get monitorMcpScopeProcess => '进程管理';

  @override
  String get monitorMcpScopeService => '服务管理';

  @override
  String get monitorMcpScopeContainer => '容器管理';

  @override
  String get monitorMcpScopeCron => '计划任务';

  @override
  String get monitorMcpScopeVirt => '虚拟化';

  @override
  String get monitorMcpScopeStacks => 'Web 应用';

  @override
  String get monitorMcpScopePower => '电源控制';

  @override
  String get monitorMcpNameRequired => '请输入名称。';

  @override
  String get monitorMcpScopesRequired => '至少选择一项权限。';

  @override
  String get monitorMcpPasswordRequired => '请输入密码。';

  @override
  String get appMcpServer => 'MCP 服务器';

  @override
  String get appMcpClient => '工具与 MCP 客户端';

  @override
  String get appMcpAddress => 'IPv4:端口 / [IPv6]:端口';

  @override
  String get appMcpRegistry => 'MCP token 配置文件格式无效。';

  @override
  String get appMcpName => '请输入 token 名称。';

  @override
  String get appMcpBusy => '正在保存另一项 token 修改。';

  @override
  String get appMcpProtect => '无法设置 token 文件的访问权限。';

  @override
  String get appMcpListenBusy => 'MCP 服务器正在切换状态。';

  @override
  String get appMcpInvalidAddress =>
      '请输入 IP 地址和端口，例如 0.0.0.0:49762 或 [::]:49762。';

  @override
  String get uptimer => 'Uptimer';

  @override
  String get uptimerStatusUp => '正常';

  @override
  String get uptimerStatusDown => '离线';

  @override
  String get uptimerStatusMaintenance => '维护中';

  @override
  String get uptimerStatusPaused => '已暂停';

  @override
  String get uptimerStatusUnknown => '未知';

  @override
  String get uptimerTest => '测试';

  @override
  String get uptimerPause => '暂停';

  @override
  String get uptimerResume => '恢复';

  @override
  String get uptimerLatency => '延迟';

  @override
  String get uptimerOutages => '故障记录';

  @override
  String get uptimerNoOutages => '无故障记录';

  @override
  String get uptimerOngoing => '进行中';

  @override
  String get uptimerUpcoming => '计划维护';

  @override
  String get uptimerInterval => '检查间隔';

  @override
  String get uptimerTimeout => '超时';

  @override
  String get uptimerGracePeriod => '宽限期';

  @override
  String get uptimerGroup => '分组';

  @override
  String get uptimerDisplayUrl => '展示链接';

  @override
  String get uptimerTarget => '目标';

  @override
  String get uptimerType => '类型';

  @override
  String get uptimerPublic => '公开状态页';

  @override
  String get uptimerActive => '启用';

  @override
  String get uptimerMethod => '请求方法';

  @override
  String get uptimerFollowRedirects => '跟随重定向';

  @override
  String get uptimerExpectedStatus => '期望状态码';

  @override
  String get uptimerForbiddenStatus => '禁止状态码';

  @override
  String get uptimerHeaders => '请求头';

  @override
  String get uptimerBody => '请求体';

  @override
  String get uptimerKeyword => '包含关键词';

  @override
  String get uptimerForbiddenKeyword => '禁止关键词';

  @override
  String get uptimerMatchContains => '包含';

  @override
  String get uptimerMatchRegex => '正则';

  @override
  String get uptimerPushUrl => '推送地址';

  @override
  String get uptimerRotatePushUrl => '轮换推送地址';

  @override
  String uptimerRotatePushUrlConfirm(String name) {
    return '轮换 $name 的推送地址？旧地址会立即失效。';
  }

  @override
  String get uptimerPushUrlOnce => '仅展示一次，关闭前请妥善保存。';

  @override
  String get uptimerDowntime => '停机时长';

  @override
  String get uptimerLoadMore => '加载更多';

  @override
  String uptimerMinIntervalHint(int sec) {
    return '最小 ${sec}s';
  }

  @override
  String get uptimerSchedule => '检查计划';

  @override
  String get uptimerHttpRequest => 'HTTP 请求';

  @override
  String get uptimerResponseValidation => '响应校验';

  @override
  String get sshTooManyKeysWarning => '选择过多私钥可能触发服务端认证重试上限或导致 IP 被封禁。';

  @override
  String get webdavRemoveConfirm => '清除已保存的 WebDAV 地址与凭据？远端备份不会删除。';

  @override
  String get webdavRemoveActiveConfirm =>
      '清除已保存的 WebDAV 地址与凭据并关闭自动同步？远端备份不会删除。';

  @override
  String get sshProxy => '代理';

  @override
  String get sshProxies => '代理';

  @override
  String get sshRouteDirect => '直连';

  @override
  String get sshRouteCommand => '命令';

  @override
  String get sshRouteTailcat => 'Tailcat';

  @override
  String get tailcatAddress => 'Tailcat 地址';

  @override
  String get tailcatDerpMapUrl => '自定义 DERP 映射 URL';

  @override
  String get tailcatAddressInvalid => '无效的 Tailcat 地址（应以 tc 开头）';

  @override
  String get tailcatDerpMapUrlInvalid =>
      '无效的 DERP 映射 URL（请使用 https://，仅环回或内网地址允许 http://，且不能包含凭据）';

  @override
  String get tailcatScanQr => '扫描 Tailcat 二维码';

  @override
  String get shareOmittedMissingProxy => 'SSH 代理，因为当前设备的代理列表中不存在该记录。';

  @override
  String get shareOmittedTailscale => 'Tailscale 网络绑定。';

  @override
  String get shareOmittedCloudflareToken => 'Cloudflare 服务令牌（尚未同步到本机）。';

  @override
  String get settingsCredentials => '凭据';

  @override
  String get tray => '托盘';

  @override
  String get mosh => 'Mosh';

  @override
  String get moshTip =>
      '基于 UDP 的终端连接，支持本地回显预测与网络漫游。需要服务端安装 mosh-server 且允许 UDP 直连。';

  @override
  String get moshPrediction => '本地预测';

  @override
  String get moshPredictionAdaptive => '自适应';

  @override
  String get moshPredictionAlways => '始终';

  @override
  String get moshPredictionNever => '关闭';

  @override
  String get moshUdpPort => 'UDP 端口';

  @override
  String get moshServerPath => 'mosh-server 路径';

  @override
  String get moshUnavailableViaProxy =>
      '使用跳板机、代理、Tailscale、Tailcat 或 ProxyCommand 时不可用。';

  @override
  String moshLastContactFmt(int sec) {
    return 'Mosh · $sec 秒前失联';
  }

  @override
  String get moshUseSsh => '使用 SSH';

  @override
  String get moshServerNotFound => '服务端未找到 mosh-server。';

  @override
  String get moshUdpTimeout => 'UDP 握手超时，请确认服务端已放行 UDP 60000–61000 端口。';

  @override
  String get appleWatchApp => '手表应用';

  @override
  String get settingsGroupPreferences => '偏好设置';

  @override
  String get settingsGroupDataAbout => '数据与关于';

  @override
  String get syncReset => '重置同步';

  @override
  String get syncResetLocal => '重置本机同步状态';

  @override
  String syncResetLocalTip(String remote) {
    return '清除本机同步状态并重新从 $remote 拉取，不删除云端数据。';
  }

  @override
  String get syncResetRemote => '清空云端同步数据';

  @override
  String syncResetRemoteTip(String remote) {
    return '删除 $remote 上的同步数据与密钥，并以本机数据重新上传。';
  }

  @override
  String syncResetRemoteConfirm(String remote) {
    return '确定删除 $remote 上的同步数据与同步密钥，并以本机数据重新上传吗？其他设备需使用当前备份密码重新同步。';
  }

  @override
  String get aboutOtherApps => '其他应用';

  @override
  String get aboutMosaicItDesc => '本地离线隐私打码';

  @override
  String get aboutLlmBoxDesc => '跨平台多模型 AI 客户端';

  @override
  String get aboutMFuseDesc => '轻量媒体与文件聚合工具';

  @override
  String get aboutAcknowledgements => '致谢';

  @override
  String get aboutContributors => '贡献者';

  @override
  String get aboutParticipants => '参与者';

  @override
  String get aboutMapData => '地图数据';

  @override
  String get tagManage => '管理标签';

  @override
  String get tagHidden => '已隐藏';

  @override
  String get tagDuplicate => '标签已存在';

  @override
  String get tagHideInstead => '仅隐藏';

  @override
  String tagDeleteInUseTip(String tag, int count) {
    return '将从 $count 个项目中移除 #$tag，不会删除项目本身。';
  }

  @override
  String tagDeleteUnusedTip(String tag) {
    return '当前没有项目使用 #$tag。若后续还需复用，可改为关闭开关隐藏。';
  }

  @override
  String tagHiddenToast(String tag) {
    return '已隐藏 #$tag';
  }

  @override
  String tagEnabledToast(String tag) {
    return '已启用 #$tag';
  }

  @override
  String get tagBuiltIn => '内置';

  @override
  String tagEmptyState(String tag) {
    return '#$tag 下暂无项目';
  }

  @override
  String tagDeleteHiddenTip(String tag) {
    return '当前没有项目使用 #$tag。';
  }

  @override
  String get tagAllHidden => '所有标签均已隐藏';

  @override
  String get tailscaleAccount => 'Tailscale 账号';

  @override
  String get tailscaleAccounts => 'Tailscale';

  @override
  String get tailscaleAuthMode => '认证方式';

  @override
  String get tailscaleAuthInteractive => '交互式登录';

  @override
  String get tailscaleAuthKey => 'Auth Key';

  @override
  String get tailscaleControlUrl => '控制服务器地址';

  @override
  String get tailscaleHostname => '节点主机名';

  @override
  String get tailscaleEphemeral => '临时节点';

  @override
  String get tailscaleSignIn => '登录';

  @override
  String get tailscaleConnect => '连接';

  @override
  String get tailscaleDisconnect => '断开';

  @override
  String get tailscaleLogout => '注销';

  @override
  String get tailscaleLogoutConfirm => '从该 Tailnet 注销此设备并清除本地 Tailscale 节点状态？';

  @override
  String get tailscaleStateConnected => '已连接';

  @override
  String get tailscaleStateConnecting => '连接中';

  @override
  String get tailscaleStateNeedsLogin => '需要登录';

  @override
  String get tailscaleStateNeedsApproval => '等待审批';

  @override
  String get tailscaleStateDisconnected => '未连接';

  @override
  String get tailscaleUnavailable => '当前构建未包含用户态 Tailscale 支持。';

  @override
  String get tailscalePeers => '节点';

  @override
  String get tailscaleNoPeers => '此 tailnet 中暂无节点。';

  @override
  String tailscalePeersOnline(int online, int total) {
    return '$online/$total 在线';
  }

  @override
  String tailscaleViewAllPeers(int count) {
    return '查看全部 ($count)';
  }

  @override
  String tailscaleShowMobileDevices(int count) {
    return '显示移动设备 ($count)';
  }

  @override
  String get tailscaleBatchImport => '批量导入';

  @override
  String termLiveSessions(int count) {
    return '$count 个活跃';
  }

  @override
  String get termNewShellHere => '新建同机终端';

  @override
  String get hideHostAndIp => '隐藏主机与 IP';

  @override
  String get sharePlainText => '纯文本';

  @override
  String get filePreviewHex => '十六进制';

  @override
  String get filePreviewText => '文本';

  @override
  String get filePreviewTree => '树形';

  @override
  String get filePreviewFormatted => '格式化';

  @override
  String get filePreviewOpenExternal => '使用系统应用打开';

  @override
  String get filePreviewHead => '文件头';

  @override
  String get filePreviewTail => '文件尾';

  @override
  String get filePreviewJumpOffset => '跳转到偏移';

  @override
  String filePreviewTruncated(int count) {
    return '仅显示前 $count 项';
  }

  @override
  String filePreviewDownloading(String name) {
    return '正在下载 $name';
  }

  @override
  String get filePreviewNotFound => '未找到匹配项';

  @override
  String get remoteDesktopShortcuts => '快捷键';

  @override
  String get remoteDesktopHideToolbar => '收起工具栏';

  @override
  String get remoteDesktopDirect => '直连';

  @override
  String get remoteDesktopViaServer => '经由服务器';

  @override
  String get remoteDesktopRightClick => '右键';

  @override
  String get remoteDesktopMiddleClick => '中键';

  @override
  String get remoteDesktopHideKeyboard => '收起键盘';

  @override
  String get settingsNetwork => '网络';

  @override
  String get settingsGroupConnections => '连接';

  @override
  String get smartNoPerm => '需要权限';

  @override
  String get smartStopSudo => '停用免密 sudo';

  @override
  String get smartConfigure => '去配置';

  @override
  String get smartPermSheetTitle => '配置 S.M.A.R.T. 读取权限';

  @override
  String get smartPermSheetSub =>
      'smartctl 需要读取底层块设备。选择授权方式，App 将通过 sudo 自动完成配置并刷新，避免触发 sudo 告警邮件：';

  @override
  String get smartPermTabDisk => '加入 disk 组';

  @override
  String get smartPermTabSudo => '配置 NOPASSWD';

  @override
  String get smartPermDiskNote => '将账号加入 disk 组并自动重连 SSH 使新权限立即生效，无需开启免密 sudo。';

  @override
  String get smartPermMonitorDiskNote =>
      '将 Monitor 服务账号加入 disk 组（仅限 SATA/SCSI），然后重启 Monitor 服务使新权限生效。';

  @override
  String get smartPermSudoNote =>
      '写入独立 sudoers 文件（/etc/sudoers.d/zz-serverbox-smartctl，权限 0440）并自动开启 smartctl 免密 sudo。';

  @override
  String get smartPermMonitorSudoNote =>
      '写入 sudoers 后，在 Monitor 启动环境设置 SBM_SMARTCTL_SUDO=1 并重启服务。';

  @override
  String get smartPermApply => '立即配置';

  @override
  String get smartPermApplying => '正在配置…';

  @override
  String get smartPermApplied => 'S.M.A.R.T. 权限配置完成';

  @override
  String get smartPermFailed => '配置失败';

  @override
  String get smartPermEnableRecheck => '启用免密 sudo 并检测';

  @override
  String get smartPermRecheck => '重新检测';

  @override
  String get smartOpenTerminal => '打开 SSH 终端';

  @override
  String permGrantGroupTitle(String group) {
    return '加入 $group 权限组';
  }

  @override
  String permGrantGroupSub(String group) {
    return '将当前账号加入 $group 组并自动重连 SSH，之后无需反复输入 sudo 密码。';
  }

  @override
  String permGrantGroupNote(String group) {
    return '将账号加入 $group 组并自动重连 SSH，使新权限立即生效。';
  }

  @override
  String permGrantGroupApplied(String group) {
    return '已加入 $group 组';
  }

  @override
  String get routeDialMode => '连接策略';

  @override
  String get routeDialModeGlobal => '跟随全局设置';

  @override
  String get routeDialModeSequential => '按顺序';

  @override
  String get routeDialModeRace => '竞速';

  @override
  String get routeEditorSimple => '简洁';

  @override
  String get routeEditorAdvanced => '高级';

  @override
  String get routeAddRoute => '添加路由';

  @override
  String get routeHop => '中继';

  @override
  String get routeHopThroughServer => '通过服务器';

  @override
  String get routeHopThisDeviceTailscale => '本机 Tailscale 账号';

  @override
  String get routePromoteToShared => '转为共享';

  @override
  String get routeSharedBadge => '共享';

  @override
  String get routePrivateBadge => '私有';

  @override
  String get routeUseSharedCredential => '使用共享凭据';

  @override
  String get routeUseSharedNode => '使用共享节点';

  @override
  String get routePickServerNode => '选择服务器节点';

  @override
  String get sharedCredentials => '共享凭据';

  @override
  String get sharedNodes => '共享节点';

  @override
  String routeAffectedServers(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '影响 $count 台服务器',
      zero: '未被任何服务器使用',
    );
    return '$_temp0';
  }

  @override
  String routeAffectedNodes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '被 $count 个节点引用',
    );
    return '$_temp0';
  }

  @override
  String routeDeleteServerAffected(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '另有 $count 台服务器经此服务器中转，相关路由将被一并移除。',
    );
    return '$_temp0';
  }

  @override
  String routeDeleteServerLeftEmpty(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '以下 $count 台服务器将不再有可用路由：',
    );
    return '$_temp0';
  }

  @override
  String get routeDeleteSharedInUseTitle => '正在使用，无法删除';

  @override
  String routeDeleteSharedInUseBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '仍被 $count 台服务器引用，请先解除引用后再删除。',
    );
    return '$_temp0';
  }

  @override
  String routeDeleteSharedNodesInUse(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '仍被 $count 个节点引用，请先解除引用后再删除。',
    );
    return '$_temp0';
  }

  @override
  String routeDeleteKeyInUse(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '正被 $count 项凭据使用，删除后将从这些凭据中移除该密钥。',
    );
    return '$_temp0';
  }

  @override
  String get routeErrEmpty => '请至少添加一条路由。';

  @override
  String get routeErrNoEnabled => '请至少启用一条路由。';

  @override
  String get routeErrNonDestination => '路由目标必须是 SSH、Monitor 或本机。';

  @override
  String get routeErrLocalNotSole => '本机路由启用时不能同时启用其他路由。';

  @override
  String get routeErrLocalAsVia => '本机节点不能作为中继。';

  @override
  String get routeErrDeviceLocalHasVia =>
      'Tailscale、Tailcat 和 ProxyCommand 不能再经过其他中继。';

  @override
  String get routeErrTailcatOnlySsh => 'Tailcat 仅支持承载 SSH。';

  @override
  String get routeErrCommandOnlySsh => 'ProxyCommand 仅支持承载 SSH。';

  @override
  String get routeErrViaCycle => '中继链存在循环引用。';

  @override
  String get routeErrMissingNode => '引用的节点已不存在。';

  @override
  String get routeErrMissingCredential => '引用的凭据已不存在。';

  @override
  String get routeErrMissingTailscale => '引用的 Tailscale 账号已不存在。';

  @override
  String get routeErrPendingRef => '引用的对象仍在同步中。';

  @override
  String get routeErrCredKindMismatch => '凭据类型与节点不匹配。';

  @override
  String get routeErrInvalidOwnership => '共享对象不能引用私有对象。';

  @override
  String get routeWarnTitle => '保存前请确认路由';

  @override
  String get routeWarnSaveAnyway => '仍然保存';

  @override
  String routeWarnExcessiveDepth(int depth) {
    return '中继链深度（$depth）超过 8 层，会增加延迟和故障点。';
  }

  @override
  String routeWarnTailnetNoHop(String host) {
    return '$host 看起来像 Tailscale 地址，但未配置 Tailscale 账号或中继。';
  }

  @override
  String routeWarnTailscaleNotInPeers(String host, String account) {
    return '$host 不在 $account 的节点列表中。若该地址需经另一台服务器的系统 Tailscale 访问，请改用「通过服务器」。';
  }

  @override
  String get routeCanvasTitle => '拓扑';

  @override
  String get routeCanvasFitView => '适应视图';

  @override
  String get routeCanvasAddRouteVia => '经此节点添加路由';

  @override
  String get routeCanvasChangeHop => '更改上游节点';

  @override
  String get routeCanvasDeviceAnchored => '仅直连本机';

  @override
  String get routeBatchApply => '应用到其他服务器';

  @override
  String get routeBatchApplyReplace => '替换路由';

  @override
  String get routeBatchApplyAppend => '追加路由';

  @override
  String get routeBatchKeepEndpoints => '保留各服务器地址与凭据';

  @override
  String routeBatchAppliedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '已应用路由到 $count 台服务器',
    );
    return '$_temp0';
  }

  @override
  String routeBatchSkippedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '已跳过 $count 台服务器',
    );
    return '$_temp0';
  }

  @override
  String get resolved => '已解决';

  @override
  String get termTitleFormat => '终端标题格式';

  @override
  String get termTitleFormatVars => '变量';

  @override
  String get termTitleFormatPresets => '预设';

  @override
  String get termTitleVarDir => '缩写目录';

  @override
  String get termTitleVarFullDir => '完整目录';

  @override
  String get termTitleVarBin => '程序名';

  @override
  String get termTitleVarOsc => 'OSC 标题';

  @override
  String get termTitleVarServer => '服务器';

  @override
  String get termTitleVarProto => '协议';

  @override
  String get termTitleModeBlocks => '编排';

  @override
  String get termTitleModeTemplate => '模板';

  @override
  String get termTitleOrder => '顺序';

  @override
  String get termTitleSeparator => '分隔符';

  @override
  String get termTitleSepSpace => '空格';

  @override
  String get termTitleEmptyTrack => '点选下方字段添加';

  @override
  String get sshRouteCloudflare => 'Cloudflare';

  @override
  String get cloudflareHostname => '主机名覆盖';

  @override
  String get cloudflareAuthBrowser => '浏览器登录';

  @override
  String get cloudflareAuthServiceToken => '服务令牌';

  @override
  String get cloudflareServiceTokenId => '客户端 ID';

  @override
  String get cloudflareServiceTokenSecret => '客户端密钥';

  @override
  String get cloudflareServiceTokenIncomplete => '需要同时填写客户端 ID 和客户端密钥';

  @override
  String get cloudflareSignInTitle => 'Cloudflare Access';

  @override
  String get cloudflareOpenBrowser => '打开浏览器';

  @override
  String get cloudflareBrowserNotOpened => '浏览器未能打开';

  @override
  String get cloudflareWaitingLogin => '等待登录完成...';

  @override
  String get cloudflareSignedIn => '已登录';

  @override
  String get cloudflareNotSignedIn => '未登录';

  @override
  String get cloudflareSignInRequired => '需要登录 Cloudflare Access';

  @override
  String get cloudflareAccessDenied => 'Cloudflare Access 拒绝了请求';

  @override
  String get cloudflareSignOut => '退出登录';

  @override
  String get cloudflareNoPolicy => '该主机未启用 Cloudflare Access 策略';

  @override
  String get cloudflareLoginTimeout => 'Cloudflare Access 登录超时';

  @override
  String get cloudflareMetadataInvalid => '无法验证 Cloudflare Access 应用';

  @override
  String get cloudflareInvalidHost => 'Cloudflare Tunnel 主机名无效';

  @override
  String get cloudflareInvalidCredential => 'Cloudflare 服务令牌无效';

  @override
  String get cloudflareTunnelFailed => 'Cloudflare Tunnel 连接失败';

  @override
  String get routeErrCloudflareOnlySsh => 'Cloudflare Access 仅支持承载 SSH。';

  @override
  String get localShell => '本机默认 Shell';

  @override
  String get localShellNotFound => '未找到 Shell 可执行文件';

  @override
  String get hostHintTailscaleTitle => 'Tailscale 地址';

  @override
  String get hostHintTailscaleTip => '直连依赖系统 VPN；可切换到高级模式使用 Tailscale 跳板。';

  @override
  String get hostHintCloudflareTip => '请切换到高级模式添加 Cloudflare 跳板连接。';

  @override
  String get hostHintTailcatTip => '请切换到高级模式将其作为 Tailcat 跳板。';

  @override
  String hostHintUseHop(String hop) {
    return '使用 $hop';
  }

  @override
  String get hostHintSwitchAdvanced => '切换到高级模式';

  @override
  String get hostHintProbeCloudflare => '探测';

  @override
  String get viewConnectionTrace => '查看追踪';

  @override
  String get traceTopology => '路径拓扑';

  @override
  String get traceTimeline => '阶段耗时';

  @override
  String get traceThisDevice => '本机';

  @override
  String get traceNotReached => '未到达';

  @override
  String get traceCancelled => '已取消';

  @override
  String get traceEmpty => '暂无内存追踪';

  @override
  String get traceStageTransport => '连接';

  @override
  String get traceStageVerify => '校验';

  @override
  String get traceStageAuth => '认证';

  @override
  String get traceStageConfig => '配置';

  @override
  String get traceModeRace => '竞速';

  @override
  String get traceModeSequential => '顺序';

  @override
  String traceHops(int count) {
    return '$count 跳';
  }

  @override
  String get traceOutcomeOk => '成功';

  @override
  String get traceOutcomeSkip => '跳过';

  @override
  String get traceNetWifi => 'Wi-Fi';

  @override
  String get traceNetCellular => '蜂窝网络';

  @override
  String get traceNetEthernet => '以太网';

  @override
  String get traceNetVpn => 'VPN';

  @override
  String get traceNetBluetooth => '蓝牙';

  @override
  String get traceNetSatellite => '卫星';

  @override
  String get traceNetOther => '其他';

  @override
  String get traceNetNone => '无网络';

  @override
  String get traceNetUnknown => '未知';

  @override
  String get traceFailUnreachable => '不可达';

  @override
  String get traceFailVerifyMismatch => '密钥不匹配';

  @override
  String get traceFailFirstContact => '未验证';

  @override
  String get traceFailAuth => '认证失败';

  @override
  String get traceFailProxyDenial => '代理拒绝';

  @override
  String get traceFailUserDecision => '已取消';

  @override
  String get traceFailConfig => '配置错误';

  @override
  String get traceNodeLocal => '本地';
}

/// The translations for Chinese, as used in Taiwan (`zh_TW`).
class AppLocalizationsZhTw extends AppLocalizationsZh {
  AppLocalizationsZhTw() : super('zh_TW');

  @override
  String get crashCollect => '診斷資料';

  @override
  String get crashCollectIntro => 'ServerBox 會記錄執行期間的資訊，幫助我們診斷和修正問題。';

  @override
  String get crashCollectNone => '不傳送';

  @override
  String get crashCollectNoneTip => '報告只保存在本機。發生崩潰後，你可以手動傳送。';

  @override
  String get crashCollectBasic => '基本資料';

  @override
  String get crashCollectBasicTip =>
      '只包含崩潰資訊，不包含日誌或效能資料。**這些資訊有助於改善 App 和修正問題。**';

  @override
  String get crashCollectFooter =>
      '無論選擇哪個等級，記錄資訊時都會將已知的伺服器名稱、地址和使用者名稱替換為預留位置。之後可以在設定中更改收集等級。';

  @override
  String get privacy => '隱私';

  @override
  String get privacyPolicy => '隱私權政策';

  @override
  String get crashLastRunFailed => 'ServerBox 上次執行時異常結束。';

  @override
  String get crashReportTitle => '當機報告';

  @override
  String get crashReportHint =>
      '這是上次執行的日誌。已知的伺服器名稱和位址已替換為預留位置，但其中可能仍包含其他資訊。提交前請仔細閱讀。';

  @override
  String get crashReportSubmit => '複製並回報';

  @override
  String get preReleaseUpdates => '接收預發布版本更新';

  @override
  String get addSystemPrivateKeyTip => '偵測到尚無私鑰，是否要加入系統預設的私鑰（~/.ssh/id_rsa）？';

  @override
  String get added2List => '已新增至任務清單';

  @override
  String get askAi => '詢問 AI';

  @override
  String get askAiInsertTerminal => '插入終端機';

  @override
  String get remoteDesktop => '遠端桌面';

  @override
  String get askAiRiskReadOnly => '唯讀';

  @override
  String get askAiRiskCaution => '會變更系統';

  @override
  String get askAiRiskUnvetted => '未審核的主機';

  @override
  String get askAiRiskDestructive => '高風險';

  @override
  String get askAiHistory => '對話歷史';

  @override
  String get askAiNewConversation => '新增對話';

  @override
  String get askAiUntitledConversation => '新對話';

  @override
  String get askAiRenameConversation => '重新命名對話';

  @override
  String get askAiDeleteConversationTitle => '刪除這個對話？';

  @override
  String get askAiDeleteConversationTip => '從本機刪除該對話，無法復原。';

  @override
  String get agentNoConversations => '暫無對話';

  @override
  String get agentClearTerminalHistoryTitle => '清除該終端的對話？';

  @override
  String get agentClearTerminalHistoryTip => '該伺服器終端中的對話將從本機刪除，無法復原。';

  @override
  String get agentClearAllHistoryTitle => '清除此裝置上的全部對話？';

  @override
  String get agentClearAllHistoryTip =>
      '此裝置上的全部 Agent 對話（包括各伺服器終端中的）都將被刪除，無法復原。';

  @override
  String get agentTransfer => '匯入或匯出';

  @override
  String get agentExportMarkdown => '匯出為 Markdown';

  @override
  String get agentExportJson => '匯出為 JSON';

  @override
  String get agentExportListMarkdown => '匯出列表為 Markdown';

  @override
  String get agentExportListJson => '匯出列表為 JSON';

  @override
  String get agentExportAll => '匯出全部對話';

  @override
  String get agentImport => '匯入對話';

  @override
  String get agentImportInvalid => '這個檔案不是 Agent 對話匯出檔。';

  @override
  String get agentImportNone => '沒有可匯入的新對話。';

  @override
  String agentImportResult(int imported, int skipped) {
    return '已匯入 $imported 則。跳過已存在的 $skipped 則。';
  }

  @override
  String get agentSshTerminal => '終端';

  @override
  String get agentCommandMayStillRun => '已停止的指令可能仍在伺服器上執行。';

  @override
  String get agentToolShell => '終端指令';

  @override
  String get agentToolReadFile => '讀取檔案';

  @override
  String get agentToolWriteFile => '寫入檔案';

  @override
  String get floatOverTabs => '在其他分頁上懸浮';

  @override
  String get agentToolSshConnect => 'SSH 連線';

  @override
  String get agentToolSshDisconnect => '中斷 SSH';

  @override
  String get agentSshConnectTitle => '連線到新主機';

  @override
  String get agentAuthMethod => '認證方式';

  @override
  String get agentSshConnectTip => 'Agent 請求建立 SSH 連線。請在此輸入密碼。';

  @override
  String get agentAdHocSessions => '暫時連線';

  @override
  String get agentSaveServerTitle => '儲存為伺服器';

  @override
  String get agentSaveServerTip => '這臺主機的資訊和你輸入的密碼將保存在本設備上。';

  @override
  String get agentMonitorOptional => 'Monitor（選填）';

  @override
  String get authFailTip => '認證失敗，請檢查資訊是否正確';

  @override
  String get autoConnect => '自動連線';

  @override
  String get autoRun => '自動執行';

  @override
  String get autoUpdateHomeWidget => '自動更新桌面小工具';

  @override
  String get availableTabs => '可用標籤';

  @override
  String get backupEncrypted => '備份已加密';

  @override
  String get backupPassword => '備份密碼';

  @override
  String get backupPasswordRemoveSynced =>
      '這將移除同一 iCloud 鑰匙圈下所有裝置的備份密碼。重新設定密碼前，這些裝置將暫停同步。';

  @override
  String get backupPasswordRemoved => '備份密碼已移除';

  @override
  String get backupPasswordSet => '備份密碼已設定';

  @override
  String get backupPasswordTip =>
      '用於加密備份與同步資料。各裝置需使用相同密碼，在一台裝置上修改後，請在其他裝置上輸入新密碼。';

  @override
  String get backupPasswordRequired => '備份需要設定備份密碼';

  @override
  String get backupPasswordWrong => '備份密碼錯誤';

  @override
  String get connectAll => '全部連線';

  @override
  String get disconnectAll => '全部斷開';

  @override
  String get distIcon => '發行版標識';

  @override
  String get distIconIntroLegal =>
      '標識只根據本裝置從遠端系統讀取的資訊顯示。這些資訊可能不準確或已過期，也不代表某個衍生版本、重建版本或特定版本。無法識別時會顯示通用圖示。\n\n各標識均為其所有者的商標，此處僅用於說明對應的系統。';

  @override
  String get distIconTip => '在每台伺服器旁顯示一個小標識，表示它可能執行的系統';

  @override
  String get distNameMap => '名稱對應';

  @override
  String get distNameMapTip =>
      '僅當發行版標識檔案在託管位置使用的名稱與 App 中的名稱不一致時才需要設定。鍵填寫 App 使用的名稱，值填寫實際檔名。沒有缺失標識時無需填寫。';

  @override
  String get logoUrl => 'Logo 位址';

  @override
  String get logoUrlTip => '伺服器詳情頁頂部的大圖，按原色顯示。';

  @override
  String get globe => '地球儀';

  @override
  String get locationTip =>
      '此伺服器在地球儀上的顯示位置。緯度在前、經度在後，單位為度，例如 39.9042, 116.4074。';

  @override
  String get markUrl => '標識位址';

  @override
  String get markUrlTip => '清單中伺服器名稱旁邊的小標識。留空則不顯示。\n\n和 Logo 不是同一張圖';

  @override
  String get navTabMenuTip => '長按標籤欄中的標籤，或用鼠標右鍵點擊，可一次性連線或斷開該標籤下的所有伺服器。';

  @override
  String nTags(int count) {
    return '$count 個標籤';
  }

  @override
  String get remoteBackupPasswordRequired => '遠端備份需要非空的備份密碼';

  @override
  String get monitorHttpsRequired => '遠端 Monitor 必須使用 HTTPS，除非已允許它使用 HTTP。';

  @override
  String get monitorAllowInsecureHttp => '允許 HTTP';

  @override
  String get plainHttpTitle => '此 Monitor 使用未加密的 HTTP';

  @override
  String get plainHttpTip => '密碼和 App 要求的所有資料都會以未加密的方式傳送。在你允許連線前，不會傳送任何資料。';

  @override
  String get allowForThisServer => '只對這台伺服器允許';

  @override
  String get viewError => '檢視錯誤';

  @override
  String get copyConnectionTrace => '複製診斷資訊';

  @override
  String get monitorAllowInsecureHttpTip =>
      '僅應在 HTTP 之外具備傳輸加密的可信私有網路中開啟，例如 Tailscale';

  @override
  String monitorHttpTip(String url) {
    return '透過 **Monitor** 的 HTTP 介面讀取此伺服器的狀態，而不是透過 SSH 執行指令。\n\n請先在伺服器上安裝 Monitor。圖表、Watch App 和桌面小工具都需要它。\n\n[如何安裝 Monitor]($url)';
  }

  @override
  String get backupThemesNotRestored => '已還原，但以下主題除外。請從主題商店或原始檔案重新安裝。';

  @override
  String get icloudBackupStateConflict => '偵測到衝突';

  @override
  String get bgRun => '背景執行';

  @override
  String get bgRunTip =>
      '此開關僅代表程式會嘗試於背景執行，能否成功取決於系統權限。在原生 Android 上，請關閉本應用的「電池最佳化」；在 MIUI / HyperOS 上，請將省電策略調整為「無限制」。';

  @override
  String get trayReadings => '讀數';

  @override
  String get trayChart => '圖表';

  @override
  String get trayChartNone => '無';

  @override
  String get trayCompact => '精簡列';

  @override
  String get trayCompactTip =>
      '每部伺服器顯示一行，不顯示圖表。Linux 的面板選單透過 D-Bus 傳送標籤而非自訂版面配置，因此一律使用單行版面配置，但仍可將所選圖表顯示為圖片。';

  @override
  String get trayKeepRunning => '在系統匣中繼續執行';

  @override
  String get trayKeepRunningTip =>
      '關閉視窗後，App 會留在選單列或通知區域中，並繼續監控伺服器。關閉此選項後，關閉按鈕會結束 App。';

  @override
  String get desktopStartup => '啟動';

  @override
  String get launchAtLogin => '登入時啟動';

  @override
  String get startMinimized => '啟動時最小化到系統匣';

  @override
  String get bgRunNeedsNotification => '背景執行需要顯示常駐通知，但 App 尚未取得通知權限。點一下即可授權。';

  @override
  String get clearAllStatsContent => '確定要清空所有伺服器的連線統計資料嗎？此操作無法撤銷。';

  @override
  String get clearAllStatsTitle => '清空所有統計';

  @override
  String get clearAllSettings => '清除所有設定';

  @override
  String clearServerStatsContent(String serverName) {
    return '確定要清空伺服器 \"$serverName\" 的連線統計資料嗎？此操作無法撤銷。';
  }

  @override
  String clearServerStatsTitle(String serverName) {
    return '清空 $serverName 統計';
  }

  @override
  String get clearThisServerStats => '清空此伺服器統計';

  @override
  String get closeAfterSave => '儲存後關閉';

  @override
  String get collapseUITip => '是否預設折疊 UI 中存在的長列表';

  @override
  String get connectionDetails => '連線詳情';

  @override
  String get connectionStats => '連線統計';

  @override
  String get connectionStatsDesc => '檢視伺服器連線成功率和歷史記錄';

  @override
  String get containerTrySudoTip =>
      '例如，App中設定的使用者名稱是 aaa，而 Docker 安裝在 root 使用者下，此時需要啟用此選項。';

  @override
  String get containerSudoPasswordRequired => '訪問 Docker 需要 sudo 密碼。請輸入密碼。';

  @override
  String get containerSudoPasswordIncorrect => 'sudo 密碼錯誤或當前賬戶無權使用 sudo。請重試。';

  @override
  String get copyPath => '複製路徑';

  @override
  String get customCmd => '自訂指令';

  @override
  String get deleteServers => '大量刪除伺服器';

  @override
  String get deleteDirRecursive => '連同資料夾裡的所有內容一起刪除';

  @override
  String get dirEmpty => '請確保目錄為空';

  @override
  String get discoverSshServers => '發現 SSH 伺服器';

  @override
  String get discoveryFailed => '發現失敗';

  @override
  String get distro => '發行版';

  @override
  String get diskHealth => '磁碟健康';

  @override
  String dl2Local(String fileName) {
    return '下載 $fileName 到本地？';
  }

  @override
  String get dockerEmptyRunningItems =>
      '沒有正在執行的容器。\n這可能是因為：\n- Docker 安裝使用者與 App 內配置的使用者名稱不同\n- 環境變數 DOCKER_HOST 沒有被正確讀取。你可以通過在終端機內執行 `echo \$DOCKER_HOST` 來獲取。';

  @override
  String get dockerProjectOther => '其他';

  @override
  String get dockerPruneTip => '清理未使用的資料以釋放磁碟空間';

  @override
  String get editVirtKeys => '虛擬按鍵';

  @override
  String get editorHighlightTip => '程式碼高亮功能可能影響效能，可選擇性關閉。';

  @override
  String get envVars => '環境變數';

  @override
  String get extraArgs => '額外參數';

  @override
  String fileTooLarge(String file, String size, String sizeMax) {
    return '檔案“$file”大小為 $size，超過上限 $sizeMax。';
  }

  @override
  String changedElsewhereOverwrite(String name) {
    return '\'$name\' 在開啟後已在其他地方被修改。要覆寫嗎？';
  }

  @override
  String fileChangedOverwrite(String file) {
    return '\'$file\' 在開啟後已在伺服器上被修改。要覆寫嗎？';
  }

  @override
  String get fileDirGone => '此資料夾已不存在';

  @override
  String get fileDirGoneTip => '已被刪除或重新命名';

  @override
  String get fullScreen => '全螢幕';

  @override
  String get fullScreenAllServers => '全部伺服器';

  @override
  String get fullScreenOneServer => '單台伺服器';

  @override
  String fullScreenConnectedFmt(int connected, int total) {
    return '$connected / $total 已連線';
  }

  @override
  String get fullScreenExit => '結束全螢幕';

  @override
  String get fullScreenJitter => '防烙印';

  @override
  String get fullScreenTip => '當設備旋轉為橫向時，是否開啟全螢幕模式？此選項僅適用於伺服器分頁。';

  @override
  String get goto => '前往';

  @override
  String get homeTabs => '主頁標籤';

  @override
  String get homeTabsCustomizeDesc => '自訂主頁上顯示的標籤及其順序';

  @override
  String get image => '映像檔';

  @override
  String get macDmgImportDenied => 'macOS 不允許讀取此前安裝版本的資料';

  @override
  String get macDmgImported => '已匯入此前安裝版本的資料';

  @override
  String get macDmgImportFailed => '讀不到此前安裝版本的資料';

  @override
  String get macDmgTitle => 'DMG 版';

  @override
  String get showHiddenFiles => '顯示隱藏檔案';

  @override
  String get sshKeyAlgorithm => '演算法';

  @override
  String get sshKeyComment => '備註';

  @override
  String get sshKeyGenerate => '產生金鑰對';

  @override
  String get sshKeyGenerating => '產生中…';

  @override
  String sshKeyLockedFmt(String name) {
    return '私密金鑰 [$name] 未解鎖。';
  }

  @override
  String get sshKeyPassphraseTip => '選填。設定通行密碼後，私密金鑰將加密儲存，每次連線首次使用該金鑰時會要求輸入。';

  @override
  String get sshKeyPassphraseWrong => '通行密碼錯誤。';

  @override
  String get sshKeyPublicKey => '公開金鑰';

  @override
  String get sshKeyPublicKeyTip => '將此行附加到伺服器的 ~/.ssh/authorized_keys。';

  @override
  String get sshKeyRecommended => '推薦';

  @override
  String get rememberKeyPassphrase => '記住私鑰通行密碼';

  @override
  String get rememberKeyPassphraseTip =>
      '儲存加密私鑰的通行密碼，重新啟動應用程式後無需再次輸入。關閉後將刪除此裝置已儲存的通行密碼。';

  @override
  String sshKeyUnlockTip(String name) {
    return '請輸入私鑰 [$name] 的通行密碼。';
  }

  @override
  String get ungrouped => '未分組';

  @override
  String get containerReclaimable => '可回收';

  @override
  String get unused => '未使用';

  @override
  String get dangling => '懸空';

  @override
  String get pruneUnusedImages => '清理未使用映像檔';

  @override
  String get pruneDanglingImages => '清理懸空映像檔';

  @override
  String get pruneImages => '清理映像檔';

  @override
  String get unusedTaggedImages => '未使用標記';

  @override
  String get pruneDanglingImagesTip => '僅移除懸空映像。';

  @override
  String get pruneUnusedImagesTip => '同時移除未被任何容器使用的已標記映像檔。';

  @override
  String get includeUnusedVolumesTip => '同時移除未被任何容器使用的卷。';

  @override
  String get pruneCommandPreview => '命令預覽';

  @override
  String get pruneForceSshTip => '遠端執行始終啟用 -f，以略過無法互動的確認提示。';

  @override
  String get pruneVolumes => '清理卷';

  @override
  String get pruneUnusedData => '清理未使用資料';

  @override
  String get pull => '拉取';

  @override
  String get invalidHostFormat => '主機格式無效，僅支援 IPv4、IPv6 和網域字元。';

  @override
  String nameAlreadyExistsFmt(String name) {
    return '「$name」已存在';
  }

  @override
  String get noJumpServerAvailable => '沒有可用的跳板伺服器。';

  @override
  String get keepForeground => '請讓 App 保持在前景執行';

  @override
  String get keepStatusWhenErr => '保留上次的伺服器狀態';

  @override
  String get keepStatusWhenErrTip => '僅在執行腳本出錯時';

  @override
  String get keyAuth => '金鑰認證';

  @override
  String get lastFailure => '最後失敗';

  @override
  String get lastSuccess => '最後成功';

  @override
  String get letterCache => '一般鍵盤輸入';

  @override
  String get letterCacheTip => '開啟後，輸入內容會經過一般輸入法，這樣可避免部分系統在終端彈出安全鍵盤。';

  @override
  String get linuxShellTip => '終端用什麼 shell 啟動。留空恢復 /bin/sh。';

  @override
  String get linuxDnsTip => 'DNS 伺服器。留空則使用默認設定。';

  @override
  String get linuxMirrorTip => '所選發行版的軟體套件鏡像。留空則使用預設鏡像。';

  @override
  String linuxMirrorOf(String distro) {
    return '$distro 鏡像';
  }

  @override
  String madeWithLove(String myGithub) {
    return '由 $myGithub 用 ❤️ 製作';
  }

  @override
  String get maxRetryCount => '伺服器重連嘗試次數上限';

  @override
  String get mirror => '鏡像';

  @override
  String get needRestart => '需要重開 App';

  @override
  String get newContainer => '新建容器';

  @override
  String get noConnectionStatsData => '暫無連線統計資料';

  @override
  String get noPrivateKeyTip => '私鑰不存在，可能已被刪除/配置錯誤。';

  @override
  String get noPromptAgain => '不再提示';

  @override
  String get openLastPath => '打開上次的路徑';

  @override
  String get openLastPathTip => '將為每台伺服器紀錄其最後存取路徑';

  @override
  String get parseContainerStatsTip => 'Docker 解析消耗狀態較為緩慢';

  @override
  String get privateKey => '私鑰';

  @override
  String privateKeyNotFoundFmt(String keyId) {
    return '未找到私鑰 [$keyId]。';
  }

  @override
  String get bmcPowerOnAction => '開機';

  @override
  String get bmcShutdown => '關機';

  @override
  String get bmcForceOff => '強制斷電';

  @override
  String get restart => '重新啟動';

  @override
  String get bmcPowerCycle => '冷重新啟動';

  @override
  String bmcPowerConfirm(String server, String resetType) {
    return '要對 $server 執行「$resetType」嗎？';
  }

  @override
  String get bmcPowerDone => '電源狀態已改變';

  @override
  String get bmcPowerAccepted => '操作已接受，但電源狀態尚未改變。正常關機或重新啟動是否成功取決於作業系統。';

  @override
  String get bmcPowerUnsupported => '該服務不支持此類操作';

  @override
  String get bmcUnauthorized => 'BMC 拒絕了這個帳號';

  @override
  String get bmcAccountMissing => '此 BMC 未設定帳號';

  @override
  String get bmcPowerOn => '已開機';

  @override
  String get bmcPowerOff => '已關機';

  @override
  String get bmcCertRejected => '憑證遭拒，請在伺服器設定中確認';

  @override
  String get bmcNotAService => '該位址上沒有 Redfish 服務';

  @override
  String get bmcNoSystem => '該服務未報告任何系統';

  @override
  String get bmcSensorsTruncated => '只顯示了前面若干個感測器';

  @override
  String get bmcMultipleSystems => '僅顯示第一個系統';

  @override
  String get bmcTip =>
      'BMC 是主機板上的獨立管理裝置。即使主機已關機或作業系統無回應，它通常仍可存取。設定後，App 可讀取電源狀態與硬體感測器。此功能需要 Redfish，大多數 2016 年以後的企業級硬體都支援。';

  @override
  String get bmcCert => '憑證';

  @override
  String get bmcCertPinned => '已信任並固定';

  @override
  String get bmcCertUnreviewed => '尚未確認，點選查看憑證';

  @override
  String get bmcCertExpired => '已過期。';

  @override
  String get bmcAddrInvalid => 'BMC 位址必須是 URL，例如 https://10.0.0.9';

  @override
  String privateKeyFileUnreadable(String path, String reason) {
    return '無法讀取私鑰檔案 $path：$reason';
  }

  @override
  String get pushToken => '消息推送 Token';

  @override
  String get liveActivity => '即時動態';

  @override
  String get liveActivityTip => '在鎖定畫面和動態島上顯示終端機工作階段。無需解鎖即可查看伺服器名稱與連線狀態。';

  @override
  String get liveActivitySystemDisabled =>
      'iOS 未允許顯示。開關位於「設定 › ServerBox › 即時動態」和「設定 › 面容 ID 與密碼 › 即時動態」。';

  @override
  String get proxyCommandNeedsLinux =>
      'ProxyCommand 在本機的 Linux 環境中執行，請先安裝一個 Linux 系統。';

  @override
  String get pvePasswordRequired => '需要提供 PVE 密碼，請在伺服器設定中填寫。';

  @override
  String get pveOtpRequired => '此 PVE 伺服器已啟用雙因素認證，請輸入 OTP 驗證碼。';

  @override
  String get pveOtpCodeRequired => '請輸入 OTP 驗證碼。';

  @override
  String get pveOtpVerificationFailed => 'OTP 驗證失敗，請使用最新驗證碼重試。';

  @override
  String get pveOtpTitle => 'OTP 驗證';

  @override
  String get pveOtpLabel => 'OTP 驗證碼';

  @override
  String get pveInvalidResponseBody => 'PVE 登入返回了無效的回應內容。';

  @override
  String get pveInvalidResponseData => 'PVE 登錄響應中缺少有效的 data 字段。';

  @override
  String get pveMissingAuthTicket => 'PVE 登入成功，但未返回認證票據。';

  @override
  String get pveLoadingConnect => '正在連接...';

  @override
  String get pvePassword => 'PVE 密碼';

  @override
  String get pvePasswordHint => '使用 SSH 密鑰認證時也需要填寫';

  @override
  String get read => '讀取';

  @override
  String get recentConnections => '最近連線記錄';

  @override
  String get rememberPwdInMem => '在記憶體中記住密碼';

  @override
  String get rememberPwdInMemTip => 'Container管理、掛起等操作需要使用此密碼。';

  @override
  String get remotePath => '遠端路徑';

  @override
  String rootfsUpdateTip(
    String distro,
    String installed,
    String latest,
    String pm,
  ) {
    return '當前安裝的是 $distro $installed，可更新到 $latest。更新會重新下載並替換整個Container，因此 $pm 中的資料會丟失。';
  }

  @override
  String linuxSystemInUse(String name) {
    return '請先關閉 $name 上的終端，再刪除';
  }

  @override
  String get rootfsSubtitle => '本機上的 Linux 使用者空間';

  @override
  String rootfsInstallTip(String distro, String version, int size) {
    return '下載 $distro $version（約 $size MB）並解壓到本機。';
  }

  @override
  String get sameIdServerExist => '已存在 ID 相同的伺服器';

  @override
  String get second => '秒';

  @override
  String get serverFilesUnavailableTip =>
      '需通過 SSH 連線此伺服器，或安裝並啟用 Monitor 的檔案 API。';

  @override
  String get back => '返回';

  @override
  String get history => '歷史';

  @override
  String get homeDir => '主目錄';

  @override
  String selected(int count) {
    return '已選 $count 項';
  }

  @override
  String get sendTo => '傳送到…';

  @override
  String get serverFuncBtns => '伺服器功能按鈕';

  @override
  String get serverOrder => '伺服器順序';

  @override
  String get serverOverview => '伺服器總覽';

  @override
  String get serverOverviewTip => '在伺服器列表頂部顯示總覽，並在開啟的伺服器上方顯示伺服器切換列';

  @override
  String get serverTabEmpty => '還沒有伺服器';

  @override
  String get serverTabConnBadge => '伺服器標籤頁上顯示的連線數';

  @override
  String get serverTabConnBadgeTip => '已連線的伺服器數量，例如 2/4。';

  @override
  String get serverTabRequired => '服務器標籤不能被移除';

  @override
  String get shareCodeHint => '請將這組數字另行告知接收方；驗證碼不包含在 QR Code 中。';

  @override
  String get shareCodePrompt => '6 位驗證碼';

  @override
  String get shareCodeTitle => '一次性驗證碼';

  @override
  String get shareExpired => '此分享已過期，請讓分享方重新產生。';

  @override
  String get shareImportFile => '從分享檔案匯入';

  @override
  String get shareImportTitle => '匯入共享伺服器';

  @override
  String get shareIncludesKey => '分享內容包含私鑰。';

  @override
  String get shareOmittedBmc => 'BMC 憑證（僅包含位址，不包含帳號和密碼）。';

  @override
  String get shareOmittedJump => '跳板伺服器（它在本機儲存為另一台伺服器）。';

  @override
  String get shareOmittedKeyPath => '金鑰檔案（該路徑僅在本機有效）。';

  @override
  String get shareOmittedMissingKey => '私鑰（本機金鑰庫中沒有該金鑰）。';

  @override
  String get shareOmittedTip => '以下內容未包含，接收方需自行設定：';

  @override
  String get sharePassphraseTip => '此密碼用於加密檔案。接收方匯入伺服器時需要輸入，且無法找回。';

  @override
  String shareQrTip(int minutes) {
    return 'QR Code 中的連線資訊已加密，此分享將在 $minutes 分鐘後過期。';
  }

  @override
  String get shareScanQr => '掃描 QR Code';

  @override
  String shareServerExists(String name) {
    return '本機伺服器「$name」已使用此位址。仍要匯入嗎？';
  }

  @override
  String get shareTooBigForQr => '內容過大，無法產生 QR Code，請改用檔案分享。';

  @override
  String get shareTooNew => '此分享由較新版本的 ServerBox 建立，請更新 App 後再開啟。';

  @override
  String get shareUnreadable => '不是有效的 ServerBox 分享。';

  @override
  String get shareVia => '分享方式';

  @override
  String get sftpDlPrepare => '準備連線至伺服器...';

  @override
  String get sftpEditorTip =>
      '留空則使用 App 內置的檔案編輯器。也可以指定編輯器，例如 `vim`（建議根據 `EDITOR` 環境變量自動設定）。';

  @override
  String get sftpRmrDirSummary => '在 SFTP 中使用 `rm -r` 來刪除檔案夾';

  @override
  String get sftpSSHConnected => 'SFTP 已連線';

  @override
  String get sftpShowFoldersFirst => '資料夾顯示在前';

  @override
  String get sftpUnavailableUseScp =>
      '如果這台裝置沒有 SFTP 子系統（不少嵌入式裝置如此），請在伺服器設定裡把檔案傳輸改為 SCP。';

  @override
  String get sshFileTransportTip =>
      '一般裝置用 SFTP。老舊或嵌入式裝置的 SSH 服務沒有 SFTP 子系統，請選 SCP：它只需要 scp 指令，以及帶有 find、stat、mv、chmod 等常用檔案指令的 shell 環境。';

  @override
  String get specifyDev => '指定裝置';

  @override
  String get specifyDevTip => '網路流量預設統計所有裝置，可以在這裡指定特定裝置';

  @override
  String get tempIsCelsiusTip =>
      '開啟後，溫度值會按攝氏度讀取，而不是按千分之一攝氏度讀取。僅當溫度顯示異常時再開啟（例如顯示 0.1°C，而實際應為 58°C）。';

  @override
  String get diskCountsNetwork => '網路檔案系統計入總量';

  @override
  String get diskCountsNetworkTip =>
      'NFS、SMB 等網路掛載始終會列在明細中。它們的容量屬於另一臺機器，預設不計入磁碟總量。此設定僅在透過 SSH 採集狀態時生效；透過 Monitor 採集時，則由 Monitor 自身的設定決定。';

  @override
  String get diskCountsNetworkAgentTip =>
      'NFS、SMB 等網路掛載始終會顯示在明細中。它們的容量屬於另一臺機器，預設不計入磁碟總量。Monitor 記錄歷史資料和判斷磁碟告警時使用的也是此總量。';

  @override
  String spentTime(String time) {
    return '耗時：$time';
  }

  @override
  String get sshConfigFound => '在系統中發現了 SSH 設定。';

  @override
  String get sshConfigImport => '匯入SSH設定';

  @override
  String get sshConfigImportPermission => '是否允許讀取 ~/.ssh/config 並自動導入其中的伺服器設定？';

  @override
  String get sshConfigImportTip => '在建立第一個伺服器時提示讀取 ~/.ssh/config';

  @override
  String sshHostKeyChangedDesc(String serverName) {
    return '伺服器 $serverName 的 SSH 主機密鑰已更改。只有確認信任該伺服器後，才可繼續連線。';
  }

  @override
  String get sshHostKeyType => 'SSH 主機金鑰類型';

  @override
  String get sshKnownHostKeys => '已信任的主機';

  @override
  String get sshKnownHostKeysTip => '本 app 已接受的主機金鑰';

  @override
  String sshHostKeyNewDesc(String serverName) {
    return '收到了來自 $serverName 的新 SSH 主機密鑰。請先核對指紋，再決定是否信任。';
  }

  @override
  String sshHostKeyStoredFingerprint(String fingerprint) {
    return '已儲存的指紋：$fingerprint';
  }

  @override
  String get sshVerificationCode => '驗證碼';

  @override
  String get sshConfigManualSelect => '是否要手動選擇 SSH 設定檔案？';

  @override
  String get sshConfigPermissionDenied => '由於 macOS 權限限制，無法存取 SSH 設定檔案。';

  @override
  String get sshTermHelp =>
      '在終端機可捲動時，橫向拖動可以選中文字。點擊鍵盤按鈕可以開啟/關閉鍵盤。檔案圖示會打開目前路徑 SFTP。剪貼簿按鈕會在有選中文字時複製內容，在未選中並且剪貼簿有內容時貼上內容到終端機。程式碼圖示會貼上程式碼片段到終端機並執行。';

  @override
  String get sshVirtualKeyAutoOff => '虛擬按鍵自動切換';

  @override
  String get supportFmtArgs => '支援以下格式化參數：';

  @override
  String get suspendTip => 'suspend 功能需要 root 權限和 systemd。';

  @override
  String switchTo(String val) {
    return '切換到 $val';
  }

  @override
  String get syncedData => '同步內容';

  @override
  String get syncSecrets => 'sudo 密碼與 API 金鑰';

  @override
  String get keyPassphrases => '私鑰通行密碼';

  @override
  String get syncFiles => '字型、圖片與 Skills';

  @override
  String get syncRemoteTooNew => '同步資料來自較新版本的 ServerBox，請更新應用程式以繼續同步。';

  @override
  String get syncPasswordMismatch => '同步資料使用了其他備份密碼加密，請輸入與其他裝置一致的備份密碼。';

  @override
  String get syncUnreachable => '無法連線至同步服務，請檢查網路後重試。';

  @override
  String get termFontSizeTip => '此設定將影響終端機大小（寬度和高度）。您可以在終端機頁面縮放，來調整目前會話的字型大小。';

  @override
  String get textScalerTip => '1.0 => 100%（原大小），僅作用於伺服器頁面部分字型，不建議修改。';

  @override
  String get times => '次';

  @override
  String get trySudo => '嘗試使用 sudo';

  @override
  String get sudoPromptNotFound => '目前沒有 sudo 密碼提示。';

  @override
  String get updateServerStatusInterval => '伺服器狀態更新間隔';

  @override
  String get useNoPwd => '不使用密碼';

  @override
  String get usePodmanByDefault => '預設使用 Podman';

  @override
  String get priority => '優先順序';

  @override
  String get used => '已使用';

  @override
  String get viewDetails => '檢視詳情';

  @override
  String get virtKeyHelpIME => '打開/關閉鍵盤';

  @override
  String get virtKeyHelpSFTP => '在 SFTP 中打開目前路徑。';

  @override
  String get virtKeyHelpSnippet => '選擇一個程式碼片段並在目前終端機執行。';

  @override
  String get virtKeyHelpTmux => '在 tmux 的 session 和 window 之間切換。';

  @override
  String get virtKeyIntroActions => '快捷操作';

  @override
  String get virtKeyIntroActionsTip => '這些鍵不輸入字元，而是開啟對應功能。長按可檢視說明。';

  @override
  String get virtKeyIntroCustomizeTip =>
      '在終端機設定裡可以調整順序、開啟更多鍵（檔案、sudo、F1–F12 等），或隱藏用不到的鍵。';

  @override
  String get virtKeyIntroModifiers => '修飾鍵';

  @override
  String get virtKeyIntroModifiersTip => '點一下開啟，再按鍵盤上的字母。開啟狀態只作用於下一個鍵。';

  @override
  String get virtKeyIntroNav => '游標移動';

  @override
  String get virtKeyIntroNavTip => '這些鍵移動游標。長按方向鍵可連續觸發。';

  @override
  String get virtKeyIntroSelect => '終端機有內容可捲動時，橫向拖曳即可選取文字。';

  @override
  String get virtKeyRows => '同時顯示的列數';

  @override
  String get virtKeyRowsTip => '其餘的放在單獨一頁，橫向滑動切換。';

  @override
  String get waitConnection => '請等待連線建立';

  @override
  String get wakeLock => '保持喚醒';

  @override
  String get watchNotPaired => '沒有已配對的 Apple Watch';

  @override
  String get webdavSettingEmpty => 'WebDav 設定項爲空';

  @override
  String get whenOpenApp => '當打開 App 時';

  @override
  String get wolTip => '設定 WOL 後，每次連線伺服器時將自動發送喚醒請求';

  @override
  String get write => '寫入';

  @override
  String get writeScriptFailTip => '寫入腳本失敗，可能是沒有權限/目錄不存在等。';

  @override
  String get sshPasswordChangeRequiredTip => '密碼已過期。請開啟終端機修改密碼，然後更新儲存的密碼。';

  @override
  String get writeScriptTip =>
      '僅適用於透過 SSH 連線的伺服器：連線後，將會在 `~/.config/server_box` \n | `/tmp/server_box` 中寫入一個腳本來監測系統狀態。你可以審查腳本內容。';

  @override
  String get menuGitHubRepository => 'GitHub 儲存庫';

  @override
  String get podmanDockerEmulationDetected =>
      '檢測到 Podman Docker 仿真。請在設定中切換到 Podman。';

  @override
  String get betaTip => '此功能仍在 Beta 測試階段，不保證可正常運作。';

  @override
  String get portForward_startPrompt => '新增一條連接埠轉發規則以開始';

  @override
  String get portForward_localHost => '本機主機';

  @override
  String get portForward_localPort => '本機連接埠';

  @override
  String get portForward_remoteHost => '遠端主機';

  @override
  String get portForward_remotePort => '遠端連接埠';

  @override
  String portForward_deleteConfirmFmt(String name) {
    return '刪除 $name？';
  }

  @override
  String get sponsor => '贊助';

  @override
  String get sortByJoinTime => '依加入時間';

  @override
  String get tmuxAutoAttach => 'tmux 自動附加';

  @override
  String get tmuxAuto => '自動使用 tmux';

  @override
  String get tmuxAutoTip => '透過 SSH 連線時自動啟動或附加 tmux';

  @override
  String get tmuxSessionSelector => '工作階段選擇器';

  @override
  String get tmuxSessionSelectorTip => '連線時顯示工作階段選擇器';

  @override
  String get tmuxDefaultSessionName => '預設工作階段名稱';

  @override
  String get tmuxSessionName => '工作階段名稱';

  @override
  String get tmuxNewSession => '新增工作階段';

  @override
  String get tmuxNewWindow => '新增視窗';

  @override
  String get tmuxNoWindowsFound => '找不到視窗';

  @override
  String tmuxWindowCount(int count) {
    return '$count 個視窗';
  }

  @override
  String get tmuxAttached => '已附加';

  @override
  String get tmuxSkip => '略過';

  @override
  String get tmuxNotAvailable => 'tmux 無法使用';

  @override
  String containerSegmentsMismatch(int count) {
    return '容器回應分段數量異常：$count';
  }

  @override
  String get containerOperationInProgress => '另一個容器操作正在進行中';

  @override
  String processCount(int count) {
    return '$count 個處理程序';
  }

  @override
  String get processParseUnsupportedOutput => '不支援此處理程序清單格式。';

  @override
  String get processParseInvalidRows => '部分處理程序項目無法讀取。';

  @override
  String get processParseInvalidWindowsJson => '無法讀取 Windows 處理程序回應。';

  @override
  String get processParseInvalidWindowsRows => '部分 Windows 處理程序項目無法讀取。';

  @override
  String get processKillTargetChanged => '該處理程序已變更或結束，請重新整理後再試。';

  @override
  String get processSearchHint => '名稱、使用者或 PID';

  @override
  String processShowKernelThreads(int count) {
    return '顯示 $count 個核心執行緒';
  }

  @override
  String get processForceKill => '強制終止';

  @override
  String get processStarted => '啟動時間';

  @override
  String get processThreads => '執行緒';

  @override
  String get watchServers => '手錶上的伺服器';

  @override
  String get watchServersTip => '手錶獨立從 Monitor 取得資料，所以只能選擇已設定 Monitor 的伺服器。';

  @override
  String get watchNoMonitorServer => '沒有伺服器設定了 Monitor';

  @override
  String get legacyStatusGoneTitle => '狀態連結已失效';

  @override
  String get legacyStatusGoneBody =>
      '手錶 App 與桌面小工具先前讀取的是手動填寫的 `/status` 位址。該端點已移除：它只能以文字回傳目前數值，這也是它們始終無法顯示曲線的原因。\n\n現在它們讀取 Monitor 的驗證 API，可以繪製曲線，並自動與 App 保持同步。在 App 內設定一次伺服器，所有手錶與小工具都會自動取得。';

  @override
  String get services => '服務';

  @override
  String get status => '狀態';

  @override
  String get enable => '啟用';

  @override
  String get disable => '停用';

  @override
  String get starting => '啟動中';

  @override
  String get stopping => '停止中';

  @override
  String get serviceManagerUnsupported => '不支援的服務管理器';

  @override
  String get serviceManagerUnsupportedTip =>
      '此伺服器使用的服務管理器尚未受 ServerBox 支援。目前支援 systemd、procd 和 OpenRC。';

  @override
  String serviceManagerFmt(String manager) {
    return '由 $manager 管理';
  }

  @override
  String get serviceListFailed => '無法列出服務';

  @override
  String get serviceDetailsUnavailable => '部分服務詳細資料無法使用';

  @override
  String get serviceDetailsUnavailableTip => '服務列表仍可使用，但服務管理器未傳回完整的狀態或開機啟動資訊。';

  @override
  String get systemdUserScopeMissing => '未列出使用者 unit';

  @override
  String get systemdUserScopeMissingTip => '該帳號在伺服器上沒有使用者工作階段匯流排，因此只顯示系統 unit。';

  @override
  String get serviceSearchHint => 'Unit 名稱';

  @override
  String get serviceNeedsAttention => '需要注意';

  @override
  String serviceOtherUnits(int count) {
    return '其他 $count 個 unit';
  }

  @override
  String get serviceUnit => '單元';

  @override
  String get serviceUnitType => '類型';

  @override
  String get serviceScope => '範圍';

  @override
  String get serviceStartup => '啟動方式';

  @override
  String serviceUpFor(String duration) {
    return '已運行 $duration';
  }

  @override
  String serviceDownFor(String duration) {
    return '已停止 $duration';
  }

  @override
  String serviceNextIn(String duration) {
    return '下次運行：$duration 後';
  }

  @override
  String serviceStoppedAgo(String duration) {
    return '已於 $duration 前停止';
  }

  @override
  String serviceExitStatus(int code) {
    return '結束狀態 $code';
  }

  @override
  String get serviceFullJournal => '完整 journal';

  @override
  String get serviceUnitFile => 'Unit 檔案';

  @override
  String serviceJournalRecent(int count) {
    return '最近 $count 行';
  }

  @override
  String get serviceJournalUnreadable => '此帳號無法讀取 journal';

  @override
  String get serverUnreachable => '無法在此伺服器上執行命令';

  @override
  String get containerNoRuntime => '此處沒有容器執行環境';

  @override
  String get containerNoRuntimeTip =>
      '這台機器上 `docker` 和 `podman` 都沒有回應。如果它裝在另一個帳號下，請在設定中開啟「嘗試使用 sudo」。';

  @override
  String get containerUnreadable => '容器執行環境回傳了無法解析的內容';

  @override
  String get power => '電源';

  @override
  String get fan => '風扇';

  @override
  String get clockSpeed => '頻率';

  @override
  String get vendor => '廠商';

  @override
  String get continueInTerminal => '在終端機中繼續';

  @override
  String get askAiRiskUnknown => '未判定';

  @override
  String get agentLocalExec => '在本機執行命令';

  @override
  String get agentLocalExecTip => '允許 Agent 在目前裝置上執行本機指令，並受權限模式控制';

  @override
  String get agentLocalExecRootfsTip =>
      '讓 Agent 在本機執行，但只能操作 ServerBox 安裝的 Linux 容器。';

  @override
  String get agentRedact => '傳送前遮蔽機密';

  @override
  String macDmgImportedPartly(String path) {
    return '已匯入先前安裝版本的資料。下載的檔案仍保留在 $path。';
  }

  @override
  String get bmcAccount => '帳戶';

  @override
  String get bmcAccountUnset => '未選擇，點選以選擇或新增';

  @override
  String bmcAccountShared(int count) {
    return '$count 台伺服器在用';
  }

  @override
  String get bmcAccounts => 'BMC 帳戶';

  @override
  String get bmcAccountSharedTip => '在這裡修改會改變所有這些伺服器使用的帳戶。';

  @override
  String bmcAccountInUse(int count) {
    return '正被 $count 台伺服器使用。刪除後這些伺服器將保留 BMC 位址，但需重新綁定帳戶。';
  }

  @override
  String get bmcStaleWrite => 'BMC 上的內容在寫入期間被改動過，請重試。';

  @override
  String get bmcWriteInProgress => '另一個 BMC 寫入操作正在進行中。';

  @override
  String get privacyBlur => '背景隱私保護';

  @override
  String get privacyBlurTip => '在多工介面隱藏應用內容';

  @override
  String get floatReturnToTab => '放回分頁';

  @override
  String get termInFloatWindow => '此終端正在懸浮視窗中';

  @override
  String get globeEnabledTip =>
      '根據伺服器位址的地理位置，在地球儀上顯示伺服器。關閉後，伺服器頁面會隱藏該按鈕，並停止所有地理位置查詢。';

  @override
  String get geoShardsConsentAttribution =>
      'IP 地理位置資料由 [DB-IP](https://db-ip.com) 提供，採用 CC BY 4.0 授權。';

  @override
  String get geoMissPrivate => '非公網位址';

  @override
  String get geoMissNoData => '無可用位置資料';

  @override
  String get globeGuide => '點這裡，在地球儀上檢視伺服器及其位址對應的位置。';

  @override
  String get publicIp => '公網 IP';

  @override
  String get geoData => '城市級資料';

  @override
  String get geoDataTip => '下載後，所有地理位置查詢都使用儲存在本機的資料，不會向下載服務傳送伺服器位址或查詢活動。';

  @override
  String get geoDataMissing => '未下載';

  @override
  String get geoDataUnreachable => '無法取得資料。';

  @override
  String get geoDataRemoveFailed => '無法刪除資料。';

  @override
  String geoDataCurrent(String month) {
    return '已經是 $month 的資料。';
  }

  @override
  String geoDataConsent(String download, String disk) {
    return '**下載大小：$download · 本機空間：$disk。** 完整資料集儲存在本機，後續所有地理位置查詢都在本機完成，不會向下載服務傳送伺服器位址或查詢活動。\n\n資料每月更新。新版本會取代已安裝的資料，不保留額外副本；你可以隨時刪除。';
  }

  @override
  String get benchmark => '效能測試';

  @override
  String get benchmarkNoRuns => '尚無效能測試記錄。';

  @override
  String get benchmarkRunning => '正在進行效能測試';

  @override
  String get benchmarkStartFailed => '無法啟動效能測試';

  @override
  String get benchmarkCancelConfirm => '要停止這次測試嗎？目前已測得的結果將會遺失。';

  @override
  String get benchmarkDeleteConfirm => '要刪除這筆測試結果嗎？';

  @override
  String get benchmarkNothingSelected => '僅收集系統資訊 · 數秒完成';

  @override
  String get benchmarkDiskTip => 'fio · 4K/64K/512K/1M · 2 GB 暫存檔';

  @override
  String get benchmarkNetworkTip => 'iperf3 · 公共節點雙向測速';

  @override
  String get benchmarkReducedNetwork => '減少測試節點';

  @override
  String benchmarkReducedNetworkTip(String full, String reduced) {
    return '3 節點而非 7 節點 · $full → $reduced';
  }

  @override
  String get benchmarkCpuTip => 'Geekbench 專有程式';

  @override
  String get benchmarkIpInfoTip => 'ip-api.com';

  @override
  String get benchmarkIpInfo => '查詢 IP 所有者';

  @override
  String get benchmarkPreferBin => '下載 fio 與 iperf3';

  @override
  String get benchmarkPreferBinTip => '從 GitHub 下載，跳過系統套件';

  @override
  String get benchmarkWorkDir => '工作目錄';

  @override
  String get benchmarkWorkDirTip => '留空預設使用登入帳號的家目錄';

  @override
  String get benchmarkAdvanced => '進階選項';

  @override
  String get benchmarkCompare => '比較';

  @override
  String get benchmarkRerun => '重測';

  @override
  String get benchmarkThroughput => '吞吐';

  @override
  String get benchmarkBlockSize => '區塊';

  @override
  String get benchmarkPeakDisk => '磁碟峰值';

  @override
  String get benchmarkBestDown => '網路下載';

  @override
  String get benchmarkPublicBadge => '結果公開至 geekbench.com';

  @override
  String get benchmarkPlainHttpBadge => '明文 HTTP';

  @override
  String get benchmarkPublic => '已公開';

  @override
  String get benchmarkCopySummary => 'Markdown 摘要';

  @override
  String get benchmarkCopyJson => '原始 JSON';

  @override
  String get benchmarkFilterIssues => '異常';

  @override
  String get benchmarkPickCompare => '選擇比較記錄';

  @override
  String get benchmarkNoComparable => '需要至少兩筆已完成的測試記錄才能比較。';

  @override
  String benchmarkEstimatedTime(int minutes) {
    return '約 $minutes 分鐘';
  }

  @override
  String benchmarkEstimatedTraffic(String size) {
    return '約 $size 流量';
  }

  @override
  String get benchmarkPhaseSystem => '正在讀取系統資訊';

  @override
  String get benchmarkPhaseDisk => '正在測試磁碟';

  @override
  String get benchmarkPhaseNetwork => '正在測試網路';

  @override
  String get benchmarkPhaseCpu => '正在測試 CPU';

  @override
  String get benchmarkPhaseDone => '正在完成';

  @override
  String get benchmarkResultUnreadable => '無法將此結果解析為 JSON，原始文字如下。';

  @override
  String get benchmarkViewOnGeekbench => '在 Geekbench 上檢視';

  @override
  String get benchmarkSingleCore => '單核心';

  @override
  String get benchmarkMultiCore => '多核心';

  @override
  String get benchmarkIops => 'IOPS';

  @override
  String get benchmarkSend => '上傳';

  @override
  String get benchmarkRecv => '下載';

  @override
  String get benchmarkLatency => '延遲';

  @override
  String get benchmarkVirt => '虛擬化';

  @override
  String get benchmarkRawLog => '執行記錄';

  @override
  String benchmarkUpstream(String version) {
    return '由 Yet Another Bench Script ($version) 提供';
  }

  @override
  String get benchmarkPhaseStarting => '正在啟動';

  @override
  String get benchmarkNoOutputYet =>
      '暫時沒有輸出。YABS 在輸出第一行前會先檢查能否連線至 google.com 和 icanhazip.com；如果網路封鎖其中任一網站，可能需要等待數分鐘。';

  @override
  String get tagsEmptyTip => '尚無標籤，可在此新增或在編輯伺服器時新增。';

  @override
  String get benchmarkNoServers => '請先新增伺服器，再執行效能測試。';

  @override
  String get schemaTooNewTitle => '這些資料比目前 App 新';

  @override
  String schemaTooNewBody(int stored, int supported) {
    return '這些資料由較新版本的 ServerBox 寫入（儲存版本 v$stored）。目前版本最高支援 v$supported，資料未被更動。';
  }

  @override
  String get schemaTooNewReinstall => '請重新安裝較新版本，即可再次開啟所有資料。';

  @override
  String get schemaTooNewPwdRepeat => '再次輸入密碼';

  @override
  String get schemaTooNewPwdMismatch => '兩次輸入的密碼不一致';

  @override
  String get schemaTooNewWipe => '刪除所有資料';

  @override
  String get schemaTooNewWipeConfirm =>
      '本裝置上的所有伺服器、金鑰、程式碼片段與設定都將被刪除，且無法復原。先前匯出的備份將成為僅存的副本。';

  @override
  String get schemaTooNewWipeDone => '資料已刪除。請重新開啟 App，從頭開始。';

  @override
  String get schemaTooNewWipeFailed =>
      '部分資料未能刪除，目前版本仍然無法開啟剩下的內容。請重新安裝更新的版本來讀取它。';

  @override
  String get systemUsers => '使用者';

  @override
  String get userManagerLinuxOnly => '系統使用者管理目前僅支援 Linux 伺服器。';

  @override
  String get userRegularAccount => '一般使用者';

  @override
  String get userCurrentAccount => '目前帳戶';

  @override
  String get userSystemAccount => '系統帳戶';

  @override
  String get userUid => 'UID';

  @override
  String get userLoginStatus => '登入狀態';

  @override
  String get userLoginEnabled => '已允許登入';

  @override
  String get userDetailAccount => '帳號';

  @override
  String get userDetailSecurity => '安全性';

  @override
  String get userSshKeys => 'SSH 金鑰';

  @override
  String get userExpires => '到期日';

  @override
  String get userNever => '永不';

  @override
  String get userPasswordSet => '已設定';

  @override
  String get userPasswordLocked => '已鎖定';

  @override
  String get userPasswordNone => '無';

  @override
  String get userSuperuser => '超級使用者';

  @override
  String get userOpenShell => '開啟 shell';

  @override
  String get userRootChangesWarning => '對 root 的修改會立即套用到所有工作階段。';

  @override
  String get userComment => '備註';

  @override
  String get userPrimaryGroup => '主要群組';

  @override
  String get userSupplementaryGroups => '附加群組';

  @override
  String get userLoginShell => '登入 Shell';

  @override
  String get userCreateHome => '建立家目錄';

  @override
  String get userMoveHome => '路徑變更時移動現有家目錄';

  @override
  String get userRemoveHome => '刪除家目錄';

  @override
  String get userPasswordCreateTip => '密碼留空將建立一個無法使用密碼登入的帳戶。';

  @override
  String get userPasswordEditTip => '密碼留空將保留現有密碼。';

  @override
  String funcUnavailableFmt(String func) {
    return '此伺服器的連線方式不提供$func。';
  }

  @override
  String get rangeLive => '即時';

  @override
  String get diskIo => '磁碟讀寫';

  @override
  String get peak => '峰值';

  @override
  String get hardware => '硬體';

  @override
  String get cores => '核心';

  @override
  String get historyNoStored => '只有 Monitor 會保存歷史資料。目前連線只保留本 App 連線後採集到的資料。';

  @override
  String get noHistoryYet => '還沒有取樣';

  @override
  String get noData => '無資料';

  @override
  String get from => '起';

  @override
  String get to => '迄';

  @override
  String get beyondRetention => '超出此 Monitor 已保存的資料範圍';

  @override
  String agentRetentionFmt(String kept) {
    return 'Monitor 的資料保留時間：$kept';
  }

  @override
  String get agentServerTools => '伺服器工具';

  @override
  String get agentServerToolsTip =>
      '在伺服器上執行命令、讀寫檔案、通過 SSH 連線其他主機，也可以使用 ServerBox 自身的功能。';

  @override
  String get agentTerminalTools => '終端';

  @override
  String get agentTerminalToolsTip => '在終端會話中讀取屏幕內容，並在對應伺服器上執行命令。';

  @override
  String get agentToolTerminalScreen => '讀取螢幕';

  @override
  String get agentProviders => '提供者';

  @override
  String get agentProvidersTip => 'API Key、模型，以及新對話使用的模型';

  @override
  String get agentToolsTip => 'Agent 可以使用的工具，以及 MCP 伺服器';

  @override
  String get agentSnippetToolsTip => '列出、新增、修改和刪除 snippet。';

  @override
  String get agentVirtToolsTip => '讀取虛擬化分頁已載入的虛擬機和容器。';

  @override
  String get agentBenchmarkToolsTip => '讀取效能測試結果；經你核准後執行或停止測試。';

  @override
  String get agentRemoteDesktopToolsTip => '列出遠端桌面設定；經你核准後連線或中斷。';

  @override
  String get agentSkills => '技能';

  @override
  String get agentSkillsTip => '特定任務的操作說明，可從 GitHub 或連結安裝';

  @override
  String get agentPermissions => '權限';

  @override
  String get agentEmptyHint => '詢問你的伺服器，或讓 Agent 在伺服器上執行操作。';

  @override
  String get agentTerminalEmptyHint => '詢問此伺服器。Agent 可以讀取此終端機，並在這裡執行命令。';

  @override
  String oldestSampleFmt(String time) {
    return '最早的取樣在 $time';
  }

  @override
  String get rangeEndsBeforeItStarts => '區間的結束必須晚於開始。';

  @override
  String get samples => '取樣';

  @override
  String get unavailable => '無法取得';

  @override
  String get metricUnavailableTip => '頁面其餘部分不受影響。到主機上檢查這項讀數所用的命令。';

  @override
  String get waitingFirstSample => '等待第一次取樣';

  @override
  String atTimeFmt(String time) {
    return '$time 時';
  }

  @override
  String get stored => '已儲存';

  @override
  String lastSampleFmt(String ago) {
    return '最近一次採樣：$ago';
  }

  @override
  String staleSinceFmt(String ago, String time) {
    return '以下全部是 $time 的資料，$ago。';
  }

  @override
  String noDataBeforeFmt(String time) {
    return '$time 之前沒有資料';
  }

  @override
  String loadingRangeFmt(String range) {
    return '正在載入 $range…';
  }

  @override
  String noStoredHistoryFor(String metric) {
    return '沒有 $metric 的儲存歷史';
  }

  @override
  String devicesFmt(int count) {
    return '$count 個裝置';
  }

  @override
  String devicesBusiestFmt(int count, String name) {
    return '$count 個裝置 · 最忙 $name';
  }

  @override
  String devicesPlottedFmt(int plotted, int total) {
    return '$total 個裝置中的 $plotted 個';
  }

  @override
  String sensorsHottestFmt(int count, String name) {
    return '$count 個感測器 · 最熱 $name';
  }

  @override
  String get oneDeviceAtLeast => '圖表至少保留一個裝置。';

  @override
  String showAllFmt(int count) {
    return '顯示全部 $count 個';
  }

  @override
  String shownOfFmt(int shown, int total, String what) {
    return '$total 個$what中的 $shown 個';
  }

  @override
  String countOfFmt(int count, String what) {
    return '$count 個$what';
  }

  @override
  String get filesystems => '檔案系統';

  @override
  String get blockDevices => '區塊裝置';

  @override
  String get notMounted => '未掛載';

  @override
  String get unitDevices => '裝置';

  @override
  String get unitBatteries => '電池';

  @override
  String get unitCommands => '命令';

  @override
  String get hottest => '最熱';

  @override
  String get oldest => '最久';

  @override
  String get notApplicable => '不適用';

  @override
  String get attributes => '屬性';

  @override
  String get powerOnHours => '通電時間';

  @override
  String get powerCycles => '通電次數';

  @override
  String get lifeLeft => '剩餘壽命';

  @override
  String get lifetimeWrite => '累計寫入';

  @override
  String get lifetimeRead => '累計讀取';

  @override
  String get averageErase => '平均抹除次數';

  @override
  String get unsafeShutdowns => '異常斷電次數';

  @override
  String get diskAllPassed => '全部 PASSED';

  @override
  String diskWarningFmt(int count) {
    return '$count 個警告';
  }

  @override
  String diskWrongOfFmt(int total, int wrong) {
    return '$total 個裝置中的 $wrong 個';
  }

  @override
  String get diskSmartSortedTip => '最差的排在最前';

  @override
  String readAgoFmt(String ago) {
    return '$ago讀取';
  }

  @override
  String processesFmt(int count) {
    return '$count 個處理程序';
  }

  @override
  String diskFailingFmt(int count) {
    return '$count 個異常';
  }

  @override
  String get diskSmartOpenTip => '點按查看該磁碟的屬性';

  @override
  String get cycle => '循環次數';

  @override
  String get window => '視窗';

  @override
  String ofFmt(String total) {
    return '共 $total';
  }

  @override
  String get serverDetailCards => '詳情頁卡片';

  @override
  String get connection => '連線方式';

  @override
  String get transportNoneOn => '請至少啟用一種連線方式。';

  @override
  String get thisDevice => '本機';

  @override
  String get localServerTip => '直接在本機執行狀態腳本讀取本機資訊，不使用 SSH 和 Monitor，兩者的設定會保留。';

  @override
  String get localServerUnsupported =>
      '目前平台無法將本機作為伺服器讀取。Linux、Windows 和 macOS DMG 版本支援。';

  @override
  String get transportSectionOff => '已關閉。下面的欄位會保留，供你再次開啟時使用。';

  @override
  String get monitorAgent => 'Monitor';

  @override
  String get plainHttpEditTip =>
      '憑證和指標會以明文穿過網路。請限制在區域網路或 Tailscale 位址內，或者把 Monitor 放到 TLS 後面。';

  @override
  String get behaviour => '行為';

  @override
  String get optional => '選用';

  @override
  String get sshAdvanced => 'SSH 進階';

  @override
  String get sshAdvancedTip => '檔案傳輸、Mosh、遠端路徑、系統類型';

  @override
  String get sshLegacyAlgorithms => '舊版演算法相容模式';

  @override
  String get appearanceAndPlace => '外觀與位置';

  @override
  String get appearanceAndPlaceTip => 'Logo、座標';

  @override
  String get statusCollection => '狀態收集';

  @override
  String get statusCollectionTip => '執行哪些命令、自訂命令、讀取哪個裝置';

  @override
  String get tagNewHint => '新標籤';

  @override
  String tagCreateFmt(String tag) {
    return '新增 #$tag';
  }

  @override
  String get scheduledTasks => '排程工作';

  @override
  String get scheduledTaskLinuxOnly => '排程工作管理目前僅支援 Linux 伺服器。';

  @override
  String get scheduledTaskUnavailable => '此伺服器上沒有可用的 crontab。';

  @override
  String get scheduledTaskPreserveTip => '儲存時會保留此 crontab 中的註解、環境變數及無法識別的行。';

  @override
  String get scheduledTaskSchedule => '執行週期';

  @override
  String get scheduledTaskAdd => '新增工作';

  @override
  String get scheduledTaskNextRun => '下次執行';

  @override
  String scheduledTaskNextInFmt(String time) {
    return '$time 後';
  }

  @override
  String get scheduledTaskEnabled => '已啟用';

  @override
  String get scheduledTaskCommentedOut => '已註解';

  @override
  String scheduledTaskSummaryFmt(int enabled, int total) {
    return '$total 個工作 · 已啟用 $enabled 個';
  }

  @override
  String get scheduledTaskFilterHint => '篩選工作';

  @override
  String get scheduledTaskPreserved => '保留的行';

  @override
  String get scheduledTaskRaw => '原始 crontab';

  @override
  String get scheduledTaskEnableNow => '立即啟用';

  @override
  String get scheduledTaskEnableNowTip => '關閉後，這一行會以註解寫入。';

  @override
  String scheduledTaskEmptyFmt(String user) {
    return '$user 沒有排程工作。在此新增的內容會寫入該帳號的 crontab。';
  }

  @override
  String get scheduledTaskFieldMinute => '分鐘';

  @override
  String get scheduledTaskFieldHour => '小時';

  @override
  String get scheduledTaskFieldDayOfMonth => '每月的日期';

  @override
  String get scheduledTaskFieldMonth => '月份';

  @override
  String get scheduledTaskFieldDayOfWeek => '星期';

  @override
  String get cronErrScheduleEmpty => '請設定執行週期。';

  @override
  String get cronErrCommandEmpty => '請輸入指令。';

  @override
  String get cronErrLineBreak => 'crontab 的一行不能包含換行字元。';

  @override
  String get cronErrMacro => 'macro 必須是單一字詞，例如 @reboot。';

  @override
  String get cronErrFieldCount => 'cron 排程必須包含五個欄位，或使用 @reboot 之類的 macro。';

  @override
  String get cronAtBoot => '開機時';

  @override
  String get cronEveryMin => '每分鐘';

  @override
  String cronEveryMinsFmt(int minutes) {
    return '每 $minutes 分鐘';
  }

  @override
  String cronHourlyAtFmt(String minute) {
    return '每小時第 $minute 分鐘';
  }

  @override
  String cronEveryHoursFmt(int hours) {
    return '每 $hours 小時';
  }

  @override
  String cronEveryHoursAtFmt(int hours, String minute) {
    return '每隔 $hours 小時，在第 $minute 分鐘執行';
  }

  @override
  String cronDailyAtFmt(String time) {
    return '每天 $time';
  }

  @override
  String cronWeekdaysAtFmt(String time) {
    return '週一至週五 $time';
  }

  @override
  String cronWeekdayAtFmt(String day, String time) {
    return '每週$day $time';
  }

  @override
  String cronMonthlyAtFmt(int day, String time) {
    return '每月 $day 日的 $time';
  }

  @override
  String get monitorSettings => 'Monitor 設定';

  @override
  String get monitorAgentDefault => 'Monitor 預設值';

  @override
  String get monitorNeedsRestart => 'Monitor 重啟後生效';

  @override
  String get monitorCollection => '採集';

  @override
  String get extendedInterval => '延伸採集週期';

  @override
  String get idlePause => '無人檢視時暫停';

  @override
  String get idlePauseTip =>
      '延伸採集會呼叫 smartctl、sensors 與 amd-smi。沒有用戶端輪詢時暫停，可以避免為無人檢視的資料喚醒硬碟。';

  @override
  String get idlePauseThreshold => '閒置判定時長';

  @override
  String get monitorAlerts => '告警';

  @override
  String get monitoringRules => '告警規則';

  @override
  String get ruleMonitorType => '指標';

  @override
  String get ruleThreshold => '閾值';

  @override
  String get ruleMatcher => '比對對象';

  @override
  String get ruleTip =>
      '指標：cpu / memory / swap / disk / network / temperature。比對對象：cpu0 指定單核，memory 用 used / free / avail，network 用 rx / tx；disk 與 temperature 會忽略此項。閾值：比較符加數值，例如 >=80%、>=70c 或 >10m/s。';

  @override
  String get pushChannels => '通知管道';

  @override
  String get pushType => '類型';

  @override
  String get pushRate => '發送頻率限制';

  @override
  String get pushHeaders => '請求標頭';

  @override
  String get pushSecretSet => '已在 Monitor 上設定，不顯示';

  @override
  String get pushSecretKeep => '留空則保持不變';

  @override
  String get pushTestTip => '依目前頁面上的設定發送一則通知，無論是否已儲存。';

  @override
  String get pushTestSent => '管道已接受';

  @override
  String get pushTestFailed => '管道拒絕了這則通知';

  @override
  String get pushTestMessage => '來自 ServerBox Monitor 的測試通知';

  @override
  String get pushUnknownType =>
      '此 Monitor 沒有該類型頻道的傳送實作，因此不顯示其設定。可以在此刪除，或在 Monitor 的 config.toml 中編輯。';

  @override
  String get pushJsonInvalid => '不是合法的 JSON';

  @override
  String get dataRetention => '資料保留';

  @override
  String get dataRetentionTip => '關閉後，Monitor 不會刪除任何資料，其資料庫會無限增長。';

  @override
  String get retentionMetrics => '指標保留';

  @override
  String get retentionAlerts => '告警保留';

  @override
  String get retentionCleanup => '清理執行間隔';

  @override
  String get retentionMaxDbSize => '資料庫容量上限';

  @override
  String get corsOrigins => 'CORS 允許來源';

  @override
  String get corsOriginsTip => '允許瀏覽器面板從哪些來源呼叫此 Monitor。留空表示僅同源。';

  @override
  String get monitorNoRemoteAccess =>
      '此 Monitor 拒絕透過明文 HTTP 執行監控以外的操作。請改用 HTTPS 連線，或在 Monitor（[remote_access] allow_insecure）和本 App 中同時允許 HTTP。';

  @override
  String get monitorAgentTooOld =>
      '此 Monitor 版本過舊，目前版本的 ServerBox 已不再支援。請在伺服器上更新 Monitor。';

  @override
  String get monitorClientTooOld => '此 Monitor 已不再支援目前版本的 ServerBox。請更新 App。';

  @override
  String get alerts => '警示';

  @override
  String get online => '線上';

  @override
  String get densityCards => '卡片';

  @override
  String get densityRows => '列';

  @override
  String get densityGrid => '網格';

  @override
  String get statusLayoutStyle => '排版風格';

  @override
  String get layoutStyleBento => '分塊儀表';

  @override
  String get layoutStyleCrisp => '極簡留白';

  @override
  String get connect => '連線';

  @override
  String get disconnect => '中斷連線';

  @override
  String get searchServerTip => '依伺服器名稱或位址搜尋';

  @override
  String get addServerTip => '填寫其中一項、掃描 QR code，或匯入他人分享的檔案。';

  @override
  String get move => '移動';

  @override
  String get moveToTop => '移到最前';

  @override
  String get moveToBottom => '移到最後';

  @override
  String get groupByTag => '依標籤分組';

  @override
  String get connecting => '連線中…';

  @override
  String get authShort => '認證';

  @override
  String get remoteDesktopFitToWindow => '符合視窗';

  @override
  String get remoteDesktopActualSize => '實際大小';

  @override
  String get remoteDesktopZoom => '縮放';

  @override
  String get remoteDesktopViewOnly => '僅供檢視';

  @override
  String get remoteDesktopDisableViewOnly => '停用僅供檢視';

  @override
  String get remoteDesktopSendClipboardText => '傳送剪貼簿文字';

  @override
  String get remoteDesktopShowKeyboard => '顯示鍵盤';

  @override
  String get remoteDesktopMoreControls => '更多控制項';

  @override
  String get remoteDesktopUseDirectPointer => '使用直接指標';

  @override
  String get remoteDesktopUseTouchpadPointer => '使用觸控板指標';

  @override
  String get remoteDesktopSendCtrlAltDelete => '傳送 Ctrl+Alt+Delete';

  @override
  String get remoteDesktopReconnect => '重新連線';

  @override
  String get remoteDesktopFullScreen => '全螢幕';

  @override
  String get remoteDesktopExitFullScreen => '結束全螢幕';

  @override
  String get remoteDesktopCloseSession => '關閉工作階段';

  @override
  String get remoteDesktopConnected => '已連線';

  @override
  String get remoteDesktopConnecting => '正在連線';

  @override
  String get remoteDesktopReconnecting => '正在重新連線';

  @override
  String get remoteDesktopDisconnected => '已中斷連線';

  @override
  String get remoteDesktopGuideTouch => '觸控板';

  @override
  String get remoteDesktopGuideTouchTip =>
      '單指像觸控板一樣移動指標，輕點即單擊。雙指輕點為右鍵，雙指拖曳為捲動，雙指捏合為縮放。輕點兩下且第二下不放開，即可拖曳。';

  @override
  String get remoteDesktopGuideKeyboardTip => '開啟螢幕鍵盤，輸入的內容會傳送到遠端桌面。';

  @override
  String get remoteDesktopGuideViewOnlyTip => '停止傳送指標和按鍵，只檢視畫面，不會誤點。';

  @override
  String get remoteDesktopGuideMoreTip =>
      'Ctrl+Alt+Delete、重新連線以及工具列放不下的控制項都在這裡。工具列空間充足時，全螢幕按鈕會直接顯示在工具列上。';

  @override
  String get remoteDesktopVncClipboardLatin1Only => 'VNC 剪貼簿僅支援 Latin-1 文字。';

  @override
  String get remoteDesktopAddProfile => '新增設定檔';

  @override
  String get remoteDesktopNoProfiles => '尚無遠端桌面設定檔';

  @override
  String get remoteDesktopAdd => '新增遠端桌面';

  @override
  String get remoteDesktopEdit => '編輯遠端桌面';

  @override
  String get remoteDesktopDomain => '網域（選填）';

  @override
  String get remoteDesktopPassword => '密碼（選填）';

  @override
  String get remoteDesktopSavePassword => '儲存密碼';

  @override
  String get remoteDesktopSavePasswordTip => '儲存於加密資料庫。備份會包含已儲存的密碼，並一律加密。';

  @override
  String get remoteDesktopShareSession => '共用工作階段';

  @override
  String get remoteDesktopProtocol => '通訊協定';

  @override
  String get remoteDesktopUniqueName => '此伺服器的設定檔名稱不可重複。';

  @override
  String get remoteDesktopNameRequired => '請輸入設定檔名稱。';

  @override
  String get remoteDesktopHostRequired => '請輸入目標主機。';

  @override
  String get remoteDesktopPortRequired => '請輸入有效的連接埠。';

  @override
  String get remoteDesktopUsernameRequired => '請輸入 RDP 使用者名稱。';

  @override
  String get remoteDesktopNameInvalid => '設定名稱最多 64 個字元，不能換行。';

  @override
  String get remoteDesktopHostInvalid => '目標主機不能包含空格或換行。';

  @override
  String get remoteDesktopProtocolInvalid => '不支援的協定。';

  @override
  String get remoteDesktopCredentialInvalid => '使用者名稱和網域最多 256 個字元，不能換行。';

  @override
  String get remoteDesktopVncPasswordHint => '傳統 VNC 僅使用前 8 個字元';

  @override
  String get remoteDesktopVncPasswordAscii => '傳統 VNC 密碼只能包含 ASCII 字元。';

  @override
  String get remoteDesktopCertificateRequired => '需要確認憑證';

  @override
  String get remoteDesktopWaiting => '正在等待桌面…';

  @override
  String get remoteDesktopFailStandardRdpSecurityOnly =>
      '伺服器僅提供 Standard RDP Security（RC4），不受支援。請在 xrdp.ini 中設定 security_layer=tls（或 negotiate），並確保 xrdp 能讀取其 TLS 憑證。';

  @override
  String get remoteDesktopFailServerCertificateMissing =>
      '伺服器沒有 TLS 憑證。請在伺服器上安裝憑證；xrdp 請在 xrdp.ini 中設定 certificate 與 key_file。';

  @override
  String get remoteDesktopFailClientCertificateRequired =>
      '伺服器要求用戶端憑證（智慧卡登入），不受支援。';

  @override
  String get remoteDesktopFailWrongCredentials => '使用者名稱或密碼錯誤。';

  @override
  String get remoteDesktopFailAccountLockedOut => '帳戶已被鎖定。請稍後再試，或請管理員解除鎖定。';

  @override
  String get remoteDesktopFailAccountDisabled => '帳戶已被停用。';

  @override
  String get remoteDesktopFailAccountExpired => '帳戶已過期。';

  @override
  String get remoteDesktopFailPasswordExpired => '密碼已過期或必須變更。請先在伺服器上變更密碼。';

  @override
  String get remoteDesktopFailLogonRestricted =>
      '此帳戶在此時間或從此裝置不允許登入，或其空白密碼不允許遠端登入。';

  @override
  String get remoteDesktopFailRemoteLogonDenied =>
      '此帳戶不允許透過遠端桌面登入。請在伺服器上將其加入 Remote Desktop Users 群組。';

  @override
  String get remoteDesktopFailFreshCredentialsRequired =>
      '伺服器不接受已儲存的認證。請重新輸入密碼。';

  @override
  String get remoteDesktopFailIdleTimeout => '工作階段因達到伺服器的閒置時間限制而中斷。';

  @override
  String get remoteDesktopFailSessionTimeLimit => '工作階段已達到伺服器的時間限制。';

  @override
  String get remoteDesktopFailReplacedByOtherConnection => '另一個連線接管了此工作階段。';

  @override
  String get remoteDesktopFailDisconnectedOnServer => '工作階段在伺服器上被中斷。';

  @override
  String get remoteDesktopFailLoggedOffByAdministrator => '管理員登出了此工作階段。';

  @override
  String get remoteDesktopFailLoggedOff => '工作階段已登出。';

  @override
  String get remoteDesktopFailServerShutdown => '伺服器正在關機。';

  @override
  String get remoteDesktopFailServerReboot => '伺服器正在重新啟動。';

  @override
  String get remoteDesktopFailServerDeniedConnection => '伺服器拒絕了連線。';

  @override
  String get remoteDesktopFailLicensingFailed =>
      '伺服器的遠端桌面授權失敗。請檢查其授權伺服器與用戶端存取授權（CAL）。';

  @override
  String get remoteDesktopFailVncSecurityUnsupported =>
      'VNC 伺服器未提供支援的安全性類型；僅支援 VNC 密碼或無驗證。TigerVNC 請設定 SecurityTypes=VncAuth。';

  @override
  String get remoteDesktopFailPasswordRequired => 'VNC 伺服器需要密碼。';

  @override
  String get tcpTargetUnreachable => '伺服器無法連線到此位址。請檢查服務是否正在執行並監聽該連接埠。';

  @override
  String get sshTcpForwardingProhibited =>
      'SSH 伺服器拒絕轉送此連線。請檢查其 sshd_config 中的 AllowTcpForwarding 與 PermitOpen，以及 authorized_keys 中該金鑰的 no-port-forwarding 或 permitopen 選項。';

  @override
  String get monitorRelayForbidden =>
      'Monitor 拒絕了此連線：密碼已變更，或未允許透過明文 HTTP 執行此操作。請重新驗證密碼或改用 HTTPS。';

  @override
  String get remoteDesktopCertificateChanged => '遠端桌面憑證已變更';

  @override
  String get remoteDesktopTrustCertificate => '是否信任此憑證？';

  @override
  String get remoteDesktopCertificateChangedTip =>
      '憑證指紋與儲存的值不一致。替換信任前，請先核實新的指紋。';

  @override
  String get remoteDesktopCertificateUnverifiedTip =>
      '系統無法驗證此憑證。繼續前，請先核實其 SHA-256 指紋。';

  @override
  String get remoteDesktopReplaceTrust => '替換信任';

  @override
  String get remoteDesktopTrustReconnect => '信任並重新連線';

  @override
  String get certTrust => '信任';

  @override
  String remoteDesktopDeleteProfile(String name) {
    return '是否刪除遠端桌面設定檔「$name」？';
  }

  @override
  String remoteDesktopReconnectAttempt(int attempt) {
    return '正在重新連線（$attempt/3）…';
  }

  @override
  String remoteDesktopPreviousCertificate(String fingerprint) {
    return '先前信任的指紋\n$fingerprint';
  }

  @override
  String remoteDesktopCertificateSubject(String subject) {
    return '主體：$subject';
  }

  @override
  String remoteDesktopCertificateIssuer(String issuer) {
    return '簽發者：$issuer';
  }

  @override
  String remoteDesktopCertificateValidity(String start, String end) {
    return '有效期：$start – $end';
  }

  @override
  String get pveAuthToken => 'API 權杖';

  @override
  String get pveVersionLow => '此功能目前處於測試階段，僅在 PVE 8+ 上進行過測試。請謹慎使用。';

  @override
  String get pveTokenId => '權杖 ID';

  @override
  String get pveTokenSecret => '權杖密鑰';

  @override
  String get pveTokenTip =>
      '在 PVE 的 資料中心 → 權限 → API Tokens 中建立。需要在要顯示的路徑上具有 VM.Audit、VM.PowerMgmt、VM.Console、VM.Snapshot、VM.Snapshot.Rollback、Datastore.Audit 和 Sys.Audit 權限；若啟用了權限分離，需要將這些權限授予 token 本身。';

  @override
  String pveTokenNoPrivileges(String account, String command) {
    return 'token $account 在這台主機上沒有任何可見的資源。啟用了權限分離的 token 不繼承其使用者的權限，需要單獨授權。在 PVE 主機上執行：\n$command\n或取消該 token 的「權限分離」。';
  }

  @override
  String pveUserNoPrivileges(String account, String command) {
    return '$account 在這台主機上沒有任何可見的資源。在 PVE 主機上為它授權：\n$command';
  }

  @override
  String get pveTokenIdInvalid => 'Token ID 的格式應為 user@realm!tokenid';

  @override
  String get pvePasswordAuthTip =>
      '以 SSH 使用者身分在 PAM realm 登入，使用 SSH 密碼；SSH 使用 key 時使用下方的 PVE 密碼。需要時會要求輸入兩步驟驗證碼。';

  @override
  String get pveCertUnpinned => '尚未確認。除非憑證由受信任的 CA 簽發，下次連線時會顯示憑證以供確認。';

  @override
  String get pveCertForget => '忘記憑證';

  @override
  String get pveCertForgetTip => '下次連線時會再次顯示 PVE 憑證以供確認。';

  @override
  String get virtualization => '虛擬化';

  @override
  String get virtGuests => '虛擬機';

  @override
  String get virtHosts => '主機';

  @override
  String get virtCheckServer => '檢查此伺服器';

  @override
  String get virtCheckAll => '檢查所有伺服器';

  @override
  String get virtProbeNotChecked => '尚未檢查';

  @override
  String get virtProbeAbsent => '不是主機';

  @override
  String virtProbeContainer(String kind) {
    return '$kind 容器';
  }

  @override
  String get virtProbeContainerTip => '這台伺服器執行在容器中，本身不是主機。請在執行它的主機上管理。';

  @override
  String get virtProbePve => 'PVE，未設定';

  @override
  String virtPveSetupTip(String version) {
    return '這台伺服器執行著 $version。在伺服器設定中填寫 API 存取資訊（建議使用 API token）後，即可在這裡管理其中的虛擬機和容器。';
  }

  @override
  String get virtNoHosts => '沒有虛擬化主機';

  @override
  String get virtNoHostsTip =>
      '執行 Proxmox VE 且填寫了 API 存取資訊的伺服器是主機，能執行 virsh 的伺服器也是。其他伺服器可以在主機切換器中檢查。';

  @override
  String get virtNoGuests => '沒有虛擬機或容器';

  @override
  String get virtPaused => '已暫停';

  @override
  String get virtStarting => '正在啟動…';

  @override
  String get virtStopping => '正在關機…';

  @override
  String get virtRebooting => '正在重新啟動…';

  @override
  String get virtMigrating => '正在遷移…';

  @override
  String get virtBackingUp => '正在備份…';

  @override
  String get virtResume => '繼續';

  @override
  String get virtOverview => '概覽';

  @override
  String get virtConsole => '主控台';

  @override
  String get virtConsoleNone => '此虛擬機器沒有可用的主控台';

  @override
  String get virtConsoleGraphical => '圖形';

  @override
  String get virtVncPasswordNeeded => '這個顯示需要密碼';

  @override
  String get virtConsoleSerialTip =>
      '在主機上以 virsh 開啟虛擬機器的序列主控台。中斷連線或按 Ctrl+] 可返回主機的 shell。';

  @override
  String virtConsoleVia(String transport) {
    return '經 $transport';
  }

  @override
  String get virtConsoleEnterTip => '沒有輸出？按 Enter';

  @override
  String virtConsoleAutoEnter(int seconds) {
    return '$seconds 秒後自動按 Enter 喚出提示字元';
  }

  @override
  String get virtConsoleEnterNow => '立即';

  @override
  String get virtOffTip => '啟動後在這裡顯示即時 CPU、記憶體、磁碟和網路。';

  @override
  String get virtAllocated => '已分配';

  @override
  String virtRunningCount(int running, int total) {
    return '$running 執行中 · 共 $total 台';
  }

  @override
  String get virtTemplate => '範本';

  @override
  String get virtAutostart => '隨主機啟動';

  @override
  String get virtErrUnreachable => '無法連線到此主機';

  @override
  String get virtErrNotConfigured => '此伺服器的 PVE 設定不完整';

  @override
  String get virtErrNotConfiguredTip => '請在伺服器設定中檢查位址，以及密碼或 API token。';

  @override
  String get virtErrAuthFailed => '主機拒絕了登入';

  @override
  String get virtErrCertUnconfirmed => '請確認主機的憑證';

  @override
  String get virtErrCertChanged => '主機的憑證已變更';

  @override
  String get virtErrRelayNotGranted => 'Monitor 不會透過這條連線從伺服器發起 TCP 連線';

  @override
  String get virtErrExecNotGranted => 'Monitor 不執行命令';

  @override
  String get virtErrNotInstalled => '此伺服器上未安裝 virsh';

  @override
  String get virtErrServerRemoved => '該伺服器已被刪除';

  @override
  String get virtErrSudoRequired => 'sudo 需要密碼才能存取 libvirt';

  @override
  String get virtErrSudoRejected => 'sudo 拒絕了該密碼';

  @override
  String get virtErrInvalidResponse => '主機回傳了無法辨識的內容';

  @override
  String get virtErrActionFailed => '主機拒絕了該操作';

  @override
  String get remoteSessionIdleTimeout => '離開後自動關閉';

  @override
  String get remoteSessionIdleTimeoutTip =>
      '離開遠程桌面或虛擬機控制檯後，連線會保持一段時間。關閉前會顯示提示，你可以在 10 秒內選擇繼續保持連線。';

  @override
  String get remoteSessionKeepAlive => '保持連線';

  @override
  String get remoteSessionClosedAway => '已因閒置關閉';

  @override
  String remoteSessionClosingIn(int seconds) {
    return '$seconds 秒後關閉';
  }

  @override
  String get virtSnapshots => '快照';

  @override
  String get virtSnapshotCreate => '建立快照';

  @override
  String get virtSnapshotNone => '還沒有快照';

  @override
  String get virtSnapshotWithMemory => '磁碟和記憶體';

  @override
  String get virtSnapshotDiskOnly => '僅磁碟';

  @override
  String get virtSnapshotParent => '父快照';

  @override
  String get virtSnapshotRevert => '還原到此快照';

  @override
  String get virtSnapshotMemory => '包含記憶體狀態';

  @override
  String get virtSnapshotMemoryTip => '還原後回到這一刻的執行狀態。';

  @override
  String get virtSnapshotMemoryAlways => '在此主機上，執行中的虛擬機快照總是包含記憶體。';

  @override
  String get virtSnapshotMemoryOff => '虛擬機未執行，只能儲存磁碟。';

  @override
  String get virtSnapshotNameInvalid => '以字母開頭，之後只能是字母、數字、- 或 _，長度 2 到 40。';

  @override
  String get virtSnapshotNameTaken => '已有同名快照。';

  @override
  String get virtSnapshotRevertTip => '還原會捨棄快照之後的所有變更。';

  @override
  String virtSnapshotRevertAsk(String guest, String snapshot) {
    return '將 $guest 還原到 $snapshot？此後的所有變更都會遺失。';
  }

  @override
  String virtSnapshotRevertStops(String guest) {
    return '此快照不含記憶體：$guest 將被停止。';
  }

  @override
  String get virtSnapshotStartAfter => '還原後啟動';

  @override
  String get virtVolumes => '磁碟區';

  @override
  String get virtNoPools => '沒有儲存池';

  @override
  String get virtNoNetworks => '沒有網路';

  @override
  String get virtPoolInactive => '儲存池未啟用，無法列出其中的磁碟區。';

  @override
  String get virtShared => '節點間共用';

  @override
  String get virtBackingFile => '後備檔案';

  @override
  String get virtNetIsolated => '隔離';

  @override
  String get virtNetBridged => '橋接';

  @override
  String get virtNetRouted => '路由';

  @override
  String get virtBridge => '網橋';

  @override
  String get virtPorts => '連接埠';

  @override
  String get virtAttachedGuests => '已連線的虛擬機';

  @override
  String get virtNoAttachedGuests => '沒有虛擬機連線到此網路';

  @override
  String get virtCreateVm => '新增虛擬機';

  @override
  String get virtCreateLxc => '新增容器';

  @override
  String get virtCreateGuest => '新增虛擬機或容器';

  @override
  String get virtKindVm => '虛擬機';

  @override
  String get virtKindLxc => '容器';

  @override
  String get virtHostname => '主機名稱';

  @override
  String get virtInstallMedia => '安裝媒體';

  @override
  String get virtNoIsos => '這台主機上沒有 ISO 映像';

  @override
  String get virtNoTemplates => '這台主機上沒有容器範本。可以在 PVE 中儲存的 CT 範本裡下載。';

  @override
  String get virtNoDiskStorage => '這台主機上沒有可以建立新磁碟的儲存';

  @override
  String get virtStartAfterCreate => '建立後啟動';

  @override
  String get virtUnprivileged => '非特權容器';

  @override
  String get virtUnprivilegedTip => '容器內的 root 對應主機上的一般使用者。';

  @override
  String get virtSshKeys => 'SSH 公鑰';

  @override
  String get virtCredentialsTip => 'root 密碼、SSH 公鑰，或兩者都設定。';

  @override
  String virtCreated(String name) {
    return '已建立 $name';
  }

  @override
  String virtCreatedNotStarted(String name) {
    return '已建立 $name，但未能啟動';
  }

  @override
  String get virtErrExists => '同名的虛擬機器或磁碟已存在';

  @override
  String get virtCreateNameInvalidLibvirt =>
      '字母、數字、.、_ 和 -，以字母或數字開頭，最多 63 個字元。';

  @override
  String get virtCreateNameInvalidPve => '字母、數字和 -，各段之間以點分隔，最多 63 個字元。';

  @override
  String get virtCreateNameTaken => '已有同名虛擬機器。';

  @override
  String get virtCreateVmidTaken => '這個 VMID 已被使用。';

  @override
  String get virtCreateCoresInvalid => '超出了這台主機允許的核心數。';

  @override
  String get virtCreateMemoryInvalid => '可用內存不足。';

  @override
  String get virtCreateStorageMissing => '請選擇磁碟的存放位置。';

  @override
  String get virtCreateDiskInvalid => '範圍為 1 GiB 到 64 TiB。';

  @override
  String get virtCreateTemplateMissing => '選擇一個範本。';

  @override
  String get virtCreateCredentialsMissing => '請設定 root 密碼或 SSH 公鑰。';

  @override
  String virtCreatePasswordShort(int min) {
    return '至少 $min 個字元。';
  }

  @override
  String get virtCreateSshKeysInvalid => '每行一個 OpenSSH 公鑰。';

  @override
  String get virtDeleteDisks => '同時刪除磁碟區';

  @override
  String get virtDeleteDisksPve => '磁碟會隨它一起刪除，安裝媒體會保留。';

  @override
  String virtDeleted(String name) {
    return '已刪除 $name';
  }

  @override
  String get pveTokenTipCreate =>
      '建立和刪除虛擬機器還需要 VM.Allocate、VM.Config.*、Datastore.AllocateSpace 和 SDN.Use。';

  @override
  String get pveTokenTipHardware =>
      '編輯硬體需要 VM.Config.CPU、VM.Config.Memory、VM.Config.Disk、VM.Config.CDROM、VM.Config.Network 和 VM.Config.Options；新增磁碟和網路卡還需要 Datastore.AllocateSpace 和 SDN.Use。修改顯示卡以及 USB、PCI 裝置還需要 VM.Config.HWType；透過資源對應直通裝置需要該對應的 Mapping.Use，列出對應需要 Mapping.Audit。';

  @override
  String get pveTokenTipBackup =>
      '複製需要 VM.Clone，備份與還原需要 VM.Backup，轉為範本需要 VM.Allocate；備份工作還需要 Sys.Audit 才能讀取，以及在 / 上的 Sys.Modify 才能新增、編輯和刪除；副本或備份存放的儲存上還需要 Datastore.AllocateSpace。';

  @override
  String get virtErrConflict => '已在別處修改';

  @override
  String get virtErrConflictTip => '此設定在讀取後被他人修改，因此未做任何變更。已重新讀取，如仍需要請再次修改。';

  @override
  String get virtHardware => '硬體';

  @override
  String get virtHwAddDisk => '新增磁碟';

  @override
  String get virtHwAddMount => '新增掛載點';

  @override
  String get virtHwAddNic => '新增網路卡';

  @override
  String get virtHwAppliesOnRestart => '已儲存，將在下次啟動時生效。';

  @override
  String get virtHwAutostart => '隨主機開機自動啟動';

  @override
  String get virtHwAutostartPve => 'onboot · 依 VMID 順序啟動';

  @override
  String get virtHwBalloonLibvirt => '目前記憶體';

  @override
  String get virtHwBalloonNote => '允許主機在記憶體緊張時回收虛擬機器的閒置記憶體';

  @override
  String get virtHwBoot => '開機';

  @override
  String get virtHwBootOrder => '啟動順序';

  @override
  String get virtHwBootTip => '用箭頭調整順序；點按裝置可切換是否從它開機。';

  @override
  String get virtHwCdrom => '光碟機';

  @override
  String get virtHwConfigFile => '設定檔';

  @override
  String get virtHwCores => '核心';

  @override
  String get virtHwCpuTypeDefault => '預設';

  @override
  String get virtHwDeleteVolume => '同時刪除磁碟區';

  @override
  String get virtHwDetach => '分離';

  @override
  String get virtHwDiskHotplug => '支援熱插拔，執行中也能新增';

  @override
  String get virtHwDisksLxc => '根磁碟與掛載點';

  @override
  String get virtHwEject => '退出';

  @override
  String get virtHwEmpty => '無媒體';

  @override
  String get virtHwFirewall => '防火牆';

  @override
  String virtHwFree(String size) {
    return '可用 $size';
  }

  @override
  String get virtHwGrow => '擴充';

  @override
  String get virtHwGrowNote => '只能在原容量上擴充。';

  @override
  String get virtHwGrowNoteRunning => '只能在原容量上擴充。執行中擴充後需在系統內擴充分割區。';

  @override
  String get virtHwGuestUsed => '系統內已用';

  @override
  String virtHwHostCpus(int threads, int allocated) {
    return '主機 $threads 執行緒 · 已分配 $allocated';
  }

  @override
  String virtHwHostMem(String total, String allocated) {
    return '主機 $total · 已分配 $allocated';
  }

  @override
  String get virtHwHotplugNow => '支援熱插拔，執行中立即生效。';

  @override
  String get virtHwIssueBootEmpty => '至少勾選一個裝置';

  @override
  String virtHwIssueCpuCount(int max) {
    return 'vCPU 總數須在 1 到 $max 之間';
  }

  @override
  String get virtHwIssueCpuOnline => '線上 vCPU 須在 1 到總數之間';

  @override
  String get virtHwIssueDiskShrink => '須大於目前大小：磁碟只能擴大';

  @override
  String get virtHwIssueDiskSize => '須在 1 到 65536 GiB 之間';

  @override
  String virtHwIssueMemory(int min, int max) {
    return '須在 $min 到 $max MiB 之間';
  }

  @override
  String get virtHwIssueMemoryMin => '不能超過記憶體';

  @override
  String get virtHwIssueMountPoint => '須為絕對路徑，如 /data';

  @override
  String get virtHwIssueStorageSpace => '超出了儲存的可用空間';

  @override
  String get virtHwLater => '重新啟動後生效';

  @override
  String get virtHwLess => '減少';

  @override
  String get virtHwLinkDown => '已中斷';

  @override
  String get virtHwLinkNote => '中斷後系統內會顯示網路線已拔出，不需要重新啟動';

  @override
  String get virtHwLinkUp => '已連線';

  @override
  String get virtHwMac => 'MAC 位址';

  @override
  String get virtHwModel => '型號';

  @override
  String get virtHwMore => '增加';

  @override
  String get virtHwMountFromPool => '掛載點直接從儲存池分配';

  @override
  String get virtHwMountPoint => '掛載點';

  @override
  String get virtHwMoveDown => '下移';

  @override
  String get virtHwMoveUp => '上移';

  @override
  String get virtHwNewDisk => '新磁碟';

  @override
  String get virtHwNewMount => '新掛載點';

  @override
  String get virtHwNewNic => '新網路卡';

  @override
  String get virtHwNicHotplug => 'virtio 網路卡支援熱插拔';

  @override
  String get virtHwNics => '網路卡';

  @override
  String get virtHwNoMedia => '無媒體';

  @override
  String get virtHwNoNetworks => '沒有可用的網路或橋接';

  @override
  String get virtHwNoStorage => '沒有可存放磁碟的儲存';

  @override
  String get virtHwOnline => '線上 vCPU';

  @override
  String get virtHwPendingBanner => '部分硬體變更在重新啟動後生效';

  @override
  String get virtHwPickNet => '選擇網路';

  @override
  String get virtHwPickPool => '選擇儲存池和容量';

  @override
  String get virtHwProcessor => '處理器';

  @override
  String get virtHwRemove => '移除';

  @override
  String get virtHwRemoveCdrom => '移除光碟機';

  @override
  String virtHwRemoveDiskAsk(String disk, String guest) {
    return '從 $guest 移除 $disk？';
  }

  @override
  String virtHwRemoveNicAsk(String nic, String guest) {
    return '從 $guest 移除 $nic？';
  }

  @override
  String get virtHwResources => '資源';

  @override
  String get virtHwRestartNow => '立即重新啟動';

  @override
  String get virtHwRevert => '復原';

  @override
  String get virtHwRevertAll => '全部復原';

  @override
  String get virtSetRenameStopped => '關機後才能改名：libvirt 只能重新命名未執行的虛擬機。';

  @override
  String virtSetIssueDescription(int max) {
    return '最多 $max 位元組（UTF-8），且不能包含控制字元。';
  }

  @override
  String get virtSetManualStart => '手動啟動';

  @override
  String get virtSetProtection => '保護';

  @override
  String get virtSetProtectionNote => '禁止刪除虛擬機和修改磁碟';

  @override
  String get virtSetIrreversible => '無法復原';

  @override
  String get virtSetDeleteStopFirst => '先關機再刪除。';

  @override
  String get virtSetDeleteProtected => '已開啟保護，請先在一般設定中關閉。';

  @override
  String get virtSetDeleteAgain => '再按一次確認';

  @override
  String virtSetDeleteConfirm(String name) {
    return '確認刪除 $name';
  }

  @override
  String get virtSetDeleteVm => '刪除虛擬機';

  @override
  String get virtSetDeleteLxc => '刪除容器';

  @override
  String get virtHwSockets => '插槽';

  @override
  String get virtHwSource => '來源';

  @override
  String get virtHwSwap => '交換空間';

  @override
  String get virtHwTopology => '插槽 × 核心';

  @override
  String virtHwTopologyValue(int sockets, int cores, int threads) {
    return '$sockets 插槽 × $cores 核 × $threads 執行緒';
  }

  @override
  String virtHwTotal(String size) {
    return '$size 總計';
  }

  @override
  String get virtHwVolumeKept =>
      '已移除磁碟設定，但運行中的虛擬機仍在使用該磁碟，因此暫時保留對應的卷。虛擬機下次啟動時，該卷會被分離。';

  @override
  String get virtHwBus => '匯流排';

  @override
  String get virtHwCache => '快取';

  @override
  String get virtHwBusStopped => '關機後才能更換匯流排。';

  @override
  String get virtHwMacGenerate => '產生';

  @override
  String get virtHwIssueMac => '須為單播 MAC 位址，如 52:54:00:12:34:56';

  @override
  String get virtHwIssueStopFirst => '先關機';

  @override
  String get virtHwIssueStorageMissing => '先選擇存放的儲存';

  @override
  String get virtHwIssueDevice => '先選擇一個裝置';

  @override
  String get virtHwDevices => '光碟機與直通';

  @override
  String get virtHwDevicesEmpty => 'USB 與 PCI 直通、光碟機、TPM';

  @override
  String get virtHwAddDevice => '新增裝置';

  @override
  String get virtHwNewDevice => '新裝置';

  @override
  String get virtHwUsbHotplug => 'USB 直通支援熱插拔。';

  @override
  String get virtHwPci => 'PCI 直通';

  @override
  String get virtHwIommuOffTitle => '主機沒有啟用 IOMMU';

  @override
  String get virtHwIommuOffBody =>
      '先在主機 BIOS 中啟用 VT-d 或 AMD-Vi，並在核心中啟用 IOMMU。在此之前，加入了 PCI 裝置的虛擬機無法啟動。';

  @override
  String get virtHwPciTitle => '需要主機啟用 IOMMU';

  @override
  String get virtHwPciBody => '直通後該裝置不能再給主機使用，虛擬機也不能線上遷移。';

  @override
  String virtHwIommuGroup(int group) {
    return 'IOMMU 群組 $group';
  }

  @override
  String virtHwIommuShared(int count) {
    return '同一 IOMMU 群組共 $count 個裝置，會一起直通';
  }

  @override
  String get virtHwNoHostDevices => '主機上沒有可直通的裝置';

  @override
  String get virtHwMappingsOnly =>
      '這裡只能使用資源對應：PVE 只允許以密碼登入的 root@pam 直通原始裝置。可在 資料中心 → 資源對應 中建立對應。';

  @override
  String get virtHwTpmNote => 'Windows 11 需要 TPM 2.0。';

  @override
  String get virtHwDisplay => '顯示';

  @override
  String get virtHwProtocol => '協定';

  @override
  String get virtHwListen => '監聽';

  @override
  String get virtHwGpu => '顯示卡';

  @override
  String get virtHwListenAllTitle => '主控台暴露在網路上';

  @override
  String get virtHwListenAllBody =>
      '監聽所有位址後，任何能存取主機的人都能連上主控台。保持 127.0.0.1，經 SSH 通道連線即可。';

  @override
  String get virtHwFirmware => '韌體';

  @override
  String get virtHwUefiSub => 'OVMF · 支援 Secure Boot，Windows 11 需要';

  @override
  String get virtHwBiosSub => 'SeaBIOS · 舊系統與 MBR 分割';

  @override
  String get virtHwSecureBootNote => '只開機已簽署的核心與開機程式';

  @override
  String get virtHwFirmwareWarnTitle => '已安裝系統不要切換韌體';

  @override
  String get virtHwFirmwareWarnBody => '在 UEFI 與 BIOS 之間切換會導致現有系統無法開機。';

  @override
  String get virtHwFirmwareStopped => '關機後才能切換韌體。';

  @override
  String get virtHwSecureBootVars =>
      '開關 Secure Boot 會重新產生 EFI 變數，其中儲存的開機項目會遺失。';

  @override
  String get virtHwEfiStorage => 'EFI 變數存放於';

  @override
  String virtHwSwitchFirmwareAsk(String guest, String firmware) {
    return '將 $guest 切換到 $firmware？';
  }

  @override
  String get virtCloneName => '新名稱';

  @override
  String get virtCloneFull => '完整複製';

  @override
  String get virtCloneCopyDisks => '複製磁碟內容';

  @override
  String get virtCloneLinkedNote => '關閉則為連結複製，依賴原磁碟';

  @override
  String get virtCloneFullOnly => '只有範本可以連結複製';

  @override
  String get virtCloneEmptyNote => '關閉則新建同樣大小的空磁碟';

  @override
  String get virtCloneStopFirst => '複製前需要先關機。';

  @override
  String get virtCloneFullShort => '完整';

  @override
  String get virtCloneLinkedShort => '連結';

  @override
  String get virtCloneEmptyShort => '空磁碟';

  @override
  String get virtCloning => '正在複製…';

  @override
  String virtCloned(String name) {
    return '已複製為 $name';
  }

  @override
  String get virtBackupPlan => '排程';

  @override
  String get virtBackupPlanWhere => '資料中心 → 備份';

  @override
  String get virtBackupNoPlanShort => '無排程';

  @override
  String get virtBackupNoPlan => '沒有包含它的定時備份工作。';

  @override
  String get virtBackupKeep => '保留';

  @override
  String get virtBackupJobDisabled => '這個工作已停用。';

  @override
  String virtBackupCount(int count) {
    return '$count 份';
  }

  @override
  String virtSnapshotCount(int count) {
    return '$count 個';
  }

  @override
  String get virtBackupNoStorage => '這個節點上沒有能存放備份的儲存。';

  @override
  String get virtBackupLiveTip => '虛擬機運行時使用 snapshot 模式備份，無需停機';

  @override
  String get virtBackupStoppedTip => '已關機：按目前狀態備份';

  @override
  String get virtBackupNow => '立即備份';

  @override
  String get virtBackupNotes => '備註';

  @override
  String get virtBackupProtected => '受保護：在 PVE 中取消保護之前不能刪除。';

  @override
  String virtBackupVerified(String state) {
    return '驗證：$state';
  }

  @override
  String get virtBackupRestoreOverwrites => '還原會覆蓋目前的磁碟';

  @override
  String get virtBackupStopFirst => '先關機再還原。';

  @override
  String get virtBackupRestoreAgain => '虛擬機器的磁碟和設定會被備份中的取代。';

  @override
  String get virtBackupDeleteConfirm => '確認刪除備份';

  @override
  String get virtBackupRestoreNew => '還原為新的';

  @override
  String get virtBackupRestoreConfirm => '確認覆蓋還原';

  @override
  String get virtBackupDone => '備份完成';

  @override
  String get virtBackupDeleted => '已刪除備份';

  @override
  String virtBackupRestored(String time) {
    return '已從 $time 還原';
  }

  @override
  String pveNeedsPrivilege(
    String account,
    String privilege,
    String path,
    String command,
  ) {
    return '$account 在 $path 上沒有 $privilege 權限。請在 PVE 主機上授予：\n$command';
  }

  @override
  String get virtCanDelete => '可以刪除';

  @override
  String get virtInUse => '使用中';

  @override
  String get virtOps => '操作';

  @override
  String get virtPool => '儲存池';

  @override
  String get virtPoolNew => '新增儲存池';

  @override
  String get virtStorageAdd => '新增儲存';

  @override
  String virtPoolUsedPct(String pct) {
    return '已用 $pct%';
  }

  @override
  String get virtPoolInUse => '有磁碟區正被虛擬機器使用，無法停用或刪除。';

  @override
  String get virtPoolDelete => '刪除儲存池';

  @override
  String get virtStorageRemove => '移除儲存';

  @override
  String virtPoolDeleteAsk(String name) {
    return '刪除儲存池 $name？會刪除其定義，磁碟區保留在原處。';
  }

  @override
  String virtStorageRemoveAsk(String name) {
    return '從 PVE 設定中移除儲存 $name？其中的資料保留。';
  }

  @override
  String virtPoolDeleteKeepsVolumes(int count) {
    return '其中的 $count 個磁碟區會保留在磁碟上。';
  }

  @override
  String get virtPoolDeleteStorage => '同時刪除其目錄（僅當為空時）';

  @override
  String virtPoolStopAsk(String name) {
    return '停用儲存池 $name？重新啟用前無法列出或建立其中的磁碟區。';
  }

  @override
  String get virtStorageClusterWide => '這會作用於叢集中所有設定了該儲存的節點。';

  @override
  String get virtStorageDisable => '停用';

  @override
  String get virtStorageEnable => '啟用';

  @override
  String virtStorageDisableAsk(String name) {
    return '停用儲存 $name？重新啟用前，磁碟在其上的虛擬機器無法啟動。';
  }

  @override
  String get virtPoolLogicalNote => '使用現有的磁碟區群組，不會格式化任何裝置。';

  @override
  String get virtPoolMountPoint => '掛載點';

  @override
  String get virtPoolSourceNfs => '來源 (host:/path)';

  @override
  String get virtPoolSourceVg => '磁碟區群組';

  @override
  String get virtPoolSourceThin => '磁碟區群組 / thin pool';

  @override
  String get virtPoolSourceZfs => 'ZFS 池';

  @override
  String get virtPoolTypeVg => 'LVM 磁碟區群組';

  @override
  String get virtResNameEmpty => '請輸入名稱';

  @override
  String get virtResNotFound => '主機上已不存在';

  @override
  String get virtResUnsupported => '此主機不支援該操作';

  @override
  String get virtResNameInvalid => '主機不接受此名稱（字母、數字、. _ -）';

  @override
  String get virtResSourceInvalid => '不是有效的路徑或來源';

  @override
  String get virtResTargetInvalid => '需要絕對路徑';

  @override
  String get virtResCidrInvalid => '需要帶前綴的位址，例如 192.168.150.1/24';

  @override
  String get virtResDhcpInvalid => '需要網段內、依序、且不含主機位址的兩個位址';

  @override
  String get virtResSubnetTaken => '已有網路使用此網段';

  @override
  String get virtResBridgeInvalid => '不是有效的網路介面名稱';

  @override
  String get virtResFormat => '這個儲存池不支援此格式';

  @override
  String get virtVolNew => '新增磁碟區';

  @override
  String virtVolCount(int count) {
    return '$count 個磁碟區';
  }

  @override
  String get virtVolNone => '這個儲存池還沒有磁碟區。';

  @override
  String get virtVolEmptyAttach => '新磁碟區之後可以掛載到任一虛擬機器';

  @override
  String get virtVolEmptyUpload => '也可以直接上傳 ISO';

  @override
  String get virtVolPveName => 'PVE 依所屬虛擬機器命名磁碟區：vm-<VMID>-disk-<N>';

  @override
  String get virtVolUsers => '使用者';

  @override
  String get virtVolAllocated => '已配置';

  @override
  String get virtVolGrowFromGuest => '有虛擬機器在使用：請在該虛擬機器的硬體頁擴充';

  @override
  String get virtVolInUse => '有虛擬機器正在使用此磁碟區';

  @override
  String virtVolBackingOf(String names) {
    return '$names 的後備檔案';
  }

  @override
  String get virtVolIsBase => '有其他磁碟區以此為後備檔案，刪除它會損壞那些磁碟區';

  @override
  String get virtVolAttach => '掛載到虛擬機器';

  @override
  String get virtVolAttachNote => '作為新磁碟掛載到其第一顆磁碟所在的匯流排';

  @override
  String virtVolAttached(String name) {
    return '已掛載到 $name';
  }

  @override
  String get virtVolInsert => '插入光碟機';

  @override
  String virtVolInserted(String name) {
    return '已插入 $name 的光碟機';
  }

  @override
  String virtVolNoCdrom(String name) {
    return '$name 沒有光碟機';
  }

  @override
  String virtVolDeleteAsk(String name, String pool) {
    return '從 $pool 刪除磁碟區 $name？其中的資料將永久遺失。';
  }

  @override
  String get virtUploadIso => '上傳 ISO';

  @override
  String virtUploadTo(String pool) {
    return '上傳到 $pool';
  }

  @override
  String virtUploadDone(String name) {
    return '$name 上傳完成';
  }

  @override
  String get virtNetConfig => '設定';

  @override
  String get virtNetConfigFile => '設定檔';

  @override
  String get virtNetInternal => '內部';

  @override
  String get virtNetBridgePorts => '橋接埠';

  @override
  String get virtNetHostBridge => '主機網橋';

  @override
  String get virtNetPortsHint => 'eno2，留空為內部網橋';

  @override
  String get virtNetDhcpRange => 'DHCP 範圍';

  @override
  String get virtNetDhcpTip => 'dnsmasq 為虛擬機器分配位址';

  @override
  String get virtNetVlanTip => '允許虛擬機器網卡帶 VLAN tag';

  @override
  String get virtNetNatTip => '經主機轉送，虛擬機器可上網但外部無法連入';

  @override
  String get virtNetRoutedTip => '經主機路由，不做 NAT：區域網路需要回程路由';

  @override
  String get virtNetIsolatedTip => '只有虛擬機器之間和主機能通訊';

  @override
  String get virtNetBridgedTip => '直接接入主機網橋，與實體網路同網段';

  @override
  String get virtNetNew => '新增網路';

  @override
  String get virtNetNewBridge => '新增 Linux bridge';

  @override
  String get virtNetVirtual => '虛擬網路';

  @override
  String get virtNetDelete => '刪除網路';

  @override
  String virtNetDeleteAsk(String name) {
    return '刪除網路 $name？它會被停止並刪除定義。';
  }

  @override
  String virtNetDeleteAskPve(String name, String node) {
    return '從 $node 移除網橋 $name？它會先從待生效設定中移除，套用設定後才從主機上刪除。';
  }

  @override
  String virtNetInUse(int count) {
    return '$count 台在使用，無法刪除。';
  }

  @override
  String virtNetStopAsk(String name, int count) {
    return '停用 $name？其上的 $count 台虛擬機器會斷網，直到重新啟用。';
  }

  @override
  String get virtNetInactivePve => '未啟用：新網橋在套用設定前處於待生效狀態。';

  @override
  String get virtNetPveApplyNote => '儲存為待生效的變更，套用設定（ifreload -a）後生效。';

  @override
  String get virtNetPendingSaved => '已儲存為待生效，套用設定後生效';

  @override
  String virtNetPendingTitle(String node) {
    return '$node 上有待生效的網路變更';
  }

  @override
  String get virtNetPendingTip => 'PVE 會把網路變更保存在 interfaces.new 中，套用後才生效。';

  @override
  String get virtNetPendingShow => '查看變更';

  @override
  String get virtNetApply => '套用設定';

  @override
  String virtNetApplyAsk(String node) {
    return '套用 $node 上待生效的網路設定？PVE 會重新載入主機網路（ifreload -a），設定有誤可能導致主機斷線。';
  }

  @override
  String virtNetRevertAsk(String node) {
    return '捨棄 $node 上待生效的網路設定？';
  }

  @override
  String get pveTokenTipStorage =>
      '管理儲存需要 /storage 上的 Datastore.Allocate（新增、停用、移除）、Datastore.AllocateSpace（磁碟區）和 Datastore.AllocateTemplate（上傳）；Linux bridge 和套用網路設定需要節點上的 Sys.Modify。';

  @override
  String get virtCreateUnnamed => '未命名';

  @override
  String get virtCreateNotChosen => '未選擇';

  @override
  String get virtCreateKindVmSub => 'qm · 完整的 KVM 虛擬機器';

  @override
  String get virtCreateKindLxcSub => 'pct · 共用主機核心，開銷更小';

  @override
  String get virtCloudImage => '雲端映像';

  @override
  String get virtCloudImageTip =>
      '這是已安裝系統的磁碟鏡像。創建虛擬機時會先複製鏡像，再擴展到「儲存」中指定的容量；首次啟動時由 cloud-init 完成設定。原鏡像不會改變。';

  @override
  String get virtNoCloudImagesLibvirt =>
      '沒有可用的雲鏡像。請將 qcow2 或 raw 鏡像放入儲存池（可在「儲存」中上傳），並確保沒有虛擬機正在使用該鏡像。';

  @override
  String get virtNoCloudImagesPve =>
      '沒有可用的雲鏡像。請將 qcow2、raw 或 vmdk 鏡像上傳到內容類型包含「導入」（Import）的儲存中（需要 PVE 8.2 或更高版本）。';

  @override
  String get virtCreateWindowsTitle => 'Windows 11 需要 UEFI + TPM 2.0';

  @override
  String get virtCreateWindowsBody => '在上方選 UEFI 並開啟 TPM。';

  @override
  String get virtCreateWindowsNoTpm => '這台主機沒有軟體 TPM (swtpm)：安裝後才能為虛擬機器新增。';

  @override
  String virtCreateImageSize(String size) {
    return '映像有 $size：磁碟至少要這麼大。';
  }

  @override
  String get virtCreateImageMissing => '選擇一個雲端映像。';

  @override
  String get virtCreateIncomplete => '請先填寫所有橙色標記的項目。';

  @override
  String virtCreateOn(String host) {
    return '將在 $host 上建立';
  }

  @override
  String get virtCiTip => '創建一個帶 sudo 權限的賬戶，可使用密碼、SSH 密鑰或兩者登錄。';

  @override
  String get virtCiUserInvalid => '小寫字母、數字、_ 和 -，以字母或 _ 開頭';

  @override
  String get virtCiCredentialsMissing => '設定密碼或 SSH 金鑰。';

  @override
  String get virtCiHostnamePve => '主機名稱就是虛擬機器的名稱。';

  @override
  String get virtCiStatic => '靜態';

  @override
  String get virtCiAddressInvalid => '帶前綴的 IPv4 位址，如 10.0.0.5/24';

  @override
  String get virtCiGatewayInvalid => 'IPv4 位址，如 10.0.0.1';

  @override
  String get virtCiDnsFromDhcp => '留空：由 DHCP 提供';

  @override
  String get virtCiDnsInvalid => 'IP 位址，以空格或逗號分隔';

  @override
  String get virtCiSearch => '搜尋網域';

  @override
  String get virtCiSeedNote =>
      '設定會寫入一個小型 ISO 檔案，並作為光驅掛載；刪除虛擬機時也會刪除該檔案。密碼只保存哈希值。';

  @override
  String get virtCiNoToolTitle => '主機上沒有製作 cloud-init 資料的工具';

  @override
  String virtCiNoToolBody(String tools) {
    return '請在宿主機上安裝 $tools 中的任意一個工具。否則 cloud-init 無法生成設定，鏡像啟動後也不會有可登錄的賬戶。';
  }

  @override
  String get virtHwCloudInitNote => 'cloud-init 在首次啟動時讀取的資料，不是安裝媒體，這裡不能換片。';

  @override
  String get virtHwCdromLater => '執行中新增的光碟機在下次啟動時生效（SATA 和 IDE 不支援熱插拔）。';

  @override
  String virtCreateDiskKept(String size) {
    return '磁碟保持為映像本身的 $size，大於所選容量：磁碟不會被裁得比其中的系統還小。';
  }

  @override
  String get virtCiEditTip =>
      '設定此虛擬機的 cloud-init 設定，包括帶 sudo 權限的賬戶、登錄方式、主機名和地址。';

  @override
  String get virtCiForeignTitle => '這份 seed 包含本應用程式不寫入的設定';

  @override
  String get virtCiForeignBody =>
      '其他工具寫入的設定（例如軟件包、命令和其他賬戶）不會顯示在這裡。保存後，seed 將被替換為當前頁面中的設定。';

  @override
  String get virtCiPasswordKept => '已設定，留空則保持不變';

  @override
  String get virtCiRemovePassword => '移除密碼';

  @override
  String get virtCiRemovePasswordNote => '只能用 SSH 金鑰登入';

  @override
  String get virtCiKeysAdded =>
      '密鑰會添加到賬戶。從此處移除密鑰不會將其從系統中刪除，需另行刪除。更改使用者名稱會新建賬戶，原賬戶會保留。';

  @override
  String get virtCiEffectTitle => '下次啟動時生效';

  @override
  String get virtCiEffectLibvirt => '儲存會寫入一份新的 seed，並使用新的執行個體 ID。';

  @override
  String get virtCiEffectPve =>
      'PVE 會立即重寫 cloud-init 驅動器。實例 ID 根據這些設定生成，因此任何改動都會生成新的實例 ID。';

  @override
  String get virtCiNewInstance =>
      '下次啟動時，cloud-init 會把系統當作新的執行個體：重新設定主機名稱，帳戶不存在時建立它，設定密碼、新增金鑰，並重新寫入網路設定。它還會產生新的 SSH 主機金鑰，因此 SSH 用戶端會提示主機金鑰已變更。在那次啟動之前不會有任何變化。';

  @override
  String get virtCiSaved => '已儲存，下次啟動時生效。';

  @override
  String get virtSnapshotExternal => '不停機，僅磁碟';

  @override
  String get virtSnapshotExternalTip =>
      '虛擬機會繼續運行。每塊磁碟都會在所選儲存池中創建一個 qcow2 覆蓋層，虛擬機之後會繼續使用這條快照鏈。';

  @override
  String get virtSnapshotFormInternal => '內部（映像內）';

  @override
  String get virtSnapshotOverlayPool => '覆蓋層儲存池';

  @override
  String get virtSnapshotOverlayBeside => '各磁碟所在目錄';

  @override
  String get virtSnapshotExternalNoMemory => '外部快照不含記憶體：虛擬機器不會停機。';

  @override
  String get virtSnapshotChain => '磁碟鏈';

  @override
  String virtSnapshotChainDepth(String count) {
    return '$count 層';
  }

  @override
  String get virtSnapshotChainFile => '檔案';

  @override
  String get virtSnapshotChainActive => '目前使用';

  @override
  String get virtSnapshotChainBase => '基礎映像';

  @override
  String get virtSnapshotNoSupport => '虛擬機器的儲存不支援快照，無法建立。';

  @override
  String get virtSnapshotRevertChain =>
      '恢復鏈中的快照會將運行中的覆蓋層合併進鏡像，並使此後創建的快照無法使用。只能恢復到最新的快照。';

  @override
  String get virtSnapshotRevertHasChildren => '後面還有快照時不可恢復。';

  @override
  String get virtSnapshotDiff => '與現在的不同';

  @override
  String get virtSnapshotDiffNone => '自該快照以來設定沒有變化。';

  @override
  String get virtSnapshotDiffShow => '與現在比較';

  @override
  String get virtSnapshotDiffGroupCpu => '處理器';

  @override
  String get virtSnapshotDiffGroupMemory => '記憶體';

  @override
  String get virtSnapshotDiffGroupDisks => '磁碟';

  @override
  String get virtSnapshotDiffGroupNic => '網卡';

  @override
  String get virtSnapshotDiffGroupFirmware => '韌體';

  @override
  String get virtSnapshotDiffGroupBoot => '啟動';

  @override
  String get virtSnapshotDiffGroupOther => '其他';

  @override
  String virtSnapshotDiffValue(String after, String before) {
    return '$before → $after';
  }

  @override
  String get virtSnapshotDiffRemoved => '已移除';

  @override
  String get virtSnapshotDiffAdded => '已新增';

  @override
  String virtSnapshotDiffAsk(String snapshot) {
    return '恢復到 $snapshot 會改變：';
  }

  @override
  String virtSnapshotDiffHost(String error) {
    return '主機無法說明差異：$error';
  }

  @override
  String virtSnapshotExternalExists(String count) {
    return '虛擬機器已在 $count 層鏈上，該快照會再增加一層。';
  }

  @override
  String get virtToTemplate => '轉為範本';

  @override
  String get virtToTemplateNote => '範本無法啟動，也無法還原為虛擬機器。其磁碟成為基礎映像，連結複製正是共享它。';

  @override
  String virtToTemplateConfirm(String name) {
    return '將 $name 轉為範本？';
  }

  @override
  String get virtToTemplateIrreversible => '此操作無法復原：範本無法還原為虛擬機器。';

  @override
  String get virtToTemplateStopped => '請先關機。';

  @override
  String get virtToTemplateSnapshots => '含快照的虛擬機器無法轉為範本。';

  @override
  String virtTemplateCreated(String name) {
    return '$name 現在是範本';
  }

  @override
  String get virtTemplateTip => '範本只有在複製後才能執行。';

  @override
  String get virtCloneStorageSame => '與來源相同';

  @override
  String get virtCloneNodeSame => '與來源相同';

  @override
  String get virtCloneStorageContent => '該儲存不存放虛擬機器磁碟。';

  @override
  String get virtCloneStorageShared => '複製到其他節點需要共享儲存。';

  @override
  String get virtCloneNodeUnknown => '該主機沒有此節點。';

  @override
  String get virtCloneLinkedTarget => '連結複製共享範本的磁碟，因此不能指定儲存或節點。';

  @override
  String get virtBackupJobs => '備份工作';

  @override
  String get virtBackupJobsNone => '沒有排程備份工作。新增一個即可依排程備份虛擬機器。';

  @override
  String get virtBackupJobNew => '新增工作';

  @override
  String get virtBackupJobRun => '立即執行';

  @override
  String get virtBackupJobRunAsk => '立即啟動該備份工作？';

  @override
  String virtBackupJobDeleteAsk(String id) {
    return '刪除備份工作 $id？已產生的備份會保留。';
  }

  @override
  String get virtBackupJobSaved => '工作已儲存';

  @override
  String get virtBackupJobDeleted => '工作已刪除';

  @override
  String get virtBackupJobStarted => '備份工作已啟動';

  @override
  String get virtBackupSchedule => '時間表';

  @override
  String get virtBackupScheduleHelp =>
      'systemd 日曆事件的子集：02:30、mon..fri 02:30、sat 03:00、daily、hourly、*/15。';

  @override
  String get virtBackupScheduleInvalid => '主機不接受該時間表。';

  @override
  String virtBackupScheduleNext(String times) {
    return '接下來執行：$times';
  }

  @override
  String get virtBackupSelection => '虛擬機器';

  @override
  String get virtBackupSelectionAll => '所有虛擬機器';

  @override
  String get virtBackupSelectionList => '選定的虛擬機器';

  @override
  String get virtBackupSelectionNone => '請至少選擇一台虛擬機器。';

  @override
  String get virtBackupMail => '通知';

  @override
  String get virtBackupNotesTemplate => '備份備註';

  @override
  String virtBackupNotesTemplateTip(String vars) {
    return '備註會加到該工作產生的每個備份上。其中的 $vars 會被替換為實際值。';
  }

  @override
  String get virtBackupPrune => '保留';

  @override
  String get virtBackupPruneTip =>
      'PVE 的保留選項，例如 keep-last=7,keep-daily=4。留空則用儲存或節點自身的設定。';

  @override
  String get virtBackupJobNode => '節點';

  @override
  String get virtBackupJobNodeAny => '所有節點';

  @override
  String get virtBackupEnabled => '啟用';

  @override
  String get virtBackupOptions => '選項';

  @override
  String get virtBackupProtect => '保護';

  @override
  String get virtBackupProtectTip => '受保護的備份不會被保留策略清理，在取消保護前也無法刪除。';

  @override
  String get virtBackupEditNotes => '備註';

  @override
  String get virtBackupSaveNotes => '儲存';

  @override
  String get virtBackupEdited => '備份已更新';

  @override
  String get virtBackupRestoreStorage => '還原到儲存';

  @override
  String get virtBackupRestoreStorageSame => '與備份一致';

  @override
  String get virtCloneStorageMissing => '該節點上沒有存放虛擬機器磁碟的儲存。';

  @override
  String get virtBackupCompress => '壓縮';

  @override
  String get virtBackupUnprotect => '取消保護';

  @override
  String get virtBackupModeStops => 'suspend 和 stop 會在複製期間中斷執行中的虛擬機器。';

  @override
  String get virtBackupScheduleValidate => '向主機校驗';

  @override
  String virtBackupSelected(int count) {
    return '已選 $count 台';
  }

  @override
  String get virtBackupExcludeTip => '該節點上的所有虛擬機器都會備份。關閉某個即可排除它。';

  @override
  String virtNetEditAsk(int count) {
    return '重啟前，當前運行中的網絡不會改變。重啟會中斷網絡上的 $count 臺虛擬機。';
  }

  @override
  String get virtNetEditAskNoGuest => '重啟前，當前運行中的網絡不會改變。';

  @override
  String get virtNetEditRestart => '立即重新啟動以生效';

  @override
  String get virtNetEditRestartNote => '重新啟動期間其上的虛擬機器將斷網。';

  @override
  String get virtNetEditPending => '設定中已有變更，執行中的網路尚未生效。';

  @override
  String get virtNetRestart => '重新啟動';

  @override
  String virtNetRestartAsk(String name, int count) {
    return '重新啟動 $name？其上的 $count 台虛擬機器將斷網，直到它重新啟動。';
  }

  @override
  String virtNetRestartAskNone(String name) {
    return '重新啟動 $name？其上沒有虛擬機器。';
  }

  @override
  String get virtNetHosts => '靜態位址';

  @override
  String get virtNetHostAdd => '新增位址';

  @override
  String get virtNetHostMac => 'MAC';

  @override
  String get virtNetHostIp => '位址';

  @override
  String get virtNetHostName => '名稱（選填）';

  @override
  String get virtNetHostEmpty =>
      '尚未為任何 MAC 地址分配固定 IP；所有虛擬機都會從 DHCP 地址範圍中獲取 IP。';

  @override
  String get virtNetHostOthers => '其餘虛擬機器都從 DHCP 範圍中取得位址。';

  @override
  String get virtNetHostInvalid => '主機系統會拒絕的 MAC、位址或名稱，或同一個 MAC 出現兩次。';

  @override
  String get virtNetManagementIface => '此介面承載主機系統本身的位址。編輯或套用它會中斷主機系統的連線。';

  @override
  String get virtNetManagementTip => '此接口承載宿主機的管理流量，或是管理接口的下層接口；App不會修改它。';

  @override
  String get virtNetPhysicalTip => '實體介面屬於主機本身：應用程式只編輯網橋。';

  @override
  String get virtNetVlanAware => 'VLAN 感知';

  @override
  String get virtCiExpire => '密碼過期';

  @override
  String get virtCiExpireNote =>
      '首次以該密碼登入時必須設定新密碼。僅 libvirt 支援：PVE 固定寫入 \"expire: false\"，沒有對應選項。';

  @override
  String get virtCiSearchHint => 'lab.example dev.lab.example';

  @override
  String get virtCiSearchTip => '可填多個，以空格分隔；resolv.conf 只保留前幾個。';

  @override
  String virtCiNicsTip(int count) {
    return 'seed 的 network-config 中有 $count 張網路卡；表單編輯第一張。';
  }

  @override
  String get virtUsbByVendor => '依廠商與產品';

  @override
  String get virtUsbByAddress => '依位址';

  @override
  String get virtUsbAddressTip =>
      '裝置跟隨此位址：插在該處的裝置會交給虛擬機器。libvirt 以匯流排與裝置編號標識 USB hostdev。';

  @override
  String virtUsbPortNote(int bus, String port) {
    return '匯流排 $bus · 連接埠 $port';
  }

  @override
  String get virtSbUnsupported =>
      '主機系統的韌體描述檔中沒有帶已註冊金鑰的 Secure Boot 韌體，開啟後虛擬機器無法啟動。';

  @override
  String get virtCreateSecureBoot => '安全啟動';

  @override
  String get virtCreateSecureBootNote => '只引導已簽署的核心與引導程式。';

  @override
  String virtUsbAddressNote(int bus, int device) {
    return '匯流排 $bus · 裝置編號 $device';
  }

  @override
  String get virtHwRevertPendingTitle => '丟棄待生效的變更';

  @override
  String virtHwRevertPendingBody(String name) {
    return '$name 將回到正在執行的狀態：以執行中的定義重新寫入設定，下次啟動得到的與這次完全相同。其 NVRAM 檔案與韌體保持不變。';
  }

  @override
  String virtHwRevertAllAsk(String name) {
    return '丟棄 $name 所有等待下次啟動的變更？';
  }

  @override
  String get virtBackupPlanNew => '新增計畫';

  @override
  String get virtBackupPlanNewTip => '只備份這台虛擬機器的定時計畫。';

  @override
  String virtBackupPlanOthers(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '還備份另外 $count 台虛擬機器',
      zero: '沒有其他虛擬機器',
    );
    return '$_temp0';
  }

  @override
  String get reduceMotion => '減少動態效果';

  @override
  String get copyLink => '複製連結';

  @override
  String funcNeedsAgentHttps(String func) {
    return '$func 需要透過 HTTPS 連線至此 Monitor；或者，在 Monitor 和本 App 中都允許使用 HTTP。';
  }

  @override
  String get monitorAccess => '存取';

  @override
  String get monitorChangePassword => '變更密碼';

  @override
  String get monitorNewPassword => '新密碼';

  @override
  String get monitorCurrentPassword => '你目前的密碼';

  @override
  String get monitorPasswordTooShort => '至少 8 個字元';

  @override
  String get monitorPasswordMismatch => '兩次輸入的密碼不一致';

  @override
  String get monitorErrReauth => '密碼錯誤。';

  @override
  String get monitorPasswordNotSaved =>
      'Monitor 上的密碼已修改，但 App 未能儲存新密碼。請在這台伺服器的設定中更新 Monitor 密碼。';

  @override
  String get firewall => '防火牆';

  @override
  String get firewallLinuxOnly => '防火牆管理支援裝有 ufw 或 firewalld 的 Linux 伺服器。';

  @override
  String get firewallNeedsRoot => '讀取防火牆規則需要 root 權限。請輸入 sudo 密碼以繼續。';

  @override
  String get firewallIncoming => '入站';

  @override
  String get firewallOutgoing => '出站';

  @override
  String get firewallRouted => '轉送';

  @override
  String get firewallDefaultPolicy => '預設策略';

  @override
  String get firewallLogging => '日誌';

  @override
  String get firewallRules => '規則';

  @override
  String get firewallRule => '規則';

  @override
  String get firewallAddRule => '新增規則';

  @override
  String get firewallAnywhere => '任意';

  @override
  String firewallFromFmt(String source) {
    return '來自 $source';
  }

  @override
  String get firewallFrom => '來源';

  @override
  String get firewallTo => '目標';

  @override
  String get firewallProtocol => '協定';

  @override
  String get firewallInterface => '網路介面';

  @override
  String get firewallComment => '備註';

  @override
  String get firewallAppProfile => '應用設定檔';

  @override
  String get firewallPrepend => '置於所有規則之前';

  @override
  String get firewallIpv6Off => 'IPv6 已關閉（IPV6=no），不載入 v6 規則。';

  @override
  String get firewallReload => '重新載入';

  @override
  String get firewallNothingMatched => '請填寫連接埠、應用設定檔、位址或網路介面。';

  @override
  String get firewallInvalidPort => '連接埠無效。格式如 22、80,443 或 6000:6010。';

  @override
  String get firewallTooManyPorts => '最多 15 個連接埠，一個範圍計為 2 個。';

  @override
  String get firewallPortsNeedProtocol => '連接埠列表或範圍需要指定 tcp 或 udp。';

  @override
  String get firewallInvalidAddress => '位址無效。請填寫 IP 位址或網段，例如 192.168.1.0/24。';

  @override
  String get firewallMixedIpVersions => '來源與目標必須同為 IPv4 或同為 IPv6。';

  @override
  String get firewallInvalidInterface => '網路介面名稱無效。';

  @override
  String get firewallInvalidComment => '備註不能包含 \' 或換行。';

  @override
  String get firewallInvalidProtocol => '不支援的協定。';

  @override
  String get firewallInterfaceIn => '入站網路介面';

  @override
  String get firewallInterfaceOut => '出站網路介面';

  @override
  String get firewallSourcePort => '來源連接埠';

  @override
  String get firewallMoreOptions => '更多選項';

  @override
  String get firewallNoneInstalled =>
      '此伺服器未安裝 ufw 或 firewalld。可用系統的套件管理員安裝其中一個，例如 `apt install ufw` 或 `dnf install firewalld`。';

  @override
  String get firewallKeepAccess => '先保持本 App 使用的連接埠開放';

  @override
  String firewallWillRefuseFmt(String access) {
    return '$access：本 App 的新連線將被拒絕。目前的連線在中斷前不受影響。';
  }

  @override
  String firewallMayRefuseFmt(String access) {
    return '$access：本 App 的新連線可能會被拒絕，具體取決於連線的來源 IP 或入站網絡接口；本 App 無法預先判斷。';
  }

  @override
  String firewallRateLimitedFmt(String access) {
    return '$access：連線將被限速。同一位址 30 秒內建立 6 個以上連線會被拒絕，本 App 可能達到這個頻率。';
  }

  @override
  String get firewallConflict =>
      'ufw 和 firewalld 同時開啟。兩者都會寫入核心規則，最後載入的一方決定放行什麼。';

  @override
  String get firewallDefaultZone => '預設 zone';

  @override
  String get firewallZone => '區域';

  @override
  String get firewallTarget => '目標原則';

  @override
  String get firewallMasquerade => 'IP 偽裝';

  @override
  String get firewallServices => '服務';

  @override
  String get firewallPorts => '連接埠';

  @override
  String get firewallSources => '來源';

  @override
  String get firewallInterfaces => '網路介面';

  @override
  String get firewallRichRules => '富規則';

  @override
  String get firewallForwardPorts => '連接埠轉送';

  @override
  String get firewallRuntimeOnly => '僅 runtime';

  @override
  String get firewallPermanentOnly => '僅 permanent';

  @override
  String get firewallThisConnection => '目前連線';

  @override
  String get firewallDefaultTag => '預設';

  @override
  String get firewallDrift => '目前生效的設定與已儲存的不一致。reload 或重新開機後將改為已儲存的設定。';

  @override
  String firewallDriftLockoutFmt(String access) {
    return 'reload 或重新開機後，$access 將被拒絕：已儲存的設定沒有放行它。';
  }

  @override
  String get firewallSaveRuntime => '儲存為 permanent';

  @override
  String get firewallReloadLoses => '未儲存為 permanent 的變更將遺失。';

  @override
  String get firewallPanic => 'panic 模式已開啟：所有封包都會被丟棄。';

  @override
  String get firewallPanicOff => '關閉 panic 模式';

  @override
  String get firewallStoppedNote => 'firewalld 已停止。變更會儲存，啟動後生效。';

  @override
  String get firewallInvalidSource =>
      '來源無效。請填寫位址、網段（如 192.168.1.0/24）、ipset:名稱 或 MAC 位址。';

  @override
  String get firewallInvalidRichRule => 'rich rule 必須以 \"rule\" 開頭，且只能有一行。';

  @override
  String get firewallInvalidForwardPort =>
      '格式為 port=80:proto=tcp:toport=8080，需包含 toport、toaddr 或兩者。';

  @override
  String get virtCreateVmidInvalid => 'VMID 須介於 100 到 999999999。';

  @override
  String get virtCreateNodeOffline => '該節點不在線上。';

  @override
  String get virtCreateMediaMissing => '此主機上沒有該安裝媒體。';

  @override
  String get virtCreateNetworkMissing => '新的虛擬機無法使用該網路。';

  @override
  String get virtCreateNotOffered => '此主機不為新 VM 提供該選項。';

  @override
  String get virtCreateSecureBootNeedsUefi => 'Secure Boot 需要 UEFI。';

  @override
  String get virtGuestNotStopped => '請先關機。';

  @override
  String get virtGuestIsTemplate => '它已經是範本。';

  @override
  String get virtCreateImageBigger => '映像比磁碟大：磁碟至少要和映像一樣大。';

  @override
  String get virtBackupIssueStorage => '該儲存在此節點上不存放備份。';

  @override
  String get virtBackupIssueOption => '不是 PVE 接受的模式或壓縮方式。';

  @override
  String get virtBackupIssueNodeOffline => '此工作的節點不在線上。';

  @override
  String get programWaiting => '等待你的操作';

  @override
  String get programWaitingPermission => '等待你批准';

  @override
  String get programWaitingQuestion => '等待你回答';

  @override
  String get programWaitingAuth => '等待你登錄';

  @override
  String get programStatus => '程式狀態';

  @override
  String get programIdle => '閒置';

  @override
  String get programThisShell => '此 shell';

  @override
  String get programProgress => '進度';

  @override
  String get programCommandRunning => '命令正在執行';

  @override
  String get programCommandSucceeded => '上一個命令已成功';

  @override
  String programCommandFailed(int code) {
    return '上一個命令以結束碼 $code 結束';
  }

  @override
  String get programStatusAlerts => '程式需要您時通知';

  @override
  String get programStatusAlertsTip =>
      '對於目前不可見的終端：程式回報正在等待您、已完成或失敗時（OSC 7501、OSC 9;4），或執行至少 30 秒的命令結束時（OSC 133）通知您。';

  @override
  String get termLineHeight => '行高';

  @override
  String get termLineHeightTip =>
      '終端機一行所佔的空間，以字型大小的倍數表示，範圍為 1.0 到 2.0。與字型大小一樣，這會影響可顯示的行數。';

  @override
  String get termFontTip =>
      '未選擇字型檔案時，終端機會使用系統等寬字型；對於缺少的字形，則使用包含 CJK 和 emoji 字形的字型。';

  @override
  String get termPalette => '調色盤';

  @override
  String get termPaletteLight => '亮色調色盤';

  @override
  String get termPaletteDark => '暗色調色盤';

  @override
  String get termPaletteTip =>
      '支援匯入 Windows Terminal、iTerm2 或 ServerBox JSON 調色盤，不受主題包（.fsbt）影響。';

  @override
  String get termPaletteApplyBoth => '同步到亮暗雙槽';

  @override
  String termPaletteShowAll(int count) {
    return '展開全部（$count）';
  }

  @override
  String get termPaletteCollapse => '收合';

  @override
  String get termPaletteDragHere => '拖到此處';

  @override
  String get termPaletteFileTooLarge => '調色盤檔案過大。';

  @override
  String termPaletteLimitReached(int max) {
    return '已達到自訂調色盤上限（$max 個），請先刪除一個現有自訂調色盤。';
  }

  @override
  String get termPaletteEmptyFile => '調色盤檔案為空。';

  @override
  String get termPaletteBinaryUnsupported =>
      '此檔案不是 UTF-8 文字，暫不支援二進位 .itermcolors 檔案；請匯出為 XML .itermcolors 或 JSON。';

  @override
  String get termPaletteUnsupportedFormat =>
      '不是有效的 ServerBox 終端機調色盤、Windows Terminal 配色方案或 iTerm2 配色檔案。';

  @override
  String termPaletteUnsupportedVersion(String version) {
    return '不支援的調色盤版本（$version）。';
  }

  @override
  String get termPaletteMissingLightDark =>
      'ServerBox 調色盤必須同時包含 dark 與 light 配色表。';

  @override
  String get termPaletteNoWtSchemes => '此檔案中沒有有效的 Windows Terminal 配色方案。';

  @override
  String termPaletteInvalidColor(String key) {
    return '缺少或無效的顏色 \"$key\"。';
  }

  @override
  String termPaletteUnsupportedColorSpace(String space) {
    return '不支援的 iTerm2 色彩空間 \"$space\"，僅支援 sRGB 與 Calibrated。';
  }

  @override
  String get termFollowAppBg => '跟隨應用主題背景';

  @override
  String get termFollowAppBgTip => '終端機與應用的亮暗模式一致時，使用應用主題背景色取代調色盤自帶背景色。';

  @override
  String get netSpeed => '網速';

  @override
  String get inRange => '區間內';

  @override
  String threadsFmt(int count) {
    return '$count 個執行緒';
  }

  @override
  String get workspace => '工作區';

  @override
  String get workspaceTroubleshoot => '排查';

  @override
  String workspaceNotConnected(String server) {
    return '$server 未連線';
  }

  @override
  String get workspaceConnectHint => '這台伺服器設定為啟動時不自動連線。';

  @override
  String workspaceAllTabs(int count) {
    return '全部分頁（$count）';
  }

  @override
  String get workspaceAsleep => '未連線';

  @override
  String workspaceClosed(String what) {
    return '已關閉 $what';
  }

  @override
  String get workspaceClosePane => '關閉區塊';

  @override
  String get workspaceClosePaneHint => '關閉其中全部分頁，可以復原';

  @override
  String get workspaceDropLeft => '左側';

  @override
  String get workspaceDropRight => '右側';

  @override
  String get workspaceDropTop => '上方';

  @override
  String get workspaceDropBottom => '下方';

  @override
  String get workspaceDropMerge => '併入這個區塊';

  @override
  String get workspaceEmpty => '空工作區';

  @override
  String get workspaceEmptyTemplate => '空工作區沒有可儲存的版面配置';

  @override
  String workspaceFromTemplate(String template, String server) {
    return '已依範本「$template」新增工作區，伺服器：$server';
  }

  @override
  String get workspaceHidden => '隱藏';

  @override
  String get workspaceMaximize => '最大化';

  @override
  String workspaceMaximized(int pane, int hidden) {
    return '區塊 $pane 已最大化，其餘 $hidden 個已隱藏';
  }

  @override
  String workspaceMaximizeHint(String keys) {
    return '$keys，也可按兩下分頁列';
  }

  @override
  String get workspaceNewEmpty => '新增空工作區';

  @override
  String get workspaceNewPane => '新區塊';

  @override
  String get workspaceNewTab => '新分頁';

  @override
  String get workspaceNewTabFocused => '新分頁 · 放入焦點區塊';

  @override
  String get workspaceNoMatch => '沒有符合的結果';

  @override
  String get workspaceNothingToReopen => '沒有可以重新開啟的分頁';

  @override
  String workspacePane(int index) {
    return '區塊 $index';
  }

  @override
  String get workspacePaneActions => '區塊操作';

  @override
  String workspacePaneCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 個區塊',
    );
    return '$_temp0';
  }

  @override
  String get workspacePanes => '區塊列表';

  @override
  String workspacePanesHead(String workspace) {
    return '$workspace · 同時顯示兩個區塊，點按的區塊成為焦點';
  }

  @override
  String workspacePaneTabs(int index) {
    return '區塊 $index 的分頁';
  }

  @override
  String workspacePickView(String server) {
    return '新分頁 · $server · 選擇介面';
  }

  @override
  String get workspaceQuickOpen => '快速開啟';

  @override
  String get workspaceQuickOpenHead => '快速開啟 · Enter 開啟第一項';

  @override
  String get workspaceQuickOpenHint => '伺服器、介面、分頁或工作區，例如 db docker';

  @override
  String get workspaceRestore => '還原';

  @override
  String get workspaceSaveTemplate => '將目前版面配置儲存為範本';

  @override
  String get workspaceSeamTip => '拖曳調整大小，按兩下恢復均分';

  @override
  String get workspaceSplitDown => '向下分割';

  @override
  String get workspaceSplitRight => '向右分割';

  @override
  String get workspaceSwitchTo => '切換到';

  @override
  String get workspaceSwitchWorkspace => '切換工作區';

  @override
  String workspaceSyncBar(int count) {
    return '同步輸入：鍵入內容會傳送到本工作區的 $count 個終端機';
  }

  @override
  String get workspaceSyncOff => '關閉同步輸入';

  @override
  String get workspaceSyncOn => '同步輸入到所有終端機';

  @override
  String get workspaceSyncOnToast => '同步輸入已開啟：在任一終端機鍵入，會傳送到本工作區的全部終端機';

  @override
  String get workspaceSyncOffToast => '同步輸入已關閉';

  @override
  String workspaceTemplateOf(String workspace) {
    return '$workspace 的版面配置';
  }

  @override
  String workspaceTemplateSaved(String name) {
    return '已儲存範本「$name」';
  }

  @override
  String get workspaceTemplatesHead => '版面配置範本 · 依目前區塊的伺服器新增工作區';

  @override
  String get workspaceMoveTo => '移到工作區';

  @override
  String workspaceMoved(String server, String workspace) {
    return '終端機 $server 已移到「$workspace」，連線保持';
  }

  @override
  String get workspaceNew => '新工作區';

  @override
  String get workspaceIntoFocused => '放入焦點區塊';

  @override
  String get keybindings => '快速鍵';

  @override
  String get kbSearchHint => '搜尋命令、按鍵或生效範圍';

  @override
  String get kbOnlyModified => '僅顯示已修改';

  @override
  String get kbResetAll => '全部恢復預設';

  @override
  String get kbResetAllAsk => '將這個平台的全部快速鍵恢復預設？';

  @override
  String get kbResetDone => '已恢復預設快速鍵';

  @override
  String get kbResetOne => '恢復預設';

  @override
  String get kbUnassigned => '未指派';

  @override
  String get kbFixed => '固定';

  @override
  String get kbModified => '已修改';

  @override
  String get kbDefault => '預設';

  @override
  String get kbFixedHint => '這一組按鍵不能修改';

  @override
  String get kbNote =>
      '工作區快捷鍵只在工作區中生效；全域快捷鍵（例如開啟設定）在各頁面都生效。在其他終端頁面中，工作區、設定頁面和伺服器分頁對應的快捷鍵會傳給 shell，因為這些操作在此處無法使用。複製、貼上和全選不屬於可設定的快捷鍵。';

  @override
  String kbCurrent(String keys, String scope) {
    return '目前：$keys · 生效範圍：$scope';
  }

  @override
  String get kbPress => '按下組合鍵';

  @override
  String get kbRecordHint => 'Enter 確認，Esc 取消。焦點離開後，點按上方的框再按。';

  @override
  String kbConflict(String name, String scope) {
    return '與「$name」衝突（$scope）';
  }

  @override
  String get kbConflictNote => '確認後，衝突命令的這個組合會被移除。';

  @override
  String get kbRemove => '移除快速鍵';

  @override
  String kbChanged(String name, String keys) {
    return '「$name」改為 $keys';
  }

  @override
  String get kbScopeGlobal => '全域';

  @override
  String get kbScopeSettings => '設定頁';

  @override
  String get kbScopeServerTab => '伺服器分頁';

  @override
  String get kbWsSplitRight => '工作區：向右分割';

  @override
  String get kbWsSplitDown => '工作區：向下分割';

  @override
  String get kbWsFocusLeft => '工作區：焦點移到左側區塊';

  @override
  String get kbWsFocusRight => '工作區：焦點移到右側區塊';

  @override
  String get kbWsFocusUp => '工作區：焦點移到上方區塊';

  @override
  String get kbWsFocusDown => '工作區：焦點移到下方區塊';

  @override
  String get kbWsNewTab => '工作區：新分頁';

  @override
  String get kbWsCloseTab => '工作區：關閉分頁';

  @override
  String get kbWsNextTab => '工作區：下一個分頁';

  @override
  String get kbWsPrevTab => '工作區：上一個分頁';

  @override
  String get kbWsTabs => '工作區：目前區塊的分頁列表';

  @override
  String get kbWsReopenTab => '工作區：重新開啟已關閉的分頁';

  @override
  String get kbWsMaximize => '工作區：最大化或還原區塊';

  @override
  String get kbWsSync => '工作區：同步輸入到所有終端機';

  @override
  String get kbWsQuickOpen => '工作區：快速開啟';

  @override
  String get kbWsSwitcher => '工作區：切換工作區';

  @override
  String get kbHomeTab => '主頁：切換到第 1–9 個分頁';

  @override
  String get kbAppSettings => '開啟設定';

  @override
  String get kbSettingsSearch => '設定：搜尋';

  @override
  String get kbServerPrev => '伺服器：上一台';

  @override
  String get kbServerNext => '伺服器：下一台';

  @override
  String get kbServerList => '伺服器：伺服器列表';

  @override
  String get kbServerClose => '伺服器：關閉詳情';

  @override
  String get storageTitle => '儲存空間';

  @override
  String get storageLinuxOnly => '儲存管理目前僅支援 Linux 伺服器。';

  @override
  String get storageDisks => '磁碟';

  @override
  String get storageRaid => 'RAID';

  @override
  String get storagePools => 'ZFS 儲存池';

  @override
  String get storageNoFilesystem => '無檔案系統';

  @override
  String storageUsage(Object total, Object used) {
    return '已用 $used / $total';
  }

  @override
  String storageFree(Object size) {
    return '$size 可用';
  }

  @override
  String get storageBusyMounted => '使用中';

  @override
  String get storageBusySwap => '交換空間';

  @override
  String get storageBusyRaid => '屬於陣列';

  @override
  String get storageBusyPool => '屬於儲存池';

  @override
  String get storageBusyVolume => '承載卷';

  @override
  String get storageBusyReadOnly => '唯讀';

  @override
  String get storageBusySystem => '系統分割區';

  @override
  String get storageSystemMount => '系統正在使用此掛載點，不能卸載。';

  @override
  String get storageNotMounted => '該位置已沒有掛載。';

  @override
  String get storageMount => '掛載';

  @override
  String get storageUnmount => '卸載';

  @override
  String get storageFormat => '格式化';

  @override
  String get storageInitialize => '初始化';

  @override
  String get storageSmartTest => 'SMART 自我檢測';

  @override
  String get storageFilesystem => '檔案系統';

  @override
  String get storageLabel => '標籤';

  @override
  String get storageMountpoint => '掛載點';

  @override
  String get storageMountPersist => '每次開機自動掛載（/etc/fstab）';

  @override
  String get storageMountOwn => '授權 ServerBox 寫入（用於備份）';

  @override
  String get storageName => '名稱';

  @override
  String get storageLevel => '等級';

  @override
  String get storageLayout => '配置';

  @override
  String storagePickDevices(Object count) {
    return '至少選擇 $count 個裝置。裝置上的資料會遺失。';
  }

  @override
  String get storageCreateRaid => '建立陣列';

  @override
  String storageCreateRaidBody(Object devices, Object level, Object name) {
    return '用 $devices 建立 /dev/$name（RAID $level）。裝置上的資料會全部遺失。';
  }

  @override
  String get storageCreatePool => '建立儲存池';

  @override
  String storageCreatePoolBody(Object devices, Object layout, Object name) {
    return '用 $devices 建立儲存池 $name（$layout）。裝置上的資料會全部遺失。';
  }

  @override
  String storageFormatBody(Object device) {
    return '在 $device 上建立新的檔案系統。上面的資料會全部遺失。';
  }

  @override
  String storageInitializeBody(Object device) {
    return '清空 $device，並建立一個佔滿整個磁碟的分割區。上面的資料會全部遺失。';
  }

  @override
  String storageMountBody(Object device, Object mountpoint) {
    return '將 $device 掛載到 $mountpoint。';
  }

  @override
  String storageUnmountBody(Object mountpoint) {
    return '卸載 $mountpoint，並不再開機自動掛載。';
  }

  @override
  String storageSmartTestBody(Object device) {
    return '在 $device 上啟動簡短自我檢測，需要幾分鐘；進度和結果會顯示在這裡。';
  }

  @override
  String get storageAddMember => '新增磁碟';

  @override
  String storageAddMemberBody(Object array, Object device) {
    return '將 $device 加入 /dev/$array：取代故障成員，或作為熱備援。上面的資料會遺失。';
  }

  @override
  String get storageRemoveMember => '移除';

  @override
  String storageRemoveMemberBody(Object array, Object device) {
    return '將 $device 標記為故障並從 /dev/$array 移除。陣列會繼續運作；如果它是運作中的成員，陣列會降級。';
  }

  @override
  String get storageDeleteRaid => '刪除陣列';

  @override
  String storageDeleteRaidBody(Object array) {
    return '停止 /dev/$array 並清除成員上的 RAID 標記。其中的資料會遺失。';
  }

  @override
  String get storageDestroyPool => '銷毀儲存池';

  @override
  String storageDestroyPoolBody(Object name) {
    return '銷毀儲存池 $name 及其中的所有資料。';
  }

  @override
  String get storageScrub => '資料清理';

  @override
  String storageScrubBody(Object name) {
    return '讀取儲存池 $name 的全部資料並修復可修復的錯誤，在背景執行。';
  }

  @override
  String get storageState => '狀態';

  @override
  String get storageHealthy => '正常';

  @override
  String get storageDegraded => '已降級';

  @override
  String storageSync(Object action) {
    return '同步（$action）';
  }

  @override
  String get storageFaulty => '故障';

  @override
  String get storageSpare => '熱備援';

  @override
  String get storageActive => '運作中';

  @override
  String get storageScan => '上次掃描';

  @override
  String storageErrors(Object count) {
    return '$count 個錯誤';
  }

  @override
  String get storageNoDisks => '沒有磁碟';

  @override
  String get storageNoArrays => '沒有陣列';

  @override
  String get storageNoPools => '沒有儲存池';

  @override
  String get storageNoMdadm => '未安裝 mdadm，無法在此建立或修改陣列。';

  @override
  String get storageNoZfs => '未安裝 ZFS（zfsutils）。';

  @override
  String storageTypeToConfirm(Object word) {
    return '輸入 $word 以確認';
  }

  @override
  String get storageConfirmationMismatch => '輸入的確認內容不相符。';

  @override
  String storageInUse(Object device) {
    return '$device 正在使用中。';
  }

  @override
  String get storageHealthRead => '讀取磁碟健康狀態';

  @override
  String get storageHealthWearing => '有損耗';

  @override
  String get storageHealthFailing => '故障';

  @override
  String get storageHealthAsleep => '休眠中';

  @override
  String get storageHealthUnsupported => '無 SMART';

  @override
  String storageTemperature(Object value) {
    return '$value °C';
  }

  @override
  String storagePowerOn(Object hours) {
    return '通電 $hours 小時';
  }

  @override
  String storageBadSectors(Object count) {
    return '$count 個壞扇區';
  }

  @override
  String storageTesting(Object percent) {
    return '自我檢測中：剩餘 $percent%';
  }

  @override
  String get storageGrowPartition => '擴充分割區';

  @override
  String storageGrowPartitionBody(Object device) {
    return '將 $device 擴充至後方的可用空間。之後再擴充檔案系統。';
  }

  @override
  String get storageEncrypt => '加密（LUKS）';

  @override
  String get storagePassphrase => '密語';

  @override
  String get storagePassphraseAgain => '再次輸入';

  @override
  String get storagePassphraseHint => '至少 8 個字元。沒有密語就無法讀取資料，請妥善保管。';

  @override
  String get storageInvalidPassphrase => '密語必須是單行且介於 8 到 512 個字元。';

  @override
  String get storagePassphrasesDiffer => '兩次密語不相符。';

  @override
  String get storageEncrypted => '已加密';

  @override
  String get storageLocked => '已鎖定';

  @override
  String get storageUnlock => '解鎖';

  @override
  String storageUnlockBody(Object device) {
    return '使用密語開啟 $device。';
  }

  @override
  String get storageLock => '鎖定';

  @override
  String storageLockBody(Object device) {
    return '關閉 $device。必須先卸載其檔案系統。';
  }

  @override
  String get storageReplace => '取代';

  @override
  String storageReplaceBody(Object name, Object old, Object replacement) {
    return '以 $replacement 取代儲存池 $name 中的 $old。儲存池會將資料複製到新裝置，$replacement 的內容將會遺失。';
  }

  @override
  String get storageAttach => '鏡像';

  @override
  String storageAttachBody(Object existing, Object replacement) {
    return '將 $existing 鏡像至 $replacement。$replacement 的內容將會遺失。';
  }

  @override
  String get storageAddSpare => '新增備援裝置';

  @override
  String storageAddSpareBody(Object devices, Object name) {
    return '將 $devices 作為備援裝置加入儲存池 $name。裝置中的資料將會遺失。';
  }

  @override
  String get storageRemoveDevice => '移除';

  @override
  String storageRemoveDeviceBody(Object device, Object name) {
    return '將 $device 從儲存池 $name 移除。';
  }

  @override
  String get storageOnline => '恢復上線';

  @override
  String storageOnlineBody(Object device, Object name) {
    return '將 $device 加回儲存池 $name，並擴充至整顆磁碟。';
  }

  @override
  String get storageDetails => '詳細資料';

  @override
  String get storageAttributes => '屬性';

  @override
  String get storageAttrValue => '值';

  @override
  String get storageAttrWorst => '最差值';

  @override
  String get storageAttrThresh => '門檻';

  @override
  String get storageSelfTests => '自我測試';

  @override
  String get storageTestShort => '短測試';

  @override
  String get storageTestLong => '長測試';

  @override
  String get storageTestPassed => '通過';

  @override
  String get storageTestFailed => '失敗';

  @override
  String get storageTestAborted => '已停止';

  @override
  String storageAtHours(Object hours) {
    return '於 $hours 小時';
  }

  @override
  String get storageNothingToShow => '沒有可顯示的內容';

  @override
  String get storageLongTest => '長時間測試';

  @override
  String storageSmartLongTestBody(Object device) {
    return '在 $device 上啟動長時間自我測試。測試會讀取整顆磁碟，大容量磁碟可能需要數小時。';
  }

  @override
  String get storageMountedInside => '請先卸載檔案系統。';

  @override
  String get storageNotRemovable => '此處只能移除備援或快取裝置。';

  @override
  String get storageNotGrowable => '無法在此擴充該裝置。';

  @override
  String get storageOverlapping => '請選擇互不重疊的裝置。';

  @override
  String get storageInvalidDevice => '裝置無效或已無法使用。';

  @override
  String get storageInvalidMountpoint => '掛載點無效。';

  @override
  String get storageInvalidName => '名稱無效。';

  @override
  String get storageInvalidFilesystem => '不支援該檔案系統。';

  @override
  String get storageInvalidLabel => '標籤無效。';

  @override
  String get storageInvalidLevel => 'RAID 等級或儲存池配置無效。';

  @override
  String get storageTooFewDevices => '所選的有效裝置數量不足。';

  @override
  String get storageKeyRequired => '需要輸入密碼短語。';

  @override
  String get storageExpand => '擴展';

  @override
  String storageExpandBody(Object device) {
    return '將 $device 上的檔案系統擴展到整個裝置，期間保持掛載。';
  }

  @override
  String get storageGrowRaid => '擴容';

  @override
  String storageGrowRaidBody(Object array, Object device) {
    return '把 $device 作為新的工作成員加入 /dev/$array。RAID 1 會多一份鏡像；RAID 5 和 6 在重塑完成後增加容量，重塑可能需要幾個小時，完成後再擴展其檔案系統。$device 上的資料會遺失。';
  }

  @override
  String get storageAddToPool => '新增磁碟';

  @override
  String storageAddToPoolBody(Object devices, Object layout, Object name) {
    return '把 $devices 以 $layout 加入儲存池 $name 以增加容量。加入後無法移除，磁碟上的資料會遺失。';
  }

  @override
  String get sharingTitle => '分享';

  @override
  String get sharingSmb => 'SMB';

  @override
  String get sharingNfs => 'NFS';

  @override
  String get sharingService => '服務';

  @override
  String get sharingRunning => '執行中';

  @override
  String get sharingStopped => '已停止';

  @override
  String get sharingNfsServer => 'NFS 伺服器';

  @override
  String get sharingNoSamba => '未安裝 Samba。Windows、macOS 和 Linux 都能開啟 SMB 分享。';

  @override
  String get sharingNoNfs => '未安裝 NFS 伺服器。Linux 和 macOS 可以掛載 NFS 匯出。';

  @override
  String get sharingInstallSamba => '安裝 Samba';

  @override
  String get sharingInstallSambaBody => '使用系統的套件管理器安裝 Samba。';

  @override
  String get sharingInstallNfs => '安裝 NFS 伺服器';

  @override
  String get sharingInstallNfsBody => '使用系統的套件管理器安裝 NFS 伺服器。';

  @override
  String get sharingAddShare => '新增分享';

  @override
  String get sharingAddExport => '新增匯出';

  @override
  String get sharingEdit => '編輯';

  @override
  String get sharingRemove => '移除';

  @override
  String get sharingSave => '儲存';

  @override
  String sharingSaveSmbBody(Object name, Object path) {
    return '透過 SMB 以 $name 分享 $path，然後重新載入 Samba。';
  }

  @override
  String sharingSaveNfsBody(Object path) {
    return '透過 NFS 匯出 $path，然後重新載入匯出清單。';
  }

  @override
  String sharingRemoveSmbBody(Object name) {
    return '停止分享 $name。資料夾和其中的檔案會保留。';
  }

  @override
  String sharingRemoveNfsBody(Object path) {
    return '停止匯出 $path。資料夾和其中的檔案會保留。';
  }

  @override
  String get sharingElsewhere => '在 ServerBox 之外設定';

  @override
  String get sharingNoShares => '沒有 SMB 分享';

  @override
  String get sharingNoExports => '沒有 NFS 匯出';

  @override
  String get sharingReadOnly => '唯讀';

  @override
  String get sharingReadWrite => '讀寫';

  @override
  String get sharingGuest => '訪客';

  @override
  String get sharingGuestLabel => '允許網路中的任何人無需帳號存取';

  @override
  String get sharingUsersHint => '允許存取的帳號（都不勾選：所有設定了 SMB 密碼的帳號）：';

  @override
  String get sharingFolder => '資料夾';

  @override
  String get sharingFolderHint => '伺服器上的資料夾，例如在儲存空間中掛載的磁碟。';

  @override
  String get sharingComment => '描述';

  @override
  String get sharingPasswords => 'SMB 密碼';

  @override
  String get sharingPasswordsBody => 'Samba 使用獨立的密碼：為每個要連線的帳號設定一個。';

  @override
  String get sharingSetPassword => '設定密碼';

  @override
  String get sharingNewPassword => '新的 SMB 密碼';

  @override
  String get sharingNewPasswordAgain => '再次輸入';

  @override
  String get sharingPasswordsDiffer => '兩次輸入的密碼不一致。';

  @override
  String get sharingClientsHint =>
      '允許掛載的用戶端：* 表示任何人，也可以是主機、位址或網段，例如 192.168.1.0/24。';

  @override
  String get sharingClient => '用戶端';

  @override
  String get sharingAddClient => '新增用戶端';

  @override
  String get sharingSquashRoot => 'root 對應為 nobody';

  @override
  String get sharingSquashAll => '所有人對應為 nobody';

  @override
  String get sharingSquashNone => 'root 保持為 root';

  @override
  String sharingNotAFolder(Object path) {
    return '$path 不是伺服器上的資料夾。';
  }

  @override
  String sharingRefused(Object detail) {
    return '新設定未通過檢查，已恢復原設定：$detail';
  }

  @override
  String get sharingDuplicate => '已有其他分享使用這個名稱或資料夾。';

  @override
  String get sharingInvalidName => '名稱只能包含字母、數字和 _ . -，最多 32 個字元。';

  @override
  String get sharingInvalidPath => '資料夾必須是絕對路徑，不能包含引號、反斜線或 ..';

  @override
  String get sharingInvalidClient => '用戶端可以是 *、主機、位址或網段。';

  @override
  String get sharingInvalidPassword => '不能使用這個密碼。';

  @override
  String get sharingTimeMachineOption => 'Time Machine 備份（Mac）';

  @override
  String get sharingRecycleOption => '將已刪除的檔案保留在 .recycle';

  @override
  String get sharingTimeMachine => 'Time Machine';

  @override
  String get sharingRecycle => '回收桶';

  @override
  String get sharingConnectedNow => '目前連線';

  @override
  String get sharingNobodyConnected => '目前沒有人連線';

  @override
  String get sharingShowConnections => '顯示連線';

  @override
  String get sharingShowConnectionsBody => '以 root 身分讀取目前連線資訊。';

  @override
  String get sharingConnectionsLinuxOnly => '共享管理目前僅支援 Linux 伺服器。';

  @override
  String get agentThisDevice => '本機';

  @override
  String get agentSource => '來源';

  @override
  String agentDeleteRemoteTip(String server) {
    return '任務將從 $server 刪除。';
  }

  @override
  String get agentPlan => '計畫';

  @override
  String get agentRemoteGone => '伺服器上已沒有這個任務。';

  @override
  String agentRemoteReplyHint(String server) {
    return '回覆 $server 上的任務';
  }

  @override
  String agentRemoteStatus(String server, String status) {
    String _temp0 = intl.Intl.selectLogic(status, {
      'queued': '排隊中',
      'running': '執行中',
      'waiting': '等待你操作',
      'done': '已完成',
      'failed': '失敗',
      'cancelled': '已停止',
      'other': '',
    });
    return '$server · $_temp0';
  }

  @override
  String agentRemoteAlways(String rule) {
    return '一律允許 $rule';
  }

  @override
  String agentRemoteTypeToRun(String name) {
    return '輸入 $name 以執行';
  }

  @override
  String get agentRemoteRunAnyway => '仍要執行';

  @override
  String agentRemoteSudoFor(String user) {
    return '$user 的密碼';
  }

  @override
  String get agentRemoteSudoWrong => '密碼錯誤';

  @override
  String get agentRemoteSudoRemember => '記住 15 分鐘';

  @override
  String agentNewOn(String place) {
    return '在 $place 開始新對話';
  }

  @override
  String agentRemoteNewHint(String server) {
    return '向 $server 上的 agent 提問，或交給它一項任務。';
  }

  @override
  String get agentModeBypassWarn => '全部允許：刪除、重新啟動和設定變更都會直接執行，不再詢問。';

  @override
  String get webApps => 'Web 應用程式';

  @override
  String get webAppUnhealthy => '異常';

  @override
  String get webAppDown => '無法使用';

  @override
  String get webAppInstalling => '正在安裝';

  @override
  String get webAppsEmpty => '尚無 Web 應用程式。請在 Monitor 面板的 App Store 中部署。';

  @override
  String get deskAppOpensInPanel => '在面板中開啟';

  @override
  String get webAppVersion => '版本';

  @override
  String get webAppHomepage => '首頁';

  @override
  String webAppUpdate(String version) {
    return '有新版本 $version，請在 Monitor 面板中更新。';
  }

  @override
  String noticeStackDown(String app) {
    return '$app已停止執行';
  }

  @override
  String noticeStackDownBody(String services) {
    return '未執行的服務：$services。';
  }

  @override
  String get noticeStackDownBodyEmpty => '沒有任何容器正在執行。';

  @override
  String noticeStackUnhealthy(String app) {
    return '$app運作異常';
  }

  @override
  String noticeStackUnhealthyBody(String services) {
    return '健康檢查失敗的服務：$services。';
  }

  @override
  String noticeStackBack(String app) {
    return '$app已恢復執行';
  }

  @override
  String get noticeStackBackBody => '所有容器都在執行。';

  @override
  String noticeStackUpdate(String app) {
    return '$app有可用更新';
  }

  @override
  String noticeStackUpdateBody(String project, String version, String current) {
    return '可安裝$project $version（目前版本：$current）。';
  }

  @override
  String noticeStorageArrayDegraded(String array) {
    return '/dev/$array 已降級';
  }

  @override
  String get noticeStorageArrayDegradedBody => '有成員故障或缺失，陣列目前沒有備援。';

  @override
  String noticeStorageArrayBack(String array) {
    return '/dev/$array 已恢復正常';
  }

  @override
  String get noticeStorageArrayBackBody => '所有成員都在運作。';

  @override
  String noticeStoragePoolUnhealthy(String pool, String health) {
    return '儲存池 $pool 狀態為 $health';
  }

  @override
  String get noticeStoragePoolUnhealthyBody => '開啟儲存空間查看是哪個裝置。';

  @override
  String noticeStoragePoolBack(String pool) {
    return '儲存池 $pool 已恢復上線';
  }

  @override
  String get noticeStoragePoolBackBody => '所有裝置都在運作。';

  @override
  String noticeStorageDiskFailing(String device) {
    return '$device 即將故障';
  }

  @override
  String get noticeStorageDiskFailingBody => 'SMART 檢查或自我檢測未通過：請把資料複製到別處並更換磁碟。';

  @override
  String noticeStorageDiskSectors(String device, int count) {
    return '$device 有 $count 個壞扇區';
  }

  @override
  String noticeStorageDiskSectorsBody(int was) {
    return '之前是 $was 個。壞扇區增加的磁碟通常很快會故障。';
  }

  @override
  String noticeStorageMaintenanceFailed(String task) {
    return '儲存維護未能執行：$task';
  }

  @override
  String get storageTaskScrub => '校驗儲存池和陣列';

  @override
  String get storageTaskSmartShort => 'SMART 簡短自我檢測';

  @override
  String get storageTaskSmartLong => 'SMART 完整自我檢測';

  @override
  String get storageNeedsSudo =>
      '執行此操作需要免密碼 sudo 權限。請以 root 身分執行 Monitor，或依上方說明設定 sudoers。';

  @override
  String get monitorTab => 'Monitor';

  @override
  String get monitorOverview => '概覽';

  @override
  String get monitorNotices => '通知';

  @override
  String get monitorAudit => '稽核日誌';

  @override
  String get monitorLive => '工作階段與裝置';

  @override
  String get monitorNoAgents => '還沒有透過 Monitor 連線的伺服器。';

  @override
  String get monitorNotOffered => '此 Monitor 版本不提供此功能，請更新 Monitor。';

  @override
  String get monitorAlertsNotOffered => '此 Monitor 版本不回報告警。';

  @override
  String get monitorAlertsNone => '沒有正在觸發的規則。';

  @override
  String monitorFiringFor(String duration) {
    return '已持續 $duration';
  }

  @override
  String monitorAgentUpdate(String version) {
    return '可更新至 $version';
  }

  @override
  String monitorUnread(int count) {
    return '$count 則未讀';
  }

  @override
  String monitorAppsUnwell(int count) {
    return '異常應用程式：$count';
  }

  @override
  String monitorAppsUpdates(int count) {
    return '應用程式更新：$count';
  }

  @override
  String get monitorUpdatesOnly => '僅顯示有更新';

  @override
  String get monitorNoUpdates => '沒有可更新的應用程式。';

  @override
  String get monitorNoticesEmpty => '沒有通知。';

  @override
  String get monitorMarkAllRead => '全部標為已讀';

  @override
  String get monitorAuditExec => '指令';

  @override
  String get monitorAuditMachine => '主機管理';

  @override
  String get monitorAuditListen => '監聽連接埠';

  @override
  String get monitorAuditTicket => '連線票證';

  @override
  String get monitorAuditPush => '通知管道';

  @override
  String get monitorAuditAdmin => '帳戶';

  @override
  String get monitorAuditDenied => '已拒絕';

  @override
  String get monitorLoadMore => '載入更多';

  @override
  String get monitorLiveSessions => '終端機工作階段';

  @override
  String get monitorLiveConnections => '連線';

  @override
  String get monitorLiveWatchTokens => '手錶與小工具權杖';

  @override
  String get monitorLiveDevices => '已登入的裝置';

  @override
  String get monitorLiveDevicesTip =>
      '忘記裝置後，它下次登入會計入帳戶層級的失敗嘗試限制。這不會讓裝置登出：保存了密碼的裝置會再次登入。要阻止某台裝置，請變更密碼。';

  @override
  String get monitorLiveAttached => '已連接';

  @override
  String get monitorLiveDetached => '已中斷';

  @override
  String get monitorLiveEnd => '結束';

  @override
  String get monitorLiveRevoke => '撤銷';

  @override
  String get monitorLiveForget => '忘記';

  @override
  String monitorLiveEndSessionConfirm(String name) {
    return '結束終端機工作階段「$name」？其中執行的程式會停止。';
  }

  @override
  String monitorLiveEndConnectionConfirm(String name) {
    return '結束至 $name 的連線？';
  }

  @override
  String monitorLiveRevokeConfirm(String name) {
    return '撤銷 $name 的權杖？在重新設定之前它將停止更新。';
  }

  @override
  String monitorLiveForgetConfirm(String name) {
    return '忘記 $name？';
  }

  @override
  String monitorLiveExpires(String time) {
    return '$time 到期';
  }

  @override
  String get monitorLiveStream => '中繼連線';

  @override
  String get monitorLiveAccepted => '轉送連線';

  @override
  String get monitorLiveConsole => '主控台';

  @override
  String monitorAgentsCount(int count) {
    return '$count 個 Monitor';
  }

  @override
  String get monitorStatOnline => '線上';

  @override
  String get monitorStatFiring => '正在警示';

  @override
  String get monitorStatUnread => '未讀通知';

  @override
  String get monitorStatUpdates => '應用程式更新';

  @override
  String get monitorAuditEmpty => '沒有符合條件的紀錄。';

  @override
  String get monitorLiveNoSessions => '沒有開啟的終端機工作階段。';

  @override
  String get monitorLiveNoConnections => '沒有轉送或中繼的連線。';

  @override
  String get monitorLiveNoTokens => '沒有配對的手錶或小工具。';

  @override
  String get monitorLiveNoDevices => '沒有登入過的裝置。';

  @override
  String get monitorUpdateAgent => '更新 Monitor';

  @override
  String get monitorAgentTooOldTip => '更新步驟見 Monitor 分頁。';

  @override
  String get monitorAgentTooOldBody =>
      '此 Monitor 版本過舊，尚不支援單一密碼登入。升級後將預設沿用原首個管理員帳戶的密碼。';

  @override
  String monitorAgentOutdatedBody(String latest, String running) {
    return '已發布 $latest，此 Monitor 執行的是 $running。';
  }

  @override
  String get monitorUpdateRunHint => '在伺服器上，以安裝 Monitor 時所用的帳戶執行：';

  @override
  String get monitorUpdateSshHint =>
      '終端機會執行它。系統層級安裝的 Monitor 透過 SSH 終端機更新時，sudo 會在終端機裡要求輸入密碼。';

  @override
  String get monitorUpdateNoSsh => 'App 無法在此伺服器上開啟終端機，請自行在伺服器上執行。';

  @override
  String get monitorUpdateDocker => '用 Docker 執行？請拉取新映像並重建容器。';

  @override
  String get monitorUpdateAfter => 'Monitor 重新啟動後，重新整理 Monitor 分頁。';

  @override
  String get monitorUpdateInTerminal => '在終端機中執行';

  @override
  String get monitorHowToUpdate => '如何更新';

  @override
  String get monitorUpdateNix => '透過 NixOS 模組安裝：請在系統設定中更新並重新 rebuild。';

  @override
  String get noticeAgentUpdate => 'Monitor 有可用更新';

  @override
  String get monitorUpdateLegacyUser => '帳戶名稱';

  @override
  String get monitorUpdateLegacyHint =>
      '這個 Monitor 仍需帳戶名稱和密碼登入：填寫 App 之前使用的帳戶名稱（通常是 admin），密碼使用已儲存的密碼。';

  @override
  String get monitorUpdateNow => '立即更新';

  @override
  String get monitorUpdating => '正在更新…';

  @override
  String get monitorUpdateRestarting => 'Monitor 正在重新啟動，連線幾秒後恢復…';

  @override
  String monitorUpdateDone(String version) {
    return '已更新：Monitor 現在執行 $version。';
  }

  @override
  String get monitorUpdateFailed => '更新失敗，輸出見上方。';

  @override
  String get monitorUpdateAgentHint =>
      'Monitor 會在自身行程之外執行安裝腳本，因此重新啟動不會中斷更新。重新啟動期間到 Monitor 的連線會中斷幾秒，此視窗會跨越重新啟動繼續追蹤進度。';

  @override
  String get monitorUpdateSudoPassword => 'sudo 密碼';

  @override
  String get monitorUpdateSudoHint => '這裡的安裝腳本需要 root（OpenRC 服務）。密碼只用一次，不會儲存。';

  @override
  String get monitorUpdateSudoRefused => 'sudo 不接受這個密碼。';

  @override
  String get monitorUpdateNoAnswer => 'Monitor 沒有恢復，請到伺服器上檢查。';

  @override
  String get keyArrowDown => '下箭頭';

  @override
  String get keyArrowLeft => '左箭頭';

  @override
  String get keyArrowRight => '右箭頭';

  @override
  String get keyArrowUp => '上箭頭';

  @override
  String get keyControl => 'Ctrl 鍵';

  @override
  String get keyEscape => 'Esc 鍵';

  @override
  String get keyPageDown => '向下翻頁';

  @override
  String get keyPageUp => '向上翻頁';

  @override
  String get termTextView => '以文字檢視';

  @override
  String termTextLetGo(int count) {
    return '更早的輸出已不再保留：$count 行';
  }

  @override
  String get systemGroups => '群組';

  @override
  String get userGid => 'GID';

  @override
  String get userGroupMembers => '成員';

  @override
  String get userPrimaryMembers => '主要成員';

  @override
  String get userSystemGroup => '系統群組';

  @override
  String get userMembersHint => 'alice,bob';

  @override
  String get userRegularGroup => '一般群組';

  @override
  String get termMetricsBar => '終端下方顯示伺服器狀態';

  @override
  String get termMetricsBarTip => 'CPU、記憶體、網路、磁碟，與伺服器卡片一致；手機上位於虛擬按鍵上方。';

  @override
  String get launchFailedTitle => 'ServerBox 無法啟動';

  @override
  String get launchFailedBody => '請複製下方的錯誤訊息，連同日誌檔一起在 GitHub issue 中回報。';

  @override
  String launchFailedLogs(String path) {
    return '日誌：$path';
  }

  @override
  String get reconnect => '重新連線';

  @override
  String get reconnectEndsShell =>
      '沒有可以重新接入的 tmux 工作階段，重新連線會結束目前的 shell 及其中仍在執行的程式，並清除畫面上的輸出。';

  @override
  String get handedness => '慣用手';

  @override
  String get handednessLeft => '左手';

  @override
  String get handednessRight => '右手';

  @override
  String get handednessTip => '選擇的手所在一側有系統直欄時，分頁列放在狀態列下方的直欄裡，與系統內建的列一致。';

  @override
  String get storeUnreadableTitle => '無法開啟先前的資料';

  @override
  String get storeUnreadableKeyLost =>
      '系統金鑰庫中已沒有用於加密 ServerBox 資料的金鑰。系統重設了金鑰庫、金鑰圈服務無法使用，或透過換機工具等方式從其他裝置複製了應用程式資料時，就會發生這種情況。缺少該金鑰便無法解密資料，因此 ServerBox 以空白資料啟動。';

  @override
  String get storeUnreadableKeyRejected =>
      '系統金鑰庫中的金鑰無法開啟 ServerBox 的資料：資料由其他金鑰加密，或檔案已損毀。ServerBox 以空白資料啟動。';

  @override
  String storeUnreadableKept(String path) {
    return '舊檔案保留在：\n$path\n還原備份即可找回伺服器。';
  }

  @override
  String get storeKeyLostAsk =>
      '系統金鑰庫中沒有用於加密 ServerBox 資料的金鑰。如果金鑰庫或金鑰環只是暫時無法使用（例如尚未解鎖），請重試。否則可以以空資料啟動，舊檔案會保留。';

  @override
  String get storeKeyLostStartEmpty => '以空資料啟動';

  @override
  String get storeVaultFailedAsk =>
      '系統金鑰庫無法解密用於加密 ServerBox 資料的金鑰。如果只是金鑰庫這一次出錯，請重試，必要時先重新啟動裝置。如果每次都失敗，資料將無法解密，可以以空資料啟動，舊檔案會保留。以空資料啟動也會清除備份密碼、WebDAV 和 GitHub 憑證以及已儲存的 sudo 密碼。';

  @override
  String get storeVaultFailedRootHint =>
      '在已 root 的裝置上，攔截系統金鑰庫的模組（例如 TrickyStore）會導致此問題。請將本應用程式移出該模組的目標清單，然後以空資料啟動。';

  @override
  String get storeUnreadableVaultFailed =>
      '系統金鑰庫無法解密用於加密 ServerBox 資料的金鑰，因此 ServerBox 重設了金鑰庫中的項目並以空資料啟動。備份密碼、WebDAV 和 GitHub 憑證以及已儲存的 sudo 密碼需要重新輸入。';

  @override
  String get hostCertAuthorities => '主機憑證頒發機構';

  @override
  String get hostCertAuthoritiesTip =>
      '由這些 CA 簽發憑證的主機將直接被信任，不再詢問，等同於 OpenSSH 的 @cert-authority；其他主機仍在首次連線時詢問。主機為逗號分隔的比對規則，支援 * 和 ?，以 ! 排除；非 22 連接埠按 [host]:port 比對。';

  @override
  String get hostCertAuthorityInvalid =>
      '不是支援的 SSH 公鑰（ssh-ed25519、ssh-rsa 或 ecdsa-sha2-*）';

  @override
  String get hostCertAuthorityNoHosts => '請填寫適用的主機比對規則，例如 *';

  @override
  String get hostCertAuthorityExists => '已在清單中';

  @override
  String get addToHomeScreen => '加入主畫面';

  @override
  String transfersActive(int count) {
    return '$count 個傳輸';
  }

  @override
  String get syncKeyRotate => '更換同步金鑰';

  @override
  String get discoverIntro => '找到可以新增為伺服器的機器。';

  @override
  String get lan => '區域網路';

  @override
  String get discoveryScan => '掃描';

  @override
  String get discoveryScanAgain => '重新掃描';

  @override
  String get discoveryScanning => '正在掃描…';

  @override
  String discoveryFound(int count) {
    return '找到 $count 台';
  }

  @override
  String discoverySelected(int count) {
    return '已選 $count 台';
  }

  @override
  String discoveryAddN(int count) {
    return '新增 $count 台';
  }

  @override
  String discoveryAddedN(int count) {
    return '已新增 $count 台';
  }

  @override
  String get discoveryAdded => '已新增';

  @override
  String get discoveryExists => '已存在';

  @override
  String get localServerNoSsh => '無需 SSH';

  @override
  String get introWelcome =>
      '透過 SSH 或 Monitor 檢視 Linux、Unix 和 Windows 伺服器的狀態，並使用終端機、檔案和容器管理。';

  @override
  String get security => '安全性';

  @override
  String get sshConfig => 'SSH 設定';

  @override
  String get tailscaleStopped => 'Tailscale 未執行';

  @override
  String get tailscaleStoppedTip => '本機已安裝 Tailscale，但未連線到 tailnet。';

  @override
  String get cloudflareApiToken => 'API 權杖';

  @override
  String get cloudflareApiTokenTip =>
      '需要 Account · Cloudflare Tunnel · Read 權限。';

  @override
  String get discoveryChooseFile => '選擇檔案';

  @override
  String get discoveryOnline => '線上';

  @override
  String get discoveryOffline => '離線';

  @override
  String get discoverySelectAll => '全選';

  @override
  String get discoveryFilter => '依名稱或位址篩選';

  @override
  String get discoverySameMachine => '同一台機器，多個位址';

  @override
  String get discoveryPrimaryAddress => '主要位址';

  @override
  String get discoveryAlternateAddress => '備用位址';

  @override
  String get agentPermsGroup => 'Agent';

  @override
  String get discardUnsaved => '放棄未儲存的修改？';

  @override
  String get syncAuto => '自動同步';

  @override
  String get syncOff => '關閉';

  @override
  String get syncDone => '已同步';

  @override
  String syncLastAt(String time) {
    return '上次同步 $time';
  }

  @override
  String get syncNow => '立即同步';

  @override
  String syncSwitchBody(String name) {
    return '將停止與 $name 自動同步，已儲存在 $name 的備份不會刪除。';
  }

  @override
  String get bakPwdSet => '已設定';

  @override
  String get bakPwdNotSet => '未設定';

  @override
  String get syncChannel => '管道';

  @override
  String get syncStateFailed => '同步失敗';

  @override
  String get syncStatePassword => '密碼不一致';

  @override
  String get syncStateUpdate => '需要更新';

  @override
  String get syncStateRunning => '同步中';

  @override
  String syncRefused(String reason) {
    return 'LK Cloud 拒絕了同步（$reason）';
  }

  @override
  String get sshAgent => 'ssh-agent';

  @override
  String get sshAgentForward => '轉發到伺服器';

  @override
  String sshAgentUnset(String name) {
    return '無法從 $name 找到 ssh-agent 的 socket';
  }

  @override
  String get sshAgentUnsupported => '此裝置無法使用 ssh-agent';

  @override
  String sshAgentNotPipe(String path) {
    return 'Windows 上需透過 named pipe 連線 ssh-agent，$path 不是 named pipe';
  }

  @override
  String sshAgentUnreachable(String path, String reason) {
    return '無法連線 $path 的 ssh-agent：$reason';
  }

  @override
  String get bmcLocator => '定位燈';

  @override
  String get bmcBoot => '開機覆寫';

  @override
  String get bmcBootDisabled => '預設順序';

  @override
  String get bmcBootOnce => '僅下次開機';

  @override
  String get bmcBootContinuous => '每次開機';

  @override
  String get bmcBootTarget => '裝置';

  @override
  String get bmcVirtualMedia => '虛擬媒體';

  @override
  String get bmcInsertMedia => '插入';

  @override
  String get bmcEjectMedia => '退出';

  @override
  String get bmcImageUrl => '映像檔 URL';

  @override
  String get bmcImageUrlInvalid => '需要映像檔的 http(s)、NFS 或 SMB 位址，且不含憑證';

  @override
  String get bmcDrives => '硬碟';

  @override
  String get bmcNoStorage => '此服務未提供儲存資訊';

  @override
  String bmcClearLogConfirm(String log, String server) {
    return '清除 $server 上的 $log？';
  }

  @override
  String get bmcEntriesTruncated => '僅顯示最新的項目';

  @override
  String get bmcDrivesTruncated => '僅顯示前面的幾顆硬碟';

  @override
  String get shareStatus => '分享狀態';

  @override
  String get hideServerName => '隱藏伺服器名稱';

  @override
  String get hideSystemVersion => '隱藏系統版本';

  @override
  String get average => '平均';

  @override
  String get monitorMcpAccess => 'MCP 存取';

  @override
  String get monitorMcpEndpoint => '端點';

  @override
  String get monitorMcpGlobalPolicy => '全域權限';

  @override
  String get monitorMcpTokens => 'Token';

  @override
  String get monitorMcpNewToken => '新增 token';

  @override
  String get monitorMcpDays => '天數';

  @override
  String get monitorMcpCreated => 'Token';

  @override
  String get monitorMcpRevoke => '撤銷';

  @override
  String monitorMcpRevokeHint(String name) {
    return '撤銷 $name？';
  }

  @override
  String get monitorMcpLastUsed => '最後使用';

  @override
  String get monitorMcpNeverUsed => '從未使用';

  @override
  String get monitorMcpExpires => '到期';

  @override
  String get monitorMcpExpired => '已過期';

  @override
  String get monitorMcpNoTokens => '尚無 token';

  @override
  String get monitorMcpAllScopes => '全部權限';

  @override
  String get monitorMcpAllowlist => '僅白名單';

  @override
  String get monitorMcpScopeRead => '狀態讀取';

  @override
  String get monitorMcpScopeFsRead => '讀取檔案';

  @override
  String get monitorMcpScopeFsWrite => '寫入檔案';

  @override
  String get monitorMcpScopeExec => '執行命令';

  @override
  String get monitorMcpScopeProcess => '行程管理';

  @override
  String get monitorMcpScopeService => '服務管理';

  @override
  String get monitorMcpScopeContainer => '容器管理';

  @override
  String get monitorMcpScopeCron => '排程任務';

  @override
  String get monitorMcpScopeVirt => '虛擬化';

  @override
  String get monitorMcpScopeStacks => 'Web 應用';

  @override
  String get monitorMcpScopePower => '電源控制';

  @override
  String get monitorMcpNameRequired => '請輸入名稱。';

  @override
  String get monitorMcpScopesRequired => '至少選擇一項權限。';

  @override
  String get monitorMcpPasswordRequired => '請輸入密碼。';

  @override
  String get appMcpServer => 'MCP 伺服器';

  @override
  String get appMcpClient => '工具與 MCP 用戶端';

  @override
  String get appMcpAddress => 'IPv4:連接埠 / [IPv6]:連接埠';

  @override
  String get appMcpRegistry => 'MCP 權杖設定檔格式無效。';

  @override
  String get appMcpName => '請輸入權杖名稱。';

  @override
  String get appMcpBusy => '正在儲存另一項權杖變更。';

  @override
  String get appMcpProtect => '無法設定權杖檔案的存取權限。';

  @override
  String get appMcpListenBusy => 'MCP 伺服器正在切換狀態。';

  @override
  String get appMcpInvalidAddress =>
      '請輸入 IP 位址與連接埠，例如 0.0.0.0:49762 或 [::]:49762。';

  @override
  String get uptimer => 'Uptimer';

  @override
  String get uptimerStatusUp => '正常';

  @override
  String get uptimerStatusDown => '離線';

  @override
  String get uptimerStatusMaintenance => '維護中';

  @override
  String get uptimerStatusPaused => '已暫停';

  @override
  String get uptimerStatusUnknown => '未知';

  @override
  String get uptimerTest => '測試';

  @override
  String get uptimerPause => '暫停';

  @override
  String get uptimerResume => '恢復';

  @override
  String get uptimerLatency => '延遲';

  @override
  String get uptimerOutages => '中斷記錄';

  @override
  String get uptimerNoOutages => '無中斷記錄';

  @override
  String get uptimerOngoing => '進行中';

  @override
  String get uptimerUpcoming => '即將到來';

  @override
  String get uptimerInterval => '檢查間隔';

  @override
  String get uptimerTimeout => '逾時';

  @override
  String get uptimerGracePeriod => '寬限期';

  @override
  String get uptimerGroup => '群組';

  @override
  String get uptimerDisplayUrl => '顯示網址';

  @override
  String get uptimerTarget => '目標';

  @override
  String get uptimerType => '類型';

  @override
  String get uptimerPublic => '公開狀態頁';

  @override
  String get uptimerActive => '啟用';

  @override
  String get uptimerMethod => '請求方法';

  @override
  String get uptimerFollowRedirects => '跟隨重新導向';

  @override
  String get uptimerExpectedStatus => '預期狀態碼';

  @override
  String get uptimerForbiddenStatus => '禁止狀態碼';

  @override
  String get uptimerHeaders => '標頭';

  @override
  String get uptimerBody => '主體';

  @override
  String get uptimerKeyword => '必要關鍵字';

  @override
  String get uptimerForbiddenKeyword => '禁止關鍵字';

  @override
  String get uptimerMatchContains => '包含';

  @override
  String get uptimerMatchRegex => '正規表達式';

  @override
  String get uptimerPushUrl => '推送網址';

  @override
  String get uptimerRotatePushUrl => '輪換推送網址';

  @override
  String uptimerRotatePushUrlConfirm(String name) {
    return '輪換 $name 的推送網址？舊網址將立即失效。';
  }

  @override
  String get uptimerPushUrlOnce => '僅顯示一次，關閉前請妥善儲存。';

  @override
  String get uptimerDowntime => '停機時間';

  @override
  String get uptimerLoadMore => '載入更多';

  @override
  String uptimerMinIntervalHint(int sec) {
    return '最小 $sec 秒';
  }

  @override
  String get uptimerSchedule => '排程';

  @override
  String get uptimerHttpRequest => 'HTTP 請求';

  @override
  String get uptimerResponseValidation => '回應驗證';

  @override
  String get sshTooManyKeysWarning => '選擇過多私鑰可能觸發伺服器認證重試上限或導致 IP 被封鎖。';

  @override
  String get webdavRemoveConfirm => '清除已儲存的 WebDAV 位址與憑據？遠端備份不會刪除。';

  @override
  String get webdavRemoveActiveConfirm =>
      '清除已儲存的 WebDAV 位址與憑據並關閉自動同步？遠端備份不會刪除。';

  @override
  String get sshProxy => '代理';

  @override
  String get sshProxies => '代理';

  @override
  String get sshRouteDirect => '直連';

  @override
  String get sshRouteCommand => '命令';

  @override
  String get sshRouteTailcat => 'Tailcat';

  @override
  String get tailcatAddress => 'Tailcat 位址';

  @override
  String get tailcatDerpMapUrl => '自訂 DERP 對應 URL';

  @override
  String get tailcatAddressInvalid => '無效的 Tailcat 位址（應以 tc 開頭）';

  @override
  String get tailcatDerpMapUrlInvalid =>
      '無效的 DERP 對應 URL（請使用 https://，僅環回或區域網路位址允許 http://，且不可包含憑證）';

  @override
  String get tailcatScanQr => '掃描 Tailcat QR 碼';

  @override
  String get shareOmittedMissingProxy => 'SSH 代理，因為目前裝置的代理清單中不存在該紀錄。';

  @override
  String get shareOmittedTailscale => 'Tailscale 網路綁定。';

  @override
  String get shareOmittedCloudflareToken => 'Cloudflare 服務權杖（尚未同步到本機）。';

  @override
  String get settingsCredentials => '憑證';

  @override
  String get tray => '托盤';

  @override
  String get mosh => 'Mosh';

  @override
  String get moshTip =>
      '基於 UDP 的終端連線，支援本機回顯預測與網路漫遊。需要伺服器端安裝 mosh-server 且允許 UDP 直連。';

  @override
  String get moshPrediction => '本機預測';

  @override
  String get moshPredictionAdaptive => '自適應';

  @override
  String get moshPredictionAlways => '始終';

  @override
  String get moshPredictionNever => '關閉';

  @override
  String get moshUdpPort => 'UDP 連接埠';

  @override
  String get moshServerPath => 'mosh-server 路徑';

  @override
  String get moshUnavailableViaProxy =>
      '使用跳板伺服器、代理、Tailscale、Tailcat 或 ProxyCommand 時無法使用。';

  @override
  String moshLastContactFmt(int sec) {
    return 'Mosh · $sec 秒前失聯';
  }

  @override
  String get moshUseSsh => '使用 SSH';

  @override
  String get moshServerNotFound => '伺服器上找不到 mosh-server。';

  @override
  String get moshUdpTimeout => 'UDP 交握逾時，請確認已開啟 UDP 60000–61000 連接埠。';

  @override
  String get appleWatchApp => '手錶應用';

  @override
  String get settingsGroupPreferences => '偏好設定';

  @override
  String get settingsGroupDataAbout => '資料與關於';

  @override
  String get syncReset => '重設同步';

  @override
  String get syncResetLocal => '重設本機同步狀態';

  @override
  String syncResetLocalTip(String remote) {
    return '清除本機同步狀態並重新從 $remote 拉取，不刪除雲端資料。';
  }

  @override
  String get syncResetRemote => '清空雲端同步資料';

  @override
  String syncResetRemoteTip(String remote) {
    return '刪除 $remote 上的同步資料與金鑰，並以本機資料重新上傳。';
  }

  @override
  String syncResetRemoteConfirm(String remote) {
    return '確定刪除 $remote 上的同步資料與同步金鑰，並以本機資料重新上傳嗎？其他裝置需使用目前備份密碼重新同步。';
  }

  @override
  String get aboutOtherApps => '其他應用';

  @override
  String get aboutMosaicItDesc => '本機離線隱私打碼';

  @override
  String get aboutLlmBoxDesc => '跨平台多模型 AI 用戶端';

  @override
  String get aboutMFuseDesc => '輕量媒體與檔案聚合工具';

  @override
  String get aboutAcknowledgements => '致謝';

  @override
  String get aboutContributors => '貢獻者';

  @override
  String get aboutParticipants => '參與者';

  @override
  String get aboutMapData => '地圖資料';

  @override
  String get tagManage => '管理標籤';

  @override
  String get tagHidden => '已隱藏';

  @override
  String get tagDuplicate => '標籤已存在';

  @override
  String get tagHideInstead => '僅隱藏';

  @override
  String tagDeleteInUseTip(String tag, int count) {
    return '將從 $count 個項目中移除 #$tag，不會刪除項目本身。';
  }

  @override
  String tagDeleteUnusedTip(String tag) {
    return '目前沒有項目使用 #$tag。若後續仍需重複使用，可改為關閉開關隱藏。';
  }

  @override
  String tagHiddenToast(String tag) {
    return '已隱藏 #$tag';
  }

  @override
  String tagEnabledToast(String tag) {
    return '已啟用 #$tag';
  }

  @override
  String get tagBuiltIn => '內建';

  @override
  String tagEmptyState(String tag) {
    return '#$tag 下暫無項目';
  }

  @override
  String tagDeleteHiddenTip(String tag) {
    return '目前沒有項目使用 #$tag。';
  }

  @override
  String get tagAllHidden => '所有標籤均已隱藏';

  @override
  String get tailscaleAccount => 'Tailscale 帳號';

  @override
  String get tailscaleAccounts => 'Tailscale';

  @override
  String get tailscaleAuthMode => '驗證方式';

  @override
  String get tailscaleAuthInteractive => '互動式登入';

  @override
  String get tailscaleAuthKey => 'Auth Key';

  @override
  String get tailscaleControlUrl => '控制伺服器網址';

  @override
  String get tailscaleHostname => '節點主機名稱';

  @override
  String get tailscaleEphemeral => '臨時節點';

  @override
  String get tailscaleSignIn => '登入';

  @override
  String get tailscaleConnect => '連線';

  @override
  String get tailscaleDisconnect => '中斷連線';

  @override
  String get tailscaleLogout => '登出';

  @override
  String get tailscaleLogoutConfirm => '從此 tailnet 登出本裝置並清除本機 Tailscale 節點狀態？';

  @override
  String get tailscaleStateConnected => '已連線';

  @override
  String get tailscaleStateConnecting => '連線中';

  @override
  String get tailscaleStateNeedsLogin => '需要登入';

  @override
  String get tailscaleStateNeedsApproval => '等待核准';

  @override
  String get tailscaleStateDisconnected => '未連線';

  @override
  String get tailscaleUnavailable => '目前建置未包含使用者態 Tailscale 支援。';

  @override
  String get tailscalePeers => '節點';

  @override
  String get tailscaleNoPeers => '此 tailnet 中尚無節點。';

  @override
  String tailscalePeersOnline(int online, int total) {
    return '$online/$total 在線';
  }

  @override
  String tailscaleViewAllPeers(int count) {
    return '檢視全部 ($count)';
  }

  @override
  String tailscaleShowMobileDevices(int count) {
    return '顯示行動裝置 ($count)';
  }

  @override
  String get tailscaleBatchImport => '批次匯入';

  @override
  String termLiveSessions(int count) {
    return '$count 個活躍';
  }

  @override
  String get termNewShellHere => '新增同機終端機';

  @override
  String get hideHostAndIp => '隱藏主機與 IP';

  @override
  String get sharePlainText => '純文字';

  @override
  String get filePreviewHex => '十六進位';

  @override
  String get filePreviewText => '文字';

  @override
  String get filePreviewTree => '樹狀';

  @override
  String get filePreviewFormatted => '格式化';

  @override
  String get filePreviewOpenExternal => '使用系統應用程式開啟';

  @override
  String get filePreviewHead => '檔案頭';

  @override
  String get filePreviewTail => '檔案尾';

  @override
  String get filePreviewJumpOffset => '跳至偏移位置';

  @override
  String filePreviewTruncated(int count) {
    return '僅顯示前 $count 項';
  }

  @override
  String filePreviewDownloading(String name) {
    return '正在下載 $name';
  }

  @override
  String get filePreviewNotFound => '找不到符合項目';

  @override
  String get remoteDesktopShortcuts => '快捷鍵';

  @override
  String get remoteDesktopHideToolbar => '收起工具列';

  @override
  String get remoteDesktopDirect => '直連';

  @override
  String get remoteDesktopViaServer => '經由伺服器';

  @override
  String get remoteDesktopRightClick => '右鍵';

  @override
  String get remoteDesktopMiddleClick => '中鍵';

  @override
  String get remoteDesktopHideKeyboard => '收起鍵盤';

  @override
  String get settingsNetwork => '網路';

  @override
  String get settingsGroupConnections => '連線';

  @override
  String get smartNoPerm => '需要權限';

  @override
  String get smartStopSudo => '停用免密碼 sudo';

  @override
  String get smartConfigure => '設定';

  @override
  String get smartPermSheetTitle => '設定 S.M.A.R.T. 讀取權限';

  @override
  String get smartPermSheetSub => 'smartctl 需要讀取區塊裝置。請選擇授權方式，以免觸發 sudo 警告郵件：';

  @override
  String get smartPermTabDisk => 'disk 群組';

  @override
  String get smartPermTabSudo => 'NOPASSWD';

  @override
  String get smartPermDiskNote => '將帳號加入 disk 群組並重新連線 SSH，使新群組立即生效。';

  @override
  String get smartPermMonitorDiskNote =>
      '將 Monitor 服務帳號加入 disk 群組（僅限 SATA/SCSI），然後重新啟動 Monitor 服務使新群組生效。';

  @override
  String get smartPermSudoNote =>
      '寫入獨立的 sudoers 檔案（/etc/sudoers.d/zz-serverbox-smartctl，權限 0440）並啟用 smartctl 免密碼 sudo。';

  @override
  String get smartPermMonitorSudoNote =>
      '寫入 sudoers 後，在 Monitor 服務設定 SBM_SMARTCTL_SUDO=1 並重新啟動。';

  @override
  String get smartPermApply => '立即設定';

  @override
  String get smartPermApplying => '正在設定…';

  @override
  String get smartPermApplied => 'S.M.A.R.T. 權限設定完成';

  @override
  String get smartPermFailed => '設定失敗';

  @override
  String get smartPermEnableRecheck => '啟用並重新檢測';

  @override
  String get smartPermRecheck => '重新檢測';

  @override
  String get smartOpenTerminal => '開啟 SSH 終端機';

  @override
  String permGrantGroupTitle(String group) {
    return '加入 $group 權限群組';
  }

  @override
  String permGrantGroupSub(String group) {
    return '將目前帳號加入 $group 群組並重新連線 SSH，之後不必每次都輸入 sudo 密碼。';
  }

  @override
  String permGrantGroupNote(String group) {
    return '將帳號加入 $group 群組並重新連線 SSH，使新權限立即生效。';
  }

  @override
  String permGrantGroupApplied(String group) {
    return '已加入 $group 群組';
  }

  @override
  String get routeDialMode => '連線策略';

  @override
  String get routeDialModeGlobal => '跟隨全域設定';

  @override
  String get routeDialModeSequential => '依順序';

  @override
  String get routeDialModeRace => '競速';

  @override
  String get routeEditorSimple => '簡潔';

  @override
  String get routeEditorAdvanced => '進階';

  @override
  String get routeAddRoute => '新增路由';

  @override
  String get routeHop => '中繼';

  @override
  String get routeHopThroughServer => '透過伺服器';

  @override
  String get routeHopThisDeviceTailscale => '本機 Tailscale 帳號';

  @override
  String get routePromoteToShared => '轉為共享';

  @override
  String get routeSharedBadge => '共享';

  @override
  String get routePrivateBadge => '私有';

  @override
  String get routeUseSharedCredential => '使用共享憑據';

  @override
  String get routeUseSharedNode => '使用共享節點';

  @override
  String get routePickServerNode => '選擇伺服器節點';

  @override
  String get sharedCredentials => '共享憑據';

  @override
  String get sharedNodes => '共享節點';

  @override
  String routeAffectedServers(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '影響 $count 台伺服器',
      zero: '未被任何伺服器使用',
    );
    return '$_temp0';
  }

  @override
  String routeAffectedNodes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '被 $count 個節點引用',
    );
    return '$_temp0';
  }

  @override
  String routeDeleteServerAffected(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '另有 $count 台伺服器經此伺服器中轉，相關路由將被一併移除。',
    );
    return '$_temp0';
  }

  @override
  String routeDeleteServerLeftEmpty(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '以下 $count 台伺服器將不再有可用路由：',
    );
    return '$_temp0';
  }

  @override
  String get routeDeleteSharedInUseTitle => '正在使用，無法刪除';

  @override
  String routeDeleteSharedInUseBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '仍被 $count 台伺服器引用，請先解除引用後再刪除。',
    );
    return '$_temp0';
  }

  @override
  String routeDeleteSharedNodesInUse(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '仍被 $count 個節點引用，請先解除引用後再刪除。',
    );
    return '$_temp0';
  }

  @override
  String routeDeleteKeyInUse(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '正被 $count 項憑據使用，刪除後將從這些憑據中移除該金鑰。',
    );
    return '$_temp0';
  }

  @override
  String get routeErrEmpty => '請至少新增一條路由。';

  @override
  String get routeErrNoEnabled => '請至少啟用一條路由。';

  @override
  String get routeErrNonDestination => '路由目標必須是 SSH、Monitor 或本機。';

  @override
  String get routeErrLocalNotSole => '本機路由啟用時不能同時啟用其他路由。';

  @override
  String get routeErrLocalAsVia => '本機節點不能作為中繼。';

  @override
  String get routeErrDeviceLocalHasVia =>
      'Tailscale、Tailcat 和 ProxyCommand 不能再經過其他中繼。';

  @override
  String get routeErrTailcatOnlySsh => 'Tailcat 僅支援承載 SSH。';

  @override
  String get routeErrCommandOnlySsh => 'ProxyCommand 僅支援承載 SSH。';

  @override
  String get routeErrViaCycle => '中繼鏈存在循環引用。';

  @override
  String get routeErrMissingNode => '引用的節點已不存在。';

  @override
  String get routeErrMissingCredential => '引用的憑據已不存在。';

  @override
  String get routeErrMissingTailscale => '引用的 Tailscale 帳號已不存在。';

  @override
  String get routeErrPendingRef => '引用的物件仍在同步中。';

  @override
  String get routeErrCredKindMismatch => '憑據類型與節點不符。';

  @override
  String get routeErrInvalidOwnership => '共享物件不能引用私有物件。';

  @override
  String get routeWarnTitle => '儲存前請確認路由';

  @override
  String get routeWarnSaveAnyway => '仍然儲存';

  @override
  String routeWarnExcessiveDepth(int depth) {
    return '中繼鏈深度（$depth）超過 8 層，會增加延遲與故障點。';
  }

  @override
  String routeWarnTailnetNoHop(String host) {
    return '$host 看起來像 Tailscale 位址，但未設定 Tailscale 帳號或中繼。';
  }

  @override
  String routeWarnTailscaleNotInPeers(String host, String account) {
    return '$host 不在 $account 的節點清單中。若該位址需經另一台伺服器的系統 Tailscale 存取，請改用「透過伺服器」。';
  }

  @override
  String get routeCanvasTitle => '拓撲';

  @override
  String get routeCanvasFitView => '符合視圖';

  @override
  String get routeCanvasAddRouteVia => '經此節點新增路由';

  @override
  String get routeCanvasChangeHop => '變更上游節點';

  @override
  String get routeCanvasDeviceAnchored => '僅直連本機';

  @override
  String get routeBatchApply => '套用到其他伺服器';

  @override
  String get routeBatchApplyReplace => '取代路由';

  @override
  String get routeBatchApplyAppend => '附加路由';

  @override
  String get routeBatchKeepEndpoints => '保留各伺服器位址與憑證';

  @override
  String routeBatchAppliedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '已套用路由到 $count 台伺服器',
    );
    return '$_temp0';
  }

  @override
  String routeBatchSkippedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '已略過 $count 台伺服器',
    );
    return '$_temp0';
  }

  @override
  String get resolved => '已解決';

  @override
  String get termTitleFormat => '終端標題格式';

  @override
  String get termTitleFormatVars => '變數';

  @override
  String get termTitleFormatPresets => '預設';

  @override
  String get termTitleVarDir => '縮寫目錄';

  @override
  String get termTitleVarFullDir => '完整目錄';

  @override
  String get termTitleVarBin => '程式名稱';

  @override
  String get termTitleVarOsc => 'OSC 標題';

  @override
  String get termTitleVarServer => '伺服器';

  @override
  String get termTitleVarProto => '協定';

  @override
  String get termTitleModeBlocks => '編排';

  @override
  String get termTitleModeTemplate => '範本';

  @override
  String get termTitleOrder => '順序';

  @override
  String get termTitleSeparator => '分隔符號';

  @override
  String get termTitleSepSpace => '空格';

  @override
  String get termTitleEmptyTrack => '點選下方欄位加入';

  @override
  String get sshRouteCloudflare => 'Cloudflare';

  @override
  String get cloudflareHostname => '主機名覆蓋';

  @override
  String get cloudflareAuthBrowser => '瀏覽器登入';

  @override
  String get cloudflareAuthServiceToken => '服務權杖';

  @override
  String get cloudflareServiceTokenId => '用戶端 ID';

  @override
  String get cloudflareServiceTokenSecret => '用戶端密鑰';

  @override
  String get cloudflareServiceTokenIncomplete => '需要同時填寫用戶端 ID 與用戶端密鑰';

  @override
  String get cloudflareSignInTitle => 'Cloudflare Access';

  @override
  String get cloudflareOpenBrowser => '開啟瀏覽器';

  @override
  String get cloudflareBrowserNotOpened => '瀏覽器未能開啟';

  @override
  String get cloudflareWaitingLogin => '等待登入完成...';

  @override
  String get cloudflareSignedIn => '已登入';

  @override
  String get cloudflareNotSignedIn => '未登入';

  @override
  String get cloudflareSignInRequired => '需要登入 Cloudflare Access';

  @override
  String get cloudflareAccessDenied => 'Cloudflare Access 拒絕了請求';

  @override
  String get cloudflareSignOut => '登出';

  @override
  String get cloudflareNoPolicy => '該主機未啟用 Cloudflare Access 原則';

  @override
  String get cloudflareLoginTimeout => 'Cloudflare Access 登入逾時';

  @override
  String get cloudflareMetadataInvalid => '無法驗證 Cloudflare Access 應用程式';

  @override
  String get cloudflareInvalidHost => 'Cloudflare Tunnel 主機名稱無效';

  @override
  String get cloudflareInvalidCredential => 'Cloudflare 服務權杖無效';

  @override
  String get cloudflareTunnelFailed => 'Cloudflare Tunnel 連線失敗';

  @override
  String get routeErrCloudflareOnlySsh => 'Cloudflare Access 僅支援承載 SSH。';

  @override
  String get localShell => '本機預設 Shell';

  @override
  String get localShellNotFound => '找不到 Shell 執行檔';

  @override
  String get hostHintTailscaleTitle => 'Tailscale 位址';

  @override
  String get hostHintTailscaleTip => '直連依賴系統 VPN；可切換至進階模式使用 Tailscale 跳板。';

  @override
  String get hostHintCloudflareTip => '請切換至進階模式新增 Cloudflare 跳板連線。';

  @override
  String get hostHintTailcatTip => '請切換至進階模式將其作為 Tailcat 跳板。';

  @override
  String hostHintUseHop(String hop) {
    return '使用 $hop';
  }

  @override
  String get hostHintSwitchAdvanced => '切換至進階模式';

  @override
  String get hostHintProbeCloudflare => '探測';

  @override
  String get viewConnectionTrace => '查看追蹤';

  @override
  String get traceTopology => '路徑拓撲';

  @override
  String get traceTimeline => '階段耗時';

  @override
  String get traceThisDevice => '本機';

  @override
  String get traceNotReached => '未到達';

  @override
  String get traceCancelled => '已取消';

  @override
  String get traceEmpty => '尚無記憶體追蹤';

  @override
  String get traceStageTransport => '連線';

  @override
  String get traceStageVerify => '驗證';

  @override
  String get traceStageAuth => '認證';

  @override
  String get traceStageConfig => '設定';

  @override
  String get traceModeRace => '競速';

  @override
  String get traceModeSequential => '順序';

  @override
  String traceHops(int count) {
    return '$count 跳';
  }

  @override
  String get traceOutcomeOk => '成功';

  @override
  String get traceOutcomeSkip => '略過';

  @override
  String get traceNetWifi => 'Wi-Fi';

  @override
  String get traceNetCellular => '行動網路';

  @override
  String get traceNetEthernet => '乙太網路';

  @override
  String get traceNetVpn => 'VPN';

  @override
  String get traceNetBluetooth => '藍牙';

  @override
  String get traceNetSatellite => '衛星';

  @override
  String get traceNetOther => '其他';

  @override
  String get traceNetNone => '無網路';

  @override
  String get traceNetUnknown => '未知';

  @override
  String get traceFailUnreachable => '無法連線';

  @override
  String get traceFailVerifyMismatch => '金鑰不符';

  @override
  String get traceFailFirstContact => '未驗證';

  @override
  String get traceFailAuth => '驗證失敗';

  @override
  String get traceFailProxyDenial => '代理拒絕';

  @override
  String get traceFailUserDecision => '已取消';

  @override
  String get traceFailConfig => '設定錯誤';

  @override
  String get traceNodeLocal => '本機';
}
