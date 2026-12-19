// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'l10n.dart';

// ignore_for_file: type=lint

/// The translations for Dutch Flemish (`nl`).
class AppLocalizationsNl extends AppLocalizations {
  AppLocalizationsNl([String locale = 'nl']) : super(locale);

  @override
  String get crashCollect => 'Diagnostische gegevens';

  @override
  String get crashCollectIntro =>
      'ServerBox registreert informatie over het gebruik om problemen te onderzoeken en op te lossen.';

  @override
  String get crashCollectNone => 'Niets';

  @override
  String get crashCollectNoneTip =>
      'Het rapport wordt alleen op dit apparaat opgeslagen. Na een crash kun je het handmatig versturen.';

  @override
  String get crashCollectBasic => 'Basisgegevens';

  @override
  String get crashCollectBasicTip =>
      'Bevat alleen crashinformatie, geen logs of prestatiegegevens. **Dit helpt de app te verbeteren en bugs op te lossen.**';

  @override
  String get crashCollectFooter =>
      'Ongeacht het gekozen niveau worden bekende servernamen, adressen en gebruikersnamen tijdens het vastleggen vervangen door tijdelijke aanduidingen. Je kunt het verzamelingsniveau later wijzigen in Instellingen.';

  @override
  String get privacy => 'Privacy';

  @override
  String get privacyPolicy => 'Privacybeleid';

  @override
  String get crashLastRunFailed =>
      'ServerBox is tijdens de vorige uitvoering onverwacht afgesloten.';

  @override
  String get crashReportTitle => 'Crashrapport';

  @override
  String get crashReportHint =>
      'Dit is het logboek van de vorige uitvoering. Bekende servernamen en adressen zijn vervangen door plaatsaanduidingen, maar andere gegevens kunnen achterblijven. Lees het zorgvuldig door voordat je het indient.';

  @override
  String get crashReportSubmit => 'Kopiëren en melden';

  @override
  String get preReleaseUpdates => 'Pre-release-updates ontvangen';

  @override
  String get addSystemPrivateKeyTip =>
      'Er is momenteel geen privésleutel, wilt u degene toevoegen die bij het systeem wordt geleverd (~/.ssh/id_rsa)?';

  @override
  String get added2List => 'Toegevoegd aan takenlijst';

  @override
  String get askAi => 'AI vragen';

  @override
  String get askAiInsertTerminal => 'In terminal invoegen';

  @override
  String get remoteDesktop => 'Extern bureaublad';

  @override
  String get askAiRiskReadOnly => 'Alleen lezen';

  @override
  String get askAiRiskCaution => 'Wijzigt het systeem';

  @override
  String get askAiRiskUnvetted => 'Niet-geverifieerde host';

  @override
  String get askAiRiskDestructive => 'Hoog risico';

  @override
  String get askAiHistory => 'Gespreksgeschiedenis';

  @override
  String get askAiNewConversation => 'Nieuw gesprek';

  @override
  String get askAiUntitledConversation => 'Naamloos';

  @override
  String get askAiRenameConversation => 'Gesprek hernoemen';

  @override
  String get askAiDeleteConversationTitle => 'Dit gesprek verwijderen?';

  @override
  String get askAiDeleteConversationTip =>
      'Verwijdert het van dit apparaat. Kan niet ongedaan worden gemaakt.';

  @override
  String get agentNoConversations => 'Geen opgeslagen gesprekken';

  @override
  String get agentClearTerminalHistoryTitle =>
      'Gesprekken van deze terminal wissen?';

  @override
  String get agentClearTerminalHistoryTip =>
      'Gesprekken in de terminal van deze server worden van dit apparaat verwijderd. Dit kan niet ongedaan worden gemaakt.';

  @override
  String get agentClearAllHistoryTitle =>
      'Alle gesprekken op dit apparaat wissen?';

  @override
  String get agentClearAllHistoryTip =>
      'Alle Agent-gesprekken op dit apparaat, inclusief die in de terminal van elke server, worden verwijderd. Dit kan niet ongedaan worden gemaakt.';

  @override
  String get agentTransfer => 'Importeren of exporteren';

  @override
  String get agentExportMarkdown => 'Exporteren als Markdown';

  @override
  String get agentExportJson => 'Exporteren als JSON';

  @override
  String get agentExportListMarkdown => 'Lijst exporteren als Markdown';

  @override
  String get agentExportListJson => 'Lijst exporteren als JSON';

  @override
  String get agentExportAll => 'Alle gesprekken exporteren';

  @override
  String get agentImport => 'Gesprekken importeren';

  @override
  String get agentImportInvalid =>
      'Dit bestand is geen export van Agent-gesprekken.';

  @override
  String get agentImportNone => 'Geen nieuwe gesprekken om te importeren.';

  @override
  String agentImportResult(int imported, int skipped) {
    return '$imported geïmporteerd. $skipped al bestaande overgeslagen.';
  }

  @override
  String get agentSshTerminal => 'Terminal';

  @override
  String get agentCommandMayStillRun =>
      'De gestopte opdracht draait mogelijk nog op de server.';

  @override
  String get agentToolShell => 'Shell';

  @override
  String get agentToolReadFile => 'Bestand lezen';

  @override
  String get agentToolWriteFile => 'Bestand schrijven';

  @override
  String get floatOverTabs => 'Boven andere tabbladen zweven';

  @override
  String get agentToolSshConnect => 'SSH verbinden';

  @override
  String get agentToolSshDisconnect => 'SSH verbreken';

  @override
  String get agentSshConnectTitle => 'Met een nieuwe host verbinden';

  @override
  String get agentAuthMethod => 'Authenticatie';

  @override
  String get agentSshConnectTip =>
      'Agent vraagt om een SSH-verbinding. Voer hier het wachtwoord in.';

  @override
  String get agentAdHocSessions => 'Tijdelijke verbindingen';

  @override
  String get agentSaveServerTitle => 'Als server opslaan';

  @override
  String get agentSaveServerTip =>
      'De gegevens van deze host en het wachtwoord dat je invoert, worden op dit apparaat opgeslagen.';

  @override
  String get agentMonitorOptional => 'Monitor (optioneel)';

  @override
  String get authFailTip => 'Authenticatie mislukt. Controleer de gegevens';

  @override
  String get autoConnect => 'Automatisch verbinden';

  @override
  String get autoRun => 'Automatisch uitvoeren';

  @override
  String get autoUpdateHomeWidget => 'Automatische update van home-widget';

  @override
  String get availableTabs => 'Beschikbare tabbladen';

  @override
  String get backupEncrypted => 'Back-up is versleuteld';

  @override
  String get backupPassword => 'Back-up wachtwoord';

  @override
  String get backupPasswordRemoveSynced =>
      'Hiermee wordt het back-upwachtwoord verwijderd op alle apparaten die dezelfde iCloud-sleutelhanger gebruiken. De synchronisatie wordt gepauzeerd totdat er een nieuw wachtwoord wordt ingesteld.';

  @override
  String get backupPasswordRemoved => 'Back-up wachtwoord verwijderd';

  @override
  String get backupPasswordSet => 'Back-up wachtwoord ingesteld';

  @override
  String get backupPasswordTip =>
      'Versleutelt back-ups en gesynchroniseerde gegevens. Alle apparaten moeten hetzelfde wachtwoord gebruiken; als je het op één apparaat wijzigt, voer dan op de andere het nieuwe wachtwoord in.';

  @override
  String get backupPasswordRequired =>
      'Back-ups vereisen een back-upwachtwoord';

  @override
  String get backupPasswordWrong => 'Onjuist back-up wachtwoord';

  @override
  String get connectAll => 'Alles verbinden';

  @override
  String get disconnectAll => 'Alles verbreken';

  @override
  String get distIcon => 'Distributiemarkeringen';

  @override
  String get distIconIntroLegal =>
      'Een merkteken zegt alleen wat dit apparaat van het externe systeem heeft gelezen; dat kan onjuist of verouderd zijn en duidt geen afgeleide, herbouw of specifieke versie aan. Kan het niet worden vastgesteld, dan wordt een neutraal pictogram getekend.\n\nElk merkteken is een handelsmerk van de betreffende eigenaar en wordt hier alleen gebruikt om te verwijzen naar het systeem dat het aanduidt.';

  @override
  String get distIconTip =>
      'Toon naast elke server een klein teken van het systeem dat er lijkt te draaien';

  @override
  String get distNameMap => 'Naamtoewijzing';

  @override
  String get distNameMapTip =>
      'Stel dit alleen in als de bestandsnaam van een distributiepictogram op de host afwijkt van de naam die de app gebruikt. Gebruik de app-naam als sleutel en de werkelijke bestandsnaam als waarde. Laat dit leeg als er geen pictogrammen ontbreken.';

  @override
  String get logoUrl => 'Logo-URL';

  @override
  String get logoUrlTip =>
      'De grote afbeelding boven aan de pagina van een server, in de eigen kleuren.';

  @override
  String get globe => 'Wereldbol';

  @override
  String get locationTip =>
      'Waar deze server op de globe wordt getekend. Breedtegraad en dan lengtegraad, in graden — bijvoorbeeld 39.9042, 116.4074.';

  @override
  String get markUrl => 'Merkteken-URL';

  @override
  String get markUrlTip =>
      'Het kleine teken naast een servernaam in lijsten. Leeg betekent geen.\n\nNiet dezelfde afbeelding als het logo';

  @override
  String get navTabMenuTip =>
      'Houd een tabblad ingedrukt of klik erop met de rechtermuisknop om alle servers in dat tabblad tegelijk te verbinden of te verbreken.';

  @override
  String nTags(int count) {
    return '$count tags';
  }

  @override
  String get remoteBackupPasswordRequired =>
      'Externe back-ups vereisen een niet-leeg back-upwachtwoord';

  @override
  String get monitorHttpsRequired =>
      'Een externe Monitor vereist HTTPS, tenzij HTTP ervoor is toegestaan.';

  @override
  String get monitorAllowInsecureHttp => 'HTTP toestaan';

  @override
  String get plainHttpTitle => 'Deze Monitor gebruikt niet-versleutelde HTTP.';

  @override
  String get plainHttpTip =>
      'Wachtwoorden en alle door de app opgevraagde gegevens worden onversleuteld verzonden. Er wordt niets verzonden voordat je de verbinding toestaat.';

  @override
  String get allowForThisServer => 'Toestaan voor deze server';

  @override
  String get viewError => 'Fout bekijken';

  @override
  String get copyConnectionTrace => 'Trace kopiëren';

  @override
  String get monitorAllowInsecureHttpTip =>
      'Alleen op een vertrouwd privénetwerk dat het transport zelf versleutelt, zoals Tailscale';

  @override
  String monitorHttpTip(String url) {
    return 'Lees de status van deze server via de HTTP-interface van **Monitor** in plaats van opdrachten via SSH uit te voeren.\n\nMonitor moet eerst op de server zijn geïnstalleerd; dat maakt trends, de Watch-app en de widgets op het startscherm mogelijk.\n\n[Monitor instellen]($url)';
  }

  @override
  String get backupThemesNotRestored =>
      'Hersteld, behalve deze thema’s. Installeer ze opnieuw vanuit de themastore of het oorspronkelijke bestand.';

  @override
  String get icloudBackupStateConflict => 'Conflict gevonden';

  @override
  String get bgRun => 'Uitvoeren op de achtergrond';

  @override
  String get bgRunTip =>
      'Deze schakelaar betekent alleen dat het programma zal proberen op de achtergrond uit te voeren, of het in de achtergrond kan worden uitgevoerd, hangt af van of de toestemming is ingeschakeld of niet. Voor native Android, schakel \"Batterijoptimalisatie\" uit in deze app, en voor miui, wijzig de energiebesparingsbeleid naar \"Onbeperkt\".';

  @override
  String get trayReadings => 'Metingen';

  @override
  String get trayChart => 'Grafiek';

  @override
  String get trayChartNone => 'Geen';

  @override
  String get trayCompact => 'Compacte rijen';

  @override
  String get trayCompactTip =>
      'Eén regel per server, zonder grafiek. Linux gebruikt altijd een indeling van één regel omdat het paneelmenu via D-Bus wordt verstuurd, dat een label in plaats van een aangepaste indeling overbrengt; de geselecteerde grafiek kan wel als afbeelding worden toegevoegd.';

  @override
  String get trayKeepRunning => 'In het systeemvak blijven draaien';

  @override
  String get trayKeepRunningTip =>
      'Als je het venster sluit, blijft de app in de menubalk of het systeemvak actief en je servers bewaken. Schakel dit uit om de app met de sluitknop te beëindigen.';

  @override
  String get desktopStartup => 'Opstarten';

  @override
  String get launchAtLogin => 'Starten bij aanmelden';

  @override
  String get startMinimized => 'Geminimaliseerd in het systeemvak starten';

  @override
  String get bgRunNeedsNotification =>
      'Op de achtergrond draaien vereist een permanente melding, en deze app heeft geen meldingsrechten. Tik om ze toe te staan.';

  @override
  String get clearAllStatsContent =>
      'Weet u zeker dat u alle serververbindingsstatistieken wilt wissen? Deze actie kan niet ongedaan worden gemaakt.';

  @override
  String get clearAllStatsTitle => 'Alle statistieken wissen';

  @override
  String get clearAllSettings => 'Alle instellingen wissen';

  @override
  String clearServerStatsContent(String serverName) {
    return 'Weet u zeker dat u de verbindingsstatistieken voor server \"$serverName\" wilt wissen? Deze actie kan niet ongedaan worden gemaakt.';
  }

  @override
  String clearServerStatsTitle(String serverName) {
    return 'Statistieken van $serverName wissen';
  }

  @override
  String get clearThisServerStats => 'Statistieken van deze server wissen';

  @override
  String get closeAfterSave => 'Opslaan en sluiten';

  @override
  String get collapseUITip =>
      'Of lange lijsten in de UI standaard moeten worden ingeklapt';

  @override
  String get connectionDetails => 'Verbindingsdetails';

  @override
  String get connectionStats => 'Verbindingsstatistieken';

  @override
  String get connectionStatsDesc =>
      'Bekijk server verbindingssucces ratio en geschiedenis';

  @override
  String get containerTrySudoTip =>
      'Bijvoorbeeld: als de gebruikersnaam in de app aaa is, maar Docker als root is geïnstalleerd, schakel je deze optie in.';

  @override
  String get containerSudoPasswordRequired =>
      'Voor toegang tot Docker is een sudo-wachtwoord nodig. Voer het wachtwoord in.';

  @override
  String get containerSudoPasswordIncorrect =>
      'Het sudo-wachtwoord is onjuist of dit account mag sudo niet gebruiken. Probeer het opnieuw.';

  @override
  String get copyPath => 'Pad kopiëren';

  @override
  String get customCmd => 'Aangepaste opdrachten';

  @override
  String get deleteServers => 'Servers batchgewijs verwijderen';

  @override
  String get deleteDirRecursive => 'De map en alles erin verwijderen';

  @override
  String get dirEmpty => 'Zorg ervoor dat de map leeg is.';

  @override
  String get discoverSshServers => 'SSH-servers zoeken';

  @override
  String get discoveryFailed => 'Ontdekking mislukt';

  @override
  String get distro => 'Distributie';

  @override
  String get diskHealth => 'Schijfgezondheid';

  @override
  String dl2Local(String fileName) {
    return 'Download $fileName naar lokaal?';
  }

  @override
  String get dockerEmptyRunningItems =>
      'Er zijn geen actieve containers.\nDit kan komen doordat:\n- De Docker-installatiegebruiker niet overeenkomt met de gebruikersnaam die is geconfigureerd binnen de app.\n- De omgevingsvariabele DOCKER_HOST is niet correct gelezen. U kunt deze krijgen door `echo \$DOCKER_HOST` in de terminal uit te voeren.';

  @override
  String get dockerProjectOther => 'Overig';

  @override
  String get dockerPruneTip =>
      'Verwijder ongebruikte gegevens om schijfruimte vrij te maken';

  @override
  String get editVirtKeys => 'Virtuele toetsen';

  @override
  String get editorHighlightTip =>
      'De huidige codehighlighting-prestaties zijn slechter en kunnen optioneel worden uitgeschakeld om te verbeteren.';

  @override
  String get envVars => 'Omgevingsvariabele';

  @override
  String get extraArgs => 'Extra argumenten';

  @override
  String fileTooLarge(String file, String size, String sizeMax) {
    return 'Bestand “$file” is $size groot en overschrijdt de limiet van $sizeMax.';
  }

  @override
  String changedElsewhereOverwrite(String name) {
    return '\'$name\' is elders gewijzigd nadat het werd geopend. Overschrijven?';
  }

  @override
  String fileChangedOverwrite(String file) {
    return '\'$file\' is op de server gewijzigd nadat het werd geopend. Overschrijven?';
  }

  @override
  String get fileDirGone => 'Deze map is er niet meer';

  @override
  String get fileDirGoneTip => 'Het is verwijderd of hernoemd';

  @override
  String get fullScreen => 'Volledig scherm';

  @override
  String get fullScreenAllServers => 'Alle servers';

  @override
  String get fullScreenOneServer => 'Eén server';

  @override
  String fullScreenConnectedFmt(int connected, int total) {
    return '$connected / $total verbonden';
  }

  @override
  String get fullScreenExit => 'Volledig scherm afsluiten';

  @override
  String get fullScreenJitter => 'Inbrandbescherming';

  @override
  String get fullScreenTip =>
      'Moet de volledig schermmodus worden ingeschakeld wanneer het apparaat naar de liggende modus wordt gedraaid? Deze optie is alleen van toepassing op het servertabblad.';

  @override
  String get goto => 'Ga naar';

  @override
  String get homeTabs => 'Home-tabbladen';

  @override
  String get homeTabsCustomizeDesc =>
      'Pas aan welke tabbladen op de startpagina worden weergegeven en hun volgorde';

  @override
  String get image => 'Afbeelding';

  @override
  String get macDmgImportDenied =>
      'macOS liet de gegevens van de vorige versie niet lezen';

  @override
  String get macDmgImported => 'Gegevens van de vorige versie geïmporteerd';

  @override
  String get macDmgImportFailed =>
      'Kon de gegevens van de vorige versie niet lezen';

  @override
  String get macDmgTitle => 'DMG-versie';

  @override
  String get showHiddenFiles => 'Verborgen bestanden tonen';

  @override
  String get sshKeyAlgorithm => 'Algoritme';

  @override
  String get sshKeyComment => 'Opmerking';

  @override
  String get sshKeyGenerate => 'Sleutelpaar genereren';

  @override
  String get sshKeyGenerating => 'Bezig met genereren…';

  @override
  String sshKeyLockedFmt(String name) {
    return 'De privésleutel [$name] is niet ontgrendeld.';
  }

  @override
  String get sshKeyPassphraseTip =>
      'Optioneel. Een sleutel met wachtwoordzin wordt versleuteld opgeslagen en wordt gevraagd zodra een verbinding de sleutel voor het eerst gebruikt.';

  @override
  String get sshKeyPassphraseWrong => 'Onjuiste wachtwoordzin.';

  @override
  String get sshKeyPublicKey => 'Publieke sleutel';

  @override
  String get sshKeyPublicKeyTip =>
      'Voeg deze regel toe aan ~/.ssh/authorized_keys op de server.';

  @override
  String get sshKeyRecommended => 'Aanbevolen';

  @override
  String get rememberKeyPassphrase => 'Wachtwoordzinnen van sleutels onthouden';

  @override
  String get rememberKeyPassphraseTip =>
      'Slaat wachtwoordzinnen van versleutelde privésleutels op, zodat je ze na het herstarten niet opnieuw hoeft in te voeren. Als je dit uitschakelt, worden de opgeslagen wachtwoordzinnen van dit apparaat verwijderd.';

  @override
  String sshKeyUnlockTip(String name) {
    return 'Voer de wachtwoordzin voor de privésleutel [$name] in.';
  }

  @override
  String get ungrouped => 'Zonder groep';

  @override
  String get containerReclaimable => 'Vrij te maken';

  @override
  String get unused => 'Ongebruikt';

  @override
  String get dangling => 'Bungelend';

  @override
  String get pruneUnusedImages => 'Ongebruikte images opschonen';

  @override
  String get pruneDanglingImages => 'Bungelende images opschonen';

  @override
  String get pruneImages => 'Images opschonen';

  @override
  String get unusedTaggedImages => 'Ongebruikte tags';

  @override
  String get pruneDanglingImagesTip => 'Verwijdert alleen loshangende images.';

  @override
  String get pruneUnusedImagesTip =>
      'Verwijder ook getagde images die door geen container worden gebruikt.';

  @override
  String get includeUnusedVolumesTip =>
      'Verwijder ook volumes die door geen container worden gebruikt.';

  @override
  String get pruneCommandPreview => 'Opdrachtvoorbeeld';

  @override
  String get pruneForceSshTip =>
      '-f slaat de interactieve bevestiging over en is bij SSH-uitvoering altijd ingeschakeld.';

  @override
  String get pruneVolumes => 'Volumes opschonen';

  @override
  String get pruneUnusedData => 'Ongebruikte gegevens opschonen';

  @override
  String get pull => 'Pull';

  @override
  String get invalidHostFormat =>
      'Ongeldige hostindeling. Alleen IPv4-, IPv6- en domeintekens zijn toegestaan.';

  @override
  String nameAlreadyExistsFmt(String name) {
    return '\'$name\' bestaat al';
  }

  @override
  String get noJumpServerAvailable => 'Geen jumpserver beschikbaar.';

  @override
  String get keepForeground => 'Houd de app op de voorgrond!';

  @override
  String get keepStatusWhenErr => 'Behoud de laatste serverstatus';

  @override
  String get keepStatusWhenErrTip =>
      'Alleen in geval van een fout tijdens de scriptuitvoering';

  @override
  String get keyAuth => 'Sleutelauthenticatie';

  @override
  String get lastFailure => 'Laatst gefaald';

  @override
  String get lastSuccess => 'Laatst succesvol';

  @override
  String get letterCache => 'Normale toetsenbordinvoer';

  @override
  String get letterCacheTip =>
      'Wanneer dit is ingeschakeld, gaat invoer via de normale IME, wat op sommige systemen beveiligde toetsenbordmeldingen in de terminal kan vermijden.';

  @override
  String get linuxShellTip =>
      'Met welke shell een terminal start. Leeg herstelt /bin/sh.';

  @override
  String get linuxDnsTip =>
      'DNS-server. Laat leeg om de standaardinstelling te gebruiken.';

  @override
  String get linuxMirrorTip =>
      'Pakketmirror voor de geselecteerde distributie. Laat leeg om de standaardmirror te gebruiken.';

  @override
  String linuxMirrorOf(String distro) {
    return '$distro-mirror';
  }

  @override
  String madeWithLove(String myGithub) {
    return 'Gemaakt door $myGithub met ❤️';
  }

  @override
  String get maxRetryCount =>
      'Maximum aantal pogingen om opnieuw met de server te verbinden';

  @override
  String get mirror => 'Spiegelen';

  @override
  String get needRestart => 'App moet opnieuw worden gestart';

  @override
  String get newContainer => 'Nieuwe container';

  @override
  String get noConnectionStatsData => 'Geen verbindingsstatistiekgegevens';

  @override
  String get noPrivateKeyTip =>
      'De privésleutel bestaat niet, deze is mogelijk verwijderd of er is een configuratiefout.';

  @override
  String get noPromptAgain => 'Niet meer vragen';

  @override
  String get openLastPath => 'Open het laatste pad';

  @override
  String get openLastPathTip =>
      'Verschillende servers hebben verschillende logs, en de log is het pad naar de uitgang';

  @override
  String get parseContainerStatsTip =>
      'Het parsen van de bezettingsstatus van Docker is relatief langzaam.';

  @override
  String get privateKey => 'Privésleutel';

  @override
  String privateKeyNotFoundFmt(String keyId) {
    return 'Privésleutel [$keyId] niet gevonden.';
  }

  @override
  String get bmcPowerOnAction => 'Inschakelen';

  @override
  String get bmcShutdown => 'Afsluiten';

  @override
  String get bmcForceOff => 'Geforceerd uitschakelen';

  @override
  String get restart => 'Opnieuw starten';

  @override
  String get bmcPowerCycle => 'Stroom uit en aan';

  @override
  String bmcPowerConfirm(String server, String resetType) {
    return 'Naar $server sturen? De service krijgt \"$resetType\"';
  }

  @override
  String get bmcPowerDone => 'De voedingsstatus is gewijzigd';

  @override
  String get bmcPowerAccepted =>
      'Geaccepteerd, maar de energiestatus is niet gewijzigd. Een nette operatie hangt van het besturingssysteem af';

  @override
  String get bmcPowerUnsupported =>
      'Deze service ondersteunt dit type bewerking niet.';

  @override
  String get bmcUnauthorized => 'De BMC heeft het account geweigerd';

  @override
  String get bmcAccountMissing => 'Er is geen account ingesteld voor deze BMC';

  @override
  String get bmcPowerOn => 'Ingeschakeld';

  @override
  String get bmcPowerOff => 'Uitgeschakeld';

  @override
  String get bmcCertRejected =>
      'Certificaat geweigerd — controleer het in de serverinstellingen';

  @override
  String get bmcNotAService => 'Geen Redfish-service op dit adres';

  @override
  String get bmcNoSystem =>
      'De service heeft geen systeeminformatie gerapporteerd.';

  @override
  String get bmcSensorsTruncated => 'Alleen de eerste sensoren worden getoond';

  @override
  String get bmcMultipleSystems => 'Alleen het eerste systeem wordt getoond';

  @override
  String get bmcTip =>
      'De BMC is een aparte computer op het moederbord, bereikbaar wanneer het besturingssysteem van de host dat niet is. Hier ingesteld meldt hij de voedingsstatus en hardwaresensoren terwijl de server uit staat of vastloopt. Vereist Redfish, aanwezig op de meeste zakelijke hardware vanaf ongeveer 2016.';

  @override
  String get bmcCert => 'Certificaat';

  @override
  String get bmcCertPinned => 'Gecontroleerd en vastgezet';

  @override
  String get bmcCertUnreviewed =>
      'Nog niet beoordeeld — tik om het certificaat te zien';

  @override
  String get bmcCertExpired => 'Verlopen.';

  @override
  String get bmcAddrInvalid =>
      'Het BMC-adres moet een URL zijn, bijv. https://10.0.0.9';

  @override
  String privateKeyFileUnreadable(String path, String reason) {
    return 'Privésleutelbestand $path kan niet worden gelezen: $reason';
  }

  @override
  String get pushToken => 'Push-token';

  @override
  String get liveActivity => 'Live activiteit';

  @override
  String get liveActivityTip =>
      'Toon terminalsessies op het toegangsscherm en in Dynamic Island. De servernaam en verbindingsstatus zijn daar zichtbaar zonder het apparaat te ontgrendelen.';

  @override
  String get liveActivitySystemDisabled =>
      'iOS staat dit niet toe. De schakelaars staan in Instellingen › ServerBox › Live-activiteiten en Instellingen › Face ID en toegangscode › Live-activiteiten.';

  @override
  String get proxyCommandNeedsLinux =>
      'ProxyCommand draait in de Linux-omgeving van dit apparaat. Installeer eerst een Linux-systeem.';

  @override
  String get pvePasswordRequired =>
      'Het PVE-wachtwoord is vereist. Stel het in bij de serverinstellingen.';

  @override
  String get pveOtpRequired =>
      'Op deze PVE-server staat tweestapsverificatie aan. Voer de OTP-code in.';

  @override
  String get pveOtpCodeRequired => 'OTP-code is vereist.';

  @override
  String get pveOtpVerificationFailed =>
      'OTP-verificatie mislukt. Probeer het opnieuw met een nieuwe code.';

  @override
  String get pveOtpTitle => 'OTP-verificatie';

  @override
  String get pveOtpLabel => 'OTP-code';

  @override
  String get pveInvalidResponseBody =>
      'De PVE-aanmelding gaf een ongeldige antwoordinhoud terug.';

  @override
  String get pveInvalidResponseData =>
      'Het PVE-aanmeldantwoord bevat geen geldig data-veld.';

  @override
  String get pveMissingAuthTicket =>
      'De PVE-aanmelding is gelukt, maar er is geen authenticatieticket teruggegeven.';

  @override
  String get pveLoadingConnect => 'Verbinden...';

  @override
  String get pvePassword => 'PVE-wachtwoord';

  @override
  String get pvePasswordHint =>
      'Ook vereist wanneer je SSH-sleutelauthenticatie gebruikt.';

  @override
  String get read => 'Lezen';

  @override
  String get recentConnections => 'Recente verbindingen';

  @override
  String get rememberPwdInMem => 'Wachtwoord onthouden in geheugen';

  @override
  String get rememberPwdInMemTip =>
      'Dit wachtwoord is nodig voor containerbeheer, hervatten en vergelijkbare bewerkingen.';

  @override
  String get remotePath => 'Extern pad';

  @override
  String rootfsUpdateTip(
    String distro,
    String installed,
    String latest,
    String pm,
  ) {
    return '$distro $installed is geïnstalleerd. Je kunt bijwerken naar $latest. Daarbij wordt de volledige container opnieuw gedownload en vervangen, waardoor gegevens in $pm verloren gaan.';
  }

  @override
  String linuxSystemInUse(String name) {
    return 'Sluit de terminals op $name voordat je het verwijdert';
  }

  @override
  String get rootfsSubtitle => 'Een Linux-userland op dit apparaat';

  @override
  String rootfsInstallTip(String distro, String version, int size) {
    return 'Downloadt $distro $version (ongeveer $size MB) en pakt het uit op dit apparaat.';
  }

  @override
  String get sameIdServerExist => 'Er bestaat al een server met dezelfde ID.';

  @override
  String get second => 's';

  @override
  String get serverFilesUnavailableTip =>
      'Maak verbinding met deze server via SSH, of installeer Monitor en schakel de File API in.';

  @override
  String get back => 'Terug';

  @override
  String get history => 'Geschiedenis';

  @override
  String get homeDir => 'Thuis';

  @override
  String selected(int count) {
    return '$count geselecteerd';
  }

  @override
  String get sendTo => 'Verzenden naar…';

  @override
  String get serverFuncBtns => 'Server functieknoppen';

  @override
  String get serverOrder => 'Servervolgorde';

  @override
  String get serverOverview => 'Serveroverzicht';

  @override
  String get serverOverviewTip =>
      'Toont het overzicht bovenaan de serverlijst en de serverbalk boven een geopende server';

  @override
  String get serverTabEmpty => 'Nog geen servers';

  @override
  String get serverTabConnBadge => 'Aantal verbindingen op het servertabblad';

  @override
  String get serverTabConnBadgeTip =>
      'Aantal verbonden servers, bijvoorbeeld 2/4.';

