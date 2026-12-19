// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'l10n.dart';

// ignore_for_file: type=lint

/// The translations for German (`de`).
class AppLocalizationsDe extends AppLocalizations {
  AppLocalizationsDe([String locale = 'de']) : super(locale);

  @override
  String get crashCollect => 'Diagnosedaten';

  @override
  String get crashCollectIntro =>
      'ServerBox zeichnet Laufzeitinformationen auf, damit wir Probleme untersuchen und beheben können.';

  @override
  String get crashCollectNone => 'Nichts';

  @override
  String get crashCollectNoneTip =>
      'Der Bericht wird nur auf diesem Gerät gespeichert. Nach einem Absturz kannst du ihn manuell senden.';

  @override
  String get crashCollectBasic => 'Grundlegende Informationen';

  @override
  String get crashCollectBasicTip =>
      'Erfasst werden nur Absturzinformationen, keine Protokolle oder Leistungsdaten. **Diese Informationen helfen uns, die App zu verbessern und Fehler zu beheben.**';

  @override
  String get crashCollectFooter =>
      'Unabhängig von der gewählten Stufe werden bekannte Servernamen, Adressen und Benutzernamen beim Aufzeichnen durch Platzhalter ersetzt. Den Umfang der Datenerfassung kannst du später in den Einstellungen ändern.';

  @override
  String get privacy => 'Datenschutz';

  @override
  String get privacyPolicy => 'Datenschutzerklärung';

  @override
  String get crashLastRunFailed =>
      'ServerBox wurde beim letzten Ausführen unerwartet beendet.';

  @override
  String get crashReportTitle => 'Absturzbericht';

  @override
  String get crashReportHint =>
      'Dies ist das Protokoll des vorherigen Laufs. Bekannte Servernamen und -adressen wurden durch Platzhalter ersetzt, andere Angaben können jedoch verbleiben. Bitte lesen Sie es vor dem Absenden sorgfältig durch.';

  @override
  String get crashReportSubmit => 'Kopieren & melden';

  @override
  String get preReleaseUpdates => 'Vorabversions-Updates erhalten';

  @override
  String get addSystemPrivateKeyTip =>
      'Derzeit haben Sie keinen privaten Schlüssel, fügen Sie den Schlüssel hinzu, der mit dem System geliefert wird (~/.ssh/id_rsa)?';

  @override
  String get added2List => 'Zur Aufgabenliste hinzugefügt';

  @override
  String get askAi => 'KI fragen';

  @override
  String get askAiInsertTerminal => 'In Terminal einfügen';

  @override
  String get remoteDesktop => 'Remotedesktop';

  @override
  String get askAiRiskReadOnly => 'Nur lesend';

  @override
  String get askAiRiskCaution => 'Verändert das System';

  @override
  String get askAiRiskUnvetted => 'Ungeprüfter Host';

  @override
  String get askAiRiskDestructive => 'Hohes Risiko';

  @override
  String get askAiHistory => 'Gesprächsverlauf';

  @override
  String get askAiNewConversation => 'Neues Gespräch';

  @override
  String get askAiUntitledConversation => 'Ohne Titel';

  @override
  String get askAiRenameConversation => 'Gespräch umbenennen';

  @override
  String get askAiDeleteConversationTitle => 'Dieses Gespräch löschen?';

  @override
  String get askAiDeleteConversationTip =>
      'Löscht sie von diesem Gerät. Nicht rückgängig zu machen.';

  @override
  String get agentNoConversations => 'Keine gespeicherten Unterhaltungen';

  @override
  String get agentClearTerminalHistoryTitle =>
      'Unterhaltungen dieses Terminals löschen?';

  @override
  String get agentClearTerminalHistoryTip =>
      'Unterhaltungen im Terminal dieses Servers werden von diesem Gerät entfernt. Dies kann nicht rückgängig gemacht werden.';

  @override
  String get agentClearAllHistoryTitle =>
      'Alle Unterhaltungen auf diesem Gerät löschen?';

  @override
  String get agentClearAllHistoryTip =>
      'Alle Agent-Unterhaltungen auf diesem Gerät, einschließlich derer im Terminal jedes Servers, werden entfernt. Dies kann nicht rückgängig gemacht werden.';

  @override
  String get agentTransfer => 'Importieren oder exportieren';

  @override
  String get agentExportMarkdown => 'Als Markdown exportieren';

  @override
  String get agentExportJson => 'Als JSON exportieren';

  @override
  String get agentExportListMarkdown => 'Liste als Markdown exportieren';

  @override
  String get agentExportListJson => 'Liste als JSON exportieren';

  @override
  String get agentExportAll => 'Alle Unterhaltungen exportieren';

  @override
  String get agentImport => 'Unterhaltungen importieren';

  @override
  String get agentImportInvalid =>
      'Diese Datei ist kein Export von Agent-Unterhaltungen.';

  @override
  String get agentImportNone => 'Keine neuen Unterhaltungen zum Importieren.';

  @override
  String agentImportResult(int imported, int skipped) {
    return '$imported importiert. $skipped bereits vorhandene übersprungen.';
  }

  @override
  String get agentSshTerminal => 'Terminal';

  @override
  String get agentCommandMayStillRun =>
      'Der gestoppte Befehl läuft auf dem Server möglicherweise noch.';

  @override
  String get agentToolShell => 'Shell';

  @override
  String get agentToolReadFile => 'Datei lesen';

  @override
  String get agentToolWriteFile => 'Datei schreiben';

  @override
  String get floatOverTabs => 'Über anderen Tabs schweben';

  @override
  String get agentToolSshConnect => 'SSH verbinden';

  @override
  String get agentToolSshDisconnect => 'SSH trennen';

  @override
  String get agentSshConnectTitle => 'Mit einem neuen Host verbinden';

  @override
  String get agentAuthMethod => 'Authentifizierung';

  @override
  String get agentSshConnectTip =>
      'Der Agent möchte eine SSH-Verbindung herstellen. Gib hier das Passwort ein.';

  @override
  String get agentAdHocSessions => 'Temporäre Verbindungen';

  @override
  String get agentSaveServerTitle => 'Als Server speichern';

  @override
  String get agentSaveServerTip =>
      'Die Angaben zu diesem Host und das eingegebene Passwort werden auf diesem Gerät gespeichert.';

  @override
  String get agentMonitorOptional => 'Monitor (optional)';

  @override
  String get authFailTip =>
      'Authentifizierung fehlgeschlagen. Prüfe die Angaben';

  @override
  String get autoConnect => 'Automatisch verbinden';

  @override
  String get autoRun => 'Automatischer Start';

  @override
  String get autoUpdateHomeWidget => 'Home-Widget automatisch aktualisieren';

  @override
  String get availableTabs => 'Verfügbare Tabs';

  @override
  String get backupEncrypted => 'Backup ist verschlüsselt';

  @override
  String get backupPassword => 'Backup-Passwort';

  @override
  String get backupPasswordRemoveSynced =>
      'Dadurch wird das Backup-Passwort auf allen Geräten entfernt, die denselben iCloud-Schlüsselbund verwenden. Die Synchronisierung wird dort pausiert, bis ein neues Passwort festgelegt wird.';

  @override
  String get backupPasswordRemoved => 'Backup-Passwort entfernt';

  @override
  String get backupPasswordSet => 'Backup-Passwort gesetzt';

  @override
  String get backupPasswordTip =>
      'Verschlüsselt Backups und synchronisierte Daten. Alle Geräte müssen dasselbe Passwort verwenden – wenn du es auf einem Gerät änderst, gib das neue Passwort auch auf den anderen ein.';

  @override
  String get backupPasswordRequired => 'Backups erfordern ein Backup-Passwort';

  @override
  String get backupPasswordWrong => 'Falsches Backup-Passwort';

  @override
  String get connectAll => 'Alle verbinden';

  @override
  String get disconnectAll => 'Alle trennen';

  @override
  String get distIcon => 'Distributions-Kennzeichen';

  @override
  String get distIconIntroLegal =>
      'Eine Marke sagt nur aus, was dieses Gerät vom entfernten System gelesen hat; das kann falsch oder veraltet sein und bezeichnet weder eine Ableitung noch einen Rebuild noch eine bestimmte Version. Lässt sie sich nicht bestimmen, wird ein schlichtes Symbol gezeichnet.\n\nJede Marke ist ein Warenzeichen ihres jeweiligen Inhabers und wird hier nur verwendet, um auf das System zu verweisen, das sie bezeichnet.';

  @override
  String get distIconTip =>
      'Neben jedem Server ein kleines Zeichen für das System anzeigen, das er offenbar ausführt';

  @override
  String get distNameMap => 'Namenszuordnung';

  @override
  String get distNameMapTip =>
      'Nur nötig, wenn die Datei eines Distro-Symbols am Speicherort anders heißt als in der App. Als Schlüssel dient der in der App verwendete Name, als Wert der tatsächliche Dateiname. Wenn kein Symbol fehlt, lass das Feld leer.';

  @override
  String get logoUrl => 'Logo-URL';

  @override
  String get logoUrlTip =>
      'Das große Bild oben auf der Seite eines Servers, in seinen eigenen Farben.';

  @override
  String get globe => 'Globus';

  @override
  String get locationTip =>
      'Wo dieser Server auf dem Globus gezeichnet wird. Breitengrad, dann Längengrad, in Grad — zum Beispiel 39.9042, 116.4074.';

  @override
  String get markUrl => 'Marken-URL';

  @override
  String get markUrlTip =>
      'Das kleine Zeichen neben dem Servernamen in Listen. Leer heißt: keins.\n\nNicht dasselbe Bild wie das Logo';

  @override
  String get navTabMenuTip =>
      'Halte einen Tab gedrückt oder klicke ihn mit der rechten Maustaste an, um alle zugehörigen Server auf einmal zu verbinden oder zu trennen.';

  @override
  String nTags(int count) {
    return '$count Tags';
  }

  @override
  String get remoteBackupPasswordRequired =>
      'Für entfernte Backups ist ein nicht leeres Backup-Passwort erforderlich';

  @override
  String get monitorHttpsRequired =>
      'Ein entfernter Monitor braucht HTTPS, sofern HTTP dafür nicht erlaubt ist.';

  @override
  String get monitorAllowInsecureHttp => 'HTTP erlauben';

  @override
  String get plainHttpTitle =>
      'Dieser Monitor verwendet unverschlüsseltes HTTP.';

  @override
  String get plainHttpTip =>
      'Das Passwort und alle von der App angeforderten Daten werden unverschlüsselt übertragen. Bevor du die Verbindung erlaubst, werden keine Daten gesendet.';

  @override
  String get allowForThisServer => 'Für diesen Server erlauben';

  @override
  String get viewError => 'Fehler ansehen';

  @override
  String get copyConnectionTrace => 'Verbindungsprotokoll kopieren';

  @override
  String get monitorAllowInsecureHttpTip =>
      'Nur in einem vertrauenswürdigen privaten Netz, das den Transport selbst verschlüsselt, etwa Tailscale';

  @override
  String monitorHttpTip(String url) {
    return 'Lies den Status dieses Servers über die HTTP-Schnittstelle des **Monitors**, statt Befehle per SSH auszuführen.\n\nDer Monitor muss zuerst auf dem Server installiert werden. Erst er ermöglicht Verläufe, die Watch-App und die Home-Bildschirm-Widgets.\n\n[Monitor einrichten]($url)';
  }

  @override
  String get backupThemesNotRestored =>
      'Wiederhergestellt, mit Ausnahme dieser Themes. Installiere sie erneut aus dem Theme-Store oder aus der ursprünglichen Datei.';

  @override
  String get icloudBackupStateConflict => 'Konflikt erkannt';

  @override
  String get bgRun => 'Hintergrundaktualisierung';

  @override
  String get bgRunTip =>
      'Dieser Schalter bedeutet nur, dass die App versuchen wird, im Hintergrund zu laufen. Ob sie im Hintergrund laufen kann, hängt davon ab, ob die Berechtigungen aktiviert sind oder nicht. Bei nativem Android deaktivieren Sie bitte \"Batterieoptimierung\" in dieser App, und bei miui ändern Sie bitte die Energiesparrichtlinie auf \"Unbegrenzt\".';

  @override
  String get trayReadings => 'Messwerte';

  @override
  String get trayChart => 'Diagramm';

  @override
  String get trayChartNone => 'Keine';

  @override
  String get trayCompact => 'Kompakte Zeilen';

  @override
  String get trayCompactTip =>
      'Eine Zeile pro Server, ohne Diagramm. Linux verwendet immer ein einzeiliges Layout, da sein Panel-Menü über D-Bus übertragen wird, das ein Label statt eines benutzerdefinierten Layouts überträgt; das ausgewählte Diagramm kann jedoch als Bild eingebunden werden.';

  @override
  String get trayKeepRunning => 'Im Tray weiter ausführen';

  @override
  String get trayKeepRunningTip =>
      'Beim Schließen des Fensters bleibt die App in der Menüleiste oder im Infobereich aktiv und überwacht weiterhin Ihre Server. Deaktivieren Sie diese Option, damit der Schließen-Button die App beendet.';

  @override
  String get desktopStartup => 'Autostart';

  @override
  String get launchAtLogin => 'Bei Anmeldung starten';

  @override
  String get startMinimized => 'Minimiert im Tray starten';

  @override
  String get bgRunNeedsNotification =>
      'Das Laufen im Hintergrund braucht eine dauerhafte Benachrichtigung, und diese App hat keine Benachrichtigungsberechtigung. Zum Erlauben antippen.';

  @override
  String get clearAllStatsContent =>
      'Sind Sie sicher, dass Sie alle Server-Verbindungsstatistiken löschen möchten? Diese Aktion kann nicht rückgängig gemacht werden.';

  @override
  String get clearAllStatsTitle => 'Alle Statistiken löschen';

  @override
  String get clearAllSettings => 'Alle Einstellungen löschen';

  @override
  String clearServerStatsContent(String serverName) {
    return 'Sind Sie sicher, dass Sie die Verbindungsstatistiken für Server \"$serverName\" löschen möchten? Diese Aktion kann nicht rückgängig gemacht werden.';
  }

  @override
  String clearServerStatsTitle(String serverName) {
    return '$serverName Statistiken löschen';
  }

  @override
  String get clearThisServerStats => 'Statistiken dieses Servers löschen';

  @override
  String get closeAfterSave => 'Speichern und schließen';

  @override
  String get collapseUITip =>
      'Ob lange Listen in der Benutzeroberfläche standardmäßig eingeklappt werden sollen oder nicht';

  @override
  String get connectionDetails => 'Verbindungsdetails';

  @override
  String get connectionStats => 'Verbindungsstatistiken';

  @override
  String get connectionStatsDesc =>
      'Server-Verbindungserfolgsrate und Verlauf anzeigen';

  @override
  String get containerTrySudoTip =>
      'Zum Beispiel: In der App ist der Benutzername auf aaa eingestellt, Docker läuft aber unter dem Benutzer root. Aktiviere in diesem Fall diese Option.';

  @override
  String get containerSudoPasswordRequired =>
      'Für den Zugriff auf Docker ist ein sudo-Passwort erforderlich. Gib das Passwort ein.';

  @override
  String get containerSudoPasswordIncorrect =>
      'Das sudo-Passwort ist falsch oder dieses Konto darf sudo nicht verwenden. Bitte versuche es erneut.';

  @override
  String get copyPath => 'Pfad kopieren';

  @override
  String get customCmd => 'Benutzerdefinierte Befehle';

  @override
  String get deleteServers => 'Batch-Löschung von Servern';

  @override
  String get deleteDirRecursive => 'Ordner mit dem gesamten Inhalt löschen';

  @override
  String get dirEmpty => 'Stelle sicher, dass der Ordner leer ist.';

  @override
  String get discoverSshServers => 'SSH-Server suchen';

  @override
  String get discoveryFailed => 'Entdeckung fehlgeschlagen';

  @override
  String get distro => 'Distribution';

  @override
  String get diskHealth => 'Festplattengesundheit';

  @override
  String dl2Local(String fileName) {
    return 'Datei \"$fileName\" herunterladen?';
  }

  @override
  String get dockerEmptyRunningItems =>
      'Es gibt keine laufenden Container.\nDas könnte daran liegen:\n- Der Docker-Installationsbenutzer ist nicht mit dem in der App konfigurierten Benutzernamen identisch.\n- Die Umgebungsvariable DOCKER_HOST wurde nicht korrekt gelesen. Sie können sie ermitteln, indem Sie `echo \$DOCKER_HOST` im Terminal ausführen.';

  @override
  String get dockerProjectOther => 'Andere';

  @override
  String get dockerPruneTip =>
      'Nicht verwendete Daten entfernen, um Speicherplatz freizugeben';

  @override
  String get editVirtKeys => 'Virtuelle Tasten';

  @override
  String get editorHighlightTip =>
      'Die Leistung der aktuellen Codehervorhebung ist schlechter und kann zur Verbesserung optional ausgeschaltet werden.';

  @override
  String get envVars => 'Umgebungsvariable';

  @override
  String get extraArgs => 'Extra args';

  @override
  String fileTooLarge(String file, String size, String sizeMax) {
    return 'Die Datei „$file“ ist $size groß und überschreitet damit das Limit von $sizeMax.';
  }

  @override
  String changedElsewhereOverwrite(String name) {
    return '\'$name\' wurde nach dem Öffnen an anderer Stelle geändert. Überschreiben?';
  }

  @override
  String fileChangedOverwrite(String file) {
    return '\'$file\' wurde nach dem Öffnen auf dem Server geändert. Überschreiben?';
  }

  @override
  String get fileDirGone => 'Dieser Ordner ist nicht mehr da';

  @override
  String get fileDirGoneTip => 'Es wurde gelöscht oder umbenannt';

  @override
  String get fullScreen => 'Vollbild';

  @override
  String get fullScreenAllServers => 'Alle Server';

  @override
  String get fullScreenOneServer => 'Ein Server';

  @override
  String fullScreenConnectedFmt(int connected, int total) {
    return '$connected / $total verbunden';
  }

  @override
  String get fullScreenExit => 'Vollbild beenden';

  @override
  String get fullScreenJitter => 'Einbrennschutz';

  @override
  String get fullScreenTip =>
      'Soll der Vollbildmodus aktiviert werden, wenn das Gerät in den Quermodus gedreht wird? Diese Option gilt nur für die Server-Registerkarte.';

  @override
  String get goto => 'Pfad öffnen';

  @override
  String get homeTabs => 'Home-Tabs';

  @override
  String get homeTabsCustomizeDesc =>
      'Passen Sie an, welche Tabs auf der Startseite angezeigt werden und ihre Reihenfolge';

  @override
  String get image => 'Image';

  @override
  String get macDmgImportDenied =>
      'macOS ließ die Daten der vorherigen Version nicht lesen';

  @override
  String get macDmgImported => 'Daten der vorherigen Version importiert';

  @override
  String get macDmgImportFailed => 'Daten der vorherigen Version nicht lesbar';

  @override
  String get macDmgTitle => 'DMG-Build';

  @override
  String get showHiddenFiles => 'Versteckte Dateien anzeigen';

  @override
  String get sshKeyAlgorithm => 'Algorithmus';

  @override
  String get sshKeyComment => 'Kommentar';

  @override
  String get sshKeyGenerate => 'Schlüsselpaar erzeugen';

  @override
  String get sshKeyGenerating => 'Wird erzeugt…';

  @override
  String sshKeyLockedFmt(String name) {
    return 'Der private Schlüssel [$name] wurde nicht entsperrt.';
  }

  @override
  String get sshKeyPassphraseTip =>
      'Optional. Ein Schlüssel mit Passphrase wird verschlüsselt gespeichert und beim ersten Verbinden abgefragt.';

  @override
  String get sshKeyPassphraseWrong => 'Falsche Passphrase.';

  @override
  String get sshKeyPublicKey => 'Öffentlicher Schlüssel';

  @override
  String get sshKeyPublicKeyTip =>
      'Diese Zeile an ~/.ssh/authorized_keys auf dem Server anhängen.';

  @override
  String get sshKeyRecommended => 'Empfohlen';

  @override
  String get rememberKeyPassphrase => 'Schlüssel-Passphrasen merken';

  @override
  String get rememberKeyPassphraseTip =>
      'Speichert Passphrasen verschlüsselter privater Schlüssel, damit sie nach einem Neustart nicht erneut eingegeben werden müssen. Beim Deaktivieren werden die auf diesem Gerät gespeicherten Passphrasen gelöscht.';

  @override
  String sshKeyUnlockTip(String name) {
    return 'Passphrase für den privaten Schlüssel [$name] eingeben.';
  }

  @override
  String get ungrouped => 'Ohne Gruppe';

  @override
  String get containerReclaimable => 'Freigebbar';

  @override
  String get unused => 'Ungenutzt';

  @override
  String get dangling => 'Verwaist';

  @override
  String get pruneUnusedImages => 'Ungenutzte Images bereinigen';

  @override
  String get pruneDanglingImages => 'Verwaiste Images bereinigen';

  @override
  String get pruneImages => 'Images bereinigen';

  @override
  String get unusedTaggedImages => 'Unbenutzt markiert';

  @override
  String get pruneDanglingImagesTip => 'Entfernt nur verwaiste Images.';

  @override
  String get pruneUnusedImagesTip =>
      'Zusätzlich getaggte Images entfernen, die von keinem Container verwendet werden.';

  @override
  String get includeUnusedVolumesTip =>
      'Zusätzlich Volumes entfernen, die von keinem Container verwendet werden.';

  @override
  String get pruneCommandPreview => 'Befehlsvorschau';

  @override
  String get pruneForceSshTip =>
      '-f überspringt die interaktive Bestätigung und ist bei SSH-Ausführung immer aktiviert.';

  @override
  String get pruneVolumes => 'Volumes bereinigen';

  @override
  String get pruneUnusedData => 'Ungenutzte Daten bereinigen';

  @override
  String get pull => 'Pull';

  @override
  String get invalidHostFormat =>
      'Ungültiges Host-Format. Erlaubt sind nur IPv4, IPv6 und Domain-Zeichen.';

  @override
  String nameAlreadyExistsFmt(String name) {
    return '„$name“ existiert bereits';
  }

  @override
  String get noJumpServerAvailable => 'Kein Jump-Server verfügbar.';

  @override
  String get keepForeground => 'Stelle sicher, dass die App geöffnet bleibt.';

  @override
  String get keepStatusWhenErr => 'Den letzten Serverstatus beibehalten';

  @override
  String get keepStatusWhenErrTip =>
      'Nur im Fehlerfall während der Ausführung des Skripts';

  @override
  String get keyAuth => 'Schlüsselauthentifzierung';

  @override
  String get lastFailure => 'Letzter Fehler';

  @override
  String get lastSuccess => 'Letzter Erfolg';

  @override
  String get letterCache => 'Normale Tastatureingabe';

  @override
  String get letterCacheTip =>
      'Wenn aktiviert, läuft die Eingabe über die normale IME. Dadurch lassen sich auf manchen Systemen sichere Tastaturhinweise im Terminal vermeiden.';

  @override
  String get linuxShellTip =>
      'Mit welcher Shell ein Terminal startet. Leer stellt /bin/sh wieder her.';

  @override
  String get linuxDnsTip =>
      'DNS-Server. Leer lassen, um die Standardeinstellungen zu verwenden.';

  @override
  String get linuxMirrorTip =>
      'Paketspiegel der ausgewählten Distribution. Leer lassen, um den Standardspiegel zu verwenden.';

  @override
  String linuxMirrorOf(String distro) {
    return '$distro-Spiegelserver';
  }

  @override
  String madeWithLove(String myGithub) {
    return 'Mit ❤️ von $myGithub erstellt';
  }

  @override
  String get maxRetryCount => 'Anzahl der Wiederverbindungsversuche zum Server';

  @override
  String get mirror => 'Spiegelserver';

  @override
  String get needRestart => 'App muss neugestartet werden';

  @override
  String get newContainer => 'Neuer Container';

  @override
  String get noConnectionStatsData => 'Keine Verbindungsstatistikdaten';

  @override
  String get noPrivateKeyTip =>
      'Der private Schlüssel existiert nicht, möglicherweise wurde er gelöscht oder es liegt ein Konfigurationsfehler vor.';

  @override
  String get noPromptAgain => 'Nicht mehr nachfragen';

  @override
  String get openLastPath => 'Öffnen Sie den letzten Pfad';

  @override
  String get openLastPathTip =>
      'Verschiedene Server haben unterschiedliche Einträge, und der Eintrag ist der Pfad zum Ausgang';

  @override
  String get parseContainerStatsTip =>
      'Das Analysieren des Belegungsstatus durch Docker ist relativ langsam';

  @override
  String get privateKey => 'Privater Schlüssel';

  @override
  String privateKeyNotFoundFmt(String keyId) {
    return 'Privater Schlüssel [$keyId] wurde nicht gefunden.';
  }

  @override
  String get bmcPowerOnAction => 'Einschalten';

  @override
  String get bmcShutdown => 'Herunterfahren';

  @override
  String get bmcForceOff => 'Hart ausschalten';

  @override
  String get restart => 'Neu starten';

  @override
  String get bmcPowerCycle => 'Strom aus und ein';

  @override
  String bmcPowerConfirm(String server, String resetType) {
    return 'An $server senden? Der Dienst wird um \"$resetType\" gebeten';
  }

  @override
  String get bmcPowerDone => 'Der Energiezustand hat sich geändert';

  @override
  String get bmcPowerAccepted =>
      'Angenommen, aber der Energiezustand hat sich nicht geändert. Ein sanfter Vorgang hängt vom Betriebssystem ab';

  @override
  String get bmcPowerUnsupported =>
      'Dieser Dienst unterstützt diese Aktion nicht.';

  @override
  String get bmcUnauthorized => 'Der BMC hat das Konto abgelehnt';

  @override
  String get bmcAccountMissing => 'Für diesen BMC ist kein Konto festgelegt';

  @override
  String get bmcPowerOn => 'Eingeschaltet';

  @override
  String get bmcPowerOff => 'Ausgeschaltet';

  @override
  String get bmcCertRejected =>
      'Zertifikat abgelehnt — in den Servereinstellungen prüfen';

  @override
  String get bmcNotAService =>
      'Unter dieser Adresse gibt es keinen Redfish-Dienst';

  @override
  String get bmcNoSystem => 'Der Dienst hat kein System gemeldet.';

  @override
  String get bmcSensorsTruncated =>
      'Es werden nur die ersten Sensoren angezeigt';

  @override
  String get bmcMultipleSystems => 'Nur das erste System wird angezeigt';

  @override
  String get bmcTip =>
      'Der BMC ist ein eigener Computer auf dem Mainboard, erreichbar auch wenn das Host-Betriebssystem es nicht ist. Hier eingerichtet, meldet er Energiezustand und Hardwaresensoren, während der Server aus oder hängen geblieben ist. Erfordert Redfish, das Enterprise-Hardware etwa ab 2016 mitbringt.';

  @override
  String get bmcCert => 'Zertifikat';

  @override
  String get bmcCertPinned => 'Geprüft und angeheftet';

  @override
  String get bmcCertUnreviewed =>
      'Noch nicht geprüft — tippen, um das Zertifikat zu sehen';

  @override
  String get bmcCertExpired => 'Abgelaufen.';

  @override
  String get bmcAddrInvalid =>
      'Die BMC-Adresse muss eine URL sein, z. B. https://10.0.0.9';

  @override
  String privateKeyFileUnreadable(String path, String reason) {
    return 'Die private Schlüsseldatei $path kann nicht gelesen werden: $reason';
  }

  @override
  String get pushToken => 'Push Token';

  @override
  String get liveActivity => 'Live-Aktivität';

  @override
  String get liveActivityTip =>
      'Terminal-Sitzungen auf dem Sperrbildschirm und in der Dynamic Island anzeigen. Der Servername und der Verbindungsstatus sind dort ohne Entsperren sichtbar.';

  @override
  String get liveActivitySystemDisabled =>
      'iOS lässt derzeit keine zu. Die Schalter finden sich unter Einstellungen › ServerBox › Live-Aktivitäten und Einstellungen › Face ID & Code › Live-Aktivitäten.';

  @override
  String get proxyCommandNeedsLinux =>
      'ProxyCommand läuft in der Linux-Umgebung dieses Geräts. Installiere zuerst ein Linux-System.';

  @override
  String get pvePasswordRequired =>
      'Ein PVE-Passwort ist erforderlich. Bitte hinterlege es in den Servereinstellungen.';

  @override
  String get pveOtpRequired =>
      'Auf diesem PVE-Server ist die Zwei-Faktor-Authentifizierung aktiviert. Bitte gib den OTP-Code ein.';

  @override
  String get pveOtpCodeRequired => 'OTP-Code ist erforderlich.';

  @override
  String get pveOtpVerificationFailed =>
      'OTP-Prüfung fehlgeschlagen. Bitte versuche es mit einem neuen Code.';

  @override
  String get pveOtpTitle => 'OTP-Prüfung';

  @override
  String get pveOtpLabel => 'OTP-Code';

  @override
  String get pveInvalidResponseBody =>
      'Die PVE-Anmeldung hat einen ungültigen Antworttext zurückgegeben.';

  @override
  String get pveInvalidResponseData =>
      'Die PVE-Anmeldeantwort enthält kein gültiges data-Feld.';

  @override
  String get pveMissingAuthTicket =>
      'Die PVE-Anmeldung war erfolgreich, es wurde aber kein Authentifizierungsticket zurückgegeben.';

  @override
  String get pveLoadingConnect => 'Verbinden …';

  @override
  String get pvePassword => 'PVE-Passwort';

  @override
  String get pvePasswordHint =>
      'Auch bei SSH-Authentifizierung mit Schlüssel erforderlich';

  @override
  String get read => 'Lesen';

  @override
  String get recentConnections => 'Kürzliche Verbindungen';

  @override
  String get rememberPwdInMem => 'Passwort im Speicher behalten';

  @override
  String get rememberPwdInMemTip =>
      'Dieses Passwort wird für die Containerverwaltung, das Anhalten und ähnliche Vorgänge benötigt.';

  @override
  String get remotePath => 'Entfernte Pfade';

  @override
  String rootfsUpdateTip(
    String distro,
    String installed,
    String latest,
    String pm,
  ) {
    return 'Installiert ist $distro $installed; verfügbar ist $latest. Beim Update wird der gesamte Container neu heruntergeladen und ersetzt. Dabei gehen die Daten in $pm verloren.';
  }

  @override
  String linuxSystemInUse(String name) {
    return 'Schließe die Terminals auf $name, bevor du es löschst';
  }

  @override
  String get rootfsSubtitle => 'Eine Linux-Userland-Umgebung auf diesem Gerät';

  @override
  String rootfsInstallTip(String distro, String version, int size) {
    return 'Lädt $distro $version (etwa $size MB) und entpackt es auf diesem Gerät.';
  }

  @override
  String get sameIdServerExist =>
      'Ein Server mit derselben ID ist bereits vorhanden.';

  @override
  String get second => 's';

  @override
  String get serverFilesUnavailableTip =>
      'Erfordert eine SSH-Verbindung zu diesem Server oder eine installierte Monitor-Version mit aktivierter Datei-API.';

  @override
  String get back => 'Zurück';

  @override
  String get history => 'Verlauf';

  @override
  String get homeDir => 'Persönlicher Ordner';

  @override
  String selected(int count) {
    return '$count ausgewählt';
  }

  @override
  String get sendTo => 'Senden an …';

  @override
  String get serverFuncBtns => 'Server-Funktionsschaltflächen';

  @override
  String get serverOrder => 'Server-Bestellung';

  @override
  String get serverOverview => 'Serverübersicht';

  @override
  String get serverOverviewTip =>
      'Zeigt die Übersicht oben in der Serverliste und die Serverleiste über einem geöffneten Server';

  @override
  String get serverTabEmpty => 'Noch keine Server';

  @override
  String get serverTabConnBadge => 'Anzahl verbundener Server im Server-Tab';

  @override
  String get serverTabConnBadgeTip =>
      'Anzahl der verbundenen Server, zum Beispiel 2/4.';

  @override
  String get serverTabRequired => 'Server-Tab kann nicht entfernt werden';

  @override
  String get shareCodeHint =>
      'Teilen Sie dem Empfänger diese Ziffern separat mit. Sie sind nicht im QR-Code enthalten.';

  @override
  String get shareCodePrompt => '6-stelliger Code';

