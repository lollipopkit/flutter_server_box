// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'l10n.dart';

// ignore_for_file: type=lint

/// The translations for Russian (`ru`).
class AppLocalizationsRu extends AppLocalizations {
  AppLocalizationsRu([String locale = 'ru']) : super(locale);

  @override
  String get crashCollect => 'Диагностические данные';

  @override
  String get crashCollectIntro =>
      'ServerBox записывает данные о работе приложения, чтобы помочь найти и устранить проблемы.';

  @override
  String get crashCollectNone => 'Ничего';

  @override
  String get crashCollectNoneTip =>
      'Отчёт хранится только на этом устройстве. После сбоя его можно отправить вручную.';

  @override
  String get crashCollectBasic => 'Основные данные';

  @override
  String get crashCollectBasicTip =>
      'Содержит только сведения о сбоях, без журналов и данных о производительности. **Это помогает улучшать приложение и исправлять ошибки.**';

  @override
  String get crashCollectFooter =>
      'При любом уровне сбора известные имена серверов, адреса и имена пользователей заменяются заполнителями. Уровень сбора можно изменить позже в настройках.';

  @override
  String get privacy => 'Конфиденциальность';

  @override
  String get privacyPolicy => 'Политика конфиденциальности';

  @override
  String get crashLastRunFailed =>
      'ServerBox неожиданно завершил работу во время последнего запуска.';

  @override
  String get crashReportTitle => 'Отчёт о сбое';

  @override
  String get crashReportHint =>
      'Это журнал предыдущего запуска. Известные имена и адреса серверов заменены заполнителями, но другие данные могут остаться. Внимательно прочитайте отчёт перед отправкой.';

  @override
  String get crashReportSubmit => 'Копировать и сообщить';

  @override
  String get preReleaseUpdates => 'Получать обновления предварительных версий';

  @override
  String get addSystemPrivateKeyTip =>
      'В данный момент приватные ключи отсутствуют. Добавить системный приватный ключ (~/.ssh/id_rsa)?';

  @override
  String get added2List => 'Добавлено в список задач';

  @override
  String get askAi => 'Спросить ИИ';

  @override
  String get askAiInsertTerminal => 'Вставить в терминал';

  @override
  String get remoteDesktop => 'Удалённый рабочий стол';

  @override
  String get askAiRiskReadOnly => 'Только чтение';

  @override
  String get askAiRiskCaution => 'Изменяет систему';

  @override
  String get askAiRiskUnvetted => 'Непроверенный хост';

  @override
  String get askAiRiskDestructive => 'Высокий риск';

  @override
  String get askAiHistory => 'История диалогов';

  @override
  String get askAiNewConversation => 'Новый диалог';

  @override
  String get askAiUntitledConversation => 'Без названия';

  @override
  String get askAiRenameConversation => 'Переименовать диалог';

  @override
  String get askAiDeleteConversationTitle => 'Удалить этот диалог?';

  @override
  String get askAiDeleteConversationTip =>
      'Удаляет его с этого устройства. Отменить нельзя.';

  @override
  String get agentNoConversations => 'Нет сохранённых диалогов';

  @override
  String get agentClearTerminalHistoryTitle =>
      'Очистить диалоги этого терминала?';

  @override
  String get agentClearTerminalHistoryTip =>
      'Диалоги в терминале этого сервера будут удалены с этого устройства. Действие необратимо.';

  @override
  String get agentClearAllHistoryTitle =>
      'Очистить все диалоги на этом устройстве?';

  @override
  String get agentClearAllHistoryTip =>
      'Все диалоги Agent на этом устройстве, включая диалоги в терминале каждого сервера, будут удалены. Действие необратимо.';

  @override
  String get agentTransfer => 'Импорт или экспорт';

  @override
  String get agentExportMarkdown => 'Экспортировать в Markdown';

  @override
  String get agentExportJson => 'Экспортировать в JSON';

  @override
  String get agentExportListMarkdown => 'Экспортировать список в Markdown';

  @override
  String get agentExportListJson => 'Экспортировать список в JSON';

  @override
  String get agentExportAll => 'Экспортировать все диалоги';

  @override
  String get agentImport => 'Импортировать диалоги';

  @override
  String get agentImportInvalid =>
      'Этот файл не является экспортом диалогов Agent.';

  @override
  String get agentImportNone => 'Нет новых диалогов для импорта.';

  @override
  String agentImportResult(int imported, int skipped) {
    return 'Импортировано: $imported. Пропущено уже существующих: $skipped.';
  }

  @override
  String get agentSshTerminal => 'Терминал';

  @override
  String get agentCommandMayStillRun =>
      'Остановленная команда, возможно, всё ещё выполняется на сервере.';

  @override
  String get agentToolShell => 'Shell';

  @override
  String get agentToolReadFile => 'Чтение файла';

  @override
  String get agentToolWriteFile => 'Запись файла';

  @override
  String get floatOverTabs => 'Поверх других вкладок';

  @override
  String get agentToolSshConnect => 'Подключение по SSH';

  @override
  String get agentToolSshDisconnect => 'Отключить SSH';

  @override
  String get agentSshConnectTitle => 'Подключение к новому хосту';

  @override
  String get agentAuthMethod => 'Аутентификация';

  @override
  String get agentSshConnectTip =>
      'Agent запрашивает SSH-подключение. Введите пароль здесь.';

  @override
  String get agentAdHocSessions => 'Временные подключения';

  @override
  String get agentSaveServerTitle => 'Сохранить как сервер';

  @override
  String get agentSaveServerTip =>
      'Сведения об этом хосте и введённый пароль будут сохранены на устройстве.';

  @override
  String get agentMonitorOptional => 'Monitor (необязательно)';

  @override
  String get authFailTip =>
      'Не удалось пройти аутентификацию. Проверьте данные';

  @override
  String get autoConnect => 'Автоматическое подключение';

  @override
  String get autoRun => 'Автозапуск';

  @override
  String get autoUpdateHomeWidget =>
      'Автоматическое обновление виджета на главном экране';

  @override
  String get availableTabs => 'Доступные вкладки';

  @override
  String get backupEncrypted => 'Резервная копия зашифрована';

  @override
  String get backupPassword => 'Пароль резервной копии';

  @override
  String get backupPasswordRemoveSynced =>
      'Пароль резервной копии будет удалён со всех устройств, использующих ту же связку ключей iCloud. Синхронизация на них приостановится, пока вы не зададите новый пароль.';

  @override
  String get backupPasswordRemoved => 'Пароль резервной копии удалён';

  @override
  String get backupPasswordSet => 'Пароль резервной копии установлен';

  @override
  String get backupPasswordTip =>
      'Используется для шифрования резервных копий и синхронизируемых данных. На всех устройствах должен быть указан один и тот же пароль: после его смены на одном устройстве введите новый пароль на остальных.';

  @override
  String get backupPasswordRequired =>
      'Для резервных копий требуется пароль резервного копирования';

  @override
  String get backupPasswordWrong => 'Неверный пароль резервной копии';

  @override
  String get connectAll => 'Подключить все';

  @override
  String get disconnectAll => 'Отключить все';

  @override
  String get distIcon => 'Значки дистрибутивов';

  @override
  String get distIconIntroLegal =>
      'Знак говорит лишь о том, что это устройство прочитало с удалённой системы; эти сведения могут быть неверными или устаревшими и не обозначают ни производную сборку, ни пересборку, ни какую-либо конкретную версию. Если определить не удалось, рисуется обычный значок.\n\nКаждый знак является товарным знаком своего владельца и используется здесь только для указания на систему, которую он обозначает.';

  @override
  String get distIconTip =>
      'Показывать рядом с каждым сервером небольшой значок системы, которая на нём предположительно работает';

  @override
  String get distNameMap => 'Сопоставление имён';

  @override
  String get distNameMapTip =>
      'Настраивайте это, только если имя файла значка дистрибутива на хосте отличается от имени, используемого приложением. В качестве ключа укажите имя в приложении, а в качестве значения — фактическое имя файла. Если значки не пропущены, оставьте поле пустым.';

  @override
  String get logoUrl => 'Адрес логотипа';

  @override
  String get logoUrlTip =>
      'Большое изображение вверху страницы сервера, в его собственных цветах.';

  @override
  String get globe => 'Глобус';

  @override
  String get locationTip =>
      'Где этот сервер отображается на глобусе. Сначала широта, затем долгота, в градусах — например 39.9042, 116.4074.';

  @override
  String get markUrl => 'Адрес знака';

  @override
  String get markUrlTip =>
      'Маленький знак рядом с именем сервера в списках. Пусто — не показывать.\n\nЭто не то же изображение, что логотип';

  @override
  String get navTabMenuTip =>
      'Нажмите и удерживайте вкладку или щёлкните по ней правой кнопкой мыши, чтобы подключить или отключить сразу все серверы на этой вкладке.';

  @override
  String nTags(int count) {
    return 'Тегов: $count';
  }

  @override
  String get remoteBackupPasswordRequired =>
      'Для удалённых резервных копий требуется непустой пароль резервного копирования';

  @override
  String get monitorHttpsRequired =>
      'Удалённому Monitor нужен HTTPS, если для него не разрешён HTTP.';

  @override
  String get monitorAllowInsecureHttp => 'Разрешить HTTP';

  @override
  String get plainHttpTitle => 'Этот Monitor использует незашифрованный HTTP.';

  @override
  String get plainHttpTip =>
      'Пароли и все данные, запрашиваемые приложением, будут передаваться без шифрования. До разрешения подключения данные не отправляются.';

  @override
  String get allowForThisServer => 'Разрешить для этого сервера';

  @override
  String get viewError => 'Посмотреть ошибку';

  @override
  String get copyConnectionTrace => 'Копировать трассировку';

  @override
  String get monitorAllowInsecureHttpTip =>
      'Только в доверенной частной сети, которая сама шифрует транспорт, например Tailscale';

  @override
  String monitorHttpTip(String url) {
    return 'Получайте состояние этого сервера через HTTP-интерфейс **Monitor**, а не выполняйте команды по SSH.\n\nСначала Monitor нужно установить на сервер; именно он делает возможными графики, приложение для часов и виджеты главного экрана.\n\n[Настройка Monitor]($url)';
  }

  @override
  String get backupThemesNotRestored =>
      'Восстановлено, кроме этих тем. Установите их снова из магазина тем или из исходного файла.';

  @override
  String get icloudBackupStateConflict => 'Обнаружен конфликт';

  @override
  String get bgRun => 'Работа в фоновом режиме';

  @override
  String get bgRunTip =>
      'Этот переключатель означает, что программа будет пытаться работать в фоновом режиме, но фактическое выполнение зависит от того, включено ли разрешение. Для нативного Android отключите «Оптимизацию батареи» для этого приложения, для MIUI измените контроль активности на «Нет ограничений».';

  @override
  String get trayReadings => 'Показания';

  @override
  String get trayChart => 'График';

  @override
  String get trayChartNone => 'Нет';

  @override
  String get trayCompact => 'Компактные строки';

  @override
  String get trayCompactTip =>
      'По одной строке на сервер, без графика. Linux всегда использует однострочный макет, поскольку меню панели передаётся через D-Bus, который переносит метку вместо произвольного макета; при этом выбранный график может быть добавлен как изображение.';

  @override
  String get trayKeepRunning => 'Продолжать работу в системном трее';

  @override
  String get trayKeepRunningTip =>
      'При закрытии окна приложение остаётся в меню или области уведомлений и продолжает следить за серверами. Отключите эту настройку, чтобы кнопка закрытия завершала работу приложения.';

  @override
  String get desktopStartup => 'Запуск';

  @override
  String get launchAtLogin => 'Запускать при входе в систему';

  @override
  String get startMinimized => 'Запускать свёрнутым в системный трей';

  @override
  String get bgRunNeedsNotification =>
      'Для работы в фоне нужно постоянное уведомление, а у приложения нет разрешения на уведомления. Нажмите, чтобы разрешить.';

  @override
  String get clearAllStatsContent =>
      'Вы уверены, что хотите очистить всю статистику соединений сервера? Это действие не может быть отменено.';

  @override
  String get clearAllStatsTitle => 'Очистить всю статистику';

  @override
  String get clearAllSettings => 'Сбросить все настройки';

  @override
  String clearServerStatsContent(String serverName) {
    return 'Вы уверены, что хотите очистить статистику соединений для сервера \"$serverName\"? Это действие не может быть отменено.';
  }

  @override
  String clearServerStatsTitle(String serverName) {
    return 'Очистить статистику $serverName';
  }

  @override
  String get clearThisServerStats => 'Очистить статистику этого сервера';

  @override
  String get closeAfterSave => 'Сохранить и закрыть';

  @override
  String get collapseUITip => 'Свернуть длинные списки в UI по умолчанию';

  @override
  String get connectionDetails => 'Детали соединения';

  @override
  String get connectionStats => 'Статистика соединений';

  @override
  String get connectionStatsDesc =>
      'Просмотр коэффициента успешности подключения к серверу и истории';

  @override
  String get containerTrySudoTip =>
      'Например, если в приложении указано имя пользователя aaa, а Docker установлен от имени root, включите этот параметр.';

  @override
  String get containerSudoPasswordRequired =>
      'Для доступа к Docker нужен пароль sudo. Введите пароль.';

  @override
  String get containerSudoPasswordIncorrect =>
      'Пароль sudo неверен или этой учётной записи запрещено использовать sudo. Повторите попытку.';

  @override
  String get copyPath => 'Копировать путь';

  @override
  String get customCmd => 'Пользовательские команды';

  @override
  String get deleteServers => 'Удалить серверы пакетно';

  @override
  String get deleteDirRecursive => 'Удалить папку и всё её содержимое';

  @override
  String get dirEmpty => 'Пожалуйста, убедитесь, что папка пуста';

  @override
  String get discoverSshServers => 'Поиск SSH-серверов';

  @override
  String get discoveryFailed => 'Обнаружение не удалось';

  @override
  String get distro => 'Дистрибутив';

  @override
  String get diskHealth => 'Состояние диска';

  @override
  String dl2Local(String fileName) {
    return 'Загрузить $fileName на локальный диск?';
  }

  @override
  String get dockerEmptyRunningItems =>
      'Нет запущенных контейнеров.\nЭто может быть из-за:\n- пользователя Docker, отличного от пользователя, настроенного в приложении\n- переменной окружения DOCKER_HOST, которая не была правильно считана. Вы можете выполнить `echo \$DOCKER_HOST` в терминале, чтобы увидеть ее значение.';

  @override
  String get dockerProjectOther => 'Другое';

  @override
  String get dockerPruneTip =>
      'Удалите неиспользуемые данные, чтобы освободить место на диске';

  @override
  String get editVirtKeys => 'Виртуальные клавиши';

  @override
  String get editorHighlightTip =>
      'Текущая производительность подсветки кода неудовлетворительна, можно отключить для улучшения.';

  @override
  String get envVars => 'Переменные окружения';

  @override
  String get extraArgs => 'Дополнительные аргументы';

  @override
  String fileTooLarge(String file, String size, String sizeMax) {
    return 'Размер файла «$file» — $size, что превышает ограничение $sizeMax.';
  }

  @override
  String changedElsewhereOverwrite(String name) {
    return '\'$name\' изменён в другом месте после открытия. Перезаписать?';
  }

  @override
  String fileChangedOverwrite(String file) {
    return '\'$file\' изменён на сервере после открытия. Перезаписать?';
  }

  @override
  String get fileDirGone => 'Этой папки больше нет';

  @override
  String get fileDirGoneTip => 'Она удалена или переименована';

  @override
  String get fullScreen => 'Полный экран';

  @override
  String get fullScreenAllServers => 'Все серверы';

  @override
  String get fullScreenOneServer => 'Один сервер';

  @override
  String fullScreenConnectedFmt(int connected, int total) {
    return '$connected / $total подключено';
  }

  @override
  String get fullScreenExit => 'Выйти из полноэкранного режима';

  @override
  String get fullScreenJitter => 'Защита от выгорания';

  @override
  String get fullScreenTip =>
      'Следует ли включить полноэкранный режим, когда устройство поворачивается в альбомный режим? Эта опция применяется только к вкладке сервера.';

  @override
  String get goto => 'Перейти к';

  @override
  String get homeTabs => 'Вкладки главного экрана';

  @override
  String get homeTabsCustomizeDesc =>
      'Настройте, какие вкладки появляются на главной странице и их порядок';

  @override
  String get image => 'Образ';

  @override
  String get macDmgImportDenied =>
      'macOS не разрешила прочитать данные предыдущей версии';

  @override
  String get macDmgImported => 'Данные предыдущей версии импортированы';

  @override
  String get macDmgImportFailed =>
      'Не удалось прочитать данные предыдущей версии';

  @override
  String get macDmgTitle => 'Сборка DMG';

  @override
  String get showHiddenFiles => 'Показывать скрытые файлы';

  @override
  String get sshKeyAlgorithm => 'Алгоритм';

  @override
  String get sshKeyComment => 'Комментарий';

  @override
  String get sshKeyGenerate => 'Создать пару ключей';

  @override
  String get sshKeyGenerating => 'Создание…';

  @override
  String sshKeyLockedFmt(String name) {
    return 'Закрытый ключ [$name] не разблокирован.';
  }

  @override
  String get sshKeyPassphraseTip =>
      'Необязательно. Ключ с парольной фразой хранится в зашифрованном виде, и она запрашивается при первом использовании ключа.';

  @override
  String get sshKeyPassphraseWrong => 'Неверная парольная фраза.';

  @override
  String get sshKeyPublicKey => 'Открытый ключ';

  @override
  String get sshKeyPublicKeyTip =>
      'Добавьте эту строку в ~/.ssh/authorized_keys на сервере.';

  @override
  String get sshKeyRecommended => 'Рекомендуется';

  @override
  String get rememberKeyPassphrase => 'Запоминать парольные фразы ключей';

  @override
  String get rememberKeyPassphraseTip =>
      'Сохраняет парольные фразы зашифрованных закрытых ключей, чтобы не вводить их заново после перезапуска. При отключении сохранённые на этом устройстве парольные фразы удаляются.';

  @override
  String sshKeyUnlockTip(String name) {
    return 'Введите парольную фразу закрытого ключа [$name].';
  }

  @override
  String get ungrouped => 'Без группы';

  @override
  String get containerReclaimable => 'Можно освободить';

  @override
  String get unused => 'Не используется';

  @override
  String get dangling => 'Висячий';

  @override
  String get pruneUnusedImages => 'Очистить неиспользуемые образы';

  @override
  String get pruneDanglingImages => 'Очистить висячие образы';

  @override
  String get pruneImages => 'Очистить образы';

  @override
  String get unusedTaggedImages => 'Неиспользуемые с тегами';

  @override
  String get pruneDanglingImagesTip => 'Удаляет только висячие образы.';

  @override
  String get pruneUnusedImagesTip =>
      'Также удаляет образы с тегами, не используемые контейнерами.';

  @override
  String get includeUnusedVolumesTip =>
      'Также удаляет тома, не используемые контейнерами.';

  @override
  String get pruneCommandPreview => 'Предпросмотр команды';

  @override
  String get pruneForceSshTip =>
      '-f пропускает интерактивное подтверждение и всегда включён при выполнении через SSH.';

  @override
  String get pruneVolumes => 'Очистить тома';

  @override
  String get pruneUnusedData => 'Очистить неиспользуемые данные';

  @override
  String get pull => 'Загрузить';

  @override
  String get invalidHostFormat =>
      'Некорректный формат хоста. Допустимы только символы IPv4, IPv6 и доменных имён.';

  @override
  String nameAlreadyExistsFmt(String name) {
    return '«$name» уже существует';
  }

  @override
  String get noJumpServerAvailable => 'Нет доступного промежуточного сервера.';

  @override
  String get keepForeground => 'Пожалуйста, держите приложение в фокусе!';

  @override
  String get keepStatusWhenErr => 'Сохранять статус сервера при ошибке';

  @override
  String get keepStatusWhenErrTip =>
      'Применимо только в случае ошибки выполнения скрипта';

  @override
  String get keyAuth => 'Аутентификация по ключу';

  @override
  String get lastFailure => 'Последний сбой';

  @override
  String get lastSuccess => 'Последний успех';

  @override
  String get letterCache => 'Обычный ввод с клавиатуры';

  @override
  String get letterCacheTip =>
      'Когда параметр включен, ввод проходит через обычный IME, что на некоторых системах позволяет избежать запросов защищенной клавиатуры в терминале.';

  @override
  String get linuxShellTip =>
      'С какой оболочки запускается терминал. Пусто — вернуть /bin/sh.';

  @override
  String get linuxDnsTip =>
      'DNS-сервер. Оставьте поле пустым, чтобы использовать значение по умолчанию.';

  @override
  String get linuxMirrorTip =>
      'Зеркало пакетов для выбранного дистрибутива. Оставьте поле пустым, чтобы использовать зеркало по умолчанию.';

  @override
  String linuxMirrorOf(String distro) {
    return 'Зеркало $distro';
  }

  @override
  String madeWithLove(String myGithub) {
    return 'Сделано $myGithub с ❤️';
  }

  @override
  String get maxRetryCount =>
      'Максимальное число попыток повторного подключения к серверу';

  @override
  String get mirror => 'Зеркало';

  @override
  String get needRestart => 'Требуется перезапуск приложения';

  @override
  String get newContainer => 'Создать контейнер';

  @override
  String get noConnectionStatsData => 'Нет данных статистики соединений';

  @override
  String get noPrivateKeyTip =>
      'Приватный ключ не существует, возможно, он был удален или есть ошибка в настройках.';

  @override
  String get noPromptAgain => 'Больше не спрашивать';

  @override
  String get openLastPath => 'Открыть последний путь';

  @override
  String get openLastPathTip =>
      'Для разных серверов будут сохранены разные записи, записывается путь при выходе';

  @override
  String get parseContainerStatsTip =>
      'Анализ статуса использования Docker может быть медленным';

  @override
  String get privateKey => 'Приватный ключ';

  @override
  String privateKeyNotFoundFmt(String keyId) {
    return 'Закрытый ключ [$keyId] не найден.';
  }

  @override
  String get bmcPowerOnAction => 'Включить';

  @override
  String get bmcShutdown => 'Выключить';

  @override
  String get bmcForceOff => 'Принудительно выключить';

  @override
  String get restart => 'Перезапустить';

  @override
  String get bmcPowerCycle => 'Полный перезапуск питания';

  @override
  String bmcPowerConfirm(String server, String resetType) {
    return 'Отправить на $server? Сервису будет послано «$resetType»';
  }

  @override
  String get bmcPowerDone => 'Состояние питания изменилось';

  @override
  String get bmcPowerAccepted =>
      'Принято, но состояние питания не изменилось. Мягкая операция зависит от ОС';

  @override
  String get bmcPowerUnsupported =>
      'Эта служба не поддерживает такой тип операции.';

  @override
  String get bmcUnauthorized => 'BMC отклонил учётную запись';

  @override
  String get bmcAccountMissing => 'Для этого BMC не задана учётная запись';

  @override
  String get bmcPowerOn => 'Включён';

  @override
  String get bmcPowerOff => 'Выключен';

  @override
  String get bmcCertRejected =>
      'Сертификат отклонён — проверьте его в настройках сервера';

  @override
  String get bmcNotAService => 'По этому адресу нет службы Redfish';

  @override
  String get bmcNoSystem => 'Служба не сообщила сведения ни об одной системе.';

  @override
  String get bmcSensorsTruncated => 'Показаны только первые датчики';

  @override
  String get bmcMultipleSystems => 'Показана только первая система';

  @override
  String get bmcTip =>
      'BMC — отдельный компьютер на материнской плате, доступный тогда, когда операционная система хоста недоступна. Настроенный здесь, он сообщает состояние питания и показания аппаратных датчиков, пока сервер выключен или завис. Требуется Redfish, он есть у большинства серверного оборудования примерно с 2016 года.';

  @override
  String get bmcCert => 'Сертификат';

  @override
  String get bmcCertPinned => 'Проверен и закреплён';

  @override
  String get bmcCertUnreviewed =>
      'Ещё не проверен — нажмите, чтобы посмотреть сертификат';

  @override
  String get bmcCertExpired => 'Просрочен.';

  @override
  String get bmcAddrInvalid =>
      'Адрес BMC должен быть URL, например https://10.0.0.9';

  @override
  String privateKeyFileUnreadable(String path, String reason) {
    return 'Не удалось прочитать файл закрытого ключа $path: $reason';
  }

  @override
  String get pushToken => 'Токен уведомлений';

  @override
  String get liveActivity => 'Активность в реальном времени';

  @override
  String get liveActivityTip =>
      'Показывает сеансы терминала на экране блокировки и в Dynamic Island. Имя сервера и состояние подключения видны без разблокировки устройства.';

  @override
  String get liveActivitySystemDisabled =>
      'iOS не разрешает. Переключатели находятся в разделах Настройки › ServerBox › Активности в реальном времени и Настройки › Face ID и код-пароль › Активности в реальном времени.';

  @override
  String get proxyCommandNeedsLinux =>
      'ProxyCommand выполняется в среде Linux на этом устройстве. Сначала установите систему Linux.';

  @override
  String get pvePasswordRequired =>
      'Требуется пароль PVE. Задайте его в настройках сервера.';

  @override
  String get pveOtpRequired =>
      'На этом сервере PVE включена двухфакторная аутентификация. Введите код OTP.';

  @override
  String get pveOtpCodeRequired => 'Требуется код OTP.';

  @override
  String get pveOtpVerificationFailed =>
      'Проверка OTP не удалась. Попробуйте снова с новым кодом.';

  @override
  String get pveOtpTitle => 'Проверка OTP';

  @override
  String get pveOtpLabel => 'Код OTP';

  @override
  String get pveInvalidResponseBody =>
      'Вход в PVE вернул некорректное тело ответа.';

  @override
  String get pveInvalidResponseData =>
      'В ответе PVE на вход отсутствует допустимое поле data.';

  @override
  String get pveMissingAuthTicket =>
      'Вход в PVE выполнен, но билет аутентификации не возвращён.';

  @override
  String get pveLoadingConnect => 'Подключение…';

  @override
  String get pvePassword => 'Пароль PVE';

  @override
  String get pvePasswordHint =>
      'Требуется и при использовании аутентификации по SSH-ключу.';

  @override
  String get read => 'Чтение';

  @override
  String get recentConnections => 'Недавние соединения';

  @override
  String get rememberPwdInMem => 'Запомнить пароль в памяти';

  @override
  String get rememberPwdInMemTip =>
      'Этот пароль нужен для управления контейнерами, приостановки и подобных операций.';

  @override
  String get remotePath => 'Удаленный путь';

  @override
  String rootfsUpdateTip(
    String distro,
    String installed,
    String latest,
    String pm,
  ) {
    return 'Установлен $distro $installed; доступно обновление до $latest. При обновлении весь контейнер будет загружен заново и заменён, поэтому данные в $pm будут потеряны.';
  }

  @override
  String linuxSystemInUse(String name) {
    return 'Закройте терминалы на $name, прежде чем удалять';
  }

  @override
  String get rootfsSubtitle =>
      'Пользовательское окружение Linux на этом устройстве';

  @override
  String rootfsInstallTip(String distro, String version, int size) {
    return 'Скачивает $distro $version (около $size МБ) и распаковывает на устройстве.';
  }

  @override
  String get sameIdServerExist => 'Сервер с таким ID уже существует.';

  @override
  String get second => 'с';

  @override
  String get serverFilesUnavailableTip =>
      'Подключитесь к этому серверу по SSH или установите Monitor и включите файловый API.';

  @override
  String get back => 'Назад';

  @override
  String get history => 'История';

  @override
  String get homeDir => 'Домашняя папка';

  @override
  String selected(int count) {
    return 'Выбрано: $count';
  }

  @override
  String get sendTo => 'Отправить в…';

  @override
  String get serverFuncBtns => 'Кнопки функций сервера';

  @override
  String get serverOrder => 'Порядок серверов';

  @override
  String get serverOverview => 'Обзор серверов';

  @override
  String get serverOverviewTip =>
      'Показывать сводку вверху списка серверов и панель серверов над открытым сервером';

  @override
  String get serverTabEmpty => 'Серверов пока нет';

  @override
  String get serverTabConnBadge => 'Число подключений на вкладке сервера';

  @override
  String get serverTabConnBadgeTip =>
      'Количество подключённых серверов, например 2/4.';

  @override
  String get serverTabRequired => 'Вкладку сервера нельзя удалить';

  @override
  String get shareCodeHint =>
      'Передайте эти цифры получателю отдельно. В QR-коде их нет.';

  @override
  String get shareCodePrompt => '6-значный код';

  @override
  String get shareCodeTitle => 'Одноразовый код';

  @override
  String get shareExpired =>
      'Срок действия этих данных истёк. Попросите отправить новые.';

  @override
  String get shareImportFile => 'Из полученного файла';

  @override
  String get shareImportTitle => 'Импорт общего сервера';

  @override
  String get shareIncludesKey => 'В передаваемые данные включён закрытый ключ.';

