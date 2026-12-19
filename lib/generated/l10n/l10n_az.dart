// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'l10n.dart';

// ignore_for_file: type=lint

/// The translations for Azerbaijani (`az`).
class AppLocalizationsAz extends AppLocalizations {
  AppLocalizationsAz([String locale = 'az']) : super(locale);

  @override
  String get crashCollect => 'Diaqnostika məlumatları';

  @override
  String get crashCollectIntro =>
      'ServerBox işlədiyi müddətdəki məlumatları problemləri araşdırıb həll etməyimizə kömək etmək üçün qeydə alır.';

  @override
  String get crashCollectNone => 'Heç nə';

  @override
  String get crashCollectNoneTip =>
      'Hesabat yalnız bu cihazda saxlanılır. Tətbiq çökdükdən sonra onu əl ilə göndərə bilərsən.';

  @override
  String get crashCollectBasic => 'Əsas məlumatlar';

  @override
  String get crashCollectBasicTip =>
      'Yalnız çökmə məlumatları daxil edilir; jurnal və performans məlumatları daxil edilmir. **Bu məlumatlar tətbiqi təkmilləşdirməyə və problemləri həll etməyə kömək edir.**';

  @override
  String get crashCollectFooter =>
      'Hansı səviyyəni seçməyindən asılı olmayaraq, qeydə alınarkən məlum server adları, ünvanları və istifadəçi adları yer tutucularla əvəz edilir. Məlumatların toplanma səviyyəsini sonra parametrlərdən dəyişə bilərsən.';

  @override
  String get privacy => 'Məxfilik';

  @override
  String get privacyPolicy => 'Məxfilik siyasəti';

  @override
  String get crashLastRunFailed =>
      'ServerBox son dəfə işləyərkən gözlənilmədən bağlandı.';

  @override
  String get crashReportTitle => 'Qəza hesabatı';

  @override
  String get crashReportHint =>
      'Bu, əvvəlki işə salınmanın jurnalıdır. Məlum server adları və ünvanları yer tutucularla əvəz olunub, lakin başqa təfərrüatlar qala bilər. Göndərməzdən əvvəl diqqətlə oxu.';

  @override
  String get crashReportSubmit => 'Kopyala və bildir';

  @override
  String get preReleaseUpdates => 'Önizləmə versiyası yeniləmələrini qəbul et';

  @override
  String get addSystemPrivateKeyTip =>
      'Hazırda məxfi açar yoxdur. Sistemdəki açarı (~/.ssh/id_rsa) əlavə etmək istəyirsən?';

  @override
  String get added2List => 'Tapşırıq siyahısına əlavə edildi';

  @override
  String get askAi => 'AI-dan soruş';

  @override
  String get askAiInsertTerminal => 'Terminala daxil et';

  @override
  String get remoteDesktop => 'Uzaq masaüstü';

  @override
  String get askAiRiskReadOnly => 'Yalnız oxuma';

  @override
  String get askAiRiskCaution => 'Sistemi dəyişir';

  @override
  String get askAiRiskUnvetted => 'Yoxlanılmamış host';

  @override
  String get askAiRiskDestructive => 'Yüksək risk';

  @override
  String get askAiHistory => 'Söhbət tarixçəsi';

  @override
  String get askAiNewConversation => 'Yeni söhbət';

  @override
  String get askAiUntitledConversation => 'Adsız';

  @override
  String get askAiRenameConversation => 'Söhbətin adını dəyiş';

  @override
  String get askAiDeleteConversationTitle => 'Bu söhbət silinsin?';

  @override
  String get askAiDeleteConversationTip =>
      'Söhbəti bu cihazdan silir. Geri qaytarmaq mümkün deyil.';

  @override
  String get agentNoConversations => 'Yadda saxlanmış söhbət yoxdur';

  @override
  String get agentClearTerminalHistoryTitle =>
      'Bu terminalın söhbətləri təmizlənsin?';

  @override
  String get agentClearTerminalHistoryTip =>
      'Bu serverin terminalındakı söhbətlər bu cihazdan silinəcək. Geri qaytarmaq mümkün deyil.';

  @override
  String get agentClearAllHistoryTitle =>
      'Bu cihazdakı bütün söhbətlər təmizlənsin?';

  @override
  String get agentClearAllHistoryTip =>
      'Hər serverin terminalındakı söhbətlər daxil olmaqla, bu cihazdakı bütün Agent söhbətləri silinəcək. Geri qaytarmaq mümkün deyil.';

  @override
  String get agentTransfer => 'İdxal və ya ixrac';

  @override
  String get agentExportMarkdown => 'Markdown kimi ixrac et';

  @override
  String get agentExportJson => 'JSON kimi ixrac et';

  @override
  String get agentExportListMarkdown => 'Siyahını Markdown kimi ixrac et';

  @override
  String get agentExportListJson => 'Siyahını JSON kimi ixrac et';

  @override
  String get agentExportAll => 'Bütün söhbətləri ixrac et';

  @override
  String get agentImport => 'Söhbətləri idxal et';

  @override
  String get agentImportInvalid => 'Bu fayl Agent söhbət ixracı deyil.';

  @override
  String get agentImportNone => 'İdxal ediləcək yeni söhbət yoxdur.';

  @override
  String agentImportResult(int imported, int skipped) {
    return '$imported idxal edildi. Artıq mövcud olan $skipped ötürüldü.';
  }

  @override
  String get agentSshTerminal => 'Terminal';

  @override
  String get agentCommandMayStillRun =>
      'Dayandırılan əmr serverdə hələ də işləyə bilər.';

  @override
  String get agentToolShell => 'Əmr örtüyü';

  @override
  String get agentToolReadFile => 'Faylı oxu';

  @override
  String get agentToolWriteFile => 'Fayla yaz';

  @override
  String get floatOverTabs => 'Digər vərəqlərin üzərində göstər';

  @override
  String get agentToolSshConnect => 'SSH ilə əlaqə qur';

  @override
  String get agentToolSshDisconnect => 'SSH əlaqəsini kəs';

  @override
  String get agentSshConnectTitle => 'Yeni hostla əlaqə qur';

  @override
  String get agentAuthMethod => 'Autentifikasiya';

  @override
  String get agentSshConnectTip =>
      'Agent SSH bağlantısı yaratmaq istəyir. Parolu burada daxil et.';

  @override
  String get agentAdHocSessions => 'Müvəqqəti əlaqələr';

  @override
  String get agentSaveServerTitle => 'Server kimi yadda saxla';

  @override
  String get agentSaveServerTip =>
      'Bu hostun məlumatları və daxil etdiyin parol bu cihazda saxlanılacaq.';

  @override
  String get agentMonitorOptional => 'Monitor (istəyə bağlı)';

  @override
  String get authFailTip => 'Autentifikasiya uğursuz oldu. Məlumatları yoxla';

  @override
  String get autoConnect => 'Avtomatik əlaqə qur';

  @override
  String get autoRun => 'Avtomatik icra et';

  @override
  String get autoUpdateHomeWidget =>
      'Ana ekran vidcetinin avtomatik yenilənməsi';

  @override
  String get availableTabs => 'Mövcud vərəqlər';

  @override
  String get backupEncrypted => 'Ehtiyat nüsxə şifrələnib';

  @override
  String get backupPassword => 'Ehtiyat nüsxə parolu';

  @override
  String get backupPasswordRemoveSynced =>
      'Eyni iCloud Açar Zəncirindən istifadə edən bütün cihazlardan ehtiyat nüsxə parolu silinəcək. Yeni parol təyin edilənə qədər sinxronlaşdırma dayandırılacaq.';

  @override
  String get backupPasswordRemoved => 'Ehtiyat nüsxə parolu silindi';

  @override
  String get backupPasswordSet => 'Ehtiyat nüsxə parolu təyin edildi';

  @override
  String get backupPasswordTip =>
      'Ehtiyat nüsxələri və sinxronlaşdırılan məlumatları şifrələyir. Bütün cihazlarda eyni parol istifadə olunmalıdır; bir cihazda dəyişdirdikdə digər cihazlarda da yeni parolu daxil edin.';

  @override
  String get backupPasswordRequired =>
      'Ehtiyat nüsxələr üçün ehtiyat nüsxə parolu tələb olunur';

  @override
  String get backupPasswordWrong => 'Ehtiyat nüsxə parolu yanlışdır';

  @override
  String get connectAll => 'Hamısı ilə əlaqə qur';

  @override
  String get disconnectAll => 'Bütün əlaqələri kəs';

  @override
  String get distIcon => 'Distributiv nişanları';

  @override
  String get distIconIntroLegal =>
      'Nişan yalnız bu cihazın uzaq sistemdən oxuduğu məlumatı göstərir. Bu məlumat yanlış və ya köhnəlmiş ola bilər, törəmə sistemi, yenidən yığılmış buraxılışı və ya konkret versiyanı müəyyən etmir. Sistem müəyyən edilə bilmədikdə sadə işarə göstərilir.\n\nHər nişan müvafiq sahibinin əmtəə nişanıdır və yalnız təmsil etdiyi sistemə istinad etmək üçün istifadə olunur.';

  @override
  String get distIconTip =>
      'Hər serverin yanında işlətdiyi güman edilən sistemin kiçik nişanını göstər.';

  @override
  String get distNameMap => 'Ad əvəzləmələri';

  @override
  String get distNameMapTip =>
      'Yalnız distributivin nişan faylı host edilən yerdə tətbiqin istifadə etdiyi addan fərqli adla saxlanılırsa konfiqurasiya et. Açar tətbiqin istifadə etdiyi ad, dəyər isə faylın həqiqi adıdır. Çatışmayan nişan yoxdursa, boş saxla.';

  @override
  String get logoUrl => 'Loqonun URL ünvanı';

  @override
  String get logoUrlTip =>
      'Serverin öz səhifəsinin yuxarısında öz rəngləri ilə göstərilən böyük şəkil.';

  @override
  String get globe => 'Qlobus';

  @override
  String get locationTip =>
      'Bu serverin qlobusda göstərildiyi yer. Əvvəlcə enlik, sonra uzunluq, dərəcə ilə. Məsələn, 39.9042, 116.4074.';

  @override
  String get markUrl => 'Nişanın URL ünvanı';

  @override
  String get markUrlTip =>
      'Siyahılarda server adının yanındakı kiçik nişan. Boş olduqda nişan göstərilmir.\n\nLoqo ilə eyni şəkil deyil';

  @override
  String get navTabMenuTip =>
      'Vərəqdəki bütün serverlərə eyni anda qoşulmaq və ya əlaqəni kəsmək üçün vərəqi basıb saxla, yaxud siçanın sağ düyməsi ilə kliklə.';

  @override
  String nTags(int count) {
    return '$count etiket';
  }

  @override
  String get remoteBackupPasswordRequired =>
      'Uzaq ehtiyat nüsxələr üçün boş olmayan ehtiyat nüsxə parolu tələb olunur';

  @override
  String get monitorHttpsRequired =>
      'HTTP istifadəsinə icazə verilməyibsə, uzaq Monitor üçün HTTPS tələb olunur.';

  @override
  String get monitorAllowInsecureHttp => 'HTTP istifadəsinə icazə ver';

  @override
  String get plainHttpTitle => 'Bu Monitor şifrələnməmiş HTTP istifadə edir';

  @override
  String get plainHttpTip =>
      'Parol və tətbiqin soruşduğu bütün məlumatlar şifrələnmədən ötürüləcək. Bağlantıya icazə verənədək heç bir məlumat göndərilmir.';

  @override
  String get allowForThisServer => 'Bu server üçün icazə ver';

  @override
  String get viewError => 'Xətaya bax';

  @override
  String get copyConnectionTrace => 'Bağlantı izini kopyala';

  @override
  String get monitorAllowInsecureHttpTip =>
      'Yalnız Tailscale kimi ötürülməni özü şifrələyən etibarlı özəl şəbəkədə';

  @override
  String monitorHttpTip(String url) {
    return 'SSH vasitəsilə əmrlər icra etmək əvəzinə bu serverin vəziyyətini **Monitor**-un HTTP API-si ilə oxu.\n\nƏvvəlcə serverdə Monitor quraşdırılmalıdır; qrafikləri, Watch tətbiqini və ana ekran vidcetlərini mümkün edən odur.\n\n[Monitor-un quraşdırılması]($url)';
  }

  @override
  String get backupThemesNotRestored =>
      'Bərpa edildi, bu mövzular istisna olmaqla. Onları mövzu mağazasından və ya gəldikləri fayldan yenidən quraşdırın.';

  @override
  String get icloudBackupStateConflict => 'Ziddiyyət aşkarlandı';

  @override
  String get bgRun => 'Arxa planda işlət';

  @override
  String get bgRunTip =>
      'Bu keçid yalnız proqramın arxa planda işləməyə cəhd edəcəyini bildirir. Arxa planda işləyə bilməsi müvafiq icazənin aktiv olub-olmamasından asılıdır. AOSP əsaslı Android ROM sistemlərində bu tətbiq üçün \"Batareya optimallaşdırması\" funksiyasını söndür. MIUI / HyperOS üçün enerjiyə qənaət siyasətini \"Məhdudiyyətsiz\" olaraq dəyiş.';

  @override
  String get trayReadings => 'Göstəricilər';

  @override
  String get trayChart => 'Qrafik';

  @override
  String get trayChartNone => 'Yoxdur';

  @override
  String get trayCompact => 'Yığcam sətirlər';

  @override
  String get trayCompactTip =>
      'Hər server üçün bir sətir, qrafiksiz. Linux həmişə birsətirli düzülüşdən istifadə edir, çünki onun panel menyusu xüsusi düzülüş deyil, mətn etiketi ötürən D-Bus vasitəsilə göndərilir; seçilmiş qrafik yenə də şəkil kimi daxil edilə bilər.';

  @override
  String get trayKeepRunning => 'Sistem panelində işləməyə davam et';

  @override
  String get trayKeepRunningTip =>
      'Pəncərəni bağladıqda tətbiq menyu sətrində və ya bildiriş sahəsində qalaraq serverlərini izləməyə davam edir. Bağlama düyməsinin tətbiqi sonlandırması üçün bunu söndür.';

  @override
  String get desktopStartup => 'Başlanğıc';

  @override
  String get launchAtLogin => 'Girişdə avtomatik başlat';

  @override
  String get startMinimized => 'Sistem panelinə kiçildilmiş başlat';

  @override
  String get bgRunNeedsNotification =>
      'Arxa planda işləmək üçün daimi bildiriş lazımdır, lakin tətbiqin bildiriş icazəsi yoxdur. Bildirişlərə icazə vermək üçün toxun.';

  @override
  String get clearAllStatsContent =>
      'Bütün server əlaqə statistikasını təmizləmək istədiyinə əminsən? Bu əməliyyatı geri qaytarmaq mümkün deyil.';

  @override
  String get clearAllStatsTitle => 'Bütün statistikanı təmizlə';

  @override
  String get clearAllSettings => 'Bütün parametrləri sil';

  @override
  String clearServerStatsContent(String serverName) {
    return '\"$serverName\" serverinin əlaqə statistikasını təmizləmək istədiyinə əminsən? Bu əməliyyatı geri qaytarmaq mümkün deyil.';
  }

  @override
  String clearServerStatsTitle(String serverName) {
    return '$serverName statistikasını təmizlə';
  }

  @override
  String get clearThisServerStats => 'Bu serverin statistikasını təmizlə';

  @override
  String get closeAfterSave => 'Yadda saxla və bağla';

  @override
  String get collapseUITip =>
      'İnterfeysdəki uzun siyahıların standart olaraq yığılması';

  @override
  String get connectionDetails => 'Əlaqə təfərrüatları';

  @override
  String get connectionStats => 'Əlaqə statistikası';

  @override
  String get connectionStatsDesc =>
      'Server əlaqələrinin uğur göstəricisinə və tarixçəsinə bax';

  @override
  String get containerTrySudoTip =>
      'Məsələn, tətbiqdə istifadəçi adı aaa kimi təyin edilib, Docker isə root istifadəçisi altında quraşdırılıbsa, bu seçimi aktivləşdirmək lazımdır.';

  @override
  String get containerSudoPasswordRequired =>
      'Docker-ə daxil olmaq üçün sudo parolu lazımdır. Parolu daxil et.';

  @override
  String get containerSudoPasswordIncorrect =>
      'sudo parolu yanlışdır və ya bu hesabın sudo icazəsi yoxdur. Yenidən cəhd et.';

  @override
  String get copyPath => 'Yolu kopyala';

  @override
  String get customCmd => 'Fərdi əmrlər';

  @override
  String get deleteServers => 'Serverləri toplu şəkildə sil';

  @override
  String get deleteDirRecursive => 'Qovluğu və içindəkilərin hamısını sil';

  @override
  String get dirEmpty => 'Qovluğun boş olduğuna əmin ol.';

  @override
  String get discoverSshServers => 'SSH serverlərini tap';

  @override
  String get discoveryFailed => 'Aşkarlama uğursuz oldu';

  @override
  String get distro => 'Distributiv';

  @override
  String get diskHealth => 'Diskin sağlamlığı';

  @override
  String dl2Local(String fileName) {
    return '$fileName bu cihaza endirilsin?';
  }

  @override
  String get dockerEmptyRunningItems =>
      'İşləyən konteyner yoxdur.\nBunun səbəbi aşağıdakılar ola bilər:\n- Docker quraşdıran istifadəçi tətbiqdə təyin edilmiş istifadəçi adı ilə eyni deyil.\n- DOCKER_HOST mühit dəyişəni düzgün oxunmayıb. Onu terminalda `echo \$DOCKER_HOST` əmrini icra edərək əldə edə bilərsən.';

  @override
  String get dockerProjectOther => 'Digər';

  @override
  String get dockerPruneTip =>
      'Diskdə yer boşaltmaq üçün istifadə olunmayan məlumatları sil';

  @override
  String get editVirtKeys => 'Virtual düymələr';

  @override
  String get editorHighlightTip =>
      'Hazırda kodun rənglənməsi ideal sürətlə işləmir. Məhsuldarlığı artırmaq üçün onu söndürmək olar.';

  @override
  String get envVars => 'Mühit dəyişəni';

  @override
  String get extraArgs => 'Əlavə arqumentlər';

  @override
  String fileTooLarge(String file, String size, String sizeMax) {
    return '“$file” faylının ölçüsü $size-dir və $sizeMax həddini keçir.';
  }

  @override
  String changedElsewhereOverwrite(String name) {
    return '\'$name\' açıldıqdan sonra başqa yerdə dəyişdirilib. Üzərinə yazılsın?';
  }

  @override
  String fileChangedOverwrite(String file) {
    return '\'$file\' açıldıqdan sonra serverdə dəyişdirilib. Üzərinə yazılsın?';
  }

  @override
  String get fileDirGone => 'Bu qovluq artıq burada yoxdur';

  @override
  String get fileDirGoneTip => 'Silinib və ya adı dəyişdirilib';

  @override
  String get fullScreen => 'Tam ekran';

  @override
  String get fullScreenAllServers => 'Bütün serverlər';

  @override
  String get fullScreenOneServer => 'Bir server';

  @override
  String fullScreenConnectedFmt(int connected, int total) {
    return '$connected / $total qoşulub';
  }

  @override
  String get fullScreenExit => 'Tam ekrandan çıx';

  @override
  String get fullScreenJitter => 'Ekran yanmasından qoruma';

  @override
  String get fullScreenTip =>
      'Cihaz üfüqi vəziyyətə çevrildikdə tam ekran rejimi aktivləşdirilsin? Bu seçim yalnız server vərəqinə aiddir.';

  @override
  String get goto => 'Keç';

  @override
  String get homeTabs => 'Ana səhifə vərəqləri';

  @override
  String get homeTabsCustomizeDesc =>
      'Ana səhifədə görünən vərəqləri və onların sırasını fərdiləşdir';

  @override
  String get image => 'Obraz';

  @override
  String get macDmgImportDenied =>
      'macOS əvvəlki buraxılışın məlumatlarını oxumağa icazə vermədi';

  @override
  String get macDmgImported => 'Əvvəlki buraxılışın məlumatları idxal edildi';

  @override
  String get macDmgImportFailed =>
      'Əvvəlki buraxılışın məlumatlarını oxumaq mümkün olmadı';

  @override
  String get macDmgTitle => 'DMG buraxılışı';

  @override
  String get showHiddenFiles => 'Gizli faylları göstər';

  @override
  String get sshKeyAlgorithm => 'Alqoritm';

  @override
  String get sshKeyComment => 'Şərh';

  @override
  String get sshKeyGenerate => 'Açar cütü yarat';

  @override
  String get sshKeyGenerating => 'Yaradılır…';

  @override
  String sshKeyLockedFmt(String name) {
    return '[$name] məxfi açarının kilidi açılmadı.';
  }

  @override
  String get sshKeyPassphraseTip =>
      'İstəyə bağlıdır. Parol ifadəsi olan açar şifrələnmiş şəkildə saxlanılır və əlaqə bu açardan ilk dəfə istifadə etdikdə parol ifadəsi soruşulur.';

  @override
  String get sshKeyPassphraseWrong => 'Parol ifadəsi yanlışdır.';

  @override
  String get sshKeyPublicKey => 'Açıq açar';

  @override
  String get sshKeyPublicKeyTip =>
      'Bu sətri serverdə ~/.ssh/authorized_keys faylının sonuna əlavə et.';

  @override
  String get sshKeyRecommended => 'Tövsiyə olunur';

  @override
  String get rememberKeyPassphrase => 'Açar parol ifadələrini yadda saxla';

  @override
  String get rememberKeyPassphraseTip =>
      'Yenidən başlatmadan sonra təkrar soruşulmaması üçün şifrələnmiş məxfi açarların parol ifadələrini yadda saxlayır. Söndürüldükdə bu cihazda saxlanılmış parol ifadələri silinir.';

  @override
  String sshKeyUnlockTip(String name) {
    return '[$name] məxfi açarının parol ifadəsini daxil et.';
  }

  @override
  String get ungrouped => 'Qruplaşdırılmayıb';

  @override
  String get containerReclaimable => 'Geri alına bilən';

  @override
  String get unused => 'İstifadə olunmur';

  @override
  String get dangling => 'İstinadsız';

  @override
  String get pruneUnusedImages => 'İstifadə olunmayan obrazları sil';

  @override
  String get pruneDanglingImages => 'İstinadsız obrazları sil';

  @override
  String get pruneImages => 'Obrazları təmizlə';

  @override
  String get unusedTaggedImages => 'İstifadə olunmayan etiketli obrazlar';

  @override
  String get pruneDanglingImagesTip => 'Yalnız istinadsız obrazları silir.';

  @override
  String get pruneUnusedImagesTip =>
      'Heç bir konteynerin istifadə etmədiyi etiketli obrazları da sil.';

  @override
  String get includeUnusedVolumesTip =>
      'Heç bir konteynerin istifadə etmədiyi saxlama həcmlərini də sil.';

  @override
  String get pruneCommandPreview => 'Əmrin önbaxışı';

  @override
  String get pruneForceSshTip =>
      '-f interaktiv sorğunu ötürür və SSH üzərindən icra zamanı həmişə aktivdir.';

  @override
  String get pruneVolumes => 'Saxlama həcmlərini təmizlə';

  @override
  String get pruneUnusedData => 'İstifadə olunmayan məlumatları sil';

  @override
  String get pull => 'Çək';

  @override
  String get invalidHostFormat =>
      'Host formatı yanlışdır. Yalnız IPv4, IPv6 və domen simvollarına icazə verilir.';

  @override
  String nameAlreadyExistsFmt(String name) {
    return '\"$name\" artıq mövcuddur';
  }

  @override
  String get noJumpServerAvailable => 'Mövcud vasitəçi server yoxdur.';

  @override
  String get keepForeground => 'Tətbiqi ön planda saxla!';

  @override
  String get keepStatusWhenErr => 'Serverin son vəziyyətini saxla';

  @override
  String get keepStatusWhenErrTip =>
      'Yalnız skript icrası zamanı xəta baş verdikdə';

  @override
  String get keyAuth => 'Açarla autentifikasiya';

  @override
  String get lastFailure => 'Son uğursuzluq';

  @override
  String get lastSuccess => 'Son uğurlu cəhd';

  @override
  String get letterCache => 'Adi klaviatura daxiletməsi';

  @override
  String get letterCacheTip =>
      'Aktivləşdirildikdə daxiletmə adi IME vasitəsilə aparılır. Bu, bəzi sistemlərdə terminalda təhlükəsiz klaviatura sorğularının qarşısını ala bilər.';

  @override
  String get linuxShellTip =>
      'Terminalın başladacağı əmr örtüyü. Boş olduqda /bin/sh bərpa olunur.';

  @override
  String get linuxDnsTip =>
      'DNS serverləri. Boş saxladıqda standart ayarlar istifadə olunur.';

  @override
  String get linuxMirrorTip =>
      'Seçilmiş distributiv üçün paket güzgüsü. Boş saxladıqda standart güzgü istifadə olunur.';

  @override
  String linuxMirrorOf(String distro) {
    return '$distro güzgüsü';
  }

  @override
  String madeWithLove(String myGithub) {
    return '❤️ ilə $myGithub tərəfindən hazırlanıb';
  }

  @override
  String get maxRetryCount => 'Serverə yenidən qoşulma cəhdlərinin sayı';

  @override
  String get mirror => 'Güzgü serveri';

  @override
  String get needRestart => 'Tətbiq yenidən başladılmalıdır';

  @override
  String get newContainer => 'Yeni konteyner';

  @override
  String get noConnectionStatsData => 'Əlaqə statistikası məlumatları yoxdur';

  @override
  String get noPrivateKeyTip =>
      'Məxfi açar mövcud deyil. Silinmiş ola bilər və ya konfiqurasiya xətası var.';

  @override
  String get noPromptAgain => 'Bir daha soruşma';

  @override
  String get openLastPath => 'Son yolu aç';

  @override
  String get openLastPathTip =>
      'Hər server üçün çıxış zamanı açıq olan yol ayrıca yadda saxlanılır';

  @override
  String get parseContainerStatsTip =>
      'Docker resurs istifadəsi vəziyyətinin təhlili nisbətən yavaşdır.';

  @override
  String get privateKey => 'Məxfi açar';

  @override
  String privateKeyNotFoundFmt(String keyId) {
    return '[$keyId] məxfi açarı tapılmadı.';
  }

  @override
  String get bmcPowerOnAction => 'İşə sal';

  @override
  String get bmcShutdown => 'Söndür';

  @override
  String get bmcForceOff => 'Məcburi söndür';

  @override
  String get restart => 'Yenidən başlat';

  @override
  String get bmcPowerCycle => 'Söndür və yenidən işə sal';

  @override
  String bmcPowerConfirm(String server, String resetType) {
    return 'Bu sorğu $server serverinə göndərilsin? Xidmətdən \"$resetType\" istəniləcək';
  }

  @override
  String get bmcPowerDone => 'Enerji vəziyyəti dəyişdi';

  @override
  String get bmcPowerAccepted =>
      'Qəbul edildi, lakin enerji vəziyyəti dəyişməyib. Normal tamamlanma əməliyyat sistemindən asılıdır';

  @override
  String get bmcPowerUnsupported =>
      'Bu xidmət bu əməliyyat növünü dəstəkləmir.';

  @override
  String get bmcUnauthorized => 'BMC hesabı qəbul etmədi';

  @override
  String get bmcAccountMissing => 'Bu BMC üçün hesab təyin edilməyib';

  @override
  String get bmcPowerOn => 'İşləyir';

  @override
  String get bmcPowerOff => 'Söndürülüb';

  @override
  String get bmcCertRejected =>
      'Sertifikat rədd edildi. Server parametrlərində onu yoxla';

  @override
  String get bmcNotAService => 'Bu ünvanda Redfish xidməti yoxdur';

  @override
  String get bmcNoSystem => 'Xidmət heç bir sistem barədə məlumat verməyib.';

  @override
  String get bmcSensorsTruncated => 'Yalnız ilk sensorlar göstərilir';

  @override
  String get bmcMultipleSystems => 'Yalnız ilk sistem göstərilir';

  @override
  String get bmcTip =>
      'BMC ana platada yerləşən ayrıca kompüterdir və hostun əməliyyat sistemi əlçatmaz olduqda belə ona müraciət etmək mümkündür. Burada konfiqurasiya edildikdə server sönülü və ya donmuş vəziyyətdə olarkən enerji vəziyyəti və avadanlıq sensorları barədə məlumat verə bilər. Təxminən 2016-cı ildən bəri əksər müəssisə avadanlıqlarında olan Redfish tələb olunur.';

  @override
  String get bmcCert => 'Sertifikat';

  @override
  String get bmcCertPinned => 'Yoxlanılıb və sabitlənib';

  @override
  String get bmcCertUnreviewed =>
      'Hələ yoxlanılmayıb. Sertifikata baxmaq üçün toxun';

  @override
  String get bmcCertExpired => 'Müddəti bitib.';

  @override
  String get bmcAddrInvalid =>
      'BMC ünvanı URL olmalıdır, məsələn, https://10.0.0.9';

  @override
  String privateKeyFileUnreadable(String path, String reason) {
    return 'Məxfi açar faylı $path oxuna bilmir: $reason';
  }

  @override
  String get pushToken => 'Push tokeni';

  @override
  String get liveActivity => 'Canlı fəaliyyət';

  @override
  String get liveActivityTip =>
      'Terminal seanslarını kilid ekranında və Dynamic Island-da göstərir. Serverin adı və bağlantı vəziyyəti kilidi açmadan görünür.';

  @override
  String get liveActivitySystemDisabled =>
      'iOS buna icazə vermir. Açarlar «Settings › ServerBox › Live Activities» və «Settings › Face ID & Passcode › Live Activities» bölmələrindədir.';

  @override
  String get proxyCommandNeedsLinux =>
      'ProxyCommand bu cihazın Linux mühitində işləyir. Əvvəlcə bir Linux sistemi quraşdırın.';

  @override
  String get pvePasswordRequired =>
      'PVE parolu tələb olunur. Onu server parametrlərində təyin et.';

  @override
  String get pveOtpRequired =>
      'Bu PVE serverində iki amilli autentifikasiya aktivdir. OTP kodunu daxil et.';

  @override
  String get pveOtpCodeRequired => 'OTP kodu tələb olunur.';

  @override
  String get pveOtpVerificationFailed =>
      'OTP yoxlaması uğursuz oldu. Yeni kodla yenidən cəhd et.';

  @override
  String get pveOtpTitle => 'OTP yoxlaması';

  @override
  String get pveOtpLabel => 'OTP kodu';

  @override
  String get pveInvalidResponseBody =>
      'PVE girişi etibarsız cavab gövdəsi qaytardı.';

  @override
  String get pveInvalidResponseData =>
      'PVE giriş cavabında etibarlı data sahəsi yoxdur.';

  @override
  String get pveMissingAuthTicket =>
      'PVE girişi uğurlu oldu, lakin autentifikasiya bileti qaytarılmadı.';

  @override
  String get pveLoadingConnect => 'Əlaqə qurulur...';

  @override
  String get pvePassword => 'PVE parolu';

  @override
  String get pvePasswordHint =>
      'SSH açarı ilə autentifikasiya zamanı da daxil edilməlidir.';

  @override
  String get read => 'Oxu';

  @override
  String get recentConnections => 'Son əlaqələr';

  @override
  String get rememberPwdInMem => 'Parolu yaddaşda saxla';

  @override
  String get rememberPwdInMemTip =>
      'Bu parol konteynerləri idarə etmək, sistemi dayandırmaq və digər əməliyyatlar üçün lazımdır.';

  @override
  String get remotePath => 'Uzaq yol';

  @override
  String rootfsUpdateTip(
    String distro,
    String installed,
    String latest,
    String pm,
  ) {
    return 'Hazırda $distro $installed quraşdırılıb; $latest versiyasına yeniləmək mümkündür. Yeniləmə bütün konteyneri yenidən endirib əvəz edəcək, buna görə $pm daxilindəki məlumatlar itəcək.';
  }

  @override
  String linuxSystemInUse(String name) {
    return '$name sistemini silməzdən əvvəl ondakı terminalları bağla';
  }

  @override
  String get rootfsSubtitle => 'Bu cihazda Linux istifadəçi mühiti';

  @override
  String rootfsInstallTip(String distro, String version, int size) {
    return '$distro $version endirilir (təxminən $size MB) və bu cihazda arxivdən çıxarılır.';
  }

  @override
  String get sameIdServerExist => 'Bu ID ilə server artıq mövcuddur.';

  @override
  String get second => 'san';

  @override
  String get serverFilesUnavailableTip =>
      'Bu serverə SSH ilə qoşulmaq, yaxud Monitor-u quraşdırıb fayl API-sini aktivləşdirmək lazımdır.';

  @override
  String get back => 'Geri qayıt';

  @override
  String get history => 'Tarixçə';

  @override
  String get homeDir => 'Ev qovluğu';

  @override
  String selected(int count) {
    return '$count seçilib';
  }

