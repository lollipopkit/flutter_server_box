// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'l10n.dart';

// ignore_for_file: type=lint

/// The translations for Italian (`it`).
class AppLocalizationsIt extends AppLocalizations {
  AppLocalizationsIt([String locale = 'it']) : super(locale);

  @override
  String get crashCollect => 'Dati diagnostici';

  @override
  String get crashCollectIntro =>
      'ServerBox registra informazioni durante il funzionamento per aiutarci a individuare e risolvere i problemi.';

  @override
  String get crashCollectNone => 'Niente';

  @override
  String get crashCollectNoneTip =>
      'Il rapporto viene salvato solo su questo dispositivo. Dopo un arresto anomalo puoi inviarlo manualmente.';

  @override
  String get crashCollectBasic => 'Informazioni di base';

  @override
  String get crashCollectBasicTip =>
      'Include solo le informazioni sull’arresto anomalo, senza log o dati sulle prestazioni. **Queste informazioni ci aiutano a migliorare l’app e a correggere i bug.**';

  @override
  String get crashCollectFooter =>
      'A prescindere dal livello scelto, quando vengono registrati i nomi, gli indirizzi e i nomi utente dei server riconosciuti sono sostituiti con segnaposto. Puoi modificare il livello di raccolta in Impostazioni.';

  @override
  String get privacy => 'Privacy';

  @override
  String get privacyPolicy => 'Informativa sulla privacy';

  @override
  String get crashLastRunFailed =>
      'ServerBox si è chiuso inaspettatamente durante l\'ultima esecuzione.';

  @override
  String get crashReportTitle => 'Rapporto di arresto anomalo';

  @override
  String get crashReportHint =>
      'Questo è il registro dell\'esecuzione precedente. I nomi e gli indirizzi dei server noti sono stati sostituiti da segnaposto, ma altri dettagli possono rimanere. Leggilo attentamente prima di inviarlo.';

  @override
  String get crashReportSubmit => 'Copia e segnala';

  @override
  String get preReleaseUpdates => 'Ricevi aggiornamenti pre-release';

  @override
  String get addSystemPrivateKeyTip =>
      'Attualmente non esistono chiavi private, vuoi aggiungere quella fornita dal sistema (~/.ssh/id_rsa)?';

  @override
  String get added2List => 'Aggiunto alla lista delle attività';

  @override
  String get askAi => 'Chiedi all\'IA';

  @override
  String get askAiInsertTerminal => 'Inserisci nel terminale';

  @override
  String get remoteDesktop => 'Desktop remoto';

  @override
  String get askAiRiskReadOnly => 'Sola lettura';

  @override
  String get askAiRiskCaution => 'Modifica il sistema';

  @override
  String get askAiRiskUnvetted => 'Host non verificato';

  @override
  String get askAiRiskDestructive => 'Rischio alto';

  @override
  String get askAiHistory => 'Cronologia conversazioni';

  @override
  String get askAiNewConversation => 'Nuova conversazione';

  @override
  String get askAiUntitledConversation => 'Senza titolo';

  @override
  String get askAiRenameConversation => 'Rinomina conversazione';

  @override
  String get askAiDeleteConversationTitle => 'Eliminare questa conversazione?';

  @override
  String get askAiDeleteConversationTip =>
      'La elimina da questo dispositivo. Non annullabile.';

  @override
  String get agentNoConversations => 'Nessuna conversazione salvata';

  @override
  String get agentClearTerminalHistoryTitle =>
      'Cancellare le conversazioni di questo terminale?';

  @override
  String get agentClearTerminalHistoryTip =>
      'Le conversazioni nel terminale di questo server verranno rimosse da questo dispositivo. L\'operazione non può essere annullata.';

  @override
  String get agentClearAllHistoryTitle =>
      'Cancellare tutte le conversazioni su questo dispositivo?';

  @override
  String get agentClearAllHistoryTip =>
      'Tutte le conversazioni dell\'Agent su questo dispositivo, incluse quelle nel terminale di ciascun server, verranno rimosse. L\'operazione non può essere annullata.';

  @override
  String get agentTransfer => 'Importa o esporta';

  @override
  String get agentExportMarkdown => 'Esporta come Markdown';

  @override
  String get agentExportJson => 'Esporta come JSON';

  @override
  String get agentExportListMarkdown => 'Esporta elenco come Markdown';

  @override
  String get agentExportListJson => 'Esporta elenco come JSON';

  @override
  String get agentExportAll => 'Esporta tutte le conversazioni';

  @override
  String get agentImport => 'Importa conversazioni';

  @override
  String get agentImportInvalid =>
      'Questo file non è un\'esportazione di conversazioni dell\'Agent.';

  @override
  String get agentImportNone => 'Nessuna nuova conversazione da importare.';

  @override
  String agentImportResult(int imported, int skipped) {
    return 'Importate $imported. Ignorate $skipped già esistenti.';
  }

  @override
  String get agentSshTerminal => 'Terminale';

  @override
  String get agentCommandMayStillRun =>
      'Il comando interrotto potrebbe essere ancora in esecuzione sul server.';

  @override
  String get agentToolShell => 'Shell';

  @override
  String get agentToolReadFile => 'Leggi file';

  @override
  String get agentToolWriteFile => 'Scrivi file';

  @override
  String get floatOverTabs => 'In sovrimpressione sulle altre schede';

  @override
  String get agentToolSshConnect => 'Connetti SSH';

  @override
  String get agentToolSshDisconnect => 'Disconnetti SSH';

  @override
  String get agentSshConnectTitle => 'Connettersi a un nuovo host';

  @override
  String get agentAuthMethod => 'Autenticazione';

  @override
  String get agentSshConnectTip =>
      'L’Agent richiede una connessione SSH. Inserisci qui la password.';

  @override
  String get agentAdHocSessions => 'Connessioni temporanee';

  @override
  String get agentSaveServerTitle => 'Salva come server';

  @override
  String get agentSaveServerTip =>
      'Le informazioni di questo host e la password che inserisci verranno salvate su questo dispositivo.';

  @override
  String get agentMonitorOptional => 'Monitor (facoltativo)';

  @override
  String get authFailTip => 'Autenticazione fallita. Controlla i dati';

  @override
  String get autoConnect => 'Connessione automatica';

  @override
  String get autoRun => 'Esecuzione automatica';

  @override
  String get autoUpdateHomeWidget => 'Aggiornamento automatico widget home';

  @override
  String get availableTabs => 'Schede disponibili';

  @override
  String get backupEncrypted => 'Il backup è crittografato';

  @override
  String get backupPassword => 'Password di backup';

  @override
  String get backupPasswordRemoveSynced =>
      'La password di backup verrà rimossa da tutti i dispositivi che usano lo stesso Portachiavi iCloud. La sincronizzazione verrà sospesa finché non verrà impostata una nuova password.';

  @override
  String get backupPasswordRemoved => 'Password di backup rimossa';

  @override
  String get backupPasswordSet => 'Password di backup impostata';

  @override
  String get backupPasswordTip =>
      'Cifra i backup e i dati sincronizzati. Tutti i dispositivi devono usare la stessa password: se la modifichi su un dispositivo, inserisci quella nuova anche sugli altri.';

  @override
  String get backupPasswordRequired =>
      'I backup richiedono una password di backup';

  @override
  String get backupPasswordWrong => 'Password di backup errata';

  @override
  String get connectAll => 'Connetti tutti';

  @override
  String get disconnectAll => 'Disconnetti tutti';

  @override
  String get distIcon => 'Contrassegni di distribuzione';

  @override
  String get distIconIntroLegal =>
      'Un marchio indica solo ciò che questo dispositivo ha letto dal sistema remoto, informazione che può essere errata o non aggiornata, e non identifica né un derivato, né una ricompilazione, né una versione specifica. Quando non è identificabile, viene disegnata un\'icona generica.\n\nOgni marchio appartiene al rispettivo proprietario ed è usato qui solo per riferirsi al sistema che identifica.';

  @override
  String get distIconTip =>
      'Mostra accanto a ogni server un piccolo contrassegno del sistema che sembra eseguire';

  @override
  String get distNameMap => 'Corrispondenza dei nomi';

  @override
  String get distNameMapTip =>
      'Configuralo solo se il file dell’icona di una distribuzione ha un nome diverso nella posizione in cui è ospitato rispetto a quello usato dall’app. La chiave è il nome usato dall’app, il valore è il nome effettivo del file. Lascia il campo vuoto se non manca nessuna icona.';

  @override
  String get logoUrl => 'URL del logo';

  @override
  String get logoUrlTip =>
      'L\'immagine grande in cima alla pagina di un server, nei suoi colori originali.';

  @override
  String get globe => 'Globo';

  @override
  String get locationTip =>
      'Dove questo server viene disegnato sul globo. Latitudine e poi longitudine, in gradi — ad esempio 39.9042, 116.4074.';

  @override
  String get markUrl => 'URL del marchio';

  @override
  String get markUrlTip =>
      'Il piccolo marchio accanto al nome di un server negli elenchi. Vuoto: nessuno.\n\nNon è la stessa immagine del logo';

  @override
  String get navTabMenuTip =>
      'Tieni premuta una scheda o fai clic con il tasto destro per connettere o disconnettere tutti i server al suo interno in una volta sola.';

  @override
  String nTags(int count) {
    return '$count tag';
  }

  @override
  String get remoteBackupPasswordRequired =>
      'I backup remoti richiedono una password di backup non vuota';

  @override
  String get monitorHttpsRequired =>
      'Un Monitor remoto richiede HTTPS, salvo che per esso sia consentito HTTP.';

  @override
  String get monitorAllowInsecureHttp => 'Consenti HTTP';

  @override
  String get plainHttpTitle => 'Questo Monitor usa HTTP non crittografato';

  @override
  String get plainHttpTip =>
      'La password e tutti i dati richiesti dall’app verranno trasmessi senza crittografia. Non verrà inviato nulla finché non autorizzi la connessione.';

  @override
  String get allowForThisServer => 'Consenti per questo server';

  @override
  String get viewError => 'Vedi l\'errore';

  @override
  String get copyConnectionTrace => 'Copia traccia';

  @override
  String get monitorAllowInsecureHttpTip =>
      'Solo su una rete privata fidata che cifra da sé il trasporto, come Tailscale';

  @override
  String monitorHttpTip(String url) {
    return 'Leggi lo stato di questo server tramite l’API HTTP del **Monitor**, invece di eseguire comandi via SSH.\n\nPrima devi installare il Monitor sul server; è il Monitor a rendere possibili grafici, app Watch e widget della schermata Home.\n\n[Come installare il Monitor]($url)';
  }

  @override
  String get backupThemesNotRestored =>
      'Ripristinato, tranne questi temi. Installali di nuovo dal negozio dei temi o dal file di origine.';

  @override
  String get icloudBackupStateConflict => 'Conflitto rilevato';

  @override
  String get bgRun => 'Esegui in background';

  @override
  String get bgRunTip =>
      'Questa opzione significa solo che il programma cercherà di eseguire in background. Se può eseguire in background dipende dal fatto che il permesso sia abilitato o meno. Per le ROM Android basate su AOSP, disabilita \"Ottimizzazione batteria\" in questa app. Per MIUI/HyperOS, cambia la politica di risparmio energetico su \"Illimitato\".';

  @override
  String get trayReadings => 'Valori';

  @override
  String get trayChart => 'Grafico';

  @override
  String get trayChartNone => 'Nessuno';

  @override
  String get trayCompact => 'Righe compatte';

  @override
  String get trayCompactTip =>
      'Una riga per server, senza grafico. Linux usa sempre un layout a riga singola perché il menu del pannello viene inviato tramite D-Bus, che trasporta un’etichetta invece di un layout personalizzato; può comunque includere il grafico selezionato come immagine.';

  @override
  String get trayKeepRunning => 'Continua a funzionare nell’area di notifica';

  @override
  String get trayKeepRunningTip =>
      'Chiudendo la finestra, l’app rimane nella barra dei menu o nell’area di notifica e continua a monitorare i server. Disattiva questa opzione per fare in modo che il pulsante di chiusura termini l’app.';

  @override
  String get desktopStartup => 'Avvio';

  @override
  String get launchAtLogin => 'Avvia all’accesso';

  @override
  String get startMinimized => 'Avvia ridotto a icona nell’area di notifica';

  @override
  String get bgRunNeedsNotification =>
      'Restare in esecuzione in background richiede una notifica permanente, e questa app non ha il permesso per le notifiche. Tocca per concederlo.';

  @override
  String get clearAllStatsContent =>
      'Sei sicuro di voler cancellare tutte le statistiche di connessione del server? Questa azione non può essere annullata.';

  @override
  String get clearAllStatsTitle => 'Cancella tutte le statistiche';

  @override
  String get clearAllSettings => 'Cancella tutte le impostazioni';

  @override
  String clearServerStatsContent(String serverName) {
    return 'Sei sicuro di voler cancellare le statistiche di connessione per il server \"$serverName\"? Questa azione non può essere annullata.';
  }

  @override
  String clearServerStatsTitle(String serverName) {
    return 'Cancella statistiche $serverName';
  }

  @override
  String get clearThisServerStats => 'Cancella statistiche di questo server';

  @override
  String get closeAfterSave => 'Salva e chiudi';

  @override
  String get collapseUITip =>
      'Se comprimere le liste lunghe presenti nell\'interfaccia utente per impostazione predefinita';

  @override
  String get connectionDetails => 'Dettagli connessione';

  @override
  String get connectionStats => 'Statistiche connessione';

  @override
  String get connectionStatsDesc =>
      'Visualizza il tasso di successo della connessione al server e la cronologia';

  @override
  String get containerTrySudoTip =>
      'Per esempio, se nell’app hai impostato l’utente aaa ma Docker è installato con l’utente root, attiva questa opzione.';

  @override
  String get containerSudoPasswordRequired =>
      'Per accedere a Docker serve la password sudo. Inseriscila.';

  @override
  String get containerSudoPasswordIncorrect =>
      'La password sudo è errata oppure questo account non è autorizzato a usare sudo. Riprova.';

  @override
  String get copyPath => 'Copia percorso';

  @override
  String get customCmd => 'Comandi personalizzati';

  @override
  String get deleteServers => 'Elimina server in blocco';

  @override
  String get deleteDirRecursive =>
      'Elimina la cartella e tutto il suo contenuto';

  @override
  String get dirEmpty => 'Assicurati che la cartella sia vuota.';

  @override
  String get discoverSshServers => 'Trova server SSH';

  @override
  String get discoveryFailed => 'Scoperta fallita';

  @override
  String get distro => 'Distribuzione';

  @override
  String get diskHealth => 'Salute disco';

  @override
  String dl2Local(String fileName) {
    return 'Scaricare $fileName in locale?';
  }

  @override
  String get dockerEmptyRunningItems =>
      'Non ci sono container in esecuzione.\nQuesto potrebbe essere perché:\n- L\'utente di installazione di Docker non è lo stesso del nome utente configurato nell\'App.\n- La variabile d\'ambiente DOCKER_HOST non è stata letta correttamente. Puoi ottenerla eseguendo `echo \$DOCKER_HOST` nel terminale.';

  @override
  String get dockerProjectOther => 'Altri';

  @override
  String get dockerPruneTip =>
      'Rimuovi i dati inutilizzati per liberare spazio su disco';

  @override
  String get editVirtKeys => 'Tasti virtuali';

  @override
  String get editorHighlightTip =>
      'Le attuali prestazioni di evidenziazione del codice non sono ideali e possono essere disabilitate opzionalmente per migliorare.';

  @override
  String get envVars => 'Variabile d\'ambiente';

  @override
  String get extraArgs => 'Argomenti extra';

  @override
  String fileTooLarge(String file, String size, String sizeMax) {
    return 'Il file “$file” è di $size, oltre il limite di $sizeMax.';
  }

  @override
  String changedElsewhereOverwrite(String name) {
    return '\'$name\' è stato modificato altrove dopo l\'apertura. Sovrascriverlo?';
  }

  @override
  String fileChangedOverwrite(String file) {
    return '\'$file\' è stato modificato sul server dopo l\'apertura. Sovrascriverlo?';
  }

  @override
  String get fileDirGone => 'Questa cartella non è più qui';

  @override
  String get fileDirGoneTip => 'È stato eliminato o rinominato';

  @override
  String get fullScreen => 'Schermo intero';

  @override
  String get fullScreenAllServers => 'Tutti i server';

  @override
  String get fullScreenOneServer => 'Un server';

  @override
  String fullScreenConnectedFmt(int connected, int total) {
    return '$connected / $total connessi';
  }

  @override
  String get fullScreenExit => 'Esci da schermo intero';

  @override
  String get fullScreenJitter => 'Protezione burn-in';

  @override
  String get fullScreenTip =>
      'La modalità a schermo intero deve essere abilitata quando il dispositivo viene ruotato in modalità orizzontale? Questa opzione si applica solo alla scheda server.';

  @override
  String get goto => 'Vai a';

  @override
  String get homeTabs => 'Schede home';

  @override
  String get homeTabsCustomizeDesc =>
      'Personalizza quali schede appaiono nella home page e il loro ordine';

  @override
  String get image => 'Immagine';

  @override
  String get macDmgImportDenied =>
      'macOS non ha permesso di leggere i dati della versione precedente';

  @override
  String get macDmgImported => 'Dati della versione precedente importati';

  @override
  String get macDmgImportFailed =>
      'Impossibile leggere i dati della versione precedente';

  @override
  String get macDmgTitle => 'Versione DMG';

  @override
  String get showHiddenFiles => 'Mostra i file nascosti';

  @override
  String get sshKeyAlgorithm => 'Algoritmo';

  @override
  String get sshKeyComment => 'Commento';

  @override
  String get sshKeyGenerate => 'Genera coppia di chiavi';

  @override
  String get sshKeyGenerating => 'Generazione…';

  @override
  String sshKeyLockedFmt(String name) {
    return 'La chiave privata [$name] non è stata sbloccata.';
  }

  @override
  String get sshKeyPassphraseTip =>
      'Facoltativo. Una chiave con passphrase viene salvata cifrata e la passphrase è richiesta al primo uso della chiave.';

  @override
  String get sshKeyPassphraseWrong => 'Passphrase errata.';

  @override
  String get sshKeyPublicKey => 'Chiave pubblica';

  @override
  String get sshKeyPublicKeyTip =>
      'Aggiungi questa riga a ~/.ssh/authorized_keys sul server.';

  @override
  String get sshKeyRecommended => 'Consigliato';

  @override
  String get rememberKeyPassphrase => 'Ricorda le passphrase delle chiavi';

  @override
  String get rememberKeyPassphraseTip =>
      'Salva le passphrase delle chiavi private cifrate per non doverle reinserire dopo il riavvio. Disattivando l\'opzione, le passphrase salvate su questo dispositivo verranno rimosse.';

  @override
  String sshKeyUnlockTip(String name) {
    return 'Inserisci la passphrase della chiave privata [$name].';
  }

  @override
  String get ungrouped => 'Senza gruppo';

  @override
  String get containerReclaimable => 'Recuperabile';

  @override
  String get unused => 'Inutilizzato';

  @override
  String get dangling => 'Orfana';

  @override
  String get pruneUnusedImages => 'Rimuovi immagini inutilizzate';

  @override
  String get pruneDanglingImages => 'Rimuovi immagini orfane';

  @override
  String get pruneImages => 'Rimuovi immagini';

  @override
  String get unusedTaggedImages => 'Etichettate inutilizzate';

  @override
  String get pruneDanglingImagesTip => 'Rimuove solo le immagini orfane.';

  @override
  String get pruneUnusedImagesTip =>
      'Rimuove anche le immagini con tag non usate da alcun container.';

  @override
  String get includeUnusedVolumesTip =>
      'Rimuove anche i volumi non usati da alcun container.';

  @override
  String get pruneCommandPreview => 'Anteprima comando';

  @override
  String get pruneForceSshTip =>
      '-f salta la conferma interattiva ed è sempre attivo durante l\'esecuzione SSH.';

  @override
  String get pruneVolumes => 'Rimuovi volumi inutilizzati';

  @override
  String get pruneUnusedData => 'Rimuovi dati inutilizzati';

  @override
  String get pull => 'Pull';

  @override
  String get invalidHostFormat =>
      'Formato host non valido. Sono consentiti solo caratteri IPv4, IPv6 e di dominio.';

  @override
  String nameAlreadyExistsFmt(String name) {
    return '«$name» esiste già';
  }

  @override
  String get noJumpServerAvailable => 'Nessun jump server disponibile.';

  @override
  String get keepForeground => 'Mantieni l\'app in primo piano!';

  @override
  String get keepStatusWhenErr => 'Conserva l\'ultimo stato del server';

  @override
  String get keepStatusWhenErrTip =>
      'Solo in caso di errore durante l\'esecuzione dello script';

  @override
  String get keyAuth => 'Autenticazione chiave';

  @override
  String get lastFailure => 'Ultimo fallimento';

  @override
  String get lastSuccess => 'Ultimo successo';

  @override
  String get letterCache => 'Input da tastiera normale';

  @override
  String get letterCacheTip =>
      'Quando è attiva, l\'input passa attraverso l\'IME normale, il che può evitare i prompt della tastiera sicura nel terminale su alcuni sistemi.';

  @override
  String get linuxShellTip =>
      'Con quale shell parte un terminale. Vuoto ripristina /bin/sh.';

  @override
  String get linuxDnsTip =>
      'Server DNS. Lascia vuoto per usare i valori predefiniti.';

  @override
  String get linuxMirrorTip =>
      'Mirror dei pacchetti della distribuzione selezionata. Lascia vuoto per usare quello predefinito.';

  @override
  String linuxMirrorOf(String distro) {
    return 'Mirror di $distro';
  }

  @override
  String madeWithLove(String myGithub) {
    return 'Realizzato con ❤️ da $myGithub';
  }

  @override
  String get maxRetryCount =>
      'Numero massimo di tentativi di riconnessione al server';

  @override
  String get mirror => 'Duplica';

  @override
  String get needRestart => 'L\'app deve essere riavviata';

  @override
  String get newContainer => 'Nuovo container';

  @override
  String get noConnectionStatsData =>
      'Nessun dato di statistiche di connessione';

  @override
  String get noPrivateKeyTip =>
      'La chiave privata non esiste, potrebbe essere stata eliminata o c\'è un errore di configurazione.';

  @override
  String get noPromptAgain => 'Non chiedere di nuovo';

  @override
  String get openLastPath => 'Apri l\'ultimo percorso';

  @override
  String get openLastPathTip =>
      'Server diversi avranno log diversi e il log è il percorso di uscita';

  @override
  String get parseContainerStatsTip =>
      'L\'analisi dello stato di occupazione di Docker è relativamente lenta.';

  @override
  String get privateKey => 'Chiave privata';

  @override
  String privateKeyNotFoundFmt(String keyId) {
    return 'Chiave privata [$keyId] non trovata.';
  }

  @override
  String get bmcPowerOnAction => 'Accendi';

  @override
  String get bmcShutdown => 'Spegni';

  @override
  String get bmcForceOff => 'Spegnimento forzato';

  @override
  String get restart => 'Riavvia';

  @override
  String get bmcPowerCycle => 'Ciclo di alimentazione';

  @override
  String bmcPowerConfirm(String server, String resetType) {
    return 'Inviare a $server? Al servizio verrà chiesto \"$resetType\"';
  }

  @override
  String get bmcPowerDone => 'Lo stato di alimentazione è cambiato';

  @override
  String get bmcPowerAccepted =>
      'Accettato, ma lo stato di alimentazione non è cambiato. Un’operazione graduale dipende dal sistema operativo';

  @override
  String get bmcPowerUnsupported =>
      'Questo servizio non supporta questo tipo di operazione.';

  @override
  String get bmcUnauthorized => 'Il BMC ha rifiutato l\'account';

  @override
  String get bmcAccountMissing => 'Nessun account impostato per questo BMC';

  @override
  String get bmcPowerOn => 'Acceso';

  @override
  String get bmcPowerOff => 'Spento';

  @override
  String get bmcCertRejected =>
      'Certificato rifiutato — verificalo nelle impostazioni del server';

  @override
  String get bmcNotAService => 'Nessun servizio Redfish a questo indirizzo';

  @override
  String get bmcNoSystem => 'Il servizio non ha segnalato alcun sistema.';

  @override
  String get bmcSensorsTruncated => 'Sono mostrati solo i primi sensori';

  @override
  String get bmcMultipleSystems => 'Viene mostrato solo il primo sistema';

  @override
  String get bmcTip =>
      'Il BMC è un computer a sé sulla scheda madre, raggiungibile quando il sistema operativo dell\'host non lo è. Configurato qui, riporta stato di alimentazione e sensori hardware mentre il server è spento o bloccato. Richiede Redfish, presente sulla maggior parte dell\'hardware enterprise dal 2016 circa.';

  @override
  String get bmcCert => 'Certificato';

  @override
  String get bmcCertPinned => 'Verificato e fissato';

  @override
  String get bmcCertUnreviewed =>
      'Non ancora verificato — tocca per vedere il certificato';

  @override
  String get bmcCertExpired => 'Scaduto.';

  @override
  String get bmcAddrInvalid =>
      'L\'indirizzo del BMC deve essere un URL, ad es. https://10.0.0.9';

  @override
  String privateKeyFileUnreadable(String path, String reason) {
    return 'Impossibile leggere il file della chiave privata $path: $reason';
  }

  @override
  String get pushToken => 'Token push';

  @override
  String get liveActivity => 'Attività live';

  @override
  String get liveActivityTip =>
      'Mostra le sessioni del terminale sulla schermata di blocco e nella Dynamic Island. Il nome del server e lo stato della connessione sono visibili senza sbloccare il dispositivo.';

  @override
  String get liveActivitySystemDisabled =>
      'iOS non lo consente. Gli interruttori si trovano in Impostazioni › ServerBox › Attività live e Impostazioni › Face ID e codice › Attività live.';

  @override
  String get proxyCommandNeedsLinux =>
      'ProxyCommand viene eseguito nell\'ambiente Linux di questo dispositivo. Installa prima un sistema Linux.';

  @override
  String get pvePasswordRequired =>
      'È richiesta la password PVE. Impostala nelle impostazioni del server.';

  @override
  String get pveOtpRequired =>
      'Su questo server PVE è attiva l\'autenticazione a due fattori. Inserisci il codice OTP.';

  @override
  String get pveOtpCodeRequired => 'Il codice OTP è obbligatorio.';

  @override
  String get pveOtpVerificationFailed =>
      'Verifica OTP non riuscita. Riprova con un codice nuovo.';

  @override
  String get pveOtpTitle => 'Verifica OTP';

  @override
  String get pveOtpLabel => 'Codice OTP';

  @override
  String get pveInvalidResponseBody =>
      'Il login PVE ha restituito un corpo della risposta non valido.';

  @override
  String get pveInvalidResponseData =>
      'La risposta di accesso a PVE non contiene un campo data valido.';

  @override
  String get pveMissingAuthTicket =>
      'Il login PVE è riuscito ma non è stato restituito alcun ticket di autenticazione.';

  @override
  String get pveLoadingConnect => 'Connessione...';

  @override
  String get pvePassword => 'Password PVE';

  @override
  String get pvePasswordHint =>
      'Necessaria anche quando usi l’autenticazione SSH con chiave.';

  @override
  String get read => 'Leggi';

  @override
  String get recentConnections => 'Connessioni recenti';

  @override
  String get rememberPwdInMem => 'Ricorda password in memoria';

  @override
  String get rememberPwdInMemTip =>
      'Questa password serve per gestire i container, sospendere il sistema e altre operazioni.';

  @override
  String get remotePath => 'Percorso remoto';

  @override
  String rootfsUpdateTip(
    String distro,
    String installed,
    String latest,
    String pm,
  ) {
    return 'È installato $distro $installed; è disponibile $latest. L’aggiornamento scarica di nuovo e sostituisce l’intero container, eliminando i dati di $pm.';
  }

  @override
  String linuxSystemInUse(String name) {
    return 'Chiudi i terminali su $name prima di eliminarlo';
  }

  @override
  String get rootfsSubtitle => 'Uno spazio utente Linux su questo dispositivo';

  @override
  String rootfsInstallTip(String distro, String version, int size) {
    return 'Scarica $distro $version (circa $size MB) e lo estrae su questo dispositivo.';
  }

  @override
  String get sameIdServerExist => 'Esiste già un server con lo stesso ID.';

  @override
  String get second => 's';

  @override
  String get serverFilesUnavailableTip =>
      'Per accedere ai file, connettiti a questo server via SSH oppure installa Monitor e attiva la sua API per i file.';

  @override
  String get back => 'Indietro';

  @override
  String get history => 'Cronologia';

  @override
  String get homeDir => 'Casa';

  @override
  String selected(int count) {
    return '$count selezionati';
  }

  @override
  String get sendTo => 'Invia a…';

  @override
  String get serverFuncBtns => 'Pulsanti funzione server';

  @override
  String get serverOrder => 'Ordine server';

  @override
  String get serverOverview => 'Panoramica dei server';

  @override
  String get serverOverviewTip =>
      'Mostra il riepilogo in cima all\'elenco dei server e la barra dei server sopra un server aperto';

  @override
  String get serverTabEmpty => 'Ancora nessun server';

  @override
  String get serverTabConnBadge =>
      'Numero di connessioni nella scheda del server';

  @override
  String get serverTabConnBadgeTip =>
      'Numero di server connessi, ad esempio 2/4.';

  @override
  String get serverTabRequired => 'La scheda server non può essere rimossa';

  @override
  String get shareCodeHint =>
      'Comunica queste cifre separatamente al destinatario. Non sono incluse nel codice QR.';

  @override
  String get shareCodePrompt => 'Codice a 6 cifre';