  @override
  String get shareOmittedBmc =>
      'Учётные данные BMC. Адрес включён, а учётные данные — нет.';

  @override
  String get shareOmittedJump =>
      'Промежуточный сервер, поскольку на этом устройстве он хранится как отдельный сервер.';

  @override
  String get shareOmittedKeyPath =>
      'Файл ключа, поскольку путь к нему действителен только на этом устройстве.';

  @override
  String get shareOmittedMissingKey =>
      'Закрытый ключ, поскольку его нет в хранилище ключей этого устройства.';

  @override
  String get shareOmittedTip =>
      'Не включено; получателю потребуется настроить:';

  @override
  String get sharePassphraseTip =>
      'Эта парольная фраза шифрует файл. Она нужна получателю для импорта сервера, и восстановить её невозможно.';

  @override
  String shareQrTip(int minutes) {
    return 'Данные подключения в этом QR-коде зашифрованы. Срок действия истечёт через $minutes мин.';
  }

  @override
  String get shareScanQr => 'Сканировать QR-код';

  @override
  String shareServerExists(String name) {
    return 'Сервер «$name» на этом устройстве уже использует этот адрес. Всё равно импортировать?';
  }

  @override
  String get shareTooBigForQr =>
      'Данные слишком велики для QR-кода. Отправьте их как файл.';

  @override
  String get shareTooNew =>
      'Эти данные созданы в более новой версии ServerBox. Обновите приложение, чтобы открыть их.';

  @override
  String get shareUnreadable =>
      'Это недопустимые данные ServerBox для общего доступа.';

  @override
  String get shareVia => 'Способ отправки';

  @override
  String get sftpDlPrepare => 'Подготовка подключения...';

  @override
  String get sftpEditorTip =>
      'Оставьте поле пустым, чтобы использовать встроенный редактор приложения. Можно указать, например, `vim` (рекомендуется задавать его через переменную окружения `EDITOR`).';

  @override
  String get sftpRmrDirSummary =>
      'Использовать `rm -r` в SFTP для удаления папок';

  @override
  String get sftpSSHConnected => 'SFTP подключен...';

  @override
  String get sftpShowFoldersFirst => 'Показывать папки в начале';

  @override
  String get sftpUnavailableUseScp =>
      'Если у этого хоста нет подсистемы SFTP, как у многих встраиваемых устройств, переключите передачу файлов на SCP в настройках сервера.';

  @override
  String get sshFileTransportTip =>
      'SFTP подходит для любого современного устройства. SCP — для старого или встраиваемого хоста, у SSH-сервера которого нет подсистемы SFTP: ему нужна команда `scp` и оболочка, в которой есть и обычные файловые утилиты (`find`, `stat`, `mv`, `chmod`).';

  @override
  String get specifyDev => 'Указать устройство';

  @override
  String get specifyDevTip =>
      'Сетевой трафик по умолчанию считается по всем устройствам; укажите одно здесь';

  @override
  String get tempIsCelsiusTip =>
      'Если включено, температура считывается в градусах Цельсия, а не в тысячных долях градуса. Включайте только при неверном отображении (например, 0,1 °C вместо 58 °C).';

  @override
  String get diskCountsNetwork =>
      'Учитывать сетевые файловые системы в общем объёме';

  @override
  String get diskCountsNetworkTip =>
      'Сетевые файловые системы, например NFS и SMB, всегда отображаются в списке. Их объём относится к другому компьютеру и по умолчанию не входит в общий объём дисков. Параметр действует только при сборе состояния по SSH; при работе через Monitor действует собственная настройка Monitor.';

  @override
  String get diskCountsNetworkAgentTip =>
      'Сетевые файловые системы, например NFS и SMB, всегда отображаются в списке. Их объём относится к другому компьютеру и по умолчанию не входит в общий объём дисков — именно этот итог Monitor сохраняет в истории и по нему проверяет предупреждения о диске.';

  @override
  String spentTime(String time) {
    return 'Затрачено времени: $time';
  }

  @override
  String get sshConfigFound => 'В системе найдена конфигурация SSH.';

  @override
  String get sshConfigImport => 'Импорт конфигурации SSH';

  @override
  String get sshConfigImportPermission =>
      'Разрешить приложению читать ~/.ssh/config и автоматически импортировать оттуда настройки серверов?';

  @override
  String get sshConfigImportTip =>
      'Предложение прочитать ~/.ssh/config при создании первого сервера';

  @override
  String sshHostKeyChangedDesc(String serverName) {
    return 'Ключ SSH-хоста $serverName изменился. Продолжайте подключение, только если доверяете этому серверу.';
  }

  @override
  String get sshHostKeyType => 'Тип ключа хоста SSH';

  @override
  String get sshKnownHostKeys => 'Известные хосты';

  @override
  String get sshKnownHostKeysTip => 'Ключи хостов, принятые этим приложением';

  @override
  String sshHostKeyNewDesc(String serverName) {
    return 'Получен новый ключ SSH-хоста от $serverName. Проверьте отпечаток, прежде чем доверять ему.';
  }

  @override
  String sshHostKeyStoredFingerprint(String fingerprint) {
    return 'Сохранённый отпечаток: $fingerprint';
  }

  @override
  String get sshVerificationCode => 'Код подтверждения';

  @override
  String get sshConfigManualSelect => 'Выбрать файл конфигурации SSH вручную?';

  @override
  String get sshConfigPermissionDenied =>
      'Невозможно получить доступ к файлу конфигурации SSH из-за разрешений macOS.';

  @override
  String get sshTermHelp =>
      'Когда терминал можно прокручивать, горизонтальное перетаскивание позволяет выделить текст. Нажатие на кнопку клавиатуры включает/выключает клавиатуру. Иконка файла открывает текущий путь SFTP. Кнопка буфера обмена копирует содержимое, когда текст выделен, и вставляет содержимое из буфера обмена в терминал, когда текст не выделен, а в буфере есть содержимое. Иконка кода вставляет сниппеты в терминал и выполняет их.';

  @override
  String get sshVirtualKeyAutoOff =>
      'Автоматическое переключение виртуальных клавиш';

  @override
  String get supportFmtArgs => 'Поддерживаются следующие форматы аргументов:';

  @override
  String get suspendTip => 'Для suspend требуются права root и systemd.';

  @override
  String switchTo(String val) {
    return 'Переключиться на $val';
  }

  @override
  String get syncedData => 'Синхронизируемые данные';

  @override
  String get syncSecrets => 'Пароли sudo и ключи API';

  @override
  String get keyPassphrases => 'Парольные фразы ключей';

  @override
  String get syncFiles => 'Шрифты, изображения и Skills';

  @override
  String get syncRemoteTooNew =>
      'Синхронизируемые данные созданы в более новой версии ServerBox. Обновите приложение, чтобы продолжить синхронизацию.';

  @override
  String get syncPasswordMismatch =>
      'Синхронизированные данные зашифрованы другим паролем резервной копии. Введите пароль, используемый на других ваших устройствах.';

  @override
  String get syncUnreachable =>
      'Не удалось подключиться к сервису синхронизации. Проверьте подключение к сети и повторите попытку.';

  @override
  String get termFontSizeTip =>
      'Эта настройка повлияет на размер терминала (ширина и высота). Вы можете масштабировать страницу терминала, чтобы изменить размер шрифта текущей сессии.';

  @override
  String get textScalerTip =>
      '1.0 => 100% (исходный размер), применяется только к части шрифтов на странице сервера, изменение не рекомендуется.';

  @override
  String get times => 'Раз';

  @override
  String get trySudo => 'Попробовать использовать sudo';

  @override
  String get sudoPromptNotFound => 'В данный момент нет запроса пароля sudo.';

  @override
  String get updateServerStatusInterval =>
      'Интервал обновления статуса сервера';

  @override
  String get useNoPwd => 'Без пароля';

  @override
  String get usePodmanByDefault => 'Использовать Podman по умолчанию';

  @override
  String get priority => 'Приоритет';

  @override
  String get used => 'Использовано';

  @override
  String get viewDetails => 'Просмотр деталей';

  @override
  String get virtKeyHelpIME => 'Включить/выключить клавиатуру';

  @override
  String get virtKeyHelpSFTP => 'Открыть текущий путь в SFTP.';

  @override
  String get virtKeyHelpSnippet =>
      'Выбрать сниппет и выполнить его в этом терминале.';

  @override
  String get virtKeyHelpTmux => 'Переключение между сессиями и окнами tmux.';

  @override
  String get virtKeyIntroActions => 'Быстрые действия';

  @override
  String get virtKeyIntroActionsTip =>
      'Эти клавиши ничего не вводят, а открывают нужное. Удерживайте клавишу, чтобы прочитать, что она делает.';

  @override
  String get virtKeyIntroCustomizeTip =>
      'В настройках терминала их можно переставить, включить другие (файлы, sudo, F1–F12…) или скрыть те, которыми вы не пользуетесь.';

  @override
  String get virtKeyIntroModifiers => 'Модификаторы';

  @override
  String get virtKeyIntroModifiersTip =>
      'Нажмите одну, чтобы включить, затем букву на клавиатуре. Она действует ровно на одну клавишу.';

  @override
  String get virtKeyIntroNav => 'Перемещение курсора';

  @override
  String get virtKeyIntroNavTip =>
      'Эти клавиши двигают курсор. Удерживайте стрелку, чтобы повторять её.';

  @override
  String get virtKeyIntroSelect =>
      'Пока в терминале есть что прокручивать, перетаскивание вбок выделяет текст.';

  @override
  String get virtKeyRows => 'Строк показывать сразу';

  @override
  String get virtKeyRowsTip =>
      'Остальные — на отдельной странице, пролистываемой вбок.';

  @override
  String get waitConnection => 'Пожалуйста, дождитесь установки соединения';

  @override
  String get wakeLock => 'Не выключать экран';

  @override
  String get watchNotPaired => 'Apple Watch не сопряжены';

  @override
  String get webdavSettingEmpty => 'Настройки WebDAV не заданы';

  @override
  String get whenOpenApp => 'При открытии приложения';

  @override
  String get wolTip =>
      'После настройки WOL (Wake-on-LAN) при каждом подключении к серверу отправляется запрос WOL.';

  @override
  String get write => 'Запись';

  @override
  String get writeScriptFailTip =>
      'Запись скрипта не удалась — возможно, нет прав или директория не существует.';

  @override
  String get sshPasswordChangeRequiredTip =>
      'Срок действия пароля истёк. Откройте терминал, чтобы сменить его, затем обновите сохранённый пароль.';

  @override
  String get writeScriptTip =>
      'Только для серверов, подключённых по SSH: после подключения скрипт будет записан в `~/.config/server_box` \n | `/tmp/server_box` для мониторинга состояния системы. Вы можете проверить содержимое скрипта.';

  @override
  String get menuGitHubRepository => 'Репозиторий GitHub';

  @override
  String get podmanDockerEmulationDetected =>
      'Обнаружена эмуляция Podman Docker. Пожалуйста, переключитесь на Podman в настройках.';

  @override
  String get betaTip =>
      'Функция ещё в бета-тестировании. Её работа не гарантируется.';

  @override
  String get portForward_startPrompt =>
      'Добавьте правило проброса порта, чтобы начать';

  @override
  String get portForward_localHost => 'Локальный хост';

  @override
  String get portForward_localPort => 'Локальный порт';

  @override
  String get portForward_remoteHost => 'Удалённый хост';

  @override
  String get portForward_remotePort => 'Удалённый порт';

  @override
  String portForward_deleteConfirmFmt(String name) {
    return 'Удалить $name?';
  }

  @override
  String get sponsor => 'Спонсор';

  @override
  String get sortByJoinTime => 'По времени добавления';

  @override
  String get tmuxAutoAttach => 'Автоподключение к tmux';

  @override
  String get tmuxAuto => 'Автоматический tmux';

  @override
  String get tmuxAutoTip =>
      'Автоматически запускать tmux или подключаться к нему при соединении по SSH';

  @override
  String get tmuxSessionSelector => 'Выбор сессии';

  @override
  String get tmuxSessionSelectorTip =>
      'Показывать выбор сессии при подключении';

  @override
  String get tmuxDefaultSessionName => 'Имя сессии по умолчанию';

  @override
  String get tmuxSessionName => 'Имя сессии';

  @override
  String get tmuxNewSession => 'Новая сессия';

  @override
  String get tmuxNewWindow => 'Новое окно';

  @override
  String get tmuxNoWindowsFound => 'Окон не найдено';