  @override
  String get shareCodeTitle => 'Einmalcode';

  @override
  String get shareExpired =>
      'Diese Freigabe ist abgelaufen. Bitten Sie um eine neue.';

  @override
  String get shareImportFile => 'Aus einer geteilten Datei';

  @override
  String get shareImportTitle => 'Geteilten Server importieren';

  @override
  String get shareIncludesKey => 'Die Freigabe enthält den privaten Schlüssel.';

  @override
  String get shareOmittedBmc =>
      'BMC-Zugangsdaten. Die Adresse ist enthalten, die Zugangsdaten jedoch nicht.';

  @override
  String get shareOmittedJump =>
      'Der Jump-Server, da er auf diesem Gerät als separater Server gespeichert ist.';

  @override
  String get shareOmittedKeyPath =>
      'Die Schlüsseldatei, da ihr Pfad nur auf diesem Gerät gültig ist.';

  @override
  String get shareOmittedMissingKey =>
      'Der private Schlüssel, da er nicht im Schlüsselspeicher dieses Geräts vorhanden ist.';

  @override
  String get shareOmittedTip =>
      'Nicht enthalten; der Empfänger muss Folgendes konfigurieren:';

  @override
  String get sharePassphraseTip =>
      'Diese Passphrase verschlüsselt die Datei. Der Empfänger benötigt sie zum Importieren des Servers; sie kann nicht wiederhergestellt werden.';

  @override
  String shareQrTip(int minutes) {
    return 'Die Verbindungsdaten in diesem QR-Code sind verschlüsselt. Die Freigabe läuft in $minutes Minuten ab.';
  }

  @override
  String get shareScanQr => 'QR-Code scannen';

  @override
  String shareServerExists(String name) {
    return '„$name“ auf diesem Gerät verwendet bereits diese Adresse. Trotzdem importieren?';
  }

  @override
  String get shareTooBigForQr =>
      'Zu groß für einen QR-Code. Teilen Sie den Server stattdessen als Datei.';

  @override
  String get shareTooNew =>
      'Diese Freigabe wurde mit einer neueren Version von ServerBox erstellt. Aktualisieren Sie die App, um sie zu öffnen.';

  @override
  String get shareUnreadable => 'Das ist keine gültige ServerBox-Freigabe.';

  @override
  String get shareVia => 'Teilen über';

  @override
  String get sftpDlPrepare => 'Verbindung vorbereiten...';

  @override
  String get sftpEditorTip =>
      'Leer lassen, um den integrierten Editor zu verwenden. Du kannst auch einen Editor wie `vim` angeben (empfohlen: den Wert aus der Umgebungsvariable `EDITOR` verwenden).';

  @override
  String get sftpRmrDirSummary =>
      'Verwenden Sie \"rm -r\", um das Verzeichnis in SFTP zu löschen.';

  @override
  String get sftpSSHConnected => 'SFTP Verbunden';

  @override
  String get sftpShowFoldersFirst => 'Ordner zuerst anzeigen';

  @override
  String get sftpUnavailableUseScp =>
      'Wenn dieser Host kein SFTP-Subsystem hat, wie es bei vielen eingebetteten Geräten der Fall ist, stell die Dateiübertragung in den Servereinstellungen auf SCP.';

  @override
  String get sshFileTransportTip =>
      'SFTP passt für alles Aktuelle. SCP ist für alte oder eingebettete Hosts, deren SSH-Server kein SFTP-Subsystem hat: es braucht den Befehl `scp` und eine Shell, die auch die üblichen Datei-Werkzeuge mitbringt (`find`, `stat`, `mv`, `chmod`).';

  @override
  String get specifyDev => 'Gerät angeben';

  @override
  String get specifyDevTip =>
      'Der Netzwerkverkehr zählt standardmäßig alle Geräte; hier eines angeben';

  @override
  String get tempIsCelsiusTip =>
      'Wenn diese Option aktiviert ist, wird der Temperaturwert als Grad Celsius statt als Milligrad Celsius interpretiert. Aktiviere sie nur, wenn die Temperatur falsch angezeigt wird (zum Beispiel 0,1 °C statt 58 °C).';

  @override
  String get diskCountsNetwork =>
      'Netzwerkdateisysteme in die Summe einbeziehen';

  @override
  String get diskCountsNetworkTip =>
      'NFS-, SMB- und ähnliche Netzlaufwerke werden immer in der Liste angezeigt. Ihre Kapazität gehört zu einem anderen Rechner und wird daher standardmäßig nicht zur Gesamtkapazität gezählt. Diese Einstellung gilt nur bei der Statuserfassung per SSH. Bei der Erfassung über den Monitor entscheidet dessen eigene Einstellung.';

  @override
  String get diskCountsNetworkAgentTip =>
      'NFS-, SMB- und ähnliche Netzlaufwerke werden immer in der Liste angezeigt. Ihre Kapazität gehört zu einem anderen Rechner und wird daher standardmäßig nicht zur Gesamtkapazität gezählt. Der Monitor verwendet diese Gesamtkapazität auch für Verlaufsdaten und Festplattenwarnungen.';

  @override
  String spentTime(String time) {
    return 'Benötigte Zeit: $time';
  }

  @override
  String get sshConfigFound =>
      'Auf dem System wurde eine SSH-Konfiguration gefunden.';

  @override
  String get sshConfigImport => 'SSH-Konfiguration importieren';

  @override
  String get sshConfigImportPermission =>
      'Darf ~/.ssh/config gelesen und die darin enthaltenen Servereinstellungen automatisch importiert werden?';

  @override
  String get sshConfigImportTip =>
      'Bei der ersten Server-Erstellung zum Lesen von ~/.ssh/config auffordern';

  @override
  String sshHostKeyChangedDesc(String serverName) {
    return 'Der SSH-Hostschlüssel von $serverName hat sich geändert. Stelle sicher, dass du diesem Server vertraust, bevor du die Verbindung fortsetzt.';
  }

  @override
  String get sshHostKeyType => 'SSH-Hostschlüsseltyp';

  @override
  String get sshKnownHostKeys => 'Bekannte Hosts';

  @override
  String get sshKnownHostKeysTip =>
      'Die Host-Schlüssel, die diese App akzeptiert hat';

  @override
  String sshHostKeyNewDesc(String serverName) {
    return 'Ein neuer SSH-Hostschlüssel von $serverName ist eingegangen. Prüfe den Fingerabdruck, bevor du dem Schlüssel vertraust.';
  }

  @override
  String sshHostKeyStoredFingerprint(String fingerprint) {
    return 'Gespeicherter Fingerabdruck: $fingerprint';
  }

  @override
  String get sshVerificationCode => 'Bestätigungscode';

  @override
  String get sshConfigManualSelect =>
      'Möchten Sie die SSH-Konfigurationsdatei manuell auswählen?';

  @override
  String get sshConfigPermissionDenied =>
      'Aufgrund der macOS-Berechtigungen kann nicht auf die SSH-Konfigurationsdatei zugegriffen werden.';

  @override
  String get sshTermHelp =>
      'Wenn das Terminal scrollbar ist, kann durch horizontales Ziehen Text ausgewählt werden. Durch Klicken auf die Tastentaste wird die Tastatur ein- oder ausgeschaltet. Das Dateisymbol öffnet den aktuellen Pfad SFTP. Die Zwischenablage-Schaltfläche kopiert den Inhalt, wenn Text ausgewählt ist, und fügt Inhalte aus der Zwischenablage in das Terminal ein, wenn kein Text ausgewählt ist und Inhalte in der Zwischenablage vorhanden sind. Das Codesymbol fügt Code-Schnipsel ins Terminal ein und führt sie aus.';

  @override
  String get sshVirtualKeyAutoOff =>
      'Automatische Umschaltung der virtuellen Tasten';

  @override
  String get supportFmtArgs =>
      'Die folgenden Formatierungsparameter werden unterstützt:';

  @override
  String get suspendTip =>
      'Die Funktion „suspend“ benötigt Root-Rechte und systemd.';

  @override
  String switchTo(String val) {
    return 'Wechseln zu $val';
  }

  @override
  String get syncedData => 'Synchronisierte Daten';

  @override
  String get syncSecrets => 'Sudo-Passwörter und API-Schlüssel';

  @override
  String get keyPassphrases => 'Schlüssel-Passphrasen';

  @override
  String get syncFiles => 'Schriften, Bilder und Skills';

  @override
  String get syncRemoteTooNew =>
      'Die synchronisierten Daten stammen von einer neueren ServerBox-Version. Bitte aktualisiere die App, um weiter zu synchronisieren.';

  @override
  String get syncPasswordMismatch =>
      'Die synchronisierten Daten sind mit einem anderen Backup-Passwort verschlüsselt. Bitte gib das Backup-Passwort deiner anderen Geräte ein.';

  @override
  String get syncUnreachable =>
      'Verbindung zum Synchronisierungsdienst fehlgeschlagen. Bitte prüfe deine Netzwerkverbindung und versuche es erneut.';

  @override
  String get termFontSizeTip =>
      'Diese Einstellung beeinflusst die Größe des Terminals (Breite und Höhe). Sie können die Terminalseite zoomen, um die Schriftgröße der aktuellen Sitzung anzupassen.';

  @override
  String get textScalerTip =>
      '1.0 => 100% (Originalgröße), funktioniert nur auf der Serverseite Teil der Schrift, nicht empfohlen zu ändern.';

  @override
  String get times => 'x';

  @override
  String get trySudo => 'Versuche es mit sudo';

  @override
  String get sudoPromptNotFound =>
      'Aktuell wird kein sudo-Passwort-Prompt angezeigt.';

  @override
  String get updateServerStatusInterval =>
      'Aktualisierungsintervall des Serverstatus';

  @override
  String get useNoPwd => 'Kein Passwort verwenden';

  @override
  String get usePodmanByDefault => 'Standardmäßige Verwendung von Podman';

  @override
  String get priority => 'Priorität';

  @override
  String get used => 'Gebraucht';

  @override
  String get viewDetails => 'Details anzeigen';

  @override
  String get virtKeyHelpIME => 'Tastatur ein-/ausschalten';

  @override
  String get virtKeyHelpSFTP => 'Aktuelles Verzeichnis in SFTP öffnen.';

  @override
  String get virtKeyHelpSnippet =>
      'Ein Snippet auswählen und in diesem Terminal ausführen.';

  @override
  String get virtKeyHelpTmux =>
      'Zwischen tmux-Sessions und -Fenstern wechseln.';

  @override
  String get virtKeyIntroActions => 'Kurzbefehle';

  @override
  String get virtKeyIntroActionsTip =>
      'Diese Tasten geben nichts ein, sondern öffnen etwas. Halte eine gedrückt, um zu lesen, was sie tut.';

  @override
  String get virtKeyIntroCustomizeTip =>
      'In den Terminal-Einstellungen lässt sich die Reihenfolge ändern, mehr einschalten (Dateien, sudo, F1–F12 …) oder ausblenden, was du nie brauchst.';

  @override
  String get virtKeyIntroModifiers => 'Modifikatoren';

  @override
  String get virtKeyIntroModifiersTip =>
      'Tippe eine an, um sie scharfzuschalten, und dann einen Buchstaben auf der Tastatur. Sie gilt für genau diese eine Taste.';

  @override
  String get virtKeyIntroNav => 'Navigation';

  @override
  String get virtKeyIntroNavTip =>
      'Diese Tasten bewegen den Cursor. Halte eine Pfeiltaste gedrückt, um sie zu wiederholen.';

  @override
  String get virtKeyIntroSelect =>
      'Solange das Terminal etwas zu scrollen hat, wählt seitliches Ziehen Text aus.';

  @override
  String get virtKeyRows => 'Gleichzeitig sichtbare Zeilen';

  @override
  String get virtKeyRowsTip =>
      'Der Rest liegt auf einer eigenen Seite, die zur Seite gewischt wird.';

  @override
  String get waitConnection =>
      'Bitte warte, bis die Verbindung hergestellt wurde.';

  @override
  String get wakeLock => 'Wach halten';

  @override
  String get watchNotPaired => 'Keine gekoppelte Apple Watch';

  @override
  String get webdavSettingEmpty => 'Webdav-Einstellungen sind leer';

  @override
  String get whenOpenApp => 'Beim Öffnen der App';

  @override
  String get wolTip =>
      'Nach der Konfiguration von WOL (Wake-on-LAN) wird jedes Mal, wenn der Server verbunden wird, eine WOL-Anfrage gesendet.';

  @override
  String get write => 'Schreiben';

  @override
  String get writeScriptFailTip =>
      'Das Schreiben des Skripts ist fehlgeschlagen, möglicherweise aufgrund fehlender Berechtigungen oder das Verzeichnis existiert nicht.';

  @override
  String get sshPasswordChangeRequiredTip =>
      'Das Passwort ist abgelaufen. Öffne das Terminal, um es zu ändern, und aktualisiere anschließend das gespeicherte Passwort.';

  @override
  String get writeScriptTip =>
      'Gilt nur für über SSH verbundene Server: Nach der Verbindung wird ein Skript in `~/.config/server_box` \n | `/tmp/server_box` geschrieben, um den Systemstatus zu überwachen. Sie können den Skriptinhalt überprüfen.';

  @override
  String get menuGitHubRepository => 'GitHub-Repository';

  @override
  String get podmanDockerEmulationDetected =>
      'Podman Docker-Emulation erkannt. Bitte wechseln Sie in den Einstellungen zu Podman.';

  @override
  String get betaTip =>
      'Diese Funktion befindet sich noch in der Beta-Phase. Für die Funktionsfähigkeit wird nicht garantiert.';

  @override
  String get portForward_startPrompt =>
      'Füge eine Portweiterleitungsregel hinzu, um zu beginnen';

  @override
  String get portForward_localHost => 'Lokaler Host';

  @override
  String get portForward_localPort => 'Lokaler Port';

  @override
  String get portForward_remoteHost => 'Entfernter Host';

  @override
  String get portForward_remotePort => 'Entfernter Port';

  @override
  String portForward_deleteConfirmFmt(String name) {
    return '$name löschen?';
  }

  @override
  String get sponsor => 'Sponsor';

  @override
  String get sortByJoinTime => 'Nach Hinzufügedatum';

  @override
  String get tmuxAutoAttach => 'tmux automatisch verbinden';

  @override
  String get tmuxAuto => 'tmux automatisch';

  @override
  String get tmuxAutoTip =>
      'Beim Verbinden über SSH tmux automatisch starten oder anhängen';

  @override
  String get tmuxSessionSelector => 'Sitzungsauswahl';

  @override
  String get tmuxSessionSelectorTip =>
      'Beim Verbinden die Sitzungsauswahl anzeigen';

  @override
  String get tmuxDefaultSessionName => 'Standard-Sitzungsname';

  @override
  String get tmuxSessionName => 'Sitzungsname';

  @override
  String get tmuxNewSession => 'Neue Sitzung';

  @override
  String get tmuxNewWindow => 'Neues Fenster';

  @override
  String get tmuxNoWindowsFound => 'Keine Fenster gefunden';