  @override
  String get sendTo => 'Göndər…';

  @override
  String get serverFuncBtns => 'Server funksiya düymələri';

  @override
  String get serverOrder => 'Serverlərin sırası';

  @override
  String get serverOverview => 'Server icmalı';

  @override
  String get serverOverviewTip =>
      'Server siyahısının yuxarısında icmalı və açıq serverin üstündə server panelini göstərir';

  @override
  String get serverTabEmpty => 'Hələ server yoxdur';

  @override
  String get serverTabConnBadge => 'Server vərəqində göstərilən bağlantı sayı';

  @override
  String get serverTabConnBadgeTip =>
      'Qoşulmuş serverlərin sayı, məsələn, 2/4.';

  @override
  String get serverTabRequired => 'Server vərəqi silinə bilməz';

  @override
  String get shareCodeHint =>
      'Bu rəqəmləri alıcıya ayrıca bildir. Onlar QR koduna daxil edilmir.';

  @override
  String get shareCodePrompt => '6 rəqəmli kod';

  @override
  String get shareCodeTitle => 'Birdəfəlik kod';

  @override
  String get shareExpired => 'Bu paylaşımın müddəti bitib. Yenisini istə.';

  @override
  String get shareImportFile => 'Paylaşılan fayldan';

  @override
  String get shareImportTitle => 'Paylaşılan serveri idxal et';

  @override
  String get shareIncludesKey => 'Paylaşıma məxfi açar daxildir.';

  @override
  String get shareOmittedBmc =>
      'BMC giriş məlumatları. Ünvan daxil edilib, lakin giriş məlumatları daxil edilməyib.';

  @override
  String get shareOmittedJump =>
      'Vasitəçi server, çünki bu cihazda ayrıca server kimi saxlanılır.';

  @override
  String get shareOmittedKeyPath =>
      'Açar faylı, çünki onun yolu yalnız bu cihazda etibarlıdır.';

  @override
  String get shareOmittedMissingKey =>
      'Məxfi açar, çünki bu cihazın açar anbarında yoxdur.';

  @override
  String get shareOmittedTip =>
      'Daxil edilməyib; alıcı bunları konfiqurasiya etməlidir:';

  @override
  String get sharePassphraseTip =>
      'Bu parol ifadəsi faylı şifrələyir. Serveri idxal etmək üçün alıcıya bu ifadə lazımdır və onu bərpa etmək mümkün deyil.';

  @override
  String shareQrTip(int minutes) {
    return 'Bu QR kodundakı əlaqə təfərrüatları şifrələnib. Paylaşımın müddəti $minutes dəqiqədən sonra bitir.';
  }

  @override
  String get shareScanQr => 'QR kodunu skan et';

  @override
  String shareServerExists(String name) {
    return 'Bu cihazdakı “$name” artıq bu ünvandan istifadə edir. Yenə də idxal edilsin?';
  }

  @override
  String get shareTooBigForQr => 'QR kodu üçün çox böyükdür. Fayl kimi paylaş.';

  @override
  String get shareTooNew =>
      'Bu paylaşım ServerBox tətbiqinin daha yeni versiyası ilə yaradılıb. Açmaq üçün tətbiqi yenilə.';

  @override
  String get shareUnreadable => 'Bu, düzgün ServerBox paylaşım faylı deyil.';

  @override
  String get shareVia => 'Paylaşma vasitəsi';

  @override
  String get sftpDlPrepare => 'Əlaqə qurmağa hazırlanır...';

  @override
  String get sftpEditorTip =>
      'Boş saxladıqda tətbiqin daxili redaktoru istifadə olunur. İstəsən, `vim` kimi başqa redaktor da seçə bilərsən (`EDITOR` mühit dəyişəninə uyğun seçilməsi tövsiyə olunur).';

  @override
  String get sftpRmrDirSummary =>
      'SFTP daxilində qovluğu silmək üçün `rm -r` istifadə et.';

  @override
  String get sftpSSHConnected => 'SFTP əlaqəsi quruldu';

  @override
  String get sftpShowFoldersFirst => 'Əvvəlcə qovluqları göstər';

  @override
  String get sftpUnavailableUseScp =>
      'Əksər quraşdırılmış sistemlərdə olduğu kimi, bu hostda da SFTP alt sistemi yoxdursa, server parametrlərində fayl ötürülməsini SCP olaraq təyin et.';

  @override
  String get sshFileTransportTip =>
      'SFTP müasir sistemlər üçün uyğundur. SSH serverində SFTP alt sistemi olmayan köhnə host və ya quraşdırılmış sistem üçün SCP seç: bunun üçün `scp` əmri və adi fayl alətləri (`find`, `stat`, `mv`, `chmod`) olan əmr örtüyü lazımdır.';

  @override
  String get specifyDev => 'Cihazı təyin et';

  @override
  String get specifyDevTip =>
      'Şəbəkə trafiki standart olaraq bütün cihazlar üzrə hesablanır; yalnız bir cihaz üçün burada onun adını yaz';

  @override
  String get tempIsCelsiusTip =>
      'Aktiv olduqda temperatur dəyəri milliselsi əvəzinə Selsi ilə oxunur. Yalnız temperatur səhv göstərildikdə aktivləşdir (məsələn, əslində 58°C olduğu halda 0.1°C göstərilirsə).';

  @override
  String get diskCountsNetwork => 'Şəbəkə fayl sistemlərini cəmə daxil et';

  @override
  String get diskCountsNetworkTip =>
      'NFS, SMB və digər şəbəkə qoşmaları siyahıda həmişə göstərilir. Onların tutumu başqa maşına aid olduğundan, standart olaraq ümumi disk tutumuna daxil edilmir. Bu ayar yalnız vəziyyət SSH ilə toplandıqda tətbiq olunur; Monitor ilə toplandıqda isə Monitor-un öz ayarı əsas götürülür.';

  @override
  String get diskCountsNetworkAgentTip =>
      'NFS, SMB və digər şəbəkə qoşmaları siyahıda həmişə göstərilir. Onların tutumu başqa maşına aid olduğundan, standart olaraq ümumi disk tutumuna daxil edilmir — Monitor-un tarixçədə saxladığı və disk xəbərdarlıqlarını yoxladığı göstərici budur.';

  @override
  String spentTime(String time) {
    return 'Sərf olunan vaxt: $time';
  }

  @override
  String get sshConfigFound => 'Sistemdə SSH konfiqurasiyası tapıldı.';

  @override
  String get sshConfigImport => 'SSH konfiqurasiyasını idxal et';

  @override
  String get sshConfigImportPermission =>
      '~/.ssh/config faylını oxuyub server ayarlarını avtomatik idxal etməyə icazə verirsən?';

  @override
  String get sshConfigImportTip =>
      'İlk server yaradılarkən ~/.ssh/config faylını oxumaq üçün sorğu göstər';

  @override
  String sshHostKeyChangedDesc(String serverName) {
    return '$serverName serverinin SSH host açarı dəyişib. Yalnız serverə etibar etdiyinə əminsənsə, bağlantını davam etdir.';
  }

  @override
  String get sshHostKeyType => 'SSH host açarının növü';

  @override
  String get sshKnownHostKeys => 'Tanınan hostlar';

  @override
  String get sshKnownHostKeysTip => 'Bu tətbiqin qəbul etdiyi host açarları';

  @override
  String sshHostKeyNewDesc(String serverName) {
    return '$serverName serverindən yeni SSH host açarı alındı. Etibar etməzdən əvvəl barmaq izini yoxla.';
  }

  @override
  String sshHostKeyStoredFingerprint(String fingerprint) {
    return 'Saxlanmış barmaq izi: $fingerprint';
  }

  @override
  String get sshVerificationCode => 'Təsdiqləmə kodu';

  @override
  String get sshConfigManualSelect =>
      'SSH konfiqurasiya faylını əl ilə seçmək istəyirsən?';

  @override
  String get sshConfigPermissionDenied =>
      'macOS icazələrinə görə SSH konfiqurasiya faylına daxil olmaq mümkün deyil.';

  @override
  String get sshTermHelp =>
      'Terminalda sürüşdürmə mümkün olduqda üfüqi sürükləyərək mətn seçə bilərsən. Klaviatura düyməsi klaviaturanı açıb bağlayır. Fayl işarəsi cari yolu SFTP daxilində açır. Mübadilə buferi düyməsi mətn seçildikdə məzmunu kopyalayır; mətn seçilmədikdə və buferdə məzmun olduqda isə onu terminala yapışdırır. Kod işarəsi kod snippetlərini terminala yapışdırır və icra edir.';

  @override
  String get sshVirtualKeyAutoOff => 'Virtual düymələrin avtomatik dəyişməsi';

  @override
  String get supportFmtArgs => 'Aşağıdakı formatlama parametrləri dəstəklənir:';

  @override
  String get suspendTip =>
      'suspend funksiyası root icazəsi və systemd tələb edir.';

  @override
  String switchTo(String val) {
    return '$val rejiminə keç';
  }

  @override
  String get syncedData => 'Sinxronlaşdırılan məlumatlar';

  @override
  String get syncSecrets => 'Sudo parolları və API açarları';

  @override
  String get keyPassphrases => 'Açar parol ifadələri';

  @override
  String get syncFiles => 'Şriftlər, şəkillər və Skills';

  @override
  String get syncRemoteTooNew =>
      'Sinxronlaşdırılan məlumatlar ServerBox-un daha yeni versiyasında yaradılıb. Sinxronlaşdırmanı davam etdirmək üçün tətbiqi yeniləyin.';

  @override
  String get syncPasswordMismatch =>
      'Sinxronlaşdırılan məlumatlar fərqli ehtiyat nüsxə parolu ilə şifrələnib. Digər cihazlarınızda istifadə etdiyiniz parolu daxil edin.';

  @override
  String get syncUnreachable =>
      'Sinxronizasiya xidmətinə qoşulmaq mümkün olmadı. Şəbəkə bağlantısını yoxlayıb yenidən cəhd edin.';

  @override
  String get termFontSizeTip =>
      'Bu parametr terminalın ölçüsünə (eninə və hündürlüyünə) təsir edəcək. Cari sessiyanın şrift ölçüsünü tənzimləmək üçün terminal səhifəsində miqyası böyüdə bilərsən.';

  @override
  String get textScalerTip =>
      '1.0 => 100% (ilkin ölçü), yalnız server səhifəsindəki bəzi şriftlərə təsir edir, dəyişdirmək tövsiyə olunmur.';

  @override
  String get times => 'Dəfə';

  @override
  String get trySudo => 'sudo istifadə etməyə cəhd et';

  @override
  String get sudoPromptNotFound => 'Aktiv sudo parol sorğusu yoxdur.';

  @override
  String get updateServerStatusInterval =>
      'Server statusunun yenilənmə intervalı';

  @override
  String get useNoPwd => 'Parol istifadə etmə';

  @override
  String get usePodmanByDefault => 'Standart olaraq Podman istifadə et';

  @override
  String get priority => 'Prioritet';

  @override
  String get used => 'İstifadə olunur';

  @override
  String get viewDetails => 'Təfərrüatlara bax';

  @override
  String get virtKeyHelpIME => 'Klaviaturanı aç/bağla';

  @override
  String get virtKeyHelpSFTP => 'Cari qovluğu SFTP daxilində aç.';

  @override
  String get virtKeyHelpSnippet => 'Snippet seç və bu terminalda icra et.';

  @override
  String get virtKeyHelpTmux =>
      'tmux sessiyaları və pəncərələri arasında keçid et.';

  @override
  String get virtKeyIntroActions => 'Qısayollar';

  @override
  String get virtKeyIntroActionsTip =>
      'Bunlar yazı daxil etmək əvəzinə nəyisə açır. Nə etdiyini oxumaq üçün birini basıb saxla.';

  @override
  String get virtKeyIntroCustomizeTip =>
      'Terminal parametrlərində bu düymələrin sırasını dəyiş, daha çoxunu aç (fayllar, sudo, F1–F12…) və ya istifadə etmədiklərini gizlət.';

  @override
  String get virtKeyIntroModifiers => 'Dəyişdirici düymələr';

  @override
  String get virtKeyIntroModifiersTip =>
      'Aktivləşdirmək üçün birinə toxun, sonra klaviaturada hərfə toxun. Yalnız həmin bir düymə üçün aktiv qalır.';

  @override
  String get virtKeyIntroNav => 'Naviqasiya';

  @override
  String get virtKeyIntroNavTip =>
      'Bunlar kursoru hərəkət etdirir. Hərəkəti təkrarlamaq üçün ox düyməsini basıb saxla.';

  @override
  String get virtKeyIntroSelect =>
      'Terminalda sürüşdürüləcək məzmun olduqda mətn seçmək üçün onun üzərində üfüqi sürüklə.';

  @override
  String get virtKeyRows => 'Eyni vaxtda göstərilən sətirlər';

  @override
  String get virtKeyRowsTip =>
      'Qalanları üfüqi sürüşdürmə ilə açılan ayrıca səhifədə yerləşir.';

  @override
  String get waitConnection => 'Əlaqə qurulana qədər gözlə.';

  @override
  String get wakeLock => 'Oyaq saxla';

  @override
  String get watchNotPaired => 'Cütləşdirilmiş Apple Watch yoxdur';

  @override
  String get webdavSettingEmpty => 'WebDav parametri boşdur';

  @override
  String get whenOpenApp => 'Tətbiq açılarkən';

  @override
  String get wolTip =>
      'WOL (Wake-on-LAN) konfiqurasiya edildikdən sonra serverlə hər dəfə əlaqə qurulduqda WOL sorğusu göndərilir.';

  @override
  String get write => 'Yaz';

  @override
  String get writeScriptFailTip =>
      'Skriptə yazmaq mümkün olmadı. Səbəb icazələrin çatışmaması və ya qovluğun mövcud olmaması ola bilər.';

  @override
  String get sshPasswordChangeRequiredTip =>
      'Şifrənin müddəti bitib. Onu dəyişmək üçün terminalı açın, sonra saxlanılmış şifrəni yeniləyin.';

  @override
  String get writeScriptTip =>
      'Yalnız SSH ilə qoşulan serverlər üçün: əlaqə qurulduqdan sonra sistemin vəziyyətini izləmək üçün `~/.config/server_box` \n | `/tmp/server_box` yoluna skript yazılacaq. Skriptin məzmununa baxa bilərsən.';

  @override
  String get menuGitHubRepository => 'GitHub repozitoriyası';

  @override
  String get podmanDockerEmulationDetected =>
      'Podman Docker emulyasiyası aşkarlandı. Parametrlərdə Podman seç.';

  @override
  String get betaTip =>
      'Bu funksiya hələ beta sınağındadır. İşləyəcəyinə zəmanət verilmir.';

  @override
  String get portForward_startPrompt =>
      'Başlamaq üçün port yönləndirmə qaydası əlavə et';

  @override
  String get portForward_localHost => 'Yerli host';

  @override
  String get portForward_localPort => 'Yerli port';

  @override
  String get portForward_remoteHost => 'Uzaq host';

  @override
  String get portForward_remotePort => 'Uzaq port';

  @override
  String portForward_deleteConfirmFmt(String name) {
    return '$name silinsin?';
  }

  @override
  String get sponsor => 'Sponsor ol';

  @override
  String get sortByJoinTime => 'Əlavə edilmə vaxtına görə';

  @override
  String get tmuxAutoAttach => 'tmux sessiyasına avtomatik qoşulma';

  @override
  String get tmuxAuto => 'Avtomatik tmux';

  @override
  String get tmuxAutoTip =>
      'SSH ilə əlaqə qurarkən tmux sessiyasını avtomatik başlat və ya ona qoşul';

  @override
  String get tmuxSessionSelector => 'Sessiya seçimi';

  @override
  String get tmuxSessionSelectorTip => 'Əlaqə qurarkən sessiya seçimini göstər';

  @override
  String get tmuxDefaultSessionName => 'Standart sessiya adı';

  @override
  String get tmuxSessionName => 'Sessiya adı';

  @override
  String get tmuxNewSession => 'Yeni sessiya';

  @override
  String get tmuxNewWindow => 'Yeni pəncərə';

  @override
  String get tmuxNoWindowsFound => 'Pəncərə tapılmadı';