  @override
  String tmuxWindowCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count окна',
      many: '$count окон',
      few: '$count окна',
      one: '1 окно',
    );
    return '$_temp0';
  }

  @override
  String get tmuxAttached => 'Подключена';

  @override
  String get tmuxSkip => 'Пропустить';

  @override
  String get tmuxNotAvailable => 'tmux недоступен';

  @override
  String containerSegmentsMismatch(int count) {
    return 'Неожиданное количество сегментов в ответе контейнера: $count';
  }

  @override
  String get containerOperationInProgress =>
      'Уже выполняется другая операция с контейнером';

  @override
  String processCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count процесса',
      many: '$count процессов',
      few: '$count процесса',
      one: '$count процесс',
    );
    return '$_temp0';
  }

  @override
  String get processParseUnsupportedOutput =>
      'Формат списка процессов не поддерживается.';

  @override
  String get processParseInvalidRows =>
      'Не удалось прочитать некоторые записи процессов.';

  @override
  String get processParseInvalidWindowsJson =>
      'Не удалось прочитать ответ со списком процессов Windows.';

  @override
  String get processParseInvalidWindowsRows =>
      'Не удалось прочитать некоторые записи процессов Windows.';

  @override
  String get processKillTargetChanged =>
      'Процесс изменился или завершился. Обновите список и повторите попытку.';

  @override
  String get processSearchHint => 'Имя, пользователь или PID';

  @override
  String processShowKernelThreads(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Показать потоки ядра: $count',
      one: 'Показать $count поток ядра',
    );
    return '$_temp0';
  }

  @override
  String get processForceKill => 'Завершить принудительно';

  @override
  String get processStarted => 'Запущено';

  @override
  String get processThreads => 'Потоки';

  @override
  String get watchServers => 'Серверы на часах';

  @override
  String get watchServersTip =>
      'Часы сами обращаются к Monitor, поэтому доступны только серверы с Monitor.';

  @override
  String get watchNoMonitorServer => 'Нет серверов с настроенным Monitor.';

  @override
  String get legacyStatusGoneTitle => 'URL-адреса статуса больше не работают';

  @override
  String get legacyStatusGoneBody =>
      'Приложение для часов и виджеты читали адрес `/status`, введённый вручную. Эта конечная точка удалена: она возвращала только текущие значения текстом, поэтому графики были невозможны.\n\nТеперь они читают аутентифицированный API Monitor, строят графики и синхронизируются с приложением сами. Настройте сервер в приложении один раз — часы и виджеты подхватят его.';

  @override
  String get services => 'Службы';

  @override
  String get status => 'Состояние';

  @override
  String get enable => 'Включить';

  @override
  String get disable => 'Отключить';

  @override
  String get starting => 'Запускается';

  @override
  String get stopping => 'Останавливается';

  @override
  String get serviceManagerUnsupported => 'Неподдерживаемый менеджер служб';

  @override
  String get serviceManagerUnsupportedTip =>
      'Этот сервер использует менеджер служб, который ServerBox пока не поддерживает. Поддерживаются systemd, procd и OpenRC.';

  @override
  String serviceManagerFmt(String manager) {
    return 'Управляется через $manager';
  }

  @override
  String get serviceListFailed => 'Не удалось получить список служб';

  @override
  String get serviceDetailsUnavailable =>
      'Некоторые сведения о службах недоступны';

  @override
  String get serviceDetailsUnavailableTip =>
      'Список доступен, но менеджер не вернул все сведения о состоянии или автозапуске.';

  @override
  String get systemdUserScopeMissing => 'Пользовательские юниты не показаны';

  @override
  String get systemdUserScopeMissingTip =>
      'У этой учётной записи нет пользовательской шины сеанса на сервере, поэтому показаны только системные юниты.';

  @override
  String get serviceSearchHint => 'Имя юнита';

  @override
  String get serviceNeedsAttention => 'Требует внимания';

  @override
  String serviceOtherUnits(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Другие units: $count',
      one: 'Ещё $count unit',
    );
    return '$_temp0';
  }

  @override
  String get serviceUnit => 'Юнит';

  @override
  String get serviceUnitType => 'Тип';

  @override
  String get serviceScope => 'Область';

  @override
  String get serviceStartup => 'Запуск';

  @override
  String serviceUpFor(String duration) {
    return 'Работает: $duration';
  }

  @override
  String serviceDownFor(String duration) {
    return 'Остановлен: $duration';
  }

  @override
  String serviceNextIn(String duration) {
    return 'Следующий запуск через $duration';
  }

  @override
  String serviceStoppedAgo(String duration) {
    return 'Остановлена $duration назад';
  }

  @override
  String serviceExitStatus(int code) {
    return 'код завершения $code';
  }

  @override
  String get serviceFullJournal => 'Полный журнал';

  @override
  String get serviceUnitFile => 'Файл юнита';

  @override
  String serviceJournalRecent(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Последние строки: $count',
      one: 'Последняя строка',
    );
    return '$_temp0';
  }

  @override
  String get serviceJournalUnreadable =>
      'Эта учётная запись не может читать journal';

  @override
  String get serverUnreachable =>
      'Не удалось выполнить команду на этом сервере';

  @override
  String get containerNoRuntime => 'Здесь нет среды выполнения контейнеров';

  @override
  String get containerNoRuntimeTip =>
      'Ни `docker`, ни `podman` не ответили на этой машине. Если один из них установлен для другой учётной записи, включите «Попробовать использовать sudo» в настройках.';

  @override
  String get containerUnreadable =>
      'Среда выполнения контейнеров ответила в неожиданном формате';

  @override
  String get power => 'Питание';

  @override
  String get fan => 'Вентилятор';

  @override
  String get clockSpeed => 'Частота';

  @override
  String get vendor => 'Производитель';

  @override
  String get continueInTerminal => 'Продолжить в терминале';

  @override
  String get askAiRiskUnknown => 'Не определено';

  @override
  String get agentLocalExec => 'Выполнять команды на этом устройстве';

  @override
  String get agentLocalExecTip =>
      'Позволяет Agent выполнять команды на этом устройстве в соответствии с выбранным режимом разрешений';

  @override
  String get agentLocalExecRootfsTip =>
      'Позволяет агенту работать локально, в пределах контейнера Linux, установленного ServerBox';

  @override
  String get agentRedact => 'Скрывать секреты перед отправкой';

  @override
  String macDmgImportedPartly(String path) {
    return 'Данные ранее установленной сборки импортированы. Загруженные файлы остались в $path.';
  }

  @override
  String get bmcAccount => 'Учётная запись';

  @override
  String get bmcAccountUnset =>
      'Не выбрана — нажмите, чтобы выбрать или создать';

  @override
  String bmcAccountShared(int count) {
    return 'Используется на $count серверах';
  }

  @override
  String get bmcAccounts => 'Учётные записи BMC';

  @override
  String get bmcAccountSharedTip => 'Изменение здесь затронет их все.';

  @override
  String bmcAccountInUse(int count) {
    return 'Её используют $count серверов. Адрес останется, учётная запись — нет.';
  }

  @override
  String get bmcStaleWrite =>
      'BMC изменился во время записи. Повторите попытку.';

  @override
  String get bmcWriteInProgress =>
      'Уже выполняется другая операция записи BMC.';

  @override
  String get privacyBlur => 'Приватность в фоне';

  @override
  String get privacyBlurTip => 'Скрывать содержимое приложения в переключателе';

  @override
  String get floatReturnToTab => 'Вернуть во вкладку';

  @override
  String get termInFloatWindow => 'Этот терминал открыт в плавающем окне';

  @override
  String get globeEnabledTip =>
      'Показывать серверы на глобусе там, где находятся их адреса. Выключено убирает кнопку и прекращает любые запросы.';

  @override
  String get geoShardsConsentAttribution =>
      'IP-геолокация от [DB-IP](https://db-ip.com), CC BY 4.0.';

  @override
  String get geoMissPrivate => 'Частный адрес';

  @override
  String get geoMissNoData => 'Нет данных о местоположении';

  @override
  String get globeGuide =>
      'Нажмите здесь, чтобы увидеть серверы на глобусе — там, где находятся их адреса.';

  @override
  String get publicIp => 'Публичный IP';

  @override
  String get geoData => 'Данные городского уровня';

  @override
  String get geoDataTip =>
      'После загрузки для всех геолокационных запросов используются данные, хранящиеся на этом устройстве. Адреса серверов и сведения о запросах не передаются сервису загрузки.';

  @override
  String get geoDataMissing => 'Не загружены';

  @override
  String get geoDataUnreachable => 'Не удалось получить данные.';

  @override
  String get geoDataRemoveFailed => 'Не удалось удалить данные.';

  @override
  String geoDataCurrent(String month) {
    return '$month уже установлен.';
  }

  @override
  String geoDataConsent(String download, String disk) {
    return '**Размер загрузки: $download · Место на устройстве: $disk.** Полный набор данных хранится на этом устройстве, а все последующие геолокационные запросы выполняются локально. Адреса серверов и сведения о запросах не передаются сервису загрузки.\n\nОбновляется ежемесячно. Новая версия заменяет установленные данные, не сохраняя дополнительную копию. Данные можно удалить в любой момент.';
  }

  @override
  String get benchmark => 'Тест производительности';

  @override
  String get benchmarkNoRuns => 'Результатов тестирования пока нет.';

  @override
  String get benchmarkRunning => 'Выполняется тест производительности';

  @override
  String get benchmarkStartFailed =>
      'Не удалось запустить тест производительности';

  @override
  String get benchmarkCancelConfirm =>
      'Остановить этот тест? Все полученные результаты будут потеряны.';

  @override
  String get benchmarkDeleteConfirm => 'Удалить результат этого теста?';

  @override
  String get benchmarkNothingSelected =>
      'Все этапы отключены. Будет собрана только информация о системе; это займёт несколько секунд.';

  @override
  String get benchmarkDiskTip =>
      'fio с четырьмя размерами блоков; около 3 минут. Записывает тестовый файл размером 2 ГБ в рабочий каталог и требует столько же свободного места.';

  @override
  String get benchmarkNetworkTip =>
      'iperf3 с общедоступными серверами; около 4 минут.';

  @override
  String get benchmarkReducedNetwork => 'Меньше расположений';

  @override
  String benchmarkReducedNetworkTip(String full, String reduced) {
    return 'Три расположения вместо семи. Примерный объём трафика снизится с $full до $reduced.';
  }

  @override
  String get benchmarkCpuTip =>
      'Загружает Geekbench, проприетарную программу, и публикует результат на общедоступной странице geekbench.com, включая модель процессора, число ядер и объём памяти.';

  @override
  String get benchmarkIpInfoTip =>
      'Передаёт публичный адрес этого сервера сервису ip-api.com по незашифрованному протоколу HTTP.';

  @override
  String get benchmarkIpInfo => 'Узнать владельца IP-адреса';

  @override
  String get benchmarkPreferBin => 'Загрузить fio и iperf3';

  @override
  String get benchmarkPreferBinTip =>
      'Загружает их с GitHub вместо использования пакетов хоста. Включайте только в том случае, если на хосте не установлена ни одна из этих программ.';

  @override
  String get benchmarkWorkDir => 'Рабочий каталог';

  @override
  String get benchmarkWorkDirTip =>
      'Определяет файловую систему для тестирования диска. Если оставить поле пустым, будет использован домашний каталог учётной записи.';

  @override
  String get benchmarkAdvanced => 'Дополнительно';

  @override
  String get benchmarkCompare => 'Сравнить';

  @override
  String get benchmarkRerun => 'Повторить';

  @override
  String get benchmarkThroughput => 'Пропускная способность';

  @override
  String get benchmarkBlockSize => 'Блок';

  @override
  String get benchmarkPeakDisk => 'Пик диска';

  @override
  String get benchmarkBestDown => 'Макс. загрузка';

  @override
  String get benchmarkPublicBadge => 'Публично на geekbench.com';

  @override
  String get benchmarkPlainHttpBadge => 'Обычный HTTP';

  @override
  String get benchmarkPublic => 'Публичный';

  @override
  String get benchmarkCopySummary => 'Сводка в Markdown';

  @override
  String get benchmarkCopyJson => 'Исходный JSON';

  @override
  String get benchmarkFilterIssues => 'Проблемы';

  @override
  String get benchmarkPickCompare => 'Выберите запуск для сравнения';

  @override
  String get benchmarkNoComparable =>
      'Для сравнения нужно не менее двух завершённых запусков.';

  @override
  String benchmarkEstimatedTime(int minutes) {
    return 'Около $minutes мин.';
  }

  @override
  String benchmarkEstimatedTraffic(String size) {
    return 'Около $size трафика';
  }

  @override
  String get benchmarkPhaseSystem => 'Чтение информации о системе';

  @override
  String get benchmarkPhaseDisk => 'Тестирование диска';

  @override
  String get benchmarkPhaseNetwork => 'Тестирование сети';

  @override
  String get benchmarkPhaseCpu => 'Тестирование процессора';

  @override
  String get benchmarkPhaseDone => 'Завершение';

  @override
  String get benchmarkResultUnreadable =>
      'Не удалось прочитать этот результат как JSON. Ниже приведён исходный текст.';

  @override
  String get benchmarkViewOnGeekbench => 'Открыть в Geekbench';

  @override
  String get benchmarkSingleCore => 'Одно ядро';

  @override
  String get benchmarkMultiCore => 'Несколько ядер';

  @override
  String get benchmarkIops => 'IOPS';

  @override
  String get benchmarkSend => 'Отправка';

  @override
  String get benchmarkRecv => 'Получение';

  @override
  String get benchmarkLatency => 'Задержка';

  @override
  String get benchmarkVirt => 'Виртуализация';

  @override
  String get benchmarkRawLog => 'Журнал выполнения';

  @override
  String benchmarkUpstream(String version) {
    return 'На основе Yet Another Bench Script ($version)';
  }

  @override
  String get benchmarkPhaseStarting => 'Запуск';

  @override
  String get benchmarkNoOutputYet =>
      'Вывода пока нет. Перед выводом первой строки YABS проверяет доступность google.com и icanhazip.com. В сетях, где заблокирован хотя бы один из этих сайтов, проверка может занять несколько минут.';

  @override
  String get tagsEmptyTip =>
      'Тегов пока нет. Добавьте тег при редактировании сервера, и он появится здесь.';

  @override
  String get benchmarkNoServers =>
      'Сначала добавьте сервер, затем вернитесь, чтобы запустить бенчмарк.';

  @override
  String get schemaTooNewTitle => 'Эти данные новее приложения';

  @override
  String schemaTooNewBody(int stored, int supported) {
    return 'Они записаны более новой версией ServerBox (версия хранилища v$stored); эта версия читает данные до v$supported. Данные не изменялись.';
  }

  @override
  String get schemaTooNewReinstall =>
      'Переустановите более новую версию, и все данные снова откроются как прежде.';

  @override
  String get schemaTooNewPwdRepeat => 'Повторите пароль';

  @override
  String get schemaTooNewPwdMismatch => 'Пароли не совпадают';

  @override
  String get schemaTooNewWipe => 'Удалить все данные';

  @override
  String get schemaTooNewWipeConfirm =>
      'Все серверы, ключи, сниппеты и настройки на этом устройстве будут удалены без возможности отмены. Экспортированная здесь резервная копия станет единственной оставшейся копией.';

  @override
  String get schemaTooNewWipeDone =>
      'Данные удалены. Откройте приложение снова, чтобы начать с чистого листа.';

  @override
  String get schemaTooNewWipeFailed =>
      'Не удалось удалить часть данных, и эта версия по-прежнему не может открыть оставшиеся данные. Переустановите более новую версию, чтобы получить к ним доступ.';

  @override
  String get systemUsers => 'Пользователи';

  @override
  String get userManagerLinuxOnly =>
      'Управление системными пользователями сейчас поддерживается только на серверах Linux.';

  @override
  String get userRegularAccount => 'Обычные';

  @override
  String get userCurrentAccount => 'Текущая учётная запись';

  @override
  String get userSystemAccount => 'Системная учётная запись';

  @override
  String get userUid => 'UID';

  @override
  String get userLoginStatus => 'Состояние';

  @override
  String get userLoginEnabled => 'Вход разрешён';

  @override
  String get userDetailAccount => 'Учётная запись';

  @override
  String get userDetailSecurity => 'Безопасность';

  @override
  String get userSshKeys => 'Ключи SSH';

  @override
  String get userExpires => 'Истекает';

  @override
  String get userNever => 'Никогда';

  @override
  String get userPasswordSet => 'Задано';

  @override
  String get userPasswordLocked => 'Заблокировано';

  @override
  String get userPasswordNone => 'Нет';

  @override
  String get userSuperuser => 'Суперпользователь';

  @override
  String get userOpenShell => 'Открыть оболочку';

  @override
  String get userRootChangesWarning =>
      'Изменения пользователя root сразу применяются ко всем сеансам.';

  @override
  String get userComment => 'Комментарий';

  @override
  String get userPrimaryGroup => 'Основная группа';

  @override
  String get userSupplementaryGroups => 'Дополнительные группы';

  @override
  String get userLoginShell => 'Оболочка входа';

  @override
  String get userCreateHome => 'Создать домашний каталог';

  @override
  String get userMoveHome =>
      'Переместить существующий домашний каталог при изменении пути';

  @override
  String get userRemoveHome => 'Удалить домашний каталог';

  @override
  String get userPasswordCreateTip =>
      'Оставьте пароль пустым, чтобы создать учётную запись с заблокированным входом по паролю.';

  @override
  String get userPasswordEditTip =>
      'Оставьте поле пустым, чтобы сохранить текущий пароль.';

  @override
  String funcUnavailableFmt(String func) {
    return '$func недоступно через это подключение к серверу.';
  }

  @override
  String get rangeLive => 'В реальном времени';

  @override
  String get diskIo => 'Диск (ввод-вывод)';

  @override
  String get peak => 'пик';

  @override
  String get hardware => 'Оборудование';

  @override
  String get cores => 'Ядра';

  @override
  String get historyNoStored =>
      'Историю хранит только Monitor. Это подключение хранит то, что приложение получило с момента подключения.';

  @override
  String get noHistoryYet => 'Измерений ещё нет';

  @override
  String get noData => 'нет данных';

  @override
  String get from => 'С';

  @override
  String get to => 'По';

  @override
  String get beyondRetention => 'За пределами того, что хранит этот Monitor';

  @override
  String agentRetentionFmt(String kept) {
    return 'Monitor хранит $kept';
  }

  @override
  String get agentServerTools => 'Инструменты серверов';

  @override
  String get agentServerToolsTip =>
      'Выполняйте команды на сервере, читайте и записывайте файлы, подключайтесь к другим хостам по SSH и используйте функции ServerBox.';

  @override
  String get agentTerminalTools => 'Терминал';

  @override
  String get agentTerminalToolsTip =>
      'Читайте содержимое экрана терминала и выполняйте команды на соответствующем сервере.';

  @override
  String get agentToolTerminalScreen => 'Прочитать экран';

  @override
  String get agentProviders => 'Провайдеры';

  @override
  String get agentProvidersTip => 'Ключи API, модели и модель для нового чата';

  @override
  String get agentToolsTip => 'Что может использовать Agent, и его серверы MCP';

  @override
  String get agentSnippetToolsTip =>
      'Просматривайте, добавляйте, изменяйте и удаляйте сниппеты.';

  @override
  String get agentVirtToolsTip =>
      'Чтение ВМ и контейнеров, загруженных вкладкой «Виртуализация».';

  @override
  String get agentBenchmarkToolsTip =>
      'Чтение результатов бенчмарка; запуск или остановка с вашего одобрения.';

  @override
  String get agentRemoteDesktopToolsTip =>
      'Список профилей удалённого рабочего стола; подключение и отключение с вашего одобрения.';

  @override
  String get agentSkills => 'Навыки';

  @override
  String get agentSkillsTip =>
      'Инструкции для определённых задач, устанавливаются с GitHub или по ссылке';

  @override
  String get agentPermissions => 'Разрешения';

  @override
  String get agentEmptyHint => 'Выполняйте действия на сервере.';

  @override
  String get agentTerminalEmptyHint =>
      'Читайте текущий терминал и выполняйте команды в нём.';

  @override
  String oldestSampleFmt(String time) {
    return 'самый старый замер $time';
  }

  @override
  String get rangeEndsBeforeItStarts =>
      'Конец диапазона должен быть позже его начала.';

  @override
  String get samples => 'замеров';

  @override
  String get unavailable => 'недоступно';

  @override
  String get metricUnavailableTip =>
      'Остальная часть страницы не затронута. Проверьте на хосте команду, из которой берётся это значение.';

  @override
  String get waitingFirstSample => 'Ожидание первого замера';

  @override
  String atTimeFmt(String time) {
    return 'в $time';
  }

  @override
  String get stored => 'сохранено';

  @override
  String lastSampleFmt(String ago) {
    return 'Последний замер: $ago';
  }

  @override
  String staleSinceFmt(String ago, String time) {
    return 'Всё, что ниже, — на $time ($ago).';
  }

  @override
  String noDataBeforeFmt(String time) {
    return 'нет данных до $time';
  }

  @override
  String loadingRangeFmt(String range) {
    return 'Загрузка $range…';
  }

  @override
  String noStoredHistoryFor(String metric) {
    return 'Нет сохранённой истории для «$metric»';
  }

  @override
  String devicesFmt(int count) {
    return 'устройств: $count';
  }

  @override
  String devicesBusiestFmt(int count, String name) {
    return 'устройств: $count · самое загруженное — $name';
  }

  @override
  String devicesPlottedFmt(int plotted, int total) {
    return '$plotted из $total устройств';
  }

  @override
  String sensorsHottestFmt(int count, String name) {
    return 'датчиков: $count · самый горячий — $name';
  }

  @override
  String get oneDeviceAtLeast => 'Хотя бы одно устройство остаётся на графике.';

  @override
  String showAllFmt(int count) {
    return 'Показать все ($count)';
  }

  @override
  String shownOfFmt(int shown, int total, String what) {
    return '$shown из $total ($what)';
  }

  @override
  String countOfFmt(int count, String what) {
    return '$what: $count';
  }

  @override
  String get filesystems => 'Файловые системы';

  @override
  String get blockDevices => 'Блочные устройства';

  @override
  String get notMounted => 'Не смонтировано';

  @override
  String get unitDevices => 'устройства';

  @override
  String get unitBatteries => 'батареи';

  @override
  String get unitCommands => 'команды';

  @override
  String get hottest => 'самый горячий';

  @override
  String get oldest => 'самый старый';

  @override
  String get notApplicable => 'неприменимо';

  @override
  String get attributes => 'атрибуты';

  @override
  String get powerOnHours => 'Часов работы';

  @override
  String get powerCycles => 'Циклов включения';

  @override
  String get lifeLeft => 'Остаток ресурса';

  @override
  String get lifetimeWrite => 'Всего записано';

  @override
  String get lifetimeRead => 'Всего прочитано';

  @override
  String get averageErase => 'Среднее число стираний';

  @override
  String get unsafeShutdowns => 'Аварийных выключений';

  @override
  String get diskAllPassed => 'все PASSED';

  @override
  String diskWarningFmt(int count) {
    return 'предупреждений: $count';
  }

  @override
  String diskWrongOfFmt(int total, int wrong) {
    return '$wrong из $total устройств';
  }

  @override
  String get diskSmartSortedTip => 'Худшие сверху';

  @override
  String readAgoFmt(String ago) {
    return 'прочитано $ago';
  }

  @override
  String processesFmt(int count) {
    return 'процессов: $count';
  }

  @override
  String diskFailingFmt(int count) {
    return '$count с ошибками';
  }

  @override
  String get diskSmartOpenTip => 'Нажмите, чтобы увидеть атрибуты';

  @override
  String get cycle => 'Циклы';

  @override
  String get window => 'окно';

  @override
  String ofFmt(String total) {
    return 'из $total';
  }

  @override
  String get serverDetailCards => 'Карточки страницы сведений';

  @override
  String get connection => 'Подключение';

  @override
  String get transportNoneOn =>
      'Оба выключены — к этому серверу нельзя подключиться.';

  @override
  String get thisDevice => 'Это устройство';

  @override
  String get localServerTip =>
      'Считывает данные этого устройства напрямую, запуская здесь скрипт состояния. SSH и Monitor не используются, их настройки сохраняются.';

  @override
  String get localServerUnsupported =>
      'На этой платформе нельзя читать это устройство как сервер. Поддерживаются Linux, Windows и DMG-сборка для macOS.';

  @override
  String get transportSectionOff =>
      'Выключено. Поля ниже сохраняются на случай, если вы включите его снова.';

  @override
  String get monitorAgent => 'Monitor';

  @override
  String get plainHttpEditTip =>
      'Учётные данные и метрики идут по сети без шифрования. Ограничьтесь локальной сетью или адресом Tailscale либо поставьте Monitor за TLS.';

  @override
  String get behaviour => 'Поведение';

  @override
  String get optional => 'Необязательное';

  @override
  String get sshAdvanced => 'SSH, дополнительно';

  @override
  String get sshAdvancedTip =>
      'Передача файлов, Mosh, путь на сервере, тип системы';

  @override
  String get sshLegacyAlgorithms => 'Устаревшие алгоритмы';

  @override
  String get appearanceAndPlace => 'Вид и место';

  @override
  String get appearanceAndPlaceTip => 'Логотип, координаты';

  @override
  String get statusCollection => 'Сбор статуса';

  @override
  String get statusCollectionTip =>
      'Какие команды выполняются, свои команды, какое устройство читать';

  @override
  String get tagNewHint => 'Новый тег';

  @override
  String tagCreateFmt(String tag) {
    return 'Создать #$tag';
  }

  @override
  String get scheduledTasks => 'Запланированные задачи';

  @override
  String get scheduledTaskLinuxOnly =>
      'Управление запланированными задачами сейчас поддерживается только на серверах Linux.';

  @override
  String get scheduledTaskUnavailable => 'crontab недоступен на этом сервере.';

  @override
  String get scheduledTaskPreserveTip =>
      'Комментарии, переменные окружения и нераспознанные строки в этом crontab будут сохранены.';

  @override
  String get scheduledTaskSchedule => 'Расписание';

  @override
  String get scheduledTaskAdd => 'Добавить задачу';

  @override
  String get scheduledTaskNextRun => 'Следующий запуск';

  @override
  String scheduledTaskNextInFmt(String time) {
    return 'через $time';
  }

  @override
  String get scheduledTaskEnabled => 'Включено';

  @override
  String get scheduledTaskCommentedOut => 'Закомментировано';

  @override
  String scheduledTaskSummaryFmt(int enabled, int total) {
    return 'Всего: $total · включено: $enabled';
  }

  @override
  String get scheduledTaskFilterHint => 'Фильтр задач';

  @override
  String get scheduledTaskPreserved => 'Сохранённые строки';

  @override
  String get scheduledTaskRaw => 'Исходный crontab';

  @override
  String get scheduledTaskEnableNow => 'Включить сейчас';

  @override
  String get scheduledTaskEnableNowTip =>
      'Если выключено, строка записывается закомментированной.';

  @override
  String scheduledTaskEmptyFmt(String user) {
    return 'У пользователя $user нет запланированных задач. Добавленные здесь задачи записываются в crontab этой учётной записи.';
  }

  @override
  String get scheduledTaskFieldMinute => 'Минута';

  @override
  String get scheduledTaskFieldHour => 'Час';

  @override
  String get scheduledTaskFieldDayOfMonth => 'День месяца';

  @override
  String get scheduledTaskFieldMonth => 'Месяц';

  @override
  String get scheduledTaskFieldDayOfWeek => 'День недели';

  @override
  String get cronErrScheduleEmpty => 'Укажите расписание.';

  @override
  String get cronErrCommandEmpty => 'Укажите команду.';

  @override
  String get cronErrLineBreak =>
      'Строка crontab не может содержать переносы строк.';

  @override
  String get cronErrMacro =>
      'Макрос должен состоять из одного слова, например @reboot.';

  @override
  String get cronErrFieldCount =>
      'Расписание cron должно содержать пять полей либо макрос, например @reboot.';

  @override
  String get cronAtBoot => 'При загрузке';

  @override
  String get cronEveryMin => 'Каждую минуту';

  @override
  String cronEveryMinsFmt(int minutes) {
    return 'Каждые $minutes мин.';
  }

  @override
  String cronHourlyAtFmt(String minute) {
    return 'Каждый час, на минуте $minute';
  }

  @override
  String cronEveryHoursFmt(int hours) {
    return 'Каждые $hours ч.';
  }

  @override
  String cronEveryHoursAtFmt(int hours, String minute) {
    return 'Каждые $hours ч, на минуте $minute';
  }

  @override
  String cronDailyAtFmt(String time) {
    return 'Каждый день в $time';
  }

  @override
  String cronWeekdaysAtFmt(String time) {
    return 'По будням в $time';
  }

  @override
  String cronWeekdayAtFmt(String day, String time) {
    return 'Каждый $day в $time';
  }

  @override
  String cronMonthlyAtFmt(int day, String time) {
    return '$day-го числа каждого месяца в $time';
  }

  @override
  String get monitorSettings => 'Настройки Monitor';

  @override
  String get monitorAgentDefault => 'Значение Monitor по умолчанию';

  @override
  String get monitorNeedsRestart => 'Вступит в силу после перезапуска Monitor';

  @override
  String get monitorCollection => 'Сбор';

  @override
  String get extendedInterval => 'Интервал расширенного цикла';

  @override
  String get idlePause => 'Приостанавливать, если нет наблюдателей';

  @override
  String get idlePauseTip =>
      'В расширенном цикле запускаются smartctl, sensors и amd-smi. Если приостанавливать его, когда ни один клиент не запрашивает данные, диск не будет просыпаться без необходимости.';

  @override
  String get idlePauseThreshold => 'Простой через';

  @override
  String get monitorAlerts => 'Оповещения';

  @override
  String get monitoringRules => 'Правила оповещений';

  @override
  String get ruleMonitorType => 'Метрика';

  @override
  String get ruleThreshold => 'Порог';

  @override
  String get ruleMatcher => 'Сопоставление';

  @override
  String get ruleTip =>
      'Метрика: cpu / memory / swap / disk / network / temperature. Фильтр: cpu0 для одного ядра, used / free / avail для памяти, rx / tx для сети; для диска и температуры он игнорируется. Порог: оператор сравнения и значение, например >=80%, >=70c или >10m/s.';

  @override
  String get pushChannels => 'Каналы уведомлений';

  @override
  String get pushType => 'Тип';

  @override
  String get pushRate => 'Ограничение частоты';

  @override
  String get pushHeaders => 'Заголовки';

  @override
  String get pushSecretSet => 'Задано на Monitor; не отображается.';

  @override
  String get pushSecretKeep => 'Оставьте пустым, чтобы сохранить';

  @override
  String get pushTestTip =>
      'Отправляет одно уведомление через канал с текущими настройками, независимо от того, сохранены они или нет.';

  @override
  String get pushTestSent => 'Канал принял уведомление';

  @override
  String get pushTestFailed => 'Канал отклонил уведомление';

  @override
  String get pushTestMessage => 'Тестовое уведомление от ServerBox Monitor';

  @override
  String get pushUnknownType =>
      'У этого Monitor нет отправителя для этого типа канала, поэтому настройки не показываются. Удалите его здесь или измените в config.toml этого Monitor.';

  @override
  String get pushJsonInvalid => 'не является допустимым JSON';

  @override
  String get dataRetention => 'Хранение данных';

  @override
  String get dataRetentionTip =>
      'Если отключить этот параметр, Monitor никогда ничего не удаляет, и его база растёт без ограничений.';

  @override
  String get retentionMetrics => 'Хранить метрики';

  @override
  String get retentionAlerts => 'Хранить оповещения';

  @override
  String get retentionCleanup => 'Запускать очистку каждые';

  @override
  String get retentionMaxDbSize => 'Ограничение размера базы данных';

  @override
  String get corsOrigins => 'Разрешённые источники CORS';

  @override
  String get corsOriginsTip =>
      'Источники, с которых веб-панель в браузере может обращаться к этому Monitor. Пустое значение разрешает только запросы с того же источника.';

  @override
  String get monitorNoRemoteAccess =>
      'Этот Monitor по незашифрованному HTTP отклоняет всё, кроме мониторинга. Подключитесь по HTTPS или разрешите HTTP и в Monitor, и в этом приложении.';

  @override
  String get monitorAgentTooOld =>
      'Этот Monitor старее, чем поддерживает эта версия ServerBox. Обновите Monitor на сервере.';

  @override
  String get monitorClientTooOld =>
      'Этот Monitor больше не поддерживает эту версию ServerBox. Обновите приложение.';

  @override
  String get alerts => 'Оповещения';

  @override
  String get online => 'в сети';

  @override
  String get densityCards => 'Карточки';

  @override
  String get densityRows => 'Строки';

  @override
  String get densityGrid => 'Сетка';

  @override
  String get statusLayoutStyle => 'Стиль макета';

  @override
  String get layoutStyleBento => 'Bento';

  @override
  String get layoutStyleCrisp => 'Crisp';

  @override
  String get connect => 'Подключиться';

  @override
  String get disconnect => 'Отключиться';

  @override
  String get searchServerTip =>
      'Ищет по именам и адресам — двум данным, которые редактор запрашивает первыми.';

  @override
  String get addServerTip =>
      'Заполните одно из полей, отсканируйте QR-код или импортируйте файл, которым кто-то поделился.';

  @override
  String get move => 'Переместить';

  @override
  String get moveToTop => 'В начало';

  @override
  String get moveToBottom => 'В конец';

  @override
  String get groupByTag => 'Группировать по тегу';

  @override
  String get connecting => 'Подключение…';

  @override
  String get authShort => 'Авториз.';

  @override
  String get remoteDesktopFitToWindow => 'По размеру окна';

  @override
  String get remoteDesktopActualSize => 'Фактический размер';

  @override
  String get remoteDesktopZoom => 'Масштаб';

  @override
  String get remoteDesktopViewOnly => 'Только просмотр';

  @override
  String get remoteDesktopDisableViewOnly => 'Отключить режим просмотра';

  @override
  String get remoteDesktopSendClipboardText =>
      'Отправить текст из буфера обмена';

  @override
  String get remoteDesktopShowKeyboard => 'Показать клавиатуру';

  @override
  String get remoteDesktopMoreControls => 'Дополнительные элементы управления';

  @override
  String get remoteDesktopUseDirectPointer =>
      'Использовать прямое управление указателем';

  @override
  String get remoteDesktopUseTouchpadPointer =>
      'Использовать указатель тачпада';

  @override
  String get remoteDesktopSendCtrlAltDelete => 'Отправить Ctrl+Alt+Delete';

  @override
  String get remoteDesktopReconnect => 'Переподключиться';

  @override
  String get remoteDesktopFullScreen => 'На весь экран';

  @override
  String get remoteDesktopExitFullScreen => 'Выйти из полноэкранного режима';

  @override
  String get remoteDesktopCloseSession => 'Закрыть сеанс';

  @override
  String get remoteDesktopConnected => 'Подключено';

  @override
  String get remoteDesktopConnecting => 'Подключение';

  @override
  String get remoteDesktopReconnecting => 'Повторное подключение';

  @override
  String get remoteDesktopDisconnected => 'Отключено';

  @override
  String get remoteDesktopGuideTouch => 'Тачпад';

  @override
  String get remoteDesktopGuideTouchTip =>
      'Один палец двигает указатель как тачпад, касание — щелчок. Касание двумя пальцами — правый щелчок, перетаскивание двумя — прокрутка, щипок — масштаб. Коснитесь дважды и не отпускайте палец, чтобы перетаскивать.';

  @override
  String get remoteDesktopGuideKeyboardTip =>
      'Открывает экранную клавиатуру. Введённый текст отправляется на удалённый рабочий стол.';

  @override
  String get remoteDesktopGuideViewOnlyTip =>
      'Прекращает отправку указателя и клавиш, чтобы смотреть без случайных щелчков.';

  @override
  String get remoteDesktopGuideMoreTip =>
      'Здесь находятся Ctrl+Alt+Delete, переподключение и элементы, не поместившиеся на панели. Когда места достаточно, полноэкранный режим вынесен отдельной кнопкой на панель.';

  @override
  String get remoteDesktopVncClipboardLatin1Only =>
      'Буфер обмена VNC поддерживает только текст в кодировке Latin-1.';

  @override
  String get remoteDesktopAddProfile => 'Добавить профиль';

  @override
  String get remoteDesktopNoProfiles =>
      'Нет профилей удалённого рабочего стола';

  @override
  String get remoteDesktopAdd => 'Добавить удалённый рабочий стол';

  @override
  String get remoteDesktopEdit => 'Изменить удалённый рабочий стол';

  @override
  String get remoteDesktopDomain => 'Домен (необязательно)';

  @override
  String get remoteDesktopPassword => 'Пароль (необязательно)';

  @override
  String get remoteDesktopSavePassword => 'Сохранить пароль';

  @override
  String get remoteDesktopSavePasswordTip =>
      'Хранится в зашифрованной базе данных. Резервные копии включают сохранённые пароли и всегда зашифрованы.';

  @override
  String get remoteDesktopShareSession => 'Поделиться сеансом';

  @override
  String get remoteDesktopProtocol => 'Протокол';

  @override
  String get remoteDesktopUniqueName =>
      'Имена профилей должны быть уникальными для этого сервера.';

  @override
  String get remoteDesktopNameRequired => 'Введите имя профиля.';

  @override
  String get remoteDesktopHostRequired => 'Введите целевой хост.';

  @override
  String get remoteDesktopPortRequired => 'Введите допустимый порт.';

  @override
  String get remoteDesktopUsernameRequired => 'Введите имя пользователя RDP.';

  @override
  String get remoteDesktopNameInvalid =>
      'Имя профиля — не более 64 символов, без переносов строки.';

  @override
  String get remoteDesktopHostInvalid =>
      'Целевой хост не может содержать пробелы или переносы строки.';

  @override
  String get remoteDesktopProtocolInvalid => 'Неподдерживаемый протокол.';

  @override
  String get remoteDesktopCredentialInvalid =>
      'Имя пользователя и домен — не более 256 символов, без переносов строки.';

  @override
  String get remoteDesktopVncPasswordHint =>
      'Классический VNC использует только первые 8 символов';

  @override
  String get remoteDesktopVncPasswordAscii =>
      'Классические пароли VNC могут содержать только символы ASCII.';

  @override
  String get remoteDesktopCertificateRequired =>
      'Требуется подтверждение сертификата';

  @override
  String get remoteDesktopWaiting => 'Ожидание рабочего стола…';

  @override
  String get remoteDesktopFailStandardRdpSecurityOnly =>
      'Сервер предлагает только Standard RDP Security (RC4), которая не поддерживается. В xrdp.ini установите security_layer=tls (или negotiate) и убедитесь, что xrdp может прочитать свой TLS-сертификат.';

  @override
  String get remoteDesktopFailServerCertificateMissing =>
      'На сервере нет TLS-сертификата. Установите его на сервере; для xrdp задайте certificate и key_file в xrdp.ini.';

  @override
  String get remoteDesktopFailClientCertificateRequired =>
      'Сервер требует клиентский сертификат (вход по смарт-карте), что не поддерживается.';

  @override
  String get remoteDesktopFailWrongCredentials =>
      'Неверное имя пользователя или пароль.';

  @override
  String get remoteDesktopFailAccountLockedOut =>
      'Учётная запись заблокирована. Повторите попытку позже или попросите администратора разблокировать её.';

  @override
  String get remoteDesktopFailAccountDisabled => 'Учётная запись отключена.';

  @override
  String get remoteDesktopFailAccountExpired =>
      'Срок действия учётной записи истёк.';

  @override
  String get remoteDesktopFailPasswordExpired =>
      'Срок действия пароля истёк, или его необходимо сменить. Сначала смените его на сервере.';

  @override
  String get remoteDesktopFailLogonRestricted =>
      'Учётной записи запрещён вход в это время или с этого устройства, либо её пустой пароль не разрешён для удалённого входа.';

  @override
  String get remoteDesktopFailRemoteLogonDenied =>
      'Учётной записи не разрешён вход через удалённый рабочий стол. Добавьте её в группу Remote Desktop Users на сервере.';

  @override
  String get remoteDesktopFailFreshCredentialsRequired =>
      'Сервер не принимает сохранённые учётные данные. Введите пароль ещё раз.';

  @override
  String get remoteDesktopFailIdleTimeout =>
      'Сеанс отключён по истечении лимита простоя на сервере.';

  @override
  String get remoteDesktopFailSessionTimeLimit =>
      'Сеанс достиг ограничения времени на сервере.';

  @override
  String get remoteDesktopFailReplacedByOtherConnection =>
      'Этот сеанс перехвачен другим подключением.';

  @override
  String get remoteDesktopFailDisconnectedOnServer =>
      'Сеанс отключён на сервере.';

  @override
  String get remoteDesktopFailLoggedOffByAdministrator =>
      'Администратор завершил сеанс.';

  @override
  String get remoteDesktopFailLoggedOff => 'Выполнен выход из сеанса.';

  @override
  String get remoteDesktopFailServerShutdown => 'Сервер выключается.';

  @override
  String get remoteDesktopFailServerReboot => 'Сервер перезагружается.';

  @override
  String get remoteDesktopFailServerDeniedConnection =>
      'Сервер отклонил подключение.';

  @override
  String get remoteDesktopFailLicensingFailed =>
      'Ошибка лицензирования удалённых рабочих столов на сервере. Проверьте сервер лицензирования и клиентские лицензии (CAL).';

  @override
  String get remoteDesktopFailVncSecurityUnsupported =>
      'VNC-сервер не предлагает поддерживаемых типов безопасности; поддерживаются только пароль VNC или без защиты. Для TigerVNC задайте SecurityTypes=VncAuth.';

  @override
  String get remoteDesktopFailPasswordRequired => 'VNC-сервер требует пароль.';

  @override
  String get tcpTargetUnreachable =>
      'Сервер не смог подключиться к этому адресу. Проверьте, что служба запущена и слушает этот порт.';

  @override
  String get sshTcpForwardingProhibited =>
      'SSH-сервер отказался перенаправить это подключение. Проверьте AllowTcpForwarding и PermitOpen в его sshd_config, а также параметры no-port-forwarding или permitopen у ключа в authorized_keys.';

  @override
  String get monitorRelayForbidden =>
      'Monitor отклонил это подключение: пароль изменился или он не принимает подключения по незашифрованному HTTP. Войдите снова или подключитесь по HTTPS.';

  @override
  String get remoteDesktopCertificateChanged =>
      'Сертификат удалённого рабочего стола изменился';

  @override
  String get remoteDesktopTrustCertificate => 'Доверять сертификату?';

  @override
  String get remoteDesktopCertificateChangedTip =>
      'Отпечаток сертификата больше не совпадает с сохранённым значением. Проверьте новый отпечаток, прежде чем заменять доверие.';

  @override
  String get remoteDesktopCertificateUnverifiedTip =>
      'Системе не удалось проверить этот сертификат. Проверьте его отпечаток SHA-256, прежде чем продолжить.';

  @override
  String get remoteDesktopReplaceTrust => 'Заменить доверие';

  @override
  String get remoteDesktopTrustReconnect => 'Доверять и подключиться снова';

  @override
  String get certTrust => 'Доверять';

  @override
  String remoteDesktopDeleteProfile(String name) {
    return 'Удалить профиль удалённого рабочего стола «$name»?';
  }

  @override
  String remoteDesktopReconnectAttempt(int attempt) {
    return 'Повторное подключение ($attempt/3)…';
  }

  @override
  String remoteDesktopPreviousCertificate(String fingerprint) {
    return 'Ранее доверенный отпечаток\n$fingerprint';
  }

  @override
  String remoteDesktopCertificateSubject(String subject) {
    return 'Субъект: $subject';
  }

  @override
  String remoteDesktopCertificateIssuer(String issuer) {
    return 'Издатель: $issuer';
  }

  @override
  String remoteDesktopCertificateValidity(String start, String end) {
    return 'Действителен: $start – $end';
  }

  @override
  String get pveAuthToken => 'API-токен';

  @override
  String get pveVersionLow =>
      'Эта функция в настоящее время находится на стадии тестирования и была протестирована только на PVE 8+. Используйте ее с осторожностью.';

  @override
  String get pveTokenId => 'ID токена';

  @override
  String get pveTokenSecret => 'Секрет токена';

  @override
  String get pveTokenTip =>
      'Создайте его в PVE: Датацентр → Права доступа → API Tokens. Нужны права VM.Audit, VM.PowerMgmt, VM.Console, VM.Snapshot, VM.Snapshot.Rollback, Datastore.Audit и Sys.Audit на отображаемых путях; при включённом разделении привилегий выдайте их самому токену.';

  @override
  String pveTokenNoPrivileges(String account, String command) {
    return 'Токену $account ничего не видно на этом хосте. Токен с разделением привилегий не наследует права пользователя; выдайте их на хосте PVE:\n$command\nили снимите для токена флажок «Privilege Separation».';
  }

  @override
  String pveUserNoPrivileges(String account, String command) {
    return '$account ничего не видно на этом хосте. Выдайте права на хосте PVE:\n$command';
  }

  @override
  String get pveTokenIdInvalid =>
      'ID токена должен иметь вид user@realm!tokenid';

  @override
  String get pvePasswordAuthTip =>
      'Вход выполняется от имени пользователя SSH в realm PAM с паролем SSH, а если SSH использует ключ — с паролем PVE ниже. При необходимости запрашивается код двухфакторной аутентификации.';

  @override
  String get pveCertUnpinned =>
      'Пока ничего не подтверждено. Если сертификат не подписан доверенным CA, при следующем подключении он будет показан для подтверждения.';

  @override
  String get pveCertForget => 'Забыть сертификат';

  @override
  String get pveCertForgetTip =>
      'При следующем подключении сертификат PVE снова будет показан для подтверждения.';

  @override
  String get virtualization => 'Виртуализация';

  @override
  String get virtGuests => 'Виртуальные машины';

  @override
  String get virtHosts => 'Хосты';

  @override
  String get virtCheckServer => 'Проверить этот сервер';

  @override
  String get virtCheckAll => 'Проверить все серверы';

  @override
  String get virtProbeNotChecked => 'Ещё не проверен';

  @override
  String get virtProbeAbsent => 'Не хост';

  @override
  String virtProbeContainer(String kind) {
    return 'Контейнер $kind';
  }

  @override
  String get virtProbeContainerTip =>
      'Этот сервер работает в контейнере, то есть это гость, а не хост. Управлять им нужно с хоста, на котором он запущен.';

  @override
  String get virtProbePve => 'PVE, не настроен';

  @override
  String virtPveSetupTip(String version) {
    return 'На этом сервере работает $version. Укажите доступ к API в настройках сервера (рекомендуется API-токен), чтобы управлять здесь его виртуальными машинами и контейнерами.';
  }

  @override
  String get virtNoHosts => 'Нет хостов виртуализации';

  @override
  String get virtNoHostsTip =>
      'Сервер с Proxmox VE и указанным доступом к API является хостом, как и сервер, на котором отвечает virsh. Остальные серверы можно проверить в переключателе хостов.';

  @override
  String get virtNoGuests => 'Нет виртуальных машин или контейнеров';

  @override
  String get virtPaused => 'Приостановлена';

  @override
  String get virtStarting => 'Запуск…';

  @override
  String get virtStopping => 'Остановка…';

  @override
  String get virtRebooting => 'Перезагрузка…';

  @override
  String get virtMigrating => 'Миграция…';

  @override
  String get virtBackingUp => 'Резервное копирование…';

  @override
  String get virtResume => 'Возобновить';

  @override
  String get virtOverview => 'Обзор';

  @override
  String get virtConsole => 'Консоль';

  @override
  String get virtConsoleNone =>
      'Для этой гостевой системы консоль не настроена';

  @override
  String get virtConsoleGraphical => 'Графическая';

  @override
  String get virtVncPasswordNeeded => 'Этот дисплей запрашивает пароль';

  @override
  String get virtConsoleSerialTip =>
      'Открывает последовательную консоль гостя через virsh на хосте. «Отключить» или Ctrl+] возвращает в оболочку хоста.';

  @override
  String virtConsoleVia(String transport) {
    return 'через $transport';
  }

  @override
  String get virtConsoleEnterTip => 'Нет вывода? Нажмите Enter';

  @override
  String virtConsoleAutoEnter(int seconds) {
    String _temp0 = intl.Intl.pluralLogic(
      seconds,
      locale: localeName,
      other: '$seconds секунд',
      few: '$seconds секунды',
      one: '$seconds секунду',
    );
    return 'Enter будет нажат через $_temp0, чтобы показать приглашение';
  }

  @override
  String get virtConsoleEnterNow => 'Сейчас';

  @override
  String get virtOffTip =>
      'Запустите, чтобы видеть здесь ЦП, память, диск и сеть в реальном времени.';

  @override
  String get virtAllocated => 'Выделено';

  @override
  String virtRunningCount(int running, int total) {
    return '$running работают · всего $total';
  }

  @override
  String get virtTemplate => 'Шаблон';

  @override
  String get virtAutostart => 'Запускается вместе с хостом';

  @override
  String get virtErrUnreachable => 'Не удалось связаться с этим хостом';

  @override
  String get virtErrNotConfigured => 'Настройки PVE этого сервера неполные';

  @override
  String get virtErrNotConfiguredTip =>
      'Проверьте адрес, а также пароль или API-токен в настройках сервера.';

  @override
  String get virtErrAuthFailed => 'Хост отклонил вход';

  @override
  String get virtErrCertUnconfirmed => 'Подтвердите сертификат хоста';

  @override
  String get virtErrCertChanged => 'Сертификат хоста изменился';

  @override
  String get virtErrRelayNotGranted =>
      'Monitor не открывает TCP-подключения с сервера через это соединение.';

  @override
  String get virtErrExecNotGranted => 'Monitor не выполняет команды';

  @override
  String get virtErrNotInstalled => 'virsh не установлен на этом сервере';

  @override
  String get virtErrServerRemoved => 'Этот сервер больше не существует';

  @override
  String get virtErrSudoRequired => 'Для доступа к libvirt sudo требует пароль';

  @override
  String get virtErrSudoRejected => 'sudo отклонил пароль';

  @override
  String get virtErrInvalidResponse => 'Хост ответил в неожиданном виде';

  @override
  String get virtErrActionFailed => 'Хост отклонил действие';

  @override
  String get remoteSessionIdleTimeout => 'Закрывать после ухода';

  @override
  String get remoteSessionIdleTimeoutTip =>
      'Подключение остаётся активным некоторое время после выхода из удалённого рабочего стола или консоли VM. Перед закрытием появится уведомление; в течение 10 секунд можно оставить подключение открытым.';

  @override
  String get remoteSessionKeepAlive => 'Не закрывать';

  @override
  String get remoteSessionClosedAway => 'Закрыто из-за бездействия';

  @override
  String remoteSessionClosingIn(int seconds) {
    return 'Закроется через $seconds с';
  }

  @override
  String get virtSnapshots => 'Снимки';

  @override
  String get virtSnapshotCreate => 'Сделать снимок';

  @override
  String get virtSnapshotNone => 'Снимков пока нет';

  @override
  String get virtSnapshotWithMemory => 'Диски и память';

  @override
  String get virtSnapshotDiskOnly => 'Только диски';

  @override
  String get virtSnapshotParent => 'Родитель';

  @override
  String get virtSnapshotRevert => 'Откатить';

  @override
  String get virtSnapshotMemory => 'Включить память';

  @override
  String get virtSnapshotMemoryTip =>
      'После отката гость продолжит работу с этого момента.';

  @override
  String get virtSnapshotMemoryAlways =>
      'Здесь снимок работающего гостя всегда включает память.';

  @override
  String get virtSnapshotMemoryOff =>
      'Гость не запущен, поэтому сохраняются только диски.';

  @override
  String get virtSnapshotNameInvalid =>
      'Сначала буква, затем буквы, цифры, - или _; от 2 до 40 символов.';

  @override
  String get virtSnapshotNameTaken => 'Снимок с таким именем уже есть.';

  @override
  String get virtSnapshotRevertTip =>
      'Откат отменит все изменения, сделанные после снимка.';

  @override
  String virtSnapshotRevertAsk(String guest, String snapshot) {
    return 'Откатить $guest к $snapshot? Все изменения после него будут потеряны.';
  }

  @override
  String virtSnapshotRevertStops(String guest) {
    return 'В этом снимке нет памяти: $guest будет остановлен.';
  }

  @override
  String get virtSnapshotStartAfter => 'Запустить после';

  @override
  String get virtVolumes => 'Тома';

  @override
  String get virtNoPools => 'Нет пулов хранения';

  @override
  String get virtNoNetworks => 'Нет сетей';

  @override
  String get virtPoolInactive =>
      'Пул не активен, поэтому его тома нельзя перечислить.';

  @override
  String get virtShared => 'Общий для узлов';

  @override
  String get virtBackingFile => 'Базовый файл';

  @override
  String get virtNetIsolated => 'Изолированная';

  @override
  String get virtNetBridged => 'Мост';

  @override
  String get virtNetRouted => 'Маршрутизируемая';

  @override
  String get virtBridge => 'Мост';

  @override
  String get virtPorts => 'Порты';

  @override
  String get virtAttachedGuests => 'Гости в ней';

  @override
  String get virtNoAttachedGuests => 'Гостей нет';

  @override
  String get virtCreateVm => 'Новая виртуальная машина';

  @override
  String get virtCreateLxc => 'Новый контейнер';

  @override
  String get virtCreateGuest => 'Новая виртуальная машина или контейнер';

  @override
  String get virtKindVm => 'Виртуальная машина';

  @override
  String get virtKindLxc => 'Контейнер';

  @override
  String get virtHostname => 'Имя хоста';

  @override
  String get virtInstallMedia => 'Установочный носитель';

  @override
  String get virtNoIsos => 'На этом хосте нет ISO-образов';

  @override
  String get virtNoTemplates =>
      'На этом хосте нет шаблонов контейнеров. Скачать шаблон можно в разделе «Шаблоны CT» хранилища в PVE.';

  @override
  String get virtNoDiskStorage =>
      'На этом хосте нет хранилища для нового диска';

  @override
  String get virtStartAfterCreate => 'Запустить после создания';

  @override
  String get virtUnprivileged => 'Непривилегированный контейнер';

  @override
  String get virtUnprivilegedTip => 'Его root — обычный пользователь на хосте.';

  @override
  String get virtSshKeys => 'Открытые ключи SSH';

  @override
  String get virtCredentialsTip => 'Пароль root, ключи SSH или и то и другое.';

  @override
  String virtCreated(String name) {
    return '$name создан';
  }

  @override
  String virtCreatedNotStarted(String name) {
    return '$name создан, но не запустился';
  }

  @override
  String get virtErrExists => 'Гость или диск с таким именем уже существует';

  @override
  String get virtCreateNameInvalidLibvirt =>
      'Буквы, цифры, ., _ и -, начиная с буквы или цифры; до 63 символов.';

  @override
  String get virtCreateNameInvalidPve =>
      'Буквы, цифры и -, части разделены точками; до 63 символов.';

  @override
  String get virtCreateNameTaken => 'Гость с таким именем уже есть.';

  @override
  String get virtCreateVmidTaken => 'Этот VMID занят.';

  @override
  String get virtCreateCoresInvalid => 'Больше ядер, чем допускает этот хост.';

  @override
  String get virtCreateMemoryInvalid => 'Недостаточно свободной памяти.';

  @override
  String get virtCreateStorageMissing => 'Выберите место для диска.';

  @override
  String get virtCreateDiskInvalid => 'От 1 ГиБ до 64 ТиБ.';

  @override
  String get virtCreateTemplateMissing => 'Выберите шаблон.';

  @override
  String get virtCreateCredentialsMissing =>
      'Задайте пароль root или открытый SSH-ключ.';

  @override
  String virtCreatePasswordShort(int min) {
    return 'Не менее $min символов.';
  }

  @override
  String get virtCreateSshKeysInvalid =>
      'По одному открытому ключу OpenSSH на строку.';

  @override
  String get virtDeleteDisks => 'Удалить и его диски';

  @override
  String get virtDeleteDisksPve =>
      'Его диски удаляются вместе с ним; установочный носитель сохранится.';

  @override
  String virtDeleted(String name) {
    return '$name удалён';
  }

  @override
  String get pveTokenTipCreate =>
      'Для создания и удаления гостей также нужны VM.Allocate, VM.Config.*, Datastore.AllocateSpace и SDN.Use.';

  @override
  String get pveTokenTipHardware =>
      'Для изменения оборудования нужны VM.Config.CPU, VM.Config.Memory, VM.Config.Disk, VM.Config.CDROM, VM.Config.Network и VM.Config.Options; для новых дисков и интерфейсов также Datastore.AllocateSpace и SDN.Use. Для видеокарты и устройств USB и PCI нужна также VM.Config.HWType; для устройства через сопоставление ресурсов нужна Mapping.Use на нём, а для списка сопоставлений — Mapping.Audit.';

  @override
  String get pveTokenTipBackup =>
      'Клонирование требует VM.Clone, резервное копирование и восстановление — VM.Backup, превращение в шаблон — VM.Allocate; заданиям резервного копирования нужны ещё Sys.Audit для чтения и Sys.Modify на / для создания, изменения и удаления, а также Datastore.AllocateSpace там, куда попадает копия или резервная копия.';

  @override
  String get virtErrConflict => 'Изменено в другом месте';

  @override
  String get virtErrConflictTip =>
      'Кто-то изменил эту конфигурацию после того, как она была прочитана здесь, поэтому ничего не изменено. Она прочитана заново: повторите изменение, если оно ещё нужно.';

  @override
  String get virtHardware => 'Оборудование';

  @override
  String get virtHwAddDisk => 'Добавить диск';

  @override
  String get virtHwAddMount => 'Добавить точку монтирования';

  @override
  String get virtHwAddNic => 'Добавить сетевой интерфейс';

  @override
  String get virtHwAppliesOnRestart =>
      'Сохранено. Вступит в силу при следующем запуске.';

  @override
  String get virtHwAutostart => 'Запускать вместе с хостом';

  @override
  String get virtHwAutostartPve => 'onboot · запуск в порядке VMID';

  @override
  String get virtHwBalloonLibvirt => 'Текущая память';

  @override
  String get virtHwBalloonNote =>
      'Позволяет хосту забирать свободную память гостя при нехватке памяти';

  @override
  String get virtHwBoot => 'Загрузка';

  @override
  String get virtHwBootOrder => 'Порядок загрузки';

  @override
  String get virtHwBootTip =>
      'Стрелки меняют порядок; нажатие включает или выключает загрузку с устройства.';

  @override
  String get virtHwCdrom => 'CD-ROM';

  @override
  String get virtHwConfigFile => 'Файл конфигурации';

  @override
  String get virtHwCores => 'Ядра';

  @override
  String get virtHwCpuTypeDefault => 'По умолчанию';

  @override
  String get virtHwDeleteVolume => 'Также удалить его том';

  @override
  String get virtHwDetach => 'Отключить';

  @override
  String get virtHwDiskHotplug => 'Горячее подключение: можно добавить на ходу';

  @override
  String get virtHwDisksLxc => 'Корневой диск и точки монтирования';

  @override
  String get virtHwEject => 'Извлечь';

  @override
  String get virtHwEmpty => 'Без носителя';

  @override
  String get virtHwFirewall => 'Брандмауэр';

  @override
  String virtHwFree(String size) {
    return 'свободно $size';
  }

  @override
  String get virtHwGrow => 'Увеличить';

  @override
  String get virtHwGrowNote => 'Диск можно только увеличить.';

  @override
  String get virtHwGrowNoteRunning =>
      'Диск можно только увеличить. После увеличения на ходу раздел нужно расширить внутри гостя.';

  @override
  String get virtHwGuestUsed => 'Используется гостем';

  @override
  String virtHwHostCpus(int threads, int allocated) {
    return 'Хост $threads потоков · выделено $allocated';
  }

  @override
  String virtHwHostMem(String total, String allocated) {
    return 'Хост $total · выделено $allocated';
  }

  @override
  String get virtHwHotplugNow => 'Горячее подключение: сразу вступает в силу.';

  @override
  String get virtHwIssueBootEmpty => 'Отметьте хотя бы одно устройство';

  @override
  String virtHwIssueCpuCount(int max) {
    return 'Всего от 1 до $max vCPU';
  }

  @override
  String get virtHwIssueCpuOnline => 'Активные vCPU: от 1 до общего числа';

  @override
  String get virtHwIssueDiskShrink =>
      'Больше текущего: диски только увеличиваются';

  @override
  String get virtHwIssueDiskSize => 'От 1 до 65536 ГиБ';

  @override
  String virtHwIssueMemory(int min, int max) {
    return 'От $min до $max МиБ';
  }

  @override
  String get virtHwIssueMemoryMin => 'Не больше памяти';

  @override
  String get virtHwIssueMountPoint => 'Абсолютный путь, например /data';

  @override
  String get virtHwIssueStorageSpace => 'Больше, чем свободно в хранилище';

  @override
  String get virtHwLater => 'Вступит в силу после перезапуска';

  @override
  String get virtHwLess => 'Меньше';

  @override
  String get virtHwLinkDown => 'Отключён';

  @override
  String get virtHwLinkNote =>
      'Выключено — гость видит отключённый кабель; перезапуск не нужен';

  @override
  String get virtHwLinkUp => 'Подключён';

  @override
  String get virtHwMac => 'MAC-адрес';

  @override
  String get virtHwModel => 'Модель';

  @override
  String get virtHwMore => 'Больше';

  @override
  String get virtHwMountFromPool =>
      'Точки монтирования выделяются прямо из хранилища';

  @override
  String get virtHwMountPoint => 'Точка монтирования';

  @override
  String get virtHwMoveDown => 'Вниз';

  @override
  String get virtHwMoveUp => 'Вверх';

  @override
  String get virtHwNewDisk => 'Новый диск';

  @override
  String get virtHwNewMount => 'Новая точка монтирования';

  @override
  String get virtHwNewNic => 'Новый сетевой интерфейс';

  @override
  String get virtHwNicHotplug => 'Интерфейсы virtio подключаются на ходу';

  @override
  String get virtHwNics => 'Сетевые интерфейсы';

  @override
  String get virtHwNoMedia => 'Нет носителя';

  @override
  String get virtHwNoNetworks => 'Здесь нет сетей или мостов';

  @override
  String get virtHwNoStorage => 'Здесь нет хранилища для дисков';

  @override
  String get virtHwOnline => 'Активные vCPU';

  @override
  String get virtHwPendingBanner =>
      'Часть изменений оборудования вступит в силу после перезапуска';

  @override
  String get virtHwPickNet => 'Выберите сеть';

  @override
  String get virtHwPickPool => 'Выберите хранилище и размер';

  @override
  String get virtHwProcessor => 'Процессор';

  @override
  String get virtHwRemove => 'Удалить';

  @override
  String get virtHwRemoveCdrom => 'Удалить CD-ROM';

  @override
  String virtHwRemoveDiskAsk(String disk, String guest) {
    return 'Удалить $disk из $guest?';
  }

  @override
  String virtHwRemoveNicAsk(String nic, String guest) {
    return 'Удалить $nic из $guest?';
  }

  @override
  String get virtHwResources => 'Ресурсы';

  @override
  String get virtHwRestartNow => 'Перезапустить';

  @override
  String get virtHwRevert => 'Отменить';

  @override
  String get virtHwRevertAll => 'Отменить все';

  @override
  String get virtSetRenameStopped =>
      'Выключите гостя, чтобы переименовать: libvirt переименовывает только неработающего гостя.';

  @override
  String virtSetIssueDescription(int max) {
    return 'Не более $max байт (UTF-8), без управляющих символов.';
  }

  @override
  String get virtSetManualStart => 'Запуск вручную';

  @override
  String get virtSetProtection => 'Защита';

  @override
  String get virtSetProtectionNote =>
      'Запрещает удалять гостя и менять его диски';

  @override
  String get virtSetIrreversible => 'Нельзя отменить';

  @override
  String get virtSetDeleteStopFirst => 'Выключите его перед удалением.';

  @override
  String get virtSetDeleteProtected =>
      'Включена защита: сначала отключите её в разделе «Общие».';

  @override
  String get virtSetDeleteAgain => 'Нажмите ещё раз для подтверждения';

  @override
  String virtSetDeleteConfirm(String name) {
    return 'Удалить $name';
  }

  @override
  String get virtSetDeleteVm => 'Удалить виртуальную машину';

  @override
  String get virtSetDeleteLxc => 'Удалить контейнер';

  @override
  String get virtHwSockets => 'Сокеты';

  @override
  String get virtHwSource => 'Источник';

  @override
  String get virtHwSwap => 'Подкачка';

  @override
  String get virtHwTopology => 'Сокеты × ядра';

  @override
  String virtHwTopologyValue(int sockets, int cores, int threads) {
    return '$sockets сокет. × $cores ядер × $threads пот.';
  }

  @override
  String virtHwTotal(String size) {
    return 'всего $size';
  }

  @override
  String get virtHwVolumeKept =>
      'Конфигурация диска удалена, но работающая VM всё ещё использует его, поэтому том сохранён. Он будет отсоединён при следующем запуске VM.';

  @override
  String get virtHwBus => 'Шина';

  @override
  String get virtHwCache => 'Кэш';

  @override
  String get virtHwBusStopped =>
      'Шину можно сменить только у остановленного гостя.';

  @override
  String get virtHwMacGenerate => 'Сгенерировать';

  @override
  String get virtHwIssueMac =>
      'Нужен одноадресный MAC-адрес, например 52:54:00:12:34:56';

  @override
  String get virtHwIssueStopFirst => 'Сначала остановите гостя';

  @override
  String get virtHwIssueStorageMissing => 'Сначала выберите хранилище';

  @override
  String get virtHwIssueDevice => 'Сначала выберите устройство';

  @override
  String get virtHwDevices => 'CD-ROM и проброс';

  @override
  String get virtHwDevicesEmpty => 'Проброс USB и PCI, CD-ROM, TPM';

  @override
  String get virtHwAddDevice => 'Добавить устройство';

  @override
  String get virtHwNewDevice => 'Новое устройство';

  @override
  String get virtHwUsbHotplug =>
      'Проброс USB поддерживает горячее подключение.';

  @override
  String get virtHwPci => 'Проброс PCI';

  @override
  String get virtHwIommuOffTitle => 'У хоста нет IOMMU';

  @override
  String get virtHwIommuOffBody =>
      'Сначала включите VT-d или AMD-Vi в BIOS хоста и IOMMU в его ядре. До этого гость с PCI-устройством не запустится.';

  @override
  String get virtHwPciTitle => 'Нужен IOMMU на хосте';

  @override
  String get virtHwPciBody =>
      'После проброса хост не сможет использовать устройство, а гость — мигрировать на ходу.';

  @override
  String virtHwIommuGroup(int group) {
    return 'Группа IOMMU $group';
  }

  @override
  String virtHwIommuShared(int count) {
    return '$count устройств в одной группе IOMMU пробрасываются вместе';
  }

  @override
  String get virtHwNoHostDevices => 'На этом хосте нет устройств для проброса';

  @override
  String get virtHwMappingsOnly =>
      'Здесь доступны только сопоставления ресурсов: PVE разрешает пробрасывать устройство напрямую только root@pam, вошедшему по паролю. Создайте сопоставления в Датацентр → Сопоставления ресурсов.';

  @override
  String get virtHwTpmNote => 'Windows 11 требует TPM 2.0.';

  @override
  String get virtHwDisplay => 'Дисплей';

  @override
  String get virtHwProtocol => 'Протокол';

  @override
  String get virtHwListen => 'Прослушивание';

  @override
  String get virtHwGpu => 'Видеокарта';

  @override
  String get virtHwListenAllTitle => 'Консоль открыта в сеть';

  @override
  String get virtHwListenAllBody =>
      'При прослушивании всех адресов консоль может открыть любой, кто достигает хоста. Оставьте 127.0.0.1 и подключайтесь через SSH-туннель.';

  @override
  String get virtHwFirmware => 'Прошивка';

  @override
  String get virtHwUefiSub =>
      'OVMF · поддерживает Secure Boot, нужна для Windows 11';

  @override
  String get virtHwBiosSub => 'SeaBIOS · старые системы и диски MBR';

  @override
  String get virtHwSecureBootNote =>
      'Загружает только подписанные ядра и загрузчики';

  @override
  String get virtHwFirmwareWarnTitle =>
      'Не меняйте прошивку установленной системы';

  @override
  String get virtHwFirmwareWarnBody =>
      'Переключение между UEFI и BIOS делает установленную систему незагружаемой.';

  @override
  String get virtHwFirmwareStopped =>
      'Прошивку можно сменить только у остановленного гостя.';

  @override
  String get virtHwSecureBootVars =>
      'Включение или выключение Secure Boot создаёт переменные EFI заново; сохранённые в них записи загрузки будут потеряны.';

  @override
  String get virtHwEfiStorage => 'Где хранить переменные EFI';

  @override
  String virtHwSwitchFirmwareAsk(String guest, String firmware) {
    return 'Переключить $guest на $firmware?';
  }

  @override
  String get virtCloneName => 'Новое имя';

  @override
  String get virtCloneFull => 'Полный клон';

  @override
  String get virtCloneCopyDisks => 'Копировать содержимое дисков';

  @override
  String get virtCloneLinkedNote =>
      'Выкл.: связанный клон, зависящий от дисков шаблона';

  @override
  String get virtCloneFullOnly =>
      'Связанный клон можно сделать только из шаблона';

  @override
  String get virtCloneEmptyNote => 'Выкл.: новые пустые диски того же размера';

  @override
  String get virtCloneStopFirst => 'Перед клонированием выключите её.';

  @override
  String get virtCloneFullShort => 'Полный';

  @override
  String get virtCloneLinkedShort => 'Связанный';

  @override
  String get virtCloneEmptyShort => 'Пустые диски';

  @override
  String get virtCloning => 'Клонирование…';

  @override
  String virtCloned(String name) {
    return 'Клонировано как $name';
  }

  @override
  String get virtBackupPlan => 'План';

  @override
  String get virtBackupPlanWhere => 'Датацентр → Резервное копирование';

  @override
  String get virtBackupNoPlanShort => 'Нет плана';

  @override
  String get virtBackupNoPlan =>
      'Ни одно плановое задание резервного копирования не включает этот гостевой хост.';

  @override
  String get virtBackupKeep => 'Хранить';

  @override
  String get virtBackupJobDisabled => 'Это задание отключено.';

  @override
  String virtBackupCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count копий',
      few: '$count копии',
      one: '$count копия',
    );
    return '$_temp0';
  }

  @override
  String virtSnapshotCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count снимков',
      few: '$count снимка',
      one: '$count снимок',
    );
    return '$_temp0';
  }

  @override
  String get virtBackupNoStorage =>
      'На этом узле нет хранилища для резервных копий.';

  @override
  String get virtBackupLiveTip =>
      'Резервное копирование работающей VM в режиме snapshot без остановки.';

  @override
  String get virtBackupStoppedTip => 'Выключен: копируется как есть';

  @override
  String get virtBackupNow => 'Создать копию';

  @override
  String get virtBackupNotes => 'Заметки';

  @override
  String get virtBackupProtected =>
      'Защищена: её нельзя удалить, пока защита не снята в PVE.';

  @override
  String virtBackupVerified(String state) {
    return 'Проверка: $state';
  }

  @override
  String get virtBackupRestoreOverwrites =>
      'Восстановление перезапишет текущие диски';

  @override
  String get virtBackupStopFirst => 'Перед восстановлением выключите её.';

  @override
  String get virtBackupRestoreAgain =>
      'Диски и конфигурация гостя будут заменены данными из копии.';

  @override
  String get virtBackupDeleteConfirm => 'Удалить копию';

  @override
  String get virtBackupRestoreNew => 'Восстановить как новый';

  @override
  String get virtBackupRestoreConfirm => 'Восстановить поверх';

  @override
  String get virtBackupDone => 'Копия создана';

  @override
  String get virtBackupDeleted => 'Копия удалена';

  @override
  String virtBackupRestored(String time) {
    return 'Восстановлено из $time';
  }

  @override
  String pveNeedsPrivilege(
    String account,
    String privilege,
    String path,
    String command,
  ) {
    return 'У $account нет $privilege на $path. Выдайте на хосте PVE:\n$command';
  }

  @override
  String get virtCanDelete => 'Можно удалить';

  @override
  String get virtInUse => 'Используется';

  @override
  String get virtOps => 'Действия';

  @override
  String get virtPool => 'Пул хранения';

  @override
  String get virtPoolNew => 'Новый пул хранения';

  @override
  String get virtStorageAdd => 'Добавить хранилище';

  @override
  String virtPoolUsedPct(String pct) {
    return 'Занято $pct%';
  }

  @override
  String get virtPoolInUse =>
      'Виртуальная машина использует том здесь, поэтому пул нельзя остановить или удалить.';

  @override
  String get virtPoolDelete => 'Удалить пул';

  @override
  String get virtStorageRemove => 'Убрать хранилище';

  @override
  String virtPoolDeleteAsk(String name) {
    return 'Удалить пул $name? Удаляется его определение; тома остаются на месте.';
  }

  @override
  String virtStorageRemoveAsk(String name) {
    return 'Убрать хранилище $name из конфигурации PVE? Данные на нём сохранятся.';
  }

  @override
  String virtPoolDeleteKeepsVolumes(int count) {
    return 'Его тома ($count) остаются на диске.';
  }

  @override
  String get virtPoolDeleteStorage => 'Удалить и каталог (только если пуст)';

  @override
  String virtPoolStopAsk(String name) {
    return 'Остановить пул $name? До запуска нельзя будет просматривать и создавать тома.';
  }

  @override
  String get virtStorageClusterWide =>
      'Это относится ко всем узлам кластера, где есть это хранилище.';

  @override
  String get virtStorageDisable => 'Отключить';

  @override
  String get virtStorageEnable => 'Включить';

  @override
  String virtStorageDisableAsk(String name) {
    return 'Отключить хранилище $name? ВМ с дисками на нём не запустятся, пока его снова не включат.';
  }

  @override
  String get virtPoolLogicalNote =>
      'Используется существующая группа томов как есть; ничего не форматируется.';

  @override
  String get virtPoolMountPoint => 'Точка монтирования';

  @override
  String get virtPoolSourceNfs => 'Источник (host:/путь)';

  @override
  String get virtPoolSourceVg => 'Группа томов';

  @override
  String get virtPoolSourceThin => 'Группа томов / thin pool';

  @override
  String get virtPoolSourceZfs => 'Пул ZFS';

  @override
  String get virtPoolTypeVg => 'Группа томов LVM';

  @override
  String get virtResNameEmpty => 'Введите имя';

  @override
  String get virtResNotFound => 'Больше нет на этом хосте';

  @override
  String get virtResUnsupported => 'Этот хост этого не поддерживает';

  @override
  String get virtResNameInvalid =>
      'Такое имя хост не примет (буквы, цифры, . _ -)';

  @override
  String get virtResSourceInvalid => 'Недопустимый путь или источник';

  @override
  String get virtResTargetInvalid => 'Нужен абсолютный путь';

  @override
  String get virtResCidrInvalid =>
      'Адрес с префиксом, например 192.168.150.1/24';

  @override
  String get virtResDhcpInvalid =>
      'Два адреса в сети по порядку, без адреса хоста';

  @override
  String get virtResSubnetTaken => 'Эта подсеть уже занята другой сетью';

  @override
  String get virtResBridgeInvalid => 'Недопустимое имя интерфейса';

  @override
  String get virtResFormat => 'Пул не поддерживает этот формат';

  @override
  String get virtVolNew => 'Новый том';

  @override
  String virtVolCount(int count) {
    return 'Томов: $count';
  }

  @override
  String get virtVolNone => 'В этом пуле пока нет томов.';

  @override
  String get virtVolEmptyAttach =>
      'Новый том можно позже подключить к любой ВМ';

  @override
  String get virtVolEmptyUpload => 'Можно также сразу загрузить ISO';

  @override
  String get virtVolPveName => 'PVE называет том по его ВМ: vm-<VMID>-disk-<N>';

  @override
  String get virtVolUsers => 'Используется';

  @override
  String get virtVolAllocated => 'Выделено';

  @override
  String get virtVolGrowFromGuest =>
      'Используется ВМ: увеличьте его в разделе «Оборудование» этой ВМ';

  @override
  String get virtVolInUse => 'Этот том использует ВМ';

  @override
  String virtVolBackingOf(String names) {
    return 'Базовый файл для $names';
  }

  @override
  String get virtVolIsBase =>
      'На этом томе основаны другие тома; его удаление их повредит';

  @override
  String get virtVolAttach => 'Подключить к ВМ';

  @override
  String get virtVolAttachNote =>
      'Подключается как новый диск на шину первого диска';

  @override
  String virtVolAttached(String name) {
    return 'Подключено к $name';
  }

  @override
  String get virtVolInsert => 'Вставить в CD-ROM';

  @override
  String virtVolInserted(String name) {
    return 'Вставлено в CD-ROM $name';
  }

  @override
  String virtVolNoCdrom(String name) {
    return 'У $name нет привода CD-ROM';
  }

  @override
  String virtVolDeleteAsk(String name, String pool) {
    return 'Удалить том $name из $pool? Его содержимое будет потеряно навсегда.';
  }

  @override
  String get virtUploadIso => 'Загрузить ISO';

  @override
  String virtUploadTo(String pool) {
    return 'Загрузить в $pool';
  }

  @override
  String virtUploadDone(String name) {
    return '$name загружен';
  }

  @override
  String get virtNetConfig => 'Конфигурация';

  @override
  String get virtNetConfigFile => 'Файл конфигурации';

  @override
  String get virtNetInternal => 'Внутренняя';

  @override
  String get virtNetBridgePorts => 'Порты моста';

  @override
  String get virtNetHostBridge => 'Мост хоста';

  @override
  String get virtNetPortsHint => 'eno2; пусто — внутренний мост';

  @override
  String get virtNetDhcpRange => 'Диапазон DHCP';

  @override
  String get virtNetDhcpTip => 'dnsmasq раздаёт ВМ адреса';

  @override
  String get virtNetVlanTip => 'Сетевые карты ВМ могут нести VLAN-тег';

  @override
  String get virtNetNatTip =>
      'Через хост: ВМ выходят наружу, извне к ним не попасть';

  @override
  String get virtNetRoutedTip =>
      'Маршрутизируется хостом без NAT: в LAN нужен обратный маршрут';

  @override
  String get virtNetIsolatedTip => 'Связь только между ВМ и хостом';

  @override
  String get virtNetBridgedTip =>
      'ВМ подключаются к мосту хоста, в его физическую сеть';

  @override
  String get virtNetNew => 'Новая сеть';

  @override
  String get virtNetNewBridge => 'Новый мост Linux';

  @override
  String get virtNetVirtual => 'Виртуальная сеть';

  @override
  String get virtNetDelete => 'Удалить сеть';

  @override
  String virtNetDeleteAsk(String name) {
    return 'Удалить сеть $name? Она будет остановлена, а определение удалено.';
  }

  @override
  String virtNetDeleteAskPve(String name, String node) {
    return 'Убрать мост $name с $node? Сейчас он уйдёт из ожидающей конфигурации, а с хоста — после её применения.';
  }

  @override
  String virtNetInUse(int count) {
    return 'ВМ в этой сети: $count. Удалить нельзя.';
  }

  @override
  String virtNetStopAsk(String name, int count) {
    return 'Остановить $name? $count ВМ в ней потеряют сеть до повторного запуска.';
  }

  @override
  String get virtNetInactivePve =>
      'Не активен: новый мост ждёт в ожидающей конфигурации до её применения.';

  @override
  String get virtNetPveApplyNote =>
      'Сохраняется как ожидающее изменение и вступает в силу после применения конфигурации (ifreload -a).';

  @override
  String get virtNetPendingSaved =>
      'Сохранено как ожидающее: примените конфигурацию, чтобы оно вступило в силу';

  @override
  String virtNetPendingTitle(String node) {
    return 'Ожидающие изменения сети на $node';
  }

  @override
  String get virtNetPendingTip =>
      'PVE хранит изменения сети в interfaces.new до их применения.';

  @override
  String get virtNetPendingShow => 'Показать изменения';

  @override
  String get virtNetApply => 'Применить конфигурацию';

  @override
  String virtNetApplyAsk(String node) {
    return 'Применить ожидающую конфигурацию сети на $node? PVE перезагрузит сеть хоста (ifreload -a): ошибка в ней может отрезать хост.';
  }

  @override
  String virtNetRevertAsk(String node) {
    return 'Отменить ожидающую конфигурацию сети на $node?';
  }

  @override
  String get pveTokenTipStorage =>
      'Управление хранилищем требует Datastore.Allocate на /storage (добавление, отключение, удаление), Datastore.AllocateSpace (тома) и Datastore.AllocateTemplate (загрузки); мосты Linux и применение сетевой конфигурации требуют Sys.Modify на узле.';

  @override
  String get virtCreateUnnamed => 'Без имени';

  @override
  String get virtCreateNotChosen => 'Не выбрано';

  @override
  String get virtCreateKindVmSub => 'qm · полноценная виртуальная машина KVM';

  @override
  String get virtCreateKindLxcSub => 'pct · общее ядро с хостом, легче';

  @override
  String get virtCloudImage => 'Облачный образ';

  @override
  String get virtCloudImageTip =>
      'Это образ диска с установленной системой. При создании VM образ копируется и расширяется до размера, заданного в хранилище; при первом запуске его настраивает cloud-init. Исходный образ не изменяется.';

  @override
  String get virtNoCloudImagesLibvirt =>
      'Нет доступных cloud image. Загрузите qcow2- или raw-образ в пул хранилища и убедитесь, что ни одна VM его не использует.';

  @override
  String get virtNoCloudImagesPve =>
      'Нет доступных cloud image. Загрузите qcow2-, raw- или vmdk-образ в хранилище с типом содержимого Import (требуется PVE 8.2 или новее).';

  @override
  String get virtCreateWindowsTitle => 'Windows 11 требует UEFI и TPM 2.0';

  @override
  String get virtCreateWindowsBody => 'Выберите выше UEFI и включите TPM.';

  @override
  String get virtCreateWindowsNoTpm =>
      'На этом хосте нет программного TPM (swtpm): установите его, чтобы дать ВМ TPM.';

  @override
  String virtCreateImageSize(String size) {
    return 'Образ занимает $size: диск должен быть не меньше.';
  }

  @override
  String get virtCreateImageMissing => 'Выберите облачный образ.';

  @override
  String get virtCreateIncomplete =>
      'Сначала заполните все поля, отмеченные оранжевым.';

  @override
  String virtCreateOn(String host) {
    return 'Создаётся на $host';
  }

  @override
  String get virtCiTip =>
      'Создайте учётную запись с правами sudo. Вход возможен по паролю, SSH-ключу или обоими способами.';

  @override
  String get virtCiUserInvalid =>
      'Строчные буквы, цифры, _ и -, начиная с буквы или _';

  @override
  String get virtCiCredentialsMissing => 'Задайте пароль или SSH-ключ.';

  @override
  String get virtCiHostnamePve => 'Имя хоста — это имя ВМ.';

  @override
  String get virtCiStatic => 'Статический';

  @override
  String get virtCiAddressInvalid =>
      'IPv4-адрес с префиксом, например 10.0.0.5/24';

  @override
  String get virtCiGatewayInvalid => 'IPv4-адрес, например 10.0.0.1';

  @override
  String get virtCiDnsFromDhcp => 'Пусто: из DHCP';

  @override
  String get virtCiDnsInvalid => 'IP-адреса через пробел или запятую';

  @override
  String get virtCiSearch => 'Домен поиска';

  @override
  String get virtCiSeedNote =>
      'Настройки записываются в небольшой ISO-файл и подключаются как CD-ROM. Файл удаляется вместе с VM. Сохраняется только хеш пароля.';

  @override
  String get virtCiNoToolTitle =>
      'На хосте нет средства для создания данных cloud-init';

  @override
  String virtCiNoToolBody(String tools) {
    return 'Установите на хост один из инструментов: $tools. Иначе cloud-init не создаст конфигурацию, и после запуска образа не будет учётной записи для входа.';
  }

  @override
  String get virtHwCloudInitNote =>
      'То, что cloud-init читает при первой загрузке. Не установочный носитель: вставлять сюда нечего.';

  @override
  String get virtHwCdromLater =>
      'Пока ВМ работает, привод добавится при следующем запуске (SATA и IDE не поддерживают горячее подключение).';

  @override
  String virtCreateDiskKept(String size) {
    return 'Диск оставлен размером $size, как у самого образа, — больше запрошенного: диск никогда не урезается меньше системы на нём.';
  }

  @override
  String get virtCiEditTip =>
      'Настройте cloud-init для этой VM: учётную запись с правами sudo, способ входа, имя хоста и адрес.';

  @override
  String get virtCiForeignTitle =>
      'В этом seed больше, чем записывает это приложение';

  @override
  String get virtCiForeignBody =>
      'Настройки из других инструментов, например пакеты, команды и другие учётные записи, здесь не отображаются. При сохранении seed будет заменён настройками с этой страницы.';

  @override
  String get virtCiPasswordKept => 'Задан. Оставьте пустым, чтобы сохранить';

  @override
  String get virtCiRemovePassword => 'Удалить пароль';

  @override
  String get virtCiRemovePasswordNote => 'Вход только по SSH-ключу';

  @override
  String get virtCiKeysAdded =>
      'Ключи добавляются в учётную запись. Удаление ключа здесь не удаляет его из системы — сделайте это отдельно. При смене имени пользователя создаётся новая учётная запись, старая сохраняется.';

  @override
  String get virtCiEffectTitle => 'Вступит в силу при следующей загрузке';

  @override
  String get virtCiEffectLibvirt =>
      'При сохранении записывается новый seed с новым ID экземпляра.';

  @override
  String get virtCiEffectPve =>
      'PVE сразу перезаписывает cloud-init-диск. ID экземпляра формируется из этих настроек, поэтому любое изменение создаёт новый ID.';

  @override
  String get virtCiNewInstance =>
      'При следующей загрузке cloud-init считает систему новым экземпляром: заново задаёт имя хоста, создаёт учётную запись, если её нет, задаёт пароль, добавляет ключи и заново записывает настройки сети. Он также создаёт новые SSH-ключи хоста, поэтому SSH-клиенты предупредят, что ключ хоста изменился. До этой загрузки ничего не меняется.';

  @override
  String get virtCiSaved => 'Сохранено. Вступит в силу при следующей загрузке.';

  @override
  String get virtSnapshotExternal => 'Только диски на ходу';

  @override
  String get virtSnapshotExternalTip =>
      'VM продолжает работать. Для каждого диска в выбранном пуле создаётся qcow2 overlay, и далее VM использует эту цепочку snapshot.';

  @override
  String get virtSnapshotFormInternal => 'Внутренний (в образе)';

  @override
  String get virtSnapshotOverlayPool => 'Пул слоёв';

  @override
  String get virtSnapshotOverlayBeside => 'Рядом с каждым диском';

  @override
  String get virtSnapshotExternalNoMemory =>
      'Внешний снимок никогда не содержит память: гость не останавливается.';

  @override
  String get virtSnapshotChain => 'Цепочка дисков';

  @override
  String virtSnapshotChainDepth(String count) {
    return '$count слоёв';
  }

  @override
  String get virtSnapshotChainFile => 'Файл';

  @override
  String get virtSnapshotChainActive => 'Используется сейчас';

  @override
  String get virtSnapshotChainBase => 'Базовый образ';

  @override
  String get virtSnapshotNoSupport =>
      'Хранилище гостя не поддерживает снимки, поэтому создать его нельзя.';

  @override
  String get virtSnapshotRevertChain =>
      'При восстановлении snapshot из цепочки работающий overlay объединяется с образом, после чего новые snapshot использовать нельзя. Восстановить можно только последний snapshot.';

  @override
  String get virtSnapshotRevertHasChildren =>
      'Отказано, пока на этом снимке стоит более поздний.';

  @override
  String get virtSnapshotDiff => 'Отличия от текущего';

  @override
  String get virtSnapshotDiffNone =>
      'Конфигурация не изменилась с этого снимка.';

  @override
  String get virtSnapshotDiffShow => 'Сравнить с текущим';

  @override
  String get virtSnapshotDiffGroupCpu => 'Процессор';

  @override
  String get virtSnapshotDiffGroupMemory => 'Память';

  @override
  String get virtSnapshotDiffGroupDisks => 'Диски';

  @override
  String get virtSnapshotDiffGroupNic => 'Интерфейсы';

  @override
  String get virtSnapshotDiffGroupFirmware => 'Прошивка';

  @override
  String get virtSnapshotDiffGroupBoot => 'Загрузка';

  @override
  String get virtSnapshotDiffGroupOther => 'Прочее';

  @override
  String virtSnapshotDiffValue(String after, String before) {
    return '$before → $after';
  }

  @override
  String get virtSnapshotDiffRemoved => 'удалено';

  @override
  String get virtSnapshotDiffAdded => 'добавлено';

  @override
  String virtSnapshotDiffAsk(String snapshot) {
    return 'Что изменится при откате к $snapshot:';
  }

  @override
  String virtSnapshotDiffHost(String error) {
    return 'Узел не смог сказать, что отличается: $error';
  }

  @override
  String virtSnapshotExternalExists(String count) {
    return 'Гость уже на $count слоях; этот снимок добавит ещё один.';
  }

  @override
  String get virtToTemplate => 'Сделать шаблоном';

  @override
  String get virtToTemplateNote =>
      'Шаблон нельзя запустить и нельзя вернуть в гостя. Его диски становятся базовыми образами, которые разделяет связанный клон.';

  @override
  String virtToTemplateConfirm(String name) {
    return 'Сделать $name шаблоном?';
  }

  @override
  String get virtToTemplateIrreversible =>
      'Это необратимо: шаблон нельзя вернуть в гостя.';

  @override
  String get virtToTemplateStopped => 'Сначала выключите его.';

  @override
  String get virtToTemplateSnapshots =>
      'Гость со снимками не может стать шаблоном.';

  @override
  String virtTemplateCreated(String name) {
    return '$name теперь шаблон';
  }

  @override
  String get virtTemplateTip => 'Шаблон запускается только после клонирования.';

  @override
  String get virtCloneStorageSame => 'Как у источника';

  @override
  String get virtCloneNodeSame => 'Как у источника';

  @override
  String get virtCloneStorageContent =>
      'Это хранилище не хранит диски виртуальных машин.';

  @override
  String get virtCloneStorageShared =>
      'Для копирования на другой узел нужно общее хранилище.';

  @override
  String get virtCloneNodeUnknown => 'У этого хоста нет такого узла.';

  @override
  String get virtCloneLinkedTarget =>
      'Связанный клон использует диски шаблона, поэтому не может указать хранилище или узел.';

  @override
  String get virtBackupJobs => 'Задания резервного копирования';

  @override
  String get virtBackupJobsNone =>
      'Нет задания резервного копирования по расписанию. Добавьте его, чтобы копировать гостей регулярно.';

  @override
  String get virtBackupJobNew => 'Новое задание';

  @override
  String get virtBackupJobRun => 'Запустить сейчас';

  @override
  String get virtBackupJobRunAsk =>
      'Запустить это задание резервного копирования сейчас?';

  @override
  String virtBackupJobDeleteAsk(String id) {
    return 'Удалить задание $id? Сделанные копии останутся.';
  }

  @override
  String get virtBackupJobSaved => 'Задание сохранено';

  @override
  String get virtBackupJobDeleted => 'Задание удалено';

  @override
  String get virtBackupJobStarted => 'Задание запущено';

  @override
  String get virtBackupSchedule => 'Расписание';

  @override
  String get virtBackupScheduleHelp =>
      'Подмножество календарных событий systemd: 02:30, mon..fri 02:30, sat 03:00, daily, hourly, */15.';

  @override
  String get virtBackupScheduleInvalid => 'Хост не принимает такое расписание.';

  @override
  String virtBackupScheduleNext(String times) {
    return 'Следующие запуски: $times';
  }

  @override
  String get virtBackupSelection => 'Гости';

  @override
  String get virtBackupSelectionAll => 'Все гости';

  @override
  String get virtBackupSelectionList => 'Выбранные гости';

  @override
  String get virtBackupSelectionNone => 'Выберите хотя бы одного гостя.';

  @override
  String get virtBackupMail => 'Уведомление';

  @override
  String get virtBackupNotesTemplate => 'Заметки к копии';

  @override
  String virtBackupNotesTemplateTip(String vars) {
    return 'Заметки добавляются к каждой копии задания. Заменяются: $vars.';
  }

  @override
  String get virtBackupPrune => 'Хранение';

  @override
  String get virtBackupPruneTip =>
      'Параметры хранения PVE, напр. keep-last=7,keep-daily=4. Пусто: из хранилища или узла.';

  @override
  String get virtBackupJobNode => 'Узел';

  @override
  String get virtBackupJobNodeAny => 'Каждый узел';

  @override
  String get virtBackupEnabled => 'Включено';

  @override
  String get virtBackupOptions => 'Параметры';

  @override
  String get virtBackupProtect => 'Защитить';

  @override
  String get virtBackupProtectTip =>
      'Защищённая копия не удаляется по хранению и не может быть удалена, пока защита не снята.';

  @override
  String get virtBackupEditNotes => 'Заметки';

  @override
  String get virtBackupSaveNotes => 'Сохранить';

  @override
  String get virtBackupEdited => 'Копия обновлена';

  @override
  String get virtBackupRestoreStorage => 'Восстановить в хранилище';

  @override
  String get virtBackupRestoreStorageSame => 'Как в копии';

  @override
  String get virtCloneStorageMissing =>
      'Ни одно хранилище на этом узле не хранит диски виртуальных машин.';

  @override
  String get virtBackupCompress => 'Сжатие';

  @override
  String get virtBackupUnprotect => 'Снять защиту';

  @override
  String get virtBackupModeStops =>
      'suspend и stop прерывают работу гостя на время копирования.';

  @override
  String get virtBackupScheduleValidate => 'Проверить на хосте';

  @override
  String virtBackupSelected(int count) {
    return 'Выбрано: $count';
  }

  @override
  String get virtBackupExcludeTip =>
      'Берутся все гости узла. Выключите одного, чтобы исключить его.';

  @override
  String virtNetEditAsk(int count) {
    return 'Изменения работающей сети вступят в силу после перезапуска. При перезапуске сетевое подключение потеряют $count подключённых VM.';
  }

  @override
  String get virtNetEditAskNoGuest =>
      'Изменения работающей сети вступят в силу после перезапуска.';

  @override
  String get virtNetEditRestart => 'Перезапустить, чтобы применить сейчас';

  @override
  String get virtNetEditRestartNote =>
      'ВМ в этой сети теряют связь на время перезапуска.';

  @override
  String get virtNetEditPending =>
      'В определении есть изменение, которое работающая сеть ещё не применила.';

  @override
  String get virtNetRestart => 'Перезапустить';

  @override
  String virtNetRestartAsk(String name, int count) {
    return 'Перезапустить $name? ВМ в этой сети ($count) останутся без связи, пока она не вернётся.';
  }

  @override
  String virtNetRestartAskNone(String name) {
    return 'Перезапустить $name? В ней ничего нет.';
  }

  @override
  String get virtNetHosts => 'Статические адреса';

  @override
  String get virtNetHostAdd => 'Добавить адрес';

  @override
  String get virtNetHostMac => 'MAC';

  @override
  String get virtNetHostIp => 'Адрес';

  @override
  String get virtNetHostName => 'Имя (необязательно)';

  @override
  String get virtNetHostEmpty =>
      'Ни одному MAC-адресу не назначен постоянный IP; все VM получат адрес из диапазона DHCP.';

  @override
  String get virtNetHostOthers =>
      'Каждая другая ВМ получает адрес из диапазона DHCP.';

  @override
  String get virtNetHostInvalid =>
      'MAC, адрес или имя, которые хост отклонит, или один и тот же MAC дважды.';

  @override
  String get virtNetManagementIface =>
      'Этот интерфейс несёт собственный адрес хоста. Изменение или применение отрежет хост от сети.';

  @override
  String get virtNetManagementTip =>
      'Этот интерфейс передаёт управляющий трафик хоста или является нижележащим для управляющего интерфейса. Приложение его не изменяет.';

  @override
  String get virtNetPhysicalTip =>
      'Физический интерфейс принадлежит хосту: приложение изменяет только мосты.';

  @override
  String get virtNetVlanAware => 'Поддержка VLAN';

  @override
  String get virtCiExpire => 'Срок действия пароля истекает';

  @override
  String get virtCiExpireNote =>
      'При первом входе с ним нужно задать новый. Только libvirt: PVE записывает \"expire: false\" и такой настройки не имеет.';

  @override
  String get virtCiSearchHint => 'lab.example dev.lab.example';

  @override
  String get virtCiSearchTip =>
      'Несколько, через пробел; resolv.conf сохраняет первые несколько.';

  @override
  String virtCiNicsTip(int count) {
    return 'Сетевых карт в сетевой конфигурации seed: $count; форма изменяет первую.';
  }

  @override
  String get virtUsbByVendor => 'По производителю и продукту';

  @override
  String get virtUsbByAddress => 'По адресу';

  @override
  String get virtUsbAddressTip =>
      'Устройство привязано к этому адресу: всё, что туда подключено, передаётся ВМ. libvirt обозначает USB hostdev номером шины и устройства.';

  @override
  String virtUsbPortNote(int bus, String port) {
    return 'шина $bus · порт $port';
  }

  @override
  String get virtSbUnsupported =>
      'В дескрипторах прошивки хоста нет прошивки Secure Boot с зарегистрированными ключами, поэтому домен с ним не запустится.';

  @override
  String get virtCreateSecureBoot => 'Secure Boot';

  @override
  String get virtCreateSecureBootNote =>
      'Загружаются только подписанные ядра и загрузчики.';

  @override
  String virtUsbAddressNote(int bus, int device) {
    return 'шина $bus · устройство $device';
  }

  @override
  String get virtHwRevertPendingTitle => 'Отменить ожидающие изменения';

  @override
  String virtHwRevertPendingBody(String name) {
    return '$name возвращается к тому, что сейчас работает: определение перезаписывается из работающего, и следующий запуск получит ровно то, что есть сейчас. Файл NVRAM и прошивка остаются без изменений.';
  }

  @override
  String virtHwRevertAllAsk(String name) {
    return 'Отменить все изменения, ожидающие следующего запуска $name?';
  }

  @override
  String get virtBackupPlanNew => 'Новый план';

  @override
  String get virtBackupPlanNewTip =>
      'Расписание, по которому копируется только этот гостевой хост.';

  @override
  String virtBackupPlanOthers(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Также копирует ещё $count гостей',
      few: 'Также копирует ещё $count гостей',
      one: 'Также копирует ещё $count гостя',
      zero: 'Других гостей нет',
    );
    return '$_temp0';
  }

  @override
  String get reduceMotion => 'Уменьшение движения';

  @override
  String get copyLink => 'Копировать ссылку';

  @override
  String funcNeedsAgentHttps(String func) {
    return 'Для $func требуется подключение к этому Monitor по HTTPS. Также можно разрешить HTTP и на Monitor, и в приложении.';
  }

  @override
  String get monitorAccess => 'Доступ';

  @override
  String get monitorChangePassword => 'Сменить пароль';

  @override
  String get monitorNewPassword => 'Новый пароль';

  @override
  String get monitorCurrentPassword => 'Ваш текущий пароль';

  @override
  String get monitorPasswordTooShort => 'Не менее 8 символов';

  @override
  String get monitorPasswordMismatch => 'Пароли не совпадают';

  @override
  String get monitorErrReauth => 'Неверный пароль.';

  @override
  String get monitorPasswordNotSaved =>
      'Пароль на Monitor изменён, но приложению не удалось его сохранить. Обновите пароль Monitor в настройках этого сервера.';

  @override
  String get firewall => 'Брандмауэр';

  @override
  String get firewallLinuxOnly =>
      'Управление брандмауэром поддерживает серверы Linux с ufw или firewalld.';

  @override
  String get firewallNeedsRoot =>
      'Для чтения правил брандмауэра нужны права root. Введите пароль sudo, чтобы продолжить.';

  @override
  String get firewallIncoming => 'Входящий';

  @override
  String get firewallOutgoing => 'Исходящий';

  @override
  String get firewallRouted => 'Пересылаемый';

  @override
  String get firewallDefaultPolicy => 'Политика по умолчанию';

  @override
  String get firewallLogging => 'Журналирование';

  @override
  String get firewallRules => 'Правила';

  @override
  String get firewallRule => 'Правило';

  @override
  String get firewallAddRule => 'Добавить правило';

  @override
  String get firewallAnywhere => 'Любой';

  @override
  String firewallFromFmt(String source) {
    return 'от $source';
  }

  @override
  String get firewallFrom => 'Откуда';

  @override
  String get firewallTo => 'Куда';

  @override
  String get firewallProtocol => 'Протокол';

  @override
  String get firewallInterface => 'Интерфейс';

  @override
  String get firewallComment => 'Комментарий';

  @override
  String get firewallAppProfile => 'Профиль приложения';

  @override
  String get firewallPrepend => 'Поместить перед всеми остальными правилами';

  @override
  String get firewallIpv6Off =>
      'IPv6 выключен (IPV6=no): правила v6 не загружаются.';

  @override
  String get firewallReload => 'Перезагрузить';

  @override
  String get firewallNothingMatched =>
      'Укажите порт, профиль приложения, адрес или интерфейс.';

  @override
  String get firewallInvalidPort =>
      'Недопустимый порт. Используйте 22, 80,443 или 6000:6010.';

  @override
  String get firewallTooManyPorts =>
      'Не более 15 портов; диапазон считается за два.';

  @override
  String get firewallPortsNeedProtocol =>
      'Для списка или диапазона портов нужен tcp или udp.';

  @override
  String get firewallInvalidAddress =>
      'Недопустимый адрес. Используйте IP-адрес или сеть, например 192.168.1.0/24.';

  @override
  String get firewallMixedIpVersions =>
      'Откуда и Куда должны быть оба IPv4 или оба IPv6.';

  @override
  String get firewallInvalidInterface => 'Недопустимое имя интерфейса.';

  @override
  String get firewallInvalidComment =>
      'Комментарий не может содержать \' или переносы строк.';

  @override
  String get firewallInvalidProtocol => 'Неподдерживаемый протокол.';

  @override
  String get firewallInterfaceIn => 'Входящий интерфейс';

  @override
  String get firewallInterfaceOut => 'Исходящий интерфейс';

  @override
  String get firewallSourcePort => 'Порт источника';

  @override
  String get firewallMoreOptions => 'Дополнительные параметры';

  @override
  String get firewallNoneInstalled =>
      'На этом сервере не установлены ни ufw, ни firewalld. Установите один из них через менеджер пакетов системы, например `apt install ufw` или `dnf install firewalld`.';

  @override
  String get firewallKeepAccess =>
      'Сначала оставить порты этого приложения открытыми';

  @override
  String firewallWillRefuseFmt(String access) {
    return '$access: новые подключения этого приложения будут отклоняться. Текущее подключение сохранится, пока не оборвётся.';
  }

  @override
  String firewallMayRefuseFmt(String access) {
    return '$access: новые подключения к приложению могут быть отклонены в зависимости от исходного IP-адреса или входящего сетевого интерфейса. Приложение не может определить это заранее.';
  }

  @override
  String firewallRateLimitedFmt(String access) {
    return '$access: подключения будут ограничены по частоте. Адрес, открывший 6 и более подключений за 30 секунд, будет отклонён, а это приложение может переподключаться так часто.';
  }

  @override
  String get firewallConflict =>
      'ufw и firewalld включены одновременно. Оба записывают правила ядра, и решает тот, что загрузился последним.';

  @override
  String get firewallDefaultZone => 'Зона по умолчанию';

  @override
  String get firewallZone => 'Зона';

  @override
  String get firewallTarget => 'Цель';

  @override
  String get firewallMasquerade => 'Маскарадинг';

  @override
  String get firewallServices => 'Службы';

  @override
  String get firewallPorts => 'Порты';

  @override
  String get firewallSources => 'Источники';

  @override
  String get firewallInterfaces => 'Интерфейсы';

  @override
  String get firewallRichRules => 'Расширенные правила';

  @override
  String get firewallForwardPorts => 'Перенаправленные порты';

  @override
  String get firewallRuntimeOnly => 'только runtime';

  @override
  String get firewallPermanentOnly => 'только permanent';

  @override
  String get firewallThisConnection => 'это подключение';

  @override
  String get firewallDefaultTag => 'по умолчанию';

  @override
  String get firewallDrift =>
      'Действующая конфигурация отличается от сохранённой. После reload или перезагрузки будет действовать сохранённая.';

  @override
  String firewallDriftLockoutFmt(String access) {
    return 'После reload или перезагрузки $access будет отклоняться: сохранённая конфигурация его не пропускает.';
  }

  @override
  String get firewallSaveRuntime => 'Сохранить как permanent';

  @override
  String get firewallReloadLoses =>
      'Изменения, не сохранённые как permanent, будут потеряны.';

  @override
  String get firewallPanic => 'Включён режим panic: все пакеты отбрасываются.';

  @override
  String get firewallPanicOff => 'Выключить режим panic';

  @override
  String get firewallStoppedNote =>
      'firewalld остановлен. Изменения сохраняются и вступят в силу при запуске.';

  @override
  String get firewallInvalidSource =>
      'Недопустимый источник. Используйте адрес, сеть вроде 192.168.1.0/24, ipset:ИМЯ или MAC-адрес.';

  @override
  String get firewallInvalidRichRule =>
      'Rich rule начинается с «rule» и занимает одну строку.';

  @override
  String get firewallInvalidForwardPort =>
      'Используйте port=80:proto=tcp:toport=8080, с toport, toaddr или обоими.';

  @override
  String get virtCreateVmidInvalid => 'VMID от 100 до 999999999.';

  @override
  String get virtCreateNodeOffline => 'Этот узел не в сети.';

  @override
  String get virtCreateMediaMissing =>
      'Этого установочного образа нет на хосте.';

  @override
  String get virtCreateNetworkMissing =>
      'Новая машина не может использовать эту сеть.';

  @override
  String get virtCreateNotOffered =>
      'Этот хост не предлагает этого для новой ВМ.';

  @override
  String get virtCreateSecureBootNeedsUefi => 'Для Secure Boot нужен UEFI.';

  @override
  String get virtGuestNotStopped => 'Сначала выключите её.';

  @override
  String get virtGuestIsTemplate => 'Это уже шаблон.';

  @override
  String get virtCreateImageBigger =>
      'Образ больше диска: сделайте диск не меньше образа.';

  @override
  String get virtBackupIssueStorage =>
      'Это хранилище не содержит резервных копий на этом узле.';

  @override
  String get virtBackupIssueOption =>
      'PVE не принимает такой режим или сжатие.';

  @override
  String get virtBackupIssueNodeOffline => 'Узел задания не в сети.';

  @override
  String get programWaiting => 'Ожидание действия';

  @override
  String get programWaitingPermission => 'Ожидание разрешения';

  @override
  String get programWaitingQuestion => 'Ожидание ответа';

  @override
  String get programWaitingAuth => 'Ожидание входа';

  @override
  String get programStatus => 'Состояние программы';

  @override
  String get programIdle => 'Неактивна';

  @override
  String get programThisShell => 'Эта оболочка';

  @override
  String get programProgress => 'Ход выполнения';

  @override
  String get programCommandRunning => 'Выполняется команда';

  @override
  String get programCommandSucceeded => 'Последняя команда выполнена успешно';

  @override
  String programCommandFailed(int code) {
    return 'Последняя команда завершилась с кодом $code';
  }

  @override
  String get programStatusAlerts =>
      'Уведомлять, когда программе нужно ваше внимание';

  @override
  String get programStatusAlertsTip =>
      'Для невидимого терминала: когда программа сообщает, что ожидает вас, завершилась или выдала ошибку (OSC 7501, OSC 9;4), либо завершается команда, выполнявшаяся не менее 30 секунд (OSC 133).';

  @override
  String get termLineHeight => 'Высота строки';

  @override
  String get termLineHeightTip =>
      'Высота строки терминала в диапазоне от 1,0 до 2,0 размера шрифта. Как и размер шрифта, этот параметр влияет на количество помещающихся строк.';

  @override
  String get termFontTip =>
      'Если файл шрифта не выбран, терминал использует системный моноширинный шрифт, а для отсутствующих глифов — шрифты с глифами CJK и emoji.';

  @override
  String get termPalette => 'Палитра';

  @override
  String get termPaletteLight => 'Светлая палитра';

  @override
  String get termPaletteDark => 'Тёмная палитра';

  @override
  String get termPaletteTip =>
      'Импорт палитр Windows Terminal, iTerm2 или ServerBox JSON. Пакеты тем (.fsbt) не меняют цвета терминала.';

  @override
  String get termPaletteApplyBoth => 'Применить к светлой и тёмной';

  @override
  String termPaletteShowAll(int count) {
    return 'Показать все ($count)';
  }

  @override
  String get termPaletteCollapse => 'Свернуть';

  @override
  String get termPaletteDragHere => 'Перетащите сюда';

  @override
  String get termPaletteFileTooLarge => 'Файл палитры слишком большой.';

  @override
  String termPaletteLimitReached(int max) {
    return 'Достигнут лимит импортированных палитр ($max). Сначала удалите существующую пользовательскую палитру.';
  }

  @override
  String get termPaletteEmptyFile => 'Файл палитры пуст.';

  @override
  String get termPaletteBinaryUnsupported =>
      'Файл не является текстом UTF-8. Бинарные файлы .itermcolors не поддерживаются; экспортируйте в XML .itermcolors или JSON.';

  @override
  String get termPaletteUnsupportedFormat =>
      'Файл не является палитрой терминала ServerBox, схемой Windows Terminal или файлом цветов iTerm2.';

  @override
  String termPaletteUnsupportedVersion(String version) {
    return 'Неподдерживаемая версия палитры ($version).';
  }

  @override
  String get termPaletteMissingLightDark =>
      'Палитра ServerBox должна содержать карты цветов для тёмной и светлой тем.';

  @override
  String get termPaletteNoWtSchemes =>
      'В этом файле не найдено корректных схем Windows Terminal.';

  @override
  String termPaletteInvalidColor(String key) {
    return 'Отсутствует или некорректен цвет «$key».';
  }

  @override
  String termPaletteUnsupportedColorSpace(String space) {
    return 'Неподдерживаемое цветовое пространство iTerm2 «$space». Поддерживаются только sRGB и Calibrated.';
  }

  @override
  String get termFollowAppBg => 'Использовать фон темы приложения';

  @override
  String get termFollowAppBgTip =>
      'Использовать цвет фона темы приложения вместо фона палитры, когда оба используют один и тот же светлый или тёмный режим.';

  @override
  String get netSpeed => 'Скорость сети';

  @override
  String get inRange => 'за период';

  @override
  String threadsFmt(int count) {
    return 'Потоков: $count';
  }

  @override
  String get workspace => 'Рабочее пространство';

  @override
  String get workspaceTroubleshoot => 'Диагностика';

  @override
  String workspaceNotConnected(String server) {
    return '$server не подключён';
  }

  @override
  String get workspaceConnectHint =>
      'Этот сервер настроен не подключаться при запуске.';

  @override
  String workspaceAllTabs(int count) {
    return 'Все вкладки ($count)';
  }

  @override
  String get workspaceAsleep => 'Не подключено';

  @override
  String workspaceClosed(String what) {
    return 'Закрыто: $what';
  }

  @override
  String get workspaceClosePane => 'Закрыть панель';

  @override
  String get workspaceClosePaneHint =>
      'Закрывает все её вкладки; можно отменить';

  @override
  String get workspaceDropLeft => 'Слева';

  @override
  String get workspaceDropRight => 'Справа';

  @override
  String get workspaceDropTop => 'Сверху';

  @override
  String get workspaceDropBottom => 'Снизу';

  @override
  String get workspaceDropMerge => 'Добавить в эту панель';

  @override
  String get workspaceEmpty => 'Пустое рабочее пространство';

  @override
  String get workspaceEmptyTemplate =>
      'В пустом рабочем пространстве нет макета для сохранения';

  @override
  String workspaceFromTemplate(String template, String server) {
    return 'Новое рабочее пространство из «$template» на $server';
  }

  @override
  String get workspaceHidden => 'Скрыта';

  @override
  String get workspaceMaximize => 'Развернуть';

  @override
  String workspaceMaximized(int pane, int hidden) {
    return 'Панель $pane развёрнута, скрыто: $hidden';
  }

  @override
  String workspaceMaximizeHint(String keys) {
    return '$keys или двойной щелчок по панели вкладок';
  }

  @override
  String get workspaceNewEmpty => 'Новое пустое рабочее пространство';

  @override
  String get workspaceNewPane => 'Новая панель';

  @override
  String get workspaceNewTab => 'Новая вкладка';

  @override
  String get workspaceNewTabFocused => 'Новая вкладка · в активной панели';

  @override
  String get workspaceNoMatch => 'Ничего не найдено';

  @override
  String get workspaceNothingToReopen => 'Нечего открыть повторно';

  @override
  String workspacePane(int index) {
    return 'Панель $index';
  }

  @override
  String get workspacePaneActions => 'Действия панели';

  @override
  String workspacePaneCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count панели',
      many: '$count панелей',
      few: '$count панели',
      one: '$count панель',
    );
    return '$_temp0';
  }

  @override
  String get workspacePanes => 'Панели';

  @override
  String workspacePanesHead(String workspace) {
    return '$workspace · показаны две панели; нажатая получает фокус';
  }

  @override
  String workspacePaneTabs(int index) {
    return 'Вкладки панели $index';
  }

  @override
  String workspacePickView(String server) {
    return 'Новая вкладка на $server · выберите вид';
  }

  @override
  String get workspaceQuickOpen => 'Быстрое открытие';

  @override
  String get workspaceQuickOpenHead =>
      'Быстрое открытие · Enter открывает первый результат';

  @override
  String get workspaceQuickOpenHint =>
      'Серверы, виды, вкладки или рабочие пространства, например db docker';

  @override
  String get workspaceRestore => 'Восстановить';

  @override
  String get workspaceSaveTemplate => 'Сохранить макет как шаблон';

  @override
  String get workspaceSeamTip =>
      'Перетащите, чтобы изменить размер; двойной щелчок выравнивает';

  @override
  String get workspaceSplitDown => 'Разделить вниз';

  @override
  String get workspaceSplitRight => 'Разделить вправо';

  @override
  String get workspaceSwitchTo => 'Перейти';

  @override
  String get workspaceSwitchWorkspace => 'Сменить рабочее пространство';

  @override
  String workspaceSyncBar(int count) {
    return 'Синхронный ввод: набранный текст отправляется в терминалы этого рабочего пространства ($count)';
  }

  @override
  String get workspaceSyncOff => 'Отключить синхронный ввод';

  @override
  String get workspaceSyncOn => 'Синхронный ввод во все терминалы';

  @override
  String get workspaceSyncOnToast =>
      'Синхронный ввод включён: ввод в любом терминале отправляется во все терминалы этого рабочего пространства';

  @override
  String get workspaceSyncOffToast => 'Синхронный ввод выключен';

  @override
  String workspaceTemplateOf(String workspace) {
    return 'Макет $workspace';
  }

  @override
  String workspaceTemplateSaved(String name) {
    return 'Шаблон «$name» сохранён';
  }

  @override
  String get workspaceTemplatesHead =>
      'Шаблоны макета · новое рабочее пространство на сервере активной панели';

  @override
  String get workspaceMoveTo => 'Переместить в рабочее пространство';

  @override
  String workspaceMoved(String server, String workspace) {
    return 'Терминал $server перемещён в «$workspace», соединение сохранено';
  }

  @override
  String get workspaceNew => 'Новое рабочее пространство';

  @override
  String get workspaceIntoFocused => 'В активную панель';

  @override
  String get keybindings => 'Сочетания клавиш';

  @override
  String get kbSearchHint => 'Поиск команд, клавиш или областей действия';

  @override
  String get kbOnlyModified => 'Только изменённые';

  @override
  String get kbResetAll => 'Сбросить все по умолчанию';

  @override
  String get kbResetAllAsk =>
      'Сбросить все сочетания клавиш на этой платформе по умолчанию?';

  @override
  String get kbResetDone => 'Сочетания по умолчанию восстановлены';

  @override
  String get kbResetOne => 'Сбросить по умолчанию';

  @override
  String get kbUnassigned => 'Не назначено';

  @override
  String get kbFixed => 'Фиксированное';

  @override
  String get kbModified => 'Изменено';

  @override
  String get kbDefault => 'По умолчанию';

  @override
  String get kbFixedHint => 'Эти клавиши нельзя изменить';

  @override
  String get kbNote =>
      'Сочетания для рабочей области работают только в ней. Глобальные сочетания, например для открытия настроек, работают на любой странице. В терминале вне рабочей области сочетания для действий рабочей области, настроек и вкладок сервера передаются в shell, поскольку эти действия там недоступны. Копирование, вставка и выделение всего текста — команды терминала, их нельзя настроить в этом списке.';

  @override
  String kbCurrent(String keys, String scope) {
    return 'Текущее: $keys · Область: $scope';
  }

  @override
  String get kbPress => 'Нажмите сочетание клавиш';

  @override
  String get kbRecordHint =>
      'Enter — подтвердить, Esc — отменить. Если фокус пропал, нажмите на поле выше и повторите.';

  @override
  String kbConflict(String name, String scope) {
    return 'Конфликтует с «$name» ($scope)';
  }

  @override
  String get kbConflictNote =>
      'После подтверждения это сочетание будет удалено у конфликтующей команды.';

  @override
  String get kbRemove => 'Удалить сочетание';

  @override
  String kbChanged(String name, String keys) {
    return '«$name» теперь $keys';
  }

  @override
  String get kbScopeGlobal => 'Глобально';

  @override
  String get kbScopeSettings => 'Страница настроек';

  @override
  String get kbScopeServerTab => 'Вкладка серверов';

  @override
  String get kbWsSplitRight => 'Рабочее пространство: разделить вправо';

  @override
  String get kbWsSplitDown => 'Рабочее пространство: разделить вниз';

  @override
  String get kbWsFocusLeft => 'Рабочее пространство: фокус на панель слева';

  @override
  String get kbWsFocusRight => 'Рабочее пространство: фокус на панель справа';

  @override
  String get kbWsFocusUp => 'Рабочее пространство: фокус на панель сверху';

  @override
  String get kbWsFocusDown => 'Рабочее пространство: фокус на панель снизу';

  @override
  String get kbWsNewTab => 'Рабочее пространство: новая вкладка';

  @override
  String get kbWsCloseTab => 'Рабочее пространство: закрыть вкладку';

  @override
  String get kbWsNextTab => 'Рабочее пространство: следующая вкладка';

  @override
  String get kbWsPrevTab => 'Рабочее пространство: предыдущая вкладка';

  @override
  String get kbWsTabs => 'Рабочее пространство: вкладки активной панели';

  @override
  String get kbWsReopenTab => 'Рабочее пространство: открыть закрытую вкладку';

  @override
  String get kbWsMaximize =>
      'Рабочее пространство: развернуть или восстановить панель';

  @override
  String get kbWsSync =>
      'Рабочее пространство: синхронный ввод во все терминалы';

  @override
  String get kbWsQuickOpen => 'Рабочее пространство: быстрое открытие';

  @override
  String get kbWsSwitcher =>
      'Рабочее пространство: сменить рабочее пространство';

  @override
  String get kbHomeTab => 'Главная: перейти на вкладку 1–9';

  @override
  String get kbAppSettings => 'Открыть настройки';

  @override
  String get kbSettingsSearch => 'Настройки: поиск';

  @override
  String get kbServerPrev => 'Серверы: предыдущий сервер';

  @override
  String get kbServerNext => 'Серверы: следующий сервер';

  @override
  String get kbServerList => 'Серверы: список серверов';

  @override
  String get kbServerClose => 'Серверы: закрыть подробности';

  @override
  String get storageTitle => 'Хранилище';

  @override
  String get storageLinuxOnly =>
      'Управление хранилищем в настоящее время поддерживает серверы Linux.';

  @override
  String get storageDisks => 'Диски';

  @override
  String get storageRaid => 'RAID-массив';

  @override
  String get storagePools => 'Пулы ZFS';

  @override
  String get storageNoFilesystem => 'Нет файловой системы';

  @override
  String storageUsage(Object total, Object used) {
    return '$used из $total';
  }

  @override
  String storageFree(Object size) {
    return '$size свободно';
  }

  @override
  String get storageBusyMounted => 'Используется';

  @override
  String get storageBusySwap => 'Подкачка';

  @override
  String get storageBusyRaid => 'В RAID-массиве';

  @override
  String get storageBusyPool => 'В пуле';

  @override
  String get storageBusyVolume => 'Содержит том';

  @override
  String get storageBusyReadOnly => 'Только чтение';

  @override
  String get storageBusySystem => 'Системный раздел';

  @override
  String get storageSystemMount =>
      'Система использует эту точку монтирования; она останется смонтированной.';

  @override
  String get storageNotMounted => 'В этой точке больше ничего не смонтировано.';

  @override
  String get storageMount => 'Подключить';

  @override
  String get storageUnmount => 'Отключить';

  @override
  String get storageFormat => 'Форматировать';

  @override
  String get storageInitialize => 'Инициализировать';

  @override
  String get storageSmartTest => 'Тест SMART';

  @override
  String get storageFilesystem => 'Файловая система';

  @override
  String get storageLabel => 'Метка';

  @override
  String get storageMountpoint => 'Точка монтирования';

  @override
  String get storageMountPersist =>
      'Подключать при каждом запуске (/etc/fstab)';

  @override
  String get storageMountOwn =>
      'Разрешить ServerBox запись сюда (для резервных копий)';

  @override
  String get storageName => 'Имя';

  @override
  String get storageLevel => 'Уровень';

  @override
  String get storageLayout => 'Схема';

  @override
  String storagePickDevices(Object count) {
    return 'Выберите не менее $count устройств. Данные на них будут потеряны.';
  }

  @override
  String get storageCreateRaid => 'Создать RAID-массив';

  @override
  String storageCreateRaidBody(Object devices, Object level, Object name) {
    return 'Создаёт /dev/$name (RAID $level) из $devices. Все данные на них будут потеряны.';
  }

  @override
  String get storageCreatePool => 'Создать пул';

  @override
  String storageCreatePoolBody(Object devices, Object layout, Object name) {
    return 'Создаёт пул $name ($layout) из $devices. Все данные на них будут потеряны.';
  }

  @override
  String storageFormatBody(Object device) {
    return 'Создаёт новую файловую систему на $device. Все данные на нём будут потеряны.';
  }

  @override
  String storageInitializeBody(Object device) {
    return 'Стирает $device и создаёт один раздел на весь диск. Все данные будут потеряны.';
  }

  @override
  String storageMountBody(Object device, Object mountpoint) {
    return 'Подключает $device в $mountpoint.';
  }

  @override
  String storageUnmountBody(Object mountpoint) {
    return 'Отключает $mountpoint и прекращает подключать его при запуске.';
  }

  @override
  String storageSmartTestBody(Object device) {
    return 'Запускает короткий самотест $device. Он займёт несколько минут; ход выполнения и результат появятся здесь.';
  }

  @override
  String get storageAddMember => 'Добавить диск';

  @override
  String storageAddMemberBody(Object array, Object device) {
    return 'Добавляет $device в /dev/$array: он заменит отказавший диск или будет ждать как запасной. Данные на нём будут потеряны.';
  }

  @override
  String get storageRemoveMember => 'Удалить';

  @override
  String storageRemoveMemberBody(Object array, Object device) {
    return 'Помечает $device как неисправный и удаляет его из /dev/$array. Массив продолжает работать без него; если это был рабочий диск, массив будет деградирован.';
  }

  @override
  String get storageDeleteRaid => 'Удалить RAID-массив';

  @override
  String storageDeleteRaidBody(Object array) {
    return 'Останавливает /dev/$array и стирает RAID-подписи его дисков. Данные будут потеряны.';
  }

  @override
  String get storageDestroyPool => 'Уничтожить пул';

  @override
  String storageDestroyPoolBody(Object name) {
    return 'Уничтожает пул $name и всё его содержимое.';
  }

  @override
  String get storageScrub => 'Проверка целостности';

  @override
  String storageScrubBody(Object name) {
    return 'Читает весь пул $name и исправляет ошибки, которые можно исправить. Выполняется в фоне.';
  }

  @override
  String get storageState => 'Состояние';

  @override
  String get storageHealthy => 'Исправен';

  @override
  String get storageDegraded => 'Деградирован';

  @override
  String storageSync(Object action) {
    return 'Синхронизация ($action)';
  }

  @override
  String get storageFaulty => 'Неисправен';

  @override
  String get storageSpare => 'Запасной';

  @override
  String get storageActive => 'Активен';

  @override
  String get storageScan => 'Последняя проверка';

  @override
  String storageErrors(Object count) {
    return 'Ошибок: $count';
  }

  @override
  String get storageNoDisks => 'Нет дисков';

  @override
  String get storageNoArrays => 'Нет массивов';

  @override
  String get storageNoPools => 'Нет пулов';

  @override
  String get storageNoMdadm =>
      'mdadm не установлен: создавать и изменять массивы здесь нельзя.';

  @override
  String get storageNoZfs => 'ZFS (zfsutils) не установлен.';

  @override
  String storageTypeToConfirm(Object word) {
    return 'Введите $word для подтверждения';
  }

  @override
  String get storageConfirmationMismatch => 'Текст подтверждения не совпадает.';

  @override
  String storageInUse(Object device) {
    return '$device используется.';
  }

  @override
  String get storageHealthRead => 'Проверить состояние диска';

  @override
  String get storageHealthWearing => 'Износ';

  @override
  String get storageHealthFailing => 'Неисправен';

  @override
  String get storageHealthAsleep => 'Спит';

  @override
  String get storageHealthUnsupported => 'Нет SMART';

  @override
  String storageTemperature(Object value) {
    return '$value °C';
  }

  @override
  String storagePowerOn(Object hours) {
    return '$hours ч под питанием';
  }

  @override
  String storageBadSectors(Object count) {
    return '$count сбойных секторов';
  }

  @override
  String storageTesting(Object percent) {
    return 'Самотест: осталось $percent%';
  }

  @override
  String get storageGrowPartition => 'Расширить раздел';

  @override
  String storageGrowPartitionBody(Object device) {
    return 'Расширяет $device на свободное место после него. Затем расширьте файловую систему.';
  }

  @override
  String get storageEncrypt => 'Зашифровать (LUKS)';

  @override
  String get storagePassphrase => 'Парольная фраза';

  @override
  String get storagePassphraseAgain => 'Повторите ввод';

  @override
  String get storagePassphraseHint =>
      'Не менее 8 символов. Без неё данные нельзя прочитать: храните её в надёжном месте.';

  @override
  String get storageInvalidPassphrase =>
      'Парольная фраза должна содержать от 8 до 512 символов в одной строке.';

  @override
  String get storagePassphrasesDiffer => 'Парольные фразы не совпадают.';

  @override
  String get storageEncrypted => 'Зашифровано';

  @override
  String get storageLocked => 'Заблокировано';

  @override
  String get storageUnlock => 'Разблокировать';

  @override
  String storageUnlockBody(Object device) {
    return 'Открывает $device с помощью парольной фразы.';
  }

  @override
  String get storageLock => 'Заблокировать';

  @override
  String storageLockBody(Object device) {
    return 'Закрывает $device. Сначала размонтируйте файловую систему.';
  }

  @override
  String get storageReplace => 'Заменить';

  @override
  String storageReplaceBody(Object name, Object old, Object replacement) {
    return 'Заменяет $old в пуле $name на $replacement. Пул скопирует на него данные; содержимое $replacement будет потеряно.';
  }

  @override
  String get storageAttach => 'Зеркало';

  @override
  String storageAttachBody(Object existing, Object replacement) {
    return 'Зеркально копирует $existing на $replacement. Содержимое $replacement будет потеряно.';
  }

  @override
  String get storageAddSpare => 'Добавить резервный диск';

  @override
  String storageAddSpareBody(Object devices, Object name) {
    return 'Добавляет $devices в пул $name как резервные диски. Их содержимое будет потеряно.';
  }

  @override
  String get storageRemoveDevice => 'Удалить';

  @override
  String storageRemoveDeviceBody(Object device, Object name) {
    return 'Удаляет $device из пула $name.';
  }

  @override
  String get storageOnline => 'Вернуть в работу';

  @override
  String storageOnlineBody(Object device, Object name) {
    return 'Возвращает $device в пул $name и расширяет его на весь диск.';
  }

  @override
  String get storageDetails => 'Сведения';

  @override
  String get storageAttributes => 'Атрибуты';

  @override
  String get storageAttrValue => 'Значение';

  @override
  String get storageAttrWorst => 'Худшее';

  @override
  String get storageAttrThresh => 'Порог';

  @override
  String get storageSelfTests => 'Самотесты';

  @override
  String get storageTestShort => 'Короткий';

  @override
  String get storageTestLong => 'Длинный';

  @override
  String get storageTestPassed => 'Пройден';

  @override
  String get storageTestFailed => 'Не пройден';

  @override
  String get storageTestAborted => 'Остановлен';

  @override
  String storageAtHours(Object hours) {
    return 'в $hours ч';
  }

  @override
  String get storageNothingToShow => 'Нет данных для отображения';

  @override
  String get storageLongTest => 'Длительный тест';

  @override
  String storageSmartLongTestBody(Object device) {
    return 'Запускает длительный самотест $device. Читает весь диск; на большом диске это занимает часы.';
  }

  @override
  String get storageMountedInside => 'Сначала размонтируйте файловую систему.';

  @override
  String get storageNotRemovable =>
      'Здесь можно удалить только резервное или кэш-устройство.';

  @override
  String get storageNotGrowable => 'Это устройство нельзя расширить здесь.';

  @override
  String get storageOverlapping => 'Выберите непересекающиеся устройства.';

  @override
  String get storageInvalidDevice =>
      'Устройство недействительно или больше недоступно.';

  @override
  String get storageInvalidMountpoint => 'Недопустимая точка монтирования.';

  @override
  String get storageInvalidName => 'Недопустимое имя.';

  @override
  String get storageInvalidFilesystem => 'Файловая система не поддерживается.';

  @override
  String get storageInvalidLabel => 'Недопустимая метка.';

  @override
  String get storageInvalidLevel => 'Недопустимый уровень RAID или схема пула.';

  @override
  String get storageTooFewDevices =>
      'Выбрано недостаточно допустимых устройств.';

  @override
  String get storageKeyRequired => 'Требуется парольная фраза.';

  @override
  String get storageExpand => 'Расширить';

  @override
  String storageExpandBody(Object device) {
    return 'Расширяет файловую систему на $device до размера всего устройства. Она остаётся подключённой.';
  }

  @override
  String get storageGrowRaid => 'Увеличить';

  @override
  String storageGrowRaidBody(Object array, Object device) {
    return 'Добавляет $device в /dev/$array как ещё один рабочий диск. В RAID 1 появится дополнительное зеркало; в RAID 5 и 6 место увеличится после завершения перестройки, которая может занять несколько часов. Затем расширьте файловую систему. Данные на $device будут потеряны.';
  }

  @override
  String get storageAddToPool => 'Добавить диски';

  @override
  String storageAddToPoolBody(Object devices, Object layout, Object name) {
    return 'Добавляет $devices с раскладкой $layout в пул $name, чтобы увеличить место. Их нельзя будет извлечь, а данные на них будут потеряны.';
  }

  @override
  String get sharingTitle => 'Общие папки';

  @override
  String get sharingSmb => 'SMB';

  @override
  String get sharingNfs => 'NFS';

  @override
  String get sharingService => 'Служба';

  @override
  String get sharingRunning => 'Работает';

  @override
  String get sharingStopped => 'Остановлена';

  @override
  String get sharingNfsServer => 'Сервер NFS';

  @override
  String get sharingNoSamba =>
      'Samba не установлена. Windows, macOS и Linux могут открывать SMB-ресурсы.';

  @override
  String get sharingNoNfs =>
      'Сервер NFS не установлен. Linux и macOS могут подключать экспорты NFS.';

  @override
  String get sharingInstallSamba => 'Установить Samba';

  @override
  String get sharingInstallSambaBody =>
      'Устанавливает Samba с помощью системного менеджера пакетов.';

  @override
  String get sharingInstallNfs => 'Установить сервер NFS';

  @override
  String get sharingInstallNfsBody =>
      'Устанавливает сервер NFS с помощью системного менеджера пакетов.';

  @override
  String get sharingAddShare => 'Добавить общий ресурс';

  @override
  String get sharingAddExport => 'Добавить экспорт';

  @override
  String get sharingEdit => 'Изменить';

  @override
  String get sharingRemove => 'Удалить';

  @override
  String get sharingSave => 'Сохранить';

  @override
  String sharingSaveSmbBody(Object name, Object path) {
    return 'Открывает общий доступ к $path по SMB под именем $name, затем перезапускает Samba.';
  }

  @override
  String sharingSaveNfsBody(Object path) {
    return 'Экспортирует $path по NFS, затем перезагружает список экспортов.';
  }

  @override
  String sharingRemoveSmbBody(Object name) {
    return 'Отключает общий доступ к $name. Папка и файлы останутся на месте.';
  }

  @override
  String sharingRemoveNfsBody(Object path) {
    return 'Отключает экспорт $path. Папка и файлы останутся на месте.';
  }

  @override
  String get sharingElsewhere => 'Настроить вне ServerBox';

  @override
  String get sharingNoShares => 'Нет общих ресурсов SMB';

  @override
  String get sharingNoExports => 'Нет экспортов NFS';

  @override
  String get sharingReadOnly => 'Только чтение';

  @override
  String get sharingReadWrite => 'Чтение и запись';

  @override
  String get sharingGuest => 'Гости';

  @override
  String get sharingGuestLabel =>
      'Разрешить любому пользователю в сети доступ без учётной записи';

  @override
  String get sharingUsersHint =>
      'Разрешённые учётные записи (ничего не выбрано: все учётные записи с паролем SMB):';

  @override
  String get sharingFolder => 'Папка';

  @override
  String get sharingFolderHint =>
      'Папка на сервере, например диск, подключённый в разделе «Хранилище».';

  @override
  String get sharingComment => 'Описание';

  @override
  String get sharingPasswords => 'Пароли SMB';

  @override
  String get sharingPasswordsBody =>
      'Samba хранит отдельные пароли: задайте пароль для каждой подключающейся учётной записи.';

  @override
  String get sharingSetPassword => 'Задать пароль';

  @override
  String get sharingNewPassword => 'Новый пароль SMB';

  @override
  String get sharingNewPasswordAgain => 'Повторите пароль';

  @override
  String get sharingPasswordsDiffer => 'Пароли не совпадают.';

  @override
  String get sharingClientsHint =>
      'Кто может подключить: * для всех, узел, адрес или сеть, например 192.168.1.0/24.';

  @override
  String get sharingClient => 'Клиент';

  @override
  String get sharingAddClient => 'Добавить клиента';

  @override
  String get sharingSquashRoot => 'root становится nobody';

  @override
  String get sharingSquashAll => 'Все становятся nobody';

  @override
  String get sharingSquashNone => 'root остаётся root';

  @override
  String sharingNotAFolder(Object path) {
    return '$path не является папкой на сервере.';
  }

  @override
  String sharingRefused(Object detail) {
    return 'Конфигурация отклонена, восстановлена предыдущая: $detail';
  }

  @override
  String get sharingDuplicate =>
      'Другое общее хранилище уже использует это имя или папку.';

  @override
  String get sharingInvalidName =>
      'Имя может содержать буквы, цифры и _ . - (не более 32 символов).';

  @override
  String get sharingInvalidPath =>
      'Папка должна быть абсолютным путём без кавычек, обратных косых черт и ..';

  @override
  String get sharingInvalidClient =>
      'Клиентом может быть *, узел, адрес или сеть.';

  @override
  String get sharingInvalidPassword => 'Этот пароль нельзя использовать.';

  @override
  String get sharingTimeMachineOption => 'Резервные копии Time Machine (Mac)';

  @override
  String get sharingRecycleOption => 'Хранить удалённые файлы в .recycle';

  @override
  String get sharingTimeMachine => 'Time Machine';

  @override
  String get sharingRecycle => 'Корзина';

  @override
  String get sharingConnectedNow => 'Подключены сейчас';

  @override
  String get sharingNobodyConnected => 'Подключённых нет';

  @override
  String get sharingShowConnections => 'Показать подключения';

  @override
  String get sharingShowConnectionsBody =>
      'Читает сведения о подключениях от имени root.';

  @override
  String get sharingConnectionsLinuxOnly =>
      'Управление общим доступом в настоящее время поддерживает серверы Linux.';

  @override
  String get agentThisDevice => 'Это устройство';

  @override
  String get agentSource => 'Источник';

  @override
  String agentDeleteRemoteTip(String server) {
    return 'Задача будет удалена на сервере $server.';
  }

  @override
  String get agentPlan => 'План';

  @override
  String get agentRemoteGone => 'Этой задачи больше нет на сервере.';

  @override
  String agentRemoteReplyHint(String server) {
    return 'Ответить на задачу на $server';
  }

  @override
  String agentRemoteStatus(String server, String status) {
    String _temp0 = intl.Intl.selectLogic(status, {
      'queued': 'В очереди',
      'running': 'Выполняется',
      'waiting': 'Ожидает вашего ответа',
      'done': 'Завершена',
      'failed': 'Ошибка',
      'cancelled': 'Остановлена',
      'other': '',
    });
    return '$server · $_temp0';
  }

  @override
  String agentRemoteAlways(String rule) {
    return 'Всегда разрешать $rule';
  }

  @override
  String agentRemoteTypeToRun(String name) {
    return 'Введите $name, чтобы запустить';
  }

  @override
  String get agentRemoteRunAnyway => 'Всё равно запустить';

  @override
  String agentRemoteSudoFor(String user) {
    return 'Пароль пользователя $user';
  }

  @override
  String get agentRemoteSudoWrong => 'Неверный пароль';

  @override
  String get agentRemoteSudoRemember => 'Запомнить на 15 минут';

  @override
  String agentNewOn(String place) {
    return 'Новый диалог: $place';
  }

  @override
  String agentRemoteNewHint(String server) {
    return 'Задайте вопрос агенту на $server или поручите ему задачу.';
  }

  @override
  String get agentModeBypassWarn =>
      'Разрешить всё: удаление, перезапуск и изменение конфигурации выполняются без подтверждения.';

  @override
  String get webApps => 'Веб-приложения';

  @override
  String get webAppUnhealthy => 'Неисправно';

  @override
  String get webAppDown => 'Не работает';

  @override
  String get webAppInstalling => 'Установка';

  @override
  String get webAppsEmpty =>
      'Веб-приложений пока нет. Разверните их из App Store панели Monitor.';

  @override
  String get deskAppOpensInPanel => 'Открывается в панели';

  @override
  String get webAppVersion => 'Версия';

  @override
  String get webAppHomepage => 'Сайт';

  @override
  String webAppUpdate(String version) {
    return 'Доступна версия $version. Обновите её в панели Monitor.';
  }

  @override
  String noticeStackDown(String app) {
    return '$app остановлен';
  }

  @override
  String noticeStackDownBody(String services) {
    return 'Не запущены: $services.';
  }

  @override
  String get noticeStackDownBodyEmpty => 'Ни один контейнер не запущен.';

  @override
  String noticeStackUnhealthy(String app) {
    return '$app работает с ошибками';
  }

  @override
  String noticeStackUnhealthyBody(String services) {
    return 'Проверка состояния не пройдена: $services.';
  }

  @override
  String noticeStackBack(String app) {
    return '$app снова работает';
  }

  @override
  String get noticeStackBackBody => 'Все контейнеры запущены.';

  @override
  String noticeStackUpdate(String app) {
    return 'Доступно обновление для $app';
  }

  @override
  String noticeStackUpdateBody(String project, String version, String current) {
    return 'Можно установить $project $version (текущая версия: $current).';
  }

  @override
  String noticeStorageArrayDegraded(String array) {
    return '/dev/$array работает в деградированном режиме';
  }

  @override
  String get noticeStorageArrayDegradedBody =>
      'Один из дисков неисправен или отсутствует; массив работает без резервирования.';

  @override
  String noticeStorageArrayBack(String array) {
    return '/dev/$array снова исправен';
  }

  @override
  String get noticeStorageArrayBackBody => 'Все диски работают.';

  @override
  String noticeStoragePoolUnhealthy(String pool, String health) {
    return 'Состояние пула $pool: $health';
  }

  @override
  String get noticeStoragePoolUnhealthyBody =>
      'Откройте раздел «Хранилище», чтобы узнать, какое устройство затронуто.';

  @override
  String noticeStoragePoolBack(String pool) {
    return 'Пул $pool снова в сети';
  }

  @override
  String get noticeStoragePoolBackBody => 'Все устройства работают.';

  @override
  String noticeStorageDiskFailing(String device) {
    return '$device выходит из строя';
  }

  @override
  String get noticeStorageDiskFailingBody =>
      'Проверка SMART или самотест завершились с ошибкой: скопируйте данные в другое место и замените диск.';

  @override
  String noticeStorageDiskSectors(String device, int count) {
    return 'На $device $count сбойных секторов';
  }

  @override
  String noticeStorageDiskSectorsBody(int was) {
    return 'Раньше было $was. Диск с растущим числом сбойных секторов часто скоро выходит из строя.';
  }

  @override
  String noticeStorageMaintenanceFailed(String task) {
    return 'Обслуживание хранилища не запущено: $task';
  }

  @override
  String get storageTaskScrub => 'Проверять пулы и массивы';

  @override
  String get storageTaskSmartShort => 'Короткий SMART-тест';

  @override
  String get storageTaskSmartLong => 'Длинный SMART-тест';

  @override
  String get storageNeedsSudo =>
      'sudo запросил пароль: запустите Monitor от имени root или разрешите команды выше.';

  @override
  String get monitorTab => 'Monitor';

  @override
  String get monitorOverview => 'Обзор';

  @override
  String get monitorNotices => 'Уведомления';

  @override
  String get monitorAudit => 'Журнал аудита';

  @override
  String get monitorLive => 'Сеансы и устройства';

  @override
  String get monitorNoAgents =>
      'Пока нет серверов, подключённых через Monitor.';

  @override
  String get monitorNotOffered =>
      'Эта версия Monitor этого не поддерживает. Обновите Monitor.';

  @override
  String get monitorAlertsNotOffered =>
      'Эта версия Monitor не сообщает об оповещениях.';

  @override
  String get monitorAlertsNone => 'Ни одно правило не срабатывает.';

  @override
  String monitorFiringFor(String duration) {
    return 'длится $duration';
  }

  @override
  String monitorAgentUpdate(String version) {
    return 'доступна $version';
  }

  @override
  String monitorUnread(int count) {
    return 'Непрочитанных: $count';
  }

  @override
  String monitorAppsUnwell(int count) {
    return 'Приложения с проблемами: $count';
  }

  @override
  String monitorAppsUpdates(int count) {
    return 'Обновления приложений: $count';
  }

  @override
  String get monitorUpdatesOnly => 'Только обновления';

  @override
  String get monitorNoUpdates => 'Обновлений приложений нет.';

  @override
  String get monitorNoticesEmpty => 'Уведомлений нет.';

  @override
  String get monitorMarkAllRead => 'Отметить все как прочитанные';

  @override
  String get monitorAuditExec => 'Команды';

  @override
  String get monitorAuditMachine => 'Управление машиной';

  @override
  String get monitorAuditListen => 'Прослушиваемые порты';

  @override
  String get monitorAuditTicket => 'Билеты подключения';

  @override
  String get monitorAuditPush => 'Каналы уведомлений';

  @override
  String get monitorAuditAdmin => 'Учётная запись';

  @override
  String get monitorAuditDenied => 'Отказано';

  @override
  String get monitorLoadMore => 'Загрузить ещё';

  @override
  String get monitorLiveSessions => 'Сеансы терминала';

  @override
  String get monitorLiveConnections => 'Подключения';

  @override
  String get monitorLiveWatchTokens => 'Токены часов и виджетов';

  @override
  String get monitorLiveDevices => 'Устройства, выполнившие вход';

  @override
  String get monitorLiveDevicesTip =>
      'После удаления устройства его следующий вход учитывается в общем для учётной записи лимите неудачных попыток. Устройство при этом не выходит из системы: устройство, знающее пароль, войдёт снова. Чтобы закрыть доступ устройству, смените пароль.';

  @override
  String get monitorLiveAttached => 'Подключён';

  @override
  String get monitorLiveDetached => 'Отключён';

  @override
  String get monitorLiveEnd => 'Завершить';

  @override
  String get monitorLiveRevoke => 'Отозвать';

  @override
  String get monitorLiveForget => 'Забыть';

  @override
  String monitorLiveEndSessionConfirm(String name) {
    return 'Завершить сеанс терминала «$name»? Всё, что в нём запущено, остановится.';
  }

  @override
  String monitorLiveEndConnectionConfirm(String name) {
    return 'Завершить подключение к $name?';
  }

  @override
  String monitorLiveRevokeConfirm(String name) {
    return 'Отозвать токен $name? Обновления прекратятся, пока его не настроят заново.';
  }

  @override
  String monitorLiveForgetConfirm(String name) {
    return 'Забыть $name?';
  }

  @override
  String monitorLiveExpires(String time) {
    return 'Истекает: $time';
  }

  @override
  String get monitorLiveStream => 'Ретранслируемое подключение';

  @override
  String get monitorLiveAccepted => 'Переадресованное подключение';

  @override
  String get monitorLiveConsole => 'Консоль';

  @override
  String monitorAgentsCount(int count) {
    return 'Monitor: $count';
  }

  @override
  String get monitorStatOnline => 'В сети';

  @override
  String get monitorStatFiring => 'Активные оповещения';

  @override
  String get monitorStatUnread => 'Непрочитанные';

  @override
  String get monitorStatUpdates => 'Обновления';

  @override
  String get monitorAuditEmpty => 'Подходящих записей нет.';

  @override
  String get monitorLiveNoSessions => 'Открытых сеансов терминала нет.';

  @override
  String get monitorLiveNoConnections => 'Нет переадресаций и ретрансляций.';

  @override
  String get monitorLiveNoTokens => 'Нет привязанных часов и виджетов.';

  @override
  String get monitorLiveNoDevices => 'Ни одно устройство не входило.';

  @override
  String get monitorUpdateAgent => 'Обновить Monitor';

  @override
  String get monitorAgentTooOldTip =>
      'Шаги по обновлению — на вкладке Monitor.';

  @override
  String get monitorAgentTooOldBody =>
      'Этот Monitor выпущен до перехода на один пароль, и приложение не может войти. После обновления паролем станет пароль самой старой учётной записи администратора.';

  @override
  String monitorAgentOutdatedBody(String latest, String running) {
    return 'Вышла $latest; у этого Monitor $running.';
  }

  @override
  String get monitorUpdateRunHint =>
      'Выполните на сервере от учётной записи, из-под которой устанавливали Monitor:';

  @override
  String get monitorUpdateSshHint =>
      'Терминал выполнит её. Если Monitor установлен для всей системы и терминал работает через SSH, sudo запросит там пароль.';

  @override
  String get monitorUpdateNoSsh =>
      'Приложение не может открыть терминал на этом сервере: выполните команду там сами.';

  @override
  String get monitorUpdateDocker =>
      'В Docker? Скачайте новый образ и пересоздайте контейнер.';

  @override
  String get monitorUpdateAfter =>
      'После перезапуска обновите вкладку Monitor.';

  @override
  String get monitorUpdateInTerminal => 'Выполнить в терминале';

  @override
  String get monitorHowToUpdate => 'Как обновить';

  @override
  String get monitorUpdateNix =>
      'Установлен модулем NixOS: обновите его через конфигурацию системы и пересоберите.';

  @override
  String get noticeAgentUpdate => 'Доступно обновление Monitor';

  @override
  String get monitorUpdateLegacyUser => 'Имя учётной записи';

  @override
  String get monitorUpdateLegacyHint =>
      'Этот Monitor ещё входит по имени учётной записи и паролю: имени, которое приложение использовало раньше (обычно admin), и сохранённому паролю.';

  @override
  String get monitorUpdateNow => 'Обновить';

  @override
  String get monitorUpdating => 'Обновление…';

  @override
  String get monitorUpdateRestarting =>
      'Monitor перезапускается; подключение вернётся через несколько секунд…';

  @override
  String monitorUpdateDone(String version) {
    return 'Обновлено: Monitor работает на $version.';
  }

  @override
  String get monitorUpdateFailed => 'Обновление не удалось. Вывод — выше.';

  @override
  String get monitorUpdateAgentHint =>
      'Monitor запускает установщик отдельно от себя, поэтому перезапуск не прерывает обновление. Подключение к нему на несколько секунд пропадёт; это окно следит за обновлением и после перезапуска.';

  @override
  String get monitorUpdateSudoPassword => 'Пароль sudo';

  @override
  String get monitorUpdateSudoHint =>
      'Здесь установщику нужен root (служба OpenRC). Пароль используется один раз и не сохраняется.';

  @override
  String get monitorUpdateSudoRefused => 'sudo не принял этот пароль.';

  @override
  String get monitorUpdateNoAnswer =>
      'Monitor не вернулся. Проверьте его на сервере.';

  @override
  String get keyArrowDown => 'Стрелка вниз';

  @override
  String get keyArrowLeft => 'Стрелка влево';

  @override
  String get keyArrowRight => 'Стрелка вправо';

  @override
  String get keyArrowUp => 'Стрелка вверх';

  @override
  String get keyControl => 'Клавиша Control';

  @override
  String get keyEscape => 'Клавиша Escape';

  @override
  String get keyPageDown => 'Страница вниз';

  @override
  String get keyPageUp => 'Страница вверх';

  @override
  String get termTextView => 'Показать как текст';

  @override
  String termTextLetGo(int count) {
    return 'Более ранние строки больше не хранятся: $count';
  }

  @override
  String get systemGroups => 'Группы';

  @override
  String get userGid => 'GID';

  @override
  String get userGroupMembers => 'Участники';

  @override
  String get userPrimaryMembers => 'Основные участники';

  @override
  String get userSystemGroup => 'Системная группа';

  @override
  String get userMembersHint => 'alice,bob';

  @override
  String get userRegularGroup => 'Обычные';

  @override
  String get termMetricsBar => 'Показатели сервера под терминалом';

  @override
  String get termMetricsBarTip =>
      'CPU, память, сеть и диск — как на карточке сервера. На телефоне над виртуальными клавишами.';

  @override
  String get launchFailedTitle => 'ServerBox не удалось запустить';

  @override
  String get launchFailedBody =>
      'Скопируйте ошибку ниже и сообщите о ней в issue на GitHub, приложив файлы журнала.';

  @override
  String launchFailedLogs(String path) {
    return 'Журналы: $path';
  }

  @override
  String get reconnect => 'Переподключиться';

  @override
  String get reconnectEndsShell =>
      'Нет сеанса tmux для повторного подключения, поэтому переподключение завершит эту оболочку и всё, что в ней ещё выполняется, и очистит её вывод на экране.';

  @override
  String get handedness => 'Ведущая рука';

  @override
  String get handednessLeft => 'Левая рука';

  @override
  String get handednessRight => 'Правая рука';

  @override
  String get handednessTip =>
      'Со стороны руки, которой вы держите устройство, вкладки размещаются в столбце рядом со строкой состояния, как системные панели.';

  @override
  String get storeUnreadableTitle => 'Не удалось открыть прежние данные';

  @override
  String get storeUnreadableKeyLost =>
      'Ключа, которым зашифрованы данные ServerBox, больше нет в системном хранилище ключей. Так бывает, когда система сбрасывает хранилище ключей, когда служба связки ключей недоступна или когда данные приложения скопированы с другого устройства, например средством переноса. Без этого ключа данные не расшифровать, поэтому ServerBox запущен без данных.';

  @override
  String get storeUnreadableKeyRejected =>
      'Ключ из системного хранилища ключей не открывает данные ServerBox: они зашифрованы другим ключом или файл повреждён. ServerBox запущен без данных.';

  @override
  String storeUnreadableKept(String path) {
    return 'Старый файл сохранён здесь:\n$path\nВосстановите резервную копию, чтобы вернуть серверы.';
  }

  @override
  String get storeKeyLostAsk =>
      'Ключа, которым зашифрованы данные ServerBox, нет в системном хранилище ключей. Если хранилище ключей или связка ключей просто временно недоступны, например ещё не разблокированы, повторите попытку. Иначе ServerBox может запуститься без данных; старый файл сохраняется.';

  @override
  String get storeKeyLostStartEmpty => 'Запустить без данных';

  @override
  String get storeVaultFailedAsk =>
      'Системное хранилище ключей не смогло расшифровать ключ, которым зашифрованы данные ServerBox. Если сбой был разовым, попробуйте снова, при необходимости после перезагрузки устройства. Если ошибка повторяется каждый раз, данные расшифровать нельзя, и ServerBox может запуститься без данных; старый файл сохраняется. Запуск без данных также удаляет пароль резервной копии, учётные данные WebDAV и GitHub и сохранённые пароли sudo.';

  @override
  String get storeVaultFailedRootHint =>
      'На устройстве с root эту ошибку вызывает модуль, перехватывающий хранилище ключей (например, TrickyStore). Уберите это приложение из списка целей модуля, затем запустите без данных.';

  @override
  String get storeUnreadableVaultFailed =>
      'Системное хранилище ключей не смогло расшифровать ключ, которым зашифрованы данные ServerBox, поэтому ServerBox сбросил свои записи в хранилище ключей и запустился без данных. Пароль резервной копии, учётные данные WebDAV и GitHub и сохранённые пароли sudo нужно ввести заново.';

  @override
  String get hostCertAuthorities => 'Центры сертификации хостов';

  @override
  String get hostCertAuthoritiesTip =>
      'Хосту, сертификат которого подписан одним из них, доверяют без вопросов, как с @cert-authority в OpenSSH; о других хостах, как и раньше, спрашивают при первом подключении. Хосты — шаблоны через запятую с * и ?, ! исключает; порт, отличный от 22, сравнивается как [host]:port.';

  @override
  String get hostCertAuthorityInvalid =>
      'Неподдерживаемый открытый ключ SSH (ssh-ed25519, ssh-rsa или ecdsa-sha2-*)';

  @override
  String get hostCertAuthorityNoHosts =>
      'Укажите хосты, за которые он ручается, например *';

  @override
  String get hostCertAuthorityExists => 'Уже в списке';

  @override
  String get addToHomeScreen => 'Добавить на главный экран';

  @override
  String transfersActive(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count передачи',
      many: '$count передач',
      few: '$count передачи',
      one: '$count передача',
    );
    return '$_temp0';
  }

  @override
  String get syncKeyRotate => 'Заменить ключ синхронизации';

  @override
  String get discoverIntro =>
      'Поиск машин, которые можно добавить как серверы.';

  @override
  String get lan => 'Локальная сеть';

  @override
  String get discoveryScan => 'Сканировать';

  @override
  String get discoveryScanAgain => 'Сканировать снова';

  @override
  String get discoveryScanning => 'Сканирование…';

  @override
  String discoveryFound(int count) {
    return 'Найдено: $count';
  }

  @override
  String discoverySelected(int count) {
    return 'Выбрано: $count';
  }

  @override
  String discoveryAddN(int count) {
    return 'Добавить: $count';
  }

  @override
  String discoveryAddedN(int count) {
    return 'Добавлено: $count';
  }

  @override
  String get discoveryAdded => 'Добавлен';

  @override
  String get discoveryExists => 'Уже есть';

  @override
  String get localServerNoSsh => 'Без SSH';

  @override
  String get introWelcome =>
      'Состояние, терминал, файлы и контейнеры серверов Linux, Unix и Windows — через SSH или Monitor.';

  @override
  String get security => 'Безопасность';

  @override
  String get sshConfig => 'Конфиг SSH';

  @override
  String get tailscaleStopped => 'Tailscale не запущен';

  @override
  String get tailscaleStoppedTip =>
      'Установлен на этом устройстве, но не подключён к tailnet.';

  @override
  String get cloudflareApiToken => 'API-токен';

  @override
  String get cloudflareApiTokenTip =>
      'Нужно право Account · Cloudflare Tunnel · Read.';

  @override
  String get discoveryChooseFile => 'Выбрать файл';

  @override
  String get discoveryOnline => 'В сети';

  @override
  String get discoveryOffline => 'Не в сети';

  @override
  String get discoverySelectAll => 'Выбрать все';

  @override
  String get discoveryFilter => 'Фильтр по имени или адресу';

  @override
  String get discoverySameMachine => 'Одна машина, несколько адресов';

  @override
  String get discoveryPrimaryAddress => 'Основной адрес';

  @override
  String get discoveryAlternateAddress => 'Резервный адрес';

  @override
  String get agentPermsGroup => 'Agent';

  @override
  String get discardUnsaved => 'Отменить несохранённые изменения?';

  @override
  String get syncAuto => 'Автосинхронизация';

  @override
  String get syncOff => 'Выключена';

  @override
  String get syncDone => 'Синхронизировано';

  @override
  String syncLastAt(String time) {
    return 'Последняя синхронизация $time';
  }

  @override
  String get syncNow => 'Синхронизировать сейчас';

  @override
  String syncSwitchBody(String name) {
    return 'Автосинхронизация с $name будет отключена. Уже сохранённые там резервные копии останутся.';
  }

  @override
  String get bakPwdSet => 'Задан';

  @override
  String get bakPwdNotSet => 'Не задан';

  @override
  String get syncChannel => 'Канал';

  @override
  String get syncStateFailed => 'Ошибка синхронизации';

  @override
  String get syncStatePassword => 'Пароль не совпадает';

  @override
  String get syncStateUpdate => 'Требуется обновление';

  @override
  String get syncStateRunning => 'Синхронизация';

  @override
  String syncRefused(String reason) {
    return 'LK Cloud отклонил синхронизацию ($reason)';
  }

  @override
  String get sshAgent => 'ssh-agent';

  @override
  String get sshAgentForward => 'Перенаправлять на сервер';

  @override
  String sshAgentUnset(String name) {
    return 'Не удалось найти сокет ssh-agent по $name';
  }

  @override
  String get sshAgentUnsupported =>
      'Это устройство не может использовать ssh-agent';

  @override
  String sshAgentNotPipe(String path) {
    return 'В Windows ssh-agent доступен через named pipe, а $path им не является';
  }

  @override
  String sshAgentUnreachable(String path, String reason) {
    return 'Не удалось подключиться к ssh-agent по адресу $path: $reason';
  }

  @override
  String get bmcLocator => 'Индикатор поиска';

  @override
  String get bmcBoot => 'Переопределение загрузки';

  @override
  String get bmcBootDisabled => 'Порядок по умолчанию';

  @override
  String get bmcBootOnce => 'Только следующая загрузка';

  @override
  String get bmcBootContinuous => 'Каждая загрузка';

  @override
  String get bmcBootTarget => 'Устройство';

  @override
  String get bmcVirtualMedia => 'Виртуальные носители';

  @override
  String get bmcInsertMedia => 'Вставить';

  @override
  String get bmcEjectMedia => 'Извлечь';

  @override
  String get bmcImageUrl => 'URL образа';

  @override
  String get bmcImageUrlInvalid =>
      'Нужен http(s)-, NFS- или SMB-адрес образа без учётных данных';

  @override
  String get bmcDrives => 'Диски';

  @override
  String get bmcNoStorage => 'Служба не сообщает о хранилище';

  @override
  String bmcClearLogConfirm(String log, String server) {
    return 'Очистить $log на $server?';
  }

  @override
  String get bmcEntriesTruncated => 'Показаны только последние записи';

  @override
  String get bmcDrivesTruncated => 'Показаны только первые диски';

  @override
  String get shareStatus => 'Поделиться статусом';

  @override
  String get hideServerName => 'Скрыть имя сервера';

  @override
  String get hideSystemVersion => 'Скрыть версию системы';

  @override
  String get average => 'среднее';

  @override
  String get monitorMcpAccess => 'Доступ MCP';

  @override
  String get monitorMcpEndpoint => 'Конечная точка';

  @override
  String get monitorMcpGlobalPolicy => 'Глобальные права';

  @override
  String get monitorMcpTokens => 'Токены';

  @override
  String get monitorMcpNewToken => 'Новый токен';

  @override
  String get monitorMcpDays => 'Дней';

  @override
  String get monitorMcpCreated => 'Токен';

  @override
  String get monitorMcpRevoke => 'Отозвать';

  @override
  String monitorMcpRevokeHint(String name) {
    return 'Отозвать $name?';
  }

  @override
  String get monitorMcpLastUsed => 'Последнее использование';

  @override
  String get monitorMcpNeverUsed => 'Не использовался';

  @override
  String get monitorMcpExpires => 'Истекает';

  @override
  String get monitorMcpExpired => 'Истёк';

  @override
  String get monitorMcpNoTokens => 'Нет токенов';

  @override
  String get monitorMcpAllScopes => 'Все права';

  @override
  String get monitorMcpAllowlist => 'Белый список';

  @override
  String get monitorMcpScopeRead => 'Показатели';

  @override
  String get monitorMcpScopeFsRead => 'Чтение файлов';

  @override
  String get monitorMcpScopeFsWrite => 'Запись файлов';

  @override
  String get monitorMcpScopeExec => 'Выполнение команд';

  @override
  String get monitorMcpScopeProcess => 'Процессы';

  @override
  String get monitorMcpScopeService => 'Службы';

  @override
  String get monitorMcpScopeContainer => 'Контейнеры';

  @override
  String get monitorMcpScopeCron => 'Cron';

  @override
  String get monitorMcpScopeVirt => 'Виртуализация';

  @override
  String get monitorMcpScopeStacks => 'Веб-приложения';

  @override
  String get monitorMcpScopePower => 'Питание';

  @override
  String get monitorMcpNameRequired => 'Введите имя.';

  @override
  String get monitorMcpScopesRequired => 'Выберите хотя бы одно право.';

  @override
  String get monitorMcpPasswordRequired => 'Введите пароль.';

  @override
  String get appMcpServer => 'Сервер MCP';

  @override
  String get appMcpClient => 'Инструменты и клиент MCP';

  @override
  String get appMcpAddress => 'IPv4:порт / [IPv6]:порт';

  @override
  String get appMcpRegistry => 'Некорректный реестр токенов MCP.';

  @override
  String get appMcpName => 'Введите имя токена.';

  @override
  String get appMcpBusy => 'Сохраняется другое изменение токенов.';

  @override
  String get appMcpProtect => 'Не удалось защитить файл токенов.';

  @override
  String get appMcpListenBusy => 'Состояние сервера MCP меняется.';

  @override
  String get appMcpInvalidAddress =>
      'Введите IP-адрес и порт, например 0.0.0.0:49762 или [::]:49762.';

  @override
  String get uptimer => 'Uptimer';

  @override
  String get uptimerStatusUp => 'В сети';

  @override
  String get uptimerStatusDown => 'Недоступен';

  @override
  String get uptimerStatusMaintenance => 'Обслуживание';

  @override
  String get uptimerStatusPaused => 'На паузе';

  @override
  String get uptimerStatusUnknown => 'Неизвестно';

  @override
  String get uptimerTest => 'Проверить';

  @override
  String get uptimerPause => 'Пауза';

  @override
  String get uptimerResume => 'Возобновить';

  @override
  String get uptimerLatency => 'Задержка';

  @override
  String get uptimerOutages => 'Сбои';

  @override
  String get uptimerNoOutages => 'Сбоев нет';

  @override
  String get uptimerOngoing => 'Продолжается';

  @override
  String get uptimerUpcoming => 'Запланировано';

  @override
  String get uptimerInterval => 'Интервал';

  @override
  String get uptimerTimeout => 'Тайм-аут';

  @override
  String get uptimerGracePeriod => 'Льготный период';

  @override
  String get uptimerGroup => 'Группа';

  @override
  String get uptimerDisplayUrl => 'Отображаемый URL';

  @override
  String get uptimerTarget => 'Цель';

  @override
  String get uptimerType => 'Тип';

  @override
  String get uptimerPublic => 'Публичная страница статуса';

  @override
  String get uptimerActive => 'Активен';

  @override
  String get uptimerMethod => 'Метод';

  @override
  String get uptimerFollowRedirects => 'Следовать перенаправлениям';

  @override
  String get uptimerExpectedStatus => 'Ожидаемые коды ответа';

  @override
  String get uptimerForbiddenStatus => 'Запрещённые коды ответа';

  @override
  String get uptimerHeaders => 'Заголовки';

  @override
  String get uptimerBody => 'Тело запроса';

  @override
  String get uptimerKeyword => 'Обязательное ключевое слово';

  @override
  String get uptimerForbiddenKeyword => 'Запрещённое ключевое слово';

  @override
  String get uptimerMatchContains => 'Содержит';

  @override
  String get uptimerMatchRegex => 'Регулярное выражение';

  @override
  String get uptimerPushUrl => 'URL для push-запросов';

  @override
  String get uptimerRotatePushUrl => 'Сменить Push URL';

  @override
  String uptimerRotatePushUrlConfirm(String name) {
    return 'Сменить Push URL для $name? Предыдущий адрес перестанет работать немедленно.';
  }

  @override
  String get uptimerPushUrlOnce =>
      'Показывается один раз. Сохраните этот URL перед закрытием.';

  @override
  String get uptimerDowntime => 'Время простоя';

  @override
  String get uptimerLoadMore => 'Загрузить ещё';

  @override
  String uptimerMinIntervalHint(int sec) {
    return 'Мин. $sec с';
  }

  @override
  String get uptimerSchedule => 'Расписание';

  @override
  String get uptimerHttpRequest => 'HTTP-запрос';

  @override
  String get uptimerResponseValidation => 'Проверка ответа';

  @override
  String get sshTooManyKeysWarning =>
      'Выбор слишком большого числа ключей может превысить лимит попыток аутентификации сервера или привести к блокировке IP.';

  @override
  String get webdavRemoveConfirm =>
      'Удалить сохранённый URL и учётные данные WebDAV? Удалённые резервные копии не будут удалены.';

  @override
  String get webdavRemoveActiveConfirm =>
      'Удалить сохранённый URL и учётные данные WebDAV и отключить автосинхронизацию? Удалённые резервные копии не будут удалены.';

  @override
  String get sshProxy => 'Прокси';

  @override
  String get sshProxies => 'Прокси';

  @override
  String get sshRouteDirect => 'Напрямую';

  @override
  String get sshRouteCommand => 'Команда';

  @override
  String get sshRouteTailcat => 'Tailcat';

  @override
  String get tailcatAddress => 'Адрес Tailcat';

  @override
  String get tailcatDerpMapUrl => 'Пользовательский URL карты DERP';

  @override
  String get tailcatAddressInvalid =>
      'Недопустимый адрес Tailcat (ожидается tc...)';

  @override
  String get tailcatDerpMapUrlInvalid =>
      'Недопустимый URL карты DERP (используйте https://; http:// разрешён только для loopback и приватных IP-адресов, без встроенных учётных данных)';

  @override
  String get tailcatScanQr => 'Сканировать QR Tailcat';

  @override
  String get shareOmittedMissingProxy =>
      'SSH-прокси, поскольку его нет в хранилище прокси этого устройства.';

  @override
  String get shareOmittedTailscale => 'Привязка к сети Tailscale.';

  @override
  String get shareOmittedCloudflareToken =>
      'Сервисный токен Cloudflare, потому что он ещё не синхронизирован с этим устройством.';

  @override
  String get settingsCredentials => 'Учётные данные';

  @override
  String get tray => 'Трей';

  @override
  String get mosh => 'Mosh';

  @override
  String get moshTip =>
      'UDP-терминал с локальным предсказанием ввода и роумингом. Требуются mosh-server и прямой доступ по UDP.';

  @override
  String get moshPrediction => 'Предсказание';

  @override
  String get moshPredictionAdaptive => 'Адаптивное';

  @override
  String get moshPredictionAlways => 'Всегда';

  @override
  String get moshPredictionNever => 'Никогда';

  @override
  String get moshUdpPort => 'Порт UDP';

  @override
  String get moshServerPath => 'Путь к mosh-server';

  @override
  String get moshUnavailableViaProxy =>
      'Недоступно при использовании промежуточного сервера, прокси, Tailscale, Tailcat или ProxyCommand.';

  @override
  String moshLastContactFmt(int sec) {
    return 'Mosh · Последний отклик $sec с назад';
  }

  @override
  String get moshUseSsh => 'Использовать SSH';

  @override
  String get moshServerNotFound => 'mosh-server не найден на сервере.';

  @override
  String get moshUdpTimeout =>
      'Истекло время ожидания UDP-рукопожатия. Убедитесь, что открыты UDP-порты 60000–61000.';

  @override
  String get appleWatchApp => 'Приложение для часов';

  @override
  String get settingsGroupPreferences => 'Параметры';

  @override
  String get settingsGroupDataAbout => 'Данные и о приложении';

  @override
  String get syncReset => 'Сбросить синхронизацию';

  @override
  String get syncResetLocal => 'Сбросить локальное состояние';

  @override
  String syncResetLocalTip(String remote) {
    return 'Очистить локальное состояние синхронизации и заново загрузить данные из $remote. Облачные данные сохранятся.';
  }

  @override
  String get syncResetRemote => 'Сбросить облачные данные';

  @override
  String syncResetRemoteTip(String remote) {
    return 'Удалить синхронизированные данные и ключ на $remote, затем выгрузить с этого устройства.';
  }

  @override
  String syncResetRemoteConfirm(String remote) {
    return 'Удалить синхронизированные данные и ключ синхронизации на $remote, затем повторно выгрузить с этого устройства? Другим устройствам потребуется текущий пароль резервной копии, чтобы снова синхронизироваться.';
  }

  @override
  String get aboutOtherApps => 'Другие приложения';

  @override
  String get aboutMosaicItDesc =>
      'Офлайн-скрытие конфиденциальных данных на устройстве';

  @override
  String get aboutLlmBoxDesc => 'Кроссплатформенный мультимодельный AI-клиент';

  @override
  String get aboutMFuseDesc => 'Лёгкая утилита для медиа и файлов';

  @override
  String get aboutAcknowledgements => 'Благодарности';

  @override
  String get aboutContributors => 'Участники разработки';

  @override
  String get aboutParticipants => 'Участники';

  @override
  String get aboutMapData => 'Данные карты';

  @override
  String get tagManage => 'Управление тегами';

  @override
  String get tagHidden => 'Скрыто';

  @override
  String get tagDuplicate => 'Тег уже существует';

  @override
  String get tagHideInstead => 'Скрыть вместо удаления';

  @override
  String tagDeleteInUseTip(String tag, int count) {
    return 'Удаляет #$tag у $count элементов, не удаляя сами элементы.';
  }

  @override
  String tagDeleteUnusedTip(String tag) {
    return 'Ни один элемент сейчас не использует #$tag. Выключите переключатель вместо удаления, если хотите оставить его на будущее.';
  }

  @override
  String tagHiddenToast(String tag) {
    return 'Тег #$tag скрыт';
  }

  @override
  String tagEnabledToast(String tag) {
    return 'Тег #$tag включён';
  }

  @override
  String get tagBuiltIn => 'Встроенный';

  @override
  String tagEmptyState(String tag) {
    return 'Нет элементов с тегом #$tag';
  }

  @override
  String tagDeleteHiddenTip(String tag) {
    return 'Ни один элемент сейчас не использует #$tag.';
  }

  @override
  String get tagAllHidden => 'Все теги скрыты';

  @override
  String get tailscaleAccount => 'Аккаунт Tailscale';

  @override
  String get tailscaleAccounts => 'Tailscale';

  @override
  String get tailscaleAuthMode => 'Аутентификация';

  @override
  String get tailscaleAuthInteractive => 'Интерактивный вход';

  @override
  String get tailscaleAuthKey => 'Ключ авторизации';

  @override
  String get tailscaleControlUrl => 'URL сервера управления';

  @override
  String get tailscaleHostname => 'Имя хоста узла';

  @override
  String get tailscaleEphemeral => 'Временный узел';

  @override
  String get tailscaleSignIn => 'Войти';

  @override
  String get tailscaleConnect => 'Подключить';

  @override
  String get tailscaleDisconnect => 'Отключить';

  @override
  String get tailscaleLogout => 'Выйти';

  @override
  String get tailscaleLogoutConfirm =>
      'Выйти с этого устройства из tailnet и очистить локальное состояние узла Tailscale?';

  @override
  String get tailscaleStateConnected => 'Подключено';

  @override
  String get tailscaleStateConnecting => 'Подключение';

  @override
  String get tailscaleStateNeedsLogin => 'Требуется вход';

  @override
  String get tailscaleStateNeedsApproval => 'Требуется одобрение';

  @override
  String get tailscaleStateDisconnected => 'Отключено';

  @override
  String get tailscaleUnavailable =>
      'Userspace Tailscale недоступен в этой сборке.';

  @override
  String get tailscalePeers => 'Узлы';

  @override
  String get tailscaleNoPeers => 'В этом tailnet нет узлов.';

  @override
  String tailscalePeersOnline(int online, int total) {
    return '$online/$total в сети';
  }

  @override
  String tailscaleViewAllPeers(int count) {
    return 'Показать все ($count)';
  }

  @override
  String tailscaleShowMobileDevices(int count) {
    return 'Показать мобильные ($count)';
  }

  @override
  String get tailscaleBatchImport => 'Пакетный импорт';

  @override
  String termLiveSessions(int count) {
    return '$count актив.';
  }

  @override
  String get termNewShellHere => 'Новый терминал здесь';

  @override
  String get hideHostAndIp => 'Скрыть хост и IP';

  @override
  String get sharePlainText => 'Текст';

  @override
  String get filePreviewHex => 'Hex';

  @override
  String get filePreviewText => 'Текст';

  @override
  String get filePreviewTree => 'Дерево';

  @override
  String get filePreviewFormatted => 'Форматированный';

  @override
  String get filePreviewOpenExternal => 'Открыть системным приложением';

  @override
  String get filePreviewHead => 'Начало';

  @override
  String get filePreviewTail => 'Конец';

  @override
  String get filePreviewJumpOffset => 'Перейти к смещению';

  @override
  String filePreviewTruncated(int count) {
    return 'Показаны первые $count элементов';
  }

  @override
  String filePreviewDownloading(String name) {
    return 'Загрузка $name';
  }

  @override
  String get filePreviewNotFound => 'Совпадений не найдено';

  @override
  String get remoteDesktopShortcuts => 'Горячие клавиши';

  @override
  String get remoteDesktopHideToolbar => 'Скрыть панель';

  @override
  String get remoteDesktopDirect => 'Напрямую';

  @override
  String get remoteDesktopViaServer => 'Через сервер';

  @override
  String get remoteDesktopRightClick => 'Правый клик';

  @override
  String get remoteDesktopMiddleClick => 'Средний клик';

  @override
  String get remoteDesktopHideKeyboard => 'Скрыть клавиатуру';

  @override
  String get settingsNetwork => 'Сеть';

  @override
  String get settingsGroupConnections => 'Подключения';

  @override
  String get smartNoPerm => 'Требуется разрешение';

  @override
  String get smartStopSudo => 'Отключить sudo без пароля';

  @override
  String get smartConfigure => 'Настроить';

  @override
  String get smartPermSheetTitle => 'Настройка доступа к S.M.A.R.T.';

  @override
  String get smartPermSheetSub =>
      'smartctl нужен доступ на чтение к блочным устройствам. Выберите способ выдать доступ, не вызывая писем-предупреждений sudo:';

  @override
  String get smartPermTabDisk => 'группа disk';

  @override
  String get smartPermTabSudo => 'NOPASSWD';

  @override
  String get smartPermDiskNote =>
      'Добавляет учётную запись в группу disk и переподключает SSH, чтобы новая группа сразу вступила в силу.';

  @override
  String get smartPermMonitorDiskNote =>
      'Добавьте учётную запись службы Monitor в группу disk (только SATA/SCSI) и перезапустите службу Monitor, чтобы новая группа вступила в силу.';

  @override
  String get smartPermSudoNote =>
      'Записывает отдельный файл sudoers (/etc/sudoers.d/zz-serverbox-smartctl, 0440) и включает sudo без пароля для smartctl.';

  @override
  String get smartPermMonitorSudoNote =>
      'После записи sudoers задайте SBM_SMARTCTL_SUDO=1 для службы Monitor и перезапустите её.';

  @override
  String get smartPermApply => 'Настроить сейчас';

  @override
  String get smartPermApplying => 'Настройка…';

  @override
  String get smartPermApplied => 'Доступ к S.M.A.R.T. настроен';

  @override
  String get smartPermFailed => 'Не удалось настроить';

  @override
  String get smartPermEnableRecheck => 'Включить и проверить снова';

  @override
  String get smartPermRecheck => 'Проверить снова';

  @override
  String get smartOpenTerminal => 'Открыть SSH-терминал';

  @override
  String permGrantGroupTitle(String group) {
    return 'Выдать доступ группы $group';
  }

  @override
  String permGrantGroupSub(String group) {
    return 'Добавьте эту учётную запись в группу $group и переподключите SSH, чтобы доступ работал без запроса sudo каждый раз.';
  }

  @override
  String permGrantGroupNote(String group) {
    return 'Добавляет учётную запись в группу $group и переподключает SSH, чтобы новая группа сразу вступила в силу.';
  }

  @override
  String permGrantGroupApplied(String group) {
    return 'Добавлено в группу $group';
  }

  @override
  String get routeDialMode => 'Режим подключения';

  @override
  String get routeDialModeGlobal => 'По глобальной настройке';

  @override
  String get routeDialModeSequential => 'Последовательно';

  @override
  String get routeDialModeRace => 'Гонка';

  @override
  String get routeEditorSimple => 'Простой';

  @override
  String get routeEditorAdvanced => 'Расширенный';

  @override
  String get routeAddRoute => 'Добавить маршрут';

  @override
  String get routeHop => 'Переход';

  @override
  String get routeHopThroughServer => 'Через сервер';

  @override
  String get routeHopThisDeviceTailscale => 'Tailscale этого устройства';

  @override
  String get routePromoteToShared => 'Сделать общим';

  @override
  String get routeSharedBadge => 'Общий';

  @override
  String get routePrivateBadge => 'Личный';

  @override
  String get routeUseSharedCredential => 'Использовать общие учётные данные';

  @override
  String get routeUseSharedNode => 'Использовать общий узел';

  @override
  String get routePickServerNode => 'Выберите узел сервера';

  @override
  String get sharedCredentials => 'Общие учётные данные';

  @override
  String get sharedNodes => 'Общие узлы';

  @override
  String routeAffectedServers(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Затрагивает серверов: $count',
      one: 'Затрагивает 1 сервер',
      zero: 'Не используется серверами',
    );
    return '$_temp0';
  }

  @override
  String routeAffectedNodes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Используется узлами: $count',
      one: 'Используется 1 узлом',
    );
    return '$_temp0';
  }

  @override
  String routeDeleteServerAffected(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Других серверов через этот сервер: $count. Затронутые маршруты будут удалены.',
      one: '1 другой сервер подключается через этот сервер. Затронутые маршруты будут удалены.',
    );
    return '$_temp0';
  }

  @override
  String routeDeleteServerLeftEmpty(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Останутся без активных маршрутов ($count):',
      one: '1 сервер останется без активных маршрутов:',
    );
    return '$_temp0';
  }

  @override
  String get routeDeleteSharedInUseTitle =>
      'Нельзя удалить: объект используется';

  @override
  String routeDeleteSharedInUseBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Всё ещё используется серверами ($count). Сначала уберите ссылки.',
      one: 'Всё ещё используется 1 сервером. Сначала уберите ссылку.',
    );
    return '$_temp0';
  }

  @override
  String routeDeleteSharedNodesInUse(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Всё ещё используется узлами ($count). Сначала уберите ссылки.',
      one: 'Всё ещё используется 1 узлом. Сначала уберите ссылку.',
    );
    return '$_temp0';
  }

  @override
  String routeDeleteKeyInUse(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Используется учётными записями ($count). Удаление уберёт этот ключ из них.',
      one: 'Используется 1 учётной записью. Удаление уберёт этот ключ из неё.',
    );
    return '$_temp0';
  }

  @override
  String get routeErrEmpty => 'Добавьте хотя бы один маршрут.';

  @override
  String get routeErrNoEnabled => 'Включите хотя бы один маршрут.';

  @override
  String get routeErrNonDestination =>
      'Назначением маршрута может быть только SSH, Monitor или локальный узел.';

  @override
  String get routeErrLocalNotSole =>
      'Локальный узел нельзя включать одновременно с другими маршрутами.';

  @override
  String get routeErrLocalAsVia =>
      'Локальный узел нельзя использовать как переход.';

  @override
  String get routeErrDeviceLocalHasVia =>
      'Tailscale, Tailcat и ProxyCommand не могут использовать переход.';

  @override
  String get routeErrTailcatOnlySsh => 'Tailcat поддерживает только SSH.';

  @override
  String get routeErrCommandOnlySsh => 'ProxyCommand поддерживает только SSH.';

  @override
  String get routeErrViaCycle => 'Цепочка переходов содержит цикл.';

  @override
  String get routeErrMissingNode => 'Упомянутый узел больше не существует.';

  @override
  String get routeErrMissingCredential =>
      'Упомянутые учётные данные больше не существуют.';

  @override
  String get routeErrMissingTailscale =>
      'Упомянутый аккаунт Tailscale больше не существует.';

  @override
  String get routeErrPendingRef => 'Упомянутый объект ещё синхронизируется.';

  @override
  String get routeErrCredKindMismatch =>
      'Тип учётных данных не соответствует узлу.';

  @override
  String get routeErrInvalidOwnership =>
      'Общие объекты не могут ссылаться на личные объекты.';

  @override
  String get routeWarnTitle => 'Проверьте маршруты перед сохранением';

  @override
  String get routeWarnSaveAnyway => 'Всё равно сохранить';

  @override
  String routeWarnExcessiveDepth(int depth) {
    return 'Глубина цепочки переходов ($depth) превышает 8.';
  }

  @override
  String routeWarnTailnetNoHop(String host) {
    return '$host похож на адрес Tailscale, но без аккаунта Tailscale и без перехода.';
  }

  @override
  String routeWarnTailscaleNotInPeers(String host, String account) {
    return '$host нет среди узлов $account. Если другой сервер достигает его через свой Tailscale, подключитесь через этот сервер.';
  }

  @override
  String get routeCanvasTitle => 'Топология';

  @override
  String get routeCanvasFitView => 'По размеру';

  @override
  String get routeCanvasAddRouteVia => 'Добавить маршрут через этот узел';

  @override
  String get routeCanvasChangeHop => 'Изменить узел';

  @override
  String get routeCanvasDeviceAnchored => 'Только с этого устройства';

  @override
  String get routeBatchApply => 'Применить к серверам';

  @override
  String get routeBatchApplyReplace => 'Заменить маршруты';

  @override
  String get routeBatchApplyAppend => 'Добавить маршруты';

  @override
  String get routeBatchKeepEndpoints =>
      'Сохранять адрес и учётные данные каждого сервера';

  @override
  String routeBatchAppliedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Маршруты применены к $count серверам',
      one: 'Маршруты применены к $count серверу',
    );
    return '$_temp0';
  }

  @override
  String routeBatchSkippedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Пропущено серверов: $count',
      one: 'Пропущен $count сервер',
    );
    return '$_temp0';
  }

  @override
  String get resolved => 'Решено';

  @override
  String get termTitleFormat => 'Формат заголовка терминала';

  @override
  String get termTitleFormatVars => 'Переменные';

  @override
  String get termTitleFormatPresets => 'Шаблоны';

  @override
  String get termTitleVarDir => 'Краткий путь';

  @override
  String get termTitleVarFullDir => 'Полный путь';

  @override
  String get termTitleVarBin => 'Программа';

  @override
  String get termTitleVarOsc => 'Заголовок OSC';

  @override
  String get termTitleVarServer => 'Сервер';

  @override
  String get termTitleVarProto => 'Протокол';

  @override
  String get termTitleModeBlocks => 'Блоки';

  @override
  String get termTitleModeTemplate => 'Шаблон';

  @override
  String get termTitleOrder => 'Порядок';

  @override
  String get termTitleSeparator => 'Разделитель';

  @override
  String get termTitleSepSpace => 'Пробел';

  @override
  String get termTitleEmptyTrack => 'Нажмите на поля ниже, чтобы добавить';

  @override
  String get sshRouteCloudflare => 'Cloudflare';

  @override
  String get cloudflareHostname => 'Переопределить имя хоста';

  @override
  String get cloudflareAuthBrowser => 'Вход через браузер';

  @override
  String get cloudflareAuthServiceToken => 'Сервисный токен';

  @override
  String get cloudflareServiceTokenId => 'Client ID';

  @override
  String get cloudflareServiceTokenSecret => 'Client Secret';

  @override
  String get cloudflareServiceTokenIncomplete =>
      'Требуются и Client ID, и Client Secret';

  @override
  String get cloudflareSignInTitle => 'Cloudflare Access';

  @override
  String get cloudflareOpenBrowser => 'Открыть браузер';

  @override
  String get cloudflareBrowserNotOpened => 'Не удалось открыть браузер';

  @override
  String get cloudflareWaitingLogin => 'Ожидание входа...';

  @override
  String get cloudflareSignedIn => 'Вход выполнен';

  @override
  String get cloudflareNotSignedIn => 'Вход не выполнен';

  @override
  String get cloudflareSignInRequired => 'Требуется вход в Cloudflare Access';

  @override
  String get cloudflareAccessDenied => 'Cloudflare Access отклонил запрос';

  @override
  String get cloudflareSignOut => 'Выйти';

  @override
  String get cloudflareNoPolicy =>
      'На этом хосте нет политики Cloudflare Access';

  @override
  String get cloudflareLoginTimeout =>
      'Время входа в Cloudflare Access истекло';

  @override
  String get cloudflareMetadataInvalid =>
      'Не удалось проверить приложение Cloudflare Access';

  @override
  String get cloudflareInvalidHost =>
      'Недопустимое имя хоста Cloudflare Tunnel';

  @override
  String get cloudflareInvalidCredential =>
      'Недопустимый сервисный токен Cloudflare';

  @override
  String get cloudflareTunnelFailed =>
      'Не удалось подключиться к Cloudflare Tunnel';

  @override
  String get routeErrCloudflareOnlySsh =>
      'Cloudflare Access поддерживает только SSH.';

  @override
  String get localShell => 'Локальная оболочка';

  @override
  String get localShellNotFound => 'Исполняемый файл оболочки не найден';

  @override
  String get hostHintTailscaleTitle => 'Адрес Tailscale';

  @override
  String get hostHintTailscaleTip =>
      'Для прямого подключения нужен системный VPN; переключитесь в Расширенный режим, чтобы использовать узел Tailscale.';

  @override
  String get hostHintCloudflareTip =>
      'Переключитесь в Расширенный режим для подключения через Cloudflare Access.';

  @override
  String get hostHintTailcatTip =>
      'Переключитесь в Расширенный режим, чтобы добавить этот адрес как узел Tailcat.';

  @override
  String hostHintUseHop(String hop) {
    return 'Использовать $hop';
  }

  @override
  String get hostHintSwitchAdvanced => 'В Расширенный';

  @override
  String get hostHintProbeCloudflare => 'Проверить';

  @override
  String get viewConnectionTrace => 'Показать трассировку';

  @override
  String get traceTopology => 'Маршрут';

  @override
  String get traceTimeline => 'Время этапов';

  @override
  String get traceThisDevice => 'Устройство';

  @override
  String get traceNotReached => 'Не достигнут';

  @override
  String get traceCancelled => 'Отменено';

  @override
  String get traceEmpty => 'Нет трассировки в памяти';

  @override
  String get traceStageTransport => 'транспорт';

  @override
  String get traceStageVerify => 'проверка';

  @override
  String get traceStageAuth => 'авторизация';

  @override
  String get traceStageConfig => 'конфиг';

  @override
  String get traceModeRace => 'Параллельно';

  @override
  String get traceModeSequential => 'Последовательно';

  @override
  String traceHops(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count перехода',
      many: '$count переходов',
      few: '$count перехода',
      one: '$count переход',
    );
    return '$_temp0';
  }

  @override
  String get traceOutcomeOk => 'ОК';

  @override
  String get traceOutcomeSkip => 'Проп.';

  @override
  String get traceNetWifi => 'Wi-Fi';

  @override
  String get traceNetCellular => 'Сотовая';

  @override
  String get traceNetEthernet => 'Ethernet';

  @override
  String get traceNetVpn => 'VPN';

  @override
  String get traceNetBluetooth => 'Bluetooth';

  @override
  String get traceNetSatellite => 'Спутник';

  @override
  String get traceNetOther => 'Другая';

  @override
  String get traceNetNone => 'Нет сети';

  @override
  String get traceNetUnknown => 'Неизвестно';

  @override
  String get traceFailUnreachable => 'Недоступно';

  @override
  String get traceFailVerifyMismatch => 'Ключ не совпал';

  @override
  String get traceFailFirstContact => 'Не проверен';

  @override
  String get traceFailAuth => 'Ошибка входа';

  @override
  String get traceFailProxyDenial => 'Отказ прокси';

  @override
  String get traceFailUserDecision => 'Отменено';

  @override
  String get traceFailConfig => 'Ошибка конф.';

  @override
  String get traceNodeLocal => 'Локальный';
}