  @override
  String tmuxWindowCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Fenster',
      one: '1 Fenster',
    );
    return '$_temp0';
  }

  @override
  String get tmuxAttached => 'Verbunden';

  @override
  String get tmuxSkip => 'Überspringen';

  @override
  String get tmuxNotAvailable => 'tmux ist nicht verfügbar';

  @override
  String containerSegmentsMismatch(int count) {
    return 'Unerwartete Anzahl von Segmenten in der Containerantwort: $count';
  }

  @override
  String get containerOperationInProgress =>
      'Ein anderer Container-Vorgang wird bereits ausgeführt';

  @override
  String processCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Prozesse',
      one: '1 Prozess',
    );
    return '$_temp0';
  }

  @override
  String get processParseUnsupportedOutput =>
      'Das Format der Prozessliste wird nicht unterstützt.';

  @override
  String get processParseInvalidRows =>
      'Einige Prozesseinträge konnten nicht gelesen werden.';

  @override
  String get processParseInvalidWindowsJson =>
      'Die Windows-Prozessantwort konnte nicht gelesen werden.';

  @override
  String get processParseInvalidWindowsRows =>
      'Einige Windows-Prozesseinträge konnten nicht gelesen werden.';

  @override
  String get processKillTargetChanged =>
      'Der Prozess wurde geändert oder beendet. Aktualisieren Sie die Liste und versuchen Sie es erneut.';

  @override
  String get processSearchHint => 'Name, Benutzer oder PID';

  @override
  String processShowKernelThreads(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Kernel-Threads anzeigen',
      one: '1 Kernel-Thread anzeigen',
    );
    return '$_temp0';
  }

  @override
  String get processForceKill => 'Hart beenden';

  @override
  String get processStarted => 'Gestartet';

  @override
  String get processThreads => 'Threads';

  @override
  String get watchServers => 'Server auf der Watch';

  @override
  String get watchServersTip =>
      'Die Uhr holt die Daten selbst vom Monitor, daher sind nur Server mit dem Monitor wählbar.';

  @override
  String get watchNoMonitorServer =>
      'Für keinen Server ist der Monitor eingerichtet.';

  @override
  String get legacyStatusGoneTitle => 'Status-URLs funktionieren nicht mehr';

  @override
  String get legacyStatusGoneBody =>
      'Die Watch-App und die Home-Widgets lasen eine von Hand eingetragene `/status`-Adresse. Dieser Endpunkt ist entfallen: Er konnte nur aktuelle Werte als Text liefern, weshalb dort nie ein Diagramm möglich war.\n\nSie lesen jetzt die authentifizierte API des Monitors, zeichnen Verläufe und halten sich selbst mit der App im Einklang. Den Server einmal in der App einrichten, und jede Watch und jedes Widget übernimmt ihn.';

  @override
  String get services => 'Dienste';

  @override
  String get status => 'Status';

  @override
  String get enable => 'Aktivieren';

  @override
  String get disable => 'Deaktivieren';

  @override
  String get starting => 'Wird gestartet';

  @override
  String get stopping => 'Wird gestoppt';

  @override
  String get serviceManagerUnsupported => 'Nicht unterstützter Dienstmanager';

  @override
  String get serviceManagerUnsupportedTip =>
      'Dieser Server verwendet einen Dienstmanager, den ServerBox noch nicht unterstützt. Unterstützt werden systemd, procd und OpenRC.';

  @override
  String serviceManagerFmt(String manager) {
    return 'Verwaltet von $manager';
  }

  @override
  String get serviceListFailed => 'Dienste konnten nicht aufgelistet werden';

  @override
  String get serviceDetailsUnavailable =>
      'Einige Dienstdetails sind nicht verfügbar';

  @override
  String get serviceDetailsUnavailableTip =>
      'Die Dienstliste kann verwendet werden, aber der Manager hat nicht alle Status- oder Autostartinformationen geliefert.';

  @override
  String get systemdUserScopeMissing =>
      'Benutzer-Units werden nicht aufgelistet';

  @override
  String get systemdUserScopeMissingTip =>
      'Dieses Konto hat auf dem Server keinen Benutzer-Sitzungsbus, daher werden nur System-Units angezeigt.';

  @override
  String get serviceSearchHint => 'Unit-Name';

  @override
  String get serviceNeedsAttention => 'Aufmerksamkeit erforderlich';

  @override
  String serviceOtherUnits(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count weitere Units',
      one: '1 weitere Unit',
    );
    return '$_temp0';
  }

  @override
  String get serviceUnit => 'Einheit';

  @override
  String get serviceUnitType => 'Typ';

  @override
  String get serviceScope => 'Bereich';

  @override
  String get serviceStartup => 'Autostart';

  @override
  String serviceUpFor(String duration) {
    return 'Seit $duration in Betrieb';
  }

  @override
  String serviceDownFor(String duration) {
    return 'Seit $duration gestoppt';
  }

  @override
  String serviceNextIn(String duration) {
    return 'Nächste Ausführung in $duration';
  }

  @override
  String serviceStoppedAgo(String duration) {
    return 'Vor $duration beendet';
  }

  @override
  String serviceExitStatus(int code) {
    return 'Exit-Status $code';
  }

  @override
  String get serviceFullJournal => 'Vollständiges Journal';

  @override
  String get serviceUnitFile => 'Unit-Datei';

  @override
  String serviceJournalRecent(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Letzte $count Zeilen',
      one: 'Letzte Zeile',
    );
    return '$_temp0';
  }

  @override
  String get serviceJournalUnreadable =>
      'Dieses Konto kann das Journal nicht lesen';

  @override
  String get serverUnreachable =>
      'Auf diesem Server konnte kein Befehl ausgeführt werden';

  @override
  String get containerNoRuntime => 'Keine Container-Laufzeitumgebung vorhanden';

  @override
  String get containerNoRuntimeTip =>
      'Weder `docker` noch `podman` hat auf diesem Rechner geantwortet. Falls eines davon für ein anderes Konto installiert ist, aktiviere „Versuche es mit sudo“ in den Einstellungen.';

  @override
  String get containerUnreadable =>
      'Die Container-Laufzeitumgebung hat in einem unerwarteten Format geantwortet';

  @override
  String get power => 'Energie';

  @override
  String get fan => 'Lüfter';

  @override
  String get clockSpeed => 'Takt';

  @override
  String get vendor => 'Hersteller';

  @override
  String get continueInTerminal => 'Im Terminal fortfahren';

  @override
  String get askAiRiskUnknown => 'Nicht eingestuft';

  @override
  String get agentLocalExec => 'Befehle auf diesem Gerät ausführen';

  @override
  String get agentLocalExecTip =>
      'Lässt den Agent auf dem Rechner arbeiten, auf dem ServerBox läuft. Seine Befehle richten sich nach dem Berechtigungsmodus';

  @override
  String get agentLocalExecRootfsTip =>
      'Lässt den Agent lokal arbeiten, begrenzt auf den von ServerBox installierten Linux-Container';

  @override
  String get agentRedact => 'Geheimnisse vor dem Senden ausblenden';

  @override
  String macDmgImportedPartly(String path) {
    return 'Die Daten der zuvor installierten Version wurden importiert. Heruntergeladene Dateien sind unter $path geblieben.';
  }

  @override
  String get bmcAccount => 'Konto';

  @override
  String get bmcAccountUnset =>
      'Keins ausgewählt – tippe, um eines zu wählen oder anzulegen';

  @override
  String bmcAccountShared(int count) {
    return 'Von $count Servern verwendet';
  }

  @override
  String get bmcAccounts => 'BMC-Konten';

  @override
  String get bmcAccountSharedTip => 'Eine Änderung hier gilt für alle davon.';

  @override
  String bmcAccountInUse(int count) {
    return '$count Server nutzen es. Sie behalten ihre Adresse und verlieren das Konto.';
  }

  @override
  String get bmcStaleWrite =>
      'Der BMC hat sich während des Schreibens geändert. Bitte erneut versuchen.';

  @override
  String get bmcWriteInProgress =>
      'Ein anderer BMC-Schreibvorgang läuft bereits.';

  @override
  String get privacyBlur => 'Datenschutz im Hintergrund';

  @override
  String get privacyBlurTip => 'App-Inhalt in der App-Übersicht verbergen';

  @override
  String get floatReturnToTab => 'Zum Tab zurück';

  @override
  String get termInFloatWindow => 'Dieses Terminal ist im schwebenden Fenster';

  @override
  String get globeEnabledTip =>
      'Server auf einem Globus zeichnen, dort wo ihre Adressen liegen. Aus entfernt die Schaltfläche und beendet jede Abfrage.';

  @override
  String get geoShardsConsentAttribution =>
      'IP-Geolokalisierung von [DB-IP](https://db-ip.com), CC BY 4.0.';

  @override
  String get geoMissPrivate => 'Private Adresse';

  @override
  String get geoMissNoData => 'Keine Standortdaten';

  @override
  String get globeGuide =>
      'Hier tippen, um die Server auf einem Globus dort zu sehen, wo ihre Adressen liegen.';

  @override
  String get publicIp => 'Öffentliche IP';

  @override
  String get geoData => 'Daten auf Stadtebene';

  @override
  String get geoDataTip =>
      'Nach dem Download verwenden alle Standortabfragen die auf diesem Gerät gespeicherten Daten. Weder Serveradressen noch Abfrageaktivitäten werden an den Download-Dienst übertragen.';

  @override
  String get geoDataMissing => 'Nicht heruntergeladen';

  @override
  String get geoDataUnreachable => 'Die Daten konnten nicht geholt werden.';

  @override
  String get geoDataRemoveFailed => 'Die Daten konnten nicht gelöscht werden.';

  @override
  String geoDataCurrent(String month) {
    return '$month ist bereits installiert.';
  }

  @override
  String geoDataConsent(String download, String disk) {
    return '**Download: $download · Gerätespeicher: $disk.** Der vollständige Datensatz wird auf diesem Gerät gespeichert; alle späteren Standortabfragen erfolgen lokal. Weder Serveradressen noch Abfrageaktivitäten werden an den Download-Dienst übertragen.\n\nMonatlich aktualisiert. Eine neuere Version ersetzt die installierten Daten, ohne eine zusätzliche Kopie zu behalten. Sie können die Daten jederzeit löschen.';
  }

  @override
  String get benchmark => 'Benchmark';

  @override
  String get benchmarkNoRuns => 'Noch keine Benchmarks.';

  @override
  String get benchmarkRunning => 'Benchmark läuft';

  @override
  String get benchmarkStartFailed => 'Benchmark konnte nicht gestartet werden';

  @override
  String get benchmarkCancelConfirm =>
      'Diesen Benchmark beenden? Alle bisherigen Messergebnisse gehen verloren.';

  @override
  String get benchmarkDeleteConfirm => 'Dieses Benchmark-Ergebnis löschen?';

  @override
  String get benchmarkNothingSelected =>
      'Alle Testphasen sind deaktiviert. Es werden nur Systeminformationen erfasst; dies dauert wenige Sekunden.';

  @override
  String get benchmarkDiskTip =>
      'fio mit vier Blockgrößen; etwa 3 Minuten. Schreibt eine 2-GB-Testdatei in das Arbeitsverzeichnis und benötigt entsprechend viel freien Speicherplatz.';

  @override
  String get benchmarkNetworkTip =>
      'iperf3 gegen öffentliche Server; etwa 4 Minuten.';

  @override
  String get benchmarkReducedNetwork => 'Weniger Standorte';

  @override
  String benchmarkReducedNetworkTip(String full, String reduced) {
    return 'Drei statt sieben Standorte. Der Datenverkehr sinkt von etwa $full auf $reduced.';
  }

  @override
  String get benchmarkCpuTip =>
      'Lädt Geekbench, ein proprietäres Programm, herunter und veröffentlicht das Ergebnis auf einer öffentlichen Seite bei geekbench.com – einschließlich CPU-Modell, Kernanzahl und Arbeitsspeicher.';

  @override
  String get benchmarkIpInfoTip =>
      'Sendet die öffentliche Adresse dieses Servers über unverschlüsseltes HTTP an ip-api.com.';

  @override
  String get benchmarkIpInfo => 'IP-Inhaber ermitteln';

  @override
  String get benchmarkPreferBin => 'fio und iperf3 herunterladen';

  @override
  String get benchmarkPreferBinTip =>
      'Lädt die Programme von GitHub herunter, statt die Pakete des Hosts zu verwenden. Nur aktivieren, wenn keines der beiden Programme auf dem Host installiert ist.';

  @override
  String get benchmarkWorkDir => 'Arbeitsverzeichnis';

  @override
  String get benchmarkWorkDirTip =>
      'Legt fest, welches Dateisystem der Datenträgertest misst. Leer bedeutet das Home-Verzeichnis des Anmeldekontos.';

  @override
  String get benchmarkAdvanced => 'Erweitert';

  @override
  String get benchmarkCompare => 'Vergleichen';

  @override
  String get benchmarkRerun => 'Erneut ausführen';

  @override
  String get benchmarkThroughput => 'Durchsatz';

  @override
  String get benchmarkBlockSize => 'Block';

  @override
  String get benchmarkPeakDisk => 'Spitzendurchsatz';

  @override
  String get benchmarkBestDown => 'Bester Download';

  @override
  String get benchmarkPublicBadge => 'Öffentlich auf geekbench.com';

  @override
  String get benchmarkPlainHttpBadge => 'Unverschlüsseltes HTTP';

  @override
  String get benchmarkPublic => 'Öffentlich';

  @override
  String get benchmarkCopySummary => 'Markdown-Zusammenfassung';

  @override
  String get benchmarkCopyJson => 'Rohes JSON';

  @override
  String get benchmarkFilterIssues => 'Probleme';

  @override
  String get benchmarkPickCompare => 'Lauf zum Vergleichen wählen';

  @override
  String get benchmarkNoComparable =>
      'Für einen Vergleich sind mindestens zwei abgeschlossene Läufe nötig.';

  @override
  String benchmarkEstimatedTime(int minutes) {
    return 'Etwa $minutes Min.';
  }

  @override
  String benchmarkEstimatedTraffic(String size) {
    return 'Etwa $size Datenverkehr';
  }

  @override
  String get benchmarkPhaseSystem => 'Systeminformationen werden gelesen';

  @override
  String get benchmarkPhaseDisk => 'Datenträger wird getestet';

  @override
  String get benchmarkPhaseNetwork => 'Netzwerk wird getestet';

  @override
  String get benchmarkPhaseCpu => 'CPU wird getestet';

  @override
  String get benchmarkPhaseDone => 'Abschluss';

  @override
  String get benchmarkResultUnreadable =>
      'Dieses Ergebnis konnte nicht als JSON gelesen werden. Der Rohtext steht unten.';

  @override
  String get benchmarkViewOnGeekbench => 'Auf Geekbench ansehen';

  @override
  String get benchmarkSingleCore => 'Einzelkern';

  @override
  String get benchmarkMultiCore => 'Mehrkern';

  @override
  String get benchmarkIops => 'IOPS';

  @override
  String get benchmarkSend => 'Upload';

  @override
  String get benchmarkRecv => 'Download';

  @override
  String get benchmarkLatency => 'Latenz';

  @override
  String get benchmarkVirt => 'Virtualisierung';

  @override
  String get benchmarkRawLog => 'Ausführungsprotokoll';

  @override
  String benchmarkUpstream(String version) {
    return 'Bereitgestellt von Yet Another Bench Script ($version)';
  }

  @override
  String get benchmarkPhaseStarting => 'Wird gestartet';

  @override
  String get benchmarkNoOutputYet =>
      'Noch keine Ausgabe. Vor der ersten Zeile prüft YABS, ob google.com und icanhazip.com erreichbar sind. In Netzwerken, die eine der beiden Websites blockieren, kann dies mehrere Minuten dauern.';

  @override
  String get tagsEmptyTip =>
      'Noch keine Tags. Füge beim Bearbeiten eines Servers einen hinzu, dann erscheint er hier.';

  @override
  String get benchmarkNoServers =>
      'Füge zuerst einen Server hinzu und kehre dann zurück, um ihn zu benchmarken.';

  @override
  String get schemaTooNewTitle => 'Diese Daten sind neuer als die App';

  @override
  String schemaTooNewBody(int stored, int supported) {
    return 'Die Daten wurden von einer neueren Version von ServerBox geschrieben (Speicherversion v$stored); diese Version kann bis v$supported lesen. Es wurde nichts geändert.';
  }

  @override
  String get schemaTooNewReinstall =>
      'Installiere die neuere Version erneut, dann werden alle Daten wie zuvor geöffnet.';

  @override
  String get schemaTooNewPwdRepeat => 'Passwort wiederholen';

  @override
  String get schemaTooNewPwdMismatch => 'Die Passwörter stimmen nicht überein';

  @override
  String get schemaTooNewWipe => 'Alle Daten löschen';

  @override
  String get schemaTooNewWipeConfirm =>
      'Alle Server, Schlüssel, Snippets und Einstellungen auf diesem Gerät werden gelöscht. Das kann nicht rückgängig gemacht werden. Eine hier exportierte Sicherung wäre die einzige verbleibende Kopie.';

  @override
  String get schemaTooNewWipeDone =>
      'Daten gelöscht. Öffne die App erneut, um neu zu beginnen.';

  @override
  String get schemaTooNewWipeFailed =>
      'Ein Teil der Daten konnte nicht gelöscht werden, und diese Version kann die verbleibenden Daten weiterhin nicht öffnen. Installiere die neuere Version erneut, um darauf zuzugreifen.';

  @override
  String get systemUsers => 'Benutzer';

  @override
  String get userManagerLinuxOnly =>
      'Die Systembenutzerverwaltung unterstützt derzeit nur Linux-Server.';

  @override
  String get userRegularAccount => 'Regulär';

  @override
  String get userCurrentAccount => 'Aktuelles Konto';

  @override
  String get userSystemAccount => 'Systemkonto';

  @override
  String get userUid => 'UID';

  @override
  String get userLoginStatus => 'Status';

  @override
  String get userLoginEnabled => 'Anmeldung aktiviert';

  @override
  String get userDetailAccount => 'Konto';

  @override
  String get userDetailSecurity => 'Sicherheit';

  @override
  String get userSshKeys => 'SSH-Schlüssel';

  @override
  String get userExpires => 'Läuft ab';

  @override
  String get userNever => 'Nie';

  @override
  String get userPasswordSet => 'Gesetzt';

  @override
  String get userPasswordLocked => 'Gesperrt';

  @override
  String get userPasswordNone => 'Keines';

  @override
  String get userSuperuser => 'Superbenutzer';

  @override
  String get userOpenShell => 'Shell öffnen';

  @override
  String get userRootChangesWarning =>
      'Änderungen an root gelten sofort für alle Sitzungen.';

  @override
  String get userComment => 'Kommentar';

  @override
  String get userPrimaryGroup => 'Primäre Gruppe';

  @override
  String get userSupplementaryGroups => 'Zusätzliche Gruppen';

  @override
  String get userLoginShell => 'Anmelde-Shell';

  @override
  String get userCreateHome => 'Home-Verzeichnis erstellen';

  @override
  String get userMoveHome =>
      'Vorhandenes Home-Verzeichnis beim Ändern des Pfads verschieben';

  @override
  String get userRemoveHome => 'Home-Verzeichnis entfernen';

  @override
  String get userPasswordCreateTip =>
      'Lass das Passwort leer, um ein Konto mit gesperrter Passwortanmeldung zu erstellen.';

  @override
  String get userPasswordEditTip =>
      'Lass das Passwort leer, um das vorhandene Passwort beizubehalten.';

  @override
  String funcUnavailableFmt(String func) {
    return '$func ist über die Verbindung dieses Servers nicht verfügbar.';
  }

  @override
  String get rangeLive => 'Sofort aktiv';

  @override
  String get diskIo => 'Datenträger-E/A';

  @override
  String get peak => 'Spitze';

  @override
  String get hardware => 'Hardware';

  @override
  String get cores => 'Kerne';

  @override
  String get historyNoStored =>
      'Nur der Monitor speichert Verlaufsdaten. Bei dieser Verbindung zeigt die App nur, was sie seit dem Verbindungsaufbau erfasst hat.';

  @override
  String get noHistoryYet => 'Noch nichts gemessen';

  @override
  String get noData => 'keine Daten';

  @override
  String get from => 'Von';

  @override
  String get to => 'Bis';

  @override
  String get beyondRetention =>
      'Außerhalb des von diesem Monitor gespeicherten Zeitraums';

  @override
  String agentRetentionFmt(String kept) {
    return 'Monitor speichert Daten für $kept';
  }

  @override
  String get agentServerTools => 'Server-Werkzeuge';

  @override
  String get agentServerToolsTip =>
      'Befehle auf Servern ausführen, Dateien lesen und schreiben, per SSH andere Hosts erreichen und die eigenen Funktionen von ServerBox nutzen.';

  @override
  String get agentTerminalTools => 'Terminal';

  @override
  String get agentTerminalToolsTip =>
      'In einer Terminal-Sitzung den Bildschirminhalt lesen und Befehle auf dem zugehörigen Server ausführen.';

  @override
  String get agentToolTerminalScreen => 'Bildschirm lesen';

  @override
  String get agentProviders => 'Anbieter';

  @override
  String get agentProvidersTip =>
      'API-Schlüssel, Modelle und das Modell für neue Chats';

  @override
  String get agentToolsTip => 'Was der Agent nutzen darf, und seine MCP-Server';

  @override
  String get agentSnippetToolsTip =>
      'Code-Snippets auflisten, hinzufügen, bearbeiten und löschen.';

  @override
  String get agentVirtToolsTip =>
      'Die VMs und Container lesen, die der Tab Virtualisierung geladen hat.';

  @override
  String get agentBenchmarkToolsTip =>
      'Benchmark-Ergebnisse lesen; mit deiner Zustimmung einen Benchmark starten oder stoppen.';

  @override
  String get agentRemoteDesktopToolsTip =>
      'Remotedesktop-Profile auflisten; mit deiner Zustimmung verbinden oder trennen.';

  @override
  String get agentSkills => 'Skills';

  @override
  String get agentSkillsTip =>
      'Anleitungen für bestimmte Aufgaben, von GitHub oder einem Link installiert';

  @override
  String get agentPermissions => 'Berechtigungen';

  @override
  String get agentEmptyHint => 'Aktionen auf dem Server ausführen.';

  @override
  String get agentTerminalEmptyHint =>
      'Den Inhalt des aktuellen Terminals lesen und darin Befehle ausführen.';

  @override
  String oldestSampleFmt(String time) {
    return 'älteste Messung $time';
  }

  @override
  String get rangeEndsBeforeItStarts =>
      'Das Ende des Bereichs muss nach seinem Anfang liegen.';

  @override
  String get samples => 'Messungen';

  @override
  String get unavailable => 'nicht verfügbar';

  @override
  String get metricUnavailableTip =>
      'Der Rest dieser Seite ist nicht betroffen. Prüfen Sie den zugehörigen Befehl auf dem Host.';

  @override
  String get waitingFirstSample => 'Warten auf die erste Messung';

  @override
  String atTimeFmt(String time) {
    return 'um $time';
  }

  @override
  String get stored => 'gespeichert';

  @override
  String lastSampleFmt(String ago) {
    return 'Letzte Messung: $ago';
  }

  @override
  String staleSinceFmt(String ago, String time) {
    return 'Alles darunter stammt von $time, $ago.';
  }

  @override
  String noDataBeforeFmt(String time) {
    return 'keine Daten vor $time';
  }

  @override
  String loadingRangeFmt(String range) {
    return '$range wird geladen…';
  }

  @override
  String noStoredHistoryFor(String metric) {
    return 'Kein gespeicherter Verlauf für $metric';
  }

  @override
  String devicesFmt(int count) {
    return '$count Geräte';
  }

  @override
  String devicesBusiestFmt(int count, String name) {
    return '$count Geräte · $name am stärksten ausgelastet';
  }

  @override
  String devicesPlottedFmt(int plotted, int total) {
    return '$plotted von $total Geräten';
  }

  @override
  String sensorsHottestFmt(int count, String name) {
    return '$count Sensoren · $name am heißesten';
  }

  @override
  String get oneDeviceAtLeast => 'Mindestens ein Gerät bleibt im Diagramm.';

  @override
  String showAllFmt(int count) {
    return 'Alle $count anzeigen';
  }

  @override
  String shownOfFmt(int shown, int total, String what) {
    return '$shown von $total $what';
  }

  @override
  String countOfFmt(int count, String what) {
    return '$count $what';
  }

  @override
  String get filesystems => 'Dateisysteme';

  @override
  String get blockDevices => 'Blockgeräte';

  @override
  String get notMounted => 'Nicht eingehängt';

  @override
  String get unitDevices => 'Geräten';

  @override
  String get unitBatteries => 'Akkus';

  @override
  String get unitCommands => 'Befehlen';

  @override
  String get hottest => 'am heißesten';

  @override
  String get oldest => 'am ältesten';

  @override
  String get notApplicable => 'nicht zutreffend';

  @override
  String get attributes => 'Attribute';

  @override
  String get powerOnHours => 'Betriebsstunden';

  @override
  String get powerCycles => 'Einschaltvorgänge';

  @override
  String get lifeLeft => 'Restlebensdauer';

  @override
  String get lifetimeWrite => 'Gesamt geschrieben';

  @override
  String get lifetimeRead => 'Gesamt gelesen';

  @override
  String get averageErase => 'Durchschnittliche Löschungen';

  @override
  String get unsafeShutdowns => 'Unsaubere Abschaltungen';

  @override
  String get diskAllPassed => 'alle PASSED';

  @override
  String diskWarningFmt(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Warnungen',
      one: '1 Warnung',
    );
    return '$_temp0';
  }

  @override
  String diskWrongOfFmt(int total, int wrong) {
    return '$wrong von $total Geräten';
  }

  @override
  String get diskSmartSortedTip => 'Schlechteste zuerst';

  @override
  String readAgoFmt(String ago) {
    return 'gelesen $ago';
  }

  @override
  String processesFmt(int count) {
    return '$count Prozesse';
  }

  @override
  String diskFailingFmt(int count) {
    return '$count fehlerhaft';
  }

  @override
  String get diskSmartOpenTip => 'Für die Attribute antippen';

  @override
  String get cycle => 'Zyklen';

  @override
  String get window => 'Zeitfenster';

  @override
  String ofFmt(String total) {
    return 'von $total';
  }

  @override
  String get serverDetailCards => 'Karten der Detailseite';

  @override
  String get connection => 'Verbindung';

  @override
  String get transportNoneOn =>
      'Beide sind aus — dieser Server kann nicht verbunden werden.';

  @override
  String get thisDevice => 'Dieses Gerät';

  @override
  String get localServerTip =>
      'Liest dieses Gerät direkt aus, indem das Statusskript hier ausgeführt wird. SSH und Monitor werden nicht verwendet; ihre Einstellungen bleiben erhalten.';

  @override
  String get localServerUnsupported =>
      'Auf dieser Plattform kann dieses Gerät nicht als Server gelesen werden. Linux, Windows und die macOS-DMG-Version unterstützen es.';

  @override
  String get transportSectionOff =>
      'Aus. Die Felder darunter bleiben erhalten, bis Sie es wieder einschalten.';

  @override
  String get monitorAgent => 'Monitor';

  @override
  String get plainHttpEditTip =>
      'Zugangsdaten und Messwerte gehen unverschlüsselt über das Netz. Beschränken Sie das auf ein LAN oder eine Tailscale-Adresse, oder stellen Sie den Monitor hinter TLS.';

  @override
  String get behaviour => 'Verhalten';

  @override
  String get optional => 'Optional';

  @override
  String get sshAdvanced => 'SSH erweitert';

  @override
  String get sshAdvancedTip =>
      'Dateiübertragung, Mosh, entfernter Pfad, Systemtyp';

  @override
  String get sshLegacyAlgorithms => 'Veraltete Algorithmen';

  @override
  String get appearanceAndPlace => 'Darstellung & Ort';

  @override
  String get appearanceAndPlaceTip => 'Logo, Koordinaten';

  @override
  String get statusCollection => 'Statuserfassung';

  @override
  String get statusCollectionTip =>
      'Welche Befehle laufen, eigene Befehle, welches Gerät gelesen wird';

  @override
  String get tagNewHint => 'Neuer Tag';

  @override
  String tagCreateFmt(String tag) {
    return '#$tag erstellen';
  }

  @override
  String get scheduledTasks => 'Geplante Aufgaben';

  @override
  String get scheduledTaskLinuxOnly =>
      'Die Verwaltung geplanter Aufgaben unterstützt derzeit nur Linux-Server.';

  @override
  String get scheduledTaskUnavailable =>
      'crontab ist auf diesem Server nicht verfügbar.';

  @override
  String get scheduledTaskPreserveTip =>
      'Kommentare, Umgebungsvariablen und nicht erkannte Zeilen in dieser crontab bleiben erhalten.';

  @override
  String get scheduledTaskSchedule => 'Zeitplan';

  @override
  String get scheduledTaskAdd => 'Aufgabe hinzufügen';

  @override
  String get scheduledTaskNextRun => 'Nächster Lauf';

  @override
  String scheduledTaskNextInFmt(String time) {
    return 'in $time';
  }

  @override
  String get scheduledTaskEnabled => 'Aktiviert';

  @override
  String get scheduledTaskCommentedOut => 'Auskommentiert';

  @override
  String scheduledTaskSummaryFmt(int enabled, int total) {
    String _temp0 = intl.Intl.pluralLogic(
      total,
      locale: localeName,
      other: '$total Aufgaben',
      one: '1 Aufgabe',
    );
    return '$_temp0 · $enabled aktiviert';
  }

  @override
  String get scheduledTaskFilterHint => 'Aufgaben filtern';

  @override
  String get scheduledTaskPreserved => 'Beibehaltene Zeilen';

  @override
  String get scheduledTaskRaw => 'Rohe crontab';

  @override
  String get scheduledTaskEnableNow => 'Jetzt aktivieren';

  @override
  String get scheduledTaskEnableNowTip =>
      'Wenn deaktiviert, wird die Zeile auskommentiert gespeichert.';

  @override
  String scheduledTaskEmptyFmt(String user) {
    return 'Keine geplanten Aufgaben für $user. Was hier hinzugefügt wird, wird in die crontab dieses Kontos geschrieben.';
  }

  @override
  String get scheduledTaskFieldMinute => 'Minute';

  @override
  String get scheduledTaskFieldHour => 'Stunde';

  @override
  String get scheduledTaskFieldDayOfMonth => 'Tag des Monats';

  @override
  String get scheduledTaskFieldMonth => 'Monat';

  @override
  String get scheduledTaskFieldDayOfWeek => 'Wochentag';

  @override
  String get cronErrScheduleEmpty => 'Ein Zeitplan ist erforderlich.';

  @override
  String get cronErrCommandEmpty => 'Ein Befehl ist erforderlich.';

  @override
  String get cronErrLineBreak =>
      'Eine crontab-Zeile darf keine Zeilenumbrüche enthalten.';

  @override
  String get cronErrMacro =>
      'Ein Makro besteht aus einem Wort, zum Beispiel @reboot.';

  @override
  String get cronErrFieldCount =>
      'Ein cron-Zeitplan hat fünf Felder oder ein Makro wie @reboot.';

  @override
  String get cronAtBoot => 'Beim Systemstart';

  @override
  String get cronEveryMin => 'Jede Minute';

  @override
  String cronEveryMinsFmt(int minutes) {
    return 'Alle $minutes Minuten';
  }

  @override
  String cronHourlyAtFmt(String minute) {
    return 'Stündlich in Minute $minute';
  }

  @override
  String cronEveryHoursFmt(int hours) {
    return 'Alle $hours Stunden';
  }

  @override
  String cronEveryHoursAtFmt(int hours, String minute) {
    return 'Alle $hours Stunden in Minute $minute';
  }

  @override
  String cronDailyAtFmt(String time) {
    return 'Täglich um $time';
  }

  @override
  String cronWeekdaysAtFmt(String time) {
    return 'Werktags um $time';
  }

  @override
  String cronWeekdayAtFmt(String day, String time) {
    return 'Jeden $day um $time';
  }

  @override
  String cronMonthlyAtFmt(int day, String time) {
    return 'Am $day. jedes Monats um $time';
  }

  @override
  String get monitorSettings => 'Monitor-Einstellungen';

  @override
  String get monitorAgentDefault => 'Monitor-Standard';

  @override
  String get monitorNeedsRestart =>
      'Wird nach einem Neustart des Monitors wirksam';

  @override
  String get monitorCollection => 'Erfassung';

  @override
  String get extendedInterval => 'Intervall der erweiterten Erfassung';

  @override
  String get idlePause => 'Pausieren, wenn kein Client abfragt';

  @override
  String get idlePauseTip =>
      'Die erweiterte Erfassung führt smartctl, sensors und amd-smi aus. Eine Pause ohne aktive Client-Abfrage verhindert, dass ein Datenträger für ungelesene Daten aufgeweckt wird.';

  @override
  String get idlePauseThreshold => 'Inaktiv nach';

  @override
  String get monitorAlerts => 'Warnungen';

  @override
  String get monitoringRules => 'Warnregeln';

  @override
  String get ruleMonitorType => 'Messwert';

  @override
  String get ruleThreshold => 'Schwellwert';

  @override
  String get ruleMatcher => 'Ziel';

  @override
  String get ruleTip =>
      'Messwert: cpu / memory / swap / disk / network / temperature. Ziel: cpu0 für einen Kern, used / free / avail für Speicher, rx / tx für Netzwerk; disk und temperature ignorieren dieses Feld. Schwellenwert: Vergleichsoperator und Wert, etwa >=80%, >=70c oder >10m/s.';

  @override
  String get pushChannels => 'Benachrichtigungskanäle';

  @override
  String get pushType => 'Typ';

  @override
  String get pushRate => 'Ratenbegrenzung';

  @override
  String get pushHeaders => 'Header';

  @override
  String get pushSecretSet => 'Im Monitor hinterlegt und ausgeblendet';

  @override
  String get pushSecretKeep => 'Leer lassen, um den Wert beizubehalten';

  @override
  String get pushTestTip =>
      'Sendet eine Benachrichtigung mit den hier angezeigten Einstellungen über diesen Kanal, unabhängig davon, ob sie gespeichert sind.';

  @override
  String get pushTestSent => 'Der Kanal hat die Benachrichtigung angenommen';

  @override
  String get pushTestFailed => 'Der Kanal hat die Benachrichtigung abgelehnt';

  @override
  String get pushTestMessage => 'Testbenachrichtigung von ServerBox Monitor';

  @override
  String get pushUnknownType =>
      'Dieser Monitor kann für diesen Kanaltyp keine Nachrichten senden. Deshalb werden die Einstellungen nicht angezeigt. Du kannst den Eintrag hier löschen oder in der config.toml des Monitors bearbeiten.';

  @override
  String get pushJsonInvalid => 'ist kein gültiges JSON';

  @override
  String get dataRetention => 'Datenaufbewahrung';

  @override
  String get dataRetentionTip =>
      'Wenn die Datenaufbewahrung ausgeschaltet ist, löscht der Monitor keine Daten und seine Datenbank wächst unbegrenzt.';

  @override
  String get retentionMetrics => 'Metriken aufbewahren';

  @override
  String get retentionAlerts => 'Warnungen aufbewahren';

  @override
  String get retentionCleanup => 'Bereinigungsintervall';

  @override
  String get retentionMaxDbSize => 'Maximale Datenbankgröße';

  @override
  String get corsOrigins => 'Zulässige CORS-Ursprünge';

  @override
  String get corsOriginsTip =>
      'Ursprünge, von denen ein Browser-Panel diesen Monitor aufrufen darf. Leer bedeutet, dass nur derselbe Ursprung zulässig ist.';

  @override
  String get monitorNoRemoteAccess =>
      'Dieser Monitor verweigert über unverschlüsseltes HTTP alles außer der Überwachung. Verbinden Sie sich über HTTPS oder erlauben Sie HTTP sowohl im Monitor als auch in dieser App.';

  @override
  String get monitorAgentTooOld =>
      'Dieser Monitor ist älter, als diese Version von ServerBox unterstützt. Aktualisieren Sie den Monitor auf dem Server.';

  @override
  String get monitorClientTooOld =>
      'Dieser Monitor unterstützt diese Version von ServerBox nicht mehr. Aktualisieren Sie die App.';

  @override
  String get alerts => 'Warnungen';

  @override
  String get online => 'online';

  @override
  String get densityCards => 'Karten';

  @override
  String get densityRows => 'Zeilen';

  @override
  String get densityGrid => 'Raster';

  @override
  String get statusLayoutStyle => 'Layout-Stil';

  @override
  String get layoutStyleBento => 'Bento';

  @override
  String get layoutStyleCrisp => 'Crisp';

  @override
  String get connect => 'Verbinden';

  @override
  String get disconnect => 'Trennen';

  @override
  String get searchServerTip =>
      'Sucht nach Namen und Adressen – den beiden Angaben, nach denen der Editor zuerst fragt.';

  @override
  String get addServerTip =>
      'Fülle eines aus, scanne einen QR-Code oder importiere eine Datei, die jemand geteilt hat.';

  @override
  String get move => 'Verschieben';

  @override
  String get moveToTop => 'Nach ganz oben';

  @override
  String get moveToBottom => 'Nach ganz unten';

  @override
  String get groupByTag => 'Nach Tag gruppieren';

  @override
  String get connecting => 'Verbinden…';

  @override
  String get authShort => 'Auth.';

  @override
  String get remoteDesktopFitToWindow => 'An Fenster anpassen';

  @override
  String get remoteDesktopActualSize => 'Tatsächliche Größe';

  @override
  String get remoteDesktopZoom => 'Vergrößerung';

  @override
  String get remoteDesktopViewOnly => 'Nur Ansicht';

  @override
  String get remoteDesktopDisableViewOnly => 'Nur Ansicht deaktivieren';

  @override
  String get remoteDesktopSendClipboardText => 'Text aus Zwischenablage senden';

  @override
  String get remoteDesktopShowKeyboard => 'Tastatur anzeigen';

  @override
  String get remoteDesktopMoreControls => 'Weitere Steuerelemente';

  @override
  String get remoteDesktopUseDirectPointer => 'Direkten Zeiger verwenden';

  @override
  String get remoteDesktopUseTouchpadPointer => 'Touchpad-Zeiger verwenden';

  @override
  String get remoteDesktopSendCtrlAltDelete => 'Strg+Alt+Entf senden';

  @override
  String get remoteDesktopReconnect => 'Erneut verbinden';

  @override
  String get remoteDesktopFullScreen => 'Vollbild';

  @override
  String get remoteDesktopExitFullScreen => 'Vollbild beenden';

  @override
  String get remoteDesktopCloseSession => 'Sitzung schließen';

  @override
  String get remoteDesktopConnected => 'Verbunden';

  @override
  String get remoteDesktopConnecting => 'Verbindung wird hergestellt';

  @override
  String get remoteDesktopReconnecting => 'Verbindung wird wiederhergestellt';

  @override
  String get remoteDesktopDisconnected => 'Getrennt';

  @override
  String get remoteDesktopGuideTouch => 'Touchpad';

  @override
  String get remoteDesktopGuideTouchTip =>
      'Ein Finger bewegt den Zeiger wie ein Touchpad, Tippen klickt. Mit zwei Fingern tippen für Rechtsklick, mit zwei Fingern ziehen zum Scrollen, Finger spreizen zum Zoomen. Zweimal tippen und den Finger liegen lassen, um zu ziehen.';

  @override
  String get remoteDesktopGuideKeyboardTip =>
      'Öffnet die Bildschirmtastatur. Die Eingabe wird an den Remote-Desktop gesendet.';

  @override
  String get remoteDesktopGuideViewOnlyTip =>
      'Zeiger und Tasten werden nicht mehr gesendet, damit Sie sich umsehen können, ohne versehentlich zu klicken.';

  @override
  String get remoteDesktopGuideMoreTip =>
      'Strg+Alt+Entf, Neu verbinden und Steuerungen, die nicht in die Symbolleiste passen, finden Sie hier. Bei ausreichend Platz steht Vollbild direkt in der Symbolleiste.';

  @override
  String get remoteDesktopVncClipboardLatin1Only =>
      'Die VNC-Zwischenablage unterstützt nur Latin-1-Text.';

  @override
  String get remoteDesktopAddProfile => 'Profil hinzufügen';

  @override
  String get remoteDesktopNoProfiles => 'Keine Remotedesktop-Profile';

  @override
  String get remoteDesktopAdd => 'Remotedesktop hinzufügen';

  @override
  String get remoteDesktopEdit => 'Remotedesktop bearbeiten';

  @override
  String get remoteDesktopDomain => 'Domäne (optional)';

  @override
  String get remoteDesktopPassword => 'Passwort (optional)';

  @override
  String get remoteDesktopSavePassword => 'Passwort speichern';

  @override
  String get remoteDesktopSavePasswordTip =>
      'Wird in der verschlüsselten Datenbank gespeichert. Backups enthalten gespeicherte Passwörter und sind stets verschlüsselt.';

  @override
  String get remoteDesktopShareSession => 'Sitzung teilen';

  @override
  String get remoteDesktopProtocol => 'Protokoll';

  @override
  String get remoteDesktopUniqueName =>
      'Profilnamen müssen für diesen Server eindeutig sein.';

  @override
  String get remoteDesktopNameRequired => 'Geben Sie einen Profilnamen ein.';

  @override
  String get remoteDesktopHostRequired => 'Geben Sie einen Ziel-Host ein.';

  @override
  String get remoteDesktopPortRequired => 'Geben Sie einen gültigen Port ein.';

  @override
  String get remoteDesktopUsernameRequired =>
      'Geben Sie den RDP-Benutzernamen ein.';

  @override
  String get remoteDesktopNameInvalid =>
      'Der Profilname darf höchstens 64 Zeichen lang sein und keine Zeilenumbrüche enthalten.';

  @override
  String get remoteDesktopHostInvalid =>
      'Der Zielhost darf keine Leerzeichen oder Zeilenumbrüche enthalten.';

  @override
  String get remoteDesktopProtocolInvalid => 'Nicht unterstütztes Protokoll.';

  @override
  String get remoteDesktopCredentialInvalid =>
      'Benutzername und Domäne dürfen höchstens 256 Zeichen lang sein und keine Zeilenumbrüche enthalten.';

  @override
  String get remoteDesktopVncPasswordHint =>
      'Klassisches VNC verwendet nur die ersten 8 Zeichen';

  @override
  String get remoteDesktopVncPasswordAscii =>
      'Klassische VNC-Passwörter dürfen nur ASCII-Zeichen enthalten.';

  @override
  String get remoteDesktopCertificateRequired =>
      'Bestätigung des Zertifikats erforderlich';

  @override
  String get remoteDesktopWaiting => 'Warte auf Desktop…';

  @override
  String get remoteDesktopFailStandardRdpSecurityOnly =>
      'Der Server bietet nur Standard RDP Security (RC4) an, was nicht unterstützt wird. Setzen Sie in xrdp.ini security_layer=tls (oder negotiate) und stellen Sie sicher, dass xrdp sein TLS-Zertifikat lesen kann.';

  @override
  String get remoteDesktopFailServerCertificateMissing =>
      'Der Server hat kein TLS-Zertifikat. Installieren Sie eines auf dem Server; bei xrdp certificate und key_file in xrdp.ini setzen.';

  @override
  String get remoteDesktopFailClientCertificateRequired =>
      'Der Server verlangt ein Client-Zertifikat (Smartcard-Anmeldung), was nicht unterstützt wird.';

  @override
  String get remoteDesktopFailWrongCredentials =>
      'Falscher Benutzername oder falsches Passwort.';

  @override
  String get remoteDesktopFailAccountLockedOut =>
      'Das Konto ist gesperrt. Versuchen Sie es später erneut oder lassen Sie es von einem Administrator entsperren.';

  @override
  String get remoteDesktopFailAccountDisabled => 'Das Konto ist deaktiviert.';

  @override
  String get remoteDesktopFailAccountExpired => 'Das Konto ist abgelaufen.';

  @override
  String get remoteDesktopFailPasswordExpired =>
      'Das Passwort ist abgelaufen oder muss geändert werden. Ändern Sie es zuerst auf dem Server.';

  @override
  String get remoteDesktopFailLogonRestricted =>
      'Das Konto darf sich zu dieser Zeit oder von diesem Gerät nicht anmelden, oder sein leeres Passwort ist für die Remoteanmeldung nicht zulässig.';

  @override
  String get remoteDesktopFailRemoteLogonDenied =>
      'Das Konto darf sich nicht über Remotedesktop anmelden. Fügen Sie es auf dem Server der Gruppe Remote Desktop Users hinzu.';

  @override
  String get remoteDesktopFailFreshCredentialsRequired =>
      'Der Server akzeptiert keine gespeicherten Anmeldedaten. Geben Sie das Passwort erneut ein.';

  @override
  String get remoteDesktopFailIdleTimeout =>
      'Die Sitzung wurde nach dem Leerlauflimit des Servers getrennt.';

  @override
  String get remoteDesktopFailSessionTimeLimit =>
      'Die Sitzung hat das Zeitlimit des Servers erreicht.';

  @override
  String get remoteDesktopFailReplacedByOtherConnection =>
      'Eine andere Verbindung hat diese Sitzung übernommen.';

  @override
  String get remoteDesktopFailDisconnectedOnServer =>
      'Die Sitzung wurde auf dem Server getrennt.';

  @override
  String get remoteDesktopFailLoggedOffByAdministrator =>
      'Ein Administrator hat die Sitzung abgemeldet.';

  @override
  String get remoteDesktopFailLoggedOff => 'Die Sitzung wurde abgemeldet.';

  @override
  String get remoteDesktopFailServerShutdown =>
      'Der Server wird heruntergefahren.';

  @override
  String get remoteDesktopFailServerReboot => 'Der Server wird neu gestartet.';

  @override
  String get remoteDesktopFailServerDeniedConnection =>
      'Der Server hat die Verbindung abgelehnt.';

  @override
  String get remoteDesktopFailLicensingFailed =>
      'Die Remotedesktop-Lizenzierung auf dem Server ist fehlgeschlagen. Prüfen Sie den Lizenzserver und die Clientzugriffslizenzen (CALs).';

  @override
  String get remoteDesktopFailVncSecurityUnsupported =>
      'Der VNC-Server bietet keinen unterstützten Sicherheitstyp an; unterstützt werden nur VNC-Passwort oder keiner. Setzen Sie bei TigerVNC SecurityTypes=VncAuth.';

  @override
  String get remoteDesktopFailPasswordRequired =>
      'Der VNC-Server verlangt ein Passwort.';

  @override
  String get tcpTargetUnreachable =>
      'Der Server konnte keine Verbindung zu dieser Adresse herstellen. Prüfen Sie, ob der Dienst läuft und auf diesem Port lauscht.';

  @override
  String get sshTcpForwardingProhibited =>
      'Der SSH-Server hat die Weiterleitung dieser Verbindung abgelehnt. Prüfen Sie AllowTcpForwarding und PermitOpen in seiner sshd_config sowie eine no-port-forwarding- oder permitopen-Option am Schlüssel in authorized_keys.';

  @override
  String get monitorRelayForbidden =>
      'Der Monitor hat diese Verbindung abgelehnt: Sein Passwort wurde geändert oder er nimmt keine Verbindungen über unverschlüsseltes HTTP an. Melden Sie sich erneut an oder verbinden Sie sich über HTTPS.';

  @override
  String get remoteDesktopCertificateChanged =>
      'Zertifikat des Remotedesktops hat sich geändert';

  @override
  String get remoteDesktopTrustCertificate => 'Zertifikat vertrauen?';

  @override
  String get remoteDesktopCertificateChangedTip =>
      'Der Fingerabdruck des Zertifikats stimmt nicht mehr mit dem gespeicherten Wert überein. Prüfen Sie den neuen Fingerabdruck, bevor Sie das Vertrauen ersetzen.';

  @override
  String get remoteDesktopCertificateUnverifiedTip =>
      'Das System konnte dieses Zertifikat nicht verifizieren. Prüfen Sie seinen SHA-256-Fingerabdruck, bevor Sie fortfahren.';

  @override
  String get remoteDesktopReplaceTrust => 'Vertrauen ersetzen';

  @override
  String get remoteDesktopTrustReconnect => 'Vertrauen und neu verbinden';

  @override
  String get certTrust => 'Vertrauen';

  @override
  String remoteDesktopDeleteProfile(String name) {
    return 'Remotedesktop-Profil „$name“ löschen?';
  }

  @override
  String remoteDesktopReconnectAttempt(int attempt) {
    return 'Verbindung wird wiederhergestellt ($attempt/3)…';
  }

  @override
  String remoteDesktopPreviousCertificate(String fingerprint) {
    return 'Zuvor vertraut\n$fingerprint';
  }

  @override
  String remoteDesktopCertificateSubject(String subject) {
    return 'Subjekt: $subject';
  }

  @override
  String remoteDesktopCertificateIssuer(String issuer) {
    return 'Aussteller: $issuer';
  }

  @override
  String remoteDesktopCertificateValidity(String start, String end) {
    return 'Gültig: $start – $end';
  }

  @override
  String get pveAuthToken => 'API-Token';

  @override
  String get pveVersionLow =>
      'Diese Funktion befindet sich derzeit in der Testphase und wurde nur auf PVE 8+ getestet. Bitte verwenden Sie sie mit Vorsicht.';

  @override
  String get pveTokenId => 'Token-ID';

  @override
  String get pveTokenSecret => 'Token-Secret';

  @override
  String get pveTokenTip =>
      'In PVE unter Rechenzentrum → Berechtigungen → API-Token erstellen. Es braucht VM.Audit, VM.PowerMgmt, VM.Console, VM.Snapshot, VM.Snapshot.Rollback, Datastore.Audit und Sys.Audit auf den anzuzeigenden Pfaden; bei aktivierter Rechtetrennung müssen sie dem Token selbst erteilt werden.';

  @override
  String pveTokenNoPrivileges(String account, String command) {
    return 'Das Token $account darf auf diesem Host nichts sehen. Ein Token mit Rechtetrennung hat nicht die Rechte seines Benutzers; erteile ihm welche auf dem PVE-Host:\n$command\noder deaktiviere „Privilege Separation“ für das Token.';
  }

  @override
  String pveUserNoPrivileges(String account, String command) {
    return '$account darf auf diesem Host nichts sehen. Erteile Rechte auf dem PVE-Host:\n$command';
  }

  @override
  String get pveTokenIdInvalid =>
      'Die Token-ID muss die Form user@realm!tokenid haben';

  @override
  String get pvePasswordAuthTip =>
      'Meldet sich als SSH-Benutzer im PAM-Realm an, mit dem SSH-Passwort oder, wenn SSH einen Schlüssel verwendet, mit dem PVE-Passwort unten. Ein Zwei-Faktor-Code wird bei Bedarf abgefragt.';

  @override
  String get pveCertUnpinned =>
      'Noch keines bestätigt. Sofern keine vertrauenswürdige CA es signiert hat, zeigt die nächste Verbindung das Zertifikat zur Bestätigung an.';

  @override
  String get pveCertForget => 'Zertifikat vergessen';

  @override
  String get pveCertForgetTip =>
      'Die nächste Verbindung zeigt das PVE-Zertifikat erneut zur Bestätigung an.';

  @override
  String get virtualization => 'Virtualisierung';

  @override
  String get virtGuests => 'Virtuelle Maschinen';

  @override
  String get virtHosts => 'Hosts';

  @override
  String get virtCheckServer => 'Diesen Server prüfen';

  @override
  String get virtCheckAll => 'Alle Server prüfen';

  @override
  String get virtProbeNotChecked => 'Noch nicht geprüft';

  @override
  String get virtProbeAbsent => 'Kein Host';

  @override
  String virtProbeContainer(String kind) {
    return '$kind-Container';
  }

  @override
  String get virtProbeContainerTip =>
      'Dieser Server läuft in einem Container und ist damit ein Gast, kein Host. Er wird über den Host verwaltet, auf dem er läuft.';

  @override
  String get virtProbePve => 'PVE, nicht eingerichtet';

  @override
  String virtPveSetupTip(String version) {
    return 'Auf diesem Server läuft $version. Trage in den Servereinstellungen den API-Zugang ein (empfohlen: ein API-Token), um seine VMs und Container hier zu verwalten.';
  }

  @override
  String get virtNoHosts => 'Keine Virtualisierungshosts';

  @override
  String get virtNoHostsTip =>
      'Ein Server mit Proxmox VE und eingetragenem API-Zugang ist ein Host, ebenso einer, auf dem virsh antwortet. Die übrigen Server lassen sich im Host-Umschalter prüfen.';

  @override
  String get virtNoGuests => 'Keine virtuellen Maschinen oder Container';

  @override
  String get virtPaused => 'Pausiert';

  @override
  String get virtStarting => 'Wird gestartet…';

  @override
  String get virtStopping => 'Wird gestoppt…';

  @override
  String get virtRebooting => 'Wird neu gestartet…';

  @override
  String get virtMigrating => 'Wird migriert…';

  @override
  String get virtBackingUp => 'Wird gesichert…';

  @override
  String get virtResume => 'Fortsetzen';

  @override
  String get virtOverview => 'Übersicht';

  @override
  String get virtConsole => 'Konsole';

  @override
  String get virtConsoleNone =>
      'Für diesen Gast ist keine Konsole eingerichtet';

  @override
  String get virtConsoleGraphical => 'Grafisch';

  @override
  String get virtVncPasswordNeeded => 'Diese Anzeige verlangt ein Passwort';

  @override
  String get virtConsoleSerialTip =>
      'Öffnet die serielle Konsole des Gasts mit virsh auf dem Host. Trennen oder Strg+] führt zurück zur Shell des Hosts.';

  @override
  String virtConsoleVia(String transport) {
    return 'über $transport';
  }

  @override
  String get virtConsoleEnterTip => 'Keine Ausgabe? Enter drücken';

  @override
  String virtConsoleAutoEnter(int seconds) {
    String _temp0 = intl.Intl.pluralLogic(
      seconds,
      locale: localeName,
      other: '$seconds Sekunden',
      one: '1 Sekunde',
    );
    return 'Enter wird in $_temp0 gedrückt, um die Eingabeaufforderung zu zeigen';
  }

  @override
  String get virtConsoleEnterNow => 'Jetzt';

  @override
  String get virtOffTip =>
      'Starte sie, um hier CPU, Arbeitsspeicher, Datenträger und Netzwerk live zu sehen.';

  @override
  String get virtAllocated => 'Zugewiesen';

  @override
  String virtRunningCount(int running, int total) {
    return '$running laufen · $total insgesamt';
  }

  @override
  String get virtTemplate => 'Vorlage';

  @override
  String get virtAutostart => 'Startet mit dem Host';

  @override
  String get virtErrUnreachable => 'Dieser Host ist nicht erreichbar';

  @override
  String get virtErrNotConfigured =>
      'Die PVE-Einstellungen dieses Servers sind unvollständig';

  @override
  String get virtErrNotConfiguredTip =>
      'Prüfe in den Servereinstellungen die Adresse sowie das Passwort oder den API-Token.';

  @override
  String get virtErrAuthFailed => 'Der Host hat die Anmeldung abgelehnt';

  @override
  String get virtErrCertUnconfirmed => 'Bestätige das Zertifikat des Hosts';

  @override
  String get virtErrCertChanged => 'Das Zertifikat des Hosts hat sich geändert';

  @override
  String get virtErrRelayNotGranted =>
      'Der Monitor öffnet über diese Verbindung keine TCP-Verbindungen vom Server aus.';

  @override
  String get virtErrExecNotGranted => 'Der Monitor führt keine Befehle aus';

  @override
  String get virtErrNotInstalled =>
      'virsh ist auf diesem Server nicht installiert';

  @override
  String get virtErrServerRemoved => 'Dieser Server existiert nicht mehr';

  @override
  String get virtErrSudoRequired => 'sudo braucht ein Passwort für libvirt';

  @override
  String get virtErrSudoRejected => 'sudo hat das Passwort abgelehnt';

  @override
  String get virtErrInvalidResponse => 'Der Host hat unerwartet geantwortet';

  @override
  String get virtErrActionFailed => 'Der Host hat die Aktion abgelehnt';

  @override
  String get remoteSessionIdleTimeout => 'Schließen, wenn verlassen';

  @override
  String get remoteSessionIdleTimeoutTip =>
      'Legt fest, wie lange ein Remote-Desktop oder eine VM-Konsole nach dem Verlassen verbunden bleibt. Vor dem Schließen erscheint ein Hinweis. Du hast dann 10 Sekunden Zeit, die Verbindung offen zu halten.';

  @override
  String get remoteSessionKeepAlive => 'Offen halten';

  @override
  String get remoteSessionClosedAway => 'Wegen Inaktivität geschlossen';

  @override
  String remoteSessionClosingIn(int seconds) {
    return 'Schließt in $seconds s';
  }

  @override
  String get virtSnapshots => 'Snapshots';

  @override
  String get virtSnapshotCreate => 'Snapshot erstellen';

  @override
  String get virtSnapshotNone => 'Noch keine Snapshots';

  @override
  String get virtSnapshotWithMemory => 'Datenträger und Arbeitsspeicher';

  @override
  String get virtSnapshotDiskOnly => 'Nur Datenträger';

  @override
  String get virtSnapshotParent => 'Übergeordnet';

  @override
  String get virtSnapshotRevert => 'Zurücksetzen';

  @override
  String get virtSnapshotMemory => 'Arbeitsspeicher einschließen';

  @override
  String get virtSnapshotMemoryTip =>
      'Beim Zurücksetzen läuft der Gast ab diesem Moment weiter.';

  @override
  String get virtSnapshotMemoryAlways =>
      'Ein Snapshot eines laufenden Gastes enthält hier immer seinen Arbeitsspeicher.';

  @override
  String get virtSnapshotMemoryOff =>
      'Der Gast läuft nicht, daher werden nur seine Datenträger gesichert.';

  @override
  String get virtSnapshotNameInvalid =>
      'Zuerst ein Buchstabe, dann Buchstaben, Ziffern, - oder _; 2 bis 40 Zeichen.';

  @override
  String get virtSnapshotNameTaken =>
      'Es gibt bereits einen Snapshot mit diesem Namen.';

  @override
  String get virtSnapshotRevertTip =>
      'Beim Zurücksetzen gehen alle Änderungen seit dem Snapshot verloren.';

  @override
  String virtSnapshotRevertAsk(String guest, String snapshot) {
    return '$guest auf $snapshot zurücksetzen? Alle Änderungen seitdem gehen verloren.';
  }

  @override
  String virtSnapshotRevertStops(String guest) {
    return 'Dieser Snapshot enthält keinen Arbeitsspeicher: $guest wird gestoppt.';
  }

  @override
  String get virtSnapshotStartAfter => 'Danach starten';

  @override
  String get virtVolumes => 'Volumes';

  @override
  String get virtNoPools => 'Keine Speicherpools';

  @override
  String get virtNoNetworks => 'Keine Netzwerke';

  @override
  String get virtPoolInactive =>
      'Der Pool ist nicht aktiv, daher können seine Volumes nicht aufgelistet werden.';

  @override
  String get virtShared => 'Von Knoten gemeinsam genutzt';

  @override
  String get virtBackingFile => 'Basisdatei';

  @override
  String get virtNetIsolated => 'Isoliert';

  @override
  String get virtNetBridged => 'Überbrückt';

  @override
  String get virtNetRouted => 'Geroutet';

  @override
  String get virtBridge => 'Netzwerkbrücke';

  @override
  String get virtPorts => 'Ports';

  @override
  String get virtAttachedGuests => 'Gäste darin';

  @override
  String get virtNoAttachedGuests => 'Kein Gast darin';

  @override
  String get virtCreateVm => 'Neue virtuelle Maschine';

  @override
  String get virtCreateLxc => 'Neuer Container';

  @override
  String get virtCreateGuest => 'Neue virtuelle Maschine oder neuer Container';

  @override
  String get virtKindVm => 'Virtuelle Maschine';

  @override
  String get virtKindLxc => 'Container';

  @override
  String get virtHostname => 'Hostname';

  @override
  String get virtInstallMedia => 'Installationsmedium';

  @override
  String get virtNoIsos => 'Keine ISO-Images auf diesem Host';

  @override
  String get virtNoTemplates =>
      'Keine Container-Vorlagen auf diesem Host. Unter CT-Vorlagen eines Speichers in PVE lässt sich eine herunterladen.';

  @override
  String get virtNoDiskStorage =>
      'Kein Speicher auf diesem Host nimmt eine neue Festplatte auf';

  @override
  String get virtStartAfterCreate => 'Nach dem Erstellen starten';

  @override
  String get virtUnprivileged => 'Unprivilegierter Container';

  @override
  String get virtUnprivilegedTip =>
      'Sein root ist auf dem Host ein gewöhnlicher Benutzer.';

  @override
  String get virtSshKeys => 'Öffentliche SSH-Schlüssel';

  @override
  String get virtCredentialsTip =>
      'Ein root-Passwort, SSH-Schlüssel oder beides.';

  @override
  String virtCreated(String name) {
    return '$name erstellt';
  }

  @override
  String virtCreatedNotStarted(String name) {
    return '$name wurde erstellt, ist aber nicht gestartet';
  }

  @override
  String get virtErrExists =>
      'Ein Gast oder eine Festplatte mit diesem Namen existiert bereits';

  @override
  String get virtCreateNameInvalidLibvirt =>
      'Buchstaben, Ziffern, ., _ und -, beginnend mit einem Buchstaben oder einer Ziffer; bis zu 63 Zeichen.';

  @override
  String get virtCreateNameInvalidPve =>
      'Buchstaben, Ziffern und -, in durch Punkte getrennten Teilen; bis zu 63 Zeichen.';

  @override
  String get virtCreateNameTaken =>
      'Es gibt bereits einen Gast mit diesem Namen.';

  @override
  String get virtCreateVmidTaken => 'Diese VMID ist vergeben.';

  @override
  String get virtCreateCoresInvalid => 'Mehr Kerne, als dieser Host erlaubt.';

  @override
  String get virtCreateMemoryInvalid =>
      'Nicht genügend freier Arbeitsspeicher.';

  @override
  String get virtCreateStorageMissing =>
      'Wähle aus, wo die Festplatte gespeichert werden soll.';

  @override
  String get virtCreateDiskInvalid => 'Von 1 GiB bis 64 TiB.';

  @override
  String get virtCreateTemplateMissing => 'Wähle eine Vorlage.';

  @override
  String get virtCreateCredentialsMissing =>
      'Lege ein root-Passwort oder einen öffentlichen SSH-Schlüssel fest.';

  @override
  String virtCreatePasswordShort(int min) {
    return 'Mindestens $min Zeichen.';
  }

  @override
  String get virtCreateSshKeysInvalid =>
      'Ein öffentlicher OpenSSH-Schlüssel pro Zeile.';

  @override
  String get virtDeleteDisks => 'Auch seine Festplatten löschen';

  @override
  String get virtDeleteDisksPve =>
      'Seine Festplatten werden mit gelöscht; Installationsmedien bleiben erhalten.';

  @override
  String virtDeleted(String name) {
    return '$name gelöscht';
  }

  @override
  String get pveTokenTipCreate =>
      'Gäste erstellen und löschen braucht außerdem VM.Allocate, VM.Config.*, Datastore.AllocateSpace und SDN.Use.';

  @override
  String get pveTokenTipHardware =>
      'Hardware bearbeiten braucht VM.Config.CPU, VM.Config.Memory, VM.Config.Disk, VM.Config.CDROM, VM.Config.Network und VM.Config.Options; neue Datenträger und Schnittstellen zusätzlich Datastore.AllocateSpace und SDN.Use. Grafikkarte sowie USB- und PCI-Geräte benötigen außerdem VM.Config.HWType; ein über eine Ressourcenzuordnung durchgereichtes Gerät benötigt Mapping.Use darauf, und Mapping.Audit zum Auflisten.';

  @override
  String get pveTokenTipBackup =>
      'Klonen braucht VM.Clone, Sichern und Wiederherstellen VM.Backup und das Umwandeln in eine Vorlage VM.Allocate; Sicherungsaufträge brauchen außerdem Sys.Audit zum Lesen und Sys.Modify auf / zum Anlegen, Bearbeiten und Löschen, mit Datastore.AllocateSpace, wo die Kopie oder die Sicherung hingeht.';

  @override
  String get virtErrConflict => 'Anderswo geändert';

  @override
  String get virtErrConflictTip =>
      'Jemand hat diese Konfiguration geändert, nachdem sie hier gelesen wurde, daher wurde nichts geändert. Sie wurde neu gelesen: Ändere es erneut, falls es noch nötig ist.';

  @override
  String get virtHardware => 'Hardware';

  @override
  String get virtHwAddDisk => 'Datenträger hinzufügen';

  @override
  String get virtHwAddMount => 'Einhängepunkt hinzufügen';

  @override
  String get virtHwAddNic => 'Netzwerkschnittstelle hinzufügen';

  @override
  String get virtHwAppliesOnRestart =>
      'Gespeichert. Wirksam ab dem nächsten Start.';

  @override
  String get virtHwAutostart => 'Mit dem Host starten';

  @override
  String get virtHwAutostartPve => 'onboot · in VMID-Reihenfolge gestartet';

  @override
  String get virtHwBalloonLibvirt => 'Aktueller Speicher';

  @override
  String get virtHwBalloonNote =>
      'Lässt den Host bei Speicherknappheit ungenutzten Speicher des Gasts zurückholen';

  @override
  String get virtHwBoot => 'Start';

  @override
  String get virtHwBootOrder => 'Startreihenfolge';

  @override
  String get virtHwBootTip =>
      'Die Pfeile verschieben ein Gerät; ein Tippen schaltet das Starten davon an oder aus.';

  @override
  String get virtHwCdrom => 'CD-ROM';

  @override
  String get virtHwConfigFile => 'Konfigurationsdatei';

  @override
  String get virtHwCores => 'Kerne';

  @override
  String get virtHwCpuTypeDefault => 'Standard';

  @override
  String get virtHwDeleteVolume => 'Auch das Volume löschen';

  @override
  String get virtHwDetach => 'Trennen';

  @override
  String get virtHwDiskHotplug => 'Hot-Plug-fähig: auch im Betrieb hinzufügbar';

  @override
  String get virtHwDisksLxc => 'Root-Datenträger und Einhängepunkte';

  @override
  String get virtHwEject => 'Auswerfen';

  @override
  String get virtHwEmpty => 'Kein Medium';

  @override
  String get virtHwFirewall => 'Firewall';

  @override
  String virtHwFree(String size) {
    return '$size frei';
  }

  @override
  String get virtHwGrow => 'Vergrößern';

  @override
  String get virtHwGrowNote =>
      'Datenträger wachsen nur über ihre Größe hinaus.';

  @override
  String get virtHwGrowNoteRunning =>
      'Datenträger wachsen nur. Im Betrieb vergrößert, muss die Partition im Gast erweitert werden.';

  @override
  String get virtHwGuestUsed => 'Vom Gast belegt';

  @override
  String virtHwHostCpus(int threads, int allocated) {
    return 'Host $threads Threads · $allocated vergeben';
  }

  @override
  String virtHwHostMem(String total, String allocated) {
    return 'Host $total · $allocated vergeben';
  }

  @override
  String get virtHwHotplugNow => 'Hot-Plug: sofort wirksam.';

  @override
  String get virtHwIssueBootEmpty => 'Mindestens ein Gerät markieren';

  @override
  String virtHwIssueCpuCount(int max) {
    return 'Insgesamt 1 bis $max vCPUs';
  }

  @override
  String get virtHwIssueCpuOnline => 'Aktive vCPUs: 1 bis zur Gesamtzahl';

  @override
  String get virtHwIssueDiskShrink =>
      'Größer als jetzt: Datenträger werden nur größer';

  @override
  String get virtHwIssueDiskSize => '1 bis 65536 GiB';

  @override
  String virtHwIssueMemory(int min, int max) {
    return '$min bis $max MiB';
  }

  @override
  String get virtHwIssueMemoryMin => 'Nicht mehr als der Speicher';

  @override
  String get virtHwIssueMountPoint => 'Ein absoluter Pfad, z. B. /data';

  @override
  String get virtHwIssueStorageSpace => 'Mehr als der Speicher frei hat';

  @override
  String get virtHwLater => 'Wirksam nach Neustart';

  @override
  String get virtHwLess => 'Weniger';

  @override
  String get virtHwLinkDown => 'Getrennt';

  @override
  String get virtHwLinkNote =>
      'Aus sieht der Gast ein gezogenes Kabel; kein Neustart nötig';

  @override
  String get virtHwLinkUp => 'Verbunden';

  @override
  String get virtHwMac => 'MAC-Adresse';

  @override
  String get virtHwModel => 'Modell';

  @override
  String get virtHwMore => 'Mehr';

  @override
  String get virtHwMountFromPool =>
      'Einhängepunkte werden direkt aus einem Speicher zugewiesen';

  @override
  String get virtHwMountPoint => 'Einhängepunkt';

  @override
  String get virtHwMoveDown => 'Nach unten';

  @override
  String get virtHwMoveUp => 'Nach oben';

  @override
  String get virtHwNewDisk => 'Neuer Datenträger';

  @override
  String get virtHwNewMount => 'Neuer Einhängepunkt';

  @override
  String get virtHwNewNic => 'Neue Netzwerkschnittstelle';

  @override
  String get virtHwNicHotplug => 'virtio-Schnittstellen sind Hot-Plug-fähig';

  @override
  String get virtHwNics => 'Netzwerkschnittstellen';

  @override
  String get virtHwNoMedia => 'Kein Medium';

  @override
  String get virtHwNoNetworks => 'Keine Netzwerke oder Bridges hier';

  @override
  String get virtHwNoStorage => 'Kein Speicher hier nimmt Datenträger auf';

  @override
  String get virtHwOnline => 'Aktive vCPUs';

  @override
  String get virtHwPendingBanner =>
      'Einige Hardwareänderungen werden nach dem Neustart wirksam';

  @override
  String get virtHwPickNet => 'Netzwerk wählen';

  @override
  String get virtHwPickPool => 'Speicher und Größe wählen';

  @override
  String get virtHwProcessor => 'Prozessor';

  @override
  String get virtHwRemove => 'Entfernen';

  @override
  String get virtHwRemoveCdrom => 'CD-ROM entfernen';

  @override
  String virtHwRemoveDiskAsk(String disk, String guest) {
    return '$disk von $guest entfernen?';
  }

  @override
  String virtHwRemoveNicAsk(String nic, String guest) {
    return '$nic von $guest entfernen?';
  }

  @override
  String get virtHwResources => 'Ressourcen';

  @override
  String get virtHwRestartNow => 'Jetzt neu starten';

  @override
  String get virtHwRevert => 'Zurücknehmen';

  @override
  String get virtHwRevertAll => 'Alle zurücknehmen';

  @override
  String get virtSetRenameStopped =>
      'Zum Umbenennen herunterfahren: libvirt benennt nur einen Gast um, der nicht läuft.';

  @override
  String virtSetIssueDescription(int max) {
    return 'Höchstens $max Byte (UTF-8), ohne Steuerzeichen.';
  }

  @override
  String get virtSetManualStart => 'Manuell gestartet';

  @override
  String get virtSetProtection => 'Schutz';

  @override
  String get virtSetProtectionNote =>
      'Verhindert das Löschen des Gastes und Änderungen an seinen Datenträgern';

  @override
  String get virtSetIrreversible => 'Nicht rückgängig zu machen';

  @override
  String get virtSetDeleteStopFirst => 'Vor dem Löschen herunterfahren.';

  @override
  String get virtSetDeleteProtected =>
      'Der Schutz ist an: zuerst unter Allgemein ausschalten.';

  @override
  String get virtSetDeleteAgain => 'Zum Bestätigen erneut drücken';

  @override
  String virtSetDeleteConfirm(String name) {
    return '$name löschen';
  }

  @override
  String get virtSetDeleteVm => 'Virtuelle Maschine löschen';

  @override
  String get virtSetDeleteLxc => 'Container löschen';

  @override
  String get virtHwSockets => 'Sockel';

  @override
  String get virtHwSource => 'Quelle';

  @override
  String get virtHwSwap => 'Auslagerungsspeicher';

  @override
  String get virtHwTopology => 'Sockel × Kerne';

  @override
  String virtHwTopologyValue(int sockets, int cores, int threads) {
    return '$sockets Sockel × $cores Kerne × $threads Threads';
  }

  @override
  String virtHwTotal(String size) {
    return '$size gesamt';
  }

  @override
  String get virtHwVolumeKept =>
      'Die Festplattenkonfiguration wurde entfernt, aber die laufende VM verwendet den Datenträger noch. Daher bleibt das Volume vorerst erhalten und wird beim nächsten Start getrennt.';

  @override
  String get virtHwBus => 'Bus';

  @override
  String get virtHwCache => 'Cache';

  @override
  String get virtHwBusStopped =>
      'Der Bus lässt sich nur bei gestopptem Gast ändern.';

  @override
  String get virtHwMacGenerate => 'Erzeugen';

  @override
  String get virtHwIssueMac =>
      'Muss eine Unicast-MAC-Adresse sein, z. B. 52:54:00:12:34:56';

  @override
  String get virtHwIssueStopFirst => 'Gast zuerst stoppen';

  @override
  String get virtHwIssueStorageMissing => 'Zuerst einen Speicher wählen';

  @override
  String get virtHwIssueDevice => 'Zuerst ein Gerät wählen';

  @override
  String get virtHwDevices => 'CD-ROM und Durchreichung';

  @override
  String get virtHwDevicesEmpty => 'USB- und PCI-Durchreichung, CD-ROM, TPM';

  @override
  String get virtHwAddDevice => 'Gerät hinzufügen';

  @override
  String get virtHwNewDevice => 'Neues Gerät';

  @override
  String get virtHwUsbHotplug => 'USB-Durchreichung ist hot-plug-fähig.';

  @override
  String get virtHwPci => 'PCI-Durchreichung';

  @override
  String get virtHwIommuOffTitle => 'Der Host hat keine IOMMU';

  @override
  String get virtHwIommuOffBody =>
      'Zuerst VT-d oder AMD-Vi im BIOS des Hosts und die IOMMU im Kernel einschalten. Bis dahin startet ein Gast mit PCI-Gerät nicht.';

  @override
  String get virtHwPciTitle => 'Benötigt IOMMU auf dem Host';

  @override
  String get virtHwPciBody =>
      'Durchgereicht kann der Host das Gerät nicht mehr nutzen, und der Gast lässt sich nicht im Betrieb migrieren.';

  @override
  String virtHwIommuGroup(int group) {
    return 'IOMMU-Gruppe $group';
  }

  @override
  String virtHwIommuShared(int count) {
    return '$count Geräte teilen sich die IOMMU-Gruppe und werden gemeinsam durchgereicht';
  }

  @override
  String get virtHwNoHostDevices =>
      'Keine durchreichbaren Geräte auf diesem Host';

  @override
  String get virtHwMappingsOnly =>
      'Hier sind nur Ressourcenzuordnungen möglich: PVE erlaubt nur root@pam mit Passwort, ein rohes Gerät durchzureichen. Zuordnungen unter Rechenzentrum → Ressourcenzuordnungen anlegen.';

  @override
  String get virtHwTpmNote => 'Windows 11 benötigt TPM 2.0.';

  @override
  String get virtHwDisplay => 'Anzeige';

  @override
  String get virtHwProtocol => 'Protokoll';

  @override
  String get virtHwListen => 'Lauschen';

  @override
  String get virtHwGpu => 'Grafikkarte';

  @override
  String get virtHwListenAllTitle => 'Die Konsole ist im Netz erreichbar';

  @override
  String get virtHwListenAllBody =>
      'Auf allen Adressen kann jeder, der den Host erreicht, die Konsole öffnen. Bei 127.0.0.1 bleiben und über einen SSH-Tunnel verbinden.';

  @override
  String get virtHwFirmware => 'Firmware';

  @override
  String get virtHwUefiSub =>
      'OVMF · Secure-Boot-fähig, von Windows 11 benötigt';

  @override
  String get virtHwBiosSub => 'SeaBIOS · ältere Systeme und MBR-Datenträger';

  @override
  String get virtHwSecureBootNote =>
      'Startet nur signierte Kernel und Bootloader';

  @override
  String get virtHwFirmwareWarnTitle =>
      'Firmware eines installierten Systems nicht wechseln';

  @override
  String get virtHwFirmwareWarnBody =>
      'Ein Wechsel zwischen UEFI und BIOS macht ein installiertes System unstartbar.';

  @override
  String get virtHwFirmwareStopped =>
      'Die Firmware lässt sich nur bei gestopptem Gast ändern.';

  @override
  String get virtHwSecureBootVars =>
      'Beim Ein- oder Ausschalten von Secure Boot werden die EFI-Variablen neu angelegt; darin gespeicherte Booteinträge gehen verloren.';

  @override
  String get virtHwEfiStorage => 'Speicher für die EFI-Variablen';

  @override
  String virtHwSwitchFirmwareAsk(String guest, String firmware) {
    return '$guest auf $firmware umstellen?';
  }

  @override
  String get virtCloneName => 'Neuer Name';

  @override
  String get virtCloneFull => 'Vollständiger Klon';

  @override
  String get virtCloneCopyDisks => 'Festplatteninhalte kopieren';

  @override
  String get virtCloneLinkedNote =>
      'Aus: ein verknüpfter Klon, der von den Festplatten der Vorlage abhängt';

  @override
  String get virtCloneFullOnly =>
      'Nur eine Vorlage kann verknüpft geklont werden';

  @override
  String get virtCloneEmptyNote => 'Aus: neue leere Festplatten gleicher Größe';

  @override
  String get virtCloneStopFirst => 'Vor dem Klonen herunterfahren.';

  @override
  String get virtCloneFullShort => 'Vollständig';

  @override
  String get virtCloneLinkedShort => 'Verknüpft';

  @override
  String get virtCloneEmptyShort => 'Leere Festplatten';

  @override
  String get virtCloning => 'Wird geklont…';

  @override
  String virtCloned(String name) {
    return 'Geklont als $name';
  }

  @override
  String get virtBackupPlan => 'Plan';

  @override
  String get virtBackupPlanWhere => 'Rechenzentrum → Backup';

  @override
  String get virtBackupNoPlanShort => 'Kein Plan';

  @override
  String get virtBackupNoPlan =>
      'Kein geplanter Backup-Job sichert diesen Gast.';

  @override
  String get virtBackupKeep => 'Aufbewahren';

  @override
  String get virtBackupJobDisabled => 'Dieser Job ist deaktiviert.';

  @override
  String virtBackupCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Backups',
      one: '1 Backup',
    );
    return '$_temp0';
  }

  @override
  String virtSnapshotCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Snapshots',
      one: '1 Snapshot',
    );
    return '$_temp0';
  }

  @override
  String get virtBackupNoStorage =>
      'Kein Speicher auf diesem Knoten nimmt Backups auf.';

  @override
  String get virtBackupLiveTip =>
      'Bei laufender VM: Sicherung im Snapshot-Modus ohne Ausfallzeit';

  @override
  String get virtBackupStoppedTip => 'Aus: wird so gesichert, wie er ist';

  @override
  String get virtBackupNow => 'Jetzt sichern';

  @override
  String get virtBackupNotes => 'Notizen';

  @override
  String get virtBackupProtected =>
      'Geschützt: kann erst gelöscht werden, wenn der Schutz in PVE aufgehoben ist.';

  @override
  String virtBackupVerified(String state) {
    return 'Prüfung: $state';
  }

  @override
  String get virtBackupRestoreOverwrites =>
      'Wiederherstellen überschreibt die aktuellen Festplatten';

  @override
  String get virtBackupStopFirst => 'Vor dem Wiederherstellen herunterfahren.';

  @override
  String get virtBackupRestoreAgain =>
      'Festplatten und Konfiguration des Gastes werden durch die des Backups ersetzt.';

  @override
  String get virtBackupDeleteConfirm => 'Backup löschen';

  @override
  String get virtBackupRestoreNew => 'Als neu wiederherstellen';

  @override
  String get virtBackupRestoreConfirm => 'Darüber wiederherstellen';

  @override
  String get virtBackupDone => 'Backup abgeschlossen';

  @override
  String get virtBackupDeleted => 'Backup gelöscht';

  @override
  String virtBackupRestored(String time) {
    return 'Aus $time wiederhergestellt';
  }

  @override
  String pveNeedsPrivilege(
    String account,
    String privilege,
    String path,
    String command,
  ) {
    return '$account fehlt $privilege auf $path. Auf dem PVE-Host erteilen:\n$command';
  }

  @override
  String get virtCanDelete => 'Kann gelöscht werden';

  @override
  String get virtInUse => 'In Verwendung';

  @override
  String get virtOps => 'Aktionen';

  @override
  String get virtPool => 'Speicherpool';

  @override
  String get virtPoolNew => 'Neuer Speicherpool';

  @override
  String get virtStorageAdd => 'Speicher hinzufügen';

  @override
  String virtPoolUsedPct(String pct) {
    return '$pct % belegt';
  }

  @override
  String get virtPoolInUse =>
      'Eine VM nutzt ein Volume hier; der Pool kann nicht gestoppt oder entfernt werden.';

  @override
  String get virtPoolDelete => 'Pool löschen';

  @override
  String get virtStorageRemove => 'Speicher entfernen';

  @override
  String virtPoolDeleteAsk(String name) {
    return 'Pool $name entfernen? Die Definition wird gelöscht, die Volumes bleiben, wo sie sind.';
  }

  @override
  String virtStorageRemoveAsk(String name) {
    return 'Speicher $name aus der PVE-Konfiguration entfernen? Was darauf liegt, bleibt erhalten.';
  }

  @override
  String virtPoolDeleteKeepsVolumes(int count) {
    return 'Die $count Volumes bleiben auf dem Datenträger.';
  }

  @override
  String get virtPoolDeleteStorage =>
      'Auch das Verzeichnis löschen (nur wenn leer)';

  @override
  String virtPoolStopAsk(String name) {
    return 'Pool $name stoppen? Bis zum nächsten Start lassen sich keine Volumes auflisten oder anlegen.';
  }

  @override
  String get virtStorageClusterWide =>
      'Das gilt für jeden Knoten des Clusters, der diesen Speicher hat.';

  @override
  String get virtStorageDisable => 'Deaktivieren';

  @override
  String get virtStorageEnable => 'Aktivieren';

  @override
  String virtStorageDisableAsk(String name) {
    return 'Speicher $name deaktivieren? VMs mit Disks darauf starten erst wieder, wenn er aktiviert ist.';
  }

  @override
  String get virtPoolLogicalNote =>
      'Eine vorhandene Volumegruppe wird unverändert genutzt; nichts wird formatiert.';

  @override
  String get virtPoolMountPoint => 'Einhängepunkt';

  @override
  String get virtPoolSourceNfs => 'Quelle (host:/pfad)';

  @override
  String get virtPoolSourceVg => 'Volumegruppe';

  @override
  String get virtPoolSourceThin => 'Volumegruppe / Thin-Pool';

  @override
  String get virtPoolSourceZfs => 'ZFS-Pool';

  @override
  String get virtPoolTypeVg => 'LVM-Volumegruppe';

  @override
  String get virtResNameEmpty => 'Namen eingeben';

  @override
  String get virtResNotFound => 'Nicht mehr auf diesem Host';

  @override
  String get virtResUnsupported => 'Dieser Host unterstützt das nicht';

  @override
  String get virtResNameInvalid =>
      'Kein Name, den dieser Host annimmt (Buchstaben, Ziffern, . _ -)';

  @override
  String get virtResSourceInvalid =>
      'Kein gültiger Pfad und keine gültige Quelle';

  @override
  String get virtResTargetInvalid => 'Ein absoluter Pfad';

  @override
  String get virtResCidrInvalid =>
      'Eine Adresse mit Präfix, z. B. 192.168.150.1/24';

  @override
  String get virtResDhcpInvalid =>
      'Zwei Adressen im Netz, aufsteigend, ohne die des Hosts';

  @override
  String get virtResSubnetTaken =>
      'Ein anderes Netz hier liegt in diesem Subnetz';

  @override
  String get virtResBridgeInvalid => 'Kein Schnittstellenname';

  @override
  String get virtResFormat => 'Dieses Format nimmt der Pool nicht auf';

  @override
  String get virtVolNew => 'Neues Volume';

  @override
  String virtVolCount(int count) {
    return '$count Volumes';
  }

  @override
  String get virtVolNone => 'Dieser Pool hat noch keine Volumes.';

  @override
  String get virtVolEmptyAttach =>
      'Ein neues Volume lässt sich später an jede VM anhängen';

  @override
  String get virtVolEmptyUpload =>
      'Ein ISO kann auch direkt hochgeladen werden';

  @override
  String get virtVolPveName =>
      'PVE benennt ein Volume nach seiner VM: vm-<VMID>-disk-<N>';

  @override
  String get virtVolUsers => 'Verwendet von';

  @override
  String get virtVolAllocated => 'Belegt';

  @override
  String get virtVolGrowFromGuest =>
      'Eine VM nutzt es: in der Hardware-Ansicht dieser VM vergrößern';

  @override
  String get virtVolInUse => 'Eine VM nutzt dieses Volume';

  @override
  String virtVolBackingOf(String names) {
    return 'Basisdatei von $names';
  }

  @override
  String get virtVolIsBase =>
      'Andere Volumes bauen auf diesem auf; Löschen würde sie beschädigen';

  @override
  String get virtVolAttach => 'An VM anhängen';

  @override
  String get virtVolAttachNote =>
      'Als neue Disk am Bus der ersten Disk angehängt';

  @override
  String virtVolAttached(String name) {
    return 'An $name angehängt';
  }

  @override
  String get virtVolInsert => 'In CD-ROM einlegen';

  @override
  String virtVolInserted(String name) {
    return 'In das CD-ROM-Laufwerk von $name eingelegt';
  }

  @override
  String virtVolNoCdrom(String name) {
    return '$name hat kein CD-ROM-Laufwerk';
  }

  @override
  String virtVolDeleteAsk(String name, String pool) {
    return 'Volume $name aus $pool löschen? Sein Inhalt ist endgültig weg.';
  }

  @override
  String get virtUploadIso => 'ISO hochladen';

  @override
  String virtUploadTo(String pool) {
    return 'Nach $pool hochladen';
  }

  @override
  String virtUploadDone(String name) {
    return '$name hochgeladen';
  }

  @override
  String get virtNetConfig => 'Konfiguration';

  @override
  String get virtNetConfigFile => 'Konfigurationsdatei';

  @override
  String get virtNetInternal => 'Intern';

  @override
  String get virtNetBridgePorts => 'Bridge-Ports';

  @override
  String get virtNetHostBridge => 'Host-Bridge';

  @override
  String get virtNetPortsHint => 'eno2; leer für eine interne Bridge';

  @override
  String get virtNetDhcpRange => 'DHCP-Bereich';

  @override
  String get virtNetDhcpTip => 'dnsmasq vergibt die Adressen der VMs';

  @override
  String get virtNetVlanTip =>
      'Netzwerkkarten der VMs dürfen ein VLAN-Tag tragen';

  @override
  String get virtNetNatTip =>
      'Über den Host: VMs kommen hinaus, von außen kommt niemand herein';

  @override
  String get virtNetRoutedTip =>
      'Vom Host geroutet, ohne NAT: das LAN braucht eine Rückroute';

  @override
  String get virtNetIsolatedTip =>
      'Nur die VMs und der Host erreichen einander';

  @override
  String get virtNetBridgedTip =>
      'VMs hängen an einer Bridge des Hosts, im physischen Netz';

  @override
  String get virtNetNew => 'Neues Netzwerk';

  @override
  String get virtNetNewBridge => 'Neue Linux-Bridge';

  @override
  String get virtNetVirtual => 'Virtuelles Netzwerk';

  @override
  String get virtNetDelete => 'Netzwerk löschen';

  @override
  String virtNetDeleteAsk(String name) {
    return 'Netzwerk $name löschen? Es wird gestoppt und seine Definition entfernt.';
  }

  @override
  String virtNetDeleteAskPve(String name, String node) {
    return 'Bridge $name von $node entfernen? Sie verschwindet jetzt aus der ausstehenden Konfiguration und vom Host, sobald diese angewendet wird.';
  }

  @override
  String virtNetInUse(int count) {
    return 'VMs darauf: $count. Es kann nicht gelöscht werden.';
  }

  @override
  String virtNetStopAsk(String name, int count) {
    return '$name stoppen? Die $count VMs darauf verlieren ihr Netz, bis es wieder startet.';
  }

  @override
  String get virtNetInactivePve =>
      'Nicht aktiv: eine neue Bridge wartet in der ausstehenden Konfiguration, bis diese angewendet wird.';

  @override
  String get virtNetPveApplyNote =>
      'Wird als ausstehende Änderung gespeichert und wirkt, sobald die Konfiguration angewendet wird (ifreload -a).';

  @override
  String get virtNetPendingSaved =>
      'Als ausstehend gespeichert: Konfiguration anwenden, damit es wirkt';

  @override
  String virtNetPendingTitle(String node) {
    return 'Ausstehende Netzwerkänderungen auf $node';
  }

  @override
  String get virtNetPendingTip =>
      'PVE hält Netzwerkänderungen in interfaces.new, bis sie angewendet werden.';

  @override
  String get virtNetPendingShow => 'Änderungen zeigen';

  @override
  String get virtNetApply => 'Konfiguration anwenden';

  @override
  String virtNetApplyAsk(String node) {
    return 'Ausstehende Netzwerkkonfiguration auf $node anwenden? PVE lädt das Netz des Hosts neu (ifreload -a): ein Fehler darin kann den Host abschneiden.';
  }

  @override
  String virtNetRevertAsk(String node) {
    return 'Ausstehende Netzwerkkonfiguration auf $node verwerfen?';
  }

  @override
  String get pveTokenTipStorage =>
      'Speicherverwaltung braucht Datastore.Allocate auf /storage (hinzufügen, deaktivieren, entfernen), Datastore.AllocateSpace (Volumes) und Datastore.AllocateTemplate (Uploads); Linux-Bridges und das Anwenden der Netzwerkkonfiguration brauchen Sys.Modify auf dem Knoten.';

  @override
  String get virtCreateUnnamed => 'Ohne Namen';

  @override
  String get virtCreateNotChosen => 'Nicht gewählt';

  @override
  String get virtCreateKindVmSub => 'qm · eine vollständige KVM-VM';

  @override
  String get virtCreateKindLxcSub =>
      'pct · teilt den Kernel des Hosts, leichter';

  @override
  String get virtCloudImage => 'Cloud-Image';

  @override
  String get virtCloudImageTip =>
      'Ein Datenträgerabbild mit vorinstalliertem System. Beim Erstellen der VM wird es kopiert und auf die unter „Speicher“ gewählte Größe erweitert. Beim ersten Start richtet cloud-init das System ein. Das Originalabbild bleibt unverändert.';

  @override
  String get virtNoCloudImagesLibvirt =>
      'Keine verwendbaren Cloud-Images vorhanden. Lege ein qcow2- oder raw-Abbild in einem Speicherpool ab (Upload über „Speicher“) und achte darauf, dass keine VM es verwendet.';

  @override
  String get virtNoCloudImagesPve =>
      'Keine verwendbaren Cloud-Images vorhanden. Lade ein qcow2-, raw- oder vmdk-Abbild in einen Speicher mit dem Inhaltstyp „Import“ hoch (erfordert PVE 8.2 oder neuer).';

  @override
  String get virtCreateWindowsTitle => 'Windows 11 benötigt UEFI und TPM 2.0';

  @override
  String get virtCreateWindowsBody =>
      'Wählen Sie oben UEFI und schalten Sie das TPM ein.';

  @override
  String get virtCreateWindowsNoTpm =>
      'Dieser Host hat kein Software-TPM (swtpm): installieren Sie es, um der VM eines zu geben.';

  @override
  String virtCreateImageSize(String size) {
    return 'Das Image ist $size groß: Die Festplatte muss mindestens so groß sein.';
  }

  @override
  String get virtCreateImageMissing => 'Wählen Sie ein Cloud-Image.';

  @override
  String get virtCreateIncomplete =>
      'Fülle zuerst alle orange markierten Felder aus.';

  @override
  String virtCreateOn(String host) {
    return 'Wird auf $host erstellt';
  }

  @override
  String get virtCiTip =>
      'Erstellt ein Konto mit sudo-Rechten. Die Anmeldung ist per Passwort, SSH-Schlüssel oder beidem möglich.';

  @override
  String get virtCiUserInvalid =>
      'Kleinbuchstaben, Ziffern, _ und -, beginnend mit einem Buchstaben oder _';

  @override
  String get virtCiCredentialsMissing =>
      'Legen Sie ein Passwort oder einen SSH-Schlüssel fest.';

  @override
  String get virtCiHostnamePve => 'Der Hostname ist der Name der VM.';

  @override
  String get virtCiStatic => 'Statisch';

  @override
  String get virtCiAddressInvalid =>
      'Eine IPv4-Adresse mit Präfix, etwa 10.0.0.5/24';

  @override
  String get virtCiGatewayInvalid => 'Eine IPv4-Adresse, etwa 10.0.0.1';

  @override
  String get virtCiDnsFromDhcp => 'Leer: von DHCP';

  @override
  String get virtCiDnsInvalid =>
      'IP-Adressen, getrennt durch Leerzeichen oder Kommas';

  @override
  String get virtCiSearch => 'Suchdomäne';

  @override
  String get virtCiSeedNote =>
      'Die Einstellungen werden in eine kleine ISO-Datei neben dem Datenträger geschrieben und als CD-ROM eingebunden. Beim Löschen der VM wird auch die ISO-Datei gelöscht. Gespeichert wird nur der Passwort-Hash.';

  @override
  String get virtCiNoToolTitle =>
      'Kein Werkzeug auf dem Host für die cloud-init-Daten';

  @override
  String virtCiNoToolBody(String tools) {
    return 'Installiere auf dem Host eines der folgenden Tools: $tools. Ohne cloud-init startet das Image ohne ein Konto, mit dem du dich anmelden kannst.';
  }

  @override
  String get virtHwCloudInitNote =>
      'Was cloud-init beim ersten Start liest. Kein Installationsmedium: hier wird nichts eingelegt.';

  @override
  String get virtHwCdromLater =>
      'Solange sie läuft, kommt das Laufwerk beim nächsten Start hinzu (SATA und IDE nehmen keins im Betrieb).';

  @override
  String virtCreateDiskKept(String size) {
    return 'Die Festplatte bleibt bei $size, der Größe des Images selbst, also größer als gewünscht: Eine Festplatte wird nie unter das System darauf verkleinert.';
  }

  @override
  String get virtCiEditTip =>
      'Konfiguriere die cloud-init-Einstellungen für diese VM: ein Konto mit sudo-Rechten, die Anmeldemethode, den Hostnamen und die Adresse.';

  @override
  String get virtCiForeignTitle =>
      'Dieser Seed enthält mehr, als diese App schreibt';

  @override
  String get virtCiForeignBody =>
      'Einstellungen, die andere Tools geschrieben haben (zum Beispiel Pakete, Befehle und weitere Konten), werden hier nicht angezeigt. Beim Speichern wird der Seed durch die Einstellungen auf dieser Seite ersetzt.';

  @override
  String get virtCiPasswordKept => 'Gesetzt. Leer lassen, um es zu behalten';

  @override
  String get virtCiRemovePassword => 'Passwort entfernen';

  @override
  String get virtCiRemovePasswordNote => 'Anmeldung nur mit SSH-Schlüssel';

  @override
  String get virtCiKeysAdded =>
      'Die Schlüssel werden dem Konto hinzugefügt. Wenn du hier einen Schlüssel entfernst, bleibt er im System erhalten und muss dort separat gelöscht werden. Bei einem geänderten Benutzernamen wird ein neues Konto angelegt; das alte bleibt bestehen.';

  @override
  String get virtCiEffectTitle => 'Wirkt beim nächsten Start';

  @override
  String get virtCiEffectLibvirt =>
      'Speichern schreibt einen neuen Seed mit neuer Instanz-ID.';

  @override
  String get virtCiEffectPve =>
      'PVE schreibt das cloud-init-Laufwerk sofort neu. Die Instanz-ID wird aus diesen Einstellungen erzeugt; jede Änderung führt daher zu einer neuen Instanz-ID.';

  @override
  String get virtCiNewInstance =>
      'Beim nächsten Start behandelt cloud-init das System als neue Instanz: Es setzt den Hostnamen neu, legt das Konto an, falls es fehlt, setzt sein Passwort, fügt die Schlüssel hinzu und schreibt die Netzwerkkonfiguration neu. Außerdem erzeugt es neue SSH-Hostschlüssel, SSH-Clients warnen also vor einem geänderten Hostschlüssel. Vor diesem Start ändert sich nichts.';

  @override
  String get virtCiSaved => 'Gespeichert. Wirkt beim nächsten Start.';

  @override
  String get virtSnapshotExternal => 'Nur Datenträger im laufenden Betrieb';

  @override
  String get virtSnapshotExternalTip =>
      'Die VM läuft weiter. Für jeden Datenträger wird im gewählten Speicherpool ein qcow2-Overlay erstellt, das die VM anschließend weiterverwendet.';

  @override
  String get virtSnapshotFormInternal => 'Intern (im Datenträgerbild)';

  @override
  String get virtSnapshotOverlayPool => 'Overlay-Pool';

  @override
  String get virtSnapshotOverlayBeside => 'Neben jeder Festplatte';

  @override
  String get virtSnapshotExternalNoMemory =>
      'Ein externer Snapshot enthält nie den Arbeitsspeicher: der Gast wird nicht gestoppt.';

  @override
  String get virtSnapshotChain => 'Datenträgerkette';

  @override
  String virtSnapshotChainDepth(String count) {
    return '$count Ebenen';
  }

  @override
  String get virtSnapshotChainFile => 'Datei';

  @override
  String get virtSnapshotChainActive => 'Wird jetzt verwendet';

  @override
  String get virtSnapshotChainBase => 'Basisabbild';

  @override
  String get virtSnapshotNoSupport =>
      'Der Speicher des Gastes unterstützt keine Snapshots, daher kann keiner erstellt werden.';

  @override
  String get virtSnapshotRevertChain =>
      'Beim Zurücksetzen innerhalb einer Snapshot-Kette wird das aktive Overlay in das Abbild übernommen. Alle danach erstellten Snapshots sind dann unbrauchbar. Zurücksetzen ist nur auf den neuesten Snapshot möglich.';

  @override
  String get virtSnapshotRevertHasChildren =>
      'Abgelehnt, solange ein späterer Snapshot auf diesem aufsitzt.';

  @override
  String get virtSnapshotDiff => 'Unterschiede zu jetzt';

  @override
  String get virtSnapshotDiffNone =>
      'Die Konfiguration ist seit diesem Snapshot unverändert.';

  @override
  String get virtSnapshotDiffShow => 'Mit jetzt vergleichen';

  @override
  String get virtSnapshotDiffGroupCpu => 'Prozessor';

  @override
  String get virtSnapshotDiffGroupMemory => 'Arbeitsspeicher';

  @override
  String get virtSnapshotDiffGroupDisks => 'Datenträger';

  @override
  String get virtSnapshotDiffGroupNic => 'Netzwerkschnittstellen';

  @override
  String get virtSnapshotDiffGroupFirmware => 'Firmware';

  @override
  String get virtSnapshotDiffGroupBoot => 'Start';

  @override
  String get virtSnapshotDiffGroupOther => 'Sonstiges';

  @override
  String virtSnapshotDiffValue(String after, String before) {
    return '$before → $after';
  }

  @override
  String get virtSnapshotDiffRemoved => 'entfernt';

  @override
  String get virtSnapshotDiffAdded => 'hinzugefügt';

  @override
  String virtSnapshotDiffAsk(String snapshot) {
    return 'Was sich ändert, wenn Sie auf $snapshot zurücksetzen:';
  }

  @override
  String virtSnapshotDiffHost(String error) {
    return 'Der Host konnte nicht sagen, was sich unterscheidet: $error';
  }

  @override
  String virtSnapshotExternalExists(String count) {
    return 'Der Gast liegt bereits auf $count Ebenen; dieser Snapshot fügt eine weitere hinzu.';
  }

  @override
  String get virtToTemplate => 'Als Vorlage verwenden';

  @override
  String get virtToTemplateNote =>
      'Eine Vorlage lässt sich nicht starten und nicht zurück in einen Gast verwandeln. Ihre Datenträger werden Basisabbilder, die ein verknüpfter Klon gemeinsam nutzt.';

  @override
  String virtToTemplateConfirm(String name) {
    return '$name in eine Vorlage umwandeln?';
  }

  @override
  String get virtToTemplateIrreversible =>
      'Das lässt sich nicht rückgängig machen: eine Vorlage kann nicht zurück in einen Gast verwandelt werden.';

  @override
  String get virtToTemplateStopped => 'Zuerst herunterfahren.';

  @override
  String get virtToTemplateSnapshots =>
      'Ein Gast mit Snapshots kann keine Vorlage werden.';

  @override
  String virtTemplateCreated(String name) {
    return '$name ist jetzt eine Vorlage';
  }

  @override
  String get virtTemplateTip =>
      'Eine Vorlage läuft erst, wenn sie geklont wurde.';

  @override
  String get virtCloneStorageSame => 'Wie die Quelle';

  @override
  String get virtCloneNodeSame => 'Wie die Quelle';

  @override
  String get virtCloneStorageContent =>
      'Dieser Speicher nimmt keine VM-Datenträger auf.';

  @override
  String get virtCloneStorageShared =>
      'Das Kopieren auf einen anderen Knoten braucht einen gemeinsamen Speicher.';

  @override
  String get virtCloneNodeUnknown => 'Dieser Host hat keinen solchen Knoten.';

  @override
  String get virtCloneLinkedTarget =>
      'Ein verknüpfter Klon nutzt die Datenträger der Vorlage, kann also keinen Speicher und keinen Knoten nennen.';

  @override
  String get virtBackupJobs => 'Sicherungsaufträge';

  @override
  String get virtBackupJobsNone =>
      'Kein geplanter Sicherungsauftrag. Legen Sie einen an, um Gäste regelmäßig zu sichern.';

  @override
  String get virtBackupJobNew => 'Neuer Auftrag';

  @override
  String get virtBackupJobRun => 'Jetzt ausführen';

  @override
  String get virtBackupJobRunAsk => 'Diesen Sicherungsauftrag jetzt starten?';

  @override
  String virtBackupJobDeleteAsk(String id) {
    return 'Sicherungsauftrag $id löschen? Die erstellten Sicherungen bleiben.';
  }

  @override
  String get virtBackupJobSaved => 'Auftrag gespeichert';

  @override
  String get virtBackupJobDeleted => 'Auftrag gelöscht';

  @override
  String get virtBackupJobStarted => 'Sicherungsauftrag gestartet';

  @override
  String get virtBackupSchedule => 'Zeitplan';

  @override
  String get virtBackupScheduleHelp =>
      'Eine Teilmenge der systemd-Kalenderereignisse: 02:30, mon..fri 02:30, sat 03:00, daily, hourly, */15.';

  @override
  String get virtBackupScheduleInvalid =>
      'Kein Zeitplan, den der Host annimmt.';

  @override
  String virtBackupScheduleNext(String times) {
    return 'Nächste Läufe: $times';
  }

  @override
  String get virtBackupSelection => 'Gäste';

  @override
  String get virtBackupSelectionAll => 'Alle Gäste';

  @override
  String get virtBackupSelectionList => 'Ausgewählte Gäste';

  @override
  String get virtBackupSelectionNone => 'Wählen Sie mindestens einen Gast.';

  @override
  String get virtBackupMail => 'Benachrichtigung';

  @override
  String get virtBackupNotesTemplate => 'Sicherungsnotizen';

  @override
  String virtBackupNotesTemplateTip(String vars) {
    return 'Die Notizen werden jeder Sicherung des Auftrags hinzugefügt. Ersetzt werden: $vars.';
  }

  @override
  String get virtBackupPrune => 'Aufbewahrung';

  @override
  String get virtBackupPruneTip =>
      'PVEs Aufbewahrungsoptionen, z. B. keep-last=7,keep-daily=4. Leer: die des Speichers oder des Knotens.';

  @override
  String get virtBackupJobNode => 'Knoten';

  @override
  String get virtBackupJobNodeAny => 'Jeder Knoten';

  @override
  String get virtBackupEnabled => 'Aktiviert';

  @override
  String get virtBackupOptions => 'Optionen';

  @override
  String get virtBackupProtect => 'Schützen';

  @override
  String get virtBackupProtectTip =>
      'Eine geschützte Sicherung wird nicht aufgeräumt und kann nicht gelöscht werden, solange der Schutz besteht.';

  @override
  String get virtBackupEditNotes => 'Notizen';

  @override
  String get virtBackupSaveNotes => 'Speichern';

  @override
  String get virtBackupEdited => 'Sicherung aktualisiert';

  @override
  String get virtBackupRestoreStorage => 'Auf Speicher wiederherstellen';

  @override
  String get virtBackupRestoreStorageSame => 'Wie in der Sicherung';

  @override
  String get virtCloneStorageMissing =>
      'Kein Speicher auf diesem Knoten nimmt VM-Datenträger auf.';

  @override
  String get virtBackupCompress => 'Kompression';

  @override
  String get virtBackupUnprotect => 'Schutz aufheben';

  @override
  String get virtBackupModeStops =>
      'suspend und stop unterbrechen einen laufenden Gast während der Kopie.';

  @override
  String get virtBackupScheduleValidate => 'Beim Host prüfen';

  @override
  String virtBackupSelected(int count) {
    return '$count ausgewählt';
  }

  @override
  String get virtBackupExcludeTip =>
      'Alle Gäste des Knotens werden gesichert. Schalten Sie einen ab, um ihn auszulassen.';

  @override
  String virtNetEditAsk(int count) {
    return 'Das laufende Netzwerk bleibt bis zum Neustart unverändert. Beim Neustart wird die Verbindung der $count VMs in diesem Netzwerk unterbrochen.';
  }

  @override
  String get virtNetEditAskNoGuest =>
      'Das laufende Netzwerk bleibt bis zum Neustart unverändert.';

  @override
  String get virtNetEditRestart => 'Neu starten, um jetzt anzuwenden';

  @override
  String get virtNetEditRestartNote =>
      'Die VMs darauf verlieren während des Neustarts ihr Netzwerk.';

  @override
  String get virtNetEditPending =>
      'Die Definition enthält eine Änderung, die das laufende Netzwerk noch nicht übernommen hat.';

  @override
  String get virtNetRestart => 'Neu starten';

  @override
  String virtNetRestartAsk(String name, int count) {
    return '$name neu starten? Die VMs darauf ($count) verlieren ihr Netzwerk, bis es wieder läuft.';
  }

  @override
  String virtNetRestartAskNone(String name) {
    return '$name neu starten? Nichts hängt daran.';
  }

  @override
  String get virtNetHosts => 'Statische Adressen';

  @override
  String get virtNetHostAdd => 'Adresse hinzufügen';

  @override
  String get virtNetHostMac => 'MAC';

  @override
  String get virtNetHostIp => 'Adresse';

  @override
  String get virtNetHostName => 'Name (optional)';

  @override
  String get virtNetHostEmpty =>
      'Für keine MAC-Adresse wurde eine feste IP-Adresse eingerichtet. Alle VMs erhalten ihre IP-Adresse aus dem DHCP-Bereich.';

  @override
  String get virtNetHostOthers =>
      'Jede andere VM bekommt eine aus dem DHCP-Bereich.';

  @override
  String get virtNetHostInvalid =>
      'Eine MAC, Adresse oder ein Name, den der Host ablehnen würde, oder dieselbe MAC doppelt.';

  @override
  String get virtNetManagementIface =>
      'Diese Schnittstelle trägt die eigene Adresse des Hosts. Sie zu bearbeiten oder anzuwenden würde die Verbindung zum Host trennen.';

  @override
  String get virtNetManagementTip =>
      'Diese Schnittstelle überträgt den Verwaltungsverkehr des Hosts oder liegt unter einer Schnittstelle, die das tut. Die App ändert sie nicht.';

  @override
  String get virtNetPhysicalTip =>
      'Eine physische Schnittstelle gehört dem Host: die App bearbeitet nur Bridges.';

  @override
  String get virtNetVlanAware => 'VLAN-aware';

  @override
  String get virtCiExpire => 'Passwort läuft ab';

  @override
  String get virtCiExpireNote =>
      'Bei der ersten Anmeldung damit muss ein neues gesetzt werden. Nur libvirt: PVE schreibt \"expire: false\" und bietet dafür keine Option.';

  @override
  String get virtCiSearchHint => 'lab.example dev.lab.example';

  @override
  String get virtCiSearchTip =>
      'Mehrere, durch Leerzeichen getrennt; resolv.conf behält die ersten paar.';

  @override
  String virtCiNicsTip(int count) {
    return '$count NICs in der Netzwerkkonfiguration des Seeds; das Formular bearbeitet die erste.';
  }

  @override
  String get virtUsbByVendor => 'Nach Hersteller und Produkt';

  @override
  String get virtUsbByAddress => 'Nach Adresse';

  @override
  String get virtUsbAddressTip =>
      'Das Gerät folgt dieser Adresse: was dort angesteckt ist, wird an die VM gegeben. libvirt benennt ein USB-hostdev über Bus- und Gerätenummer.';

  @override
  String virtUsbPortNote(int bus, String port) {
    return 'Bus $bus · Port $port';
  }

  @override
  String get virtSbUnsupported =>
      'Die Firmware-Deskriptoren des Hosts enthalten keine Secure-Boot-Firmware mit registrierten Schlüsseln, daher kann eine Domain damit nicht starten.';

  @override
  String get virtCreateSecureBoot => 'Secure Boot';

  @override
  String get virtCreateSecureBootNote =>
      'Nur signierte Kernel und Bootloader werden gestartet.';

  @override
  String virtUsbAddressNote(int bus, int device) {
    return 'Bus $bus · Gerät $device';
  }

  @override
  String get virtHwRevertPendingTitle => 'Ausstehende Änderungen verwerfen';

  @override
  String virtHwRevertPendingBody(String name) {
    return '$name wird auf den laufenden Stand zurückgesetzt: die Definition wird aus der laufenden neu geschrieben, und der nächste Start bekommt genau das, was dieser hat. NVRAM-Datei und Firmware bleiben unverändert.';
  }

  @override
  String virtHwRevertAllAsk(String name) {
    return 'Alle Änderungen verwerfen, die auf den nächsten Start von $name warten?';
  }

  @override
  String get virtBackupPlanNew => 'Neuer Plan';

  @override
  String get virtBackupPlanNewTip =>
      'Ein Zeitplan, der nur diesen Gast sichert.';

  @override
  String virtBackupPlanOthers(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Sichert auch $count weitere Gäste',
      one: 'Sichert auch 1 weiteren Gast',
      zero: 'Kein anderer Gast',
    );
    return '$_temp0';
  }

  @override
  String get reduceMotion => 'Bewegung reduzieren';

  @override
  String get copyLink => 'Link kopieren';

  @override
  String funcNeedsAgentHttps(String func) {
    return 'Für $func ist eine HTTPS-Verbindung zu diesem Monitor erforderlich. Alternativ muss HTTP sowohl im Monitor als auch in dieser App erlaubt sein.';
  }

  @override
  String get monitorAccess => 'Zugriff';

  @override
  String get monitorChangePassword => 'Passwort ändern';

  @override
  String get monitorNewPassword => 'Neues Passwort';

  @override
  String get monitorCurrentPassword => 'Dein aktuelles Passwort';

  @override
  String get monitorPasswordTooShort => 'Mindestens 8 Zeichen';

  @override
  String get monitorPasswordMismatch => 'Die Passwörter stimmen nicht überein';

  @override
  String get monitorErrReauth => 'Dein Passwort war falsch.';

  @override
  String get monitorPasswordNotSaved =>
      'Das Passwort wurde auf dem Monitor geändert, aber die App konnte es nicht speichern. Aktualisieren Sie das Monitor-Passwort in den Einstellungen dieses Servers.';

  @override
  String get firewall => 'Firewall';

  @override
  String get firewallLinuxOnly =>
      'Die Firewall-Verwaltung unterstützt Linux-Server mit ufw oder firewalld.';

  @override
  String get firewallNeedsRoot =>
      'Zum Lesen der Firewall-Regeln sind Root-Rechte nötig. Gib das sudo-Passwort ein, um fortzufahren.';

  @override
  String get firewallIncoming => 'Eingehend';

  @override
  String get firewallOutgoing => 'Ausgehend';

  @override
  String get firewallRouted => 'Weitergeleitet';

  @override
  String get firewallDefaultPolicy => 'Standardrichtlinie';

  @override
  String get firewallLogging => 'Protokollierung';

  @override
  String get firewallRules => 'Regeln';

  @override
  String get firewallRule => 'Regel';

  @override
  String get firewallAddRule => 'Regel hinzufügen';

  @override
  String get firewallAnywhere => 'Überall';

  @override
  String firewallFromFmt(String source) {
    return 'von $source';
  }

  @override
  String get firewallFrom => 'Von';

  @override
  String get firewallTo => 'An';

  @override
  String get firewallProtocol => 'Protokoll';

  @override
  String get firewallInterface => 'Schnittstelle';

  @override
  String get firewallComment => 'Kommentar';

  @override
  String get firewallAppProfile => 'App-Profil';

  @override
  String get firewallPrepend => 'Vor alle anderen Regeln setzen';

  @override
  String get firewallIpv6Off =>
      'IPv6 ist aus (IPV6=no): v6-Regeln werden nicht geladen.';

  @override
  String get firewallReload => 'Neu laden';

  @override
  String get firewallNothingMatched =>
      'Gib einen Port, ein App-Profil, eine Adresse oder eine Schnittstelle an.';

  @override
  String get firewallInvalidPort =>
      'Ungültiger Port. Verwende 22, 80,443 oder 6000:6010.';

  @override
  String get firewallTooManyPorts =>
      'Höchstens 15 Ports; ein Bereich zählt als zwei.';

  @override
  String get firewallPortsNeedProtocol =>
      'Eine Portliste oder ein Portbereich benötigt tcp oder udp.';

  @override
  String get firewallInvalidAddress =>
      'Ungültige Adresse. Verwende eine IP-Adresse oder ein Netz wie 192.168.1.0/24.';

  @override
  String get firewallMixedIpVersions =>
      'Von und An müssen beide IPv4 oder beide IPv6 sein.';

  @override
  String get firewallInvalidInterface => 'Ungültiger Schnittstellenname.';

  @override
  String get firewallInvalidComment =>
      'Der Kommentar darf kein \' und keine Zeilenumbrüche enthalten.';

  @override
  String get firewallInvalidProtocol => 'Nicht unterstütztes Protokoll.';

  @override
  String get firewallInterfaceIn => 'Eingehende Schnittstelle';

  @override
  String get firewallInterfaceOut => 'Ausgehende Schnittstelle';

  @override
  String get firewallSourcePort => 'Quellport';

  @override
  String get firewallMoreOptions => 'Weitere Optionen';

  @override
  String get firewallNoneInstalled =>
      'Weder ufw noch firewalld ist auf diesem Server installiert. Installiere eines davon mit dem Paketmanager des Systems, zum Beispiel `apt install ufw` oder `dnf install firewalld`.';

  @override
  String get firewallKeepAccess => 'Zuerst die Ports dieser App offen halten';

  @override
  String firewallWillRefuseFmt(String access) {
    return '$access: Neue Verbindungen dieser App werden abgelehnt. Die bestehende Verbindung bleibt, bis sie abbricht.';
  }

  @override
  String firewallMayRefuseFmt(String access) {
    return '$access: Neue Verbindungen dieser App können abgelehnt werden. Ob das geschieht, hängt von der Quell-IP-Adresse oder der eingehenden Netzwerkschnittstelle ab. Die App kann das nicht im Voraus feststellen.';
  }

  @override
  String firewallRateLimitedFmt(String access) {
    return '$access: Verbindungen werden begrenzt. Eine Adresse, die innerhalb von 30 Sekunden 6 oder mehr öffnet, wird abgelehnt, und diese App verbindet sich unter Umständen so oft neu.';
  }

  @override
  String get firewallConflict =>
      'ufw und firewalld sind beide aktiv. Beide schreiben die Regeln des Kernels, und das zuletzt geladene entscheidet, was durchkommt.';

  @override
  String get firewallDefaultZone => 'Standard-Zone';

  @override
  String get firewallZone => 'Zone';

  @override
  String get firewallTarget => 'Ziel';

  @override
  String get firewallMasquerade => 'Masquerading';

  @override
  String get firewallServices => 'Dienste';

  @override
  String get firewallPorts => 'Ports';

  @override
  String get firewallSources => 'Quellen';

  @override
  String get firewallInterfaces => 'Schnittstellen';

  @override
  String get firewallRichRules => 'Rich Rules';

  @override
  String get firewallForwardPorts => 'Weitergeleitete Ports';

  @override
  String get firewallRuntimeOnly => 'nur runtime';

  @override
  String get firewallPermanentOnly => 'nur permanent';

  @override
  String get firewallThisConnection => 'diese Verbindung';

  @override
  String get firewallDefaultTag => 'Standard';

  @override
  String get firewallDrift =>
      'Was gerade gilt, weicht von der gespeicherten Konfiguration ab. Ein reload oder Neustart ersetzt es durch die gespeicherte.';

  @override
  String firewallDriftLockoutFmt(String access) {
    return 'Nach einem reload oder Neustart wird $access abgelehnt: Die gespeicherte Konfiguration lässt es nicht durch.';
  }

  @override
  String get firewallSaveRuntime => 'Als permanent speichern';

  @override
  String get firewallReloadLoses =>
      'Nicht als permanent gespeicherte Änderungen gehen verloren.';

  @override
  String get firewallPanic =>
      'Der panic-Modus ist an: Jedes Paket wird verworfen.';

  @override
  String get firewallPanicOff => 'panic-Modus ausschalten';

  @override
  String get firewallStoppedNote =>
      'firewalld ist gestoppt. Änderungen werden gespeichert und gelten, sobald es startet.';

  @override
  String get firewallInvalidSource =>
      'Ungültige Quelle. Verwende eine Adresse, ein Netz wie 192.168.1.0/24, ipset:NAME oder eine MAC-Adresse.';

  @override
  String get firewallInvalidRichRule =>
      'Eine Rich Rule beginnt mit \"rule\" und steht in einer Zeile.';

  @override
  String get firewallInvalidForwardPort =>
      'Verwende port=80:proto=tcp:toport=8080, mit toport, toaddr oder beidem.';

  @override
  String get virtCreateVmidInvalid => 'Eine VMID von 100 bis 999999999.';

  @override
  String get virtCreateNodeOffline => 'Dieser Knoten ist nicht online.';

  @override
  String get virtCreateMediaMissing =>
      'Dieses Installationsmedium ist nicht auf diesem Host.';

  @override
  String get virtCreateNetworkMissing =>
      'Ein neuer Gast kann dieses Netzwerk nicht nutzen.';

  @override
  String get virtCreateNotOffered =>
      'Dieser Host bietet das für eine neue VM nicht an.';

  @override
  String get virtCreateSecureBootNeedsUefi => 'Secure Boot benötigt UEFI.';

  @override
  String get virtGuestNotStopped => 'Zuerst herunterfahren.';

  @override
  String get virtGuestIsTemplate => 'Es ist bereits eine Vorlage.';

  @override
  String get virtCreateImageBigger =>
      'Das Image ist größer als die Festplatte: Machen Sie die Festplatte mindestens so groß.';

  @override
  String get virtBackupIssueStorage =>
      'Dieser Speicher nimmt auf diesem Knoten keine Backups auf.';

  @override
  String get virtBackupIssueOption =>
      'Kein Modus und keine Kompression, die PVE annimmt.';

  @override
  String get virtBackupIssueNodeOffline =>
      'Der Knoten des Jobs ist nicht online.';

  @override
  String get programWaiting => 'Wartet auf deine Aktion';

  @override
  String get programWaitingPermission => 'Wartet auf deine Zustimmung';

  @override
  String get programWaitingQuestion => 'Wartet auf deine Antwort';

  @override
  String get programWaitingAuth => 'Wartet darauf, dass du dich anmeldest';

  @override
  String get programStatus => 'Programmstatus';

  @override
  String get programIdle => 'Inaktiv';

  @override
  String get programThisShell => 'Diese Shell';

  @override
  String get programProgress => 'Fortschritt';

  @override
  String get programCommandRunning => 'Ein Befehl wird ausgeführt';

  @override
  String get programCommandSucceeded => 'Der letzte Befehl war erfolgreich';

  @override
  String programCommandFailed(int code) {
    return 'Der letzte Befehl wurde mit $code beendet';
  }

  @override
  String get programStatusAlerts =>
      'Benachrichtigen, wenn ein Programm Sie benötigt';

  @override
  String get programStatusAlertsTip =>
      'Für Terminals im Hintergrund: wenn ein Programm meldet, dass es auf Sie wartet, abgeschlossen ist oder fehlgeschlagen ist (OSC 7501, OSC 9;4), oder wenn ein mindestens 30 Sekunden laufender Befehl endet (OSC 133).';

  @override
  String get termLineHeight => 'Zeilenhöhe';

  @override
  String get termLineHeightTip =>
      'Der Platz, den eine Terminalzeile einnimmt, als Vielfaches der Schriftgröße von 1,0 bis 2,0. Wie die Schriftgröße beeinflusst sie, wie viele Zeilen hineinpassen.';

  @override
  String get termFontTip =>
      'Ohne ausgewählte Schriftdatei verwendet das Terminal die Monospace-Schrift des Systems und für fehlende Glyphen Schriftarten mit CJK- und Emoji-Glyphen.';

  @override
  String get termPalette => 'Farbpalette';

  @override
  String get termPaletteLight => 'Helle Palette';

  @override
  String get termPaletteDark => 'Dunkle Palette';

  @override
  String get termPaletteTip =>
      'Windows-Terminal-, iTerm2- oder ServerBox-JSON-Paletten importieren. Designpakete (.fsbt) ändern keine Terminalfarben.';

  @override
  String get termPaletteApplyBoth => 'Auf Hell & Dunkel anwenden';

  @override
  String termPaletteShowAll(int count) {
    return 'Alle anzeigen ($count)';
  }

  @override
  String get termPaletteCollapse => 'Weniger anzeigen';

  @override
  String get termPaletteDragHere => 'Hierher ziehen';

  @override
  String get termPaletteFileTooLarge => 'Palettendatei ist zu groß.';

  @override
  String termPaletteLimitReached(int max) {
    return 'Maximale Anzahl importierter Paletten ($max) erreicht. Lösche zuerst eine bestehende benutzerdefinierte Palette.';
  }

  @override
  String get termPaletteEmptyFile => 'Die Palettendatei ist leer.';

  @override
  String get termPaletteBinaryUnsupported =>
      'Diese Datei ist kein UTF-8-Text. Binäre .itermcolors-Dateien werden nicht unterstützt; als XML-.itermcolors oder JSON exportieren.';

  @override
  String get termPaletteUnsupportedFormat =>
      'Keine gültige ServerBox-Terminalpalette, kein Windows-Terminal-Schema und keine iTerm2-Farbdatei.';

  @override
  String termPaletteUnsupportedVersion(String version) {
    return 'Nicht unterstützte Palettenversion ($version).';
  }

  @override
  String get termPaletteMissingLightDark =>
      'Eine ServerBox-Palette muss dunkle und helle Farbzuordnungen enthalten.';

  @override
  String get termPaletteNoWtSchemes =>
      'Keine gültigen Windows-Terminal-Schemata in dieser Datei gefunden.';

  @override
  String termPaletteInvalidColor(String key) {
    return 'Fehlende oder ungültige Farbe „$key“.';
  }

  @override
  String termPaletteUnsupportedColorSpace(String space) {
    return 'Nicht unterstützter iTerm2-Farbraum „$space“. Nur sRGB und Calibrated werden unterstützt.';
  }

  @override
  String get termFollowAppBg => 'App-Design-Hintergrund verwenden';

  @override
  String get termFollowAppBgTip =>
      'Die Hintergrundfarbe des App-Designs statt der Palette verwenden, wenn beide denselben Hell- oder Dunkelmodus nutzen.';

  @override
  String get netSpeed => 'Netzgeschwindigkeit';

  @override
  String get inRange => 'im Zeitraum';

  @override
  String threadsFmt(int count) {
    return '$count Threads';
  }

  @override
  String get workspace => 'Arbeitsbereich';

  @override
  String get workspaceTroubleshoot => 'Fehlersuche';

  @override
  String workspaceNotConnected(String server) {
    return '$server ist nicht verbunden';
  }

  @override
  String get workspaceConnectHint =>
      'Dieser Server ist so eingestellt, dass er sich beim Start nicht verbindet.';

  @override
  String workspaceAllTabs(int count) {
    return 'Alle Tabs ($count)';
  }

  @override
  String get workspaceAsleep => 'Nicht verbunden';

  @override
  String workspaceClosed(String what) {
    return '$what wurde geschlossen';
  }

  @override
  String get workspaceClosePane => 'Bereich schließen';

  @override
  String get workspaceClosePaneHint =>
      'Schließt alle Tabs darin; kann rückgängig gemacht werden';

  @override
  String get workspaceDropLeft => 'Links';

  @override
  String get workspaceDropRight => 'Rechts';

  @override
  String get workspaceDropTop => 'Oben';

  @override
  String get workspaceDropBottom => 'Unten';

  @override
  String get workspaceDropMerge => 'Diesem Bereich hinzufügen';

  @override
  String get workspaceEmpty => 'Leerer Arbeitsbereich';

  @override
  String get workspaceEmptyTemplate =>
      'Ein leerer Arbeitsbereich hat kein Layout zum Speichern';

  @override
  String workspaceFromTemplate(String template, String server) {
    return 'Neuer Arbeitsbereich aus „$template“ auf $server';
  }

  @override
  String get workspaceHidden => 'Ausgeblendet';

  @override
  String get workspaceMaximize => 'Maximieren';

  @override
  String workspaceMaximized(int pane, int hidden) {
    return 'Bereich $pane maximiert, $hidden ausgeblendet';
  }

  @override
  String workspaceMaximizeHint(String keys) {
    return '$keys oder Doppelklick auf die Tab-Leiste';
  }

  @override
  String get workspaceNewEmpty => 'Neuer leerer Arbeitsbereich';

  @override
  String get workspaceNewPane => 'Neuer Bereich';

  @override
  String get workspaceNewTab => 'Neuer Tab';

  @override
  String get workspaceNewTabFocused => 'Neuer Tab · im fokussierten Bereich';

  @override
  String get workspaceNoMatch => 'Keine Treffer';

  @override
  String get workspaceNothingToReopen => 'Nichts zum erneuten Öffnen';

  @override
  String workspacePane(int index) {
    return 'Bereich $index';
  }

  @override
  String get workspacePaneActions => 'Bereichsaktionen';

  @override
  String workspacePaneCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Bereiche',
      one: '1 Bereich',
    );
    return '$_temp0';
  }

  @override
  String get workspacePanes => 'Bereiche';

  @override
  String workspacePanesHead(String workspace) {
    return '$workspace · zwei Bereiche werden angezeigt; der angetippte erhält den Fokus';
  }

  @override
  String workspacePaneTabs(int index) {
    return 'Tabs von Bereich $index';
  }

  @override
  String workspacePickView(String server) {
    return 'Neuer Tab auf $server · Ansicht wählen';
  }

  @override
  String get workspaceQuickOpen => 'Schnell öffnen';

  @override
  String get workspaceQuickOpenHead =>
      'Schnell öffnen · Enter öffnet den ersten Treffer';

  @override
  String get workspaceQuickOpenHint =>
      'Server, Ansichten, Tabs oder Arbeitsbereiche, z. B. db docker';

  @override
  String get workspaceRestore => 'Wiederherstellen';

  @override
  String get workspaceSaveTemplate => 'Layout als Vorlage speichern';

  @override
  String get workspaceSeamTip =>
      'Ziehen zum Ändern der Größe, Doppelklick zum Angleichen';

  @override
  String get workspaceSplitDown => 'Nach unten teilen';

  @override
  String get workspaceSplitRight => 'Nach rechts teilen';

  @override
  String get workspaceSwitchTo => 'Wechseln zu';

  @override
  String get workspaceSwitchWorkspace => 'Arbeitsbereich wechseln';

  @override
  String workspaceSyncBar(int count) {
    return 'Eingabe synchronisieren: Eingaben gehen an die $count Terminals dieses Arbeitsbereichs';
  }

  @override
  String get workspaceSyncOff => 'Eingabesynchronisierung beenden';

  @override
  String get workspaceSyncOn => 'Eingabe an alle Terminals senden';

  @override
  String get workspaceSyncOnToast =>
      'Eingabesynchronisierung an: Eingaben in einem Terminal gehen an alle Terminals dieses Arbeitsbereichs';

  @override
  String get workspaceSyncOffToast => 'Eingabesynchronisierung aus';

  @override
  String workspaceTemplateOf(String workspace) {
    return 'Layout von $workspace';
  }

  @override
  String workspaceTemplateSaved(String name) {
    return 'Vorlage „$name“ gespeichert';
  }

  @override
  String get workspaceTemplatesHead =>
      'Layoutvorlagen · neuer Arbeitsbereich auf dem Server des fokussierten Bereichs';

  @override
  String get workspaceMoveTo => 'In Arbeitsbereich verschieben';

  @override
  String workspaceMoved(String server, String workspace) {
    return 'Terminal $server nach „$workspace“ verschoben, weiterhin verbunden';
  }

  @override
  String get workspaceNew => 'Neuer Arbeitsbereich';

  @override
  String get workspaceIntoFocused => 'In den fokussierten Bereich';

  @override
  String get keybindings => 'Tastenkürzel';

  @override
  String get kbSearchHint => 'Befehle, Tasten oder Geltungsbereiche suchen';

  @override
  String get kbOnlyModified => 'Nur geänderte';

  @override
  String get kbResetAll => 'Alle auf Standard zurücksetzen';

  @override
  String get kbResetAllAsk =>
      'Alle Tastenkürzel dieser Plattform auf den Standard zurücksetzen?';

  @override
  String get kbResetDone => 'Standard-Tastenkürzel wiederhergestellt';

  @override
  String get kbResetOne => 'Auf Standard zurücksetzen';

  @override
  String get kbUnassigned => 'Nicht belegt';

  @override
  String get kbFixed => 'Fest';

  @override
  String get kbModified => 'Geändert';

  @override
  String get kbDefault => 'Standard';

  @override
  String get kbFixedHint => 'Diese Tasten können nicht geändert werden';

  @override
  String get kbNote =>
      'Shortcuts für Arbeitsbereiche funktionieren nur in einem Arbeitsbereich. Globale Shortcuts, etwa zum Öffnen der Einstellungen, funktionieren auf jeder Seite. In Terminals außerhalb eines Arbeitsbereichs werden Shortcuts für Arbeitsbereichs-, Einstellungs- und Server-Tab-Aktionen an die shell weitergegeben, da diese Aktionen dort nicht verfügbar sind. Kopieren, Einfügen und Alles auswählen sind Terminalfunktionen und keine konfigurierbaren Shortcuts.';

  @override
  String kbCurrent(String keys, String scope) {
    return 'Aktuell: $keys · Geltungsbereich: $scope';
  }

  @override
  String get kbPress => 'Tastenkombination drücken';

  @override
  String get kbRecordHint =>
      'Enter zum Bestätigen, Esc zum Abbrechen. Geht der Fokus verloren, tippe auf das Feld oben und drücke erneut.';

  @override
  String kbConflict(String name, String scope) {
    return 'Konflikt mit „$name“ ($scope)';
  }

  @override
  String get kbConflictNote =>
      'Beim Bestätigen wird diese Kombination vom anderen Befehl entfernt.';

  @override
  String get kbRemove => 'Tastenkürzel entfernen';

  @override
  String kbChanged(String name, String keys) {
    return '„$name“ ist jetzt $keys';
  }

  @override
  String get kbScopeGlobal => 'Global';

  @override
  String get kbScopeSettings => 'Einstellungsseite';

  @override
  String get kbScopeServerTab => 'Server-Tab';

  @override
  String get kbWsSplitRight => 'Arbeitsbereich: nach rechts teilen';

  @override
  String get kbWsSplitDown => 'Arbeitsbereich: nach unten teilen';

  @override
  String get kbWsFocusLeft => 'Arbeitsbereich: Bereich links fokussieren';

  @override
  String get kbWsFocusRight => 'Arbeitsbereich: Bereich rechts fokussieren';

  @override
  String get kbWsFocusUp => 'Arbeitsbereich: Bereich oben fokussieren';

  @override
  String get kbWsFocusDown => 'Arbeitsbereich: Bereich unten fokussieren';

  @override
  String get kbWsNewTab => 'Arbeitsbereich: neuer Tab';

  @override
  String get kbWsCloseTab => 'Arbeitsbereich: Tab schließen';

  @override
  String get kbWsNextTab => 'Arbeitsbereich: nächster Tab';

  @override
  String get kbWsPrevTab => 'Arbeitsbereich: vorheriger Tab';

  @override
  String get kbWsTabs => 'Arbeitsbereich: Tabs des fokussierten Bereichs';

  @override
  String get kbWsReopenTab => 'Arbeitsbereich: geschlossenen Tab wieder öffnen';

  @override
  String get kbWsMaximize =>
      'Arbeitsbereich: Bereich maximieren oder wiederherstellen';

  @override
  String get kbWsSync => 'Arbeitsbereich: Eingabe an alle Terminals senden';

  @override
  String get kbWsQuickOpen => 'Arbeitsbereich: schnell öffnen';

  @override
  String get kbWsSwitcher => 'Arbeitsbereich: Arbeitsbereich wechseln';

  @override
  String get kbHomeTab => 'Start: zu Tab 1–9 wechseln';

  @override
  String get kbAppSettings => 'Einstellungen öffnen';

  @override
  String get kbSettingsSearch => 'Einstellungen: suchen';

  @override
  String get kbServerPrev => 'Server: vorheriger Server';

  @override
  String get kbServerNext => 'Server: nächster Server';

  @override
  String get kbServerList => 'Server: Serverliste';

  @override
  String get kbServerClose => 'Server: Details schließen';

  @override
  String get storageTitle => 'Speicher';

  @override
  String get storageLinuxOnly =>
      'Die Speicherverwaltung unterstützt derzeit Linux-Server.';

  @override
  String get storageDisks => 'Laufwerke';

  @override
  String get storageRaid => 'RAID-Verbund';

  @override
  String get storagePools => 'ZFS-Pools';

  @override
  String get storageNoFilesystem => 'Kein Dateisystem';

  @override
  String storageUsage(Object total, Object used) {
    return '$used von $total';
  }

  @override
  String storageFree(Object size) {
    return '$size frei';
  }

  @override
  String get storageBusyMounted => 'In Verwendung';

  @override
  String get storageBusySwap => 'Auslagerungsspeicher';

  @override
  String get storageBusyRaid => 'In einem RAID-Verbund';

  @override
  String get storageBusyPool => 'In einem Pool';

  @override
  String get storageBusyVolume => 'Enthält ein Volume';

  @override
  String get storageBusyReadOnly => 'Schreibgeschützt';

  @override
  String get storageBusySystem => 'Systempartition';

  @override
  String get storageSystemMount =>
      'Das System verwendet diesen Einhängepunkt; er bleibt eingehängt.';

  @override
  String get storageNotMounted => 'Dort ist nichts mehr eingehängt.';

  @override
  String get storageMount => 'Einhängen';

  @override
  String get storageUnmount => 'Aushängen';

  @override
  String get storageFormat => 'Formatieren';

  @override
  String get storageInitialize => 'Initialisieren';

  @override
  String get storageSmartTest => 'SMART-Test';

  @override
  String get storageFilesystem => 'Dateisystem';

  @override
  String get storageLabel => 'Bezeichnung';

  @override
  String get storageMountpoint => 'Einhängepunkt';

  @override
  String get storageMountPersist =>
      'Bei jedem Start erneut einhängen (/etc/fstab)';

  @override
  String get storageMountOwn =>
      'ServerBox hier schreiben lassen (für Sicherungen)';

  @override
  String get storageName => 'Bezeichnung';

  @override
  String get storageLevel => 'RAID-Level';

  @override
  String get storageLayout => 'Speicherlayout';

  @override
  String storagePickDevices(Object count) {
    return 'Wähle mindestens $count Geräte. Ihre Daten gehen verloren.';
  }

  @override
  String get storageCreateRaid => 'RAID-Verbund erstellen';

  @override
  String storageCreateRaidBody(Object devices, Object level, Object name) {
    return 'Erstellt /dev/$name (RAID $level) aus $devices. Alle darauf gespeicherten Daten gehen verloren.';
  }

  @override
  String get storageCreatePool => 'Pool erstellen';

  @override
  String storageCreatePoolBody(Object devices, Object layout, Object name) {
    return 'Erstellt den Pool $name ($layout) aus $devices. Alle darauf gespeicherten Daten gehen verloren.';
  }

  @override
  String storageFormatBody(Object device) {
    return 'Erstellt ein neues Dateisystem auf $device. Alle darauf gespeicherten Daten gehen verloren.';
  }

  @override
  String storageInitializeBody(Object device) {
    return 'Löscht $device und erstellt eine Partition über das gesamte Laufwerk. Alle darauf gespeicherten Daten gehen verloren.';
  }

  @override
  String storageMountBody(Object device, Object mountpoint) {
    return 'Hängt $device unter $mountpoint ein.';
  }

  @override
  String storageUnmountBody(Object mountpoint) {
    return 'Hängt $mountpoint aus und beendet das automatische Einhängen beim Start.';
  }

  @override
  String storageSmartTestBody(Object device) {
    return 'Startet einen kurzen Selbsttest auf $device. Er dauert einige Minuten; Fortschritt und Ergebnis erscheinen hier.';
  }

  @override
  String get storageAddMember => 'Laufwerk hinzufügen';

  @override
  String storageAddMemberBody(Object array, Object device) {
    return 'Fügt $device zu /dev/$array hinzu: Es ersetzt ein ausgefallenes Mitglied oder wartet als Ersatzlaufwerk. Die gespeicherten Daten gehen verloren.';
  }

  @override
  String get storageRemoveMember => 'Entfernen';

  @override
  String storageRemoveMemberBody(Object array, Object device) {
    return 'Markiert $device als ausgefallen und entfernt es aus /dev/$array. Der Verbund läuft ohne das Gerät weiter und ist herabgestuft, wenn es ein aktives Mitglied war.';
  }

  @override
  String get storageDeleteRaid => 'RAID-Verbund löschen';

  @override
  String storageDeleteRaidBody(Object array) {
    return 'Stoppt /dev/$array und löscht die RAID-Signaturen seiner Mitglieder. Die Daten gehen verloren.';
  }

  @override
  String get storageDestroyPool => 'Pool zerstören';

  @override
  String storageDestroyPoolBody(Object name) {
    return 'Zerstört den Pool $name und alle darin enthaltenen Daten.';
  }

  @override
  String get storageScrub => 'Prüfung und Reparatur';

  @override
  String storageScrubBody(Object name) {
    return 'Liest den gesamten Pool $name und repariert behebbare Fehler. Läuft im Hintergrund.';
  }

  @override
  String get storageState => 'Status';

  @override
  String get storageHealthy => 'Gesund';

  @override
  String get storageDegraded => 'Herabgestuft';

  @override
  String storageSync(Object action) {
    return 'Synchronisierung ($action)';
  }

  @override
  String get storageFaulty => 'Ausgefallen';

  @override
  String get storageSpare => 'Ersatz';

  @override
  String get storageActive => 'Aktiv';

  @override
  String get storageScan => 'Letzter Scan';

  @override
  String storageErrors(Object count) {
    return '$count Fehler';
  }

  @override
  String get storageNoDisks => 'Keine Laufwerke';

  @override
  String get storageNoArrays => 'Keine RAID-Verbünde';

  @override
  String get storageNoPools => 'Keine Pools';

  @override
  String get storageNoMdadm =>
      'mdadm ist nicht installiert: RAID-Verbünde können hier nicht erstellt oder geändert werden.';

  @override
  String get storageNoZfs => 'ZFS (zfsutils) ist nicht installiert.';

  @override
  String storageTypeToConfirm(Object word) {
    return 'Gib $word zur Bestätigung ein';
  }

  @override
  String get storageConfirmationMismatch =>
      'Der Bestätigungstext stimmt nicht überein.';

  @override
  String storageInUse(Object device) {
    return '$device wird verwendet.';
  }

  @override
  String get storageHealthRead => 'Festplattenzustand lesen';

  @override
  String get storageHealthWearing => 'Verschleiß';

  @override
  String get storageHealthFailing => 'Defekt';

  @override
  String get storageHealthAsleep => 'Im Ruhezustand';

  @override
  String get storageHealthUnsupported => 'Kein SMART';

  @override
  String storageTemperature(Object value) {
    return '$value °C';
  }

  @override
  String storagePowerOn(Object hours) {
    return '$hours Std. in Betrieb';
  }

  @override
  String storageBadSectors(Object count) {
    return '$count fehlerhafte Sektoren';
  }

  @override
  String storageTesting(Object percent) {
    return 'Selbsttest: noch $percent%';
  }

  @override
  String get storageGrowPartition => 'Partition vergrößern';

  @override
  String storageGrowPartitionBody(Object device) {
    return 'Vergrößert $device in den freien Speicher dahinter. Erweitere danach das Dateisystem.';
  }

  @override
  String get storageEncrypt => 'Verschlüsseln (LUKS)';

  @override
  String get storagePassphrase => 'Passphrase';

  @override
  String get storagePassphraseAgain => 'Erneut eingeben';

  @override
  String get storagePassphraseHint =>
      'Mindestens 8 Zeichen. Ohne sie sind die Daten nicht lesbar: sicher aufbewahren.';

  @override
  String get storageInvalidPassphrase =>
      'Die Passphrase muss 8 bis 512 Zeichen lang sein und in eine Zeile passen.';

  @override
  String get storagePassphrasesDiffer =>
      'Die Passphrasen stimmen nicht überein.';

  @override
  String get storageEncrypted => 'Verschlüsselt';

  @override
  String get storageLocked => 'Gesperrt';

  @override
  String get storageUnlock => 'Entsperren';

  @override
  String storageUnlockBody(Object device) {
    return 'Öffnet $device mit der Passphrase.';
  }

  @override
  String get storageLock => 'Sperren';

  @override
  String storageLockBody(Object device) {
    return 'Schließt $device. Das Dateisystem muss ausgehängt sein.';
  }

  @override
  String get storageReplace => 'Ersetzen';

  @override
  String storageReplaceBody(Object name, Object old, Object replacement) {
    return 'Ersetzt $old in Pool $name durch $replacement. Der Pool kopiert seine Daten darauf; der Inhalt von $replacement geht verloren.';
  }

  @override
  String get storageAttach => 'Spiegeln';

  @override
  String storageAttachBody(Object existing, Object replacement) {
    return 'Spiegelt $existing auf $replacement. Der Inhalt von $replacement geht verloren.';
  }

  @override
  String get storageAddSpare => 'Ersatz hinzufügen';

  @override
  String storageAddSpareBody(Object devices, Object name) {
    return 'Fügt $devices als Ersatzgeräte zu Pool $name hinzu. Ihr Inhalt geht verloren.';
  }

  @override
  String get storageRemoveDevice => 'Entfernen';

  @override
  String storageRemoveDeviceBody(Object device, Object name) {
    return 'Entfernt $device aus Pool $name.';
  }

  @override
  String get storageOnline => 'Online schalten';

  @override
  String storageOnlineBody(Object device, Object name) {
    return 'Bringt $device zurück in Pool $name und erweitert es auf die gesamte Festplatte.';
  }

  @override
  String get storageDetails => 'Details';

  @override
  String get storageAttributes => 'Attribute';

  @override
  String get storageAttrValue => 'Wert';

  @override
  String get storageAttrWorst => 'Schlechtester Wert';

  @override
  String get storageAttrThresh => 'Schwelle';

  @override
  String get storageSelfTests => 'Selbsttests';

  @override
  String get storageTestShort => 'Kurz';

  @override
  String get storageTestLong => 'Lang';

  @override
  String get storageTestPassed => 'Bestanden';

  @override
  String get storageTestFailed => 'Fehlgeschlagen';

  @override
  String get storageTestAborted => 'Abgebrochen';

  @override
  String storageAtHours(Object hours) {
    return 'bei $hours Std.';
  }

  @override
  String get storageNothingToShow => 'Nichts anzuzeigen';

  @override
  String get storageLongTest => 'Langer Test';

  @override
  String storageSmartLongTestBody(Object device) {
    return 'Startet einen langen Selbsttest für $device. Er liest die gesamte Festplatte: bei großen Laufwerken dauert das Stunden.';
  }

  @override
  String get storageMountedInside => 'Hänge zuerst das Dateisystem aus.';

  @override
  String get storageNotRemovable =>
      'Hier können nur Ersatz- oder Cache-Geräte entfernt werden.';

  @override
  String get storageNotGrowable =>
      'Dieses Gerät kann hier nicht vergrößert werden.';

  @override
  String get storageOverlapping =>
      'Wähle Geräte aus, die sich nicht überschneiden.';

  @override
  String get storageInvalidDevice =>
      'Das Gerät ist ungültig oder nicht mehr verfügbar.';

  @override
  String get storageInvalidMountpoint => 'Der Einhängepunkt ist ungültig.';

  @override
  String get storageInvalidName => 'Der Name ist ungültig.';

  @override
  String get storageInvalidFilesystem =>
      'Das Dateisystem wird nicht unterstützt.';

  @override
  String get storageInvalidLabel => 'Die Bezeichnung ist ungültig.';

  @override
  String get storageInvalidLevel =>
      'Das RAID-Level oder Pool-Layout ist ungültig.';

  @override
  String get storageTooFewDevices =>
      'Es wurden nicht genügend gültige Geräte ausgewählt.';

  @override
  String get storageKeyRequired => 'Eine Passphrase ist erforderlich.';

  @override
  String get storageExpand => 'Erweitern';

  @override
  String storageExpandBody(Object device) {
    return 'Erweitert das Dateisystem auf $device auf die gesamte Gerätegröße. Es bleibt eingehängt.';
  }

  @override
  String get storageGrowRaid => 'Vergrößern';

  @override
  String storageGrowRaidBody(Object array, Object device) {
    return 'Fügt $device als weiteres aktives Mitglied zu /dev/$array hinzu. RAID 1 erhält einen weiteren Spiegel; RAID 5 und 6 gewinnen nach Abschluss des Rebuilds zusätzlichen Speicherplatz. Das kann Stunden dauern. Erweitere anschließend das Dateisystem. Der Inhalt von $device geht verloren.';
  }

  @override
  String get storageAddToPool => 'Laufwerke hinzufügen';

  @override
  String storageAddToPoolBody(Object devices, Object layout, Object name) {
    return 'Fügt $devices mit dem Layout $layout zum Pool $name hinzu, um den Speicherplatz zu vergrößern. Sie können nicht wieder entfernt werden; ihr Inhalt geht verloren.';
  }

  @override
  String get sharingTitle => 'Freigaben';

  @override
  String get sharingSmb => 'SMB';

  @override
  String get sharingNfs => 'NFS';

  @override
  String get sharingService => 'Dienst';

  @override
  String get sharingRunning => 'Läuft';

  @override
  String get sharingStopped => 'Gestoppt';

  @override
  String get sharingNfsServer => 'NFS-Server';

  @override
  String get sharingNoSamba =>
      'Samba ist nicht installiert. Windows, macOS und Linux können SMB-Freigaben öffnen.';

  @override
  String get sharingNoNfs =>
      'Der NFS-Server ist nicht installiert. Linux und macOS können NFS-Exporte einbinden.';

  @override
  String get sharingInstallSamba => 'Samba installieren';

  @override
  String get sharingInstallSambaBody =>
      'Installiert Samba mit der Paketverwaltung des Systems.';

  @override
  String get sharingInstallNfs => 'NFS-Server installieren';

  @override
  String get sharingInstallNfsBody =>
      'Installiert den NFS-Server mit der Paketverwaltung des Systems.';

  @override
  String get sharingAddShare => 'Freigabe hinzufügen';

  @override
  String get sharingAddExport => 'Export hinzufügen';

  @override
  String get sharingEdit => 'Bearbeiten';

  @override
  String get sharingRemove => 'Entfernen';

  @override
  String get sharingSave => 'Speichern';

  @override
  String sharingSaveSmbBody(Object name, Object path) {
    return 'Gibt $path über SMB unter dem Namen $name frei und lädt anschließend Samba neu.';
  }

  @override
  String sharingSaveNfsBody(Object path) {
    return 'Exportiert $path über NFS und lädt anschließend die Exporte neu.';
  }

  @override
  String sharingRemoveSmbBody(Object name) {
    return 'Beendet die Freigabe $name. Der Ordner und seine Dateien bleiben erhalten.';
  }

  @override
  String sharingRemoveNfsBody(Object path) {
    return 'Beendet den Export von $path. Der Ordner und seine Dateien bleiben erhalten.';
  }

  @override
  String get sharingElsewhere => 'Außerhalb von ServerBox einrichten';

  @override
  String get sharingNoShares => 'Keine SMB-Freigaben';

  @override
  String get sharingNoExports => 'Keine NFS-Exporte';

  @override
  String get sharingReadOnly => 'Schreibgeschützt';

  @override
  String get sharingReadWrite => 'Lesen und schreiben';

  @override
  String get sharingGuest => 'Gäste';

  @override
  String get sharingGuestLabel =>
      'Allen im Netzwerk den Zugriff ohne Konto erlauben';

  @override
  String get sharingUsersHint =>
      'Zugelassene Konten (keines ausgewählt: alle Konten mit einem SMB-Passwort):';

  @override
  String get sharingFolder => 'Ordner';

  @override
  String get sharingFolderHint =>
      'Ein Ordner auf dem Server, z. B. ein unter Speicher eingehängtes Laufwerk.';

  @override
  String get sharingComment => 'Beschreibung';

  @override
  String get sharingPasswords => 'SMB-Passwörter';

  @override
  String get sharingPasswordsBody =>
      'Samba verwaltet eigene Passwörter: Lege für jedes Konto, das eine Verbindung herstellt, eines fest.';

  @override
  String get sharingSetPassword => 'Passwort festlegen';

  @override
  String get sharingNewPassword => 'Neues SMB-Passwort';

  @override
  String get sharingNewPasswordAgain => 'Erneut eingeben';

  @override
  String get sharingPasswordsDiffer => 'Die Passwörter stimmen nicht überein.';

  @override
  String get sharingClientsHint =>
      'Wer darf es einbinden: * für alle, ein Host, eine Adresse oder ein Netzwerk wie 192.168.1.0/24.';

  @override
  String get sharingClient => 'Client';

  @override
  String get sharingAddClient => 'Client hinzufügen';

  @override
  String get sharingSquashRoot => 'root wird zu nobody';

  @override
  String get sharingSquashAll => 'Alle werden zu nobody';

  @override
  String get sharingSquashNone => 'root bleibt root';

  @override
  String sharingNotAFolder(Object path) {
    return '$path ist kein Ordner auf dem Server.';
  }

  @override
  String sharingRefused(Object detail) {
    return 'Die Konfiguration wurde abgelehnt und die vorherige wiederhergestellt: $detail';
  }

  @override
  String get sharingDuplicate =>
      'Eine andere Freigabe verwendet bereits diesen Namen oder Ordner.';

  @override
  String get sharingInvalidName =>
      'Ein Name darf Buchstaben, Ziffern und _ . - enthalten (höchstens 32 Zeichen).';

  @override
  String get sharingInvalidPath =>
      'Der Ordner muss ein absoluter Pfad ohne Anführungszeichen, Backslashes oder .. sein.';

  @override
  String get sharingInvalidClient =>
      'Ein Client ist *, ein Host, eine Adresse oder ein Netzwerk.';

  @override
  String get sharingInvalidPassword =>
      'Dieses Passwort kann nicht verwendet werden.';

  @override
  String get sharingTimeMachineOption => 'Time-Machine-Backups (Mac)';

  @override
  String get sharingRecycleOption =>
      'Gelöschte Dateien in .recycle aufbewahren';

  @override
  String get sharingTimeMachine => 'Time Machine';

  @override
  String get sharingRecycle => 'Papierkorb';

  @override
  String get sharingConnectedNow => 'Aktuell verbunden';

  @override
  String get sharingNobodyConnected => 'Niemand ist verbunden';

  @override
  String get sharingShowConnections => 'Verbindungen anzeigen';

  @override
  String get sharingShowConnectionsBody =>
      'Liest als root aus, wer verbunden ist.';

  @override
  String get sharingConnectionsLinuxOnly =>
      'Die Freigabeverwaltung unterstützt derzeit Linux-Server.';

  @override
  String get agentThisDevice => 'Dieses Gerät';

  @override
  String get agentSource => 'Quelle';

  @override
  String agentDeleteRemoteTip(String server) {
    return 'Die Aufgabe wird auf $server gelöscht.';
  }

  @override
  String get agentPlan => 'Plan';

  @override
  String get agentRemoteGone =>
      'Diese Aufgabe ist nicht mehr auf dem Server vorhanden.';

  @override
  String agentRemoteReplyHint(String server) {
    return 'Auf die Aufgabe auf $server antworten';
  }

  @override
  String agentRemoteStatus(String server, String status) {
    String _temp0 = intl.Intl.selectLogic(status, {
      'queued': 'In Warteschlange',
      'running': 'Wird ausgeführt',
      'waiting': 'Wartet auf Ihre Eingabe',
      'done': 'Abgeschlossen',
      'failed': 'Fehlgeschlagen',
      'cancelled': 'Gestoppt',
      'other': '',
    });
    return '$server · $_temp0';
  }

  @override
  String agentRemoteAlways(String rule) {
    return '$rule immer erlauben';
  }

  @override
  String agentRemoteTypeToRun(String name) {
    return '$name eingeben, um den Befehl auszuführen';
  }

  @override
  String get agentRemoteRunAnyway => 'Trotzdem ausführen';

  @override
  String agentRemoteSudoFor(String user) {
    return 'Passwort von $user';
  }

  @override
  String get agentRemoteSudoWrong => 'Falsches Passwort';

  @override
  String get agentRemoteSudoRemember => '15 Minuten merken';

  @override
  String agentNewOn(String place) {
    return 'Neuer Chat: $place';
  }

  @override
  String agentRemoteNewHint(String server) {
    return 'Stelle dem Agent auf $server eine Frage oder gib ihm eine Aufgabe.';
  }

  @override
  String get agentModeBypassWarn =>
      'Alles erlauben: Löschen, Neustarten und Konfigurationsänderungen werden ohne Nachfrage ausgeführt.';

  @override
  String get webApps => 'Web-Apps';

  @override
  String get webAppUnhealthy => 'Fehlerhaft';

  @override
  String get webAppDown => 'Ausgefallen';

  @override
  String get webAppInstalling => 'Wird installiert';

  @override
  String get webAppsEmpty =>
      'Noch keine Web-Apps. Installiere sie im App Store des Monitor-Panels.';

  @override
  String get deskAppOpensInPanel => 'Wird im Panel geöffnet';

  @override
  String get webAppVersion => 'Version';

  @override
  String get webAppHomepage => 'Website';

  @override
  String webAppUpdate(String version) {
    return 'Version $version ist verfügbar. Aktualisiere sie im Monitor-Panel.';
  }

  @override
  String noticeStackDown(String app) {
    return '$app ist ausgefallen';
  }

  @override
  String noticeStackDownBody(String services) {
    return 'Nicht laufend: $services.';
  }

  @override
  String get noticeStackDownBodyEmpty => 'Keiner der Container läuft.';

  @override
  String noticeStackUnhealthy(String app) {
    return '$app ist fehlerhaft';
  }

  @override
  String noticeStackUnhealthyBody(String services) {
    return 'Gesundheitsprüfung fehlgeschlagen: $services.';
  }

  @override
  String noticeStackBack(String app) {
    return '$app läuft wieder';
  }

  @override
  String get noticeStackBackBody => 'Alle Container laufen.';

  @override
  String noticeStackUpdate(String app) {
    return 'Ein Update für $app ist verfügbar';
  }

  @override
  String noticeStackUpdateBody(String project, String version, String current) {
    return '$project $version kann installiert werden (aktuell: $current).';
  }

  @override
  String noticeStorageArrayDegraded(String array) {
    return '/dev/$array ist degradiert';
  }

  @override
  String get noticeStorageArrayDegradedBody =>
      'Ein Mitglied ist ausgefallen oder fehlt; der Verbund läuft ohne Redundanz.';

  @override
  String noticeStorageArrayBack(String array) {
    return '/dev/$array ist wieder fehlerfrei';
  }

  @override
  String get noticeStorageArrayBackBody => 'Alle Mitglieder funktionieren.';

  @override
  String noticeStoragePoolUnhealthy(String pool, String health) {
    return 'Pool $pool ist $health';
  }

  @override
  String get noticeStoragePoolUnhealthyBody =>
      'Öffne Speicher, um zu sehen, welches Gerät betroffen ist.';

  @override
  String noticeStoragePoolBack(String pool) {
    return 'Pool $pool ist wieder online';
  }

  @override
  String get noticeStoragePoolBackBody => 'Alle Geräte funktionieren.';

  @override
  String noticeStorageDiskFailing(String device) {
    return '$device fällt aus';
  }

  @override
  String get noticeStorageDiskFailingBody =>
      'Die SMART-Prüfung oder der Selbsttest ist fehlgeschlagen: Kopiere den Inhalt an einen anderen Ort und ersetze das Laufwerk.';

  @override
  String noticeStorageDiskSectors(String device, int count) {
    return '$device hat $count fehlerhafte Sektoren';
  }

  @override
  String noticeStorageDiskSectorsBody(int was) {
    return 'Zuvor waren es $was. Laufwerke mit zunehmend fehlerhaften Sektoren fallen oft bald aus.';
  }

  @override
  String noticeStorageMaintenanceFailed(String task) {
    return 'Speicherwartung wurde nicht ausgeführt: $task';
  }

  @override
  String get storageTaskScrub => 'Pools bereinigen und RAID-Verbünde prüfen';

  @override
  String get storageTaskSmartShort => 'Kurzer SMART-Test';

  @override
  String get storageTaskSmartLong => 'Langer SMART-Test';

  @override
  String get storageNeedsSudo =>
      'sudo hat nach einem Passwort gefragt: Führe den Monitor als root aus oder erlaube die obigen Befehle.';

  @override
  String get monitorTab => 'Monitor';

  @override
  String get monitorOverview => 'Übersicht';

  @override
  String get monitorNotices => 'Benachrichtigungen';

  @override
  String get monitorAudit => 'Audit-Protokoll';

  @override
  String get monitorLive => 'Sitzungen & Geräte';

  @override
  String get monitorNoAgents =>
      'Noch kein Server wird über einen Monitor erreicht.';

  @override
  String get monitorNotOffered =>
      'Diese Monitor-Version bietet das nicht an. Aktualisieren Sie den Monitor.';

  @override
  String get monitorAlertsNotOffered =>
      'Diese Monitor-Version meldet keine Warnungen.';

  @override
  String get monitorAlertsNone => 'Keine Regel schlägt an.';

  @override
  String monitorFiringFor(String duration) {
    return 'seit $duration aktiv';
  }

  @override
  String monitorAgentUpdate(String version) {
    return '$version verfügbar';
  }

  @override
  String monitorUnread(int count) {
    return '$count ungelesen';
  }

  @override
  String monitorAppsUnwell(int count) {
    return 'Apps mit Problemen: $count';
  }

  @override
  String monitorAppsUpdates(int count) {
    return 'App-Updates: $count';
  }

  @override
  String get monitorUpdatesOnly => 'Nur Updates';

  @override
  String get monitorNoUpdates => 'Keine App hat ein Update.';

  @override
  String get monitorNoticesEmpty => 'Keine Benachrichtigungen.';

  @override
  String get monitorMarkAllRead => 'Alle als gelesen markieren';

  @override
  String get monitorAuditExec => 'Befehle';

  @override
  String get monitorAuditMachine => 'Systemverwaltung';

  @override
  String get monitorAuditListen => 'Lauschende Ports';

  @override
  String get monitorAuditTicket => 'Verbindungstickets';

  @override
  String get monitorAuditPush => 'Benachrichtigungskanäle';

  @override
  String get monitorAuditAdmin => 'Konto';

  @override
  String get monitorAuditDenied => 'Abgelehnt';

  @override
  String get monitorLoadMore => 'Mehr laden';

  @override
  String get monitorLiveSessions => 'Terminalsitzungen';

  @override
  String get monitorLiveConnections => 'Verbindungen';

  @override
  String get monitorLiveWatchTokens => 'Uhr- und Widget-Tokens';

  @override
  String get monitorLiveDevices => 'Angemeldete Geräte';

  @override
  String get monitorLiveDevicesTip =>
      'Ein vergessenes Gerät zählt bei der nächsten Anmeldung zum kontoweiten Limit für Fehlversuche. Es wird dadurch nicht abgemeldet: Ein Gerät mit dem Passwort meldet sich erneut an. Ändern Sie das Passwort, um ein Gerät auszusperren.';

  @override
  String get monitorLiveAttached => 'Verbunden';

  @override
  String get monitorLiveDetached => 'Getrennt';

  @override
  String get monitorLiveEnd => 'Beenden';

  @override
  String get monitorLiveRevoke => 'Widerrufen';

  @override
  String get monitorLiveForget => 'Vergessen';

  @override
  String monitorLiveEndSessionConfirm(String name) {
    return 'Terminalsitzung „$name“ beenden? Was darin läuft, wird gestoppt.';
  }

  @override
  String monitorLiveEndConnectionConfirm(String name) {
    return 'Verbindung zu $name beenden?';
  }

  @override
  String monitorLiveRevokeConfirm(String name) {
    return 'Token von $name widerrufen? Es wird nicht mehr aktualisiert, bis es neu eingerichtet ist.';
  }

  @override
  String monitorLiveForgetConfirm(String name) {
    return '$name vergessen?';
  }

  @override
  String monitorLiveExpires(String time) {
    return 'Läuft ab: $time';
  }

  @override
  String get monitorLiveStream => 'Weitergeleitete Verbindung';

  @override
  String get monitorLiveAccepted => 'Eingehende Weiterleitung';

  @override
  String get monitorLiveConsole => 'Konsole';

  @override
  String monitorAgentsCount(int count) {
    return '$count Monitore';
  }

  @override
  String get monitorStatOnline => 'Online';

  @override
  String get monitorStatFiring => 'Aktive Warnungen';

  @override
  String get monitorStatUnread => 'Ungelesen';

  @override
  String get monitorStatUpdates => 'App-Updates';

  @override
  String get monitorAuditEmpty => 'Kein Eintrag passt.';

  @override
  String get monitorLiveNoSessions => 'Keine Terminalsitzung ist offen.';

  @override
  String get monitorLiveNoConnections => 'Nichts wird weitergeleitet.';

  @override
  String get monitorLiveNoTokens => 'Keine Uhr und kein Widget ist gekoppelt.';

  @override
  String get monitorLiveNoDevices => 'Kein Gerät hat sich angemeldet.';

  @override
  String get monitorUpdateAgent => 'Monitor aktualisieren';

  @override
  String get monitorAgentTooOldTip =>
      'Die Schritte zum Aktualisieren stehen im Monitor-Tab.';

  @override
  String get monitorAgentTooOldBody =>
      'Dieser Monitor stammt aus der Zeit vor dem einzelnen Passwort; die App kann sich nicht anmelden. Nach dem Update gilt das Passwort seines ältesten Admin-Kontos.';

  @override
  String monitorAgentOutdatedBody(String latest, String running) {
    return '$latest ist erschienen; dieser Monitor läuft mit $running.';
  }

  @override
  String get monitorUpdateRunHint =>
      'Auf dem Server ausführen, mit dem Konto, unter dem der Monitor installiert wurde:';

  @override
  String get monitorUpdateSshHint =>
      'Das Terminal führt ihn aus. Ist der Monitor systemweit installiert und läuft das Terminal über SSH, fragt sudo dort nach dem Passwort.';

  @override
  String get monitorUpdateNoSsh =>
      'Die App kann auf diesem Server kein Terminal öffnen: führen Sie ihn dort selbst aus.';

  @override
  String get monitorUpdateDocker =>
      'In Docker? Laden Sie stattdessen das neue Image und erstellen Sie den Container neu.';

  @override
  String get monitorUpdateAfter =>
      'Nach dem Neustart den Monitor-Tab aktualisieren.';

  @override
  String get monitorUpdateInTerminal => 'Im Terminal ausführen';

  @override
  String get monitorHowToUpdate => 'So aktualisieren';

  @override
  String get monitorUpdateNix =>
      'Über das NixOS-Modul installiert: aktualisieren Sie ihn über Ihre Systemkonfiguration und bauen Sie neu.';

  @override
  String get noticeAgentUpdate => 'Für den Monitor gibt es ein Update';

  @override
  String get monitorUpdateLegacyUser => 'Kontoname';

  @override
  String get monitorUpdateLegacyHint =>
      'Dieser Monitor meldet sich noch mit Kontoname und Passwort an: dem Namen, den diese App zuvor verwendet hat (oft admin), und dem gespeicherten Passwort.';

  @override
  String get monitorUpdateNow => 'Jetzt aktualisieren';

  @override
  String get monitorUpdating => 'Wird aktualisiert…';

  @override
  String get monitorUpdateRestarting =>
      'Der Monitor startet neu; die Verbindung ist in wenigen Sekunden wieder da…';

  @override
  String monitorUpdateDone(String version) {
    return 'Aktualisiert: Der Monitor läuft mit $version.';
  }

  @override
  String get monitorUpdateFailed =>
      'Das Update ist fehlgeschlagen. Die Ausgabe steht oben.';

  @override
  String get monitorUpdateAgentHint =>
      'Der Monitor führt den Installer getrennt von sich selbst aus, sodass sein Neustart das Update nicht abbricht. Die Verbindung zu ihm fällt dabei einige Sekunden aus; dieses Fenster verfolgt das Update über den Neustart hinweg.';

  @override
  String get monitorUpdateSudoPassword => 'sudo-Passwort';

  @override
  String get monitorUpdateSudoHint =>
      'Der Installer braucht hier root (ein OpenRC-Dienst). Das Passwort wird einmal verwendet und nicht gespeichert.';

  @override
  String get monitorUpdateSudoRefused =>
      'sudo hat dieses Passwort nicht akzeptiert.';

  @override
  String get monitorUpdateNoAnswer =>
      'Der Monitor ist nicht zurückgekommen. Prüfen Sie ihn auf dem Server.';

  @override
  String get keyArrowDown => 'Pfeil nach unten';

  @override
  String get keyArrowLeft => 'Pfeil nach links';

  @override
  String get keyArrowRight => 'Pfeil nach rechts';

  @override
  String get keyArrowUp => 'Pfeil nach oben';

  @override
  String get keyControl => 'Steuerung';

  @override
  String get keyEscape => 'Escape-Taste';

  @override
  String get keyPageDown => 'Bild ab';

  @override
  String get keyPageUp => 'Bild auf';

  @override
  String get termTextView => 'Als Text anzeigen';

  @override
  String termTextLetGo(int count) {
    return 'Ältere Zeilen nicht mehr gespeichert: $count';
  }

  @override
  String get systemGroups => 'Gruppen';

  @override
  String get userGid => 'GID';

  @override
  String get userGroupMembers => 'Mitglieder';

  @override
  String get userPrimaryMembers => 'Primäre Mitglieder';

  @override
  String get userSystemGroup => 'Systemgruppe';

  @override
  String get userMembersHint => 'alice,bob';

  @override
  String get userRegularGroup => 'Regulär';

  @override
  String get termMetricsBar => 'Serverwerte unter dem Terminal';

  @override
  String get termMetricsBarTip =>
      'CPU, Arbeitsspeicher, Netzwerk und Festplatte, wie auf der Serverkarte. Auf dem Telefon über den virtuellen Tasten.';

  @override
  String get launchFailedTitle => 'ServerBox konnte nicht starten';

  @override
  String get launchFailedBody =>
      'Kopiere den Fehler unten und melde ihn mit den Logdateien in einem GitHub-Issue.';

  @override
  String launchFailedLogs(String path) {
    return 'Protokolle: $path';
  }

  @override
  String get reconnect => 'Neu verbinden';

  @override
  String get reconnectEndsShell =>
      'Es gibt keine tmux-Sitzung zum erneuten Anhängen. Neu verbinden beendet diese Shell und alles, was darin noch läuft, und löscht ihre Ausgabe vom Bildschirm.';

  @override
  String get handedness => 'Händigkeit';

  @override
  String get handednessLeft => 'Linke Hand';

  @override
  String get handednessRight => 'Rechte Hand';

  @override
  String get handednessTip =>
      'Auf der Seite der Hand, mit der du das Gerät hältst, stehen die Tabs in der Spalte neben der Statusleiste, wie die Leisten des Systems.';

  @override
  String get storeUnreadableTitle =>
      'Bisherige Daten konnten nicht geöffnet werden';

  @override
  String get storeUnreadableKeyLost =>
      'Der Schlüssel, mit dem die Daten von ServerBox verschlüsselt sind, ist nicht mehr im Schlüsselspeicher des Systems. Das passiert, wenn das System den Schlüsselspeicher zurücksetzt, der Schlüsselbund-Dienst nicht verfügbar ist oder die App-Daten von einem anderen Gerät kopiert wurden, etwa mit einem Umzugstool. Ohne diesen Schlüssel lassen sich die Daten nicht entschlüsseln, daher wurde ServerBox ohne Daten gestartet.';

  @override
  String get storeUnreadableKeyRejected =>
      'Der Schlüssel im Schlüsselspeicher des Systems öffnet die Daten von ServerBox nicht: Sie wurden mit einem anderen Schlüssel verschlüsselt, oder die Datei ist beschädigt. ServerBox wurde ohne Daten gestartet.';

  @override
  String storeUnreadableKept(String path) {
    return 'Die alte Datei liegt weiterhin unter:\n$path\nStelle ein Backup wieder her, um deine Server zurückzubekommen.';
  }

  @override
  String get storeKeyLostAsk =>
      'Der Schlüssel, mit dem die Daten von ServerBox verschlüsselt sind, ist nicht im Schlüsselspeicher des Systems. Ist der Schlüsselspeicher oder Schlüsselbund nur gerade nicht verfügbar, etwa noch nicht entsperrt, versuche es erneut. Andernfalls kann ServerBox ohne Daten starten; die alte Datei bleibt erhalten.';

  @override
  String get storeKeyLostStartEmpty => 'Ohne Daten starten';

  @override
  String get storeVaultFailedAsk =>
      'Der Schlüsselspeicher des Systems konnte den Schlüssel, mit dem die Daten von ServerBox verschlüsselt sind, nicht entschlüsseln. Ist der Fehler nur einmalig aufgetreten, versuche es erneut, falls nötig nach einem Neustart des Geräts. Tritt er jedes Mal auf, lassen sich die Daten nicht entschlüsseln, und ServerBox kann ohne Daten starten; die alte Datei bleibt erhalten. Ein Start ohne Daten löscht auch das Backup-Passwort, die WebDAV- und GitHub-Zugangsdaten und die gespeicherten sudo-Passwörter.';

  @override
  String get storeVaultFailedRootHint =>
      'Auf einem gerooteten Gerät verursacht ein Modul, das den Schlüsselspeicher abfängt (etwa TrickyStore), diesen Fehler. Entferne diese App aus der Zielliste des Moduls und starte dann ohne Daten.';

  @override
  String get storeUnreadableVaultFailed =>
      'Der Schlüsselspeicher des Systems konnte den Schlüssel, mit dem die Daten von ServerBox verschlüsselt sind, nicht entschlüsseln. ServerBox hat deshalb die Einträge im Schlüsselspeicher zurückgesetzt und ohne Daten gestartet. Das Backup-Passwort, die WebDAV- und GitHub-Zugangsdaten und die gespeicherten sudo-Passwörter müssen erneut eingegeben werden.';

  @override
  String get hostCertAuthorities => 'Host-Zertifizierungsstellen';

  @override
  String get hostCertAuthoritiesTip =>
      'Ein Host, dessen Zertifikat eine dieser Stellen signiert hat, wird ohne Nachfrage vertraut, wie bei OpenSSHs @cert-authority; andere Hosts werden wie bisher bei der ersten Verbindung abgefragt. Hosts sind kommagetrennte Muster mit * und ?, ! schließt aus; ein anderer Port als 22 wird als [host]:port verglichen.';

  @override
  String get hostCertAuthorityInvalid =>
      'Kein unterstützter öffentlicher SSH-Schlüssel (ssh-ed25519, ssh-rsa oder ecdsa-sha2-*)';

  @override
  String get hostCertAuthorityNoHosts =>
      'Gib die Hosts an, für die sie bürgt, zum Beispiel *';

  @override
  String get hostCertAuthorityExists => 'Bereits in der Liste';

  @override
  String get addToHomeScreen => 'Zum Startbildschirm hinzufügen';

  @override
  String transfersActive(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Übertragungen',
      one: '1 Übertragung',
    );
    return '$_temp0';
  }

  @override
  String get syncKeyRotate => 'Sync-Schlüssel ersetzen';

  @override
  String get discoverIntro =>
      'Rechner finden, die sich als Server hinzufügen lassen.';

  @override
  String get lan => 'LAN';

  @override
  String get discoveryScan => 'Scannen';

  @override
  String get discoveryScanAgain => 'Erneut scannen';

  @override
  String get discoveryScanning => 'Wird gescannt…';

  @override
  String discoveryFound(int count) {
    return '$count gefunden';
  }

  @override
  String discoverySelected(int count) {
    return '$count ausgewählt';
  }

  @override
  String discoveryAddN(int count) {
    return '$count hinzufügen';
  }

  @override
  String discoveryAddedN(int count) {
    return '$count hinzugefügt';
  }

  @override
  String get discoveryAdded => 'Hinzugefügt';

  @override
  String get discoveryExists => 'Vorhanden';

  @override
  String get localServerNoSsh => 'Ohne SSH';

  @override
  String get introWelcome =>
      'Status, Terminal, Dateien und Container für Linux-, Unix- und Windows-Server, über SSH oder den Monitor.';

  @override
  String get security => 'Sicherheit';

  @override
  String get sshConfig => 'SSH-Konfiguration';

  @override
  String get tailscaleStopped => 'Tailscale läuft nicht';

  @override
  String get tailscaleStoppedTip =>
      'Auf diesem Gerät installiert, aber mit keinem Tailnet verbunden.';

  @override
  String get cloudflareApiToken => 'API-Token';

  @override
  String get cloudflareApiTokenTip =>
      'Benötigt Account · Cloudflare Tunnel · Read.';

  @override
  String get discoveryChooseFile => 'Datei wählen';

  @override
  String get discoveryOnline => 'Online';

  @override
  String get discoveryOffline => 'Offline';

  @override
  String get discoverySelectAll => 'Alle auswählen';

  @override
  String get discoveryFilter => 'Nach Name oder Adresse filtern';

  @override
  String get discoverySameMachine => 'Derselbe Rechner unter mehreren Adressen';

  @override
  String get discoveryPrimaryAddress => 'Hauptadresse';

  @override
  String get discoveryAlternateAddress => 'Ausweichadresse';

  @override
  String get agentPermsGroup => 'Agent';

  @override
  String get discardUnsaved => 'Ungespeicherte Änderungen verwerfen?';

  @override
  String get syncAuto => 'Automatische Synchronisierung';

  @override
  String get syncOff => 'Aus';

  @override
  String get syncDone => 'Synchronisiert';

  @override
  String syncLastAt(String time) {
    return 'Zuletzt synchronisiert $time';
  }

  @override
  String get syncNow => 'Jetzt synchronisieren';

  @override
  String syncSwitchBody(String name) {
    return 'Die automatische Synchronisierung mit $name wird deaktiviert. Bereits vorhandene Backups bleiben erhalten.';
  }

  @override
  String get bakPwdSet => 'Festgelegt';

  @override
  String get bakPwdNotSet => 'Nicht festgelegt';

  @override
  String get syncChannel => 'Kanal';

  @override
  String get syncStateFailed => 'Synchronisierung fehlgeschlagen';

  @override
  String get syncStatePassword => 'Passwort stimmt nicht überein';

  @override
  String get syncStateUpdate => 'Aktualisierung erforderlich';

  @override
  String get syncStateRunning => 'Wird synchronisiert';

  @override
  String syncRefused(String reason) {
    return 'LK Cloud hat die Synchronisierung abgelehnt ($reason)';
  }

  @override
  String get sshAgent => 'ssh-agent';

  @override
  String get sshAgentForward => 'An den Server weiterleiten';

  @override
  String sshAgentUnset(String name) {
    return 'Aus $name lässt sich kein ssh-agent-Socket ermitteln';
  }

  @override
  String get sshAgentUnsupported =>
      'Dieses Gerät kann keinen ssh-agent verwenden';

  @override
  String sshAgentNotPipe(String path) {
    return 'Unter Windows wird ein ssh-agent über eine Named Pipe erreicht, und $path ist keine';
  }

  @override
  String sshAgentUnreachable(String path, String reason) {
    return 'ssh-agent unter $path nicht erreichbar: $reason';
  }

  @override
  String get bmcLocator => 'Locator-LED';

  @override
  String get bmcBoot => 'Boot-Override';

  @override
  String get bmcBootDisabled => 'Standardreihenfolge';

  @override
  String get bmcBootOnce => 'Nur nächster Start';

  @override
  String get bmcBootContinuous => 'Jeder Start';

  @override
  String get bmcBootTarget => 'Gerät';

  @override
  String get bmcVirtualMedia => 'Virtuelle Medien';

  @override
  String get bmcInsertMedia => 'Einlegen';

  @override
  String get bmcEjectMedia => 'Auswerfen';

  @override
  String get bmcImageUrl => 'Image-URL';

  @override
  String get bmcImageUrlInvalid =>
      'Braucht eine http(s)-, NFS- oder SMB-URL des Images, ohne Zugangsdaten darin';

  @override
  String get bmcDrives => 'Laufwerke';

  @override
  String get bmcNoStorage => 'Der Dienst meldet keinen Speicher';

  @override
  String bmcClearLogConfirm(String log, String server) {
    return '$log auf $server leeren?';
  }

  @override
  String get bmcEntriesTruncated => 'Nur die neuesten Einträge werden gezeigt';

  @override
  String get bmcDrivesTruncated => 'Nur die ersten Laufwerke werden gezeigt';

  @override
  String get shareStatus => 'Status teilen';

  @override
  String get hideServerName => 'Servernamen ausblenden';

  @override
  String get hideSystemVersion => 'Systemversion ausblenden';

  @override
  String get average => 'Durchschnitt';

  @override
  String get monitorMcpAccess => 'MCP-Zugang';

  @override
  String get monitorMcpEndpoint => 'Endpunkt';

  @override
  String get monitorMcpGlobalPolicy => 'Globale Berechtigungen';

  @override
  String get monitorMcpTokens => 'Token';

  @override
  String get monitorMcpNewToken => 'Neues Token';

  @override
  String get monitorMcpDays => 'Tage';

  @override
  String get monitorMcpCreated => 'Token';

  @override
  String get monitorMcpRevoke => 'Widerrufen';

  @override
  String monitorMcpRevokeHint(String name) {
    return '$name widerrufen?';
  }

  @override
  String get monitorMcpLastUsed => 'Zuletzt verwendet';

  @override
  String get monitorMcpNeverUsed => 'Nie verwendet';

  @override
  String get monitorMcpExpires => 'Läuft ab';

  @override
  String get monitorMcpExpired => 'Abgelaufen';

  @override
  String get monitorMcpNoTokens => 'Keine Token';

  @override
  String get monitorMcpAllScopes => 'Alle Berechtigungen';

  @override
  String get monitorMcpAllowlist => 'Positivliste';

  @override
  String get monitorMcpScopeRead => 'Messwerte';

  @override
  String get monitorMcpScopeFsRead => 'Dateien lesen';

  @override
  String get monitorMcpScopeFsWrite => 'Dateien schreiben';

  @override
  String get monitorMcpScopeExec => 'Befehle ausführen';

  @override
  String get monitorMcpScopeProcess => 'Prozesse';

  @override
  String get monitorMcpScopeService => 'Dienste';

  @override
  String get monitorMcpScopeContainer => 'Container';

  @override
  String get monitorMcpScopeCron => 'Cron';

  @override
  String get monitorMcpScopeVirt => 'Virtualisierung';

  @override
  String get monitorMcpScopeStacks => 'Web-Apps';

  @override
  String get monitorMcpScopePower => 'Energie';

  @override
  String get monitorMcpNameRequired => 'Namen eingeben.';

  @override
  String get monitorMcpScopesRequired => 'Mindestens eine Berechtigung wählen.';

  @override
  String get monitorMcpPasswordRequired => 'Passwort eingeben.';

  @override
  String get appMcpServer => 'MCP-Server';

  @override
  String get appMcpClient => 'Werkzeuge und MCP-Client';

  @override
  String get appMcpAddress => 'IPv4:Port / [IPv6]:Port';

  @override
  String get appMcpRegistry => 'Ungültiges MCP-Tokenverzeichnis.';

  @override
  String get appMcpName => 'Token-Namen eingeben.';

  @override
  String get appMcpBusy => 'Eine Token-Änderung wird bereits gespeichert.';

  @override
  String get appMcpProtect => 'Die Token-Datei konnte nicht geschützt werden.';

  @override
  String get appMcpListenBusy => 'Der MCP-Server wechselt gerade den Zustand.';

  @override
  String get appMcpInvalidAddress =>
      'IP-Adresse und Port eingeben, z. B. 0.0.0.0:49762 oder [::]:49762.';

  @override
  String get uptimer => 'Uptimer';

  @override
  String get uptimerStatusUp => 'Online';

  @override
  String get uptimerStatusDown => 'Offline';

  @override
  String get uptimerStatusMaintenance => 'Wartung';

  @override
  String get uptimerStatusPaused => 'Pausiert';

  @override
  String get uptimerStatusUnknown => 'Unbekannt';

  @override
  String get uptimerTest => 'Testen';

  @override
  String get uptimerPause => 'Pausieren';

  @override
  String get uptimerResume => 'Fortsetzen';

  @override
  String get uptimerLatency => 'Latenz';

  @override
  String get uptimerOutages => 'Ausfälle';

  @override
  String get uptimerNoOutages => 'Keine Ausfälle';

  @override
  String get uptimerOngoing => 'Andauernd';

  @override
  String get uptimerUpcoming => 'Anstehend';

  @override
  String get uptimerInterval => 'Intervall';

  @override
  String get uptimerTimeout => 'Zeitüberschreitung';

  @override
  String get uptimerGracePeriod => 'Kulanzzeit';

  @override
  String get uptimerGroup => 'Gruppe';

  @override
  String get uptimerDisplayUrl => 'Anzeige-URL';

  @override
  String get uptimerTarget => 'Ziel';

  @override
  String get uptimerType => 'Typ';

  @override
  String get uptimerPublic => 'Öffentliche Statusseite';

  @override
  String get uptimerActive => 'Aktiv';

  @override
  String get uptimerMethod => 'Methode';

  @override
  String get uptimerFollowRedirects => 'Weiterleitungen folgen';

  @override
  String get uptimerExpectedStatus => 'Erwartete Statuscodes';

  @override
  String get uptimerForbiddenStatus => 'Verbotene Statuscodes';

  @override
  String get uptimerHeaders => 'Header';

  @override
  String get uptimerBody => 'Inhalt';

  @override
  String get uptimerKeyword => 'Erforderliches Schlüsselwort';

  @override
  String get uptimerForbiddenKeyword => 'Verbotenes Schlüsselwort';

  @override
  String get uptimerMatchContains => 'Enthält';

  @override
  String get uptimerMatchRegex => 'Regex';

  @override
  String get uptimerPushUrl => 'Push-URL';

  @override
  String get uptimerRotatePushUrl => 'Push-URL rotieren';

  @override
  String uptimerRotatePushUrlConfirm(String name) {
    return 'Push-URL für $name rotieren? Die vorherige URL wird sofort ungültig.';
  }

  @override
  String get uptimerPushUrlOnce =>
      'Wird nur einmal angezeigt. Speichere diese URL vor dem Schließen.';

  @override
  String get uptimerDowntime => 'Ausfallzeit';

  @override
  String get uptimerLoadMore => 'Mehr laden';

  @override
  String uptimerMinIntervalHint(int sec) {
    return 'Min. $sec s';
  }

  @override
  String get uptimerSchedule => 'Zeitplan';

  @override
  String get uptimerHttpRequest => 'HTTP-Anfrage';

  @override
  String get uptimerResponseValidation => 'Antwortprüfung';

  @override
  String get sshTooManyKeysWarning =>
      'Die Auswahl vieler Schlüssel kann das Authentifizierungsversuchslimit des Servers erreichen oder eine IP-Sperre auslösen.';

  @override
  String get webdavRemoveConfirm =>
      'Gespeicherte WebDAV-URL und Zugangsdaten löschen? Entfernte Backups werden nicht gelöscht.';

  @override
  String get webdavRemoveActiveConfirm =>
      'Gespeicherte WebDAV-URL und Zugangsdaten löschen und automatische Synchronisierung deaktivieren? Entfernte Backups werden nicht gelöscht.';

  @override
  String get sshProxy => 'Proxy';

  @override
  String get sshProxies => 'Proxys';

  @override
  String get sshRouteDirect => 'Direkt';

  @override
  String get sshRouteCommand => 'Befehl';

  @override
  String get sshRouteTailcat => 'Tailcat';

  @override
  String get tailcatAddress => 'Tailcat-Adresse';

  @override
  String get tailcatDerpMapUrl => 'Benutzerdefinierte DERP-Map-URL';

  @override
  String get tailcatAddressInvalid =>
      'Ungültige Tailcat-Adresse (tc... erwartet)';

  @override
  String get tailcatDerpMapUrlInvalid =>
      'Ungültige DERP-Map-URL (https:// verwenden; http:// nur für Loopback- oder private Adressen, ohne eingebettete Zugangsdaten)';

  @override
  String get tailcatScanQr => 'Tailcat-QR scannen';

  @override
  String get shareOmittedMissingProxy =>
      'Der SSH-Proxy, da er nicht im Proxyspeicher dieses Geräts vorhanden ist.';

  @override
  String get shareOmittedTailscale => 'Die Tailscale-Netzwerkzuordnung.';

  @override
  String get shareOmittedCloudflareToken =>
      'Das Cloudflare-Service-Token, weil es noch nicht mit diesem Gerät synchronisiert wurde.';

  @override
  String get settingsCredentials => 'Zugangsdaten';

  @override
  String get tray => 'Infobereich';

  @override
  String get mosh => 'Mosh';

  @override
  String get moshTip =>
      'UDP-Terminal mit lokaler Echo-Vorhersage und Roaming. Erfordert mosh-server und direkten UDP-Zugriff.';

  @override
  String get moshPrediction => 'Vorhersage';

  @override
  String get moshPredictionAdaptive => 'Adaptiv';

  @override
  String get moshPredictionAlways => 'Immer';

  @override
  String get moshPredictionNever => 'Nie';

  @override
  String get moshUdpPort => 'UDP-Port';

  @override
  String get moshServerPath => 'Pfad zu mosh-server';

  @override
  String get moshUnavailableViaProxy =>
      'Nicht verfügbar mit Jump-Server, Proxy, Tailscale, Tailcat oder ProxyCommand.';

  @override
  String moshLastContactFmt(int sec) {
    return 'Mosh · Letzter Kontakt vor $sec s';
  }

  @override
  String get moshUseSsh => 'SSH verwenden';

  @override
  String get moshServerNotFound =>
      'mosh-server wurde auf dem Server nicht gefunden.';

  @override
  String get moshUdpTimeout =>
      'Zeitüberschreitung beim UDP-Handshake. Stelle sicher, dass die UDP-Ports 60000–61000 offen sind.';

  @override
  String get appleWatchApp => 'Watch-App';

  @override
  String get settingsGroupPreferences => 'Einstellungen';

  @override
  String get settingsGroupDataAbout => 'Daten & Über';

  @override
  String get syncReset => 'Synchronisierung zurücksetzen';

  @override
  String get syncResetLocal => 'Lokalen Zustand zurücksetzen';

  @override
  String syncResetLocalTip(String remote) {
    return 'Lokalen Synchronisierungszustand löschen und erneut von $remote abrufen. Cloud-Daten bleiben erhalten.';
  }

  @override
  String get syncResetRemote => 'Cloud-Daten zurücksetzen';

  @override
  String syncResetRemoteTip(String remote) {
    return 'Synchronisierte Daten und Schlüssel auf $remote löschen und von diesem Gerät erneut hochladen.';
  }

  @override
  String syncResetRemoteConfirm(String remote) {
    return 'Synchronisierte Daten und Synchronisierungsschlüssel auf $remote löschen und von diesem Gerät erneut hochladen? Andere Geräte benötigen das aktuelle Backup-Passwort, um wieder zu synchronisieren.';
  }

  @override
  String get aboutOtherApps => 'Weitere Apps';

  @override
  String get aboutMosaicItDesc =>
      'Offline-Datenschutzschwärzung direkt auf dem Gerät';

  @override
  String get aboutLlmBoxDesc =>
      'Plattformübergreifender Multi-Modell-KI-Client';

  @override
  String get aboutMFuseDesc => 'Schlankes Medien- und Dateiwerkzeug';

  @override
  String get aboutAcknowledgements => 'Danksagungen';

  @override
  String get aboutContributors => 'Mitwirkende';

  @override
  String get aboutParticipants => 'Beteiligte';

  @override
  String get aboutMapData => 'Kartendaten';

  @override
  String get tagManage => 'Tags verwalten';

  @override
  String get tagHidden => 'Ausgeblendet';

  @override
  String get tagDuplicate => 'Tag existiert bereits';

  @override
  String get tagHideInstead => 'Stattdessen ausblenden';

  @override
  String tagDeleteInUseTip(String tag, int count) {
    return 'Entfernt #$tag aus $count Einträgen, ohne die Einträge selbst zu löschen.';
  }

  @override
  String tagDeleteUnusedTip(String tag) {
    return 'Derzeit nutzen keine Einträge #$tag. Schalte den Schalter aus, wenn du es für später behalten möchtest.';
  }

  @override
  String tagHiddenToast(String tag) {
    return '#$tag ausgeblendet';
  }

  @override
  String tagEnabledToast(String tag) {
    return '#$tag aktiviert';
  }

  @override
  String get tagBuiltIn => 'Integriert';

  @override
  String tagEmptyState(String tag) {
    return 'Keine Einträge unter #$tag';
  }

  @override
  String tagDeleteHiddenTip(String tag) {
    return 'Derzeit nutzen keine Einträge #$tag.';
  }

  @override
  String get tagAllHidden => 'Alle Tags sind ausgeblendet';

  @override
  String get tailscaleAccount => 'Tailscale-Konto';

  @override
  String get tailscaleAccounts => 'Tailscale';

  @override
  String get tailscaleAuthMode => 'Authentifizierung';

  @override
  String get tailscaleAuthInteractive => 'Interaktive Anmeldung';

  @override
  String get tailscaleAuthKey => 'Auth-Schlüssel';

  @override
  String get tailscaleControlUrl => 'Control-Server-URL';

  @override
  String get tailscaleHostname => 'Knoten-Hostname';

  @override
  String get tailscaleEphemeral => 'Temporärer Knoten';

  @override
  String get tailscaleSignIn => 'Anmelden';

  @override
  String get tailscaleConnect => 'Verbinden';

  @override
  String get tailscaleDisconnect => 'Trennen';

  @override
  String get tailscaleLogout => 'Abmelden';

  @override
  String get tailscaleLogoutConfirm =>
      'Dieses Gerät vom Tailnet abmelden und den lokalen Tailscale-Knotenstatus löschen?';

  @override
  String get tailscaleStateConnected => 'Verbunden';

  @override
  String get tailscaleStateConnecting => 'Verbindet';

  @override
  String get tailscaleStateNeedsLogin => 'Anmeldung erforderlich';

  @override
  String get tailscaleStateNeedsApproval => 'Freigabe erforderlich';

  @override
  String get tailscaleStateDisconnected => 'Getrennt';

  @override
  String get tailscaleUnavailable =>
      'Userspace-Tailscale ist in diesem Build nicht verfügbar.';

  @override
  String get tailscalePeers => 'Peers';

  @override
  String get tailscaleNoPeers => 'Keine Peers in diesem Tailnet.';

  @override
  String tailscalePeersOnline(int online, int total) {
    return '$online/$total online';
  }

  @override
  String tailscaleViewAllPeers(int count) {
    return 'Alle anzeigen ($count)';
  }

  @override
  String tailscaleShowMobileDevices(int count) {
    return 'Mobilgeräte anzeigen ($count)';
  }

  @override
  String get tailscaleBatchImport => 'Stapelimport';

  @override
  String termLiveSessions(int count) {
    return '$count aktiv';
  }

  @override
  String get termNewShellHere => 'Neues Terminal hier';

  @override
  String get hideHostAndIp => 'Host & IP ausblenden';

  @override
  String get sharePlainText => 'Klartext';

  @override
  String get filePreviewHex => 'Hex';

  @override
  String get filePreviewText => 'Text';

  @override
  String get filePreviewTree => 'Baum';

  @override
  String get filePreviewFormatted => 'Formatiert';

  @override
  String get filePreviewOpenExternal => 'Mit System-App öffnen';

  @override
  String get filePreviewHead => 'Anfang';

  @override
  String get filePreviewTail => 'Ende';

  @override
  String get filePreviewJumpOffset => 'Zu Offset springen';

  @override
  String filePreviewTruncated(int count) {
    return 'Zeige erste $count Einträge';
  }

  @override
  String filePreviewDownloading(String name) {
    return 'Lade $name herunter';
  }

  @override
  String get filePreviewNotFound => 'Keine Treffer gefunden';

  @override
  String get remoteDesktopShortcuts => 'Tastenkürzel';

  @override
  String get remoteDesktopHideToolbar => 'Symbolleiste ausblenden';

  @override
  String get remoteDesktopDirect => 'Direkt';

  @override
  String get remoteDesktopViaServer => 'Über Server';

  @override
  String get remoteDesktopRightClick => 'Rechtsklick';

  @override
  String get remoteDesktopMiddleClick => 'Mittelklick';

  @override
  String get remoteDesktopHideKeyboard => 'Tastatur ausblenden';

  @override
  String get settingsNetwork => 'Netzwerk';

  @override
  String get settingsGroupConnections => 'Verbindungen';

  @override
  String get smartNoPerm => 'Berechtigung erforderlich';

  @override
  String get smartStopSudo => 'Passwortloses sudo deaktivieren';

  @override
  String get smartConfigure => 'Einrichten';

  @override
  String get smartPermSheetTitle => 'S.M.A.R.T.-Zugriff einrichten';

  @override
  String get smartPermSheetSub =>
      'smartctl braucht Lesezugriff auf Blockgeräte. Wähle, wie der Zugriff gewährt wird, ohne sudo-Warnmails auszulösen:';

  @override
  String get smartPermTabDisk => 'Gruppe disk';

  @override
  String get smartPermTabSudo => 'NOPASSWD';

  @override
  String get smartPermDiskNote =>
      'Fügt das Konto der Gruppe disk hinzu und verbindet SSH neu, damit die neue Gruppe sofort gilt.';

  @override
  String get smartPermMonitorDiskNote =>
      'Füge das Konto des Monitor-Dienstes der Gruppe disk hinzu (nur SATA/SCSI) und starte den Monitor-Dienst neu, damit die neue Gruppe gilt.';

  @override
  String get smartPermSudoNote =>
      'Schreibt eine eigene sudoers-Datei (/etc/sudoers.d/zz-serverbox-smartctl, 0440) und aktiviert passwortloses sudo für smartctl.';

  @override
  String get smartPermMonitorSudoNote =>
      'Setze nach dem Schreiben der sudoers-Datei SBM_SMARTCTL_SUDO=1 für den Monitor-Dienst und starte ihn neu.';

  @override
  String get smartPermApply => 'Jetzt einrichten';

  @override
  String get smartPermApplying => 'Wird eingerichtet…';

  @override
  String get smartPermApplied => 'S.M.A.R.T.-Zugriff eingerichtet';

  @override
  String get smartPermFailed => 'Einrichtung fehlgeschlagen';

  @override
  String get smartPermEnableRecheck => 'Aktivieren und erneut prüfen';

  @override
  String get smartPermRecheck => 'Erneut prüfen';

  @override
  String get smartOpenTerminal => 'SSH-Terminal öffnen';

  @override
  String permGrantGroupTitle(String group) {
    return 'Zugriff über die Gruppe $group gewähren';
  }

  @override
  String permGrantGroupSub(String group) {
    return 'Füge dieses Konto der Gruppe $group hinzu und verbinde SSH neu, damit der Zugriff ohne jedes Mal nach sudo zu fragen funktioniert.';
  }

  @override
  String permGrantGroupNote(String group) {
    return 'Fügt das Konto der Gruppe $group hinzu und verbindet SSH neu, damit die neue Gruppe sofort gilt.';
  }

  @override
  String permGrantGroupApplied(String group) {
    return 'Zur Gruppe $group hinzugefügt';
  }

  @override
  String get routeDialMode => 'Verbindungsmodus';

  @override
  String get routeDialModeGlobal => 'Globaler Einstellung folgen';

  @override
  String get routeDialModeSequential => 'Sequenziell';

  @override
  String get routeDialModeRace => 'Parallel (Race)';

  @override
  String get routeEditorSimple => 'Einfach';

  @override
  String get routeEditorAdvanced => 'Erweitert';

  @override
  String get routeAddRoute => 'Route hinzufügen';

  @override
  String get routeHop => 'Hop';

  @override
  String get routeHopThroughServer => 'Über einen Server';

  @override
  String get routeHopThisDeviceTailscale => 'Tailscale dieses Geräts';

  @override
  String get routePromoteToShared => 'Als geteilt freigeben';

  @override
  String get routeSharedBadge => 'Geteilt';

  @override
  String get routePrivateBadge => 'Privat';

  @override
  String get routeUseSharedCredential => 'Geteilte Zugangsdaten verwenden';

  @override
  String get routeUseSharedNode => 'Geteilten Knoten verwenden';

  @override
  String get routePickServerNode => 'Server-Endpunkt wählen';

  @override
  String get sharedCredentials => 'Geteilte Zugangsdaten';

  @override
  String get sharedNodes => 'Geteilte Knoten';

  @override
  String routeAffectedServers(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Betrifft $count Server',
      one: 'Betrifft 1 Server',
      zero: 'Von keinem Server verwendet',
    );
    return '$_temp0';
  }

  @override
  String routeAffectedNodes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Von $count Knoten verwendet',
      one: 'Von 1 Knoten verwendet',
    );
    return '$_temp0';
  }

  @override
  String routeDeleteServerAffected(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count weitere Server routen über diesen Server. Betroffene Routen werden entfernt.',
      one: '1 weiterer Server routet über diesen Server. Betroffene Routen werden entfernt.',
    );
    return '$_temp0';
  }

  @override
  String routeDeleteServerLeftEmpty(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Server haben danach keine aktive Route mehr:',
      one: '1 Server hat danach keine aktive Route mehr:',
    );
    return '$_temp0';
  }

  @override
  String get routeDeleteSharedInUseTitle =>
      'Wird verwendet und kann nicht gelöscht werden';

  @override
  String routeDeleteSharedInUseBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Noch von $count Servern verwendet. Entferne zuerst die Referenzen.',
      one: 'Noch von 1 Server verwendet. Entferne zuerst die Referenz.',
    );
    return '$_temp0';
  }

  @override
  String routeDeleteSharedNodesInUse(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Noch von $count Knoten verwendet. Entferne zuerst die Referenzen.',
      one: 'Noch von 1 Knoten verwendet. Entferne zuerst die Referenz.',
    );
    return '$_temp0';
  }

  @override
  String routeDeleteKeyInUse(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Von $count Zugangsdatensätzen verwendet. Beim Löschen wird dieser Schlüssel daraus entfernt.',
      one: 'Von 1 Zugangsdatensatz verwendet. Beim Löschen wird dieser Schlüssel daraus entfernt.',
    );
    return '$_temp0';
  }

  @override
  String get routeErrEmpty => 'Füge mindestens eine Route hinzu.';

  @override
  String get routeErrNoEnabled => 'Aktiviere mindestens eine Route.';

  @override
  String get routeErrNonDestination =>
      'Ein Routenziel muss SSH, Monitor oder Lokal sein.';

  @override
  String get routeErrLocalNotSole =>
      'Lokal kann nicht zusammen mit anderen Routen aktiv sein.';

  @override
  String get routeErrLocalAsVia => 'Lokal kann nicht als Hop verwendet werden.';

  @override
  String get routeErrDeviceLocalHasVia =>
      'Tailscale, Tailcat und ProxyCommand können keinen Hop verwenden.';

  @override
  String get routeErrTailcatOnlySsh => 'Tailcat unterstützt nur SSH.';

  @override
  String get routeErrCommandOnlySsh => 'ProxyCommand unterstützt nur SSH.';

  @override
  String get routeErrViaCycle => 'Die Hop-Kette enthält eine Schleife.';

  @override
  String get routeErrMissingNode =>
      'Ein referenzierter Knoten existiert nicht mehr.';

  @override
  String get routeErrMissingCredential =>
      'Ein referenzierter Zugangsdatensatz existiert nicht mehr.';

  @override
  String get routeErrMissingTailscale =>
      'Ein referenziertes Tailscale-Konto existiert nicht mehr.';

  @override
  String get routeErrPendingRef =>
      'Ein referenziertes Objekt wird noch synchronisiert.';

  @override
  String get routeErrCredKindMismatch =>
      'Der Typ der Zugangsdaten passt nicht zum Knoten.';

  @override
  String get routeErrInvalidOwnership =>
      'Geteilte Objekte können keine privaten Objekte referenzieren.';

  @override
  String get routeWarnTitle => 'Routen vor dem Speichern prüfen';

  @override
  String get routeWarnSaveAnyway => 'Trotzdem speichern';

  @override
  String routeWarnExcessiveDepth(int depth) {
    return 'Die Hop-Kettentiefe ($depth) überschreitet 8.';
  }

  @override
  String routeWarnTailnetNoHop(String host) {
    return '$host sieht nach einer Tailscale-Adresse aus, hat aber kein Tailscale-Konto und keinen Hop.';
  }

  @override
  String routeWarnTailscaleNotInPeers(String host, String account) {
    return '$host gehört nicht zu den Peers von $account. Wenn ein anderer Server es über sein eigenes Tailscale erreicht, verbinde stattdessen über diesen Server.';
  }

  @override
  String get routeCanvasTitle => 'Topologie';

  @override
  String get routeCanvasFitView => 'Ansicht einpassen';

  @override
  String get routeCanvasAddRouteVia => 'Route über diesen Hop hinzufügen';

  @override
  String get routeCanvasChangeHop => 'Hop ändern';

  @override
  String get routeCanvasDeviceAnchored => 'Nur direkt am Gerät';

  @override
  String get routeBatchApply => 'Auf Server anwenden';

  @override
  String get routeBatchApplyReplace => 'Routen ersetzen';

  @override
  String get routeBatchApplyAppend => 'Routen anhängen';

  @override
  String get routeBatchKeepEndpoints =>
      'Adresse & Zugangsdaten jedes Servers behalten';

  @override
  String routeBatchAppliedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Routen auf $count Server angewendet',
      one: 'Routen auf 1 Server angewendet',
    );
    return '$_temp0';
  }

  @override
  String routeBatchSkippedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Server übersprungen',
      one: '1 Server übersprungen',
    );
    return '$_temp0';
  }

  @override
  String get resolved => 'Behoben';

  @override
  String get termTitleFormat => 'Terminaltitel-Format';

  @override
  String get termTitleFormatVars => 'Variablen';

  @override
  String get termTitleFormatPresets => 'Vorlagen';

  @override
  String get termTitleVarDir => 'Kurzer Pfad';

  @override
  String get termTitleVarFullDir => 'Voller Pfad';

  @override
  String get termTitleVarBin => 'Programm';

  @override
  String get termTitleVarOsc => 'OSC-Titel';

  @override
  String get termTitleVarServer => 'Server';

  @override
  String get termTitleVarProto => 'Protokoll';

  @override
  String get termTitleModeBlocks => 'Blöcke';

  @override
  String get termTitleModeTemplate => 'Vorlage';

  @override
  String get termTitleOrder => 'Reihenfolge';

  @override
  String get termTitleSeparator => 'Trennzeichen';

  @override
  String get termTitleSepSpace => 'Leerzeichen';

  @override
  String get termTitleEmptyTrack => 'Felder unten zum Hinzufügen antippen';

  @override
  String get sshRouteCloudflare => 'Cloudflare';

  @override
  String get cloudflareHostname => 'Hostname überschreiben';

  @override
  String get cloudflareAuthBrowser => 'Browser-Anmeldung';

  @override
  String get cloudflareAuthServiceToken => 'Service-Token';

  @override
  String get cloudflareServiceTokenId => 'Client-ID';

  @override
  String get cloudflareServiceTokenSecret => 'Client-Secret';

  @override
  String get cloudflareServiceTokenIncomplete =>
      'Sowohl Client-ID als auch Client-Secret sind erforderlich';

  @override
  String get cloudflareSignInTitle => 'Cloudflare Access';

  @override
  String get cloudflareOpenBrowser => 'Browser öffnen';

  @override
  String get cloudflareBrowserNotOpened => 'Der Browser wurde nicht geöffnet';

  @override
  String get cloudflareWaitingLogin => 'Warte auf Anmeldung...';

  @override
  String get cloudflareSignedIn => 'Angemeldet';

  @override
  String get cloudflareNotSignedIn => 'Nicht angemeldet';

  @override
  String get cloudflareSignInRequired =>
      'Anmeldung bei Cloudflare Access erforderlich';

  @override
  String get cloudflareAccessDenied =>
      'Cloudflare Access hat die Anfrage abgelehnt';

  @override
  String get cloudflareSignOut => 'Abmelden';

  @override
  String get cloudflareNoPolicy =>
      'Keine Cloudflare Access-Richtlinie für diesen Host';

  @override
  String get cloudflareLoginTimeout => 'Cloudflare-Access-Anmeldung abgelaufen';

  @override
  String get cloudflareMetadataInvalid =>
      'Cloudflare-Access-Anwendung konnte nicht überprüft werden';

  @override
  String get cloudflareInvalidHost => 'Ungültiger Cloudflare-Tunnel-Hostname';

  @override
  String get cloudflareInvalidCredential =>
      'Ungültiges Cloudflare-Service-Token';

  @override
  String get cloudflareTunnelFailed =>
      'Cloudflare-Tunnel-Verbindung fehlgeschlagen';

  @override
  String get routeErrCloudflareOnlySsh =>
      'Cloudflare Access kann nur SSH übertragen.';

  @override
  String get localShell => 'Lokale Shell';

  @override
  String get localShellNotFound => 'Shell-Ausführungsdatei nicht gefunden';

  @override
  String get hostHintTailscaleTitle => 'Tailscale-Adresse';

  @override
  String get hostHintTailscaleTip =>
      'Für eine direkte Verbindung ist ein System-VPN erforderlich; wechseln Sie in den Modus Erweitert, um einen Tailscale-Hop zu nutzen.';

  @override
  String get hostHintCloudflareTip =>
      'Wechseln Sie in den Modus Erweitert, um über einen Cloudflare Access-Hop zu verbinden.';

  @override
  String get hostHintTailcatTip =>
      'Wechseln Sie in den Modus Erweitert, um diese Adresse als Tailcat-Hop hinzuzufügen.';

  @override
  String hostHintUseHop(String hop) {
    return '$hop verwenden';
  }

  @override
  String get hostHintSwitchAdvanced => 'Zu Erweitert wechseln';

  @override
  String get hostHintProbeCloudflare => 'Prüfen';

  @override
  String get viewConnectionTrace => 'Trace ansehen';

  @override
  String get traceTopology => 'Routenpfad';

  @override
  String get traceTimeline => 'Phasenzeiten';

  @override
  String get traceThisDevice => 'Gerät';

  @override
  String get traceNotReached => 'Nicht erreicht';

  @override
  String get traceCancelled => 'Abgebrochen';

  @override
  String get traceEmpty => 'Kein Trace im Speicher';

  @override
  String get traceStageTransport => 'Transport';

  @override
  String get traceStageVerify => 'Prüfung';

  @override
  String get traceStageAuth => 'Auth';

  @override
  String get traceStageConfig => 'Konfig';

  @override
  String get traceModeRace => 'Parallel';

  @override
  String get traceModeSequential => 'Sequenziell';

  @override
  String traceHops(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Hops',
      one: '1 Hop',
    );
    return '$_temp0';
  }

  @override
  String get traceOutcomeOk => 'OK';

  @override
  String get traceOutcomeSkip => 'Überspr.';

  @override
  String get traceNetWifi => 'WLAN';

  @override
  String get traceNetCellular => 'Mobilfunk';

  @override
  String get traceNetEthernet => 'Ethernet';

  @override
  String get traceNetVpn => 'VPN';

  @override
  String get traceNetBluetooth => 'Bluetooth';

  @override
  String get traceNetSatellite => 'Satellit';

  @override
  String get traceNetOther => 'Sonstige';

  @override
  String get traceNetNone => 'Offline';

  @override
  String get traceNetUnknown => 'Unbekannt';

  @override
  String get traceFailUnreachable => 'Nicht erreichbar';

  @override
  String get traceFailVerifyMismatch => 'Schlüsselfehler';

  @override
  String get traceFailFirstContact => 'Unbestätigt';

  @override
  String get traceFailAuth => 'Auth fehlgeschlagen';

  @override
  String get traceFailProxyDenial => 'Proxy abgelehnt';

  @override
  String get traceFailUserDecision => 'Abgebrochen';

  @override
  String get traceFailConfig => 'Konfigurationsfehler';

  @override
  String get traceNodeLocal => 'Lokal';
}