  @override
  String get shareCodeTitle => 'Codice monouso';

  @override
  String get shareExpired =>
      'Questa condivisione è scaduta. Richiedine una nuova.';

  @override
  String get shareImportFile => 'Da un file condiviso';

  @override
  String get shareImportTitle => 'Importa server condiviso';

  @override
  String get shareIncludesKey => 'La condivisione include la chiave privata.';

  @override
  String get shareOmittedBmc =>
      'Le credenziali BMC. L’indirizzo è incluso, ma le credenziali no.';

  @override
  String get shareOmittedJump =>
      'Il jump server, perché è salvato come server separato su questo dispositivo.';

  @override
  String get shareOmittedKeyPath =>
      'Il file della chiave, perché il suo percorso è valido solo su questo dispositivo.';

  @override
  String get shareOmittedMissingKey =>
      'La chiave privata, perché non è presente nell’archivio chiavi di questo dispositivo.';

  @override
  String get shareOmittedTip =>
      'Non incluso; il destinatario deve configurare:';

  @override
  String get sharePassphraseTip =>
      'Questa passphrase cifra il file. Il destinatario ne ha bisogno per importare il server e non può essere recuperata.';

  @override
  String shareQrTip(int minutes) {
    return 'I dati di connessione in questo codice QR sono cifrati. La condivisione scade tra $minutes minuti.';
  }

  @override
  String get shareScanQr => 'Scansiona un codice QR';

  @override
  String shareServerExists(String name) {
    return '“$name” su questo dispositivo usa già questo indirizzo. Importare comunque?';
  }

  @override
  String get shareTooBigForQr =>
      'Troppo grande per un codice QR. Condividilo invece come file.';

  @override
  String get shareTooNew =>
      'Questa condivisione è stata creata con una versione più recente di ServerBox. Aggiorna l’app per aprirla.';

  @override
  String get shareUnreadable =>
      'Questo non è un file di condivisione ServerBox valido.';

  @override
  String get shareVia => 'Condividi tramite';

  @override
  String get sftpDlPrepare => 'Preparazione alla connessione...';

  @override
  String get sftpEditorTip =>
      'Lascia vuoto per usare l’editor integrato nell’app. Puoi anche specificarne uno, ad esempio `vim` (si consiglia di usare la variabile d’ambiente `EDITOR`).';

  @override
  String get sftpRmrDirSummary =>
      'Usa `rm -r` per eliminare una cartella in SFTP.';

  @override
  String get sftpSSHConnected => 'SFTP connesso';

  @override
  String get sftpShowFoldersFirst => 'Mostra prima le cartelle';

  @override
  String get sftpUnavailableUseScp =>
      'Se questo host non ha il sottosistema SFTP, come molti dispositivi embedded, imposta il trasferimento file su SCP nelle impostazioni del server.';

  @override
  String get sshFileTransportTip =>
      'SFTP va bene per qualsiasi macchina attuale. Scegli SCP per un host vecchio o embedded il cui server SSH non ha il sottosistema SFTP: gli serve il comando `scp` e una shell che abbia anche le solite utilità per i file (`find`, `stat`, `mv`, `chmod`).';

  @override
  String get specifyDev => 'Specifica dispositivo';

  @override
  String get specifyDevTip =>
      'Il traffico di rete conta tutti i dispositivi; indicane uno qui';

  @override
  String get tempIsCelsiusTip =>
      'Se attivata, la temperatura viene interpretata in gradi Celsius anziché in millesimi di grado Celsius. Attivala solo se la temperatura viene mostrata in modo errato (ad esempio 0,1 °C invece di 58 °C).';

  @override
  String get diskCountsNetwork => 'Conta i file system di rete nel totale';

  @override
  String get diskCountsNetworkTip =>
      'I mount NFS, SMB e simili vengono sempre mostrati nell’elenco. La loro capacità appartiene a un’altra macchina, quindi per impostazione predefinita non rientra nel totale dei dischi. Questa opzione si applica solo quando lo stato viene raccolto via SSH; se viene raccolto tramite il Monitor, decide l’impostazione del Monitor.';

  @override
  String get diskCountsNetworkAgentTip =>
      'I mount NFS, SMB e simili vengono sempre mostrati nell’elenco. La loro capacità appartiene a un’altra macchina, quindi per impostazione predefinita non rientra nel totale dei dischi. Il Monitor usa questo totale anche per registrare la cronologia e valutare gli avvisi sui dischi.';

  @override
  String spentTime(String time) {
    return 'Tempo impiegato: $time';
  }

  @override
  String get sshConfigFound =>
      'È stata trovata una configurazione SSH nel sistema.';

  @override
  String get sshConfigImport => 'Importa configurazione SSH';

  @override
  String get sshConfigImportPermission =>
      'Consenti di leggere ~/.ssh/config e importare automaticamente le impostazioni dei server che contiene?';

  @override
  String get sshConfigImportTip =>
      'Chiedi di leggere ~/.ssh/config alla prima creazione del server';

  @override
  String sshHostKeyChangedDesc(String serverName) {
    return 'La chiave host SSH di $serverName è cambiata. Continua solo se sei certo di fidarti di questo server.';
  }

  @override
  String get sshHostKeyType => 'Tipo chiave host SSH';

  @override
  String get sshKnownHostKeys => 'Host conosciuti';

  @override
  String get sshKnownHostKeysTip =>
      'Le chiavi host che questa app ha accettato';

  @override
  String sshHostKeyNewDesc(String serverName) {
    return 'È stata ricevuta una nuova chiave host SSH da $serverName. Controlla l’impronta prima di decidere se fidarti.';
  }

  @override
  String sshHostKeyStoredFingerprint(String fingerprint) {
    return 'Impronta digitale memorizzata: $fingerprint';
  }

  @override
  String get sshVerificationCode => 'Codice di verifica';

  @override
  String get sshConfigManualSelect =>
      'Vuoi selezionare manualmente il file di configurazione SSH?';

  @override
  String get sshConfigPermissionDenied =>
      'Impossibile accedere al file di configurazione SSH a causa dei permessi macOS.';

  @override
  String get sshTermHelp =>
      'Quando il terminale è scorrevole, trascinare orizzontalmente può selezionare il testo. Cliccando il pulsante tastiera accende/spegne la tastiera. L\'icona file apre il percorso corrente SFTP. Il pulsante appunti copia il contenuto quando il testo è selezionato e incolla il contenuto dagli appunti nel terminale quando nessun testo è selezionato e c\'è contenuto negli appunti. L\'icona codice incolla snippet di codice nel terminale ed esegue.';

  @override
  String get sshVirtualKeyAutoOff =>
      'Commutazione automatica dei tasti virtuali';

  @override
  String get supportFmtArgs =>
      'Sono supportati i seguenti parametri di formattazione:';

  @override
  String get suspendTip =>
      'La funzione suspend richiede i permessi root e il supporto di systemd.';

  @override
  String switchTo(String val) {
    return 'Passa a $val';
  }

  @override
  String get syncedData => 'Dati sincronizzati';

  @override
  String get syncSecrets => 'Password sudo e chiavi API';

  @override
  String get keyPassphrases => 'Passphrase delle chiavi';

  @override
  String get syncFiles => 'Font, immagini e skill';

  @override
  String get syncRemoteTooNew =>
      'I dati sincronizzati provengono da una versione più recente di ServerBox. Aggiorna l\'app per continuare la sincronizzazione.';

  @override
  String get syncPasswordMismatch =>
      'I dati sincronizzati sono cifrati con un\'altra password di backup. Inserisci la password di backup usata sugli altri dispositivi.';

  @override
  String get syncUnreachable =>
      'Impossibile connettersi al servizio di sincronizzazione. Controlla la connessione di rete e riprova.';

  @override
  String get termFontSizeTip =>
      'Questa impostazione influirà sulla dimensione del terminale (larghezza e altezza). Puoi ingrandire la pagina del terminale per regolare la dimensione del carattere della sessione corrente.';

  @override
  String get textScalerTip =>
      '1.0 => 100% (dimensione originale), funziona solo su parte del carattere della pagina server, non si consiglia di cambiare.';

  @override
  String get times => 'Volte';

  @override
  String get trySudo => 'Prova a usare sudo';

  @override
  String get sudoPromptNotFound =>
      'Nessuna richiesta di password sudo è attiva.';

  @override
  String get updateServerStatusInterval =>
      'Intervallo di aggiornamento stato server';

  @override
  String get useNoPwd => 'Non usare una password';

  @override
  String get usePodmanByDefault => 'Usa Podman per impostazione predefinita';

  @override
  String get priority => 'Priorità';

  @override
  String get used => 'Usato';

  @override
  String get viewDetails => 'Visualizza dettagli';

  @override
  String get virtKeyHelpIME => 'Accendi/spegni la tastiera';

  @override
  String get virtKeyHelpSFTP => 'Apri la directory corrente in SFTP.';

  @override
  String get virtKeyHelpSnippet =>
      'Scegli uno snippet ed eseguilo in questo terminale.';

  @override
  String get virtKeyHelpTmux =>
      'Passa da una sessione o finestra tmux all\'altra.';

  @override
  String get virtKeyIntroActions => 'Scorciatoie';

  @override
  String get virtKeyIntroActionsTip =>
      'Questi tasti non scrivono, aprono qualcosa. Tienine premuto uno per leggere cosa fa.';

  @override
  String get virtKeyIntroCustomizeTip =>
      'Nelle impostazioni del terminale puoi riordinarli, attivarne altri (file, sudo, F1–F12…) o nascondere quelli che non usi mai.';

  @override
  String get virtKeyIntroModifiers => 'Modificatori';

  @override
  String get virtKeyIntroModifiersTip =>
      'Toccane uno per attivarlo, poi tocca una lettera sulla tastiera. Vale solo per quel tasto.';

  @override
  String get virtKeyIntroNav => 'Navigazione';

  @override
  String get virtKeyIntroNavTip =>
      'Questi tasti spostano il cursore. Tieni premuta una freccia per ripeterla.';

  @override
  String get virtKeyIntroSelect =>
      'Finché il terminale ha qualcosa da scorrere, trascinando in orizzontale selezioni il testo.';

  @override
  String get virtKeyRows => 'Righe mostrate insieme';

  @override
  String get virtKeyRowsTip =>
      'Il resto va su una pagina a parte, che si scorre lateralmente.';

  @override
  String get waitConnection => 'Attendi che la connessione venga stabilita.';

  @override
  String get wakeLock => 'Mantieni sveglio';

  @override
  String get watchNotPaired => 'Nessun Apple Watch associato';

  @override
  String get webdavSettingEmpty => 'Impostazione WebDav vuota';

  @override
  String get whenOpenApp => 'All\'apertura dell\'app';

  @override
  String get wolTip =>
      'Dopo aver configurato WOL (Wake-on-LAN), viene inviata una richiesta WOL ogni volta che il server è connesso.';

  @override
  String get write => 'Scrivi';

  @override
  String get writeScriptFailTip =>
      'Scrittura dello script fallita, forse a causa di mancanza di permessi o la directory non esiste.';

  @override
  String get sshPasswordChangeRequiredTip =>
      'La password è scaduta. Apri il terminale per cambiarla, quindi aggiorna la password salvata.';

  @override
  String get writeScriptTip =>
      'Solo per i server connessi tramite SSH: dopo la connessione, uno script verrà scritto in `~/.config/server_box` \n | `/tmp/server_box` per monitorare lo stato del sistema. Puoi rivedere il contenuto dello script.';

  @override
  String get menuGitHubRepository => 'Repository GitHub';

  @override
  String get podmanDockerEmulationDetected =>
      'Rilevata emulazione Docker Podman. Passa a Podman nelle impostazioni.';

  @override
  String get betaTip =>
      'Questa funzione è ancora in beta. Il funzionamento non è garantito.';

  @override
  String get portForward_startPrompt =>
      'Aggiungi una regola di port forwarding per iniziare';

  @override
  String get portForward_localHost => 'Host locale';

  @override
  String get portForward_localPort => 'Porta locale';

  @override
  String get portForward_remoteHost => 'Host remoto';

  @override
  String get portForward_remotePort => 'Porta remota';

  @override
  String portForward_deleteConfirmFmt(String name) {
    return 'Eliminare $name?';
  }

  @override
  String get sponsor => 'Sponsor';

  @override
  String get sortByJoinTime => 'Per data di aggiunta';

  @override
  String get tmuxAutoAttach => 'Collegamento automatico a tmux';

  @override
  String get tmuxAuto => 'tmux automatico';

  @override
  String get tmuxAutoTip =>
      'Avvia o collega tmux automaticamente quando ci si connette via SSH';

  @override
  String get tmuxSessionSelector => 'Selettore di sessione';

  @override
  String get tmuxSessionSelectorTip =>
      'Mostra il selettore di sessione alla connessione';

  @override
  String get tmuxDefaultSessionName => 'Nome sessione predefinito';

  @override
  String get tmuxSessionName => 'Nome della sessione';

  @override
  String get tmuxNewSession => 'Nuova sessione';

  @override
  String get tmuxNewWindow => 'Nuova finestra';

  @override
  String get tmuxNoWindowsFound => 'Nessuna finestra trovata';