  @override
  String get serverTabRequired => 'Servertabblad kan niet worden verwijderd';

  @override
  String get shareCodeHint =>
      'Geef deze cijfers afzonderlijk door aan de ontvanger. Ze staan niet in de QR-code.';

  @override
  String get shareCodePrompt => '6-cijferige code';

  @override
  String get shareCodeTitle => 'Eenmalige code';

  @override
  String get shareExpired => 'Deze share is verlopen. Vraag om een nieuwe.';

  @override
  String get shareImportFile => 'Uit een gedeeld bestand';

  @override
  String get shareImportTitle => 'Gedeelde server importeren';

  @override
  String get shareIncludesKey => 'De share bevat de privésleutel.';

  @override
  String get shareOmittedBmc =>
      'De BMC-inloggegevens. Het adres is inbegrepen, maar de inloggegevens niet.';

  @override
  String get shareOmittedJump =>
      'De jumpserver, omdat deze op dit apparaat als afzonderlijke server is opgeslagen.';

  @override
  String get shareOmittedKeyPath =>
      'Het sleutelbestand, omdat het pad alleen geldig is op dit apparaat.';

  @override
  String get shareOmittedMissingKey =>
      'De privésleutel, omdat deze niet in de sleutelopslag van dit apparaat staat.';

  @override
  String get shareOmittedTip =>
      'Niet inbegrepen; de ontvanger moet het volgende instellen:';

  @override
  String get sharePassphraseTip =>
      'Deze wachtwoordzin versleutelt het bestand. De ontvanger heeft deze nodig om de server te importeren; herstellen is niet mogelijk.';

  @override
  String shareQrTip(int minutes) {
    return 'De verbindingsgegevens in deze QR-code zijn versleuteld. De share verloopt over $minutes minuten.';
  }

  @override
  String get shareScanQr => 'QR-code scannen';

  @override
  String shareServerExists(String name) {
    return '‘$name’ op dit apparaat gebruikt dit adres al. Toch importeren?';
  }

  @override
  String get shareTooBigForQr =>
      'Te groot voor een QR-code. Deel het in plaats daarvan als bestand.';

  @override
  String get shareTooNew =>
      'Deze share is gemaakt met een nieuwere versie van ServerBox. Werk de app bij om deze te openen.';

  @override
  String get shareUnreadable => 'Dit zijn geen geldige ServerBox-deelgegevens.';

  @override
  String get shareVia => 'Delen via';

  @override
  String get sftpDlPrepare => 'Voorbereiden om verbinding te maken...';

  @override
  String get sftpEditorTip =>
      'Laat leeg om de ingebouwde editor van de app te gebruiken. Je kunt ook een editor opgeven, zoals `vim` (bij voorkeur ingesteld via de omgevingsvariabele `EDITOR`).';

  @override
  String get sftpRmrDirSummary =>
      'Gebruik `rm -r` om een map te verwijderen in SFTP.';

  @override
  String get sftpSSHConnected => 'SFTP Verbonden';

  @override
  String get sftpShowFoldersFirst => 'Mappen eerst weergeven';

  @override
  String get sftpUnavailableUseScp =>
      'Heeft deze host geen SFTP-subsysteem, zoals veel embedded apparaten, zet de bestandsoverdracht dan op SCP in de serverinstellingen.';

  @override
  String get sshFileTransportTip =>
      'SFTP past bij alles wat actueel is. Kies SCP voor een oude of embedded host waarvan de SSH-server geen SFTP-subsysteem heeft: die heeft het commando `scp` nodig en een shell met ook de gebruikelijke bestandstools (`find`, `stat`, `mv`, `chmod`).';

  @override
  String get specifyDev => 'Apparaat specificeren';

  @override
  String get specifyDevTip =>
      'Netwerkverkeer telt standaard alle apparaten; noem er hier één';

  @override
  String get tempIsCelsiusTip =>
      'Indien ingeschakeld worden temperaturen als graden Celsius gelezen in plaats van duizendsten van een graad. Schakel dit alleen in als de temperatuur verkeerd wordt weergegeven (bijvoorbeeld 0,1 °C in plaats van 58 °C).';

  @override
  String get diskCountsNetwork =>
      'Netwerkbestandssystemen meetellen in het totaal';

  @override
  String get diskCountsNetworkTip =>
      'Netwerkkoppelingen zoals NFS en SMB blijven altijd in de lijst staan. Hun opslagruimte hoort bij een andere computer en telt standaard niet mee in het schijftotaal. Dit geldt alleen wanneer status via SSH wordt opgehaald; via Monitor bepaalt de eigen instelling van Monitor dit.';

  @override
  String get diskCountsNetworkAgentTip =>
      'Netwerkkoppelingen zoals NFS en SMB blijven altijd in de lijst staan. Hun opslagruimte hoort bij een andere computer en telt standaard niet mee in het schijftotaal — het totaal dat Monitor in zijn historie opslaat en waartegen het schijfmeldingen controleert.';

  @override
  String spentTime(String time) {
    return 'Gebruikte tijd: $time';
  }

  @override
  String get sshConfigFound => 'SSH-configuratie gevonden op het systeem.';

  @override
  String get sshConfigImport => 'SSH Configuratie Importeren';

  @override
  String get sshConfigImportPermission =>
      'Mag de app ~/.ssh/config lezen en de serverinstellingen daaruit automatisch importeren?';

  @override
  String get sshConfigImportTip =>
      'Prompt om ~/.ssh/config te lezen bij het aanmaken van de eerste server';

  @override
  String sshHostKeyChangedDesc(String serverName) {
    return 'De SSH-hostsleutel van $serverName is gewijzigd. Ga alleen verder als je deze server vertrouwt.';
  }

  @override
  String get sshHostKeyType => 'Type SSH-hostsleutel';

  @override
  String get sshKnownHostKeys => 'Bekende hosts';

  @override
  String get sshKnownHostKeysTip =>
      'De hostsleutels die deze app heeft geaccepteerd';

  @override
  String sshHostKeyNewDesc(String serverName) {
    return 'Een nieuwe SSH-hostsleutel ontvangen van $serverName. Controleer de fingerprint voordat je deze vertrouwt.';
  }

  @override
  String sshHostKeyStoredFingerprint(String fingerprint) {
    return 'Opgeslagen vingerafdruk: $fingerprint';
  }

  @override
  String get sshVerificationCode => 'Verificatiecode';

  @override
  String get sshConfigManualSelect =>
      'Wilt u het SSH-configuratiebestand handmatig selecteren?';

  @override
  String get sshConfigPermissionDenied =>
      'Kan geen toegang krijgen tot SSH-configuratiebestand vanwege macOS-rechten.';

  @override
  String get sshTermHelp =>
      'Wanneer het terminal scrollbaar is, kan horizontaal slepen tekst selecteren. Klikken op de toetsenbordknop schakelt het toetsenbord aan/uit. Het bestandsicoon opent de huidige pad SFTP. De klembordknop kopieert de inhoud wanneer tekst is geselecteerd en plakt inhoud van het klembord in de terminal wanneer geen tekst is geselecteerd en er inhoud op het klembord staat. Het code-icoon plakt codefragmenten in de terminal en voert ze uit.';

  @override
  String get sshVirtualKeyAutoOff =>
      'Automatisch schakelen van virtuele toetsen';

  @override
  String get supportFmtArgs =>
      'De volgende opmaakparameters worden ondersteund:';

  @override
  String get suspendTip => 'Voor suspend zijn rootrechten en systemd vereist.';

  @override
  String switchTo(String val) {
    return 'Overschakelen naar $val';
  }

  @override
  String get syncedData => 'Gesynchroniseerde gegevens';

  @override
  String get syncSecrets => 'Sudo-wachtwoorden en API-sleutels';

  @override
  String get keyPassphrases => 'Wachtwoordzinnen van sleutels';

  @override
  String get syncFiles => 'Lettertypen, afbeeldingen en skills';

  @override
  String get syncRemoteTooNew =>
      'De gesynchroniseerde gegevens zijn afkomstig van een nieuwere versie van ServerBox. Werk de app bij om door te gaan met synchroniseren.';

  @override
  String get syncPasswordMismatch =>
      'De gesynchroniseerde gegevens zijn versleuteld met een ander back-upwachtwoord. Voer het back-upwachtwoord in dat je op je andere apparaten gebruikt.';

  @override
  String get syncUnreachable =>
      'Kan geen verbinding maken met de synchronisatiedienst. Controleer je netwerkverbinding en probeer het opnieuw.';

  @override
  String get termFontSizeTip =>
      'Deze instelling heeft invloed op de terminalgrootte (breedte en hoogte). U kunt inzoomen op de terminalpagina om de lettergrootte van de huidige sessie aan te passen.';

  @override
  String get textScalerTip =>
      '1.0 => 100% (oorspronkelijke grootte), werkt alleen op het gedeelte van de serverpagina van het lettertype, niet aanbevolen om te wijzigen.';

  @override
  String get times => 'Keer';

  @override
  String get trySudo => 'Probeer sudo te gebruiken';

  @override
  String get sudoPromptNotFound => 'Er is geen sudo-wachtwoordprompt actief.';

  @override
  String get updateServerStatusInterval =>
      'Interne server status bijwerking interval';

  @override
  String get useNoPwd => 'Geen wachtwoord gebruiken';

  @override
  String get usePodmanByDefault => 'Valt terug op Podman';

  @override
  String get priority => 'Prioriteit';

  @override
  String get used => 'Gebruikt';

  @override
  String get viewDetails => 'Details bekijken';

  @override
  String get virtKeyHelpIME => 'Toetsenbord aan/uit zetten';

  @override
  String get virtKeyHelpSFTP => 'Huidige map openen in SFTP.';

  @override
  String get virtKeyHelpSnippet =>
      'Kies een snippet en voer het uit in deze terminal.';

  @override
  String get virtKeyHelpTmux => 'Wissel tussen tmux-sessies en -vensters.';

  @override
  String get virtKeyIntroActions => 'Snelkoppelingen';

  @override
  String get virtKeyIntroActionsTip =>
      'Deze toetsen typen niets, ze openen iets. Houd er een ingedrukt om te lezen wat hij doet.';

  @override
  String get virtKeyIntroCustomizeTip =>
      'In de terminalinstellingen kun je ze herschikken, meer aanzetten (bestanden, sudo, F1–F12…) of verbergen wat je nooit gebruikt.';

  @override
  String get virtKeyIntroModifiers => 'Modificatietoetsen';

  @override
  String get virtKeyIntroModifiersTip =>
      'Tik er een aan om hem in te schakelen en tik daarna een letter op het toetsenbord. Hij geldt voor die ene toets.';

  @override
  String get virtKeyIntroNav => 'Navigatie';

  @override
  String get virtKeyIntroNavTip =>
      'Deze toetsen verplaatsen de cursor. Houd een pijltoets ingedrukt om hem te herhalen.';

  @override
  String get virtKeyIntroSelect =>
      'Zolang de terminal iets te scrollen heeft, selecteer je tekst door opzij te slepen.';

  @override
  String get virtKeyRows => 'Rijen tegelijk zichtbaar';

  @override
  String get virtKeyRowsTip =>
      'De rest staat op een eigen pagina, die je opzij veegt.';

  @override
  String get waitConnection =>
      'Wacht alstublieft tot de verbinding tot stand is gebracht.';

  @override
  String get wakeLock => 'Wakker houden';

  @override
  String get watchNotPaired => 'Geen gekoppelde Apple Watch';

  @override
  String get webdavSettingEmpty => 'Webdav-instelling is leeg';

  @override
  String get whenOpenApp => 'Bij het openen van de app';

  @override
  String get wolTip =>
      'Na het configureren van WOL (Wake-on-LAN), wordt elke keer dat de server wordt verbonden een WOL-verzoek verzonden.';

  @override
  String get write => 'Schrijven';

  @override
  String get writeScriptFailTip =>
      'Het schrijven naar het script is mislukt, mogelijk door gebrek aan rechten of omdat de map niet bestaat.';

  @override
  String get sshPasswordChangeRequiredTip =>
      'Het wachtwoord is verlopen. Open de terminal om het te wijzigen en werk daarna het opgeslagen wachtwoord bij.';

  @override
  String get writeScriptTip =>
      'Alleen voor servers die via SSH zijn verbonden: na het verbinden wordt een script geschreven naar `~/.config/server_box` \n | `/tmp/server_box` om de systeemstatus te monitoren. U kunt de inhoud van het script controleren.';

  @override
  String get menuGitHubRepository => 'GitHub-repository';

  @override
  String get podmanDockerEmulationDetected =>
      'Podman Docker-emulatie gedetecteerd. Schakel over naar Podman in de instellingen.';

  @override
  String get betaTip =>
      'Deze functie is nog in bèta. De werking wordt niet gegarandeerd.';

  @override
  String get portForward_startPrompt =>
      'Voeg een poortdoorstuurregel toe om te beginnen';

  @override
  String get portForward_localHost => 'Lokale host';

  @override
  String get portForward_localPort => 'Lokale poort';

  @override
  String get portForward_remoteHost => 'Externe host';

  @override
  String get portForward_remotePort => 'Externe poort';

  @override
  String portForward_deleteConfirmFmt(String name) {
    return '$name verwijderen?';
  }

  @override
  String get sponsor => 'Sponsor';

  @override
  String get sortByJoinTime => 'Op moment van toevoegen';

  @override
  String get tmuxAutoAttach => 'tmux automatisch koppelen';

  @override
  String get tmuxAuto => 'tmux automatisch';

  @override
  String get tmuxAutoTip =>
      'tmux automatisch starten of koppelen bij verbinden via SSH';

  @override
  String get tmuxSessionSelector => 'Sessiekiezer';

  @override
  String get tmuxSessionSelectorTip =>
      'De sessiekiezer tonen bij het verbinden';

  @override
  String get tmuxDefaultSessionName => 'Standaard sessienaam';

  @override
  String get tmuxSessionName => 'Sessienaam';

  @override
  String get tmuxNewSession => 'Nieuwe sessie';

  @override
  String get tmuxNewWindow => 'Nieuw venster';

  @override
  String get tmuxNoWindowsFound => 'Geen vensters gevonden';