  @override
  String tmuxWindowCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pəncərə',
      one: '1 pəncərə',
    );
    return '$_temp0';
  }

  @override
  String get tmuxAttached => 'Qoşulub';

  @override
  String get tmuxSkip => 'Keç';

  @override
  String get tmuxNotAvailable => 'tmux əlçatan deyil';

  @override
  String containerSegmentsMismatch(int count) {
    return 'Konteyner cavabında gözlənilməyən bölmə sayı: $count';
  }

  @override
  String get containerOperationInProgress =>
      'Başqa konteyner əməliyyatı artıq davam edir';

  @override
  String processCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count proses',
      one: '1 proses',
    );
    return '$_temp0';
  }

  @override
  String get processParseUnsupportedOutput =>
      'Proses siyahısının formatı dəstəklənmir.';

  @override
  String get processParseInvalidRows =>
      'Bəzi proses qeydlərini oxumaq mümkün olmadı.';

  @override
  String get processParseInvalidWindowsJson =>
      'Windows prosesləri haqqında cavabı oxumaq mümkün olmadı.';

  @override
  String get processParseInvalidWindowsRows =>
      'Bəzi Windows proses qeydlərini oxumaq mümkün olmadı.';

  @override
  String get processKillTargetChanged =>
      'Proses dəyişib və ya başa çatıb. Yenilə və yenidən cəhd et.';

  @override
  String get processSearchHint => 'Ad, istifadəçi və ya PID';

  @override
  String processShowKernelThreads(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count kernel thread göstər',
      one: '1 kernel thread göstər',
    );
    return '$_temp0';
  }

  @override
  String get processForceKill => 'Məcburi sonlandır';

  @override
  String get processStarted => 'Başlanıb';

  @override
  String get processThreads => 'Axınlar';

  @override
  String get watchServers => 'Saatdakı serverlər';

  @override
  String get watchServersTip =>
      'Saat məlumatları Monitor-dan özü alır, buna görə yalnız Monitor-u olan serverləri seçmək mümkündür.';

  @override
  String get watchNoMonitorServer =>
      'Heç bir serverdə Monitor konfiqurasiya edilməyib.';

  @override
  String get legacyStatusGoneTitle => 'Vəziyyət URL ünvanları artıq işləmir';

  @override
  String get legacyStatusGoneBody =>
      'Saat tətbiqi və ana ekran vidcetləri əvvəllər əl ilə daxil edilmiş `/status` ünvanını oxuyurdu. Bu son nöqtə artıq mövcud deyil: yalnız cari dəyərləri mətn kimi qaytara bildiyinə görə qrafik göstərmək mümkün olmurdu.\n\nİndi onlar Monitor-un autentifikasiya tələb edən API interfeysindən məlumat alır, dəyişmə qrafikləri çəkir və tətbiqlə avtomatik sinxronlaşır. Serveri tətbiqdə bir dəfə konfiqurasiya et, bütün saatlar və vidcetlər onu avtomatik tanıyacaq.';

  @override
  String get services => 'Servislər';

  @override
  String get status => 'Vəziyyət';

  @override
  String get enable => 'Aktivləşdir';

  @override
  String get disable => 'Söndür';

  @override
  String get starting => 'Başladılır';

  @override
  String get stopping => 'Dayandırılır';

  @override
  String get serviceManagerUnsupported => 'Dəstəklənməyən servis idarəedicisi';

  @override
  String get serviceManagerUnsupportedTip =>
      'Bu server ServerBox tərəfindən hələ dəstəklənməyən servis idarəedicisindən istifadə edir. Dəstəklənən idarəedicilər: systemd, procd və OpenRC.';

  @override
  String serviceManagerFmt(String manager) {
    return '$manager tərəfindən idarə olunur';
  }

  @override
  String get serviceListFailed => 'Servis siyahısını almaq mümkün olmadı';

  @override
  String get serviceDetailsUnavailable =>
      'Servislərlə bağlı bəzi təfərrüatlar əlçatan deyil';

  @override
  String get serviceDetailsUnavailableTip =>
      'Servis siyahısından istifadə etmək mümkündür, lakin idarəedici bütün status və ya başlanğıc məlumatlarını qaytarmadı.';

  @override
  String get systemdUserScopeMissing =>
      'İstifadəçi vahidləri siyahıda göstərilmir';

  @override
  String get systemdUserScopeMissingTip =>
      'Bu hesabın serverdə istifadəçi sessiyası şini yoxdur, buna görə yalnız sistem vahidləri göstərilir.';

  @override
  String get serviceSearchHint => 'Unit adı';

  @override
  String get serviceNeedsAttention => 'Diqqət tələb edir';

  @override
  String serviceOtherUnits(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count digər unit',
      one: '1 digər unit',
    );
    return '$_temp0';
  }

  @override
  String get serviceUnit => 'Vahid';

  @override
  String get serviceUnitType => 'Növ';

  @override
  String get serviceScope => 'Əhatə dairəsi';

  @override
  String get serviceStartup => 'Başlanğıc';

  @override
  String serviceUpFor(String duration) {
    return '$duration müddət işləyib';
  }

  @override
  String serviceDownFor(String duration) {
    return '$duration əvvəl dayanıb';
  }

  @override
  String serviceNextIn(String duration) {
    return 'Növbəti icraya $duration qalıb';
  }

  @override
  String serviceStoppedAgo(String duration) {
    return '$duration əvvəl dayandırılıb';
  }

  @override
  String serviceExitStatus(int code) {
    return 'çıxış statusu $code';
  }

  @override
  String get serviceFullJournal => 'Tam jurnal';

  @override
  String get serviceUnitFile => 'Unit faylı';

  @override
  String serviceJournalRecent(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Son $count sətir',
      one: 'Son sətir',
    );
    return '$_temp0';
  }

  @override
  String get serviceJournalUnreadable => 'Bu hesab journal-ı oxuya bilmir';

  @override
  String get serverUnreachable => 'Bu serverdə əmr icra etmək mümkün olmadı';

  @override
  String get containerNoRuntime => 'Burada konteyner icra mühiti yoxdur';

  @override
  String get containerNoRuntimeTip =>
      'Bu kompüterdə nə `docker`, nə də `podman` cavab verdi. Onlardan biri başqa hesab üçün quraşdırılıbsa, parametrlərdə \"sudo istifadə etməyə cəhd et\" seçimini aktivləşdir.';

  @override
  String get containerUnreadable =>
      'Konteyner icra mühiti gözlənilməyən formatda cavab verdi';

  @override
  String get power => 'Güc';

  @override
  String get fan => 'Ventilyator';

  @override
  String get clockSpeed => 'Tezlik';

  @override
  String get vendor => 'İstehsalçı';

  @override
  String get continueInTerminal => 'Terminalda davam et';

  @override
  String get askAiRiskUnknown => 'Təsnif edilməyib';

  @override
  String get agentLocalExec => 'Bu cihazda əmrlər icra et';

  @override
  String get agentLocalExecTip =>
      'Agent-ə ServerBox-un işlədiyi maşında işləməyə icazə verir. Əmrləri icazə rejiminə görə işlənir';

  @override
  String get agentLocalExecRootfsTip =>
      'Agentin yerli olaraq, ServerBox tərəfindən quraşdırılmış Linux konteyneri daxilində işləməsinə icazə verir';

  @override
  String get agentRedact => 'Göndərməzdən əvvəl sirləri gizlət';

  @override
  String macDmgImportedPartly(String path) {
    return 'Əvvəllər quraşdırılmış versiyanın məlumatları idxal edildi. Endirilmiş fayllar əvvəlki yerində, $path qovluğunda saxlanıldı.';
  }

  @override
  String get bmcAccount => 'Hesab';

  @override
  String get bmcAccountUnset =>
      'Heç biri seçilməyib. Seçmək və ya yaratmaq üçün toxun';

  @override
  String bmcAccountShared(int count) {
    return '$count server tərəfindən istifadə olunur';
  }

  @override
  String get bmcAccounts => 'BMC hesabları';

  @override
  String get bmcAccountSharedTip =>
      'Buradakı dəyişikliklər bütün bu serverlərin istifadə etdiyi hesab məlumatlarını dəyişir.';

  @override
  String bmcAccountInUse(int count) {
    return '$count server bu hesabdan istifadə edir. Onların ünvanları qalacaq, hesab isə silinəcək.';
  }

  @override
  String get bmcStaleWrite =>
      'Məlumat yazılarkən BMC dəyişdi. Yenidən cəhd et.';

  @override
  String get bmcWriteInProgress =>
      'Başqa BMC yazma əməliyyatı artıq davam edir.';

  @override
  String get privacyBlur => 'Arxa planda məxfilik';

  @override
  String get privacyBlurTip =>
      'Tətbiqlər arasında keçid ekranında tətbiqin məzmununu gizlət';

  @override
  String get floatReturnToTab => 'Vərəqə qaytar';

  @override
  String get termInFloatWindow => 'Bu terminal üzən pəncərədədir';

  @override
  String get globeEnabledTip =>
      'Serverləri ünvanlarının yerləşdiyi nöqtələrdə qlobus üzərində göstərir. Söndürüldükdə düymə server vərəqindən silinir və bütün sorğular dayandırılır.';

  @override
  String get geoShardsConsentAttribution =>
      'IP üzrə coğrafi mövqe məlumatları [DB-IP](https://db-ip.com) tərəfindən təqdim olunur, CC BY 4.0.';

  @override
  String get geoMissPrivate => 'Özəl ünvan';

  @override
  String get geoMissNoData => 'Mövqe məlumatı yoxdur';

  @override
  String get globeGuide =>
      'Serverlərini ünvanlarının yerləşdiyi nöqtələrdə qlobus üzərində görmək üçün buraya toxun.';

  @override
  String get publicIp => 'İctimai IP';

  @override
  String get geoData => 'Şəhər səviyyəsində məlumatlar';

  @override
  String get geoDataTip =>
      'Endirildikdən sonra bütün coğrafi mövqe sorğuları bu cihazda saxlanılan məlumatlardan istifadə edir. Server ünvanları və sorğu fəaliyyəti endirmə servisinə göndərilmir.';

  @override
  String get geoDataMissing => 'Endirilməyib';

  @override
  String get geoDataUnreachable => 'Məlumatları almaq mümkün olmadı.';

  @override
  String get geoDataRemoveFailed => 'Məlumatları silmək mümkün olmadı.';

  @override
  String geoDataCurrent(String month) {
    return '$month artıq quraşdırılıb.';
  }

  @override
  String geoDataConsent(String download, String disk) {
    return '**Endirmə: $download · Cihazda tutulan yer: $disk.** Tam məlumat toplusu bu cihazda saxlanılır və sonrakı bütün coğrafi mövqe sorğuları yerli olaraq icra olunur. Server ünvanları və sorğu fəaliyyəti endirmə servisinə göndərilmir.\n\nHər ay yenilənir. Yeni versiya əlavə nüsxə saxlamadan quraşdırılmış məlumatları əvəz edir. Məlumatları istənilən vaxt silə bilərsən.';
  }

  @override
  String get benchmark => 'Benchmark';

  @override
  String get benchmarkNoRuns => 'Hələ benchmark yoxdur.';

  @override
  String get benchmarkRunning => 'Benchmark icra olunur';

  @override
  String get benchmarkStartFailed => 'Benchmark başlatmaq mümkün olmadı';

  @override
  String get benchmarkCancelConfirm =>
      'Bu benchmark dayandırılsın? İndiyə qədər ölçülmüş nəticələr itiriləcək.';

  @override
  String get benchmarkDeleteConfirm => 'Bu benchmark nəticəsi silinsin?';

  @override
  String get benchmarkNothingSelected =>
      'Bütün mərhələlər söndürülüb. Yalnız sistem məlumatları toplanacaq və bu, bir neçə saniyə çəkəcək.';

  @override
  String get benchmarkDiskTip =>
      'Dörd blok ölçüsündə fio sınağı, təxminən 3 dəqiqə. İş qovluğuna 2 GB ölçülü sınaq faylı yazır və bu qədər boş yer tələb edir.';

  @override
  String get benchmarkNetworkTip =>
      'İctimai serverlərlə iperf3 sınağı, təxminən 4 dəqiqə.';

  @override
  String get benchmarkReducedNetwork => 'Daha az məkan';

  @override
  String benchmarkReducedNetworkTip(String full, String reduced) {
    return 'Yeddi əvəzinə üç məkan. Təxmini trafik həcmi $full əvəzinə $reduced olacaq.';
  }

  @override
  String get benchmarkCpuTip =>
      'Qapalı mənbəli Geekbench proqramını endirir və nəticəni geekbench.com saytında hamıya açıq səhifədə dərc edir, CPU modeli, nüvə sayı və yaddaş məlumatları da daxil olmaqla.';

  @override
  String get benchmarkIpInfoTip =>
      'Bu serverin ictimai ünvanını şifrələnməmiş HTTP ilə ip-api.com saytına göndərir.';

  @override
  String get benchmarkIpInfo => 'IP ünvanının sahibini öyrən';

  @override
  String get benchmarkPreferBin => 'fio və iperf3 endir';

  @override
  String get benchmarkPreferBinTip =>
      'Hostdakı paketlərdən istifadə etmək əvəzinə onları GitHub saytından endirir. Yalnız hostda heç biri quraşdırılmayıbsa, aktivləşdir.';

  @override
  String get benchmarkWorkDir => 'İş qovluğu';

  @override
  String get benchmarkWorkDirTip =>
      'Disk sınağının hansı fayl sistemini ölçəcəyini müəyyən edir. Boş saxlanıldıqda daxil olduğun hesabın ev qovluğu istifadə olunur.';

  @override
  String get benchmarkAdvanced => 'Ətraflı';

  @override
  String get benchmarkCompare => 'Müqayisə et';

  @override
  String get benchmarkRerun => 'Yenidən işə sal';

  @override
  String get benchmarkThroughput => 'Ötürmə qabiliyyəti';

  @override
  String get benchmarkBlockSize => 'Blok';

  @override
  String get benchmarkPeakDisk => 'Maksimal disk';

  @override
  String get benchmarkBestDown => 'Ən yüksək endirmə';

  @override
  String get benchmarkPublicBadge => 'geekbench.com saytında açıqdır';

  @override
  String get benchmarkPlainHttpBadge => 'Adi HTTP';

  @override
  String get benchmarkPublic => 'İctimai';

  @override
  String get benchmarkCopySummary => 'Markdown xülasəsi';

  @override
  String get benchmarkCopyJson => 'Xam JSON';

  @override
  String get benchmarkFilterIssues => 'Problemlər';

  @override
  String get benchmarkPickCompare => 'Müqayisə üçün sınaq seç';

  @override
  String get benchmarkNoComparable =>
      'Müqayisə üçün ən azı iki tamamlanmış sınaq lazımdır.';

  @override
  String benchmarkEstimatedTime(int minutes) {
    return 'Təxminən $minutes dəq';
  }

  @override
  String benchmarkEstimatedTraffic(String size) {
    return 'Təxminən $size trafik';
  }

  @override
  String get benchmarkPhaseSystem => 'Sistem məlumatları oxunur';

  @override
  String get benchmarkPhaseDisk => 'Disk sınaqdan keçirilir';

  @override
  String get benchmarkPhaseNetwork => 'Şəbəkə sınaqdan keçirilir';

  @override
  String get benchmarkPhaseCpu => 'CPU sınaqdan keçirilir';

  @override
  String get benchmarkPhaseDone => 'Tamamlanır';

  @override
  String get benchmarkResultUnreadable =>
      'Bu nəticəni JSON kimi oxumaq mümkün olmadı. Xam mətn aşağıdadır.';

  @override
  String get benchmarkViewOnGeekbench => 'Geekbench saytında bax';

  @override
  String get benchmarkSingleCore => 'Tək nüvə';

  @override
  String get benchmarkMultiCore => 'Çox nüvə';

  @override
  String get benchmarkIops => 'IOPS';

  @override
  String get benchmarkSend => 'Yükləmə';

  @override
  String get benchmarkRecv => 'Endirmə';

  @override
  String get benchmarkLatency => 'Gecikmə';

  @override
  String get benchmarkVirt => 'Virtuallaşdırma';

  @override
  String get benchmarkRawLog => 'İcra jurnalı';

  @override
  String benchmarkUpstream(String version) {
    return 'Yet Another Bench Script ($version) əsasında işləyir';
  }

  @override
  String get benchmarkPhaseStarting => 'Başladılır';

  @override
  String get benchmarkNoOutputYet =>
      'Hələ çıxış yoxdur. İlk sətri göstərməzdən əvvəl YABS google.com və icanhazip.com saytlarının əlçatanlığını yoxlayır. Bu saytlardan hər hansı birini bloklayan şəbəkələrdə bu, bir neçə dəqiqə çəkə bilər.';

  @override
  String get tagsEmptyTip =>
      'Hələ etiket yoxdur. Serveri redaktə edərkən etiket əlavə et, burada görünəcək.';

  @override
  String get benchmarkNoServers =>
      'Əvvəlcə server əlavə et, sonra benchmark üçün buraya qayıt.';

  @override
  String get schemaTooNewTitle => 'Bu məlumatlar tətbiqdən daha yenidir';

  @override
  String schemaTooNewBody(int stored, int supported) {
    return 'Məlumatlar ServerBox-ın daha yeni versiyası tərəfindən yazılıb (yaddaş v$stored). Bu versiya ən çox v$supported oxuya bilir və məlumatlar dəyişdirilməyib.';
  }

  @override
  String get schemaTooNewReinstall =>
      'Bütün məlumatları yenidən açmaq üçün daha yeni versiyanı quraşdır.';

  @override
  String get schemaTooNewPwdRepeat => 'Parolu təkrar daxil edin';

  @override
  String get schemaTooNewPwdMismatch => 'Parollar uyğun gəlmir';

  @override
  String get schemaTooNewWipe => 'Bütün məlumatları sil';

  @override
  String get schemaTooNewWipeConfirm =>
      'Bu cihazdakı bütün serverlər, açarlar, snippet-lər və parametrlər silinəcək. Bu əməliyyatı geri qaytarmaq olmaz. Burada ixrac edilmiş ehtiyat nüsxə qalan yeganə surət olacaq.';

  @override
  String get schemaTooNewWipeDone =>
      'Məlumatlar silindi. Tətbiqi yenidən aç və sıfırdan başla.';

  @override
  String get schemaTooNewWipeFailed =>
      'Məlumatların bir hissəsini silmək mümkün olmadı və bu versiya qalan məlumatları hələ də aça bilmir. Onlara giriş üçün daha yeni versiyanı yenidən quraşdır.';

  @override
  String get systemUsers => 'İstifadəçilər';

  @override
  String get userManagerLinuxOnly =>
      'Sistem istifadəçilərinin idarəsi hazırda yalnız Linux serverlərini dəstəkləyir.';

  @override
  String get userRegularAccount => 'Adi hesab';

  @override
  String get userCurrentAccount => 'Cari hesab';

  @override
  String get userSystemAccount => 'Sistem hesabı';

  @override
  String get userUid => 'UID';

  @override
  String get userLoginStatus => 'Status';

  @override
  String get userLoginEnabled => 'Giriş aktivdir';

  @override
  String get userDetailAccount => 'Hesab';

  @override
  String get userDetailSecurity => 'Təhlükəsizlik';

  @override
  String get userSshKeys => 'SSH açarları';

  @override
  String get userExpires => 'Bitmə tarixi';

  @override
  String get userNever => 'Heç vaxt';

  @override
  String get userPasswordSet => 'Təyin edilib';

  @override
  String get userPasswordLocked => 'Kilidlənib';

  @override
  String get userPasswordNone => 'Yoxdur';

  @override
  String get userSuperuser => 'Superistifadəçi';

  @override
  String get userOpenShell => 'Shell aç';

  @override
  String get userRootChangesWarning =>
      'root hesabına dəyişikliklər bütün sessiyalarda dərhal qüvvəyə minir.';

  @override
  String get userComment => 'Şərh';

  @override
  String get userPrimaryGroup => 'Əsas qrup';

  @override
  String get userSupplementaryGroups => 'Əlavə qruplar';

  @override
  String get userLoginShell => 'Giriş shell-i';

  @override
  String get userCreateHome => 'Home qovluğu yarat';

  @override
  String get userMoveHome => 'Yol dəyişdikdə mövcud home qovluğunu köçür';

  @override
  String get userRemoveHome => 'Home qovluğunu sil';

  @override
  String get userPasswordCreateTip =>
      'Parolla girişi bağlı hesab yaratmaq üçün parolu boş saxlayın.';

  @override
  String get userPasswordEditTip =>
      'Mövcud parolu saxlamaq üçün parolu boş saxlayın.';

  @override
  String funcUnavailableFmt(String func) {
    return '$func bu serverin bağlantı üsulunda mövcud deyil.';
  }

  @override
  String get rangeLive => 'Canlı';

  @override
  String get diskIo => 'Disk G/Ç';

  @override
  String get peak => 'pik';

  @override
  String get hardware => 'Avadanlıq';

  @override
  String get cores => 'Nüvələr';

  @override
  String get historyNoStored =>
      'Tarixçəni yalnız Monitor saxlayır. Bu bağlantı yalnız tətbiqin qoşulduqdan sonra gördüklərini saxlayır.';

  @override
  String get noHistoryYet => 'Hələ ölçülməyib';

  @override
  String get noData => 'məlumat yoxdur';

  @override
  String get from => 'Başlanğıc';

  @override
  String get to => 'Son';

  @override
  String get beyondRetention =>
      'Bu Monitor-un saxladığı məlumat aralığından kənardadır';

  @override
  String agentRetentionFmt(String kept) {
    return 'Monitor məlumatları $kept müddətində saxlayır';
  }

  @override
  String get agentServerTools => 'Server alətləri';

  @override
  String get agentServerToolsTip =>
      'Serverdə əmrləri icra et, faylları oxu və yaz, SSH ilə başqa hostlara qoşul və ServerBox-un öz funksiyalarından istifadə et.';

  @override
  String get agentTerminalTools => 'Terminal';

  @override
  String get agentTerminalToolsTip =>
      'Terminal sessiyasında ekrandakı məzmunu oxu və həmin serverdə əmrlər icra et.';

  @override
  String get agentToolTerminalScreen => 'Ekranı oxu';

  @override
  String get agentProviders => 'Provayderlər';

  @override
  String get agentProvidersTip =>
      'API açarları, modellər və yeni söhbətin modeli';

  @override
  String get agentToolsTip =>
      'Agent-in istifadə edə bildikləri və onun MCP serverləri';

  @override
  String get agentSnippetToolsTip =>
      'Snippet-ləri siyahıya al, əlavə et, redaktə et və sil.';

  @override
  String get agentVirtToolsTip =>
      'Virtualizasiya bölməsinin yüklədiyi VM və konteynerləri oxu.';

  @override
  String get agentBenchmarkToolsTip =>
      'Benchmark nəticələrini oxu; icazənizlə benchmark başlat və ya dayandır.';

  @override
  String get agentRemoteDesktopToolsTip =>
      'Uzaq masaüstü profillərini siyahıla; icazənizlə qoşul və ya ayrıl.';

  @override
  String get agentSkills => 'Bacarıqlar';

  @override
  String get agentSkillsTip =>
      'Müəyyən tapşırıqlar üçün təlimatlar, GitHub-dan və ya keçiddən quraşdırılır';

  @override
  String get agentPermissions => 'İcazələr';

  @override
  String get agentEmptyHint => 'Serverdə əməliyyatlar yerinə yetir.';

  @override
  String get agentTerminalEmptyHint =>
      'Cari terminalın məzmununu oxu və orada əmrlər icra et.';

  @override
  String oldestSampleFmt(String time) {
    return 'ən köhnə ölçmə $time';
  }

  @override
  String get rangeEndsBeforeItStarts =>
      'Aralığın sonu başlanğıcından sonra olmalıdır.';

  @override
  String get samples => 'ölçmə';

  @override
  String get unavailable => 'mövcud deyil';

  @override
  String get metricUnavailableTip =>
      'Səhifənin qalanı təsirlənməyib. Bu göstəricinin gəldiyi əmri hostda yoxlayın.';

  @override
  String get waitingFirstSample => 'İlk ölçmə gözlənilir';

  @override
  String atTimeFmt(String time) {
    return 'saat $time';
  }

  @override
  String get stored => 'saxlanılan';

  @override
  String lastSampleFmt(String ago) {
    return 'Son ölçmə: $ago';
  }

  @override
  String staleSinceFmt(String ago, String time) {
    return 'Aşağıdakıların hamısı $time tarixindəndir, $ago.';
  }

  @override
  String noDataBeforeFmt(String time) {
    return '$time tarixindən əvvəl məlumat yoxdur';
  }

  @override
  String loadingRangeFmt(String range) {
    return '$range yüklənir…';
  }

  @override
  String noStoredHistoryFor(String metric) {
    return '$metric üçün saxlanılan tarixçə yoxdur';
  }

  @override
  String devicesFmt(int count) {
    return '$count cihaz';
  }

  @override
  String devicesBusiestFmt(int count, String name) {
    return '$count cihaz · ən məşğulu $name';
  }

  @override
  String devicesPlottedFmt(int plotted, int total) {
    return '$total cihazdan $plotted ədədi';
  }

  @override
  String sensorsHottestFmt(int count, String name) {
    return '$count sensor · ən istisi $name';
  }

  @override
  String get oneDeviceAtLeast => 'Qrafikdə ən azı bir cihaz qalır.';

  @override
  String showAllFmt(int count) {
    return 'Hamısını göstər ($count)';
  }

  @override
  String shownOfFmt(int shown, int total, String what) {
    return '$total $what arasından $shown';
  }

  @override
  String countOfFmt(int count, String what) {
    return '$count $what';
  }

  @override
  String get filesystems => 'Fayl sistemləri';

  @override
  String get blockDevices => 'Blok cihazları';

  @override
  String get notMounted => 'Qoşulmayıb';

  @override
  String get unitDevices => 'cihaz';

  @override
  String get unitBatteries => 'batareya';

  @override
  String get unitCommands => 'əmr';

  @override
  String get hottest => 'ən isti';

  @override
  String get oldest => 'ən köhnə';

  @override
  String get notApplicable => 'tətbiq olunmur';

  @override
  String get attributes => 'atributlar';

  @override
  String get powerOnHours => 'İşləmə saatları';

  @override
  String get powerCycles => 'Açılma sayı';

  @override
  String get lifeLeft => 'Qalan resurs';

  @override
  String get lifetimeWrite => 'Ümumi yazma';

  @override
  String get lifetimeRead => 'Ümumi oxuma';

  @override
  String get averageErase => 'Orta silinmə';

  @override
  String get unsafeShutdowns => 'Təhlükəli sönmələr';

  @override
  String get diskAllPassed => 'hamısı PASSED';

  @override
  String diskWarningFmt(int count) {
    return '$count xəbərdarlıq';
  }

  @override
  String diskWrongOfFmt(int total, int wrong) {
    return '$total cihazdan $wrong';
  }

  @override
  String get diskSmartSortedTip => 'Ən pisdən sıralanıb';

  @override
  String readAgoFmt(String ago) {
    return '$ago oxundu';
  }

  @override
  String processesFmt(int count) {
    return '$count proses';
  }

  @override
  String diskFailingFmt(int count) {
    return '$count nasaz';
  }

  @override
  String get diskSmartOpenTip => 'Atributları üçün toxunun';

  @override
  String get cycle => 'Dövr';

  @override
  String get window => 'pəncərə';

  @override
  String ofFmt(String total) {
    return '$total içindən';
  }

  @override
  String get serverDetailCards => 'Ətraflı səhifəsinin kartları';

  @override
  String get connection => 'Bağlantı';

  @override
  String get transportNoneOn =>
      'Hər ikisi bağlıdır — bu serverə qoşulmaq mümkün deyil.';

  @override
  String get thisDevice => 'Bu cihaz';

  @override
  String get localServerTip =>
      'Status skriptini burada işlədərək bu cihazı birbaşa oxuyur. SSH və Monitor istifadə olunmur, onların ayarları saxlanılır.';

  @override
  String get localServerUnsupported =>
      'Bu platforma bu cihazı server kimi oxuya bilmir. Linux, Windows və macOS DMG versiyası dəstəkləyir.';

  @override
  String get transportSectionOff =>
      'Bağlıdır. Aşağıdakı sahələr yenidən açanda lazım olsun deyə saxlanılır.';

  @override
  String get monitorAgent => 'Monitor';

  @override
  String get plainHttpEditTip =>
      'Giriş məlumatları və göstəricilər şəbəkədən şifrələnmədən keçir. Bunu LAN və ya Tailscale ünvanı ilə məhdudlaşdırın, ya da Monitor-u TLS arxasına qoyun.';

  @override
  String get behaviour => 'Davranış';

  @override
  String get optional => 'İstəyə bağlı';

  @override
  String get sshAdvanced => 'SSH əlavə';

  @override
  String get sshAdvancedTip => 'Fayl nəqli, Mosh, uzaq yol, sistem növü';

  @override
  String get sshLegacyAlgorithms => 'Köhnə alqoritmlər';

  @override
  String get appearanceAndPlace => 'Görünüş və yer';

  @override
  String get appearanceAndPlaceTip => 'Loqo, koordinatlar';

  @override
  String get statusCollection => 'Status toplanması';

  @override
  String get statusCollectionTip =>
      'Hansı əmrlər işləyir, fərdi əmrlər, hansı cihaz oxunur';

  @override
  String get tagNewHint => 'Yeni teq';

  @override
  String tagCreateFmt(String tag) {
    return '#$tag yarat';
  }

  @override
  String get scheduledTasks => 'Planlaşdırılmış tapşırıqlar';

  @override
  String get scheduledTaskLinuxOnly =>
      'Planlaşdırılmış tapşırıqların idarəsi hazırda yalnız Linux serverlərini dəstəkləyir.';

  @override
  String get scheduledTaskUnavailable => 'Bu serverdə crontab mövcud deyil.';

  @override
  String get scheduledTaskPreserveTip =>
      'Bu crontab-dakı şərhlər, environment variable-lar və tanınmayan sətirlər qorunur.';

  @override
  String get scheduledTaskSchedule => 'Cədvəl';

  @override
  String get scheduledTaskAdd => 'Tapşırıq əlavə et';

  @override
  String get scheduledTaskNextRun => 'Növbəti icra';

  @override
  String scheduledTaskNextInFmt(String time) {
    return '$time sonra';
  }

  @override
  String get scheduledTaskEnabled => 'Aktivdir';

  @override
  String get scheduledTaskCommentedOut => 'Şərhə alınıb';

  @override
  String scheduledTaskSummaryFmt(int enabled, int total) {
    return '$total tapşırıq · $enabled aktiv';
  }

  @override
  String get scheduledTaskFilterHint => 'Tapşırıqları süz';

  @override
  String get scheduledTaskPreserved => 'Qorunan sətirlər';

  @override
  String get scheduledTaskRaw => 'Xam crontab';

  @override
  String get scheduledTaskEnableNow => 'İndi aktivləşdir';

  @override
  String get scheduledTaskEnableNowTip =>
      'Söndürüləndə sətir şərh kimi yazılır.';

  @override
  String scheduledTaskEmptyFmt(String user) {
    return '$user üçün planlaşdırılmış tapşırıq yoxdur. Buraya əlavə edilənlər həmin hesabın crontab-ına yazılır.';
  }

  @override
  String get scheduledTaskFieldMinute => 'Dəqiqə';

  @override
  String get scheduledTaskFieldHour => 'Saat';

  @override
  String get scheduledTaskFieldDayOfMonth => 'Ayın günü';

  @override
  String get scheduledTaskFieldMonth => 'Ay';

  @override
  String get scheduledTaskFieldDayOfWeek => 'Həftənin günü';

  @override
  String get cronErrScheduleEmpty => 'Cədvəl tələb olunur.';

  @override
  String get cronErrCommandEmpty => 'Əmr tələb olunur.';

  @override
  String get cronErrLineBreak => 'crontab sətrində sətir keçidi ola bilməz.';

  @override
  String get cronErrMacro => 'Makro @reboot kimi bir sözdən ibarət olur.';

  @override
  String get cronErrFieldCount =>
      'cron cədvəli beş sahədən və ya @reboot kimi makrodan ibarət olur.';

  @override
  String get cronAtBoot => 'Başlanğıcda';

  @override
  String get cronEveryMin => 'Hər dəqiqə';

  @override
  String cronEveryMinsFmt(int minutes) {
    return 'Hər $minutes dəqiqədən bir';
  }

  @override
  String cronHourlyAtFmt(String minute) {
    return 'Hər saatın başlanğıcından $minute dəqiqə sonra';
  }

  @override
  String cronEveryHoursFmt(int hours) {
    return 'Hər $hours saatdan bir';
  }

  @override
  String cronEveryHoursAtFmt(int hours, String minute) {
    return 'Hər $hours saatdan bir, saatın başlanğıcından $minute dəqiqə sonra';
  }

  @override
  String cronDailyAtFmt(String time) {
    return 'Hər gün saat $time';
  }

  @override
  String cronWeekdaysAtFmt(String time) {
    return 'İş günləri saat $time';
  }

  @override
  String cronWeekdayAtFmt(String day, String time) {
    return 'Hər $day saat $time';
  }

  @override
  String cronMonthlyAtFmt(int day, String time) {
    return 'Hər ayın $day-ci günü saat $time';
  }

  @override
  String get monitorSettings => 'Monitor ayarları';

  @override
  String get monitorAgentDefault => 'Monitor-un standart dəyəri';

  @override
  String get monitorNeedsRestart =>
      'Monitor yenidən başladıldıqdan sonra qüvvəyə minir';

  @override
  String get monitorCollection => 'Toplama';

  @override
  String get extendedInterval => 'Genişləndirilmiş dövr intervalı';

  @override
  String get idlePause => 'İzləyən olmadıqda dayandır';

  @override
  String get idlePauseTip =>
      'Genişləndirilmiş dövr smartctl, sensors və amd-smi işlədir. Heç bir client sorğu göndərməyəndə onu dayandırmaq, heç kimin oxumadığı məlumat üçün diskin oyadılmasının qarşısını alır.';

  @override
  String get idlePauseThreshold => 'Boş qaldıqdan sonra';

  @override
  String get monitorAlerts => 'Xəbərdarlıqlar';

  @override
  String get monitoringRules => 'Xəbərdarlıq qaydaları';

  @override
  String get ruleMonitorType => 'Metrika';

  @override
  String get ruleThreshold => 'Hədd';

  @override
  String get ruleMatcher => 'Uyğunlaşdırıcı';

  @override
  String get ruleTip =>
      'Metrika: cpu / memory / swap / disk / network / temperature. Uyğunlaşdırıcı: bir nüvə üçün cpu0, yaddaş üçün used / free / avail, şəbəkə üçün rx / tx; disk və temperatur bunu nəzərə almır. Hədd: >=80%, >=70c və ya >10m/s kimi müqayisə operatoru və dəyər.';

  @override
  String get pushChannels => 'Bildiriş kanalları';

  @override
  String get pushType => 'Növ';

  @override
  String get pushRate => 'Tezlik limiti';

  @override
  String get pushHeaders => 'Başlıqlar';

  @override
  String get pushSecretSet => 'Monitor-da təyin edilib, göstərilmir';

  @override
  String get pushSecretKeep => 'Saxlamaq üçün boş buraxın';

  @override
  String get pushTestTip =>
      'Saxlanıb-saxlanmamasından asılı olmayaraq, bu channel vasitəsilə cari parametrlərlə bir bildiriş göndərir.';

  @override
  String get pushTestSent => 'Channel bildirişi qəbul etdi';

  @override
  String get pushTestFailed => 'Channel bildirişi rədd etdi';

  @override
  String get pushTestMessage => 'ServerBox Monitor-dan sınaq bildirişi';

  @override
  String get pushUnknownType =>
      'Bu Monitor-da bu kanal növü üçün göndərici yoxdur, ona görə ayarları göstərilmir. Buradan silə və ya Monitor-un config.toml faylında redaktə edə bilərsən.';

  @override
  String get pushJsonInvalid => 'düzgün JSON deyil';

  @override
  String get dataRetention => 'Məlumatların saxlanması';

  @override
  String get dataRetentionTip =>
      'Söndürüldükdə Monitor heç nəyi silmir və verilənlər bazası limitsiz böyüyür.';

  @override
  String get retentionMetrics => 'Metrikaları saxla';

  @override
  String get retentionAlerts => 'Xəbərdarlıqları saxla';

  @override
  String get retentionCleanup => 'Təmizləməni bu aralıqla işə sal';

  @override
  String get retentionMaxDbSize => 'Database ölçüsü limiti';

  @override
  String get corsOrigins => 'İcazə verilən CORS origin-ləri';

  @override
  String get corsOriginsTip =>
      'Browser panel-in bu Monitor-a müraciət edə biləcəyi origin-lər. Boş olduqda yalnız same-origin icazəlidir.';

  @override
  String get monitorNoRemoteAccess =>
      'Bu Monitor şifrələnməmiş HTTP üzərindən monitorinqdən başqa hər şeyi rədd edir. HTTPS ilə qoşulun və ya həm Monitor-da, həm də bu tətbiqdə HTTP-yə icazə verin.';

  @override
  String get monitorAgentTooOld =>
      'Bu Monitor ServerBox-un bu versiyasının dəstəklədiyindən köhnədir. Serverdə Monitor-u yeniləyin.';

  @override
  String get monitorClientTooOld =>
      'Bu Monitor artıq ServerBox-un bu versiyasını dəstəkləmir. Tətbiqi yeniləyin.';

  @override
  String get alerts => 'Xəbərdarlıqlar';

  @override
  String get online => 'onlayn';

  @override
  String get densityCards => 'Kartlar';

  @override
  String get densityRows => 'Sətirlər';

  @override
  String get densityGrid => 'Tor';

  @override
  String get statusLayoutStyle => 'Düzülüş üslubu';

  @override
  String get layoutStyleBento => 'Bento';

  @override
  String get layoutStyleCrisp => 'Crisp';

  @override
  String get connect => 'Qoşul';

  @override
  String get disconnect => 'Bağlantını kəs';

  @override
  String get searchServerTip =>
      'Adları və ünvanları axtarır — redaktorun əvvəlcə soruşduğu iki məlumatı.';

  @override
  String get addServerTip =>
      'Birini doldurun, QR kodu skan edin və ya kiminsə paylaşdığı faylı idxal edin.';

  @override
  String get move => 'Köçür';

  @override
  String get moveToTop => 'Ən yuxarıya köçür';

  @override
  String get moveToBottom => 'Ən aşağıya köçür';

  @override
  String get groupByTag => 'Teqə görə qruplaşdır';

  @override
  String get connecting => 'Qoşulur…';

  @override
  String get authShort => 'Giriş';

  @override
  String get remoteDesktopFitToWindow => 'Pəncərəyə uyğunlaşdır';

  @override
  String get remoteDesktopActualSize => 'Həqiqi ölçü';

  @override
  String get remoteDesktopZoom => 'Miqyas';

  @override
  String get remoteDesktopViewOnly => 'Yalnız baxış';

  @override
  String get remoteDesktopDisableViewOnly => 'Yalnız baxışı söndür';

  @override
  String get remoteDesktopSendClipboardText =>
      'Mübadilə buferinin mətnini göndər';

  @override
  String get remoteDesktopShowKeyboard => 'Klaviaturanı göstər';

  @override
  String get remoteDesktopMoreControls => 'Digər idarəetmələr';

  @override
  String get remoteDesktopUseDirectPointer =>
      'Birbaşa göstəricidən istifadə et';

  @override
  String get remoteDesktopUseTouchpadPointer =>
      'Toxunma paneli göstəricisindən istifadə et';

  @override
  String get remoteDesktopSendCtrlAltDelete => 'Ctrl+Alt+Delete göndər';

  @override
  String get remoteDesktopReconnect => 'Yenidən qoşul';

  @override
  String get remoteDesktopFullScreen => 'Tam ekran';

  @override
  String get remoteDesktopExitFullScreen => 'Tam ekrandan çıx';

  @override
  String get remoteDesktopCloseSession => 'Sessiyanı bağla';

  @override
  String get remoteDesktopConnected => 'Qoşuldu';

  @override
  String get remoteDesktopConnecting => 'Qoşulur';

  @override
  String get remoteDesktopReconnecting => 'Yenidən qoşulur';

  @override
  String get remoteDesktopDisconnected => 'Bağlantı kəsildi';

  @override
  String get remoteDesktopGuideTouch => 'Toxunma paneli';

  @override
  String get remoteDesktopGuideTouchTip =>
      'Bir barmaq göstəricini toxunma paneli kimi hərəkət etdirir, toxunmaq klikləyir. Sağ klik üçün iki barmaqla toxunun, sürüşdürmək üçün iki barmaqla çəkin, böyütmək üçün sıxın. Sürükləmək üçün iki dəfə toxunun və barmağı qaldırmayın.';

  @override
  String get remoteDesktopGuideKeyboardTip =>
      'Ekran klaviaturasını açır. Yazdıqlarınız uzaq masaüstünə göndərilir.';

  @override
  String get remoteDesktopGuideViewOnlyTip =>
      'Göstərici və düymələrin göndərilməsini dayandırır ki, təsadüfən klikləmədən baxa biləsiniz.';

  @override
  String get remoteDesktopGuideMoreTip =>
      'Ctrl+Alt+Delete, yenidən qoşulma və alətlər panelinə sığmayan idarəetmələr buradadır. Yer olduqda tam ekran ayrıca panel düyməsi kimi görünür.';

  @override
  String get remoteDesktopVncClipboardLatin1Only =>
      'VNC mübadilə buferi yalnız Latin-1 mətnini dəstəkləyir.';

  @override
  String get remoteDesktopAddProfile => 'Profil əlavə et';

  @override
  String get remoteDesktopNoProfiles => 'Uzaq masaüstü profili yoxdur';

  @override
  String get remoteDesktopAdd => 'Uzaq masaüstü əlavə et';

  @override
  String get remoteDesktopEdit => 'Uzaq masaüstünü redaktə et';

  @override
  String get remoteDesktopDomain => 'Domen (istəyə bağlı)';

  @override
  String get remoteDesktopPassword => 'Parol (istəyə bağlı)';

  @override
  String get remoteDesktopSavePassword => 'Parolu yadda saxla';

  @override
  String get remoteDesktopSavePasswordTip =>
      'Şifrələnmiş verilənlər bazasında saxlanılır. Ehtiyat nüsxələr saxlanılmış parolları ehtiva edir və həmişə şifrələnir.';

  @override
  String get remoteDesktopShareSession => 'Sessiyanı paylaş';

  @override
  String get remoteDesktopProtocol => 'Protokol';

  @override
  String get remoteDesktopUniqueName =>
      'Bu server üçün profil adları unikal olmalıdır.';

  @override
  String get remoteDesktopNameRequired => 'Profil adı daxil et.';

  @override
  String get remoteDesktopHostRequired => 'Hədəf host daxil et.';

  @override
  String get remoteDesktopPortRequired => 'Etibarlı port daxil et.';

  @override
  String get remoteDesktopUsernameRequired => 'RDP istifadəçi adını daxil et.';

  @override
  String get remoteDesktopNameInvalid =>
      'Profil adı ən çox 64 simvol ola bilər və sətir sonu ola bilməz.';

  @override
  String get remoteDesktopHostInvalid =>
      'Hədəf host boşluq və ya sətir sonu ehtiva edə bilməz.';

  @override
  String get remoteDesktopProtocolInvalid => 'Dəstəklənməyən protokol.';

  @override
  String get remoteDesktopCredentialInvalid =>
      'İstifadəçi adı və domen ən çox 256 simvol ola bilər və sətir sonu ola bilməz.';

  @override
  String get remoteDesktopVncPasswordHint =>
      'Klassik VNC yalnız ilk 8 simvoldan istifadə edir';

  @override
  String get remoteDesktopVncPasswordAscii =>
      'Klassik VNC parolları yalnız ASCII simvollarından ibarət olmalıdır.';

  @override
  String get remoteDesktopCertificateRequired =>
      'Sertifikatın təsdiqi tələb olunur';

  @override
  String get remoteDesktopWaiting => 'Masaüstü gözlənilir…';

  @override
  String get remoteDesktopFailStandardRdpSecurityOnly =>
      'Server yalnız Standard RDP Security (RC4) təklif edir, bu dəstəklənmir. xrdp.ini faylında security_layer=tls (və ya negotiate) təyin edin və xrdp-nin TLS sertifikatını oxuya bildiyinə əmin olun.';

  @override
  String get remoteDesktopFailServerCertificateMissing =>
      'Serverin TLS sertifikatı yoxdur. Serverdə sertifikat quraşdırın; xrdp üçün xrdp.ini faylında certificate və key_file təyin edin.';

  @override
  String get remoteDesktopFailClientCertificateRequired =>
      'Server müştəri sertifikatı (smart kartla giriş) tələb edir, bu dəstəklənmir.';

  @override
  String get remoteDesktopFailWrongCredentials =>
      'İstifadəçi adı və ya parol yanlışdır.';

  @override
  String get remoteDesktopFailAccountLockedOut =>
      'Hesab bloklanıb. Sonra yenidən cəhd edin və ya administratordan bloku açmasını xahiş edin.';

  @override
  String get remoteDesktopFailAccountDisabled => 'Hesab deaktiv edilib.';

  @override
  String get remoteDesktopFailAccountExpired => 'Hesabın müddəti bitib.';

  @override
  String get remoteDesktopFailPasswordExpired =>
      'Parolun müddəti bitib və ya dəyişdirilməlidir. Əvvəlcə onu serverdə dəyişin.';

  @override
  String get remoteDesktopFailLogonRestricted =>
      'Hesab bu vaxtda və ya bu cihazdan daxil ola bilməz, ya da onun boş parolu ilə uzaqdan girişə icazə verilmir.';

  @override
  String get remoteDesktopFailRemoteLogonDenied =>
      'Hesabın Uzaq Masaüstü ilə daxil olmasına icazə verilmir. Serverdə onu Remote Desktop Users qrupuna əlavə edin.';

  @override
  String get remoteDesktopFailFreshCredentialsRequired =>
      'Server saxlanmış giriş məlumatlarını qəbul etmir. Parolu yenidən daxil edin.';

  @override
  String get remoteDesktopFailIdleTimeout =>
      'Sessiya serverin boş qalma limitindən sonra kəsildi.';

  @override
  String get remoteDesktopFailSessionTimeLimit =>
      'Sessiya serverin vaxt limitinə çatdı.';

  @override
  String get remoteDesktopFailReplacedByOtherConnection =>
      'Başqa bağlantı bu sessiyanı ələ keçirdi.';

  @override
  String get remoteDesktopFailDisconnectedOnServer =>
      'Sessiya serverdə kəsildi.';

  @override
  String get remoteDesktopFailLoggedOffByAdministrator =>
      'Administrator sessiyadan çıxış etdi.';

  @override
  String get remoteDesktopFailLoggedOff => 'Sessiyadan çıxış edildi.';

  @override
  String get remoteDesktopFailServerShutdown => 'Server söndürülür.';

  @override
  String get remoteDesktopFailServerReboot => 'Server yenidən başladılır.';

  @override
  String get remoteDesktopFailServerDeniedConnection =>
      'Server bağlantını rədd etdi.';

  @override
  String get remoteDesktopFailLicensingFailed =>
      'Serverdə Uzaq Masaüstü lisenziyalaşdırması uğursuz oldu. Lisenziya serverini və Müştəri Giriş Lisenziyalarını (CAL) yoxlayın.';

  @override
  String get remoteDesktopFailVncSecurityUnsupported =>
      'VNC serveri dəstəklənən təhlükəsizlik növü təklif etmir; yalnız VNC parolu və ya təhlükəsizliksiz bağlantı dəstəklənir. TigerVNC üçün SecurityTypes=VncAuth təyin edin.';

  @override
  String get remoteDesktopFailPasswordRequired =>
      'VNC serveri parol tələb edir.';

  @override
  String get tcpTargetUnreachable =>
      'Server bu ünvana qoşula bilmədi. Xidmətin işlədiyini və həmin portu dinlədiyini yoxlayın.';

  @override
  String get sshTcpForwardingProhibited =>
      'SSH serveri bu bağlantını yönləndirməkdən imtina etdi. Onun sshd_config faylında AllowTcpForwarding və PermitOpen ayarlarını, authorized_keys-də açar üçün no-port-forwarding və ya permitopen seçimini yoxlayın.';

  @override
  String get monitorRelayForbidden =>
      'Monitor bu bağlantını rədd etdi: parolu dəyişib və ya HTTP üzərindən işləməyə razı deyil. Yenidən daxil olun və ya HTTPS ilə qoşulun.';

  @override
  String get remoteDesktopCertificateChanged =>
      'Uzaq masaüstü sertifikatı dəyişdi';

  @override
  String get remoteDesktopTrustCertificate => 'Sertifikata etibar edilsin?';

  @override
  String get remoteDesktopCertificateChangedTip =>
      'Sertifikatın barmaq izi saxlanılan dəyərlə uyğun gəlmir. Etibarı dəyişməzdən əvvəl yeni barmaq izini yoxla.';

  @override
  String get remoteDesktopCertificateUnverifiedTip =>
      'Sistem bu sertifikatı yoxlaya bilmədi. Davam etməzdən əvvəl onun SHA-256 barmaq izini yoxla.';

  @override
  String get remoteDesktopReplaceTrust => 'Etibarı dəyiş';

  @override
  String get remoteDesktopTrustReconnect => 'Etibar et və yenidən qoşul';

  @override
  String get certTrust => 'Etibar et';

  @override
  String remoteDesktopDeleteProfile(String name) {
    return '“$name” uzaq masaüstü profili silinsin?';
  }

  @override
  String remoteDesktopReconnectAttempt(int attempt) {
    return 'Yenidən qoşulur ($attempt/3)…';
  }

  @override
  String remoteDesktopPreviousCertificate(String fingerprint) {
    return 'Əvvəllər etibar edilən\n$fingerprint';
  }

  @override
  String remoteDesktopCertificateSubject(String subject) {
    return 'Subyekt: $subject';
  }

  @override
  String remoteDesktopCertificateIssuer(String issuer) {
    return 'Veren: $issuer';
  }

  @override
  String remoteDesktopCertificateValidity(String start, String end) {
    return 'Etibarlıdır: $start – $end';
  }

  @override
  String get pveAuthToken => 'API tokeni';

  @override
  String get pveVersionLow =>
      'Bu funksiya hazırda sınaq mərhələsindədir və yalnız PVE 8+ üzərində sınaqdan keçirilib. Ehtiyatla istifadə et.';

  @override
  String get pveTokenId => 'Token ID-si';

  @override
  String get pveTokenSecret => 'Token sirri';

  @override
  String get pveTokenTip =>
      'PVE-də Datacenter → Permissions → API Tokens bölməsində yaradın. Göstəriləcək yollarda VM.Audit, VM.PowerMgmt, VM.Console, VM.Snapshot, VM.Snapshot.Rollback, Datastore.Audit və Sys.Audit lazımdır; imtiyaz ayrılması açıqdırsa, bunları tokenin özünə verin.';

  @override
  String pveTokenNoPrivileges(String account, String command) {
    return '$account tokeni bu hostda heç nə görə bilmir. İmtiyaz ayrılığı olan token istifadəçisinin icazələrini almır; PVE hostunda icazə verin:\n$command\nvə ya tokendə \"Privilege Separation\" seçimini götürün.';
  }

  @override
  String pveUserNoPrivileges(String account, String command) {
    return '$account bu hostda heç nə görə bilmir. PVE hostunda icazə verin:\n$command';
  }

  @override
  String get pveTokenIdInvalid =>
      'Token ID user@realm!tokenid formatında olmalıdır';

  @override
  String get pvePasswordAuthTip =>
      'PAM realm-də SSH istifadəçisi kimi SSH parolu ilə, SSH açar istifadə edirsə aşağıdakı PVE parolu ilə daxil olur. Lazım olduqda iki faktorlu kod soruşulur.';

  @override
  String get pveCertUnpinned =>
      'Hələ təsdiqlənməyib. Etibarlı CA imzalamayıbsa, növbəti bağlantı sertifikatı təsdiq üçün göstərəcək.';

  @override
  String get pveCertForget => 'Sertifikatı unut';

  @override
  String get pveCertForgetTip =>
      'Növbəti bağlantı PVE sertifikatını yenidən təsdiq üçün göstərəcək.';

  @override
  String get virtualization => 'Virtuallaşdırma';

  @override
  String get virtGuests => 'Virtual maşınlar';

  @override
  String get virtHosts => 'Hostlar';

  @override
  String get virtCheckServer => 'Bu serveri yoxla';

  @override
  String get virtCheckAll => 'Bütün serverləri yoxla';

  @override
  String get virtProbeNotChecked => 'Hələ yoxlanılmayıb';

  @override
  String get virtProbeAbsent => 'Host deyil';

  @override
  String virtProbeContainer(String kind) {
    return '$kind konteyneri';
  }

  @override
  String get virtProbeContainerTip =>
      'Bu server konteynerdə işləyir, yəni host deyil, qonaqdır. Onu işlədən hostdan idarə olunur.';

  @override
  String get virtProbePve => 'PVE, qurulmayıb';

  @override
  String virtPveSetupTip(String version) {
    return 'Bu serverdə $version işləyir. Virtual maşınlarını və konteynerlərini burada idarə etmək üçün server ayarlarında API girişini doldurun (API tokeni tövsiyə olunur).';
  }

  @override
  String get virtNoHosts => 'Virtualizasiya hostu yoxdur';

  @override
  String get virtNoHostsTip =>
      'Proxmox VE işlədən və API girişi doldurulmuş server hostdur, virsh cavab verən server də. Digər serverləri host dəyişdiricisindən yoxlamaq olar.';

  @override
  String get virtNoGuests => 'Virtual maşın və ya konteyner yoxdur';

  @override
  String get virtPaused => 'Dayandırılıb';

  @override
  String get virtStarting => 'Başladılır…';

  @override
  String get virtStopping => 'Dayandırılır…';

  @override
  String get virtRebooting => 'Yenidən başladılır…';

  @override
  String get virtMigrating => 'Köçürülür…';

  @override
  String get virtBackingUp => 'Ehtiyat nüsxə çıxarılır…';

  @override
  String get virtResume => 'Davam et';

  @override
  String get virtOverview => 'İcmal';

  @override
  String get virtConsole => 'Konsol';

  @override
  String get virtConsoleNone => 'Bu qonaq üçün konsol qurulmayıb';

  @override
  String get virtConsoleGraphical => 'Qrafik';

  @override
  String get virtVncPasswordNeeded => 'Bu ekran parol tələb edir';

  @override
  String get virtConsoleSerialTip =>
      'Qonağın seriya konsolunu hostda virsh ilə açır. Bağlantını kəs və ya Ctrl+] hostun shell-inə qaytarır.';

  @override
  String virtConsoleVia(String transport) {
    return '$transport vasitəsilə';
  }

  @override
  String get virtConsoleEnterTip => 'Çıxış yoxdur? Enter basın';

  @override
  String virtConsoleAutoEnter(int seconds) {
    return 'Sorğunu göstərmək üçün $seconds saniyədən sonra Enter basılacaq';
  }

  @override
  String get virtConsoleEnterNow => 'İndi';

  @override
  String get virtOffTip =>
      'CPU, yaddaş, disk və şəbəkəni burada canlı görmək üçün başladın.';

  @override
  String get virtAllocated => 'Ayrılıb';

  @override
  String virtRunningCount(int running, int total) {
    return '$running işləyir · cəmi $total';
  }

  @override
  String get virtTemplate => 'Şablon';

  @override
  String get virtAutostart => 'Hostla birlikdə başlayır';

  @override
  String get virtErrUnreachable => 'Bu hosta çatmaq mümkün olmadı';

  @override
  String get virtErrNotConfigured => 'Bu serverin PVE ayarları natamamdır';

  @override
  String get virtErrNotConfiguredTip =>
      'Server ayarlarında ünvanı, həmçinin parolu və ya API tokenini yoxlayın.';

  @override
  String get virtErrAuthFailed => 'Host girişi rədd etdi';

  @override
  String get virtErrCertUnconfirmed => 'Hostun sertifikatını təsdiqləyin';

  @override
  String get virtErrCertChanged => 'Hostun sertifikatı dəyişib';

  @override
  String get virtErrRelayNotGranted =>
      'Monitor bu bağlantı üzərindən serverdən TCP bağlantıları açmır.';

  @override
  String get virtErrExecNotGranted => 'Monitor əmrləri icra etmir';

  @override
  String get virtErrNotInstalled => 'Bu serverdə virsh quraşdırılmayıb';

  @override
  String get virtErrServerRemoved => 'Bu server artıq mövcud deyil';

  @override
  String get virtErrSudoRequired =>
      'libvirt-ə çatmaq üçün sudo parol tələb edir';

  @override
  String get virtErrSudoRejected => 'sudo parolu rədd etdi';

  @override
  String get virtErrInvalidResponse => 'Host gözlənilməz formada cavab verdi';

  @override
  String get virtErrActionFailed => 'Host əməliyyatı rədd etdi';

  @override
  String get remoteSessionIdleTimeout => 'Tərk edildikdə bağla';

  @override
  String get remoteSessionIdleTimeoutTip =>
      'Uzaq masaüstündən və ya virtual maşının konsolundan çıxdıqdan sonra bağlantı bir müddət açıq qalır. Bağlanmazdan əvvəl xəbərdarlıq göstərilir və bağlantını saxlamaq üçün 10 saniyə vaxt verilir.';

  @override
  String get remoteSessionKeepAlive => 'Açıq saxla';

  @override
  String get remoteSessionClosedAway => 'Fəaliyyətsizlik səbəbindən bağlandı';

  @override
  String remoteSessionClosingIn(int seconds) {
    return '$seconds san sonra bağlanır';
  }

  @override
  String get virtSnapshots => 'Snapshotlar';

  @override
  String get virtSnapshotCreate => 'Snapshot yarat';

  @override
  String get virtSnapshotNone => 'Hələ snapshot yoxdur';

  @override
  String get virtSnapshotWithMemory => 'Disklər və yaddaş';

  @override
  String get virtSnapshotDiskOnly => 'Yalnız disklər';

  @override
  String get virtSnapshotParent => 'Valideyn';

  @override
  String get virtSnapshotRevert => 'Geri qaytar';

  @override
  String get virtSnapshotMemory => 'Yaddaşı daxil et';

  @override
  String get virtSnapshotMemoryTip =>
      'Geri qaytardıqda qonaq bu andan davam edir.';

  @override
  String get virtSnapshotMemoryAlways =>
      'Burada işləyən qonağın snapshotu həmişə yaddaşı daxil edir.';

  @override
  String get virtSnapshotMemoryOff =>
      'Qonaq işləmir, ona görə yalnız diskləri saxlanılır.';

  @override
  String get virtSnapshotNameInvalid =>
      'Əvvəl hərf, sonra hərf, rəqəm, - və ya _; 2-dən 40-a qədər simvol.';

  @override
  String get virtSnapshotNameTaken => 'Bu adda snapshot artıq var.';

  @override
  String get virtSnapshotRevertTip =>
      'Geri qaytarmaq snapshotdan sonrakı bütün dəyişiklikləri silir.';

  @override
  String virtSnapshotRevertAsk(String guest, String snapshot) {
    return '$guest $snapshot vəziyyətinə qaytarılsın? O vaxtdan bəri bütün dəyişikliklər itəcək.';
  }

  @override
  String virtSnapshotRevertStops(String guest) {
    return 'Bu snapshotda yaddaş yoxdur: $guest dayandırılacaq.';
  }

  @override
  String get virtSnapshotStartAfter => 'Sonra başlat';

  @override
  String get virtVolumes => 'Həcmlər';

  @override
  String get virtNoPools => 'Yaddaş hovuzu yoxdur';

  @override
  String get virtNoNetworks => 'Şəbəkə yoxdur';

  @override
  String get virtPoolInactive =>
      'Hovuz aktiv deyil, ona görə həcmləri siyahılana bilmir.';

  @override
  String get virtShared => 'Qovşaqlar arasında paylaşılır';

  @override
  String get virtBackingFile => 'Əsas fayl';

  @override
  String get virtNetIsolated => 'Təcrid olunmuş';

  @override
  String get virtNetBridged => 'Körpü';

  @override
  String get virtNetRouted => 'Marşrutlaşdırılmış';

  @override
  String get virtBridge => 'Körpü';

  @override
  String get virtPorts => 'Portlar';

  @override
  String get virtAttachedGuests => 'Qoşulmuş qonaqlar';

  @override
  String get virtNoAttachedGuests => 'Qoşulmuş qonaq yoxdur';

  @override
  String get virtCreateVm => 'Yeni virtual maşın';

  @override
  String get virtCreateLxc => 'Yeni konteyner';

  @override
  String get virtCreateGuest => 'Yeni virtual maşın və ya konteyner';

  @override
  String get virtKindVm => 'Virtual maşın';

  @override
  String get virtKindLxc => 'Konteyner';

  @override
  String get virtHostname => 'Host adı';

  @override
  String get virtInstallMedia => 'Quraşdırma mediası';

  @override
  String get virtNoIsos => 'Bu hostda ISO şəkli yoxdur';

  @override
  String get virtNoTemplates =>
      'Bu hostda konteyner şablonu yoxdur. PVE-də yaddaşın CT Şablonları bölməsindən yükləmək olar.';

  @override
  String get virtNoDiskStorage =>
      'Bu hostda yeni disk qəbul edən yaddaş yoxdur';

  @override
  String get virtStartAfterCreate => 'Yaradandan sonra başlat';

  @override
  String get virtUnprivileged => 'İmtiyazsız konteyner';

  @override
  String get virtUnprivilegedTip => 'Onun root-u hostda adi istifadəçidir.';

  @override
  String get virtSshKeys => 'SSH açıq açarları';

  @override
  String get virtCredentialsTip => 'root parolu, SSH açarları və ya hər ikisi.';

  @override
  String virtCreated(String name) {
    return '$name yaradıldı';
  }

  @override
  String virtCreatedNotStarted(String name) {
    return '$name yaradıldı, amma başlamadı';
  }

  @override
  String get virtErrExists => 'Bu adda qonaq və ya disk artıq var';

  @override
  String get virtCreateNameInvalidLibvirt =>
      'Hərflər, rəqəmlər, ., _ və -, hərf və ya rəqəmlə başlayır; 63 simvola qədər.';

  @override
  String get virtCreateNameInvalidPve =>
      'Hərflər, rəqəmlər və -, nöqtələrlə ayrılmış hissələr; 63 simvola qədər.';

  @override
  String get virtCreateNameTaken => 'Bu adda qonaq var.';

  @override
  String get virtCreateVmidTaken => 'Bu VMID məşğuldur.';

  @override
  String get virtCreateCoresInvalid => 'Bu hostun icazə verdiyindən çox nüvə.';

  @override
  String get virtCreateMemoryInvalid => 'Kifayət qədər boş yaddaş yoxdur.';

  @override
  String get virtCreateStorageMissing => 'Diskin saxlanacağı yeri seç.';

  @override
  String get virtCreateDiskInvalid => '1 GiB-dən 64 TiB-a qədər.';

  @override
  String get virtCreateTemplateMissing => 'Şablon seçin.';

  @override
  String get virtCreateCredentialsMissing =>
      'root parolu və ya SSH açıq açarı təyin et.';

  @override
  String virtCreatePasswordShort(int min) {
    return 'Ən azı $min simvol.';
  }

  @override
  String get virtCreateSshKeysInvalid => 'Hər sətirdə bir OpenSSH açıq açarı.';

  @override
  String get virtDeleteDisks => 'Disklərini də sil';

  @override
  String get virtDeleteDisksPve =>
      'Diskləri onunla birlikdə silinir; quraşdırma mediası saxlanılır.';

  @override
  String virtDeleted(String name) {
    return '$name silindi';
  }

  @override
  String get pveTokenTipCreate =>
      'Qonaq yaratmaq və silmək üçün həmçinin VM.Allocate, VM.Config.*, Datastore.AllocateSpace və SDN.Use lazımdır.';

  @override
  String get pveTokenTipHardware =>
      'Avadanlığı redaktə etmək üçün VM.Config.CPU, VM.Config.Memory, VM.Config.Disk, VM.Config.CDROM, VM.Config.Network və VM.Config.Options lazımdır; yeni disklər və interfeyslər üçün həmçinin Datastore.AllocateSpace və SDN.Use lazımdır. Video kart, USB və PCI cihazları üçün VM.Config.HWType da lazımdır; resurs xəritəsi ilə verilən cihaz üçün onun üzərində Mapping.Use, xəritələri siyahılamaq üçün Mapping.Audit lazımdır.';

  @override
  String get pveTokenTipBackup =>
      'Klonlama VM.Clone, yedəkləmə və bərpa VM.Backup, şablona çevirmə VM.Allocate tələb edir; yedəkləmə işləri həmçinin oxumaq üçün Sys.Audit, yaratmaq, düzəltmək və silmək üçün / üzərində Sys.Modify tələb edir; kopyanın və ya yedəyin getdiyi yerdə Datastore.AllocateSpace də lazımdır.';

  @override
  String get virtErrConflict => 'Başqa yerdə dəyişdirilib';

  @override
  String get virtErrConflictTip =>
      'Bu konfiqurasiya burada oxunandan sonra başqası tərəfindən dəyişdirildi, ona görə heç nə dəyişdirilmədi. Yenidən oxundu: hələ lazımdırsa dəyişikliyi təkrar edin.';

  @override
  String get virtHardware => 'Avadanlıq';

  @override
  String get virtHwAddDisk => 'Disk əlavə et';

  @override
  String get virtHwAddMount => 'Qoşulma nöqtəsi əlavə et';

  @override
  String get virtHwAddNic => 'Şəbəkə interfeysi əlavə et';

  @override
  String get virtHwAppliesOnRestart =>
      'Yadda saxlanıldı. Növbəti başlanğıcda qüvvəyə minir.';

  @override
  String get virtHwAutostart => 'Hostla birlikdə başlat';

  @override
  String get virtHwAutostartPve => 'onboot · VMID sırası ilə başladılır';

  @override
  String get virtHwBalloonLibvirt => 'Cari yaddaş';

  @override
  String get virtHwBalloonNote =>
      'Yaddaş azaldıqda hostun qonağın boş yaddaşını geri almasına icazə verir';

  @override
  String get virtHwBoot => 'Yükləmə';

  @override
  String get virtHwBootOrder => 'Yükləmə sırası';

  @override
  String get virtHwBootTip =>
      'Oxlar cihazı yerini dəyişir; toxunmaq ondan yükləməni açır və ya bağlayır.';

  @override
  String get virtHwCdrom => 'CD-ROM';

  @override
  String get virtHwConfigFile => 'Konfiqurasiya faylı';

  @override
  String get virtHwCores => 'Nüvələr';

  @override
  String get virtHwCpuTypeDefault => 'Standart';

  @override
  String get virtHwDeleteVolume => 'Həcmini də sil';

  @override
  String get virtHwDetach => 'Ayır';

  @override
  String get virtHwDiskHotplug => 'İsti qoşulma: işləyərkən əlavə edilə bilər';

  @override
  String get virtHwDisksLxc => 'Kök disk və qoşulma nöqtələri';

  @override
  String get virtHwEject => 'Çıxar';

  @override
  String get virtHwEmpty => 'Daşıyıcı yoxdur';

  @override
  String get virtHwFirewall => 'Təhlükəsizlik divarı';

  @override
  String virtHwFree(String size) {
    return '$size boş';
  }

  @override
  String get virtHwGrow => 'Böyüt';

  @override
  String get virtHwGrowNote => 'Disklər yalnız böyüdülə bilər.';

  @override
  String get virtHwGrowNoteRunning =>
      'Disklər yalnız böyüyür. İşləyərkən böyüdülübsə, bölmə qonaqda genişləndirilməlidir.';

  @override
  String get virtHwGuestUsed => 'Qonağın istifadə etdiyi';

  @override
  String virtHwHostCpus(int threads, int allocated) {
    return 'Host $threads axın · $allocated ayrılıb';
  }

  @override
  String virtHwHostMem(String total, String allocated) {
    return 'Host $total · $allocated ayrılıb';
  }

  @override
  String get virtHwHotplugNow => 'İsti qoşulma: dərhal qüvvəyə minir.';

  @override
  String get virtHwIssueBootEmpty => 'Ən azı bir cihaz işarələyin';

  @override
  String virtHwIssueCpuCount(int max) {
    return 'Cəmi 1 ilə $max vCPU arası';
  }

  @override
  String get virtHwIssueCpuOnline => 'Aktiv vCPU-lar: 1-dən cəmə qədər';

  @override
  String get virtHwIssueDiskShrink =>
      'İndikindən böyük olmalıdır: disklər yalnız böyüyür';

  @override
  String get virtHwIssueDiskSize => '1 ilə 65536 GiB arası';

  @override
  String virtHwIssueMemory(int min, int max) {
    return '$min ilə $max MiB arası';
  }

  @override
  String get virtHwIssueMemoryMin => 'Yaddaşdan çox olmamalıdır';

  @override
  String get virtHwIssueMountPoint => '/data kimi mütləq yol';

  @override
  String get virtHwIssueStorageSpace => 'Yaddaşdakı boş yerdən çoxdur';

  @override
  String get virtHwLater => 'Yenidən başladıqda qüvvəyə minir';

  @override
  String get virtHwLess => 'Azalt';

  @override
  String get virtHwLinkDown => 'Ayrılıb';

  @override
  String get virtHwLinkNote =>
      'Söndürüldükdə qonaq kabelin çıxarıldığını görür; yenidən başlatma lazım deyil';

  @override
  String get virtHwLinkUp => 'Qoşulub';

  @override
  String get virtHwMac => 'MAC ünvanı';

  @override
  String get virtHwModel => 'Model';

  @override
  String get virtHwMore => 'Artır';

  @override
  String get virtHwMountFromPool =>
      'Qoşulma nöqtələri birbaşa yaddaşdan ayrılır';

  @override
  String get virtHwMountPoint => 'Qoşulma nöqtəsi';

  @override
  String get virtHwMoveDown => 'Aşağı';

  @override
  String get virtHwMoveUp => 'Yuxarı';

  @override
  String get virtHwNewDisk => 'Yeni disk';

  @override
  String get virtHwNewMount => 'Yeni qoşulma nöqtəsi';

  @override
  String get virtHwNewNic => 'Yeni şəbəkə interfeysi';

  @override
  String get virtHwNicHotplug =>
      'virtio interfeysləri isti qoşulmanı dəstəkləyir';

  @override
  String get virtHwNics => 'Şəbəkə interfeysləri';

  @override
  String get virtHwNoMedia => 'Daşıyıcı yoxdur';

  @override
  String get virtHwNoNetworks => 'Burada şəbəkə və ya körpü yoxdur';

  @override
  String get virtHwNoStorage => 'Burada disk qəbul edən yaddaş yoxdur';

  @override
  String get virtHwOnline => 'Aktiv vCPU-lar';

  @override
  String get virtHwPendingBanner =>
      'Bəzi avadanlıq dəyişiklikləri yenidən başladıqda qüvvəyə minir';

  @override
  String get virtHwPickNet => 'Şəbəkə seçin';

  @override
  String get virtHwPickPool => 'Yaddaş və ölçü seçin';

  @override
  String get virtHwProcessor => 'Prosessor';

  @override
  String get virtHwRemove => 'Çıxar';

  @override
  String get virtHwRemoveCdrom => 'CD-ROM-u çıxar';

  @override
  String virtHwRemoveDiskAsk(String disk, String guest) {
    return '$disk $guest qonağından çıxarılsın?';
  }

  @override
  String virtHwRemoveNicAsk(String nic, String guest) {
    return '$nic $guest qonağından çıxarılsın?';
  }

  @override
  String get virtHwResources => 'Resurslar';

  @override
  String get virtHwRestartNow => 'İndi yenidən başlat';

  @override
  String get virtHwRevert => 'Geri qaytar';

  @override
  String get virtHwRevertAll => 'Hamısını geri qaytar';

  @override
  String get virtSetRenameStopped =>
      'Adını dəyişmək üçün qonağı söndürün: libvirt yalnız işləməyən qonağın adını dəyişir.';

  @override
  String virtSetIssueDescription(int max) {
    return 'Ən çox $max bayt (UTF-8), idarəetmə simvolları olmadan.';
  }

  @override
  String get virtSetManualStart => 'Əllə başladılır';

  @override
  String get virtSetProtection => 'Qoruma';

  @override
  String get virtSetProtectionNote =>
      'Qonağın silinməsini və disklərinin dəyişdirilməsini qadağan edir';

  @override
  String get virtSetIrreversible => 'Geri qaytarıla bilməz';

  @override
  String get virtSetDeleteStopFirst => 'Silməzdən əvvəl söndürün.';

  @override
  String get virtSetDeleteProtected =>
      'Qoruma aktivdir: əvvəlcə Ümumi bölməsində söndürün.';

  @override
  String get virtSetDeleteAgain => 'Təsdiqləmək üçün yenidən basın';

  @override
  String virtSetDeleteConfirm(String name) {
    return '$name sil';
  }

  @override
  String get virtSetDeleteVm => 'Virtual maşını sil';

  @override
  String get virtSetDeleteLxc => 'Konteyneri sil';

  @override
  String get virtHwSockets => 'Soketlər';

  @override
  String get virtHwSource => 'Mənbə';

  @override
  String get virtHwSwap => 'Swap';

  @override
  String get virtHwTopology => 'Soket × nüvə';

  @override
  String virtHwTopologyValue(int sockets, int cores, int threads) {
    return '$sockets soket × $cores nüvə × $threads axın';
  }

  @override
  String virtHwTotal(String size) {
    return 'cəmi $size';
  }

  @override
  String get virtHwVolumeKept =>
      'Disk konfiqurasiyadan çıxarıldı, lakin işləyən virtual maşın hələ də ondan istifadə etdiyinə görə volume saxlanıldı. Virtual maşın növbəti dəfə başladıqda volume ayrılacaq.';

  @override
  String get virtHwBus => 'Şin';

  @override
  String get virtHwCache => 'Keş';

  @override
  String get virtHwBusStopped => 'Şin yalnız qonaq dayandırılanda dəyişir.';

  @override
  String get virtHwMacGenerate => 'Yarat';

  @override
  String get virtHwIssueMac =>
      'Unicast MAC ünvanı olmalıdır, məs. 52:54:00:12:34:56';

  @override
  String get virtHwIssueStopFirst => 'Əvvəlcə qonağı dayandırın';

  @override
  String get virtHwIssueStorageMissing => 'Əvvəlcə yaddaş seçin';

  @override
  String get virtHwIssueDevice => 'Əvvəlcə cihaz seçin';

  @override
  String get virtHwDevices => 'CD-ROM və ötürmə';

  @override
  String get virtHwDevicesEmpty => 'USB və PCI ötürməsi, CD-ROM, TPM';

  @override
  String get virtHwAddDevice => 'Cihaz əlavə et';

  @override
  String get virtHwNewDevice => 'Yeni cihaz';

  @override
  String get virtHwUsbHotplug => 'USB ötürməsi isti qoşulmanı dəstəkləyir.';

  @override
  String get virtHwPci => 'PCI ötürməsi';

  @override
  String get virtHwIommuOffTitle => 'Hostda IOMMU yoxdur';

  @override
  String get virtHwIommuOffBody =>
      'Əvvəlcə hostun BIOS-unda VT-d və ya AMD-Vi-ni, nüvəsində IOMMU-nu açın. O vaxta qədər PCI cihazı verilmiş qonaq başlamayacaq.';

  @override
  String get virtHwPciTitle => 'Hostda IOMMU tələb olunur';

  @override
  String get virtHwPciBody =>
      'Ötürüldükdən sonra host cihazdan istifadə edə bilməz, qonaq da işləyərkən köçürülə bilməz.';

  @override
  String virtHwIommuGroup(int group) {
    return 'IOMMU qrupu $group';
  }

  @override
  String virtHwIommuShared(int count) {
    return 'IOMMU qrupunu paylaşan $count cihaz birlikdə ötürülür';
  }

  @override
  String get virtHwNoHostDevices => 'Bu hostda ötürüləcək cihaz yoxdur';

  @override
  String get virtHwMappingsOnly =>
      'Burada yalnız resurs xəritələri istifadə oluna bilər: PVE xam cihaz ötürməyə yalnız parolu ilə daxil olmuş root@pam-a icazə verir. Xəritələri Data mərkəzi → Resurs xəritələri bölməsində yaradın.';

  @override
  String get virtHwTpmNote => 'Windows 11 TPM 2.0 tələb edir.';

  @override
  String get virtHwDisplay => 'Ekran';

  @override
  String get virtHwProtocol => 'Protokol';

  @override
  String get virtHwListen => 'Dinləmə';

  @override
  String get virtHwGpu => 'Video kart';

  @override
  String get virtHwListenAllTitle => 'Konsol şəbəkəyə açıqdır';

  @override
  String get virtHwListenAllBody =>
      'Bütün ünvanlarda dinləmək hosta çatan hər kəsə konsola qoşulmağa imkan verir. 127.0.0.1-də saxlayın və SSH tuneli ilə qoşulun.';

  @override
  String get virtHwFirmware => 'Proqram təminatı';

  @override
  String get virtHwUefiSub =>
      'OVMF · Secure Boot dəstəkli, Windows 11 üçün lazımdır';

  @override
  String get virtHwBiosSub => 'SeaBIOS · köhnə sistemlər və MBR diskləri';

  @override
  String get virtHwSecureBootNote =>
      'Yalnız imzalı nüvə və yükləyiciləri başladır';

  @override
  String get virtHwFirmwareWarnTitle =>
      'Quraşdırılmış sistemin proqram təminatını dəyişməyin';

  @override
  String get virtHwFirmwareWarnBody =>
      'UEFI ilə BIOS arasında keçid quraşdırılmış sistemi yüklənməz edir.';

  @override
  String get virtHwFirmwareStopped =>
      'Proqram təminatı yalnız qonaq dayandırılanda dəyişir.';

  @override
  String get virtHwSecureBootVars =>
      'Secure Boot-u açıb-söndürmək EFI dəyişənlərini yenidən yaradır; onlarda saxlanan yükləmə qeydləri itir.';

  @override
  String get virtHwEfiStorage => 'EFI dəyişənlərinin yeri';

  @override
  String virtHwSwitchFirmwareAsk(String guest, String firmware) {
    return '$guest $firmware rejiminə keçirilsin?';
  }

  @override
  String get virtCloneName => 'Yeni ad';

  @override
  String get virtCloneFull => 'Tam klon';

  @override
  String get virtCloneCopyDisks => 'Disk məzmununu kopyala';

  @override
  String get virtCloneLinkedNote =>
      'Söndürülü: şablonun disklərindən asılı bağlı klon';

  @override
  String get virtCloneFullOnly =>
      'Yalnız şablon bağlı klon kimi klonlana bilər';

  @override
  String get virtCloneEmptyNote => 'Söndürülü: eyni ölçüdə yeni boş disklər';

  @override
  String get virtCloneStopFirst => 'Klonlamadan əvvəl söndürün.';

  @override
  String get virtCloneFullShort => 'Tam';

  @override
  String get virtCloneLinkedShort => 'Bağlı';

  @override
  String get virtCloneEmptyShort => 'Boş disklər';

  @override
  String get virtCloning => 'Klonlanır…';

  @override
  String virtCloned(String name) {
    return '$name kimi klonlandı';
  }

  @override
  String get virtBackupPlan => 'Plan';

  @override
  String get virtBackupPlanWhere => 'Məlumat mərkəzi → Ehtiyat nüsxə';

  @override
  String get virtBackupNoPlanShort => 'Plan yoxdur';

  @override
  String get virtBackupNoPlan =>
      'Bu qonağı əhatə edən planlı ehtiyat nüsxə işi yoxdur.';

  @override
  String get virtBackupKeep => 'Saxla';

  @override
  String get virtBackupJobDisabled => 'Bu iş deaktivdir.';

  @override
  String virtBackupCount(int count) {
    return '$count nüsxə';
  }

  @override
  String virtSnapshotCount(int count) {
    return '$count snapshot';
  }

  @override
  String get virtBackupNoStorage =>
      'Bu qovşaqda ehtiyat nüsxələri saxlayan anbar yoxdur.';

  @override
  String get virtBackupLiveTip =>
      'Virtual maşın işləyərkən snapshot rejimində, onu dayandırmadan ehtiyat nüsxə yarat.';

  @override
  String get virtBackupStoppedTip => 'Söndürülüb: olduğu kimi nüsxələnir';

  @override
  String get virtBackupNow => 'İndi nüsxələ';

  @override
  String get virtBackupNotes => 'Qeydlər';

  @override
  String get virtBackupProtected =>
      'Qorunur: qoruma PVE-də götürülənə qədər silinə bilməz.';

  @override
  String virtBackupVerified(String state) {
    return 'Yoxlama: $state';
  }

  @override
  String get virtBackupRestoreOverwrites => 'Bərpa cari diskləri üzərinə yazır';

  @override
  String get virtBackupStopFirst => 'Bərpadan əvvəl söndürün.';

  @override
  String get virtBackupRestoreAgain =>
      'Qonağın diskləri və konfiqurasiyası nüsxədəkilərlə əvəz olunur.';

  @override
  String get virtBackupDeleteConfirm => 'Nüsxəni sil';

  @override
  String get virtBackupRestoreNew => 'Yeni kimi bərpa et';

  @override
  String get virtBackupRestoreConfirm => 'Üzərinə bərpa et';

  @override
  String get virtBackupDone => 'Nüsxə hazırdır';

  @override
  String get virtBackupDeleted => 'Nüsxə silindi';

  @override
  String virtBackupRestored(String time) {
    return '$time tarixindən bərpa edildi';
  }

  @override
  String pveNeedsPrivilege(
    String account,
    String privilege,
    String path,
    String command,
  ) {
    return '$account hesabının $path üzərində $privilege icazəsi yoxdur. PVE hostunda verin:\n$command';
  }

  @override
  String get virtCanDelete => 'Silinə bilər';

  @override
  String get virtInUse => 'İstifadədədir';

  @override
  String get virtOps => 'Əməliyyatlar';

  @override
  String get virtPool => 'Yaddaş hovuzu';

  @override
  String get virtPoolNew => 'Yeni yaddaş hovuzu';

  @override
  String get virtStorageAdd => 'Yaddaş əlavə et';

  @override
  String virtPoolUsedPct(String pct) {
    return '$pct% istifadə olunub';
  }

  @override
  String get virtPoolInUse =>
      'Bir VM buradakı həcmdən istifadə edir, hovuzu dayandırmaq və ya silmək olmaz.';

  @override
  String get virtPoolDelete => 'Hovuzu sil';

  @override
  String get virtStorageRemove => 'Yaddaşı çıxar';

  @override
  String virtPoolDeleteAsk(String name) {
    return '$name hovuzu silinsin? Tərifi silinir, həcmləri yerində qalır.';
  }

  @override
  String virtStorageRemoveAsk(String name) {
    return '$name yaddaşı PVE konfiqurasiyasından çıxarılsın? İçindəkilər qalır.';
  }

  @override
  String virtPoolDeleteKeepsVolumes(int count) {
    return '$count həcmi diskdə qalır.';
  }

  @override
  String get virtPoolDeleteStorage => 'Qovluğunu da sil (yalnız boşdursa)';

  @override
  String virtPoolStopAsk(String name) {
    return '$name hovuzu dayandırılsın? Yenidən başlayana qədər həcmlər siyahılanmır və yaradılmır.';
  }

  @override
  String get virtStorageClusterWide =>
      'Bu, klasterdə bu yaddaşa malik hər bir node-a aiddir.';

  @override
  String get virtStorageDisable => 'Deaktiv et';

  @override
  String get virtStorageEnable => 'Aktiv et';

  @override
  String virtStorageDisableAsk(String name) {
    return '$name yaddaşı söndürülsün? Diskləri orada olan VM-lər yenidən aktivləşənə qədər başlamaz.';
  }

  @override
  String get virtPoolLogicalNote =>
      'Mövcud həcm qrupu olduğu kimi istifadə olunur; heç nə formatlanmır.';

  @override
  String get virtPoolMountPoint => 'Bağlama nöqtəsi';

  @override
  String get virtPoolSourceNfs => 'Mənbə (host:/yol)';

  @override
  String get virtPoolSourceVg => 'Həcm qrupu';

  @override
  String get virtPoolSourceThin => 'Həcm qrupu / thin pool';

  @override
  String get virtPoolSourceZfs => 'ZFS hovuzu';

  @override
  String get virtPoolTypeVg => 'LVM həcm qrupu';

  @override
  String get virtResNameEmpty => 'Ad daxil edin';

  @override
  String get virtResNotFound => 'Artıq bu hostda deyil';

  @override
  String get virtResUnsupported => 'Bu host bunu etmir';

  @override
  String get virtResNameInvalid =>
      'Bu hostun qəbul etdiyi ad deyil (hərf, rəqəm, . _ -)';

  @override
  String get virtResSourceInvalid => 'Etibarlı yol və ya mənbə deyil';

  @override
  String get virtResTargetInvalid => 'Mütləq yol';

  @override
  String get virtResCidrInvalid => 'Prefiksli ünvan, məs. 192.168.150.1/24';

  @override
  String get virtResDhcpInvalid =>
      'Şəbəkədə ardıcıl iki ünvan, hostun ünvanı olmadan';

  @override
  String get virtResSubnetTaken => 'Buradakı başqa şəbəkə bu alt şəbəkədədir';

  @override
  String get virtResBridgeInvalid => 'İnterfeys adı deyil';

  @override
  String get virtResFormat => 'Bu hovuz bu formatı dəstəkləmir';

  @override
  String get virtVolNew => 'Yeni həcm';

  @override
  String virtVolCount(int count) {
    return '$count həcm';
  }

  @override
  String get virtVolNone => 'Bu hovuzda hələ həcm yoxdur.';

  @override
  String get virtVolEmptyAttach =>
      'Yeni həcmi sonra istənilən VM-ə qoşmaq olar';

  @override
  String get virtVolEmptyUpload => 'ISO birbaşa da yüklənə bilər';

  @override
  String get virtVolPveName =>
      'PVE həcmi VM-inə görə adlandırır: vm-<VMID>-disk-<N>';

  @override
  String get virtVolUsers => 'İstifadə edən';

  @override
  String get virtVolAllocated => 'Ayrılıb';

  @override
  String get virtVolGrowFromGuest =>
      'VM istifadə edir: həmin VM-in Avadanlıq görünüşündən böyüdün';

  @override
  String get virtVolInUse => 'Bu həcmdən VM istifadə edir';

  @override
  String virtVolBackingOf(String names) {
    return '$names üçün əsas fayl';
  }

  @override
  String get virtVolIsBase =>
      'Digər həcmlər bunun üzərində qurulub; silmək onları korlayar';

  @override
  String get virtVolAttach => 'VM-ə qoş';

  @override
  String get virtVolAttachNote =>
      'İlk diskinin olduğu şinə yeni disk kimi qoşulur';

  @override
  String virtVolAttached(String name) {
    return '$name maşınına qoşuldu';
  }

  @override
  String get virtVolInsert => 'CD-ROM-a tax';

  @override
  String virtVolInserted(String name) {
    return '$name CD-ROM sürücüsünə taxıldı';
  }

  @override
  String virtVolNoCdrom(String name) {
    return '$name maşınında CD-ROM sürücüsü yoxdur';
  }

  @override
  String virtVolDeleteAsk(String name, String pool) {
    return '$name həcmi $pool hovuzundan silinsin? İçindəkilər həmişəlik itir.';
  }

  @override
  String get virtUploadIso => 'ISO yüklə';

  @override
  String virtUploadTo(String pool) {
    return '$pool hovuzuna yüklə';
  }

  @override
  String virtUploadDone(String name) {
    return '$name yükləndi';
  }

  @override
  String get virtNetConfig => 'Konfiqurasiya';

  @override
  String get virtNetConfigFile => 'Konfiqurasiya faylı';

  @override
  String get virtNetInternal => 'Daxili';

  @override
  String get virtNetBridgePorts => 'Körpü portları';

  @override
  String get virtNetHostBridge => 'Host körpüsü';

  @override
  String get virtNetPortsHint => 'eno2; daxili körpü üçün boş';

  @override
  String get virtNetDhcpRange => 'DHCP aralığı';

  @override
  String get virtNetDhcpTip => 'dnsmasq VM-lərə ünvan verir';

  @override
  String get virtNetVlanTip => 'VM şəbəkə kartları VLAN teqi daşıya bilər';

  @override
  String get virtNetNatTip =>
      'Host vasitəsilə: VM-lər çölə çıxır, çöldən daxil olmaq olmur';

  @override
  String get virtNetRoutedTip =>
      'NAT olmadan host yönləndirir: LAN-da geri marşrut lazımdır';

  @override
  String get virtNetIsolatedTip => 'Yalnız VM-lər və host bir-birinə çatır';

  @override
  String get virtNetBridgedTip =>
      'VM-lər hostun körpüsünə, fiziki şəbəkəsinə qoşulur';

  @override
  String get virtNetNew => 'Yeni şəbəkə';

  @override
  String get virtNetNewBridge => 'Yeni Linux körpüsü';

  @override
  String get virtNetVirtual => 'Virtual şəbəkə';

  @override
  String get virtNetDelete => 'Şəbəkəni sil';

  @override
  String virtNetDeleteAsk(String name) {
    return '$name şəbəkəsi silinsin? Dayandırılır və tərifi silinir.';
  }

  @override
  String virtNetDeleteAskPve(String name, String node) {
    return '$name körpüsü $node üzərindən çıxarılsın? İndi gözləyən konfiqurasiyadan, tətbiq ediləndə isə hostdan çıxır.';
  }

  @override
  String virtNetInUse(int count) {
    return 'Üzərindəki VM: $count. Silinə bilməz.';
  }

  @override
  String virtNetStopAsk(String name, int count) {
    return '$name dayandırılsın? Üzərindəki $count VM yenidən başlayana qədər şəbəkəsiz qalır.';
  }

  @override
  String get virtNetInactivePve =>
      'Aktiv deyil: yeni körpü tətbiq olunana qədər gözləyən konfiqurasiyadadır.';

  @override
  String get virtNetPveApplyNote =>
      'Gözləyən dəyişiklik kimi saxlanılır; konfiqurasiya tətbiq olunanda qüvvəyə minir (ifreload -a).';

  @override
  String get virtNetPendingSaved =>
      'Gözləyən kimi saxlanıldı: qüvvəyə minməsi üçün konfiqurasiyanı tətbiq edin';

  @override
  String virtNetPendingTitle(String node) {
    return '$node üzərində gözləyən şəbəkə dəyişiklikləri';
  }

  @override
  String get virtNetPendingTip =>
      'PVE şəbəkə dəyişikliklərini tətbiq olunana qədər interfaces.new-da saxlayır.';

  @override
  String get virtNetPendingShow => 'Dəyişiklikləri göstər';

  @override
  String get virtNetApply => 'Konfiqurasiyanı tətbiq et';

  @override
  String virtNetApplyAsk(String node) {
    return '$node üzərində gözləyən şəbəkə konfiqurasiyası tətbiq edilsin? PVE hostun şəbəkəsini yenidən yükləyir (ifreload -a): səhv hostu əlçatmaz edə bilər.';
  }

  @override
  String virtNetRevertAsk(String node) {
    return '$node üzərində gözləyən şəbəkə konfiqurasiyası atılsın?';
  }

  @override
  String get pveTokenTipStorage =>
      'Yaddaşın idarəsi /storage üzərində Datastore.Allocate (əlavə, söndürmə, çıxarma), Datastore.AllocateSpace (həcmlər) və Datastore.AllocateTemplate (yükləmələr) tələb edir; Linux körpüləri və şəbəkə konfiqurasiyasının tətbiqi node-da Sys.Modify tələb edir.';

  @override
  String get virtCreateUnnamed => 'Adsız';

  @override
  String get virtCreateNotChosen => 'Seçilməyib';

  @override
  String get virtCreateKindVmSub => 'qm · tam KVM virtual maşın';

  @override
  String get virtCreateKindLxcSub =>
      'pct · hostun nüvəsini paylaşır, daha yüngül';

  @override
  String get virtCloudImage => 'Bulud təsviri';

  @override
  String get virtCloudImageTip =>
      'Bu, sistemi quraşdırılmış disk təsviridir. Virtual maşın yaradılarkən təsvir kopyalanır və “Yaddaş” bölməsində seçilmiş ölçüyə qədər genişləndirilir; ilk açılışda cloud-init konfiqurasiya edir. Əsl təsvir dəyişməz qalır.';

  @override
  String get virtNoCloudImagesLibvirt =>
      'İstifadəyə yararlı cloud image yoxdur. Heç bir virtual maşının istifadə etmədiyi qcow2 və ya raw təsvirini yaddaş hovuzuna əlavə et (onu “Yaddaş” bölməsindən yükləmək olar).';

  @override
  String get virtNoCloudImagesPve =>
      'İstifadəyə yararlı cloud image yoxdur. qcow2, raw və ya vmdk təsvirini “Import” məzmun növünü dəstəkləyən yaddaşa yüklə (PVE 8.2 və ya daha yeni versiya tələb olunur).';

  @override
  String get virtCreateWindowsTitle => 'Windows 11 UEFI və TPM 2.0 tələb edir';

  @override
  String get virtCreateWindowsBody => 'Yuxarıda UEFI seçin və TPM-i yandırın.';

  @override
  String get virtCreateWindowsNoTpm =>
      'Bu hostda proqram TPM-i (swtpm) yoxdur: VM-ə vermək üçün quraşdırın.';

  @override
  String virtCreateImageSize(String size) {
    return 'Təsvir $size-dır: disk ən azı bu qədər olmalıdır.';
  }

  @override
  String get virtCreateImageMissing => 'Bulud təsviri seçin.';

  @override
  String get virtCreateIncomplete =>
      'Əvvəlcə narıncı ilə işarələnmiş bütün sahələri doldur.';

  @override
  String virtCreateOn(String host) {
    return '$host üzərində yaradılır';
  }

  @override
  String get virtCiTip =>
      'Parol, SSH açarı və ya hər ikisi ilə daxil ola bilən sudo hüquqlu hesab yaradır.';

  @override
  String get virtCiUserInvalid =>
      'Kiçik hərflər, rəqəmlər, _ və -; hərf və ya _ ilə başlamalı';

  @override
  String get virtCiCredentialsMissing => 'Parol və ya SSH açarı təyin edin.';

  @override
  String get virtCiHostnamePve => 'Host adı VM-in adıdır.';

  @override
  String get virtCiStatic => 'Statik';

  @override
  String get virtCiAddressInvalid =>
      'Prefiksli IPv4 ünvanı, məsələn 10.0.0.5/24';

  @override
  String get virtCiGatewayInvalid => 'IPv4 ünvanı, məsələn 10.0.0.1';

  @override
  String get virtCiDnsFromDhcp => 'Boş: DHCP-dən';

  @override
  String get virtCiDnsInvalid => 'Boşluq və ya vergüllə ayrılmış IP ünvanları';

  @override
  String get virtCiSearch => 'Axtarış domeni';

  @override
  String get virtCiSeedNote =>
      'Ayarlar kiçik ISO faylına yazılır və CD-ROM kimi qoşulur; virtual maşın silindikdə bu fayl da silinir. Yalnız parolun heşi saxlanılır.';

  @override
  String get virtCiNoToolTitle =>
      'Hostda cloud-init məlumatını yaratmaq üçün alət yoxdur';

  @override
  String virtCiNoToolBody(String tools) {
    return 'Hostda $tools alətlərindən birini quraşdır. Əks halda cloud-init konfiqurasiyanı yarada bilməyəcək və təsvir başladıqda daxil olmaq üçün hesab olmayacaq.';
  }

  @override
  String get virtHwCloudInitNote =>
      'cloud-init-in ilk açılışda oxuduğu məlumat. Quraşdırma mediası deyil: bura heç nə taxılmır.';

  @override
  String get virtHwCdromLater =>
      'İşləyərkən sürücü növbəti açılışda əlavə olunur (SATA və IDE işləyərkən qoşulmanı dəstəkləmir).';

  @override
  String virtCreateDiskKept(String size) {
    return 'Disk təsvirin öz ölçüsü olan $size olaraq saxlanıldı, istəniləndən böyük: disk heç vaxt üzərindəki sistemdən kiçik kəsilmir.';
  }

  @override
  String get virtCiEditTip =>
      'Bu virtual maşın üçün cloud-init ayarlarını konfiqurasiya et: sudo hüquqlu hesab, giriş üsulu, host adı və ünvan.';

  @override
  String get virtCiForeignTitle =>
      'Bu seed bu tətbiqin yazdığından artıq şey saxlayır';

  @override
  String get virtCiForeignBody =>
      'Başqa alətlərin yazdığı ayarlar (məsələn, paketlər, əmrlər və digər hesablar) burada göstərilmir. Saxladıqda seed hazırkı səhifədəki ayarlarla əvəz olunacaq.';

  @override
  String get virtCiPasswordKept => 'Təyin edilib. Saxlamaq üçün boş buraxın';

  @override
  String get virtCiRemovePassword => 'Parolu sil';

  @override
  String get virtCiRemovePasswordNote => 'Yalnız SSH açarı ilə giriş';

  @override
  String get virtCiKeysAdded =>
      'Açarlar hesaba əlavə edilir. Buradan açarı silmək onu sistemdən silmir; bunun üçün ayrıca sistemdə silmək lazımdır. İstifadəçi adını dəyişdikdə yeni hesab yaradılır, köhnə hesab isə saxlanılır.';

  @override
  String get virtCiEffectTitle => 'Növbəti açılışda qüvvəyə minir';

  @override
  String get virtCiEffectLibvirt =>
      'Saxlamaq yeni nümunə ID-si ilə yeni seed yazır.';

  @override
  String get virtCiEffectPve =>
      'PVE cloud-init sürücüsünü dərhal yenidən yazır. Nümunə ID-si bu ayarlardan yaradıldığına görə, istənilən dəyişiklik yeni ID yaradır.';

  @override
  String get virtCiNewInstance =>
      'Növbəti açılışda cloud-init sistemi yeni nümunə kimi qəbul edir: host adını yenidən təyin edir, hesab yoxdursa yaradır, parolunu təyin edir, açarları əlavə edir və şəbəkə konfiqurasiyasını yenidən yazır. O, həmçinin yeni SSH host açarları yaradır, ona görə SSH müştəriləri host açarının dəyişdiyi barədə xəbərdarlıq edəcək. O açılışdan əvvəl heç nə dəyişmir.';

  @override
  String get virtCiSaved => 'Saxlanıldı. Növbəti açılışda qüvvəyə minir.';

  @override
  String get virtSnapshotExternal => 'İşləyərkən yalnız disk';

  @override
  String get virtSnapshotExternalTip =>
      'Virtual maşın işləməyə davam edir. Hər disk üçün seçilmiş yaddaş hovuzunda qcow2 örtük yaradılır və virtual maşın həmin snapshot zəncirindən istifadə etməyə davam edir.';

  @override
  String get virtSnapshotFormInternal => 'Daxili (şəkil içində)';

  @override
  String get virtSnapshotOverlayPool => 'Örtük hovuzu';

  @override
  String get virtSnapshotOverlayBeside => 'Hər diskin yanında';

  @override
  String get virtSnapshotExternalNoMemory =>
      'Xarici anlık görüntü yaddaşı saxlamaz: qonaq dayandırılmır.';

  @override
  String get virtSnapshotChain => 'Disk zənciri';

  @override
  String virtSnapshotChainDepth(String count) {
    return '$count qat';
  }

  @override
  String get virtSnapshotChainFile => 'Fayl';

  @override
  String get virtSnapshotChainActive => 'Hazırda istifadə olunur';

  @override
  String get virtSnapshotChainBase => 'Əsas şəkil';

  @override
  String get virtSnapshotNoSupport =>
      'Qonağın yaddaşı anlık görüntünü dəstəkləmir, buna görə yaradıla bilməz.';

  @override
  String get virtSnapshotRevertChain =>
      'Zəncirdəki snapshot-a qayıtmaq işlək örtüyü təsvirə birləşdirir və ondan sonrakı snapshot-ları yararsız edir. Yalnız ən son snapshot-a qayıtmaq olar.';

  @override
  String get virtSnapshotRevertHasChildren =>
      'Sonrakı anlık görüntü bunun üzərində olduqca rədd edilir.';

  @override
  String get virtSnapshotDiff => 'İndiki ilə fərqlər';

  @override
  String get virtSnapshotDiffNone =>
      'Bu anlık görüntüdən bəri konfiqurasiya dəyişməyib.';

  @override
  String get virtSnapshotDiffShow => 'İndiki ilə müqayisə et';

  @override
  String get virtSnapshotDiffGroupCpu => 'Prosessor';

  @override
  String get virtSnapshotDiffGroupMemory => 'Yaddaş';

  @override
  String get virtSnapshotDiffGroupDisks => 'Disklər';

  @override
  String get virtSnapshotDiffGroupNic => 'İnterfeyslər';

  @override
  String get virtSnapshotDiffGroupFirmware => 'Proqram təminatı';

  @override
  String get virtSnapshotDiffGroupBoot => 'Önyükləmə';

  @override
  String get virtSnapshotDiffGroupOther => 'Digər';

  @override
  String virtSnapshotDiffValue(String after, String before) {
    return '$before → $after';
  }

  @override
  String get virtSnapshotDiffRemoved => 'silinib';

  @override
  String get virtSnapshotDiffAdded => 'əlavə edildi';

  @override
  String virtSnapshotDiffAsk(String snapshot) {
    return '$snapshot vəziyyətinə qaytarsanız nə dəyişər:';
  }

  @override
  String virtSnapshotDiffHost(String error) {
    return 'Host nəyin fərqli olduğunu deyə bilmədi: $error';
  }

  @override
  String virtSnapshotExternalExists(String count) {
    return 'Qonaq artıq $count qatdadır; bu anlık görüntü bir daha əlavə edir.';
  }

  @override
  String get virtToTemplate => 'Şablona çevir';

  @override
  String get virtToTemplateNote =>
      'Şablon işə salına bilməz və guest-ə geri çevrilə bilməz. Diskləri əsas şəkillərə çevrilir; bağlı klon onları paylaşır.';

  @override
  String virtToTemplateConfirm(String name) {
    return '$name şablona çevrilsin?';
  }

  @override
  String get virtToTemplateIrreversible =>
      'Bu geri alına bilməz: şablon təkrar guest-ə çevrilə bilməz.';

  @override
  String get virtToTemplateStopped => 'Əvvəlcə söndürün.';

  @override
  String get virtToTemplateSnapshots =>
      'Anlık görüntüsü olan qonaq şablon ola bilməz.';

  @override
  String virtTemplateCreated(String name) {
    return '$name artıq şablondur';
  }

  @override
  String get virtTemplateTip => 'Şablon yalnızca klonlandıqdan sonra işləyir.';

  @override
  String get virtCloneStorageSame => 'Mənbə ilə eyni';

  @override
  String get virtCloneNodeSame => 'Mənbə ilə eyni';

  @override
  String get virtCloneStorageContent => 'Bu anbar VM disklərini saxlamır.';

  @override
  String get virtCloneStorageShared =>
      'Başqa node-a köçürmək üçün paylaşılan anbar lazımdır.';

  @override
  String get virtCloneNodeUnknown => 'Bu hostda belə node yoxdur.';

  @override
  String get virtCloneLinkedTarget =>
      'Bağlı klon şablonun disklərini paylaşır; ona görə anbar və ya node göstərə bilməz.';

  @override
  String get virtBackupJobs => 'Yedəkləmə işləri';

  @override
  String get virtBackupJobsNone =>
      'Zamanlanmış yedəkləmə işi yoxdur. Əlavə edin, guest-lər cədvəl üzrə yedəklənsin.';

  @override
  String get virtBackupJobNew => 'Yeni iş';

  @override
  String get virtBackupJobRun => 'İndi işə sal';

  @override
  String get virtBackupJobRunAsk => 'Bu yedəkləmə işi indi başladılsın?';

  @override
  String virtBackupJobDeleteAsk(String id) {
    return '$id yedəkləmə işi silinsin? Yaradılan yedəklər qalır.';
  }

  @override
  String get virtBackupJobSaved => 'İş saxlanıldı';

  @override
  String get virtBackupJobDeleted => 'İş silindi';

  @override
  String get virtBackupJobStarted => 'Yedəkləmə işi başladı';

  @override
  String get virtBackupSchedule => 'Cədvəl';

  @override
  String get virtBackupScheduleHelp =>
      'systemd təqvim hadisələrinin alt çoxluğu: 02:30, mon..fri 02:30, sat 03:00, daily, hourly, */15.';

  @override
  String get virtBackupScheduleInvalid => 'Host bu cədvəli qəbul etmir.';

  @override
  String virtBackupScheduleNext(String times) {
    return 'Növbəti işə salmalar: $times';
  }

  @override
  String get virtBackupSelection => 'Qonaqlar';

  @override
  String get virtBackupSelectionAll => 'Bütün qonaqlar';

  @override
  String get virtBackupSelectionList => 'Seçilmiş qonaqlar';

  @override
  String get virtBackupSelectionNone => 'Ən azı bir qonaq seçin.';

  @override
  String get virtBackupMail => 'Bildiriş';

  @override
  String get virtBackupNotesTemplate => 'Yedək qeydləri';

  @override
  String virtBackupNotesTemplateTip(String vars) {
    return 'Qeydlər işin yaratdığı hər yedəyə əlavə olunur. Dəyəri ilə əvəz olunanlar: $vars.';
  }

  @override
  String get virtBackupPrune => 'Saxlama';

  @override
  String get virtBackupPruneTip =>
      'PVE saxlama seçimləri, məs. keep-last=7,keep-daily=4. Boş: anbarın və ya node-un öz ayarı.';

  @override
  String get virtBackupJobNode => 'Qovşaq';

  @override
  String get virtBackupJobNodeAny => 'Hər node';

  @override
  String get virtBackupEnabled => 'Aktiv';

  @override
  String get virtBackupOptions => 'Seçimlər';

  @override
  String get virtBackupProtect => 'Qoru';

  @override
  String get virtBackupProtectTip =>
      'Qorunan yedək saxlama ilə silinmir və qoruma götürülənə qədər silinə bilməz.';

  @override
  String get virtBackupEditNotes => 'Qeydlər';

  @override
  String get virtBackupSaveNotes => 'Saxla';

  @override
  String get virtBackupEdited => 'Yedək yeniləndi';

  @override
  String get virtBackupRestoreStorage => 'Anbara bərpa et';

  @override
  String get virtBackupRestoreStorageSame => 'Yedəkdəki kimi';

  @override
  String get virtCloneStorageMissing =>
      'Bu node-da VM disklərini saxlayan anbar yoxdur.';

  @override
  String get virtBackupCompress => 'Sıxılma';

  @override
  String get virtBackupUnprotect => 'Qorumanı götür';

  @override
  String get virtBackupModeStops =>
      'suspend və stop kopyalama zamanı işləyən qonağı dayandırır.';

  @override
  String get virtBackupScheduleValidate => 'Hostda yoxla';

  @override
  String virtBackupSelected(int count) {
    return '$count seçildi';
  }

  @override
  String get virtBackupExcludeTip =>
      'Node-dakı bütün qonaqlar götürülür. Birini söndürsəniz kənarda qalır.';

  @override
  String virtNetEditAsk(int count) {
    return 'Yenidən başladılana qədər işləyən şəbəkə dəyişməz qalacaq. Yenidən başlatma həmin şəbəkədəki $count virtual maşının bağlantısını kəsəcək.';
  }

  @override
  String get virtNetEditAskNoGuest =>
      'Yenidən başladılana qədər işləyən şəbəkə dəyişməz qalacaq.';

  @override
  String get virtNetEditRestart => 'İndi tətbiq etmək üçün yenidən başlat';

  @override
  String get virtNetEditRestartNote =>
      'Üzərindəki VM-lər yenidən başlatma zamanı şəbəkəni itirir.';

  @override
  String get virtNetEditPending =>
      'Tərifdə işləyən şəbəkənin hələ qəbul etmədiyi dəyişiklik var.';

  @override
  String get virtNetRestart => 'Yenidən başlat';

  @override
  String virtNetRestartAsk(String name, int count) {
    return '$name yenidən başladılsın? Üzərindəki VM-lər ($count) şəbəkə geri qayıdana qədər bağlantısız qalır.';
  }

  @override
  String virtNetRestartAskNone(String name) {
    return '$name yenidən başladılsın? Üzərində heç nə yoxdur.';
  }

  @override
  String get virtNetHosts => 'Statik ünvanlar';

  @override
  String get virtNetHostAdd => 'Ünvan əlavə et';

  @override
  String get virtNetHostMac => 'MAC';

  @override
  String get virtNetHostIp => 'Ünvan';

  @override
  String get virtNetHostName => 'Ad (istəyə bağlı)';

  @override
  String get virtNetHostEmpty =>
      'Heç bir MAC ünvanına sabit IP təyin edilməyib; bütün virtual maşınlar IP-ni DHCP aralığından alacaq.';

  @override
  String get virtNetHostOthers => 'Digər hər VM DHCP aralığından ünvan alır.';

  @override
  String get virtNetHostInvalid =>
      'Hostun rədd edəcəyi MAC, ünvan və ya ad, ya da eyni MAC iki dəfə.';

  @override
  String get virtNetManagementIface =>
      'Bu interfeys hostun öz ünvanını daşıyır. Onu redaktə etmək və ya tətbiq etmək hostla əlaqəni kəsər.';

  @override
  String get virtNetManagementTip =>
      'Bu interfeys hostun idarəetmə trafikini daşıyır və ya həmin trafiki daşıyan interfeysin alt interfeysidir; tətbiq onu dəyişmir.';

  @override
  String get virtNetPhysicalTip =>
      'Fiziki interfeys hostun özünündür: tətbiq yalnız körpüləri redaktə edir.';

  @override
  String get virtNetVlanAware => 'VLAN dəstəyi';

  @override
  String get virtCiExpire => 'Parolun müddəti bitir';

  @override
  String get virtCiExpireNote =>
      'Onunla ilk girişdə yeni parol təyin edilməlidir. Yalnız libvirt: PVE \"expire: false\" yazır və bunun üçün seçimi yoxdur.';

  @override
  String get virtCiSearchHint => 'lab.example dev.lab.example';

  @override
  String get virtCiSearchTip =>
      'Bir neçəsi, boşluqla ayrılmış; resolv.conf ilk bir neçəsini saxlayır.';

  @override
  String virtCiNicsTip(int count) {
    return 'Seed-in şəbəkə konfiqurasiyasında $count NIC var; forma birincini redaktə edir.';
  }

  @override
  String get virtUsbByVendor => 'İstehsalçı və məhsula görə';

  @override
  String get virtUsbByAddress => 'Ünvana görə';

  @override
  String get virtUsbAddressTip =>
      'Cihaz bu ünvanı izləyir: ora nə taxılıbsa, VM-ə verilir. libvirt USB hostdev-i şin və cihaz nömrəsi ilə adlandırır.';

  @override
  String virtUsbPortNote(int bus, String port) {
    return 'şin $bus · port $port';
  }

  @override
  String get virtSbUnsupported =>
      'Hostun proqram təminatı deskriptorlarında qeydiyyatlı açarları olan Secure Boot proqram təminatı yoxdur, ona görə də onunla domen başlaya bilməz.';

  @override
  String get virtCreateSecureBoot => 'Secure Boot';

  @override
  String get virtCreateSecureBootNote =>
      'Yalnız imzalanmış nüvələr və yükləyicilər işə salınır.';

  @override
  String virtUsbAddressNote(int bus, int device) {
    return 'şin $bus · cihaz $device';
  }

  @override
  String get virtHwRevertPendingTitle => 'Gözləyən dəyişiklikləri at';

  @override
  String virtHwRevertPendingBody(String name) {
    return '$name işlədiyi vəziyyətə qaytarılır: tərif işləyəndən yenidən yazılır və növbəti başlanğıc indikinin tam eynisini alır. NVRAM faylı və proqram təminatı olduğu kimi qalır.';
  }

  @override
  String virtHwRevertAllAsk(String name) {
    return '$name üçün növbəti başlanğıcı gözləyən bütün dəyişikliklər atılsın?';
  }

  @override
  String get virtBackupPlanNew => 'Yeni plan';

  @override
  String get virtBackupPlanNewTip =>
      'Yalnız bu qonağın ehtiyat nüsxəsini çıxaran cədvəl.';

  @override
  String virtBackupPlanOthers(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Daha $count qonağın da ehtiyat nüsxəsini çıxarır',
      zero: 'Başqa qonaq yoxdur',
    );
    return '$_temp0';
  }

  @override
  String get reduceMotion => 'Hərəkəti azalt';

  @override
  String get copyLink => 'Keçidi kopyala';

  @override
  String funcNeedsAgentHttps(String func) {
    return '$func üçün bu Monitor-a HTTPS ilə qoşulmaq və ya həm Monitor-da, həm də tətbiqdə HTTP-yə icazə vermək lazımdır.';
  }

  @override
  String get monitorAccess => 'Giriş';

  @override
  String get monitorChangePassword => 'Şifrəni dəyiş';

  @override
  String get monitorNewPassword => 'Yeni şifrə';

  @override
  String get monitorCurrentPassword => 'Hazırkı şifrəniz';

  @override
  String get monitorPasswordTooShort => 'Ən azı 8 simvol';

  @override
  String get monitorPasswordMismatch => 'Şifrələr uyğun gəlmir';

  @override
  String get monitorErrReauth => 'Şifrəniz yanlış idi.';

  @override
  String get monitorPasswordNotSaved =>
      'Parol Monitor-da dəyişdirildi, lakin tətbiq onu saxlaya bilmədi. Bu serverin ayarlarında Monitor parolunu yeniləyin.';

  @override
  String get firewall => 'Firewall';

  @override
  String get firewallLinuxOnly =>
      'Firewall idarəetməsi ufw və ya firewalld quraşdırılmış Linux serverlərini dəstəkləyir.';

  @override
  String get firewallNeedsRoot =>
      'Firewall qaydalarını oxumaq üçün root lazımdır. Davam etmək üçün sudo parolunu daxil edin.';

  @override
  String get firewallIncoming => 'Daxil olan';

  @override
  String get firewallOutgoing => 'Çıxan';

  @override
  String get firewallRouted => 'Yönləndirilən';

  @override
  String get firewallDefaultPolicy => 'Standart siyasət';

  @override
  String get firewallLogging => 'Jurnal';

  @override
  String get firewallRules => 'Qaydalar';

  @override
  String get firewallRule => 'Qayda';

  @override
  String get firewallAddRule => 'Qayda əlavə et';

  @override
  String get firewallAnywhere => 'İstənilən yer';

  @override
  String firewallFromFmt(String source) {
    return 'mənbə: $source';
  }

  @override
  String get firewallFrom => 'Mənbə';

  @override
  String get firewallTo => 'Təyinat';

  @override
  String get firewallProtocol => 'Protokol';

  @override
  String get firewallInterface => 'İnterfeys';

  @override
  String get firewallComment => 'Şərh';

  @override
  String get firewallAppProfile => 'Tətbiq profili';

  @override
  String get firewallPrepend => 'Bütün digər qaydalardan əvvəl yerləşdir';

  @override
  String get firewallIpv6Off =>
      'IPv6 söndürülüb (IPV6=no): v6 qaydaları yüklənmir.';

  @override
  String get firewallReload => 'Yenidən yüklə';

  @override
  String get firewallNothingMatched =>
      'Port, tətbiq profili, ünvan və ya interfeys daxil edin.';

  @override
  String get firewallInvalidPort =>
      'Yanlış port. 22, 80,443 və ya 6000:6010 formatından istifadə edin.';

  @override
  String get firewallTooManyPorts => 'Ən çox 15 port; bir aralıq iki sayılır.';

  @override
  String get firewallPortsNeedProtocol =>
      'Port siyahısı və ya aralığı üçün tcp və ya udp lazımdır.';

  @override
  String get firewallInvalidAddress =>
      'Yanlış ünvan. IP ünvanı və ya 192.168.1.0/24 kimi şəbəkə istifadə edin.';

  @override
  String get firewallMixedIpVersions =>
      'Mənbə və Təyinat ya hər ikisi IPv4, ya da hər ikisi IPv6 olmalıdır.';

  @override
  String get firewallInvalidInterface => 'Yanlış interfeys adı.';

  @override
  String get firewallInvalidComment => 'Şərhdə \' və ya sətir sonu ola bilməz.';

  @override
  String get firewallInvalidProtocol => 'Dəstəklənməyən protokol.';

  @override
  String get firewallInterfaceIn => 'Daxil olan interfeys';

  @override
  String get firewallInterfaceOut => 'Çıxan interfeys';

  @override
  String get firewallSourcePort => 'Mənbə portu';

  @override
  String get firewallMoreOptions => 'Əlavə seçimlər';

  @override
  String get firewallNoneInstalled =>
      'Bu serverdə nə ufw, nə də firewalld quraşdırılıb. Onlardan birini sistemin paket meneceri ilə quraşdırın, məsələn `apt install ufw` və ya `dnf install firewalld`.';

  @override
  String get firewallKeepAccess => 'Əvvəlcə bu tətbiqin portlarını açıq saxla';

  @override
  String firewallWillRefuseFmt(String access) {
    return '$access: bu tətbiqin yeni qoşulmaları rədd ediləcək. İstifadə olunan qoşulma kəsilənə qədər qalır.';
  }

  @override
  String firewallMayRefuseFmt(String access) {
    return '$access: bu tətbiqdən yeni bağlantılar rədd edilə bilər. Bu, bağlantının mənbə IP ünvanından və ya daxil olduğu şəbəkə interfeysindən asılıdır; tətbiq bunu əvvəlcədən müəyyən edə bilmir.';
  }

  @override
  String firewallRateLimitedFmt(String access) {
    return '$access: qoşulmalar sürət məhdudiyyətinə düşəcək. 30 saniyə ərzində 6 və ya daha çox qoşulma açan ünvan rədd edilir və bu tətbiq bu qədər tez-tez yenidən qoşula bilər.';
  }

  @override
  String get firewallConflict =>
      'ufw və firewalld hər ikisi aktivdir. Hər ikisi nüvənin qaydalarını yazır və sonuncu yüklənən nəyin keçəcəyini həll edir.';

  @override
  String get firewallDefaultZone => 'Standart zone';

  @override
  String get firewallZone => 'Zona';

  @override
  String get firewallTarget => 'Hədəf';

  @override
  String get firewallMasquerade => 'Maskarad';

  @override
  String get firewallServices => 'Xidmətlər';

  @override
  String get firewallPorts => 'Portlar';

  @override
  String get firewallSources => 'Mənbələr';

  @override
  String get firewallInterfaces => 'İnterfeyslər';

  @override
  String get firewallRichRules => 'Genişləndirilmiş qaydalar';

  @override
  String get firewallForwardPorts => 'Yönləndirilən portlar';

  @override
  String get firewallRuntimeOnly => 'yalnız runtime';

  @override
  String get firewallPermanentOnly => 'yalnız permanent';

  @override
  String get firewallThisConnection => 'bu qoşulma';

  @override
  String get firewallDefaultTag => 'standart';

  @override
  String get firewallDrift =>
      'Qüvvədə olan konfiqurasiya saxlanılandan fərqlənir. Reload və ya yenidən başlatma onu saxlanılan konfiqurasiya ilə əvəz edir.';

  @override
  String firewallDriftLockoutFmt(String access) {
    return 'Reload və ya yenidən başlatmadan sonra $access rədd ediləcək: saxlanılan konfiqurasiya ona icazə vermir.';
  }

  @override
  String get firewallSaveRuntime => 'Permanent kimi saxla';

  @override
  String get firewallReloadLoses =>
      'Permanent kimi saxlanmayan dəyişikliklər itəcək.';

  @override
  String get firewallPanic => 'Panic rejimi aktivdir: bütün paketlər atılır.';

  @override
  String get firewallPanicOff => 'Panic rejimini söndür';

  @override
  String get firewallStoppedNote =>
      'firewalld dayandırılıb. Dəyişikliklər saxlanılır və o başlayanda qüvvəyə minir.';

  @override
  String get firewallInvalidSource =>
      'Yanlış mənbə. Ünvan, 192.168.1.0/24 kimi şəbəkə, ipset:AD və ya MAC ünvanı istifadə edin.';

  @override
  String get firewallInvalidRichRule =>
      'Rich rule \"rule\" ilə başlayır və bir sətirdə olur.';

  @override
  String get firewallInvalidForwardPort =>
      'port=80:proto=tcp:toport=8080 formatından toport, toaddr və ya hər ikisi ilə istifadə edin.';

  @override
  String get virtCreateVmidInvalid => '100 ilə 999999999 arasında VMID.';

  @override
  String get virtCreateNodeOffline => 'Bu node onlayn deyil.';

  @override
  String get virtCreateMediaMissing =>
      'Bu quraşdırma mediası bu hostda yoxdur.';

  @override
  String get virtCreateNetworkMissing =>
      'Yeni qonaq bu şəbəkədən istifadə edə bilməz.';

  @override
  String get virtCreateNotOffered => 'Bu host yeni VM üçün bunu təklif etmir.';

  @override
  String get virtCreateSecureBootNeedsUefi => 'Secure Boot UEFI tələb edir.';

  @override
  String get virtGuestNotStopped => 'Əvvəlcə onu söndürün.';

  @override
  String get virtGuestIsTemplate => 'Artıq şablondur.';

  @override
  String get virtCreateImageBigger =>
      'Şəkil diskdən böyükdür: diski ən azı onun qədər edin.';

  @override
  String get virtBackupIssueStorage =>
      'Bu yaddaş bu node-da ehtiyat nüsxələri saxlamır.';

  @override
  String get virtBackupIssueOption =>
      'PVE-nin qəbul etdiyi rejim və ya sıxışdırma deyil.';

  @override
  String get virtBackupIssueNodeOffline => 'İşin node-u onlayn deyil.';

  @override
  String get programWaiting => 'Əməliyyatını gözləyir';

  @override
  String get programWaitingPermission => 'Təsdiqini gözləyir';

  @override
  String get programWaitingQuestion => 'Cavabını gözləyir';

  @override
  String get programWaitingAuth => 'Daxil olmağını gözləyir';

  @override
  String get programStatus => 'Proqram statusu';

  @override
  String get programIdle => 'Boşda';

  @override
  String get programThisShell => 'Bu shell';

  @override
  String get programProgress => 'İrəliləyiş';

  @override
  String get programCommandRunning => 'Əmr icra olunur';

  @override
  String get programCommandSucceeded => 'Son əmr uğurla tamamlandı';

  @override
  String programCommandFailed(int code) {
    return 'Son əmr $code çıxış kodu ilə tamamlandı';
  }

  @override
  String get programStatusAlerts =>
      'Proqram sizə ehtiyac duyduqda bildiriş göndər';

  @override
  String get programStatusAlertsTip =>
      'Görünməyən terminal üçün: proqram sizi gözlədiyini, tamamlandığını və ya uğursuz olduğunu bildirdikdə (OSC 7501, OSC 9;4), yaxud ən azı 30 saniyə işləyən əmr başa çatdıqda (OSC 133).';

  @override
  String get termLineHeight => 'Sətir hündürlüyü';

  @override
  String get termLineHeightTip =>
      'Terminal sətirinin tutduğu yer şrift ölçüsünün 1,0–2,0 misli arasındadır. Şrift ölçüsü kimi, ekrana neçə sətir yerləşəcəyinə təsir edir.';

  @override
  String get termFontTip =>
      'Şrift faylı seçilmədikdə terminal əvvəlcə sistemin sabit enli şriftindən, onda olmayan qliflər üçün isə CJK və emoji qliflərini dəstəkləyən şriftlərdən istifadə edir.';

  @override
  String get termPalette => 'Palitra';

  @override
  String get termPaletteLight => 'Açıq palitra';

  @override
  String get termPaletteDark => 'Tünd palitra';

  @override
  String get termPaletteTip =>
      'Windows Terminal, iTerm2 və ya ServerBox JSON palitralarını idxal edin. Mövzu paketləri (.fsbt) terminal rənglərini dəyişmir.';

  @override
  String get termPaletteApplyBoth => 'Açıq və tünd üçün tətbiq et';

  @override
  String termPaletteShowAll(int count) {
    return 'Hamısını göstər ($count)';
  }

  @override
  String get termPaletteCollapse => 'Daha az göstər';

  @override
  String get termPaletteDragHere => 'Buraya sürükləyin';

  @override
  String get termPaletteFileTooLarge => 'Palitra faylı çox böyükdür.';

  @override
  String termPaletteLimitReached(int max) {
    return 'İdxal edilən palitraların maksimum sayına ($max) çatıldı. Əvvəlcə mövcud fərdi palitranı silin.';
  }

  @override
  String get termPaletteEmptyFile => 'Palitra faylı boşdur.';

  @override
  String get termPaletteBinaryUnsupported =>
      'Bu fayl UTF-8 mətn deyil. Binar .itermcolors faylları dəstəklənmir; XML .itermcolors və ya JSON kimi ixrac edin.';

  @override
  String get termPaletteUnsupportedFormat =>
      'Etibarlı ServerBox terminal palitrası, Windows Terminal sxemi və ya iTerm2 rəng faylı deyil.';

  @override
  String termPaletteUnsupportedVersion(String version) {
    return 'Dəstəklənməyən palitra versiyası ($version).';
  }

  @override
  String get termPaletteMissingLightDark =>
      'ServerBox palitrasında tünd və açıq rəng xəritələri olmalıdır.';

  @override
  String get termPaletteNoWtSchemes =>
      'Bu faylda etibarlı Windows Terminal sxemi tapılmadı.';

  @override
  String termPaletteInvalidColor(String key) {
    return 'Çatışmayan və ya yanlış rəng \"$key\".';
  }

  @override
  String termPaletteUnsupportedColorSpace(String space) {
    return 'Dəstəklənməyən iTerm2 rəng məkanı \"$space\". Yalnız sRGB və Calibrated dəstəklənir.';
  }

  @override
  String get termFollowAppBg => 'Tətbiq mövzusunun fonunu izlə';

  @override
  String get termFollowAppBgTip =>
      'Hər ikisi eyni açıq və ya tünd rejimdə olduqda palitranın deyil, tətbiq mövzusunun fon rəngindən istifadə edin.';

  @override
  String get netSpeed => 'Şəbəkə sürəti';

  @override
  String get inRange => 'aralıqda';

  @override
  String threadsFmt(int count) {
    return '$count axın';
  }

  @override
  String get workspace => 'İş sahəsi';

  @override
  String get workspaceTroubleshoot => 'Problemlərin həlli';

  @override
  String workspaceNotConnected(String server) {
    return '$server qoşulmayıb';
  }

  @override
  String get workspaceConnectHint =>
      'Bu server işə salınanda qoşulmamaq üçün ayarlanıb.';

  @override
  String workspaceAllTabs(int count) {
    return 'Bütün vərəqlər ($count)';
  }

  @override
  String get workspaceAsleep => 'Qoşulmayıb';

  @override
  String workspaceClosed(String what) {
    return '$what bağlandı';
  }

  @override
  String get workspaceClosePane => 'Paneli bağla';

  @override
  String get workspaceClosePaneHint =>
      'İçindəki bütün vərəqləri bağlayır; geri qaytarmaq olar';

  @override
  String get workspaceDropLeft => 'Sol';

  @override
  String get workspaceDropRight => 'Sağ';

  @override
  String get workspaceDropTop => 'Yuxarı';

  @override
  String get workspaceDropBottom => 'Aşağı';

  @override
  String get workspaceDropMerge => 'Bu panelə əlavə et';

  @override
  String get workspaceEmpty => 'Boş iş sahəsi';

  @override
  String get workspaceEmptyTemplate =>
      'Boş iş sahəsində saxlanılacaq düzülüş yoxdur';

  @override
  String workspaceFromTemplate(String template, String server) {
    return '$server üzərində “$template” şablonundan yeni iş sahəsi';
  }

  @override
  String get workspaceHidden => 'Gizli';

  @override
  String get workspaceMaximize => 'Böyüt';

  @override
  String workspaceMaximized(int pane, int hidden) {
    return 'Panel $pane böyüdüldü, $hidden gizlədildi';
  }

  @override
  String workspaceMaximizeHint(String keys) {
    return '$keys və ya vərəq zolağına iki dəfə klikləyin';
  }

  @override
  String get workspaceNewEmpty => 'Yeni boş iş sahəsi';

  @override
  String get workspaceNewPane => 'Yeni panel';

  @override
  String get workspaceNewTab => 'Yeni vərəq';

  @override
  String get workspaceNewTabFocused => 'Yeni vərəq · fokuslu paneldə';

  @override
  String get workspaceNoMatch => 'Uyğun nəticə yoxdur';

  @override
  String get workspaceNothingToReopen => 'Yenidən açılacaq heç nə yoxdur';

  @override
  String workspacePane(int index) {
    return 'Panel $index';
  }

  @override
  String get workspacePaneActions => 'Panel əməliyyatları';

  @override
  String workspacePaneCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count panel',
    );
    return '$_temp0';
  }

  @override
  String get workspacePanes => 'Panellər';

  @override
  String workspacePanesHead(String workspace) {
    return '$workspace · iki panel göstərilir; toxunulan fokus alır';
  }

  @override
  String workspacePaneTabs(int index) {
    return 'Panel $index vərəqləri';
  }

  @override
  String workspacePickView(String server) {
    return '$server üzərində yeni vərəq · görünüş seçin';
  }

  @override
  String get workspaceQuickOpen => 'Cəld aç';

  @override
  String get workspaceQuickOpenHead => 'Cəld aç · Enter birincini açır';

  @override
  String get workspaceQuickOpenHint =>
      'Serverlər, görünüşlər, vərəqlər və ya iş sahələri, məs. db docker';

  @override
  String get workspaceRestore => 'Bərpa et';

  @override
  String get workspaceSaveTemplate => 'Düzülüşü şablon kimi saxla';

  @override
  String get workspaceSeamTip =>
      'Ölçünü dəyişmək üçün sürükləyin, bərabərləşdirmək üçün iki dəfə klikləyin';

  @override
  String get workspaceSplitDown => 'Aşağı böl';

  @override
  String get workspaceSplitRight => 'Sağa böl';

  @override
  String get workspaceSwitchTo => 'Keç';

  @override
  String get workspaceSwitchWorkspace => 'İş sahəsini dəyiş';

  @override
  String workspaceSyncBar(int count) {
    return 'Sinxron daxiletmə: yazılanlar bu iş sahəsinin $count terminalına göndərilir';
  }

  @override
  String get workspaceSyncOff => 'Sinxron daxiletməni dayandır';

  @override
  String get workspaceSyncOn => 'Daxiletməni bütün terminallara sinxronlaşdır';

  @override
  String get workspaceSyncOnToast =>
      'Sinxron daxiletmə açıqdır: istənilən terminalda yazılanlar bu iş sahəsinin bütün terminallarına göndərilir';

  @override
  String get workspaceSyncOffToast => 'Sinxron daxiletmə bağlıdır';

  @override
  String workspaceTemplateOf(String workspace) {
    return '$workspace düzülüşü';
  }

  @override
  String workspaceTemplateSaved(String name) {
    return '“$name” şablonu saxlanıldı';
  }

  @override
  String get workspaceTemplatesHead =>
      'Düzülüş şablonları · fokuslu panelin serverində yeni iş sahəsi';

  @override
  String get workspaceMoveTo => 'İş sahəsinə köçür';

  @override
  String workspaceMoved(String server, String workspace) {
    return '$server terminalı “$workspace” sahəsinə köçürüldü, hələ də qoşuludur';
  }

  @override
  String get workspaceNew => 'Yeni iş sahəsi';

  @override
  String get workspaceIntoFocused => 'Fokuslu panelə';

  @override
  String get keybindings => 'Klaviatura qısayolları';

  @override
  String get kbSearchHint => 'Əmr, düymə və ya əhatə dairəsi axtar';

  @override
  String get kbOnlyModified => 'Yalnız dəyişdirilənlər';

  @override
  String get kbResetAll => 'Hamısını standarta qaytar';

  @override
  String get kbResetAllAsk =>
      'Bu platformadakı bütün qısayollar standarta qaytarılsın?';

  @override
  String get kbResetDone => 'Standart qısayollar bərpa olundu';

  @override
  String get kbResetOne => 'Standarta qaytar';

  @override
  String get kbUnassigned => 'Təyin olunmayıb';

  @override
  String get kbFixed => 'Sabit';

  @override
  String get kbModified => 'Dəyişdirilib';

  @override
  String get kbDefault => 'Standart';

  @override
  String get kbFixedHint => 'Bu düymələr dəyişdirilə bilməz';

  @override
  String get kbNote =>
      'İş sahəsi kombinasiyaları yalnız iş sahəsində işləyir. Parametrləri açmaq kimi qlobal kombinasiyalar bütün səhifələrdə işləyir. İş sahəsindən kənar terminalda iş sahəsi, Parametrlər və server nişanı əməliyyatları üçün kombinasiyalar shell-ə ötürülür, çünki həmin əməliyyatlar orada əlçatan deyil. Kopyalama, yapışdırma və hamısını seçmə terminal əməliyyatlarıdır, konfiqurasiya olunan kombinasiyalar deyil.';

  @override
  String kbCurrent(String keys, String scope) {
    return 'Cari: $keys · Əhatə dairəsi: $scope';
  }

  @override
  String get kbPress => 'Düymə kombinasiyasını basın';

  @override
  String get kbRecordHint =>
      'Təsdiq üçün Enter, ləğv üçün Esc. Fokus itərsə, yuxarıdakı xanaya toxunub yenidən basın.';

  @override
  String kbConflict(String name, String scope) {
    return '“$name” ($scope) ilə ziddiyyət təşkil edir';
  }

  @override
  String get kbConflictNote =>
      'Təsdiq etdikdə bu kombinasiya ziddiyyətli əmrdən silinir.';

  @override
  String get kbRemove => 'Qısayolu sil';

  @override
  String kbChanged(String name, String keys) {
    return '“$name” indi $keys';
  }

  @override
  String get kbScopeGlobal => 'Qlobal';

  @override
  String get kbScopeSettings => 'Parametrlər səhifəsi';

  @override
  String get kbScopeServerTab => 'Server vərəqi';

  @override
  String get kbWsSplitRight => 'İş sahəsi: sağa böl';

  @override
  String get kbWsSplitDown => 'İş sahəsi: aşağı böl';

  @override
  String get kbWsFocusLeft => 'İş sahəsi: soldakı panelə fokuslan';

  @override
  String get kbWsFocusRight => 'İş sahəsi: sağdakı panelə fokuslan';

  @override
  String get kbWsFocusUp => 'İş sahəsi: yuxarıdakı panelə fokuslan';

  @override
  String get kbWsFocusDown => 'İş sahəsi: aşağıdakı panelə fokuslan';

  @override
  String get kbWsNewTab => 'İş sahəsi: yeni vərəq';

  @override
  String get kbWsCloseTab => 'İş sahəsi: vərəqi bağla';

  @override
  String get kbWsNextTab => 'İş sahəsi: növbəti vərəq';

  @override
  String get kbWsPrevTab => 'İş sahəsi: əvvəlki vərəq';

  @override
  String get kbWsTabs => 'İş sahəsi: fokuslu panelin vərəqləri';

  @override
  String get kbWsReopenTab => 'İş sahəsi: bağlanmış vərəqi yenidən aç';

  @override
  String get kbWsMaximize => 'İş sahəsi: paneli böyüt və ya bərpa et';

  @override
  String get kbWsSync =>
      'İş sahəsi: daxiletməni bütün terminallara sinxronlaşdır';

  @override
  String get kbWsQuickOpen => 'İş sahəsi: cəld aç';

  @override
  String get kbWsSwitcher => 'İş sahəsi: iş sahəsini dəyiş';

  @override
  String get kbHomeTab => 'Ana səhifə: 1–9 vərəqinə keç';

  @override
  String get kbAppSettings => 'Parametrləri aç';

  @override
  String get kbSettingsSearch => 'Parametrlər: axtar';

  @override
  String get kbServerPrev => 'Serverlər: əvvəlki server';

  @override
  String get kbServerNext => 'Serverlər: növbəti server';

  @override
  String get kbServerList => 'Serverlər: server siyahısı';

  @override
  String get kbServerClose => 'Serverlər: təfərrüatları bağla';

  @override
  String get storageTitle => 'Yaddaş';

  @override
  String get storageLinuxOnly =>
      'Yaddaş idarəetməsi hazırda Linux serverlərini dəstəkləyir.';

  @override
  String get storageDisks => 'Disklər';

  @override
  String get storageRaid => 'RAID';

  @override
  String get storagePools => 'ZFS pulları';

  @override
  String get storageNoFilesystem => 'Fayl sistemi yoxdur';

  @override
  String storageUsage(Object total, Object used) {
    return '$used / $total';
  }

  @override
  String storageFree(Object size) {
    return '$size boş';
  }

  @override
  String get storageBusyMounted => 'İstifadədədir';

  @override
  String get storageBusySwap => 'Swap';

  @override
  String get storageBusyRaid => 'Massivdədir';

  @override
  String get storageBusyPool => 'Puldadır';

  @override
  String get storageBusyVolume => 'Həcm saxlayır';

  @override
  String get storageBusyReadOnly => 'Yalnız oxuma';

  @override
  String get storageBusySystem => 'Sistem bölməsi';

  @override
  String get storageSystemMount =>
      'Sistem bu qoşulmadan istifadə edir; o, qoşulu qalır.';

  @override
  String get storageNotMounted => 'Artıq orada heç nə qoşulu deyil.';

  @override
  String get storageMount => 'Qoş';

  @override
  String get storageUnmount => 'Ayır';

  @override
  String get storageFormat => 'Formatla';

  @override
  String get storageInitialize => 'Başlat';

  @override
  String get storageSmartTest => 'SMART testi';

  @override
  String get storageFilesystem => 'Fayl sistemi';

  @override
  String get storageLabel => 'Etiket';

  @override
  String get storageMountpoint => 'Qoşulma nöqtəsi';

  @override
  String get storageMountPersist => 'Hər başlanğıcda yenidən qoş (/etc/fstab)';

  @override
  String get storageMountOwn =>
      'ServerBox-un buraya yazmasına icazə ver (ehtiyat nüsxələr üçün)';

  @override
  String get storageName => 'Ad';

  @override
  String get storageLevel => 'Səviyyə';

  @override
  String get storageLayout => 'Düzülüş';

  @override
  String storagePickDevices(Object count) {
    return 'Ən azı $count cihaz seçin. Onlardakı məlumatlar itiriləcək.';
  }

  @override
  String get storageCreateRaid => 'Massiv yarat';

  @override
  String storageCreateRaidBody(Object devices, Object level, Object name) {
    return '$devices cihazlarından /dev/$name (RAID $level) qurur. Onlardakı hər şey itiriləcək.';
  }

  @override
  String get storageCreatePool => 'Pul yarat';

  @override
  String storageCreatePoolBody(Object devices, Object layout, Object name) {
    return '$devices cihazlarından $name ($layout) pulunu qurur. Onlardakı hər şey itiriləcək.';
  }

  @override
  String storageFormatBody(Object device) {
    return '$device üzərində yeni fayl sistemi yaradır. Ondakı hər şey itiriləcək.';
  }

  @override
  String storageInitializeBody(Object device) {
    return '$device cihazını təmizləyir və bütün disk üçün bir bölmə yaradır. Ondakı hər şey itiriləcək.';
  }

  @override
  String storageMountBody(Object device, Object mountpoint) {
    return '$device cihazını $mountpoint nöqtəsinə qoşur.';
  }

  @override
  String storageUnmountBody(Object mountpoint) {
    return '$mountpoint nöqtəsini ayırır və başlanğıcda qoşulmasını dayandırır.';
  }

  @override
  String storageSmartTestBody(Object device) {
    return '$device üzərində qısa öz-test başladır. Bir neçə dəqiqə çəkir; gedişatı və nəticəsi burada görünür.';
  }

  @override
  String get storageAddMember => 'Disk əlavə et';

  @override
  String storageAddMemberBody(Object array, Object device) {
    return '$device cihazını /dev/$array massivinə əlavə edir: sıradan çıxmış üzvü əvəz edir və ya ehtiyat kimi gözləyir. Ondakı məlumatlar itiriləcək.';
  }

  @override
  String get storageRemoveMember => 'Çıxar';

  @override
  String storageRemoveMemberBody(Object array, Object device) {
    return '$device cihazını sıradan çıxmış kimi işarələyir və /dev/$array massivindən çıxarır. Massiv onsuz işləməyə davam edir; işləyən üzv idisə, zəifləmiş vəziyyətdə olur.';
  }

  @override
  String get storageDeleteRaid => 'Massivi sil';

  @override
  String storageDeleteRaidBody(Object array) {
    return '/dev/$array massivini dayandırır və üzvlərinin RAID imzalarını silir. Məlumatları itiriləcək.';
  }

  @override
  String get storageDestroyPool => 'Pulu məhv et';

  @override
  String storageDestroyPoolBody(Object name) {
    return '$name pulunu və içindəki hər şeyi məhv edir.';
  }

  @override
  String get storageScrub => 'Yoxla və bərpa et';

  @override
  String storageScrubBody(Object name) {
    return '$name pulunun hamısını oxuyur və mümkün olanları bərpa edir. Arxa planda işləyir.';
  }

  @override
  String get storageState => 'Vəziyyət';

  @override
  String get storageHealthy => 'Sağlam';

  @override
  String get storageDegraded => 'Zəifləyib';

  @override
  String storageSync(Object action) {
    return 'Sinxronizasiya ($action)';
  }

  @override
  String get storageFaulty => 'Sıradan çıxıb';

  @override
  String get storageSpare => 'Ehtiyat';

  @override
  String get storageActive => 'İşləyir';

  @override
  String get storageScan => 'Son yoxlama';

  @override
  String storageErrors(Object count) {
    return '$count xəta';
  }

  @override
  String get storageNoDisks => 'Disk yoxdur';

  @override
  String get storageNoArrays => 'Massiv yoxdur';

  @override
  String get storageNoPools => 'Pul yoxdur';

  @override
  String get storageNoMdadm =>
      'mdadm quraşdırılmayıb: burada massiv yaratmaq və ya dəyişmək mümkün deyil.';

  @override
  String get storageNoZfs => 'ZFS quraşdırılmayıb (zfsutils).';

  @override
  String storageTypeToConfirm(Object word) {
    return 'Təsdiqləmək üçün $word yazın';
  }

  @override
  String get storageConfirmationMismatch => 'Təsdiq mətni uyğun gəlmədi.';

  @override
  String storageInUse(Object device) {
    return '$device istifadədədir.';
  }

  @override
  String get storageHealthRead => 'Disk sağlamlığını oxu';

  @override
  String get storageHealthWearing => 'Aşınır';

  @override
  String get storageHealthFailing => 'Sıradan çıxır';

  @override
  String get storageHealthAsleep => 'Yuxudadır';

  @override
  String get storageHealthUnsupported => 'SMART yoxdur';

  @override
  String storageTemperature(Object value) {
    return '$value °C';
  }

  @override
  String storagePowerOn(Object hours) {
    return '$hours saat işləyib';
  }

  @override
  String storageBadSectors(Object count) {
    return '$count pis sektor';
  }

  @override
  String storageTesting(Object percent) {
    return 'Öz-test: $percent% qalıb';
  }

  @override
  String get storageGrowPartition => 'Bölməni böyüt';

  @override
  String storageGrowPartitionBody(Object device) {
    return '$device bölməsini ondan sonrakı boş yerə doğru böyüdür. Sonra fayl sistemini genişləndirin.';
  }

  @override
  String get storageEncrypt => 'Şifrələ (LUKS)';

  @override
  String get storagePassphrase => 'Parol ifadəsi';

  @override
  String get storagePassphraseAgain => 'Yenidən daxil edin';

  @override
  String get storagePassphraseHint =>
      'Ən azı 8 simvol. Onsuz məlumatları oxumaq mümkün deyil: etibarlı yerdə saxlayın.';

  @override
  String get storageInvalidPassphrase =>
      'Parol ifadəsi bir sətirdə 8 ilə 512 simvol arasında olmalıdır.';

  @override
  String get storagePassphrasesDiffer => 'İki parol ifadəsi fərqlidir.';

  @override
  String get storageEncrypted => 'Şifrələnib';

  @override
  String get storageLocked => 'Kilidlənib';

  @override
  String get storageUnlock => 'Kilidi aç';

  @override
  String storageUnlockBody(Object device) {
    return '$device cihazını parol ifadəsi ilə açır.';
  }

  @override
  String get storageLock => 'Kilidlə';

  @override
  String storageLockBody(Object device) {
    return '$device cihazını bağlayır. Onun fayl sistemi ayrılmış olmalıdır.';
  }

  @override
  String get storageReplace => 'Əvəz et';

  @override
  String storageReplaceBody(Object name, Object old, Object replacement) {
    return '$name pulundakı $old cihazını $replacement ilə əvəz edir. Pul məlumatlarını ona köçürür; $replacement cihazındakı məlumatlar itiriləcək.';
  }

  @override
  String get storageAttach => 'Güzgülə';

  @override
  String storageAttachBody(Object existing, Object replacement) {
    return '$existing cihazını $replacement üzərinə güzgüləyir. $replacement cihazındakı məlumatlar itiriləcək.';
  }

  @override
  String get storageAddSpare => 'Ehtiyat əlavə et';

  @override
  String storageAddSpareBody(Object devices, Object name) {
    return '$devices cihazlarını $name puluna ehtiyat kimi əlavə edir. Onlardakı məlumatlar itiriləcək.';
  }

  @override
  String get storageRemoveDevice => 'Çıxar';

  @override
  String storageRemoveDeviceBody(Object device, Object name) {
    return '$device cihazını $name pulundan çıxarır.';
  }

  @override
  String get storageOnline => 'Onlayn et';

  @override
  String storageOnlineBody(Object device, Object name) {
    return '$device cihazını bütün disk ölçüsünə böyüdərək $name puluna qaytarır.';
  }

  @override
  String get storageDetails => 'Təfərrüatlar';

  @override
  String get storageAttributes => 'Atributlar';

  @override
  String get storageAttrValue => 'Dəyər';

  @override
  String get storageAttrWorst => 'Ən pis';

  @override
  String get storageAttrThresh => 'Hədd';

  @override
  String get storageSelfTests => 'Öz-testlər';

  @override
  String get storageTestShort => 'Qısa';

  @override
  String get storageTestLong => 'Uzun';

  @override
  String get storageTestPassed => 'Keçdi';

  @override
  String get storageTestFailed => 'Uğursuz';

  @override
  String get storageTestAborted => 'Dayandırıldı';

  @override
  String storageAtHours(Object hours) {
    return '$hours saatda';
  }

  @override
  String get storageNothingToShow => 'Göstəriləcək heç nə yoxdur';

  @override
  String get storageLongTest => 'Uzun test';

  @override
  String storageSmartLongTestBody(Object device) {
    return '$device üzərində uzun öz-test başladır. Bütün diski oxuyur: böyük diskdə saatlarla çəkə bilər.';
  }

  @override
  String get storageMountedInside => 'Əvvəlcə fayl sistemini ayırın.';

  @override
  String get storageNotRemovable =>
      'Buradan yalnız ehtiyat və ya keş cihazı çıxarıla bilər.';

  @override
  String get storageNotGrowable => 'Bu cihaz burada böyüdülə bilməz.';

  @override
  String get storageOverlapping => 'Üst-üstə düşməyən cihazlar seçin.';

  @override
  String get storageInvalidDevice =>
      'Cihaz yanlışdır və ya artıq əlçatan deyil.';

  @override
  String get storageInvalidMountpoint => 'Qoşulma nöqtəsi yanlışdır.';

  @override
  String get storageInvalidName => 'Ad yanlışdır.';

  @override
  String get storageInvalidFilesystem => 'Fayl sistemi dəstəklənmir.';

  @override
  String get storageInvalidLabel => 'Etiket yanlışdır.';

  @override
  String get storageInvalidLevel =>
      'RAID səviyyəsi və ya hovuz düzülüşü yanlışdır.';

  @override
  String get storageTooFewDevices => 'Kifayət qədər düzgün cihaz seçilməyib.';

  @override
  String get storageKeyRequired => 'Parol ifadəsi tələb olunur.';

  @override
  String get storageExpand => 'Genişləndir';

  @override
  String storageExpandBody(Object device) {
    return '$device üzərindəki fayl sistemini cihazı tam dolduracaq qədər böyüdür. Qoşulu qalır.';
  }

  @override
  String get storageGrowRaid => 'Böyüt';

  @override
  String storageGrowRaidBody(Object array, Object device) {
    return '$device cihazını /dev/$array massivinə əlavə işləyən üzv kimi qoşur. RAID 1 güzgü qazanır; RAID 5 və 6 yenidən qurulma bitdikdən sonra yer qazanır və bu saatlarla çəkə bilər. Sonra fayl sistemini genişləndirin. $device cihazındakı məlumatlar itiriləcək.';
  }

  @override
  String get storageAddToPool => 'Disklər əlavə et';

  @override
  String storageAddToPoolBody(Object devices, Object layout, Object name) {
    return 'Daha çox yer üçün $devices cihazlarının $layout düzülüşünü $name puluna əlavə edir. Onları sonradan çıxarmaq mümkün deyil və içindəki məlumatlar itiriləcək.';
  }

  @override
  String get sharingTitle => 'Paylaşım';

  @override
  String get sharingSmb => 'SMB';

  @override
  String get sharingNfs => 'NFS';

  @override
  String get sharingService => 'Xidmət';

  @override
  String get sharingRunning => 'İşləyir';

  @override
  String get sharingStopped => 'Dayandırılıb';

  @override
  String get sharingNfsServer => 'NFS serveri';

  @override
  String get sharingNoSamba =>
      'Samba quraşdırılmayıb. Windows, macOS və Linux SMB paylaşımlarını açır.';

  @override
  String get sharingNoNfs =>
      'NFS serveri quraşdırılmayıb. Linux və macOS NFS eksportlarını qoşur.';

  @override
  String get sharingInstallSamba => 'Samba quraşdır';

  @override
  String get sharingInstallSambaBody =>
      'Maşının paket idarəedicisi ilə Samba quraşdırır.';

  @override
  String get sharingInstallNfs => 'NFS serveri quraşdır';

  @override
  String get sharingInstallNfsBody =>
      'Maşının paket idarəedicisi ilə NFS serverini quraşdırır.';

  @override
  String get sharingAddShare => 'Paylaşım əlavə et';

  @override
  String get sharingAddExport => 'Eksport əlavə et';

  @override
  String get sharingEdit => 'Redaktə et';

  @override
  String get sharingRemove => 'Sil';

  @override
  String get sharingSave => 'Yadda saxla';

  @override
  String sharingSaveSmbBody(Object name, Object path) {
    return '$path yolunu SMB vasitəsilə $name adı ilə paylaşır, sonra Samba-nı yenidən yükləyir.';
  }

  @override
  String sharingSaveNfsBody(Object path) {
    return '$path yolunu NFS vasitəsilə eksport edir, sonra eksportları yenidən yükləyir.';
  }

  @override
  String sharingRemoveSmbBody(Object name) {
    return '$name paylaşımını dayandırır. Qovluq və faylları qalır.';
  }

  @override
  String sharingRemoveNfsBody(Object path) {
    return '$path eksportunu dayandırır. Qovluq və faylları qalır.';
  }

  @override
  String get sharingElsewhere => 'ServerBox-dan kənarda qurulub';

  @override
  String get sharingNoShares => 'SMB paylaşımı yoxdur';

  @override
  String get sharingNoExports => 'NFS eksportu yoxdur';

  @override
  String get sharingReadOnly => 'Yalnız oxuma';

  @override
  String get sharingReadWrite => 'Oxuma və yazma';

  @override
  String get sharingGuest => 'Qonaqlar';

  @override
  String get sharingGuestLabel =>
      'Şəbəkədəki hər kəsin hesabsız daxil olmasına icazə ver';

  @override
  String get sharingUsersHint =>
      'İcazə verilən hesablar (heç biri seçilmədikdə: SMB parolu olan bütün hesablar):';

  @override
  String get sharingFolder => 'Qovluq';

  @override
  String get sharingFolderHint =>
      'Serverdəki qovluq, məsələn Yaddaş bölməsində qoşulmuş disk.';

  @override
  String get sharingComment => 'Təsvir';

  @override
  String get sharingPasswords => 'SMB parolları';

  @override
  String get sharingPasswordsBody =>
      'Samba öz parollarını saxlayır: qoşulan hər hesab üçün bir parol təyin edin.';

  @override
  String get sharingSetPassword => 'Parol təyin et';

  @override
  String get sharingNewPassword => 'Yeni SMB parolu';

  @override
  String get sharingNewPasswordAgain => 'Yenidən daxil edin';

  @override
  String get sharingPasswordsDiffer => 'İki parol fərqlidir.';

  @override
  String get sharingClientsHint =>
      'Kim qoşa bilər: hər kəs üçün *, host, ünvan və ya 192.168.1.0/24 kimi şəbəkə.';

  @override
  String get sharingClient => 'Klient';

  @override
  String get sharingAddClient => 'Klient əlavə et';

  @override
  String get sharingSquashRoot => 'root nobody olur';

  @override
  String get sharingSquashAll => 'Hər kəs nobody olur';

  @override
  String get sharingSquashNone => 'root root qalır';

  @override
  String sharingNotAFolder(Object path) {
    return '$path serverdə qovluq deyil.';
  }

  @override
  String sharingRefused(Object detail) {
    return 'Konfiqurasiya rədd edildi və əvvəlki bərpa olundu: $detail';
  }

  @override
  String get sharingDuplicate => 'Bu ad və ya qovluqla başqa paylaşım var.';

  @override
  String get sharingInvalidName =>
      'Ad hərflər, rəqəmlər, _ . - simvollarından ibarət olmalıdır (ən çox 32).';

  @override
  String get sharingInvalidPath =>
      'Qovluq dırnaq, tərs əyri xətt və ya .. olmadan mütləq yol olmalıdır.';

  @override
  String get sharingInvalidClient =>
      'Klient *, host, ünvan və ya şəbəkə olmalıdır.';

  @override
  String get sharingInvalidPassword => 'Bu parol istifadə edilə bilməz.';

  @override
  String get sharingTimeMachineOption => 'Time Machine ehtiyat nüsxələri (Mac)';

  @override
  String get sharingRecycleOption =>
      'Silinmiş faylları .recycle qovluğunda saxla';

  @override
  String get sharingTimeMachine => 'Time Machine';

  @override
  String get sharingRecycle => 'Zibil qutusu';

  @override
  String get sharingConnectedNow => 'Hazırda qoşulub';

  @override
  String get sharingNobodyConnected => 'Heç kim qoşulmayıb';

  @override
  String get sharingShowConnections => 'Qoşulmaları göstər';

  @override
  String get sharingShowConnectionsBody =>
      'Kimin qoşulduğunu root kimi oxuyur.';

  @override
  String get sharingConnectionsLinuxOnly =>
      'Paylaşım idarəetməsi hazırda Linux serverlərini dəstəkləyir.';

  @override
  String get agentThisDevice => 'Bu cihaz';

  @override
  String get agentSource => 'Mənbə';

  @override
  String agentDeleteRemoteTip(String server) {
    return 'Tapşırıq $server serverindən silinəcək.';
  }

  @override
  String get agentPlan => 'Plan';

  @override
  String get agentRemoteGone => 'Bu tapşırıq artıq serverdə yoxdur.';

  @override
  String agentRemoteReplyHint(String server) {
    return '$server serverindəki tapşırığa cavab verin';
  }

  @override
  String agentRemoteStatus(String server, String status) {
    String _temp0 = intl.Intl.selectLogic(status, {
      'queued': 'Növbədə',
      'running': 'İcra olunur',
      'waiting': 'Sizdən cavab gözləyir',
      'done': 'Tamamlandı',
      'failed': 'Uğursuz oldu',
      'cancelled': 'Dayandırıldı',
      'other': '',
    });
    return '$server · $_temp0';
  }

  @override
  String agentRemoteAlways(String rule) {
    return '$rule qaydasına həmişə icazə ver';
  }

  @override
  String agentRemoteTypeToRun(String name) {
    return 'İcra etmək üçün $name yazın';
  }

  @override
  String get agentRemoteRunAnyway => 'Yenə də icra et';

  @override
  String agentRemoteSudoFor(String user) {
    return '$user istifadəçisinin parolu';
  }

  @override
  String get agentRemoteSudoWrong => 'Yanlış parol';

  @override
  String get agentRemoteSudoRemember => '15 dəqiqə yadda saxla';

  @override
  String agentNewOn(String place) {
    return 'Yeni söhbət: $place';
  }

  @override
  String agentRemoteNewHint(String server) {
    return 'Agentə $server serverində sual verin və ya ona tapşırıq verin.';
  }

  @override
  String get agentModeBypassWarn =>
      'Hamısına icazə ver: silmə, yenidən başlatma və konfiqurasiya dəyişiklikləri soruşulmadan icra olunur.';

  @override
  String get webApps => 'Veb tətbiqlər';

  @override
  String get webAppUnhealthy => 'Problemli';

  @override
  String get webAppDown => 'İşləmir';

  @override
  String get webAppInstalling => 'Quraşdırılır';

  @override
  String get webAppsEmpty =>
      'Hələ veb tətbiq yoxdur. Onları Monitor panelinin App Store bölməsindən quraşdırın.';

  @override
  String get deskAppOpensInPanel => 'Paneldə açılır';

  @override
  String get webAppVersion => 'Versiya';

  @override
  String get webAppHomepage => 'Veb sayt';

  @override
  String webAppUpdate(String version) {
    return '$version versiyası mövcuddur. Onu Monitor panelində yeniləyin.';
  }

  @override
  String noticeStackDown(String app) {
    return '$app dayanıb';
  }

  @override
  String noticeStackDownBody(String services) {
    return 'İşləmir: $services.';
  }

  @override
  String get noticeStackDownBodyEmpty => 'Konteynerlərinin heç biri işləmir.';

  @override
  String noticeStackUnhealthy(String app) {
    return '$app sağlam deyil';
  }

  @override
  String noticeStackUnhealthyBody(String services) {
    return 'Sağlamlıq yoxlamasından keçmir: $services.';
  }

  @override
  String noticeStackBack(String app) {
    return '$app yenidən işləyir';
  }

  @override
  String get noticeStackBackBody => 'Bütün konteynerlər işləyir.';

  @override
  String noticeStackUpdate(String app) {
    return '$app: yeniləmə var';
  }

  @override
  String noticeStackUpdateBody(String project, String version, String current) {
    return '$project $version quraşdırıla bilər (indi $current).';
  }

  @override
  String noticeStorageArrayDegraded(String array) {
    return '/dev/$array zəifləyib';
  }

  @override
  String get noticeStorageArrayDegradedBody =>
      'Bir üzv sıradan çıxıb və ya yoxdur; massiv ehtiyatsız işləyir.';

  @override
  String noticeStorageArrayBack(String array) {
    return '/dev/$array yenidən sağlamdır';
  }

  @override
  String get noticeStorageArrayBackBody => 'Bütün üzvlər işləyir.';

  @override
  String noticeStoragePoolUnhealthy(String pool, String health) {
    return '$pool pulu $health vəziyyətindədir';
  }

  @override
  String get noticeStoragePoolUnhealthyBody =>
      'Hansı cihaz olduğunu görmək üçün Yaddaşı açın.';

  @override
  String noticeStoragePoolBack(String pool) {
    return '$pool pulu yenidən onlayndır';
  }

  @override
  String get noticeStoragePoolBackBody => 'Bütün cihazlar işləyir.';

  @override
  String noticeStorageDiskFailing(String device) {
    return '$device sıradan çıxır';
  }

  @override
  String get noticeStorageDiskFailingBody =>
      'SMART yoxlaması və ya öz-testi uğursuz oldu: içindəkiləri başqa yerə köçürün və diski dəyişin.';

  @override
  String noticeStorageDiskSectors(String device, int count) {
    return '$device diskində $count pis sektor var';
  }

  @override
  String noticeStorageDiskSectorsBody(int was) {
    return 'Əvvəl $was idi. Sektor itirən disk çox vaxt tezliklə sıradan çıxır.';
  }

  @override
  String noticeStorageMaintenanceFailed(String task) {
    return 'Yaddaşa texniki xidmət işləmədi: $task';
  }

  @override
  String get storageTaskScrub => 'Pulları yoxla və massivləri təftiş et';

  @override
  String get storageTaskSmartShort => 'Qısa SMART testi';

  @override
  String get storageTaskSmartLong => 'Uzun SMART testi';

  @override
  String get storageNeedsSudo =>
      'sudo parol istədi: Monitor-u root kimi işə salın və ya bu əmrlərə icazə verin (yuxarıda).';

  @override
  String get monitorTab => 'Monitor';

  @override
  String get monitorOverview => 'İcmal';

  @override
  String get monitorNotices => 'Bildirişlər';

  @override
  String get monitorAudit => 'Audit jurnalı';

  @override
  String get monitorLive => 'Sessiyalar və cihazlar';

  @override
  String get monitorNoAgents =>
      'Hələ Monitor vasitəsilə qoşulan server yoxdur.';

  @override
  String get monitorNotOffered =>
      'Monitor-un bu versiyası bunu təklif etmir. Monitor-u yeniləyin.';

  @override
  String get monitorAlertsNotOffered =>
      'Monitor-un bu versiyası xəbərdarlıqları bildirmir.';

  @override
  String get monitorAlertsNone => 'Heç bir qayda işə düşməyib.';

  @override
  String monitorFiringFor(String duration) {
    return '$duration davam edir';
  }

  @override
  String monitorAgentUpdate(String version) {
    return '$version mövcuddur';
  }

  @override
  String monitorUnread(int count) {
    return '$count oxunmamış';
  }

  @override
  String monitorAppsUnwell(int count) {
    return 'Problemli tətbiqlər: $count';
  }

  @override
  String monitorAppsUpdates(int count) {
    return 'Tətbiq yeniləmələri: $count';
  }

  @override
  String get monitorUpdatesOnly => 'Yalnız yeniləmələr';

  @override
  String get monitorNoUpdates => 'Yeniləməsi olan tətbiq yoxdur.';

  @override
  String get monitorNoticesEmpty => 'Bildiriş yoxdur.';

  @override
  String get monitorMarkAllRead => 'Hamısını oxunmuş kimi qeyd et';

  @override
  String get monitorAuditExec => 'Əmrlər';

  @override
  String get monitorAuditMachine => 'Maşın idarəetməsi';

  @override
  String get monitorAuditListen => 'Dinlənilən portlar';

  @override
  String get monitorAuditTicket => 'Bağlantı biletləri';

  @override
  String get monitorAuditPush => 'Bildiriş kanalları';

  @override
  String get monitorAuditAdmin => 'Hesab';

  @override
  String get monitorAuditDenied => 'Rədd edildi';

  @override
  String get monitorLoadMore => 'Daha çox yüklə';

  @override
  String get monitorLiveSessions => 'Terminal sessiyaları';

  @override
  String get monitorLiveConnections => 'Bağlantılar';

  @override
  String get monitorLiveWatchTokens => 'Saat və vidcet tokenləri';

  @override
  String get monitorLiveDevices => 'Daxil olmuş cihazlar';

  @override
  String get monitorLiveDevicesTip =>
      'Cihazı unutduqda onun növbəti girişi hesab üzrə uğursuz cəhd limitinə daxil edilir. Bu, cihazı çıxarmır: parolu olan cihaz yenidən daxil olur. Cihazı kənarda saxlamaq üçün parolu dəyişin.';

  @override
  String get monitorLiveAttached => 'Qoşulub';

  @override
  String get monitorLiveDetached => 'Ayrılıb';

  @override
  String get monitorLiveEnd => 'Bitir';

  @override
  String get monitorLiveRevoke => 'Ləğv et';

  @override
  String get monitorLiveForget => 'Unut';

  @override
  String monitorLiveEndSessionConfirm(String name) {
    return '\"$name\" terminal sessiyası bitirilsin? İçində işləyənlər dayanacaq.';
  }

  @override
  String monitorLiveEndConnectionConfirm(String name) {
    return '$name ünvanına bağlantı bitirilsin?';
  }

  @override
  String monitorLiveRevokeConfirm(String name) {
    return '$name tokeni ləğv edilsin? Yenidən qurulana qədər yenilənməyəcək.';
  }

  @override
  String monitorLiveForgetConfirm(String name) {
    return '$name unudulsun?';
  }

  @override
  String monitorLiveExpires(String time) {
    return 'Bitmə vaxtı: $time';
  }

  @override
  String get monitorLiveStream => 'Ötürülən bağlantı';

  @override
  String get monitorLiveAccepted => 'Yönləndirilən bağlantı';

  @override
  String get monitorLiveConsole => 'Konsol';

  @override
  String monitorAgentsCount(int count) {
    return '$count Monitor';
  }

  @override
  String get monitorStatOnline => 'Onlayn';

  @override
  String get monitorStatFiring => 'Aktiv xəbərdarlıqlar';

  @override
  String get monitorStatUnread => 'Oxunmamış';

  @override
  String get monitorStatUpdates => 'Yeniləmələr';

  @override
  String get monitorAuditEmpty => 'Uyğun qeyd yoxdur.';

  @override
  String get monitorLiveNoSessions => 'Açıq terminal sessiyası yoxdur.';

  @override
  String get monitorLiveNoConnections => 'Yönləndirilən bağlantı yoxdur.';

  @override
  String get monitorLiveNoTokens => 'Qoşulmuş saat və ya vidcet yoxdur.';

  @override
  String get monitorLiveNoDevices => 'Daxil olmuş cihaz yoxdur.';

  @override
  String get monitorUpdateAgent => 'Monitor-u yenilə';

  @override
  String get monitorAgentTooOldTip => 'Yeniləmə addımları Monitor tabındadır.';

  @override
  String get monitorAgentTooOldBody =>
      'Bu Monitor tək parol dövründən əvvəlkidir və tətbiq daxil ola bilmir. Yeniləmədən sonra onun parolu ən köhnə admin hesabının parolu olur.';

  @override
  String monitorAgentOutdatedBody(String latest, String running) {
    return '$latest çıxıb; bu Monitor $running işlədir.';
  }

  @override
  String get monitorUpdateRunHint =>
      'Serverdə Monitor-un quraşdırıldığı hesabla işə salın:';

  @override
  String get monitorUpdateSshHint =>
      'Terminal onu işlədir. Monitor bütün sistem üçün quraşdırılıbsa və terminal SSH ilədirsə, sudo orada parol soruşacaq.';

  @override
  String get monitorUpdateNoSsh =>
      'Tətbiq bu serverdə terminal aça bilmir: əmri orada özünüz işlədin.';

  @override
  String get monitorUpdateDocker =>
      'Docker-dədir? Yeni imici çəkib konteyneri yenidən yaradın.';

  @override
  String get monitorUpdateAfter =>
      'Yenidən başladıqdan sonra Monitor tabını yeniləyin.';

  @override
  String get monitorUpdateInTerminal => 'Terminalda işə sal';

  @override
  String get monitorHowToUpdate => 'Necə yeniləmək';

  @override
  String get monitorUpdateNix =>
      'NixOS modulu ilə quraşdırılıb: sistem konfiqurasiyanızdan yeniləyin və yenidən qurun.';

  @override
  String get noticeAgentUpdate => 'Monitor üçün yeniləmə var';

  @override
  String get monitorUpdateLegacyUser => 'Hesab adı';

  @override
  String get monitorUpdateLegacyHint =>
      'Bu Monitor hələ hesab adı və parolla daxil olur: bu tətbiqin əvvəl istifadə etdiyi ad (adətən admin) və saxlanmış parol.';

  @override
  String get monitorUpdateNow => 'İndi yenilə';

  @override
  String get monitorUpdating => 'Yenilənir…';

  @override
  String get monitorUpdateRestarting =>
      'Monitor yenidən başlayır; bağlantı bir neçə saniyəyə qayıdır…';

  @override
  String monitorUpdateDone(String version) {
    return 'Yeniləndi: Monitor $version işlədir.';
  }

  @override
  String get monitorUpdateFailed => 'Yeniləmə alınmadı. Çıxışı yuxarıdadır.';

  @override
  String get monitorUpdateAgentHint =>
      'Monitor quraşdırıcını özündən ayrı işlədir, ona görə yenidən başlaması yeniləməni dayandırmır. Bu vaxt bağlantı bir neçə saniyə kəsilir; bu pəncərə yeniləməni yenidən başlamadan sonra da izləyir.';

  @override
  String get monitorUpdateSudoPassword => 'sudo parolu';

  @override
  String get monitorUpdateSudoHint =>
      'Burada quraşdırıcıya root lazımdır (OpenRC xidməti). Parol bir dəfə istifadə olunur və saxlanmır.';

  @override
  String get monitorUpdateSudoRefused => 'sudo bu parolu qəbul etmədi.';

  @override
  String get monitorUpdateNoAnswer => 'Monitor qayıtmadı. Serverdə yoxlayın.';

  @override
  String get keyArrowDown => 'Aşağı ox';

  @override
  String get keyArrowLeft => 'Sol ox';

  @override
  String get keyArrowRight => 'Sağ ox';

  @override
  String get keyArrowUp => 'Yuxarı ox';

  @override
  String get keyControl => 'Ctrl düyməsi';

  @override
  String get keyEscape => 'Esc düyməsi';

  @override
  String get keyPageDown => 'Səhifə aşağı';

  @override
  String get keyPageUp => 'Səhifə yuxarı';

  @override
  String get termTextView => 'Mətn kimi bax';

  @override
  String termTextLetGo(int count) {
    return 'Artıq saxlanmayan əvvəlki sətirlər: $count';
  }

  @override
  String get systemGroups => 'Qruplar';

  @override
  String get userGid => 'GID';

  @override
  String get userGroupMembers => 'Üzvlər';

  @override
  String get userPrimaryMembers => 'Əsas üzvlər';

  @override
  String get userSystemGroup => 'Sistem qrupu';

  @override
  String get userMembersHint => 'alice,bob';

  @override
  String get userRegularGroup => 'Adi qrup';

  @override
  String get termMetricsBar => 'Terminalın altında server göstəriciləri';

  @override
  String get termMetricsBarTip =>
      'CPU, yaddaş, şəbəkə və disk, server kartındakı kimi. Telefonda virtual düymələrin üstündə.';

  @override
  String get launchFailedTitle => 'ServerBox başlaya bilmədi';

  @override
  String get launchFailedBody =>
      'Aşağıdakı xətanı kopyalayın və log faylları ilə birlikdə GitHub issue-da bildirin.';

  @override
  String launchFailedLogs(String path) {
    return 'Loglar: $path';
  }

  @override
  String get reconnect => 'Yenidən qoşul';

  @override
  String get reconnectEndsShell =>
      'Yenidən qoşulmaq üçün tmux sessiyası yoxdur, ona görə yenidən qoşulmaq bu shell-i və içində hələ işləyən hər şeyi bağlayır və ekrandakı çıxışını təmizləyir.';

  @override
  String get handedness => 'Əsas əl';

  @override
  String get handednessLeft => 'Sol əl';

  @override
  String get handednessRight => 'Sağ əl';

  @override
  String get handednessTip =>
      'Cihazı tutduğunuz əlin tərəfində tablar sistemin öz panelləri kimi status panelinin yanındakı sütunda yerləşir.';

  @override
  String get storeUnreadableTitle => 'Əvvəlki məlumatları açmaq mümkün olmadı';

  @override
  String get storeUnreadableKeyLost =>
      'ServerBox məlumatlarını şifrələyən açar artıq sistemin açar anbarında yoxdur. Bu, sistem açar anbarını sıfırladıqda, açarlıq xidməti əlçatan olmadıqda və ya tətbiq məlumatları başqa cihazdan, məsələn köçürmə aləti ilə kopyalandıqda baş verir. Həmin açar olmadan məlumatları deşifrə etmək olmur, ona görə ServerBox məlumatsız başladıldı.';

  @override
  String get storeUnreadableKeyRejected =>
      'Sistemin açar anbarındakı açar ServerBox məlumatlarını açmır: məlumatlar başqa açarla şifrələnib və ya fayl zədələnib. ServerBox məlumatsız başladıldı.';

  @override
  String storeUnreadableKept(String path) {
    return 'Köhnə fayl burada saxlanılıb:\n$path\nServerlərinizi geri qaytarmaq üçün ehtiyat nüsxəni bərpa edin.';
  }

  @override
  String get storeKeyLostAsk =>
      'ServerBox məlumatlarını şifrələyən açar sistem açar anbarında yoxdur. Açar anbarı və ya açarlıq yalnız hazırda əlçatan deyilsə, məsələn hələ kilidi açılmayıbsa, yenidən cəhd edin. Əks halda ServerBox məlumatsız başlaya bilər; köhnə fayl saxlanılır.';

  @override
  String get storeKeyLostStartEmpty => 'Məlumatsız başlat';

  @override
  String get storeVaultFailedAsk =>
      'Sistemin açar anbarı ServerBox məlumatlarını şifrələyən açarı deşifrə edə bilmədi. Xəta birdəfəlikdirsə, lazım olarsa cihazı yenidən başlatdıqdan sonra yenidən cəhd edin. Hər dəfə uğursuz olursa, məlumatlar deşifrə edilə bilməz və ServerBox məlumatsız başlaya bilər; köhnə fayl saxlanılır. Məlumatsız başlamaq ehtiyat nüsxə parolunu, WebDAV və GitHub giriş məlumatlarını və saxlanmış sudo parollarını da silir.';

  @override
  String get storeVaultFailedRootHint =>
      'Root edilmiş cihazda açar anbarını ələ keçirən modul (məsələn, TrickyStore) bu xətaya səbəb olur. Bu tətbiqi modulun hədəf siyahısından çıxarın, sonra məlumatsız başladın.';

  @override
  String get storeUnreadableVaultFailed =>
      'Sistemin açar anbarı ServerBox məlumatlarını şifrələyən açarı deşifrə edə bilmədiyi üçün ServerBox açar anbarındakı qeydlərini sıfırladı və məlumatsız başladı. Ehtiyat nüsxə parolu, WebDAV və GitHub giriş məlumatları və saxlanmış sudo parolları yenidən daxil edilməlidir.';

  @override
  String get hostCertAuthorities => 'Host sertifikat mərkəzləri';

  @override
  String get hostCertAuthoritiesTip =>
      'Sertifikatı bunlardan biri tərəfindən imzalanmış hosta soruşmadan etibar edilir, OpenSSH-in @cert-authority kimi; digər hostlar əvvəlki kimi ilk qoşulmada soruşulur. Hostlar * və ? olan, vergüllə ayrılmış şablonlardır, ! istisna edir; 22-dən fərqli port [host]:port kimi müqayisə olunur.';

  @override
  String get hostCertAuthorityInvalid =>
      'Dəstəklənən SSH açıq açarı deyil (ssh-ed25519, ssh-rsa və ya ecdsa-sha2-*)';

  @override
  String get hostCertAuthorityNoHosts =>
      'Zəmanət verdiyi hostları daxil edin, məsələn *';

  @override
  String get hostCertAuthorityExists => 'Artıq siyahıdadır';

  @override
  String get addToHomeScreen => 'Əsas ekrana əlavə et';

  @override
  String transfersActive(int count) {
    return '$count ötürmə';
  }

  @override
  String get syncKeyRotate => 'Sinxronizasiya açarını əvəz et';

  @override
  String get discoverIntro => 'Server kimi əlavə ediləcək maşınları tapın.';

  @override
  String get lan => 'Yerli şəbəkə';

  @override
  String get discoveryScan => 'Skan et';

  @override
  String get discoveryScanAgain => 'Yenidən skan et';

  @override
  String get discoveryScanning => 'Skan edilir…';

  @override
  String discoveryFound(int count) {
    return '$count tapıldı';
  }

  @override
  String discoverySelected(int count) {
    return '$count seçildi';
  }

  @override
  String discoveryAddN(int count) {
    return '$count əlavə et';
  }

  @override
  String discoveryAddedN(int count) {
    return '$count əlavə edildi';
  }

  @override
  String get discoveryAdded => 'Əlavə edildi';

  @override
  String get discoveryExists => 'Artıq var';

  @override
  String get localServerNoSsh => 'SSH olmadan';

  @override
  String get introWelcome =>
      'SSH və ya Monitor vasitəsilə Linux, Unix və Windows serverləri üçün status, terminal, fayllar və konteynerlər.';

  @override
  String get security => 'Təhlükəsizlik';

  @override
  String get sshConfig => 'SSH konfiqurasiyası';

  @override
  String get tailscaleStopped => 'Tailscale işləmir';

  @override
  String get tailscaleStoppedTip =>
      'Bu cihazda quraşdırılıb, lakin tailnet-ə qoşulmayıb.';

  @override
  String get cloudflareApiToken => 'API tokeni';

  @override
  String get cloudflareApiTokenTip =>
      'Account · Cloudflare Tunnel · Read icazəsi lazımdır.';

  @override
  String get discoveryChooseFile => 'Fayl seç';

  @override
  String get discoveryOnline => 'Onlayn';

  @override
  String get discoveryOffline => 'Oflayn';

  @override
  String get discoverySelectAll => 'Hamısını seç';

  @override
  String get discoveryFilter => 'Ad və ya ünvana görə süz';

  @override
  String get discoverySameMachine => 'Eyni maşın, bir neçə ünvan';

  @override
  String get discoveryPrimaryAddress => 'Əsas ünvan';

  @override
  String get discoveryAlternateAddress => 'Ehtiyat ünvan';

  @override
  String get agentPermsGroup => 'Agent';

  @override
  String get discardUnsaved => 'Yadda saxlanmamış dəyişikliklər atılsın?';

  @override
  String get syncAuto => 'Avtomatik sinxronlaşdırma';

  @override
  String get syncOff => 'Söndürülüb';

  @override
  String get syncDone => 'Sinxronlaşdırılıb';

  @override
  String syncLastAt(String time) {
    return 'Son sinxronlaşdırma $time';
  }

  @override
  String get syncNow => 'İndi sinxronlaşdır';

  @override
  String syncSwitchBody(String name) {
    return '$name ilə avtomatik sinxronlaşdırma söndürüləcək. Mövcud ehtiyat nüsxələr silinməyəcək.';
  }

  @override
  String get bakPwdSet => 'Təyin edilib';

  @override
  String get bakPwdNotSet => 'Təyin edilməyib';

  @override
  String get syncChannel => 'Kanal';

  @override
  String get syncStateFailed => 'Sinxronlaşdırma alınmadı';

  @override
  String get syncStatePassword => 'Parol uyğun gəlmir';

  @override
  String get syncStateUpdate => 'Yeniləmə tələb olunur';

  @override
  String get syncStateRunning => 'Sinxronlaşdırılır';

  @override
  String syncRefused(String reason) {
    return 'LK Cloud sinxronizasiyanı rədd etdi ($reason)';
  }

  @override
  String get sshAgent => 'ssh-agent';

  @override
  String get sshAgentForward => 'Serverə yönləndir';

  @override
  String sshAgentUnset(String name) {
    return '$name əsasında ssh-agent soketi tapılmır';
  }

  @override
  String get sshAgentUnsupported => 'Bu cihaz ssh-agent istifadə edə bilməz';

  @override
  String sshAgentNotPipe(String path) {
    return 'Windows-da ssh-agent-ə named pipe vasitəsilə qoşulur, $path isə named pipe deyil';
  }

  @override
  String sshAgentUnreachable(String path, String reason) {
    return '$path ünvanındakı ssh-agent-ə qoşulmaq mümkün deyil: $reason';
  }

  @override
  String get bmcLocator => 'Yer göstərici işıq';

  @override
  String get bmcBoot => 'Yükləmə əvəzləməsi';

  @override
  String get bmcBootDisabled => 'Standart sıra';

  @override
  String get bmcBootOnce => 'Yalnız növbəti yükləmə';

  @override
  String get bmcBootContinuous => 'Hər yükləmə';

  @override
  String get bmcBootTarget => 'Cihaz';

  @override
  String get bmcVirtualMedia => 'Virtual daşıyıcı';

  @override
  String get bmcInsertMedia => 'Daxil et';

  @override
  String get bmcEjectMedia => 'Çıxar';

  @override
  String get bmcImageUrl => 'Şəkil URL-i';

  @override
  String get bmcImageUrlInvalid =>
      'Etimadnamə olmadan şəklin http(s), NFS və ya SMB URL-i lazımdır';

  @override
  String get bmcDrives => 'Disklər';

  @override
  String get bmcNoStorage => 'Xidmət yaddaş barədə məlumat vermir';

  @override
  String bmcClearLogConfirm(String log, String server) {
    return '$server üzərində $log təmizlənsin?';
  }

  @override
  String get bmcEntriesTruncated => 'Yalnız ən yeni qeydlər göstərilir';

  @override
  String get bmcDrivesTruncated => 'Yalnız ilk disklər göstərilir';

  @override
  String get shareStatus => 'Statusu paylaş';

  @override
  String get hideServerName => 'Server adını gizlət';

  @override
  String get hideSystemVersion => 'Sistem versiyasını gizlət';

  @override
  String get average => 'orta';

  @override
  String get monitorMcpAccess => 'MCP girişi';

  @override
  String get monitorMcpEndpoint => 'Son nöqtə';

  @override
  String get monitorMcpGlobalPolicy => 'Qlobal icazələr';

  @override
  String get monitorMcpTokens => 'Tokenlər';

  @override
  String get monitorMcpNewToken => 'Yeni token';

  @override
  String get monitorMcpDays => 'Gün';

  @override
  String get monitorMcpCreated => 'Token';

  @override
  String get monitorMcpRevoke => 'Ləğv et';

  @override
  String monitorMcpRevokeHint(String name) {
    return '$name ləğv edilsin?';
  }

  @override
  String get monitorMcpLastUsed => 'Son istifadə';

  @override
  String get monitorMcpNeverUsed => 'Heç istifadə olunmayıb';

  @override
  String get monitorMcpExpires => 'Bitmə tarixi';

  @override
  String get monitorMcpExpired => 'Müddəti bitib';

  @override
  String get monitorMcpNoTokens => 'Token yoxdur';

  @override
  String get monitorMcpAllScopes => 'Bütün icazələr';

  @override
  String get monitorMcpAllowlist => 'İcazə siyahısı';

  @override
  String get monitorMcpScopeRead => 'Göstəricilər';

  @override
  String get monitorMcpScopeFsRead => 'Faylları oxu';

  @override
  String get monitorMcpScopeFsWrite => 'Faylları yaz';

  @override
  String get monitorMcpScopeExec => 'Əmrləri işə sal';

  @override
  String get monitorMcpScopeProcess => 'Proseslər';

  @override
  String get monitorMcpScopeService => 'Xidmətlər';

  @override
  String get monitorMcpScopeContainer => 'Konteynerlər';

  @override
  String get monitorMcpScopeCron => 'Cron';

  @override
  String get monitorMcpScopeVirt => 'Virtuallaşdırma';

  @override
  String get monitorMcpScopeStacks => 'Veb tətbiqlər';

  @override
  String get monitorMcpScopePower => 'Güc';

  @override
  String get monitorMcpNameRequired => 'Ad daxil edin.';

  @override
  String get monitorMcpScopesRequired => 'Ən azı bir icazə seçin.';

  @override
  String get monitorMcpPasswordRequired => 'Parolu daxil edin.';

  @override
  String get appMcpServer => 'MCP serveri';

  @override
  String get appMcpClient => 'Alətlər və MCP klienti';

  @override
  String get appMcpAddress => 'IPv4:port nömrəsi / [IPv6]:port nömrəsi';

  @override
  String get appMcpRegistry => 'MCP token reyestri yanlışdır.';

  @override
  String get appMcpName => 'Token üçün ad daxil edin.';

  @override
  String get appMcpBusy => 'Başqa token dəyişikliyi saxlanılır.';

  @override
  String get appMcpProtect => 'Token faylını qorumaq mümkün olmadı.';

  @override
  String get appMcpListenBusy => 'MCP serverinin vəziyyəti dəyişir.';

  @override
  String get appMcpInvalidAddress =>
      'IP ünvanı və port daxil edin, məsələn 0.0.0.0:49762 və ya [::]:49762.';

  @override
  String get uptimer => 'Uptimer';

  @override
  String get uptimerStatusUp => 'Aktiv';

  @override
  String get uptimerStatusDown => 'Oflayn';

  @override
  String get uptimerStatusMaintenance => 'Texniki xidmət';

  @override
  String get uptimerStatusPaused => 'Dayandırılıb';

  @override
  String get uptimerStatusUnknown => 'Naməlum';

  @override
  String get uptimerTest => 'Sınaq';

  @override
  String get uptimerPause => 'Dayandır';

  @override
  String get uptimerResume => 'Davam etdir';

  @override
  String get uptimerLatency => 'Gecikmə';

  @override
  String get uptimerOutages => 'Kəsintilər';

  @override
  String get uptimerNoOutages => 'Kəsinti yoxdur';

  @override
  String get uptimerOngoing => 'Davam edir';

  @override
  String get uptimerUpcoming => 'Planlaşdırılan';

  @override
  String get uptimerInterval => 'İnterval';

  @override
  String get uptimerTimeout => 'Vaxt aşımı';

  @override
  String get uptimerGracePeriod => 'Güzəşt müddəti';

  @override
  String get uptimerGroup => 'Qrup';

  @override
  String get uptimerDisplayUrl => 'Göstərilən URL';

  @override
  String get uptimerTarget => 'Hədəf';

  @override
  String get uptimerType => 'Növ';

  @override
  String get uptimerPublic => 'Açıq status səhifəsi';

  @override
  String get uptimerActive => 'Aktiv';

  @override
  String get uptimerMethod => 'Metod';

  @override
  String get uptimerFollowRedirects => 'Yönləndirmələri izlə';

  @override
  String get uptimerExpectedStatus => 'Gözlənilən status kodları';

  @override
  String get uptimerForbiddenStatus => 'Qadağan olunmuş status kodları';

  @override
  String get uptimerHeaders => 'Başlıqlar';

  @override
  String get uptimerBody => 'Məzmun';

  @override
  String get uptimerKeyword => 'Tələb olunan açar söz';

  @override
  String get uptimerForbiddenKeyword => 'Qadağan olunmuş açar söz';

  @override
  String get uptimerMatchContains => 'Ehtiva edir';

  @override
  String get uptimerMatchRegex => 'Regex';

  @override
  String get uptimerPushUrl => 'Push URL ünvanı';

  @override
  String get uptimerRotatePushUrl => 'Push URL-ni yenilə';

  @override
  String uptimerRotatePushUrlConfirm(String name) {
    return '$name üçün Push URL yenilənsin? Əvvəlki URL dərhal işləməyi dayandıracaq.';
  }

  @override
  String get uptimerPushUrlOnce =>
      'Yalnız bir dəfə göstərilir. Bağlamadan əvvəl bu URL-ni yadda saxlayın.';

  @override
  String get uptimerDowntime => 'Dayanma müddəti';

  @override
  String get uptimerLoadMore => 'Daha çox yüklə';

  @override
  String uptimerMinIntervalHint(int sec) {
    return 'Min. $sec san';
  }

  @override
  String get uptimerSchedule => 'Cədvəl';

  @override
  String get uptimerHttpRequest => 'HTTP sorğusu';

  @override
  String get uptimerResponseValidation => 'Cavab yoxlaması';

  @override
  String get sshTooManyKeysWarning =>
      'Çox sayda açar seçmək serverin autentifikasiya cəhdi limitinə çata və ya IP bloklanmasına səbəb ola bilər.';

  @override
  String get webdavRemoveConfirm =>
      'Yadda saxlanmış WebDAV URL ünvanı və giriş məlumatları təmizlənsin? Uzaq ehtiyat nüsxələr silinməyəcək.';

  @override
  String get webdavRemoveActiveConfirm =>
      'Yadda saxlanmış WebDAV URL ünvanı və giriş məlumatları təmizlənsin və avtomatik sinxronlaşdırma söndürülsün? Uzaq ehtiyat nüsxələr silinməyəcək.';

  @override
  String get sshProxy => 'Proksi';

  @override
  String get sshProxies => 'Proksilər';

  @override
  String get sshRouteDirect => 'Birbaşa';

  @override
  String get sshRouteCommand => 'Əmr';

  @override
  String get sshRouteTailcat => 'Tailcat';

  @override
  String get tailcatAddress => 'Tailcat ünvanı';

  @override
  String get tailcatDerpMapUrl => 'Fərdi DERP xəritə URL-i';

  @override
  String get tailcatAddressInvalid =>
      'Yanlış Tailcat ünvanı (tc... gözlənilir)';

  @override
  String get tailcatDerpMapUrlInvalid =>
      'Yanlış DERP xəritə URL-i (https:// istifadə edin; http:// yalnız loopback və ya özəl ünvanlar üçün icazəlidir, giriş məlumatları olmamalıdır)';

  @override
  String get tailcatScanQr => 'Tailcat QR skan et';

  @override
  String get shareOmittedMissingProxy =>
      'SSH proksisi, çünki bu cihazın proksi anbarında yoxdur.';

  @override
  String get shareOmittedTailscale => 'Tailscale şəbəkə bağlantısı.';

  @override
  String get shareOmittedCloudflareToken =>
      'Cloudflare xidmət tokeni, çünki hələ bu cihaza sinxronlaşdırılmayıb.';

  @override
  String get settingsCredentials => 'Giriş məlumatları';

  @override
  String get tray => 'Sistem paneli';

  @override
  String get mosh => 'Mosh';

  @override
  String get moshTip =>
      'Yerli əks-səda proqnozu və rouminq dəstəyi olan UDP terminalı. mosh-server və birbaşa UDP girişi tələb edir.';

  @override
  String get moshPrediction => 'Proqnoz';

  @override
  String get moshPredictionAdaptive => 'Adaptiv';

  @override
  String get moshPredictionAlways => 'Həmişə';

  @override
  String get moshPredictionNever => 'Heç vaxt';

  @override
  String get moshUdpPort => 'UDP portu';

  @override
  String get moshServerPath => 'mosh-server yolu';

  @override
  String get moshUnavailableViaProxy =>
      'Vasitəçi server, proksi, Tailscale, Tailcat və ya ProxyCommand ilə əlçatan deyil.';

  @override
  String moshLastContactFmt(int sec) {
    return 'Mosh · Son əlaqə $sec san əvvəl';
  }

  @override
  String get moshUseSsh => 'SSH istifadə et';

  @override
  String get moshServerNotFound => 'Serverdə mosh-server tapılmadı.';

  @override
  String get moshUdpTimeout =>
      'UDP əl sıxması vaxt aşımına uğradı. 60000–61000 UDP portlarının açıq olduğundan əmin olun.';

  @override
  String get appleWatchApp => 'Saat tətbiqi';

  @override
  String get settingsGroupPreferences => 'Üstünlüklər';

  @override
  String get settingsGroupDataAbout => 'Məlumatlar və haqqında';

  @override
  String get syncReset => 'Sinxronizasiyanı sıfırla';

  @override
  String get syncResetLocal => 'Yerli vəziyyəti sıfırla';

  @override
  String syncResetLocalTip(String remote) {
    return 'Yerli sinxronizasiya vəziyyətini təmizləyin və $remote mənbəyindən yenidən çəkin. Bulud məlumatları saxlanılır.';
  }

  @override
  String get syncResetRemote => 'Bulud məlumatlarını sıfırla';

  @override
  String syncResetRemoteTip(String remote) {
    return '$remote üzərindəki sinxronlaşdırılmış məlumatları və açarı silin, sonra bu cihazdan yükləyin.';
  }

  @override
  String syncResetRemoteConfirm(String remote) {
    return '$remote üzərindəki sinxronlaşdırılmış məlumatlar və sinxronizasiya açarı silinsin, sonra bu cihazdan yenidən yüklənsin? Digər cihazların yenidən sinxronlaşdırması üçün cari ehtiyat nüsxə parolu lazım olacaq.';
  }

  @override
  String get aboutOtherApps => 'Digər tətbiqlər';

  @override
  String get aboutMosaicItDesc => 'Cihazda oflayn məxfilik redaktəsi';

  @override
  String get aboutLlmBoxDesc => 'Çarpaz-platformalı çoxmodelli AI klienti';

  @override
  String get aboutMFuseDesc => 'Yüngül media və fayl aləti';

  @override
  String get aboutAcknowledgements => 'Təşəkkürlər';

  @override
  String get aboutContributors => 'Töhfə verənlər';

  @override
  String get aboutParticipants => 'İştirakçılar';

  @override
  String get aboutMapData => 'Xəritə məlumatları';

  @override
  String get tagManage => 'Teqləri idarə et';

  @override
  String get tagHidden => 'Gizli';

  @override
  String get tagDuplicate => 'Teq artıq mövcuddur';

  @override
  String get tagHideInstead => 'Əvəzində gizlət';

  @override
  String tagDeleteInUseTip(String tag, int count) {
    return '#$tag teqini elementlərin özlərini silmədən $count elementdən silir.';
  }

  @override
  String tagDeleteUnusedTip(String tag) {
    return 'Hazırda heç bir element #$tag teqindən istifadə etmir. Sonra istifadə etmək üçün saxlamaq istəyirsinizsə, əvəzində onun açarını söndürün.';
  }

  @override
  String tagHiddenToast(String tag) {
    return '#$tag gizlədildi';
  }

  @override
  String tagEnabledToast(String tag) {
    return '#$tag aktivləşdirildi';
  }

  @override
  String get tagBuiltIn => 'Daxili';

  @override
  String tagEmptyState(String tag) {
    return '#$tag altında element yoxdur';
  }

  @override
  String tagDeleteHiddenTip(String tag) {
    return 'Hazırda heç bir element #$tag teqindən istifadə etmir.';
  }

  @override
  String get tagAllHidden => 'Bütün teqlər gizlədilib';

  @override
  String get tailscaleAccount => 'Tailscale Hesabı';

  @override
  String get tailscaleAccounts => 'Tailscale';

  @override
  String get tailscaleAuthMode => 'Doğrulama';

  @override
  String get tailscaleAuthInteractive => 'İnteraktiv giriş';

  @override
  String get tailscaleAuthKey => 'Auth açarı';

  @override
  String get tailscaleControlUrl => 'İdarəetmə serveri URL-i';

  @override
  String get tailscaleHostname => 'Düyün host adı';

  @override
  String get tailscaleEphemeral => 'Müvəqqəti düyün';

  @override
  String get tailscaleSignIn => 'Daxil ol';

  @override
  String get tailscaleConnect => 'Qoşul';

  @override
  String get tailscaleDisconnect => 'Ayır';

  @override
  String get tailscaleLogout => 'Çıxış';

  @override
  String get tailscaleLogoutConfirm =>
      'Bu cihaz tailnet-dən çıxarılsın və yerli Tailscale düyün vəziyyəti silinsin?';

  @override
  String get tailscaleStateConnected => 'Qoşulub';

  @override
  String get tailscaleStateConnecting => 'Qoşulur';

  @override
  String get tailscaleStateNeedsLogin => 'Giriş tələb olunur';

  @override
  String get tailscaleStateNeedsApproval => 'Təsdiq tələb olunur';

  @override
  String get tailscaleStateDisconnected => 'Ayrılıb';

  @override
  String get tailscaleUnavailable =>
      'Bu quruluşda userspace Tailscale mövcud deyil.';

  @override
  String get tailscalePeers => 'Düyünlər';

  @override
  String get tailscaleNoPeers => 'Bu tailnet-də düyün yoxdur.';

  @override
  String tailscalePeersOnline(int online, int total) {
    return '$online/$total onlayn';
  }

  @override
  String tailscaleViewAllPeers(int count) {
    return 'Hamısına bax ($count)';
  }

  @override
  String tailscaleShowMobileDevices(int count) {
    return 'Mobilləri göstər ($count)';
  }

  @override
  String get tailscaleBatchImport => 'Toplu idxal';

  @override
  String termLiveSessions(int count) {
    return '$count aktiv';
  }

  @override
  String get termNewShellHere => 'Burada yeni terminal';

  @override
  String get hideHostAndIp => 'Host və IP-ni gizlət';

  @override
  String get sharePlainText => 'Düz mətn';

  @override
  String get filePreviewHex => 'Hex';

  @override
  String get filePreviewText => 'Mətn';

  @override
  String get filePreviewTree => 'Ağac';

  @override
  String get filePreviewFormatted => 'Formatlaşdırılmış';

  @override
  String get filePreviewOpenExternal => 'Sistem tətbiqi ilə aç';

  @override
  String get filePreviewHead => 'Başlanğıc';

  @override
  String get filePreviewTail => 'Son';

  @override
  String get filePreviewJumpOffset => 'Ofsetə keç';

  @override
  String filePreviewTruncated(int count) {
    return 'İlk $count element göstərilir';
  }

  @override
  String filePreviewDownloading(String name) {
    return '$name endirilir';
  }

  @override
  String get filePreviewNotFound => 'Uyğunluq tapılmadı';

  @override
  String get remoteDesktopShortcuts => 'Qısayollar';

  @override
  String get remoteDesktopHideToolbar => 'Alət panelini gizlət';

  @override
  String get remoteDesktopDirect => 'Birbaşa';

  @override
  String get remoteDesktopViaServer => 'Server vasitəsilə';

  @override
  String get remoteDesktopRightClick => 'Sağ klik';

  @override
  String get remoteDesktopMiddleClick => 'Orta klik';

  @override
  String get remoteDesktopHideKeyboard => 'Klaviaturanı gizlət';

  @override
  String get settingsNetwork => 'Şəbəkə';

  @override
  String get settingsGroupConnections => 'Bağlantılar';

  @override
  String get smartNoPerm => 'İcazə tələb olunur';

  @override
  String get smartStopSudo => 'Parolsuz sudo-nu söndür';

  @override
  String get smartConfigure => 'Tənzimlə';

  @override
  String get smartPermSheetTitle => 'S.M.A.R.T. girişini tənzimlə';

  @override
  String get smartPermSheetSub =>
      'smartctl blok cihazlarını oxuya bilməlidir. sudo xəbərdarlıq məktublarına səbəb olmadan icazəni necə verəcəyini seç:';

  @override
  String get smartPermTabDisk => 'disk qrupu';

  @override
  String get smartPermTabSudo => 'NOPASSWD';

  @override
  String get smartPermDiskNote =>
      'Hesabı disk qrupuna əlavə edir və yeni qrupun dərhal qüvvəyə minməsi üçün SSH-ı yenidən qoşur.';

  @override
  String get smartPermMonitorDiskNote =>
      'Monitor xidmətinin hesabını disk qrupuna əlavə et (yalnız SATA/SCSI) və yeni qrupun qüvvəyə minməsi üçün Monitor xidmətini yenidən başlat.';

  @override
  String get smartPermSudoNote =>
      'Ayrıca sudoers faylı (/etc/sudoers.d/zz-serverbox-smartctl, 0440) yazır və smartctl üçün parolsuz sudo-nu yandırır.';

  @override
  String get smartPermMonitorSudoNote =>
      'sudoers yazıldıqdan sonra Monitor xidmətində SBM_SMARTCTL_SUDO=1 təyin et və onu yenidən başlat.';

  @override
  String get smartPermApply => 'İndi tənzimlə';

  @override
  String get smartPermApplying => 'Tənzimlənir…';

  @override
  String get smartPermApplied => 'S.M.A.R.T. girişi tənzimləndi';

  @override
  String get smartPermFailed => 'Tənzimləmə alınmadı';

  @override
  String get smartPermEnableRecheck => 'Yandır və yenidən yoxla';

  @override
  String get smartPermRecheck => 'Yenidən yoxla';

  @override
  String get smartOpenTerminal => 'SSH terminalını aç';

  @override
  String permGrantGroupTitle(String group) {
    return '$group qrupu girişini ver';
  }

  @override
  String permGrantGroupSub(String group) {
    return 'Girişin hər dəfə sudo soruşmadan işləməsi üçün bu hesabı $group qrupuna əlavə et və SSH-ı yenidən qoş.';
  }

  @override
  String permGrantGroupNote(String group) {
    return 'Hesabı $group qrupuna əlavə edir və yeni qrupun dərhal qüvvəyə minməsi üçün SSH-ı yenidən qoşur.';
  }

  @override
  String permGrantGroupApplied(String group) {
    return '$group qrupuna əlavə edildi';
  }

  @override
  String get routeDialMode => 'Bağlantı rejimi';

  @override
  String get routeDialModeGlobal => 'Qlobal ayarı izlə';

  @override
  String get routeDialModeSequential => 'Ardıcıl';

  @override
  String get routeDialModeRace => 'Yarış';

  @override
  String get routeEditorSimple => 'Sadə';

  @override
  String get routeEditorAdvanced => 'Qabaqcıl';

  @override
  String get routeAddRoute => 'Marşrut əlavə et';

  @override
  String get routeHop => 'Keçid';

  @override
  String get routeHopThroughServer => 'Server üzərindən';

  @override
  String get routeHopThisDeviceTailscale => 'Bu cihazın Tailscale hesabı';

  @override
  String get routePromoteToShared => 'Paylaşılan et';

  @override
  String get routeSharedBadge => 'Paylaşılan';

  @override
  String get routePrivateBadge => 'Şəxsi';

  @override
  String get routeUseSharedCredential => 'Paylaşılan etimadnamədən istifadə et';

  @override
  String get routeUseSharedNode => 'Paylaşılan düyündən istifadə et';

  @override
  String get routePickServerNode => 'Server son nöqtəsini seçin';

  @override
  String get sharedCredentials => 'Paylaşılan etimadnamələr';

  @override
  String get sharedNodes => 'Paylaşılan düyünlər';

  @override
  String routeAffectedServers(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count serverə təsir edir',
      zero: 'Heç bir server istifadə etmir',
    );
    return '$_temp0';
  }

  @override
  String routeAffectedNodes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count düyün istifadə edir',
    );
    return '$_temp0';
  }

  @override
  String routeDeleteServerAffected(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Digər $count server bu server üzərindən marşrutlanır. Əlaqəli marşrutlar silinəcək.',
    );
    return '$_temp0';
  }

  @override
  String routeDeleteServerLeftEmpty(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count serverdə aktiv marşrut qalmayacaq:',
    );
    return '$_temp0';
  }

  @override
  String get routeDeleteSharedInUseTitle =>
      'İstifadədə olduğu üçün silinə bilməz';

  @override
  String routeDeleteSharedInUseBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Hələ də $count server tərəfindən istifadə olunur. Əvvəlcə istinadı silin.',
    );
    return '$_temp0';
  }

  @override
  String routeDeleteSharedNodesInUse(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Hələ də $count düyün tərəfindən istifadə olunur. Əvvəlcə istinadı silin.',
    );
    return '$_temp0';
  }

  @override
  String routeDeleteKeyInUse(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count etimadnamə istifadə edir. Silinmə bu açarı onlardan çıxaracaq.',
    );
    return '$_temp0';
  }

  @override
  String get routeErrEmpty => 'Ən azı bir marşrut əlavə edin.';

  @override
  String get routeErrNoEnabled => 'Ən azı bir marşrutu aktivləşdirin.';

  @override
  String get routeErrNonDestination =>
      'Marşrut təyinatı SSH, Monitor və ya Yerli olmalıdır.';

  @override
  String get routeErrLocalNotSole =>
      'Yerli marşrut digər marşrutlarla birlikdə aktivləşdirilə bilməz.';

  @override
  String get routeErrLocalAsVia =>
      'Yerli düyün keçid kimi istifadə edilə bilməz.';

  @override
  String get routeErrDeviceLocalHasVia =>
      'Tailscale, Tailcat və ProxyCommand keçid istifadə edə bilməz.';

  @override
  String get routeErrTailcatOnlySsh => 'Tailcat yalnız SSH daşıya bilər.';

  @override
  String get routeErrCommandOnlySsh => 'ProxyCommand yalnız SSH daşıya bilər.';

  @override
  String get routeErrViaCycle => 'Keçid zəncirində dövrə var.';

  @override
  String get routeErrMissingNode => 'İstinad edilən düyün artıq mövcud deyil.';

  @override
  String get routeErrMissingCredential =>
      'İstinad edilən etimadnamə artıq mövcud deyil.';

  @override
  String get routeErrMissingTailscale =>
      'İstinad edilən Tailscale hesabı artıq mövcud deyil.';

  @override
  String get routeErrPendingRef =>
      'İstinad edilən obyekt hələ sinxronlaşdırılır.';

  @override
  String get routeErrCredKindMismatch =>
      'Etimadnamə növü düyünlə uyğun gəlmir.';

  @override
  String get routeErrInvalidOwnership =>
      'Paylaşılan obyektlər şəxsi obyektlərə istinad edə bilməz.';

  @override
  String get routeWarnTitle => 'Yadda saxlamadan əvvəl marşrutları yoxlayın';

  @override
  String get routeWarnSaveAnyway => 'Yenə də yadda saxla';

  @override
  String routeWarnExcessiveDepth(int depth) {
    return 'Keçid zəncirinin dərinliyi ($depth) 8-dən çoxdur.';
  }

  @override
  String routeWarnTailnetNoHop(String host) {
    return '$host Tailscale ünvanına bənzəyir, lakin Tailscale hesabı və ya keçidi yoxdur.';
  }

  @override
  String routeWarnTailscaleNotInPeers(String host, String account) {
    return '$host $account qovşaqları arasında deyil. Başqa server ona öz Tailscale-i ilə çatırsa, həmin server üzərindən qoşulun.';
  }

  @override
  String get routeCanvasTitle => 'Topologiya';

  @override
  String get routeCanvasFitView => 'Görünüşə sığdır';

  @override
  String get routeCanvasAddRouteVia => 'Bu keçiddən marşrut əlavə et';

  @override
  String get routeCanvasChangeHop => 'Keçidi dəyiş';

  @override
  String get routeCanvasDeviceAnchored => 'Yalnız bu cihaz';

  @override
  String get routeBatchApply => 'Serverlərə tətbiq et';

  @override
  String get routeBatchApplyReplace => 'Marşrutları əvəz et';

  @override
  String get routeBatchApplyAppend => 'Marşrutları əlavə et';

  @override
  String get routeBatchKeepEndpoints =>
      'Hər serverin ünvanını və məlumatlarını saxla';

  @override
  String routeBatchAppliedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Marşrutlar $count serverə tətbiq edildi',
      one: 'Marşrutlar 1 serverə tətbiq edildi',
    );
    return '$_temp0';
  }

  @override
  String routeBatchSkippedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count server ötürüldü',
      one: '1 server ötürüldü',
    );
    return '$_temp0';
  }

  @override
  String get resolved => 'Həll edildi';

  @override
  String get termTitleFormat => 'Terminal başlığı formatı';

  @override
  String get termTitleFormatVars => 'Dəyişənlər';

  @override
  String get termTitleFormatPresets => 'Şablonlar';

  @override
  String get termTitleVarDir => 'Qısa qovluq';

  @override
  String get termTitleVarFullDir => 'Tam yol';

  @override
  String get termTitleVarBin => 'Proqram';

  @override
  String get termTitleVarOsc => 'OSC başlığı';

  @override
  String get termTitleVarServer => 'Server';

  @override
  String get termTitleVarProto => 'Protokol';

  @override
  String get termTitleModeBlocks => 'Bloklar';

  @override
  String get termTitleModeTemplate => 'Şablon';

  @override
  String get termTitleOrder => 'Sıra';

  @override
  String get termTitleSeparator => 'Ayırıcı';

  @override
  String get termTitleSepSpace => 'Boşluq';

  @override
  String get termTitleEmptyTrack =>
      'Əlavə etmək üçün aşağıdakı sahələrə toxunun';

  @override
  String get sshRouteCloudflare => 'Cloudflare';

  @override
  String get cloudflareHostname => 'Host adını əvəz et';

  @override
  String get cloudflareAuthBrowser => 'Brauzerlə giriş';

  @override
  String get cloudflareAuthServiceToken => 'Xidmət tokeni';

  @override
  String get cloudflareServiceTokenId => 'Client ID';

  @override
  String get cloudflareServiceTokenSecret => 'Client Secret';

  @override
  String get cloudflareServiceTokenIncomplete =>
      'Həm Client ID, həm də Client Secret tələb olunur';

  @override
  String get cloudflareSignInTitle => 'Cloudflare Access';

  @override
  String get cloudflareOpenBrowser => 'Brauzeri aç';

  @override
  String get cloudflareBrowserNotOpened => 'Brauzer açılmadı';

  @override
  String get cloudflareWaitingLogin => 'Giriş gözlənilir...';

  @override
  String get cloudflareSignedIn => 'Daxil olunub';

  @override
  String get cloudflareNotSignedIn => 'Daxil olunmayıb';

  @override
  String get cloudflareSignInRequired =>
      'Cloudflare Access girişi tələb olunur';

  @override
  String get cloudflareAccessDenied => 'Cloudflare Access sorğunu rədd etdi';

  @override
  String get cloudflareSignOut => 'Çıxış';

  @override
  String get cloudflareNoPolicy =>
      'Bu hostda Cloudflare Access siyasəti yoxdur';

  @override
  String get cloudflareLoginTimeout =>
      'Cloudflare Access girişinin vaxtı bitdi';

  @override
  String get cloudflareMetadataInvalid =>
      'Cloudflare Access tətbiqi yoxlanıla bilmədi';

  @override
  String get cloudflareInvalidHost => 'Yanlış Cloudflare Tunnel host adı';

  @override
  String get cloudflareInvalidCredential => 'Yanlış Cloudflare xidmət tokeni';

  @override
  String get cloudflareTunnelFailed =>
      'Cloudflare Tunnel bağlantısı uğursuz oldu';

  @override
  String get routeErrCloudflareOnlySsh =>
      'Cloudflare Access yalnız SSH daşıya bilər.';

  @override
  String get localShell => 'Yerli Shell';

  @override
  String get localShellNotFound => 'Shell icra faylı tapılmadı';

  @override
  String get hostHintTailscaleTitle => 'Tailscale ünvanı';

  @override
  String get hostHintTailscaleTip =>
      'Birbaşa qoşulma sistem VPN tələb edir; Tailscale keçidi üçün Qabaqcıl rejimə keçin.';

  @override
  String get hostHintCloudflareTip =>
      'Cloudflare Access keçidi ilə qoşulmaq üçün Qabaqcıl rejimə keçin.';

  @override
  String get hostHintTailcatTip =>
      'Bu ünvanı Tailcat keçidi kimi əlavə etmək üçün Qabaqcıl rejimə keçin.';

  @override
  String hostHintUseHop(String hop) {
    return '$hop istifadə et';
  }

  @override
  String get hostHintSwitchAdvanced => 'Qabaqcıl rejimə keç';

  @override
  String get hostHintProbeCloudflare => 'Yoxla';

  @override
  String get viewConnectionTrace => 'İzi göstər';

  @override
  String get traceTopology => 'Marşrut yolu';

  @override
  String get traceTimeline => 'Mərhələ vaxtı';

  @override
  String get traceThisDevice => 'Cihaz';

  @override
  String get traceNotReached => 'Çatılmadı';

  @override
  String get traceCancelled => 'Ləğv edildi';

  @override
  String get traceEmpty => 'Yaddaşda iz yoxdur';

  @override
  String get traceStageTransport => 'bağlantı';

  @override
  String get traceStageVerify => 'yoxlama';

  @override
  String get traceStageAuth => 'doğrulama';

  @override
  String get traceStageConfig => 'tənzim';

  @override
  String get traceModeRace => 'Yarış';

  @override
  String get traceModeSequential => 'Ardıcıl';

  @override
  String traceHops(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count keçid',
      one: '1 keçid',
    );
    return '$_temp0';
  }

  @override
  String get traceOutcomeOk => 'OK';

  @override
  String get traceOutcomeSkip => 'Keç';

  @override
  String get traceNetWifi => 'Wi-Fi';

  @override
  String get traceNetCellular => 'Mobil şəbəkə';

  @override
  String get traceNetEthernet => 'Ethernet';

  @override
  String get traceNetVpn => 'VPN';

  @override
  String get traceNetBluetooth => 'Bluetooth';

  @override
  String get traceNetSatellite => 'Peyk';

  @override
  String get traceNetOther => 'Digər';

  @override
  String get traceNetNone => 'Oflayn';

  @override
  String get traceNetUnknown => 'Naməlum';

  @override
  String get traceFailUnreachable => 'Əlçatmaz';

  @override
  String get traceFailVerifyMismatch => 'Açar uyğunsuzluğu';

  @override
  String get traceFailFirstContact => 'Təsdiqlənməyib';

  @override
  String get traceFailAuth => 'Autentifikasiya xətası';

  @override
  String get traceFailProxyDenial => 'Proksi rədd edildi';

  @override
  String get traceFailUserDecision => 'Ləğv edildi';

  @override
  String get traceFailConfig => 'Konfiqurasiya xətası';

  @override
  String get traceNodeLocal => 'Yerli';
}
