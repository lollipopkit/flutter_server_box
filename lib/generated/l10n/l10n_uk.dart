// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'l10n.dart';

// ignore_for_file: type=lint

/// The translations for Ukrainian (`uk`).
class AppLocalizationsUk extends AppLocalizations {
  AppLocalizationsUk([String locale = 'uk']) : super(locale);

  @override
  String get crashCollect => 'Діагностичні дані';

  @override
  String get crashCollectIntro =>
      'ServerBox записує дані про роботу, щоб допомогти знайти й усунути проблеми.';

  @override
  String get crashCollectNone => 'Нічого';

  @override
  String get crashCollectNoneTip =>
      'Звіт зберігається лише на цьому пристрої. Після збою його можна надіслати вручну.';

  @override
  String get crashCollectBasic => 'Основні дані';

  @override
  String get crashCollectBasicTip =>
      'Містить лише інформацію про збої, без журналів і даних про продуктивність. **Це допомагає покращувати застосунок і виправляти помилки.**';

  @override
  String get crashCollectFooter =>
      'За будь-якого рівня збору відомі назви серверів, адреси й імена користувачів під час запису замінюються заповнювачами. Рівень збору можна змінити пізніше в налаштуваннях.';

  @override
  String get privacy => 'Конфіденційність';

  @override
  String get privacyPolicy => 'Політика конфіденційності';

  @override
  String get crashLastRunFailed =>
      'ServerBox несподівано завершив роботу під час останнього запуску.';

  @override
  String get crashReportTitle => 'Звіт про збій';

  @override
  String get crashReportHint =>
      'Це журнал попереднього запуску. Відомі імена та адреси серверів замінено заповнювачами, але інші дані можуть залишитися. Уважно прочитайте звіт перед надсиланням.';

  @override
  String get crashReportSubmit => 'Копіювати та повідомити';

  @override
  String get preReleaseUpdates => 'Отримувати оновлення попередніх версій';

  @override
  String get addSystemPrivateKeyTip =>
      'Наразі приватних ключів нема, хочете додати той, що йде з системою (~/.ssh/id_rsa)?';

  @override
  String get added2List => 'Додано до списку завдань';

  @override
  String get askAi => 'Запитати ШІ';

  @override
  String get askAiInsertTerminal => 'Вставити в термінал';

  @override
  String get remoteDesktop => 'Віддалений робочий стіл';

  @override
  String get askAiRiskReadOnly => 'Лише читання';

  @override
  String get askAiRiskCaution => 'Змінює систему';

  @override
  String get askAiRiskUnvetted => 'Неперевірений хост';

  @override
  String get askAiRiskDestructive => 'Високий ризик';

  @override
  String get askAiHistory => 'Історія розмов';

  @override
  String get askAiNewConversation => 'Нова розмова';

  @override
  String get askAiUntitledConversation => 'Без назви';

  @override
  String get askAiRenameConversation => 'Перейменувати розмову';

  @override
  String get askAiDeleteConversationTitle => 'Видалити цю розмову?';

  @override
  String get askAiDeleteConversationTip =>
      'Видаляє її з цього пристрою. Скасувати не можна.';

  @override
  String get agentNoConversations => 'Немає збережених діалогів';

  @override
  String get agentClearTerminalHistoryTitle =>
      'Очистити діалоги цього термінала?';

  @override
  String get agentClearTerminalHistoryTip =>
      'Діалоги в терміналі цього сервера буде видалено з цього пристрою. Цю дію не можна скасувати.';

  @override
  String get agentClearAllHistoryTitle =>
      'Очистити всі діалоги на цьому пристрої?';

  @override
  String get agentClearAllHistoryTip =>
      'Усі діалоги Agent на цьому пристрої, зокрема діалоги в терміналі кожного сервера, буде видалено. Цю дію не можна скасувати.';

  @override
  String get agentTransfer => 'Імпорт або експорт';

  @override
  String get agentExportMarkdown => 'Експортувати у Markdown';

  @override
  String get agentExportJson => 'Експортувати у JSON';

  @override
  String get agentExportListMarkdown => 'Експортувати список у Markdown';

  @override
  String get agentExportListJson => 'Експортувати список у JSON';

  @override
  String get agentExportAll => 'Експортувати всі діалоги';

  @override
  String get agentImport => 'Імпортувати діалоги';

  @override
  String get agentImportInvalid => 'Цей файл не є експортом діалогів Agent.';

  @override
  String get agentImportNone => 'Немає нових діалогів для імпорту.';

  @override
  String agentImportResult(int imported, int skipped) {
    return 'Імпортовано: $imported. Пропущено вже наявних: $skipped.';
  }

  @override
  String get agentSshTerminal => 'Термінал';

  @override
  String get agentCommandMayStillRun =>
      'Зупинена команда, можливо, досі виконується на сервері.';

  @override
  String get agentToolShell => 'Shell';

  @override
  String get agentToolReadFile => 'Читання файлу';

  @override
  String get agentToolWriteFile => 'Запис файлу';

  @override
  String get floatOverTabs => 'Поверх інших вкладок';

  @override
  String get agentToolSshConnect => 'Підключення по SSH';

  @override
  String get agentToolSshDisconnect => 'Відключити SSH';

  @override
  String get agentSshConnectTitle => 'Підключення до нового хоста';

  @override
  String get agentAuthMethod => 'Автентифікація';

  @override
  String get agentSshConnectTip =>
      'Agent запитує SSH-підключення. Введіть тут пароль.';

  @override
  String get agentAdHocSessions => 'Тимчасові підключення';

  @override
  String get agentSaveServerTitle => 'Зберегти як сервер';

  @override
  String get agentSaveServerTip =>
      'Відомості про цей хост і введений пароль буде збережено на цьому пристрої.';

  @override
  String get agentMonitorOptional => 'Monitor (необов\'язково)';

  @override
  String get authFailTip => 'Не вдалося автентифікуватися. Перевірте дані';

  @override
  String get autoConnect => 'Авто підключення';

  @override
  String get autoRun => 'Авто запуск';

  @override
  String get autoUpdateHomeWidget =>
      'Автоматичне оновлення віджетів на головному екрані';

  @override
  String get availableTabs => 'Доступні вкладки';

  @override
  String get backupEncrypted => 'Резервна копія зашифрована';

  @override
  String get backupPassword => 'Пароль резервного копіювання';

  @override
  String get backupPasswordRemoveSynced =>
      'Пароль резервної копії буде видалено з усіх пристроїв, що використовують ту саму в\'язку ключів iCloud. Синхронізацію на них буде призупинено, доки не буде встановлено новий пароль.';

  @override
  String get backupPasswordRemoved => 'Пароль резервного копіювання видалено';

  @override
  String get backupPasswordSet => 'Пароль резервного копіювання встановлено';

  @override
  String get backupPasswordTip =>
      'Використовується для шифрування резервних копій і синхронізованих даних. На всіх пристроях має бути однаковий пароль: після його зміни на одному пристрої введіть новий пароль на інших.';

  @override
  String get backupPasswordRequired =>
      'Для резервних копій потрібен пароль резервного копіювання';

  @override
  String get backupPasswordWrong => 'Неправильний пароль резервного копіювання';

  @override
  String get connectAll => 'Підключити всі';

  @override
  String get disconnectAll => 'Відключити всі';

  @override
  String get distIcon => 'Позначки дистрибутивів';

  @override
  String get distIconIntroLegal =>
      'Знак свідчить лише про те, що цей пристрій прочитав із віддаленої системи; ці відомості можуть бути хибними або застарілими і не позначають ані похідну збірку, ані перезбирання, ані якусь конкретну версію. Якщо визначити не вдалося, малюється звичайна піктограма.\n\nКожен знак є торговельною маркою свого власника і використовується тут лише для позначення системи, яку він ідентифікує.';

  @override
  String get distIconTip =>
      'Показувати біля кожного сервера невелику позначку системи, яка на ньому ймовірно працює';

  @override
  String get distNameMap => 'Зіставлення імен';

  @override
  String get distNameMapTip =>
      'Налаштовуйте лише тоді, коли назва файла значка дистрибутива на хості відрізняється від назви, яку використовує застосунок. Укажіть назву в застосунку як ключ, а справжню назву файла як значення. Якщо значки не пропущені, залиште поле порожнім.';

  @override
  String get logoUrl => 'Адреса логотипа';

  @override
  String get logoUrlTip =>
      'Велике зображення вгорі сторінки сервера, у власних кольорах.';

  @override
  String get globe => 'Глобус';

  @override
  String get locationTip =>
      'Де цей сервер показано на глобусі. Спочатку широта, потім довгота, у градусах — наприклад 39.9042, 116.4074.';

  @override
  String get markUrl => 'Адреса позначки';

  @override
  String get markUrlTip =>
      'Маленька позначка поряд з іменем сервера у списках. Порожньо — не показувати.\n\nЦе не те саме зображення, що логотип';

  @override
  String get navTabMenuTip =>
      'Натисніть і утримуйте вкладку або клацніть її правою кнопкою миші, щоб одночасно підключити чи відключити всі сервери на цій вкладці.';

  @override
  String nTags(int count) {
    return 'Тегів: $count';
  }

  @override
  String get remoteBackupPasswordRequired =>
      'Для віддалених резервних копій потрібен непорожній пароль резервного копіювання';

  @override
  String get monitorHttpsRequired =>
      'Віддаленому Monitor потрібен HTTPS, якщо для нього не дозволено HTTP.';

  @override
  String get monitorAllowInsecureHttp => 'Дозволити HTTP';

  @override
  String get plainHttpTitle => 'Цей Monitor використовує незашифрований HTTP.';

  @override
  String get plainHttpTip =>
      'Паролі й усі дані, які запитує застосунок, передаватимуться без шифрування. До дозволу на підключення дані не надсилаються.';

  @override
  String get allowForThisServer => 'Дозволити для цього сервера';

  @override
  String get viewError => 'Переглянути помилку';

  @override
  String get copyConnectionTrace => 'Копіювати трасування';

  @override
  String get monitorAllowInsecureHttpTip =>
      'Лише в довіреній приватній мережі, що сама шифрує транспорт, наприклад Tailscale';

  @override
  String monitorHttpTip(String url) {
    return 'Отримуйте стан цього сервера через HTTP-інтерфейс **Monitor**, а не виконуйте команди через SSH.\n\nСпочатку Monitor потрібно встановити на сервері; саме він робить можливими графіки, застосунок для годинника та віджети головного екрана.\n\n[Налаштування Monitor]($url)';
  }

  @override
  String get backupThemesNotRestored =>
      'Відновлено, крім цих тем. Встановіть їх знову з магазину тем або з вихідного файлу.';

  @override
  String get icloudBackupStateConflict => 'Виявлено конфлікт';

  @override
  String get bgRun => 'Запуск у фоновому режимі';

  @override
  String get bgRunTip =>
      'Цей перемикач лише вказує на те, що програма намагатиметься працювати у фоновому режимі. Чи може вона працювати у фоновому режимі, залежить від прав доступу. Для AOSP-орієнтованих Android ROM, будь ласка, вимкніть \"Оптимізацію акумулятора\" в цьому додатку. Для MIUI / HyperOS, будь ласка, змініть політику економії енергії на \"Нескінченна\".';

  @override
  String get trayReadings => 'Показники';

  @override
  String get trayChart => 'Графік';

  @override
  String get trayChartNone => 'Немає';

  @override
  String get trayCompact => 'Компактні рядки';

  @override
  String get trayCompactTip =>
      'По одному рядку на сервер, без графіка. Linux завжди використовує однорядковий макет, оскільки меню панелі передається через D-Bus, який передає мітку замість довільного макета; водночас вибраний графік може бути доданий як зображення.';

  @override
  String get trayKeepRunning => 'Продовжувати роботу в треї';

  @override
  String get trayKeepRunningTip =>
      'Після закриття вікна програма залишається в рядку меню або області сповіщень і продовжує стежити за серверами. Вимкніть цей параметр, щоб кнопка закриття завершувала роботу програми.';

  @override
  String get desktopStartup => 'Запуск';

  @override
  String get launchAtLogin => 'Запускати під час входу в систему';

  @override
  String get startMinimized => 'Запускати згорнутим у трей';

  @override
  String get bgRunNeedsNotification =>
      'Робота у фоні потребує постійного сповіщення, а застосунок не має дозволу на сповіщення. Натисніть, щоб дозволити.';

  @override
  String get clearAllStatsContent =>
      'Ви впевнені, що хочете очистити всю статистику з\'єднань сервера? Цю дію не можна скасувати.';

  @override
  String get clearAllStatsTitle => 'Очистити всю статистику';

  @override
  String get clearAllSettings => 'Скинути всі налаштування';

  @override
  String clearServerStatsContent(String serverName) {
    return 'Ви впевнені, що хочете очистити статистику з\'єднань для сервера \"$serverName\"? Цю дію не можна скасувати.';
  }

  @override
  String clearServerStatsTitle(String serverName) {
    return 'Очистити статистику $serverName';
  }

  @override
  String get clearThisServerStats => 'Очистити статистику цього сервера';

  @override
  String get closeAfterSave => 'Зберегти та закрити';

  @override
  String get collapseUITip =>
      'Сховати довгі списки, що є у UI за замовчуванням';

  @override
  String get connectionDetails => 'Деталі з\'єднання';

  @override
  String get connectionStats => 'Статистика з\'єднань';

  @override
  String get connectionStatsDesc =>
      'Переглянути коефіцієнт успішності підключення до сервера та історію';

  @override
  String get containerTrySudoTip =>
      'Наприклад, якщо в застосунку вказано користувача aaa, а Docker установлено від імені root, увімкніть цей параметр.';

  @override
  String get containerSudoPasswordRequired =>
      'Для доступу до Docker потрібен пароль sudo. Введіть пароль.';

  @override
  String get containerSudoPasswordIncorrect =>
      'Пароль sudo неправильний або цьому обліковому запису не дозволено використовувати sudo. Спробуйте ще раз.';

  @override
  String get copyPath => 'Скопіювати шлях';

  @override
  String get customCmd => 'Користувацькі команди';

  @override
  String get deleteServers => 'Масове видалення серверів';

  @override
  String get deleteDirRecursive => 'Видалити папку та весь її вміст';

  @override
  String get dirEmpty => 'Переконайтеся, що директорія пуста.';

  @override
  String get discoverSshServers => 'Пошук SSH-серверів';

  @override
  String get discoveryFailed => 'Виявлення не вдалось';

  @override
  String get distro => 'Дистрибутив';

  @override
  String get diskHealth => 'Стан диска';

  @override
  String dl2Local(String fileName) {
    return 'Завантажити $fileName на локальний комп\'ютер?';
  }

  @override
  String get dockerEmptyRunningItems =>
      'Немає запущених контейнерів.\nЦе може бути через:\n- Користувача Docker, відмінного від користувача, налаштованого в додатку\n- змінну оточення DOCKER_HOST, яка не була правильно зчитана. Ви можете виконати `echo \$DOCKER_HOST` у терміналі, щоб побачити її значення.';

  @override
  String get dockerProjectOther => 'Інші';

  @override
  String get dockerPruneTip =>
      'Видаліть невикористані дані, щоб звільнити місце на диску';

  @override
  String get editVirtKeys => 'Віртуальні клавіші';

  @override
  String get editorHighlightTip =>
      'Поточна підсвітка коду не ідеальна і може бути вимкнена для покращення.';

  @override
  String get envVars => 'Змінні середовища';

  @override
  String get extraArgs => 'Додаткові аргументи';

  @override
  String fileTooLarge(String file, String size, String sizeMax) {
    return 'Розмір файла «$file» — $size, що перевищує обмеження $sizeMax.';
  }

  @override
  String changedElsewhereOverwrite(String name) {
    return '\'$name\' змінено в іншому місці після відкриття. Перезаписати?';
  }

  @override
  String fileChangedOverwrite(String file) {
    return '\'$file\' змінено на сервері після відкриття. Перезаписати?';
  }

  @override
  String get fileDirGone => 'Цієї теки більше немає';

  @override
  String get fileDirGoneTip => 'Його видалено або перейменовано';

  @override
  String get fullScreen => 'Повний екран';

  @override
  String get fullScreenAllServers => 'Усі сервери';

  @override
  String get fullScreenOneServer => 'Один сервер';

  @override
  String fullScreenConnectedFmt(int connected, int total) {
    return '$connected / $total підключено';
  }

  @override
  String get fullScreenExit => 'Вийти з повноекранного режиму';

  @override
  String get fullScreenJitter => 'Захист від вигорання';

  @override
  String get fullScreenTip =>
      'Чи слід увімкнути повноекранний режим під час повороту пристрою в горизонтальне положення? Ця опція стосується лише вкладки сервера.';

  @override
  String get goto => 'Перейти до';

  @override
  String get homeTabs => 'Домашні вкладки';

  @override
  String get homeTabsCustomizeDesc =>
      'Налаштуйте, які вкладки відображаються на головній сторінці та їх порядок';

  @override
  String get image => 'Зображення';

  @override
  String get macDmgImportDenied =>
      'macOS не дозволив прочитати дані попередньої версії';

  @override
  String get macDmgImported => 'Дані попередньої версії імпортовано';

  @override
  String get macDmgImportFailed =>
      'Не вдалося прочитати дані попередньої версії';

  @override
  String get macDmgTitle => 'Збірка DMG';

  @override
  String get showHiddenFiles => 'Показувати приховані файли';

  @override
  String get sshKeyAlgorithm => 'Алгоритм';

  @override
  String get sshKeyComment => 'Коментар';

  @override
  String get sshKeyGenerate => 'Створити пару ключів';

  @override
  String get sshKeyGenerating => 'Створення…';

  @override
  String sshKeyLockedFmt(String name) {
    return 'Закритий ключ [$name] не розблоковано.';
  }

  @override
  String get sshKeyPassphraseTip =>
      'Необов\'язково. Ключ із парольною фразою зберігається зашифрованим, і її запитують під час першого використання ключа.';

  @override
  String get sshKeyPassphraseWrong => 'Неправильна парольна фраза.';

  @override
  String get sshKeyPublicKey => 'Відкритий ключ';

  @override
  String get sshKeyPublicKeyTip =>
      'Додайте цей рядок до ~/.ssh/authorized_keys на сервері.';

  @override
  String get sshKeyRecommended => 'Рекомендовано';

  @override
  String get rememberKeyPassphrase => 'Запам\'ятовувати парольні фрази ключів';

  @override
  String get rememberKeyPassphraseTip =>
      'Зберігає парольні фрази зашифрованих закритих ключів, щоб не вводити їх повторно після перезапуску. У разі вимкнення збережені на цьому пристрої парольні фрази видаляються.';

  @override
  String sshKeyUnlockTip(String name) {
    return 'Введіть парольну фразу закритого ключа [$name].';
  }

  @override
  String get ungrouped => 'Без групи';

  @override
  String get containerReclaimable => 'Можна звільнити';

  @override
  String get unused => 'Не використовується';

  @override
  String get dangling => 'Висячий';

  @override
  String get pruneUnusedImages => 'Очистити невикористані образи';

  @override
  String get pruneDanglingImages => 'Очистити висячі образи';

  @override
  String get pruneImages => 'Очистити образи';

  @override
  String get unusedTaggedImages => 'Невикористовувані з тегами';

  @override
  String get pruneDanglingImagesTip => 'Видаляє лише висячі образи.';

  @override
  String get pruneUnusedImagesTip =>
      'Також видаляє образи з тегами, які не використовуються контейнерами.';

  @override
  String get includeUnusedVolumesTip =>
      'Також видаляє томи, які не використовуються контейнерами.';

  @override
  String get pruneCommandPreview => 'Попередній перегляд команди';

  @override
  String get pruneForceSshTip =>
      '-f пропускає інтерактивне підтвердження і завжди ввімкнено для виконання через SSH.';

  @override
  String get pruneVolumes => 'Очистити томи';

  @override
  String get pruneUnusedData => 'Очистити невикористані дані';

  @override
  String get pull => 'Завантажити';

  @override
  String get invalidHostFormat =>
      'Недійсний формат хоста. Дозволено лише символи IPv4, IPv6 та домену.';

  @override
  String nameAlreadyExistsFmt(String name) {
    return '«$name» вже існує';
  }

  @override
  String get noJumpServerAvailable => 'Немає доступного проміжного сервера.';

  @override
  String get keepForeground => 'Тримати застосунок на передньому плані!';

  @override
  String get keepStatusWhenErr => 'Зберегати останній стан сервера';

  @override
  String get keepStatusWhenErrTip =>
      'Тільки в разі виникнення помилки під час виконання скрипту';

  @override
  String get keyAuth => 'Аутентифікація ключем';

  @override
  String get lastFailure => 'Остання помилка';

  @override
  String get lastSuccess => 'Останній успіх';

  @override
  String get letterCache => 'Звичайне введення з клавіатури';

  @override
  String get letterCacheTip =>
      'Коли параметр увімкнено, введення проходить через звичайний IME, що на деяких системах дає змогу уникнути запитів захищеної клавіатури в терміналі.';

  @override
  String get linuxShellTip =>
      'З якої оболонки запускається термінал. Порожньо — повернути /bin/sh.';

  @override
  String get linuxDnsTip =>
      'DNS-сервер. Залиште поле порожнім, щоб використовувати типове значення.';

  @override
  String get linuxMirrorTip =>
      'Дзеркало пакетів для вибраного дистрибутива. Залиште поле порожнім, щоб використовувати типове дзеркало.';

  @override
  String linuxMirrorOf(String distro) {
    return 'Дзеркало $distro';
  }

  @override
  String madeWithLove(String myGithub) {
    return 'Створено $myGithub з ❤️';
  }

  @override
  String get maxRetryCount =>
      'Максимальна кількість спроб повторного підключення до сервера';

  @override
  String get mirror => 'Дзеркало';

  @override
  String get needRestart => 'Необхідно перезапустити застосунок';

  @override
  String get newContainer => 'Новий контейнер';

  @override
  String get noConnectionStatsData => 'Немає даних статистики з\'єднань';

  @override
  String get noPrivateKeyTip =>
      'Приватного ключа немає, можливо, він був видалений або сталася помилка конфігурації.';

  @override
  String get noPromptAgain => 'Більше не запитувати';

  @override
  String get openLastPath => 'Відкрити останній шлях';

  @override
  String get openLastPathTip =>
      'Для різних серверів будуть збережені різні логи. Записується шлях при виході';

  @override
  String get parseContainerStatsTip =>
      'Парсинг статусу зайнятості Docker є відносно повільним.';

  @override
  String get privateKey => 'Приватний ключ';

  @override
  String privateKeyNotFoundFmt(String keyId) {
    return 'Приватний ключ [$keyId] не знайдено.';
  }

  @override
  String get bmcPowerOnAction => 'Увімкнути';

  @override
  String get bmcShutdown => 'Вимкнути';

  @override
  String get bmcForceOff => 'Примусово вимкнути';

  @override
  String get restart => 'Перезапустити';

  @override
  String get bmcPowerCycle => 'Повне перезавантаження живлення';

  @override
  String bmcPowerConfirm(String server, String resetType) {
    return 'Надіслати на $server? Сервісу буде надіслано «$resetType»';
  }

  @override
  String get bmcPowerDone => 'Стан живлення змінився';

  @override
  String get bmcPowerAccepted =>
      'Прийнято, але стан живлення не змінився. М’яка операція залежить від ОС';

  @override
  String get bmcPowerUnsupported =>
      'Ця служба не підтримує такий тип операції.';

  @override
  String get bmcUnauthorized => 'BMC відхилив обліковий запис';

  @override
  String get bmcAccountMissing => 'Для цього BMC не задано обліковий запис';

  @override
  String get bmcPowerOn => 'Увімкнено';

  @override
  String get bmcPowerOff => 'Вимкнено';

  @override
  String get bmcCertRejected =>
      'Сертифікат відхилено — перевірте його в налаштуваннях сервера';

  @override
  String get bmcNotAService => 'За цією адресою немає служби Redfish';

  @override
  String get bmcNoSystem => 'Служба не повідомила про жодну систему.';

  @override
  String get bmcSensorsTruncated => 'Показано лише перші датчики';

  @override
  String get bmcMultipleSystems => 'Показано лише першу систему';

  @override
  String get bmcTip =>
      'BMC — окремий комп\'ютер на материнській платі, доступний тоді, коли операційна система хоста недоступна. Налаштований тут, він повідомляє стан живлення та показання апаратних датчиків, поки сервер вимкнено або він завис. Потрібен Redfish, він є в більшості серверного обладнання приблизно з 2016 року.';

  @override
  String get bmcCert => 'Сертифікат';

  @override
  String get bmcCertPinned => 'Перевірено та закріплено';

  @override
  String get bmcCertUnreviewed =>
      'Ще не перевірено — торкніться, щоб побачити сертифікат';

  @override
  String get bmcCertExpired => 'Прострочений.';

  @override
  String get bmcAddrInvalid =>
      'Адреса BMC має бути URL, наприклад https://10.0.0.9';

  @override
  String privateKeyFileUnreadable(String path, String reason) {
    return 'Не вдалося прочитати файл приватного ключа $path: $reason';
  }

  @override
  String get pushToken => 'Надіслати токен';

  @override
  String get liveActivity => 'Активність у реальному часі';

  @override
  String get liveActivityTip =>
      'Показує сеанси термінала на екрані блокування та в Dynamic Island. Ім’я сервера й стан підключення видно без розблокування пристрою.';

  @override
  String get liveActivitySystemDisabled =>
      'iOS не дозволяє. Перемикачі розташовані в розділах Налаштування › ServerBox › Активності в реальному часі та Налаштування › Face ID і код-пароль › Активності в реальному часі.';

  @override
  String get proxyCommandNeedsLinux =>
      'ProxyCommand виконується в середовищі Linux на цьому пристрої. Спочатку встановіть систему Linux.';

  @override
  String get pvePasswordRequired =>
      'Потрібен пароль PVE. Задайте його в параметрах сервера.';

  @override
  String get pveOtpRequired =>
      'На цьому сервері PVE увімкнено двофакторну автентифікацію. Введіть код OTP.';

  @override
  String get pveOtpCodeRequired => 'Потрібен код OTP.';

  @override
  String get pveOtpVerificationFailed =>
      'Перевірка OTP не вдалася. Спробуйте ще раз із новим кодом.';

  @override
  String get pveOtpTitle => 'Перевірка OTP';

  @override
  String get pveOtpLabel => 'Код OTP';

  @override
  String get pveInvalidResponseBody =>
      'Вхід у PVE повернув некоректне тіло відповіді.';

  @override
  String get pveInvalidResponseData =>
      'У відповіді PVE на вхід немає коректного поля data.';

  @override
  String get pveMissingAuthTicket =>
      'Вхід у PVE успішний, але квиток автентифікації не повернуто.';

  @override
  String get pveLoadingConnect => 'Підключення…';

  @override
  String get pvePassword => 'Пароль PVE';

  @override
  String get pvePasswordHint =>
      'Потрібен також у разі автентифікації за SSH-ключем.';

  @override
  String get read => 'Читання';

  @override
  String get recentConnections => 'Останні з\'єднання';

  @override
  String get rememberPwdInMem => 'Запам\'ятати пароль у пам\'яті';

  @override
  String get rememberPwdInMemTip =>
      'Цей пароль потрібен для керування контейнерами, призупинення та подібних операцій.';

  @override
  String get remotePath => 'Віддалений шлях';

  @override
  String rootfsUpdateTip(
    String distro,
    String installed,
    String latest,
    String pm,
  ) {
    return 'Установлено $distro $installed; доступне оновлення до $latest. Під час оновлення весь контейнер буде завантажено знову й замінено, тому дані в $pm буде втрачено.';
  }

  @override
  String linuxSystemInUse(String name) {
    return 'Закрийте термінали на $name, перш ніж видаляти';
  }

  @override
  String get rootfsSubtitle =>
      'Користувацьке середовище Linux на цьому пристрої';

  @override
  String rootfsInstallTip(String distro, String version, int size) {
    return 'Завантажує $distro $version (близько $size МБ) і розпаковує на пристрої.';
  }

  @override
  String get sameIdServerExist => 'Сервер із таким ID уже існує.';

  @override
  String get second => 'сек.';

  @override
  String get serverFilesUnavailableTip =>
      'Підключіться до цього сервера через SSH або встановіть Monitor і ввімкніть файловий API.';

  @override
  String get back => 'Назад';

  @override
  String get history => 'Історія';

  @override
  String get homeDir => 'Домівка';

  @override
  String selected(int count) {
    return 'Вибрано: $count';
  }

  @override
  String get sendTo => 'Надіслати до…';

  @override
  String get serverFuncBtns => 'Кнопки функцій сервера';

  @override
  String get serverOrder => 'Порядок сервера';

  @override
  String get serverOverview => 'Огляд серверів';

  @override
  String get serverOverviewTip =>
      'Показувати зведення вгорі списку серверів і панель серверів над відкритим сервером';

  @override
  String get serverTabEmpty => 'Серверів ще немає';

  @override
  String get serverTabConnBadge => 'Кількість підключень на вкладці сервера';

  @override
  String get serverTabConnBadgeTip =>
      'Кількість підключених серверів, наприклад 2/4.';

  @override
  String get serverTabRequired => 'Вкладку сервера не можна видалити';

  @override
  String get shareCodeHint =>
      'Передайте ці цифри одержувачу окремо. Їх немає в QR-коді.';

  @override
  String get shareCodePrompt => '6-значний код';