  @override
  String tmuxWindowCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count finestre',
      one: '1 finestra',
    );
    return '$_temp0';
  }

  @override
  String get tmuxAttached => 'Collegata';

  @override
  String get tmuxSkip => 'Salta';

  @override
  String get tmuxNotAvailable => 'tmux non è disponibile';

  @override
  String containerSegmentsMismatch(int count) {
    return 'Numero imprevisto di segmenti nella risposta del container: $count';
  }

  @override
  String get containerOperationInProgress =>
      'È già in corso un\'altra operazione sul container';

  @override
  String processCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count processi',
      one: '1 processo',
    );
    return '$_temp0';
  }

  @override
  String get processParseUnsupportedOutput =>
      'Il formato dell’elenco dei processi non è supportato.';

  @override
  String get processParseInvalidRows =>
      'Non è stato possibile leggere alcune voci dei processi.';

  @override
  String get processParseInvalidWindowsJson =>
      'Non è stato possibile leggere la risposta dei processi Windows.';

  @override
  String get processParseInvalidWindowsRows =>
      'Non è stato possibile leggere alcune voci dei processi Windows.';

  @override
  String get processKillTargetChanged =>
      'Il processo è cambiato o terminato. Aggiorna l’elenco e riprova.';

  @override
  String get processSearchHint => 'Nome, utente o PID';

  @override
  String processShowKernelThreads(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Mostra $count thread del kernel',
      one: 'Mostra 1 thread del kernel',
    );
    return '$_temp0';
  }

  @override
  String get processForceKill => 'Termina forzatamente';

  @override
  String get processStarted => 'Avviato';

  @override
  String get processThreads => 'Thread';

  @override
  String get watchServers => 'Server sull\'orologio';

  @override
  String get watchServersTip =>
      'L’orologio interroga il Monitor da solo, quindi si possono scegliere solo i server che hanno il Monitor.';

  @override
  String get watchNoMonitorServer => 'Nessun server ha il Monitor configurato.';

  @override
  String get legacyStatusGoneTitle => 'Gli URL di stato non funzionano più';

  @override
  String get legacyStatusGoneBody =>
      'L\'app per l\'orologio e i widget leggevano un indirizzo `/status` scritto a mano. Quell\'endpoint è stato rimosso: restituiva solo valori correnti come testo, ed è per questo che non hanno mai potuto mostrare un grafico.\n\nOra leggono l\'API autenticata del Monitor, disegnano gli andamenti e restano sincronizzati con l\'app da soli. Configura il server una volta nell\'app e ogni orologio e widget lo riprenderà.';

  @override
  String get services => 'Servizi';

  @override
  String get status => 'Stato';

  @override
  String get enable => 'Abilita';

  @override
  String get disable => 'Disabilita';

  @override
  String get starting => 'Avvio in corso';

  @override
  String get stopping => 'Arresto in corso';

  @override
  String get serviceManagerUnsupported => 'Gestore dei servizi non supportato';

  @override
  String get serviceManagerUnsupportedTip =>
      'Questo server usa un gestore che ServerBox non supporta ancora. Sono supportati systemd, procd e OpenRC.';

  @override
  String serviceManagerFmt(String manager) {
    return 'Gestito da $manager';
  }

  @override
  String get serviceListFailed => 'Impossibile elencare i servizi';

  @override
  String get serviceDetailsUnavailable =>
      'Alcuni dettagli dei servizi non sono disponibili';

  @override
  String get serviceDetailsUnavailableTip =>
      'L\'elenco è utilizzabile, ma il gestore non ha restituito tutte le informazioni sullo stato o sull\'avvio.';

  @override
  String get systemdUserScopeMissing => 'Le unità utente non sono elencate';

  @override
  String get systemdUserScopeMissingTip =>
      'Questo account non ha un bus di sessione utente sul server, quindi vengono mostrate solo le unità di sistema.';

  @override
  String get serviceSearchHint => 'Nome dell\'unità';

  @override
  String get serviceNeedsAttention => 'Richiede attenzione';

  @override
  String serviceOtherUnits(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count altre unità',
      one: '1 altra unità',
    );
    return '$_temp0';
  }

  @override
  String get serviceUnit => 'Unità';

  @override
  String get serviceUnitType => 'Tipo';

  @override
  String get serviceScope => 'Ambito';

  @override
  String get serviceStartup => 'Avvio';

  @override
  String serviceUpFor(String duration) {
    return 'Attivo da $duration';
  }

  @override
  String serviceDownFor(String duration) {
    return 'Fermo da $duration';
  }

  @override
  String serviceNextIn(String duration) {
    return 'Prossima esecuzione tra $duration';
  }

  @override
  String serviceStoppedAgo(String duration) {
    return 'Arrestato $duration fa';
  }

  @override
  String serviceExitStatus(int code) {
    return 'stato di uscita $code';
  }

  @override
  String get serviceFullJournal => 'Journal completo';

  @override
  String get serviceUnitFile => 'File dell\'unità';

  @override
  String serviceJournalRecent(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Ultime $count righe',
      one: 'Ultima riga',
    );
    return '$_temp0';
  }

  @override
  String get serviceJournalUnreadable =>
      'Questo account non può leggere il journal';

  @override
  String get serverUnreachable =>
      'Impossibile eseguire un comando su questo server';

  @override
  String get containerNoRuntime => 'Nessun runtime per container qui';

  @override
  String get containerNoRuntimeTip =>
      'Né `docker` né `podman` hanno risposto su questa macchina. Se uno dei due è installato per un altro account, attiva «Prova a usare sudo» nelle impostazioni.';

  @override
  String get containerUnreadable =>
      'Il runtime dei container ha risposto in un formato inatteso';

  @override
  String get power => 'Alimentazione';

  @override
  String get fan => 'Ventola';

  @override
  String get clockSpeed => 'Frequenza';

  @override
  String get vendor => 'Produttore';

  @override
  String get continueInTerminal => 'Continua nel terminale';

  @override
  String get askAiRiskUnknown => 'Non classificato';

  @override
  String get agentLocalExec => 'Esegui comandi su questo dispositivo';

  @override
  String get agentLocalExecTip =>
      'Consente all’Agent di lavorare sulla macchina che esegue ServerBox. I suoi comandi seguono la modalità di permessi';

  @override
  String get agentLocalExecRootfsTip =>
      'Lascia che l’Agent lavori in locale, limitato al container Linux installato da ServerBox';

  @override
  String get agentRedact => 'Nascondi i segreti prima dell’invio';

  @override
  String macDmgImportedPartly(String path) {
    return 'Dati della versione installata in precedenza importati. I file scaricati sono rimasti in $path.';
  }

  @override
  String get bmcAccount => 'Account';

  @override
  String get bmcAccountUnset =>
      'Nessuno selezionato: tocca per sceglierne o crearne uno';

  @override
  String bmcAccountShared(int count) {
    return 'Usato da $count server';
  }

  @override
  String get bmcAccounts => 'Account BMC';

  @override
  String get bmcAccountSharedTip => 'Modificarlo cambia ciò che usano tutti.';

  @override
  String bmcAccountInUse(int count) {
    return '$count server lo usano. Mantengono l\'indirizzo e perdono l\'account.';
  }

  @override
  String get bmcStaleWrite =>
      'Il BMC è cambiato durante la scrittura. Riprova.';

  @override
  String get bmcWriteInProgress => 'È già in corso un\'altra scrittura BMC.';

  @override
  String get privacyBlur => 'Privacy in background';

  @override
  String get privacyBlurTip =>
      'Nascondi il contenuto dell\'app nel selettore app';

  @override
  String get floatReturnToTab => 'Torna alla scheda';

  @override
  String get termInFloatWindow => 'Questo terminale è nella finestra mobile';

  @override
  String get globeEnabledTip =>
      'Disegna i server su un globo, dove sono i loro indirizzi. Spento rimuove il pulsante e ferma ogni ricerca.';

  @override
  String get geoShardsConsentAttribution =>
      'Geolocalizzazione IP di [DB-IP](https://db-ip.com), CC BY 4.0.';

  @override
  String get geoMissPrivate => 'Indirizzo privato';

  @override
  String get geoMissNoData => 'Nessun dato di posizione';

  @override
  String get globeGuide =>
      'Tocca qui per vedere i server su un globo, dove si trovano i loro indirizzi.';

  @override
  String get publicIp => 'IP pubblico';

  @override
  String get geoData => 'Dati a livello di città';

  @override
  String get geoDataTip =>
      'Dopo il download, tutte le ricerche geografiche usano i dati archiviati su questo dispositivo. Al servizio di download non vengono inviati né gli indirizzi dei server né l’attività di ricerca.';

  @override
  String get geoDataMissing => 'Non scaricati';

  @override
  String get geoDataUnreachable => 'Impossibile recuperare i dati.';

  @override
  String get geoDataRemoveFailed => 'Impossibile eliminare i dati.';

  @override
  String geoDataCurrent(String month) {
    return '$month è già installato.';
  }

  @override
  String geoDataConsent(String download, String disk) {
    return '**Download: $download · Spazio sul dispositivo: $disk.** Il set di dati completo viene archiviato su questo dispositivo e tutte le successive ricerche geografiche avvengono in locale. Al servizio di download non vengono inviati né gli indirizzi dei server né l’attività di ricerca.\n\nAggiornato ogni mese. Una versione più recente sostituisce i dati installati senza conservare una copia aggiuntiva. Puoi eliminarli in qualsiasi momento.';
  }

  @override
  String get benchmark => 'Benchmark';

  @override
  String get benchmarkNoRuns => 'Nessun benchmark eseguito.';

  @override
  String get benchmarkRunning => 'Benchmark in corso';

  @override
  String get benchmarkStartFailed => 'Impossibile avviare il benchmark';

  @override
  String get benchmarkCancelConfirm =>
      'Interrompere questo benchmark? Tutte le misurazioni raccolte finora andranno perse.';

  @override
  String get benchmarkDeleteConfirm =>
      'Eliminare il risultato di questo benchmark?';

  @override
  String get benchmarkNothingSelected =>
      'Tutte le fasi sono disattivate. Verranno raccolte solo le informazioni di sistema e saranno necessari pochi secondi.';

  @override
  String get benchmarkDiskTip =>
      'fio con quattro dimensioni dei blocchi; circa 3 minuti. Scrive un file di test da 2 GB nella directory di lavoro e richiede altrettanto spazio libero.';

  @override
  String get benchmarkNetworkTip =>
      'iperf3 verso server pubblici; circa 4 minuti.';

  @override
  String get benchmarkReducedNetwork => 'Meno località';

  @override
  String benchmarkReducedNetworkTip(String full, String reduced) {
    return 'Tre località invece di sette. Il traffico stimato scende da $full a $reduced.';
  }

  @override
  String get benchmarkCpuTip =>
      'Scarica Geekbench, un programma proprietario, e pubblica il risultato su una pagina pubblica di geekbench.com, inclusi modello della CPU, numero di core e memoria.';

  @override
  String get benchmarkIpInfoTip =>
      'Invia l\'indirizzo pubblico di questo server a ip-api.com tramite HTTP non crittografato.';

  @override
  String get benchmarkIpInfo => 'Cerca proprietario IP';

  @override
  String get benchmarkPreferBin => 'Scarica fio e iperf3';

  @override
  String get benchmarkPreferBinTip =>
      'Li scarica da GitHub invece di usare i pacchetti dell\'host. Attiva questa opzione solo se nessuno dei due è installato sull\'host.';

  @override
  String get benchmarkWorkDir => 'Directory di lavoro';

  @override
  String get benchmarkWorkDirTip =>
      'Determina quale file system viene misurato dal test del disco. Se vuota, usa la directory home dell\'account di accesso.';

  @override
  String get benchmarkAdvanced => 'Avanzate';

  @override
  String get benchmarkCompare => 'Confronta';

  @override
  String get benchmarkRerun => 'Riesegui';

  @override
  String get benchmarkThroughput => 'Velocità di trasferimento';

  @override
  String get benchmarkBlockSize => 'Blocco';

  @override
  String get benchmarkPeakDisk => 'Picco disco';

  @override
  String get benchmarkBestDown => 'Miglior download';

  @override
  String get benchmarkPublicBadge => 'Pubblico su geekbench.com';

  @override
  String get benchmarkPlainHttpBadge => 'HTTP in chiaro';

  @override
  String get benchmarkPublic => 'Pubblico';

  @override
  String get benchmarkCopySummary => 'Riepilogo Markdown';

  @override
  String get benchmarkCopyJson => 'JSON grezzo';

  @override
  String get benchmarkFilterIssues => 'Problemi';

  @override
  String get benchmarkPickCompare => 'Scegli esecuzione da confrontare';

  @override
  String get benchmarkNoComparable =>
      'Servono almeno due esecuzioni completate per il confronto.';

  @override
  String benchmarkEstimatedTime(int minutes) {
    return 'Circa $minutes min';
  }

  @override
  String benchmarkEstimatedTraffic(String size) {
    return 'Circa $size di traffico';
  }

  @override
  String get benchmarkPhaseSystem => 'Lettura delle informazioni di sistema';

  @override
  String get benchmarkPhaseDisk => 'Test del disco';

  @override
  String get benchmarkPhaseNetwork => 'Test della rete';

  @override
  String get benchmarkPhaseCpu => 'Test della CPU';

  @override
  String get benchmarkPhaseDone => 'Completamento';

  @override
  String get benchmarkResultUnreadable =>
      'Non è stato possibile leggere questo risultato come JSON. Il testo originale è riportato di seguito.';

  @override
  String get benchmarkViewOnGeekbench => 'Visualizza su Geekbench';

  @override
  String get benchmarkSingleCore => 'Single-core';

  @override
  String get benchmarkMultiCore => 'Multi-core';

  @override
  String get benchmarkIops => 'IOPS';

  @override
  String get benchmarkSend => 'Upload';

  @override
  String get benchmarkRecv => 'Download';

  @override
  String get benchmarkLatency => 'Latenza';

  @override
  String get benchmarkVirt => 'Virtualizzazione';

  @override
  String get benchmarkRawLog => 'Registro di esecuzione';

  @override
  String benchmarkUpstream(String version) {
    return 'Basato su Yet Another Bench Script ($version)';
  }

  @override
  String get benchmarkPhaseStarting => 'Avvio';

  @override
  String get benchmarkNoOutputYet =>
      'Ancora nessun output. Prima di mostrare la prima riga, YABS verifica che google.com e icanhazip.com siano raggiungibili. Sulle reti che bloccano uno dei due siti, questa operazione può richiedere diversi minuti.';

  @override
  String get tagsEmptyTip =>
      'Nessun tag. Aggiungine uno modificando un server e apparirà qui.';

  @override
  String get benchmarkNoServers =>
      'Aggiungi prima un server, poi torna per eseguire il benchmark.';

  @override
  String get schemaTooNewTitle => 'Questi dati sono più recenti dell’app';

  @override
  String schemaTooNewBody(int stored, int supported) {
    return 'Sono stati scritti da una versione più recente di ServerBox (archiviazione v$stored); questa versione può leggere fino a v$supported. Non è stato modificato nulla.';
  }

  @override
  String get schemaTooNewReinstall =>
      'Reinstalla la versione più recente per aprire tutto come prima.';

  @override
  String get schemaTooNewPwdRepeat => 'Ripeti la password';

  @override
  String get schemaTooNewPwdMismatch => 'Le password non coincidono';

  @override
  String get schemaTooNewWipe => 'Elimina tutti i dati';

  @override
  String get schemaTooNewWipeConfirm =>
      'Tutti i server, le chiavi, gli snippet e le impostazioni su questo dispositivo verranno eliminati senza possibilità di annullare l’operazione. Un backup esportato qui sarebbe l’unica copia rimasta.';

  @override
  String get schemaTooNewWipeDone =>
      'Dati eliminati. Riapri l’app per ricominciare da zero.';

  @override
  String get schemaTooNewWipeFailed =>
      'Non è stato possibile eliminare alcuni dati e questa versione non può ancora aprire ciò che rimane. Reinstalla la versione più recente per accedervi.';

  @override
  String get systemUsers => 'Utenti';

  @override
  String get userManagerLinuxOnly =>
      'La gestione degli utenti di sistema attualmente supporta solo i server Linux.';

  @override
  String get userRegularAccount => 'Normale';

  @override
  String get userCurrentAccount => 'Account corrente';

  @override
  String get userSystemAccount => 'Account di sistema';

  @override
  String get userUid => 'UID';

  @override
  String get userLoginStatus => 'Stato';

  @override
  String get userLoginEnabled => 'Accesso abilitato';

  @override
  String get userDetailAccount => 'Account';

  @override
  String get userDetailSecurity => 'Sicurezza';

  @override
  String get userSshKeys => 'Chiavi SSH';

  @override
  String get userExpires => 'Scadenza';

  @override
  String get userNever => 'Mai';

  @override
  String get userPasswordSet => 'Impostata';

  @override
  String get userPasswordLocked => 'Bloccata';

  @override
  String get userPasswordNone => 'Nessuna';

  @override
  String get userSuperuser => 'Superutente';

  @override
  String get userOpenShell => 'Apri shell';

  @override
  String get userRootChangesWarning =>
      'Le modifiche a root hanno effetto immediato su tutte le sessioni.';

  @override
  String get userComment => 'Commento';

  @override
  String get userPrimaryGroup => 'Gruppo principale';

  @override
  String get userSupplementaryGroups => 'Gruppi supplementari';

  @override
  String get userLoginShell => 'Shell di accesso';

  @override
  String get userCreateHome => 'Crea la directory home';

  @override
  String get userMoveHome =>
      'Sposta la directory home esistente quando cambia il percorso';

  @override
  String get userRemoveHome => 'Rimuovi la directory home';

  @override
  String get userPasswordCreateTip =>
      'Lascia vuota la password per creare un account con accesso tramite password bloccato.';

  @override
  String get userPasswordEditTip =>
      'Lascia vuota la password per mantenere quella esistente.';

  @override
  String funcUnavailableFmt(String func) {
    return '$func non è disponibile con la connessione di questo server.';
  }

  @override
  String get rangeLive => 'Dal vivo';

  @override
  String get diskIo => 'I/O disco';

  @override
  String get peak => 'picco';

  @override
  String get hardware => 'Hardware';

  @override
  String get cores => 'Core';

  @override
  String get historyNoStored =>
      'Solo il Monitor salva la cronologia. Con questa connessione, l’app mostra solo i dati raccolti da quando si è connessa.';

  @override
  String get noHistoryYet => 'Nessuna misurazione';

  @override
  String get noData => 'nessun dato';

  @override
  String get from => 'Da';

  @override
  String get to => 'A';

  @override
  String get beyondRetention =>
      'Al di fuori dell’intervallo di dati conservati da questo Monitor';

  @override
  String agentRetentionFmt(String kept) {
    return 'Il Monitor conserva i dati per $kept';
  }

  @override
  String get agentServerTools => 'Strumenti server';

  @override
  String get agentServerToolsTip =>
      'Esegui comandi, leggi e scrivi file sui tuoi server, connettiti ad altri host via SSH e usa le funzioni proprie di ServerBox.';

  @override
  String get agentTerminalTools => 'Terminale';

  @override
  String get agentTerminalToolsTip =>
      'Nella sessione del terminale, leggi il contenuto visualizzato ed esegui comandi sul server corrispondente.';

  @override
  String get agentToolTerminalScreen => 'Leggi lo schermo';

  @override
  String get agentProviders => 'Provider';

  @override
  String get agentProvidersTip =>
      'Chiavi API, modelli e il modello di una nuova chat';

  @override
  String get agentToolsTip => 'Cosa può usare l\'Agent e i suoi server MCP';

  @override
  String get agentSnippetToolsTip =>
      'Elenca, aggiungi, modifica ed elimina gli snippet.';

  @override
  String get agentVirtToolsTip =>
      'Leggere le VM e i container caricati dalla scheda Virtualizzazione.';

  @override
  String get agentBenchmarkToolsTip =>
      'Leggere i risultati dei benchmark e, con la tua approvazione, avviarne o fermarne uno.';

  @override
  String get agentRemoteDesktopToolsTip =>
      'Elencare i profili desktop remoto e, con la tua approvazione, connettere o disconnettere.';

  @override
  String get agentSkills => 'Competenze';

  @override
  String get agentSkillsTip =>
      'Istruzioni per compiti specifici, installate da GitHub o da un link';

  @override
  String get agentPermissions => 'Permessi';

  @override
  String get agentEmptyHint => 'Esegui operazioni sul server.';

  @override
  String get agentTerminalEmptyHint =>
      'Leggi il contenuto del terminale attuale ed esegui comandi al suo interno.';

  @override
  String oldestSampleFmt(String time) {
    return 'campione più vecchio $time';
  }

  @override
  String get rangeEndsBeforeItStarts =>
      'La fine dell\'intervallo deve essere dopo il suo inizio.';

  @override
  String get samples => 'campioni';

  @override
  String get unavailable => 'non disponibile';

  @override
  String get metricUnavailableTip =>
      'Il resto della pagina non è interessato. Controlla sull\'host il comando da cui arriva questa lettura.';

  @override
  String get waitingFirstSample => 'In attesa del primo campione';

  @override
  String atTimeFmt(String time) {
    return 'alle $time';
  }

  @override
  String get stored => 'memorizzato';

  @override
  String lastSampleFmt(String ago) {
    return 'Ultimo campione: $ago';
  }

  @override
  String staleSinceFmt(String ago, String time) {
    return 'Tutto qui sotto è delle $time, $ago.';
  }

  @override
  String noDataBeforeFmt(String time) {
    return 'nessun dato prima delle $time';
  }

  @override
  String loadingRangeFmt(String range) {
    return 'Caricamento di $range…';
  }

  @override
  String noStoredHistoryFor(String metric) {
    return 'Nessuna cronologia archiviata per $metric';
  }

  @override
  String devicesFmt(int count) {
    return '$count dispositivi';
  }

  @override
  String devicesBusiestFmt(int count, String name) {
    return '$count dispositivi · $name il più carico';
  }

  @override
  String devicesPlottedFmt(int plotted, int total) {
    return '$plotted di $total dispositivi';
  }

  @override
  String sensorsHottestFmt(int count, String name) {
    return '$count sensori · $name il più caldo';
  }

  @override
  String get oneDeviceAtLeast => 'Almeno un dispositivo resta nel grafico.';

  @override
  String showAllFmt(int count) {
    return 'Mostra tutti ($count)';
  }

  @override
  String shownOfFmt(int shown, int total, String what) {
    return '$shown di $total $what';
  }

  @override
  String countOfFmt(int count, String what) {
    return '$count $what';
  }

  @override
  String get filesystems => 'File system';

  @override
  String get blockDevices => 'Dispositivi a blocchi';

  @override
  String get notMounted => 'Non montato';

  @override
  String get unitDevices => 'dispositivi';

  @override
  String get unitBatteries => 'batterie';

  @override
  String get unitCommands => 'comandi';

  @override
  String get hottest => 'il più caldo';

  @override
  String get oldest => 'il più vecchio';

  @override
  String get notApplicable => 'non applicabile';

  @override
  String get attributes => 'attributi';

  @override
  String get powerOnHours => 'Ore di accensione';

  @override
  String get powerCycles => 'Cicli di accensione';

  @override
  String get lifeLeft => 'Vita residua';

  @override
  String get lifetimeWrite => 'Scrittura totale';

  @override
  String get lifetimeRead => 'Lettura totale';

  @override
  String get averageErase => 'Cancellazioni medie';

  @override
  String get unsafeShutdowns => 'Spegnimenti anomali';

  @override
  String get diskAllPassed => 'tutti PASSED';

  @override
  String diskWarningFmt(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count avvisi',
      one: '1 avviso',
    );
    return '$_temp0';
  }

  @override
  String diskWrongOfFmt(int total, int wrong) {
    return '$wrong di $total dispositivi';
  }

  @override
  String get diskSmartSortedTip => 'Peggiori per primi';

  @override
  String readAgoFmt(String ago) {
    return 'letto $ago';
  }

  @override
  String processesFmt(int count) {
    return '$count processi';
  }

  @override
  String diskFailingFmt(int count) {
    return '$count in errore';
  }

  @override
  String get diskSmartOpenTip => 'Tocca per vedere i suoi attributi';

  @override
  String get cycle => 'Cicli';

  @override
  String get window => 'finestra';

  @override
  String ofFmt(String total) {
    return 'su $total';
  }

  @override
  String get serverDetailCards => 'Schede della pagina dettagli';

  @override
  String get connection => 'Connessione';

  @override
  String get transportNoneOn =>
      'Sono entrambi disattivati: questo server non può essere connesso.';

  @override
  String get thisDevice => 'Questo dispositivo';

  @override
  String get localServerTip =>
      'Legge direttamente questo dispositivo eseguendo qui lo script di stato. SSH e il Monitor monitor non vengono usati e le loro impostazioni vengono conservate.';

  @override
  String get localServerUnsupported =>
      'Questa piattaforma non può leggere questo dispositivo come server. Linux, Windows e la versione DMG di macOS possono farlo.';

  @override
  String get transportSectionOff =>
      'Disattivato. I campi qui sotto restano per quando lo riattiverai.';

  @override
  String get monitorAgent => 'Monitor';

  @override
  String get plainHttpEditTip =>
      'Credenziali e metriche attraversano la rete non cifrate. Tienilo su una LAN o su un indirizzo Tailscale, oppure metti il Monitor dietro TLS.';

  @override
  String get behaviour => 'Comportamento';

  @override
  String get optional => 'Facoltativo';

  @override
  String get sshAdvanced => 'SSH avanzate';

  @override
  String get sshAdvancedTip =>
      'Trasporto file, Mosh, percorso remoto, tipo di sistema';

  @override
  String get sshLegacyAlgorithms => 'Algoritmi obsoleti';

  @override
  String get appearanceAndPlace => 'Aspetto e luogo';

  @override
  String get appearanceAndPlaceTip => 'Logo, coordinate';

  @override
  String get statusCollection => 'Raccolta dello stato';

  @override
  String get statusCollectionTip =>
      'Quali comandi vengono eseguiti, comandi personalizzati, quale dispositivo leggere';

  @override
  String get tagNewHint => 'Nuovo tag';

  @override
  String tagCreateFmt(String tag) {
    return 'Crea #$tag';
  }

  @override
  String get scheduledTasks => 'Attività pianificate';

  @override
  String get scheduledTaskLinuxOnly =>
      'La gestione delle attività pianificate attualmente supporta solo i server Linux.';

  @override
  String get scheduledTaskUnavailable =>
      'crontab non è disponibile su questo server.';

  @override
  String get scheduledTaskPreserveTip =>
      'I commenti, le variabili di ambiente e le righe non riconosciute di questo crontab vengono mantenuti.';

  @override
  String get scheduledTaskSchedule => 'Pianificazione';

  @override
  String get scheduledTaskAdd => 'Aggiungi attività';

  @override
  String get scheduledTaskNextRun => 'Prossima esecuzione';

  @override
  String scheduledTaskNextInFmt(String time) {
    return 'tra $time';
  }

  @override
  String get scheduledTaskEnabled => 'Attivo';

  @override
  String get scheduledTaskCommentedOut => 'Commentata';

  @override
  String scheduledTaskSummaryFmt(int enabled, int total) {
    String _temp0 = intl.Intl.pluralLogic(
      enabled,
      locale: localeName,
      other: '$enabled attive',
      one: '1 attiva',
    );
    return '$total attività · $_temp0';
  }

  @override
  String get scheduledTaskFilterHint => 'Filtra attività';

  @override
  String get scheduledTaskPreserved => 'Righe conservate';

  @override
  String get scheduledTaskRaw => 'crontab grezzo';

  @override
  String get scheduledTaskEnableNow => 'Attiva ora';

  @override
  String get scheduledTaskEnableNowTip =>
      'Se disattivata, la riga viene scritta come commento.';

  @override
  String scheduledTaskEmptyFmt(String user) {
    return 'Nessuna attività pianificata per $user. Le attività aggiunte qui vengono scritte nel crontab dell\'account.';
  }

  @override
  String get scheduledTaskFieldMinute => 'Minuto';

  @override
  String get scheduledTaskFieldHour => 'Ora';

  @override
  String get scheduledTaskFieldDayOfMonth => 'Giorno del mese';

  @override
  String get scheduledTaskFieldMonth => 'Mese';

  @override
  String get scheduledTaskFieldDayOfWeek => 'Giorno della settimana';

  @override
  String get cronErrScheduleEmpty => 'È richiesta una pianificazione.';

  @override
  String get cronErrCommandEmpty => 'È richiesto un comando.';

  @override
  String get cronErrLineBreak =>
      'Una riga di crontab non può contenere interruzioni di riga.';

  @override
  String get cronErrMacro =>
      'Una macro è composta da una sola parola, ad esempio @reboot.';

  @override
  String get cronErrFieldCount =>
      'Una pianificazione cron contiene cinque campi oppure una macro, ad esempio @reboot.';

  @override
  String get cronAtBoot => 'All\'avvio';

  @override
  String get cronEveryMin => 'Ogni minuto';

  @override
  String cronEveryMinsFmt(int minutes) {
    return 'Ogni $minutes minuti';
  }

  @override
  String cronHourlyAtFmt(String minute) {
    return 'Ogni ora, al minuto $minute';
  }

  @override
  String cronEveryHoursFmt(int hours) {
    return 'Ogni $hours ore';
  }

  @override
  String cronEveryHoursAtFmt(int hours, String minute) {
    return 'Ogni $hours ore, al minuto $minute';
  }

  @override
  String cronDailyAtFmt(String time) {
    return 'Ogni giorno alle $time';
  }

  @override
  String cronWeekdaysAtFmt(String time) {
    return 'Nei giorni feriali alle $time';
  }

  @override
  String cronWeekdayAtFmt(String day, String time) {
    return 'Ogni $day alle $time';
  }

  @override
  String cronMonthlyAtFmt(int day, String time) {
    return 'Il giorno $day di ogni mese alle $time';
  }

  @override
  String get monitorSettings => 'Impostazioni del Monitor';

  @override
  String get monitorAgentDefault => 'Predefinito del Monitor';

  @override
  String get monitorNeedsRestart => 'Ha effetto dopo il riavvio del Monitor';

  @override
  String get monitorCollection => 'Raccolta';

  @override
  String get extendedInterval => 'Intervallo del ciclo esteso';

  @override
  String get idlePause => 'Sospendi quando non ci sono client in ascolto';

  @override
  String get idlePauseTip =>
      'Il ciclo esteso esegue smartctl, sensors e amd-smi. Sospenderlo quando nessun client richiede dati evita di riattivare un disco per dati che nessuno sta leggendo.';

  @override
  String get idlePauseThreshold => 'Inattivo dopo';

  @override
  String get monitorAlerts => 'Avvisi';

  @override
  String get monitoringRules => 'Regole di avviso';

  @override
  String get ruleMonitorType => 'Metrica';

  @override
  String get ruleThreshold => 'Soglia';

  @override
  String get ruleMatcher => 'Corrispondenza';

  @override
  String get ruleTip =>
      'Metrica: cpu / memory / swap / disk / network / temperature. Corrispondenza: cpu0 per un singolo core, used / free / avail per la memoria, rx / tx per la rete; per disco e temperatura viene ignorata. Soglia: un operatore di confronto e un valore, ad esempio >=80%, >=70c o >10m/s.';

  @override
  String get pushChannels => 'Canali di notifica';

  @override
  String get pushType => 'Tipo';

  @override
  String get pushRate => 'Limite di frequenza';

  @override
  String get pushHeaders => 'Intestazioni';

  @override
  String get pushSecretSet => 'Impostato nel Monitor, non mostrato';

  @override
  String get pushSecretKeep => 'Lascia vuoto per mantenerlo';

  @override
  String get pushTestTip =>
      'Invia una notifica tramite questo canale con le impostazioni attuali, salvate o meno.';

  @override
  String get pushTestSent => 'Il canale ha accettato la notifica';

  @override
  String get pushTestFailed => 'Il canale ha rifiutato la notifica';

  @override
  String get pushTestMessage => 'Notifica di prova da ServerBox Monitor';

  @override
  String get pushUnknownType =>
      'Questo Monitor non ha un mittente per questo tipo di canale, quindi le impostazioni non vengono mostrate. Puoi eliminarlo qui oppure modificarlo nel config.toml del Monitor.';

  @override
  String get pushJsonInvalid => 'non è un JSON valido';

  @override
  String get dataRetention => 'Conservazione dei dati';

  @override
  String get dataRetentionTip =>
      'Quando questa opzione è disattivata, il Monitor non elimina mai i dati e il suo database continua a crescere senza limiti.';

  @override
  String get retentionMetrics => 'Conserva metriche';

  @override
  String get retentionAlerts => 'Conserva avvisi';

  @override
  String get retentionCleanup => 'Esegui la pulizia ogni';

  @override
  String get retentionMaxDbSize => 'Limite delle dimensioni del database';

  @override
  String get corsOrigins => 'Origini consentite da CORS';

  @override
  String get corsOriginsTip =>
      'Origini dalle quali un pannello web può contattare questo Monitor. Se vuoto, sono consentite solo richieste dalla stessa origine.';

  @override
  String get monitorNoRemoteAccess =>
      'Questo Monitor rifiuta tramite HTTP non cifrato tutto ciò che va oltre il monitoraggio. Connettiti tramite HTTPS oppure consenti HTTP sia nel Monitor sia in questa app.';

  @override
  String get monitorAgentTooOld =>
      'Questo Monitor è più vecchio di quanto supportato da questa versione di ServerBox. Aggiorna il Monitor sul server.';

  @override
  String get monitorClientTooOld =>
      'Questo Monitor non supporta più questa versione di ServerBox. Aggiorna l\'app.';

  @override
  String get alerts => 'Avvisi';

  @override
  String get online => 'online';

  @override
  String get densityCards => 'Schede';

  @override
  String get densityRows => 'Righe';

  @override
  String get densityGrid => 'Griglia';

  @override
  String get statusLayoutStyle => 'Stile di layout';

  @override
  String get layoutStyleBento => 'Bento';

  @override
  String get layoutStyleCrisp => 'Crisp';

  @override
  String get connect => 'Connetti';

  @override
  String get disconnect => 'Disconnetti';

  @override
  String get searchServerTip =>
      'Cerca nomi e indirizzi — le due informazioni richieste per prime dall’editor.';

  @override
  String get addServerTip =>
      'Compilane uno, scansiona un codice QR oppure importa un file condiviso da qualcuno.';

  @override
  String get move => 'Sposta';

  @override
  String get moveToTop => 'Sposta all\'inizio';

  @override
  String get moveToBottom => 'Sposta alla fine';

  @override
  String get groupByTag => 'Raggruppa per tag';

  @override
  String get connecting => 'Connessione…';

  @override
  String get authShort => 'Autent.';

  @override
  String get remoteDesktopFitToWindow => 'Adatta alla finestra';

  @override
  String get remoteDesktopActualSize => 'Dimensioni effettive';

  @override
  String get remoteDesktopZoom => 'Ingrandimento';

  @override
  String get remoteDesktopViewOnly => 'Solo visualizzazione';

  @override
  String get remoteDesktopDisableViewOnly => 'Disattiva solo visualizzazione';

  @override
  String get remoteDesktopSendClipboardText => 'Invia testo degli appunti';

  @override
  String get remoteDesktopShowKeyboard => 'Mostra tastiera';

  @override
  String get remoteDesktopMoreControls => 'Altri controlli';

  @override
  String get remoteDesktopUseDirectPointer => 'Usa puntatore diretto';

  @override
  String get remoteDesktopUseTouchpadPointer => 'Usa puntatore del touchpad';

  @override
  String get remoteDesktopSendCtrlAltDelete => 'Invia Ctrl+Alt+Canc';

  @override
  String get remoteDesktopReconnect => 'Riconnetti';

  @override
  String get remoteDesktopFullScreen => 'Schermo intero';

  @override
  String get remoteDesktopExitFullScreen => 'Esci da schermo intero';

  @override
  String get remoteDesktopCloseSession => 'Chiudi sessione';

  @override
  String get remoteDesktopConnected => 'Connesso';

  @override
  String get remoteDesktopConnecting => 'Connessione in corso';

  @override
  String get remoteDesktopReconnecting => 'Riconnessione in corso';

  @override
  String get remoteDesktopDisconnected => 'Disconnesso';

  @override
  String get remoteDesktopGuideTouch => 'Touchpad';

  @override
  String get remoteDesktopGuideTouchTip =>
      'Un dito muove il puntatore come un touchpad e un tocco fa clic. Tocca con due dita per il clic destro, trascina con due dita per scorrere e pizzica per lo zoom. Tocca due volte e tieni il dito appoggiato per trascinare.';

  @override
  String get remoteDesktopGuideKeyboardTip =>
      'Apre la tastiera su schermo. Ciò che digiti viene inviato al desktop remoto.';

  @override
  String get remoteDesktopGuideViewOnlyTip =>
      'Smette di inviare puntatore e tasti, così puoi guardare senza fare clic per errore.';

  @override
  String get remoteDesktopGuideMoreTip =>
      'Qui trovi Ctrl+Alt+Canc, la riconnessione e i controlli che non entrano nella barra. Quando c’è spazio, lo schermo intero è un pulsante dedicato sulla barra.';

  @override
  String get remoteDesktopVncClipboardLatin1Only =>
      'Gli appunti VNC supportano solo testo Latin-1.';

  @override
  String get remoteDesktopAddProfile => 'Aggiungi profilo';

  @override
  String get remoteDesktopNoProfiles => 'Nessun profilo di desktop remoto';

  @override
  String get remoteDesktopAdd => 'Aggiungi desktop remoto';

  @override
  String get remoteDesktopEdit => 'Modifica desktop remoto';

  @override
  String get remoteDesktopDomain => 'Dominio (facoltativo)';

  @override
  String get remoteDesktopPassword => 'Password (facoltativa)';

  @override
  String get remoteDesktopSavePassword => 'Salva password';

  @override
  String get remoteDesktopSavePasswordTip =>
      'Salvata nel database cifrato. I backup includono le password salvate e sono sempre cifrati.';

  @override
  String get remoteDesktopShareSession => 'Condividi sessione';

  @override
  String get remoteDesktopProtocol => 'Protocollo';

  @override
  String get remoteDesktopUniqueName =>
      'I nomi dei profili devono essere univoci per questo server.';

  @override
  String get remoteDesktopNameRequired => 'Inserisci un nome per il profilo.';

  @override
  String get remoteDesktopHostRequired => 'Inserisci un host di destinazione.';

  @override
  String get remoteDesktopPortRequired => 'Inserisci una porta valida.';

  @override
  String get remoteDesktopUsernameRequired => 'Inserisci il nome utente RDP.';

  @override
  String get remoteDesktopNameInvalid =>
      'Il nome del profilo può avere al massimo 64 caratteri e non può contenere a capo.';

  @override
  String get remoteDesktopHostInvalid =>
      'L’host di destinazione non può contenere spazi o a capo.';

  @override
  String get remoteDesktopProtocolInvalid => 'Protocollo non supportato.';

  @override
  String get remoteDesktopCredentialInvalid =>
      'Nome utente e dominio possono avere al massimo 256 caratteri e non possono contenere a capo.';

  @override
  String get remoteDesktopVncPasswordHint =>
      'Il VNC classico usa solo i primi 8 caratteri';

  @override
  String get remoteDesktopVncPasswordAscii =>
      'Le password VNC classiche possono contenere solo caratteri ASCII.';

  @override
  String get remoteDesktopCertificateRequired =>
      'Conferma del certificato necessaria';

  @override
  String get remoteDesktopWaiting => 'In attesa del desktop…';

  @override
  String get remoteDesktopFailStandardRdpSecurityOnly =>
      'Il server offre solo Standard RDP Security (RC4), che non è supportato. In xrdp.ini imposta security_layer=tls (o negotiate) e assicurati che xrdp possa leggere il suo certificato TLS.';

  @override
  String get remoteDesktopFailServerCertificateMissing =>
      'Il server non ha un certificato TLS. Installane uno sul server; per xrdp, imposta certificate e key_file in xrdp.ini.';

  @override
  String get remoteDesktopFailClientCertificateRequired =>
      'Il server richiede un certificato client (accesso con smart card), che non è supportato.';

  @override
  String get remoteDesktopFailWrongCredentials =>
      'Nome utente o password errati.';

  @override
  String get remoteDesktopFailAccountLockedOut =>
      'L\'account è bloccato. Riprova più tardi o chiedi a un amministratore di sbloccarlo.';

  @override
  String get remoteDesktopFailAccountDisabled => 'L\'account è disabilitato.';

  @override
  String get remoteDesktopFailAccountExpired => 'L\'account è scaduto.';

  @override
  String get remoteDesktopFailPasswordExpired =>
      'La password è scaduta o deve essere cambiata. Cambiala prima sul server.';

  @override
  String get remoteDesktopFailLogonRestricted =>
      'L\'account non può accedere in questo orario o da questo dispositivo, oppure la sua password vuota non è consentita per l\'accesso remoto.';

  @override
  String get remoteDesktopFailRemoteLogonDenied =>
      'L\'account non è autorizzato ad accedere tramite Desktop remoto. Aggiungilo al gruppo Remote Desktop Users sul server.';

  @override
  String get remoteDesktopFailFreshCredentialsRequired =>
      'Il server non accetta credenziali salvate. Inserisci di nuovo la password.';

  @override
  String get remoteDesktopFailIdleTimeout =>
      'La sessione è stata disconnessa dopo il limite di inattività del server.';

  @override
  String get remoteDesktopFailSessionTimeLimit =>
      'La sessione ha raggiunto il limite di tempo del server.';

  @override
  String get remoteDesktopFailReplacedByOtherConnection =>
      'Un\'altra connessione ha preso il controllo di questa sessione.';

  @override
  String get remoteDesktopFailDisconnectedOnServer =>
      'La sessione è stata disconnessa sul server.';

  @override
  String get remoteDesktopFailLoggedOffByAdministrator =>
      'Un amministratore ha disconnesso l\'utente dalla sessione.';

  @override
  String get remoteDesktopFailLoggedOff =>
      'È stata effettuata la disconnessione dalla sessione.';

  @override
  String get remoteDesktopFailServerShutdown => 'Il server si sta spegnendo.';

  @override
  String get remoteDesktopFailServerReboot => 'Il server si sta riavviando.';

  @override
  String get remoteDesktopFailServerDeniedConnection =>
      'Il server ha rifiutato la connessione.';

  @override
  String get remoteDesktopFailLicensingFailed =>
      'La gestione licenze di Desktop remoto sul server non è riuscita. Controlla il server licenze e le licenze di accesso client (CAL).';

  @override
  String get remoteDesktopFailVncSecurityUnsupported =>
      'Il server VNC non offre alcun tipo di sicurezza supportato; sono supportati solo la password VNC o nessuno. Per TigerVNC, imposta SecurityTypes=VncAuth.';

  @override
  String get remoteDesktopFailPasswordRequired =>
      'Il server VNC richiede una password.';

  @override
  String get tcpTargetUnreachable =>
      'Il server non è riuscito a connettersi a questo indirizzo. Verifica che il servizio sia in esecuzione e in ascolto su quella porta.';

  @override
  String get sshTcpForwardingProhibited =>
      'Il server SSH ha rifiutato di inoltrare questa connessione. Controlla AllowTcpForwarding e PermitOpen nel suo sshd_config, e l\'eventuale opzione no-port-forwarding o permitopen sulla chiave in authorized_keys.';

  @override
  String get monitorRelayForbidden =>
      'Il Monitor ha rifiutato questa connessione: la password è cambiata oppure non accetta connessioni tramite HTTP non cifrato. Accedi di nuovo o connettiti tramite HTTPS.';

  @override
  String get remoteDesktopCertificateChanged =>
      'Il certificato del desktop remoto è cambiato';

  @override
  String get remoteDesktopTrustCertificate =>
      'Considerare attendibile il certificato?';

  @override
  String get remoteDesktopCertificateChangedTip =>
      'L\'impronta del certificato non corrisponde più al valore salvato. Verifica la nuova impronta prima di sostituire la fiducia.';

  @override
  String get remoteDesktopCertificateUnverifiedTip =>
      'Il sistema non ha potuto verificare questo certificato. Verifica la sua impronta SHA-256 prima di continuare.';

  @override
  String get remoteDesktopReplaceTrust => 'Sostituisci fiducia';

  @override
  String get remoteDesktopTrustReconnect =>
      'Considera attendibile e riconnetti';

  @override
  String get certTrust => 'Considera attendibile';

  @override
  String remoteDesktopDeleteProfile(String name) {
    return 'Eliminare il profilo di desktop remoto “$name”?';
  }

  @override
  String remoteDesktopReconnectAttempt(int attempt) {
    return 'Riconnessione ($attempt/3)…';
  }

  @override
  String remoteDesktopPreviousCertificate(String fingerprint) {
    return 'Considerato attendibile in precedenza\n$fingerprint';
  }

  @override
  String remoteDesktopCertificateSubject(String subject) {
    return 'Soggetto: $subject';
  }

  @override
  String remoteDesktopCertificateIssuer(String issuer) {
    return 'Emittente: $issuer';
  }

  @override
  String remoteDesktopCertificateValidity(String start, String end) {
    return 'Valido: $start – $end';
  }

  @override
  String get pveAuthToken => 'Token API';

  @override
  String get pveVersionLow =>
      'Questa funzionalità è attualmente nella fase di test ed è stata testata solo su PVE 8+. Usala con cautela.';

  @override
  String get pveTokenId => 'ID token';

  @override
  String get pveTokenSecret => 'Segreto del token';

  @override
  String get pveTokenTip =>
      'Crealo in PVE in Datacenter → Permessi → API Tokens. Servono VM.Audit, VM.PowerMgmt, VM.Console, VM.Snapshot, VM.Snapshot.Rollback, Datastore.Audit e Sys.Audit sui percorsi da mostrare; con la separazione dei privilegi attiva, assegnali al token stesso.';

  @override
  String pveTokenNoPrivileges(String account, String command) {
    return 'Il token $account non può vedere nulla su questo host. Un token con separazione dei privilegi non ha i permessi del suo utente; concedigliene sull\'host PVE:\n$command\noppure togli la spunta a «Privilege Separation» per il token.';
  }

  @override
  String pveUserNoPrivileges(String account, String command) {
    return '$account non può vedere nulla su questo host. Concedigli i permessi sull\'host PVE:\n$command';
  }

  @override
  String get pveTokenIdInvalid =>
      'L\'ID del token deve avere la forma user@realm!tokenid';

  @override
  String get pvePasswordAuthTip =>
      'Accede come utente SSH nel realm PAM, con la password SSH, oppure con la password PVE qui sotto quando SSH usa una chiave. Se serve, viene chiesto un codice a due fattori.';

  @override
  String get pveCertUnpinned =>
      'Nessuno confermato finora. Se non è firmato da una CA attendibile, la prossima connessione mostrerà il certificato per la conferma.';

  @override
  String get pveCertForget => 'Dimentica certificato';

  @override
  String get pveCertForgetTip =>
      'La prossima connessione mostrerà di nuovo il certificato PVE per la conferma.';

  @override
  String get virtualization => 'Virtualizzazione';

  @override
  String get virtGuests => 'Macchine virtuali';

  @override
  String get virtHosts => 'Host';

  @override
  String get virtCheckServer => 'Controlla questo server';

  @override
  String get virtCheckAll => 'Controlla tutti i server';

  @override
  String get virtProbeNotChecked => 'Non ancora controllato';

  @override
  String get virtProbeAbsent => 'Non è un host';

  @override
  String virtProbeContainer(String kind) {
    return 'Container $kind';
  }

  @override
  String get virtProbeContainerTip =>
      'Questo server gira in un container, quindi è un guest e non un host. Si gestisce dall\'host che lo esegue.';

  @override
  String get virtProbePve => 'PVE, non configurato';

  @override
  String virtPveSetupTip(String version) {
    return 'Su questo server è in esecuzione $version. Inserisci l\'accesso API nelle impostazioni del server (è consigliato un token API) per gestire qui le sue macchine virtuali e i suoi container.';
  }

  @override
  String get virtNoHosts => 'Nessun host di virtualizzazione';

  @override
  String get virtNoHostsTip =>
      'Un server con Proxmox VE e l\'accesso API inserito è un host, e lo è anche uno dove virsh risponde. Gli altri server si possono controllare dal selettore degli host.';

  @override
  String get virtNoGuests => 'Nessuna macchina virtuale o container';

  @override
  String get virtPaused => 'In pausa';

  @override
  String get virtStarting => 'Avvio…';

  @override
  String get virtStopping => 'Arresto…';

  @override
  String get virtRebooting => 'Riavvio…';

  @override
  String get virtMigrating => 'Migrazione…';

  @override
  String get virtBackingUp => 'Backup in corso…';

  @override
  String get virtResume => 'Riprendi';

  @override
  String get virtOverview => 'Panoramica';

  @override
  String get virtConsole => 'Console';

  @override
  String get virtConsoleNone => 'Nessuna console configurata per questo guest';

  @override
  String get virtConsoleGraphical => 'Grafica';

  @override
  String get virtVncPasswordNeeded => 'Questo display richiede una password';

  @override
  String get virtConsoleSerialTip =>
      'Apre la console seriale del guest con virsh sull\'host. Disconnetti, o Ctrl+], torna alla shell dell\'host.';

  @override
  String virtConsoleVia(String transport) {
    return 'tramite $transport';
  }

  @override
  String get virtConsoleEnterTip => 'Nessun output? Premi Invio';

  @override
  String virtConsoleAutoEnter(int seconds) {
    String _temp0 = intl.Intl.pluralLogic(
      seconds,
      locale: localeName,
      other: '$seconds secondi',
      one: '1 secondo',
    );
    return 'Invio verrà premuto tra $_temp0 per mostrare il prompt';
  }

  @override
  String get virtConsoleEnterNow => 'Ora';

  @override
  String get virtOffTip =>
      'Avviala per vedere qui CPU, memoria, disco e rete in tempo reale.';

  @override
  String get virtAllocated => 'Allocato';

  @override
  String virtRunningCount(int running, int total) {
    return '$running in esecuzione · $total in totale';
  }

  @override
  String get virtTemplate => 'Modello';

  @override
  String get virtAutostart => 'Si avvia con l\'host';

  @override
  String get virtErrUnreachable => 'Impossibile raggiungere questo host';

  @override
  String get virtErrNotConfigured =>
      'Le impostazioni PVE di questo server sono incomplete';

  @override
  String get virtErrNotConfiguredTip =>
      'Controlla l\'indirizzo e la password o il token API nelle impostazioni del server.';

  @override
  String get virtErrAuthFailed => 'L\'host ha rifiutato l\'accesso';

  @override
  String get virtErrCertUnconfirmed => 'Conferma il certificato dell\'host';

  @override
  String get virtErrCertChanged => 'Il certificato dell\'host è cambiato';

  @override
  String get virtErrRelayNotGranted =>
      'Il Monitor non apre connessioni TCP dal server tramite questo collegamento.';

  @override
  String get virtErrExecNotGranted => 'Il Monitor non esegue comandi';

  @override
  String get virtErrNotInstalled => 'virsh non è installato su questo server';

  @override
  String get virtErrServerRemoved => 'Questo server non esiste più';

  @override
  String get virtErrSudoRequired =>
      'sudo richiede una password per accedere a libvirt';

  @override
  String get virtErrSudoRejected => 'sudo ha rifiutato la password';

  @override
  String get virtErrInvalidResponse =>
      'L\'host ha risposto in una forma inattesa';

  @override
  String get virtErrActionFailed => 'L\'host ha rifiutato l\'azione';

  @override
  String get remoteSessionIdleTimeout => 'Chiudi quando lasciata';

  @override
  String get remoteSessionIdleTimeoutTip =>
      'Indica per quanto tempo un desktop remoto o la console di una VM resta connesso dopo che lo hai lasciato. Prima della chiusura compare un avviso: hai 10 secondi per mantenere la connessione.';

  @override
  String get remoteSessionKeepAlive => 'Mantieni';

  @override
  String get remoteSessionClosedAway => 'Chiuso per inattività';

  @override
  String remoteSessionClosingIn(int seconds) {
    return 'Chiusura tra $seconds s';
  }

  @override
  String get virtSnapshots => 'Snapshot';

  @override
  String get virtSnapshotCreate => 'Crea snapshot';

  @override
  String get virtSnapshotNone => 'Nessuno snapshot';

  @override
  String get virtSnapshotWithMemory => 'Dischi e memoria';

  @override
  String get virtSnapshotDiskOnly => 'Solo dischi';

  @override
  String get virtSnapshotParent => 'Padre';

  @override
  String get virtSnapshotRevert => 'Ripristina';

  @override
  String get virtSnapshotMemory => 'Includi la memoria';

  @override
  String get virtSnapshotMemoryTip =>
      'Il ripristino riprende il guest da questo momento.';

  @override
  String get virtSnapshotMemoryAlways =>
      'Qui uno snapshot di un guest in esecuzione include sempre la sua memoria.';

  @override
  String get virtSnapshotMemoryOff =>
      'Il guest non è in esecuzione, quindi vengono salvati solo i dischi.';

  @override
  String get virtSnapshotNameInvalid =>
      'Prima una lettera, poi lettere, cifre, - o _; da 2 a 40 caratteri.';

  @override
  String get virtSnapshotNameTaken =>
      'Esiste già uno snapshot con questo nome.';

  @override
  String get virtSnapshotRevertTip =>
      'Il ripristino scarta tutte le modifiche fatte dopo lo snapshot.';

  @override
  String virtSnapshotRevertAsk(String guest, String snapshot) {
    return 'Ripristinare $guest a $snapshot? Tutte le modifiche da allora andranno perse.';
  }

  @override
  String virtSnapshotRevertStops(String guest) {
    return 'Questo snapshot non ha memoria: $guest verrà arrestato.';
  }

  @override
  String get virtSnapshotStartAfter => 'Avvialo dopo';

  @override
  String get virtVolumes => 'Volumi';

  @override
  String get virtNoPools => 'Nessun pool di archiviazione';

  @override
  String get virtNoNetworks => 'Nessuna rete';

  @override
  String get virtPoolInactive =>
      'Il pool non è attivo, quindi i suoi volumi non possono essere elencati.';

  @override
  String get virtShared => 'Condiviso tra i nodi';

  @override
  String get virtBackingFile => 'File di base';

  @override
  String get virtNetIsolated => 'Isolata';

  @override
  String get virtNetBridged => 'Bridge';

  @override
  String get virtNetRouted => 'Instradata';

  @override
  String get virtBridge => 'Bridge';

  @override
  String get virtPorts => 'Porte';

  @override
  String get virtAttachedGuests => 'Guest collegati';

  @override
  String get virtNoAttachedGuests => 'Nessun guest collegato';

  @override
  String get virtCreateVm => 'Nuova macchina virtuale';

  @override
  String get virtCreateLxc => 'Nuovo container';

  @override
  String get virtCreateGuest => 'Nuova macchina virtuale o nuovo container';

  @override
  String get virtKindVm => 'Macchina virtuale';

  @override
  String get virtKindLxc => 'Container';

  @override
  String get virtHostname => 'Nome host';

  @override
  String get virtInstallMedia => 'Supporto di installazione';

  @override
  String get virtNoIsos => 'Nessuna immagine ISO su questo host';

  @override
  String get virtNoTemplates =>
      'Nessun modello di container su questo host. I modelli CT di uno storage in PVE permettono di scaricarne uno.';

  @override
  String get virtNoDiskStorage =>
      'Nessuno storage di questo host accetta un nuovo disco';

  @override
  String get virtStartAfterCreate => 'Avviala dopo la creazione';

  @override
  String get virtUnprivileged => 'Container non privilegiato';

  @override
  String get virtUnprivilegedTip =>
      'Il suo root è un utente normale sull\'host.';

  @override
  String get virtSshKeys => 'Chiavi pubbliche SSH';

  @override
  String get virtCredentialsTip =>
      'Una password di root, chiavi SSH o entrambe.';

  @override
  String virtCreated(String name) {
    return '$name creato';
  }

  @override
  String virtCreatedNotStarted(String name) {
    return '$name è stato creato ma non si è avviato';
  }

  @override
  String get virtErrExists => 'Esiste già un guest o un disco con questo nome';

  @override
  String get virtCreateNameInvalidLibvirt =>
      'Lettere, cifre, ., _ e -, iniziando con una lettera o una cifra; fino a 63 caratteri.';

  @override
  String get virtCreateNameInvalidPve =>
      'Lettere, cifre e -, in parti separate da punti; fino a 63 caratteri.';

  @override
  String get virtCreateNameTaken => 'Esiste già un guest con questo nome.';

  @override
  String get virtCreateVmidTaken => 'Questo VMID è occupato.';

  @override
  String get virtCreateCoresInvalid =>
      'Più core di quanti ne consenta questo host.';

  @override
  String get virtCreateMemoryInvalid => 'Memoria disponibile insufficiente.';

  @override
  String get virtCreateStorageMissing => 'Scegli dove salvare il disco.';

  @override
  String get virtCreateDiskInvalid => 'Da 1 GiB a 64 TiB.';

  @override
  String get virtCreateTemplateMissing => 'Scegli un modello.';

  @override
  String get virtCreateCredentialsMissing =>
      'Imposta una password root o una chiave pubblica SSH.';

  @override
  String virtCreatePasswordShort(int min) {
    return 'Almeno $min caratteri.';
  }

  @override
  String get virtCreateSshKeysInvalid =>
      'Una chiave pubblica OpenSSH per riga.';

  @override
  String get virtDeleteDisks => 'Elimina anche i suoi dischi';

  @override
  String get virtDeleteDisksPve =>
      'I suoi dischi vengono eliminati con esso; il supporto di installazione viene conservato.';

  @override
  String virtDeleted(String name) {
    return '$name eliminato';
  }

  @override
  String get pveTokenTipCreate =>
      'Creare ed eliminare guest richiede anche VM.Allocate, VM.Config.*, Datastore.AllocateSpace e SDN.Use.';

  @override
  String get pveTokenTipHardware =>
      'Modificare l\'hardware richiede VM.Config.CPU, VM.Config.Memory, VM.Config.Disk, VM.Config.CDROM, VM.Config.Network e VM.Config.Options; nuovi dischi e interfacce richiedono anche Datastore.AllocateSpace e SDN.Use. La scheda video e i dispositivi USB e PCI richiedono anche VM.Config.HWType; un dispositivo passato tramite una mappatura di risorse richiede Mapping.Use su di essa, e Mapping.Audit per elencarle.';

  @override
  String get pveTokenTipBackup =>
      'La clonazione richiede VM.Clone, il backup e il ripristino VM.Backup, e la conversione in modello VM.Allocate; le attività di backup richiedono anche Sys.Audit per leggerle e Sys.Modify su / per crearle, modificarle ed eliminarle, con Datastore.AllocateSpace dove va la copia o il backup.';

  @override
  String get virtErrConflict => 'Modificato altrove';

  @override
  String get virtErrConflictTip =>
      'Qualcuno ha modificato questa configurazione dopo che è stata letta qui, quindi non è stato cambiato nulla. È stata riletta: ripeti la modifica se serve ancora.';

  @override
  String get virtHardware => 'Hardware';

  @override
  String get virtHwAddDisk => 'Aggiungi disco';

  @override
  String get virtHwAddMount => 'Aggiungi punto di montaggio';

  @override
  String get virtHwAddNic => 'Aggiungi interfaccia di rete';

  @override
  String get virtHwAppliesOnRestart =>
      'Salvato. Avrà effetto al prossimo avvio.';

  @override
  String get virtHwAutostart => 'Avvia con l\'host';

  @override
  String get virtHwAutostartPve => 'onboot · avviati in ordine di VMID';

  @override
  String get virtHwBalloonLibvirt => 'Memoria attuale';

  @override
  String get virtHwBalloonNote =>
      'Consente all\'host di riprendersi la memoria inutilizzata del guest quando scarseggia';

  @override
  String get virtHwBoot => 'Avvio';

  @override
  String get virtHwBootOrder => 'Ordine di avvio';

  @override
  String get virtHwBootTip =>
      'Le frecce spostano un dispositivo; toccandolo si attiva o disattiva l\'avvio da esso.';

  @override
  String get virtHwCdrom => 'CD-ROM';

  @override
  String get virtHwConfigFile => 'File di configurazione';

  @override
  String get virtHwCores => 'Core';

  @override
  String get virtHwCpuTypeDefault => 'Predefinito';

  @override
  String get virtHwDeleteVolume => 'Elimina anche il volume';

  @override
  String get virtHwDetach => 'Scollega';

  @override
  String get virtHwDiskHotplug =>
      'Hot-plug: si può aggiungere anche in esecuzione';

  @override
  String get virtHwDisksLxc => 'Disco root e punti di montaggio';

  @override
  String get virtHwEject => 'Espelli';

  @override
  String get virtHwEmpty => 'Nessun supporto';

  @override
  String get virtHwFirewall => 'Firewall';

  @override
  String virtHwFree(String size) {
    return '$size liberi';
  }

  @override
  String get virtHwGrow => 'Espandi';

  @override
  String get virtHwGrowNote => 'I dischi possono solo crescere.';

  @override
  String get virtHwGrowNoteRunning =>
      'I dischi possono solo crescere. Se espanso in esecuzione, la partizione va estesa nel guest.';

  @override
  String get virtHwGuestUsed => 'Usata dal guest';

  @override
  String virtHwHostCpus(int threads, int allocated) {
    return 'Host $threads thread · $allocated assegnati';
  }

  @override
  String virtHwHostMem(String total, String allocated) {
    return 'Host $total · $allocated assegnati';
  }

  @override
  String get virtHwHotplugNow => 'Hot-plug: effettivo subito.';

  @override
  String get virtHwIssueBootEmpty => 'Seleziona almeno un dispositivo';

  @override
  String virtHwIssueCpuCount(int max) {
    return 'Da 1 a $max vCPU in totale';
  }

  @override
  String get virtHwIssueCpuOnline => 'vCPU attive: da 1 al totale';

  @override
  String get virtHwIssueDiskShrink =>
      'Più grande di ora: i dischi possono solo crescere';

  @override
  String get virtHwIssueDiskSize => 'Da 1 a 65536 GiB';

  @override
  String virtHwIssueMemory(int min, int max) {
    return 'Da $min a $max MiB';
  }

  @override
  String get virtHwIssueMemoryMin => 'Non più della memoria';

  @override
  String get virtHwIssueMountPoint => 'Un percorso assoluto, come /data';

  @override
  String get virtHwIssueStorageSpace => 'Più dello spazio libero dello storage';

  @override
  String get virtHwLater => 'Effettivo al riavvio';

  @override
  String get virtHwLess => 'Meno';

  @override
  String get virtHwLinkDown => 'Disconnessa';

  @override
  String get virtHwLinkNote =>
      'Spento, il guest vede il cavo scollegato; nessun riavvio';

  @override
  String get virtHwLinkUp => 'Connessa';

  @override
  String get virtHwMac => 'Indirizzo MAC';

  @override
  String get virtHwModel => 'Modello';

  @override
  String get virtHwMore => 'Più';

  @override
  String get virtHwMountFromPool =>
      'I punti di montaggio sono allocati direttamente da uno storage';

  @override
  String get virtHwMountPoint => 'Punto di montaggio';

  @override
  String get virtHwMoveDown => 'Sposta giù';

  @override
  String get virtHwMoveUp => 'Sposta su';

  @override
  String get virtHwNewDisk => 'Nuovo disco';

  @override
  String get virtHwNewMount => 'Nuovo punto di montaggio';

  @override
  String get virtHwNewNic => 'Nuova interfaccia di rete';

  @override
  String get virtHwNicHotplug => 'Le interfacce virtio supportano l\'hot-plug';

  @override
  String get virtHwNics => 'Interfacce di rete';

  @override
  String get virtHwNoMedia => 'Nessun supporto';

  @override
  String get virtHwNoNetworks => 'Nessuna rete o bridge qui';

  @override
  String get virtHwNoStorage => 'Nessuno storage qui accetta dischi';

  @override
  String get virtHwOnline => 'vCPU attive';

  @override
  String get virtHwPendingBanner =>
      'Alcune modifiche hardware hanno effetto al riavvio';

  @override
  String get virtHwPickNet => 'Scegli una rete';

  @override
  String get virtHwPickPool => 'Scegli uno storage e una dimensione';

  @override
  String get virtHwProcessor => 'Processore';

  @override
  String get virtHwRemove => 'Rimuovi';

  @override
  String get virtHwRemoveCdrom => 'Rimuovi CD-ROM';

  @override
  String virtHwRemoveDiskAsk(String disk, String guest) {
    return 'Rimuovere $disk da $guest?';
  }

  @override
  String virtHwRemoveNicAsk(String nic, String guest) {
    return 'Rimuovere $nic da $guest?';
  }

  @override
  String get virtHwResources => 'Risorse';

  @override
  String get virtHwRestartNow => 'Riavvia ora';

  @override
  String get virtHwRevert => 'Annulla';

  @override
  String get virtHwRevertAll => 'Annulla tutto';

  @override
  String get virtSetRenameStopped =>
      'Spegni il guest per rinominarlo: libvirt rinomina solo un guest non in esecuzione.';

  @override
  String virtSetIssueDescription(int max) {
    return 'Al massimo $max byte (UTF-8), senza caratteri di controllo.';
  }

  @override
  String get virtSetManualStart => 'Avvio manuale';

  @override
  String get virtSetProtection => 'Protezione';

  @override
  String get virtSetProtectionNote =>
      'Impedisce di eliminare il guest e di modificarne i dischi';

  @override
  String get virtSetIrreversible => 'Non si può annullare';

  @override
  String get virtSetDeleteStopFirst => 'Spegnilo prima di eliminarlo.';

  @override
  String get virtSetDeleteProtected =>
      'La protezione è attiva: disattivala prima in Generale.';

  @override
  String get virtSetDeleteAgain => 'Premi di nuovo per confermare';

  @override
  String virtSetDeleteConfirm(String name) {
    return 'Elimina $name';
  }

  @override
  String get virtSetDeleteVm => 'Elimina macchina virtuale';

  @override
  String get virtSetDeleteLxc => 'Elimina container';

  @override
  String get virtHwSockets => 'Socket';

  @override
  String get virtHwSource => 'Origine';

  @override
  String get virtHwSwap => 'Memoria di scambio';

  @override
  String get virtHwTopology => 'Socket × core';

  @override
  String virtHwTopologyValue(int sockets, int cores, int threads) {
    return '$sockets socket × $cores core × $threads thread';
  }

  @override
  String virtHwTotal(String size) {
    return '$size in totale';
  }

  @override
  String get virtHwVolumeKept =>
      'La configurazione del disco è stata rimossa, ma la VM ancora in esecuzione utilizza il disco, quindi il volume viene mantenuto per ora. Il disco sarà scollegato al prossimo avvio della VM.';

  @override
  String get virtHwBus => 'Bus';

  @override
  String get virtHwCache => 'Cache';

  @override
  String get virtHwBusStopped => 'Il bus cambia solo a guest fermo.';

  @override
  String get virtHwMacGenerate => 'Genera';

  @override
  String get virtHwIssueMac =>
      'Deve essere un indirizzo MAC unicast, ad es. 52:54:00:12:34:56';

  @override
  String get virtHwIssueStopFirst => 'Ferma prima il guest';

  @override
  String get virtHwIssueStorageMissing => 'Scegli prima uno storage';

  @override
  String get virtHwIssueDevice => 'Scegli prima un dispositivo';

  @override
  String get virtHwDevices => 'CD-ROM e passthrough';

  @override
  String get virtHwDevicesEmpty => 'Passthrough USB e PCI, CD-ROM, TPM';

  @override
  String get virtHwAddDevice => 'Aggiungi dispositivo';

  @override
  String get virtHwNewDevice => 'Nuovo dispositivo';

  @override
  String get virtHwUsbHotplug => 'Il passthrough USB supporta l\'hot plug.';

  @override
  String get virtHwPci => 'Passthrough PCI';

  @override
  String get virtHwIommuOffTitle => 'L\'host non ha IOMMU';

  @override
  String get virtHwIommuOffBody =>
      'Attiva prima VT-d o AMD-Vi nel BIOS dell\'host e l\'IOMMU nel suo kernel. Fino ad allora un guest con un dispositivo PCI non si avvia.';

  @override
  String get virtHwPciTitle => 'Richiede IOMMU sull\'host';

  @override
  String get virtHwPciBody =>
      'Una volta passato, l\'host non può più usare il dispositivo e il guest non può migrare a caldo.';

  @override
  String virtHwIommuGroup(int group) {
    return 'Gruppo IOMMU $group';
  }

  @override
  String virtHwIommuShared(int count) {
    return '$count dispositivi condividono il suo gruppo IOMMU e passano insieme';
  }

  @override
  String get virtHwNoHostDevices =>
      'Nessun dispositivo da passare su questo host';

  @override
  String get virtHwMappingsOnly =>
      'Qui si possono usare solo mappature di risorse: PVE consente solo a root@pam, con la sua password, di passare un dispositivo grezzo. Crea le mappature in Datacenter → Mappature risorse.';

  @override
  String get virtHwTpmNote => 'Windows 11 richiede TPM 2.0.';

  @override
  String get virtHwDisplay => 'Schermo';

  @override
  String get virtHwProtocol => 'Protocollo';

  @override
  String get virtHwListen => 'Ascolto';

  @override
  String get virtHwGpu => 'Scheda video';

  @override
  String get virtHwListenAllTitle => 'La console è esposta alla rete';

  @override
  String get virtHwListenAllBody =>
      'In ascolto su tutti gli indirizzi, chiunque raggiunga l\'host può aprire la console. Tieni 127.0.0.1 e collegati tramite un tunnel SSH.';

  @override
  String get virtHwFirmware => 'Firmware';

  @override
  String get virtHwUefiSub =>
      'OVMF · supporta Secure Boot, richiesto da Windows 11';

  @override
  String get virtHwBiosSub => 'SeaBIOS · sistemi datati e dischi MBR';

  @override
  String get virtHwSecureBootNote => 'Avvia solo kernel e boot loader firmati';

  @override
  String get virtHwFirmwareWarnTitle =>
      'Non cambiare il firmware di un sistema installato';

  @override
  String get virtHwFirmwareWarnBody =>
      'Passare tra UEFI e BIOS rende un sistema installato non avviabile.';

  @override
  String get virtHwFirmwareStopped => 'Il firmware cambia solo a guest fermo.';

  @override
  String get virtHwSecureBootVars =>
      'Attivare o disattivare Secure Boot ricrea le variabili EFI; le voci di avvio salvate al loro interno vanno perse.';

  @override
  String get virtHwEfiStorage => 'Dove vanno le variabili EFI';

  @override
  String virtHwSwitchFirmwareAsk(String guest, String firmware) {
    return 'Passare $guest a $firmware?';
  }

  @override
  String get virtCloneName => 'Nuovo nome';

  @override
  String get virtCloneFull => 'Clone completo';

  @override
  String get virtCloneCopyDisks => 'Copia il contenuto dei dischi';

  @override
  String get virtCloneLinkedNote =>
      'Disattivato: un clone collegato, che dipende dai dischi del modello';

  @override
  String get virtCloneFullOnly =>
      'Solo un modello può essere clonato come clone collegato';

  @override
  String get virtCloneEmptyNote =>
      'Disattivato: nuovi dischi vuoti della stessa dimensione';

  @override
  String get virtCloneStopFirst => 'Spegnila prima di clonarla.';

  @override
  String get virtCloneFullShort => 'Completo';

  @override
  String get virtCloneLinkedShort => 'Collegato';

  @override
  String get virtCloneEmptyShort => 'Dischi vuoti';

  @override
  String get virtCloning => 'Clonazione…';

  @override
  String virtCloned(String name) {
    return 'Clonato come $name';
  }

  @override
  String get virtBackupPlan => 'Pianificazione';

  @override
  String get virtBackupPlanWhere => 'Datacenter → Backup';

  @override
  String get virtBackupNoPlanShort => 'Nessuna pianificazione';

  @override
  String get virtBackupNoPlan =>
      'Nessun job di backup pianificato include questo guest.';

  @override
  String get virtBackupKeep => 'Conserva';

  @override
  String get virtBackupJobDisabled => 'Questo job è disattivato.';

  @override
  String virtBackupCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count backup',
      one: '1 backup',
    );
    return '$_temp0';
  }

  @override
  String virtSnapshotCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count snapshot',
      one: '1 snapshot',
    );
    return '$_temp0';
  }

  @override
  String get virtBackupNoStorage =>
      'Nessuno storage di questo nodo contiene backup.';

  @override
  String get virtBackupLiveTip =>
      'VM in esecuzione: backup in modalità snapshot senza interruzioni';

  @override
  String get virtBackupStoppedTip => 'Spento: salvato così com\'è';

  @override
  String get virtBackupNow => 'Esegui backup ora';

  @override
  String get virtBackupNotes => 'Note';

  @override
  String get virtBackupProtected =>
      'Protetto: non può essere eliminato finché la protezione non viene rimossa in PVE.';

  @override
  String virtBackupVerified(String state) {
    return 'Verifica: $state';
  }

  @override
  String get virtBackupRestoreOverwrites =>
      'Il ripristino sovrascrive i dischi attuali';

  @override
  String get virtBackupStopFirst => 'Spegnila prima di ripristinare.';

  @override
  String get virtBackupRestoreAgain =>
      'Dischi e configurazione del guest vengono sostituiti da quelli del backup.';

  @override
  String get virtBackupDeleteConfirm => 'Elimina backup';

  @override
  String get virtBackupRestoreNew => 'Ripristina come nuovo';

  @override
  String get virtBackupRestoreConfirm => 'Ripristina sopra';

  @override
  String get virtBackupDone => 'Backup completato';

  @override
  String get virtBackupDeleted => 'Backup eliminato';

  @override
  String virtBackupRestored(String time) {
    return 'Ripristinato da $time';
  }

  @override
  String pveNeedsPrivilege(
    String account,
    String privilege,
    String path,
    String command,
  ) {
    return 'A $account manca $privilege su $path. Concedilo sull\'host PVE:\n$command';
  }

  @override
  String get virtCanDelete => 'Può essere eliminato';

  @override
  String get virtInUse => 'In uso';

  @override
  String get virtOps => 'Operazioni';

  @override
  String get virtPool => 'Pool di archiviazione';

  @override
  String get virtPoolNew => 'Nuovo pool di archiviazione';

  @override
  String get virtStorageAdd => 'Aggiungi archiviazione';

  @override
  String virtPoolUsedPct(String pct) {
    return '$pct% usato';
  }

  @override
  String get virtPoolInUse =>
      'Una VM usa un volume qui, quindi il pool non può essere fermato né rimosso.';

  @override
  String get virtPoolDelete => 'Elimina pool';

  @override
  String get virtStorageRemove => 'Rimuovi archiviazione';

  @override
  String virtPoolDeleteAsk(String name) {
    return 'Rimuovere il pool $name? La definizione viene eliminata; i volumi restano dove sono.';
  }

  @override
  String virtStorageRemoveAsk(String name) {
    return 'Rimuovere l\'archiviazione $name dalla configurazione di PVE? Il contenuto resta.';
  }

  @override
  String virtPoolDeleteKeepsVolumes(int count) {
    return 'I suoi $count volumi restano sul disco.';
  }

  @override
  String get virtPoolDeleteStorage =>
      'Elimina anche la directory (solo se vuota)';

  @override
  String virtPoolStopAsk(String name) {
    return 'Fermare il pool $name? Non si potranno elencare né creare volumi finché non riparte.';
  }

  @override
  String get virtStorageClusterWide =>
      'Si applica a ogni nodo del cluster che ha questo storage.';

  @override
  String get virtStorageDisable => 'Disattiva';

  @override
  String get virtStorageEnable => 'Attiva';

  @override
  String virtStorageDisableAsk(String name) {
    return 'Disattivare l\'archiviazione $name? Le VM con dischi su di essa non partiranno finché non verrà riattivata.';
  }

  @override
  String get virtPoolLogicalNote =>
      'Si usa un gruppo di volumi esistente così com\'è; non viene formattato nulla.';

  @override
  String get virtPoolMountPoint => 'Punto di montaggio';

  @override
  String get virtPoolSourceNfs => 'Origine (host:/percorso)';

  @override
  String get virtPoolSourceVg => 'Gruppo di volumi';

  @override
  String get virtPoolSourceThin => 'Gruppo di volumi / thin pool';

  @override
  String get virtPoolSourceZfs => 'Pool ZFS';

  @override
  String get virtPoolTypeVg => 'Gruppo di volumi LVM';

  @override
  String get virtResNameEmpty => 'Inserisci un nome';

  @override
  String get virtResNotFound => 'Non è più su questo host';

  @override
  String get virtResUnsupported => 'Questo host non lo supporta';

  @override
  String get virtResNameInvalid =>
      'Nome non accettato da questo host (lettere, cifre, . _ -)';

  @override
  String get virtResSourceInvalid => 'Percorso o origine non valida';

  @override
  String get virtResTargetInvalid => 'Un percorso assoluto';

  @override
  String get virtResCidrInvalid =>
      'Un indirizzo con prefisso, es. 192.168.150.1/24';

  @override
  String get virtResDhcpInvalid =>
      'Due indirizzi della rete, in ordine, senza quello dell\'host';

  @override
  String get virtResSubnetTaken => 'Un\'altra rete qui è su questa sottorete';

  @override
  String get virtResBridgeInvalid => 'Non è un nome di interfaccia';

  @override
  String get virtResFormat => 'Questo pool non supporta quel formato';

  @override
  String get virtVolNew => 'Nuovo volume';

  @override
  String virtVolCount(int count) {
    return '$count volumi';
  }

  @override
  String get virtVolNone => 'Questo pool non ha ancora volumi.';

  @override
  String get virtVolEmptyAttach =>
      'Un nuovo volume può essere collegato in seguito a qualsiasi VM';

  @override
  String get virtVolEmptyUpload => 'Si può anche caricare direttamente un ISO';

  @override
  String get virtVolPveName =>
      'PVE nomina un volume in base alla sua VM: vm-<VMID>-disk-<N>';

  @override
  String get virtVolUsers => 'Usato da';

  @override
  String get virtVolAllocated => 'Allocato';

  @override
  String get virtVolGrowFromGuest =>
      'Lo usa una VM: ingrandiscilo dalla vista Hardware di quella VM';

  @override
  String get virtVolInUse => 'Una VM usa questo volume';

  @override
  String virtVolBackingOf(String names) {
    return 'File di base di $names';
  }

  @override
  String get virtVolIsBase =>
      'Altri volumi si basano su questo; eliminarlo li danneggerebbe';

  @override
  String get virtVolAttach => 'Collega alla VM';

  @override
  String get virtVolAttachNote =>
      'Collegato come nuovo disco, sul bus del suo primo disco';

  @override
  String virtVolAttached(String name) {
    return 'Collegato a $name';
  }

  @override
  String get virtVolInsert => 'Inserisci nel CD-ROM';

  @override
  String virtVolInserted(String name) {
    return 'Inserito nel CD-ROM di $name';
  }

  @override
  String virtVolNoCdrom(String name) {
    return '$name non ha un\'unità CD-ROM';
  }

  @override
  String virtVolDeleteAsk(String name, String pool) {
    return 'Eliminare il volume $name da $pool? Il contenuto andrà perso per sempre.';
  }

  @override
  String get virtUploadIso => 'Carica ISO';

  @override
  String virtUploadTo(String pool) {
    return 'Carica su $pool';
  }

  @override
  String virtUploadDone(String name) {
    return '$name caricato';
  }

  @override
  String get virtNetConfig => 'Configurazione';

  @override
  String get virtNetConfigFile => 'File di configurazione';

  @override
  String get virtNetInternal => 'Interna';

  @override
  String get virtNetBridgePorts => 'Porte del bridge';

  @override
  String get virtNetHostBridge => 'Bridge dell\'host';

  @override
  String get virtNetPortsHint => 'eno2; vuoto per un bridge interno';

  @override
  String get virtNetDhcpRange => 'Intervallo DHCP';

  @override
  String get virtNetDhcpTip => 'dnsmasq assegna gli indirizzi alle VM';

  @override
  String get virtNetVlanTip =>
      'Le schede di rete delle VM possono avere un tag VLAN';

  @override
  String get virtNetNatTip =>
      'Tramite l\'host: le VM escono, dall\'esterno non si entra';

  @override
  String get virtNetRoutedTip =>
      'Instradato dall\'host senza NAT: la LAN ha bisogno di una rotta di ritorno';

  @override
  String get virtNetIsolatedTip => 'Solo le VM e l\'host comunicano tra loro';

  @override
  String get virtNetBridgedTip =>
      'Le VM si uniscono a un bridge dell\'host, sulla sua rete fisica';

  @override
  String get virtNetNew => 'Nuova rete';

  @override
  String get virtNetNewBridge => 'Nuovo Linux bridge';

  @override
  String get virtNetVirtual => 'Rete virtuale';

  @override
  String get virtNetDelete => 'Elimina rete';

  @override
  String virtNetDeleteAsk(String name) {
    return 'Eliminare la rete $name? Viene fermata e la definizione rimossa.';
  }

  @override
  String virtNetDeleteAskPve(String name, String node) {
    return 'Rimuovere il bridge $name da $node? Esce ora dalla configurazione in sospeso, e dall\'host quando questa viene applicata.';
  }

  @override
  String virtNetInUse(int count) {
    return 'VM collegate: $count. Non può essere eliminata.';
  }

  @override
  String virtNetStopAsk(String name, int count) {
    return 'Fermare $name? Le $count VM collegate perdono la rete finché non riparte.';
  }

  @override
  String get virtNetInactivePve =>
      'Non attivo: un nuovo bridge attende nella configurazione in sospeso finché non viene applicata.';

  @override
  String get virtNetPveApplyNote =>
      'Salvato come modifica in sospeso: ha effetto quando la configurazione viene applicata (ifreload -a).';

  @override
  String get virtNetPendingSaved =>
      'Salvato in sospeso: applica la configurazione perché abbia effetto';

  @override
  String virtNetPendingTitle(String node) {
    return 'Modifiche di rete in sospeso su $node';
  }

  @override
  String get virtNetPendingTip =>
      'PVE tiene le modifiche di rete in interfaces.new finché non vengono applicate.';

  @override
  String get virtNetPendingShow => 'Mostra modifiche';

  @override
  String get virtNetApply => 'Applica configurazione';

  @override
  String virtNetApplyAsk(String node) {
    return 'Applicare la configurazione di rete in sospeso su $node? PVE ricarica la rete dell\'host (ifreload -a): un errore può isolare l\'host.';
  }

  @override
  String virtNetRevertAsk(String node) {
    return 'Scartare la configurazione di rete in sospeso su $node?';
  }

  @override
  String get pveTokenTipStorage =>
      'Gestire l\'archiviazione richiede Datastore.Allocate su /storage (aggiunta, disattivazione, rimozione), Datastore.AllocateSpace (volumi) e Datastore.AllocateTemplate (caricamenti); i Linux bridge e l\'applicazione della configurazione di rete richiedono Sys.Modify sul nodo.';

  @override
  String get virtCreateUnnamed => 'Senza nome';

  @override
  String get virtCreateNotChosen => 'Non scelto';

  @override
  String get virtCreateKindVmSub => 'qm · una macchina virtuale KVM completa';

  @override
  String get virtCreateKindLxcSub =>
      'pct · condivide il kernel dell\'host, più leggero';

  @override
  String get virtCloudImage => 'Immagine cloud';

  @override
  String get virtCloudImageTip =>
      'È un’immagine disco con il sistema già installato. Quando crei la VM, l’immagine viene copiata e ampliata alla dimensione indicata in «Archiviazione»; cloud-init la configura al primo avvio. L’immagine originale non cambia.';

  @override
  String get virtNoCloudImagesLibvirt =>
      'Non ci sono immagini cloud disponibili. Inserisci un’immagine qcow2 o raw in uno storage pool (puoi caricarla da «Archiviazione») e assicurati che nessuna VM la stia usando.';

  @override
  String get virtNoCloudImagesPve =>
      'Non ci sono immagini cloud disponibili. Carica un’immagine qcow2, raw o vmdk in uno storage che supporta il tipo di contenuto «Import» (è necessario PVE 8.2 o successivo).';

  @override
  String get virtCreateWindowsTitle => 'Windows 11 richiede UEFI e TPM 2.0';

  @override
  String get virtCreateWindowsBody => 'Scegli UEFI e attiva il TPM qui sopra.';

  @override
  String get virtCreateWindowsNoTpm =>
      'Questo host non ha un TPM software (swtpm): installalo per darne uno alla VM.';

  @override
  String virtCreateImageSize(String size) {
    return 'L\'immagine è di $size: il disco deve essere almeno così grande.';
  }

  @override
  String get virtCreateImageMissing => 'Scegli un\'immagine cloud.';

  @override
  String get virtCreateIncomplete =>
      'Completa prima tutti i campi contrassegnati in arancione.';

  @override
  String virtCreateOn(String host) {
    return 'Creato su $host';
  }

  @override
  String get virtCiTip =>
      'Crea un account con permessi sudo, accessibile con password, chiave SSH o entrambe.';

  @override
  String get virtCiUserInvalid =>
      'Minuscole, cifre, _ e -, iniziando con una lettera o _';

  @override
  String get virtCiCredentialsMissing =>
      'Imposta una password o una chiave SSH.';

  @override
  String get virtCiHostnamePve => 'Il nome host è il nome della VM.';

  @override
  String get virtCiStatic => 'Statico';

  @override
  String get virtCiAddressInvalid =>
      'Un indirizzo IPv4 con il prefisso, come 10.0.0.5/24';

  @override
  String get virtCiGatewayInvalid => 'Un indirizzo IPv4, come 10.0.0.1';

  @override
  String get virtCiDnsFromDhcp => 'Vuoto: da DHCP';

  @override
  String get virtCiDnsInvalid => 'Indirizzi IP, separati da spazi o virgole';

  @override
  String get virtCiSearch => 'Dominio di ricerca';

  @override
  String get virtCiSeedNote =>
      'Le impostazioni vengono scritte in un piccolo file ISO accanto al disco, collegato come CD-ROM ed eliminato insieme alla VM. Viene salvato solo l’hash della password.';

  @override
  String get virtCiNoToolTitle =>
      'Nessuno strumento sull\'host per creare i dati cloud-init';

  @override
  String virtCiNoToolBody(String tools) {
    return 'Installa sull’host uno dei seguenti strumenti: $tools. Senza cloud-init, l’immagine si avvia senza un account con cui accedere.';
  }

  @override
  String get virtHwCloudInitNote =>
      'Ciò che cloud-init legge al primo avvio. Non è un supporto di installazione: qui non si inserisce nulla.';

  @override
  String get virtHwCdromLater =>
      'Mentre è in esecuzione, l\'unità viene aggiunta al prossimo avvio (SATA e IDE non ne accettano a caldo).';

  @override
  String virtCreateDiskKept(String size) {
    return 'Il disco è rimasto a $size, la dimensione dell\'immagine stessa, più di quanto richiesto: un disco non viene mai ridotto sotto il sistema che contiene.';
  }

  @override
  String get virtCiEditTip =>
      'Configura le impostazioni cloud-init di questa VM: un account con sudo, il metodo di accesso, il nome host e l’indirizzo.';

  @override
  String get virtCiForeignTitle =>
      'Questo seed contiene più di quanto scrive questa app';

  @override
  String get virtCiForeignBody =>
      'Qui non vengono mostrate le impostazioni scritte da altri strumenti (pacchetti, comandi e altri account). Al salvataggio, il seed viene sostituito con quanto mostrato in questa pagina.';

  @override
  String get virtCiPasswordKept => 'Impostata. Lasciare vuoto per mantenerla';

  @override
  String get virtCiRemovePassword => 'Rimuovi la password';

  @override
  String get virtCiRemovePasswordNote => 'Accesso solo con chiave SSH';

  @override
  String get virtCiKeysAdded =>
      'Le chiavi vengono aggiunte all’account. Una chiave rimossa qui resta nel sistema e va eliminata separatamente. Cambiare il nome utente crea un nuovo account e mantiene quello precedente.';

  @override
  String get virtCiEffectTitle => 'Ha effetto al prossimo avvio';

  @override
  String get virtCiEffectLibvirt =>
      'Salvare scrive un nuovo seed con un nuovo ID d\'istanza.';

  @override
  String get virtCiEffectPve =>
      'PVE riscrive subito il disco cloud-init. L’ID istanza viene generato da queste impostazioni, quindi ogni modifica ne crea uno nuovo.';

  @override
  String get virtCiNewInstance =>
      'Al prossimo avvio cloud-init tratta il sistema come una nuova istanza: reimposta il nome host, crea l\'account se manca, ne imposta la password, aggiunge le chiavi e riscrive la configurazione di rete. Crea anche nuove chiavi host SSH, quindi i client SSH avviseranno che la chiave host è cambiata. Nulla cambia prima di quell\'avvio.';

  @override
  String get virtCiSaved => 'Salvato. Ha effetto al prossimo avvio.';

  @override
  String get virtSnapshotExternal => 'Solo dischi a caldo';

  @override
  String get virtSnapshotExternalTip =>
      'La VM continua a funzionare. Per ogni disco viene creato un overlay qcow2 nello storage pool scelto e la VM continua a usare questa catena di snapshot.';

  @override
  String get virtSnapshotFormInternal => 'Interna (nell\'immagine)';

  @override
  String get virtSnapshotOverlayPool => 'Pool overlay';

  @override
  String get virtSnapshotOverlayBeside => 'Accanto a ogni disco';

  @override
  String get virtSnapshotExternalNoMemory =>
      'Uno snapshot esterno non contiene mai la memoria: il guest non viene fermato.';

  @override
  String get virtSnapshotChain => 'Catena dei dischi';

  @override
  String virtSnapshotChainDepth(String count) {
    return '$count livelli';
  }

  @override
  String get virtSnapshotChainFile => 'File';

  @override
  String get virtSnapshotChainActive => 'In uso ora';

  @override
  String get virtSnapshotChainBase => 'Immagine di base';

  @override
  String get virtSnapshotNoSupport =>
      'Lo storage del guest non supporta gli snapshot, quindi non se ne può creare nessuno.';

  @override
  String get virtSnapshotRevertChain =>
      'Ripristinare uno snapshot nella catena unisce l’overlay attivo all’immagine e rende inutilizzabili gli snapshot successivi. Si può ripristinare solo lo snapshot più recente.';

  @override
  String get virtSnapshotRevertHasChildren =>
      'Rifiutato finché uno snapshot successivo poggia su questo.';

  @override
  String get virtSnapshotDiff => 'Differenze da ora';

  @override
  String get virtSnapshotDiffNone =>
      'La configurazione non è cambiata da questo snapshot.';

  @override
  String get virtSnapshotDiffShow => 'Confronta con ora';

  @override
  String get virtSnapshotDiffGroupCpu => 'Processore';

  @override
  String get virtSnapshotDiffGroupMemory => 'Memoria';

  @override
  String get virtSnapshotDiffGroupDisks => 'Dischi';

  @override
  String get virtSnapshotDiffGroupNic => 'Interfacce';

  @override
  String get virtSnapshotDiffGroupFirmware => 'Firmware';

  @override
  String get virtSnapshotDiffGroupBoot => 'Avvio';

  @override
  String get virtSnapshotDiffGroupOther => 'Altro';

  @override
  String virtSnapshotDiffValue(String after, String before) {
    return '$before → $after';
  }

  @override
  String get virtSnapshotDiffRemoved => 'rimosso';

  @override
  String get virtSnapshotDiffAdded => 'aggiunto';

  @override
  String virtSnapshotDiffAsk(String snapshot) {
    return 'Cosa cambia ripristinando $snapshot:';
  }

  @override
  String virtSnapshotDiffHost(String error) {
    return 'L\'host non ha potuto dire cosa differisce: $error';
  }

  @override
  String virtSnapshotExternalExists(String count) {
    return 'Il guest è già su $count livelli; questo snapshot ne aggiunge uno.';
  }

  @override
  String get virtToTemplate => 'Converti in modello';

  @override
  String get virtToTemplateNote =>
      'Un modello non può essere avviato né riconvertito in guest. I suoi dischi diventano immagini di base, che un clone collegato condivide.';

  @override
  String virtToTemplateConfirm(String name) {
    return 'Convertire $name in modello?';
  }

  @override
  String get virtToTemplateIrreversible =>
      'Non è annullabile: un modello non può tornare a essere un guest.';

  @override
  String get virtToTemplateStopped => 'Spegnilo prima.';

  @override
  String get virtToTemplateSnapshots =>
      'Un guest con snapshot non può diventare un modello.';

  @override
  String virtTemplateCreated(String name) {
    return '$name è ora un modello';
  }

  @override
  String get virtTemplateTip =>
      'Un modello viene eseguito solo dopo essere stato clonato.';

  @override
  String get virtCloneStorageSame => 'Come l\'origine';

  @override
  String get virtCloneNodeSame => 'Come l\'origine';

  @override
  String get virtCloneStorageContent =>
      'Questo storage non contiene dischi di VM.';

  @override
  String get virtCloneStorageShared =>
      'Copiare su un altro nodo richiede uno storage condiviso.';

  @override
  String get virtCloneNodeUnknown => 'Questo host non ha quel nodo.';

  @override
  String get virtCloneLinkedTarget =>
      'Un clone collegato condivide i dischi del modello, quindi non può indicare storage o nodo.';

  @override
  String get virtBackupJobs => 'Attività di backup';

  @override
  String get virtBackupJobsNone =>
      'Nessuna attività di backup pianificata. Aggiungine una per il backup periodico dei guest.';

  @override
  String get virtBackupJobNew => 'Nuova attività';

  @override
  String get virtBackupJobRun => 'Esegui ora';

  @override
  String get virtBackupJobRunAsk => 'Avviare ora questa attività di backup?';

  @override
  String virtBackupJobDeleteAsk(String id) {
    return 'Eliminare l\'attività di backup $id? I backup restano.';
  }

  @override
  String get virtBackupJobSaved => 'Attività salvata';

  @override
  String get virtBackupJobDeleted => 'Attività eliminata';

  @override
  String get virtBackupJobStarted => 'Attività di backup avviata';

  @override
  String get virtBackupSchedule => 'Pianificazione';

  @override
  String get virtBackupScheduleHelp =>
      'Un sottoinsieme degli eventi di calendario di systemd: 02:30, mon..fri 02:30, sat 03:00, daily, hourly, */15.';

  @override
  String get virtBackupScheduleInvalid =>
      'L\'host non accetta questa pianificazione.';

  @override
  String virtBackupScheduleNext(String times) {
    return 'Prossime esecuzioni: $times';
  }

  @override
  String get virtBackupSelection => 'Guest';

  @override
  String get virtBackupSelectionAll => 'Tutti i guest';

  @override
  String get virtBackupSelectionList => 'Guest selezionati';

  @override
  String get virtBackupSelectionNone => 'Scegli almeno un guest.';

  @override
  String get virtBackupMail => 'Notifica';

  @override
  String get virtBackupNotesTemplate => 'Note del backup';

  @override
  String virtBackupNotesTemplateTip(String vars) {
    return 'Le note vengono aggiunte a ogni backup dell\'attività. Vengono sostituiti: $vars.';
  }

  @override
  String get virtBackupPrune => 'Conservazione';

  @override
  String get virtBackupPruneTip =>
      'Le opzioni di conservazione di PVE, es. keep-last=7,keep-daily=4. Vuoto: quelle dello storage o del nodo.';

  @override
  String get virtBackupJobNode => 'Nodo';

  @override
  String get virtBackupJobNodeAny => 'Tutti i nodi';

  @override
  String get virtBackupEnabled => 'Attiva';

  @override
  String get virtBackupOptions => 'Opzioni';

  @override
  String get virtBackupProtect => 'Proteggi';

  @override
  String get virtBackupProtectTip =>
      'Un backup protetto non viene eliminato dalla conservazione e non può essere cancellato finché resta protetto.';

  @override
  String get virtBackupEditNotes => 'Note';

  @override
  String get virtBackupSaveNotes => 'Salva';

  @override
  String get virtBackupEdited => 'Backup aggiornato';

  @override
  String get virtBackupRestoreStorage => 'Ripristina su storage';

  @override
  String get virtBackupRestoreStorageSame => 'Come nel backup';

  @override
  String get virtCloneStorageMissing =>
      'Nessuno storage di questo nodo contiene dischi di VM.';

  @override
  String get virtBackupCompress => 'Compressione';

  @override
  String get virtBackupUnprotect => 'Rimuovi protezione';

  @override
  String get virtBackupModeStops =>
      'suspend e stop interrompono un guest in esecuzione durante la copia.';

  @override
  String get virtBackupScheduleValidate => 'Verifica con l\'host';

  @override
  String virtBackupSelected(int count) {
    return '$count selezionati';
  }

  @override
  String get virtBackupExcludeTip =>
      'Tutti i guest del nodo vengono inclusi. Disattivane uno per escluderlo.';

  @override
  String virtNetEditAsk(int count) {
    return 'La rete in esecuzione non cambia finché non viene riavviata. Il riavvio interromperà la connessione delle $count VM che la usano.';
  }

  @override
  String get virtNetEditAskNoGuest =>
      'La rete in esecuzione non cambia finché non viene riavviata.';

  @override
  String get virtNetEditRestart => 'Riavviala per applicare ora';

  @override
  String get virtNetEditRestartNote =>
      'Le VM collegate perdono la rete durante il riavvio.';

  @override
  String get virtNetEditPending =>
      'La definizione contiene una modifica che la rete in esecuzione non ha ancora recepito.';

  @override
  String get virtNetRestart => 'Riavvia';

  @override
  String virtNetRestartAsk(String name, int count) {
    return 'Riavviare $name? Le VM collegate ($count) perdono la rete finché non torna attiva.';
  }

  @override
  String virtNetRestartAskNone(String name) {
    return 'Riavviare $name? Non c\'è nulla collegato.';
  }

  @override
  String get virtNetHosts => 'Indirizzi statici';

  @override
  String get virtNetHostAdd => 'Aggiungi un indirizzo';

  @override
  String get virtNetHostMac => 'MAC';

  @override
  String get virtNetHostIp => 'Indirizzo';

  @override
  String get virtNetHostName => 'Nome (facoltativo)';

  @override
  String get virtNetHostEmpty =>
      'Non è stato assegnato un IP statico a nessun MAC; tutte le VM riceveranno un IP dall’intervallo DHCP.';

  @override
  String get virtNetHostOthers =>
      'Ogni altra VM ne riceve uno dall\'intervallo DHCP.';

  @override
  String get virtNetHostInvalid =>
      'Un MAC, un indirizzo o un nome che l\'host rifiuterebbe, oppure lo stesso MAC due volte.';

  @override
  String get virtNetManagementIface =>
      'Questa interfaccia porta l\'indirizzo dell\'host stesso. Modificarla o applicarla isolerebbe l\'host.';

  @override
  String get virtNetManagementTip =>
      'Questa interfaccia trasporta il traffico di gestione dell’host oppure dipende da un’interfaccia che lo trasporta; l’app non la modifica.';

  @override
  String get virtNetPhysicalTip =>
      'Un\'interfaccia fisica appartiene all\'host: l\'app modifica solo i bridge.';

  @override
  String get virtNetVlanAware => 'Compatibile VLAN';

  @override
  String get virtCiExpire => 'La password scade';

  @override
  String get virtCiExpireNote =>
      'Il primo accesso con essa deve impostarne una nuova. Solo libvirt: PVE scrive \"expire: false\" e non ha un\'opzione per questo.';

  @override
  String get virtCiSearchHint => 'lab.example dev.lab.example';

  @override
  String get virtCiSearchTip =>
      'Più domini, separati da uno spazio; resolv.conf conserva i primi.';

  @override
  String virtCiNicsTip(int count) {
    return '$count NIC nella configurazione di rete del seed; il modulo modifica la prima.';
  }

  @override
  String get virtUsbByVendor => 'Per produttore e prodotto';

  @override
  String get virtUsbByAddress => 'Per indirizzo';

  @override
  String get virtUsbAddressTip =>
      'Il dispositivo segue questo indirizzo: qualunque cosa sia collegata lì viene data alla VM. libvirt identifica un hostdev USB per numero di bus e di dispositivo.';

  @override
  String virtUsbPortNote(int bus, String port) {
    return 'bus $bus · porta $port';
  }

  @override
  String get virtSbUnsupported =>
      'I descrittori firmware dell\'host non hanno un firmware Secure Boot con chiavi registrate, quindi un dominio che lo usa non può avviarsi.';

  @override
  String get virtCreateSecureBoot => 'Secure Boot';

  @override
  String get virtCreateSecureBootNote =>
      'Vengono avviati solo kernel e bootloader firmati.';

  @override
  String virtUsbAddressNote(int bus, int device) {
    return 'bus $bus · dispositivo $device';
  }

  @override
  String get virtHwRevertPendingTitle => 'Scarta le modifiche in sospeso';

  @override
  String virtHwRevertPendingBody(String name) {
    return '$name viene riportato a ciò che sta eseguendo: la definizione viene riscritta da quella in esecuzione, e il prossimo avvio ottiene esattamente ciò che ha questo. Il file NVRAM e il firmware restano come sono.';
  }

  @override
  String virtHwRevertAllAsk(String name) {
    return 'Scartare tutte le modifiche in attesa del prossimo avvio di $name?';
  }

  @override
  String get virtBackupPlanNew => 'Nuovo piano';

  @override
  String get virtBackupPlanNewTip =>
      'Una pianificazione che esegue il backup solo di questo guest.';

  @override
  String virtBackupPlanOthers(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Esegue il backup anche di altri $count guest',
      one: 'Esegue il backup anche di 1 altro guest',
      zero: 'Nessun altro guest',
    );
    return '$_temp0';
  }

  @override
  String get reduceMotion => 'Riduci movimento';

  @override
  String get copyLink => 'Copia link';

  @override
  String funcNeedsAgentHttps(String func) {
    return '$func richiede una connessione HTTPS a questo Monitor oppure che HTTP sia consentito sia sul Monitor sia nell’app.';
  }

  @override
  String get monitorAccess => 'Accesso';

  @override
  String get monitorChangePassword => 'Cambia password';

  @override
  String get monitorNewPassword => 'Nuova password';

  @override
  String get monitorCurrentPassword => 'La tua password attuale';

  @override
  String get monitorPasswordTooShort => 'Almeno 8 caratteri';

  @override
  String get monitorPasswordMismatch => 'Le password non coincidono';

  @override
  String get monitorErrReauth => 'La password era errata.';

  @override
  String get monitorPasswordNotSaved =>
      'La password è stata cambiata sul Monitor, ma l\'app non è riuscita a salvarla. Aggiorna la password del Monitor nelle impostazioni di questo server.';

  @override
  String get firewall => 'Firewall';

  @override
  String get firewallLinuxOnly =>
      'La gestione del firewall supporta i server Linux con ufw o firewalld.';

  @override
  String get firewallNeedsRoot =>
      'Leggere le regole del firewall richiede root. Inserisci la password di sudo per continuare.';

  @override
  String get firewallIncoming => 'In entrata';

  @override
  String get firewallOutgoing => 'In uscita';

  @override
  String get firewallRouted => 'Inoltrato';

  @override
  String get firewallDefaultPolicy => 'Criterio predefinito';

  @override
  String get firewallLogging => 'Registrazione';

  @override
  String get firewallRules => 'Regole';

  @override
  String get firewallRule => 'Regola';

  @override
  String get firewallAddRule => 'Aggiungi regola';

  @override
  String get firewallAnywhere => 'Ovunque';

  @override
  String firewallFromFmt(String source) {
    return 'da $source';
  }

  @override
  String get firewallFrom => 'Da';

  @override
  String get firewallTo => 'A';

  @override
  String get firewallProtocol => 'Protocollo';

  @override
  String get firewallInterface => 'Interfaccia';

  @override
  String get firewallComment => 'Commento';

  @override
  String get firewallAppProfile => 'Profilo applicazione';

  @override
  String get firewallPrepend => 'Metti prima di tutte le altre regole';

  @override
  String get firewallIpv6Off =>
      'IPv6 è disattivato (IPV6=no): le regole v6 non vengono caricate.';

  @override
  String get firewallReload => 'Ricarica';

  @override
  String get firewallNothingMatched =>
      'Inserisci una porta, un profilo applicazione, un indirizzo o un\'interfaccia.';

  @override
  String get firewallInvalidPort =>
      'Porta non valida. Usa 22, 80,443 o 6000:6010.';

  @override
  String get firewallTooManyPorts =>
      'Al massimo 15 porte; un intervallo conta come due.';

  @override
  String get firewallPortsNeedProtocol =>
      'Un elenco o un intervallo di porte richiede tcp o udp.';

  @override
  String get firewallInvalidAddress =>
      'Indirizzo non valido. Usa un indirizzo IP o una rete come 192.168.1.0/24.';

  @override
  String get firewallMixedIpVersions =>
      'Da e A devono essere entrambi IPv4 o entrambi IPv6.';

  @override
  String get firewallInvalidInterface => 'Nome dell\'interfaccia non valido.';

  @override
  String get firewallInvalidComment =>
      'Il commento non può contenere \' o interruzioni di riga.';

  @override
  String get firewallInvalidProtocol => 'Protocollo non supportato.';

  @override
  String get firewallInterfaceIn => 'Interfaccia in entrata';

  @override
  String get firewallInterfaceOut => 'Interfaccia in uscita';

  @override
  String get firewallSourcePort => 'Porta di origine';

  @override
  String get firewallMoreOptions => 'Altre opzioni';

  @override
  String get firewallNoneInstalled =>
      'Né ufw né firewalld sono installati su questo server. Installane uno con il gestore di pacchetti del sistema, ad esempio `apt install ufw` o `dnf install firewalld`.';

  @override
  String get firewallKeepAccess =>
      'Mantieni prima aperte le porte di questa app';

  @override
  String firewallWillRefuseFmt(String access) {
    return '$access: le nuove connessioni di questa app verranno rifiutate. La connessione in uso resta attiva finché non cade.';
  }

  @override
  String firewallMayRefuseFmt(String access) {
    return '$access: le nuove connessioni a questa app potrebbero essere rifiutate in base all’IP sorgente o all’interfaccia di rete in ingresso; l’app non può determinarlo in anticipo.';
  }

  @override
  String firewallRateLimitedFmt(String access) {
    return '$access: le connessioni saranno limitate. Un indirizzo che ne apre 6 o più in 30 secondi viene rifiutato, e questa app può riconnettersi con quella frequenza.';
  }

  @override
  String get firewallConflict =>
      'ufw e firewalld sono entrambi attivi. Entrambi scrivono le regole del kernel, e l\'ultimo caricato decide cosa passa.';

  @override
  String get firewallDefaultZone => 'Zona predefinita';

  @override
  String get firewallZone => 'Zona';

  @override
  String get firewallTarget => 'Destinazione';

  @override
  String get firewallMasquerade => 'Mascheramento';

  @override
  String get firewallServices => 'Servizi';

  @override
  String get firewallPorts => 'Porte';

  @override
  String get firewallSources => 'Origini';

  @override
  String get firewallInterfaces => 'Interfacce';

  @override
  String get firewallRichRules => 'Regole avanzate';

  @override
  String get firewallForwardPorts => 'Porte inoltrate';

  @override
  String get firewallRuntimeOnly => 'solo runtime';

  @override
  String get firewallPermanentOnly => 'solo permanent';

  @override
  String get firewallThisConnection => 'questa connessione';

  @override
  String get firewallDefaultTag => 'predefinita';

  @override
  String get firewallDrift =>
      'Ciò che è in vigore differisce da ciò che è salvato. Un reload o un riavvio lo sostituisce con la configurazione salvata.';

  @override
  String firewallDriftLockoutFmt(String access) {
    return 'Dopo un reload o un riavvio, $access verrà rifiutato: la configurazione salvata non lo lascia passare.';
  }

  @override
  String get firewallSaveRuntime => 'Salva come permanent';

  @override
  String get firewallReloadLoses =>
      'Le modifiche non salvate come permanent andranno perse.';

  @override
  String get firewallPanic =>
      'La modalità panic è attiva: ogni pacchetto viene scartato.';

  @override
  String get firewallPanicOff => 'Disattiva la modalità panic';

  @override
  String get firewallStoppedNote =>
      'firewalld è fermo. Le modifiche vengono salvate e si applicano al suo avvio.';

  @override
  String get firewallInvalidSource =>
      'Origine non valida. Usa un indirizzo, una rete come 192.168.1.0/24, ipset:NOME o un indirizzo MAC.';

  @override
  String get firewallInvalidRichRule =>
      'Una rich rule inizia con \"rule\" e occupa una sola riga.';

  @override
  String get firewallInvalidForwardPort =>
      'Usa port=80:proto=tcp:toport=8080, con toport, toaddr o entrambi.';

  @override
  String get virtCreateVmidInvalid => 'Un VMID da 100 a 999999999.';

  @override
  String get virtCreateNodeOffline => 'Quel nodo non è online.';

  @override
  String get virtCreateMediaMissing =>
      'Quel supporto di installazione non è su questo host.';

  @override
  String get virtCreateNetworkMissing =>
      'Un nuovo guest non può usare quella rete.';

  @override
  String get virtCreateNotOffered =>
      'Questo host non lo offre per una nuova VM.';

  @override
  String get virtCreateSecureBootNeedsUefi => 'Secure Boot richiede UEFI.';

  @override
  String get virtGuestNotStopped => 'Spegnilo prima.';

  @override
  String get virtGuestIsTemplate => 'È già un modello.';

  @override
  String get virtCreateImageBigger =>
      'L\'immagine è più grande del disco: rendi il disco almeno altrettanto grande.';

  @override
  String get virtBackupIssueStorage =>
      'Quello storage non contiene backup su questo nodo.';

  @override
  String get virtBackupIssueOption =>
      'Non è una modalità o compressione accettata da PVE.';

  @override
  String get virtBackupIssueNodeOffline => 'Il nodo del job non è online.';

  @override
  String get programWaiting => 'In attesa della tua azione';

  @override
  String get programWaitingPermission => 'In attesa della tua approvazione';

  @override
  String get programWaitingQuestion => 'In attesa della tua risposta';

  @override
  String get programWaitingAuth => 'In attesa che tu acceda';

  @override
  String get programStatus => 'Stato del programma';

  @override
  String get programIdle => 'Inattivo';

  @override
  String get programThisShell => 'Questa shell';

  @override
  String get programProgress => 'Avanzamento';

  @override
  String get programCommandRunning => 'È in esecuzione un comando';

  @override
  String get programCommandSucceeded => 'L’ultimo comando è riuscito';

  @override
  String programCommandFailed(int code) {
    return 'L’ultimo comando è terminato con il codice $code';
  }

  @override
  String get programStatusAlerts =>
      'Avvisami quando un programma ha bisogno di te';

  @override
  String get programStatusAlertsTip =>
      'Per un terminale non visibile: quando un programma segnala che ti sta aspettando, che è terminato o che non è riuscito (OSC 7501, OSC 9;4), oppure quando termina un comando eseguito per almeno 30 secondi (OSC 133).';

  @override
  String get termLineHeight => 'Altezza riga';

  @override
  String get termLineHeightTip =>
      'Lo spazio occupato da una riga del terminale, come multiplo della dimensione del carattere da 1,0 a 2,0. Come la dimensione del carattere, determina quante righe possono essere visualizzate.';

  @override
  String get termFontTip =>
      'Se non è selezionato alcun file di font, il terminale usa il font monospaziato del sistema e poi font con glifi CJK ed emoji per quelli mancanti.';

  @override
  String get termPalette => 'Tavolozza';

  @override
  String get termPaletteLight => 'Tavolozza chiara';

  @override
  String get termPaletteDark => 'Tavolozza scura';

  @override
  String get termPaletteTip =>
      'Importa tavolozze di Windows Terminal, iTerm2 o JSON di ServerBox. I pacchetti tema (.fsbt) non modificano i colori del terminale.';

  @override
  String get termPaletteApplyBoth => 'Applica a chiaro e scuro';

  @override
  String termPaletteShowAll(int count) {
    return 'Mostra tutto ($count)';
  }

  @override
  String get termPaletteCollapse => 'Mostra meno';

  @override
  String get termPaletteDragHere => 'Trascina qui';

  @override
  String get termPaletteFileTooLarge =>
      'Il file della tavolozza è troppo grande.';

  @override
  String termPaletteLimitReached(int max) {
    return 'Numero massimo di tavolozze importate ($max) raggiunto. Elimina prima una tavolozza personalizzata.';
  }

  @override
  String get termPaletteEmptyFile => 'Il file della tavolozza è vuoto.';

  @override
  String get termPaletteBinaryUnsupported =>
      'Questo file non è testo UTF-8. I file .itermcolors binari non sono supportati; esporta come XML .itermcolors o JSON.';

  @override
  String get termPaletteUnsupportedFormat =>
      'Non è una tavolozza terminale ServerBox, uno schema Windows Terminal o un file colori iTerm2.';

  @override
  String termPaletteUnsupportedVersion(String version) {
    return 'Versione tavolozza non supportata ($version).';
  }

  @override
  String get termPaletteMissingLightDark =>
      'Una tavolozza ServerBox deve contenere le mappe colori scura e chiara.';

  @override
  String get termPaletteNoWtSchemes =>
      'Nessuno schema Windows Terminal valido trovato in questo file.';

  @override
  String termPaletteInvalidColor(String key) {
    return 'Colore \"$key\" mancante o non valido.';
  }

  @override
  String termPaletteUnsupportedColorSpace(String space) {
    return 'Spazio colore iTerm2 non supportato \"$space\". Sono supportati solo sRGB e Calibrated.';
  }

  @override
  String get termFollowAppBg => 'Segui lo sfondo del tema dell’app';

  @override
  String get termFollowAppBgTip =>
      'Usa il colore di sfondo del tema dell’app invece di quello della tavolozza quando entrambi usano la stessa modalità chiara o scura.';

  @override
  String get netSpeed => 'Velocità di rete';

  @override
  String get inRange => 'nel periodo';

  @override
  String threadsFmt(int count) {
    return '$count thread';
  }

  @override
  String get workspace => 'Area di lavoro';

  @override
  String get workspaceTroubleshoot => 'Diagnostica';

  @override
  String workspaceNotConnected(String server) {
    return '$server non è connesso';
  }

  @override
  String get workspaceConnectHint =>
      'Questo server è impostato per non connettersi all\'avvio.';

  @override
  String workspaceAllTabs(int count) {
    return 'Tutte le schede ($count)';
  }

  @override
  String get workspaceAsleep => 'Non connesso';

  @override
  String workspaceClosed(String what) {
    return 'Chiuso: $what';
  }

  @override
  String get workspaceClosePane => 'Chiudi riquadro';

  @override
  String get workspaceClosePaneHint =>
      'Chiude tutte le sue schede; si può annullare';

  @override
  String get workspaceDropLeft => 'Sinistra';

  @override
  String get workspaceDropRight => 'Destra';

  @override
  String get workspaceDropTop => 'Sopra';

  @override
  String get workspaceDropBottom => 'Sotto';

  @override
  String get workspaceDropMerge => 'Unisci a questo riquadro';

  @override
  String get workspaceEmpty => 'Area di lavoro vuota';

  @override
  String get workspaceEmptyTemplate =>
      'Un\'area di lavoro vuota non ha un layout da salvare';

  @override
  String workspaceFromTemplate(String template, String server) {
    return 'Nuova area di lavoro da “$template” su $server';
  }

  @override
  String get workspaceHidden => 'Nascosto';

  @override
  String get workspaceMaximize => 'Ingrandisci';

  @override
  String workspaceMaximized(int pane, int hidden) {
    return 'Riquadro $pane ingrandito, $hidden nascosti';
  }

  @override
  String workspaceMaximizeHint(String keys) {
    return '$keys, oppure doppio clic sulla barra delle schede';
  }

  @override
  String get workspaceNewEmpty => 'Nuova area di lavoro vuota';

  @override
  String get workspaceNewPane => 'Nuovo riquadro';

  @override
  String get workspaceNewTab => 'Nuova scheda';

  @override
  String get workspaceNewTabFocused => 'Nuova scheda · nel riquadro attivo';

  @override
  String get workspaceNoMatch => 'Nessun risultato';

  @override
  String get workspaceNothingToReopen => 'Niente da riaprire';

  @override
  String workspacePane(int index) {
    return 'Riquadro $index';
  }

  @override
  String get workspacePaneActions => 'Azioni del riquadro';

  @override
  String workspacePaneCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count riquadri',
      one: '1 riquadro',
    );
    return '$_temp0';
  }

  @override
  String get workspacePanes => 'Riquadri';

  @override
  String workspacePanesHead(String workspace) {
    return '$workspace · sono mostrati due riquadri; quello toccato riceve il focus';
  }

  @override
  String workspacePaneTabs(int index) {
    return 'Schede del riquadro $index';
  }

  @override
  String workspacePickView(String server) {
    return 'Nuova scheda su $server · scegli una vista';
  }

  @override
  String get workspaceQuickOpen => 'Apertura rapida';

  @override
  String get workspaceQuickOpenHead => 'Apertura rapida · Enter apre il primo';

  @override
  String get workspaceQuickOpenHint =>
      'Server, viste, schede o aree di lavoro, ad es. db docker';

  @override
  String get workspaceRestore => 'Ripristina';

  @override
  String get workspaceSaveTemplate => 'Salva layout come modello';

  @override
  String get workspaceSeamTip =>
      'Trascina per ridimensionare, doppio clic per uniformare';

  @override
  String get workspaceSplitDown => 'Dividi in basso';

  @override
  String get workspaceSplitRight => 'Dividi a destra';

  @override
  String get workspaceSwitchTo => 'Passa a';

  @override
  String get workspaceSwitchWorkspace => 'Cambia area di lavoro';

  @override
  String workspaceSyncBar(int count) {
    return 'Input sincronizzato: ciò che digiti va ai $count terminali di quest\'area di lavoro';
  }

  @override
  String get workspaceSyncOff => 'Interrompi sincronizzazione input';

  @override
  String get workspaceSyncOn => 'Sincronizza input su tutti i terminali';

  @override
  String get workspaceSyncOnToast =>
      'Input sincronizzato attivo: ciò che digiti in un terminale va a tutti i terminali di quest\'area di lavoro';

  @override
  String get workspaceSyncOffToast => 'Input sincronizzato disattivato';

  @override
  String workspaceTemplateOf(String workspace) {
    return 'Layout di $workspace';
  }

  @override
  String workspaceTemplateSaved(String name) {
    return 'Modello “$name” salvato';
  }

  @override
  String get workspaceTemplatesHead =>
      'Modelli di layout · nuova area di lavoro sul server del riquadro attivo';

  @override
  String get workspaceMoveTo => 'Sposta in un\'area di lavoro';

  @override
  String workspaceMoved(String server, String workspace) {
    return 'Terminale $server spostato in “$workspace”, ancora connesso';
  }

  @override
  String get workspaceNew => 'Nuova area di lavoro';

  @override
  String get workspaceIntoFocused => 'Nel riquadro attivo';

  @override
  String get keybindings => 'Scorciatoie da tastiera';

  @override
  String get kbSearchHint => 'Cerca comandi, tasti o ambiti';

  @override
  String get kbOnlyModified => 'Solo modificate';

  @override
  String get kbResetAll => 'Ripristina tutte le predefinite';

  @override
  String get kbResetAllAsk =>
      'Ripristinare tutte le scorciatoie di questa piattaforma ai valori predefiniti?';

  @override
  String get kbResetDone => 'Scorciatoie predefinite ripristinate';

  @override
  String get kbResetOne => 'Ripristina predefinita';

  @override
  String get kbUnassigned => 'Non assegnata';

  @override
  String get kbFixed => 'Fissa';

  @override
  String get kbModified => 'Modificata';

  @override
  String get kbDefault => 'Predefinita';

  @override
  String get kbFixedHint => 'Questi tasti non possono essere modificati';

  @override
  String get kbNote =>
      'Un terminale in un\'area di lavoro lascia all\'app le combinazioni dell\'area di lavoro e quelle globali; le altre combinazioni qui arrivano alla shell. Comandi di ambiti diversi possono condividere una combinazione.';

  @override
  String kbCurrent(String keys, String scope) {
    return 'Attuale: $keys · Ambito: $scope';
  }

  @override
  String get kbPress => 'Premi una combinazione di tasti';

  @override
  String get kbRecordHint =>
      'Enter per confermare, Esc per annullare. Se il focus si sposta, tocca il riquadro sopra e premi di nuovo.';

  @override
  String kbConflict(String name, String scope) {
    return 'In conflitto con “$name” ($scope)';
  }

  @override
  String get kbConflictNote =>
      'Confermando, questa combinazione viene rimossa dal comando in conflitto.';

  @override
  String get kbRemove => 'Rimuovi scorciatoia';

  @override
  String kbChanged(String name, String keys) {
    return '“$name” ora è $keys';
  }

  @override
  String get kbScopeGlobal => 'Globale';

  @override
  String get kbScopeSettings => 'Pagina impostazioni';

  @override
  String get kbScopeServerTab => 'Scheda server';

  @override
  String get kbWsSplitRight => 'Area di lavoro: dividi a destra';

  @override
  String get kbWsSplitDown => 'Area di lavoro: dividi in basso';

  @override
  String get kbWsFocusLeft => 'Area di lavoro: attiva il riquadro a sinistra';

  @override
  String get kbWsFocusRight => 'Area di lavoro: attiva il riquadro a destra';

  @override
  String get kbWsFocusUp => 'Area di lavoro: attiva il riquadro sopra';

  @override
  String get kbWsFocusDown => 'Area di lavoro: attiva il riquadro sotto';

  @override
  String get kbWsNewTab => 'Area di lavoro: nuova scheda';

  @override
  String get kbWsCloseTab => 'Area di lavoro: chiudi scheda';

  @override
  String get kbWsNextTab => 'Area di lavoro: scheda successiva';

  @override
  String get kbWsPrevTab => 'Area di lavoro: scheda precedente';

  @override
  String get kbWsTabs => 'Area di lavoro: schede del riquadro attivo';

  @override
  String get kbWsReopenTab => 'Area di lavoro: riapri scheda chiusa';

  @override
  String get kbWsMaximize =>
      'Area di lavoro: ingrandisci o ripristina riquadro';

  @override
  String get kbWsSync =>
      'Area di lavoro: sincronizza input su tutti i terminali';

  @override
  String get kbWsQuickOpen => 'Area di lavoro: apertura rapida';

  @override
  String get kbWsSwitcher => 'Area di lavoro: cambia area di lavoro';

  @override
  String get kbHomeTab => 'Home: vai alla scheda 1–9';

  @override
  String get kbAppSettings => 'Apri impostazioni';

  @override
  String get kbSettingsSearch => 'Impostazioni: cerca';

  @override
  String get kbServerPrev => 'Server: server precedente';

  @override
  String get kbServerNext => 'Server: server successivo';

  @override
  String get kbServerList => 'Server: elenco server';

  @override
  String get kbServerClose => 'Server: chiudi dettagli';

  @override
  String get storageTitle => 'Archiviazione';

  @override
  String get storageLinuxOnly =>
      'La gestione dello storage supporta attualmente i server Linux.';

  @override
  String get storageDisks => 'Dischi';

  @override
  String get storageRaid => 'Array RAID';

  @override
  String get storagePools => 'Pool ZFS';

  @override
  String get storageNoFilesystem => 'Nessun file system';

  @override
  String storageUsage(Object total, Object used) {
    return '$used di $total';
  }

  @override
  String storageFree(Object size) {
    return '$size liberi';
  }

  @override
  String get storageBusyMounted => 'In uso';

  @override
  String get storageBusySwap => 'Memoria di scambio';

  @override
  String get storageBusyRaid => 'In un array RAID';

  @override
  String get storageBusyPool => 'In un pool';

  @override
  String get storageBusyVolume => 'Contiene un volume';

  @override
  String get storageBusyReadOnly => 'Sola lettura';

  @override
  String get storageBusySystem => 'Partizione di sistema';

  @override
  String get storageSystemMount =>
      'Il sistema usa questo punto di mount, che resta montato.';

  @override
  String get storageNotMounted => 'Non è più montato nulla in questo punto.';

  @override
  String get storageMount => 'Monta';

  @override
  String get storageUnmount => 'Smonta';

  @override
  String get storageFormat => 'Formatta';

  @override
  String get storageInitialize => 'Inizializza';

  @override
  String get storageSmartTest => 'Test SMART';

  @override
  String get storageFilesystem => 'File system';

  @override
  String get storageLabel => 'Etichetta';

  @override
  String get storageMountpoint => 'Punto di mount';

  @override
  String get storageMountPersist => 'Monta di nuovo a ogni avvio (/etc/fstab)';

  @override
  String get storageMountOwn =>
      'Consenti a ServerBox di scrivere qui (per i backup)';

  @override
  String get storageName => 'Nome';

  @override
  String get storageLevel => 'Livello';

  @override
  String get storageLayout => 'Disposizione';

  @override
  String storagePickDevices(Object count) {
    return 'Scegli almeno $count dispositivi. I dati contenuti andranno persi.';
  }

  @override
  String get storageCreateRaid => 'Crea array RAID';

  @override
  String storageCreateRaidBody(Object devices, Object level, Object name) {
    return 'Crea /dev/$name (RAID $level) da $devices. Tutti i dati presenti andranno persi.';
  }

  @override
  String get storageCreatePool => 'Crea pool';

  @override
  String storageCreatePoolBody(Object devices, Object layout, Object name) {
    return 'Crea il pool $name ($layout) da $devices. Tutti i dati presenti andranno persi.';
  }

  @override
  String storageFormatBody(Object device) {
    return 'Crea un nuovo file system su $device. Tutti i dati presenti andranno persi.';
  }

  @override
  String storageInitializeBody(Object device) {
    return 'Cancella $device e crea una partizione che occupa l’intero disco. Tutti i dati presenti andranno persi.';
  }

  @override
  String storageMountBody(Object device, Object mountpoint) {
    return 'Monta $device in $mountpoint.';
  }

  @override
  String storageUnmountBody(Object mountpoint) {
    return 'Smonta $mountpoint e interrompe il mount all’avvio.';
  }

  @override
  String storageSmartTestBody(Object device) {
    return 'Avvia un breve autotest su $device. Richiede alcuni minuti; avanzamento e risultato vengono mostrati qui.';
  }

  @override
  String get storageAddMember => 'Aggiungi disco';

  @override
  String storageAddMemberBody(Object array, Object device) {
    return 'Aggiunge $device a /dev/$array: sostituisce un membro guasto o resta in attesa come spare. I dati contenuti andranno persi.';
  }

  @override
  String get storageRemoveMember => 'Rimuovi';

  @override
  String storageRemoveMemberBody(Object array, Object device) {
    return 'Contrassegna $device come guasto e lo rimuove da /dev/$array. L’array continua a funzionare senza; sarà degradato se era un membro attivo.';
  }

  @override
  String get storageDeleteRaid => 'Elimina array RAID';

  @override
  String storageDeleteRaidBody(Object array) {
    return 'Arresta /dev/$array e cancella le firme RAID dei suoi membri. I dati andranno persi.';
  }

  @override
  String get storageDestroyPool => 'Elimina pool';

  @override
  String storageDestroyPoolBody(Object name) {
    return 'Elimina il pool $name e tutto ciò che contiene.';
  }

  @override
  String get storageScrub => 'Verifica e riparazione';

  @override
  String storageScrubBody(Object name) {
    return 'Legge tutto il pool $name e ripara ciò che può. L’operazione viene eseguita in background.';
  }

  @override
  String get storageState => 'Stato';

  @override
  String get storageHealthy => 'Integro';

  @override
  String get storageDegraded => 'Degradato';

  @override
  String storageSync(Object action) {
    return 'Sincronizzazione ($action)';
  }

  @override
  String get storageFaulty => 'Guasto';

  @override
  String get storageSpare => 'Riserva';

  @override
  String get storageActive => 'Attivo';

  @override
  String get storageScan => 'Ultima scansione';

  @override
  String storageErrors(Object count) {
    return '$count errori';
  }

  @override
  String get storageNoDisks => 'Nessun disco';

  @override
  String get storageNoArrays => 'Nessun array';

  @override
  String get storageNoPools => 'Nessun pool';

  @override
  String get storageNoMdadm =>
      'mdadm non è installato: qui non è possibile creare o modificare array.';

  @override
  String get storageNoZfs => 'ZFS (zfsutils) non è installato.';

  @override
  String storageTypeToConfirm(Object word) {
    return 'Digita $word per confermare';
  }

  @override
  String get storageConfirmationMismatch =>
      'Il testo di conferma non corrisponde.';

  @override
  String storageInUse(Object device) {
    return '$device è in uso.';
  }

  @override
  String get storageHealthRead => 'Leggi lo stato del disco';

  @override
  String get storageHealthWearing => 'Usura';

  @override
  String get storageHealthFailing => 'In avaria';

  @override
  String get storageHealthAsleep => 'Inattivo';

  @override
  String get storageHealthUnsupported => 'Nessun SMART';

  @override
  String storageTemperature(Object value) {
    return '$value °C';
  }

  @override
  String storagePowerOn(Object hours) {
    return '$hours h acceso';
  }

  @override
  String storageBadSectors(Object count) {
    return '$count settori danneggiati';
  }

  @override
  String storageTesting(Object percent) {
    return 'Autotest: $percent% rimanente';
  }

  @override
  String get storageGrowPartition => 'Estendi partizione';

  @override
  String storageGrowPartitionBody(Object device) {
    return 'Estende $device nello spazio libero successivo. Poi estendi il suo file system.';
  }

  @override
  String get storageEncrypt => 'Crittografa (LUKS)';

  @override
  String get storagePassphrase => 'Frase segreta';

  @override
  String get storagePassphraseAgain => 'Ripeti';

  @override
  String get storagePassphraseHint =>
      'Almeno 8 caratteri. Senza di essa i dati non sono leggibili: conservala al sicuro.';

  @override
  String get storageInvalidPassphrase =>
      'La frase segreta deve contenere da 8 a 512 caratteri su una sola riga.';

  @override
  String get storagePassphrasesDiffer => 'Le frasi segrete non corrispondono.';

  @override
  String get storageEncrypted => 'Crittografato';

  @override
  String get storageLocked => 'Bloccato';

  @override
  String get storageUnlock => 'Sblocca';

  @override
  String storageUnlockBody(Object device) {
    return 'Apre $device con la relativa frase segreta.';
  }

  @override
  String get storageLock => 'Blocca';

  @override
  String storageLockBody(Object device) {
    return 'Chiude $device. Il file system deve essere smontato.';
  }

  @override
  String get storageReplace => 'Sostituisci';

  @override
  String storageReplaceBody(Object name, Object old, Object replacement) {
    return 'Sostituisce $old nel pool $name con $replacement. Il pool vi copia i dati; il contenuto di $replacement andrà perso.';
  }

  @override
  String get storageAttach => 'Duplica';

  @override
  String storageAttachBody(Object existing, Object replacement) {
    return 'Duplica $existing su $replacement. Il contenuto di $replacement andrà perso.';
  }

  @override
  String get storageAddSpare => 'Aggiungi riserva';

  @override
  String storageAddSpareBody(Object devices, Object name) {
    return 'Aggiunge $devices al pool $name come riserve. Il loro contenuto andrà perso.';
  }

  @override
  String get storageRemoveDevice => 'Rimuovi';

  @override
  String storageRemoveDeviceBody(Object device, Object name) {
    return 'Rimuove $device dal pool $name.';
  }

  @override
  String get storageOnline => 'Riporta online';

  @override
  String storageOnlineBody(Object device, Object name) {
    return 'Riporta $device nel pool $name, estendendolo all’intero disco.';
  }

  @override
  String get storageDetails => 'Dettagli';

  @override
  String get storageAttributes => 'Attributi';

  @override
  String get storageAttrValue => 'Valore';

  @override
  String get storageAttrWorst => 'Peggiore';

  @override
  String get storageAttrThresh => 'Soglia';

  @override
  String get storageSelfTests => 'Test automatici';

  @override
  String get storageTestShort => 'Breve';

  @override
  String get storageTestLong => 'Lungo';

  @override
  String get storageTestPassed => 'Superato';

  @override
  String get storageTestFailed => 'Non superato';

  @override
  String get storageTestAborted => 'Interrotto';

  @override
  String storageAtHours(Object hours) {
    return 'a $hours h';
  }

  @override
  String get storageNothingToShow => 'Niente da mostrare';

  @override
  String get storageLongTest => 'Test lungo';

  @override
  String storageSmartLongTestBody(Object device) {
    return 'Avvia un test automatico lungo su $device. Legge l’intero disco: può richiedere ore per un disco grande.';
  }

  @override
  String get storageMountedInside => 'Smonta prima il file system.';

  @override
  String get storageNotRemovable =>
      'Qui è possibile rimuovere solo dispositivi di riserva o cache.';

  @override
  String get storageNotGrowable =>
      'Questo dispositivo non può essere espanso qui.';

  @override
  String get storageOverlapping =>
      'Scegli dispositivi che non si sovrappongono.';

  @override
  String get storageInvalidDevice =>
      'Il dispositivo non è valido o non è più disponibile.';

  @override
  String get storageInvalidMountpoint => 'Il punto di mount non è valido.';

  @override
  String get storageInvalidName => 'Il nome non è valido.';

  @override
  String get storageInvalidFilesystem => 'Il filesystem non è supportato.';

  @override
  String get storageInvalidLabel => 'L’etichetta non è valida.';

  @override
  String get storageInvalidLevel =>
      'Il livello RAID o il layout del pool non è valido.';

  @override
  String get storageTooFewDevices =>
      'Non sono stati selezionati abbastanza dispositivi validi.';

  @override
  String get storageKeyRequired => 'È richiesta una passphrase.';

  @override
  String get storageExpand => 'Espandi';

  @override
  String storageExpandBody(Object device) {
    return 'Espande il file system su $device fino a occupare l’intero dispositivo. Rimane montato.';
  }

  @override
  String get storageGrowRaid => 'Espandi';

  @override
  String storageGrowRaidBody(Object array, Object device) {
    return 'Aggiunge $device a /dev/$array come ulteriore membro attivo. RAID 1 ottiene un altro mirror; RAID 5 e 6 guadagnano spazio al termine della ricostruzione, che può richiedere ore. Poi espandi il file system. I dati contenuti in $device andranno persi.';
  }

  @override
  String get storageAddToPool => 'Aggiungi dischi';

  @override
  String storageAddToPoolBody(Object devices, Object layout, Object name) {
    return 'Aggiunge $devices con disposizione $layout al pool $name per aumentare lo spazio. Non potranno più essere rimossi e i dati contenuti andranno persi.';
  }

  @override
  String get sharingTitle => 'Condivisioni';

  @override
  String get sharingSmb => 'SMB';

  @override
  String get sharingNfs => 'NFS';

  @override
  String get sharingService => 'Servizio';

  @override
  String get sharingRunning => 'In esecuzione';

  @override
  String get sharingStopped => 'Arrestato';

  @override
  String get sharingNfsServer => 'Server NFS';

  @override
  String get sharingNoSamba =>
      'Samba non è installato. Windows, macOS e Linux possono aprire condivisioni SMB.';

  @override
  String get sharingNoNfs =>
      'Il server NFS non è installato. Linux e macOS possono montare esportazioni NFS.';

  @override
  String get sharingInstallSamba => 'Installa Samba';

  @override
  String get sharingInstallSambaBody =>
      'Installa Samba con il gestore pacchetti del sistema.';

  @override
  String get sharingInstallNfs => 'Installa il server NFS';

  @override
  String get sharingInstallNfsBody =>
      'Installa il server NFS con il gestore pacchetti del sistema.';

  @override
  String get sharingAddShare => 'Aggiungi condivisione';

  @override
  String get sharingAddExport => 'Aggiungi esportazione';

  @override
  String get sharingEdit => 'Modifica';

  @override
  String get sharingRemove => 'Rimuovi';

  @override
  String get sharingSave => 'Salva';

  @override
  String sharingSaveSmbBody(Object name, Object path) {
    return 'Condivide $path tramite SMB con il nome $name, quindi ricarica Samba.';
  }

  @override
  String sharingSaveNfsBody(Object path) {
    return 'Esporta $path tramite NFS, quindi ricarica le esportazioni.';
  }

  @override
  String sharingRemoveSmbBody(Object name) {
    return 'Interrompe la condivisione $name. La cartella e i suoi file vengono mantenuti.';
  }

  @override
  String sharingRemoveNfsBody(Object path) {
    return 'Interrompe l’esportazione di $path. La cartella e i suoi file vengono mantenuti.';
  }

  @override
  String get sharingElsewhere => 'Configura al di fuori di ServerBox';

  @override
  String get sharingNoShares => 'Nessuna condivisione SMB';

  @override
  String get sharingNoExports => 'Nessuna esportazione NFS';

  @override
  String get sharingReadOnly => 'Sola lettura';

  @override
  String get sharingReadWrite => 'Lettura e scrittura';

  @override
  String get sharingGuest => 'Ospiti';

  @override
  String get sharingGuestLabel =>
      'Consenti a chiunque sulla rete di accedere senza un account';

  @override
  String get sharingUsersHint =>
      'Account autorizzati (nessuno selezionato: tutti gli account con una password SMB):';

  @override
  String get sharingFolder => 'Cartella';

  @override
  String get sharingFolderHint =>
      'Una cartella sul server, ad esempio un disco montato in Archiviazione.';

  @override
  String get sharingComment => 'Descrizione';

  @override
  String get sharingPasswords => 'Password SMB';

  @override
  String get sharingPasswordsBody =>
      'Samba gestisce password proprie: impostane una per ogni account che si connette.';

  @override
  String get sharingSetPassword => 'Imposta password';

  @override
  String get sharingNewPassword => 'Nuova password SMB';

  @override
  String get sharingNewPasswordAgain => 'Ripeti la password';

  @override
  String get sharingPasswordsDiffer => 'Le due password sono diverse.';

  @override
  String get sharingClientsHint =>
      'Chi può montarla: * per chiunque, un host, un indirizzo o una rete come 192.168.1.0/24.';

  @override
  String get sharingClient => 'Client';

  @override
  String get sharingAddClient => 'Aggiungi client';

  @override
  String get sharingSquashRoot => 'root diventa nobody';

  @override
  String get sharingSquashAll => 'Tutti diventano nobody';

  @override
  String get sharingSquashNone => 'root resta root';

  @override
  String sharingNotAFolder(Object path) {
    return '$path non è una cartella sul server.';
  }

  @override
  String sharingRefused(Object detail) {
    return 'La configurazione è stata rifiutata e quella precedente è stata ripristinata: $detail';
  }

  @override
  String get sharingDuplicate =>
      'Un’altra condivisione usa già questo nome o questa cartella.';

  @override
  String get sharingInvalidName =>
      'Un nome può contenere lettere, numeri e _ . - (massimo 32 caratteri).';

  @override
  String get sharingInvalidPath =>
      'La cartella deve essere un percorso assoluto senza virgolette, barre inverse o ..';

  @override
  String get sharingInvalidClient =>
      'Un client può essere *, un host, un indirizzo o una rete.';

  @override
  String get sharingInvalidPassword => 'Questa password non può essere usata.';

  @override
  String get sharingTimeMachineOption => 'Backup di Time Machine (Mac)';

  @override
  String get sharingRecycleOption => 'Conserva i file eliminati in .recycle';

  @override
  String get sharingTimeMachine => 'Time Machine';

  @override
  String get sharingRecycle => 'Cestino';

  @override
  String get sharingConnectedNow => 'Connessi ora';

  @override
  String get sharingNobodyConnected => 'Nessuno è connesso';

  @override
  String get sharingShowConnections => 'Mostra connessioni';

  @override
  String get sharingShowConnectionsBody => 'Legge chi è connesso come root.';

  @override
  String get sharingConnectionsLinuxOnly =>
      'La gestione delle condivisioni supporta attualmente i server Linux.';

  @override
  String get agentThisDevice => 'Questo dispositivo';

  @override
  String get agentSource => 'Origine';

  @override
  String agentDeleteRemoteTip(String server) {
    return 'L’attività verrà eliminata su $server.';
  }

  @override
  String get agentPlan => 'Piano';

  @override
  String get agentRemoteGone => 'Questa attività non è più sul server.';

  @override
  String agentRemoteReplyHint(String server) {
    return 'Rispondi all’attività su $server';
  }

  @override
  String agentRemoteStatus(String server, String status) {
    String _temp0 = intl.Intl.selectLogic(status, {
      'queued': 'In coda',
      'running': 'In esecuzione',
      'waiting': 'In attesa di una risposta',
      'done': 'Completata',
      'failed': 'Non riuscita',
      'cancelled': 'Interrotta',
      'other': '',
    });
    return '$server · $_temp0';
  }

  @override
  String agentRemoteAlways(String rule) {
    return 'Consenti sempre $rule';
  }

  @override
  String agentRemoteTypeToRun(String name) {
    return 'Digita $name per eseguire';
  }

  @override
  String get agentRemoteRunAnyway => 'Esegui comunque';

  @override
  String agentRemoteSudoFor(String user) {
    return 'Password di $user';
  }

  @override
  String get agentRemoteSudoWrong => 'Password errata';

  @override
  String get agentRemoteSudoRemember => 'Ricorda per 15 minuti';

  @override
  String agentNewOn(String place) {
    return 'Nuova conversazione: $place';
  }

  @override
  String agentRemoteNewHint(String server) {
    return 'Fai una domanda all’agent su $server o assegnagli un’attività.';
  }

  @override
  String get agentModeBypassWarn =>
      'Consenti tutto: eliminazioni, riavvii e modifiche alla configurazione vengono eseguiti senza chiedere.';

  @override
  String get webApps => 'App web';

  @override
  String get webAppUnhealthy => 'Non integra';

  @override
  String get webAppDown => 'Non attiva';

  @override
  String get webAppInstalling => 'Installazione in corso';

  @override
  String get webAppsEmpty =>
      'Nessuna app web. Installale dall\'App Store del pannello Monitor.';

  @override
  String get deskAppOpensInPanel => 'Si apre nel pannello';

  @override
  String get webAppVersion => 'Versione';

  @override
  String get webAppHomepage => 'Sito web';

  @override
  String webAppUpdate(String version) {
    return 'È disponibile la versione $version. Aggiornala dal pannello Monitor.';
  }

  @override
  String noticeStackDown(String app) {
    return '$app è fermo';
  }

  @override
  String noticeStackDownBody(String services) {
    return 'Non in esecuzione: $services.';
  }

  @override
  String get noticeStackDownBodyEmpty => 'Nessun container è in esecuzione.';

  @override
  String noticeStackUnhealthy(String app) {
    return '$app non è in buono stato';
  }

  @override
  String noticeStackUnhealthyBody(String services) {
    return 'Controllo di integrità non superato: $services.';
  }

  @override
  String noticeStackBack(String app) {
    return '$app è di nuovo in esecuzione';
  }

  @override
  String get noticeStackBackBody => 'Tutti i container sono attivi.';

  @override
  String noticeStackUpdate(String app) {
    return 'È disponibile un aggiornamento per $app';
  }

  @override
  String noticeStackUpdateBody(String project, String version, String current) {
    return 'È possibile installare $project $version (attuale: $current).';
  }

  @override
  String noticeStorageArrayDegraded(String array) {
    return '/dev/$array è degradato';
  }

  @override
  String get noticeStorageArrayDegradedBody =>
      'Un membro è guasto o mancante; l’array funziona senza ridondanza.';

  @override
  String noticeStorageArrayBack(String array) {
    return '/dev/$array è di nuovo integro';
  }

  @override
  String get noticeStorageArrayBackBody => 'Tutti i membri funzionano.';

  @override
  String noticeStoragePoolUnhealthy(String pool, String health) {
    return 'Il pool $pool è $health';
  }

  @override
  String get noticeStoragePoolUnhealthyBody =>
      'Apri Archiviazione per vedere quale dispositivo è coinvolto.';

  @override
  String noticeStoragePoolBack(String pool) {
    return 'Il pool $pool è di nuovo online';
  }

  @override
  String get noticeStoragePoolBackBody => 'Tutti i dispositivi funzionano.';

  @override
  String noticeStorageDiskFailing(String device) {
    return '$device sta per guastarsi';
  }

  @override
  String get noticeStorageDiskFailingBody =>
      'Il controllo SMART o l’autotest non è riuscito: copia altrove i dati contenuti e sostituisci il disco.';

  @override
  String noticeStorageDiskSectors(String device, int count) {
    return '$device ha $count settori danneggiati';
  }

  @override
  String noticeStorageDiskSectorsBody(int was) {
    return 'Prima erano $was. Un disco che accumula settori danneggiati spesso si guasta presto.';
  }

  @override
  String noticeStorageMaintenanceFailed(String task) {
    return 'La manutenzione dell’archiviazione non è stata eseguita: $task';
  }

  @override
  String get storageTaskScrub => 'Controlla pool e array RAID';

  @override
  String get storageTaskSmartShort => 'Autotest SMART breve';

  @override
  String get storageTaskSmartLong => 'Autotest SMART lungo';

  @override
  String get storageNeedsSudo =>
      'sudo ha richiesto una password: avvia Monitor come root oppure consenti i comandi qui sopra.';

  @override
  String get monitorTab => 'Monitor';

  @override
  String get monitorOverview => 'Panoramica';

  @override
  String get monitorNotices => 'Notifiche';

  @override
  String get monitorAudit => 'Registro di controllo';

  @override
  String get monitorLive => 'Sessioni e dispositivi';

  @override
  String get monitorNoAgents =>
      'Nessun server è ancora raggiunto tramite Monitor.';

  @override
  String get monitorNotOffered =>
      'Questa versione di Monitor non lo offre. Aggiorna Monitor.';

  @override
  String get monitorAlertsNotOffered =>
      'Questa versione del Monitor non segnala gli avvisi.';

  @override
  String get monitorAlertsNone => 'Nessuna regola è attiva.';

  @override
  String monitorFiringFor(String duration) {
    return 'attiva da $duration';
  }

  @override
  String monitorAgentUpdate(String version) {
    return '$version disponibile';
  }

  @override
  String monitorUnread(int count) {
    return '$count da leggere';
  }

  @override
  String monitorAppsUnwell(int count) {
    return 'App con problemi: $count';
  }

  @override
  String monitorAppsUpdates(int count) {
    return 'Aggiornamenti app: $count';
  }

  @override
  String get monitorUpdatesOnly => 'Solo aggiornamenti';

  @override
  String get monitorNoUpdates => 'Nessuna app ha aggiornamenti.';

  @override
  String get monitorNoticesEmpty => 'Nessuna notifica.';

  @override
  String get monitorMarkAllRead => 'Segna tutto come letto';

  @override
  String get monitorAuditExec => 'Comandi';

  @override
  String get monitorAuditMachine => 'Gestione della macchina';

  @override
  String get monitorAuditListen => 'Porte in ascolto';

  @override
  String get monitorAuditTicket => 'Ticket di connessione';

  @override
  String get monitorAuditPush => 'Canali di notifica';

  @override
  String get monitorAuditAdmin => 'Account';

  @override
  String get monitorAuditDenied => 'Negato';

  @override
  String get monitorLoadMore => 'Carica altro';

  @override
  String get monitorLiveSessions => 'Sessioni del terminale';

  @override
  String get monitorLiveConnections => 'Connessioni';

  @override
  String get monitorLiveWatchTokens => 'Token di orologio e widget';

  @override
  String get monitorLiveDevices => 'Dispositivi che hanno effettuato l’accesso';

  @override
  String get monitorLiveDevicesTip =>
      'Dimenticare un dispositivo fa contare il suo prossimo accesso nel limite di tentativi falliti dell’account. Non lo disconnette: un dispositivo che ha la password accede di nuovo. Cambia la password per escludere un dispositivo.';

  @override
  String get monitorLiveAttached => 'Collegata';

  @override
  String get monitorLiveDetached => 'Scollegata';

  @override
  String get monitorLiveEnd => 'Termina';

  @override
  String get monitorLiveRevoke => 'Revoca';

  @override
  String get monitorLiveForget => 'Dimentica';

  @override
  String monitorLiveEndSessionConfirm(String name) {
    return 'Terminare la sessione del terminale «$name»? Ciò che vi è in esecuzione si ferma.';
  }

  @override
  String monitorLiveEndConnectionConfirm(String name) {
    return 'Terminare la connessione a $name?';
  }

  @override
  String monitorLiveRevokeConfirm(String name) {
    return 'Revocare il token di $name? Smette di aggiornarsi finché non viene configurato di nuovo.';
  }

  @override
  String monitorLiveForgetConfirm(String name) {
    return 'Dimenticare $name?';
  }

  @override
  String monitorLiveExpires(String time) {
    return 'Scade: $time';
  }

  @override
  String get monitorLiveStream => 'Connessione inoltrata';

  @override
  String get monitorLiveAccepted => 'Connessione inoltrata in ingresso';

  @override
  String get monitorLiveConsole => 'Console';

  @override
  String monitorAgentsCount(int count) {
    return '$count Monitor';
  }

  @override
  String get monitorStatOnline => 'Online';

  @override
  String get monitorStatFiring => 'Avvisi attivi';

  @override
  String get monitorStatUnread => 'Da leggere';

  @override
  String get monitorStatUpdates => 'Aggiornamenti app';

  @override
  String get monitorAuditEmpty => 'Nessuna voce corrisponde.';

  @override
  String get monitorLiveNoSessions => 'Nessuna sessione del terminale aperta.';

  @override
  String get monitorLiveNoConnections => 'Nessun inoltro attivo.';

  @override
  String get monitorLiveNoTokens => 'Nessun orologio o widget associato.';

  @override
  String get monitorLiveNoDevices =>
      'Nessun dispositivo ha effettuato l’accesso.';

  @override
  String get monitorUpdateAgent => 'Aggiorna Monitor';

  @override
  String get monitorAgentTooOldTip =>
      'La scheda Monitor indica come aggiornarlo.';

  @override
  String get monitorAgentTooOldBody =>
      'Questo Monitor è precedente alla password unica e l’app non riesce ad accedere. Dopo l’aggiornamento, la password è quella del suo account amministratore più vecchio.';

  @override
  String monitorAgentOutdatedBody(String latest, String running) {
    return 'È uscita la $latest; questo Monitor esegue la $running.';
  }

  @override
  String get monitorUpdateRunHint =>
      'Eseguilo sul server, con l’account da cui è stato installato il Monitor:';

  @override
  String get monitorUpdateSshHint =>
      'Il terminale lo esegue. Se il Monitor è installato a livello di sistema e il terminale passa da SSH, sudo vi chiederà la password.';

  @override
  String get monitorUpdateNoSsh =>
      'L\'app non può aprire un terminale su questo server: eseguilo lì tu stesso.';

  @override
  String get monitorUpdateDocker =>
      'In Docker? Scarica la nuova immagine e ricrea il container.';

  @override
  String get monitorUpdateAfter =>
      'Dopo il riavvio, aggiorna la scheda Monitor.';

  @override
  String get monitorUpdateInTerminal => 'Esegui in un terminale';

  @override
  String get monitorHowToUpdate => 'Come aggiornare';

  @override
  String get monitorUpdateNix =>
      'Installato con il modulo NixOS: aggiornalo dalla configurazione di sistema e ricostruisci.';

  @override
  String get noticeAgentUpdate => 'È disponibile un aggiornamento del Monitor';

  @override
  String get monitorUpdateLegacyUser => 'Nome dell\'account';

  @override
  String get monitorUpdateLegacyHint =>
      'Questo Monitor accede ancora con nome account e password: il nome usato prima da questa app (spesso admin) e la password salvata.';

  @override
  String get monitorUpdateNow => 'Aggiorna ora';

  @override
  String get monitorUpdating => 'Aggiornamento…';

  @override
  String get monitorUpdateRestarting =>
      'Monitor si sta riavviando; la connessione torna tra pochi secondi…';

  @override
  String monitorUpdateDone(String version) {
    return 'Aggiornato: Monitor esegue $version.';
  }

  @override
  String get monitorUpdateFailed =>
      'Aggiornamento non riuscito. L\'output è sopra.';

  @override
  String get monitorUpdateAgentHint =>
      'il Monitor esegue l\'installer separato da sé, quindi il riavvio non interrompe l\'aggiornamento. Nel frattempo la connessione cade per qualche secondo; questa finestra segue l\'aggiornamento oltre il riavvio.';

  @override
  String get monitorUpdateSudoPassword => 'Password di sudo';

  @override
  String get monitorUpdateSudoHint =>
      'Qui l\'installer richiede root (un servizio OpenRC). La password è usata una volta e non viene salvata.';

  @override
  String get monitorUpdateSudoRefused =>
      'sudo non ha accettato questa password.';

  @override
  String get monitorUpdateNoAnswer =>
      'Monitor non è tornato. Controllalo sul server.';

  @override
  String get keyArrowDown => 'Freccia giù';

  @override
  String get keyArrowLeft => 'Freccia sinistra';

  @override
  String get keyArrowRight => 'Freccia destra';

  @override
  String get keyArrowUp => 'Freccia su';

  @override
  String get keyControl => 'Control';

  @override
  String get keyEscape => 'Esc';

  @override
  String get keyPageDown => 'Pagina giù';

  @override
  String get keyPageUp => 'Pagina su';

  @override
  String get termTextView => 'Visualizza come testo';

  @override
  String termTextLetGo(int count) {
    return 'Righe precedenti non più conservate: $count';
  }

  @override
  String get systemGroups => 'Gruppi';

  @override
  String get userGid => 'GID';

  @override
  String get userGroupMembers => 'Membri';

  @override
  String get userPrimaryMembers => 'Membri primari';

  @override
  String get userSystemGroup => 'Gruppo di sistema';

  @override
  String get userMembersHint => 'alice,bob';

  @override
  String get userRegularGroup => 'Normale';

  @override
  String get termMetricsBar => 'Letture del server sotto il terminale';

  @override
  String get termMetricsBarTip =>
      'CPU, memoria, rete e disco, come nella scheda del server. Sul telefono, sopra i tasti virtuali.';

  @override
  String get launchFailedTitle => 'ServerBox non è riuscito ad avviarsi';

  @override
  String get launchFailedBody =>
      'Copia l\'errore qui sotto e segnalalo in una issue su GitHub, insieme ai file di log.';

  @override
  String launchFailedLogs(String path) {
    return 'Log: $path';
  }

  @override
  String get reconnect => 'Riconnetti';

  @override
  String get reconnectEndsShell =>
      'Non c’è una sessione tmux da ricollegare: riconnettere chiude questa shell e tutto ciò che vi è ancora in esecuzione, e ne cancella l’output dallo schermo.';

  @override
  String get handedness => 'Mano dominante';

  @override
  String get handednessLeft => 'Mano sinistra';

  @override
  String get handednessRight => 'Mano destra';

  @override
  String get handednessTip =>
      'Dal lato della mano con cui lo tieni, le schede stanno nella colonna accanto alla barra di stato, come le barre del sistema.';

  @override
  String get storeUnreadableTitle => 'Impossibile aprire i dati precedenti';

  @override
  String get storeUnreadableKeyLost =>
      'La chiave che cifra i dati di ServerBox non è più nell\'archivio chiavi del sistema. Succede quando il sistema reimposta l\'archivio chiavi, quando il servizio portachiavi non è disponibile o quando i dati dell\'app sono stati copiati da un altro dispositivo, ad esempio con uno strumento di migrazione. Senza quella chiave i dati non si possono decifrare, quindi ServerBox è stato avviato senza dati.';

  @override
  String get storeUnreadableKeyRejected =>
      'La chiave nell\'archivio chiavi del sistema non apre i dati di ServerBox: sono stati cifrati con un\'altra chiave, oppure il file è danneggiato. ServerBox è stato avviato senza dati.';

  @override
  String storeUnreadableKept(String path) {
    return 'Il file precedente è conservato in:\n$path\nRipristina un backup per recuperare i tuoi server.';
  }

  @override
  String get storeKeyLostAsk =>
      'La chiave che cifra i dati di ServerBox non è nell\'archivio chiavi di sistema. Se l\'archivio chiavi o il portachiavi è solo temporaneamente non disponibile, ad esempio non ancora sbloccato, riprova. Altrimenti ServerBox può avviarsi senza dati; il vecchio file viene conservato.';

  @override
  String get storeKeyLostStartEmpty => 'Avvia senza dati';

  @override
  String get storeVaultFailedAsk =>
      'L\'archivio chiavi di sistema non è riuscito a decifrare la chiave che cifra i dati di ServerBox. Se l\'errore è occasionale, riprova, se necessario dopo aver riavviato il dispositivo. Se si ripete ogni volta, i dati non possono essere decifrati e ServerBox può avviarsi senza dati; il vecchio file viene conservato. L\'avvio senza dati cancella anche la password di backup, le credenziali WebDAV e GitHub e le password sudo salvate.';

  @override
  String get storeVaultFailedRootHint =>
      'Su un dispositivo con root, un modulo che intercetta l\'archivio chiavi (come TrickyStore) causa questo errore. Rimuovi questa app dall\'elenco di destinazione del modulo, poi avvia senza dati.';

  @override
  String get storeUnreadableVaultFailed =>
      'L\'archivio chiavi di sistema non è riuscito a decifrare la chiave che cifra i dati di ServerBox, quindi ServerBox ha reimpostato le sue voci nell\'archivio chiavi e si è avviato senza dati. La password di backup, le credenziali WebDAV e GitHub e le password sudo salvate vanno inserite di nuovo.';

  @override
  String get hostCertAuthorities => 'Autorità di certificazione host';

  @override
  String get hostCertAuthoritiesTip =>
      'Un host il cui certificato è firmato da una di queste è considerato attendibile senza chiedere, come con @cert-authority di OpenSSH; per gli altri host si chiede alla prima connessione, come prima. Gli host sono modelli separati da virgole con * e ?, e ! per escludere; una porta diversa da 22 si confronta come [host]:port.';

  @override
  String get hostCertAuthorityInvalid =>
      'Non è una chiave pubblica SSH supportata (ssh-ed25519, ssh-rsa o ecdsa-sha2-*)';

  @override
  String get hostCertAuthorityNoHosts =>
      'Indica gli host che garantisce, ad esempio *';

  @override
  String get hostCertAuthorityExists => 'Già nell\'elenco';

  @override
  String get addToHomeScreen => 'Aggiungi alla schermata Home';

  @override
  String transfersActive(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count trasferimenti',
      one: '1 trasferimento',
    );
    return '$_temp0';
  }

  @override
  String get syncKeyRotate => 'Sostituisci la chiave di sincronizzazione';

  @override
  String get discoverIntro => 'Trova macchine da aggiungere come server.';

  @override
  String get lan => 'LAN';

  @override
  String get discoveryScan => 'Scansiona';

  @override
  String get discoveryScanAgain => 'Scansiona di nuovo';

  @override
  String get discoveryScanning => 'Scansione…';

  @override
  String discoveryFound(int count) {
    return '$count trovati';
  }

  @override
  String discoverySelected(int count) {
    return '$count selezionati';
  }

  @override
  String discoveryAddN(int count) {
    return 'Aggiungi $count';
  }

  @override
  String discoveryAddedN(int count) {
    return '$count aggiunti';
  }

  @override
  String get discoveryAdded => 'Aggiunto';

  @override
  String get discoveryExists => 'Già presente';

  @override
  String get localServerNoSsh => 'Senza SSH';

  @override
  String get introWelcome =>
      'Stato, terminale, file e container per server Linux, Unix e Windows, tramite SSH o il Monitor.';

  @override
  String get security => 'Sicurezza';

  @override
  String get sshConfig => 'Config SSH';

  @override
  String get tailscaleStopped => 'Tailscale non è in esecuzione';

  @override
  String get tailscaleStoppedTip =>
      'Installato su questo dispositivo, ma non connesso a una tailnet.';

  @override
  String get cloudflareApiToken => 'Token API';

  @override
  String get cloudflareApiTokenTip =>
      'Richiede Account · Cloudflare Tunnel · Read.';

  @override
  String get discoveryChooseFile => 'Scegli file';

  @override
  String get discoveryOnline => 'Online';

  @override
  String get discoveryOffline => 'Offline';

  @override
  String get discoverySelectAll => 'Seleziona tutto';

  @override
  String get discoveryFilter => 'Filtra per nome o indirizzo';

  @override
  String get discoverySameMachine => 'Stessa macchina, più indirizzi';

  @override
  String get discoveryPrimaryAddress => 'Indirizzo principale';

  @override
  String get discoveryAlternateAddress => 'Indirizzo alternativo';

  @override
  String get agentPermsGroup => 'Agent';

  @override
  String get discardUnsaved => 'Scartare le modifiche non salvate?';

  @override
  String get syncAuto => 'Sincronizzazione automatica';

  @override
  String get syncOff => 'Disattivata';

  @override
  String get syncDone => 'Sincronizzato';

  @override
  String syncLastAt(String time) {
    return 'Ultima sincronizzazione $time';
  }

  @override
  String get syncNow => 'Sincronizza ora';

  @override
  String syncSwitchBody(String name) {
    return 'La sincronizzazione automatica con $name verrà disattivata. I backup già presenti verranno conservati.';
  }

  @override
  String get bakPwdSet => 'Impostata';

  @override
  String get bakPwdNotSet => 'Non impostata';

  @override
  String get syncChannel => 'Canale';

  @override
  String get syncStateFailed => 'Sincronizzazione non riuscita';

  @override
  String get syncStatePassword => 'Password diversa';

  @override
  String get syncStateUpdate => 'Aggiornamento necessario';

  @override
  String get syncStateRunning => 'Sincronizzazione in corso';

  @override
  String syncRefused(String reason) {
    return 'LK Cloud ha rifiutato la sincronizzazione ($reason)';
  }

  @override
  String get sshAgent => 'ssh-agent';

  @override
  String get sshAgentForward => 'Inoltra al server';

  @override
  String sshAgentUnset(String name) {
    return 'Nessun socket ssh-agent trovato da $name';
  }

  @override
  String get sshAgentUnsupported =>
      'Questo dispositivo non può usare un ssh-agent';

  @override
  String sshAgentNotPipe(String path) {
    return 'Su Windows un ssh-agent si raggiunge tramite una named pipe, e $path non lo è';
  }

  @override
  String sshAgentUnreachable(String path, String reason) {
    return 'Impossibile raggiungere l\'ssh-agent in $path: $reason';
  }

  @override
  String get bmcLocator => 'Luce di localizzazione';

  @override
  String get bmcBoot => 'Override di avvio';

  @override
  String get bmcBootDisabled => 'Ordine predefinito';

  @override
  String get bmcBootOnce => 'Solo il prossimo avvio';

  @override
  String get bmcBootContinuous => 'Ogni avvio';

  @override
  String get bmcBootTarget => 'Dispositivo';

  @override
  String get bmcVirtualMedia => 'Supporti virtuali';

  @override
  String get bmcInsertMedia => 'Inserisci';

  @override
  String get bmcEjectMedia => 'Espelli';

  @override
  String get bmcImageUrl => 'URL dell\'immagine';

  @override
  String get bmcImageUrlInvalid =>
      'Serve un URL http(s), NFS o SMB dell\'immagine, senza credenziali';

  @override
  String get bmcDrives => 'Dischi';

  @override
  String get bmcNoStorage => 'Il servizio non riporta alcuno storage';

  @override
  String bmcClearLogConfirm(String log, String server) {
    return 'Svuotare $log su $server?';
  }

  @override
  String get bmcEntriesTruncated => 'Sono mostrate solo le voci più recenti';

  @override
  String get bmcDrivesTruncated => 'Sono mostrati solo i primi dischi';

  @override
  String get shareStatus => 'Condividi stato';

  @override
  String get hideServerName => 'Nascondi nome del server';

  @override
  String get hideSystemVersion => 'Nascondi versione del sistema';

  @override
  String get average => 'media';

  @override
  String get monitorMcpAccess => 'Accesso MCP';

  @override
  String get monitorMcpEndpoint => 'Punto di connessione';

  @override
  String get monitorMcpGlobalPolicy => 'Permessi globali';

  @override
  String get monitorMcpTokens => 'Token';

  @override
  String get monitorMcpNewToken => 'Nuovo token';

  @override
  String get monitorMcpDays => 'Giorni';

  @override
  String get monitorMcpCreated => 'Token';

  @override
  String get monitorMcpRevoke => 'Revoca';

  @override
  String monitorMcpRevokeHint(String name) {
    return 'Revocare $name?';
  }

  @override
  String get monitorMcpLastUsed => 'Ultimo uso';

  @override
  String get monitorMcpNeverUsed => 'Mai usato';

  @override
  String get monitorMcpExpires => 'Scade';

  @override
  String get monitorMcpExpired => 'Scaduto';

  @override
  String get monitorMcpNoTokens => 'Nessun token';

  @override
  String get monitorMcpAllScopes => 'Tutti i permessi';

  @override
  String get monitorMcpAllowlist => 'Lista consentiti';

  @override
  String get monitorMcpScopeRead => 'Letture';

  @override
  String get monitorMcpScopeFsRead => 'Lettura file';

  @override
  String get monitorMcpScopeFsWrite => 'Scrittura file';

  @override
  String get monitorMcpScopeExec => 'Esecuzione comandi';

  @override
  String get monitorMcpScopeProcess => 'Processi';

  @override
  String get monitorMcpScopeService => 'Servizi';

  @override
  String get monitorMcpScopeContainer => 'Container';

  @override
  String get monitorMcpScopeCron => 'Cron';

  @override
  String get monitorMcpScopeVirt => 'Virtualizzazione';

  @override
  String get monitorMcpScopeStacks => 'App web';

  @override
  String get monitorMcpScopePower => 'Alimentazione';

  @override
  String get monitorMcpNameRequired => 'Inserisci un nome.';

  @override
  String get monitorMcpScopesRequired => 'Scegli almeno un permesso.';

  @override
  String get monitorMcpPasswordRequired => 'Inserisci la password.';

  @override
  String get appMcpServer => 'Server MCP';

  @override
  String get appMcpClient => 'Strumenti e client MCP';

  @override
  String get appMcpAddress => 'IPv4:porta / [IPv6]:porta';

  @override
  String get appMcpRegistry => 'Registro dei token MCP non valido.';

  @override
  String get appMcpName => 'Inserisci un nome per il token.';

  @override
  String get appMcpBusy =>
      'È in corso il salvataggio di un’altra modifica ai token.';

  @override
  String get appMcpProtect => 'Impossibile proteggere il registro dei token.';

  @override
  String get appMcpListenBusy => 'Il server MCP sta cambiando stato.';

  @override
  String get appMcpInvalidAddress =>
      'Inserisci un indirizzo IP e una porta, ad esempio 0.0.0.0:49762 o [::]:49762.';

  @override
  String get uptimer => 'Uptimer';

  @override
  String get uptimerStatusUp => 'Attivo';

  @override
  String get uptimerStatusDown => 'Non raggiungibile';

  @override
  String get uptimerStatusMaintenance => 'Manutenzione';

  @override
  String get uptimerStatusPaused => 'In pausa';

  @override
  String get uptimerStatusUnknown => 'Sconosciuto';

  @override
  String get uptimerTest => 'Testa';

  @override
  String get uptimerPause => 'Pausa';

  @override
  String get uptimerResume => 'Riprendi';

  @override
  String get uptimerLatency => 'Latenza';

  @override
  String get uptimerOutages => 'Interruzioni';

  @override
  String get uptimerNoOutages => 'Nessuna interruzione';

  @override
  String get uptimerOngoing => 'In corso';

  @override
  String get uptimerUpcoming => 'In programma';

  @override
  String get uptimerInterval => 'Intervallo';

  @override
  String get uptimerTimeout => 'Tempo limite';

  @override
  String get uptimerGracePeriod => 'Periodo di grazia';

  @override
  String get uptimerGroup => 'Gruppo';

  @override
  String get uptimerDisplayUrl => 'URL visualizzato';

  @override
  String get uptimerTarget => 'Destinazione';

  @override
  String get uptimerType => 'Tipo';

  @override
  String get uptimerPublic => 'Pagina di stato pubblica';

  @override
  String get uptimerActive => 'Attivo';

  @override
  String get uptimerMethod => 'Metodo';

  @override
  String get uptimerFollowRedirects => 'Segui reindirizzamenti';

  @override
  String get uptimerExpectedStatus => 'Codici di stato attesi';

  @override
  String get uptimerForbiddenStatus => 'Codici di stato vietati';

  @override
  String get uptimerHeaders => 'Intestazioni';

  @override
  String get uptimerBody => 'Corpo';

  @override
  String get uptimerKeyword => 'Parola chiave richiesta';

  @override
  String get uptimerForbiddenKeyword => 'Parola chiave vietata';

  @override
  String get uptimerMatchContains => 'Contiene';

  @override
  String get uptimerMatchRegex => 'Regex';

  @override
  String get uptimerPushUrl => 'URL di push';

  @override
  String get uptimerRotatePushUrl => 'Ruota URL di push';

  @override
  String uptimerRotatePushUrlConfirm(String name) {
    return 'Ruotare l\'URL di push per $name? L\'URL precedente smetterà subito di funzionare.';
  }

  @override
  String get uptimerPushUrlOnce =>
      'Mostrato una sola volta. Salva questo URL prima di chiudere.';

  @override
  String get uptimerDowntime => 'Tempo di inattività';

  @override
  String get uptimerLoadMore => 'Carica altro';

  @override
  String uptimerMinIntervalHint(int sec) {
    return 'Min. $sec s';
  }

  @override
  String get uptimerSchedule => 'Pianificazione';

  @override
  String get uptimerHttpRequest => 'Richiesta HTTP';

  @override
  String get uptimerResponseValidation => 'Verifica della risposta';

  @override
  String get sshTooManyKeysWarning =>
      'Selezionare molte chiavi può raggiungere il limite di tentativi di autenticazione del server o causare il blocco dell\'IP.';

  @override
  String get webdavRemoveConfirm =>
      'Cancellare l\'URL e le credenziali WebDAV salvati? I backup remoti non verranno eliminati.';

  @override
  String get webdavRemoveActiveConfirm =>
      'Cancellare l\'URL e le credenziali WebDAV salvati e disattivare la sincronizzazione automatica? I backup remoti non verranno eliminati.';

  @override
  String get sshProxy => 'Proxy';

  @override
  String get sshProxies => 'Proxy';

  @override
  String get sshRouteDirect => 'Diretto';

  @override
  String get sshRouteCommand => 'Comando';

  @override
  String get sshRouteTailcat => 'Tailcat';

  @override
  String get tailcatAddress => 'Indirizzo Tailcat';

  @override
  String get tailcatDerpMapUrl => 'URL mappa DERP personalizzata';

  @override
  String get tailcatAddressInvalid =>
      'Indirizzo Tailcat non valido (previsto tc...)';

  @override
  String get tailcatDerpMapUrlInvalid =>
      'URL mappa DERP non valido (usa https://, oppure http:// solo per host loopback o privati, senza credenziali incorporate)';

  @override
  String get tailcatScanQr => 'Scansiona QR Tailcat';

  @override
  String get shareOmittedMissingProxy =>
      'Il proxy SSH, perché non è presente nell\'archivio proxy di questo dispositivo.';

  @override
  String get shareOmittedTailscale => 'Il collegamento alla rete Tailscale.';

  @override
  String get shareOmittedCloudflareToken =>
      'Il token di servizio Cloudflare, perché non è ancora sincronizzato su questo dispositivo.';

  @override
  String get settingsCredentials => 'Credenziali';

  @override
  String get tray => 'Barra di stato';

  @override
  String get mosh => 'Mosh';

  @override
  String get moshTip =>
      'Terminale UDP con predizione dell\'eco locale e roaming. Richiede mosh-server e accesso UDP diretto.';

  @override
  String get moshPrediction => 'Predizione';

  @override
  String get moshPredictionAdaptive => 'Adattiva';

  @override
  String get moshPredictionAlways => 'Sempre';

  @override
  String get moshPredictionNever => 'Mai';

  @override
  String get moshUdpPort => 'Porta UDP';

  @override
  String get moshServerPath => 'Percorso di mosh-server';

  @override
  String get moshUnavailableViaProxy =>
      'Non disponibile con jump server, proxy, Tailscale, Tailcat o ProxyCommand.';

  @override
  String moshLastContactFmt(int sec) {
    return 'Mosh · Ultimo contatto ${sec}s fa';
  }

  @override
  String get moshUseSsh => 'Usa SSH';

  @override
  String get moshServerNotFound => 'mosh-server non trovato sul server.';

  @override
  String get moshUdpTimeout =>
      'Handshake UDP scaduto. Assicurati che le porte UDP 60000–61000 siano aperte.';

  @override
  String get appleWatchApp => 'App Watch';

  @override
  String get settingsGroupPreferences => 'Preferenze';

  @override
  String get settingsGroupDataAbout => 'Dati e informazioni';

  @override
  String get syncReset => 'Ripristina sincronizzazione';

  @override
  String get syncResetLocal => 'Ripristina stato locale';

  @override
  String syncResetLocalTip(String remote) {
    return 'Cancella lo stato di sincronizzazione locale e scarica di nuovo da $remote. I dati sul cloud vengono conservati.';
  }

  @override
  String get syncResetRemote => 'Ripristina dati cloud';

  @override
  String syncResetRemoteTip(String remote) {
    return 'Elimina i dati sincronizzati e la chiave su $remote, quindi carica da questo dispositivo.';
  }

  @override
  String syncResetRemoteConfirm(String remote) {
    return 'Eliminare i dati sincronizzati e la chiave di sincronizzazione su $remote, quindi ricaricare da questo dispositivo? Gli altri dispositivi avranno bisogno della password di backup attuale per sincronizzarsi di nuovo.';
  }

  @override
  String get aboutOtherApps => 'Altre app';

  @override
  String get aboutMosaicItDesc =>
      'Oscuramento per la privacy offline sul dispositivo';

  @override
  String get aboutLlmBoxDesc => 'Client AI multimodello multipiattaforma';

  @override
  String get aboutMFuseDesc => 'Utilità leggera per file e media';

  @override
  String get aboutAcknowledgements => 'Riconoscimenti';

  @override
  String get aboutContributors => 'Collaboratori';

  @override
  String get aboutParticipants => 'Partecipanti';

  @override
  String get aboutMapData => 'Dati cartografici';

  @override
  String get tagManage => 'Gestisci tag';

  @override
  String get tagHidden => 'Nascosto';

  @override
  String get tagDuplicate => 'Il tag esiste già';

  @override
  String get tagHideInstead => 'Nascondi invece';

  @override
  String tagDeleteInUseTip(String tag, int count) {
    return 'Rimuove #$tag da $count elementi senza eliminare gli elementi stessi.';
  }

  @override
  String tagDeleteUnusedTip(String tag) {
    return 'Nessun elemento usa attualmente #$tag. Disattiva invece il suo interruttore se vuoi conservarlo per dopo.';
  }

  @override
  String tagHiddenToast(String tag) {
    return '#$tag nascosto';
  }

  @override
  String tagEnabledToast(String tag) {
    return '#$tag attivato';
  }

  @override
  String get tagBuiltIn => 'Predefinito';

  @override
  String tagEmptyState(String tag) {
    return 'Nessun elemento con #$tag';
  }

  @override
  String tagDeleteHiddenTip(String tag) {
    return 'Nessun elemento usa attualmente #$tag.';
  }

  @override
  String get tagAllHidden => 'Tutti i tag sono nascosti';

  @override
  String get tailscaleAccount => 'Account Tailscale';

  @override
  String get tailscaleAccounts => 'Tailscale';

  @override
  String get tailscaleAuthMode => 'Autenticazione';

  @override
  String get tailscaleAuthInteractive => 'Accesso interattivo';

  @override
  String get tailscaleAuthKey => 'Chiave auth';

  @override
  String get tailscaleControlUrl => 'URL server di controllo';

  @override
  String get tailscaleHostname => 'Hostname del nodo';

  @override
  String get tailscaleEphemeral => 'Nodo effimero';

  @override
  String get tailscaleSignIn => 'Accedi';

  @override
  String get tailscaleConnect => 'Connetti';

  @override
  String get tailscaleDisconnect => 'Disconnetti';

  @override
  String get tailscaleLogout => 'Esci';

  @override
  String get tailscaleLogoutConfirm =>
      'Disconnettere questo dispositivo dal tailnet e cancellare lo stato locale del nodo Tailscale?';

  @override
  String get tailscaleStateConnected => 'Connesso';

  @override
  String get tailscaleStateConnecting => 'Connessione';

  @override
  String get tailscaleStateNeedsLogin => 'Accesso richiesto';

  @override
  String get tailscaleStateNeedsApproval => 'Approvazione richiesta';

  @override
  String get tailscaleStateDisconnected => 'Disconnesso';

  @override
  String get tailscaleUnavailable =>
      'Tailscale in spazio utente non è disponibile in questa build.';

  @override
  String get tailscalePeers => 'Peer';

  @override
  String get tailscaleNoPeers => 'Nessun peer in questo tailnet.';

  @override
  String tailscalePeersOnline(int online, int total) {
    return '$online/$total online';
  }

  @override
  String tailscaleViewAllPeers(int count) {
    return 'Mostra tutti ($count)';
  }

  @override
  String tailscaleShowMobileDevices(int count) {
    return 'Mostra mobili ($count)';
  }

  @override
  String get tailscaleBatchImport => 'Importazione multipla';

  @override
  String termLiveSessions(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count attive',
      one: '1 attiva',
    );
    return '$_temp0';
  }

  @override
  String get termNewShellHere => 'Nuovo terminale qui';

  @override
  String get hideHostAndIp => 'Nascondi host e IP';

  @override
  String get sharePlainText => 'Testo semplice';

  @override
  String get filePreviewHex => 'Hex';

  @override
  String get filePreviewText => 'Testo';

  @override
  String get filePreviewTree => 'Albero';

  @override
  String get filePreviewFormatted => 'Formattato';

  @override
  String get filePreviewOpenExternal => 'Apri con app di sistema';

  @override
  String get filePreviewHead => 'Inizio';

  @override
  String get filePreviewTail => 'Fine';

  @override
  String get filePreviewJumpOffset => 'Vai a offset';

  @override
  String filePreviewTruncated(int count) {
    return 'Visualizzazione dei primi $count elementi';
  }

  @override
  String filePreviewDownloading(String name) {
    return 'Download di $name';
  }

  @override
  String get filePreviewNotFound => 'Nessuna corrispondenza trovata';

  @override
  String get remoteDesktopShortcuts => 'Scorciatoie';

  @override
  String get remoteDesktopHideToolbar => 'Nascondi barra';

  @override
  String get remoteDesktopDirect => 'Diretto';

  @override
  String get remoteDesktopViaServer => 'Tramite server';

  @override
  String get remoteDesktopRightClick => 'Tasto destro';

  @override
  String get remoteDesktopMiddleClick => 'Tasto centrale';

  @override
  String get remoteDesktopHideKeyboard => 'Nascondi tastiera';

  @override
  String get settingsNetwork => 'Rete';

  @override
  String get settingsGroupConnections => 'Connessioni';

  @override
  String get smartNoPerm => 'Autorizzazione necessaria';

  @override
  String get smartStopSudo => 'Disattiva sudo senza password';

  @override
  String get smartConfigure => 'Configura';

  @override
  String get smartPermSheetTitle => 'Configura l\'accesso S.M.A.R.T.';

  @override
  String get smartPermSheetSub =>
      'smartctl deve poter leggere i dispositivi a blocchi. Scegli come concedere l\'accesso senza generare email di avviso di sudo:';

  @override
  String get smartPermTabDisk => 'gruppo disk';

  @override
  String get smartPermTabSudo => 'NOPASSWD';

  @override
  String get smartPermDiskNote =>
      'Aggiunge l\'account al gruppo disk e riconnette SSH perché il nuovo gruppo abbia effetto subito.';

  @override
  String get smartPermMonitorDiskNote =>
      'Aggiungi l\'account del servizio Monitor al gruppo disk (solo SATA/SCSI) e riavvia il servizio Monitor perché il nuovo gruppo abbia effetto.';

  @override
  String get smartPermSudoNote =>
      'Scrive un file sudoers dedicato (/etc/sudoers.d/zz-serverbox-smartctl, 0440) e attiva sudo senza password per smartctl.';

  @override
  String get smartPermMonitorSudoNote =>
      'Dopo aver scritto sudoers, imposta SBM_SMARTCTL_SUDO=1 sul servizio Monitor e riavvialo.';

  @override
  String get smartPermApply => 'Configura ora';

  @override
  String get smartPermApplying => 'Configurazione…';

  @override
  String get smartPermApplied => 'Accesso S.M.A.R.T. configurato';

  @override
  String get smartPermFailed => 'Configurazione non riuscita';

  @override
  String get smartPermEnableRecheck => 'Attiva e ricontrolla';

  @override
  String get smartPermRecheck => 'Ricontrolla';

  @override
  String get smartOpenTerminal => 'Apri terminale SSH';

  @override
  String permGrantGroupTitle(String group) {
    return 'Concedi l\'accesso del gruppo $group';
  }

  @override
  String permGrantGroupSub(String group) {
    return 'Aggiungi questo account al gruppo $group e riconnetti SSH perché l\'accesso funzioni senza chiedere sudo ogni volta.';
  }

  @override
  String permGrantGroupNote(String group) {
    return 'Aggiunge l\'account al gruppo $group e riconnette SSH perché il nuovo gruppo abbia effetto subito.';
  }

  @override
  String permGrantGroupApplied(String group) {
    return 'Aggiunto al gruppo $group';
  }

  @override
  String get routeDialMode => 'Modalità di connessione';

  @override
  String get routeDialModeGlobal => 'Segui impostazione globale';

  @override
  String get routeDialModeSequential => 'Sequenziale';

  @override
  String get routeDialModeRace => 'Competizione';

  @override
  String get routeEditorSimple => 'Semplice';

  @override
  String get routeEditorAdvanced => 'Avanzato';

  @override
  String get routeAddRoute => 'Aggiungi rotta';

  @override
  String get routeHop => 'Hop';

  @override
  String get routeHopThroughServer => 'Tramite un server';

  @override
  String get routeHopThisDeviceTailscale => 'Tailscale di questo dispositivo';

  @override
  String get routePromoteToShared => 'Promuovi a condiviso';

  @override
  String get routeSharedBadge => 'Condiviso';

  @override
  String get routePrivateBadge => 'Privato';

  @override
  String get routeUseSharedCredential => 'Usa credenziale condivisa';

  @override
  String get routeUseSharedNode => 'Usa nodo condiviso';

  @override
  String get routePickServerNode => 'Seleziona endpoint server';

  @override
  String get sharedCredentials => 'Credenziali condivise';

  @override
  String get sharedNodes => 'Nodi condivisi';

  @override
  String routeAffectedServers(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Interessa $count server',
      one: 'Interessa 1 server',
      zero: 'Non usato da alcun server',
    );
    return '$_temp0';
  }

  @override
  String routeAffectedNodes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Usato da $count nodi',
      one: 'Usato da 1 nodo',
    );
    return '$_temp0';
  }

  @override
  String routeDeleteServerAffected(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count altri server passano da questo server. Le loro rotte interessate saranno rimosse.',
      one: '1 altro server passa da questo server. Le sue rotte interessate saranno rimosse.',
    );
    return '$_temp0';
  }

  @override
  String routeDeleteServerLeftEmpty(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count server rimarranno senza rotte attive:',
      one: '1 server rimarrà senza rotte attive:',
    );
    return '$_temp0';
  }

  @override
  String get routeDeleteSharedInUseTitle =>
      'Impossibile eliminare mentre è in uso';

  @override
  String routeDeleteSharedInUseBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Ancora usato da $count server. Rimuovi prima i riferimenti.',
      one: 'Ancora usato da 1 server. Rimuovi prima il riferimento.',
    );
    return '$_temp0';
  }

  @override
  String routeDeleteSharedNodesInUse(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Ancora usato da $count nodi. Rimuovi prima i riferimenti.',
      one: 'Ancora usato da 1 nodo. Rimuovi prima il riferimento.',
    );
    return '$_temp0';
  }

  @override
  String routeDeleteKeyInUse(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Usata da $count credenziali. L\'eliminazione rimuoverà questa chiave da tali credenziali.',
      one: 'Usata da 1 credenziale. L\'eliminazione rimuoverà questa chiave da tale credenziale.',
    );
    return '$_temp0';
  }

  @override
  String get routeErrEmpty => 'Aggiungi almeno una rotta.';

  @override
  String get routeErrNoEnabled => 'Abilita almeno una rotta.';

  @override
  String get routeErrNonDestination =>
      'La destinazione di una rotta deve essere SSH, Monitor o Locale.';

  @override
  String get routeErrLocalNotSole =>
      'Locale non può essere abilitato insieme ad altre rotte.';

  @override
  String get routeErrLocalAsVia => 'Locale non può essere usato come hop.';

  @override
  String get routeErrDeviceLocalHasVia =>
      'Tailscale, Tailcat e ProxyCommand non possono usare un hop.';

  @override
  String get routeErrTailcatOnlySsh => 'Tailcat supporta solo SSH.';

  @override
  String get routeErrCommandOnlySsh => 'ProxyCommand supporta solo SSH.';

  @override
  String get routeErrViaCycle => 'La catena di hop contiene un ciclo.';

  @override
  String get routeErrMissingNode => 'Un nodo referenziato non esiste più.';

  @override
  String get routeErrMissingCredential =>
      'Una credenziale referenziata non esiste più.';

  @override
  String get routeErrMissingTailscale =>
      'Un account Tailscale referenziato non esiste più.';

  @override
  String get routeErrPendingRef =>
      'Un oggetto referenziato è ancora in sincronizzazione.';

  @override
  String get routeErrCredKindMismatch =>
      'Il tipo di credenziale non corrisponde al nodo.';

  @override
  String get routeErrInvalidOwnership =>
      'Gli oggetti condivisi non possono riferirsi a oggetti privati.';

  @override
  String get routeWarnTitle => 'Controlla le rotte prima di salvare';

  @override
  String get routeWarnSaveAnyway => 'Salva comunque';

  @override
  String routeWarnExcessiveDepth(int depth) {
    return 'La profondità della catena di hop ($depth) supera 8.';
  }

  @override
  String routeWarnTailnetNoHop(String host) {
    return '$host sembra un indirizzo Tailscale, ma non ha un account Tailscale o un hop.';
  }

  @override
  String routeWarnTailscaleNotInPeers(String host, String account) {
    return '$host non è tra i peer di $account. Se un altro server lo raggiunge tramite il proprio Tailscale, collegati tramite quel server.';
  }

  @override
  String get routeCanvasTitle => 'Topologia';

  @override
  String get routeCanvasFitView => 'Adatta vista';

  @override
  String get routeCanvasAddRouteVia => 'Aggiungi rotta tramite questo hop';

  @override
  String get routeCanvasChangeHop => 'Cambia hop';

  @override
  String get routeCanvasDeviceAnchored => 'Solo questo dispositivo';

  @override
  String get routeBatchApply => 'Applica ai server';

  @override
  String get routeBatchApplyReplace => 'Sostituisci rotte';

  @override
  String get routeBatchApplyAppend => 'Accoda rotte';

  @override
  String get routeBatchKeepEndpoints =>
      'Mantieni indirizzo e credenziali di ciascun server';

  @override
  String routeBatchAppliedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Rotte applicate a $count server',
      one: 'Rotte applicate a 1 server',
    );
    return '$_temp0';
  }

  @override
  String routeBatchSkippedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count server saltati',
      one: '1 server saltato',
    );
    return '$_temp0';
  }

  @override
  String get resolved => 'Risolto';

  @override
  String get termTitleFormat => 'Formato titolo terminale';

  @override
  String get termTitleFormatVars => 'Variabili';

  @override
  String get termTitleFormatPresets => 'Predefiniti';

  @override
  String get termTitleVarDir => 'Dir. breve';

  @override
  String get termTitleVarFullDir => 'Percorso completo';

  @override
  String get termTitleVarBin => 'Binario';

  @override
  String get termTitleVarOsc => 'Titolo OSC';

  @override
  String get termTitleVarServer => 'Server';

  @override
  String get termTitleVarProto => 'Protocollo';

  @override
  String get termTitleModeBlocks => 'Blocchi';

  @override
  String get termTitleModeTemplate => 'Modello';

  @override
  String get termTitleOrder => 'Ordine';

  @override
  String get termTitleSeparator => 'Separatore';

  @override
  String get termTitleSepSpace => 'Spazio';

  @override
  String get termTitleEmptyTrack => 'Tocca i campi sotto per aggiungere';

  @override
  String get sshRouteCloudflare => 'Cloudflare';

  @override
  String get cloudflareHostname => 'Sostituzione hostname';

  @override
  String get cloudflareAuthBrowser => 'Accesso browser';

  @override
  String get cloudflareAuthServiceToken => 'Token di servizio';

  @override
  String get cloudflareServiceTokenId => 'ID client';

  @override
  String get cloudflareServiceTokenSecret => 'Segreto client';

  @override
  String get cloudflareServiceTokenIncomplete =>
      'Sono richiesti sia ID client che Segreto client';

  @override
  String get cloudflareSignInTitle => 'Cloudflare Access';

  @override
  String get cloudflareOpenBrowser => 'Apri browser';

  @override
  String get cloudflareBrowserNotOpened => 'Il browser non si è aperto';

  @override
  String get cloudflareWaitingLogin => 'In attesa dell\'accesso...';

  @override
  String get cloudflareSignedIn => 'Accesso effettuato';

  @override
  String get cloudflareNotSignedIn => 'Non connesso';

  @override
  String get cloudflareSignInRequired =>
      'Accesso a Cloudflare Access richiesto';

  @override
  String get cloudflareAccessDenied =>
      'Cloudflare Access ha rifiutato la richiesta';

  @override
  String get cloudflareSignOut => 'Disconnetti';

  @override
  String get cloudflareNoPolicy =>
      'Nessun criterio Cloudflare Access su questo host';

  @override
  String get cloudflareLoginTimeout => 'Accesso a Cloudflare Access scaduto';

  @override
  String get cloudflareMetadataInvalid =>
      'Impossibile verificare l\'applicazione Cloudflare Access';

  @override
  String get cloudflareInvalidHost => 'Nome host Cloudflare Tunnel non valido';

  @override
  String get cloudflareInvalidCredential =>
      'Token di servizio Cloudflare non valido';

  @override
  String get cloudflareTunnelFailed =>
      'Connessione Cloudflare Tunnel non riuscita';

  @override
  String get routeErrCloudflareOnlySsh =>
      'Cloudflare Access può trasportare solo SSH.';

  @override
  String get localShell => 'Shell locale';

  @override
  String get localShellNotFound => 'Eseguibile della shell non trovato';

  @override
  String get hostHintTailscaleTitle => 'Indirizzo Tailscale';

  @override
  String get hostHintTailscaleTip =>
      'La connessione diretta richiede una VPN di sistema; passa alla modalità Avanzato per usare un hop Tailscale.';

  @override
  String get hostHintCloudflareTip =>
      'Passa alla modalità Avanzato per connetterti tramite un hop Cloudflare Access.';

  @override
  String get hostHintTailcatTip =>
      'Passa alla modalità Avanzato per usare questo indirizzo come hop Tailcat.';

  @override
  String hostHintUseHop(String hop) {
    return 'Usa $hop';
  }

  @override
  String get hostHintSwitchAdvanced => 'Passa ad Avanzato';

  @override
  String get hostHintProbeCloudflare => 'Verifica';

  @override
  String get viewConnectionTrace => 'Vedi traccia';

  @override
  String get traceTopology => 'Percorso';

  @override
  String get traceTimeline => 'Tempi fasi';

  @override
  String get traceThisDevice => 'Dispositivo';

  @override
  String get traceNotReached => 'Non raggiunto';

  @override
  String get traceCancelled => 'Annullato';

  @override
  String get traceEmpty => 'Nessuna traccia in memoria';

  @override
  String get traceStageTransport => 'trasporto';

  @override
  String get traceStageVerify => 'verifica';

  @override
  String get traceStageAuth => 'auth';

  @override
  String get traceStageConfig => 'config';

  @override
  String get traceModeRace => 'Parallelo';

  @override
  String get traceModeSequential => 'Sequenziale';

  @override
  String traceHops(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count hop',
      one: '1 hop',
    );
    return '$_temp0';
  }

  @override
  String get traceOutcomeOk => 'OK';

  @override
  String get traceOutcomeSkip => 'Salta';

  @override
  String get traceNetWifi => 'Wi-Fi';

  @override
  String get traceNetCellular => 'Cellulare';

  @override
  String get traceNetEthernet => 'Ethernet';

  @override
  String get traceNetVpn => 'VPN';

  @override
  String get traceNetBluetooth => 'Bluetooth';

  @override
  String get traceNetSatellite => 'Satellite';

  @override
  String get traceNetOther => 'Altro';

  @override
  String get traceNetNone => 'Offline';

  @override
  String get traceNetUnknown => 'Sconosciuta';

  @override
  String get traceFailUnreachable => 'Irraggiungibile';

  @override
  String get traceFailVerifyMismatch => 'Chiave diversa';

  @override
  String get traceFailFirstContact => 'Non verificato';

  @override
  String get traceFailAuth => 'Auth fallita';

  @override
  String get traceFailProxyDenial => 'Proxy negato';

  @override
  String get traceFailUserDecision => 'Annullato';

  @override
  String get traceFailConfig => 'Errore di config.';

  @override
  String get traceNodeLocal => 'Locale';
}