  @override
  String tmuxWindowCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count vensters',
      one: '1 venster',
    );
    return '$_temp0';
  }

  @override
  String get tmuxAttached => 'Gekoppeld';

  @override
  String get tmuxSkip => 'Overslaan';

  @override
  String get tmuxNotAvailable => 'tmux is niet beschikbaar';

  @override
  String containerSegmentsMismatch(int count) {
    return 'Onverwacht aantal segmenten in containerrespons: $count';
  }

  @override
  String get containerOperationInProgress =>
      'Er wordt al een andere containerbewerking uitgevoerd';

  @override
  String processCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count processen',
      one: '1 proces',
    );
    return '$_temp0';
  }

  @override
  String get processParseUnsupportedOutput =>
      'De indeling van de proceslijst wordt niet ondersteund.';

  @override
  String get processParseInvalidRows =>
      'Sommige procesvermeldingen konden niet worden gelezen.';

  @override
  String get processParseInvalidWindowsJson =>
      'Het Windows-procesantwoord kon niet worden gelezen.';

  @override
  String get processParseInvalidWindowsRows =>
      'Sommige Windows-procesvermeldingen konden niet worden gelezen.';

  @override
  String get processKillTargetChanged =>
      'Het proces is gewijzigd of beëindigd. Vernieuw de lijst en probeer het opnieuw.';

  @override
  String get processSearchHint => 'Naam, gebruiker of PID';

  @override
  String processShowKernelThreads(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count kernelthreads tonen',
      one: '1 kernelthread tonen',
    );
    return '$_temp0';
  }

  @override
  String get processForceKill => 'Geforceerd stoppen';

  @override
  String get processStarted => 'Gestart';

  @override
  String get processThreads => 'Threads';

  @override
  String get watchServers => 'Servers op de watch';

  @override
  String get watchServersTip =>
      'Het horloge haalt de gegevens zelf bij de Monitor op, dus alleen servers met de Monitor zijn kiesbaar.';

  @override
  String get watchNoMonitorServer => 'Er is geen server ingesteld met Monitor.';

  @override
  String get legacyStatusGoneTitle => 'Status-URL\'s werken niet meer';

  @override
  String get legacyStatusGoneBody =>
      'De Watch-app en de widgets lazen een handmatig ingevoerd `/status`-adres. Dat eindpunt is verdwenen: het kon alleen actuele waarden als tekst teruggeven, en daarom was er nooit een grafiek mogelijk.\n\nZe lezen nu de geverifieerde API van Monitor, tekenen trendlijnen en blijven zelf gelijk met de app. Stel de server één keer in de app in, dan pikt elke watch en widget hem op.';

  @override
  String get services => 'Diensten';

  @override
  String get status => 'Status';

  @override
  String get enable => 'Inschakelen';

  @override
  String get disable => 'Uitschakelen';

  @override
  String get starting => 'Bezig met starten';

  @override
  String get stopping => 'Bezig met stoppen';

  @override
  String get serviceManagerUnsupported => 'Niet-ondersteunde servicebeheerder';

  @override
  String get serviceManagerUnsupportedTip =>
      'Deze server gebruikt een servicebeheerder die ServerBox nog niet ondersteunt. systemd, procd en OpenRC worden ondersteund.';

  @override
  String serviceManagerFmt(String manager) {
    return 'Beheerd door $manager';
  }

  @override
  String get serviceListFailed => 'Kon diensten niet tonen';

  @override
  String get serviceDetailsUnavailable =>
      'Sommige servicedetails zijn niet beschikbaar';

  @override
  String get serviceDetailsUnavailableTip =>
      'De lijst is bruikbaar, maar de beheerder gaf niet alle status- of opstartinformatie terug.';

  @override
  String get systemdUserScopeMissing => 'Gebruikers-units worden niet getoond';

  @override
  String get systemdUserScopeMissingTip =>
      'Dit account heeft geen gebruikerssessiebus op de server, dus alleen systeem-units worden getoond.';

  @override
  String get serviceSearchHint => 'Unitnaam';

  @override
  String get serviceNeedsAttention => 'Vereist aandacht';

  @override
  String serviceOtherUnits(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count andere units',
      one: '1 andere unit',
    );
    return '$_temp0';
  }

  @override
  String get serviceUnit => 'Unit';

  @override
  String get serviceUnitType => 'Type';

  @override
  String get serviceScope => 'Bereik';

  @override
  String get serviceStartup => 'Opstarten';

  @override
  String serviceUpFor(String duration) {
    return 'Actief gedurende $duration';
  }

  @override
  String serviceDownFor(String duration) {
    return 'Gestopt gedurende $duration';
  }

  @override
  String serviceNextIn(String duration) {
    return 'Volgende uitvoering over $duration';
  }

  @override
  String serviceStoppedAgo(String duration) {
    return '$duration geleden gestopt';
  }

  @override
  String serviceExitStatus(int code) {
    return 'afsluitstatus $code';
  }

  @override
  String get serviceFullJournal => 'Volledig journal';

  @override
  String get serviceUnitFile => 'Unitbestand';

  @override
  String serviceJournalRecent(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Laatste $count regels',
      one: 'Laatste regel',
    );
    return '$_temp0';
  }

  @override
  String get serviceJournalUnreadable =>
      'Dit account kan het journal niet lezen';

  @override
  String get serverUnreachable => 'Kon geen opdracht uitvoeren op deze server';

  @override
  String get containerNoRuntime => 'Geen container-runtime hier';

  @override
  String get containerNoRuntimeTip =>
      'Noch `docker` noch `podman` reageerde op deze machine. Als er één voor een ander account is geïnstalleerd, schakel dan \"Probeer sudo te gebruiken\" in bij Instellingen.';

  @override
  String get containerUnreadable =>
      'De container-runtime antwoordde in een onverwachte vorm';

  @override
  String get power => 'Energie';

  @override
  String get fan => 'Ventilator';

  @override
  String get clockSpeed => 'Klok';

  @override
  String get vendor => 'Fabrikant';

  @override
  String get continueInTerminal => 'Doorgaan in terminal';

  @override
  String get askAiRiskUnknown => 'Niet ingedeeld';

  @override
  String get agentLocalExec => 'Opdrachten op dit apparaat uitvoeren';

  @override
  String get agentLocalExecTip =>
      'Laat de Agent werken op de machine waarop ServerBox draait. Zijn commando\'s volgen de toestemmingsmodus';

  @override
  String get agentLocalExecRootfsTip =>
      'Laat de Agent lokaal werken, beperkt tot de Linux-container die ServerBox installeerde';

  @override
  String get agentRedact => 'Geheimen verbergen voor verzenden';

  @override
  String macDmgImportedPartly(String path) {
    return 'De gegevens van de eerder geïnstalleerde versie zijn geïmporteerd. Gedownloade bestanden zijn achtergebleven in $path.';
  }

  @override
  String get bmcAccount => 'Account';

  @override
  String get bmcAccountUnset =>
      'Geen gekozen — tik om er een te kiezen of aan te maken';

  @override
  String bmcAccountShared(int count) {
    return 'Gebruikt door $count servers';
  }

  @override
  String get bmcAccounts => 'BMC-accounts';

  @override
  String get bmcAccountSharedTip =>
      'Dit bewerken verandert wat ze allemaal gebruiken.';

  @override
  String bmcAccountInUse(int count) {
    return '$count servers gebruiken het. Ze houden hun adres en verliezen het account.';
  }

  @override
  String get bmcStaleWrite =>
      'De BMC is gewijzigd tijdens het schrijven. Probeer opnieuw.';

  @override
  String get bmcWriteInProgress =>
      'Er is al een andere BMC-schrijfbewerking bezig.';

  @override
  String get privacyBlur => 'Privacy op de achtergrond';

  @override
  String get privacyBlurTip => 'Verberg de app-inhoud in de app-switcher';

  @override
  String get floatReturnToTab => 'Terug naar tabblad';

  @override
  String get termInFloatWindow => 'Deze terminal staat in het zwevende venster';

  @override
  String get globeEnabledTip =>
      'Servers op een globe tekenen, waar hun adressen zijn. Uit verwijdert de knop en stopt elke opzoeking.';

  @override
  String get geoShardsConsentAttribution =>
      'IP-geolocatie door [DB-IP](https://db-ip.com), CC BY 4.0.';

  @override
  String get geoMissPrivate => 'Privéadres';

  @override
  String get geoMissNoData => 'Geen locatiegegevens';

  @override
  String get globeGuide =>
      'Tik hier om je servers op een globe te zien, waar hun adressen liggen.';

  @override
  String get publicIp => 'Openbaar IP';

  @override
  String get geoData => 'Gegevens op stadsniveau';

  @override
  String get geoDataTip =>
      'Na het downloaden gebruiken alle locatiebepalingen gegevens die op dit apparaat zijn opgeslagen. Er worden geen serveradressen of opzoekactiviteiten naar de downloadservice verzonden.';

  @override
  String get geoDataMissing => 'Niet gedownload';

  @override
  String get geoDataUnreachable => 'Kon de gegevens niet ophalen.';

  @override
  String get geoDataRemoveFailed => 'Kon de gegevens niet verwijderen.';

  @override
  String geoDataCurrent(String month) {
    return '$month is al geïnstalleerd.';
  }

  @override
  String geoDataConsent(String download, String disk) {
    return '**Download: $download · Opslag op het apparaat: $disk.** De volledige gegevensset wordt op dit apparaat opgeslagen en alle latere locatiebepalingen worden lokaal uitgevoerd. Er worden geen serveradressen of opzoekactiviteiten naar de downloadservice verzonden.\n\nMaandelijks bijgewerkt. Een nieuwere versie vervangt de geïnstalleerde gegevens zonder een extra kopie te bewaren. Je kunt de gegevens op elk moment verwijderen.';
  }

  @override
  String get benchmark => 'Benchmark';

  @override
  String get benchmarkNoRuns => 'Nog geen benchmarks.';

  @override
  String get benchmarkRunning => 'Benchmark wordt uitgevoerd';

  @override
  String get benchmarkStartFailed => 'Kon de benchmark niet starten';

  @override
  String get benchmarkCancelConfirm =>
      'Deze benchmark stoppen? Alle metingen tot nu toe gaan verloren.';

  @override
  String get benchmarkDeleteConfirm => 'Dit benchmarkresultaat verwijderen?';

  @override
  String get benchmarkNothingSelected =>
      'Alle testfasen zijn uitgeschakeld. Alleen systeeminformatie wordt verzameld; dit duurt enkele seconden.';

  @override
  String get benchmarkDiskTip =>
      'fio met vier blokgroottes; ongeveer 3 minuten. Schrijft een testbestand van 2 GB naar de werkmap en heeft evenveel vrije ruimte nodig.';

  @override
  String get benchmarkNetworkTip =>
      'iperf3 tegen openbare servers; ongeveer 4 minuten.';

  @override
  String get benchmarkReducedNetwork => 'Minder locaties';

  @override
  String benchmarkReducedNetworkTip(String full, String reduced) {
    return 'Drie locaties in plaats van zeven. Het geschatte dataverkeer daalt van $full naar $reduced.';
  }

  @override
  String get benchmarkCpuTip =>
      'Downloadt Geekbench, een propriëtair programma, en publiceert het resultaat op een openbare pagina op geekbench.com, inclusief CPU-model, aantal kernen en geheugen.';

  @override
  String get benchmarkIpInfoTip =>
      'Stuurt het openbare adres van deze server via onbeveiligde HTTP naar ip-api.com.';

  @override
  String get benchmarkIpInfo => 'Eigenaar van IP opzoeken';

  @override
  String get benchmarkPreferBin => 'fio en iperf3 downloaden';

  @override
  String get benchmarkPreferBinTip =>
      'Downloadt ze van GitHub in plaats van de pakketten van de host te gebruiken. Schakel dit alleen in als geen van beide op de host is geïnstalleerd.';

  @override
  String get benchmarkWorkDir => 'Werkmap';

  @override
  String get benchmarkWorkDirTip =>
      'Bepaalt welk bestandssysteem door de schijftest wordt gemeten. Leeg gebruikt de thuismap van het aanmeldaccount.';

  @override
  String get benchmarkAdvanced => 'Geavanceerd';

  @override
  String get benchmarkCompare => 'Vergelijken';

  @override
  String get benchmarkRerun => 'Opnieuw uitvoeren';

  @override
  String get benchmarkThroughput => 'Doorvoer';

  @override
  String get benchmarkBlockSize => 'Blok';

  @override
  String get benchmarkPeakDisk => 'Pieksnelheid schijf';

  @override
  String get benchmarkBestDown => 'Hoogste download';

  @override
  String get benchmarkPublicBadge => 'Openbaar op geekbench.com';

  @override
  String get benchmarkPlainHttpBadge => 'Onversleutelde HTTP';

  @override
  String get benchmarkPublic => 'Openbaar';

  @override
  String get benchmarkCopySummary => 'Markdown-samenvatting';

  @override
  String get benchmarkCopyJson => 'Ruwe JSON';

  @override
  String get benchmarkFilterIssues => 'Problemen';

  @override
  String get benchmarkPickCompare => 'Kies test om te vergelijken';

  @override
  String get benchmarkNoComparable =>
      'Er zijn minstens twee voltooide tests nodig om te vergelijken.';

  @override
  String benchmarkEstimatedTime(int minutes) {
    return 'Ongeveer $minutes min.';
  }

  @override
  String benchmarkEstimatedTraffic(String size) {
    return 'Ongeveer $size dataverkeer';
  }

  @override
  String get benchmarkPhaseSystem => 'Systeeminformatie lezen';

  @override
  String get benchmarkPhaseDisk => 'Schijf testen';

  @override
  String get benchmarkPhaseNetwork => 'Netwerk testen';

  @override
  String get benchmarkPhaseCpu => 'CPU testen';

  @override
  String get benchmarkPhaseDone => 'Afronden';

  @override
  String get benchmarkResultUnreadable =>
      'Dit resultaat kon niet als JSON worden gelezen. De onbewerkte tekst staat hieronder.';

  @override
  String get benchmarkViewOnGeekbench => 'Bekijken op Geekbench';

  @override
  String get benchmarkSingleCore => 'Eén kern';

  @override
  String get benchmarkMultiCore => 'Meerdere kernen';

  @override
  String get benchmarkIops => 'IOPS';

  @override
  String get benchmarkSend => 'Upload';

  @override
  String get benchmarkRecv => 'Download';

  @override
  String get benchmarkLatency => 'Latentie';

  @override
  String get benchmarkVirt => 'Virtualisatie';

  @override
  String get benchmarkRawLog => 'Uitvoeringslogboek';

  @override
  String benchmarkUpstream(String version) {
    return 'Mogelijk gemaakt door Yet Another Bench Script ($version)';
  }

  @override
  String get benchmarkPhaseStarting => 'Starten';

  @override
  String get benchmarkNoOutputYet =>
      'Nog geen uitvoer. Voordat de eerste regel verschijnt, controleert YABS of google.com en icanhazip.com bereikbaar zijn. Op netwerken die een van beide sites blokkeren, kan dit enkele minuten duren.';

  @override
  String get tagsEmptyTip =>
      'Nog geen tags. Voeg er een toe tijdens het bewerken van een server; deze verschijnt hier.';

  @override
  String get benchmarkNoServers =>
      'Voeg eerst een server toe en kom daarna terug om een benchmark uit te voeren.';

  @override
  String get schemaTooNewTitle => 'Deze gegevens zijn nieuwer dan de app';

  @override
  String schemaTooNewBody(int stored, int supported) {
    return 'Ze zijn geschreven door een nieuwere versie van ServerBox (opslag v$stored); deze versie kan tot en met v$supported lezen. Er is niets gewijzigd.';
  }

  @override
  String get schemaTooNewReinstall =>
      'Installeer die nieuwere versie opnieuw; alles wordt dan weer geopend zoals voorheen.';

  @override
  String get schemaTooNewPwdRepeat => 'Herhaal het wachtwoord';

  @override
  String get schemaTooNewPwdMismatch => 'De wachtwoorden komen niet overeen';

  @override
  String get schemaTooNewWipe => 'Alle gegevens verwijderen';

  @override
  String get schemaTooNewWipeConfirm =>
      'Alle servers, sleutels, snippets en instellingen op dit apparaat worden verwijderd. Dit kan niet ongedaan worden gemaakt. Een hier geëxporteerde back-up zou de enige overgebleven kopie zijn.';

  @override
  String get schemaTooNewWipeDone =>
      'Gegevens verwijderd. Open de app opnieuw om opnieuw te beginnen.';

  @override
  String get schemaTooNewWipeFailed =>
      'Sommige gegevens konden niet worden verwijderd en deze versie kan de resterende gegevens nog steeds niet openen. Installeer de nieuwere versie opnieuw om erbij te kunnen.';

  @override
  String get systemUsers => 'Gebruikers';

  @override
  String get userManagerLinuxOnly =>
      'Beheer van systeemgebruikers wordt momenteel alleen ondersteund op Linux-servers.';

  @override
  String get userRegularAccount => 'Regulier';

  @override
  String get userCurrentAccount => 'Huidig account';

  @override
  String get userSystemAccount => 'Systeemaccount';

  @override
  String get userUid => 'UID';

  @override
  String get userLoginStatus => 'Status';

  @override
  String get userLoginEnabled => 'Aanmelden ingeschakeld';

  @override
  String get userDetailAccount => 'Account';

  @override
  String get userDetailSecurity => 'Beveiliging';

  @override
  String get userSshKeys => 'SSH-sleutels';

  @override
  String get userExpires => 'Verloopt';

  @override
  String get userNever => 'Nooit';

  @override
  String get userPasswordSet => 'Ingesteld';

  @override
  String get userPasswordLocked => 'Vergrendeld';

  @override
  String get userPasswordNone => 'Geen';

  @override
  String get userSuperuser => 'Supergebruiker';

  @override
  String get userOpenShell => 'Shell openen';

  @override
  String get userRootChangesWarning =>
      'Wijzigingen aan root worden meteen in alle sessies van kracht.';

  @override
  String get userComment => 'Opmerking';

  @override
  String get userPrimaryGroup => 'Primaire groep';

  @override
  String get userSupplementaryGroups => 'Aanvullende groepen';

  @override
  String get userLoginShell => 'Aanmeldshell';

  @override
  String get userCreateHome => 'Persoonlijke map maken';

  @override
  String get userMoveHome =>
      'Bestaande persoonlijke map verplaatsen wanneer het pad verandert';

  @override
  String get userRemoveHome => 'Persoonlijke map verwijderen';

  @override
  String get userPasswordCreateTip =>
      'Laat het wachtwoord leeg om een account te maken waarop aanmelden met een wachtwoord is geblokkeerd.';

  @override
  String get userPasswordEditTip =>
      'Laat het wachtwoord leeg om het bestaande wachtwoord te behouden.';

  @override
  String funcUnavailableFmt(String func) {
    return '$func is niet beschikbaar via de verbinding van deze server.';
  }

  @override
  String get rangeLive => 'Direct actief';

  @override
  String get diskIo => 'Schijf-I/O';

  @override
  String get peak => 'piek';

  @override
  String get hardware => 'Hardware';

  @override
  String get cores => 'Kernen';

  @override
  String get historyNoStored =>
      'Alleen Monitor slaat historie op. Deze verbinding bewaart wat de app sinds het verbinden heeft gezien.';

  @override
  String get noHistoryYet => 'Nog niets gemeten';

  @override
  String get noData => 'geen gegevens';

  @override
  String get from => 'Van';

  @override
  String get to => 'Tot';

  @override
  String get beyondRetention => 'Buiten wat deze Monitor heeft bewaard';

  @override
  String agentRetentionFmt(String kept) {
    return 'Monitor bewaart $kept';
  }

  @override
  String get agentServerTools => 'Serverhulpmiddelen';

  @override
  String get agentServerToolsTip =>
      'Voer opdrachten uit op de server, lees en schrijf bestanden, maak via SSH verbinding met andere hosts en gebruik ServerBox-functies.';

  @override
  String get agentTerminalTools => 'Terminal';

  @override
  String get agentTerminalToolsTip =>
      'Lees de terminalweergave en voer opdrachten uit op de bijbehorende server.';

  @override
  String get agentToolTerminalScreen => 'Scherm lezen';

  @override
  String get agentProviders => 'Aanbieders';

  @override
  String get agentProvidersTip =>
      'API-sleutels, modellen en het model van een nieuwe chat';

  @override
  String get agentToolsTip => 'Wat de Agent mag gebruiken, en zijn MCP-servers';

  @override
  String get agentSnippetToolsTip =>
      'Snippets weergeven, toevoegen, bewerken en verwijderen.';

  @override
  String get agentVirtToolsTip =>
      'De VM’s en containers lezen die het tabblad Virtualisatie heeft geladen.';

  @override
  String get agentBenchmarkToolsTip =>
      'Benchmarkresultaten lezen; met je goedkeuring een benchmark starten of stoppen.';

  @override
  String get agentRemoteDesktopToolsTip =>
      'Profielen voor extern bureaublad weergeven; met je goedkeuring verbinden of verbreken.';

  @override
  String get agentSkills => 'Skills';

  @override
  String get agentSkillsTip =>
      'Instructies voor bepaalde taken, geïnstalleerd vanaf GitHub of een link';

  @override
  String get agentPermissions => 'Machtigingen';

  @override
  String get agentEmptyHint => 'Voer bewerkingen uit op de server.';

  @override
  String get agentTerminalEmptyHint =>
      'Lees de huidige terminal en voer hier opdrachten uit.';

  @override
  String oldestSampleFmt(String time) {
    return 'oudste meting $time';
  }

  @override
  String get rangeEndsBeforeItStarts =>
      'Het einde van het bereik moet na het begin liggen.';

  @override
  String get samples => 'metingen';

  @override
  String get unavailable => 'niet beschikbaar';

  @override
  String get metricUnavailableTip =>
      'De rest van deze pagina is niet beïnvloed. Controleer op de host het commando waar deze meting vandaan komt.';

  @override
  String get waitingFirstSample => 'Wachten op de eerste meting';

  @override
  String atTimeFmt(String time) {
    return 'om $time';
  }

  @override
  String get stored => 'opgeslagen';

  @override
  String lastSampleFmt(String ago) {
    return 'Laatste meting: $ago';
  }

  @override
  String staleSinceFmt(String ago, String time) {
    return 'Alles hieronder komt van $time, $ago.';
  }

  @override
  String noDataBeforeFmt(String time) {
    return 'geen gegevens van vóór $time';
  }

  @override
  String loadingRangeFmt(String range) {
    return '$range laden…';
  }

  @override
  String noStoredHistoryFor(String metric) {
    return 'Geen opgeslagen geschiedenis voor $metric';
  }

  @override
  String devicesFmt(int count) {
    return '$count apparaten';
  }

  @override
  String devicesBusiestFmt(int count, String name) {
    return '$count apparaten · $name is het drukst';
  }

  @override
  String devicesPlottedFmt(int plotted, int total) {
    return '$plotted van $total apparaten';
  }

  @override
  String sensorsHottestFmt(int count, String name) {
    return '$count sensoren · $name het heetst';
  }

  @override
  String get oneDeviceAtLeast =>
      'Ten minste één apparaat blijft in de grafiek.';

  @override
  String showAllFmt(int count) {
    return 'Alle $count tonen';
  }

  @override
  String shownOfFmt(int shown, int total, String what) {
    return '$shown van $total $what';
  }

  @override
  String countOfFmt(int count, String what) {
    return '$count $what';
  }

  @override
  String get filesystems => 'Bestandssystemen';

  @override
  String get blockDevices => 'Blokapparaten';

  @override
  String get notMounted => 'Niet aangekoppeld';

  @override
  String get unitDevices => 'apparaten';

  @override
  String get unitBatteries => 'accu\'s';

  @override
  String get unitCommands => 'opdrachten';

  @override
  String get hottest => 'het heetst';

  @override
  String get oldest => 'het oudst';

  @override
  String get notApplicable => 'niet van toepassing';

  @override
  String get attributes => 'attributen';

  @override
  String get powerOnHours => 'Bedrijfsuren';

  @override
  String get powerCycles => 'Inschakelingen';

  @override
  String get lifeLeft => 'Resterende levensduur';

  @override
  String get lifetimeWrite => 'Totaal geschreven';

  @override
  String get lifetimeRead => 'Totaal gelezen';

  @override
  String get averageErase => 'Gemiddeld gewist';

  @override
  String get unsafeShutdowns => 'Onveilige afsluitingen';

  @override
  String get diskAllPassed => 'alle PASSED';

  @override
  String diskWarningFmt(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count waarschuwingen',
      one: '1 waarschuwing',
    );
    return '$_temp0';
  }

  @override
  String diskWrongOfFmt(int total, int wrong) {
    return '$wrong van $total apparaten';
  }

  @override
  String get diskSmartSortedTip => 'Slechtste eerst';

  @override
  String readAgoFmt(String ago) {
    return 'gelezen $ago';
  }

  @override
  String processesFmt(int count) {
    return '$count processen';
  }

  @override
  String diskFailingFmt(int count) {
    return '$count defect';
  }

  @override
  String get diskSmartOpenTip => 'Tik voor de attributen';

  @override
  String get cycle => 'Cycli';

  @override
  String get window => 'venster';

  @override
  String ofFmt(String total) {
    return 'van $total';
  }

  @override
  String get serverDetailCards => 'Kaarten op de detailpagina';

  @override
  String get connection => 'Verbinding';

  @override
  String get transportNoneOn =>
      'Beide staan uit — deze server kan niet worden verbonden.';

  @override
  String get thisDevice => 'Dit apparaat';

  @override
  String get localServerTip =>
      'Leest dit apparaat rechtstreeks uit door het statusscript hier uit te voeren. SSH en Monitor worden niet gebruikt; hun instellingen blijven bewaard.';

  @override
  String get localServerUnsupported =>
      'Dit platform kan dit apparaat niet als server uitlezen. Linux, Windows en de macOS-DMG-versie kunnen dat wel.';

  @override
  String get transportSectionOff =>
      'Uit. De velden hieronder blijven bewaard voor wanneer u het weer aanzet.';

  @override
  String get monitorAgent => 'Monitor';

  @override
  String get plainHttpEditTip =>
      'Inloggegevens en metingen gaan onversleuteld over het netwerk. Houd het bij een LAN of een Tailscale-adres, of zet Monitor achter TLS.';

  @override
  String get behaviour => 'Gedrag';

  @override
  String get optional => 'Optioneel';

  @override
  String get sshAdvanced => 'SSH geavanceerd';

  @override
  String get sshAdvancedTip =>
      'Bestandstransport, Mosh, extern pad, systeemtype';

  @override
  String get sshLegacyAlgorithms => 'Verouderde algoritmen';

  @override
  String get appearanceAndPlace => 'Weergave en locatie';

  @override
  String get appearanceAndPlaceTip => 'Logo, coördinaten';

  @override
  String get statusCollection => 'Statusverzameling';

  @override
  String get statusCollectionTip =>
      'Welke opdrachten draaien, eigen opdrachten, welk apparaat wordt gelezen';

  @override
  String get tagNewHint => 'Nieuwe tag';

  @override
  String tagCreateFmt(String tag) {
    return '#$tag maken';
  }

  @override
  String get scheduledTasks => 'Geplande taken';

  @override
  String get scheduledTaskLinuxOnly =>
      'Beheer van geplande taken wordt momenteel alleen ondersteund op Linux-servers.';

  @override
  String get scheduledTaskUnavailable =>
      'crontab is niet beschikbaar op deze server.';

  @override
  String get scheduledTaskPreserveTip =>
      'Opmerkingen, omgevingsvariabelen en niet-herkende regels in deze crontab blijven behouden.';

  @override
  String get scheduledTaskSchedule => 'Planning';

  @override
  String get scheduledTaskAdd => 'Taak toevoegen';

  @override
  String get scheduledTaskNextRun => 'Volgende keer';

  @override
  String scheduledTaskNextInFmt(String time) {
    return 'over $time';
  }

  @override
  String get scheduledTaskEnabled => 'Ingeschakeld';

  @override
  String get scheduledTaskCommentedOut => 'Uitgecommentarieerd';

  @override
  String scheduledTaskSummaryFmt(int enabled, int total) {
    String _temp0 = intl.Intl.pluralLogic(
      total,
      locale: localeName,
      other: '$total taken',
      one: '1 taak',
    );
    return '$_temp0 · $enabled ingeschakeld';
  }

  @override
  String get scheduledTaskFilterHint => 'Taken filteren';

  @override
  String get scheduledTaskPreserved => 'Behouden regels';

  @override
  String get scheduledTaskRaw => 'Ruwe crontab';

  @override
  String get scheduledTaskEnableNow => 'Nu inschakelen';

  @override
  String get scheduledTaskEnableNowTip =>
      'Als dit uitstaat, wordt de regel als commentaar opgeslagen.';

  @override
  String scheduledTaskEmptyFmt(String user) {
    return 'Geen geplande taken voor $user. Wat je hier toevoegt, wordt in de crontab van dit account geschreven.';
  }

  @override
  String get scheduledTaskFieldMinute => 'Minuut';

  @override
  String get scheduledTaskFieldHour => 'Uur';

  @override
  String get scheduledTaskFieldDayOfMonth => 'Dag van de maand';

  @override
  String get scheduledTaskFieldMonth => 'Maand';

  @override
  String get scheduledTaskFieldDayOfWeek => 'Dag van de week';

  @override
  String get cronErrScheduleEmpty => 'Een planning is vereist.';

  @override
  String get cronErrCommandEmpty => 'Een opdracht is vereist.';

  @override
  String get cronErrLineBreak =>
      'Een crontab-regel mag geen regeleinden bevatten.';

  @override
  String get cronErrMacro => 'Een macro bestaat uit één woord, zoals @reboot.';

  @override
  String get cronErrFieldCount =>
      'Een cron-planning heeft vijf velden, of een macro zoals @reboot.';

  @override
  String get cronAtBoot => 'Bij opstarten';

  @override
  String get cronEveryMin => 'Elke minuut';

  @override
  String cronEveryMinsFmt(int minutes) {
    return 'Elke $minutes minuten';
  }

  @override
  String cronHourlyAtFmt(String minute) {
    return 'Elk uur op minuut $minute';
  }

  @override
  String cronEveryHoursFmt(int hours) {
    return 'Elke $hours uur';
  }

  @override
  String cronEveryHoursAtFmt(int hours, String minute) {
    return 'Elke $hours uur op minuut $minute';
  }

  @override
  String cronDailyAtFmt(String time) {
    return 'Elke dag om $time';
  }

  @override
  String cronWeekdaysAtFmt(String time) {
    return 'Op werkdagen om $time';
  }

  @override
  String cronWeekdayAtFmt(String day, String time) {
    return 'Elke $day om $time';
  }

  @override
  String cronMonthlyAtFmt(int day, String time) {
    return 'Elke maand op dag $day om $time';
  }

  @override
  String get monitorSettings => 'Monitor-instellingen';

  @override
  String get monitorAgentDefault => 'Standaard van Monitor';

  @override
  String get monitorNeedsRestart =>
      'Wordt van kracht nadat Monitor opnieuw is gestart';

  @override
  String get monitorCollection => 'Verzameling';

  @override
  String get extendedInterval => 'Interval van uitgebreide cyclus';

  @override
  String get idlePause => 'Pauzeren wanneer niemand meekijkt';

  @override
  String get idlePauseTip =>
      'De uitgebreide cyclus voert smartctl, sensors en amd-smi uit. Door deze te pauzeren wanneer geen client gegevens opvraagt, wordt een schijf niet gewekt voor gegevens die niemand leest.';

  @override
  String get idlePauseThreshold => 'Inactief na';

  @override
  String get monitorAlerts => 'Waarschuwingen';

  @override
  String get monitoringRules => 'Waarschuwingsregels';

  @override
  String get ruleMonitorType => 'Metriek';

  @override
  String get ruleThreshold => 'Drempel';

  @override
  String get ruleMatcher => 'Matcher';

  @override
  String get ruleTip =>
      'Metriek: cpu / memory / swap / disk / network / temperature. Matcher: cpu0 voor één kern, used / free / avail voor geheugen en rx / tx voor netwerk; bij schijf en temperatuur wordt deze genegeerd. Drempel: een vergelijkingsoperator en een waarde, zoals >=80%, >=70c of >10m/s.';

  @override
  String get pushChannels => 'Meldingskanalen';

  @override
  String get pushType => 'Type';

  @override
  String get pushRate => 'Frequentielimiet';

  @override
  String get pushHeaders => 'Kopteksten';

  @override
  String get pushSecretSet => 'Ingesteld in Monitor; niet weergegeven.';

  @override
  String get pushSecretKeep => 'Leeg laten om te behouden';

  @override
  String get pushTestTip =>
      'Stuurt één melding via dit kanaal met de huidige instellingen, ongeacht of ze zijn opgeslagen.';

  @override
  String get pushTestSent => 'Het kanaal heeft de melding geaccepteerd';

  @override
  String get pushTestFailed => 'Het kanaal heeft de melding geweigerd';

  @override
  String get pushTestMessage => 'Testmelding van ServerBox Monitor';

  @override
  String get pushUnknownType =>
      'Deze Monitor heeft geen verzender voor dit kanaaltype, dus de instellingen worden niet getoond. Verwijder het hier of bewerk het in de config.toml van Monitor.';

  @override
  String get pushJsonInvalid => 'is geen geldige JSON';

  @override
  String get dataRetention => 'Gegevensbewaring';

  @override
  String get dataRetentionTip =>
      'Uit betekent dat Monitor nooit iets verwijdert en de database onbeperkt groeit.';

  @override
  String get retentionMetrics => 'Metrieken bewaren';

  @override
  String get retentionAlerts => 'Waarschuwingen bewaren';

  @override
  String get retentionCleanup => 'Opschoning uitvoeren om de';

  @override
  String get retentionMaxDbSize => 'Limiet voor databasegrootte';

  @override
  String get corsOrigins => 'Toegestane CORS-origins';

  @override
  String get corsOriginsTip =>
      'Origins van waaruit een browserpaneel deze Monitor mag aanroepen. Leeg betekent alleen dezelfde origin.';

  @override
  String get monitorNoRemoteAccess =>
      'Deze Monitor weigert via onversleutelde HTTP alles behalve monitoring. Maak verbinding via HTTPS of sta HTTP toe op zowel de Monitor als deze app.';

  @override
  String get monitorAgentTooOld =>
      'Deze Monitor is ouder dan deze versie van ServerBox ondersteunt. Werk Monitor op de server bij.';

  @override
  String get monitorClientTooOld =>
      'Deze Monitor ondersteunt deze versie van ServerBox niet meer. Werk de app bij.';

  @override
  String get alerts => 'Waarschuwingen';

  @override
  String get online => 'online';

  @override
  String get densityCards => 'Kaarten';

  @override
  String get densityRows => 'Rijen';

  @override
  String get densityGrid => 'Raster';

  @override
  String get statusLayoutStyle => 'Lay-outstijl';

  @override
  String get layoutStyleBento => 'Bento';

  @override
  String get layoutStyleCrisp => 'Crisp';

  @override
  String get connect => 'Verbinden';

  @override
  String get disconnect => 'Verbinding verbreken';

  @override
  String get searchServerTip =>
      'Zoekt in namen en adressen — de twee dingen waar de editor eerst om vraagt.';

  @override
  String get addServerTip =>
      'Vul er een in, scan een QR-code of importeer een bestand dat iemand heeft gedeeld.';

  @override
  String get move => 'Verplaatsen';

  @override
  String get moveToTop => 'Naar boven verplaatsen';

  @override
  String get moveToBottom => 'Naar onderen verplaatsen';

  @override
  String get groupByTag => 'Groeperen op tag';

  @override
  String get connecting => 'Verbinden…';

  @override
  String get authShort => 'Auth.';

  @override
  String get remoteDesktopFitToWindow => 'Aan venster aanpassen';

  @override
  String get remoteDesktopActualSize => 'Ware grootte';

  @override
  String get remoteDesktopZoom => 'Inzoomen';

  @override
  String get remoteDesktopViewOnly => 'Alleen bekijken';

  @override
  String get remoteDesktopDisableViewOnly => 'Alleen bekijken uitschakelen';

  @override
  String get remoteDesktopSendClipboardText => 'Klembordtekst verzenden';

  @override
  String get remoteDesktopShowKeyboard => 'Toetsenbord tonen';

  @override
  String get remoteDesktopMoreControls => 'Meer bedieningselementen';

  @override
  String get remoteDesktopUseDirectPointer => 'Directe aanwijzer gebruiken';

  @override
  String get remoteDesktopUseTouchpadPointer => 'Touchpad-aanwijzer gebruiken';

  @override
  String get remoteDesktopSendCtrlAltDelete => 'Ctrl+Alt+Delete verzenden';

  @override
  String get remoteDesktopReconnect => 'Opnieuw verbinden';

  @override
  String get remoteDesktopFullScreen => 'Volledig scherm';

  @override
  String get remoteDesktopExitFullScreen => 'Volledig scherm afsluiten';

  @override
  String get remoteDesktopCloseSession => 'Sessie sluiten';

  @override
  String get remoteDesktopConnected => 'Verbonden';

  @override
  String get remoteDesktopConnecting => 'Verbinden';

  @override
  String get remoteDesktopReconnecting => 'Opnieuw verbinden';

  @override
  String get remoteDesktopDisconnected => 'Verbinding verbroken';

  @override
  String get remoteDesktopGuideTouch => 'Touchpad';

  @override
  String get remoteDesktopGuideTouchTip =>
      'Eén vinger beweegt de aanwijzer als een touchpad en tikken klikt. Tik met twee vingers voor rechtsklikken, sleep met twee om te scrollen en knijp om te zoomen. Tik twee keer en houd je vinger neer om te slepen.';

  @override
  String get remoteDesktopGuideKeyboardTip =>
      'Opent het schermtoetsenbord. Wat je typt, wordt naar het externe bureaublad gestuurd.';

  @override
  String get remoteDesktopGuideViewOnlyTip =>
      'Stopt met het verzenden van aanwijzer en toetsen, zodat je kunt kijken zonder per ongeluk te klikken.';

  @override
  String get remoteDesktopGuideMoreTip =>
      'Ctrl+Alt+Del, opnieuw verbinden en bedieningselementen die niet op de werkbalk passen staan hier. Bij voldoende ruimte staat volledig scherm als eigen knop op de werkbalk.';

  @override
  String get remoteDesktopVncClipboardLatin1Only =>
      'Het VNC-klembord ondersteunt alleen Latin-1-tekst.';

  @override
  String get remoteDesktopAddProfile => 'Profiel toevoegen';

  @override
  String get remoteDesktopNoProfiles => 'Geen profielen voor extern bureaublad';

  @override
  String get remoteDesktopAdd => 'Extern bureaublad toevoegen';

  @override
  String get remoteDesktopEdit => 'Extern bureaublad bewerken';

  @override
  String get remoteDesktopDomain => 'Domein (optioneel)';

  @override
  String get remoteDesktopPassword => 'Wachtwoord (optioneel)';

  @override
  String get remoteDesktopSavePassword => 'Wachtwoord opslaan';

  @override
  String get remoteDesktopSavePasswordTip =>
      'Opgeslagen in de versleutelde database. Back-ups bevatten opgeslagen wachtwoorden en zijn altijd versleuteld.';

  @override
  String get remoteDesktopShareSession => 'Sessie delen';

  @override
  String get remoteDesktopProtocol => 'Protocol';

  @override
  String get remoteDesktopUniqueName =>
      'Profielnamen moeten uniek zijn voor deze server.';

  @override
  String get remoteDesktopNameRequired => 'Voer een profielnaam in.';

  @override
  String get remoteDesktopHostRequired => 'Voer een doelhost in.';

  @override
  String get remoteDesktopPortRequired => 'Voer een geldige poort in.';

  @override
  String get remoteDesktopUsernameRequired => 'Voer de RDP-gebruikersnaam in.';

  @override
  String get remoteDesktopNameInvalid =>
      'De profielnaam mag maximaal 64 tekens bevatten en geen regeleinden.';

  @override
  String get remoteDesktopHostInvalid =>
      'De doelhost mag geen spaties of regeleinden bevatten.';

  @override
  String get remoteDesktopProtocolInvalid => 'Niet-ondersteund protocol.';

  @override
  String get remoteDesktopCredentialInvalid =>
      'Gebruikersnaam en domein mogen maximaal 256 tekens bevatten en geen regeleinden.';

  @override
  String get remoteDesktopVncPasswordHint =>
      'Klassieke VNC gebruikt alleen de eerste 8 tekens';

  @override
  String get remoteDesktopVncPasswordAscii =>
      'Klassieke VNC-wachtwoorden mogen alleen ASCII-tekens bevatten.';

  @override
  String get remoteDesktopCertificateRequired =>
      'Bevestiging van certificaat vereist';

  @override
  String get remoteDesktopWaiting => 'Wachten op bureaublad…';

  @override
  String get remoteDesktopFailStandardRdpSecurityOnly =>
      'De server biedt alleen Standard RDP Security (RC4) aan, wat niet wordt ondersteund. Stel in xrdp.ini security_layer=tls (of negotiate) in en zorg dat xrdp zijn TLS-certificaat kan lezen.';

  @override
  String get remoteDesktopFailServerCertificateMissing =>
      'De server heeft geen TLS-certificaat. Installeer er een op de server; stel voor xrdp certificate en key_file in xrdp.ini in.';

  @override
  String get remoteDesktopFailClientCertificateRequired =>
      'De server vereist een clientcertificaat (aanmelden met smartcard), wat niet wordt ondersteund.';

  @override
  String get remoteDesktopFailWrongCredentials =>
      'Onjuiste gebruikersnaam of onjuist wachtwoord.';

  @override
  String get remoteDesktopFailAccountLockedOut =>
      'Het account is vergrendeld. Probeer het later opnieuw of vraag een beheerder het te ontgrendelen.';

  @override
  String get remoteDesktopFailAccountDisabled =>
      'Het account is uitgeschakeld.';

  @override
  String get remoteDesktopFailAccountExpired => 'Het account is verlopen.';

  @override
  String get remoteDesktopFailPasswordExpired =>
      'Het wachtwoord is verlopen of moet worden gewijzigd. Wijzig het eerst op de server.';

  @override
  String get remoteDesktopFailLogonRestricted =>
      'Het account mag zich op dit moment of vanaf dit apparaat niet aanmelden, of het lege wachtwoord is niet toegestaan voor aanmelden op afstand.';

  @override
  String get remoteDesktopFailRemoteLogonDenied =>
      'Het account mag zich niet aanmelden via Extern bureaublad. Voeg het op de server toe aan de groep Remote Desktop Users.';

  @override
  String get remoteDesktopFailFreshCredentialsRequired =>
      'De server accepteert geen opgeslagen aanmeldgegevens. Voer het wachtwoord opnieuw in.';

  @override
  String get remoteDesktopFailIdleTimeout =>
      'De sessie is verbroken na de inactiviteitslimiet van de server.';

  @override
  String get remoteDesktopFailSessionTimeLimit =>
      'De sessie heeft de tijdslimiet van de server bereikt.';

  @override
  String get remoteDesktopFailReplacedByOtherConnection =>
      'Een andere verbinding heeft deze sessie overgenomen.';

  @override
  String get remoteDesktopFailDisconnectedOnServer =>
      'De sessie is op de server verbroken.';

  @override
  String get remoteDesktopFailLoggedOffByAdministrator =>
      'Een beheerder heeft de sessie afgemeld.';

  @override
  String get remoteDesktopFailLoggedOff => 'De sessie is afgemeld.';

  @override
  String get remoteDesktopFailServerShutdown => 'De server wordt afgesloten.';

  @override
  String get remoteDesktopFailServerReboot =>
      'De server wordt opnieuw opgestart.';

  @override
  String get remoteDesktopFailServerDeniedConnection =>
      'De server heeft de verbinding geweigerd.';

  @override
  String get remoteDesktopFailLicensingFailed =>
      'De licentieverlening voor Extern bureaublad is mislukt op de server. Controleer de licentieserver en de clienttoegangslicenties (CAL\'s).';

  @override
  String get remoteDesktopFailVncSecurityUnsupported =>
      'De VNC-server biedt geen ondersteund beveiligingstype; alleen een VNC-wachtwoord of geen wordt ondersteund. Stel voor TigerVNC SecurityTypes=VncAuth in.';

  @override
  String get remoteDesktopFailPasswordRequired =>
      'De VNC-server vereist een wachtwoord.';

  @override
  String get tcpTargetUnreachable =>
      'De server kon geen verbinding maken met dit adres. Controleer of de dienst draait en op die poort luistert.';

  @override
  String get sshTcpForwardingProhibited =>
      'De SSH-server weigerde deze verbinding door te sturen. Controleer AllowTcpForwarding en PermitOpen in zijn sshd_config, en een eventuele no-port-forwarding- of permitopen-optie bij de sleutel in authorized_keys.';

  @override
  String get monitorRelayForbidden =>
      'De Monitor heeft deze verbinding geweigerd: het wachtwoord is gewijzigd of verbindingen via onversleutelde HTTP worden niet geaccepteerd. Meld je opnieuw aan of maak verbinding via HTTPS.';

  @override
  String get remoteDesktopCertificateChanged =>
      'Certificaat van extern bureaublad is gewijzigd';

  @override
  String get remoteDesktopTrustCertificate => 'Certificaat vertrouwen?';

  @override
  String get remoteDesktopCertificateChangedTip =>
      'De vingerafdruk van het certificaat komt niet meer overeen met de opgeslagen waarde. Controleer de nieuwe vingerafdruk voordat u het vertrouwen vervangt.';

  @override
  String get remoteDesktopCertificateUnverifiedTip =>
      'Het systeem kon dit certificaat niet verifiëren. Controleer de SHA-256-vingerafdruk voordat u doorgaat.';

  @override
  String get remoteDesktopReplaceTrust => 'Vertrouwen vervangen';

  @override
  String get remoteDesktopTrustReconnect => 'Vertrouwen en opnieuw verbinden';

  @override
  String get certTrust => 'Vertrouwen';

  @override
  String remoteDesktopDeleteProfile(String name) {
    return 'Profiel “$name” voor extern bureaublad verwijderen?';
  }

  @override
  String remoteDesktopReconnectAttempt(int attempt) {
    return 'Opnieuw verbinden ($attempt/3)…';
  }

  @override
  String remoteDesktopPreviousCertificate(String fingerprint) {
    return 'Eerder vertrouwd\n$fingerprint';
  }

  @override
  String remoteDesktopCertificateSubject(String subject) {
    return 'Onderwerp: $subject';
  }

  @override
  String remoteDesktopCertificateIssuer(String issuer) {
    return 'Uitgever: $issuer';
  }

  @override
  String remoteDesktopCertificateValidity(String start, String end) {
    return 'Geldig: $start – $end';
  }

  @override
  String get pveAuthToken => 'API-token';

  @override
  String get pveVersionLow =>
      'Deze functie bevindt zich momenteel in de testfase en is alleen getest op PVE 8+. Gebruik het met voorzichtigheid.';

  @override
  String get pveTokenId => 'Token-ID';

  @override
  String get pveTokenSecret => 'Tokengeheim';

  @override
  String get pveTokenTip =>
      'Maak er een aan in PVE onder Datacenter → Rechten → API Tokens. Het heeft VM.Audit, VM.PowerMgmt, VM.Console, VM.Snapshot, VM.Snapshot.Rollback, Datastore.Audit en Sys.Audit nodig op de paden die getoond worden; met privilegescheiding aan moeten ze aan het token zelf worden toegekend.';

  @override
  String pveTokenNoPrivileges(String account, String command) {
    return 'Token $account mag op deze host niets zien. Een token met rechtenscheiding heeft niet de rechten van zijn gebruiker; ken ze toe op de PVE-host:\n$command\nof zet \"Privilege Separation\" uit voor het token.';
  }

  @override
  String pveUserNoPrivileges(String account, String command) {
    return '$account mag op deze host niets zien. Ken rechten toe op de PVE-host:\n$command';
  }

  @override
  String get pveTokenIdInvalid =>
      'Het token-ID moet de vorm user@realm!tokenid hebben';

  @override
  String get pvePasswordAuthTip =>
      'Meldt aan als de SSH-gebruiker in de PAM-realm, met het SSH-wachtwoord, of met het PVE-wachtwoord hieronder als SSH een sleutel gebruikt. Een tweefactorcode wordt gevraagd wanneer nodig.';

  @override
  String get pveCertUnpinned =>
      'Nog niets bevestigd. Tenzij een vertrouwde CA het heeft ondertekend, toont de volgende verbinding het certificaat ter bevestiging.';

  @override
  String get pveCertForget => 'Certificaat vergeten';

  @override
  String get pveCertForgetTip =>
      'De volgende verbinding toont het PVE-certificaat opnieuw ter bevestiging.';

  @override
  String get virtualization => 'Virtualisatie';

  @override
  String get virtGuests => 'Virtuele machines';

  @override
  String get virtHosts => 'Hosts';

  @override
  String get virtCheckServer => 'Deze server controleren';

  @override
  String get virtCheckAll => 'Alle servers controleren';

  @override
  String get virtProbeNotChecked => 'Nog niet gecontroleerd';

  @override
  String get virtProbeAbsent => 'Geen host';

  @override
  String virtProbeContainer(String kind) {
    return '$kind-container';
  }

  @override
  String get virtProbeContainerTip =>
      'Deze server draait in een container en is dus een gast, geen host. Hij wordt beheerd vanaf de host waarop hij draait.';

  @override
  String get virtProbePve => 'PVE, niet ingesteld';

  @override
  String virtPveSetupTip(String version) {
    return 'Op deze server draait $version. Vul de API-toegang in bij de serverinstellingen (een API-token wordt aanbevolen) om de virtuele machines en containers hier te beheren.';
  }

  @override
  String get virtNoHosts => 'Geen virtualisatiehosts';

  @override
  String get virtNoHostsTip =>
      'Een server met Proxmox VE en ingevulde API-toegang is een host, net als een server waarop virsh antwoordt. De overige servers kun je controleren via de hostwisselaar.';

  @override
  String get virtNoGuests => 'Geen virtuele machines of containers';

  @override
  String get virtPaused => 'Gepauzeerd';

  @override
  String get virtStarting => 'Starten…';

  @override
  String get virtStopping => 'Stoppen…';

  @override
  String get virtRebooting => 'Herstarten…';

  @override
  String get virtMigrating => 'Migreren…';

  @override
  String get virtBackingUp => 'Back-up maken…';

  @override
  String get virtResume => 'Hervatten';

  @override
  String get virtOverview => 'Overzicht';

  @override
  String get virtConsole => 'Console';

  @override
  String get virtConsoleNone => 'Voor deze gast is geen console ingesteld';

  @override
  String get virtConsoleGraphical => 'Grafisch';

  @override
  String get virtVncPasswordNeeded => 'Dit scherm vraagt om een wachtwoord';

  @override
  String get virtConsoleSerialTip =>
      'Opent de seriële console van de gast met virsh op de host. Verbreken, of Ctrl+], keert terug naar de shell van de host.';

  @override
  String virtConsoleVia(String transport) {
    return 'via $transport';
  }

  @override
  String get virtConsoleEnterTip => 'Geen uitvoer? Druk op Enter';

  @override
  String virtConsoleAutoEnter(int seconds) {
    String _temp0 = intl.Intl.pluralLogic(
      seconds,
      locale: localeName,
      other: '$seconds seconden',
      one: '1 seconde',
    );
    return 'Over $_temp0 wordt Enter gedrukt om de prompt te tonen';
  }

  @override
  String get virtConsoleEnterNow => 'Nu';

  @override
  String get virtOffTip =>
      'Start deze om hier live CPU, geheugen, schijf en netwerk te zien.';

  @override
  String get virtAllocated => 'Toegewezen';

  @override
  String virtRunningCount(int running, int total) {
    return '$running actief · $total in totaal';
  }

  @override
  String get virtTemplate => 'Sjabloon';

  @override
  String get virtAutostart => 'Start met de host';

  @override
  String get virtErrUnreachable => 'Deze host is niet bereikbaar';

  @override
  String get virtErrNotConfigured =>
      'De PVE-instellingen van deze server zijn onvolledig';

  @override
  String get virtErrNotConfiguredTip =>
      'Controleer het adres en het wachtwoord of API-token in de instellingen van de server.';

  @override
  String get virtErrAuthFailed => 'De host heeft de aanmelding geweigerd';

  @override
  String get virtErrCertUnconfirmed => 'Bevestig het certificaat van de host';

  @override
  String get virtErrCertChanged => 'Het certificaat van de host is gewijzigd';

  @override
  String get virtErrRelayNotGranted =>
      'De Monitor opent via deze verbinding geen TCP-verbindingen vanaf de server.';

  @override
  String get virtErrExecNotGranted => 'Monitor voert geen opdrachten uit';

  @override
  String get virtErrNotInstalled =>
      'virsh is niet geïnstalleerd op deze server';

  @override
  String get virtErrServerRemoved => 'Deze server bestaat niet meer';

  @override
  String get virtErrSudoRequired =>
      'sudo heeft een wachtwoord nodig voor libvirt';

  @override
  String get virtErrSudoRejected => 'sudo heeft het wachtwoord geweigerd';

  @override
  String get virtErrInvalidResponse =>
      'De host antwoordde in een onverwachte vorm';

  @override
  String get virtErrActionFailed => 'De host heeft de actie geweigerd';

  @override
  String get remoteSessionIdleTimeout => 'Sluiten na verlaten';

  @override
  String get remoteSessionIdleTimeoutTip =>
      'De verbinding blijft enige tijd open nadat je de externe desktop of VM-console verlaat. Er verschijnt een melding voordat deze wordt gesloten; je hebt 10 seconden om de verbinding open te houden.';

  @override
  String get remoteSessionKeepAlive => 'Openhouden';

  @override
  String get remoteSessionClosedAway => 'Gesloten wegens inactiviteit';

  @override
  String remoteSessionClosingIn(int seconds) {
    return 'Sluit over $seconds s';
  }

  @override
  String get virtSnapshots => 'Snapshots';

  @override
  String get virtSnapshotCreate => 'Snapshot maken';

  @override
  String get virtSnapshotNone => 'Nog geen snapshots';

  @override
  String get virtSnapshotWithMemory => 'Schijven en geheugen';

  @override
  String get virtSnapshotDiskOnly => 'Alleen schijven';

  @override
  String get virtSnapshotParent => 'Bovenliggend';

  @override
  String get virtSnapshotRevert => 'Terugzetten';

  @override
  String get virtSnapshotMemory => 'Geheugen opnemen';

  @override
  String get virtSnapshotMemoryTip =>
      'Terugzetten hervat de gast vanaf dit moment.';

  @override
  String get virtSnapshotMemoryAlways =>
      'Hier bevat een snapshot van een draaiende gast altijd het geheugen.';

  @override
  String get virtSnapshotMemoryOff =>
      'De gast draait niet, dus alleen de schijven worden opgeslagen.';

  @override
  String get virtSnapshotNameInvalid =>
      'Eerst een letter, dan letters, cijfers, - of _; 2 tot 40 tekens.';

  @override
  String get virtSnapshotNameTaken =>
      'Er bestaat al een snapshot met deze naam.';

  @override
  String get virtSnapshotRevertTip =>
      'Terugzetten verwijdert alle wijzigingen sinds de snapshot.';

  @override
  String virtSnapshotRevertAsk(String guest, String snapshot) {
    return '$guest terugzetten naar $snapshot? Alle wijzigingen sindsdien gaan verloren.';
  }

  @override
  String virtSnapshotRevertStops(String guest) {
    return 'Deze snapshot heeft geen geheugen: $guest wordt gestopt.';
  }

  @override
  String get virtSnapshotStartAfter => 'Daarna starten';

  @override
  String get virtVolumes => 'Volumes';

  @override
  String get virtNoPools => 'Geen opslagpools';

  @override
  String get virtNoNetworks => 'Geen netwerken';

  @override
  String get virtPoolInactive =>
      'De pool is niet actief, dus de volumes kunnen niet worden weergegeven.';

  @override
  String get virtShared => 'Gedeeld tussen nodes';

  @override
  String get virtBackingFile => 'Basisbestand';

  @override
  String get virtNetIsolated => 'Geïsoleerd';

  @override
  String get virtNetBridged => 'Gebrugd';

  @override
  String get virtNetRouted => 'Gerouteerd';

  @override
  String get virtBridge => 'Netwerkbrug';

  @override
  String get virtPorts => 'Poorten';

  @override
  String get virtAttachedGuests => 'Gasten erop';

  @override
  String get virtNoAttachedGuests => 'Geen gasten erop';

  @override
  String get virtCreateVm => 'Nieuwe virtuele machine';

  @override
  String get virtCreateLxc => 'Nieuwe container';

  @override
  String get virtCreateGuest => 'Nieuwe virtuele machine of container';

  @override
  String get virtKindVm => 'Virtuele machine';

  @override
  String get virtKindLxc => 'Container';

  @override
  String get virtHostname => 'Hostnaam';

  @override
  String get virtInstallMedia => 'Installatiemedium';

  @override
  String get virtNoIsos => 'Geen ISO-images op deze host';

  @override
  String get virtNoTemplates =>
      'Geen containersjablonen op deze host. Via CT-sjablonen van een opslag in PVE kun je er een downloaden.';

  @override
  String get virtNoDiskStorage =>
      'Geen opslag op deze host neemt een nieuwe schijf aan';

  @override
  String get virtStartAfterCreate => 'Na aanmaken starten';

  @override
  String get virtUnprivileged => 'Niet-geprivilegieerde container';

  @override
  String get virtUnprivilegedTip =>
      'Zijn root is een gewone gebruiker op de host.';

  @override
  String get virtSshKeys => 'Openbare SSH-sleutels';

  @override
  String get virtCredentialsTip =>
      'Een root-wachtwoord, SSH-sleutels of beide.';

  @override
  String virtCreated(String name) {
    return '$name aangemaakt';
  }

  @override
  String virtCreatedNotStarted(String name) {
    return '$name is aangemaakt maar niet gestart';
  }

  @override
  String get virtErrExists => 'Er bestaat al een gast of schijf met deze naam';

  @override
  String get virtCreateNameInvalidLibvirt =>
      'Letters, cijfers, ., _ en -, beginnend met een letter of cijfer; tot 63 tekens.';

  @override
  String get virtCreateNameInvalidPve =>
      'Letters, cijfers en -, in delen gescheiden door punten; tot 63 tekens.';

  @override
  String get virtCreateNameTaken => 'Er bestaat al een gast met deze naam.';

  @override
  String get virtCreateVmidTaken => 'Deze VMID is bezet.';

  @override
  String get virtCreateCoresInvalid => 'Meer cores dan deze host toestaat.';

  @override
  String get virtCreateMemoryInvalid => 'Onvoldoende beschikbaar geheugen.';

  @override
  String get virtCreateStorageMissing =>
      'Kies waar de schijf wordt opgeslagen.';

  @override
  String get virtCreateDiskInvalid => 'Van 1 GiB tot 64 TiB.';

  @override
  String get virtCreateTemplateMissing => 'Kies een sjabloon.';

  @override
  String get virtCreateCredentialsMissing =>
      'Stel een rootwachtwoord of een SSH-public key in.';

  @override
  String virtCreatePasswordShort(int min) {
    return 'Minstens $min tekens.';
  }

  @override
  String get virtCreateSshKeysInvalid =>
      'Eén openbare OpenSSH-sleutel per regel.';

  @override
  String get virtDeleteDisks => 'Ook de schijven verwijderen';

  @override
  String get virtDeleteDisksPve =>
      'De schijven worden mee verwijderd; installatiemedium blijft behouden.';

  @override
  String virtDeleted(String name) {
    return '$name verwijderd';
  }

  @override
  String get pveTokenTipCreate =>
      'Gasten aanmaken en verwijderen vraagt ook VM.Allocate, VM.Config.*, Datastore.AllocateSpace en SDN.Use.';

  @override
  String get pveTokenTipHardware =>
      'Hardware bewerken vereist VM.Config.CPU, VM.Config.Memory, VM.Config.Disk, VM.Config.CDROM, VM.Config.Network en VM.Config.Options; nieuwe schijven en interfaces vereisen ook Datastore.AllocateSpace en SDN.Use. De videokaart en USB- en PCI-apparaten vereisen ook VM.Config.HWType; een apparaat via een resourcekoppeling vereist Mapping.Use daarop, en Mapping.Audit om koppelingen te tonen.';

  @override
  String get pveTokenTipBackup =>
      'Klonen vereist VM.Clone, back-uppen en herstellen VM.Backup, en het omzetten naar een sjabloon VM.Allocate; back-uptaken vereisen ook Sys.Audit om ze te lezen en Sys.Modify op / om ze te maken, te bewerken en te verwijderen, met Datastore.AllocateSpace waar de kopie of de back-up heen gaat.';

  @override
  String get virtErrConflict => 'Elders gewijzigd';

  @override
  String get virtErrConflictTip =>
      'Iemand heeft deze configuratie gewijzigd nadat die hier is gelezen, dus er is niets gewijzigd. Hij is opnieuw gelezen: voer de wijziging opnieuw uit als die nog nodig is.';

  @override
  String get virtHardware => 'Hardware';

  @override
  String get virtHwAddDisk => 'Schijf toevoegen';

  @override
  String get virtHwAddMount => 'Koppelpunt toevoegen';

  @override
  String get virtHwAddNic => 'Netwerkinterface toevoegen';

  @override
  String get virtHwAppliesOnRestart =>
      'Opgeslagen. Van kracht bij de volgende start.';

  @override
  String get virtHwAutostart => 'Starten met de host';

  @override
  String get virtHwAutostartPve => 'onboot · gestart in VMID-volgorde';

  @override
  String get virtHwBalloonLibvirt => 'Huidig geheugen';

  @override
  String get virtHwBalloonNote =>
      'Laat de host ongebruikt geheugen van de gast terugnemen als het krap wordt';

  @override
  String get virtHwBoot => 'Opstarten';

  @override
  String get virtHwBootOrder => 'Opstartvolgorde';

  @override
  String get virtHwBootTip =>
      'De pijlen verplaatsen een apparaat; tikken zet opstarten ervan aan of uit.';

  @override
  String get virtHwCdrom => 'Cd-rom';

  @override
  String get virtHwConfigFile => 'Configuratiebestand';

  @override
  String get virtHwCores => 'Kernen';

  @override
  String get virtHwCpuTypeDefault => 'Standaard';

  @override
  String get virtHwDeleteVolume => 'Ook het volume verwijderen';

  @override
  String get virtHwDetach => 'Loskoppelen';

  @override
  String get virtHwDiskHotplug =>
      'Hot-plug: ook toe te voegen terwijl hij draait';

  @override
  String get virtHwDisksLxc => 'Rootschijf en koppelpunten';

  @override
  String get virtHwEject => 'Uitwerpen';

  @override
  String get virtHwEmpty => 'Geen medium';

  @override
  String get virtHwFirewall => 'Firewall';

  @override
  String virtHwFree(String size) {
    return '$size vrij';
  }

  @override
  String get virtHwGrow => 'Vergroten';

  @override
  String get virtHwGrowNote => 'Schijven worden alleen groter.';

  @override
  String get virtHwGrowNoteRunning =>
      'Schijven worden alleen groter. Vergroot terwijl hij draait, moet de partitie in de gast worden vergroot.';

  @override
  String get virtHwGuestUsed => 'Gebruikt door de gast';

  @override
  String virtHwHostCpus(int threads, int allocated) {
    return 'Host $threads threads · $allocated toegewezen';
  }

  @override
  String virtHwHostMem(String total, String allocated) {
    return 'Host $total · $allocated toegewezen';
  }

  @override
  String get virtHwHotplugNow => 'Hot-plug: direct van kracht.';

  @override
  String get virtHwIssueBootEmpty => 'Vink minstens één apparaat aan';

  @override
  String virtHwIssueCpuCount(int max) {
    return 'In totaal 1 tot $max vCPU\'s';
  }

  @override
  String get virtHwIssueCpuOnline => 'Actieve vCPU\'s: van 1 tot het totaal';

  @override
  String get virtHwIssueDiskShrink =>
      'Groter dan nu: schijven worden alleen groter';

  @override
  String get virtHwIssueDiskSize => 'Van 1 tot 65536 GiB';

  @override
  String virtHwIssueMemory(int min, int max) {
    return 'Van $min tot $max MiB';
  }

  @override
  String get virtHwIssueMemoryMin => 'Niet meer dan het geheugen';

  @override
  String get virtHwIssueMountPoint => 'Een absoluut pad, zoals /data';

  @override
  String get virtHwIssueStorageSpace => 'Meer dan de opslag vrij heeft';

  @override
  String get virtHwLater => 'Van kracht na herstart';

  @override
  String get virtHwLess => 'Minder';

  @override
  String get virtHwLinkDown => 'Verbroken';

  @override
  String get virtHwLinkNote =>
      'Uit ziet de gast een losgetrokken kabel; geen herstart nodig';

  @override
  String get virtHwLinkUp => 'Verbonden';

  @override
  String get virtHwMac => 'MAC-adres';

  @override
  String get virtHwModel => 'Model';

  @override
  String get virtHwMore => 'Meer';

  @override
  String get virtHwMountFromPool =>
      'Koppelpunten worden direct uit een opslag toegewezen';

  @override
  String get virtHwMountPoint => 'Koppelpunt';

  @override
  String get virtHwMoveDown => 'Omlaag';

  @override
  String get virtHwMoveUp => 'Omhoog';

  @override
  String get virtHwNewDisk => 'Nieuwe schijf';

  @override
  String get virtHwNewMount => 'Nieuw koppelpunt';

  @override
  String get virtHwNewNic => 'Nieuwe netwerkinterface';

  @override
  String get virtHwNicHotplug => 'virtio-interfaces zijn hot-plug';

  @override
  String get virtHwNics => 'Netwerkinterfaces';

  @override
  String get virtHwNoMedia => 'Geen medium';

  @override
  String get virtHwNoNetworks => 'Geen netwerken of bridges hier';

  @override
  String get virtHwNoStorage => 'Geen opslag hier neemt schijven aan';

  @override
  String get virtHwOnline => 'Actieve vCPU\'s';

  @override
  String get virtHwPendingBanner =>
      'Sommige hardwarewijzigingen gelden na een herstart';

  @override
  String get virtHwPickNet => 'Kies een netwerk';

  @override
  String get virtHwPickPool => 'Kies een opslag en een grootte';

  @override
  String get virtHwProcessor => 'Processor';

  @override
  String get virtHwRemove => 'Verwijderen';

  @override
  String get virtHwRemoveCdrom => 'Cd-rom verwijderen';

  @override
  String virtHwRemoveDiskAsk(String disk, String guest) {
    return '$disk verwijderen uit $guest?';
  }

  @override
  String virtHwRemoveNicAsk(String nic, String guest) {
    return '$nic verwijderen uit $guest?';
  }

  @override
  String get virtHwResources => 'Middelen';

  @override
  String get virtHwRestartNow => 'Nu herstarten';

  @override
  String get virtHwRevert => 'Terugdraaien';

  @override
  String get virtHwRevertAll => 'Alles terugdraaien';

  @override
  String get virtSetRenameStopped =>
      'Zet de gast uit om hem te hernoemen: libvirt hernoemt alleen een gast die niet draait.';

  @override
  String virtSetIssueDescription(int max) {
    return 'Hoogstens $max bytes (UTF-8), zonder stuurtekens.';
  }

  @override
  String get virtSetManualStart => 'Handmatig gestart';

  @override
  String get virtSetProtection => 'Beveiliging';

  @override
  String get virtSetProtectionNote =>
      'Voorkomt het verwijderen van de gast en wijzigingen aan zijn schijven';

  @override
  String get virtSetIrreversible => 'Kan niet ongedaan worden gemaakt';

  @override
  String get virtSetDeleteStopFirst => 'Zet hem uit voordat je hem verwijdert.';

  @override
  String get virtSetDeleteProtected =>
      'Beveiliging staat aan: zet die eerst uit onder Algemeen.';

  @override
  String get virtSetDeleteAgain => 'Druk nogmaals om te bevestigen';

  @override
  String virtSetDeleteConfirm(String name) {
    return '$name verwijderen';
  }

  @override
  String get virtSetDeleteVm => 'Virtuele machine verwijderen';

  @override
  String get virtSetDeleteLxc => 'Container verwijderen';

  @override
  String get virtHwSockets => 'Sockets';

  @override
  String get virtHwSource => 'Bron';

  @override
  String get virtHwSwap => 'Wisselgeheugen';

  @override
  String get virtHwTopology => 'Sockets × kernen';

  @override
  String virtHwTopologyValue(int sockets, int cores, int threads) {
    return '$sockets sockets × $cores kernen × $threads threads';
  }

  @override
  String virtHwTotal(String size) {
    return '$size totaal';
  }

  @override
  String get virtHwVolumeKept =>
      'De schijfconfiguratie is verwijderd, maar de actieve VM gebruikt de schijf nog. Daarom blijft het volume behouden totdat het bij de volgende start wordt losgekoppeld.';

  @override
  String get virtHwBus => 'Bus';

  @override
  String get virtHwCache => 'Cache';

  @override
  String get virtHwBusStopped =>
      'De bus verandert alleen als de gast is gestopt.';

  @override
  String get virtHwMacGenerate => 'Genereren';

  @override
  String get virtHwIssueMac =>
      'Moet een unicast-MAC-adres zijn, zoals 52:54:00:12:34:56';

  @override
  String get virtHwIssueStopFirst => 'Stop eerst de gast';

  @override
  String get virtHwIssueStorageMissing => 'Kies eerst een opslag';

  @override
  String get virtHwIssueDevice => 'Kies eerst een apparaat';

  @override
  String get virtHwDevices => 'Cd-rom en passthrough';

  @override
  String get virtHwDevicesEmpty => 'USB- en PCI-passthrough, cd-rom, TPM';

  @override
  String get virtHwAddDevice => 'Apparaat toevoegen';

  @override
  String get virtHwNewDevice => 'Nieuw apparaat';

  @override
  String get virtHwUsbHotplug => 'USB-passthrough is hot-pluggable.';

  @override
  String get virtHwPci => 'PCI-passthrough';

  @override
  String get virtHwIommuOffTitle => 'De host heeft geen IOMMU';

  @override
  String get virtHwIommuOffBody =>
      'Zet eerst VT-d of AMD-Vi aan in de BIOS van de host en IOMMU in de kernel. Tot dan start een gast met een PCI-apparaat niet.';

  @override
  String get virtHwPciTitle => 'Vereist IOMMU op de host';

  @override
  String get virtHwPciBody =>
      'Eenmaal doorgegeven kan de host het apparaat niet gebruiken en kan de gast niet live migreren.';

  @override
  String virtHwIommuGroup(int group) {
    return 'IOMMU-groep $group';
  }

  @override
  String virtHwIommuShared(int count) {
    return '$count apparaten delen de IOMMU-groep en gaan samen door';
  }

  @override
  String get virtHwNoHostDevices =>
      'Geen apparaten om door te geven op deze host';

  @override
  String get virtHwMappingsOnly =>
      'Hier zijn alleen resourcekoppelingen mogelijk: PVE laat alleen root@pam met wachtwoord een ruw apparaat doorgeven. Maak koppelingen onder Datacenter → Resourcekoppelingen.';

  @override
  String get virtHwTpmNote => 'Windows 11 vereist TPM 2.0.';

  @override
  String get virtHwDisplay => 'Weergave';

  @override
  String get virtHwProtocol => 'Protocol';

  @override
  String get virtHwListen => 'Luisteren';

  @override
  String get virtHwGpu => 'Videokaart';

  @override
  String get virtHwListenAllTitle => 'De console staat open voor het netwerk';

  @override
  String get virtHwListenAllBody =>
      'Luisteren op alle adressen laat iedereen die de host bereikt de console openen. Houd 127.0.0.1 en verbind via een SSH-tunnel.';

  @override
  String get virtHwFirmware => 'Firmware';

  @override
  String get virtHwUefiSub =>
      'OVMF · ondersteunt Secure Boot, vereist door Windows 11';

  @override
  String get virtHwBiosSub => 'SeaBIOS · oudere systemen en MBR-schijven';

  @override
  String get virtHwSecureBootNote =>
      'Start alleen ondertekende kernels en bootloaders';

  @override
  String get virtHwFirmwareWarnTitle =>
      'Wissel de firmware van een geïnstalleerd systeem niet';

  @override
  String get virtHwFirmwareWarnBody =>
      'Wisselen tussen UEFI en BIOS maakt een geïnstalleerd systeem onopstartbaar.';

  @override
  String get virtHwFirmwareStopped =>
      'De firmware verandert alleen als de gast is gestopt.';

  @override
  String get virtHwSecureBootVars =>
      'Secure Boot in- of uitschakelen maakt de EFI-variabelen opnieuw aan; opgeslagen opstartitems gaan verloren.';

  @override
  String get virtHwEfiStorage => 'Waar de EFI-variabelen komen';

  @override
  String virtHwSwitchFirmwareAsk(String guest, String firmware) {
    return '$guest omzetten naar $firmware?';
  }

  @override
  String get virtCloneName => 'Nieuwe naam';

  @override
  String get virtCloneFull => 'Volledige kloon';

  @override
  String get virtCloneCopyDisks => 'Schijfinhoud kopiëren';

  @override
  String get virtCloneLinkedNote =>
      'Uit: een gekoppelde kloon, afhankelijk van de schijven van de sjabloon';

  @override
  String get virtCloneFullOnly =>
      'Alleen een sjabloon kan als gekoppelde kloon worden gekloond';

  @override
  String get virtCloneEmptyNote =>
      'Uit: nieuwe lege schijven van dezelfde grootte';

  @override
  String get virtCloneStopFirst => 'Sluit hem af voordat je kloont.';

  @override
  String get virtCloneFullShort => 'Volledig';

  @override
  String get virtCloneLinkedShort => 'Gekoppeld';

  @override
  String get virtCloneEmptyShort => 'Lege schijven';

  @override
  String get virtCloning => 'Klonen…';

  @override
  String virtCloned(String name) {
    return 'Gekloond als $name';
  }

  @override
  String get virtBackupPlan => 'Planning';

  @override
  String get virtBackupPlanWhere => 'Datacenter → Back-up';

  @override
  String get virtBackupNoPlanShort => 'Geen planning';

  @override
  String get virtBackupNoPlan =>
      'Geen geplande back-uptaak neemt deze gast mee.';

  @override
  String get virtBackupKeep => 'Bewaren';

  @override
  String get virtBackupJobDisabled => 'Deze taak is uitgeschakeld.';

  @override
  String virtBackupCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count back-ups',
      one: '1 back-up',
    );
    return '$_temp0';
  }

  @override
  String virtSnapshotCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count snapshots',
      one: '1 snapshot',
    );
    return '$_temp0';
  }

  @override
  String get virtBackupNoStorage =>
      'Geen opslag op deze node bewaart back-ups.';

  @override
  String get virtBackupLiveTip =>
      'Back-up maken terwijl de VM draait met snapshotmodus, zonder onderbreking.';

  @override
  String get virtBackupStoppedTip => 'Uit: wordt geback-upt zoals hij is';

  @override
  String get virtBackupNow => 'Nu back-uppen';

  @override
  String get virtBackupNotes => 'Notities';

  @override
  String get virtBackupProtected =>
      'Beveiligd: kan pas worden verwijderd als de beveiliging in PVE is opgeheven.';

  @override
  String virtBackupVerified(String state) {
    return 'Verificatie: $state';
  }

  @override
  String get virtBackupRestoreOverwrites =>
      'Herstellen overschrijft de huidige schijven';

  @override
  String get virtBackupStopFirst => 'Sluit hem af voordat je herstelt.';

  @override
  String get virtBackupRestoreAgain =>
      'De schijven en configuratie van de gast worden vervangen door die van de back-up.';

  @override
  String get virtBackupDeleteConfirm => 'Back-up verwijderen';

  @override
  String get virtBackupRestoreNew => 'Als nieuw herstellen';

  @override
  String get virtBackupRestoreConfirm => 'Eroverheen herstellen';

  @override
  String get virtBackupDone => 'Back-up voltooid';

  @override
  String get virtBackupDeleted => 'Back-up verwijderd';

  @override
  String virtBackupRestored(String time) {
    return 'Hersteld van $time';
  }

  @override
  String pveNeedsPrivilege(
    String account,
    String privilege,
    String path,
    String command,
  ) {
    return '$account mist $privilege op $path. Verleen het op de PVE-host:\n$command';
  }

  @override
  String get virtCanDelete => 'Kan worden verwijderd';

  @override
  String get virtInUse => 'In gebruik';

  @override
  String get virtOps => 'Bewerkingen';

  @override
  String get virtPool => 'Opslagpool';

  @override
  String get virtPoolNew => 'Nieuwe opslagpool';

  @override
  String get virtStorageAdd => 'Opslag toevoegen';

  @override
  String virtPoolUsedPct(String pct) {
    return '$pct% gebruikt';
  }

  @override
  String get virtPoolInUse =>
      'Een VM gebruikt hier een volume; de pool kan niet worden gestopt of verwijderd.';

  @override
  String get virtPoolDelete => 'Pool verwijderen';

  @override
  String get virtStorageRemove => 'Opslag verwijderen';

  @override
  String virtPoolDeleteAsk(String name) {
    return 'Pool $name verwijderen? De definitie verdwijnt; de volumes blijven waar ze zijn.';
  }

  @override
  String virtStorageRemoveAsk(String name) {
    return 'Opslag $name uit de PVE-configuratie verwijderen? Wat erop staat, blijft.';
  }

  @override
  String virtPoolDeleteKeepsVolumes(int count) {
    return 'De $count volumes blijven op de schijf.';
  }

  @override
  String get virtPoolDeleteStorage =>
      'Ook de map verwijderen (alleen als die leeg is)';

  @override
  String virtPoolStopAsk(String name) {
    return 'Pool $name stoppen? Tot hij weer start, kunnen er geen volumes worden getoond of gemaakt.';
  }

  @override
  String get virtStorageClusterWide =>
      'Dit geldt voor elke node van het cluster die deze opslag heeft.';

  @override
  String get virtStorageDisable => 'Uitschakelen';

  @override
  String get virtStorageEnable => 'Inschakelen';

  @override
  String virtStorageDisableAsk(String name) {
    return 'Opslag $name uitschakelen? VM\'s met schijven erop starten pas weer als die is ingeschakeld.';
  }

  @override
  String get virtPoolLogicalNote =>
      'Een bestaande volumegroep wordt gebruikt zoals die is; er wordt niets geformatteerd.';

  @override
  String get virtPoolMountPoint => 'Koppelpunt';

  @override
  String get virtPoolSourceNfs => 'Bron (host:/pad)';

  @override
  String get virtPoolSourceVg => 'Volumegroep';

  @override
  String get virtPoolSourceThin => 'Volumegroep / thin pool';

  @override
  String get virtPoolSourceZfs => 'ZFS-pool';

  @override
  String get virtPoolTypeVg => 'LVM-volumegroep';

  @override
  String get virtResNameEmpty => 'Voer een naam in';

  @override
  String get virtResNotFound => 'Staat niet meer op deze host';

  @override
  String get virtResUnsupported => 'Deze host ondersteunt dat niet';

  @override
  String get virtResNameInvalid =>
      'Geen naam die deze host accepteert (letters, cijfers, . _ -)';

  @override
  String get virtResSourceInvalid => 'Geen geldig pad of bron';

  @override
  String get virtResTargetInvalid => 'Een absoluut pad';

  @override
  String get virtResCidrInvalid => 'Een adres met prefix, bv. 192.168.150.1/24';

  @override
  String get virtResDhcpInvalid =>
      'Twee adressen in het netwerk, op volgorde, zonder dat van de host';

  @override
  String get virtResSubnetTaken => 'Een ander netwerk hier zit op dit subnet';

  @override
  String get virtResBridgeInvalid => 'Geen interfacenaam';

  @override
  String get virtResFormat => 'Deze pool ondersteunt dat formaat niet';

  @override
  String get virtVolNew => 'Nieuw volume';

  @override
  String virtVolCount(int count) {
    return '$count volumes';
  }

  @override
  String get virtVolNone => 'Deze pool heeft nog geen volumes.';

  @override
  String get virtVolEmptyAttach =>
      'Een nieuw volume kan later aan elke VM worden gekoppeld';

  @override
  String get virtVolEmptyUpload => 'Een ISO kan ook direct worden geüpload';

  @override
  String get virtVolPveName =>
      'PVE geeft een volume de naam van zijn VM: vm-<VMID>-disk-<N>';

  @override
  String get virtVolUsers => 'Gebruikt door';

  @override
  String get virtVolAllocated => 'Toegewezen';

  @override
  String get virtVolGrowFromGuest =>
      'Een VM gebruikt het: vergroot het in de hardwareweergave van die VM';

  @override
  String get virtVolInUse => 'Een VM gebruikt dit volume';

  @override
  String virtVolBackingOf(String names) {
    return 'Basisbestand van $names';
  }

  @override
  String get virtVolIsBase =>
      'Andere volumes zijn hierop gebaseerd; verwijderen zou ze beschadigen';

  @override
  String get virtVolAttach => 'Aan VM koppelen';

  @override
  String get virtVolAttachNote =>
      'Gekoppeld als nieuwe schijf, op de bus van de eerste schijf';

  @override
  String virtVolAttached(String name) {
    return 'Gekoppeld aan $name';
  }

  @override
  String get virtVolInsert => 'In cd-rom plaatsen';

  @override
  String virtVolInserted(String name) {
    return 'In de cd-romspeler van $name geplaatst';
  }

  @override
  String virtVolNoCdrom(String name) {
    return '$name heeft geen cd-romspeler';
  }

  @override
  String virtVolDeleteAsk(String name, String pool) {
    return 'Volume $name uit $pool verwijderen? De inhoud is voorgoed weg.';
  }

  @override
  String get virtUploadIso => 'ISO uploaden';

  @override
  String virtUploadTo(String pool) {
    return 'Uploaden naar $pool';
  }

  @override
  String virtUploadDone(String name) {
    return '$name geüpload';
  }

  @override
  String get virtNetConfig => 'Configuratie';

  @override
  String get virtNetConfigFile => 'Configuratiebestand';

  @override
  String get virtNetInternal => 'Intern';

  @override
  String get virtNetBridgePorts => 'Bridgepoorten';

  @override
  String get virtNetHostBridge => 'Hostbridge';

  @override
  String get virtNetPortsHint => 'eno2; leeg voor een interne bridge';

  @override
  String get virtNetDhcpRange => 'DHCP-bereik';

  @override
  String get virtNetDhcpTip => 'dnsmasq geeft de VM\'s hun adressen';

  @override
  String get virtNetVlanTip => 'NIC\'s van VM\'s mogen een VLAN-tag dragen';

  @override
  String get virtNetNatTip =>
      'Via de host: VM\'s kunnen naar buiten, van buiten kan niets naar binnen';

  @override
  String get virtNetRoutedTip =>
      'Door de host gerouteerd zonder NAT: het LAN heeft een route terug nodig';

  @override
  String get virtNetIsolatedTip => 'Alleen de VM\'s en de host bereiken elkaar';

  @override
  String get virtNetBridgedTip =>
      'VM\'s komen op een bridge van de host, in het fysieke netwerk';

  @override
  String get virtNetNew => 'Nieuw netwerk';

  @override
  String get virtNetNewBridge => 'Nieuwe Linux-bridge';

  @override
  String get virtNetVirtual => 'Virtueel netwerk';

  @override
  String get virtNetDelete => 'Netwerk verwijderen';

  @override
  String virtNetDeleteAsk(String name) {
    return 'Netwerk $name verwijderen? Het wordt gestopt en de definitie verwijderd.';
  }

  @override
  String virtNetDeleteAskPve(String name, String node) {
    return 'Bridge $name van $node verwijderen? Die verdwijnt nu uit de wachtende configuratie, en van de host zodra die wordt toegepast.';
  }

  @override
  String virtNetInUse(int count) {
    return 'VM\'s erop: $count. Het kan niet worden verwijderd.';
  }

  @override
  String virtNetStopAsk(String name, int count) {
    return '$name stoppen? De $count VM\'s erop verliezen hun netwerk tot het weer start.';
  }

  @override
  String get virtNetInactivePve =>
      'Niet actief: een nieuwe bridge wacht in de wachtende configuratie tot die wordt toegepast.';

  @override
  String get virtNetPveApplyNote =>
      'Opgeslagen als wachtende wijziging: van kracht zodra de configuratie wordt toegepast (ifreload -a).';

  @override
  String get virtNetPendingSaved =>
      'Opgeslagen als wachtend: pas de configuratie toe om het te laten werken';

  @override
  String virtNetPendingTitle(String node) {
    return 'Wachtende netwerkwijzigingen op $node';
  }

  @override
  String get virtNetPendingTip =>
      'PVE bewaart netwerkwijzigingen in interfaces.new tot ze worden toegepast.';

  @override
  String get virtNetPendingShow => 'Wijzigingen tonen';

  @override
  String get virtNetApply => 'Configuratie toepassen';

  @override
  String virtNetApplyAsk(String node) {
    return 'Wachtende netwerkconfiguratie op $node toepassen? PVE herlaadt het netwerk van de host (ifreload -a): een fout kan de host afsluiten.';
  }

  @override
  String virtNetRevertAsk(String node) {
    return 'Wachtende netwerkconfiguratie op $node weggooien?';
  }

  @override
  String get pveTokenTipStorage =>
      'Opslagbeheer vereist Datastore.Allocate op /storage (toevoegen, uitschakelen, verwijderen), Datastore.AllocateSpace (volumes) en Datastore.AllocateTemplate (uploads); Linux-bridges en het toepassen van de netwerkconfiguratie vereisen Sys.Modify op de node.';

  @override
  String get virtCreateUnnamed => 'Naamloos';

  @override
  String get virtCreateNotChosen => 'Niet gekozen';

  @override
  String get virtCreateKindVmSub => 'qm · een volledige KVM-VM';

  @override
  String get virtCreateKindLxcSub =>
      'pct · deelt de kernel van de host, lichter';

  @override
  String get virtCloudImage => 'Cloud-image';

  @override
  String get virtCloudImageTip =>
      'Dit is een schijfimage met een geïnstalleerd besturingssysteem. Bij het maken van een VM wordt het image gekopieerd en uitgebreid tot de opgegeven opslaggrootte; cloud-init configureert het bij de eerste start. Het origineel blijft ongewijzigd.';

  @override
  String get virtNoCloudImagesLibvirt =>
      'Geen cloudimages beschikbaar. Upload een qcow2- of raw-image naar de opslagpool en zorg dat geen VM het gebruikt.';

  @override
  String get virtNoCloudImagesPve =>
      'Geen cloudimages beschikbaar. Upload een qcow2-, raw- of vmdk-image naar opslag met het inhoudstype Import (PVE 8.2 of hoger vereist).';

  @override
  String get virtCreateWindowsTitle => 'Windows 11 vereist UEFI en TPM 2.0';

  @override
  String get virtCreateWindowsBody => 'Kies hierboven UEFI en zet de TPM aan.';

  @override
  String get virtCreateWindowsNoTpm =>
      'Deze host heeft geen software-TPM (swtpm): installeer die om de VM er een te geven.';

  @override
  String virtCreateImageSize(String size) {
    return 'De image is $size: de schijf moet minstens zo groot zijn.';
  }

  @override
  String get virtCreateImageMissing => 'Kies een cloud-image.';

  @override
  String get virtCreateIncomplete =>
      'Vul eerst alle oranje gemarkeerde velden in.';

  @override
  String virtCreateOn(String host) {
    return 'Wordt aangemaakt op $host';
  }

  @override
  String get virtCiTip =>
      'Maak een account met sudo-rechten. Aanmelden kan met een wachtwoord, SSH-sleutel of beide.';

  @override
  String get virtCiUserInvalid =>
      'Kleine letters, cijfers, _ en -, beginnend met een letter of _';

  @override
  String get virtCiCredentialsMissing =>
      'Stel een wachtwoord of een SSH-sleutel in.';

  @override
  String get virtCiHostnamePve => 'De hostnaam is de naam van de VM.';

  @override
  String get virtCiStatic => 'Statisch';

  @override
  String get virtCiAddressInvalid =>
      'Een IPv4-adres met prefix, zoals 10.0.0.5/24';

  @override
  String get virtCiGatewayInvalid => 'Een IPv4-adres, zoals 10.0.0.1';

  @override
  String get virtCiDnsFromDhcp => 'Leeg: via DHCP';

  @override
  String get virtCiDnsInvalid =>
      'IP-adressen, gescheiden door spaties of komma\'s';

  @override
  String get virtCiSearch => 'Zoekdomein';

  @override
  String get virtCiSeedNote =>
      'De instellingen worden opgeslagen in een klein ISO-bestand dat als cd-rom wordt gekoppeld. Het bestand wordt verwijderd wanneer de VM wordt verwijderd. Alleen de hash van het wachtwoord wordt opgeslagen.';

  @override
  String get virtCiNoToolTitle =>
      'Geen hulpmiddel op de host voor de cloud-init-gegevens';

  @override
  String virtCiNoToolBody(String tools) {
    return 'Installeer een van $tools op de host. Anders kan cloud-init geen configuratie maken en is er na het starten geen account om mee aan te melden.';
  }

  @override
  String get virtHwCloudInitNote =>
      'Wat cloud-init bij de eerste start leest. Geen installatiemedium: hier wordt niets geplaatst.';

  @override
  String get virtHwCdromLater =>
      'Terwijl ze draait, wordt het station bij de volgende start toegevoegd (SATA en IDE nemen er live geen).';

  @override
  String virtCreateDiskKept(String size) {
    return 'De schijf bleef $size, de grootte van de image zelf, meer dan gevraagd: een schijf wordt nooit kleiner gemaakt dan het systeem erop.';
  }

  @override
  String get virtCiEditTip =>
      'Configureer de cloud-init-instellingen van deze VM, waaronder een account met sudo-rechten, de aanmeldmethode, hostnaam en het adres.';

  @override
  String get virtCiForeignTitle => 'Deze seed bevat meer dan deze app schrijft';

  @override
  String get virtCiForeignBody =>
      'Instellingen die door andere tools zijn toegevoegd, zoals pakketten, opdrachten en andere accounts, worden hier niet getoond. Bij opslaan wordt de seed vervangen door de instellingen op deze pagina.';

  @override
  String get virtCiPasswordKept => 'Ingesteld. Leeg laten om het te houden';

  @override
  String get virtCiRemovePassword => 'Wachtwoord verwijderen';

  @override
  String get virtCiRemovePasswordNote => 'Alleen aanmelden met een SSH-sleutel';

  @override
  String get virtCiKeysAdded =>
      'Sleutels worden aan het account toegevoegd. Als je hier een sleutel verwijdert, blijft deze op het systeem staan; verwijder hem daar apart. Een gewijzigde gebruikersnaam maakt een nieuw account aan en laat het oude bestaan.';

  @override
  String get virtCiEffectTitle => 'Werkt bij de volgende start';

  @override
  String get virtCiEffectLibvirt =>
      'Opslaan schrijft een nieuwe seed met een nieuwe instantie-ID.';

  @override
  String get virtCiEffectPve =>
      'PVE herschrijft de cloud-init-schijf onmiddellijk. De instance-ID wordt op basis van deze instellingen gegenereerd, dus elke wijziging maakt een nieuwe ID.';

  @override
  String get virtCiNewInstance =>
      'Bij de volgende start behandelt cloud-init het systeem als een nieuwe instantie: het stelt de hostnaam opnieuw in, maakt het account als het ontbreekt, zet het wachtwoord, voegt de sleutels toe en schrijft de netwerkconfiguratie opnieuw. Het maakt ook nieuwe SSH-hostsleutels, dus SSH-clients waarschuwen dat de hostsleutel is veranderd. Vóór die start verandert er niets.';

  @override
  String get virtCiSaved => 'Opgeslagen. Werkt bij de volgende start.';

  @override
  String get virtSnapshotExternal => 'Alleen schijven tijdens bedrijf';

  @override
  String get virtSnapshotExternalTip =>
      'De VM blijft draaien. Voor elke schijf wordt een qcow2-overlay in de gekozen opslagpool gemaakt; de VM blijft daarna deze snapshotketen gebruiken.';

  @override
  String get virtSnapshotFormInternal => 'Intern (in de image)';

  @override
  String get virtSnapshotOverlayPool => 'Overlay-pool';

  @override
  String get virtSnapshotOverlayBeside => 'Naast elke schijf';

  @override
  String get virtSnapshotExternalNoMemory =>
      'Een externe snapshot bevat nooit het geheugen: de gast wordt niet gestopt.';

  @override
  String get virtSnapshotChain => 'Schijfketen';

  @override
  String virtSnapshotChainDepth(String count) {
    return '$count lagen';
  }

  @override
  String get virtSnapshotChainFile => 'Bestand';

  @override
  String get virtSnapshotChainActive => 'Nu in gebruik';

  @override
  String get virtSnapshotChainBase => 'Basis-image';

  @override
  String get virtSnapshotNoSupport =>
      'De opslag van de gast ondersteunt geen snapshots, dus er kan geen worden gemaakt.';

  @override
  String get virtSnapshotRevertChain =>
      'Een snapshot in de keten herstellen voegt de actieve overlay samen met de image en maakt nieuwere snapshots onbruikbaar. Alleen de nieuwste snapshot kan worden hersteld.';

  @override
  String get virtSnapshotRevertHasChildren =>
      'Geweigerd zolang een latere snapshot op deze rust.';

  @override
  String get virtSnapshotDiff => 'Verschillen met nu';

  @override
  String get virtSnapshotDiffNone =>
      'De configuratie is onveranderd sinds deze snapshot.';

  @override
  String get virtSnapshotDiffShow => 'Vergelijk met nu';

  @override
  String get virtSnapshotDiffGroupCpu => 'Processor';

  @override
  String get virtSnapshotDiffGroupMemory => 'Geheugen';

  @override
  String get virtSnapshotDiffGroupDisks => 'Schijven';

  @override
  String get virtSnapshotDiffGroupNic => 'Interfaces';

  @override
  String get virtSnapshotDiffGroupFirmware => 'Firmware';

  @override
  String get virtSnapshotDiffGroupBoot => 'Opstarten';

  @override
  String get virtSnapshotDiffGroupOther => 'Overig';

  @override
  String virtSnapshotDiffValue(String after, String before) {
    return '$before → $after';
  }

  @override
  String get virtSnapshotDiffRemoved => 'verwijderd';

  @override
  String get virtSnapshotDiffAdded => 'toegevoegd';

  @override
  String virtSnapshotDiffAsk(String snapshot) {
    return 'Wat er verandert als u terugzet naar $snapshot:';
  }

  @override
  String virtSnapshotDiffHost(String error) {
    return 'De host kon niet zeggen wat verschilt: $error';
  }

  @override
  String virtSnapshotExternalExists(String count) {
    return 'De gast staat al op $count lagen; deze snapshot voegt er één toe.';
  }

  @override
  String get virtToTemplate => 'Als sjabloon gebruiken';

  @override
  String get virtToTemplateNote =>
      'Een sjabloon kan niet worden gestart en niet terug in een gast worden omgezet. De schijven worden basis-images, die een gekoppelde kloon deelt.';

  @override
  String virtToTemplateConfirm(String name) {
    return '$name als sjabloon gebruiken?';
  }

  @override
  String get virtToTemplateIrreversible =>
      'Dit kan niet ongedaan worden gemaakt: een sjabloon kan niet terug in een gast worden omgezet.';

  @override
  String get virtToTemplateStopped => 'Schakel het eerst uit.';

  @override
  String get virtToTemplateSnapshots =>
      'Een gast met snapshots kan geen sjabloon worden.';

  @override
  String virtTemplateCreated(String name) {
    return '$name is nu een sjabloon';
  }

  @override
  String get virtTemplateTip => 'Een sjabloon draait pas als het is gekloond.';

  @override
  String get virtCloneStorageSame => 'Zelfde als de bron';

  @override
  String get virtCloneNodeSame => 'Zelfde als de bron';

  @override
  String get virtCloneStorageContent => 'Deze opslag bevat geen VM-schijven.';

  @override
  String get virtCloneStorageShared =>
      'Kopiëren naar een ander knooppunt vereist gedeelde opslag.';

  @override
  String get virtCloneNodeUnknown => 'Deze host heeft die knooppunt niet.';

  @override
  String get virtCloneLinkedTarget =>
      'Een gekoppelde kloon deelt de schijven van het sjabloon en kan dus geen opslag of knooppunt noemen.';

  @override
  String get virtBackupJobs => 'Back-uptaken';

  @override
  String get virtBackupJobsNone =>
      'Geen geplande back-uptaak. Voeg er een toe om gasten volgens schema te back-uppen.';

  @override
  String get virtBackupJobNew => 'Nieuwe taak';

  @override
  String get virtBackupJobRun => 'Nu uitvoeren';

  @override
  String get virtBackupJobRunAsk => 'Deze back-uptaak nu starten?';

  @override
  String virtBackupJobDeleteAsk(String id) {
    return 'Back-uptaak $id verwijderen? De gemaakte back-ups blijven.';
  }

  @override
  String get virtBackupJobSaved => 'Taak opgeslagen';

  @override
  String get virtBackupJobDeleted => 'Taak verwijderd';

  @override
  String get virtBackupJobStarted => 'Back-uptaak gestart';

  @override
  String get virtBackupSchedule => 'Schema';

  @override
  String get virtBackupScheduleHelp =>
      'Een subset van systemd-kalendergebeurtenissen: 02:30, mon..fri 02:30, sat 03:00, daily, hourly, */15.';

  @override
  String get virtBackupScheduleInvalid => 'Geen schema dat de host accepteert.';

  @override
  String virtBackupScheduleNext(String times) {
    return 'Volgende uitvoeringen: $times';
  }

  @override
  String get virtBackupSelection => 'Gasten';

  @override
  String get virtBackupSelectionAll => 'Alle gasten';

  @override
  String get virtBackupSelectionList => 'Geselecteerde gasten';

  @override
  String get virtBackupSelectionNone => 'Kies minstens één gast.';

  @override
  String get virtBackupMail => 'Melding';

  @override
  String get virtBackupNotesTemplate => 'Back-upnotities';

  @override
  String virtBackupNotesTemplateTip(String vars) {
    return 'De notities worden aan elke back-up van de taak toegevoegd. Vervangen worden: $vars.';
  }

  @override
  String get virtBackupPrune => 'Bewaring';

  @override
  String get virtBackupPruneTip =>
      'PVE-bewaaropties, bv. keep-last=7,keep-daily=4. Leeg: die van de opslag of het knooppunt.';

  @override
  String get virtBackupJobNode => 'Knooppunt';

  @override
  String get virtBackupJobNodeAny => 'Elk knooppunt';

  @override
  String get virtBackupEnabled => 'Ingeschakeld';

  @override
  String get virtBackupOptions => 'Opties';

  @override
  String get virtBackupProtect => 'Beschermen';

  @override
  String get virtBackupProtectTip =>
      'Een beschermde back-up wordt niet opgeruimd en kan niet worden verwijderd zolang de bescherming geldt.';

  @override
  String get virtBackupEditNotes => 'Notities';

  @override
  String get virtBackupSaveNotes => 'Opslaan';

  @override
  String get virtBackupEdited => 'Back-up bijgewerkt';

  @override
  String get virtBackupRestoreStorage => 'Herstellen naar opslag';

  @override
  String get virtBackupRestoreStorageSame => 'Zoals in de back-up';

  @override
  String get virtCloneStorageMissing =>
      'Geen opslag op dit knooppunt bevat VM-schijven.';

  @override
  String get virtBackupCompress => 'Compressie';

  @override
  String get virtBackupUnprotect => 'Bescherming opheffen';

  @override
  String get virtBackupModeStops =>
      'suspend en stop onderbreken een draaiende gast tijdens het kopiëren.';

  @override
  String get virtBackupScheduleValidate => 'Bij de host controleren';

  @override
  String virtBackupSelected(int count) {
    return '$count geselecteerd';
  }

  @override
  String get virtBackupExcludeTip =>
      'Alle gasten op het knooppunt worden meegenomen. Zet er een uit om die over te slaan.';

  @override
  String virtNetEditAsk(int count) {
    return 'Wijzigingen aan het actieve netwerk gaan pas in na een herstart. Daardoor verliezen $count verbonden VM’s tijdelijk hun netwerkverbinding.';
  }

  @override
  String get virtNetEditAskNoGuest =>
      'Wijzigingen aan het actieve netwerk gaan pas in na een herstart.';

  @override
  String get virtNetEditRestart => 'Herstarten om nu toe te passen';

  @override
  String get virtNetEditRestartNote =>
      'De VM\'s erop verliezen hun netwerk tijdens de herstart.';

  @override
  String get virtNetEditPending =>
      'De definitie bevat een wijziging die het draaiende netwerk nog niet heeft.';

  @override
  String get virtNetRestart => 'Herstarten';

  @override
  String virtNetRestartAsk(String name, int count) {
    return '$name herstarten? De VM\'s erop ($count) verliezen hun netwerk tot het terug is.';
  }

  @override
  String virtNetRestartAskNone(String name) {
    return '$name herstarten? Er zit niets op.';
  }

  @override
  String get virtNetHosts => 'Statische adressen';

  @override
  String get virtNetHostAdd => 'Adres toevoegen';

  @override
  String get virtNetHostMac => 'MAC';

  @override
  String get virtNetHostIp => 'Adres';

  @override
  String get virtNetHostName => 'Naam (optioneel)';

  @override
  String get virtNetHostEmpty =>
      'Er is geen vast IP-adres toegewezen aan een MAC-adres. Alle VM’s krijgen een adres uit het DHCP-bereik.';

  @override
  String get virtNetHostOthers =>
      'Elke andere VM krijgt er een uit het DHCP-bereik.';

  @override
  String get virtNetHostInvalid =>
      'Een MAC, adres of naam die de host zou weigeren, of dezelfde MAC twee keer.';

  @override
  String get virtNetManagementIface =>
      'Deze interface draagt het eigen adres van de host. Bewerken of toepassen zou de verbinding met de host verbreken.';

  @override
  String get virtNetManagementTip =>
      'Deze interface draagt beheerverkeer van de host of is een onderliggende interface daarvan. De app past deze niet aan.';

  @override
  String get virtNetPhysicalTip =>
      'Een fysieke interface is van de host zelf: de app bewerkt alleen bridges.';

  @override
  String get virtNetVlanAware => 'VLAN-aware';

  @override
  String get virtCiExpire => 'Wachtwoord verloopt';

  @override
  String get virtCiExpireNote =>
      'Bij de eerste aanmelding ermee moet een nieuw worden ingesteld. Alleen libvirt: PVE schrijft \"expire: false\" en heeft er geen optie voor.';

  @override
  String get virtCiSearchHint => 'lab.example dev.lab.example';

  @override
  String get virtCiSearchTip =>
      'Meerdere, gescheiden door een spatie; resolv.conf houdt de eerste paar.';

  @override
  String virtCiNicsTip(int count) {
    return '$count NIC\'s in de netwerkconfiguratie van de seed; het formulier bewerkt de eerste.';
  }

  @override
  String get virtUsbByVendor => 'Op leverancier en product';

  @override
  String get virtUsbByAddress => 'Op adres';

  @override
  String get virtUsbAddressTip =>
      'Het apparaat volgt dit adres: wat daar is aangesloten, gaat naar de VM. libvirt benoemt een USB-hostdev met bus- en apparaatnummer.';

  @override
  String virtUsbPortNote(int bus, String port) {
    return 'bus $bus · poort $port';
  }

  @override
  String get virtSbUnsupported =>
      'De firmwaredescriptors van de host hebben geen Secure Boot-firmware met ingeschreven sleutels, dus een domein ermee kan niet starten.';

  @override
  String get virtCreateSecureBoot => 'Secure Boot';

  @override
  String get virtCreateSecureBootNote =>
      'Alleen ondertekende kernels en bootloaders worden gestart.';

  @override
  String virtUsbAddressNote(int bus, int device) {
    return 'bus $bus · apparaat $device';
  }

  @override
  String get virtHwRevertPendingTitle => 'Wachtende wijzigingen verwerpen';

  @override
  String virtHwRevertPendingBody(String name) {
    return '$name wordt teruggezet op wat het draait: de definitie wordt opnieuw geschreven vanuit de draaiende, en de volgende start krijgt precies wat deze heeft. Het NVRAM-bestand en de firmware blijven zoals ze zijn.';
  }

  @override
  String virtHwRevertAllAsk(String name) {
    return 'Alle wijzigingen verwerpen die wachten op de volgende start van $name?';
  }

  @override
  String get virtBackupPlanNew => 'Nieuw plan';

  @override
  String get virtBackupPlanNewTip =>
      'Een schema dat alleen deze gast back-upt.';

  @override
  String virtBackupPlanOthers(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Back-upt ook $count andere gasten',
      one: 'Back-upt ook 1 andere gast',
      zero: 'Geen andere gast',
    );
    return '$_temp0';
  }

  @override
  String get reduceMotion => 'Beperk beweging';

  @override
  String get copyLink => 'Link kopiëren';

  @override
  String funcNeedsAgentHttps(String func) {
    return 'Voor $func is een HTTPS-verbinding met deze Monitor vereist. Je kunt ook HTTP toestaan in zowel Monitor als de app.';
  }

  @override
  String get monitorAccess => 'Toegang';

  @override
  String get monitorChangePassword => 'Wachtwoord wijzigen';

  @override
  String get monitorNewPassword => 'Nieuw wachtwoord';

  @override
  String get monitorCurrentPassword => 'Je huidige wachtwoord';

  @override
  String get monitorPasswordTooShort => 'Minstens 8 tekens';

  @override
  String get monitorPasswordMismatch => 'De wachtwoorden komen niet overeen';

  @override
  String get monitorErrReauth => 'Je wachtwoord was onjuist.';

  @override
  String get monitorPasswordNotSaved =>
      'Het wachtwoord is op Monitor gewijzigd, maar de app kon het niet opslaan. Werk het Monitor-wachtwoord bij in de instellingen van deze server.';

  @override
  String get firewall => 'Firewall';

  @override
  String get firewallLinuxOnly =>
      'Firewallbeheer ondersteunt Linux-servers met ufw of firewalld.';

  @override
  String get firewallNeedsRoot =>
      'Voor het lezen van de firewallregels is root nodig. Voer het sudo-wachtwoord in om door te gaan.';

  @override
  String get firewallIncoming => 'Inkomend';

  @override
  String get firewallOutgoing => 'Uitgaand';

  @override
  String get firewallRouted => 'Doorgestuurd';

  @override
  String get firewallDefaultPolicy => 'Standaardbeleid';

  @override
  String get firewallLogging => 'Logboek';

  @override
  String get firewallRules => 'Regels';

  @override
  String get firewallRule => 'Regel';

  @override
  String get firewallAddRule => 'Regel toevoegen';

  @override
  String get firewallAnywhere => 'Overal';

  @override
  String firewallFromFmt(String source) {
    return 'van $source';
  }

  @override
  String get firewallFrom => 'Van';

  @override
  String get firewallTo => 'Naar';

  @override
  String get firewallProtocol => 'Protocol';

  @override
  String get firewallInterface => 'Interface';

  @override
  String get firewallComment => 'Opmerking';

  @override
  String get firewallAppProfile => 'App-profiel';

  @override
  String get firewallPrepend => 'Vóór alle andere regels plaatsen';

  @override
  String get firewallIpv6Off =>
      'IPv6 staat uit (IPV6=no): v6-regels worden niet geladen.';

  @override
  String get firewallReload => 'Opnieuw laden';

  @override
  String get firewallNothingMatched =>
      'Voer een poort, een app-profiel, een adres of een interface in.';

  @override
  String get firewallInvalidPort =>
      'Ongeldige poort. Gebruik 22, 80,443 of 6000:6010.';

  @override
  String get firewallTooManyPorts =>
      'Maximaal 15 poorten; een bereik telt als twee.';

  @override
  String get firewallPortsNeedProtocol =>
      'Een poortlijst of poortbereik vereist tcp of udp.';

  @override
  String get firewallInvalidAddress =>
      'Ongeldig adres. Gebruik een IP-adres of een netwerk zoals 192.168.1.0/24.';

  @override
  String get firewallMixedIpVersions =>
      'Van en Naar moeten beide IPv4 of beide IPv6 zijn.';

  @override
  String get firewallInvalidInterface => 'Ongeldige interfacenaam.';

  @override
  String get firewallInvalidComment =>
      'De opmerking mag geen \' of regeleinden bevatten.';

  @override
  String get firewallInvalidProtocol => 'Protocol niet ondersteund.';

  @override
  String get firewallInterfaceIn => 'Inkomende interface';

  @override
  String get firewallInterfaceOut => 'Uitgaande interface';

  @override
  String get firewallSourcePort => 'Bronpoort';

  @override
  String get firewallMoreOptions => 'Meer opties';

  @override
  String get firewallNoneInstalled =>
      'ufw noch firewalld is op deze server geïnstalleerd. Installeer er een met de pakketbeheerder van het systeem, bijvoorbeeld `apt install ufw` of `dnf install firewalld`.';

  @override
  String get firewallKeepAccess => 'Eerst de poorten van deze app open houden';

  @override
  String firewallWillRefuseFmt(String access) {
    return '$access: nieuwe verbindingen van deze app worden geweigerd. De huidige verbinding blijft bestaan tot die wegvalt.';
  }

  @override
  String firewallMayRefuseFmt(String access) {
    return '$access: nieuwe verbindingen met deze app kunnen worden geweigerd, afhankelijk van het bron-IP-adres of de inkomende netwerkinterface. De app kan dit niet vooraf bepalen.';
  }

  @override
  String firewallRateLimitedFmt(String access) {
    return '$access: verbindingen worden beperkt. Een adres dat er binnen 30 seconden 6 of meer opent, wordt geweigerd, en deze app maakt mogelijk zo vaak opnieuw verbinding.';
  }

  @override
  String get firewallConflict =>
      'ufw en firewalld staan allebei aan. Beide schrijven de regels van de kernel, en wat het laatst is geladen beslist wat doorkomt.';

  @override
  String get firewallDefaultZone => 'Standaardzone';

  @override
  String get firewallZone => 'Zone';

  @override
  String get firewallTarget => 'Doel';

  @override
  String get firewallMasquerade => 'Masquerading';

  @override
  String get firewallServices => 'Services';

  @override
  String get firewallPorts => 'Poorten';

  @override
  String get firewallSources => 'Bronnen';

  @override
  String get firewallInterfaces => 'Interfaces';

  @override
  String get firewallRichRules => 'Uitgebreide regels';

  @override
  String get firewallForwardPorts => 'Doorgestuurde poorten';

  @override
  String get firewallRuntimeOnly => 'alleen runtime';

  @override
  String get firewallPermanentOnly => 'alleen permanent';

  @override
  String get firewallThisConnection => 'deze verbinding';

  @override
  String get firewallDefaultTag => 'standaard';

  @override
  String get firewallDrift =>
      'Wat nu geldt, wijkt af van wat is opgeslagen. Een reload of herstart vervangt het door de opgeslagen configuratie.';

  @override
  String firewallDriftLockoutFmt(String access) {
    return 'Na een reload of herstart wordt $access geweigerd: de opgeslagen configuratie laat het niet door.';
  }

  @override
  String get firewallSaveRuntime => 'Opslaan als permanent';

  @override
  String get firewallReloadLoses =>
      'Wijzigingen die niet als permanent zijn opgeslagen, gaan verloren.';

  @override
  String get firewallPanic =>
      'De panic-modus staat aan: elk pakket wordt verworpen.';

  @override
  String get firewallPanicOff => 'panic-modus uitzetten';

  @override
  String get firewallStoppedNote =>
      'firewalld is gestopt. Wijzigingen worden opgeslagen en gelden zodra het start.';

  @override
  String get firewallInvalidSource =>
      'Ongeldige bron. Gebruik een adres, een netwerk zoals 192.168.1.0/24, ipset:NAAM of een MAC-adres.';

  @override
  String get firewallInvalidRichRule =>
      'Een rich rule begint met \"rule\" en past op één regel.';

  @override
  String get firewallInvalidForwardPort =>
      'Gebruik port=80:proto=tcp:toport=8080, met toport, toaddr of beide.';

  @override
  String get virtCreateVmidInvalid => 'Een VMID van 100 tot 999999999.';

  @override
  String get virtCreateNodeOffline => 'Die node is niet online.';

  @override
  String get virtCreateMediaMissing =>
      'Dat installatiemedium staat niet op deze host.';

  @override
  String get virtCreateNetworkMissing =>
      'Een nieuwe gast kan dat netwerk niet gebruiken.';

  @override
  String get virtCreateNotOffered =>
      'Deze host biedt dat niet aan voor een nieuwe VM.';

  @override
  String get virtCreateSecureBootNeedsUefi => 'Secure Boot vereist UEFI.';

  @override
  String get virtGuestNotStopped => 'Sluit het eerst af.';

  @override
  String get virtGuestIsTemplate => 'Het is al een sjabloon.';

  @override
  String get virtCreateImageBigger =>
      'De image is groter dan de schijf: maak de schijf minstens even groot.';

  @override
  String get virtBackupIssueStorage =>
      'Die opslag bevat op deze node geen back-ups.';

  @override
  String get virtBackupIssueOption =>
      'Geen modus of compressie die PVE accepteert.';

  @override
  String get virtBackupIssueNodeOffline =>
      'De node van de taak is niet online.';

  @override
  String get programWaiting => 'Wacht op je actie';

  @override
  String get programWaitingPermission => 'Wacht op je toestemming';

  @override
  String get programWaitingQuestion => 'Wacht op je antwoord';

  @override
  String get programWaitingAuth => 'Wacht tot je bent aangemeld.';

  @override
  String get programStatus => 'Programmastatus';

  @override
  String get programIdle => 'Inactief';

  @override
  String get programThisShell => 'Deze shell';

  @override
  String get programProgress => 'Voortgang';

  @override
  String get programCommandRunning => 'Er wordt een opdracht uitgevoerd';

  @override
  String get programCommandSucceeded => 'De laatste opdracht is geslaagd';

  @override
  String programCommandFailed(int code) {
    return 'De laatste opdracht is beëindigd met code $code';
  }

  @override
  String get programStatusAlerts =>
      'Melden wanneer een programma je nodig heeft';

  @override
  String get programStatusAlertsTip =>
      'Voor een terminal buiten beeld: wanneer een programma meldt dat het op je wacht, is voltooid of is mislukt (OSC 7501, OSC 9;4), of wanneer een opdracht eindigt die minstens 30 seconden draaide (OSC 133).';

  @override
  String get termLineHeight => 'Regelhoogte';

  @override
  String get termLineHeightTip =>
      'De ruimte die een terminalregel inneemt, als veelvoud van de tekengrootte van 1,0 tot 2,0. Net als de tekengrootte bepaalt dit hoeveel regels er passen.';

  @override
  String get termFontTip =>
      'Zonder geselecteerd lettertypebestand gebruikt de terminal het monospace-lettertype van het systeem en daarna lettertypen met CJK- en emoji-glyphs voor wat daarin ontbreekt.';

  @override
  String get termPalette => 'Kleurenpalet';

  @override
  String get termPaletteLight => 'Licht palet';

  @override
  String get termPaletteDark => 'Donker palet';

  @override
  String get termPaletteTip =>
      'Importeer Windows Terminal-, iTerm2- of ServerBox JSON-paletten. Themapakketten (.fsbt) wijzigen de terminalkleuren niet.';

  @override
  String get termPaletteApplyBoth => 'Toepassen op licht & donker';

  @override
  String termPaletteShowAll(int count) {
    return 'Alles tonen ($count)';
  }

  @override
  String get termPaletteCollapse => 'Minder tonen';

  @override
  String get termPaletteDragHere => 'Hierheen slepen';

  @override
  String get termPaletteFileTooLarge => 'Paletbestand is te groot.';

  @override
  String termPaletteLimitReached(int max) {
    return 'Maximumaantal geïmporteerde paletten ($max) bereikt. Verwijder eerst een bestaand aangepast palet.';
  }

  @override
  String get termPaletteEmptyFile => 'Het paletbestand is leeg.';

  @override
  String get termPaletteBinaryUnsupported =>
      'Dit bestand is geen UTF-8-tekst. Binaire .itermcolors-bestanden worden niet ondersteund; exporteer als XML .itermcolors of JSON.';

  @override
  String get termPaletteUnsupportedFormat =>
      'Geen geldig ServerBox-terminalpalet, Windows Terminal-schema of iTerm2-kleurenbestand.';

  @override
  String termPaletteUnsupportedVersion(String version) {
    return 'Niet-ondersteunde paletversie ($version).';
  }

  @override
  String get termPaletteMissingLightDark =>
      'Een ServerBox-palet moet zowel een donkere als een lichte kleurenkaart bevatten.';

  @override
  String get termPaletteNoWtSchemes =>
      'Geen geldige Windows Terminal-schema’s gevonden in dit bestand.';

  @override
  String termPaletteInvalidColor(String key) {
    return 'Ontbrekende of ongeldige kleur \"$key\".';
  }

  @override
  String termPaletteUnsupportedColorSpace(String space) {
    return 'Niet-ondersteunde iTerm2-kleurruimte \"$space\". Alleen sRGB en Calibrated worden ondersteund.';
  }

  @override
  String get termFollowAppBg => 'Achtergrond van app-thema volgen';

  @override
  String get termFollowAppBgTip =>
      'Gebruik de achtergrondkleur van het app-thema in plaats van het palet wanneer beide dezelfde lichte of donkere modus gebruiken.';

  @override
  String get netSpeed => 'Netwerksnelheid';

  @override
  String get inRange => 'in periode';

  @override
  String threadsFmt(int count) {
    return '$count threads';
  }

  @override
  String get workspace => 'Werkruimte';

  @override
  String get workspaceTroubleshoot => 'Probleemoplossing';

  @override
  String workspaceNotConnected(String server) {
    return '$server is niet verbonden';
  }

  @override
  String get workspaceConnectHint =>
      'Deze server is ingesteld om niet te verbinden bij het opstarten.';

  @override
  String workspaceAllTabs(int count) {
    return 'Alle tabbladen ($count)';
  }

  @override
  String get workspaceAsleep => 'Niet verbonden';

  @override
  String workspaceClosed(String what) {
    return '$what gesloten';
  }

  @override
  String get workspaceClosePane => 'Paneel sluiten';

  @override
  String get workspaceClosePaneHint =>
      'Sluit alle tabbladen erin; kan ongedaan worden gemaakt';

  @override
  String get workspaceDropLeft => 'Links';

  @override
  String get workspaceDropRight => 'Rechts';

  @override
  String get workspaceDropTop => 'Boven';

  @override
  String get workspaceDropBottom => 'Onder';

  @override
  String get workspaceDropMerge => 'Bij dit paneel voegen';

  @override
  String get workspaceEmpty => 'Lege werkruimte';

  @override
  String get workspaceEmptyTemplate =>
      'Een lege werkruimte heeft geen indeling om op te slaan';

  @override
  String workspaceFromTemplate(String template, String server) {
    return 'Nieuwe werkruimte uit “$template” op $server';
  }

  @override
  String get workspaceHidden => 'Verborgen';

  @override
  String get workspaceMaximize => 'Maximaliseren';

  @override
  String workspaceMaximized(int pane, int hidden) {
    return 'Paneel $pane gemaximaliseerd, $hidden verborgen';
  }

  @override
  String workspaceMaximizeHint(String keys) {
    return '$keys, of dubbelklik op de tabbalk';
  }

  @override
  String get workspaceNewEmpty => 'Nieuwe lege werkruimte';

  @override
  String get workspaceNewPane => 'Nieuw paneel';

  @override
  String get workspaceNewTab => 'Nieuw tabblad';

  @override
  String get workspaceNewTabFocused => 'Nieuw tabblad · in het actieve paneel';

  @override
  String get workspaceNoMatch => 'Geen resultaten';

  @override
  String get workspaceNothingToReopen => 'Niets om opnieuw te openen';

  @override
  String workspacePane(int index) {
    return 'Paneel $index';
  }

  @override
  String get workspacePaneActions => 'Paneelacties';

  @override
  String workspacePaneCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count panelen',
      one: '1 paneel',
    );
    return '$_temp0';
  }

  @override
  String get workspacePanes => 'Panelen';

  @override
  String workspacePanesHead(String workspace) {
    return '$workspace · twee panelen worden getoond; het aangetikte krijgt de focus';
  }

  @override
  String workspacePaneTabs(int index) {
    return 'Tabbladen van paneel $index';
  }

  @override
  String workspacePickView(String server) {
    return 'Nieuw tabblad op $server · kies een weergave';
  }

  @override
  String get workspaceQuickOpen => 'Snel openen';

  @override
  String get workspaceQuickOpenHead => 'Snel openen · Enter opent het eerste';

  @override
  String get workspaceQuickOpenHint =>
      'Servers, weergaven, tabbladen of werkruimtes, bijv. db docker';

  @override
  String get workspaceRestore => 'Herstellen';

  @override
  String get workspaceSaveTemplate => 'Indeling opslaan als sjabloon';

  @override
  String get workspaceSeamTip =>
      'Sleep om het formaat te wijzigen, dubbelklik om gelijk te verdelen';

  @override
  String get workspaceSplitDown => 'Naar beneden splitsen';

  @override
  String get workspaceSplitRight => 'Naar rechts splitsen';

  @override
  String get workspaceSwitchTo => 'Overschakelen naar';

  @override
  String get workspaceSwitchWorkspace => 'Werkruimte wisselen';

  @override
  String workspaceSyncBar(int count) {
    return 'Invoer synchroniseren: getypte tekst gaat naar de $count terminals van deze werkruimte';
  }

  @override
  String get workspaceSyncOff => 'Invoer niet meer synchroniseren';

  @override
  String get workspaceSyncOn => 'Invoer naar alle terminals synchroniseren';

  @override
  String get workspaceSyncOnToast =>
      'Invoersynchronisatie aan: typen in een terminal gaat naar alle terminals van deze werkruimte';

  @override
  String get workspaceSyncOffToast => 'Invoersynchronisatie uit';

  @override
  String workspaceTemplateOf(String workspace) {
    return 'Indeling van $workspace';
  }

  @override
  String workspaceTemplateSaved(String name) {
    return 'Sjabloon “$name” opgeslagen';
  }

  @override
  String get workspaceTemplatesHead =>
      'Indelingssjablonen · nieuwe werkruimte op de server van het actieve paneel';

  @override
  String get workspaceMoveTo => 'Naar werkruimte verplaatsen';

  @override
  String workspaceMoved(String server, String workspace) {
    return 'Terminal $server verplaatst naar “$workspace”, nog steeds verbonden';
  }

  @override
  String get workspaceNew => 'Nieuwe werkruimte';

  @override
  String get workspaceIntoFocused => 'In het actieve paneel';

  @override
  String get keybindings => 'Sneltoetsen';

  @override
  String get kbSearchHint => 'Zoek opdrachten, toetsen of bereiken';

  @override
  String get kbOnlyModified => 'Alleen gewijzigd';

  @override
  String get kbResetAll => 'Alles terugzetten naar standaard';

  @override
  String get kbResetAllAsk =>
      'Alle sneltoetsen op dit platform terugzetten naar standaard?';

  @override
  String get kbResetDone => 'Standaardsneltoetsen hersteld';

  @override
  String get kbResetOne => 'Terugzetten naar standaard';

  @override
  String get kbUnassigned => 'Niet toegewezen';

  @override
  String get kbFixed => 'Vast';

  @override
  String get kbModified => 'Gewijzigd';

  @override
  String get kbDefault => 'Standaard';

  @override
  String get kbFixedHint => 'Deze toetsen kunnen niet worden gewijzigd';

  @override
  String get kbNote =>
      'Een terminal in een werkruimte laat de combinaties van de werkruimte en de globale combinaties aan de app over; de andere combinaties hier bereiken de shell. Opdrachten met verschillende bereiken kunnen dezelfde combinatie delen.';

  @override
  String kbCurrent(String keys, String scope) {
    return 'Huidig: $keys · Bereik: $scope';
  }

  @override
  String get kbPress => 'Druk op een toetscombinatie';

  @override
  String get kbRecordHint =>
      'Enter om te bevestigen, Esc om te annuleren. Als de focus wegvalt, tik op het vak hierboven en druk opnieuw.';

  @override
  String kbConflict(String name, String scope) {
    return 'Conflict met “$name” ($scope)';
  }

  @override
  String get kbConflictNote =>
      'Bij bevestigen wordt deze combinatie van de conflicterende opdracht verwijderd.';

  @override
  String get kbRemove => 'Sneltoets verwijderen';

  @override
  String kbChanged(String name, String keys) {
    return '“$name” is nu $keys';
  }

  @override
  String get kbScopeGlobal => 'Globaal';

  @override
  String get kbScopeSettings => 'Instellingenpagina';

  @override
  String get kbScopeServerTab => 'Servertabblad';

  @override
  String get kbWsSplitRight => 'Werkruimte: naar rechts splitsen';

  @override
  String get kbWsSplitDown => 'Werkruimte: naar beneden splitsen';

  @override
  String get kbWsFocusLeft => 'Werkruimte: focus op het linkerpaneel';

  @override
  String get kbWsFocusRight => 'Werkruimte: focus op het rechterpaneel';

  @override
  String get kbWsFocusUp => 'Werkruimte: focus op het paneel erboven';

  @override
  String get kbWsFocusDown => 'Werkruimte: focus op het paneel eronder';

  @override
  String get kbWsNewTab => 'Werkruimte: nieuw tabblad';

  @override
  String get kbWsCloseTab => 'Werkruimte: tabblad sluiten';

  @override
  String get kbWsNextTab => 'Werkruimte: volgend tabblad';

  @override
  String get kbWsPrevTab => 'Werkruimte: vorig tabblad';

  @override
  String get kbWsTabs => 'Werkruimte: tabbladen van het actieve paneel';

  @override
  String get kbWsReopenTab => 'Werkruimte: gesloten tabblad heropenen';

  @override
  String get kbWsMaximize => 'Werkruimte: paneel maximaliseren of herstellen';

  @override
  String get kbWsSync =>
      'Werkruimte: invoer naar alle terminals synchroniseren';

  @override
  String get kbWsQuickOpen => 'Werkruimte: snel openen';

  @override
  String get kbWsSwitcher => 'Werkruimte: werkruimte wisselen';

  @override
  String get kbHomeTab => 'Start: naar tabblad 1–9';

  @override
  String get kbAppSettings => 'Instellingen openen';

  @override
  String get kbSettingsSearch => 'Instellingen: zoeken';

  @override
  String get kbServerPrev => 'Servers: vorige server';

  @override
  String get kbServerNext => 'Servers: volgende server';

  @override
  String get kbServerList => 'Servers: serverlijst';

  @override
  String get kbServerClose => 'Servers: details sluiten';

  @override
  String get storageTitle => 'Opslag';

  @override
  String get storageLinuxOnly =>
      'Opslagbeheer ondersteunt momenteel Linux-servers.';

  @override
  String get storageDisks => 'Schijven';

  @override
  String get storageRaid => 'RAID-array';

  @override
  String get storagePools => 'ZFS-pools';

  @override
  String get storageNoFilesystem => 'Geen bestandssysteem';

  @override
  String storageUsage(Object total, Object used) {
    return '$used van $total';
  }

  @override
  String storageFree(Object size) {
    return '$size vrij';
  }

  @override
  String get storageBusyMounted => 'In gebruik';

  @override
  String get storageBusySwap => 'Wisselgeheugen';

  @override
  String get storageBusyRaid => 'In een RAID-array';

  @override
  String get storageBusyPool => 'In een pool';

  @override
  String get storageBusyVolume => 'Bevat een volume';

  @override
  String get storageBusyReadOnly => 'Alleen-lezen';

  @override
  String get storageBusySystem => 'Systeempartitie';

  @override
  String get storageSystemMount =>
      'Het systeem gebruikt dit koppelpunt; het blijft gekoppeld.';

  @override
  String get storageNotMounted => 'Daar is niets meer aangekoppeld.';

  @override
  String get storageMount => 'Koppelen';

  @override
  String get storageUnmount => 'Ontkoppelen';

  @override
  String get storageFormat => 'Formatteren';

  @override
  String get storageInitialize => 'Initialiseren';

  @override
  String get storageSmartTest => 'SMART-test';

  @override
  String get storageFilesystem => 'Bestandssysteem';

  @override
  String get storageLabel => 'Volumelabel';

  @override
  String get storageMountpoint => 'Koppelpunt';

  @override
  String get storageMountPersist =>
      'Bij elke start opnieuw koppelen (/etc/fstab)';

  @override
  String get storageMountOwn =>
      'ServerBox hier laten schrijven (voor back-ups)';

  @override
  String get storageName => 'Naam';

  @override
  String get storageLevel => 'Niveau';

  @override
  String get storageLayout => 'Indeling';

  @override
  String storagePickDevices(Object count) {
    return 'Kies ten minste $count apparaten. De inhoud gaat verloren.';
  }

  @override
  String get storageCreateRaid => 'RAID-array maken';

  @override
  String storageCreateRaidBody(Object devices, Object level, Object name) {
    return 'Maakt /dev/$name (RAID $level) van $devices. Alle gegevens erop gaan verloren.';
  }

  @override
  String get storageCreatePool => 'Pool maken';

  @override
  String storageCreatePoolBody(Object devices, Object layout, Object name) {
    return 'Maakt pool $name ($layout) van $devices. Alle gegevens erop gaan verloren.';
  }

  @override
  String storageFormatBody(Object device) {
    return 'Maakt een nieuw bestandssysteem op $device. Alle gegevens gaan verloren.';
  }

  @override
  String storageInitializeBody(Object device) {
    return 'Wist $device en maakt één partitie voor de hele schijf. Alle gegevens gaan verloren.';
  }

  @override
  String storageMountBody(Object device, Object mountpoint) {
    return 'Koppelt $device aan $mountpoint.';
  }

  @override
  String storageUnmountBody(Object mountpoint) {
    return 'Ontkoppelt $mountpoint en stopt het koppelen bij het starten.';
  }

  @override
  String storageSmartTestBody(Object device) {
    return 'Start een korte zelftest op $device. Dit duurt enkele minuten; de voortgang en het resultaat verschijnen hier.';
  }

  @override
  String get storageAddMember => 'Schijf toevoegen';

  @override
  String storageAddMemberBody(Object array, Object device) {
    return 'Voegt $device toe aan /dev/$array: het vervangt een defect lid of wacht als reserve. De inhoud gaat verloren.';
  }

  @override
  String get storageRemoveMember => 'Verwijderen';

  @override
  String storageRemoveMemberBody(Object array, Object device) {
    return 'Markeert $device als defect en haalt het uit /dev/$array. De array blijft draaien; als het een actief lid was, is de array gedegradeerd.';
  }

  @override
  String get storageDeleteRaid => 'RAID-array verwijderen';

  @override
  String storageDeleteRaidBody(Object array) {
    return 'Stopt /dev/$array en wist de RAID-signaturen van de leden. De gegevens gaan verloren.';
  }

  @override
  String get storageDestroyPool => 'Pool vernietigen';

  @override
  String storageDestroyPoolBody(Object name) {
    return 'Vernietigt pool $name en alles erin.';
  }

  @override
  String get storageScrub => 'Controleren en herstellen';

  @override
  String storageScrubBody(Object name) {
    return 'Leest pool $name volledig uit en herstelt wat mogelijk is. Dit gebeurt op de achtergrond.';
  }

  @override
  String get storageState => 'Status';

  @override
  String get storageHealthy => 'Gezond';

  @override
  String get storageDegraded => 'Gedegradeerd';

  @override
  String storageSync(Object action) {
    return 'Synchronisatie ($action)';
  }

  @override
  String get storageFaulty => 'Defect';

  @override
  String get storageSpare => 'Reserve';

  @override
  String get storageActive => 'Actief';

  @override
  String get storageScan => 'Laatste scan';

  @override
  String storageErrors(Object count) {
    return '$count fouten';
  }

  @override
  String get storageNoDisks => 'Geen schijven';

  @override
  String get storageNoArrays => 'Geen arrays';

  @override
  String get storageNoPools => 'Geen pools';

  @override
  String get storageNoMdadm =>
      'mdadm is niet geïnstalleerd: arrays kunnen hier niet worden gemaakt of gewijzigd.';

  @override
  String get storageNoZfs => 'ZFS (zfsutils) is niet geïnstalleerd.';

  @override
  String storageTypeToConfirm(Object word) {
    return 'Typ $word om te bevestigen';
  }

  @override
  String get storageConfirmationMismatch =>
      'De bevestigingstekst komt niet overeen.';

  @override
  String storageInUse(Object device) {
    return '$device is in gebruik.';
  }

  @override
  String get storageHealthRead => 'Schijfstatus lezen';

  @override
  String get storageHealthWearing => 'Slijtage';

  @override
  String get storageHealthFailing => 'Defect';

  @override
  String get storageHealthAsleep => 'In slaapstand';

  @override
  String get storageHealthUnsupported => 'Geen SMART';

  @override
  String storageTemperature(Object value) {
    return '$value °C';
  }

  @override
  String storagePowerOn(Object hours) {
    return '$hours uur ingeschakeld';
  }

  @override
  String storageBadSectors(Object count) {
    return '$count slechte sectoren';
  }

  @override
  String storageTesting(Object percent) {
    return 'Zelftest: nog $percent%';
  }

  @override
  String get storageGrowPartition => 'Partitie vergroten';

  @override
  String storageGrowPartitionBody(Object device) {
    return 'Vergroot $device in de vrije ruimte erachter. Vergroot daarna het bestandssysteem.';
  }

  @override
  String get storageEncrypt => 'Versleutelen (LUKS)';

  @override
  String get storagePassphrase => 'Wachtwoordzin';

  @override
  String get storagePassphraseAgain => 'Nogmaals invoeren';

  @override
  String get storagePassphraseHint =>
      'Minstens 8 tekens. Zonder deze zin zijn de gegevens onleesbaar: bewaar hem veilig.';

  @override
  String get storageInvalidPassphrase =>
      'De wachtwoordzin moet 8 tot 512 tekens bevatten op één regel.';

  @override
  String get storagePassphrasesDiffer =>
      'De wachtwoordzinnen komen niet overeen.';

  @override
  String get storageEncrypted => 'Versleuteld';

  @override
  String get storageLocked => 'Vergrendeld';

  @override
  String get storageUnlock => 'Ontgrendelen';

  @override
  String storageUnlockBody(Object device) {
    return 'Opent $device met de wachtwoordzin.';
  }

  @override
  String get storageLock => 'Vergrendelen';

  @override
  String storageLockBody(Object device) {
    return 'Sluit $device. Koppel het bestandssysteem eerst af.';
  }

  @override
  String get storageReplace => 'Vervangen';

  @override
  String storageReplaceBody(Object name, Object old, Object replacement) {
    return 'Vervangt $old in pool $name door $replacement. De pool kopieert de gegevens; de inhoud van $replacement gaat verloren.';
  }

  @override
  String get storageAttach => 'Spiegelen';

  @override
  String storageAttachBody(Object existing, Object replacement) {
    return 'Spiegelt $existing naar $replacement. De inhoud van $replacement gaat verloren.';
  }

  @override
  String get storageAddSpare => 'Reserve toevoegen';

  @override
  String storageAddSpareBody(Object devices, Object name) {
    return 'Voegt $devices als reserve toe aan pool $name. De inhoud gaat verloren.';
  }

  @override
  String get storageRemoveDevice => 'Verwijderen';

  @override
  String storageRemoveDeviceBody(Object device, Object name) {
    return 'Haalt $device uit pool $name.';
  }

  @override
  String get storageOnline => 'Online brengen';

  @override
  String storageOnlineBody(Object device, Object name) {
    return 'Voegt $device weer toe aan pool $name en vergroot deze tot de hele schijf.';
  }

  @override
  String get storageDetails => 'Details';

  @override
  String get storageAttributes => 'Kenmerken';

  @override
  String get storageAttrValue => 'Waarde';

  @override
  String get storageAttrWorst => 'Slechtste';

  @override
  String get storageAttrThresh => 'Drempel';

  @override
  String get storageSelfTests => 'Zelftests';

  @override
  String get storageTestShort => 'Kort';

  @override
  String get storageTestLong => 'Lang';

  @override
  String get storageTestPassed => 'Geslaagd';

  @override
  String get storageTestFailed => 'Mislukt';

  @override
  String get storageTestAborted => 'Gestopt';

  @override
  String storageAtHours(Object hours) {
    return 'na $hours u';
  }

  @override
  String get storageNothingToShow => 'Niets om weer te geven';

  @override
  String get storageLongTest => 'Lange test';

  @override
  String storageSmartLongTestBody(Object device) {
    return 'Start een lange zelftest op $device. De hele schijf wordt gelezen; een grote schijf kan uren duren.';
  }

  @override
  String get storageMountedInside => 'Koppel eerst het bestandssysteem af.';

  @override
  String get storageNotRemovable =>
      'Alleen reserve- of cacheapparaten kunnen hier worden verwijderd.';

  @override
  String get storageNotGrowable =>
      'Dit apparaat kan hier niet worden vergroot.';

  @override
  String get storageOverlapping => 'Kies apparaten die elkaar niet overlappen.';

  @override
  String get storageInvalidDevice =>
      'Het apparaat is ongeldig of niet meer beschikbaar.';

  @override
  String get storageInvalidMountpoint => 'Het koppelpunt is ongeldig.';

  @override
  String get storageInvalidName => 'De naam is ongeldig.';

  @override
  String get storageInvalidFilesystem =>
      'Het bestandssysteem wordt niet ondersteund.';

  @override
  String get storageInvalidLabel => 'Het label is ongeldig.';

  @override
  String get storageInvalidLevel =>
      'Het RAID-niveau of de poolindeling is ongeldig.';

  @override
  String get storageTooFewDevices =>
      'Er zijn niet genoeg geldige apparaten geselecteerd.';

  @override
  String get storageKeyRequired => 'Een wachtwoordzin is vereist.';

  @override
  String get storageExpand => 'Uitbreiden';

  @override
  String storageExpandBody(Object device) {
    return 'Vergroot het bestandssysteem op $device tot de volledige apparaatgrootte. Het blijft gekoppeld.';
  }

  @override
  String get storageGrowRaid => 'Vergroten';

  @override
  String storageGrowRaidBody(Object array, Object device) {
    return 'Voegt $device als extra actief lid toe aan /dev/$array. RAID 1 krijgt een extra spiegel; RAID 5 en 6 krijgen meer ruimte zodra de herindeling klaar is. Dat kan uren duren. Breid daarna het bestandssysteem uit. De inhoud van $device gaat verloren.';
  }

  @override
  String get storageAddToPool => 'Schijven toevoegen';

  @override
  String storageAddToPoolBody(Object devices, Object layout, Object name) {
    return 'Voegt $devices met indeling $layout toe aan pool $name voor meer ruimte. Ze kunnen niet meer worden verwijderd en de inhoud gaat verloren.';
  }

  @override
  String get sharingTitle => 'Gedeelde mappen';

  @override
  String get sharingSmb => 'SMB';

  @override
  String get sharingNfs => 'NFS';

  @override
  String get sharingService => 'Service';

  @override
  String get sharingRunning => 'Actief';

  @override
  String get sharingStopped => 'Gestopt';

  @override
  String get sharingNfsServer => 'NFS-server';

  @override
  String get sharingNoSamba =>
      'Samba is niet geïnstalleerd. Windows, macOS en Linux kunnen SMB-mappen openen.';

  @override
  String get sharingNoNfs =>
      'De NFS-server is niet geïnstalleerd. Linux en macOS kunnen NFS-exports koppelen.';

  @override
  String get sharingInstallSamba => 'Samba installeren';

  @override
  String get sharingInstallSambaBody =>
      'Installeert Samba met de pakketbeheerder van de machine.';

  @override
  String get sharingInstallNfs => 'NFS-server installeren';

  @override
  String get sharingInstallNfsBody =>
      'Installeert de NFS-server met de pakketbeheerder van de machine.';

  @override
  String get sharingAddShare => 'Gedeelde map toevoegen';

  @override
  String get sharingAddExport => 'Export toevoegen';

  @override
  String get sharingEdit => 'Bewerken';

  @override
  String get sharingRemove => 'Verwijderen';

  @override
  String get sharingSave => 'Opslaan';

  @override
  String sharingSaveSmbBody(Object name, Object path) {
    return 'Deelt $path via SMB als $name en laadt Samba daarna opnieuw.';
  }

  @override
  String sharingSaveNfsBody(Object path) {
    return 'Exporteert $path via NFS en laadt de exports daarna opnieuw.';
  }

  @override
  String sharingRemoveSmbBody(Object name) {
    return 'Stopt het delen van $name. De map en bestanden blijven behouden.';
  }

  @override
  String sharingRemoveNfsBody(Object path) {
    return 'Stopt het exporteren van $path. De map en bestanden blijven behouden.';
  }

  @override
  String get sharingElsewhere => 'Buiten ServerBox instellen';

  @override
  String get sharingNoShares => 'Geen SMB-mappen';

  @override
  String get sharingNoExports => 'Geen NFS-exports';

  @override
  String get sharingReadOnly => 'Alleen lezen';

  @override
  String get sharingReadWrite => 'Lezen en schrijven';

  @override
  String get sharingGuest => 'Gasten';

  @override
  String get sharingGuestLabel =>
      'Iedereen op het netwerk zonder account toegang geven';

  @override
  String get sharingUsersHint =>
      'Toegestane accounts (niets aangevinkt: alle accounts met een SMB-wachtwoord):';

  @override
  String get sharingFolder => 'Map';

  @override
  String get sharingFolderHint =>
      'Een map op de server, bijvoorbeeld een schijf die in Opslag is gekoppeld.';

  @override
  String get sharingComment => 'Beschrijving';

  @override
  String get sharingPasswords => 'SMB-wachtwoorden';

  @override
  String get sharingPasswordsBody =>
      'Samba beheert eigen wachtwoorden: stel er een in voor elk account dat verbinding maakt.';

  @override
  String get sharingSetPassword => 'Wachtwoord instellen';

  @override
  String get sharingNewPassword => 'Nieuw SMB-wachtwoord';

  @override
  String get sharingNewPasswordAgain => 'Nogmaals invoeren';

  @override
  String get sharingPasswordsDiffer => 'De wachtwoorden zijn verschillend.';

  @override
  String get sharingClientsHint =>
      'Wie mag koppelen: * voor iedereen, een host, adres of netwerk zoals 192.168.1.0/24.';

  @override
  String get sharingClient => 'Client';

  @override
  String get sharingAddClient => 'Client toevoegen';

  @override
  String get sharingSquashRoot => 'root wordt nobody';

  @override
  String get sharingSquashAll => 'Iedereen wordt nobody';

  @override
  String get sharingSquashNone => 'root blijft root';

  @override
  String sharingNotAFolder(Object path) {
    return '$path is geen map op de server.';
  }

  @override
  String sharingRefused(Object detail) {
    return 'De configuratie is geweigerd en de vorige is teruggezet: $detail';
  }

  @override
  String get sharingDuplicate =>
      'Een andere gedeelde map gebruikt deze naam of map al.';

  @override
  String get sharingInvalidName =>
      'Een naam mag letters, cijfers en _ . - bevatten (maximaal 32 tekens).';

  @override
  String get sharingInvalidPath =>
      'De map moet een absoluut pad zijn zonder aanhalingstekens, backslashes of ..';

  @override
  String get sharingInvalidClient =>
      'Een client is *, een host, een adres of een netwerk.';

  @override
  String get sharingInvalidPassword =>
      'Dit wachtwoord kan niet worden gebruikt.';

  @override
  String get sharingTimeMachineOption => 'Time Machine-reservekopieën (Mac)';

  @override
  String get sharingRecycleOption =>
      'Verwijderde bestanden bewaren in .recycle';

  @override
  String get sharingTimeMachine => 'Time Machine';

  @override
  String get sharingRecycle => 'Prullenbak';

  @override
  String get sharingConnectedNow => 'Nu verbonden';

  @override
  String get sharingNobodyConnected => 'Niemand is verbonden';

  @override
  String get sharingShowConnections => 'Verbindingen tonen';

  @override
  String get sharingShowConnectionsBody => 'Leest als root wie verbonden is.';

  @override
  String get sharingConnectionsLinuxOnly =>
      'Deelbeheer ondersteunt momenteel Linux-servers.';

  @override
  String get agentThisDevice => 'Dit apparaat';

  @override
  String get agentSource => 'Bron';

  @override
  String agentDeleteRemoteTip(String server) {
    return 'De taak wordt verwijderd op $server.';
  }

  @override
  String get agentPlan => 'Planning';

  @override
  String get agentRemoteGone => 'Deze taak staat niet meer op de server.';

  @override
  String agentRemoteReplyHint(String server) {
    return 'Antwoorden op de taak op $server';
  }

  @override
  String agentRemoteStatus(String server, String status) {
    String _temp0 = intl.Intl.selectLogic(status, {
      'queued': 'In wachtrij',
      'running': 'Wordt uitgevoerd',
      'waiting': 'Wacht op je reactie',
      'done': 'Voltooid',
      'failed': 'Mislukt',
      'cancelled': 'Gestopt',
      'other': '',
    });
    return '$server · $_temp0';
  }

  @override
  String agentRemoteAlways(String rule) {
    return '$rule altijd toestaan';
  }

  @override
  String agentRemoteTypeToRun(String name) {
    return 'Typ $name om uit te voeren';
  }

  @override
  String get agentRemoteRunAnyway => 'Toch uitvoeren';

  @override
  String agentRemoteSudoFor(String user) {
    return 'Wachtwoord van $user';
  }

  @override
  String get agentRemoteSudoWrong => 'Onjuist wachtwoord';

  @override
  String get agentRemoteSudoRemember => '15 minuten onthouden';

  @override
  String agentNewOn(String place) {
    return 'Nieuw gesprek: $place';
  }

  @override
  String agentRemoteNewHint(String server) {
    return 'Stel de agent op $server een vraag of geef hem een taak.';
  }

  @override
  String get agentModeBypassWarn =>
      'Alles toestaan: verwijderen, opnieuw starten en configuratiewijzigingen worden zonder bevestiging uitgevoerd.';

  @override
  String get webApps => 'Webapps';

  @override
  String get webAppUnhealthy => 'Ongezond';

  @override
  String get webAppDown => 'Uitgevallen';

  @override
  String get webAppInstalling => 'Wordt geïnstalleerd';

  @override
  String get webAppsEmpty =>
      'Nog geen webapps. Installeer ze via de App Store van het Monitor-paneel.';

  @override
  String get deskAppOpensInPanel => 'Opent in het paneel';

  @override
  String get webAppVersion => 'Versie';

  @override
  String get webAppHomepage => 'Website';

  @override
  String webAppUpdate(String version) {
    return 'Versie $version is beschikbaar. Werk deze bij via het Monitor-paneel.';
  }

  @override
  String noticeStackDown(String app) {
    return '$app is gestopt';
  }

  @override
  String noticeStackDownBody(String services) {
    return 'Niet actief: $services.';
  }

  @override
  String get noticeStackDownBodyEmpty => 'Er draait geen container.';

  @override
  String noticeStackUnhealthy(String app) {
    return '$app werkt niet goed';
  }

  @override
  String noticeStackUnhealthyBody(String services) {
    return 'Gezondheidscontrole mislukt: $services.';
  }

  @override
  String noticeStackBack(String app) {
    return '$app draait weer';
  }

  @override
  String get noticeStackBackBody => 'Alle containers zijn actief.';

  @override
  String noticeStackUpdate(String app) {
    return 'Er is een update voor $app';
  }

  @override
  String noticeStackUpdateBody(String project, String version, String current) {
    return '$project $version kan worden geïnstalleerd (huidig: $current).';
  }

  @override
  String noticeStorageArrayDegraded(String array) {
    return '/dev/$array is gedegradeerd';
  }

  @override
  String get noticeStorageArrayDegradedBody =>
      'Een lid is defect of ontbreekt; de array werkt zonder redundantie.';

  @override
  String noticeStorageArrayBack(String array) {
    return '/dev/$array is weer gezond';
  }

  @override
  String get noticeStorageArrayBackBody => 'Alle leden werken.';

  @override
  String noticeStoragePoolUnhealthy(String pool, String health) {
    return 'Opslagpool $pool is $health';
  }

  @override
  String get noticeStoragePoolUnhealthyBody =>
      'Open Opslag om te zien om welk apparaat het gaat.';

  @override
  String noticeStoragePoolBack(String pool) {
    return 'Pool $pool is weer online';
  }

  @override
  String get noticeStoragePoolBackBody => 'Alle apparaten werken.';

  @override
  String noticeStorageDiskFailing(String device) {
    return '$device is defect';
  }

  @override
  String get noticeStorageDiskFailingBody =>
      'De SMART-controle of zelftest is mislukt: kopieer de inhoud ergens anders heen en vervang de schijf.';

  @override
  String noticeStorageDiskSectors(String device, int count) {
    return '$device heeft $count slechte sectoren';
  }

  @override
  String noticeStorageDiskSectorsBody(int was) {
    return 'Eerder waren dat er $was. Een schijf met steeds meer slechte sectoren valt vaak snel uit.';
  }

  @override
  String noticeStorageMaintenanceFailed(String task) {
    return 'Opslagonderhoud is niet uitgevoerd: $task';
  }

  @override
  String get storageTaskScrub => 'Pools opschonen en arrays controleren';

  @override
  String get storageTaskSmartShort => 'Korte SMART-test';

  @override
  String get storageTaskSmartLong => 'Lange SMART-test';

  @override
  String get storageNeedsSudo =>
      'sudo vroeg om een wachtwoord: voer de Monitor uit als root of sta de bovenstaande opdrachten toe.';

  @override
  String get monitorTab => 'Monitor';

  @override
  String get monitorOverview => 'Overzicht';

  @override
  String get monitorNotices => 'Meldingen';

  @override
  String get monitorAudit => 'Auditlogboek';

  @override
  String get monitorLive => 'Sessies en apparaten';

  @override
  String get monitorNoAgents =>
      'Nog geen server wordt via een Monitor bereikt.';

  @override
  String get monitorNotOffered =>
      'Deze Monitorversie biedt dit niet. Werk de Monitor bij.';

  @override
  String get monitorAlertsNotOffered =>
      'Deze Monitorversie meldt geen waarschuwingen.';

  @override
  String get monitorAlertsNone => 'Geen regel slaat aan.';

  @override
  String monitorFiringFor(String duration) {
    return 'al $duration actief';
  }

  @override
  String monitorAgentUpdate(String version) {
    return '$version beschikbaar';
  }

  @override
  String monitorUnread(int count) {
    return '$count ongelezen';
  }

  @override
  String monitorAppsUnwell(int count) {
    return 'Apps met problemen: $count';
  }

  @override
  String monitorAppsUpdates(int count) {
    return 'App-updates: $count';
  }

  @override
  String get monitorUpdatesOnly => 'Alleen updates';

  @override
  String get monitorNoUpdates => 'Geen app heeft een update.';

  @override
  String get monitorNoticesEmpty => 'Geen meldingen.';

  @override
  String get monitorMarkAllRead => 'Alles als gelezen markeren';

  @override
  String get monitorAuditExec => 'Opdrachten';

  @override
  String get monitorAuditMachine => 'Machinebeheer';

  @override
  String get monitorAuditListen => 'Luisterende poorten';

  @override
  String get monitorAuditTicket => 'Verbindingstickets';

  @override
  String get monitorAuditPush => 'Meldingskanalen';

  @override
  String get monitorAuditAdmin => 'Account';

  @override
  String get monitorAuditDenied => 'Geweigerd';

  @override
  String get monitorLoadMore => 'Meer laden';

  @override
  String get monitorLiveSessions => 'Terminalsessies';

  @override
  String get monitorLiveConnections => 'Verbindingen';

  @override
  String get monitorLiveWatchTokens => 'Horloge- en widgettokens';

  @override
  String get monitorLiveDevices => 'Aangemelde apparaten';

  @override
  String get monitorLiveDevicesTip =>
      'Een vergeten apparaat telt bij de volgende aanmelding mee voor de accountbrede limiet op mislukte pogingen. Het wordt niet afgemeld: een apparaat met het wachtwoord meldt zich opnieuw aan. Wijzig het wachtwoord om een apparaat buiten te houden.';

  @override
  String get monitorLiveAttached => 'Gekoppeld';

  @override
  String get monitorLiveDetached => 'Losgekoppeld';

  @override
  String get monitorLiveEnd => 'Beëindigen';

  @override
  String get monitorLiveRevoke => 'Intrekken';

  @override
  String get monitorLiveForget => 'Vergeten';

  @override
  String monitorLiveEndSessionConfirm(String name) {
    return 'Terminalsessie \"$name\" beëindigen? Wat erin draait, stopt.';
  }

  @override
  String monitorLiveEndConnectionConfirm(String name) {
    return 'Verbinding met $name beëindigen?';
  }

  @override
  String monitorLiveRevokeConfirm(String name) {
    return 'Token van $name intrekken? Het wordt niet meer bijgewerkt tot het opnieuw is ingesteld.';
  }

  @override
  String monitorLiveForgetConfirm(String name) {
    return '$name vergeten?';
  }

  @override
  String monitorLiveExpires(String time) {
    return 'Verloopt $time';
  }

  @override
  String get monitorLiveStream => 'Doorgegeven verbinding';

  @override
  String get monitorLiveAccepted => 'Doorgestuurde verbinding';

  @override
  String get monitorLiveConsole => 'Console';

  @override
  String monitorAgentsCount(int count) {
    return '$count Monitors';
  }

  @override
  String get monitorStatOnline => 'Online';

  @override
  String get monitorStatFiring => 'Actieve waarschuwingen';

  @override
  String get monitorStatUnread => 'Ongelezen';

  @override
  String get monitorStatUpdates => 'App-updates';

  @override
  String get monitorAuditEmpty => 'Geen vermelding komt overeen.';

  @override
  String get monitorLiveNoSessions => 'Er is geen terminalsessie open.';

  @override
  String get monitorLiveNoConnections => 'Er wordt niets doorgestuurd.';

  @override
  String get monitorLiveNoTokens => 'Er is geen horloge of widget gekoppeld.';

  @override
  String get monitorLiveNoDevices => 'Er heeft zich geen apparaat aangemeld.';

  @override
  String get monitorUpdateAgent => 'Monitor bijwerken';

  @override
  String get monitorAgentTooOldTip =>
      'Het Monitor-tabblad beschrijft hoe u hem bijwerkt.';

  @override
  String get monitorAgentTooOldBody =>
      'Deze Monitor is van vóór het ene wachtwoord; de app kan niet aanmelden. Na de update is het wachtwoord dat van het oudste beheerdersaccount.';

  @override
  String monitorAgentOutdatedBody(String latest, String running) {
    return '$latest is uit; deze Monitor draait $running.';
  }

  @override
  String get monitorUpdateRunHint =>
      'Voer dit op de server uit, met het account waarmee de Monitor is geïnstalleerd:';

  @override
  String get monitorUpdateSshHint =>
      'De terminal voert het uit. Is de Monitor systeembreed geïnstalleerd en loopt de terminal via SSH, dan vraagt sudo daar om het wachtwoord.';

  @override
  String get monitorUpdateNoSsh =>
      'De app kan op deze server geen terminal openen: voer het daar zelf uit.';

  @override
  String get monitorUpdateDocker =>
      'In Docker? Haal de nieuwe image op en maak de container opnieuw aan.';

  @override
  String get monitorUpdateAfter =>
      'Ververs na de herstart het Monitor-tabblad.';

  @override
  String get monitorUpdateInTerminal => 'In een terminal uitvoeren';

  @override
  String get monitorHowToUpdate => 'Zo werkt u bij';

  @override
  String get monitorUpdateNix =>
      'Geïnstalleerd met de NixOS-module: werk hem bij via je systeemconfiguratie en bouw opnieuw.';

  @override
  String get noticeAgentUpdate => 'Er is een update voor de Monitor';

  @override
  String get monitorUpdateLegacyUser => 'Accountnaam';

  @override
  String get monitorUpdateLegacyHint =>
      'Deze Monitor meldt zich nog aan met een accountnaam en wachtwoord: de naam die deze app eerder gebruikte (vaak admin) en het opgeslagen wachtwoord.';

  @override
  String get monitorUpdateNow => 'Nu bijwerken';

  @override
  String get monitorUpdating => 'Bijwerken…';

  @override
  String get monitorUpdateRestarting =>
      'De Monitor herstart; de verbinding is binnen enkele seconden terug…';

  @override
  String monitorUpdateDone(String version) {
    return 'Bijgewerkt: de Monitor draait $version.';
  }

  @override
  String get monitorUpdateFailed =>
      'Het bijwerken is mislukt. De uitvoer staat hierboven.';

  @override
  String get monitorUpdateAgentHint =>
      'De Monitor voert het installatiescript los van zichzelf uit, dus zijn herstart stopt de update niet. De verbinding valt intussen enkele seconden weg; dit venster volgt de update door de herstart heen.';

  @override
  String get monitorUpdateSudoPassword => 'sudo-wachtwoord';

  @override
  String get monitorUpdateSudoHint =>
      'Het installatiescript heeft hier root nodig (een OpenRC-service). Het wachtwoord wordt één keer gebruikt en niet opgeslagen.';

  @override
  String get monitorUpdateSudoRefused =>
      'sudo accepteerde dit wachtwoord niet.';

  @override
  String get monitorUpdateNoAnswer =>
      'De Monitor is niet teruggekomen. Controleer hem op de server.';

  @override
  String get keyArrowDown => 'Pijl omlaag';

  @override
  String get keyArrowLeft => 'Pijl links';

  @override
  String get keyArrowRight => 'Pijl rechts';

  @override
  String get keyArrowUp => 'Pijl omhoog';

  @override
  String get keyControl => 'Control';

  @override
  String get keyEscape => 'Escape-toets';

  @override
  String get keyPageDown => 'Pagina omlaag';

  @override
  String get keyPageUp => 'Pagina omhoog';

  @override
  String get termTextView => 'Als tekst bekijken';

  @override
  String termTextLetGo(int count) {
    return 'Eerdere regels niet meer bewaard: $count';
  }

  @override
  String get systemGroups => 'Groepen';

  @override
  String get userGid => 'GID';

  @override
  String get userGroupMembers => 'Leden';

  @override
  String get userPrimaryMembers => 'Primaire leden';

  @override
  String get userSystemGroup => 'Systeemgroep';

  @override
  String get userMembersHint => 'alice,bob';

  @override
  String get userRegularGroup => 'Regulier';

  @override
  String get termMetricsBar => 'Servermetingen onder de terminal';

  @override
  String get termMetricsBarTip =>
      'CPU, geheugen, netwerk en schijf, zoals op de serverkaart. Op een telefoon boven de virtuele toetsen.';

  @override
  String get launchFailedTitle => 'ServerBox kon niet starten';

  @override
  String get launchFailedBody =>
      'Kopieer de fout hieronder en meld die in een GitHub-issue, samen met de logbestanden.';

  @override
  String launchFailedLogs(String path) {
    return 'Logboeken: $path';
  }

  @override
  String get reconnect => 'Opnieuw verbinden';

  @override
  String get reconnectEndsShell =>
      'Er is geen tmux-sessie om opnieuw aan te koppelen, dus opnieuw verbinden beëindigt deze shell en alles wat er nog in draait, en wist de uitvoer van het scherm.';

  @override
  String get handedness => 'Voorkeurshand';

  @override
  String get handednessLeft => 'Linkerhand';

  @override
  String get handednessRight => 'Rechterhand';

  @override
  String get handednessTip =>
      'Aan de kant van de hand waarmee je het toestel vasthoudt, staan de tabs in de kolom naast de statusbalk, zoals de balken van het systeem.';

  @override
  String get storeUnreadableTitle =>
      'De vorige gegevens konden niet worden geopend';

  @override
  String get storeUnreadableKeyLost =>
      'De sleutel waarmee de gegevens van ServerBox zijn versleuteld, staat niet meer in de sleutelopslag van het systeem. Dat gebeurt als het systeem de sleutelopslag reset, als de sleutelhangerdienst niet beschikbaar is, of als de app-gegevens van een ander apparaat zijn gekopieerd, bijvoorbeeld met een overzettool. Zonder die sleutel kunnen de gegevens niet worden ontsleuteld, dus ServerBox is zonder gegevens gestart.';

  @override
  String get storeUnreadableKeyRejected =>
      'De sleutel in de sleutelopslag van het systeem opent de gegevens van ServerBox niet: ze zijn met een andere sleutel versleuteld, of het bestand is beschadigd. ServerBox is zonder gegevens gestart.';

  @override
  String storeUnreadableKept(String path) {
    return 'Het oude bestand staat nog op:\n$path\nZet een back-up terug om je servers terug te krijgen.';
  }

  @override
  String get storeKeyLostAsk =>
      'De sleutel waarmee de gegevens van ServerBox zijn versleuteld, staat niet in de sleutelopslag van het systeem. Is de sleutelopslag of sleutelbos alleen nu niet beschikbaar, bijvoorbeeld nog niet ontgrendeld, probeer het dan opnieuw. Anders kan ServerBox zonder gegevens starten; het oude bestand blijft bewaard.';

  @override
  String get storeKeyLostStartEmpty => 'Starten zonder gegevens';

  @override
  String get storeVaultFailedAsk =>
      'De sleutelopslag van het systeem kon de sleutel waarmee de gegevens van ServerBox zijn versleuteld niet ontsleutelen. Was dit een eenmalige fout, probeer het dan opnieuw, zo nodig na het herstarten van het apparaat. Gebeurt het elke keer, dan kunnen de gegevens niet worden ontsleuteld en kan ServerBox zonder gegevens starten; het oude bestand blijft bewaard. Starten zonder gegevens wist ook het back-upwachtwoord, de WebDAV- en GitHub-inloggegevens en de opgeslagen sudo-wachtwoorden.';

  @override
  String get storeVaultFailedRootHint =>
      'Op een geroot apparaat veroorzaakt een module die de sleutelopslag onderschept (zoals TrickyStore) deze fout. Verwijder deze app uit de doellijst van de module en start daarna zonder gegevens.';

  @override
  String get storeUnreadableVaultFailed =>
      'De sleutelopslag van het systeem kon de sleutel waarmee de gegevens van ServerBox zijn versleuteld niet ontsleutelen. ServerBox heeft daarom zijn items in de sleutelopslag gereset en is zonder gegevens gestart. Het back-upwachtwoord, de WebDAV- en GitHub-inloggegevens en de opgeslagen sudo-wachtwoorden moeten opnieuw worden ingevoerd.';

  @override
  String get hostCertAuthorities => 'Hostcertificaatautoriteiten';

  @override
  String get hostCertAuthoritiesTip =>
      'Een host waarvan het certificaat door een van deze is ondertekend, wordt zonder vragen vertrouwd, zoals met @cert-authority van OpenSSH; andere hosts worden zoals voorheen bij de eerste verbinding gevraagd. Hosts zijn door komma\'s gescheiden patronen met * en ?, en ! om uit te sluiten; een andere poort dan 22 wordt vergeleken als [host]:port.';

  @override
  String get hostCertAuthorityInvalid =>
      'Geen ondersteunde openbare SSH-sleutel (ssh-ed25519, ssh-rsa of ecdsa-sha2-*)';

  @override
  String get hostCertAuthorityNoHosts =>
      'Vul de hosts in waarvoor ze instaat, bijvoorbeeld *';

  @override
  String get hostCertAuthorityExists => 'Staat al in de lijst';

  @override
  String get addToHomeScreen => 'Toevoegen aan startscherm';

  @override
  String transfersActive(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count overdrachten',
      one: '1 overdracht',
    );
    return '$_temp0';
  }

  @override
  String get syncKeyRotate => 'Synchronisatiesleutel vervangen';

  @override
  String get discoverIntro => 'Vind machines om als server toe te voegen.';

  @override
  String get lan => 'LAN';

  @override
  String get discoveryScan => 'Scannen';

  @override
  String get discoveryScanAgain => 'Opnieuw scannen';

  @override
  String get discoveryScanning => 'Scannen…';

  @override
  String discoveryFound(int count) {
    return '$count gevonden';
  }

  @override
  String discoverySelected(int count) {
    return '$count geselecteerd';
  }

  @override
  String discoveryAddN(int count) {
    return '$count toevoegen';
  }

  @override
  String discoveryAddedN(int count) {
    return '$count toegevoegd';
  }

  @override
  String get discoveryAdded => 'Toegevoegd';

  @override
  String get discoveryExists => 'Bestaat al';

  @override
  String get localServerNoSsh => 'Zonder SSH';

  @override
  String get introWelcome =>
      'Status, terminal, bestanden en containers voor Linux-, Unix- en Windows-servers, via SSH of de Monitor.';

  @override
  String get security => 'Beveiliging';

  @override
  String get sshConfig => 'SSH-config';

  @override
  String get tailscaleStopped => 'Tailscale draait niet';

  @override
  String get tailscaleStoppedTip =>
      'Geïnstalleerd op dit apparaat, maar niet verbonden met een tailnet.';

  @override
  String get cloudflareApiToken => 'API-token';

  @override
  String get cloudflareApiTokenTip =>
      'Vereist Account · Cloudflare Tunnel · Read.';

  @override
  String get discoveryChooseFile => 'Bestand kiezen';

  @override
  String get discoveryOnline => 'Online';

  @override
  String get discoveryOffline => 'Offline';

  @override
  String get discoverySelectAll => 'Alles selecteren';

  @override
  String get discoveryFilter => 'Filteren op naam of adres';

  @override
  String get discoverySameMachine => 'Dezelfde machine, meerdere adressen';

  @override
  String get discoveryPrimaryAddress => 'Primair adres';

  @override
  String get discoveryAlternateAddress => 'Alternatief adres';

  @override
  String get agentPermsGroup => 'Agent';

  @override
  String get discardUnsaved => 'Niet-opgeslagen wijzigingen verwerpen?';

  @override
  String get syncAuto => 'Automatisch synchroniseren';

  @override
  String get syncOff => 'Uit';

  @override
  String get syncDone => 'Gesynchroniseerd';

  @override
  String syncLastAt(String time) {
    return 'Laatst gesynchroniseerd $time';
  }

  @override
  String get syncNow => 'Nu synchroniseren';

  @override
  String syncSwitchBody(String name) {
    return 'Automatische synchronisatie met $name wordt uitgeschakeld. Bestaande back-ups blijven behouden.';
  }

  @override
  String get bakPwdSet => 'Ingesteld';

  @override
  String get bakPwdNotSet => 'Niet ingesteld';

  @override
  String get syncChannel => 'Kanaal';

  @override
  String get syncStateFailed => 'Synchronisatie mislukt';

  @override
  String get syncStatePassword => 'Wachtwoord komt niet overeen';

  @override
  String get syncStateUpdate => 'Update vereist';

  @override
  String get syncStateRunning => 'Bezig met synchroniseren';

  @override
  String syncRefused(String reason) {
    return 'LK Cloud weigerde de synchronisatie ($reason)';
  }

  @override
  String get sshAgent => 'ssh-agent';

  @override
  String get sshAgentForward => 'Doorsturen naar de server';

  @override
  String sshAgentUnset(String name) {
    return 'Uit $name is geen ssh-agent-socket te vinden';
  }

  @override
  String get sshAgentUnsupported => 'Dit apparaat kan geen ssh-agent gebruiken';

  @override
  String sshAgentNotPipe(String path) {
    return 'Op Windows bereik je een ssh-agent via een named pipe, en $path is er geen';
  }

  @override
  String sshAgentUnreachable(String path, String reason) {
    return 'Kan de ssh-agent op $path niet bereiken: $reason';
  }

  @override
  String get bmcLocator => 'Locatorlampje';

  @override
  String get bmcBoot => 'Boot-override';

  @override
  String get bmcBootDisabled => 'Standaardvolgorde';

  @override
  String get bmcBootOnce => 'Alleen volgende start';

  @override
  String get bmcBootContinuous => 'Elke start';

  @override
  String get bmcBootTarget => 'Apparaat';

  @override
  String get bmcVirtualMedia => 'Virtuele media';

  @override
  String get bmcInsertMedia => 'Plaatsen';

  @override
  String get bmcEjectMedia => 'Uitwerpen';

  @override
  String get bmcImageUrl => 'Image-URL';

  @override
  String get bmcImageUrlInvalid =>
      'Vereist een http(s)-, NFS- of SMB-URL van de image, zonder inloggegevens';

  @override
  String get bmcDrives => 'Schijven';

  @override
  String get bmcNoStorage => 'De service meldt geen opslag';

  @override
  String bmcClearLogConfirm(String log, String server) {
    return '$log op $server wissen?';
  }

  @override
  String get bmcEntriesTruncated => 'Alleen de nieuwste items worden getoond';

  @override
  String get bmcDrivesTruncated => 'Alleen de eerste schijven worden getoond';

  @override
  String get shareStatus => 'Status delen';

  @override
  String get hideServerName => 'Servernaam verbergen';

  @override
  String get hideSystemVersion => 'Systeemversie verbergen';

  @override
  String get average => 'gemiddelde';

  @override
  String get monitorMcpAccess => 'MCP-toegang';

  @override
  String get monitorMcpEndpoint => 'Eindpunt';

  @override
  String get monitorMcpGlobalPolicy => 'Globale rechten';

  @override
  String get monitorMcpTokens => 'Tokens';

  @override
  String get monitorMcpNewToken => 'Nieuw token';

  @override
  String get monitorMcpDays => 'Dagen';

  @override
  String get monitorMcpCreated => 'Token';

  @override
  String get monitorMcpRevoke => 'Intrekken';

  @override
  String monitorMcpRevokeHint(String name) {
    return '$name intrekken?';
  }

  @override
  String get monitorMcpLastUsed => 'Laatst gebruikt';

  @override
  String get monitorMcpNeverUsed => 'Nooit gebruikt';

  @override
  String get monitorMcpExpires => 'Verloopt';

  @override
  String get monitorMcpExpired => 'Verlopen';

  @override
  String get monitorMcpNoTokens => 'Geen tokens';

  @override
  String get monitorMcpAllScopes => 'Alle rechten';

  @override
  String get monitorMcpAllowlist => 'Toestemmingslijst';

  @override
  String get monitorMcpScopeRead => 'Metingen';

  @override
  String get monitorMcpScopeFsRead => 'Bestanden lezen';

  @override
  String get monitorMcpScopeFsWrite => 'Bestanden schrijven';

  @override
  String get monitorMcpScopeExec => 'Opdrachten uitvoeren';

  @override
  String get monitorMcpScopeProcess => 'Processen';

  @override
  String get monitorMcpScopeService => 'Services';

  @override
  String get monitorMcpScopeContainer => 'Containers';

  @override
  String get monitorMcpScopeCron => 'Cron';

  @override
  String get monitorMcpScopeVirt => 'Virtualisatie';

  @override
  String get monitorMcpScopeStacks => 'Web-apps';

  @override
  String get monitorMcpScopePower => 'Stroom';

  @override
  String get monitorMcpNameRequired => 'Voer een naam in.';

  @override
  String get monitorMcpScopesRequired => 'Kies minstens één recht.';

  @override
  String get monitorMcpPasswordRequired => 'Voer het wachtwoord in.';

  @override
  String get appMcpServer => 'MCP-server';

  @override
  String get appMcpClient => 'Hulpmiddelen en MCP-client';

  @override
  String get appMcpAddress => 'IPv4:poort / [IPv6]:poort';

  @override
  String get appMcpRegistry => 'Ongeldig MCP-tokenregister.';

  @override
  String get appMcpName => 'Voer een tokennaam in.';

  @override
  String get appMcpBusy => 'Een andere tokenwijziging wordt opgeslagen.';

  @override
  String get appMcpProtect => 'Het tokenregister kon niet worden beveiligd.';

  @override
  String get appMcpListenBusy => 'De MCP-server verandert van status.';

  @override
  String get appMcpInvalidAddress =>
      'Voer een IP-adres en poort in, bijvoorbeeld 0.0.0.0:49762 of [::]:49762.';

  @override
  String get uptimer => 'Uptimer';

  @override
  String get uptimerStatusUp => 'Online';

  @override
  String get uptimerStatusDown => 'Offline';

  @override
  String get uptimerStatusMaintenance => 'Onderhoud';

  @override
  String get uptimerStatusPaused => 'Gepauzeerd';

  @override
  String get uptimerStatusUnknown => 'Onbekend';

  @override
  String get uptimerTest => 'Testen';

  @override
  String get uptimerPause => 'Pauzeren';

  @override
  String get uptimerResume => 'Hervatten';

  @override
  String get uptimerLatency => 'Latentie';

  @override
  String get uptimerOutages => 'Storingen';

  @override
  String get uptimerNoOutages => 'Geen storingen';

  @override
  String get uptimerOngoing => 'Lopend';

  @override
  String get uptimerUpcoming => 'Aankomend';

  @override
  String get uptimerInterval => 'Interval';

  @override
  String get uptimerTimeout => 'Time-out';

  @override
  String get uptimerGracePeriod => 'Respijtperiode';

  @override
  String get uptimerGroup => 'Groep';

  @override
  String get uptimerDisplayUrl => 'Weergave-URL';

  @override
  String get uptimerTarget => 'Doel';

  @override
  String get uptimerType => 'Type';

  @override
  String get uptimerPublic => 'Openbare statuspagina';

  @override
  String get uptimerActive => 'Actief';

  @override
  String get uptimerMethod => 'Methode';

  @override
  String get uptimerFollowRedirects => 'Omleidingen volgen';

  @override
  String get uptimerExpectedStatus => 'Verwachte statuscodes';

  @override
  String get uptimerForbiddenStatus => 'Verboden statuscodes';

  @override
  String get uptimerHeaders => 'Kopteksten';

  @override
  String get uptimerBody => 'Inhoud';

  @override
  String get uptimerKeyword => 'Vereist trefwoord';

  @override
  String get uptimerForbiddenKeyword => 'Verboden trefwoord';

  @override
  String get uptimerMatchContains => 'Bevat';

  @override
  String get uptimerMatchRegex => 'Regex';

  @override
  String get uptimerPushUrl => 'Push-URL';

  @override
  String get uptimerRotatePushUrl => 'Push-URL vernieuwen';

  @override
  String uptimerRotatePushUrlConfirm(String name) {
    return 'Push-URL voor $name vernieuwen? De vorige URL stopt onmiddellijk met werken.';
  }

  @override
  String get uptimerPushUrlOnce =>
      'Wordt één keer getoond. Sla deze URL op voordat je sluit.';

  @override
  String get uptimerDowntime => 'Downtime';

  @override
  String get uptimerLoadMore => 'Meer laden';

  @override
  String uptimerMinIntervalHint(int sec) {
    return 'Min. $sec s';
  }

  @override
  String get uptimerSchedule => 'Planning';

  @override
  String get uptimerHttpRequest => 'HTTP-verzoek';

  @override
  String get uptimerResponseValidation => 'Responsvalidatie';

  @override
  String get sshTooManyKeysWarning =>
      'Het selecteren van veel sleutels kan de limiet voor authenticatiepogingen van de server bereiken of een IP-ban veroorzaken.';

  @override
  String get webdavRemoveConfirm =>
      'Opgeslagen WebDAV-URL en inloggegevens wissen? Externe back-ups worden niet verwijderd.';

  @override
  String get webdavRemoveActiveConfirm =>
      'Opgeslagen WebDAV-URL en inloggegevens wissen en automatische synchronisatie uitschakelen? Externe back-ups worden niet verwijderd.';

  @override
  String get sshProxy => 'Proxy';

  @override
  String get sshProxies => 'Proxy\'s';

  @override
  String get sshRouteDirect => 'Rechtstreeks';

  @override
  String get sshRouteCommand => 'Opdracht';

  @override
  String get sshRouteTailcat => 'Tailcat';

  @override
  String get tailcatAddress => 'Tailcat-adres';

  @override
  String get tailcatDerpMapUrl => 'Aangepaste DERP-kaart-URL';

  @override
  String get tailcatAddressInvalid => 'Ongeldig Tailcat-adres (tc... verwacht)';

  @override
  String get tailcatDerpMapUrlInvalid =>
      'Ongeldige DERP-kaart-URL (gebruik https://, of http:// alleen voor loopback- of privé-IP-hosts, zonder ingesloten inloggegevens)';

  @override
  String get tailcatScanQr => 'Tailcat-QR scannen';

  @override
  String get shareOmittedMissingProxy =>
      'De SSH-proxy, omdat deze niet in de proxyopslag van dit apparaat staat.';

  @override
  String get shareOmittedTailscale => 'De Tailscale-netwerkkoppeling.';

  @override
  String get shareOmittedCloudflareToken =>
      'Het Cloudflare-servicetoken, omdat het nog niet met dit apparaat is gesynchroniseerd.';

  @override
  String get settingsCredentials => 'Inloggegevens';

  @override
  String get tray => 'Systeemvak';

  @override
  String get mosh => 'Mosh';

  @override
  String get moshTip =>
      'UDP-terminal met lokale echo-voorspelling en roaming. Vereist mosh-server en directe UDP-toegang.';

  @override
  String get moshPrediction => 'Voorspelling';

  @override
  String get moshPredictionAdaptive => 'Adaptief';

  @override
  String get moshPredictionAlways => 'Altijd';

  @override
  String get moshPredictionNever => 'Nooit';

  @override
  String get moshUdpPort => 'UDP-poort';

  @override
  String get moshServerPath => 'Pad naar mosh-server';

  @override
  String get moshUnavailableViaProxy =>
      'Niet beschikbaar met jumpserver, proxy, Tailscale, Tailcat of ProxyCommand.';

  @override
  String moshLastContactFmt(int sec) {
    return 'Mosh · Laatste contact ${sec}s geleden';
  }

  @override
  String get moshUseSsh => 'SSH gebruiken';

  @override
  String get moshServerNotFound => 'mosh-server is niet gevonden op de server.';

  @override
  String get moshUdpTimeout =>
      'Time-out bij UDP-handshake. Zorg dat UDP-poorten 60000–61000 openstaan.';

  @override
  String get appleWatchApp => 'Watch-app';

  @override
  String get settingsGroupPreferences => 'Voorkeuren';

  @override
  String get settingsGroupDataAbout => 'Gegevens & over';

  @override
  String get syncReset => 'Synchronisatie resetten';

  @override
  String get syncResetLocal => 'Lokale status resetten';

  @override
  String syncResetLocalTip(String remote) {
    return 'Lokale synchronisatiestatus wissen en opnieuw ophalen van $remote. Cloudgegevens blijven behouden.';
  }

  @override
  String get syncResetRemote => 'Cloudgegevens resetten';

  @override
  String syncResetRemoteTip(String remote) {
    return 'Gesynchroniseerde gegevens en sleutel op $remote verwijderen en vanaf dit apparaat opnieuw uploaden.';
  }

  @override
  String syncResetRemoteConfirm(String remote) {
    return 'Gesynchroniseerde gegevens en de synchronisatiesleutel op $remote verwijderen en vanaf dit apparaat opnieuw uploaden? Andere apparaten hebben het huidige back-upwachtwoord nodig om weer te synchroniseren.';
  }

  @override
  String get aboutOtherApps => 'Andere apps';

  @override
  String get aboutMosaicItDesc =>
      'Offline privacy-anonimisering op het apparaat';

  @override
  String get aboutLlmBoxDesc => 'Platformonafhankelijke multi-model AI-client';

  @override
  String get aboutMFuseDesc => 'Lichtgewicht media- en bestandshulpmiddel';

  @override
  String get aboutAcknowledgements => 'Dankbetuigingen';

  @override
  String get aboutContributors => 'Bijdragers';

  @override
  String get aboutParticipants => 'Deelnemers';

  @override
  String get aboutMapData => 'Kaartgegevens';

  @override
  String get tagManage => 'Tags beheren';

  @override
  String get tagHidden => 'Verborgen';

  @override
  String get tagDuplicate => 'Tag bestaat al';

  @override
  String get tagHideInstead => 'In plaats daarvan verbergen';

  @override
  String tagDeleteInUseTip(String tag, int count) {
    return 'Verwijdert #$tag uit $count items zonder de items zelf te verwijderen.';
  }

  @override
  String tagDeleteUnusedTip(String tag) {
    return 'Geen enkel item gebruikt #$tag momenteel. Zet de schakelaar uit als je de tag voor later wilt bewaren.';
  }

  @override
  String tagHiddenToast(String tag) {
    return '#$tag verborgen';
  }

  @override
  String tagEnabledToast(String tag) {
    return '#$tag ingeschakeld';
  }

  @override
  String get tagBuiltIn => 'Ingebouwd';

  @override
  String tagEmptyState(String tag) {
    return 'Geen items onder #$tag';
  }

  @override
  String tagDeleteHiddenTip(String tag) {
    return 'Geen enkel item gebruikt #$tag momenteel.';
  }

  @override
  String get tagAllHidden => 'Alle tags zijn verborgen';

  @override
  String get tailscaleAccount => 'Tailscale-account';

  @override
  String get tailscaleAccounts => 'Tailscale';

  @override
  String get tailscaleAuthMode => 'Authenticatie';

  @override
  String get tailscaleAuthInteractive => 'Interactief aanmelden';

  @override
  String get tailscaleAuthKey => 'Auth-sleutel';

  @override
  String get tailscaleControlUrl => 'Control-server-URL';

  @override
  String get tailscaleHostname => 'Node-hostnaam';

  @override
  String get tailscaleEphemeral => 'Tijdelijke node';

  @override
  String get tailscaleSignIn => 'Aanmelden';

  @override
  String get tailscaleConnect => 'Verbinden';

  @override
  String get tailscaleDisconnect => 'Verbreken';

  @override
  String get tailscaleLogout => 'Afmelden';

  @override
  String get tailscaleLogoutConfirm =>
      'Dit apparaat afmelden bij het tailnet en de lokale Tailscale-nodestatus wissen?';

  @override
  String get tailscaleStateConnected => 'Verbonden';

  @override
  String get tailscaleStateConnecting => 'Verbinden';

  @override
  String get tailscaleStateNeedsLogin => 'Aanmelden vereist';

  @override
  String get tailscaleStateNeedsApproval => 'Goedkeuring vereist';

  @override
  String get tailscaleStateDisconnected => 'Verbroken';

  @override
  String get tailscaleUnavailable =>
      'Userspace Tailscale is niet beschikbaar in deze build.';

  @override
  String get tailscalePeers => 'Peers';

  @override
  String get tailscaleNoPeers => 'Geen peers in dit tailnet.';

  @override
  String tailscalePeersOnline(int online, int total) {
    return '$online/$total online';
  }

  @override
  String tailscaleViewAllPeers(int count) {
    return 'Alles tonen ($count)';
  }

  @override
  String tailscaleShowMobileDevices(int count) {
    return 'Mobiel tonen ($count)';
  }

  @override
  String get tailscaleBatchImport => 'Batchimport';

  @override
  String termLiveSessions(int count) {
    return '$count actief';
  }

  @override
  String get termNewShellHere => 'Nieuwe terminal hier';

  @override
  String get hideHostAndIp => 'Host en IP verbergen';

  @override
  String get sharePlainText => 'Platte tekst';

  @override
  String get filePreviewHex => 'Hex';

  @override
  String get filePreviewText => 'Tekst';

  @override
  String get filePreviewTree => 'Boom';

  @override
  String get filePreviewFormatted => 'Geformatteerd';

  @override
  String get filePreviewOpenExternal => 'Openen met systeem-app';

  @override
  String get filePreviewHead => 'Begin';

  @override
  String get filePreviewTail => 'Einde';

  @override
  String get filePreviewJumpOffset => 'Spring naar offset';

  @override
  String filePreviewTruncated(int count) {
    return 'Eerste $count items weergegeven';
  }

  @override
  String filePreviewDownloading(String name) {
    return '$name downloaden';
  }

  @override
  String get filePreviewNotFound => 'Geen overeenkomsten gevonden';

  @override
  String get remoteDesktopShortcuts => 'Sneltoetsen';

  @override
  String get remoteDesktopHideToolbar => 'Werkbalk verbergen';

  @override
  String get remoteDesktopDirect => 'Direct';

  @override
  String get remoteDesktopViaServer => 'Via server';

  @override
  String get remoteDesktopRightClick => 'Rechterklik';

  @override
  String get remoteDesktopMiddleClick => 'Middelklik';

  @override
  String get remoteDesktopHideKeyboard => 'Toetsenbord verbergen';

  @override
  String get settingsNetwork => 'Netwerk';

  @override
  String get settingsGroupConnections => 'Verbindingen';

  @override
  String get smartNoPerm => 'Toestemming vereist';

  @override
  String get smartStopSudo => 'Wachtwoordloze sudo uitschakelen';

  @override
  String get smartConfigure => 'Instellen';

  @override
  String get smartPermSheetTitle => 'S.M.A.R.T.-toegang instellen';

  @override
  String get smartPermSheetSub =>
      'smartctl moet blokapparaten kunnen lezen. Kies hoe je toegang geeft zonder sudo-waarschuwingsmails te veroorzaken:';

  @override
  String get smartPermTabDisk => 'groep disk';

  @override
  String get smartPermTabSudo => 'NOPASSWD';

  @override
  String get smartPermDiskNote =>
      'Voegt het account toe aan de groep disk en verbindt SSH opnieuw, zodat de nieuwe groep meteen geldt.';

  @override
  String get smartPermMonitorDiskNote =>
      'Voeg het account van de Monitor-service toe aan de groep disk (alleen SATA/SCSI) en herstart de Monitor-service, zodat de nieuwe groep geldt.';

  @override
  String get smartPermSudoNote =>
      'Schrijft een eigen sudoers-bestand (/etc/sudoers.d/zz-serverbox-smartctl, 0440) en schakelt wachtwoordloze sudo in voor smartctl.';

  @override
  String get smartPermMonitorSudoNote =>
      'Stel na het schrijven van sudoers SBM_SMARTCTL_SUDO=1 in voor de Monitor-service en herstart die.';

  @override
  String get smartPermApply => 'Nu instellen';

  @override
  String get smartPermApplying => 'Bezig met instellen…';

  @override
  String get smartPermApplied => 'S.M.A.R.T.-toegang ingesteld';

  @override
  String get smartPermFailed => 'Instellen mislukt';

  @override
  String get smartPermEnableRecheck => 'Inschakelen en opnieuw controleren';

  @override
  String get smartPermRecheck => 'Opnieuw controleren';

  @override
  String get smartOpenTerminal => 'SSH-terminal openen';

  @override
  String permGrantGroupTitle(String group) {
    return 'Toegang via groep $group verlenen';
  }

  @override
  String permGrantGroupSub(String group) {
    return 'Voeg dit account toe aan de groep $group en verbind SSH opnieuw, zodat de toegang werkt zonder elke keer om sudo te vragen.';
  }

  @override
  String permGrantGroupNote(String group) {
    return 'Voegt het account toe aan de groep $group en verbindt SSH opnieuw, zodat de nieuwe groep meteen geldt.';
  }

  @override
  String permGrantGroupApplied(String group) {
    return 'Toegevoegd aan groep $group';
  }

  @override
  String get routeDialMode => 'Verbindingsmodus';

  @override
  String get routeDialModeGlobal => 'Globale instelling volgen';

  @override
  String get routeDialModeSequential => 'Sequentieel';

  @override
  String get routeDialModeRace => 'Race';

  @override
  String get routeEditorSimple => 'Eenvoudig';

  @override
  String get routeEditorAdvanced => 'Geavanceerd';

  @override
  String get routeAddRoute => 'Route toevoegen';

  @override
  String get routeHop => 'Hop';

  @override
  String get routeHopThroughServer => 'Via een server';

  @override
  String get routeHopThisDeviceTailscale => 'Tailscale van dit apparaat';

  @override
  String get routePromoteToShared => 'Delen';

  @override
  String get routeSharedBadge => 'Gedeeld';

  @override
  String get routePrivateBadge => 'Privé';

  @override
  String get routeUseSharedCredential => 'Gedeelde inloggegevens gebruiken';

  @override
  String get routeUseSharedNode => 'Gedeelde node gebruiken';

  @override
  String get routePickServerNode => 'Server-eindpunt kiezen';

  @override
  String get sharedCredentials => 'Gedeelde inloggegevens';

  @override
  String get sharedNodes => 'Gedeelde nodes';

  @override
  String routeAffectedServers(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Beïnvloedt $count servers',
      one: 'Beïnvloedt 1 server',
      zero: 'Door geen server gebruikt',
    );
    return '$_temp0';
  }

  @override
  String routeAffectedNodes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Gebruikt door $count nodes',
      one: 'Gebruikt door 1 node',
    );
    return '$_temp0';
  }

  @override
  String routeDeleteServerAffected(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count andere servers routeren via deze server. Betrokken routes worden verwijderd.',
      one: '1 andere server routeert via deze server. Betrokken routes worden verwijderd.',
    );
    return '$_temp0';
  }

  @override
  String routeDeleteServerLeftEmpty(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count servers houden geen actieve route over:',
      one: '1 server houdt geen actieve route over:',
    );
    return '$_temp0';
  }

  @override
  String get routeDeleteSharedInUseTitle =>
      'Kan niet verwijderen terwijl in gebruik';

  @override
  String routeDeleteSharedInUseBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Nog in gebruik bij $count servers. Verwijder eerst de verwijzingen.',
      one: 'Nog in gebruik bij 1 server. Verwijder eerst de verwijzing.',
    );
    return '$_temp0';
  }

  @override
  String routeDeleteSharedNodesInUse(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Nog in gebruik bij $count nodes. Verwijder eerst de verwijzingen.',
      one: 'Nog in gebruik bij 1 node. Verwijder eerst de verwijzing.',
    );
    return '$_temp0';
  }

  @override
  String routeDeleteKeyInUse(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Gebruikt door $count inloggegevens. Verwijderen haalt deze sleutel daar weg.',
      one: 'Gebruikt door 1 inloggegeven. Verwijderen haalt deze sleutel daar weg.',
    );
    return '$_temp0';
  }

  @override
  String get routeErrEmpty => 'Voeg minstens één route toe.';

  @override
  String get routeErrNoEnabled => 'Schakel minstens één route in.';

  @override
  String get routeErrNonDestination =>
      'Een routebestemming moet SSH, Monitor of Lokaal zijn.';

  @override
  String get routeErrLocalNotSole =>
      'Lokaal kan niet samen met andere routes actief zijn.';

  @override
  String get routeErrLocalAsVia => 'Lokaal kan niet als hop worden gebruikt.';

  @override
  String get routeErrDeviceLocalHasVia =>
      'Tailscale, Tailcat en ProxyCommand kunnen geen hop gebruiken.';

  @override
  String get routeErrTailcatOnlySsh => 'Tailcat ondersteunt alleen SSH.';

  @override
  String get routeErrCommandOnlySsh => 'ProxyCommand ondersteunt alleen SSH.';

  @override
  String get routeErrViaCycle => 'De hop-keten bevat een lus.';

  @override
  String get routeErrMissingNode => 'Een verwezen node bestaat niet meer.';

  @override
  String get routeErrMissingCredential =>
      'Verwezen inloggegevens bestaan niet meer.';

  @override
  String get routeErrMissingTailscale =>
      'Een verwezen Tailscale-account bestaat niet meer.';

  @override
  String get routeErrPendingRef =>
      'Een verwezen object wordt nog gesynchroniseerd.';

  @override
  String get routeErrCredKindMismatch =>
      'Het type inloggegevens komt niet overeen met de node.';

  @override
  String get routeErrInvalidOwnership =>
      'Gedeelde objecten kunnen niet naar privé-objecten verwijzen.';

  @override
  String get routeWarnTitle => 'Controleer routes vóór opslaan';

  @override
  String get routeWarnSaveAnyway => 'Toch opslaan';

  @override
  String routeWarnExcessiveDepth(int depth) {
    return 'De diepte van de hop-keten ($depth) is groter dan 8.';
  }

  @override
  String routeWarnTailnetNoHop(String host) {
    return '$host lijkt op een Tailscale-adres, maar heeft geen Tailscale-account of hop.';
  }

  @override
  String routeWarnTailscaleNotInPeers(String host, String account) {
    return '$host staat niet bij de peers van $account. Als een andere server het via eigen Tailscale bereikt, verbind dan via die server.';
  }

  @override
  String get routeCanvasTitle => 'Topologie';

  @override
  String get routeCanvasFitView => 'Passend weergeven';

  @override
  String get routeCanvasAddRouteVia => 'Route via deze hop toevoegen';

  @override
  String get routeCanvasChangeHop => 'Hop wijzigen';

  @override
  String get routeCanvasDeviceAnchored => 'Alleen dit apparaat';

  @override
  String get routeBatchApply => 'Toepassen op servers';

  @override
  String get routeBatchApplyReplace => 'Routes vervangen';

  @override
  String get routeBatchApplyAppend => 'Routes toevoegen';

  @override
  String get routeBatchKeepEndpoints =>
      'Adres en inloggegevens van elke server behouden';

  @override
  String routeBatchAppliedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Routes toegepast op $count servers',
      one: 'Routes toegepast op 1 server',
    );
    return '$_temp0';
  }

  @override
  String routeBatchSkippedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count servers overgeslagen',
      one: '1 server overgeslagen',
    );
    return '$_temp0';
  }

  @override
  String get resolved => 'Opgelost';

  @override
  String get termTitleFormat => 'Terminaltitel-opmaak';

  @override
  String get termTitleFormatVars => 'Variabelen';

  @override
  String get termTitleFormatPresets => 'Voorinstellingen';

  @override
  String get termTitleVarDir => 'Korte map';

  @override
  String get termTitleVarFullDir => 'Volledig pad';

  @override
  String get termTitleVarBin => 'Programma';

  @override
  String get termTitleVarOsc => 'OSC-titel';

  @override
  String get termTitleVarServer => 'Server';

  @override
  String get termTitleVarProto => 'Protocol';

  @override
  String get termTitleModeBlocks => 'Blokken';

  @override
  String get termTitleModeTemplate => 'Sjabloon';

  @override
  String get termTitleOrder => 'Volgorde';

  @override
  String get termTitleSeparator => 'Scheiding';

  @override
  String get termTitleSepSpace => 'Spatie';

  @override
  String get termTitleEmptyTrack => 'Tik op velden hieronder om toe te voegen';

  @override
  String get sshRouteCloudflare => 'Cloudflare';

  @override
  String get cloudflareHostname => 'Hostnaam overschrijven';

  @override
  String get cloudflareAuthBrowser => 'Browser-aanmelding';

  @override
  String get cloudflareAuthServiceToken => 'Servicetoken';

  @override
  String get cloudflareServiceTokenId => 'Client-ID';

  @override
  String get cloudflareServiceTokenSecret => 'Clientgeheim';

  @override
  String get cloudflareServiceTokenIncomplete =>
      'Zowel Client-ID als Clientgeheim zijn vereist';

  @override
  String get cloudflareSignInTitle => 'Cloudflare Access';

  @override
  String get cloudflareOpenBrowser => 'Browser openen';

  @override
  String get cloudflareBrowserNotOpened => 'De browser is niet geopend';

  @override
  String get cloudflareWaitingLogin => 'Wachten op aanmelding...';

  @override
  String get cloudflareSignedIn => 'Aangemeld';

  @override
  String get cloudflareNotSignedIn => 'Niet aangemeld';

  @override
  String get cloudflareSignInRequired =>
      'Aanmelden bij Cloudflare Access vereist';

  @override
  String get cloudflareAccessDenied =>
      'Cloudflare Access heeft het verzoek geweigerd';

  @override
  String get cloudflareSignOut => 'Afmelden';

  @override
  String get cloudflareNoPolicy =>
      'Geen Cloudflare Access-beleid voor deze host';

  @override
  String get cloudflareLoginTimeout =>
      'Aanmelden bij Cloudflare Access is verlopen';

  @override
  String get cloudflareMetadataInvalid =>
      'Cloudflare Access-toepassing kan niet worden geverifieerd';

  @override
  String get cloudflareInvalidHost => 'Ongeldige Cloudflare Tunnel-hostnaam';

  @override
  String get cloudflareInvalidCredential => 'Ongeldig Cloudflare-servicetoken';

  @override
  String get cloudflareTunnelFailed => 'Cloudflare Tunnel-verbinding mislukt';

  @override
  String get routeErrCloudflareOnlySsh =>
      'Cloudflare Access ondersteunt alleen SSH.';

  @override
  String get localShell => 'Lokale shell';

  @override
  String get localShellNotFound => 'Uitvoerbaar shell-bestand niet gevonden';

  @override
  String get hostHintTailscaleTitle => 'Tailscale-adres';

  @override
  String get hostHintTailscaleTip =>
      'Directe verbinding vereist een systeem-VPN; schakel naar Geavanceerd om een Tailscale-hop te gebruiken.';

  @override
  String get hostHintCloudflareTip =>
      'Schakel naar Geavanceerd om via een Cloudflare Access-hop te verbinden.';

  @override
  String get hostHintTailcatTip =>
      'Schakel naar Geavanceerd om dit adres als Tailcat-hop toe te voegen.';

  @override
  String hostHintUseHop(String hop) {
    return '$hop gebruiken';
  }

  @override
  String get hostHintSwitchAdvanced => 'Naar Geavanceerd';

  @override
  String get hostHintProbeCloudflare => 'Detecteren';

  @override
  String get viewConnectionTrace => 'Trace bekijken';

  @override
  String get traceTopology => 'Routepad';

  @override
  String get traceTimeline => 'Fasetijden';

  @override
  String get traceThisDevice => 'Apparaat';

  @override
  String get traceNotReached => 'Niet bereikt';

  @override
  String get traceCancelled => 'Geannuleerd';

  @override
  String get traceEmpty => 'Geen trace in geheugen';

  @override
  String get traceStageTransport => 'transport';

  @override
  String get traceStageVerify => 'verificatie';

  @override
  String get traceStageAuth => 'auth';

  @override
  String get traceStageConfig => 'config';

  @override
  String get traceModeRace => 'Parallel';

  @override
  String get traceModeSequential => 'Sequentieel';

  @override
  String traceHops(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count hops',
      one: '1 hop',
    );
    return '$_temp0';
  }

  @override
  String get traceOutcomeOk => 'OK';

  @override
  String get traceOutcomeSkip => 'Overslaan';

  @override
  String get traceNetWifi => 'Wi-Fi';

  @override
  String get traceNetCellular => 'Mobiel';

  @override
  String get traceNetEthernet => 'Ethernet';

  @override
  String get traceNetVpn => 'VPN';

  @override
  String get traceNetBluetooth => 'Bluetooth';

  @override
  String get traceNetSatellite => 'Satelliet';

  @override
  String get traceNetOther => 'Overig';

  @override
  String get traceNetNone => 'Offline';

  @override
  String get traceNetUnknown => 'Onbekend';

  @override
  String get traceFailUnreachable => 'Onbereikbaar';

  @override
  String get traceFailVerifyMismatch => 'Sleutel wijkt af';

  @override
  String get traceFailFirstContact => 'Niet geverifieerd';

  @override
  String get traceFailAuth => 'Auth mislukt';

  @override
  String get traceFailProxyDenial => 'Proxy geweigerd';

  @override
  String get traceFailUserDecision => 'Geannuleerd';

  @override
  String get traceFailConfig => 'Configuratiefout';

  @override
  String get traceNodeLocal => 'Lokaal';
}