  @override
  String get shareCodeTitle => 'Одноразовий код';

  @override
  String get shareExpired =>
      'Термін дії цих даних минув. Попросіть надіслати нові.';

  @override
  String get shareImportFile => 'З отриманого файлу';

  @override
  String get shareImportTitle => 'Імпорт спільного сервера';

  @override
  String get shareIncludesKey => 'До спільних даних включено приватний ключ.';

  @override
  String get shareOmittedBmc =>
      'Облікові дані BMC. Адресу включено, а облікові дані — ні.';

  @override
  String get shareOmittedJump =>
      'Проміжний сервер, оскільки на цьому пристрої він зберігається як окремий сервер.';

  @override
  String get shareOmittedKeyPath =>
      'Файл ключа, оскільки шлях до нього дійсний лише на цьому пристрої.';

  @override
  String get shareOmittedMissingKey =>
      'Приватний ключ, оскільки його немає у сховищі ключів цього пристрою.';

  @override
  String get shareOmittedTip => 'Не включено; одержувачу потрібно налаштувати:';

  @override
  String get sharePassphraseTip =>
      'Ця парольна фраза шифрує файл. Вона потрібна одержувачу для імпорту сервера, і відновити її неможливо.';

  @override
  String shareQrTip(int minutes) {
    return 'Дані підключення в цьому QR-коді зашифровано. Термін дії спливе через $minutes хв.';
  }

  @override
  String get shareScanQr => 'Сканувати QR-код';

  @override
  String shareServerExists(String name) {
    return 'Сервер «$name» на цьому пристрої вже використовує цю адресу. Усе одно імпортувати?';
  }

  @override
  String get shareTooBigForQr =>
      'Дані завеликі для QR-коду. Надішліть їх як файл.';

  @override
  String get shareTooNew =>
      'Ці дані створено в новішій версії ServerBox. Оновіть застосунок, щоб відкрити їх.';

  @override
  String get shareUnreadable =>
      'Це некоректні дані ServerBox для спільного доступу.';

  @override
  String get shareVia => 'Спосіб надсилання';

  @override
  String get sftpDlPrepare => 'Підготовка до підключення...';

  @override
  String get sftpEditorTip =>
      'Залиште поле порожнім, щоб використовувати вбудований редактор застосунку. Також можна вказати редактор, наприклад `vim` (рекомендовано задавати його через змінну середовища `EDITOR`).';

  @override
  String get sftpRmrDirSummary =>
      'Використовуйте `rm -r`, щоб видалити папку в SFTP.';

  @override
  String get sftpSSHConnected => 'SFTP підключено';

  @override
  String get sftpShowFoldersFirst => 'Спочатку відображати директорії';

  @override
  String get sftpUnavailableUseScp =>
      'Якщо цей хост не має підсистеми SFTP, як багато вбудованих пристроїв, змініть передавання файлів на SCP в налаштуваннях сервера.';

  @override
  String get sshFileTransportTip =>
      'SFTP підходить для будь-якого сучасного пристрою. SCP — для старого чи вбудованого хоста, у SSH-сервера якого немає підсистеми SFTP: йому потрібна команда `scp` і оболонка, у якій є й звичайні файлові утиліти (`find`, `stat`, `mv`, `chmod`).';

  @override
  String get specifyDev => 'Вказати пристрій';

  @override
  String get specifyDevTip =>
      'Мережевий трафік типово рахується по всіх пристроях; вкажіть один тут';

  @override
  String get tempIsCelsiusTip =>
      'Якщо ввімкнено, температуру зчитують у градусах Цельсія, а не в тисячних частках градуса. Вмикайте лише за неправильного відображення (наприклад, 0,1 °C замість 58 °C).';

  @override
  String get diskCountsNetwork =>
      'Враховувати мережеві файлові системи в загальному обсязі';

  @override
  String get diskCountsNetworkTip =>
      'Мережеві монтування, як-от NFS і SMB, завжди показуються у списку. Їхній обсяг належить іншому комп’ютеру й типово не входить до загального обсягу дисків. Параметр діє лише під час збору стану через SSH; під час роботи через Monitor діє власне налаштування Monitor.';

  @override
  String get diskCountsNetworkAgentTip =>
      'Мережеві монтування, як-от NFS і SMB, завжди показуються у списку. Їхній обсяг належить іншому комп’ютеру й типово не входить до загального обсягу дисків — саме цю суму Monitor зберігає в історії та за нею перевіряє сповіщення про диск.';

  @override
  String spentTime(String time) {
    return 'Витрачений час: $time';
  }

  @override
  String get sshConfigFound => 'У системі знайдено конфігурацію SSH.';

  @override
  String get sshConfigImport => 'Імпорт SSH Конфігурації';

  @override
  String get sshConfigImportPermission =>
      'Дозволити застосунку читати ~/.ssh/config і автоматично імпортувати звідти налаштування серверів?';

  @override
  String get sshConfigImportTip =>
      'Пропозиція прочитати ~/.ssh/config при створенні першого сервера';

  @override
  String sshHostKeyChangedDesc(String serverName) {
    return 'SSH-ключ хоста $serverName змінився. Продовжуйте підключення, лише якщо довіряєте цьому серверу.';
  }

  @override
  String get sshHostKeyType => 'Тип ключа хоста SSH';

  @override
  String get sshKnownHostKeys => 'Відомі хости';

  @override
  String get sshKnownHostKeysTip => 'Ключі хостів, які прийняв цей застосунок';

  @override
  String sshHostKeyNewDesc(String serverName) {
    return 'Отримано новий SSH-ключ хоста від $serverName. Перевірте fingerprint, перш ніж довіряти йому.';
  }

  @override
  String sshHostKeyStoredFingerprint(String fingerprint) {
    return 'Збережений відбиток: $fingerprint';
  }

  @override
  String get sshVerificationCode => 'Код підтвердження';

  @override
  String get sshConfigManualSelect =>
      'Чи хочете ви вручну вибрати файл конфігурації SSH?';

  @override
  String get sshConfigPermissionDenied =>
      'Неможливо отримати доступ до файлу конфігурації SSH через дозволи macOS.';

  @override
  String get sshTermHelp =>
      'Коли термінал прокрутний, горизонтальне проведення вибирає текст. Натискання кнопки клавіатури вмикає/вимикає клавіатуру. Іконка файлу відкриває поточний шлях SFTP. Кнопка буфера обміну копіює вміст, коли текст вибрано, і вставляє вміст з буфера обміну в термінал, коли текст не вибрано і є вміст у буфері обміну. Іконка коду вставляє фрагменти коду в термінал і виконує їх.';

  @override
  String get sshVirtualKeyAutoOff =>
      'Автоматичне переключення віртуальних клавіш';

  @override
  String get supportFmtArgs => 'Підтримуються такі параметри форматування:';

  @override
  String get suspendTip => 'Для suspend потрібні права root і systemd.';

  @override
  String switchTo(String val) {
    return 'Переключитися на $val';
  }

  @override
  String get syncedData => 'Дані для синхронізації';

  @override
  String get syncSecrets => 'Паролі sudo та ключі API';

  @override
  String get keyPassphrases => 'Парольні фрази ключів';

  @override
  String get syncFiles => 'Шрифти, зображення та Skills';

  @override
  String get syncRemoteTooNew =>
      'Синхронізовані дані створено в новішій версії ServerBox. Оновіть застосунок, щоб продовжити синхронізацію.';

  @override
  String get syncPasswordMismatch =>
      'Синхронізовані дані зашифровано іншим паролем резервної копії. Введіть пароль, який використовується на інших ваших пристроях.';

  @override
  String get syncUnreachable =>
      'Не вдалося підключитися до сервісу синхронізації. Перевірте з’єднання з мережею та спробуйте ще раз.';

  @override
  String get termFontSizeTip =>
      'Це налаштування вплине на розмір терміналу (ширину та висоту). Ви можете масштабувати на сторінці терміналу, щоб налаштувати розмір шрифту поточної сесії.';

  @override
  String get textScalerTip =>
      '1.0 => 100% (оригінальний розмір), працює лише на частині шрифта сторінки сервера, не рекомендується змінювати.';

  @override
  String get times => 'Рази';

  @override
  String get trySudo => 'Спробуйте використовувати sudo';

  @override
  String get sudoPromptNotFound => 'Наразі немає запиту пароля sudo.';

  @override
  String get updateServerStatusInterval => 'Інтервал оновлення статусу сервера';

  @override
  String get useNoPwd => 'Не використовувати пароль';

  @override
  String get usePodmanByDefault => 'Використовувати Podman за замовчуванням';

  @override
  String get priority => 'Пріоритет';

  @override
  String get used => 'Використано';

  @override
  String get viewDetails => 'Переглянути деталі';

  @override
  String get virtKeyHelpIME => 'Увімкнути/вимкнути клавіатуру';

  @override
  String get virtKeyHelpSFTP => 'Відкрити поточний каталог у SFTP.';

  @override
  String get virtKeyHelpSnippet =>
      'Вибрати сніпет і виконати його в цьому терміналі.';

  @override
  String get virtKeyHelpTmux => 'Перемикання між сесіями та вікнами tmux.';

  @override
  String get virtKeyIntroActions => 'Швидкі дії';

  @override
  String get virtKeyIntroActionsTip =>
      'Ці клавіші нічого не вводять, а відкривають потрібне. Утримуйте клавішу, щоб прочитати, що вона робить.';

  @override
  String get virtKeyIntroCustomizeTip =>
      'У налаштуваннях термінала їх можна переставити, увімкнути інші (файли, sudo, F1–F12…) або приховати ті, якими ви не користуєтесь.';

  @override
  String get virtKeyIntroModifiers => 'Модифікатори';

  @override
  String get virtKeyIntroModifiersTip =>
      'Натисніть одну, щоб увімкнути, потім літеру на клавіатурі. Вона діє рівно на одну клавішу.';

  @override
  String get virtKeyIntroNav => 'Переміщення курсора';

  @override
  String get virtKeyIntroNavTip =>
      'Ці клавіші рухають курсор. Утримуйте стрілку, щоб повторювати її.';

  @override
  String get virtKeyIntroSelect =>
      'Поки в терміналі є що прокручувати, перетягування вбік виділяє текст.';

  @override
  String get virtKeyRows => 'Рядків показувати одразу';

  @override
  String get virtKeyRowsTip =>
      'Решта — на окремій сторінці, яку гортають убік.';

  @override
  String get waitConnection =>
      'Будь ласка, зачекайте, доки з\'єднання буде встановлено.';

  @override
  String get wakeLock => 'Залишити активним';

  @override
  String get watchNotPaired => 'Немає спарованого Apple Watch';

  @override
  String get webdavSettingEmpty => 'Налаштування WebDav порожнє';

  @override
  String get whenOpenApp => 'При відкритті програми';

  @override
  String get wolTip =>
      'Після налаштування WOL (Wake-on-LAN), при кожному підключенні до сервера відправляється запит WOL.';

  @override
  String get write => 'Записати';

  @override
  String get writeScriptFailTip =>
      'Запис у скрипт не вдався, можливо, через брак дозволів або каталог не існує.';

  @override
  String get sshPasswordChangeRequiredTip =>
      'Термін дії пароля минув. Відкрийте термінал, щоб змінити його, а потім оновіть збережений пароль.';

  @override
  String get writeScriptTip =>
      'Лише для серверів, підключених через SSH: після підключення скрипт буде записано у `~/.config/server_box` \n | `/tmp/server_box` для моніторингу стану системи. Ви можете переглянути вміст скрипта.';

  @override
  String get menuGitHubRepository => 'Репозиторій GitHub';

  @override
  String get podmanDockerEmulationDetected =>
      'Виявлено емуляцію Podman Docker. Будь ласка, переключіться на Podman у налаштуваннях.';

  @override
  String get betaTip =>
      'Функція ще в бета-тестуванні. Її роботу не гарантовано.';

  @override
  String get portForward_startPrompt =>
      'Додайте правило перенаправлення порту, щоб почати';

  @override
  String get portForward_localHost => 'Локальний хост';

  @override
  String get portForward_localPort => 'Локальний порт';

  @override
  String get portForward_remoteHost => 'Віддалений хост';

  @override
  String get portForward_remotePort => 'Віддалений порт';

  @override
  String portForward_deleteConfirmFmt(String name) {
    return 'Видалити $name?';
  }

  @override
  String get sponsor => 'Спонсор';

  @override
  String get sortByJoinTime => 'За часом додавання';

  @override
  String get tmuxAutoAttach => 'Автопідключення до tmux';

  @override
  String get tmuxAuto => 'Автоматичний tmux';

  @override
  String get tmuxAutoTip =>
      'Автоматично запускати tmux або підключатися до нього під час з\'єднання по SSH';

  @override
  String get tmuxSessionSelector => 'Вибір сесії';

  @override
  String get tmuxSessionSelectorTip =>
      'Показувати вибір сесії під час підключення';

  @override
  String get tmuxDefaultSessionName => 'Типова назва сесії';

  @override
  String get tmuxSessionName => 'Назва сесії';

  @override
  String get tmuxNewSession => 'Нова сесія';

  @override
  String get tmuxNewWindow => 'Нове вікно';

  @override
  String get tmuxNoWindowsFound => 'Вікон не знайдено';

  @override
  String tmuxWindowCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count вікна',
      many: '$count вікон',
      few: '$count вікна',
      one: '1 вікно',
    );
    return '$_temp0';
  }

  @override
  String get tmuxAttached => 'Підключена';

  @override
  String get tmuxSkip => 'Пропустити';

  @override
  String get tmuxNotAvailable => 'tmux недоступний';

  @override
  String containerSegmentsMismatch(int count) {
    return 'Неочікувана кількість сегментів у відповіді контейнера: $count';
  }

  @override
  String get containerOperationInProgress =>
      'Інша операція з контейнером уже виконується';

  @override
  String processCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count процесу',
      many: '$count процесів',
      few: '$count процеси',
      one: '$count процес',
    );
    return '$_temp0';
  }

  @override
  String get processParseUnsupportedOutput =>
      'Формат списку процесів не підтримується.';

  @override
  String get processParseInvalidRows =>
      'Не вдалося прочитати деякі записи процесів.';

  @override
  String get processParseInvalidWindowsJson =>
      'Не вдалося прочитати відповідь зі списком процесів Windows.';

  @override
  String get processParseInvalidWindowsRows =>
      'Не вдалося прочитати деякі записи процесів Windows.';

  @override
  String get processKillTargetChanged =>
      'Процес змінився або завершився. Оновіть список і повторіть спробу.';

  @override
  String get processSearchHint => 'Назва, користувач або PID';

  @override
  String processShowKernelThreads(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Показати потоки ядра: $count',
      one: 'Показати 1 потік ядра',
    );
    return '$_temp0';
  }

  @override
  String get processForceKill => 'Завершити примусово';

  @override
  String get processStarted => 'Запущено';

  @override
  String get processThreads => 'Потоки';

  @override
  String get watchServers => 'Сервери на годиннику';

  @override
  String get watchServersTip =>
      'Годинник сам звертається до Monitor, тому доступні лише сервери з Monitor.';

  @override
  String get watchNoMonitorServer => 'Немає серверів із налаштованим Monitor.';

  @override
  String get legacyStatusGoneTitle => 'URL-адреси стану більше не працюють';

  @override
  String get legacyStatusGoneBody =>
      'Застосунок для годинника та віджети читали адресу `/status`, введену вручну. Цю кінцеву точку вилучено: вона могла повертати лише поточні значення текстом, тому графіки були неможливі.\n\nТепер вони читають автентифікований API Monitor, малюють графіки та самі синхронізуються із застосунком. Налаштуйте сервер у застосунку один раз — і кожен годинник та віджет його підхопить.';

  @override
  String get services => 'Служби';

  @override
  String get status => 'Стан';

  @override
  String get enable => 'Увімкнути';

  @override
  String get disable => 'Вимкнути';

  @override
  String get starting => 'Запускається';

  @override
  String get stopping => 'Зупиняється';

  @override
  String get serviceManagerUnsupported => 'Непідтримуваний менеджер служб';

  @override
  String get serviceManagerUnsupportedTip =>
      'Цей сервер використовує менеджер служб, який ServerBox ще не підтримує. Підтримуються systemd, procd та OpenRC.';

  @override
  String serviceManagerFmt(String manager) {
    return 'Керується через $manager';
  }

  @override
  String get serviceListFailed => 'Не вдалося отримати список служб';

  @override
  String get serviceDetailsUnavailable =>
      'Деякі відомості про служби недоступні';

  @override
  String get serviceDetailsUnavailableTip =>
      'Список доступний, але менеджер не повернув усі відомості про стан або автозапуск.';

  @override
  String get systemdUserScopeMissing => 'Юніти користувача не показані';

  @override
  String get systemdUserScopeMissingTip =>
      'Цей обліковий запис не має шини сеансу користувача на сервері, тому показано лише системні юніти.';

  @override
  String get serviceSearchHint => 'Назва юніта';

  @override
  String get serviceNeedsAttention => 'Потребує уваги';

  @override
  String serviceOtherUnits(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Інші units: $count',
      one: 'Ще 1 unit',
    );
    return '$_temp0';
  }

  @override
  String get serviceUnit => 'Юніт';

  @override
  String get serviceUnitType => 'Тип';

  @override
  String get serviceScope => 'Область';

  @override
  String get serviceStartup => 'Запуск';

  @override
  String serviceUpFor(String duration) {
    return 'Працює протягом $duration';
  }

  @override
  String serviceDownFor(String duration) {
    return 'Зупинено протягом $duration';
  }

  @override
  String serviceNextIn(String duration) {
    return 'Наступний запуск через $duration';
  }

  @override
  String serviceStoppedAgo(String duration) {
    return 'Зупинено $duration тому';
  }

  @override
  String serviceExitStatus(int code) {
    return 'код завершення $code';
  }

  @override
  String get serviceFullJournal => 'Повний журнал';

  @override
  String get serviceUnitFile => 'Файл юніта';

  @override
  String serviceJournalRecent(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Останні рядки: $count',
      one: 'Останній рядок',
    );
    return '$_temp0';
  }

  @override
  String get serviceJournalUnreadable =>
      'Цей обліковий запис не може читати journal';

  @override
  String get serverUnreachable =>
      'Не вдалося виконати команду на цьому сервері';

  @override
  String get containerNoRuntime => 'Тут немає середовища виконання контейнерів';

  @override
  String get containerNoRuntimeTip =>
      'Ні `docker`, ні `podman` не відповіли на цій машині. Якщо один із них встановлено для іншого облікового запису, увімкніть «Спробуйте використовувати sudo» в налаштуваннях.';

  @override
  String get containerUnreadable =>
      'Середовище виконання контейнерів відповіло в неочікуваному форматі';

  @override
  String get power => 'Живлення';

  @override
  String get fan => 'Вентилятор';

  @override
  String get clockSpeed => 'Частота';

  @override
  String get vendor => 'Виробник';

  @override
  String get continueInTerminal => 'Продовжити в терміналі';

  @override
  String get askAiRiskUnknown => 'Не визначено';

  @override
  String get agentLocalExec => 'Виконувати команди на цьому пристрої';

  @override
  String get agentLocalExecTip =>
      'Дозволяє Agent працювати на машині, де запущено ServerBox. Його команди обробляються за режимом дозволів';

  @override
  String get agentLocalExecRootfsTip =>
      'Дозволяє агенту працювати локально, у межах контейнера Linux, встановленого ServerBox';

  @override
  String get agentRedact => 'Приховувати секрети перед надсиланням';

  @override
  String macDmgImportedPartly(String path) {
    return 'Дані раніше встановленої збірки імпортовано. Завантажені файли залишилися в $path.';
  }

  @override
  String get bmcAccount => 'Обліковий запис';

  @override
  String get bmcAccountUnset =>
      'Не вибрано — торкніться, щоб вибрати або створити';

  @override
  String bmcAccountShared(int count) {
    return 'Використовується на $count серверах';
  }

  @override
  String get bmcAccounts => 'Облікові записи BMC';

  @override
  String get bmcAccountSharedTip => 'Зміна тут вплине на всі з них.';

  @override
  String bmcAccountInUse(int count) {
    return 'Його використовують $count серверів. Адреса залишиться, обліковий запис — ні.';
  }

  @override
  String get bmcStaleWrite => 'BMC змінився під час запису. Спробуйте ще раз.';

  @override
  String get bmcWriteInProgress => 'Інша операція запису BMC уже виконується.';

  @override
  String get privacyBlur => 'Приватність у фоні';

  @override
  String get privacyBlurTip => 'Приховувати вміст програми в перемикачі';

  @override
  String get floatReturnToTab => 'Повернути у вкладку';

  @override
  String get termInFloatWindow => 'Цей термінал у плаваючому вікні';

  @override
  String get globeEnabledTip =>
      'Показувати сервери на глобусі там, де розташовані їхні адреси. Вимкнено прибирає кнопку та припиняє будь-які запити.';

  @override
  String get geoShardsConsentAttribution =>
      'IP-геолокація від [DB-IP](https://db-ip.com), CC BY 4.0.';

  @override
  String get geoMissPrivate => 'Приватна адреса';

  @override
  String get geoMissNoData => 'Немає даних про місце';

  @override
  String get globeGuide =>
      'Натисніть тут, щоб побачити сервери на глобусі — там, де розташовані їхні адреси.';

  @override
  String get publicIp => 'Публічна IP';

  @override
  String get geoData => 'Дані міського рівня';

  @override
  String get geoDataTip =>
      'Після завантаження всі геолокаційні запити використовують дані, збережені на цьому пристрої. Адреси серверів і відомості про запити не передаються сервісу завантаження.';

  @override
  String get geoDataMissing => 'Не завантажено';

  @override
  String get geoDataUnreachable => 'Не вдалося отримати дані.';

  @override
  String get geoDataRemoveFailed => 'Не вдалося видалити дані.';

  @override
  String geoDataCurrent(String month) {
    return '$month вже встановлено.';
  }

  @override
  String geoDataConsent(String download, String disk) {
    return '**Розмір завантаження: $download · Місце на пристрої: $disk.** Повний набір даних зберігається на цьому пристрої, а всі подальші геолокаційні запити виконуються локально. Адреси серверів і відомості про запити не передаються сервісу завантаження.\n\nОновлюється щомісяця. Нова версія замінює встановлені дані, не зберігаючи додаткову копію. Дані можна видалити будь-коли.';
  }

  @override
  String get benchmark => 'Тест продуктивності';

  @override
  String get benchmarkNoRuns => 'Результатів тестування ще немає.';

  @override
  String get benchmarkRunning => 'Виконується тест продуктивності';

  @override
  String get benchmarkStartFailed => 'Не вдалося запустити тест продуктивності';

  @override
  String get benchmarkCancelConfirm =>
      'Зупинити цей тест? Усі отримані результати буде втрачено.';

  @override
  String get benchmarkDeleteConfirm => 'Видалити результат цього тесту?';

  @override
  String get benchmarkNothingSelected =>
      'Усі етапи вимкнено. Буде зібрано лише інформацію про систему; це триватиме кілька секунд.';

  @override
  String get benchmarkDiskTip =>
      'fio із чотирма розмірами блоків; близько 3 хвилин. Записує тестовий файл розміром 2 ГБ у робочий каталог і потребує стільки ж вільного місця.';

  @override
  String get benchmarkNetworkTip =>
      'iperf3 із загальнодоступними серверами; близько 4 хвилин.';

  @override
  String get benchmarkReducedNetwork => 'Менше розташувань';

  @override
  String benchmarkReducedNetworkTip(String full, String reduced) {
    return 'Три розташування замість семи. Приблизний обсяг трафіку зменшиться з $full до $reduced.';
  }

  @override
  String get benchmarkCpuTip =>
      'Завантажує Geekbench, пропрієтарну програму, і публікує результат на загальнодоступній сторінці geekbench.com, включно з моделлю процесора, кількістю ядер і обсягом пам’яті.';

  @override
  String get benchmarkIpInfoTip =>
      'Передає публічну адресу цього сервера сервісу ip-api.com через незашифрований HTTP.';

  @override
  String get benchmarkIpInfo => 'Дізнатися власника IP-адреси';

  @override
  String get benchmarkPreferBin => 'Завантажити fio та iperf3';

  @override
  String get benchmarkPreferBinTip =>
      'Завантажує їх із GitHub замість використання пакетів хоста. Вмикайте лише тоді, коли на хості не встановлено жодної із цих програм.';

  @override
  String get benchmarkWorkDir => 'Робочий каталог';

  @override
  String get benchmarkWorkDirTip =>
      'Визначає файлову систему для тестування диска. Якщо залишити поле порожнім, буде використано домашній каталог облікового запису.';

  @override
  String get benchmarkAdvanced => 'Додатково';

  @override
  String get benchmarkCompare => 'Порівняти';

  @override
  String get benchmarkRerun => 'Повторити';

  @override
  String get benchmarkThroughput => 'Пропускна здатність';

  @override
  String get benchmarkBlockSize => 'Блок';

  @override
  String get benchmarkPeakDisk => 'Пік диска';

  @override
  String get benchmarkBestDown => 'Макс. завантаження';

  @override
  String get benchmarkPublicBadge => 'Публічно на geekbench.com';

  @override
  String get benchmarkPlainHttpBadge => 'Звичайний HTTP';

  @override
  String get benchmarkPublic => 'Публічний';

  @override
  String get benchmarkCopySummary => 'Зведення у Markdown';

  @override
  String get benchmarkCopyJson => 'Необроблений JSON';

  @override
  String get benchmarkFilterIssues => 'Проблеми';

  @override
  String get benchmarkPickCompare => 'Виберіть запуск для порівняння';

  @override
  String get benchmarkNoComparable =>
      'Для порівняння потрібно щонайменше два завершені запуски.';

  @override
  String benchmarkEstimatedTime(int minutes) {
    return 'Близько $minutes хв.';
  }

  @override
  String benchmarkEstimatedTraffic(String size) {
    return 'Близько $size трафіку';
  }

  @override
  String get benchmarkPhaseSystem => 'Зчитування інформації про систему';

  @override
  String get benchmarkPhaseDisk => 'Тестування диска';

  @override
  String get benchmarkPhaseNetwork => 'Тестування мережі';

  @override
  String get benchmarkPhaseCpu => 'Тестування процесора';

  @override
  String get benchmarkPhaseDone => 'Завершення';

  @override
  String get benchmarkResultUnreadable =>
      'Не вдалося прочитати цей результат як JSON. Нижче наведено початковий текст.';

  @override
  String get benchmarkViewOnGeekbench => 'Відкрити в Geekbench';

  @override
  String get benchmarkSingleCore => 'Одне ядро';

  @override
  String get benchmarkMultiCore => 'Кілька ядер';

  @override
  String get benchmarkIops => 'IOPS';

  @override
  String get benchmarkSend => 'Надсилання';

  @override
  String get benchmarkRecv => 'Отримання';

  @override
  String get benchmarkLatency => 'Затримка';

  @override
  String get benchmarkVirt => 'Віртуалізація';

  @override
  String get benchmarkRawLog => 'Журнал виконання';

  @override
  String benchmarkUpstream(String version) {
    return 'На основі Yet Another Bench Script ($version)';
  }

  @override
  String get benchmarkPhaseStarting => 'Запуск';

  @override
  String get benchmarkNoOutputYet =>
      'Виводу ще немає. Перед виведенням першого рядка YABS перевіряє доступність google.com та icanhazip.com. У мережах, де заблоковано хоча б один із цих сайтів, перевірка може тривати кілька хвилин.';

  @override
  String get tagsEmptyTip =>
      'Тегів ще немає. Додайте тег під час редагування сервера, і він з’явиться тут.';

  @override
  String get benchmarkNoServers =>
      'Спочатку додайте сервер, а потім поверніться, щоб запустити бенчмарк.';

  @override
  String get schemaTooNewTitle => 'Ці дані новіші за програму';

  @override
  String schemaTooNewBody(int stored, int supported) {
    return 'Їх записала новіша версія ServerBox (версія сховища v$stored); ця версія читає дані до v$supported. Дані не змінювалися.';
  }

  @override
  String get schemaTooNewReinstall =>
      'Перевстановіть новішу версію, і всі дані знову відкриються як раніше.';

  @override
  String get schemaTooNewPwdRepeat => 'Повторіть пароль';

  @override
  String get schemaTooNewPwdMismatch => 'Паролі не збігаються';

  @override
  String get schemaTooNewWipe => 'Видалити всі дані';

  @override
  String get schemaTooNewWipeConfirm =>
      'Усі сервери, ключі, фрагменти коду та налаштування на цьому пристрої буде видалено без можливості скасування. Експортована тут резервна копія стане єдиною копією, що залишиться.';

  @override
  String get schemaTooNewWipeDone =>
      'Дані видалено. Відкрийте програму знову, щоб почати з чистого аркуша.';

  @override
  String get schemaTooNewWipeFailed =>
      'Не вдалося видалити частину даних, і ця версія досі не може відкрити те, що залишилося. Перевстановіть новішу версію, щоб отримати до них доступ.';

  @override
  String get systemUsers => 'Користувачі';

  @override
  String get userManagerLinuxOnly =>
      'Керування системними користувачами зараз підтримується лише на серверах Linux.';

  @override
  String get userRegularAccount => 'Звичайні';

  @override
  String get userCurrentAccount => 'Поточний обліковий запис';

  @override
  String get userSystemAccount => 'Системний обліковий запис';

  @override
  String get userUid => 'UID';

  @override
  String get userLoginStatus => 'Стан';

  @override
  String get userLoginEnabled => 'Вхід дозволено';

  @override
  String get userDetailAccount => 'Обліковий запис';

  @override
  String get userDetailSecurity => 'Безпека';

  @override
  String get userSshKeys => 'Ключі SSH';

  @override
  String get userExpires => 'Закінчується';

  @override
  String get userNever => 'Ніколи';

  @override
  String get userPasswordSet => 'Задано';

  @override
  String get userPasswordLocked => 'Заблоковано';

  @override
  String get userPasswordNone => 'Немає';

  @override
  String get userSuperuser => 'Суперкористувач';

  @override
  String get userOpenShell => 'Відкрити оболонку';

  @override
  String get userRootChangesWarning =>
      'Зміни користувача root одразу застосовуються до всіх сеансів.';

  @override
  String get userComment => 'Коментар';

  @override
  String get userPrimaryGroup => 'Основна група';

  @override
  String get userSupplementaryGroups => 'Додаткові групи';

  @override
  String get userLoginShell => 'Оболонка входу';

  @override
  String get userCreateHome => 'Створити домашній каталог';

  @override
  String get userMoveHome =>
      'Перемістити наявний домашній каталог у разі зміни шляху';

  @override
  String get userRemoveHome => 'Видалити домашній каталог';

  @override
  String get userPasswordCreateTip =>
      'Залиште пароль порожнім, щоб створити обліковий запис із заблокованим входом за паролем.';

  @override
  String get userPasswordEditTip =>
      'Залиште поле порожнім, щоб зберегти поточний пароль.';

  @override
  String funcUnavailableFmt(String func) {
    return '$func недоступно через це підключення до сервера.';
  }

  @override
  String get rangeLive => 'У реальному часі';

  @override
  String get diskIo => 'Диск (введення-виведення)';

  @override
  String get peak => 'пік';

  @override
  String get hardware => 'Обладнання';

  @override
  String get cores => 'Ядра';

  @override
  String get historyNoStored =>
      'Історію зберігає лише Monitor. Це підключення зберігає те, що застосунок отримав від моменту підключення.';

  @override
  String get noHistoryYet => 'Вимірювань ще немає';

  @override
  String get noData => 'немає даних';

  @override
  String get from => 'Від';

  @override
  String get to => 'До';

  @override
  String get beyondRetention => 'Поза межами того, що зберігає цей Monitor';

  @override
  String agentRetentionFmt(String kept) {
    return 'Monitor зберігає $kept';
  }

  @override
  String get agentServerTools => 'Інструменти серверів';

  @override
  String get agentServerToolsTip =>
      'Виконуйте команди на сервері, читайте й записуйте файли, підключайтеся до інших хостів через SSH і використовуйте функції ServerBox.';

  @override
  String get agentTerminalTools => 'Термінал';

  @override
  String get agentTerminalToolsTip =>
      'Читайте вміст екрана термінала й виконуйте команди на відповідному сервері.';

  @override
  String get agentToolTerminalScreen => 'Прочитати екран';

  @override
  String get agentProviders => 'Провайдери';

  @override
  String get agentProvidersTip => 'Ключі API, моделі та модель для нового чату';

  @override
  String get agentToolsTip =>
      'Що може використовувати Agent, і його сервери MCP';

  @override
  String get agentSnippetToolsTip =>
      'Переглядайте, додавайте, редагуйте й видаляйте snippets.';

  @override
  String get agentVirtToolsTip =>
      'Читання ВМ і контейнерів, завантажених вкладкою «Віртуалізація».';

  @override
  String get agentBenchmarkToolsTip =>
      'Читання результатів бенчмарку; запуск або зупинка з вашого схвалення.';

  @override
  String get agentRemoteDesktopToolsTip =>
      'Список профілів віддаленого робочого столу; підключення та відключення з вашого схвалення.';

  @override
  String get agentSkills => 'Навички';

  @override
  String get agentSkillsTip =>
      'Інструкції для певних завдань, встановлюються з GitHub або за посиланням';

  @override
  String get agentPermissions => 'Дозволи';

  @override
  String get agentEmptyHint => 'Виконуйте дії на сервері.';

  @override
  String get agentTerminalEmptyHint =>
      'Читайте поточний термінал і виконуйте в ньому команди.';

  @override
  String oldestSampleFmt(String time) {
    return 'найстаріший замір $time';
  }

  @override
  String get rangeEndsBeforeItStarts =>
      'Кінець діапазону має бути пізніше за початок.';

  @override
  String get samples => 'замірів';

  @override
  String get unavailable => 'недоступно';

  @override
  String get metricUnavailableTip =>
      'Решта сторінки не зачеплена. Перевірте на хості команду, з якої береться це значення.';

  @override
  String get waitingFirstSample => 'Очікування першого заміру';

  @override
  String atTimeFmt(String time) {
    return 'о $time';
  }

  @override
  String get stored => 'збережено';

  @override
  String lastSampleFmt(String ago) {
    return 'Останній вимір: $ago';
  }

  @override
  String staleSinceFmt(String ago, String time) {
    return 'Усе нижче — станом на $time ($ago).';
  }

  @override
  String noDataBeforeFmt(String time) {
    return 'немає даних до $time';
  }

  @override
  String loadingRangeFmt(String range) {
    return 'Завантаження $range…';
  }

  @override
  String noStoredHistoryFor(String metric) {
    return 'Немає збереженої історії для «$metric»';
  }

  @override
  String devicesFmt(int count) {
    return 'пристроїв: $count';
  }

  @override
  String devicesBusiestFmt(int count, String name) {
    return 'пристроїв: $count · найзавантаженіший — $name';
  }

  @override
  String devicesPlottedFmt(int plotted, int total) {
    return '$plotted із $total пристроїв';
  }

  @override
  String sensorsHottestFmt(int count, String name) {
    return 'датчиків: $count · найгарячіший — $name';
  }

  @override
  String get oneDeviceAtLeast =>
      'Щонайменше один пристрій лишається на графіку.';

  @override
  String showAllFmt(int count) {
    return 'Показати всі ($count)';
  }

  @override
  String shownOfFmt(int shown, int total, String what) {
    return '$shown із $total ($what)';
  }

  @override
  String countOfFmt(int count, String what) {
    return '$what: $count';
  }

  @override
  String get filesystems => 'Файлові системи';

  @override
  String get blockDevices => 'Блокові пристрої';

  @override
  String get notMounted => 'Не змонтовано';

  @override
  String get unitDevices => 'пристрої';

  @override
  String get unitBatteries => 'батареї';

  @override
  String get unitCommands => 'команди';

  @override
  String get hottest => 'найгарячіший';

  @override
  String get oldest => 'найстаріший';

  @override
  String get notApplicable => 'не застосовно';

  @override
  String get attributes => 'атрибути';

  @override
  String get powerOnHours => 'Годин роботи';

  @override
  String get powerCycles => 'Циклів увімкнення';

  @override
  String get lifeLeft => 'Залишок ресурсу';

  @override
  String get lifetimeWrite => 'Усього записано';

  @override
  String get lifetimeRead => 'Усього прочитано';

  @override
  String get averageErase => 'Середня кількість стирань';

  @override
  String get unsafeShutdowns => 'Аварійних вимкнень';

  @override
  String get diskAllPassed => 'усі PASSED';

  @override
  String diskWarningFmt(int count) {
    return 'попереджень: $count';
  }

  @override
  String diskWrongOfFmt(int total, int wrong) {
    return '$wrong із $total пристроїв';
  }

  @override
  String get diskSmartSortedTip => 'Найгірші вгорі';

  @override
  String readAgoFmt(String ago) {
    return 'прочитано $ago';
  }

  @override
  String processesFmt(int count) {
    return 'процесів: $count';
  }

  @override
  String diskFailingFmt(int count) {
    return '$count з помилками';
  }

  @override
  String get diskSmartOpenTip => 'Натисніть, щоб побачити атрибути';

  @override
  String get cycle => 'Цикли';

  @override
  String get window => 'вікно';

  @override
  String ofFmt(String total) {
    return 'з $total';
  }

  @override
  String get serverDetailCards => 'Картки сторінки деталей';

  @override
  String get connection => 'З\'єднання';

  @override
  String get transportNoneOn =>
      'Обидва вимкнені — до цього сервера неможливо під\'єднатися.';

  @override
  String get thisDevice => 'Цей пристрій';

  @override
  String get localServerTip =>
      'Зчитує цей пристрій напряму, запускаючи тут скрипт стану. SSH і Monitor не використовуються, їхні налаштування зберігаються.';

  @override
  String get localServerUnsupported =>
      'На цій платформі не можна читати цей пристрій як сервер. Підтримуються Linux, Windows і DMG-збірка для macOS.';

  @override
  String get transportSectionOff =>
      'Вимкнено. Поля нижче збережено на той випадок, коли ви ввімкнете його знову.';

  @override
  String get monitorAgent => 'Monitor';

  @override
  String get plainHttpEditTip =>
      'Облікові дані й показники йдуть мережею без шифрування. Обмежтеся локальною мережею чи адресою Tailscale або поставте Monitor за TLS.';

  @override
  String get behaviour => 'Поведінка';

  @override
  String get optional => 'Необов\'язкове';

  @override
  String get sshAdvanced => 'SSH, додатково';

  @override
  String get sshAdvancedTip =>
      'Передавання файлів, Mosh, шлях на сервері, тип системи';

  @override
  String get sshLegacyAlgorithms => 'Застарілі алгоритми';

  @override
  String get appearanceAndPlace => 'Вигляд і місце';

  @override
  String get appearanceAndPlaceTip => 'Логотип, координати';

  @override
  String get statusCollection => 'Збір статусу';

  @override
  String get statusCollectionTip =>
      'Які команди виконуються, власні команди, який пристрій читати';

  @override
  String get tagNewHint => 'Новий тег';

  @override
  String tagCreateFmt(String tag) {
    return 'Створити #$tag';
  }

  @override
  String get scheduledTasks => 'Заплановані завдання';

  @override
  String get scheduledTaskLinuxOnly =>
      'Керування запланованими завданнями зараз підтримується лише на серверах Linux.';

  @override
  String get scheduledTaskUnavailable =>
      'crontab недоступний на цьому сервері.';

  @override
  String get scheduledTaskPreserveTip =>
      'Коментарі, змінні середовища та нерозпізнані рядки в цьому crontab буде збережено.';

  @override
  String get scheduledTaskSchedule => 'Розклад';

  @override
  String get scheduledTaskAdd => 'Додати завдання';

  @override
  String get scheduledTaskNextRun => 'Наступний запуск';

  @override
  String scheduledTaskNextInFmt(String time) {
    return 'через $time';
  }

  @override
  String get scheduledTaskEnabled => 'Увімкнено';

  @override
  String get scheduledTaskCommentedOut => 'Закоментовано';

  @override
  String scheduledTaskSummaryFmt(int enabled, int total) {
    return 'Усього: $total · увімкнено: $enabled';
  }

  @override
  String get scheduledTaskFilterHint => 'Фільтр завдань';

  @override
  String get scheduledTaskPreserved => 'Збережені рядки';

  @override
  String get scheduledTaskRaw => 'Необроблений crontab';

  @override
  String get scheduledTaskEnableNow => 'Увімкнути зараз';

  @override
  String get scheduledTaskEnableNowTip =>
      'Якщо вимкнено, рядок записується як коментар.';

  @override
  String scheduledTaskEmptyFmt(String user) {
    return 'У користувача $user немає запланованих завдань. Додані тут завдання записуються до crontab цього облікового запису.';
  }

  @override
  String get scheduledTaskFieldMinute => 'Хвилина';

  @override
  String get scheduledTaskFieldHour => 'Година';

  @override
  String get scheduledTaskFieldDayOfMonth => 'День місяця';

  @override
  String get scheduledTaskFieldMonth => 'Місяць';

  @override
  String get scheduledTaskFieldDayOfWeek => 'День тижня';

  @override
  String get cronErrScheduleEmpty => 'Укажіть розклад.';

  @override
  String get cronErrCommandEmpty => 'Укажіть команду.';

  @override
  String get cronErrLineBreak =>
      'Рядок crontab не може містити перенесення рядків.';

  @override
  String get cronErrMacro =>
      'Макрос має складатися з одного слова, наприклад @reboot.';

  @override
  String get cronErrFieldCount =>
      'Розклад cron має містити п’ять полів або макрос, наприклад @reboot.';

  @override
  String get cronAtBoot => 'Під час завантаження';

  @override
  String get cronEveryMin => 'Щохвилини';

  @override
  String cronEveryMinsFmt(int minutes) {
    return 'Кожні $minutes хв.';
  }

  @override
  String cronHourlyAtFmt(String minute) {
    return 'Щогодини, на хвилині $minute';
  }

  @override
  String cronEveryHoursFmt(int hours) {
    return 'Кожні $hours год.';
  }

  @override
  String cronEveryHoursAtFmt(int hours, String minute) {
    return 'Кожні $hours год, на хвилині $minute';
  }

  @override
  String cronDailyAtFmt(String time) {
    return 'Щодня о $time';
  }

  @override
  String cronWeekdaysAtFmt(String time) {
    return 'У будні о $time';
  }

  @override
  String cronWeekdayAtFmt(String day, String time) {
    return 'Щоразу в $day о $time';
  }

  @override
  String cronMonthlyAtFmt(int day, String time) {
    return '$day-го числа кожного місяця о $time';
  }

  @override
  String get monitorSettings => 'Налаштування Monitor';

  @override
  String get monitorAgentDefault => 'Типове значення Monitor';

  @override
  String get monitorNeedsRestart => 'Набуде чинності після перезапуску Monitor';

  @override
  String get monitorCollection => 'Збір';

  @override
  String get extendedInterval => 'Інтервал розширеного циклу';

  @override
  String get idlePause => 'Призупиняти, якщо ніхто не стежить';

  @override
  String get idlePauseTip =>
      'У розширеному циклі запускаються smartctl, sensors і amd-smi. Якщо призупиняти його, коли жоден клієнт не запитує дані, диск не прокидатиметься без потреби.';

  @override
  String get idlePauseThreshold => 'Простій через';

  @override
  String get monitorAlerts => 'Сповіщення';

  @override
  String get monitoringRules => 'Правила сповіщень';

  @override
  String get ruleMonitorType => 'Метрика';

  @override
  String get ruleThreshold => 'Поріг';

  @override
  String get ruleMatcher => 'Зіставлення';

  @override
  String get ruleTip =>
      'Метрика: cpu / memory / swap / disk / network / temperature. Фільтр: cpu0 для одного ядра, used / free / avail для пам’яті, rx / tx для мережі; для диска й температури він ігнорується. Поріг: оператор порівняння та значення, наприклад >=80%, >=70c або >10m/s.';

  @override
  String get pushChannels => 'Канали сповіщень';

  @override
  String get pushType => 'Тип';

  @override
  String get pushRate => 'Обмеження частоти';

  @override
  String get pushHeaders => 'Заголовки';

  @override
  String get pushSecretSet => 'Задано на Monitor; не показується.';

  @override
  String get pushSecretKeep => 'Залиште порожнім, щоб зберегти';

  @override
  String get pushTestTip =>
      'Надсилає одне сповіщення через канал із поточними налаштуваннями, незалежно від того, збережено їх чи ні.';

  @override
  String get pushTestSent => 'Канал прийняв сповіщення';

  @override
  String get pushTestFailed => 'Канал відхилив сповіщення';

  @override
  String get pushTestMessage => 'Тестове сповіщення від ServerBox Monitor';

  @override
  String get pushUnknownType =>
      'У цього Monitor немає відправника для цього типу каналу, тому налаштування не показуються. Видаліть його тут або змініть у config.toml цього Monitor.';

  @override
  String get pushJsonInvalid => 'не є припустимим JSON';

  @override
  String get dataRetention => 'Зберігання даних';

  @override
  String get dataRetentionTip =>
      'Якщо вимкнути цей параметр, Monitor ніколи нічого не видаляє, і його база зростає без обмежень.';

  @override
  String get retentionMetrics => 'Зберігати метрики';

  @override
  String get retentionAlerts => 'Зберігати сповіщення';

  @override
  String get retentionCleanup => 'Запускати очищення кожні';

  @override
  String get retentionMaxDbSize => 'Обмеження розміру бази даних';

  @override
  String get corsOrigins => 'Дозволені джерела CORS';

  @override
  String get corsOriginsTip =>
      'Джерела, з яких вебпанель у браузері може звертатися до цього Monitor. Порожнє значення дозволяє лише запити з того самого джерела.';

  @override
  String get monitorNoRemoteAccess =>
      'Цей Monitor через незашифрований HTTP відхиляє все, крім моніторингу. Підключіться через HTTPS або дозвольте HTTP і в Monitor, і в цьому застосунку.';

  @override
  String get monitorAgentTooOld =>
      'Цей Monitor старіший, ніж підтримує ця версія ServerBox. Оновіть Monitor на сервері.';

  @override
  String get monitorClientTooOld =>
      'Цей Monitor більше не підтримує цю версію ServerBox. Оновіть застосунок.';

  @override
  String get alerts => 'Сповіщення';

  @override
  String get online => 'онлайн';

  @override
  String get densityCards => 'Картки';

  @override
  String get densityRows => 'Рядки';

  @override
  String get densityGrid => 'Сітка';

  @override
  String get statusLayoutStyle => 'Стиль макета';

  @override
  String get layoutStyleBento => 'Bento';

  @override
  String get layoutStyleCrisp => 'Crisp';

  @override
  String get connect => 'Підключити';

  @override
  String get disconnect => 'Відключити';

  @override
  String get searchServerTip =>
      'Шукає назви й адреси — два поля, які редактор запитує першими.';

  @override
  String get addServerTip =>
      'Заповніть одне поле, відскануйте QR-код або імпортуйте файл, яким хтось поділився.';

  @override
  String get move => 'Перемістити';

  @override
  String get moveToTop => 'На початок';

  @override
  String get moveToBottom => 'У кінець';

  @override
  String get groupByTag => 'Групувати за тегом';

  @override
  String get connecting => 'Підключення…';

  @override
  String get authShort => 'Автор.';

  @override
  String get remoteDesktopFitToWindow => 'За розміром вікна';

  @override
  String get remoteDesktopActualSize => 'Фактичний розмір';

  @override
  String get remoteDesktopZoom => 'Масштаб';

  @override
  String get remoteDesktopViewOnly => 'Лише перегляд';

  @override
  String get remoteDesktopDisableViewOnly => 'Вимкнути режим перегляду';

  @override
  String get remoteDesktopSendClipboardText =>
      'Надіслати текст із буфера обміну';

  @override
  String get remoteDesktopShowKeyboard => 'Показати клавіатуру';

  @override
  String get remoteDesktopMoreControls => 'Інші елементи керування';

  @override
  String get remoteDesktopUseDirectPointer =>
      'Використовувати прямий вказівник';

  @override
  String get remoteDesktopUseTouchpadPointer =>
      'Використовувати вказівник тачпада';

  @override
  String get remoteDesktopSendCtrlAltDelete => 'Надіслати Ctrl+Alt+Delete';

  @override
  String get remoteDesktopReconnect => 'Перепідключитися';

  @override
  String get remoteDesktopFullScreen => 'На весь екран';

  @override
  String get remoteDesktopExitFullScreen => 'Вийти з повноекранного режиму';

  @override
  String get remoteDesktopCloseSession => 'Закрити сеанс';

  @override
  String get remoteDesktopConnected => 'Підключено';

  @override
  String get remoteDesktopConnecting => 'Підключення';

  @override
  String get remoteDesktopReconnecting => 'Повторне підключення';

  @override
  String get remoteDesktopDisconnected => 'Відключено';

  @override
  String get remoteDesktopGuideTouch => 'Тачпад';

  @override
  String get remoteDesktopGuideTouchTip =>
      'Один палець рухає вказівник як тачпад, дотик — клік. Дотик двома пальцями — правий клік, перетягування двома — прокручування, щипок — масштаб. Торкніться двічі й не відпускайте палець, щоб перетягувати.';

  @override
  String get remoteDesktopGuideKeyboardTip =>
      'Відкриває екранну клавіатуру. Введений текст надсилається на віддалений робочий стіл.';

  @override
  String get remoteDesktopGuideViewOnlyTip =>
      'Припиняє надсилання вказівника й клавіш, щоб дивитися без випадкових кліків.';

  @override
  String get remoteDesktopGuideMoreTip =>
      'Тут є Ctrl+Alt+Delete, повторне підключення та елементи, що не вмістилися на панелі. За наявності місця повноекранний режим винесено окремою кнопкою на панель.';

  @override
  String get remoteDesktopVncClipboardLatin1Only =>
      'Буфер обміну VNC підтримує лише текст у кодуванні Latin-1.';

  @override
  String get remoteDesktopAddProfile => 'Додати профіль';

  @override
  String get remoteDesktopNoProfiles =>
      'Немає профілів віддаленого робочого стола';

  @override
  String get remoteDesktopAdd => 'Додати віддалений робочий стіл';

  @override
  String get remoteDesktopEdit => 'Редагувати віддалений робочий стіл';

  @override
  String get remoteDesktopDomain => 'Домен (необов\'язково)';

  @override
  String get remoteDesktopPassword => 'Пароль (необов\'язково)';

  @override
  String get remoteDesktopSavePassword => 'Зберегти пароль';

  @override
  String get remoteDesktopSavePasswordTip =>
      'Зберігається в зашифрованій базі даних. Резервні копії містять збережені паролі й завжди зашифровані.';

  @override
  String get remoteDesktopShareSession => 'Поділитися сеансом';

  @override
  String get remoteDesktopProtocol => 'Протокол';

  @override
  String get remoteDesktopUniqueName =>
      'Імена профілів мають бути унікальними для цього сервера.';

  @override
  String get remoteDesktopNameRequired => 'Введіть ім\'я профілю.';

  @override
  String get remoteDesktopHostRequired => 'Введіть цільовий хост.';

  @override
  String get remoteDesktopPortRequired => 'Введіть дійсний порт.';

  @override
  String get remoteDesktopUsernameRequired => 'Введіть ім\'я користувача RDP.';

  @override
  String get remoteDesktopNameInvalid =>
      'Назва профілю — не більше 64 символів, без перенесень рядка.';

  @override
  String get remoteDesktopHostInvalid =>
      'Цільовий хост не може містити пробілів або перенесень рядка.';

  @override
  String get remoteDesktopProtocolInvalid => 'Непідтримуваний протокол.';

  @override
  String get remoteDesktopCredentialInvalid =>
      'Імʼя користувача й домен — не більше 256 символів, без перенесень рядка.';

  @override
  String get remoteDesktopVncPasswordHint =>
      'Класичний VNC використовує лише перші 8 символів';

  @override
  String get remoteDesktopVncPasswordAscii =>
      'Класичні паролі VNC можуть містити лише символи ASCII.';

  @override
  String get remoteDesktopCertificateRequired =>
      'Потрібне підтвердження сертифіката';

  @override
  String get remoteDesktopWaiting => 'Очікування робочого стола…';

  @override
  String get remoteDesktopFailStandardRdpSecurityOnly =>
      'Сервер пропонує лише Standard RDP Security (RC4), яка не підтримується. У xrdp.ini встановіть security_layer=tls (або negotiate) і переконайтеся, що xrdp може прочитати свій TLS-сертифікат.';

  @override
  String get remoteDesktopFailServerCertificateMissing =>
      'На сервері немає TLS-сертифіката. Установіть його на сервері; для xrdp задайте certificate і key_file у xrdp.ini.';

  @override
  String get remoteDesktopFailClientCertificateRequired =>
      'Сервер вимагає клієнтський сертифікат (вхід за смарт-карткою), що не підтримується.';

  @override
  String get remoteDesktopFailWrongCredentials =>
      'Неправильне ім\'я користувача або пароль.';

  @override
  String get remoteDesktopFailAccountLockedOut =>
      'Обліковий запис заблоковано. Спробуйте пізніше або попросіть адміністратора розблокувати його.';

  @override
  String get remoteDesktopFailAccountDisabled => 'Обліковий запис вимкнено.';

  @override
  String get remoteDesktopFailAccountExpired =>
      'Термін дії облікового запису минув.';

  @override
  String get remoteDesktopFailPasswordExpired =>
      'Термін дії пароля минув, або його потрібно змінити. Спочатку змініть його на сервері.';

  @override
  String get remoteDesktopFailLogonRestricted =>
      'Обліковому запису заборонено вхід у цей час або з цього пристрою, або його порожній пароль не дозволено для віддаленого входу.';

  @override
  String get remoteDesktopFailRemoteLogonDenied =>
      'Обліковому запису не дозволено вхід через віддалений робочий стіл. Додайте його до групи Remote Desktop Users на сервері.';

  @override
  String get remoteDesktopFailFreshCredentialsRequired =>
      'Сервер не приймає збережені облікові дані. Введіть пароль ще раз.';

  @override
  String get remoteDesktopFailIdleTimeout =>
      'Сеанс від\'єднано після ліміту простою сервера.';

  @override
  String get remoteDesktopFailSessionTimeLimit =>
      'Сеанс досяг ліміту часу сервера.';

  @override
  String get remoteDesktopFailReplacedByOtherConnection =>
      'Цей сеанс перехопило інше підключення.';

  @override
  String get remoteDesktopFailDisconnectedOnServer =>
      'Сеанс від\'єднано на сервері.';

  @override
  String get remoteDesktopFailLoggedOffByAdministrator =>
      'Адміністратор завершив сеанс.';

  @override
  String get remoteDesktopFailLoggedOff => 'Виконано вихід із сеансу.';

  @override
  String get remoteDesktopFailServerShutdown => 'Сервер вимикається.';

  @override
  String get remoteDesktopFailServerReboot => 'Сервер перезавантажується.';

  @override
  String get remoteDesktopFailServerDeniedConnection =>
      'Сервер відхилив підключення.';

  @override
  String get remoteDesktopFailLicensingFailed =>
      'Помилка ліцензування віддалених робочих столів на сервері. Перевірте сервер ліцензування та клієнтські ліцензії (CAL).';

  @override
  String get remoteDesktopFailVncSecurityUnsupported =>
      'VNC-сервер не пропонує підтримуваних типів безпеки; підтримуються лише пароль VNC або без захисту. Для TigerVNC задайте SecurityTypes=VncAuth.';

  @override
  String get remoteDesktopFailPasswordRequired => 'VNC-сервер вимагає пароль.';

  @override
  String get tcpTargetUnreachable =>
      'Сервер не зміг підключитися до цієї адреси. Перевірте, що служба запущена й слухає цей порт.';

  @override
  String get sshTcpForwardingProhibited =>
      'SSH-сервер відмовився переадресувати це підключення. Перевірте AllowTcpForwarding і PermitOpen у його sshd_config, а також параметри no-port-forwarding або permitopen у ключа в authorized_keys.';

  @override
  String get monitorRelayForbidden =>
      'Monitor відхилив це з’єднання: його пароль змінено або він не приймає підключення через незашифрований HTTP. Увійдіть знову або підключіться через HTTPS.';

  @override
  String get remoteDesktopCertificateChanged =>
      'Сертифікат віддаленого робочого стола змінився';

  @override
  String get remoteDesktopTrustCertificate => 'Довіряти сертифікату?';

  @override
  String get remoteDesktopCertificateChangedTip =>
      'Відбиток сертифіката більше не збігається зі збереженим значенням. Перевірте новий відбиток, перш ніж замінювати довіру.';

  @override
  String get remoteDesktopCertificateUnverifiedTip =>
      'Система не змогла перевірити цей сертифікат. Перевірте його відбиток SHA-256, перш ніж продовжити.';

  @override
  String get remoteDesktopReplaceTrust => 'Замінити довіру';

  @override
  String get remoteDesktopTrustReconnect => 'Довіряти й підключитися знову';

  @override
  String get certTrust => 'Довіряти';

  @override
  String remoteDesktopDeleteProfile(String name) {
    return 'Видалити профіль віддаленого робочого стола «$name»?';
  }

  @override
  String remoteDesktopReconnectAttempt(int attempt) {
    return 'Повторне підключення ($attempt/3)…';
  }

  @override
  String remoteDesktopPreviousCertificate(String fingerprint) {
    return 'Раніше довірений відбиток\n$fingerprint';
  }

  @override
  String remoteDesktopCertificateSubject(String subject) {
    return 'Суб\'єкт: $subject';
  }

  @override
  String remoteDesktopCertificateIssuer(String issuer) {
    return 'Видавець: $issuer';
  }

  @override
  String remoteDesktopCertificateValidity(String start, String end) {
    return 'Дійсний: $start – $end';
  }

  @override
  String get pveAuthToken => 'API-токен';

  @override
  String get pveVersionLow =>
      'Ця функція наразі перебуває на стадії тестування та випробувалася лише на PVE 8+. Будь ласка, використовуйте її з обережністю.';

  @override
  String get pveTokenId => 'ID токена';

  @override
  String get pveTokenSecret => 'Секрет токена';

  @override
  String get pveTokenTip =>
      'Створіть його в PVE: Датацентр → Дозволи → API Tokens. Потрібні права VM.Audit, VM.PowerMgmt, VM.Console, VM.Snapshot, VM.Snapshot.Rollback, Datastore.Audit і Sys.Audit на шляхах, які треба показати; якщо ввімкнено розділення привілеїв, надайте їх самому токену.';

  @override
  String pveTokenNoPrivileges(String account, String command) {
    return 'Токену $account нічого не видно на цьому хості. Токен із розділенням привілеїв не успадковує права користувача; надайте їх на хості PVE:\n$command\nабо зніміть для токена позначку «Privilege Separation».';
  }

  @override
  String pveUserNoPrivileges(String account, String command) {
    return '$account нічого не видно на цьому хості. Надайте права на хості PVE:\n$command';
  }

  @override
  String get pveTokenIdInvalid =>
      'ID токена має мати вигляд user@realm!tokenid';

  @override
  String get pvePasswordAuthTip =>
      'Вхід виконується від імені користувача SSH у realm PAM з паролем SSH, а якщо SSH використовує ключ — з паролем PVE нижче. За потреби запитується код двофакторної автентифікації.';

  @override
  String get pveCertUnpinned =>
      'Ще нічого не підтверджено. Якщо сертифікат не підписаний довіреним CA, під час наступного підключення його буде показано для підтвердження.';

  @override
  String get pveCertForget => 'Забути сертифікат';

  @override
  String get pveCertForgetTip =>
      'Під час наступного підключення сертифікат PVE знову буде показано для підтвердження.';

  @override
  String get virtualization => 'Віртуалізація';

  @override
  String get virtGuests => 'Віртуальні машини';

  @override
  String get virtHosts => 'Хости';

  @override
  String get virtCheckServer => 'Перевірити цей сервер';

  @override
  String get virtCheckAll => 'Перевірити всі сервери';

  @override
  String get virtProbeNotChecked => 'Ще не перевірено';

  @override
  String get virtProbeAbsent => 'Не хост';

  @override
  String virtProbeContainer(String kind) {
    return 'Контейнер $kind';
  }

  @override
  String get virtProbeContainerTip =>
      'Цей сервер працює в контейнері, тобто це гість, а не хост. Керувати ним потрібно з хоста, на якому він запущений.';

  @override
  String get virtProbePve => 'PVE, не налаштовано';

  @override
  String virtPveSetupTip(String version) {
    return 'На цьому сервері працює $version. Вкажіть доступ до API в налаштуваннях сервера (рекомендовано API-токен), щоб керувати тут його віртуальними машинами й контейнерами.';
  }

  @override
  String get virtNoHosts => 'Немає хостів віртуалізації';

  @override
  String get virtNoHostsTip =>
      'Сервер із Proxmox VE та вказаним доступом до API є хостом, як і сервер, на якому відповідає virsh. Інші сервери можна перевірити в перемикачі хостів.';

  @override
  String get virtNoGuests => 'Немає віртуальних машин або контейнерів';

  @override
  String get virtPaused => 'Призупинено';

  @override
  String get virtStarting => 'Запуск…';

  @override
  String get virtStopping => 'Зупинка…';

  @override
  String get virtRebooting => 'Перезавантаження…';

  @override
  String get virtMigrating => 'Міграція…';

  @override
  String get virtBackingUp => 'Резервне копіювання…';

  @override
  String get virtResume => 'Відновити';

  @override
  String get virtOverview => 'Огляд';

  @override
  String get virtConsole => 'Консоль';

  @override
  String get virtConsoleNone =>
      'Для цієї гостьової системи консоль не налаштовано';

  @override
  String get virtConsoleGraphical => 'Графічна';

  @override
  String get virtVncPasswordNeeded => 'Цей дисплей вимагає пароль';

  @override
  String get virtConsoleSerialTip =>
      'Відкриває послідовну консоль гостя через virsh на хості. «Від\'єднати» або Ctrl+] повертає до оболонки хоста.';

  @override
  String virtConsoleVia(String transport) {
    return 'через $transport';
  }

  @override
  String get virtConsoleEnterTip => 'Немає виводу? Натисніть Enter';

  @override
  String virtConsoleAutoEnter(int seconds) {
    String _temp0 = intl.Intl.pluralLogic(
      seconds,
      locale: localeName,
      other: '$seconds секунд',
      few: '$seconds секунди',
      one: '$seconds секунду',
    );
    return 'Enter буде натиснуто через $_temp0, щоб показати запрошення';
  }

  @override
  String get virtConsoleEnterNow => 'Зараз';

  @override
  String get virtOffTip =>
      'Запустіть, щоб бачити тут ЦП, пам\'ять, диск і мережу в реальному часі.';

  @override
  String get virtAllocated => 'Виділено';

  @override
  String virtRunningCount(int running, int total) {
    return '$running працюють · усього $total';
  }

  @override
  String get virtTemplate => 'Шаблон';

  @override
  String get virtAutostart => 'Запускається разом із хостом';

  @override
  String get virtErrUnreachable => 'Не вдалося зв\'язатися з цим хостом';

  @override
  String get virtErrNotConfigured => 'Налаштування PVE цього сервера неповні';

  @override
  String get virtErrNotConfiguredTip =>
      'Перевірте адресу, а також пароль або API-токен у налаштуваннях сервера.';

  @override
  String get virtErrAuthFailed => 'Хост відхилив вхід';

  @override
  String get virtErrCertUnconfirmed => 'Підтвердьте сертифікат хоста';

  @override
  String get virtErrCertChanged => 'Сертифікат хоста змінився';

  @override
  String get virtErrRelayNotGranted =>
      'Monitor не відкриває TCP-підключення із сервера через це з’єднання.';

  @override
  String get virtErrExecNotGranted => 'Monitor не виконує команди';

  @override
  String get virtErrNotInstalled => 'virsh не встановлено на цьому сервері';

  @override
  String get virtErrServerRemoved => 'Цей сервер більше не існує';

  @override
  String get virtErrSudoRequired =>
      'Для доступу до libvirt sudo потребує пароль';

  @override
  String get virtErrSudoRejected => 'sudo відхилив пароль';

  @override
  String get virtErrInvalidResponse => 'Хост відповів у неочікуваному вигляді';

  @override
  String get virtErrActionFailed => 'Хост відхилив дію';

  @override
  String get remoteSessionIdleTimeout => 'Закривати після виходу';

  @override
  String get remoteSessionIdleTimeoutTip =>
      'Після виходу з віддаленого робочого столу або консолі VM з’єднання залишається активним певний час. Перед закриттям з’явиться сповіщення; протягом 10 секунд можна залишити його відкритим.';

  @override
  String get remoteSessionKeepAlive => 'Не закривати';

  @override
  String get remoteSessionClosedAway => 'Закрито через бездіяльність';

  @override
  String remoteSessionClosingIn(int seconds) {
    return 'Закриється через $seconds с';
  }

  @override
  String get virtSnapshots => 'Знімки';

  @override
  String get virtSnapshotCreate => 'Зробити знімок';

  @override
  String get virtSnapshotNone => 'Знімків поки немає';

  @override
  String get virtSnapshotWithMemory => 'Диски і пам\'ять';

  @override
  String get virtSnapshotDiskOnly => 'Лише диски';

  @override
  String get virtSnapshotParent => 'Батьківський';

  @override
  String get virtSnapshotRevert => 'Відкотити';

  @override
  String get virtSnapshotMemory => 'Включити пам\'ять';

  @override
  String get virtSnapshotMemoryTip =>
      'Після відкату гість продовжить роботу з цього моменту.';

  @override
  String get virtSnapshotMemoryAlways =>
      'Тут знімок запущеного гостя завжди містить пам\'ять.';

  @override
  String get virtSnapshotMemoryOff =>
      'Гість не запущений, тому зберігаються лише диски.';

  @override
  String get virtSnapshotNameInvalid =>
      'Спочатку літера, далі літери, цифри, - або _; від 2 до 40 символів.';

  @override
  String get virtSnapshotNameTaken => 'Знімок із такою назвою вже існує.';

  @override
  String get virtSnapshotRevertTip =>
      'Відкат скасує всі зміни, зроблені після знімка.';

  @override
  String virtSnapshotRevertAsk(String guest, String snapshot) {
    return 'Відкотити $guest до $snapshot? Усі зміни після нього буде втрачено.';
  }

  @override
  String virtSnapshotRevertStops(String guest) {
    return 'У цьому знімку немає пам\'яті: $guest буде зупинено.';
  }

  @override
  String get virtSnapshotStartAfter => 'Запустити після';

  @override
  String get virtVolumes => 'Томи';

  @override
  String get virtNoPools => 'Немає пулів сховища';

  @override
  String get virtNoNetworks => 'Немає мереж';

  @override
  String get virtPoolInactive =>
      'Пул не активний, тому його томи не можна перелічити.';

  @override
  String get virtShared => 'Спільний для вузлів';

  @override
  String get virtBackingFile => 'Базовий файл';

  @override
  String get virtNetIsolated => 'Ізольована';

  @override
  String get virtNetBridged => 'Міст';

  @override
  String get virtNetRouted => 'Маршрутизована';

  @override
  String get virtBridge => 'Міст';

  @override
  String get virtPorts => 'Порти';

  @override
  String get virtAttachedGuests => 'Гості в ній';

  @override
  String get virtNoAttachedGuests => 'Гостей немає';

  @override
  String get virtCreateVm => 'Нова віртуальна машина';

  @override
  String get virtCreateLxc => 'Новий контейнер';

  @override
  String get virtCreateGuest => 'Нова віртуальна машина або контейнер';

  @override
  String get virtKindVm => 'Віртуальна машина';

  @override
  String get virtKindLxc => 'Контейнер';

  @override
  String get virtHostname => 'Ім\'я хоста';

  @override
  String get virtInstallMedia => 'Інсталяційний носій';

  @override
  String get virtNoIsos => 'На цьому хості немає ISO-образів';

  @override
  String get virtNoTemplates =>
      'На цьому хості немає шаблонів контейнерів. Завантажити шаблон можна в розділі «Шаблони CT» сховища в PVE.';

  @override
  String get virtNoDiskStorage =>
      'На цьому хості немає сховища для нового диска';

  @override
  String get virtStartAfterCreate => 'Запустити після створення';

  @override
  String get virtUnprivileged => 'Непривілейований контейнер';

  @override
  String get virtUnprivilegedTip =>
      'Його root — звичайний користувач на хості.';

  @override
  String get virtSshKeys => 'Відкриті ключі SSH';

  @override
  String get virtCredentialsTip => 'Пароль root, ключі SSH або обидва.';

  @override
  String virtCreated(String name) {
    return '$name створено';
  }

  @override
  String virtCreatedNotStarted(String name) {
    return '$name створено, але він не запустився';
  }

  @override
  String get virtErrExists => 'Гість або диск із такою назвою вже існує';

  @override
  String get virtCreateNameInvalidLibvirt =>
      'Літери, цифри, ., _ і -, починаючи з літери або цифри; до 63 символів.';

  @override
  String get virtCreateNameInvalidPve =>
      'Літери, цифри і -, частини розділені крапками; до 63 символів.';

  @override
  String get virtCreateNameTaken => 'Гість із такою назвою вже є.';

  @override
  String get virtCreateVmidTaken => 'Цей VMID зайнятий.';

  @override
  String get virtCreateCoresInvalid => 'Більше ядер, ніж дозволяє цей хост.';

  @override
  String get virtCreateMemoryInvalid => 'Недостатньо вільної пам’яті.';

  @override
  String get virtCreateStorageMissing => 'Виберіть місце для зберігання диска.';

  @override
  String get virtCreateDiskInvalid => 'Від 1 ГіБ до 64 ТіБ.';

  @override
  String get virtCreateTemplateMissing => 'Виберіть шаблон.';

  @override
  String get virtCreateCredentialsMissing =>
      'Задайте пароль root або відкритий SSH-ключ.';

  @override
  String virtCreatePasswordShort(int min) {
    return 'Щонайменше $min символів.';
  }

  @override
  String get virtCreateSshKeysInvalid =>
      'Один відкритий ключ OpenSSH на рядок.';

  @override
  String get virtDeleteDisks => 'Видалити і його диски';

  @override
  String get virtDeleteDisksPve =>
      'Його диски видаляються разом із ним; інсталяційний носій залишиться.';

  @override
  String virtDeleted(String name) {
    return '$name видалено';
  }

  @override
  String get pveTokenTipCreate =>
      'Для створення й видалення гостей також потрібні VM.Allocate, VM.Config.*, Datastore.AllocateSpace і SDN.Use.';

  @override
  String get pveTokenTipHardware =>
      'Для зміни обладнання потрібні VM.Config.CPU, VM.Config.Memory, VM.Config.Disk, VM.Config.CDROM, VM.Config.Network і VM.Config.Options; для нових дисків та інтерфейсів також Datastore.AllocateSpace і SDN.Use. Для відеокарти та пристроїв USB і PCI потрібна також VM.Config.HWType; для пристрою через зіставлення ресурсів потрібна Mapping.Use на ньому, а для списку зіставлень — Mapping.Audit.';

  @override
  String get pveTokenTipBackup =>
      'Клонування потребує VM.Clone, резервне копіювання та відновлення — VM.Backup, перетворення на шаблон — VM.Allocate; завданням резервного копіювання потрібні ще Sys.Audit для читання та Sys.Modify на / для створення, зміни й видалення, а також Datastore.AllocateSpace там, куди потрапляє копія або резервна копія.';

  @override
  String get virtErrConflict => 'Змінено деінде';

  @override
  String get virtErrConflictTip =>
      'Хтось змінив цю конфігурацію після того, як її було прочитано тут, тому нічого не змінено. Її прочитано знову: повторіть зміну, якщо вона ще потрібна.';

  @override
  String get virtHardware => 'Обладнання';

  @override
  String get virtHwAddDisk => 'Додати диск';

  @override
  String get virtHwAddMount => 'Додати точку монтування';

  @override
  String get virtHwAddNic => 'Додати мережевий інтерфейс';

  @override
  String get virtHwAppliesOnRestart =>
      'Збережено. Набуде чинності під час наступного запуску.';

  @override
  String get virtHwAutostart => 'Запускати разом із хостом';

  @override
  String get virtHwAutostartPve => 'onboot · запуск у порядку VMID';

  @override
  String get virtHwBalloonLibvirt => 'Поточна пам\'ять';

  @override
  String get virtHwBalloonNote =>
      'Дозволяє хосту забирати вільну пам\'ять гостя за нестачі пам\'яті';

  @override
  String get virtHwBoot => 'Завантаження';

  @override
  String get virtHwBootOrder => 'Порядок завантаження';

  @override
  String get virtHwBootTip =>
      'Стрілки змінюють порядок; натискання вмикає чи вимикає завантаження з пристрою.';

  @override
  String get virtHwCdrom => 'CD-ROM';

  @override
  String get virtHwConfigFile => 'Файл конфігурації';

  @override
  String get virtHwCores => 'Ядра';

  @override
  String get virtHwCpuTypeDefault => 'Типово';

  @override
  String get virtHwDeleteVolume => 'Також видалити його том';

  @override
  String get virtHwDetach => 'Від\'єднати';

  @override
  String get virtHwDiskHotplug =>
      'Гаряче підключення: можна додати під час роботи';

  @override
  String get virtHwDisksLxc => 'Кореневий диск і точки монтування';

  @override
  String get virtHwEject => 'Вийняти';

  @override
  String get virtHwEmpty => 'Без носія';

  @override
  String get virtHwFirewall => 'Брандмауер';

  @override
  String virtHwFree(String size) {
    return 'вільно $size';
  }

  @override
  String get virtHwGrow => 'Збільшити';

  @override
  String get virtHwGrowNote => 'Диск можна лише збільшити.';

  @override
  String get virtHwGrowNoteRunning =>
      'Диск можна лише збільшити. Після збільшення на ходу розділ треба розширити всередині гостя.';

  @override
  String get virtHwGuestUsed => 'Використовує гість';

  @override
  String virtHwHostCpus(int threads, int allocated) {
    return 'Хост $threads потоків · виділено $allocated';
  }

  @override
  String virtHwHostMem(String total, String allocated) {
    return 'Хост $total · виділено $allocated';
  }

  @override
  String get virtHwHotplugNow => 'Гаряче підключення: одразу набуває чинності.';

  @override
  String get virtHwIssueBootEmpty => 'Позначте принаймні один пристрій';

  @override
  String virtHwIssueCpuCount(int max) {
    return 'Загалом від 1 до $max vCPU';
  }

  @override
  String get virtHwIssueCpuOnline =>
      'Активні vCPU: від 1 до загальної кількості';

  @override
  String get virtHwIssueDiskShrink =>
      'Більше за поточний: диски лише збільшуються';

  @override
  String get virtHwIssueDiskSize => 'Від 1 до 65536 ГіБ';

  @override
  String virtHwIssueMemory(int min, int max) {
    return 'Від $min до $max МіБ';
  }

  @override
  String get virtHwIssueMemoryMin => 'Не більше за пам\'ять';

  @override
  String get virtHwIssueMountPoint => 'Абсолютний шлях, наприклад /data';

  @override
  String get virtHwIssueStorageSpace => 'Більше, ніж вільно у сховищі';

  @override
  String get virtHwLater => 'Набуде чинності після перезапуску';

  @override
  String get virtHwLess => 'Менше';

  @override
  String get virtHwLinkDown => 'Від\'єднано';

  @override
  String get virtHwLinkNote =>
      'Вимкнено — гість бачить від\'єднаний кабель; перезапуск не потрібен';

  @override
  String get virtHwLinkUp => 'Під\'єднано';

  @override
  String get virtHwMac => 'MAC-адреса';

  @override
  String get virtHwModel => 'Модель';

  @override
  String get virtHwMore => 'Більше';

  @override
  String get virtHwMountFromPool =>
      'Точки монтування виділяються прямо зі сховища';

  @override
  String get virtHwMountPoint => 'Точка монтування';

  @override
  String get virtHwMoveDown => 'Вниз';

  @override
  String get virtHwMoveUp => 'Вгору';

  @override
  String get virtHwNewDisk => 'Новий диск';

  @override
  String get virtHwNewMount => 'Нова точка монтування';

  @override
  String get virtHwNewNic => 'Новий мережевий інтерфейс';

  @override
  String get virtHwNicHotplug => 'Інтерфейси virtio підключаються на ходу';

  @override
  String get virtHwNics => 'Мережеві інтерфейси';

  @override
  String get virtHwNoMedia => 'Немає носія';

  @override
  String get virtHwNoNetworks => 'Тут немає мереж або мостів';

  @override
  String get virtHwNoStorage => 'Тут немає сховища для дисків';

  @override
  String get virtHwOnline => 'Активні vCPU';

  @override
  String get virtHwPendingBanner =>
      'Частина змін обладнання набуде чинності після перезапуску';

  @override
  String get virtHwPickNet => 'Виберіть мережу';

  @override
  String get virtHwPickPool => 'Виберіть сховище й розмір';

  @override
  String get virtHwProcessor => 'Процесор';

  @override
  String get virtHwRemove => 'Вилучити';

  @override
  String get virtHwRemoveCdrom => 'Вилучити CD-ROM';

  @override
  String virtHwRemoveDiskAsk(String disk, String guest) {
    return 'Вилучити $disk з $guest?';
  }

  @override
  String virtHwRemoveNicAsk(String nic, String guest) {
    return 'Вилучити $nic з $guest?';
  }

  @override
  String get virtHwResources => 'Ресурси';

  @override
  String get virtHwRestartNow => 'Перезапустити';

  @override
  String get virtHwRevert => 'Скасувати';

  @override
  String get virtHwRevertAll => 'Скасувати все';

  @override
  String get virtSetRenameStopped =>
      'Вимкніть гостя, щоб перейменувати: libvirt перейменовує лише гостя, що не працює.';

  @override
  String virtSetIssueDescription(int max) {
    return 'Не більше $max байтів (UTF-8), без керувальних символів.';
  }

  @override
  String get virtSetManualStart => 'Запуск вручну';

  @override
  String get virtSetProtection => 'Захист';

  @override
  String get virtSetProtectionNote =>
      'Забороняє видаляти гостя й змінювати його диски';

  @override
  String get virtSetIrreversible => 'Не можна скасувати';

  @override
  String get virtSetDeleteStopFirst => 'Вимкніть його перед видаленням.';

  @override
  String get virtSetDeleteProtected =>
      'Увімкнено захист: спершу вимкніть його в розділі «Загальні».';

  @override
  String get virtSetDeleteAgain => 'Натисніть ще раз для підтвердження';

  @override
  String virtSetDeleteConfirm(String name) {
    return 'Видалити $name';
  }

  @override
  String get virtSetDeleteVm => 'Видалити віртуальну машину';

  @override
  String get virtSetDeleteLxc => 'Видалити контейнер';

  @override
  String get virtHwSockets => 'Сокети';

  @override
  String get virtHwSource => 'Джерело';

  @override
  String get virtHwSwap => 'Підкачка';

  @override
  String get virtHwTopology => 'Сокети × ядра';

  @override
  String virtHwTopologyValue(int sockets, int cores, int threads) {
    return '$sockets сокет. × $cores ядер × $threads пот.';
  }

  @override
  String virtHwTotal(String size) {
    return 'усього $size';
  }

  @override
  String get virtHwVolumeKept =>
      'Конфігурацію диска видалено, але запущена VM іще використовує його, тому том збережено. Його буде від’єднано під час наступного запуску VM.';

  @override
  String get virtHwBus => 'Шина';

  @override
  String get virtHwCache => 'Кеш';

  @override
  String get virtHwBusStopped => 'Шину можна змінити лише в зупиненого гостя.';

  @override
  String get virtHwMacGenerate => 'Згенерувати';

  @override
  String get virtHwIssueMac =>
      'Потрібна одноадресна MAC-адреса, наприклад 52:54:00:12:34:56';

  @override
  String get virtHwIssueStopFirst => 'Спочатку зупиніть гостя';

  @override
  String get virtHwIssueStorageMissing => 'Спочатку виберіть сховище';

  @override
  String get virtHwIssueDevice => 'Спочатку виберіть пристрій';

  @override
  String get virtHwDevices => 'CD-ROM і прокидання';

  @override
  String get virtHwDevicesEmpty => 'Прокидання USB і PCI, CD-ROM, TPM';

  @override
  String get virtHwAddDevice => 'Додати пристрій';

  @override
  String get virtHwNewDevice => 'Новий пристрій';

  @override
  String get virtHwUsbHotplug => 'Прокидання USB підтримує гаряче підключення.';

  @override
  String get virtHwPci => 'Прокидання PCI';

  @override
  String get virtHwIommuOffTitle => 'У хоста немає IOMMU';

  @override
  String get virtHwIommuOffBody =>
      'Спочатку ввімкніть VT-d або AMD-Vi у BIOS хоста та IOMMU в його ядрі. До того гість із PCI-пристроєм не запуститься.';

  @override
  String get virtHwPciTitle => 'Потрібен IOMMU на хості';

  @override
  String get virtHwPciBody =>
      'Після прокидання хост не зможе використовувати пристрій, а гість — мігрувати на ходу.';

  @override
  String virtHwIommuGroup(int group) {
    return 'Група IOMMU $group';
  }

  @override
  String virtHwIommuShared(int count) {
    return '$count пристроїв в одній групі IOMMU прокидаються разом';
  }

  @override
  String get virtHwNoHostDevices =>
      'На цьому хості немає пристроїв для прокидання';

  @override
  String get virtHwMappingsOnly =>
      'Тут доступні лише зіставлення ресурсів: PVE дозволяє прокидати пристрій напряму лише root@pam, що увійшов за паролем. Створіть зіставлення в Датацентр → Зіставлення ресурсів.';

  @override
  String get virtHwTpmNote => 'Windows 11 потребує TPM 2.0.';

  @override
  String get virtHwDisplay => 'Дисплей';

  @override
  String get virtHwProtocol => 'Протокол';

  @override
  String get virtHwListen => 'Прослуховування';

  @override
  String get virtHwGpu => 'Відеокарта';

  @override
  String get virtHwListenAllTitle => 'Консоль відкрита в мережу';

  @override
  String get virtHwListenAllBody =>
      'Під час прослуховування всіх адрес консоль може відкрити будь-хто, хто досягає хоста. Залиште 127.0.0.1 і підключайтеся через SSH-тунель.';

  @override
  String get virtHwFirmware => 'Прошивка';

  @override
  String get virtHwUefiSub =>
      'OVMF · підтримує Secure Boot, потрібна для Windows 11';

  @override
  String get virtHwBiosSub => 'SeaBIOS · старі системи та диски MBR';

  @override
  String get virtHwSecureBootNote =>
      'Завантажує лише підписані ядра й завантажувачі';

  @override
  String get virtHwFirmwareWarnTitle =>
      'Не змінюйте прошивку встановленої системи';

  @override
  String get virtHwFirmwareWarnBody =>
      'Перемикання між UEFI і BIOS робить встановлену систему незавантажуваною.';

  @override
  String get virtHwFirmwareStopped =>
      'Прошивку можна змінити лише в зупиненого гостя.';

  @override
  String get virtHwSecureBootVars =>
      'Увімкнення або вимкнення Secure Boot створює змінні EFI заново; збережені в них записи завантаження буде втрачено.';

  @override
  String get virtHwEfiStorage => 'Де зберігати змінні EFI';

  @override
  String virtHwSwitchFirmwareAsk(String guest, String firmware) {
    return 'Перемкнути $guest на $firmware?';
  }

  @override
  String get virtCloneName => 'Нове імʼя';

  @override
  String get virtCloneFull => 'Повний клон';

  @override
  String get virtCloneCopyDisks => 'Копіювати вміст дисків';

  @override
  String get virtCloneLinkedNote =>
      'Вимк.: повʼязаний клон, що залежить від дисків шаблону';

  @override
  String get virtCloneFullOnly =>
      'Повʼязаний клон можна зробити лише з шаблону';

  @override
  String get virtCloneEmptyNote => 'Вимк.: нові порожні диски того ж розміру';

  @override
  String get virtCloneStopFirst => 'Перед клонуванням вимкніть її.';

  @override
  String get virtCloneFullShort => 'Повний';

  @override
  String get virtCloneLinkedShort => 'Повʼязаний';

  @override
  String get virtCloneEmptyShort => 'Порожні диски';

  @override
  String get virtCloning => 'Клонування…';

  @override
  String virtCloned(String name) {
    return 'Клоновано як $name';
  }

  @override
  String get virtBackupPlan => 'План';

  @override
  String get virtBackupPlanWhere => 'Датацентр → Резервне копіювання';

  @override
  String get virtBackupNoPlanShort => 'Немає плану';

  @override
  String get virtBackupNoPlan =>
      'Жодне планове завдання резервного копіювання не охоплює цей гостьовий хост.';

  @override
  String get virtBackupKeep => 'Зберігати';

  @override
  String get virtBackupJobDisabled => 'Це завдання вимкнено.';

  @override
  String virtBackupCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count копій',
      few: '$count копії',
      one: '$count копія',
    );
    return '$_temp0';
  }

  @override
  String virtSnapshotCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count знімків',
      few: '$count знімки',
      one: '$count знімок',
    );
    return '$_temp0';
  }

  @override
  String get virtBackupNoStorage =>
      'На цьому вузлі немає сховища для резервних копій.';

  @override
  String get virtBackupLiveTip =>
      'Резервне копіювання запущеної VM у режимі snapshot без зупинки.';

  @override
  String get virtBackupStoppedTip => 'Вимкнений: копіюється як є';

  @override
  String get virtBackupNow => 'Створити копію';

  @override
  String get virtBackupNotes => 'Нотатки';

  @override
  String get virtBackupProtected =>
      'Захищена: її не можна видалити, доки захист не знято в PVE.';

  @override
  String virtBackupVerified(String state) {
    return 'Перевірка: $state';
  }

  @override
  String get virtBackupRestoreOverwrites =>
      'Відновлення перезапише поточні диски';

  @override
  String get virtBackupStopFirst => 'Перед відновленням вимкніть її.';

  @override
  String get virtBackupRestoreAgain =>
      'Диски й конфігурацію гостя буде замінено даними з копії.';

  @override
  String get virtBackupDeleteConfirm => 'Видалити копію';

  @override
  String get virtBackupRestoreNew => 'Відновити як новий';

  @override
  String get virtBackupRestoreConfirm => 'Відновити поверх';

  @override
  String get virtBackupDone => 'Копію створено';

  @override
  String get virtBackupDeleted => 'Копію видалено';

  @override
  String virtBackupRestored(String time) {
    return 'Відновлено з $time';
  }

  @override
  String pveNeedsPrivilege(
    String account,
    String privilege,
    String path,
    String command,
  ) {
    return '$account не має $privilege на $path. Надайте на хості PVE:\n$command';
  }

  @override
  String get virtCanDelete => 'Можна видалити';

  @override
  String get virtInUse => 'Використовується';

  @override
  String get virtOps => 'Дії';

  @override
  String get virtPool => 'Пул зберігання';

  @override
  String get virtPoolNew => 'Новий пул зберігання';

  @override
  String get virtStorageAdd => 'Додати сховище';

  @override
  String virtPoolUsedPct(String pct) {
    return 'Зайнято $pct%';
  }

  @override
  String get virtPoolInUse =>
      'Віртуальна машина використовує том тут, тому пул не можна зупинити чи видалити.';

  @override
  String get virtPoolDelete => 'Видалити пул';

  @override
  String get virtStorageRemove => 'Прибрати сховище';

  @override
  String virtPoolDeleteAsk(String name) {
    return 'Видалити пул $name? Видаляється його визначення; томи лишаються на місці.';
  }

  @override
  String virtStorageRemoveAsk(String name) {
    return 'Прибрати сховище $name з конфігурації PVE? Дані на ньому лишаться.';
  }

  @override
  String virtPoolDeleteKeepsVolumes(int count) {
    return 'Його томи ($count) лишаються на диску.';
  }

  @override
  String get virtPoolDeleteStorage => 'Видалити й каталог (лише якщо порожній)';

  @override
  String virtPoolStopAsk(String name) {
    return 'Зупинити пул $name? До запуску не можна буде переглядати й створювати томи.';
  }

  @override
  String get virtStorageClusterWide =>
      'Це стосується кожного вузла кластера, де є це сховище.';

  @override
  String get virtStorageDisable => 'Вимкнути';

  @override
  String get virtStorageEnable => 'Увімкнути';

  @override
  String virtStorageDisableAsk(String name) {
    return 'Вимкнути сховище $name? ВМ із дисками на ньому не запустяться, доки його знову не ввімкнуть.';
  }

  @override
  String get virtPoolLogicalNote =>
      'Використовується наявна група томів як є; нічого не форматується.';

  @override
  String get virtPoolMountPoint => 'Точка монтування';

  @override
  String get virtPoolSourceNfs => 'Джерело (host:/шлях)';

  @override
  String get virtPoolSourceVg => 'Група томів';

  @override
  String get virtPoolSourceThin => 'Група томів / thin pool';

  @override
  String get virtPoolSourceZfs => 'Пул ZFS';

  @override
  String get virtPoolTypeVg => 'Група томів LVM';

  @override
  String get virtResNameEmpty => 'Введіть назву';

  @override
  String get virtResNotFound => 'Більше немає на цьому хості';

  @override
  String get virtResUnsupported => 'Цей хост цього не підтримує';

  @override
  String get virtResNameInvalid =>
      'Такої назви хост не прийме (літери, цифри, . _ -)';

  @override
  String get virtResSourceInvalid => 'Недійсний шлях або джерело';

  @override
  String get virtResTargetInvalid => 'Потрібен абсолютний шлях';

  @override
  String get virtResCidrInvalid =>
      'Адреса з префіксом, наприклад 192.168.150.1/24';

  @override
  String get virtResDhcpInvalid =>
      'Дві адреси в мережі за порядком, без адреси хоста';

  @override
  String get virtResSubnetTaken => 'Цю підмережу вже займає інша мережа';

  @override
  String get virtResBridgeInvalid => 'Недійсна назва інтерфейсу';

  @override
  String get virtResFormat => 'Пул не підтримує цей формат';

  @override
  String get virtVolNew => 'Новий том';

  @override
  String virtVolCount(int count) {
    return 'Томів: $count';
  }

  @override
  String get virtVolNone => 'У цьому пулі ще немає томів.';

  @override
  String get virtVolEmptyAttach =>
      'Новий том можна згодом під\'єднати до будь-якої ВМ';

  @override
  String get virtVolEmptyUpload => 'Можна також одразу завантажити ISO';

  @override
  String get virtVolPveName => 'PVE називає том за його ВМ: vm-<VMID>-disk-<N>';

  @override
  String get virtVolUsers => 'Використовує';

  @override
  String get virtVolAllocated => 'Виділено';

  @override
  String get virtVolGrowFromGuest =>
      'Використовується ВМ: збільште його в розділі «Обладнання» цієї ВМ';

  @override
  String get virtVolInUse => 'Цей том використовує ВМ';

  @override
  String virtVolBackingOf(String names) {
    return 'Базовий файл для $names';
  }

  @override
  String get virtVolIsBase =>
      'На цьому томі базуються інші томи; його видалення їх пошкодить';

  @override
  String get virtVolAttach => 'Під\'єднати до ВМ';

  @override
  String get virtVolAttachNote =>
      'Під\'єднується як новий диск до шини першого диска';

  @override
  String virtVolAttached(String name) {
    return 'Під\'єднано до $name';
  }

  @override
  String get virtVolInsert => 'Вставити в CD-ROM';

  @override
  String virtVolInserted(String name) {
    return 'Вставлено в CD-ROM $name';
  }

  @override
  String virtVolNoCdrom(String name) {
    return 'У $name немає приводу CD-ROM';
  }

  @override
  String virtVolDeleteAsk(String name, String pool) {
    return 'Видалити том $name з $pool? Його вміст буде втрачено назавжди.';
  }

  @override
  String get virtUploadIso => 'Завантажити ISO';

  @override
  String virtUploadTo(String pool) {
    return 'Завантажити в $pool';
  }

  @override
  String virtUploadDone(String name) {
    return '$name завантажено';
  }

  @override
  String get virtNetConfig => 'Конфігурація';

  @override
  String get virtNetConfigFile => 'Файл конфігурації';

  @override
  String get virtNetInternal => 'Внутрішня';

  @override
  String get virtNetBridgePorts => 'Порти мосту';

  @override
  String get virtNetHostBridge => 'Міст хоста';

  @override
  String get virtNetPortsHint => 'eno2; порожньо — внутрішній міст';

  @override
  String get virtNetDhcpRange => 'Діапазон DHCP';

  @override
  String get virtNetDhcpTip => 'dnsmasq роздає ВМ адреси';

  @override
  String get virtNetVlanTip => 'Мережеві карти ВМ можуть мати VLAN-тег';

  @override
  String get virtNetNatTip =>
      'Через хост: ВМ виходять назовні, ззовні до них не потрапити';

  @override
  String get virtNetRoutedTip =>
      'Маршрутизується хостом без NAT: у LAN потрібен зворотний маршрут';

  @override
  String get virtNetIsolatedTip => 'Зв\'язок лише між ВМ і хостом';

  @override
  String get virtNetBridgedTip =>
      'ВМ під\'єднуються до мосту хоста, у його фізичну мережу';

  @override
  String get virtNetNew => 'Нова мережа';

  @override
  String get virtNetNewBridge => 'Новий міст Linux';

  @override
  String get virtNetVirtual => 'Віртуальна мережа';

  @override
  String get virtNetDelete => 'Видалити мережу';

  @override
  String virtNetDeleteAsk(String name) {
    return 'Видалити мережу $name? Її буде зупинено, а визначення видалено.';
  }

  @override
  String virtNetDeleteAskPve(String name, String node) {
    return 'Прибрати міст $name з $node? Зараз він вийде з очікуваної конфігурації, а з хоста — після її застосування.';
  }

  @override
  String virtNetInUse(int count) {
    return 'ВМ у цій мережі: $count. Видалити не можна.';
  }

  @override
  String virtNetStopAsk(String name, int count) {
    return 'Зупинити $name? $count ВМ у ній втратять мережу до повторного запуску.';
  }

  @override
  String get virtNetInactivePve =>
      'Не активний: новий міст чекає в очікуваній конфігурації до її застосування.';

  @override
  String get virtNetPveApplyNote =>
      'Зберігається як очікувана зміна й набуває чинності після застосування конфігурації (ifreload -a).';

  @override
  String get virtNetPendingSaved =>
      'Збережено як очікуване: застосуйте конфігурацію, щоб зміна набула чинності';

  @override
  String virtNetPendingTitle(String node) {
    return 'Очікувані зміни мережі на $node';
  }

  @override
  String get virtNetPendingTip =>
      'PVE зберігає зміни мережі в interfaces.new до їх застосування.';

  @override
  String get virtNetPendingShow => 'Показати зміни';

  @override
  String get virtNetApply => 'Застосувати конфігурацію';

  @override
  String virtNetApplyAsk(String node) {
    return 'Застосувати очікувану конфігурацію мережі на $node? PVE перезавантажить мережу хоста (ifreload -a): помилка може відрізати хост.';
  }

  @override
  String virtNetRevertAsk(String node) {
    return 'Скасувати очікувану конфігурацію мережі на $node?';
  }

  @override
  String get pveTokenTipStorage =>
      'Керування сховищем потребує Datastore.Allocate на /storage (додавання, вимкнення, видалення), Datastore.AllocateSpace (томи) і Datastore.AllocateTemplate (завантаження); мости Linux і застосування мережевої конфігурації потребують Sys.Modify на вузлі.';

  @override
  String get virtCreateUnnamed => 'Без назви';

  @override
  String get virtCreateNotChosen => 'Не вибрано';

  @override
  String get virtCreateKindVmSub => 'qm · повноцінна віртуальна машина KVM';

  @override
  String get virtCreateKindLxcSub => 'pct · спільне ядро з хостом, легше';

  @override
  String get virtCloudImage => 'Хмарний образ';

  @override
  String get virtCloudImageTip =>
      'Це образ диска з установленою системою. Під час створення VM його буде скопійовано й збільшено до розміру, указаного в сховищі; під час першого запуску його налаштує cloud-init. Оригінальний образ не зміниться.';

  @override
  String get virtNoCloudImagesLibvirt =>
      'Немає доступних cloud image. Завантажте образ qcow2 або raw до пулу сховища й переконайтеся, що жодна VM його не використовує.';

  @override
  String get virtNoCloudImagesPve =>
      'Немає доступних cloud image. Завантажте образ qcow2, raw або vmdk до сховища з типом вмісту Import (потрібен PVE 8.2 або новіший).';

  @override
  String get virtCreateWindowsTitle => 'Windows 11 потребує UEFI і TPM 2.0';

  @override
  String get virtCreateWindowsBody => 'Виберіть вище UEFI й увімкніть TPM.';

  @override
  String get virtCreateWindowsNoTpm =>
      'На цьому хості немає програмного TPM (swtpm): встановіть його, щоб дати ВМ TPM.';

  @override
  String virtCreateImageSize(String size) {
    return 'Образ має $size: диск має бути не менший.';
  }

  @override
  String get virtCreateImageMissing => 'Виберіть хмарний образ.';

  @override
  String get virtCreateIncomplete =>
      'Спочатку заповніть усі поля, позначені помаранчевим.';

  @override
  String virtCreateOn(String host) {
    return 'Створюється на $host';
  }

  @override
  String get virtCiTip =>
      'Створіть обліковий запис із правами sudo. Вхід можливий за паролем, SSH-ключем або обома способами.';

  @override
  String get virtCiUserInvalid =>
      'Малі літери, цифри, _ і -, починаючи з літери або _';

  @override
  String get virtCiCredentialsMissing => 'Задайте пароль або SSH-ключ.';

  @override
  String get virtCiHostnamePve => 'Ім\'я хоста — це ім\'я ВМ.';

  @override
  String get virtCiStatic => 'Статична';

  @override
  String get virtCiAddressInvalid =>
      'IPv4-адреса з префіксом, наприклад 10.0.0.5/24';

  @override
  String get virtCiGatewayInvalid => 'IPv4-адреса, наприклад 10.0.0.1';

  @override
  String get virtCiDnsFromDhcp => 'Порожньо: з DHCP';

  @override
  String get virtCiDnsInvalid => 'IP-адреси через пробіл або кому';

  @override
  String get virtCiSearch => 'Домен пошуку';

  @override
  String get virtCiSeedNote =>
      'Налаштування записуються в невеликий ISO-файл і підключаються як CD-ROM. Файл видаляється разом із VM. Зберігається лише хеш пароля.';

  @override
  String get virtCiNoToolTitle =>
      'На хості немає засобу для створення даних cloud-init';

  @override
  String virtCiNoToolBody(String tools) {
    return 'Установіть на хості один із засобів: $tools. Інакше cloud-init не створить конфігурацію, і після запуску образу не буде облікового запису для входу.';
  }

  @override
  String get virtHwCloudInitNote =>
      'Те, що cloud-init читає під час першого завантаження. Не інсталяційний носій: вставляти сюди нічого.';

  @override
  String get virtHwCdromLater =>
      'Поки ВМ працює, привід додасться під час наступного запуску (SATA та IDE не підтримують гаряче підключення).';

  @override
  String virtCreateDiskKept(String size) {
    return 'Диск залишено розміром $size, як у самого образу, — більше за запитаний: диск ніколи не урізається менше за систему на ньому.';
  }

  @override
  String get virtCiEditTip =>
      'Налаштуйте cloud-init для цієї VM: обліковий запис із правами sudo, спосіб входу, ім’я хоста й адресу.';

  @override
  String get virtCiForeignTitle =>
      'У цьому seed більше, ніж записує цей застосунок';

  @override
  String get virtCiForeignBody =>
      'Налаштування, створені іншими засобами (наприклад, пакети, команди та інші облікові записи), тут не показуються. Після збереження seed буде замінено налаштуваннями з цієї сторінки.';

  @override
  String get virtCiPasswordKept => 'Задано. Залиште порожнім, щоб зберегти';

  @override
  String get virtCiRemovePassword => 'Видалити пароль';

  @override
  String get virtCiRemovePasswordNote => 'Вхід лише за SSH-ключем';

  @override
  String get virtCiKeysAdded =>
      'Ключі додаються до облікового запису. Видалення ключа тут не прибирає його із системи — це потрібно зробити окремо. Зміна імені користувача створює новий обліковий запис і залишає старий.';

  @override
  String get virtCiEffectTitle =>
      'Набуде чинності під час наступного завантаження';

  @override
  String get virtCiEffectLibvirt =>
      'Збереження записує новий seed із новим ID екземпляра.';

  @override
  String get virtCiEffectPve =>
      'PVE негайно перезаписує cloud-init-диск. ID екземпляра формується з цих налаштувань, тож кожна зміна створює новий ID.';

  @override
  String get virtCiNewInstance =>
      'Під час наступного завантаження cloud-init вважає систему новим екземпляром: заново задає ім’я хоста, створює обліковий запис, якщо його немає, задає пароль, додає ключі й заново записує налаштування мережі. Він також створює нові SSH-ключі хоста, тож SSH-клієнти попередять, що ключ хоста змінився. До цього завантаження нічого не змінюється.';

  @override
  String get virtCiSaved =>
      'Збережено. Набуде чинності під час наступного завантаження.';

  @override
  String get virtSnapshotExternal => 'Лише диски на ходу';

  @override
  String get virtSnapshotExternalTip =>
      'VM продовжує працювати. Для кожного диска у вибраному пулі створюється qcow2 overlay, і VM надалі використовує цей ланцюжок snapshot.';

  @override
  String get virtSnapshotFormInternal => 'Внутрішній (в образі)';

  @override
  String get virtSnapshotOverlayPool => 'Пул шарів';

  @override
  String get virtSnapshotOverlayBeside => 'Поруч із кожним диском';

  @override
  String get virtSnapshotExternalNoMemory =>
      'Зовнішній знімок ніколи не містить пам’ять: гість не зупиняється.';

  @override
  String get virtSnapshotChain => 'Ланцюжок дисків';

  @override
  String virtSnapshotChainDepth(String count) {
    return '$count шарів';
  }

  @override
  String get virtSnapshotChainFile => 'Файл';

  @override
  String get virtSnapshotChainActive => 'Використовується зараз';

  @override
  String get virtSnapshotChainBase => 'Базовий образ';

  @override
  String get virtSnapshotNoSupport =>
      'Сховище гостя не підтримує знімки, тому створити його неможливо.';

  @override
  String get virtSnapshotRevertChain =>
      'Відновлення snapshot із ланцюжка об’єднує активний overlay з образом і робить новіші snapshot недоступними. Відновити можна лише останній snapshot.';

  @override
  String get virtSnapshotRevertHasChildren =>
      'Відмовлено, поки на цьому знімку стоїть пізніший.';

  @override
  String get virtSnapshotDiff => 'Відмінності від поточного';

  @override
  String get virtSnapshotDiffNone =>
      'Конфігурація не змінилася з цього знімка.';

  @override
  String get virtSnapshotDiffShow => 'Порівняти з поточним';

  @override
  String get virtSnapshotDiffGroupCpu => 'Процесор';

  @override
  String get virtSnapshotDiffGroupMemory => 'Пам’ять';

  @override
  String get virtSnapshotDiffGroupDisks => 'Диски';

  @override
  String get virtSnapshotDiffGroupNic => 'Інтерфейси';

  @override
  String get virtSnapshotDiffGroupFirmware => 'Прошивка';

  @override
  String get virtSnapshotDiffGroupBoot => 'Завантаження';

  @override
  String get virtSnapshotDiffGroupOther => 'Інше';

  @override
  String virtSnapshotDiffValue(String after, String before) {
    return '$before → $after';
  }

  @override
  String get virtSnapshotDiffRemoved => 'видалено';

  @override
  String get virtSnapshotDiffAdded => 'додано';

  @override
  String virtSnapshotDiffAsk(String snapshot) {
    return 'Що зміниться під час відкату до $snapshot:';
  }

  @override
  String virtSnapshotDiffHost(String error) {
    return 'Вузол не зміг сказати, що відрізняється: $error';
  }

  @override
  String virtSnapshotExternalExists(String count) {
    return 'Гість уже на $count шарах; цей знімок додасть ще один.';
  }

  @override
  String get virtToTemplate => 'Зробити шаблоном';

  @override
  String get virtToTemplateNote =>
      'Шаблон не можна запустити й не можна повернути в гостя. Його диски стають базовими образами, які поділяє пов’язаний клон.';

  @override
  String virtToTemplateConfirm(String name) {
    return 'Зробити $name шаблоном?';
  }

  @override
  String get virtToTemplateIrreversible =>
      'Це незворотно: шаблон не можна повернути в гостя.';

  @override
  String get virtToTemplateStopped => 'Спочатку вимкніть його.';

  @override
  String get virtToTemplateSnapshots =>
      'Гість зі знімками не може стати шаблоном.';

  @override
  String virtTemplateCreated(String name) {
    return '$name тепер шаблон';
  }

  @override
  String get virtTemplateTip => 'Шаблон запускається лише після клонування.';

  @override
  String get virtCloneStorageSame => 'Як у джерела';

  @override
  String get virtCloneNodeSame => 'Як у джерела';

  @override
  String get virtCloneStorageContent =>
      'Це сховище не зберігає диски віртуальних машин.';

  @override
  String get virtCloneStorageShared =>
      'Для копіювання на інший вузол потрібне спільне сховище.';

  @override
  String get virtCloneNodeUnknown => 'У цього хоста немає такого вузла.';

  @override
  String get virtCloneLinkedTarget =>
      'Пов’язаний клон використовує диски шаблону, тому не може вказати сховище чи вузол.';

  @override
  String get virtBackupJobs => 'Завдання резервного копіювання';

  @override
  String get virtBackupJobsNone =>
      'Немає завдання резервного копіювання за розкладом. Додайте його, щоб копіювати гостей регулярно.';

  @override
  String get virtBackupJobNew => 'Нове завдання';

  @override
  String get virtBackupJobRun => 'Запустити зараз';

  @override
  String get virtBackupJobRunAsk =>
      'Запустити це завдання резервного копіювання зараз?';

  @override
  String virtBackupJobDeleteAsk(String id) {
    return 'Видалити завдання $id? Створені копії залишаться.';
  }

  @override
  String get virtBackupJobSaved => 'Завдання збережено';

  @override
  String get virtBackupJobDeleted => 'Завдання видалено';

  @override
  String get virtBackupJobStarted => 'Завдання запущено';

  @override
  String get virtBackupSchedule => 'Розклад';

  @override
  String get virtBackupScheduleHelp =>
      'Підмножина календарних подій systemd: 02:30, mon..fri 02:30, sat 03:00, daily, hourly, */15.';

  @override
  String get virtBackupScheduleInvalid => 'Хост не приймає такого розкладу.';

  @override
  String virtBackupScheduleNext(String times) {
    return 'Наступні запуски: $times';
  }

  @override
  String get virtBackupSelection => 'Гості';

  @override
  String get virtBackupSelectionAll => 'Усі гості';

  @override
  String get virtBackupSelectionList => 'Вибрані гості';

  @override
  String get virtBackupSelectionNone => 'Виберіть хоча б одного гостя.';

  @override
  String get virtBackupMail => 'Сповіщення';

  @override
  String get virtBackupNotesTemplate => 'Нотатки до копії';

  @override
  String virtBackupNotesTemplateTip(String vars) {
    return 'Нотатки додаються до кожної копії завдання. Замінюються: $vars.';
  }

  @override
  String get virtBackupPrune => 'Збереження';

  @override
  String get virtBackupPruneTip =>
      'Параметри збереження PVE, напр. keep-last=7,keep-daily=4. Порожньо: зі сховища або вузла.';

  @override
  String get virtBackupJobNode => 'Вузол';

  @override
  String get virtBackupJobNodeAny => 'Кожен вузол';

  @override
  String get virtBackupEnabled => 'Увімкнено';

  @override
  String get virtBackupOptions => 'Параметри';

  @override
  String get virtBackupProtect => 'Захистити';

  @override
  String get virtBackupProtectTip =>
      'Захищена копія не видаляється за збереженням і не може бути видалена, доки захист не знято.';

  @override
  String get virtBackupEditNotes => 'Нотатки';

  @override
  String get virtBackupSaveNotes => 'Зберегти';

  @override
  String get virtBackupEdited => 'Копію оновлено';

  @override
  String get virtBackupRestoreStorage => 'Відновити у сховище';

  @override
  String get virtBackupRestoreStorageSame => 'Як у копії';

  @override
  String get virtCloneStorageMissing =>
      'Жодне сховище на цьому вузлі не зберігає диски віртуальних машин.';

  @override
  String get virtBackupCompress => 'Стиснення';

  @override
  String get virtBackupUnprotect => 'Зняти захист';

  @override
  String get virtBackupModeStops =>
      'suspend і stop переривають роботу гостя на час копіювання.';

  @override
  String get virtBackupScheduleValidate => 'Перевірити на хості';

  @override
  String virtBackupSelected(int count) {
    return 'Вибрано: $count';
  }

  @override
  String get virtBackupExcludeTip =>
      'Беруться всі гості вузла. Вимкніть одного, щоб виключити його.';

  @override
  String virtNetEditAsk(int count) {
    return 'Поточна мережа не зміниться до перезапуску. Після нього мережеве підключення втратять $count підключених VM.';
  }

  @override
  String get virtNetEditAskNoGuest =>
      'Поточна мережа не зміниться до перезапуску.';

  @override
  String get virtNetEditRestart => 'Перезапустити, щоб застосувати зараз';

  @override
  String get virtNetEditRestartNote =>
      'ВМ у цій мережі втрачають зв\'язок на час перезапуску.';

  @override
  String get virtNetEditPending =>
      'У визначенні є зміна, якої запущена мережа ще не застосувала.';

  @override
  String get virtNetRestart => 'Перезапустити';

  @override
  String virtNetRestartAsk(String name, int count) {
    return 'Перезапустити $name? ВМ у цій мережі ($count) залишаться без зв\'язку, доки вона не повернеться.';
  }

  @override
  String virtNetRestartAskNone(String name) {
    return 'Перезапустити $name? У ній нічого немає.';
  }

  @override
  String get virtNetHosts => 'Статичні адреси';

  @override
  String get virtNetHostAdd => 'Додати адресу';

  @override
  String get virtNetHostMac => 'MAC';

  @override
  String get virtNetHostIp => 'Адреса';

  @override
  String get virtNetHostName => 'Ім\'я (необов\'язково)';

  @override
  String get virtNetHostEmpty =>
      'Жодній MAC-адресі не призначено постійний IP; усі VM отримають адресу з діапазону DHCP.';

  @override
  String get virtNetHostOthers =>
      'Кожна інша ВМ отримує адресу з діапазону DHCP.';

  @override
  String get virtNetHostInvalid =>
      'MAC, адреса чи ім\'я, які хост відхилить, або той самий MAC двічі.';

  @override
  String get virtNetManagementIface =>
      'Цей інтерфейс має власну адресу хоста. Зміна чи застосування відріже хост від мережі.';

  @override
  String get virtNetManagementTip =>
      'Цей інтерфейс передає керувальний трафік хоста або є нижчим інтерфейсом керувального. Застосунок його не змінює.';

  @override
  String get virtNetPhysicalTip =>
      'Фізичний інтерфейс належить хосту: застосунок змінює лише мости.';

  @override
  String get virtNetVlanAware => 'Підтримка VLAN';

  @override
  String get virtCiExpire => 'Термін дії пароля спливає';

  @override
  String get virtCiExpireNote =>
      'Під час першого входу з ним потрібно задати новий. Лише libvirt: PVE записує \"expire: false\" і такого параметра не має.';

  @override
  String get virtCiSearchHint => 'lab.example dev.lab.example';

  @override
  String get virtCiSearchTip =>
      'Кілька, через пробіл; resolv.conf зберігає перші кілька.';

  @override
  String virtCiNicsTip(int count) {
    return 'Мережевих карт у мережевій конфігурації seed: $count; форма змінює першу.';
  }

  @override
  String get virtUsbByVendor => 'За виробником і продуктом';

  @override
  String get virtUsbByAddress => 'За адресою';

  @override
  String get virtUsbAddressTip =>
      'Пристрій прив\'язано до цієї адреси: усе, що туди під\'єднано, передається ВМ. libvirt позначає USB hostdev номером шини та пристрою.';

  @override
  String virtUsbPortNote(int bus, String port) {
    return 'шина $bus · порт $port';
  }

  @override
  String get virtSbUnsupported =>
      'У дескрипторах прошивки хоста немає прошивки Secure Boot із зареєстрованими ключами, тому домен із нею не запуститься.';

  @override
  String get virtCreateSecureBoot => 'Secure Boot';

  @override
  String get virtCreateSecureBootNote =>
      'Завантажуються лише підписані ядра та завантажувачі.';

  @override
  String virtUsbAddressNote(int bus, int device) {
    return 'шина $bus · пристрій $device';
  }

  @override
  String get virtHwRevertPendingTitle => 'Скасувати очікувані зміни';

  @override
  String virtHwRevertPendingBody(String name) {
    return '$name повертається до того, що зараз працює: визначення перезаписується з робочого, і наступний запуск отримає саме те, що є зараз. Файл NVRAM і прошивка залишаються без змін.';
  }

  @override
  String virtHwRevertAllAsk(String name) {
    return 'Скасувати всі зміни, що очікують наступного запуску $name?';
  }

  @override
  String get virtBackupPlanNew => 'Новий план';

  @override
  String get virtBackupPlanNewTip =>
      'Розклад, за яким копіюється лише цей гостьовий хост.';

  @override
  String virtBackupPlanOthers(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Також копіює ще $count гостей',
      few: 'Також копіює ще $count гостей',
      one: 'Також копіює ще $count гостя',
      zero: 'Інших гостей немає',
    );
    return '$_temp0';
  }

  @override
  String get reduceMotion => 'Зменшення руху';

  @override
  String get copyLink => 'Копіювати посилання';

  @override
  String funcNeedsAgentHttps(String func) {
    return 'Для $func потрібне підключення до цього Monitor через HTTPS. Або дозвольте HTTP і на Monitor, і в застосунку.';
  }

  @override
  String get monitorAccess => 'Доступ';

  @override
  String get monitorChangePassword => 'Змінити пароль';

  @override
  String get monitorNewPassword => 'Новий пароль';

  @override
  String get monitorCurrentPassword => 'Ваш поточний пароль';

  @override
  String get monitorPasswordTooShort => 'Щонайменше 8 символів';

  @override
  String get monitorPasswordMismatch => 'Паролі не збігаються';

  @override
  String get monitorErrReauth => 'Неправильний пароль.';

  @override
  String get monitorPasswordNotSaved =>
      'Пароль на Monitor змінено, але застосунку не вдалося його зберегти. Оновіть пароль Monitor у налаштуваннях цього сервера.';

  @override
  String get firewall => 'Брандмауер';

  @override
  String get firewallLinuxOnly =>
      'Керування брандмауером підтримує сервери Linux з ufw або firewalld.';

  @override
  String get firewallNeedsRoot =>
      'Для читання правил брандмауера потрібні права root. Введіть пароль sudo, щоб продовжити.';

  @override
  String get firewallIncoming => 'Вхідний';

  @override
  String get firewallOutgoing => 'Вихідний';

  @override
  String get firewallRouted => 'Пересилання';

  @override
  String get firewallDefaultPolicy => 'Політика за замовчуванням';

  @override
  String get firewallLogging => 'Журналювання';

  @override
  String get firewallRules => 'Правила';

  @override
  String get firewallRule => 'Правило';

  @override
  String get firewallAddRule => 'Додати правило';

  @override
  String get firewallAnywhere => 'Будь-де';

  @override
  String firewallFromFmt(String source) {
    return 'від $source';
  }

  @override
  String get firewallFrom => 'Звідки';

  @override
  String get firewallTo => 'Куди';

  @override
  String get firewallProtocol => 'Протокол';

  @override
  String get firewallInterface => 'Інтерфейс';

  @override
  String get firewallComment => 'Коментар';

  @override
  String get firewallAppProfile => 'Профіль застосунку';

  @override
  String get firewallPrepend => 'Розмістити перед усіма іншими правилами';

  @override
  String get firewallIpv6Off =>
      'IPv6 вимкнено (IPV6=no): правила v6 не завантажуються.';

  @override
  String get firewallReload => 'Перезавантажити';

  @override
  String get firewallNothingMatched =>
      'Вкажіть порт, профіль застосунку, адресу або інтерфейс.';

  @override
  String get firewallInvalidPort =>
      'Неприпустимий порт. Використовуйте 22, 80,443 або 6000:6010.';

  @override
  String get firewallTooManyPorts =>
      'Не більше 15 портів; діапазон рахується за два.';

  @override
  String get firewallPortsNeedProtocol =>
      'Для списку або діапазону портів потрібен tcp або udp.';

  @override
  String get firewallInvalidAddress =>
      'Неприпустима адреса. Використовуйте IP-адресу або мережу, наприклад 192.168.1.0/24.';

  @override
  String get firewallMixedIpVersions =>
      'Звідки і Куди мають бути обидва IPv4 або обидва IPv6.';

  @override
  String get firewallInvalidInterface => 'Неприпустима назва інтерфейсу.';

  @override
  String get firewallInvalidComment =>
      'Коментар не може містити \' або переноси рядків.';

  @override
  String get firewallInvalidProtocol => 'Непідтримуваний протокол.';

  @override
  String get firewallInterfaceIn => 'Вхідний інтерфейс';

  @override
  String get firewallInterfaceOut => 'Вихідний інтерфейс';

  @override
  String get firewallSourcePort => 'Порт джерела';

  @override
  String get firewallMoreOptions => 'Додаткові параметри';

  @override
  String get firewallNoneInstalled =>
      'На цьому сервері не встановлено ні ufw, ні firewalld. Встановіть один із них через менеджер пакетів системи, наприклад `apt install ufw` або `dnf install firewalld`.';

  @override
  String get firewallKeepAccess =>
      'Спершу залишити порти цього застосунку відкритими';

  @override
  String firewallWillRefuseFmt(String access) {
    return '$access: нові підключення цього застосунку буде відхилено. Поточне підключення збережеться, доки не обірветься.';
  }

  @override
  String firewallMayRefuseFmt(String access) {
    return '$access: нові підключення до застосунку можуть бути відхилені залежно від IP-адреси джерела або вхідного мережевого інтерфейсу. Застосунок не може визначити це заздалегідь.';
  }

  @override
  String firewallRateLimitedFmt(String access) {
    return '$access: підключення буде обмежено за частотою. Адресу, що відкриває 6 і більше підключень за 30 секунд, буде відхилено, а цей застосунок може перепідключатися так часто.';
  }

  @override
  String get firewallConflict =>
      'ufw і firewalld увімкнено одночасно. Обидва записують правила ядра, і вирішує той, що завантажився останнім.';

  @override
  String get firewallDefaultZone => 'Зона за замовчуванням';

  @override
  String get firewallZone => 'Зона';

  @override
  String get firewallTarget => 'Ціль';

  @override
  String get firewallMasquerade => 'Маскарадинг';

  @override
  String get firewallServices => 'Служби';

  @override
  String get firewallPorts => 'Порти';

  @override
  String get firewallSources => 'Джерела';

  @override
  String get firewallInterfaces => 'Інтерфейси';

  @override
  String get firewallRichRules => 'Розширені правила';

  @override
  String get firewallForwardPorts => 'Перенаправлені порти';

  @override
  String get firewallRuntimeOnly => 'лише runtime';

  @override
  String get firewallPermanentOnly => 'лише permanent';

  @override
  String get firewallThisConnection => 'це підключення';

  @override
  String get firewallDefaultTag => 'за замовчуванням';

  @override
  String get firewallDrift =>
      'Чинна конфігурація відрізняється від збереженої. Після reload або перезавантаження діятиме збережена.';

  @override
  String firewallDriftLockoutFmt(String access) {
    return 'Після reload або перезавантаження $access буде відхилено: збережена конфігурація його не пропускає.';
  }

  @override
  String get firewallSaveRuntime => 'Зберегти як permanent';

  @override
  String get firewallReloadLoses =>
      'Зміни, не збережені як permanent, буде втрачено.';

  @override
  String get firewallPanic => 'Увімкнено режим panic: усі пакети відкидаються.';

  @override
  String get firewallPanicOff => 'Вимкнути режим panic';

  @override
  String get firewallStoppedNote =>
      'firewalld зупинено. Зміни зберігаються й наберуть чинності під час запуску.';

  @override
  String get firewallInvalidSource =>
      'Неприпустиме джерело. Використовуйте адресу, мережу на кшталт 192.168.1.0/24, ipset:НАЗВА або MAC-адресу.';

  @override
  String get firewallInvalidRichRule =>
      'Rich rule починається з «rule» і займає один рядок.';

  @override
  String get firewallInvalidForwardPort =>
      'Використовуйте port=80:proto=tcp:toport=8080, з toport, toaddr або обома.';

  @override
  String get virtCreateVmidInvalid => 'VMID від 100 до 999999999.';

  @override
  String get virtCreateNodeOffline => 'Цей вузол не в мережі.';

  @override
  String get virtCreateMediaMissing =>
      'Цього інсталяційного образу немає на хості.';

  @override
  String get virtCreateNetworkMissing =>
      'Нова машина не може використовувати цю мережу.';

  @override
  String get virtCreateNotOffered => 'Цей хост не пропонує цього для нової ВМ.';

  @override
  String get virtCreateSecureBootNeedsUefi => 'Для Secure Boot потрібен UEFI.';

  @override
  String get virtGuestNotStopped => 'Спершу вимкніть її.';

  @override
  String get virtGuestIsTemplate => 'Це вже шаблон.';

  @override
  String get virtCreateImageBigger =>
      'Образ більший за диск: зробіть диск не меншим за образ.';

  @override
  String get virtBackupIssueStorage =>
      'Це сховище не містить резервних копій на цьому вузлі.';

  @override
  String get virtBackupIssueOption =>
      'PVE не приймає такий режим або стиснення.';

  @override
  String get virtBackupIssueNodeOffline => 'Вузол завдання не в мережі.';

  @override
  String get programWaiting => 'Очікування вашої дії';

  @override
  String get programWaitingPermission => 'Очікування вашого дозволу';

  @override
  String get programWaitingQuestion => 'Очікування вашої відповіді';

  @override
  String get programWaitingAuth => 'Очікування входу';

  @override
  String get programStatus => 'Стан програми';

  @override
  String get programIdle => 'Бездіяльна';

  @override
  String get programThisShell => 'Ця оболонка';

  @override
  String get programProgress => 'Хід виконання';

  @override
  String get programCommandRunning => 'Виконується команда';

  @override
  String get programCommandSucceeded => 'Остання команда завершилася успішно';

  @override
  String programCommandFailed(int code) {
    return 'Остання команда завершилася з кодом $code';
  }

  @override
  String get programStatusAlerts =>
      'Сповіщати, коли програма потребує вашої уваги';

  @override
  String get programStatusAlertsTip =>
      'Для термінала поза екраном: коли програма повідомляє, що очікує на вас, завершилася або сталася помилка (OSC 7501, OSC 9;4), або завершується команда, що виконувалася щонайменше 30 секунд (OSC 133).';

  @override
  String get termLineHeight => 'Висота рядка';

  @override
  String get termLineHeightTip =>
      'Висота рядка термінала в межах від 1,0 до 2,0 розміру шрифту. Як і розмір шрифту, цей параметр впливає на кількість рядків, що вміщуються.';

  @override
  String get termFontTip =>
      'Якщо файл шрифту не вибрано, термінал використовує системний моноширинний шрифт, а для відсутніх гліфів — шрифти з гліфами CJK та emoji.';

  @override
  String get termPalette => 'Палітра';

  @override
  String get termPaletteLight => 'Світла палітра';

  @override
  String get termPaletteDark => 'Темна палітра';

  @override
  String get termPaletteTip =>
      'Імпортуйте палітри Windows Terminal, iTerm2 або ServerBox JSON. Пакети тем (.fsbt) не змінюють кольори термінала.';

  @override
  String get termPaletteApplyBoth => 'Застосувати до світлої й темної';

  @override
  String termPaletteShowAll(int count) {
    return 'Показати всі ($count)';
  }

  @override
  String get termPaletteCollapse => 'Згорнути';

  @override
  String get termPaletteDragHere => 'Перетягніть сюди';

  @override
  String get termPaletteFileTooLarge => 'Файл палітри завеликий.';

  @override
  String termPaletteLimitReached(int max) {
    return 'Досягнуто максимальної кількості імпортованих палітр ($max). Спочатку видаліть наявну власну палітру.';
  }

  @override
  String get termPaletteEmptyFile => 'Файл палітри порожній.';

  @override
  String get termPaletteBinaryUnsupported =>
      'Цей файл не є текстом UTF-8. Бінарні файли .itermcolors не підтримуються; експортуйте як XML .itermcolors або JSON.';

  @override
  String get termPaletteUnsupportedFormat =>
      'Не є палітрою термінала ServerBox, схемою Windows Terminal або файлом кольорів iTerm2.';

  @override
  String termPaletteUnsupportedVersion(String version) {
    return 'Непідтримувана версія палітри ($version).';
  }

  @override
  String get termPaletteMissingLightDark =>
      'Палітра ServerBox має містити карти кольорів для темної та світлої тем.';

  @override
  String get termPaletteNoWtSchemes =>
      'У цьому файлі не знайдено дійсних схем Windows Terminal.';

  @override
  String termPaletteInvalidColor(String key) {
    return 'Відсутній або недійсний колір «$key».';
  }

  @override
  String termPaletteUnsupportedColorSpace(String space) {
    return 'Непідтримуваний колірний простір iTerm2 «$space». Підтримуються лише sRGB і Calibrated.';
  }

  @override
  String get termFollowAppBg => 'Використовувати фон теми застосунку';

  @override
  String get termFollowAppBgTip =>
      'Використовувати колір фону теми застосунку замість фону палітри, коли обидва використовують однаковий світлий або темний режим.';

  @override
  String get netSpeed => 'Швидкість мережі';

  @override
  String get inRange => 'за період';

  @override
  String threadsFmt(int count) {
    return 'Потоків: $count';
  }

  @override
  String get workspace => 'Робочий простір';

  @override
  String get workspaceTroubleshoot => 'Діагностика';

  @override
  String workspaceNotConnected(String server) {
    return '$server не підключено';
  }

  @override
  String get workspaceConnectHint =>
      'Цей сервер налаштовано не підключатися під час запуску.';

  @override
  String workspaceAllTabs(int count) {
    return 'Усі вкладки ($count)';
  }

  @override
  String get workspaceAsleep => 'Не підключено';

  @override
  String workspaceClosed(String what) {
    return 'Закрито: $what';
  }

  @override
  String get workspaceClosePane => 'Закрити панель';

  @override
  String get workspaceClosePaneHint =>
      'Закриває всі її вкладки; можна скасувати';

  @override
  String get workspaceDropLeft => 'Ліворуч';

  @override
  String get workspaceDropRight => 'Праворуч';

  @override
  String get workspaceDropTop => 'Згори';

  @override
  String get workspaceDropBottom => 'Знизу';

  @override
  String get workspaceDropMerge => 'Додати до цієї панелі';

  @override
  String get workspaceEmpty => 'Порожній робочий простір';

  @override
  String get workspaceEmptyTemplate =>
      'У порожньому робочому просторі немає макета для збереження';

  @override
  String workspaceFromTemplate(String template, String server) {
    return 'Новий робочий простір із «$template» на $server';
  }

  @override
  String get workspaceHidden => 'Приховано';

  @override
  String get workspaceMaximize => 'Розгорнути';

  @override
  String workspaceMaximized(int pane, int hidden) {
    return 'Панель $pane розгорнуто, приховано: $hidden';
  }

  @override
  String workspaceMaximizeHint(String keys) {
    return '$keys або подвійне клацання по панелі вкладок';
  }

  @override
  String get workspaceNewEmpty => 'Новий порожній робочий простір';

  @override
  String get workspaceNewPane => 'Нова панель';

  @override
  String get workspaceNewTab => 'Нова вкладка';

  @override
  String get workspaceNewTabFocused => 'Нова вкладка · в активній панелі';

  @override
  String get workspaceNoMatch => 'Нічого не знайдено';

  @override
  String get workspaceNothingToReopen => 'Немає що відкрити знову';

  @override
  String workspacePane(int index) {
    return 'Панель $index';
  }

  @override
  String get workspacePaneActions => 'Дії панелі';

  @override
  String workspacePaneCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count панелі',
      many: '$count панелей',
      few: '$count панелі',
      one: '$count панель',
    );
    return '$_temp0';
  }

  @override
  String get workspacePanes => 'Панелі';

  @override
  String workspacePanesHead(String workspace) {
    return '$workspace · показано дві панелі; натиснута отримує фокус';
  }

  @override
  String workspacePaneTabs(int index) {
    return 'Вкладки панелі $index';
  }

  @override
  String workspacePickView(String server) {
    return 'Нова вкладка на $server · виберіть вигляд';
  }

  @override
  String get workspaceQuickOpen => 'Швидке відкриття';

  @override
  String get workspaceQuickOpenHead =>
      'Швидке відкриття · Enter відкриває перший результат';

  @override
  String get workspaceQuickOpenHint =>
      'Сервери, вигляди, вкладки або робочі простори, наприклад db docker';

  @override
  String get workspaceRestore => 'Відновити';

  @override
  String get workspaceSaveTemplate => 'Зберегти макет як шаблон';

  @override
  String get workspaceSeamTip =>
      'Перетягніть, щоб змінити розмір; подвійне клацання вирівнює';

  @override
  String get workspaceSplitDown => 'Розділити вниз';

  @override
  String get workspaceSplitRight => 'Розділити праворуч';

  @override
  String get workspaceSwitchTo => 'Перейти';

  @override
  String get workspaceSwitchWorkspace => 'Змінити робочий простір';

  @override
  String workspaceSyncBar(int count) {
    return 'Синхронне введення: набраний текст надсилається в термінали цього робочого простору ($count)';
  }

  @override
  String get workspaceSyncOff => 'Вимкнути синхронне введення';

  @override
  String get workspaceSyncOn => 'Синхронне введення в усі термінали';

  @override
  String get workspaceSyncOnToast =>
      'Синхронне введення увімкнено: введення в будь-якому терміналі надсилається в усі термінали цього робочого простору';

  @override
  String get workspaceSyncOffToast => 'Синхронне введення вимкнено';

  @override
  String workspaceTemplateOf(String workspace) {
    return 'Макет $workspace';
  }

  @override
  String workspaceTemplateSaved(String name) {
    return 'Шаблон «$name» збережено';
  }

  @override
  String get workspaceTemplatesHead =>
      'Шаблони макета · новий робочий простір на сервері активної панелі';

  @override
  String get workspaceMoveTo => 'Перемістити в робочий простір';

  @override
  String workspaceMoved(String server, String workspace) {
    return 'Термінал $server переміщено в «$workspace», з\'єднання збережено';
  }

  @override
  String get workspaceNew => 'Новий робочий простір';

  @override
  String get workspaceIntoFocused => 'В активну панель';

  @override
  String get keybindings => 'Комбінації клавіш';

  @override
  String get kbSearchHint => 'Пошук команд, клавіш або областей дії';

  @override
  String get kbOnlyModified => 'Лише змінені';

  @override
  String get kbResetAll => 'Скинути все до типових';

  @override
  String get kbResetAllAsk =>
      'Скинути всі комбінації клавіш на цій платформі до типових?';

  @override
  String get kbResetDone => 'Типові комбінації відновлено';

  @override
  String get kbResetOne => 'Скинути до типової';

  @override
  String get kbUnassigned => 'Не призначено';

  @override
  String get kbFixed => 'Фіксована';

  @override
  String get kbModified => 'Змінено';

  @override
  String get kbDefault => 'Типова';

  @override
  String get kbFixedHint => 'Ці клавіші не можна змінити';

  @override
  String get kbNote =>
      'Термінал у робочій області залишає комбінації робочої області та глобальні комбінації застосунку; інші комбінації звідси надходять у shell. Команди з різними областями дії можуть використовувати одну комбінацію.';

  @override
  String kbCurrent(String keys, String scope) {
    return 'Поточна: $keys · Область: $scope';
  }

  @override
  String get kbPress => 'Натисніть комбінацію клавіш';

  @override
  String get kbRecordHint =>
      'Enter — підтвердити, Esc — скасувати. Якщо фокус зник, натисніть на поле вище й повторіть.';

  @override
  String kbConflict(String name, String scope) {
    return 'Конфліктує з «$name» ($scope)';
  }

  @override
  String get kbConflictNote =>
      'Після підтвердження цю комбінацію буде видалено з конфліктної команди.';

  @override
  String get kbRemove => 'Видалити комбінацію';

  @override
  String kbChanged(String name, String keys) {
    return '«$name» тепер $keys';
  }

  @override
  String get kbScopeGlobal => 'Глобально';

  @override
  String get kbScopeSettings => 'Сторінка налаштувань';

  @override
  String get kbScopeServerTab => 'Вкладка серверів';

  @override
  String get kbWsSplitRight => 'Робочий простір: розділити праворуч';

  @override
  String get kbWsSplitDown => 'Робочий простір: розділити вниз';

  @override
  String get kbWsFocusLeft => 'Робочий простір: фокус на панель ліворуч';

  @override
  String get kbWsFocusRight => 'Робочий простір: фокус на панель праворуч';

  @override
  String get kbWsFocusUp => 'Робочий простір: фокус на панель згори';

  @override
  String get kbWsFocusDown => 'Робочий простір: фокус на панель знизу';

  @override
  String get kbWsNewTab => 'Робочий простір: нова вкладка';

  @override
  String get kbWsCloseTab => 'Робочий простір: закрити вкладку';

  @override
  String get kbWsNextTab => 'Робочий простір: наступна вкладка';

  @override
  String get kbWsPrevTab => 'Робочий простір: попередня вкладка';

  @override
  String get kbWsTabs => 'Робочий простір: вкладки активної панелі';

  @override
  String get kbWsReopenTab => 'Робочий простір: відкрити закриту вкладку';

  @override
  String get kbWsMaximize => 'Робочий простір: розгорнути або відновити панель';

  @override
  String get kbWsSync => 'Робочий простір: синхронне введення в усі термінали';

  @override
  String get kbWsQuickOpen => 'Робочий простір: швидке відкриття';

  @override
  String get kbWsSwitcher => 'Робочий простір: змінити робочий простір';

  @override
  String get kbHomeTab => 'Головна: перейти на вкладку 1–9';

  @override
  String get kbAppSettings => 'Відкрити налаштування';

  @override
  String get kbSettingsSearch => 'Налаштування: пошук';

  @override
  String get kbServerPrev => 'Сервери: попередній сервер';

  @override
  String get kbServerNext => 'Сервери: наступний сервер';

  @override
  String get kbServerList => 'Сервери: список серверів';

  @override
  String get kbServerClose => 'Сервери: закрити подробиці';

  @override
  String get storageTitle => 'Сховище';

  @override
  String get storageLinuxOnly =>
      'Керування сховищем наразі підтримує сервери Linux.';

  @override
  String get storageDisks => 'Диски';

  @override
  String get storageRaid => 'RAID-масив';

  @override
  String get storagePools => 'Пули ZFS';

  @override
  String get storageNoFilesystem => 'Немає файлової системи';

  @override
  String storageUsage(Object total, Object used) {
    return '$used із $total';
  }

  @override
  String storageFree(Object size) {
    return '$size вільно';
  }

  @override
  String get storageBusyMounted => 'Використовується';

  @override
  String get storageBusySwap => 'Підкачування';

  @override
  String get storageBusyRaid => 'У RAID-масиві';

  @override
  String get storageBusyPool => 'У пулі';

  @override
  String get storageBusyVolume => 'Містить том';

  @override
  String get storageBusyReadOnly => 'Лише читання';

  @override
  String get storageBusySystem => 'Системний розділ';

  @override
  String get storageSystemMount =>
      'Система використовує цю точку монтування; її буде змонтовано й надалі.';

  @override
  String get storageNotMounted => 'У цій точці більше нічого не змонтовано.';

  @override
  String get storageMount => 'Змонтувати';

  @override
  String get storageUnmount => 'Відмонтувати';

  @override
  String get storageFormat => 'Форматувати';

  @override
  String get storageInitialize => 'Ініціалізувати';

  @override
  String get storageSmartTest => 'Тест SMART';

  @override
  String get storageFilesystem => 'Файлова система';

  @override
  String get storageLabel => 'Мітка';

  @override
  String get storageMountpoint => 'Точка монтування';

  @override
  String get storageMountPersist =>
      'Монтувати під час кожного запуску (/etc/fstab)';

  @override
  String get storageMountOwn =>
      'Дозволити ServerBox записувати сюди (для резервних копій)';

  @override
  String get storageName => 'Назва';

  @override
  String get storageLevel => 'Рівень';

  @override
  String get storageLayout => 'Схема';

  @override
  String storagePickDevices(Object count) {
    return 'Виберіть щонайменше $count пристроїв. Дані на них буде втрачено.';
  }

  @override
  String get storageCreateRaid => 'Створити RAID-масив';

  @override
  String storageCreateRaidBody(Object devices, Object level, Object name) {
    return 'Створює /dev/$name (RAID $level) із $devices. Усі дані на них буде втрачено.';
  }

  @override
  String get storageCreatePool => 'Створити пул';

  @override
  String storageCreatePoolBody(Object devices, Object layout, Object name) {
    return 'Створює пул $name ($layout) із $devices. Усі дані на них буде втрачено.';
  }

  @override
  String storageFormatBody(Object device) {
    return 'Створює нову файлову систему на $device. Усі дані на ньому буде втрачено.';
  }

  @override
  String storageInitializeBody(Object device) {
    return 'Стирає $device і створює один розділ на весь диск. Усі дані буде втрачено.';
  }

  @override
  String storageMountBody(Object device, Object mountpoint) {
    return 'Монтує $device у $mountpoint.';
  }

  @override
  String storageUnmountBody(Object mountpoint) {
    return 'Відмонтовує $mountpoint і припиняє монтувати його під час запуску.';
  }

  @override
  String storageSmartTestBody(Object device) {
    return 'Запускає короткий самотест $device. Він триває кілька хвилин; перебіг і результат з’являться тут.';
  }

  @override
  String get storageAddMember => 'Додати диск';

  @override
  String storageAddMemberBody(Object array, Object device) {
    return 'Додає $device до /dev/$array: він замінить несправний диск або чекатиме як запасний. Дані на ньому буде втрачено.';
  }

  @override
  String get storageRemoveMember => 'Вилучити';

  @override
  String storageRemoveMemberBody(Object array, Object device) {
    return 'Позначає $device несправним і вилучає його з /dev/$array. Масив продовжує працювати без нього; якщо це був активний диск, масив буде деградований.';
  }

  @override
  String get storageDeleteRaid => 'Видалити RAID-масив';

  @override
  String storageDeleteRaidBody(Object array) {
    return 'Зупиняє /dev/$array і стирає RAID-підписи його дисків. Дані буде втрачено.';
  }

  @override
  String get storageDestroyPool => 'Знищити пул';

  @override
  String storageDestroyPoolBody(Object name) {
    return 'Знищує пул $name і всі дані в ньому.';
  }

  @override
  String get storageScrub => 'Перевірка цілісності';

  @override
  String storageScrubBody(Object name) {
    return 'Читає весь пул $name і виправляє помилки, які можна виправити. Працює у фоновому режимі.';
  }

  @override
  String get storageState => 'Стан';

  @override
  String get storageHealthy => 'Справний';

  @override
  String get storageDegraded => 'Деградований';

  @override
  String storageSync(Object action) {
    return 'Синхронізація ($action)';
  }

  @override
  String get storageFaulty => 'Несправний';

  @override
  String get storageSpare => 'Запасний';

  @override
  String get storageActive => 'Активний';

  @override
  String get storageScan => 'Остання перевірка';

  @override
  String storageErrors(Object count) {
    return 'Помилок: $count';
  }

  @override
  String get storageNoDisks => 'Немає дисків';

  @override
  String get storageNoArrays => 'Немає масивів';

  @override
  String get storageNoPools => 'Немає пулів';

  @override
  String get storageNoMdadm =>
      'mdadm не встановлено: створювати чи змінювати масиви тут не можна.';

  @override
  String get storageNoZfs => 'ZFS (zfsutils) не встановлено.';

  @override
  String storageTypeToConfirm(Object word) {
    return 'Введіть $word для підтвердження';
  }

  @override
  String get storageConfirmationMismatch =>
      'Текст підтвердження не збігається.';

  @override
  String storageInUse(Object device) {
    return '$device використовується.';
  }

  @override
  String get storageHealthRead => 'Перевірити стан диска';

  @override
  String get storageHealthWearing => 'Знос';

  @override
  String get storageHealthFailing => 'Несправний';

  @override
  String get storageHealthAsleep => 'У режимі сну';

  @override
  String get storageHealthUnsupported => 'Без SMART';

  @override
  String storageTemperature(Object value) {
    return '$value °C';
  }

  @override
  String storagePowerOn(Object hours) {
    return 'Під живленням $hours год';
  }

  @override
  String storageBadSectors(Object count) {
    return '$count пошкоджених секторів';
  }

  @override
  String storageTesting(Object percent) {
    return 'Самотест: залишилося $percent%';
  }

  @override
  String get storageGrowPartition => 'Збільшити розділ';

  @override
  String storageGrowPartitionBody(Object device) {
    return 'Розширює $device на вільне місце після нього. Потім розширте файлову систему.';
  }

  @override
  String get storageEncrypt => 'Зашифрувати (LUKS)';

  @override
  String get storagePassphrase => 'Парольна фраза';

  @override
  String get storagePassphraseAgain => 'Введіть ще раз';

  @override
  String get storagePassphraseHint =>
      'Щонайменше 8 символів. Без неї дані неможливо прочитати: зберігайте її в безпечному місці.';

  @override
  String get storageInvalidPassphrase =>
      'Парольна фраза має містити від 8 до 512 символів в одному рядку.';

  @override
  String get storagePassphrasesDiffer => 'Парольні фрази не збігаються.';

  @override
  String get storageEncrypted => 'Зашифровано';

  @override
  String get storageLocked => 'Заблоковано';

  @override
  String get storageUnlock => 'Розблокувати';

  @override
  String storageUnlockBody(Object device) {
    return 'Відкриває $device за допомогою парольної фрази.';
  }

  @override
  String get storageLock => 'Заблокувати';

  @override
  String storageLockBody(Object device) {
    return 'Закриває $device. Спочатку потрібно відмонтувати файлову систему.';
  }

  @override
  String get storageReplace => 'Замінити';

  @override
  String storageReplaceBody(Object name, Object old, Object replacement) {
    return 'Замінює $old у пулі $name на $replacement. Пул скопіює на нього дані; вміст $replacement буде втрачено.';
  }

  @override
  String get storageAttach => 'Дзеркало';

  @override
  String storageAttachBody(Object existing, Object replacement) {
    return 'Дублює $existing на $replacement. Вміст $replacement буде втрачено.';
  }

  @override
  String get storageAddSpare => 'Додати резервний диск';

  @override
  String storageAddSpareBody(Object devices, Object name) {
    return 'Додає $devices до пулу $name як резервні диски. Їхній вміст буде втрачено.';
  }

  @override
  String get storageRemoveDevice => 'Вилучити';

  @override
  String storageRemoveDeviceBody(Object device, Object name) {
    return 'Вилучає $device з пулу $name.';
  }

  @override
  String get storageOnline => 'Повернути в роботу';

  @override
  String storageOnlineBody(Object device, Object name) {
    return 'Повертає $device до пулу $name і розширює його на весь диск.';
  }

  @override
  String get storageDetails => 'Докладно';

  @override
  String get storageAttributes => 'Атрибути';

  @override
  String get storageAttrValue => 'Значення';

  @override
  String get storageAttrWorst => 'Найгірше';

  @override
  String get storageAttrThresh => 'Поріг';

  @override
  String get storageSelfTests => 'Самотести';

  @override
  String get storageTestShort => 'Короткий';

  @override
  String get storageTestLong => 'Довгий';

  @override
  String get storageTestPassed => 'Пройдено';

  @override
  String get storageTestFailed => 'Не пройдено';

  @override
  String get storageTestAborted => 'Зупинено';

  @override
  String storageAtHours(Object hours) {
    return 'о $hours год';
  }

  @override
  String get storageNothingToShow => 'Немає даних для показу';

  @override
  String get storageLongTest => 'Довгий тест';

  @override
  String storageSmartLongTestBody(Object device) {
    return 'Запускає довгий самотест $device. Він читає весь диск: великий диск перевіряється кілька годин.';
  }

  @override
  String get storageMountedInside => 'Спочатку відмонтуйте файлову систему.';

  @override
  String get storageNotRemovable =>
      'Тут можна вилучати лише резервні пристрої або кеш.';

  @override
  String get storageNotGrowable => 'Цей пристрій не можна розширити тут.';

  @override
  String get storageOverlapping => 'Виберіть пристрої, що не перетинаються.';

  @override
  String get storageInvalidDevice =>
      'Пристрій недійсний або більше недоступний.';

  @override
  String get storageInvalidMountpoint => 'Неприпустима точка монтування.';

  @override
  String get storageInvalidName => 'Неприпустиме ім’я.';

  @override
  String get storageInvalidFilesystem => 'Файлова система не підтримується.';

  @override
  String get storageInvalidLabel => 'Неприпустима мітка.';

  @override
  String get storageInvalidLevel => 'Неприпустимий рівень RAID або схема пулу.';

  @override
  String get storageTooFewDevices => 'Вибрано недостатньо дійсних пристроїв.';

  @override
  String get storageKeyRequired => 'Потрібна парольна фраза.';

  @override
  String get storageExpand => 'Розширити';

  @override
  String storageExpandBody(Object device) {
    return 'Розширює файлову систему на $device на весь пристрій. Вона залишається змонтованою.';
  }

  @override
  String get storageGrowRaid => 'Збільшити';

  @override
  String storageGrowRaidBody(Object array, Object device) {
    return 'Додає $device до /dev/$array як ще один робочий диск. RAID 1 отримає ще одне дзеркало; у RAID 5 і 6 місткість збільшиться після завершення перебудови, яка може тривати кілька годин. Потім розширте файлову систему. Дані на $device буде втрачено.';
  }

  @override
  String get storageAddToPool => 'Додати диски';

  @override
  String storageAddToPoolBody(Object devices, Object layout, Object name) {
    return 'Додає $devices з компонуванням $layout до пулу $name, щоб збільшити місце. Їх не можна буде вилучити, а дані на них буде втрачено.';
  }

  @override
  String get sharingTitle => 'Спільні ресурси';

  @override
  String get sharingSmb => 'SMB';

  @override
  String get sharingNfs => 'NFS';

  @override
  String get sharingService => 'Служба';

  @override
  String get sharingRunning => 'Працює';

  @override
  String get sharingStopped => 'Зупинено';

  @override
  String get sharingNfsServer => 'Сервер NFS';

  @override
  String get sharingNoSamba =>
      'Samba не встановлено. Windows, macOS і Linux можуть відкривати спільні ресурси SMB.';

  @override
  String get sharingNoNfs =>
      'Сервер NFS не встановлено. Linux і macOS можуть монтувати експорти NFS.';

  @override
  String get sharingInstallSamba => 'Встановити Samba';

  @override
  String get sharingInstallSambaBody =>
      'Встановлює Samba за допомогою системного менеджера пакунків.';

  @override
  String get sharingInstallNfs => 'Встановити сервер NFS';

  @override
  String get sharingInstallNfsBody =>
      'Встановлює сервер NFS за допомогою системного менеджера пакунків.';

  @override
  String get sharingAddShare => 'Додати спільний ресурс';

  @override
  String get sharingAddExport => 'Додати експорт';

  @override
  String get sharingEdit => 'Змінити';

  @override
  String get sharingRemove => 'Вилучити';

  @override
  String get sharingSave => 'Зберегти';

  @override
  String sharingSaveSmbBody(Object name, Object path) {
    return 'Відкриває спільний доступ до $path через SMB під назвою $name, а потім перезавантажує Samba.';
  }

  @override
  String sharingSaveNfsBody(Object path) {
    return 'Експортує $path через NFS, а потім перезавантажує список експортів.';
  }

  @override
  String sharingRemoveSmbBody(Object name) {
    return 'Припиняє спільний доступ до $name. Тека та її файли залишаються.';
  }

  @override
  String sharingRemoveNfsBody(Object path) {
    return 'Припиняє експорт $path. Тека та її файли залишаються.';
  }

  @override
  String get sharingElsewhere => 'Налаштувати поза ServerBox';

  @override
  String get sharingNoShares => 'Немає спільних ресурсів SMB';

  @override
  String get sharingNoExports => 'Немає експортів NFS';

  @override
  String get sharingReadOnly => 'Лише читання';

  @override
  String get sharingReadWrite => 'Читання та запис';

  @override
  String get sharingGuest => 'Гості';

  @override
  String get sharingGuestLabel =>
      'Дозволити будь-кому в мережі доступ без облікового запису';

  @override
  String get sharingUsersHint =>
      'Дозволені облікові записи (нічого не позначено: усі облікові записи з паролем SMB):';

  @override
  String get sharingFolder => 'Тека';

  @override
  String get sharingFolderHint =>
      'Тека на сервері, наприклад диск, змонтований у розділі «Сховище».';

  @override
  String get sharingComment => 'Опис';

  @override
  String get sharingPasswords => 'Паролі SMB';

  @override
  String get sharingPasswordsBody =>
      'Samba зберігає власні паролі: задайте пароль для кожного облікового запису, який підключатиметься.';

  @override
  String get sharingSetPassword => 'Задати пароль';

  @override
  String get sharingNewPassword => 'Новий пароль SMB';

  @override
  String get sharingNewPasswordAgain => 'Введіть ще раз';

  @override
  String get sharingPasswordsDiffer => 'Паролі не збігаються.';

  @override
  String get sharingClientsHint =>
      'Хто може монтувати: * для всіх, вузол, адреса або мережа на кшталт 192.168.1.0/24.';

  @override
  String get sharingClient => 'Клієнт';

  @override
  String get sharingAddClient => 'Додати клієнта';

  @override
  String get sharingSquashRoot => 'root стає nobody';

  @override
  String get sharingSquashAll => 'Усі стають nobody';

  @override
  String get sharingSquashNone => 'root залишається root';

  @override
  String sharingNotAFolder(Object path) {
    return '$path не є текою на сервері.';
  }

  @override
  String sharingRefused(Object detail) {
    return 'Конфігурацію відхилено й відновлено попередню: $detail';
  }

  @override
  String get sharingDuplicate =>
      'Інший спільний ресурс уже використовує цю назву або теку.';

  @override
  String get sharingInvalidName =>
      'Назва може містити літери, цифри та _ . - (до 32 символів).';

  @override
  String get sharingInvalidPath =>
      'Тека має бути абсолютним шляхом без лапок, зворотних скісних рисок або ..';

  @override
  String get sharingInvalidClient =>
      'Клієнтом може бути *, вузол, адреса або мережа.';

  @override
  String get sharingInvalidPassword => 'Цей пароль не можна використовувати.';

  @override
  String get sharingTimeMachineOption => 'Резервні копії Time Machine (Mac)';

  @override
  String get sharingRecycleOption => 'Зберігати видалені файли в .recycle';

  @override
  String get sharingTimeMachine => 'Time Machine';

  @override
  String get sharingRecycle => 'Кошик';

  @override
  String get sharingConnectedNow => 'Підключені зараз';

  @override
  String get sharingNobodyConnected => 'Ніхто не підключений';

  @override
  String get sharingShowConnections => 'Показати підключення';

  @override
  String get sharingShowConnectionsBody =>
      'Читає дані про підключення від імені root.';

  @override
  String get sharingConnectionsLinuxOnly =>
      'Керування спільним доступом наразі підтримує сервери Linux.';

  @override
  String get agentThisDevice => 'Цей пристрій';

  @override
  String get agentSource => 'Джерело';

  @override
  String agentDeleteRemoteTip(String server) {
    return 'Завдання буде видалено на сервері $server.';
  }

  @override
  String get agentPlan => 'План';

  @override
  String get agentRemoteGone => 'Цього завдання більше немає на сервері.';

  @override
  String agentRemoteReplyHint(String server) {
    return 'Відповісти на завдання на $server';
  }

  @override
  String agentRemoteStatus(String server, String status) {
    String _temp0 = intl.Intl.selectLogic(status, {
      'queued': 'У черзі',
      'running': 'Виконується',
      'waiting': 'Очікує на вашу відповідь',
      'done': 'Завершено',
      'failed': 'Помилка',
      'cancelled': 'Зупинено',
      'other': '',
    });
    return '$server · $_temp0';
  }

  @override
  String agentRemoteAlways(String rule) {
    return 'Завжди дозволяти $rule';
  }

  @override
  String agentRemoteTypeToRun(String name) {
    return 'Введіть $name, щоб запустити';
  }

  @override
  String get agentRemoteRunAnyway => 'Усе одно запустити';

  @override
  String agentRemoteSudoFor(String user) {
    return 'Пароль користувача $user';
  }

  @override
  String get agentRemoteSudoWrong => 'Неправильний пароль';

  @override
  String get agentRemoteSudoRemember => 'Запам’ятати на 15 хвилин';

  @override
  String agentNewOn(String place) {
    return 'Нова розмова: $place';
  }

  @override
  String agentRemoteNewHint(String server) {
    return 'Поставте запитання агенту на $server або доручіть йому завдання.';
  }

  @override
  String get agentModeBypassWarn =>
      'Дозволити все: видалення, перезапуск і зміни конфігурації виконуються без підтвердження.';

  @override
  String get webApps => 'Вебзастосунки';

  @override
  String get webAppUnhealthy => 'Несправний';

  @override
  String get webAppDown => 'Не працює';

  @override
  String get webAppInstalling => 'Встановлення';

  @override
  String get webAppsEmpty =>
      'Вебзастосунків поки немає. Розгорніть їх з App Store панелі Monitor.';

  @override
  String get deskAppOpensInPanel => 'Відкривається в панелі';

  @override
  String get webAppVersion => 'Версія';

  @override
  String get webAppHomepage => 'Сайт';

  @override
  String webAppUpdate(String version) {
    return 'Доступна версія $version. Оновіть її в панелі Monitor.';
  }

  @override
  String noticeStackDown(String app) {
    return '$app зупинено';
  }

  @override
  String noticeStackDownBody(String services) {
    return 'Не запущено: $services.';
  }

  @override
  String get noticeStackDownBodyEmpty => 'Жоден контейнер не запущено.';

  @override
  String noticeStackUnhealthy(String app) {
    return '$app працює зі збоями';
  }

  @override
  String noticeStackUnhealthyBody(String services) {
    return 'Перевірка стану не пройдена: $services.';
  }

  @override
  String noticeStackBack(String app) {
    return '$app знову працює';
  }

  @override
  String get noticeStackBackBody => 'Усі контейнери запущено.';

  @override
  String noticeStackUpdate(String app) {
    return 'Доступне оновлення для $app';
  }

  @override
  String noticeStackUpdateBody(String project, String version, String current) {
    return 'Можна встановити $project $version (поточна версія: $current).';
  }

  @override
  String noticeStorageArrayDegraded(String array) {
    return '/dev/$array деградований';
  }

  @override
  String get noticeStorageArrayDegradedBody =>
      'Диск несправний або відсутній; масив працює без надлишковості.';

  @override
  String noticeStorageArrayBack(String array) {
    return '/dev/$array знову справний';
  }

  @override
  String get noticeStorageArrayBackBody => 'Усі диски працюють.';

  @override
  String noticeStoragePoolUnhealthy(String pool, String health) {
    return 'Стан пулу $pool: $health';
  }

  @override
  String get noticeStoragePoolUnhealthyBody =>
      'Відкрийте «Сховище», щоб побачити, якого пристрою це стосується.';

  @override
  String noticeStoragePoolBack(String pool) {
    return 'Пул $pool знову в мережі';
  }

  @override
  String get noticeStoragePoolBackBody => 'Усі пристрої працюють.';

  @override
  String noticeStorageDiskFailing(String device) {
    return '$device виходить з ладу';
  }

  @override
  String get noticeStorageDiskFailingBody =>
      'Перевірка SMART або самотест завершилися помилкою: скопіюйте дані в інше місце й замініть диск.';

  @override
  String noticeStorageDiskSectors(String device, int count) {
    return 'На $device $count пошкоджених секторів';
  }

  @override
  String noticeStorageDiskSectorsBody(int was) {
    return 'Раніше було $was. Диск із дедалі більшою кількістю пошкоджених секторів часто невдовзі виходить з ладу.';
  }

  @override
  String noticeStorageMaintenanceFailed(String task) {
    return 'Обслуговування сховища не запущено: $task';
  }

  @override
  String get storageTaskScrub => 'Перевірити пули й масиви';

  @override
  String get storageTaskSmartShort => 'Короткий SMART-тест';

  @override
  String get storageTaskSmartLong => 'Довгий SMART-тест';

  @override
  String get storageNeedsSudo =>
      'sudo запросив пароль: запустіть Monitor від імені root або дозвольте наведені вище команди.';

  @override
  String get monitorTab => 'Monitor';

  @override
  String get monitorOverview => 'Огляд';

  @override
  String get monitorNotices => 'Сповіщення';

  @override
  String get monitorAudit => 'Журнал аудиту';

  @override
  String get monitorLive => 'Сеанси та пристрої';

  @override
  String get monitorNoAgents =>
      'Поки немає серверів, підключених через Monitor.';

  @override
  String get monitorNotOffered =>
      'Ця версія Monitor цього не підтримує. Оновіть Monitor.';

  @override
  String get monitorAlertsNotOffered =>
      'Ця версія Monitor не повідомляє про сповіщення.';

  @override
  String get monitorAlertsNone => 'Жодне правило не спрацьовує.';

  @override
  String monitorFiringFor(String duration) {
    return 'триває $duration';
  }

  @override
  String monitorAgentUpdate(String version) {
    return 'доступна $version';
  }

  @override
  String monitorUnread(int count) {
    return 'Непрочитаних: $count';
  }

  @override
  String monitorAppsUnwell(int count) {
    return 'Застосунки з проблемами: $count';
  }

  @override
  String monitorAppsUpdates(int count) {
    return 'Оновлення застосунків: $count';
  }

  @override
  String get monitorUpdatesOnly => 'Лише оновлення';

  @override
  String get monitorNoUpdates => 'Оновлень застосунків немає.';

  @override
  String get monitorNoticesEmpty => 'Сповіщень немає.';

  @override
  String get monitorMarkAllRead => 'Позначити все як прочитане';

  @override
  String get monitorAuditExec => 'Команди';

  @override
  String get monitorAuditMachine => 'Керування машиною';

  @override
  String get monitorAuditListen => 'Порти, що прослуховуються';

  @override
  String get monitorAuditTicket => 'Квитки підключення';

  @override
  String get monitorAuditPush => 'Канали сповіщень';

  @override
  String get monitorAuditAdmin => 'Обліковий запис';

  @override
  String get monitorAuditDenied => 'Відмовлено';

  @override
  String get monitorLoadMore => 'Завантажити ще';

  @override
  String get monitorLiveSessions => 'Сеанси термінала';

  @override
  String get monitorLiveConnections => 'Підключення';

  @override
  String get monitorLiveWatchTokens => 'Токени годинника та віджетів';

  @override
  String get monitorLiveDevices => 'Пристрої, що ввійшли';

  @override
  String get monitorLiveDevicesTip =>
      'Після видалення пристрою його наступний вхід враховується в загальному для облікового запису ліміті невдалих спроб. Пристрій при цьому не виходить: пристрій, що знає пароль, увійде знову. Щоб закрити доступ пристрою, змініть пароль.';

  @override
  String get monitorLiveAttached => 'Під’єднано';

  @override
  String get monitorLiveDetached => 'Від’єднано';

  @override
  String get monitorLiveEnd => 'Завершити';

  @override
  String get monitorLiveRevoke => 'Відкликати';

  @override
  String get monitorLiveForget => 'Забути';

  @override
  String monitorLiveEndSessionConfirm(String name) {
    return 'Завершити сеанс термінала «$name»? Усе, що в ньому запущено, зупиниться.';
  }

  @override
  String monitorLiveEndConnectionConfirm(String name) {
    return 'Завершити підключення до $name?';
  }

  @override
  String monitorLiveRevokeConfirm(String name) {
    return 'Відкликати токен $name? Оновлення припиняться, доки його не налаштують знову.';
  }

  @override
  String monitorLiveForgetConfirm(String name) {
    return 'Забути $name?';
  }

  @override
  String monitorLiveExpires(String time) {
    return 'Спливає: $time';
  }

  @override
  String get monitorLiveStream => 'Ретрансльоване підключення';

  @override
  String get monitorLiveAccepted => 'Переспрямоване підключення';

  @override
  String get monitorLiveConsole => 'Консоль';

  @override
  String monitorAgentsCount(int count) {
    return 'Monitor: $count';
  }

  @override
  String get monitorStatOnline => 'У мережі';

  @override
  String get monitorStatFiring => 'Активні сповіщення';

  @override
  String get monitorStatUnread => 'Непрочитані';

  @override
  String get monitorStatUpdates => 'Оновлення';

  @override
  String get monitorAuditEmpty => 'Відповідних записів немає.';

  @override
  String get monitorLiveNoSessions => 'Відкритих сеансів термінала немає.';

  @override
  String get monitorLiveNoConnections => 'Немає переспрямувань і ретрансляцій.';

  @override
  String get monitorLiveNoTokens => 'Немає прив’язаних годинників і віджетів.';

  @override
  String get monitorLiveNoDevices => 'Жоден пристрій не входив.';

  @override
  String get monitorUpdateAgent => 'Оновити Monitor';

  @override
  String get monitorAgentTooOldTip => 'Кроки оновлення — на вкладці Monitor.';

  @override
  String get monitorAgentTooOldBody =>
      'Цей Monitor випущено до переходу на один пароль, і застосунок не може увійти. Після оновлення паролем стане пароль найстарішого облікового запису адміністратора.';

  @override
  String monitorAgentOutdatedBody(String latest, String running) {
    return 'Вийшла $latest; у цього Monitor $running.';
  }

  @override
  String get monitorUpdateRunHint =>
      'Виконайте на сервері від облікового запису, з якого встановлювали Monitor:';

  @override
  String get monitorUpdateSshHint =>
      'Термінал виконає її. Якщо Monitor встановлено для всієї системи і термінал працює через SSH, sudo запитає там пароль.';

  @override
  String get monitorUpdateNoSsh =>
      'Застосунок не може відкрити термінал на цьому сервері: виконайте команду там самі.';

  @override
  String get monitorUpdateDocker =>
      'У Docker? Завантажте новий образ і перестворіть контейнер.';

  @override
  String get monitorUpdateAfter => 'Після перезапуску оновіть вкладку Monitor.';

  @override
  String get monitorUpdateInTerminal => 'Виконати в терміналі';

  @override
  String get monitorHowToUpdate => 'Як оновити';

  @override
  String get monitorUpdateNix =>
      'Встановлено модулем NixOS: оновіть його через конфігурацію системи та перезберіть.';

  @override
  String get noticeAgentUpdate => 'Доступне оновлення Monitor';

  @override
  String get monitorUpdateLegacyUser => 'Ім\'я облікового запису';

  @override
  String get monitorUpdateLegacyHint =>
      'Цей Monitor ще входить за ім\'ям облікового запису і паролем: ім\'ям, яке застосунок використовував раніше (зазвичай admin), і збереженим паролем.';

  @override
  String get monitorUpdateNow => 'Оновити';

  @override
  String get monitorUpdating => 'Оновлення…';

  @override
  String get monitorUpdateRestarting =>
      'Monitor перезапускається; підключення повернеться за кілька секунд…';

  @override
  String monitorUpdateDone(String version) {
    return 'Оновлено: Monitor працює на $version.';
  }

  @override
  String get monitorUpdateFailed => 'Оновлення не вдалося. Вивід — вище.';

  @override
  String get monitorUpdateAgentHint =>
      'Monitor запускає інсталятор окремо від себе, тож перезапуск не перериває оновлення. Підключення до нього на кілька секунд зникне; це вікно стежить за оновленням і після перезапуску.';

  @override
  String get monitorUpdateSudoPassword => 'Пароль sudo';

  @override
  String get monitorUpdateSudoHint =>
      'Тут інсталятору потрібен root (служба OpenRC). Пароль використовується один раз і не зберігається.';

  @override
  String get monitorUpdateSudoRefused => 'sudo не прийняв цей пароль.';

  @override
  String get monitorUpdateNoAnswer =>
      'Monitor не повернувся. Перевірте його на сервері.';

  @override
  String get keyArrowDown => 'Стрілка вниз';

  @override
  String get keyArrowLeft => 'Стрілка вліво';

  @override
  String get keyArrowRight => 'Стрілка вправо';

  @override
  String get keyArrowUp => 'Стрілка вгору';

  @override
  String get keyControl => 'Клавіша Control';

  @override
  String get keyEscape => 'Клавіша Escape';

  @override
  String get keyPageDown => 'Сторінка вниз';

  @override
  String get keyPageUp => 'Сторінка вгору';

  @override
  String get termTextView => 'Переглянути як текст';

  @override
  String termTextLetGo(int count) {
    return 'Ранніші рядки більше не зберігаються: $count';
  }

  @override
  String get systemGroups => 'Групи';

  @override
  String get userGid => 'GID';

  @override
  String get userGroupMembers => 'Учасники';

  @override
  String get userPrimaryMembers => 'Основні учасники';

  @override
  String get userSystemGroup => 'Системна група';

  @override
  String get userMembersHint => 'alice,bob';

  @override
  String get userRegularGroup => 'Звичайні';

  @override
  String get termMetricsBar => 'Показники сервера під терміналом';

  @override
  String get termMetricsBarTip =>
      'CPU, пам\'ять, мережа та диск — як на картці сервера. На телефоні над віртуальними клавішами.';

  @override
  String get launchFailedTitle => 'ServerBox не вдалося запустити';

  @override
  String get launchFailedBody =>
      'Скопіюйте помилку нижче й повідомте про неї в issue на GitHub, додавши файли журналу.';

  @override
  String launchFailedLogs(String path) {
    return 'Журнали: $path';
  }

  @override
  String get reconnect => 'Перепідключитися';

  @override
  String get reconnectEndsShell =>
      'Немає сеансу tmux для повторного під’єднання, тому перепідключення завершить цю оболонку й усе, що в ній ще виконується, та очистить її вивід на екрані.';

  @override
  String get handedness => 'Провідна рука';

  @override
  String get handednessLeft => 'Ліва рука';

  @override
  String get handednessRight => 'Права рука';

  @override
  String get handednessTip =>
      'З боку руки, якою ви тримаєте пристрій, вкладки розміщуються в стовпці поруч із рядком стану, як системні панелі.';

  @override
  String get storeUnreadableTitle => 'Не вдалося відкрити попередні дані';

  @override
  String get storeUnreadableKeyLost =>
      'Ключа, яким зашифровано дані ServerBox, більше немає в системному сховищі ключів. Так буває, коли система скидає сховище ключів, коли служба в\'язки ключів недоступна або коли дані застосунку скопійовано з іншого пристрою, наприклад засобом перенесення. Без цього ключа дані не розшифрувати, тому ServerBox запущено без даних.';

  @override
  String get storeUnreadableKeyRejected =>
      'Ключ із системного сховища ключів не відкриває дані ServerBox: їх зашифровано іншим ключем або файл пошкоджено. ServerBox запущено без даних.';

  @override
  String storeUnreadableKept(String path) {
    return 'Старий файл збережено тут:\n$path\nВідновіть резервну копію, щоб повернути сервери.';
  }

  @override
  String get storeKeyLostAsk =>
      'Ключа, яким зашифровано дані ServerBox, немає в системному сховищі ключів. Якщо сховище ключів або в\'язка ключів лише тимчасово недоступні, наприклад ще не розблоковані, спробуйте ще раз. Інакше ServerBox може запуститися без даних; старий файл зберігається.';

  @override
  String get storeKeyLostStartEmpty => 'Запустити без даних';

  @override
  String get storeVaultFailedAsk =>
      'Системне сховище ключів не змогло розшифрувати ключ, яким зашифровано дані ServerBox. Якщо збій був разовим, спробуйте ще раз, за потреби після перезавантаження пристрою. Якщо помилка повторюється щоразу, дані розшифрувати неможливо, і ServerBox може запуститися без даних; старий файл зберігається. Запуск без даних також видаляє пароль резервної копії, облікові дані WebDAV і GitHub та збережені паролі sudo.';

  @override
  String get storeVaultFailedRootHint =>
      'На пристрої з root цю помилку спричиняє модуль, що перехоплює сховище ключів (наприклад, TrickyStore). Приберіть цей застосунок зі списку цілей модуля, потім запустіть без даних.';

  @override
  String get storeUnreadableVaultFailed =>
      'Системне сховище ключів не змогло розшифрувати ключ, яким зашифровано дані ServerBox, тому ServerBox скинув свої записи в сховищі ключів і запустився без даних. Пароль резервної копії, облікові дані WebDAV і GitHub та збережені паролі sudo потрібно ввести знову.';

  @override
  String get hostCertAuthorities => 'Центри сертифікації хостів';

  @override
  String get hostCertAuthoritiesTip =>
      'Хосту, сертифікат якого підписав один із них, довіряють без запитань, як з @cert-authority в OpenSSH; про інші хости, як і раніше, питають під час першого підключення. Хости — шаблони через кому з * і ?, ! виключає; порт, відмінний від 22, порівнюється як [host]:port.';

  @override
  String get hostCertAuthorityInvalid =>
      'Непідтримуваний відкритий ключ SSH (ssh-ed25519, ssh-rsa або ecdsa-sha2-*)';

  @override
  String get hostCertAuthorityNoHosts =>
      'Вкажіть хости, за які він ручається, наприклад *';

  @override
  String get hostCertAuthorityExists => 'Уже в списку';

  @override
  String get addToHomeScreen => 'Додати на головний екран';

  @override
  String transfersActive(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count передачі',
      many: '$count передач',
      few: '$count передачі',
      one: '$count передача',
    );
    return '$_temp0';
  }

  @override
  String get syncKeyRotate => 'Замінити ключ синхронізації';

  @override
  String get discoverIntro => 'Пошук машин, які можна додати як сервери.';

  @override
  String get lan => 'Локальна мережа';

  @override
  String get discoveryScan => 'Сканувати';

  @override
  String get discoveryScanAgain => 'Сканувати знову';

  @override
  String get discoveryScanning => 'Сканування…';

  @override
  String discoveryFound(int count) {
    return 'Знайдено: $count';
  }

  @override
  String discoverySelected(int count) {
    return 'Вибрано: $count';
  }

  @override
  String discoveryAddN(int count) {
    return 'Додати: $count';
  }

  @override
  String discoveryAddedN(int count) {
    return 'Додано: $count';
  }

  @override
  String get discoveryAdded => 'Додано';

  @override
  String get discoveryExists => 'Уже є';

  @override
  String get localServerNoSsh => 'Без SSH';

  @override
  String get introWelcome =>
      'Стан, термінал, файли й контейнери серверів Linux, Unix і Windows — через SSH або Monitor.';

  @override
  String get security => 'Безпека';

  @override
  String get sshConfig => 'Конфіг SSH';

  @override
  String get tailscaleStopped => 'Tailscale не запущено';

  @override
  String get tailscaleStoppedTip =>
      'Встановлено на цьому пристрої, але не підключено до tailnet.';

  @override
  String get cloudflareApiToken => 'API-токен';

  @override
  String get cloudflareApiTokenTip =>
      'Потрібне право Account · Cloudflare Tunnel · Read.';

  @override
  String get discoveryChooseFile => 'Вибрати файл';

  @override
  String get discoveryOnline => 'У мережі';

  @override
  String get discoveryOffline => 'Не в мережі';

  @override
  String get discoverySelectAll => 'Вибрати все';

  @override
  String get discoveryFilter => 'Фільтр за назвою або адресою';

  @override
  String get discoverySameMachine => 'Одна машина, кілька адрес';

  @override
  String get discoveryPrimaryAddress => 'Основна адреса';

  @override
  String get discoveryAlternateAddress => 'Резервна адреса';

  @override
  String get agentPermsGroup => 'Agent';

  @override
  String get discardUnsaved => 'Скасувати незбережені зміни?';

  @override
  String get syncAuto => 'Автосинхронізація';

  @override
  String get syncOff => 'Вимкнено';

  @override
  String get syncDone => 'Синхронізовано';

  @override
  String syncLastAt(String time) {
    return 'Остання синхронізація $time';
  }

  @override
  String get syncNow => 'Синхронізувати зараз';

  @override
  String syncSwitchBody(String name) {
    return 'Автосинхронізацію з $name буде вимкнено. Уже збережені там резервні копії залишаться.';
  }

  @override
  String get bakPwdSet => 'Задано';

  @override
  String get bakPwdNotSet => 'Не задано';

  @override
  String get syncChannel => 'Канал';

  @override
  String get syncStateFailed => 'Помилка синхронізації';

  @override
  String get syncStatePassword => 'Пароль не збігається';

  @override
  String get syncStateUpdate => 'Потрібне оновлення';

  @override
  String get syncStateRunning => 'Синхронізація';

  @override
  String syncRefused(String reason) {
    return 'LK Cloud відхилив синхронізацію ($reason)';
  }

  @override
  String get sshAgent => 'ssh-agent';

  @override
  String get sshAgentForward => 'Переспрямовувати на сервер';

  @override
  String sshAgentUnset(String name) {
    return 'Не вдалося знайти сокет ssh-agent за $name';
  }

  @override
  String get sshAgentUnsupported =>
      'Цей пристрій не може використовувати ssh-agent';

  @override
  String sshAgentNotPipe(String path) {
    return 'У Windows ssh-agent доступний через named pipe, а $path ним не є';
  }

  @override
  String sshAgentUnreachable(String path, String reason) {
    return 'Не вдалося підключитися до ssh-agent за адресою $path: $reason';
  }

  @override
  String get bmcLocator => 'Індикатор пошуку';

  @override
  String get bmcBoot => 'Перевизначення завантаження';

  @override
  String get bmcBootDisabled => 'Типовий порядок';

  @override
  String get bmcBootOnce => 'Лише наступне завантаження';

  @override
  String get bmcBootContinuous => 'Кожне завантаження';

  @override
  String get bmcBootTarget => 'Пристрій';

  @override
  String get bmcVirtualMedia => 'Віртуальні носії';

  @override
  String get bmcInsertMedia => 'Вставити';

  @override
  String get bmcEjectMedia => 'Вийняти';

  @override
  String get bmcImageUrl => 'URL образу';

  @override
  String get bmcImageUrlInvalid =>
      'Потрібна http(s)-, NFS- або SMB-адреса образу без облікових даних';

  @override
  String get bmcDrives => 'Диски';

  @override
  String get bmcNoStorage => 'Служба не повідомляє про сховище';

  @override
  String bmcClearLogConfirm(String log, String server) {
    return 'Очистити $log на $server?';
  }

  @override
  String get bmcEntriesTruncated => 'Показано лише найновіші записи';

  @override
  String get bmcDrivesTruncated => 'Показано лише перші диски';

  @override
  String get shareStatus => 'Поділитися станом';

  @override
  String get hideServerName => 'Приховати ім\'я сервера';

  @override
  String get hideSystemVersion => 'Приховати версію системи';

  @override
  String get average => 'середнє';

  @override
  String get monitorMcpAccess => 'Доступ MCP';

  @override
  String get monitorMcpEndpoint => 'Кінцева точка';

  @override
  String get monitorMcpGlobalPolicy => 'Глобальні права';

  @override
  String get monitorMcpTokens => 'Токени';

  @override
  String get monitorMcpNewToken => 'Новий токен';

  @override
  String get monitorMcpDays => 'Днів';

  @override
  String get monitorMcpCreated => 'Токен';

  @override
  String get monitorMcpRevoke => 'Відкликати';

  @override
  String monitorMcpRevokeHint(String name) {
    return 'Відкликати $name?';
  }

  @override
  String get monitorMcpLastUsed => 'Останнє використання';

  @override
  String get monitorMcpNeverUsed => 'Не використовувався';

  @override
  String get monitorMcpExpires => 'Діє до';

  @override
  String get monitorMcpExpired => 'Прострочено';

  @override
  String get monitorMcpNoTokens => 'Немає токенів';

  @override
  String get monitorMcpAllScopes => 'Усі права';

  @override
  String get monitorMcpAllowlist => 'Білий список';

  @override
  String get monitorMcpScopeRead => 'Показники';

  @override
  String get monitorMcpScopeFsRead => 'Читання файлів';

  @override
  String get monitorMcpScopeFsWrite => 'Запис файлів';

  @override
  String get monitorMcpScopeExec => 'Виконання команд';

  @override
  String get monitorMcpScopeProcess => 'Процеси';

  @override
  String get monitorMcpScopeService => 'Служби';

  @override
  String get monitorMcpScopeContainer => 'Контейнери';

  @override
  String get monitorMcpScopeCron => 'Cron';

  @override
  String get monitorMcpScopeVirt => 'Віртуалізація';

  @override
  String get monitorMcpScopeStacks => 'Вебзастосунки';

  @override
  String get monitorMcpScopePower => 'Живлення';

  @override
  String get monitorMcpNameRequired => 'Введіть назву.';

  @override
  String get monitorMcpScopesRequired => 'Виберіть принаймні одне право.';

  @override
  String get monitorMcpPasswordRequired => 'Введіть пароль.';

  @override
  String get appMcpServer => 'Сервер MCP';

  @override
  String get appMcpClient => 'Інструменти та клієнт MCP';

  @override
  String get appMcpAddress => 'IPv4:порт / [IPv6]:порт';

  @override
  String get appMcpRegistry => 'Некоректний реєстр токенів MCP.';

  @override
  String get appMcpName => 'Введіть назву токена.';

  @override
  String get appMcpBusy => 'Зберігається інша зміна токенів.';

  @override
  String get appMcpProtect => 'Не вдалося захистити файл токенів.';

  @override
  String get appMcpListenBusy => 'Стан сервера MCP змінюється.';

  @override
  String get appMcpInvalidAddress =>
      'Введіть IP-адресу й порт, наприклад 0.0.0.0:49762 або [::]:49762.';

  @override
  String get uptimer => 'Uptimer';

  @override
  String get uptimerStatusUp => 'У мережі';

  @override
  String get uptimerStatusDown => 'Недоступний';

  @override
  String get uptimerStatusMaintenance => 'Обслуговування';

  @override
  String get uptimerStatusPaused => 'Призупинено';

  @override
  String get uptimerStatusUnknown => 'Невідомо';

  @override
  String get uptimerTest => 'Перевірити';

  @override
  String get uptimerPause => 'Пауза';

  @override
  String get uptimerResume => 'Відновити';

  @override
  String get uptimerLatency => 'Затримка';

  @override
  String get uptimerOutages => 'Збої';

  @override
  String get uptimerNoOutages => 'Збоїв немає';

  @override
  String get uptimerOngoing => 'Триває';

  @override
  String get uptimerUpcoming => 'Заплановано';

  @override
  String get uptimerInterval => 'Інтервал';

  @override
  String get uptimerTimeout => 'Тайм-аут';

  @override
  String get uptimerGracePeriod => 'Пільговий період';

  @override
  String get uptimerGroup => 'Група';

  @override
  String get uptimerDisplayUrl => 'Відображуваний URL';

  @override
  String get uptimerTarget => 'Ціль';

  @override
  String get uptimerType => 'Тип';

  @override
  String get uptimerPublic => 'Публічна сторінка статусу';

  @override
  String get uptimerActive => 'Активний';

  @override
  String get uptimerMethod => 'Метод';

  @override
  String get uptimerFollowRedirects => 'Переходити за перенаправленнями';

  @override
  String get uptimerExpectedStatus => 'Очікувані коди відповіді';

  @override
  String get uptimerForbiddenStatus => 'Заборонені коди відповіді';

  @override
  String get uptimerHeaders => 'Заголовки';

  @override
  String get uptimerBody => 'Тіло запиту';

  @override
  String get uptimerKeyword => 'Обов\'язкове ключове слово';

  @override
  String get uptimerForbiddenKeyword => 'Заборонене ключове слово';

  @override
  String get uptimerMatchContains => 'Містить';

  @override
  String get uptimerMatchRegex => 'Регулярний вираз';

  @override
  String get uptimerPushUrl => 'URL для push-запитів';

  @override
  String get uptimerRotatePushUrl => 'Оновити Push URL';

  @override
  String uptimerRotatePushUrlConfirm(String name) {
    return 'Оновити Push URL для $name? Попередня адреса перестане працювати негайно.';
  }

  @override
  String get uptimerPushUrlOnce =>
      'Показується один раз. Збережіть цей URL перед закриттям.';

  @override
  String get uptimerDowntime => 'Час простою';

  @override
  String get uptimerLoadMore => 'Завантажити ще';

  @override
  String uptimerMinIntervalHint(int sec) {
    return 'Мін. $sec с';
  }

  @override
  String get uptimerSchedule => 'Розклад';

  @override
  String get uptimerHttpRequest => 'HTTP-запит';

  @override
  String get uptimerResponseValidation => 'Перевірка відповіді';

  @override
  String get sshTooManyKeysWarning =>
      'Вибір надто великої кількості ключів може перевищити ліміт спроб автентифікації сервера або спричинити блокування IP.';

  @override
  String get webdavRemoveConfirm =>
      'Очистити збережений URL та облікові дані WebDAV? Віддалені резервні копії не буде видалено.';

  @override
  String get webdavRemoveActiveConfirm =>
      'Очистити збережений URL та облікові дані WebDAV і вимкнути автосинхронізацію? Віддалені резервні копії не буде видалено.';

  @override
  String get sshProxy => 'Проксі';

  @override
  String get sshProxies => 'Проксі';

  @override
  String get sshRouteDirect => 'Напряму';

  @override
  String get sshRouteCommand => 'Команда';

  @override
  String get sshRouteTailcat => 'Tailcat';

  @override
  String get tailcatAddress => 'Адреса Tailcat';

  @override
  String get tailcatDerpMapUrl => 'Користувацький URL карти DERP';

  @override
  String get tailcatAddressInvalid =>
      'Недійсна адреса Tailcat (очікується tc...)';

  @override
  String get tailcatDerpMapUrlInvalid =>
      'Недійсний URL карти DERP (використовуйте https://; http:// дозволено лише для loopback або приватних IP-адрес, без вбудованих облікових даних)';

  @override
  String get tailcatScanQr => 'Сканувати QR Tailcat';

  @override
  String get shareOmittedMissingProxy =>
      'SSH-проксі, оскільки його немає у сховищі проксі цього пристрою.';

  @override
  String get shareOmittedTailscale => 'Прив’язка до мережі Tailscale.';

  @override
  String get shareOmittedCloudflareToken =>
      'Сервісний токен Cloudflare, бо він ще не синхронізований із цим пристроєм.';

  @override
  String get settingsCredentials => 'Облікові дані';

  @override
  String get tray => 'Трей';

  @override
  String get mosh => 'Mosh';

  @override
  String get moshTip =>
      'UDP-термінал із локальним передбаченням введення та роумінгом. Потрібні mosh-server і прямий доступ по UDP.';

  @override
  String get moshPrediction => 'Передбачення';

  @override
  String get moshPredictionAdaptive => 'Адаптивне';

  @override
  String get moshPredictionAlways => 'Завжди';

  @override
  String get moshPredictionNever => 'Ніколи';

  @override
  String get moshUdpPort => 'Порт UDP';

  @override
  String get moshServerPath => 'Шлях до mosh-server';

  @override
  String get moshUnavailableViaProxy =>
      'Недоступно за використання проміжного сервера, проксі, Tailscale, Tailcat або ProxyCommand.';

  @override
  String moshLastContactFmt(int sec) {
    return 'Mosh · Останній зв’язок $sec с тому';
  }

  @override
  String get moshUseSsh => 'Використовувати SSH';

  @override
  String get moshServerNotFound => 'mosh-server не знайдено на сервері.';

  @override
  String get moshUdpTimeout =>
      'Минув час очікування UDP-рукостискання. Переконайтеся, що відкрито UDP-порти 60000–61000.';

  @override
  String get appleWatchApp => 'Застосунок для годинника';

  @override
  String get settingsGroupPreferences => 'Параметри';

  @override
  String get settingsGroupDataAbout => 'Дані та про застосунок';

  @override
  String get syncReset => 'Скинути синхронізацію';

  @override
  String get syncResetLocal => 'Скинути локальний стан';

  @override
  String syncResetLocalTip(String remote) {
    return 'Очистити локальний стан синхронізації та завантажити дані з $remote повторно. Хмарні дані збережуться.';
  }

  @override
  String get syncResetRemote => 'Скинути хмарні дані';

  @override
  String syncResetRemoteTip(String remote) {
    return 'Видалити синхронізовані дані та ключ на $remote, а потім вивантажити з цього пристрою.';
  }

  @override
  String syncResetRemoteConfirm(String remote) {
    return 'Видалити синхронізовані дані та ключ синхронізації на $remote, а потім повторно вивантажити з цього пристрою? Іншим пристроям знадобиться поточний пароль резервної копії, щоб знову синхронізуватися.';
  }

  @override
  String get aboutOtherApps => 'Інші застосунки';

  @override
  String get aboutMosaicItDesc =>
      'Офлайн-приховування конфіденційних даних на пристрої';

  @override
  String get aboutLlmBoxDesc => 'Кросплатформний мультимодельний AI-клієнт';

  @override
  String get aboutMFuseDesc => 'Легка утиліта для медіа та файлів';

  @override
  String get aboutAcknowledgements => 'Подяки';

  @override
  String get aboutContributors => 'Учасники розробки';

  @override
  String get aboutParticipants => 'Учасники';

  @override
  String get aboutMapData => 'Дані карти';

  @override
  String get tagManage => 'Керування тегами';

  @override
  String get tagHidden => 'Приховано';

  @override
  String get tagDuplicate => 'Тег уже існує';

  @override
  String get tagHideInstead => 'Приховати замість видалення';

  @override
  String tagDeleteInUseTip(String tag, int count) {
    return 'Видаляє #$tag із $count елементів, не видаляючи самі елементи.';
  }

  @override
  String tagDeleteUnusedTip(String tag) {
    return 'Жоден елемент зараз не використовує #$tag. Вимкніть перемикач замість видалення, якщо хочете зберегти його на потім.';
  }

  @override
  String tagHiddenToast(String tag) {
    return 'Тег #$tag приховано';
  }

  @override
  String tagEnabledToast(String tag) {
    return 'Тег #$tag увімкнено';
  }

  @override
  String get tagBuiltIn => 'Вбудований';

  @override
  String tagEmptyState(String tag) {
    return 'Немає елементів із тегом #$tag';
  }

  @override
  String tagDeleteHiddenTip(String tag) {
    return 'Жоден елемент зараз не використовує #$tag.';
  }

  @override
  String get tagAllHidden => 'Усі теги приховано';

  @override
  String get tailscaleAccount => 'Обліковий запис Tailscale';

  @override
  String get tailscaleAccounts => 'Tailscale';

  @override
  String get tailscaleAuthMode => 'Автентифікація';

  @override
  String get tailscaleAuthInteractive => 'Інтерактивний вхід';

  @override
  String get tailscaleAuthKey => 'Ключ автентифікації';

  @override
  String get tailscaleControlUrl => 'URL сервера керування';

  @override
  String get tailscaleHostname => 'Ім’я хоста вузла';

  @override
  String get tailscaleEphemeral => 'Тимчасовий вузол';

  @override
  String get tailscaleSignIn => 'Увійти';

  @override
  String get tailscaleConnect => 'Під’єднати';

  @override
  String get tailscaleDisconnect => 'Від’єднати';

  @override
  String get tailscaleLogout => 'Вийти';

  @override
  String get tailscaleLogoutConfirm =>
      'Вийти цим пристроєм із tailnet і очистити локальний стан вузла Tailscale?';

  @override
  String get tailscaleStateConnected => 'Під’єднано';

  @override
  String get tailscaleStateConnecting => 'Під’єднання';

  @override
  String get tailscaleStateNeedsLogin => 'Потрібен вхід';

  @override
  String get tailscaleStateNeedsApproval => 'Потрібне схвалення';

  @override
  String get tailscaleStateDisconnected => 'Від’єднано';

  @override
  String get tailscaleUnavailable =>
      'Userspace Tailscale недоступний у цій збірці.';

  @override
  String get tailscalePeers => 'Вузли';

  @override
  String get tailscaleNoPeers => 'У цьому tailnet немає вузлів.';

  @override
  String tailscalePeersOnline(int online, int total) {
    return '$online/$total у мережі';
  }

  @override
  String tailscaleViewAllPeers(int count) {
    return 'Показати всі ($count)';
  }

  @override
  String tailscaleShowMobileDevices(int count) {
    return 'Показати мобільні ($count)';
  }

  @override
  String get tailscaleBatchImport => 'Пакетний імпорт';

  @override
  String termLiveSessions(int count) {
    return '$count актив.';
  }

  @override
  String get termNewShellHere => 'Новий термінал тут';

  @override
  String get hideHostAndIp => 'Приховати хост і IP';

  @override
  String get sharePlainText => 'Текст';

  @override
  String get filePreviewHex => 'Hex';

  @override
  String get filePreviewText => 'Текст';

  @override
  String get filePreviewTree => 'Дерево';

  @override
  String get filePreviewFormatted => 'Форматований';

  @override
  String get filePreviewOpenExternal => 'Відкрити системною програмою';

  @override
  String get filePreviewHead => 'Початок';

  @override
  String get filePreviewTail => 'Кінець';

  @override
  String get filePreviewJumpOffset => 'Перейти до зміщення';

  @override
  String filePreviewTruncated(int count) {
    return 'Показано перші $count елементів';
  }

  @override
  String filePreviewDownloading(String name) {
    return 'Завантаження $name';
  }

  @override
  String get filePreviewNotFound => 'Збігів не знайдено';

  @override
  String get remoteDesktopShortcuts => 'Гарячі клавіші';

  @override
  String get remoteDesktopHideToolbar => 'Сховати панель';

  @override
  String get remoteDesktopDirect => 'Напряму';

  @override
  String get remoteDesktopViaServer => 'Через сервер';

  @override
  String get remoteDesktopRightClick => 'Правий клік';

  @override
  String get remoteDesktopMiddleClick => 'Середній клік';

  @override
  String get remoteDesktopHideKeyboard => 'Сховати клавіатуру';

  @override
  String get settingsNetwork => 'Мережа';

  @override
  String get settingsGroupConnections => 'Підключення';

  @override
  String get smartNoPerm => 'Потрібен дозвіл';

  @override
  String get smartStopSudo => 'Вимкнути sudo без пароля';

  @override
  String get smartConfigure => 'Налаштувати';

  @override
  String get smartPermSheetTitle => 'Налаштування доступу до S.M.A.R.T.';

  @override
  String get smartPermSheetSub =>
      'smartctl потребує доступу на читання до блокових пристроїв. Оберіть, як надати доступ, не спричиняючи листів-попереджень sudo:';

  @override
  String get smartPermTabDisk => 'група disk';

  @override
  String get smartPermTabSudo => 'NOPASSWD';

  @override
  String get smartPermDiskNote =>
      'Додає обліковий запис до групи disk і перепідключає SSH, щоб нова група одразу набула чинності.';

  @override
  String get smartPermMonitorDiskNote =>
      'Додайте обліковий запис служби Monitor до групи disk (лише SATA/SCSI) і перезапустіть службу Monitor, щоб нова група набула чинності.';

  @override
  String get smartPermSudoNote =>
      'Записує окремий файл sudoers (/etc/sudoers.d/zz-serverbox-smartctl, 0440) і вмикає sudo без пароля для smartctl.';

  @override
  String get smartPermMonitorSudoNote =>
      'Після запису sudoers задайте SBM_SMARTCTL_SUDO=1 для служби Monitor і перезапустіть її.';

  @override
  String get smartPermApply => 'Налаштувати зараз';

  @override
  String get smartPermApplying => 'Налаштування…';

  @override
  String get smartPermApplied => 'Доступ до S.M.A.R.T. налаштовано';

  @override
  String get smartPermFailed => 'Не вдалося налаштувати';

  @override
  String get smartPermEnableRecheck => 'Увімкнути й перевірити знову';

  @override
  String get smartPermRecheck => 'Перевірити знову';

  @override
  String get smartOpenTerminal => 'Відкрити SSH-термінал';

  @override
  String permGrantGroupTitle(String group) {
    return 'Надати доступ групи $group';
  }

  @override
  String permGrantGroupSub(String group) {
    return 'Додайте цей обліковий запис до групи $group і перепідключіть SSH, щоб доступ працював без запиту sudo щоразу.';
  }

  @override
  String permGrantGroupNote(String group) {
    return 'Додає обліковий запис до групи $group і перепідключає SSH, щоб нова група одразу набула чинності.';
  }

  @override
  String permGrantGroupApplied(String group) {
    return 'Додано до групи $group';
  }

  @override
  String get routeDialMode => 'Режим підключення';

  @override
  String get routeDialModeGlobal => 'За глобальним налаштуванням';

  @override
  String get routeDialModeSequential => 'Послідовно';

  @override
  String get routeDialModeRace => 'Гонка';

  @override
  String get routeEditorSimple => 'Простий';

  @override
  String get routeEditorAdvanced => 'Розширений';

  @override
  String get routeAddRoute => 'Додати маршрут';

  @override
  String get routeHop => 'Перехід';

  @override
  String get routeHopThroughServer => 'Через сервер';

  @override
  String get routeHopThisDeviceTailscale => 'Tailscale цього пристрою';

  @override
  String get routePromoteToShared => 'Зробити спільним';

  @override
  String get routeSharedBadge => 'Спільний';

  @override
  String get routePrivateBadge => 'Приватний';

  @override
  String get routeUseSharedCredential => 'Використати спільні облікові дані';

  @override
  String get routeUseSharedNode => 'Використати спільний вузол';

  @override
  String get routePickServerNode => 'Виберіть вузол сервера';

  @override
  String get sharedCredentials => 'Спільні облікові дані';

  @override
  String get sharedNodes => 'Спільні вузли';

  @override
  String routeAffectedServers(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Стосується серверів: $count',
      one: 'Стосується 1 сервера',
      zero: 'Не використовується серверами',
    );
    return '$_temp0';
  }

  @override
  String routeAffectedNodes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Використовується вузлами: $count',
      one: 'Використовується 1 вузлом',
    );
    return '$_temp0';
  }

  @override
  String routeDeleteServerAffected(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Інших серверів через цей сервер: $count. Зачеплені маршрути буде видалено.',
      one: '1 інший сервер підключається через цей сервер. Зачеплені маршрути буде видалено.',
    );
    return '$_temp0';
  }

  @override
  String routeDeleteServerLeftEmpty(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Залишаться без активних маршрутів ($count):',
      one: '1 сервер залишиться без активних маршрутів:',
    );
    return '$_temp0';
  }

  @override
  String get routeDeleteSharedInUseTitle =>
      'Неможливо видалити: об\'єкт використовується';

  @override
  String routeDeleteSharedInUseBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Ще використовується серверами ($count). Спочатку приберіть посилання.',
      one: 'Ще використовується 1 сервером. Спочатку приберіть посилання.',
    );
    return '$_temp0';
  }

  @override
  String routeDeleteSharedNodesInUse(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Ще використовується вузлами ($count). Спочатку приберіть посилання.',
      one: 'Ще використовується 1 вузлом. Спочатку приберіть посилання.',
    );
    return '$_temp0';
  }

  @override
  String routeDeleteKeyInUse(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Використовується в облікових даних ($count). Видалення прибере цей ключ із них.',
      one: 'Використовується в 1 наборі облікових даних. Видалення прибере цей ключ із нього.',
    );
    return '$_temp0';
  }

  @override
  String get routeErrEmpty => 'Додайте принаймні один маршрут.';

  @override
  String get routeErrNoEnabled => 'Увімкніть принаймні один маршрут.';

  @override
  String get routeErrNonDestination =>
      'Призначенням маршруту може бути лише SSH, Monitor або локальний вузол.';

  @override
  String get routeErrLocalNotSole =>
      'Локальний вузол не можна вмикати разом з іншими маршрутами.';

  @override
  String get routeErrLocalAsVia =>
      'Локальний вузол не можна використовувати як перехід.';

  @override
  String get routeErrDeviceLocalHasVia =>
      'Tailscale, Tailcat і ProxyCommand не можуть використовувати перехід.';

  @override
  String get routeErrTailcatOnlySsh => 'Tailcat підтримує лише SSH.';

  @override
  String get routeErrCommandOnlySsh => 'ProxyCommand підтримує лише SSH.';

  @override
  String get routeErrViaCycle => 'Ланцюг переходів містить цикл.';

  @override
  String get routeErrMissingNode => 'Згаданий вузол більше не існує.';

  @override
  String get routeErrMissingCredential =>
      'Згадані облікові дані більше не існують.';

  @override
  String get routeErrMissingTailscale =>
      'Згаданий акаунт Tailscale більше не існує.';

  @override
  String get routeErrPendingRef => 'Згаданий об\'єкт ще синхронізується.';

  @override
  String get routeErrCredKindMismatch =>
      'Тип облікових даних не відповідає вузлу.';

  @override
  String get routeErrInvalidOwnership =>
      'Спільні об\'єкти не можуть посилатися на приватні об\'єкти.';

  @override
  String get routeWarnTitle => 'Перевірте маршрути перед збереженням';

  @override
  String get routeWarnSaveAnyway => 'Все одно зберегти';

  @override
  String routeWarnExcessiveDepth(int depth) {
    return 'Глибина ланцюга переходів ($depth) перевищує 8.';
  }

  @override
  String routeWarnTailnetNoHop(String host) {
    return '$host схожий на адресу Tailscale, але без акаунта Tailscale і без переходу.';
  }

  @override
  String routeWarnTailscaleNotInPeers(String host, String account) {
    return '$host немає серед вузлів $account. Якщо інший сервер досягає його через власний Tailscale, підключайтеся через той сервер.';
  }

  @override
  String get routeCanvasTitle => 'Топологія';

  @override
  String get routeCanvasFitView => 'Вмістити';

  @override
  String get routeCanvasAddRouteVia => 'Додати маршрут через цей вузол';

  @override
  String get routeCanvasChangeHop => 'Змінити вузол';

  @override
  String get routeCanvasDeviceAnchored => 'Лише з цього пристрою';

  @override
  String get routeBatchApply => 'Застосувати до серверів';

  @override
  String get routeBatchApplyReplace => 'Замінити маршрути';

  @override
  String get routeBatchApplyAppend => 'Додати маршрути';

  @override
  String get routeBatchKeepEndpoints =>
      'Зберігати адресу та облікові дані кожного сервера';

  @override
  String routeBatchAppliedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Маршрути застосовано до $count серверів',
      one: 'Маршрути застосовано до $count сервера',
    );
    return '$_temp0';
  }

  @override
  String routeBatchSkippedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Пропущено серверів: $count',
      one: 'Пропущено $count сервер',
    );
    return '$_temp0';
  }

  @override
  String get resolved => 'Вирішено';

  @override
  String get termTitleFormat => 'Формат заголовка термінала';

  @override
  String get termTitleFormatVars => 'Змінні';

  @override
  String get termTitleFormatPresets => 'Шаблони';

  @override
  String get termTitleVarDir => 'Короткий шлях';

  @override
  String get termTitleVarFullDir => 'Повний шлях';

  @override
  String get termTitleVarBin => 'Програма';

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
  String get termTitleSeparator => 'Роздільник';

  @override
  String get termTitleSepSpace => 'Пробіл';

  @override
  String get termTitleEmptyTrack => 'Торкніться полів нижче, щоб додати';

  @override
  String get sshRouteCloudflare => 'Cloudflare';

  @override
  String get cloudflareHostname => 'Перевизначити ім\'я хоста';

  @override
  String get cloudflareAuthBrowser => 'Вхід у браузері';

  @override
  String get cloudflareAuthServiceToken => 'Сервісний токен';

  @override
  String get cloudflareServiceTokenId => 'Client ID';

  @override
  String get cloudflareServiceTokenSecret => 'Client Secret';

  @override
  String get cloudflareServiceTokenIncomplete =>
      'Потрібні обидва: Client ID і Client Secret';

  @override
  String get cloudflareSignInTitle => 'Cloudflare Access';

  @override
  String get cloudflareOpenBrowser => 'Відкрити браузер';

  @override
  String get cloudflareBrowserNotOpened => 'Не вдалося відкрити браузер';

  @override
  String get cloudflareWaitingLogin => 'Очікування входу...';

  @override
  String get cloudflareSignedIn => 'Вхід виконано';

  @override
  String get cloudflareNotSignedIn => 'Не виконано вхід';

  @override
  String get cloudflareSignInRequired => 'Потрібен вхід у Cloudflare Access';

  @override
  String get cloudflareAccessDenied => 'Cloudflare Access відхилив запит';

  @override
  String get cloudflareSignOut => 'Вийти';

  @override
  String get cloudflareNoPolicy =>
      'На цьому хості немає політики Cloudflare Access';

  @override
  String get cloudflareLoginTimeout =>
      'Час входу в Cloudflare Access вичерпано';

  @override
  String get cloudflareMetadataInvalid =>
      'Не вдалося перевірити застосунок Cloudflare Access';

  @override
  String get cloudflareInvalidHost => 'Недійсне ім\'я хоста Cloudflare Tunnel';

  @override
  String get cloudflareInvalidCredential =>
      'Недійсний сервісний токен Cloudflare';

  @override
  String get cloudflareTunnelFailed =>
      'Не вдалося підключитися до Cloudflare Tunnel';

  @override
  String get routeErrCloudflareOnlySsh =>
      'Cloudflare Access підтримує лише SSH.';

  @override
  String get localShell => 'Локальна оболонка';

  @override
  String get localShellNotFound => 'Виконуваний файл оболонки не знайдено';

  @override
  String get hostHintTailscaleTitle => 'Адреса Tailscale';

  @override
  String get hostHintTailscaleTip =>
      'Пряме підключення потребує системного VPN; перейдіть у Розширений режим, щоб використати вузол Tailscale.';

  @override
  String get hostHintCloudflareTip =>
      'Перейдіть у Розширений режим для підключення через Cloudflare Access.';

  @override
  String get hostHintTailcatTip =>
      'Перейдіть у Розширений режим, щоб додати цю адресу як вузол Tailcat.';

  @override
  String hostHintUseHop(String hop) {
    return 'Використати $hop';
  }

  @override
  String get hostHintSwitchAdvanced => 'У Розширений';

  @override
  String get hostHintProbeCloudflare => 'Перевірити';

  @override
  String get viewConnectionTrace => 'Показати трасування';

  @override
  String get traceTopology => 'Маршрут';

  @override
  String get traceTimeline => 'Час етапів';

  @override
  String get traceThisDevice => 'Пристрій';

  @override
  String get traceNotReached => 'Не досягнуто';

  @override
  String get traceCancelled => 'Скасовано';

  @override
  String get traceEmpty => 'Немає трасування в пам\'яті';

  @override
  String get traceStageTransport => 'транспорт';

  @override
  String get traceStageVerify => 'перевірка';

  @override
  String get traceStageAuth => 'автентифікація';

  @override
  String get traceStageConfig => 'конфіг';

  @override
  String get traceModeRace => 'Паралельно';

  @override
  String get traceModeSequential => 'Послідовно';

  @override
  String traceHops(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count переходу',
      many: '$count переходів',
      few: '$count переходи',
      one: '$count перехід',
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
  String get traceNetCellular => 'Мобільна';

  @override
  String get traceNetEthernet => 'Ethernet';

  @override
  String get traceNetVpn => 'VPN';

  @override
  String get traceNetBluetooth => 'Bluetooth';

  @override
  String get traceNetSatellite => 'Супутник';

  @override
  String get traceNetOther => 'Інша';

  @override
  String get traceNetNone => 'Немає мережі';

  @override
  String get traceNetUnknown => 'Невідомо';

  @override
  String get traceFailUnreachable => 'Недоступно';

  @override
  String get traceFailVerifyMismatch => 'Ключ не збігся';

  @override
  String get traceFailFirstContact => 'Не перевірено';

  @override
  String get traceFailAuth => 'Помилка входу';

  @override
  String get traceFailProxyDenial => 'Відмова проксі';

  @override
  String get traceFailUserDecision => 'Скасовано';

  @override
  String get traceFailConfig => 'Помилка конф.';

  @override
  String get traceNodeLocal => 'Локальний';
}
