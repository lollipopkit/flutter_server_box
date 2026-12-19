// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'l10n.dart';

// ignore_for_file: type=lint

/// The translations for French (`fr`).
class AppLocalizationsFr extends AppLocalizations {
  AppLocalizationsFr([String locale = 'fr']) : super(locale);

  @override
  String get crashCollect => 'Données de diagnostic';

  @override
  String get crashCollectIntro =>
      'ServerBox enregistre des informations pendant son fonctionnement pour nous aider à diagnostiquer et résoudre les problèmes.';

  @override
  String get crashCollectNone => 'Rien';

  @override
  String get crashCollectNoneTip =>
      'Le rapport est uniquement enregistré sur cet appareil. Après un plantage, vous pouvez l’envoyer manuellement.';

  @override
  String get crashCollectBasic => 'Informations de base';

  @override
  String get crashCollectBasicTip =>
      'Seules les informations sur le plantage sont incluses ; ni journaux ni données de performance. **Ces informations nous aident à améliorer l’application et à corriger les bugs.**';

  @override
  String get crashCollectFooter =>
      'Quel que soit le niveau choisi, les noms, adresses et noms d’utilisateur des serveurs connus sont remplacés par des valeurs génériques lors de l’enregistrement. Vous pourrez modifier le niveau de collecte dans les réglages.';

  @override
  String get privacy => 'Confidentialité';

  @override
  String get privacyPolicy => 'Politique de confidentialité';

  @override
  String get crashLastRunFailed =>
      'ServerBox s\'est fermé de manière inattendue lors de sa dernière exécution.';

  @override
  String get crashReportTitle => 'Rapport de plantage';

  @override
  String get crashReportHint =>
      'Ceci est le journal de l\'exécution précédente. Les noms et adresses de serveurs connus ont été remplacés par des espaces réservés, mais d\'autres informations peuvent subsister. Lisez-le attentivement avant de l\'envoyer.';

  @override
  String get crashReportSubmit => 'Copier et signaler';

  @override
  String get preReleaseUpdates => 'Recevoir les mises à jour préliminaires';

  @override
  String get addSystemPrivateKeyTip =>
      'Actuellement, vous n\'avez aucune clé privée. Souhaitez-vous ajouter celle qui vient avec le système (~/.ssh/id_rsa) ?';

  @override
  String get added2List => 'Ajouté à la liste des tâches';

  @override
  String get askAi => 'Demander à l\'IA';

  @override
  String get askAiInsertTerminal => 'Insérer dans le terminal';

  @override
  String get remoteDesktop => 'Bureau à distance';

  @override
  String get askAiRiskReadOnly => 'Lecture seule';

  @override
  String get askAiRiskCaution => 'Modifie le système';

  @override
  String get askAiRiskUnvetted => 'Hôte non vérifié';

  @override
  String get askAiRiskDestructive => 'Risque élevé';

  @override
  String get askAiHistory => 'Historique des conversations';

  @override
  String get askAiNewConversation => 'Nouvelle conversation';

  @override
  String get askAiUntitledConversation => 'Sans titre';

  @override
  String get askAiRenameConversation => 'Renommer la conversation';

  @override
  String get askAiDeleteConversationTitle => 'Supprimer cette conversation ?';

  @override
  String get askAiDeleteConversationTip =>
      'La supprime de cet appareil. Irréversible.';

  @override
  String get agentNoConversations => 'Aucune conversation enregistrée';

  @override
  String get agentClearTerminalHistoryTitle =>
      'Effacer les conversations de ce terminal ?';

  @override
  String get agentClearTerminalHistoryTip =>
      'Les conversations du terminal de ce serveur seront supprimées de cet appareil. Cette action est irréversible.';

  @override
  String get agentClearAllHistoryTitle =>
      'Effacer toutes les conversations sur cet appareil ?';

  @override
  String get agentClearAllHistoryTip =>
      'Toutes les conversations de l\'Agent sur cet appareil, y compris celles du terminal de chaque serveur, seront supprimées. Cette action est irréversible.';

  @override
  String get agentTransfer => 'Importer ou exporter';

  @override
  String get agentExportMarkdown => 'Exporter en Markdown';

  @override
  String get agentExportJson => 'Exporter en JSON';

  @override
  String get agentExportListMarkdown => 'Exporter la liste en Markdown';

  @override
  String get agentExportListJson => 'Exporter la liste en JSON';

  @override
  String get agentExportAll => 'Exporter toutes les conversations';

  @override
  String get agentImport => 'Importer des conversations';

  @override
  String get agentImportInvalid =>
      'Ce fichier n\'est pas un export de conversations de l\'Agent.';

  @override
  String get agentImportNone => 'Aucune nouvelle conversation à importer.';

  @override
  String agentImportResult(int imported, int skipped) {
    return '$imported importées. $skipped ignorées car elles existent déjà.';
  }

  @override
  String get agentSshTerminal => 'Terminal';

  @override
  String get agentCommandMayStillRun =>
      'La commande arrêtée est peut-être encore en cours sur le serveur.';

  @override
  String get agentToolShell => 'Shell';

  @override
  String get agentToolReadFile => 'Lire un fichier';

  @override
  String get agentToolWriteFile => 'Écrire un fichier';

  @override
  String get floatOverTabs => 'Flotter au-dessus des autres onglets';

  @override
  String get agentToolSshConnect => 'Connexion SSH';

  @override
  String get agentToolSshDisconnect => 'Déconnecter le SSH';

  @override
  String get agentSshConnectTitle => 'Se connecter à un nouvel hôte';

  @override
  String get agentAuthMethod => 'Authentification';

  @override
  String get agentSshConnectTip =>
      'L’Agent demande à établir une connexion SSH. Saisis le mot de passe ici.';

  @override
  String get agentAdHocSessions => 'Connexions temporaires';

  @override
  String get agentSaveServerTitle => 'Enregistrer comme serveur';

  @override
  String get agentSaveServerTip =>
      'Les informations de cet hôte et le mot de passe saisi seront enregistrés sur cet appareil.';

  @override
  String get agentMonitorOptional => 'Monitor (facultatif)';

  @override
  String get authFailTip =>
      'Échec de l’authentification. Vérifie les informations';

  @override
  String get autoConnect => 'Connexion automatique';

  @override
  String get autoRun => 'Exécution automatique';

  @override
  String get autoUpdateHomeWidget =>
      'Mise à jour automatique du widget d\'accueil';

  @override
  String get availableTabs => 'Onglets disponibles';

  @override
  String get backupEncrypted => 'La sauvegarde est chiffrée';

  @override
  String get backupPassword => 'Mot de passe de sauvegarde';

  @override
  String get backupPasswordRemoveSynced =>
      'Le mot de passe de sauvegarde sera supprimé de tous les appareils utilisant le même trousseau iCloud. La synchronisation sera suspendue jusqu\'à ce qu\'un nouveau mot de passe soit défini.';

  @override
  String get backupPasswordRemoved => 'Mot de passe de sauvegarde supprimé';

  @override
  String get backupPasswordSet => 'Mot de passe de sauvegarde défini';

  @override
  String get backupPasswordTip =>
      'Chiffre les sauvegardes et les données synchronisées. Tous les appareils doivent utiliser le même mot de passe ; si vous le modifiez sur l\'un d\'eux, saisissez le nouveau sur les autres.';

  @override
  String get backupPasswordRequired =>
      'Les sauvegardes nécessitent un mot de passe de sauvegarde';

  @override
  String get backupPasswordWrong => 'Mot de passe de sauvegarde incorrect';

  @override
  String get connectAll => 'Tout connecter';

  @override
  String get disconnectAll => 'Tout déconnecter';

  @override
  String get distIcon => 'Marques de distribution';

  @override
  String get distIconIntroLegal =>
      'Une marque indique seulement ce que cet appareil a lu sur le système distant, ce qui peut être erroné ou périmé, et ne désigne ni un dérivé, ni une reconstruction, ni une version particulière. Quand elle ne peut pas être déterminée, une icône neutre est affichée.\n\nChaque marque appartient à son propriétaire respectif et n\'est utilisée ici que pour désigner le système qu\'elle identifie.';

  @override
  String get distIconTip =>
      'Afficher à côté de chaque serveur une petite marque du système qu’il semble exécuter';

  @override
  String get distNameMap => 'Correspondance des noms';

  @override
  String get distNameMapTip =>
      'À configurer uniquement si le fichier du symbole d’une distribution porte un nom différent sur le serveur où il est hébergé. La clé est le nom utilisé par l’app et la valeur, le nom réel du fichier. Laisse ce champ vide si aucun symbole ne manque.';

  @override
  String get logoUrl => 'URL du logo';

  @override
  String get logoUrlTip =>
      'La grande image en haut de la page d\'un serveur, dans ses propres couleurs.';

  @override
  String get globe => 'Globe';

  @override
  String get locationTip =>
      'L\'endroit où ce serveur est dessiné sur le globe. Latitude puis longitude, en degrés — par exemple 39.9042, 116.4074.';

  @override
  String get markUrl => 'URL de la marque';

  @override
  String get markUrlTip =>
      'La petite marque à côté du nom d\'un serveur dans les listes. Vide : aucune.\n\nCe n\'est pas la même image que le logo';

  @override
  String get navTabMenuTip =>
      'Maintenez un onglet appuyé ou faites un clic droit dessus pour connecter ou déconnecter d’un coup tous les serveurs qu’il contient.';

  @override
  String nTags(int count) {
    return '$count tags';
  }

  @override
  String get remoteBackupPasswordRequired =>
      'Les sauvegardes distantes nécessitent un mot de passe de sauvegarde non vide';

  @override
  String get monitorHttpsRequired =>
      'Un Monitor distant exige HTTPS, sauf si HTTP est autorisé pour lui.';

  @override
  String get monitorAllowInsecureHttp => 'Autoriser HTTP';

  @override
  String get plainHttpTitle => 'Ce Monitor utilise HTTP sans chiffrement';

  @override
  String get plainHttpTip =>
      'Le mot de passe et toutes les données demandées par l’app seront transmis sans chiffrement. Aucune donnée ne sera envoyée avant que vous autorisiez la connexion.';

  @override
  String get allowForThisServer => 'Autoriser pour ce serveur';

  @override
  String get viewError => 'Voir l\'erreur';

  @override
  String get copyConnectionTrace => 'Copier la trace';

  @override
  String get monitorAllowInsecureHttpTip =>
      'Uniquement sur un réseau privé de confiance qui chiffre lui-même le transport, comme Tailscale';

  @override
  String monitorHttpTip(String url) {
    return 'Lisez l’état de ce serveur via l’API HTTP du **Monitor**, plutôt que d’exécuter des commandes en SSH.\n\nLe Monitor doit d’abord être installé sur le serveur. C’est lui qui rend possibles les graphiques, l’app Watch et les widgets de l’écran d’accueil.\n\n[Installer le Monitor]($url)';
  }

  @override
  String get backupThemesNotRestored =>
      'Restauration effectuée, sauf pour ces thèmes. Réinstallez-les depuis la boutique de thèmes ou depuis le fichier d’origine.';

  @override
  String get icloudBackupStateConflict => 'Conflit détecté';

  @override
  String get bgRun => 'Exécution en arrière-plan';

  @override
  String get bgRunTip =>
      'Cette option signifie seulement que le programme essaiera de s\'exécuter en arrière-plan, que cela soit possible dépend de l\'autorisation activée ou non. Pour Android natif, veuillez désactiver l\'« Optimisation de la batterie » dans cette application, et pour MIUI, veuillez changer la politique d\'économie d\'énergie en « Illimité ».';

  @override
  String get trayReadings => 'Relevés';

  @override
  String get trayChart => 'Graphique';

  @override
  String get trayChartNone => 'Aucun';

  @override
  String get trayCompact => 'Lignes compactes';

  @override
  String get trayCompactTip =>
      'Une ligne par serveur, sans graphique. Linux utilise toujours une disposition sur une seule ligne, car son menu de panneau est transmis par D-Bus, qui transporte un libellé plutôt qu’une disposition personnalisée ; il peut néanmoins inclure le graphique sélectionné sous forme d’image.';

  @override
  String get trayKeepRunning =>
      'Continuer à s’exécuter dans la zone de notification';

  @override
  String get trayKeepRunningTip =>
      'La fermeture de la fenêtre laisse l’application dans la barre des menus ou la zone de notification, où elle continue de surveiller vos serveurs. Désactivez cette option pour que le bouton de fermeture quitte l’application.';

  @override
  String get desktopStartup => 'Démarrage';

  @override
  String get launchAtLogin => 'Lancer à l’ouverture de session';

  @override
  String get startMinimized => 'Démarrer réduit dans la zone de notification';

  @override
  String get bgRunNeedsNotification =>
      'Fonctionner en arrière-plan demande une notification permanente, et cette app n\'a pas la permission de notification. Touchez pour l\'accorder.';

  @override
  String get clearAllStatsContent =>
      'Êtes-vous sûr de vouloir effacer toutes les statistiques de connexion des serveurs ? Cette action ne peut pas être annulée.';

  @override
  String get clearAllStatsTitle => 'Effacer toutes les statistiques';

  @override
  String get clearAllSettings => 'Effacer tous les paramètres';

  @override
  String clearServerStatsContent(String serverName) {
    return 'Êtes-vous sûr de vouloir effacer les statistiques de connexion du serveur \"$serverName\" ? Cette action ne peut pas être annulée.';
  }

  @override
  String clearServerStatsTitle(String serverName) {
    return 'Effacer les statistiques de $serverName';
  }

  @override
  String get clearThisServerStats => 'Effacer les statistiques de ce serveur';

  @override
  String get closeAfterSave => 'Enregistrer et fermer';

  @override
  String get collapseUITip =>
      'Indique si les longues listes présentées dans l\'interface utilisateur doivent être réduites par défaut.';

  @override
  String get connectionDetails => 'Détails de connexion';

  @override
  String get connectionStats => 'Statistiques de connexion';

  @override
  String get connectionStatsDesc =>
      'Voir le taux de réussite de connexion du serveur et l\'historique';

  @override
  String get containerTrySudoTip =>
      'Par exemple, si l’utilisateur configuré dans l’app est aaa alors que Docker est installé sous l’utilisateur root, activez cette option.';

  @override
  String get containerSudoPasswordRequired =>
      'Un mot de passe sudo est nécessaire pour accéder à Docker. Saisissez-le.';

  @override
  String get containerSudoPasswordIncorrect =>
      'Le mot de passe sudo est incorrect ou ce compte n’est pas autorisé à utiliser sudo. Réessayez.';

  @override
  String get copyPath => 'Copier le chemin';

  @override
  String get customCmd => 'Commandes personnalisées';

  @override
  String get deleteServers => 'Supprimer des serveurs en lot';

  @override
  String get deleteDirRecursive => 'Supprimer le dossier et tout son contenu';

  @override
  String get dirEmpty => 'Assurez-vous que le répertoire est vide.';

  @override
  String get discoverSshServers => 'Rechercher des serveurs SSH';

  @override
  String get discoveryFailed => 'Échec de la découverte';

  @override
  String get distro => 'Distribution';

  @override
  String get diskHealth => 'Santé du disque';

  @override
  String dl2Local(String fileName) {
    return 'Télécharger $fileName localement ?';
  }

  @override
  String get dockerEmptyRunningItems =>
      'Aucun conteneur en cours d\'exécution.\nCela peut être dû à :\n- L\'utilisateur d\'installation de Docker n\'est pas le même que celui configuré dans l\'application.\n- La variable d\'environnement DOCKER_HOST n\'a pas été lue correctement. Vous pouvez l\'obtenir en exécutant `echo \$DOCKER_HOST` dans le terminal.';

  @override
  String get dockerProjectOther => 'Autres';

  @override
  String get dockerPruneTip =>
      'Supprimez les données inutilisées pour libérer de l\'espace disque';

  @override
  String get editVirtKeys => 'Touches virtuelles';

  @override
  String get editorHighlightTip =>
      'La performance actuelle de mise en surbrillance du code est pire et peut être désactivée en option pour s\'améliorer.';

  @override
  String get envVars => 'Variable d’environnement';

  @override
  String get extraArgs => 'Arguments supplémentaires';

  @override
  String fileTooLarge(String file, String size, String sizeMax) {
    return 'Le fichier « $file » fait $size, ce qui dépasse la limite de $sizeMax.';
  }

  @override
  String changedElsewhereOverwrite(String name) {
    return '\'$name\' a été modifié ailleurs après son ouverture. L\'écraser ?';
  }

  @override
  String fileChangedOverwrite(String file) {
    return '\'$file\' a été modifié sur le serveur après son ouverture. L\'écraser ?';
  }

  @override
  String get fileDirGone => 'Ce dossier n\'est plus là';

  @override
  String get fileDirGoneTip => 'Il a été supprimé ou renommé';

  @override
  String get fullScreen => 'Plein écran';

  @override
  String get fullScreenAllServers => 'Tous les serveurs';

  @override
  String get fullScreenOneServer => 'Un serveur';

  @override
  String fullScreenConnectedFmt(int connected, int total) {
    return '$connected / $total connectés';
  }

  @override
  String get fullScreenExit => 'Quitter le plein écran';

  @override
  String get fullScreenJitter => 'Protection contre le marquage';

  @override
  String get fullScreenTip =>
      'Le mode plein écran doit-il être activé lorsque l\'appareil est orienté en mode paysage ? Cette option s\'applique uniquement à l\'onglet serveur.';

  @override
  String get goto => 'Aller à';

  @override
  String get homeTabs => 'Onglets d\'accueil';

  @override
  String get homeTabsCustomizeDesc =>
      'Personnalisez les onglets qui apparaissent sur la page d\'accueil et leur ordre';

  @override
  String get image => 'Image';

  @override
  String get macDmgImportDenied =>
      'macOS n’a pas autorisé la lecture des données de la version précédente';

  @override
  String get macDmgImported => 'Données de la version précédente importées';

  @override
  String get macDmgImportFailed =>
      'Impossible de lire les données de la version précédente';

  @override
  String get macDmgTitle => 'Version DMG';

  @override
  String get showHiddenFiles => 'Afficher les fichiers cachés';

  @override
  String get sshKeyAlgorithm => 'Algorithme';

  @override
  String get sshKeyComment => 'Commentaire';

  @override
  String get sshKeyGenerate => 'Générer une paire de clés';

  @override
  String get sshKeyGenerating => 'Génération…';

  @override
  String sshKeyLockedFmt(String name) {
    return 'La clé privée [$name] n\'a pas été déverrouillée.';
  }

  @override
  String get sshKeyPassphraseTip =>
      'Facultatif. Une clé avec phrase secrète est stockée chiffrée, et celle-ci est demandée à la première connexion qui l\'utilise.';

  @override
  String get sshKeyPassphraseWrong => 'Phrase secrète incorrecte.';

  @override
  String get sshKeyPublicKey => 'Clé publique';

  @override
  String get sshKeyPublicKeyTip =>
      'Ajoutez cette ligne à ~/.ssh/authorized_keys sur le serveur.';

  @override
  String get sshKeyRecommended => 'Recommandé';

  @override
  String get rememberKeyPassphrase => 'Mémoriser les phrases de passe des clés';

  @override
  String get rememberKeyPassphraseTip =>
      'Enregistre les phrases secrètes des clés privées chiffrées afin de ne pas les redemander après un redémarrage. La désactivation supprime les phrases enregistrées sur cet appareil.';

  @override
  String sshKeyUnlockTip(String name) {
    return 'Saisissez la phrase secrète de la clé privée [$name].';
  }

  @override
  String get ungrouped => 'Sans groupe';

  @override
  String get containerReclaimable => 'Récupérable';

  @override
  String get unused => 'Inutilisé';

  @override
  String get dangling => 'Fantôme';

  @override
  String get pruneUnusedImages => 'Nettoyer les images inutilisées';

  @override
  String get pruneDanglingImages => 'Nettoyer les images fantômes';

  @override
  String get pruneImages => 'Nettoyer les images';

  @override
  String get unusedTaggedImages => 'Étiquetées inutilisées';

  @override
  String get pruneDanglingImagesTip =>
      'Supprime uniquement les images orphelines.';

  @override
  String get pruneUnusedImagesTip =>
      'Supprime aussi les images étiquetées qui ne sont utilisées par aucun conteneur.';

  @override
  String get includeUnusedVolumesTip =>
      'Supprime aussi les volumes utilisés par aucun conteneur.';

  @override
  String get pruneCommandPreview => 'Aperçu de la commande';

  @override
  String get pruneForceSshTip =>
      '-f ignore la confirmation interactive et reste toujours activé via SSH.';

  @override
  String get pruneVolumes => 'Nettoyer les volumes';

  @override
  String get pruneUnusedData => 'Nettoyer les données inutilisées';

  @override
  String get pull => 'Tirer';

  @override
  String get invalidHostFormat =>
      'Format d\'hôte non valide. Seuls les caractères IPv4, IPv6 et de domaine sont autorisés.';

  @override
  String nameAlreadyExistsFmt(String name) {
    return '« $name » existe déjà';
  }

  @override
  String get noJumpServerAvailable => 'Aucun serveur de rebond disponible.';

  @override
  String get keepForeground => 'Garder l\'application en premier plan !';

  @override
  String get keepStatusWhenErr => 'Conserver l\'état du dernier serveur';

  @override
  String get keepStatusWhenErrTip =>
      'Uniquement en cas d\'erreur lors de l\'exécution du script';

  @override
  String get keyAuth => 'Authentification par clé';

  @override
  String get lastFailure => 'Dernier échec';

  @override
  String get lastSuccess => 'Dernier succès';

  @override
  String get letterCache => 'Saisie clavier normale';

  @override
  String get letterCacheTip =>
      'Lorsqu\'elle est activée, la saisie passe par l\'IME normal, ce qui peut éviter les invites de clavier sécurisé dans le terminal sur certains systèmes.';

  @override
  String get linuxShellTip =>
      'Le shell avec lequel un terminal démarre. Vide restaure /bin/sh.';

  @override
  String get linuxDnsTip =>
      'Serveurs DNS. Laissez ce champ vide pour utiliser les valeurs par défaut.';

  @override
  String get linuxMirrorTip =>
      'Miroir de paquets de la distribution sélectionnée. Laissez ce champ vide pour utiliser le miroir par défaut.';

  @override
  String linuxMirrorOf(String distro) {
    return 'Miroir $distro';
  }

  @override
  String madeWithLove(String myGithub) {
    return 'Créé avec ❤️ par $myGithub';
  }

  @override
  String get maxRetryCount =>
      'Nombre maximal de tentatives de reconnexion au serveur';

  @override
  String get mirror => 'Miroir';

  @override
  String get needRestart => 'Nécessite un redémarrage de l\'application';

  @override
  String get newContainer => 'Nouveau conteneur';

  @override
  String get noConnectionStatsData =>
      'Aucune donnée de statistiques de connexion';

  @override
  String get noPrivateKeyTip =>
      'La clé privée n\'existe pas, elle a peut-être été supprimée ou il y a une erreur de configuration.';

  @override
  String get noPromptAgain => 'Ne pas demander à nouveau';

  @override
  String get openLastPath => 'Ouvrir le dernier chemin';

  @override
  String get openLastPathTip =>
      'Les différents serveurs auront des journaux différents, et le journal est le chemin vers la sortie';

  @override
  String get parseContainerStatsTip =>
      'L\'analyse de l\'occupation des conteneurs Docker est relativement lente.';

  @override
  String get privateKey => 'Clé privée';

  @override
  String privateKeyNotFoundFmt(String keyId) {
    return 'Clé privée [$keyId] introuvable.';
  }

  @override
  String get bmcPowerOnAction => 'Allumer';

  @override
  String get bmcShutdown => 'Éteindre';

  @override
  String get bmcForceOff => 'Forcer l\'extinction';

  @override
  String get restart => 'Redémarrer';

  @override
  String get bmcPowerCycle => 'Cycle d\'alimentation';

  @override
  String bmcPowerConfirm(String server, String resetType) {
    return 'Envoyer à $server ? Le service recevra « $resetType »';
  }

  @override
  String get bmcPowerDone => 'L\'état d\'alimentation a changé';

  @override
  String get bmcPowerAccepted =>
      'Accepté, mais l’état d’alimentation n’a pas changé. Une opération douce dépend du système d’exploitation';

  @override
  String get bmcPowerUnsupported =>
      'Ce service ne prend pas en charge ce type d’opération.';

  @override
  String get bmcUnauthorized => 'Le BMC a refusé le compte';

  @override
  String get bmcAccountMissing => 'Aucun compte n\'est défini pour ce BMC';

  @override
  String get bmcPowerOn => 'Sous tension';

  @override
  String get bmcPowerOff => 'Hors tension';

  @override
  String get bmcCertRejected =>
      'Certificat refusé — vérifiez-le dans les réglages du serveur';

  @override
  String get bmcNotAService => 'Aucun service Redfish à cette adresse';

  @override
  String get bmcNoSystem => 'Le service n’a signalé aucun système.';

  @override
  String get bmcSensorsTruncated => 'Seuls les premiers capteurs sont affichés';

  @override
  String get bmcMultipleSystems => 'Seul le premier système est affiché';

  @override
  String get bmcTip =>
      'Le BMC est un ordinateur distinct sur la carte mère, joignable quand le système d\'exploitation de l\'hôte ne l\'est pas. Configuré ici, il rapporte l\'état d\'alimentation et les capteurs matériels pendant que le serveur est éteint ou bloqué. Nécessite Redfish, présent sur la plupart du matériel professionnel depuis environ 2016.';

  @override
  String get bmcCert => 'Certificat';

  @override
  String get bmcCertPinned => 'Vérifié et épinglé';

  @override
  String get bmcCertUnreviewed =>
      'Pas encore vérifié — touche pour voir le certificat';

  @override
  String get bmcCertExpired => 'Expiré.';

  @override
  String get bmcAddrInvalid =>
      'L\'adresse du BMC doit être une URL, par ex. https://10.0.0.9';

  @override
  String privateKeyFileUnreadable(String path, String reason) {
    return 'Impossible de lire le fichier de clé privée $path : $reason';
  }

  @override
  String get pushToken => 'Jeton d\'identification';

  @override
  String get liveActivity => 'Activité en direct';

  @override
  String get liveActivityTip =>
      'Affichez les sessions du terminal sur l’écran verrouillé et dans Dynamic Island. Le nom du serveur et l’état de la connexion y sont visibles sans déverrouiller l’appareil.';

  @override
  String get liveActivitySystemDisabled =>
      'iOS ne l’autorise pas. Les réglages se trouvent dans Réglages › ServerBox › Activités en direct et Réglages › Face ID et code › Activités en direct.';

  @override
  String get proxyCommandNeedsLinux =>
      'ProxyCommand s\'exécute dans l\'environnement Linux de cet appareil. Installez d\'abord un système Linux.';

  @override
  String get pvePasswordRequired =>
      'Le mot de passe PVE est requis. Renseigne-le dans les réglages du serveur.';

  @override
  String get pveOtpRequired =>
      'L\'authentification à deux facteurs est activée sur ce serveur PVE. Saisis le code OTP.';

  @override
  String get pveOtpCodeRequired => 'Le code OTP est requis.';

  @override
  String get pveOtpVerificationFailed =>
      'Échec de la vérification OTP. Réessaie avec un nouveau code.';

  @override
  String get pveOtpTitle => 'Vérification OTP';

  @override
  String get pveOtpLabel => 'Code OTP';

  @override
  String get pveInvalidResponseBody =>
      'La connexion PVE a renvoyé un corps de réponse non valide.';

  @override
  String get pveInvalidResponseData =>
      'Le champ data de la réponse de connexion PVE est absent ou invalide.';

  @override
  String get pveMissingAuthTicket =>
      'La connexion PVE a réussi, mais aucun ticket d\'authentification n\'a été renvoyé.';

  @override
  String get pveLoadingConnect => 'Connexion…';

  @override
  String get pvePassword => 'Mot de passe PVE';

  @override
  String get pvePasswordHint =>
      'À renseigner également si l’authentification SSH se fait par clé.';

  @override
  String get read => 'Lire';

  @override
  String get recentConnections => 'Connexions récentes';

  @override
  String get rememberPwdInMem => 'Mémoriser le mot de passe en mémoire';

  @override
  String get rememberPwdInMemTip =>
      'Ce mot de passe est utilisé pour gérer les conteneurs, suspendre le système et effectuer d’autres opérations.';

  @override
  String get remotePath => 'Chemin distant';

  @override
  String rootfsUpdateTip(
    String distro,
    String installed,
    String latest,
    String pm,
  ) {
    return '$distro $installed est installé ; $latest est disponible. La mise à jour retélécharge et remplace tout le conteneur : les données de $pm seront perdues.';
  }

  @override
  String linuxSystemInUse(String name) {
    return 'Ferme les terminaux de $name avant de le supprimer';
  }

  @override
  String get rootfsSubtitle => 'Un espace utilisateur Linux sur cet appareil';

  @override
  String rootfsInstallTip(String distro, String version, int size) {
    return 'Télécharge $distro $version (environ $size Mo) et l’extrait sur cet appareil.';
  }

  @override
  String get sameIdServerExist => 'Un serveur avec le même ID existe déjà.';

  @override
  String get second => 's';

  @override
  String get serverFilesUnavailableTip =>
      'Une connexion SSH à ce serveur est nécessaire, ou Monitor doit être installé avec son API de fichiers activée.';

  @override
  String get back => 'Retour';

  @override
  String get history => 'Historique';

  @override
  String get homeDir => 'Dossier personnel';

  @override
  String selected(int count) {
    return '$count sélectionnés';
  }

  @override
  String get sendTo => 'Envoyer vers…';

  @override
  String get serverFuncBtns => 'Boutons de fonction du serveur';

  @override
  String get serverOrder => 'Ordre du serveur';

  @override
  String get serverOverview => 'Aperçu des serveurs';

  @override
  String get serverOverviewTip =>
      'Affiche l\'aperçu en haut de la liste des serveurs, et la barre des serveurs au-dessus d\'un serveur ouvert';

  @override
  String get serverTabEmpty => 'Aucun serveur pour le moment';

  @override
  String get serverTabConnBadge => 'Nombre de connexions dans l’onglet serveur';

  @override
  String get serverTabConnBadgeTip =>
      'Nombre de serveurs connectés, par exemple 2/4.';

  @override
  String get serverTabRequired => 'L\'onglet serveur ne peut pas être supprimé';

  @override
  String get shareCodeHint =>
      'Communiquez ces chiffres séparément au destinataire. Ils ne sont pas inclus dans le QR code.';

  @override
  String get shareCodePrompt => 'Code à 6 chiffres';

  @override
  String get shareCodeTitle => 'Code à usage unique';

  @override
  String get shareExpired => 'Ce partage a expiré. Demandez-en un nouveau.';

  @override
  String get shareImportFile => 'Depuis un fichier partagé';

  @override
  String get shareImportTitle => 'Importer le serveur partagé';

  @override
  String get shareIncludesKey => 'Le partage inclut la clé privée.';

  @override
  String get shareOmittedBmc =>
      'Les identifiants BMC. L’adresse est incluse, mais pas les identifiants.';

  @override
  String get shareOmittedJump =>
      'Le serveur de rebond, car il est enregistré comme serveur distinct sur cet appareil.';

  @override
  String get shareOmittedKeyPath =>
      'Le fichier de clé, car son chemin n’est valide que sur cet appareil.';

  @override
  String get shareOmittedMissingKey =>
      'La clé privée, car elle ne se trouve pas dans le trousseau de cet appareil.';

  @override
  String get shareOmittedTip =>
      'Non inclus ; le destinataire doit configurer :';

  @override
  String get sharePassphraseTip =>
      'Cette phrase secrète chiffre le fichier. Le destinataire en a besoin pour importer le serveur et elle ne peut pas être récupérée.';

  @override
  String shareQrTip(int minutes) {
    return 'Les données de connexion de ce QR code sont chiffrées. Le partage expire dans $minutes minutes.';
  }

  @override
  String get shareScanQr => 'Scanner un QR code';

  @override
  String shareServerExists(String name) {
    return '« $name » utilise déjà cette adresse sur cet appareil. Importer quand même ?';
  }

  @override
  String get shareTooBigForQr =>
      'Trop volumineux pour un QR code. Partagez-le plutôt sous forme de fichier.';

  @override
  String get shareTooNew =>
      'Ce partage a été créé avec une version plus récente de ServerBox. Mettez l’application à jour pour l’ouvrir.';

  @override
  String get shareUnreadable =>
      'Ce fichier ne contient pas un partage ServerBox valide.';

  @override
  String get shareVia => 'Partager via';

  @override
  String get sftpDlPrepare => 'Préparation de la connexion...';

  @override
  String get sftpEditorTip =>
      'Laissez le champ vide pour utiliser l’éditeur intégré à l’app. Vous pouvez aussi indiquer un éditeur, comme `vim` (il est conseillé de le définir à partir de la variable d’environnement `EDITOR`).';

  @override
  String get sftpRmrDirSummary =>
      'Utilisez `rm -r` pour supprimer un dossier en SFTP.';

  @override
  String get sftpSSHConnected => 'SFTP Connecté';

  @override
  String get sftpShowFoldersFirst => 'Afficher d\'abord les dossiers';

  @override
  String get sftpUnavailableUseScp =>
      'Si cet hôte n\'a pas de sous-système SFTP, comme beaucoup d\'appareils embarqués, réglez son transfert de fichiers sur SCP dans les paramètres du serveur.';

  @override
  String get sshFileTransportTip =>
      'SFTP convient à tout matériel récent. Choisissez SCP pour un hôte ancien ou embarqué dont le serveur SSH n\'a pas de sous-système SFTP : il lui faut la commande `scp` et un shell disposant aussi des utilitaires de fichiers usuels (`find`, `stat`, `mv`, `chmod`).';

  @override
  String get specifyDev => 'Spécifier l\'appareil';

  @override
  String get specifyDevTip =>
      'Le trafic réseau compte tous les appareils par défaut ; indique-en un ici';

  @override
  String get tempIsCelsiusTip =>
      'Une fois activée, cette option interprète la température en degrés Celsius plutôt qu’en millièmes de degré Celsius. Activez-la uniquement si la température s’affiche mal (par exemple 0,1 °C au lieu de 58 °C).';

  @override
  String get diskCountsNetwork =>
      'Compter les systèmes de fichiers réseau dans le total';

  @override
  String get diskCountsNetworkTip =>
      'Les montages NFS, SMB et similaires apparaissent toujours dans la liste. Leur capacité appartenant à une autre machine, elle n’est pas comptée par défaut dans le total des disques. Ce réglage s’applique uniquement lorsque l’état est recueilli par SSH ; via le Monitor, c’est le réglage du Monitor qui prévaut.';

  @override
  String get diskCountsNetworkAgentTip =>
      'Les montages NFS, SMB et similaires apparaissent toujours dans la liste. Leur capacité appartenant à une autre machine, elle n’est pas comptée par défaut dans le total des disques. Le Monitor utilise également ce total pour enregistrer l’historique et évaluer les alertes de disque.';

  @override
  String spentTime(String time) {
    return 'Temps écoulé : $time';
  }

  @override
  String get sshConfigFound =>
      'Une configuration SSH a été trouvée sur le système.';

  @override
  String get sshConfigImport => 'Importation de configuration SSH';

  @override
  String get sshConfigImportPermission =>
      'Autorisez-vous la lecture de ~/.ssh/config et l’importation automatique des paramètres de serveur qu’il contient ?';

  @override
  String get sshConfigImportTip =>
      'Proposer de lire ~/.ssh/config lors de la première création de serveur';

  @override
  String sshHostKeyChangedDesc(String serverName) {
    return 'La clé d’hôte SSH de $serverName a changé. Ne poursuivez que si vous êtes certain de faire confiance à ce serveur.';
  }

  @override
  String get sshHostKeyType => 'Type de clé d\'hôte SSH';

  @override
  String get sshKnownHostKeys => 'Hôtes connus';

  @override
  String get sshKnownHostKeysTip => 'Les clés d’hôte que cette app a acceptées';

  @override
  String sshHostKeyNewDesc(String serverName) {
    return 'Une nouvelle clé d’hôte SSH a été reçue de $serverName. Vérifiez son empreinte avant de décider si vous lui faites confiance.';
  }

  @override
  String sshHostKeyStoredFingerprint(String fingerprint) {
    return 'Empreinte enregistrée : $fingerprint';
  }

  @override
  String get sshVerificationCode => 'Code de vérification';

  @override
  String get sshConfigManualSelect =>
      'Souhaitez-vous sélectionner manuellement le fichier de configuration SSH ?';

  @override
  String get sshConfigPermissionDenied =>
      'Impossible d\'accéder au fichier de configuration SSH en raison des permissions macOS.';

  @override
  String get sshTermHelp =>
      'Lorsque le terminal est défilable, faire glisser horizontalement permet de sélectionner du texte. En cliquant sur le bouton du clavier, vous activez/désactivez le clavier. L\'icône de fichier ouvre le chemin actuel SFTP. Le bouton du presse-papiers copie le contenu lorsque du texte est sélectionné, et colle le contenu du presse-papiers dans le terminal lorsqu\'aucun texte n\'est sélectionné et qu\'il y a du contenu dans le presse-papiers. L\'icône de code colle des extraits de code dans le terminal et les exécute.';

  @override
  String get sshVirtualKeyAutoOff =>
      'Activation automatique des touches virtuelles';

  @override
  String get supportFmtArgs =>
      'Les paramètres de mise en forme suivants sont pris en charge :';

  @override
  String get suspendTip =>
      'La fonction suspend nécessite les droits root et la prise en charge de systemd.';

  @override
  String switchTo(String val) {
    return 'Passer à $val';
  }

  @override
  String get syncedData => 'Données synchronisées';

  @override
  String get syncSecrets => 'Mots de passe sudo et clés API';

  @override
  String get keyPassphrases => 'Phrases secrètes des clés';

  @override
  String get syncFiles => 'Polices, images et skills';

  @override
  String get syncRemoteTooNew =>
      'Les données synchronisées proviennent d\'une version plus récente de ServerBox. Mettez à jour l\'application pour continuer la synchronisation.';

  @override
  String get syncPasswordMismatch =>
      'Les données synchronisées sont chiffrées avec un autre mot de passe de sauvegarde. Saisissez le mot de passe utilisé sur vos autres appareils.';

  @override
  String get syncUnreachable =>
      'Impossible de se connecter au service de synchronisation. Vérifiez votre connexion réseau et réessayez.';

  @override
  String get termFontSizeTip =>
      'Ce paramètre affectera la taille du terminal (largeur et hauteur). Vous pouvez zoomer sur la page du terminal pour ajuster la taille de la police de la session en cours.';

  @override
  String get textScalerTip =>
      '1.0 => 100% (taille originale), fonctionne uniquement sur la partie de la police de la page du serveur, il est déconseillé de la modifier.';

  @override
  String get times => 'Fois';

  @override
  String get trySudo => 'Essayer d\'utiliser sudo';

  @override
  String get sudoPromptNotFound =>
      'Aucune invite de mot de passe sudo n\'est active.';

  @override
  String get updateServerStatusInterval =>
      'Intervalle de mise à jour de l\'état du serveur';

  @override
  String get useNoPwd => 'Ne pas utiliser de mot de passe';

  @override
  String get usePodmanByDefault => 'Par défaut avec Podman';

  @override
  String get priority => 'Priorité';

  @override
  String get used => 'Utilisé';

  @override
  String get viewDetails => 'Voir les détails';

  @override
  String get virtKeyHelpIME => 'Activer/désactiver le clavier';

  @override
  String get virtKeyHelpSFTP => 'Ouvrir le répertoire actuel en SFTP.';

  @override
  String get virtKeyHelpSnippet =>
      'Choisir un extrait et l\'exécuter dans ce terminal.';

  @override
  String get virtKeyHelpTmux =>
      'Passer d\'une session ou fenêtre tmux à une autre.';

  @override
  String get virtKeyIntroActions => 'Raccourcis';

  @override
  String get virtKeyIntroActionsTip =>
      'Ces touches n\'écrivent rien, elles ouvrent quelque chose. Maintenez-en une pour lire ce qu\'elle fait.';

  @override
  String get virtKeyIntroCustomizeTip =>
      'Les réglages du terminal permettent de les réordonner, d’en activer d’autres (fichiers, sudo, F1–F12…) ou de masquer celles dont vous ne vous servez jamais.';

  @override
  String get virtKeyIntroModifiers => 'Modificateurs';

  @override
  String get virtKeyIntroModifiersTip =>
      'Touchez-en une pour l\'armer, puis une lettre du clavier. Elle ne vaut que pour cette touche-là.';

  @override
  String get virtKeyIntroNav => 'Navigation';

  @override
  String get virtKeyIntroNavTip =>
      'Ces touches déplacent le curseur. Maintenez une flèche pour la répéter.';

  @override
  String get virtKeyIntroSelect =>
      'Tant que le terminal a de quoi défiler, un glissement latéral sélectionne du texte.';

  @override
  String get virtKeyRows => 'Lignes affichées à la fois';

  @override
  String get virtKeyRowsTip =>
      'Le reste passe sur une page à part, que l\'on fait défiler latéralement.';

  @override
  String get waitConnection =>
      'Veuillez attendre que la connexion soit établie.';

  @override
  String get wakeLock => 'Maintenir éveillé';

  @override
  String get watchNotPaired => 'Aucune Apple Watch associée';

  @override
  String get webdavSettingEmpty => 'Le paramètre Webdav est vide';

  @override
  String get whenOpenApp => 'À l\'ouverture de l\'application';

  @override
  String get wolTip =>
      'Après avoir configuré le WOL (Wake-on-LAN), une requête WOL est envoyée chaque fois que le serveur est connecté.';

  @override
  String get write => 'Écrire';

  @override
  String get writeScriptFailTip =>
      'Échec de l\'écriture dans le script, probablement en raison d\'un manque de permissions ou que le répertoire n\'existe pas.';

  @override
  String get sshPasswordChangeRequiredTip =>
      'Le mot de passe a expiré. Ouvrez le terminal pour le modifier, puis mettez à jour le mot de passe enregistré.';

  @override
  String get writeScriptTip =>
      'Uniquement pour les serveurs connectés en SSH : après la connexion, un script sera écrit dans `~/.config/server_box` \n | `/tmp/server_box` pour surveiller l\'état du système. Vous pouvez examiner le contenu du script.';

  @override
  String get menuGitHubRepository => 'Dépôt GitHub';

  @override
  String get podmanDockerEmulationDetected =>
      'Émulation Podman Docker détectée. Veuillez passer à Podman dans les paramètres.';

  @override
  String get betaTip =>
      'Cette fonctionnalité est encore en bêta. Son fonctionnement n\'est pas garanti.';

  @override
  String get portForward_startPrompt =>
      'Ajoute une règle de redirection de port pour commencer';

  @override
  String get portForward_localHost => 'Hôte local';

  @override
  String get portForward_localPort => 'Port local';

  @override
  String get portForward_remoteHost => 'Hôte distant';

  @override
  String get portForward_remotePort => 'Port distant';

  @override
  String portForward_deleteConfirmFmt(String name) {
    return 'Supprimer $name ?';
  }

  @override
  String get sponsor => 'Soutenir';

  @override
  String get sortByJoinTime => 'Par date d\'ajout';

  @override
  String get tmuxAutoAttach => 'Rattachement auto à tmux';

  @override
  String get tmuxAuto => 'tmux auto';

  @override
  String get tmuxAutoTip =>
      'Démarrer ou rattacher tmux automatiquement lors d\'une connexion SSH';

  @override
  String get tmuxSessionSelector => 'Sélecteur de session';

  @override
  String get tmuxSessionSelectorTip =>
      'Afficher le sélecteur de session à la connexion';

  @override
  String get tmuxDefaultSessionName => 'Nom de session par défaut';

  @override
  String get tmuxSessionName => 'Nom de la session';

  @override
  String get tmuxNewSession => 'Nouvelle session';

  @override
  String get tmuxNewWindow => 'Nouvelle fenêtre';

  @override
  String get tmuxNoWindowsFound => 'Aucune fenêtre trouvée';

  @override
  String tmuxWindowCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count fenêtres',
      one: '1 fenêtre',
    );
    return '$_temp0';
  }

  @override
  String get tmuxAttached => 'Rattachée';

  @override
  String get tmuxSkip => 'Ignorer';

  @override
  String get tmuxNotAvailable => 'tmux n\'est pas disponible';

  @override
  String containerSegmentsMismatch(int count) {
    return 'Nombre inattendu de segments dans la réponse du conteneur : $count';
  }

  @override
  String get containerOperationInProgress =>
      'Une autre opération sur les conteneurs est déjà en cours';

  @override
  String processCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count processus',
      one: '1 processus',
      zero: '0 processus',
    );
    return '$_temp0';
  }

  @override
  String get processParseUnsupportedOutput =>
      'Le format de la liste des processus n’est pas pris en charge.';

  @override
  String get processParseInvalidRows =>
      'Certaines entrées de processus n’ont pas pu être lues.';

  @override
  String get processParseInvalidWindowsJson =>
      'La réponse des processus Windows n’a pas pu être lue.';

  @override
  String get processParseInvalidWindowsRows =>
      'Certaines entrées de processus Windows n’ont pas pu être lues.';

  @override
  String get processKillTargetChanged =>
      'Le processus a changé ou s’est terminé. Actualisez la liste et réessayez.';

  @override
  String get processSearchHint => 'Nom, utilisateur ou PID';

  @override
  String processShowKernelThreads(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count threads du noyau',
      one: '1 thread du noyau',
    );
    return 'Afficher $_temp0';
  }

  @override
  String get processForceKill => 'Forcer l’arrêt';

  @override
  String get processStarted => 'Démarré';

  @override
  String get processThreads => 'Threads';

  @override
  String get watchServers => 'Serveurs sur la montre';

  @override
  String get watchServersTip =>
      'La montre interroge le Monitor elle-même ; seuls les serveurs qui ont le Monitor sont proposés.';

  @override
  String get watchNoMonitorServer => 'Aucun serveur n’a le Monitor configuré.';

  @override
  String get legacyStatusGoneTitle => 'Les URL de statut ne fonctionnent plus';

  @override
  String get legacyStatusGoneBody =>
      'L\'app Watch et les widgets lisaient une adresse `/status` saisie à la main. Ce point d\'accès a été retiré : il ne renvoyait que des valeurs actuelles sous forme de texte, d\'où l\'impossibilité d\'afficher une courbe.\n\nIls lisent désormais l\'API authentifiée du Monitor, tracent les tendances et se synchronisent seuls avec l\'app. Configurez le serveur une fois dans l\'app et chaque montre et widget le reprend.';

  @override
  String get services => 'Services';

  @override
  String get status => 'État';

  @override
  String get enable => 'Activer';

  @override
  String get disable => 'Désactiver';

  @override
  String get starting => 'Démarrage en cours';

  @override
  String get stopping => 'Arrêt en cours';

  @override
  String get serviceManagerUnsupported =>
      'Gestionnaire de services non pris en charge';

  @override
  String get serviceManagerUnsupportedTip =>
      'Ce serveur utilise un gestionnaire que ServerBox ne prend pas encore en charge. systemd, procd et OpenRC sont pris en charge.';

  @override
  String serviceManagerFmt(String manager) {
    return 'Géré par $manager';
  }

  @override
  String get serviceListFailed => 'Impossible de lister les services';

  @override
  String get serviceDetailsUnavailable =>
      'Certains détails des services sont indisponibles';

  @override
  String get serviceDetailsUnavailableTip =>
      'La liste reste utilisable, mais le gestionnaire n\'a pas renvoyé toutes les informations d\'état ou de démarrage.';

  @override
  String get systemdUserScopeMissing =>
      'Les unités utilisateur ne sont pas listées';

  @override
  String get systemdUserScopeMissingTip =>
      'Ce compte n\'a pas de bus de session utilisateur sur le serveur, seules les unités système sont affichées.';

  @override
  String get serviceSearchHint => 'Nom de l\'unité';

  @override
  String get serviceNeedsAttention => 'Attention requise';

  @override
  String serviceOtherUnits(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count autres unités',
      one: '1 autre unité',
    );
    return '$_temp0';
  }

  @override
  String get serviceUnit => 'Unité';

  @override
  String get serviceUnitType => 'Type';

  @override
  String get serviceScope => 'Portée';

  @override
  String get serviceStartup => 'Démarrage';

  @override
  String serviceUpFor(String duration) {
    return 'Actif depuis $duration';
  }

  @override
  String serviceDownFor(String duration) {
    return 'Arrêté depuis $duration';
  }

  @override
  String serviceNextIn(String duration) {
    return 'Prochaine exécution dans $duration';
  }

  @override
  String serviceStoppedAgo(String duration) {
    return 'Arrêté il y a $duration';
  }

  @override
  String serviceExitStatus(int code) {
    return 'code de sortie $code';
  }

  @override
  String get serviceFullJournal => 'Journal complet';

  @override
  String get serviceUnitFile => 'Fichier d\'unité';

  @override
  String serviceJournalRecent(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count dernières lignes',
      one: 'Dernière ligne',
    );
    return '$_temp0';
  }

  @override
  String get serviceJournalUnreadable =>
      'Ce compte ne peut pas lire le journal';

  @override
  String get serverUnreachable =>
      'Impossible d\'exécuter une commande sur ce serveur';

  @override
  String get containerNoRuntime =>
      'Aucun environnement d\'exécution de conteneurs ici';

  @override
  String get containerNoRuntimeTip =>
      'Ni `docker` ni `podman` n\'a répondu sur cette machine. Si l\'un d\'eux est installé pour un autre compte, activez « Essayer d\'utiliser sudo » dans les réglages.';

  @override
  String get containerUnreadable =>
      'L\'environnement d\'exécution de conteneurs a répondu dans un format inattendu';

  @override
  String get power => 'Alimentation';

  @override
  String get fan => 'Ventilateur';

  @override
  String get clockSpeed => 'Fréquence';

  @override
  String get vendor => 'Fabricant';

  @override
  String get continueInTerminal => 'Continuer dans le terminal';

  @override
  String get askAiRiskUnknown => 'Non classé';

  @override
  String get agentLocalExec => 'Exécuter des commandes sur cet appareil';

  @override
  String get agentLocalExecTip =>
      'Permet à l’Agent de travailler sur la machine qui exécute ServerBox. Ses commandes suivent le mode d’autorisation';

  @override
  String get agentLocalExecRootfsTip =>
      'Laisse l’Agent travailler en local, limité au conteneur Linux installé par ServerBox';

  @override
  String get agentRedact => 'Masquer les secrets avant l’envoi';

  @override
  String macDmgImportedPartly(String path) {
    return 'Les données de la version précédemment installée ont été importées. Les fichiers téléchargés sont restés dans $path.';
  }

  @override
  String get bmcAccount => 'Compte';

  @override
  String get bmcAccountUnset =>
      'Aucun sélectionné — touche pour en choisir ou en créer un';

  @override
  String bmcAccountShared(int count) {
    return 'Utilisé par $count serveurs';
  }

  @override
  String get bmcAccounts => 'Comptes BMC';

  @override
  String get bmcAccountSharedTip => 'Le modifier change ce que tous utilisent.';

  @override
  String bmcAccountInUse(int count) {
    return '$count serveurs l\'utilisent. Ils gardent leur adresse et perdent le compte.';
  }

  @override
  String get bmcStaleWrite => 'Le BMC a changé pendant l\'écriture. Réessaie.';

  @override
  String get bmcWriteInProgress => 'Une autre écriture BMC est déjà en cours.';

  @override
  String get privacyBlur => 'Confidentialité en arrière-plan';

  @override
  String get privacyBlurTip => 'Masquer le contenu dans le sélecteur d\'apps';

  @override
  String get floatReturnToTab => 'Revenir à l\'onglet';

  @override
  String get termInFloatWindow => 'Ce terminal est dans la fenêtre flottante';

  @override
  String get globeEnabledTip =>
      'Dessiner les serveurs sur un globe, là où sont leurs adresses. Désactivé, le bouton disparaît et aucune recherche n\'a lieu.';

  @override
  String get geoShardsConsentAttribution =>
      'Géolocalisation IP par [DB-IP](https://db-ip.com), CC BY 4.0.';

  @override
  String get geoMissPrivate => 'Adresse privée';

  @override
  String get geoMissNoData => 'Aucune donnée de localisation';

  @override
  String get globeGuide =>
      'Appuyez ici pour voir vos serveurs sur un globe, à l\'emplacement de leurs adresses.';

  @override
  String get publicIp => 'IP publique';

  @override
  String get geoData => 'Données au niveau des villes';

  @override
  String get geoDataTip =>
      'Après le téléchargement, toutes les recherches de localisation utilisent les données stockées sur cet appareil. Aucune adresse de serveur ni activité de recherche n’est transmise au service de téléchargement.';

  @override
  String get geoDataMissing => 'Non téléchargées';

  @override
  String get geoDataUnreachable => 'Impossible de récupérer les données.';

  @override
  String get geoDataRemoveFailed => 'Impossible de supprimer les données.';

  @override
  String geoDataCurrent(String month) {
    return '$month est déjà installé.';
  }

  @override
  String geoDataConsent(String download, String disk) {
    return '**Téléchargement : $download · Stockage sur l’appareil : $disk.** Le jeu de données complet est stocké sur cet appareil et toutes les recherches de localisation ultérieures s’effectuent localement. Aucune adresse de serveur ni activité de recherche n’est transmise au service de téléchargement.\n\nMis à jour chaque mois. Une version plus récente remplace les données installées sans conserver de copie supplémentaire. Vous pouvez les supprimer à tout moment.';
  }

  @override
  String get benchmark => 'Test de performances';

  @override
  String get benchmarkNoRuns => 'Aucun test de performances pour le moment.';

  @override
  String get benchmarkRunning => 'Test de performances en cours';

  @override
  String get benchmarkStartFailed =>
      'Impossible de démarrer le test de performances';

  @override
  String get benchmarkCancelConfirm =>
      'Arrêter ce test ? Toutes les mesures effectuées jusqu’ici seront perdues.';

  @override
  String get benchmarkDeleteConfirm => 'Supprimer le résultat de ce test ?';

  @override
  String get benchmarkNothingSelected =>
      'Toutes les phases sont désactivées. Seules les informations système seront recueillies, en quelques secondes.';

  @override
  String get benchmarkDiskTip =>
      'fio avec quatre tailles de bloc ; environ 3 minutes. Écrit un fichier de test de 2 Go dans le répertoire de travail et nécessite autant d’espace libre.';

  @override
  String get benchmarkNetworkTip =>
      'iperf3 avec des serveurs publics ; environ 4 minutes.';

  @override
  String get benchmarkReducedNetwork => 'Moins de sites';

  @override
  String benchmarkReducedNetworkTip(String full, String reduced) {
    return 'Trois sites au lieu de sept. Le trafic estimé passe de $full à $reduced.';
  }

  @override
  String get benchmarkCpuTip =>
      'Télécharge Geekbench, un logiciel propriétaire, et publie le résultat sur une page publique de geekbench.com, avec le modèle du processeur, le nombre de cœurs et la mémoire.';

  @override
  String get benchmarkIpInfoTip =>
      'Envoie l’adresse publique de ce serveur à ip-api.com via HTTP non chiffré.';

  @override
  String get benchmarkIpInfo => 'Rechercher le propriétaire de l’IP';

  @override
  String get benchmarkPreferBin => 'Télécharger fio et iperf3';

  @override
  String get benchmarkPreferBinTip =>
      'Les télécharge depuis GitHub au lieu d’utiliser les paquets de l’hôte. Activez cette option uniquement si aucun des deux n’est installé sur l’hôte.';

  @override
  String get benchmarkWorkDir => 'Répertoire de travail';

  @override
  String get benchmarkWorkDirTip =>
      'Détermine le système de fichiers mesuré par le test de disque. Si ce champ est vide, le dossier personnel du compte de connexion est utilisé.';

  @override
  String get benchmarkAdvanced => 'Avancé';

  @override
  String get benchmarkCompare => 'Comparer';

  @override
  String get benchmarkRerun => 'Relancer';

  @override
  String get benchmarkThroughput => 'Débit';

  @override
  String get benchmarkBlockSize => 'Bloc';

  @override
  String get benchmarkPeakDisk => 'Pic disque';

  @override
  String get benchmarkBestDown => 'Meilleur débit descendant';

  @override
  String get benchmarkPublicBadge => 'Public sur geekbench.com';

  @override
  String get benchmarkPlainHttpBadge => 'HTTP non chiffré';

  @override
  String get benchmarkPublic => 'Public';

  @override
  String get benchmarkCopySummary => 'Résumé Markdown';

  @override
  String get benchmarkCopyJson => 'JSON brut';

  @override
  String get benchmarkFilterIssues => 'Anomalies';

  @override
  String get benchmarkPickCompare => 'Choisir une exécution à comparer';

  @override
  String get benchmarkNoComparable =>
      'Au moins deux exécutions terminées sont nécessaires pour comparer.';

  @override
  String benchmarkEstimatedTime(int minutes) {
    return 'Environ $minutes min';
  }

  @override
  String benchmarkEstimatedTraffic(String size) {
    return 'Environ $size de trafic';
  }

  @override
  String get benchmarkPhaseSystem => 'Lecture des informations système';

  @override
  String get benchmarkPhaseDisk => 'Test du disque';

  @override
  String get benchmarkPhaseNetwork => 'Test du réseau';

  @override
  String get benchmarkPhaseCpu => 'Test du processeur';

  @override
  String get benchmarkPhaseDone => 'Finalisation';

  @override
  String get benchmarkResultUnreadable =>
      'Ce résultat n’a pas pu être lu au format JSON. Le texte brut figure ci-dessous.';

  @override
  String get benchmarkViewOnGeekbench => 'Voir sur Geekbench';

  @override
  String get benchmarkSingleCore => 'Monocœur';

  @override
  String get benchmarkMultiCore => 'Multicœur';

  @override
  String get benchmarkIops => 'IOPS';

  @override
  String get benchmarkSend => 'Envoi';

  @override
  String get benchmarkRecv => 'Réception';

  @override
  String get benchmarkLatency => 'Latence';

  @override
  String get benchmarkVirt => 'Virtualisation';

  @override
  String get benchmarkRawLog => 'Journal d’exécution';

  @override
  String benchmarkUpstream(String version) {
    return 'Fourni par Yet Another Bench Script ($version)';
  }

  @override
  String get benchmarkPhaseStarting => 'Démarrage';

  @override
  String get benchmarkNoOutputYet =>
      'Aucune sortie pour le moment. Avant d’afficher sa première ligne, YABS vérifie si google.com et icanhazip.com sont accessibles. Sur un réseau qui bloque l’un de ces sites, cette étape peut prendre plusieurs minutes.';

  @override
  String get tagsEmptyTip =>
      'Aucun tag pour le moment. Ajoutez-en un en modifiant un serveur pour le voir apparaître ici.';

  @override
  String get benchmarkNoServers =>
      'Ajoutez d’abord un serveur, puis revenez pour lancer le benchmark.';

  @override
  String get schemaTooNewTitle =>
      'Ces données sont plus récentes que l’application';

  @override
  String schemaTooNewBody(int stored, int supported) {
    return 'Elles ont été écrites par une version plus récente de ServerBox (stockage v$stored) ; cette version peut lire jusqu’à v$supported. Rien n’a été modifié.';
  }

  @override
  String get schemaTooNewReinstall =>
      'Réinstallez cette version plus récente pour retrouver toutes vos données.';

  @override
  String get schemaTooNewPwdRepeat => 'Répétez le mot de passe';

  @override
  String get schemaTooNewPwdMismatch =>
      'Les mots de passe ne correspondent pas';

  @override
  String get schemaTooNewWipe => 'Supprimer toutes les données';

  @override
  String get schemaTooNewWipeConfirm =>
      'Tous les serveurs, clés, extraits et réglages de cet appareil seront supprimés, sans possibilité d’annulation. Une sauvegarde exportée ici serait la seule copie restante.';

  @override
  String get schemaTooNewWipeDone =>
      'Données supprimées. Rouvrez l’application pour repartir de zéro.';

  @override
  String get schemaTooNewWipeFailed =>
      'Certaines données n’ont pas pu être supprimées et cette version ne peut toujours pas ouvrir ce qui reste. Réinstallez la version plus récente pour y accéder.';

  @override
  String get systemUsers => 'Utilisateurs';

  @override
  String get userManagerLinuxOnly =>
      'La gestion des utilisateurs système ne prend actuellement en charge que les serveurs Linux.';

  @override
  String get userRegularAccount => 'Standard';

  @override
  String get userCurrentAccount => 'Compte actuel';

  @override
  String get userSystemAccount => 'Compte système';

  @override
  String get userUid => 'UID';

  @override
  String get userLoginStatus => 'État';

  @override
  String get userLoginEnabled => 'Connexion activée';

  @override
  String get userDetailAccount => 'Compte';

  @override
  String get userDetailSecurity => 'Sécurité';

  @override
  String get userSshKeys => 'Clés SSH';

  @override
  String get userExpires => 'Expiration';

  @override
  String get userNever => 'Jamais';

  @override
  String get userPasswordSet => 'Défini';

  @override
  String get userPasswordLocked => 'Verrouillé';

  @override
  String get userPasswordNone => 'Aucun';

  @override
  String get userSuperuser => 'Superutilisateur';

  @override
  String get userOpenShell => 'Ouvrir un shell';

  @override
  String get userRootChangesWarning =>
      'Les modifications de root s’appliquent immédiatement à toutes les sessions.';

  @override
  String get userComment => 'Commentaire';

  @override
  String get userPrimaryGroup => 'Groupe principal';

  @override
  String get userSupplementaryGroups => 'Groupes supplémentaires';

  @override
  String get userLoginShell => 'Shell de connexion';

  @override
  String get userCreateHome => 'Créer le dossier personnel';

  @override
  String get userMoveHome =>
      'Déplacer le dossier personnel existant lorsque le chemin change';

  @override
  String get userRemoveHome => 'Supprimer le dossier personnel';

  @override
  String get userPasswordCreateTip =>
      'Laissez le mot de passe vide pour créer un compte dont la connexion par mot de passe est verrouillée.';

  @override
  String get userPasswordEditTip =>
      'Laissez le mot de passe vide pour conserver le mot de passe actuel.';

  @override
  String funcUnavailableFmt(String func) {
    return '$func n\'est pas disponible via la connexion de ce serveur.';
  }

  @override
  String get rangeLive => 'En direct';

  @override
  String get diskIo => 'E/S disque';

  @override
  String get peak => 'pic';

  @override
  String get hardware => 'Matériel';

  @override
  String get cores => 'Cœurs';

  @override
  String get historyNoStored =>
      'Seul le Monitor conserve l’historique. Avec cette connexion, l’app n’affiche que les données recueillies depuis la connexion.';

  @override
  String get noHistoryYet => 'Rien de mesuré pour l\'instant';

  @override
  String get noData => 'aucune donnée';

  @override
  String get from => 'Du';

  @override
  String get to => 'Au';

  @override
  String get beyondRetention =>
      'En dehors de la période conservée par ce Monitor';

  @override
  String agentRetentionFmt(String kept) {
    return 'Le Monitor conserve les données pendant $kept';
  }

  @override
  String get agentServerTools => 'Outils serveur';

  @override
  String get agentServerToolsTip =>
      'Exécutez des commandes et lisez ou écrivez des fichiers sur vos serveurs, connectez-vous à d’autres hôtes en SSH et utilisez les fonctions propres à ServerBox.';

  @override
  String get agentTerminalTools => 'Terminal';

  @override
  String get agentTerminalToolsTip =>
      'Dans une session de terminal, lisez le contenu affiché et exécutez des commandes sur le serveur correspondant.';

  @override
  String get agentToolTerminalScreen => 'Lire l\'écran';

  @override
  String get agentProviders => 'Fournisseurs';

  @override
  String get agentProvidersTip =>
      'Clés d\'API, modèles, et le modèle d\'une nouvelle discussion';

  @override
  String get agentToolsTip =>
      'Ce que l\'Agent peut utiliser, et ses serveurs MCP';

  @override
  String get agentSnippetToolsTip =>
      'Listez, ajoutez, modifiez et supprimez des snippets.';

  @override
  String get agentVirtToolsTip =>
      'Lire les VM et conteneurs chargés par l’onglet Virtualisation.';

  @override
  String get agentBenchmarkToolsTip =>
      'Lire les résultats de benchmark et, avec votre accord, en lancer ou en arrêter un.';

  @override
  String get agentRemoteDesktopToolsTip =>
      'Lister les profils de bureau à distance et, avec votre accord, se connecter ou se déconnecter.';

  @override
  String get agentSkills => 'Compétences';

  @override
  String get agentSkillsTip =>
      'Des instructions pour des tâches précises, installées depuis GitHub ou un lien';

  @override
  String get agentPermissions => 'Autorisations';

  @override
  String get agentEmptyHint => 'Effectuez des actions sur le serveur.';

  @override
  String get agentTerminalEmptyHint =>
      'Lisez le contenu du terminal actuel et exécutez-y des commandes.';

  @override
  String oldestSampleFmt(String time) {
    return 'relevé le plus ancien $time';
  }

  @override
  String get rangeEndsBeforeItStarts =>
      'La fin de l\'intervalle doit suivre son début.';

  @override
  String get samples => 'relevés';

  @override
  String get unavailable => 'indisponible';

  @override
  String get metricUnavailableTip =>
      'Le reste de la page n\'est pas affecté. Vérifiez sur l\'hôte la commande dont vient ce relevé.';

  @override
  String get waitingFirstSample => 'En attente du premier relevé';

  @override
  String atTimeFmt(String time) {
    return 'à $time';
  }

  @override
  String get stored => 'stocké';

  @override
  String lastSampleFmt(String ago) {
    return 'Dernier relevé : $ago';
  }

  @override
  String staleSinceFmt(String ago, String time) {
    return 'Tout ce qui suit date de $time, $ago.';
  }

  @override
  String noDataBeforeFmt(String time) {
    return 'aucune donnée avant $time';
  }

  @override
  String loadingRangeFmt(String range) {
    return 'Chargement de $range…';
  }

  @override
  String noStoredHistoryFor(String metric) {
    return 'Aucun historique stocké pour $metric';
  }

  @override
  String devicesFmt(int count) {
    return '$count périphériques';
  }

  @override
  String devicesBusiestFmt(int count, String name) {
    return '$count périphériques · $name le plus chargé';
  }

  @override
  String devicesPlottedFmt(int plotted, int total) {
    return '$plotted périphériques sur $total';
  }

  @override
  String sensorsHottestFmt(int count, String name) {
    return '$count capteurs · $name le plus chaud';
  }

  @override
  String get oneDeviceAtLeast =>
      'Au moins un périphérique reste sur le graphique.';

  @override
  String showAllFmt(int count) {
    return 'Afficher les $count';
  }

  @override
  String shownOfFmt(int shown, int total, String what) {
    return '$shown sur $total $what';
  }

  @override
  String countOfFmt(int count, String what) {
    return '$count $what';
  }

  @override
  String get filesystems => 'Systèmes de fichiers';

  @override
  String get blockDevices => 'Périphériques bloc';

  @override
  String get notMounted => 'Non monté';

  @override
  String get unitDevices => 'périphériques';

  @override
  String get unitBatteries => 'batteries';

  @override
  String get unitCommands => 'commandes';

  @override
  String get hottest => 'le plus chaud';

  @override
  String get oldest => 'le plus ancien';

  @override
  String get notApplicable => 'sans objet';

  @override
  String get attributes => 'attributs';

  @override
  String get powerOnHours => 'Heures de fonctionnement';

  @override
  String get powerCycles => 'Cycles d\'allumage';

  @override
  String get lifeLeft => 'Durée de vie restante';

  @override
  String get lifetimeWrite => 'Écriture totale';

  @override
  String get lifetimeRead => 'Lecture totale';

  @override
  String get averageErase => 'Effacements moyens';

  @override
  String get unsafeShutdowns => 'Arrêts brutaux';

  @override
  String get diskAllPassed => 'tous PASSED';

  @override
  String diskWarningFmt(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count avertissements',
      one: '1 avertissement',
    );
    return '$_temp0';
  }

  @override
  String diskWrongOfFmt(int total, int wrong) {
    return '$wrong périphériques sur $total';
  }

  @override
  String get diskSmartSortedTip => 'Les pires d\'abord';

  @override
  String readAgoFmt(String ago) {
    return 'lu $ago';
  }

  @override
  String processesFmt(int count) {
    return '$count processus';
  }

  @override
  String diskFailingFmt(int count) {
    return '$count en échec';
  }

  @override
  String get diskSmartOpenTip => 'Touchez pour voir ses attributs';

  @override
  String get cycle => 'Cycles';

  @override
  String get window => 'fenêtre';

  @override
  String ofFmt(String total) {
    return 'sur $total';
  }

  @override
  String get serverDetailCards => 'Cartes de la page de détails';

  @override
  String get connection => 'Connexion';

  @override
  String get transportNoneOn =>
      'Les deux sont désactivés — ce serveur ne peut pas être connecté.';

  @override
  String get thisDevice => 'Cet appareil';

  @override
  String get localServerTip =>
      'Lit cet appareil directement en exécutant le script d’état ici. SSH et Monitor ne sont pas utilisés, et leurs réglages sont conservés.';

  @override
  String get localServerUnsupported =>
      'Cette plateforme ne peut pas lire cet appareil comme serveur. Linux, Windows et la version DMG de macOS le peuvent.';

  @override
  String get transportSectionOff =>
      'Désactivé. Les champs ci-dessous sont conservés pour le jour où vous le réactiverez.';

  @override
  String get monitorAgent => 'Monitor';

  @override
  String get plainHttpEditTip =>
      'Les identifiants et les mesures traversent le réseau en clair. Gardez cela sur un LAN ou une adresse Tailscale, ou placez le Monitor derrière TLS.';

  @override
  String get behaviour => 'Comportement';

  @override
  String get optional => 'Facultatif';

  @override
  String get sshAdvanced => 'SSH avancé';

  @override
  String get sshAdvancedTip =>
      'Transfert de fichiers, Mosh, chemin distant, type de système';

  @override
  String get sshLegacyAlgorithms => 'Algorithmes obsolètes';

  @override
  String get appearanceAndPlace => 'Apparence et lieu';

  @override
  String get appearanceAndPlaceTip => 'Logo, coordonnées';

  @override
  String get statusCollection => 'Collecte de l\'état';

  @override
  String get statusCollectionTip =>
      'Quelles commandes s\'exécutent, commandes personnalisées, quel périphérique est lu';

  @override
  String get tagNewHint => 'Nouveau tag';

  @override
  String tagCreateFmt(String tag) {
    return 'Créer #$tag';
  }

  @override
  String get scheduledTasks => 'Tâches planifiées';

  @override
  String get scheduledTaskLinuxOnly =>
      'La gestion des tâches planifiées ne prend actuellement en charge que les serveurs Linux.';

  @override
  String get scheduledTaskUnavailable =>
      'crontab n’est pas disponible sur ce serveur.';

  @override
  String get scheduledTaskPreserveTip =>
      'Les commentaires, les variables d’environnement et les lignes non reconnues de ce crontab sont conservés.';

  @override
  String get scheduledTaskSchedule => 'Planification';

  @override
  String get scheduledTaskAdd => 'Ajouter une tâche';

  @override
  String get scheduledTaskNextRun => 'Prochaine exécution';

  @override
  String scheduledTaskNextInFmt(String time) {
    return 'dans $time';
  }

  @override
  String get scheduledTaskEnabled => 'Activée';

  @override
  String get scheduledTaskCommentedOut => 'Commentée';

  @override
  String scheduledTaskSummaryFmt(int enabled, int total) {
    String _temp0 = intl.Intl.pluralLogic(
      total,
      locale: localeName,
      other: '$total tâches',
      one: '1 tâche',
      zero: '$total tâches',
    );
    String _temp1 = intl.Intl.pluralLogic(
      enabled,
      locale: localeName,
      other: '$enabled activées',
      one: '1 activée',
      zero: '$enabled activées',
    );
    return '$_temp0 · $_temp1';
  }

  @override
  String get scheduledTaskFilterHint => 'Filtrer les tâches';

  @override
  String get scheduledTaskPreserved => 'Lignes conservées';

  @override
  String get scheduledTaskRaw => 'crontab brut';

  @override
  String get scheduledTaskEnableNow => 'Activer maintenant';

  @override
  String get scheduledTaskEnableNowTip =>
      'Si cette option est désactivée, la ligne est enregistrée sous forme de commentaire.';

  @override
  String scheduledTaskEmptyFmt(String user) {
    return 'Aucune tâche planifiée pour $user. Les ajouts effectués ici sont écrits dans le crontab de ce compte.';
  }

  @override
  String get scheduledTaskFieldMinute => 'Minute';

  @override
  String get scheduledTaskFieldHour => 'Heure';

  @override
  String get scheduledTaskFieldDayOfMonth => 'Jour du mois';

  @override
  String get scheduledTaskFieldMonth => 'Mois';

  @override
  String get scheduledTaskFieldDayOfWeek => 'Jour de la semaine';

  @override
  String get cronErrScheduleEmpty => 'Une planification est requise.';

  @override
  String get cronErrCommandEmpty => 'Une commande est requise.';

  @override
  String get cronErrLineBreak =>
      'Une ligne crontab ne peut pas contenir de saut de ligne.';

  @override
  String get cronErrMacro =>
      'Une macro est composée d’un seul mot, comme @reboot.';

  @override
  String get cronErrFieldCount =>
      'Une planification cron comporte cinq champs, ou une macro comme @reboot.';

  @override
  String get cronAtBoot => 'Au démarrage';

  @override
  String get cronEveryMin => 'Chaque minute';

  @override
  String cronEveryMinsFmt(int minutes) {
    return 'Toutes les $minutes minutes';
  }

  @override
  String cronHourlyAtFmt(String minute) {
    return 'Toutes les heures, à la minute $minute';
  }

  @override
  String cronEveryHoursFmt(int hours) {
    return 'Toutes les $hours heures';
  }

  @override
  String cronEveryHoursAtFmt(int hours, String minute) {
    return 'Toutes les $hours heures, à la minute $minute';
  }

  @override
  String cronDailyAtFmt(String time) {
    return 'Tous les jours à $time';
  }

  @override
  String cronWeekdaysAtFmt(String time) {
    return 'En semaine à $time';
  }

  @override
  String cronWeekdayAtFmt(String day, String time) {
    return 'Chaque $day à $time';
  }

  @override
  String cronMonthlyAtFmt(int day, String time) {
    return 'Le $day de chaque mois à $time';
  }

  @override
  String get monitorSettings => 'Paramètres du Monitor';

  @override
  String get monitorAgentDefault => 'Valeur par défaut du Monitor';

  @override
  String get monitorNeedsRestart =>
      'Prend effet après le redémarrage du Monitor';

  @override
  String get monitorCollection => 'Collecte';

  @override
  String get extendedInterval => 'Intervalle de collecte étendue';

  @override
  String get idlePause => 'Suspendre lorsqu’aucun client ne consulte';

  @override
  String get idlePauseTip =>
      'La collecte étendue exécute smartctl, sensors et amd-smi. La suspendre lorsqu’aucun client n’interroge le Monitor évite de réveiller un disque pour des données que personne ne consulte.';

  @override
  String get idlePauseThreshold => 'Inactif après';

  @override
  String get monitorAlerts => 'Alertes';

  @override
  String get monitoringRules => 'Règles d\'alerte';

  @override
  String get ruleMonitorType => 'Métrique';

  @override
  String get ruleThreshold => 'Seuil';

  @override
  String get ruleMatcher => 'Correspondance';

  @override
  String get ruleTip =>
      'Métrique : cpu / memory / swap / disk / network / temperature. Cible : cpu0 pour un cœur, used / free / avail pour la mémoire, rx / tx pour le réseau ; disk et temperature ignorent ce champ. Seuil : un comparateur et une valeur, comme >=80%, >=70c ou >10m/s.';

  @override
  String get pushChannels => 'Canaux de notification';

  @override
  String get pushType => 'Type';

  @override
  String get pushRate => 'Limite de fréquence';

  @override
  String get pushHeaders => 'En-têtes';

  @override
  String get pushSecretSet => 'Défini dans le Monitor, non affiché';

  @override
  String get pushSecretKeep => 'Laisser vide pour conserver';

  @override
  String get pushTestTip =>
      'Envoie une notification par ce canal avec les réglages affichés, qu’ils soient enregistrés ou non.';

  @override
  String get pushTestSent => 'Le canal a accepté la notification';

  @override
  String get pushTestFailed => 'Le canal a refusé la notification';

  @override
  String get pushTestMessage => 'Notification de test de ServerBox Monitor';

  @override
  String get pushUnknownType =>
      'Ce Monitor ne dispose d’aucun expéditeur pour ce type de canal ; ses réglages ne sont donc pas affichés. Vous pouvez le supprimer ici ou le modifier dans le fichier config.toml du Monitor.';

  @override
  String get pushJsonInvalid => 'n’est pas un JSON valide';

  @override
  String get dataRetention => 'Conservation des données';

  @override
  String get dataRetentionTip =>
      'Lorsque cette option est désactivée, le Monitor ne supprime aucune donnée et sa base de données continue de croître sans limite.';

  @override
  String get retentionMetrics => 'Conserver les métriques';

  @override
  String get retentionAlerts => 'Conserver les alertes';

  @override
  String get retentionCleanup => 'Exécuter le nettoyage toutes les';

  @override
  String get retentionMaxDbSize => 'Taille maximale de la base de données';

  @override
  String get corsOrigins => 'Origines autorisées par CORS';

  @override
  String get corsOriginsTip =>
      'Origines depuis lesquelles un panneau web peut appeler ce Monitor. Une valeur vide limite les appels à la même origine.';

  @override
  String get monitorNoRemoteAccess =>
      'Ce Monitor refuse tout ce qui dépasse la surveillance via HTTP non chiffré. Connectez-vous en HTTPS ou autorisez HTTP à la fois sur le Monitor et dans cette app.';

  @override
  String get monitorAgentTooOld =>
      'Ce Monitor est plus ancien que ce que prend en charge cette version de ServerBox. Mettez à jour le Monitor sur le serveur.';

  @override
  String get monitorClientTooOld =>
      'Ce Monitor ne prend plus en charge cette version de ServerBox. Mettez à jour l\'application.';

  @override
  String get alerts => 'Alertes';

  @override
  String get online => 'en ligne';

  @override
  String get densityCards => 'Cartes';

  @override
  String get densityRows => 'Lignes';

  @override
  String get densityGrid => 'Grille';

  @override
  String get statusLayoutStyle => 'Style de mise en page';

  @override
  String get layoutStyleBento => 'Bento';

  @override
  String get layoutStyleCrisp => 'Crisp';

  @override
  String get connect => 'Connecter';

  @override
  String get disconnect => 'Déconnecter';

  @override
  String get searchServerTip =>
      'Recherche les noms et les adresses — les deux informations demandées en premier par l’éditeur.';

  @override
  String get addServerTip =>
      'Remplissez-en un, scannez un QR code ou importez un fichier partagé par quelqu’un.';

  @override
  String get move => 'Déplacer';

  @override
  String get moveToTop => 'Déplacer en haut';

  @override
  String get moveToBottom => 'Déplacer en bas';

  @override
  String get groupByTag => 'Grouper par tag';

  @override
  String get connecting => 'Connexion…';

  @override
  String get authShort => 'Authent.';

  @override
  String get remoteDesktopFitToWindow => 'Ajuster à la fenêtre';

  @override
  String get remoteDesktopActualSize => 'Taille réelle';

  @override
  String get remoteDesktopZoom => 'Agrandissement';

  @override
  String get remoteDesktopViewOnly => 'Lecture seule';

  @override
  String get remoteDesktopDisableViewOnly => 'Désactiver la lecture seule';

  @override
  String get remoteDesktopSendClipboardText =>
      'Envoyer le texte du presse-papiers';

  @override
  String get remoteDesktopShowKeyboard => 'Afficher le clavier';

  @override
  String get remoteDesktopMoreControls => 'Plus de commandes';

  @override
  String get remoteDesktopUseDirectPointer => 'Utiliser le pointeur direct';

  @override
  String get remoteDesktopUseTouchpadPointer =>
      'Utiliser le pointeur du pavé tactile';

  @override
  String get remoteDesktopSendCtrlAltDelete => 'Envoyer Ctrl+Alt+Suppr';

  @override
  String get remoteDesktopReconnect => 'Reconnecter';

  @override
  String get remoteDesktopFullScreen => 'Plein écran';

  @override
  String get remoteDesktopExitFullScreen => 'Quitter le plein écran';

  @override
  String get remoteDesktopCloseSession => 'Fermer la session';

  @override
  String get remoteDesktopConnected => 'Connecté';

  @override
  String get remoteDesktopConnecting => 'Connexion en cours';

  @override
  String get remoteDesktopReconnecting => 'Reconnexion en cours';

  @override
  String get remoteDesktopDisconnected => 'Déconnecté';

  @override
  String get remoteDesktopGuideTouch => 'Pavé tactile';

  @override
  String get remoteDesktopGuideTouchTip =>
      'Un doigt déplace le pointeur comme un pavé tactile, et un appui clique. Appuyez avec deux doigts pour un clic droit, glissez avec deux doigts pour défiler et pincez pour zoomer. Appuyez deux fois et gardez le doigt posé pour faire glisser.';

  @override
  String get remoteDesktopGuideKeyboardTip =>
      'Ouvre le clavier à l\'écran. Ce que vous tapez est envoyé au bureau à distance.';

  @override
  String get remoteDesktopGuideViewOnlyTip =>
      'Arrête d\'envoyer le pointeur et les touches, pour regarder sans cliquer par erreur.';

  @override
  String get remoteDesktopGuideMoreTip =>
      'Ctrl+Alt+Suppr, la reconnexion et les contrôles qui ne tiennent pas dans la barre sont ici. Le plein écran apparaît sur la barre lorsqu’il y a de la place.';

  @override
  String get remoteDesktopVncClipboardLatin1Only =>
      'Le presse-papiers VNC ne prend en charge que le texte Latin-1.';

  @override
  String get remoteDesktopAddProfile => 'Ajouter un profil';

  @override
  String get remoteDesktopNoProfiles => 'Aucun profil de bureau à distance';

  @override
  String get remoteDesktopAdd => 'Ajouter un bureau à distance';

  @override
  String get remoteDesktopEdit => 'Modifier le bureau à distance';

  @override
  String get remoteDesktopDomain => 'Domaine (facultatif)';

  @override
  String get remoteDesktopPassword => 'Mot de passe (facultatif)';

  @override
  String get remoteDesktopSavePassword => 'Enregistrer le mot de passe';

  @override
  String get remoteDesktopSavePasswordTip =>
      'Stocké dans la base chiffrée. Les sauvegardes incluent les mots de passe enregistrés et sont toujours chiffrées.';

  @override
  String get remoteDesktopShareSession => 'Partager la session';

  @override
  String get remoteDesktopProtocol => 'Protocole';

  @override
  String get remoteDesktopUniqueName =>
      'Les noms de profil doivent être uniques pour ce serveur.';

  @override
  String get remoteDesktopNameRequired => 'Saisissez un nom de profil.';

  @override
  String get remoteDesktopHostRequired => 'Saisissez un hôte cible.';

  @override
  String get remoteDesktopPortRequired => 'Saisissez un port valide.';

  @override
  String get remoteDesktopUsernameRequired =>
      'Saisissez le nom d\'utilisateur RDP.';

  @override
  String get remoteDesktopNameInvalid =>
      'Le nom du profil peut comporter jusqu’à 64 caractères, sans saut de ligne.';

  @override
  String get remoteDesktopHostInvalid =>
      'L’hôte cible ne peut pas contenir d’espace ni de saut de ligne.';

  @override
  String get remoteDesktopProtocolInvalid => 'Protocole non pris en charge.';

  @override
  String get remoteDesktopCredentialInvalid =>
      'Le nom d’utilisateur et le domaine peuvent comporter jusqu’à 256 caractères, sans saut de ligne.';

  @override
  String get remoteDesktopVncPasswordHint =>
      'Le VNC classique utilise uniquement les 8 premiers caractères';

  @override
  String get remoteDesktopVncPasswordAscii =>
      'Les mots de passe VNC classiques ne peuvent contenir que des caractères ASCII.';

  @override
  String get remoteDesktopCertificateRequired =>
      'Confirmation du certificat requise';

  @override
  String get remoteDesktopWaiting => 'En attente du bureau…';

  @override
  String get remoteDesktopFailStandardRdpSecurityOnly =>
      'Le serveur ne propose que Standard RDP Security (RC4), qui n\'est pas pris en charge. Dans xrdp.ini, définissez security_layer=tls (ou negotiate) et assurez-vous que xrdp peut lire son certificat TLS.';

  @override
  String get remoteDesktopFailServerCertificateMissing =>
      'Le serveur n\'a pas de certificat TLS. Installez-en un sur le serveur ; pour xrdp, définissez certificate et key_file dans xrdp.ini.';

  @override
  String get remoteDesktopFailClientCertificateRequired =>
      'Le serveur exige un certificat client (ouverture de session par carte à puce), qui n\'est pas pris en charge.';

  @override
  String get remoteDesktopFailWrongCredentials =>
      'Nom d\'utilisateur ou mot de passe incorrect.';

  @override
  String get remoteDesktopFailAccountLockedOut =>
      'Le compte est verrouillé. Réessayez plus tard ou demandez à un administrateur de le déverrouiller.';

  @override
  String get remoteDesktopFailAccountDisabled => 'Le compte est désactivé.';

  @override
  String get remoteDesktopFailAccountExpired => 'Le compte a expiré.';

  @override
  String get remoteDesktopFailPasswordExpired =>
      'Le mot de passe a expiré ou doit être changé. Changez-le d\'abord sur le serveur.';

  @override
  String get remoteDesktopFailLogonRestricted =>
      'Le compte ne peut pas ouvrir de session à cette heure ou depuis cet appareil, ou son mot de passe vide n\'est pas autorisé pour une connexion à distance.';

  @override
  String get remoteDesktopFailRemoteLogonDenied =>
      'Le compte n\'est pas autorisé à ouvrir une session via le Bureau à distance. Ajoutez-le au groupe Remote Desktop Users sur le serveur.';

  @override
  String get remoteDesktopFailFreshCredentialsRequired =>
      'Le serveur n\'accepte pas les identifiants enregistrés. Saisissez à nouveau le mot de passe.';

  @override
  String get remoteDesktopFailIdleTimeout =>
      'La session a été déconnectée après le délai d\'inactivité du serveur.';

  @override
  String get remoteDesktopFailSessionTimeLimit =>
      'La session a atteint la limite de temps du serveur.';

  @override
  String get remoteDesktopFailReplacedByOtherConnection =>
      'Une autre connexion a repris cette session.';

  @override
  String get remoteDesktopFailDisconnectedOnServer =>
      'La session a été déconnectée sur le serveur.';

  @override
  String get remoteDesktopFailLoggedOffByAdministrator =>
      'Un administrateur a fermé la session.';

  @override
  String get remoteDesktopFailLoggedOff => 'La session a été fermée.';

  @override
  String get remoteDesktopFailServerShutdown =>
      'Le serveur est en cours d\'arrêt.';

  @override
  String get remoteDesktopFailServerReboot => 'Le serveur redémarre.';

  @override
  String get remoteDesktopFailServerDeniedConnection =>
      'Le serveur a refusé la connexion.';

  @override
  String get remoteDesktopFailLicensingFailed =>
      'La gestion des licences Bureau à distance a échoué sur le serveur. Vérifiez son serveur de licences et ses licences d\'accès client (CAL).';

  @override
  String get remoteDesktopFailVncSecurityUnsupported =>
      'Le serveur VNC ne propose aucun type de sécurité pris en charge ; seuls le mot de passe VNC ou aucun sont pris en charge. Pour TigerVNC, définissez SecurityTypes=VncAuth.';

  @override
  String get remoteDesktopFailPasswordRequired =>
      'Le serveur VNC exige un mot de passe.';

  @override
  String get tcpTargetUnreachable =>
      'Le serveur n\'a pas pu se connecter à cette adresse. Vérifiez que le service est démarré et écoute sur ce port.';

  @override
  String get sshTcpForwardingProhibited =>
      'Le serveur SSH a refusé de transférer cette connexion. Vérifiez AllowTcpForwarding et PermitOpen dans son sshd_config, ainsi que toute option no-port-forwarding ou permitopen sur la clé dans authorized_keys.';

  @override
  String get monitorRelayForbidden =>
      'Le Monitor a refusé cette connexion : son mot de passe a changé ou il n’accepte pas les connexions via HTTP non chiffré. Reconnectez-vous ou utilisez HTTPS.';

  @override
  String get remoteDesktopCertificateChanged =>
      'Le certificat du bureau à distance a changé';

  @override
  String get remoteDesktopTrustCertificate => 'Faire confiance au certificat ?';

  @override
  String get remoteDesktopCertificateChangedTip =>
      'L\'empreinte du certificat ne correspond plus à la valeur enregistrée. Vérifiez la nouvelle empreinte avant de remplacer la confiance.';

  @override
  String get remoteDesktopCertificateUnverifiedTip =>
      'Le système n\'a pas pu vérifier ce certificat. Vérifiez son empreinte SHA-256 avant de continuer.';

  @override
  String get remoteDesktopReplaceTrust => 'Remplacer la confiance';

  @override
  String get remoteDesktopTrustReconnect => 'Faire confiance et reconnecter';

  @override
  String get certTrust => 'Faire confiance';

  @override
  String remoteDesktopDeleteProfile(String name) {
    return 'Supprimer le profil de bureau à distance « $name » ?';
  }

  @override
  String remoteDesktopReconnectAttempt(int attempt) {
    return 'Reconnexion ($attempt/3)…';
  }

  @override
  String remoteDesktopPreviousCertificate(String fingerprint) {
    return 'Approuvé précédemment\n$fingerprint';
  }

  @override
  String remoteDesktopCertificateSubject(String subject) {
    return 'Sujet : $subject';
  }

  @override
  String remoteDesktopCertificateIssuer(String issuer) {
    return 'Émetteur : $issuer';
  }

  @override
  String remoteDesktopCertificateValidity(String start, String end) {
    return 'Valide : $start – $end';
  }

  @override
  String get pveAuthToken => 'Jeton d\'API';

  @override
  String get pveVersionLow =>
      'Cette fonctionnalité est actuellement en phase de test et n\'a été testée que sur PVE 8+. Veuillez l\'utiliser avec prudence.';

  @override
  String get pveTokenId => 'ID du jeton';

  @override
  String get pveTokenSecret => 'Secret du jeton';

  @override
  String get pveTokenTip =>
      'Créez-le dans PVE sous Centre de données → Permissions → API Tokens. Il lui faut VM.Audit, VM.PowerMgmt, VM.Console, VM.Snapshot, VM.Snapshot.Rollback, Datastore.Audit et Sys.Audit sur les chemins à afficher ; avec la séparation des privilèges activée, accordez-les au jeton lui-même.';

  @override
  String pveTokenNoPrivileges(String account, String command) {
    return 'Le jeton $account ne peut rien voir sur cet hôte. Un jeton avec séparation des privilèges n\'a pas les droits de son utilisateur ; accordez-lui-en sur l\'hôte PVE :\n$command\nou décochez « Privilege Separation » pour ce jeton.';
  }

  @override
  String pveUserNoPrivileges(String account, String command) {
    return '$account ne peut rien voir sur cet hôte. Accordez-lui des droits sur l\'hôte PVE :\n$command';
  }

  @override
  String get pveTokenIdInvalid =>
      'L\'ID du jeton doit avoir la forme user@realm!tokenid';

  @override
  String get pvePasswordAuthTip =>
      'Se connecte en tant qu\'utilisateur SSH dans le realm PAM, avec le mot de passe SSH, ou avec le mot de passe PVE ci-dessous lorsque SSH utilise une clé. Un code à deux facteurs est demandé si nécessaire.';

  @override
  String get pveCertUnpinned =>
      'Aucun confirmé pour l\'instant. Sauf s\'il est signé par une CA de confiance, la prochaine connexion affichera le certificat pour confirmation.';

  @override
  String get pveCertForget => 'Oublier le certificat';

  @override
  String get pveCertForgetTip =>
      'La prochaine connexion affichera de nouveau le certificat PVE pour confirmation.';

  @override
  String get virtualization => 'Virtualisation';

  @override
  String get virtGuests => 'Machines virtuelles';

  @override
  String get virtHosts => 'Hôtes';

  @override
  String get virtCheckServer => 'Vérifier ce serveur';

  @override
  String get virtCheckAll => 'Vérifier tous les serveurs';

  @override
  String get virtProbeNotChecked => 'Pas encore vérifié';

  @override
  String get virtProbeAbsent => 'Pas un hôte';

  @override
  String virtProbeContainer(String kind) {
    return 'Conteneur $kind';
  }

  @override
  String get virtProbeContainerTip =>
      'Ce serveur tourne dans un conteneur : c\'est un invité, pas un hôte. Il se gère depuis l\'hôte qui l\'exécute.';

  @override
  String get virtProbePve => 'PVE, non configuré';

  @override
  String virtPveSetupTip(String version) {
    return '$version tourne sur ce serveur. Renseignez son accès API dans les réglages du serveur (un jeton API est recommandé) pour gérer ici ses machines virtuelles et conteneurs.';
  }

  @override
  String get virtNoHosts => 'Aucun hôte de virtualisation';

  @override
  String get virtNoHostsTip =>
      'Un serveur sous Proxmox VE dont l\'accès API est renseigné est un hôte, tout comme un serveur où virsh répond. Les autres serveurs peuvent être vérifiés depuis le sélecteur d\'hôtes.';

  @override
  String get virtNoGuests => 'Aucune machine virtuelle ni conteneur';

  @override
  String get virtPaused => 'En pause';

  @override
  String get virtStarting => 'Démarrage…';

  @override
  String get virtStopping => 'Arrêt…';

  @override
  String get virtRebooting => 'Redémarrage…';

  @override
  String get virtMigrating => 'Migration…';

  @override
  String get virtBackingUp => 'Sauvegarde…';

  @override
  String get virtResume => 'Reprendre';

  @override
  String get virtOverview => 'Aperçu';

  @override
  String get virtConsole => 'Console';

  @override
  String get virtConsoleNone =>
      'Aucune console n\'est configurée pour cet invité';

  @override
  String get virtConsoleGraphical => 'Graphique';

  @override
  String get virtVncPasswordNeeded => 'Cet affichage demande un mot de passe';

  @override
  String get virtConsoleSerialTip =>
      'Ouvre la console série de l\'invité avec virsh sur l\'hôte. Déconnecter, ou Ctrl+], revient au shell de l\'hôte.';

  @override
  String virtConsoleVia(String transport) {
    return 'via $transport';
  }

  @override
  String get virtConsoleEnterTip => 'Aucune sortie ? Appuyez sur Entrée';

  @override
  String virtConsoleAutoEnter(int seconds) {
    String _temp0 = intl.Intl.pluralLogic(
      seconds,
      locale: localeName,
      other: '$seconds secondes',
      one: '1 seconde',
    );
    return 'Appui sur Entrée dans $_temp0 pour afficher l\'invite';
  }

  @override
  String get virtConsoleEnterNow => 'Maintenant';

  @override
  String get virtOffTip =>
      'Démarrez-la pour voir ici le processeur, la mémoire, le disque et le réseau en direct.';

  @override
  String get virtAllocated => 'Alloué';

  @override
  String virtRunningCount(int running, int total) {
    return '$running en cours · $total au total';
  }

  @override
  String get virtTemplate => 'Modèle';

  @override
  String get virtAutostart => 'Démarre avec l\'hôte';

  @override
  String get virtErrUnreachable => 'Impossible de joindre cet hôte';

  @override
  String get virtErrNotConfigured =>
      'Les réglages PVE de ce serveur sont incomplets';

  @override
  String get virtErrNotConfiguredTip =>
      'Vérifiez l\'adresse, ainsi que le mot de passe ou le jeton d\'API, dans les réglages du serveur.';

  @override
  String get virtErrAuthFailed => 'L\'hôte a refusé la connexion';

  @override
  String get virtErrCertUnconfirmed => 'Confirmez le certificat de l\'hôte';

  @override
  String get virtErrCertChanged => 'Le certificat de l\'hôte a changé';

  @override
  String get virtErrRelayNotGranted =>
      'Le Monitor n’ouvre pas de connexions TCP depuis le serveur via cette liaison.';

  @override
  String get virtErrExecNotGranted => 'Le Monitor n\'exécute pas de commandes';

  @override
  String get virtErrNotInstalled => 'virsh n\'est pas installé sur ce serveur';

  @override
  String get virtErrServerRemoved => 'Ce serveur n\'existe plus';

  @override
  String get virtErrSudoRequired =>
      'sudo a besoin d\'un mot de passe pour accéder à libvirt';

  @override
  String get virtErrSudoRejected => 'sudo a refusé le mot de passe';

  @override
  String get virtErrInvalidResponse =>
      'L\'hôte a répondu sous une forme inattendue';

  @override
  String get virtErrActionFailed => 'L\'hôte a refusé l\'action';

  @override
  String get remoteSessionIdleTimeout => 'Fermer après l\'avoir quittée';

  @override
  String get remoteSessionIdleTimeoutTip =>
      'Durée pendant laquelle un bureau à distance ou la console d’une VM reste connecté après que vous l’avez quitté. Avant la fermeture, un avertissement vous laisse 10 secondes pour garder la connexion ouverte.';

  @override
  String get remoteSessionKeepAlive => 'Garder';

  @override
  String get remoteSessionClosedAway => 'Fermé pour inactivité';

  @override
  String remoteSessionClosingIn(int seconds) {
    return 'Fermeture dans $seconds s';
  }

  @override
  String get virtSnapshots => 'Instantanés';

  @override
  String get virtSnapshotCreate => 'Prendre un instantané';

  @override
  String get virtSnapshotNone => 'Aucun instantané pour l\'instant';

  @override
  String get virtSnapshotWithMemory => 'Disques et mémoire';

  @override
  String get virtSnapshotDiskOnly => 'Disques uniquement';

  @override
  String get virtSnapshotParent => 'Parent';

  @override
  String get virtSnapshotRevert => 'Restaurer';

  @override
  String get virtSnapshotMemory => 'Inclure la mémoire';

  @override
  String get virtSnapshotMemoryTip =>
      'La restauration reprend l\'invité à cet instant.';

  @override
  String get virtSnapshotMemoryAlways =>
      'Ici, l\'instantané d\'un invité en cours d\'exécution inclut toujours sa mémoire.';

  @override
  String get virtSnapshotMemoryOff =>
      'L\'invité n\'est pas en cours d\'exécution : seuls ses disques sont enregistrés.';

  @override
  String get virtSnapshotNameInvalid =>
      'Une lettre d\'abord, puis lettres, chiffres, - ou _ ; 2 à 40 caractères.';

  @override
  String get virtSnapshotNameTaken => 'Un instantané porte déjà ce nom.';

  @override
  String get virtSnapshotRevertTip =>
      'La restauration annule toutes les modifications faites depuis l\'instantané.';

  @override
  String virtSnapshotRevertAsk(String guest, String snapshot) {
    return 'Restaurer $guest à $snapshot ? Toutes les modifications depuis seront perdues.';
  }

  @override
  String virtSnapshotRevertStops(String guest) {
    return 'Cet instantané n\'a pas de mémoire : $guest sera arrêté.';
  }

  @override
  String get virtSnapshotStartAfter => 'Le démarrer ensuite';

  @override
  String get virtVolumes => 'Volumes';

  @override
  String get virtNoPools => 'Aucun pool de stockage';

  @override
  String get virtNoNetworks => 'Aucun réseau';

  @override
  String get virtPoolInactive =>
      'Le pool n\'est pas actif : ses volumes ne peuvent pas être listés.';

  @override
  String get virtShared => 'Partagé entre les nœuds';

  @override
  String get virtBackingFile => 'Fichier de base';

  @override
  String get virtNetIsolated => 'Isolé';

  @override
  String get virtNetBridged => 'Pont';

  @override
  String get virtNetRouted => 'Routé';

  @override
  String get virtBridge => 'Pont';

  @override
  String get virtPorts => 'Ports';

  @override
  String get virtAttachedGuests => 'Invités connectés';

  @override
  String get virtNoAttachedGuests => 'Aucun invité connecté';

  @override
  String get virtCreateVm => 'Nouvelle machine virtuelle';

  @override
  String get virtCreateLxc => 'Nouveau conteneur';

  @override
  String get virtCreateGuest =>
      'Nouvelle machine virtuelle ou nouveau conteneur';

  @override
  String get virtKindVm => 'Machine virtuelle';

  @override
  String get virtKindLxc => 'Conteneur';

  @override
  String get virtHostname => 'Nom d\'hôte';

  @override
  String get virtInstallMedia => 'Support d\'installation';

  @override
  String get virtNoIsos => 'Aucune image ISO sur cet hôte';

  @override
  String get virtNoTemplates =>
      'Aucun modèle de conteneur sur cet hôte. Les modèles CT d\'un stockage dans PVE permettent d\'en télécharger un.';

  @override
  String get virtNoDiskStorage =>
      'Aucun stockage de cet hôte n\'accepte un nouveau disque';

  @override
  String get virtStartAfterCreate => 'Le démarrer une fois créé';

  @override
  String get virtUnprivileged => 'Conteneur non privilégié';

  @override
  String get virtUnprivilegedTip =>
      'Son root est un utilisateur ordinaire sur l\'hôte.';

  @override
  String get virtSshKeys => 'Clés publiques SSH';

  @override
  String get virtCredentialsTip =>
      'Un mot de passe root, des clés SSH, ou les deux.';

  @override
  String virtCreated(String name) {
    return '$name créé';
  }

  @override
  String virtCreatedNotStarted(String name) {
    return '$name a été créé mais n\'a pas démarré';
  }

  @override
  String get virtErrExists => 'Un invité ou un disque de ce nom existe déjà';

  @override
  String get virtCreateNameInvalidLibvirt =>
      'Lettres, chiffres, ., _ et -, commençant par une lettre ou un chiffre ; 63 caractères au plus.';

  @override
  String get virtCreateNameInvalidPve =>
      'Lettres, chiffres et -, en parties séparées par des points ; 63 caractères au plus.';

  @override
  String get virtCreateNameTaken => 'Un invité de ce nom existe.';

  @override
  String get virtCreateVmidTaken => 'Ce VMID est pris.';

  @override
  String get virtCreateCoresInvalid =>
      'Plus de cœurs que cet hôte n\'en permet.';

  @override
  String get virtCreateMemoryInvalid =>
      'La mémoire disponible est insuffisante.';

  @override
  String get virtCreateStorageMissing => 'Choisissez où stocker le disque.';

  @override
  String get virtCreateDiskInvalid => 'De 1 Gio à 64 Tio.';

  @override
  String get virtCreateTemplateMissing => 'Choisissez un modèle.';

  @override
  String get virtCreateCredentialsMissing =>
      'Définissez un mot de passe root ou une clé publique SSH.';

  @override
  String virtCreatePasswordShort(int min) {
    return 'Au moins $min caractères.';
  }

  @override
  String get virtCreateSshKeysInvalid => 'Une clé publique OpenSSH par ligne.';

  @override
  String get virtDeleteDisks => 'Supprimer aussi ses disques';

  @override
  String get virtDeleteDisksPve =>
      'Ses disques sont supprimés avec lui ; le support d\'installation est conservé.';

  @override
  String virtDeleted(String name) {
    return '$name supprimé';
  }

  @override
  String get pveTokenTipCreate =>
      'Créer et supprimer des invités demande aussi VM.Allocate, VM.Config.*, Datastore.AllocateSpace et SDN.Use.';

  @override
  String get pveTokenTipHardware =>
      'Modifier le matériel requiert VM.Config.CPU, VM.Config.Memory, VM.Config.Disk, VM.Config.CDROM, VM.Config.Network et VM.Config.Options ; les nouveaux disques et interfaces requièrent aussi Datastore.AllocateSpace et SDN.Use. La carte graphique et les périphériques USB et PCI demandent aussi VM.Config.HWType ; un périphérique transmis par un mappage de ressources demande Mapping.Use sur celui-ci, et Mapping.Audit pour lister les mappages.';

  @override
  String get pveTokenTipBackup =>
      'Le clonage nécessite VM.Clone, la sauvegarde et la restauration VM.Backup, et la conversion en modèle VM.Allocate ; les tâches de sauvegarde nécessitent aussi Sys.Audit pour les lire et Sys.Modify sur / pour les créer, modifier et supprimer, avec Datastore.AllocateSpace là où va la copie ou la sauvegarde.';

  @override
  String get virtErrConflict => 'Modifié ailleurs';

  @override
  String get virtErrConflictTip =>
      'Quelqu\'un a modifié cette configuration après sa lecture ici, donc rien n\'a été changé. Elle a été relue : refaites la modification si elle s\'applique encore.';

  @override
  String get virtHardware => 'Matériel';

  @override
  String get virtHwAddDisk => 'Ajouter un disque';

  @override
  String get virtHwAddMount => 'Ajouter un point de montage';

  @override
  String get virtHwAddNic => 'Ajouter une interface réseau';

  @override
  String get virtHwAppliesOnRestart =>
      'Enregistré. Effectif au prochain démarrage.';

  @override
  String get virtHwAutostart => 'Démarrer avec l\'hôte';

  @override
  String get virtHwAutostartPve => 'onboot · démarrés dans l\'ordre des VMID';

  @override
  String get virtHwBalloonLibvirt => 'Mémoire actuelle';

  @override
  String get virtHwBalloonNote =>
      'Permet à l\'hôte de reprendre la mémoire inutilisée de l\'invité quand elle manque';

  @override
  String get virtHwBoot => 'Démarrage';

  @override
  String get virtHwBootOrder => 'Ordre de démarrage';

  @override
  String get virtHwBootTip =>
      'Les flèches déplacent un périphérique ; un appui active ou non le démarrage dessus.';

  @override
  String get virtHwCdrom => 'CD-ROM';

  @override
  String get virtHwConfigFile => 'Fichier de configuration';

  @override
  String get virtHwCores => 'Cœurs';

  @override
  String get virtHwCpuTypeDefault => 'Par défaut';

  @override
  String get virtHwDeleteVolume => 'Supprimer aussi son volume';

  @override
  String get virtHwDetach => 'Détacher';

  @override
  String get virtHwDiskHotplug =>
      'Enfichable à chaud : ajout possible en marche';

  @override
  String get virtHwDisksLxc => 'Disque racine et points de montage';

  @override
  String get virtHwEject => 'Éjecter';

  @override
  String get virtHwEmpty => 'Aucun média';

  @override
  String get virtHwFirewall => 'Pare-feu';

  @override
  String virtHwFree(String size) {
    return '$size libres';
  }

  @override
  String get virtHwGrow => 'Agrandir';

  @override
  String get virtHwGrowNote => 'Les disques ne font que grandir.';

  @override
  String get virtHwGrowNoteRunning =>
      'Les disques ne font que grandir. Agrandi en marche, la partition doit être étendue dans l\'invité.';

  @override
  String get virtHwGuestUsed => 'Utilisée par l\'invité';

  @override
  String virtHwHostCpus(int threads, int allocated) {
    return 'Hôte $threads threads · $allocated attribués';
  }

  @override
  String virtHwHostMem(String total, String allocated) {
    return 'Hôte $total · $allocated attribués';
  }

  @override
  String get virtHwHotplugNow => 'Enfichable à chaud : effectif immédiatement.';

  @override
  String get virtHwIssueBootEmpty => 'Cochez au moins un périphérique';

  @override
  String virtHwIssueCpuCount(int max) {
    return 'Entre 1 et $max vCPU au total';
  }

  @override
  String get virtHwIssueCpuOnline => 'vCPU actifs : de 1 au total';

  @override
  String get virtHwIssueDiskShrink =>
      'Plus grand qu\'actuellement : les disques ne font que grandir';

  @override
  String get virtHwIssueDiskSize => 'De 1 à 65536 Gio';

  @override
  String virtHwIssueMemory(int min, int max) {
    return 'De $min à $max Mio';
  }

  @override
  String get virtHwIssueMemoryMin => 'Pas plus que la mémoire';

  @override
  String get virtHwIssueMountPoint => 'Un chemin absolu, comme /data';

  @override
  String get virtHwIssueStorageSpace => 'Plus que l\'espace libre du stockage';

  @override
  String get virtHwLater => 'Effectif au redémarrage';

  @override
  String get virtHwLess => 'Moins';

  @override
  String get virtHwLinkDown => 'Déconnectée';

  @override
  String get virtHwLinkNote =>
      'Coupé, l\'invité voit son câble débranché ; pas de redémarrage';

  @override
  String get virtHwLinkUp => 'Connectée';

  @override
  String get virtHwMac => 'Adresse MAC';

  @override
  String get virtHwModel => 'Modèle';

  @override
  String get virtHwMore => 'Plus';

  @override
  String get virtHwMountFromPool =>
      'Les points de montage sont alloués directement depuis un stockage';

  @override
  String get virtHwMountPoint => 'Point de montage';

  @override
  String get virtHwMoveDown => 'Descendre';

  @override
  String get virtHwMoveUp => 'Monter';

  @override
  String get virtHwNewDisk => 'Nouveau disque';

  @override
  String get virtHwNewMount => 'Nouveau point de montage';

  @override
  String get virtHwNewNic => 'Nouvelle interface réseau';

  @override
  String get virtHwNicHotplug =>
      'Les interfaces virtio sont enfichables à chaud';

  @override
  String get virtHwNics => 'Interfaces réseau';

  @override
  String get virtHwNoMedia => 'Aucun média';

  @override
  String get virtHwNoNetworks => 'Aucun réseau ni pont ici';

  @override
  String get virtHwNoStorage => 'Aucun stockage ici n\'accepte de disques';

  @override
  String get virtHwOnline => 'vCPU actifs';

  @override
  String get virtHwPendingBanner =>
      'Certaines modifications matérielles s\'appliquent au redémarrage';

  @override
  String get virtHwPickNet => 'Choisissez un réseau';

  @override
  String get virtHwPickPool => 'Choisissez un stockage et une taille';

  @override
  String get virtHwProcessor => 'Processeur';

  @override
  String get virtHwRemove => 'Retirer';

  @override
  String get virtHwRemoveCdrom => 'Retirer le CD-ROM';

  @override
  String virtHwRemoveDiskAsk(String disk, String guest) {
    return 'Retirer $disk de $guest ?';
  }

  @override
  String virtHwRemoveNicAsk(String nic, String guest) {
    return 'Retirer $nic de $guest ?';
  }

  @override
  String get virtHwResources => 'Ressources';

  @override
  String get virtHwRestartNow => 'Redémarrer maintenant';

  @override
  String get virtHwRevert => 'Annuler';

  @override
  String get virtHwRevertAll => 'Tout annuler';

  @override
  String get virtSetRenameStopped =>
      'Arrêtez l\'invité pour le renommer : libvirt ne renomme qu\'un invité à l\'arrêt.';

  @override
  String virtSetIssueDescription(int max) {
    return '$max octets (UTF-8) au plus, sans caractères de contrôle.';
  }

  @override
  String get virtSetManualStart => 'Démarré à la main';

  @override
  String get virtSetProtection => 'Protection';

  @override
  String get virtSetProtectionNote =>
      'Empêche de supprimer l\'invité et de modifier ses disques';

  @override
  String get virtSetIrreversible => 'Irréversible';

  @override
  String get virtSetDeleteStopFirst => 'Arrêtez-le avant de le supprimer.';

  @override
  String get virtSetDeleteProtected =>
      'La protection est active : désactivez-la d\'abord dans Général.';

  @override
  String get virtSetDeleteAgain => 'Appuyez à nouveau pour confirmer';

  @override
  String virtSetDeleteConfirm(String name) {
    return 'Supprimer $name';
  }

  @override
  String get virtSetDeleteVm => 'Supprimer la machine virtuelle';

  @override
  String get virtSetDeleteLxc => 'Supprimer le conteneur';

  @override
  String get virtHwSockets => 'Sockets';

  @override
  String get virtHwSource => 'Source';

  @override
  String get virtHwSwap => 'Mémoire d’échange';

  @override
  String get virtHwTopology => 'Sockets × cœurs';

  @override
  String virtHwTopologyValue(int sockets, int cores, int threads) {
    return '$sockets sockets × $cores cœurs × $threads threads';
  }

  @override
  String virtHwTotal(String size) {
    return '$size au total';
  }

  @override
  String get virtHwVolumeKept =>
      'La configuration du disque a été supprimée, mais la VM en cours d’exécution l’utilise encore ; le volume est donc conservé pour le moment. Il sera détaché au prochain démarrage de la VM.';

  @override
  String get virtHwBus => 'Bus';

  @override
  String get virtHwCache => 'Cache';

  @override
  String get virtHwBusStopped =>
      'Le bus ne change que lorsque l\'invité est arrêté.';

  @override
  String get virtHwMacGenerate => 'Générer';

  @override
  String get virtHwIssueMac =>
      'Doit être une adresse MAC unicast, par ex. 52:54:00:12:34:56';

  @override
  String get virtHwIssueStopFirst => 'Arrêtez d\'abord l\'invité';

  @override
  String get virtHwIssueStorageMissing => 'Choisissez d\'abord un stockage';

  @override
  String get virtHwIssueDevice => 'Choisissez d\'abord un périphérique';

  @override
  String get virtHwDevices => 'CD-ROM et passthrough';

  @override
  String get virtHwDevicesEmpty => 'Passthrough USB et PCI, CD-ROM, TPM';

  @override
  String get virtHwAddDevice => 'Ajouter un périphérique';

  @override
  String get virtHwNewDevice => 'Nouveau périphérique';

  @override
  String get virtHwUsbHotplug => 'Le passthrough USB est enfichable à chaud.';

  @override
  String get virtHwPci => 'Passthrough PCI';

  @override
  String get virtHwIommuOffTitle => 'L\'hôte n\'a pas d\'IOMMU';

  @override
  String get virtHwIommuOffBody =>
      'Activez d\'abord VT-d ou AMD-Vi dans le BIOS de l\'hôte et l\'IOMMU dans son noyau. D\'ici là, un invité doté d\'un périphérique PCI ne démarrera pas.';

  @override
  String get virtHwPciTitle => 'Nécessite l\'IOMMU sur l\'hôte';

  @override
  String get virtHwPciBody =>
      'Une fois transmis, l\'hôte ne peut plus utiliser le périphérique et l\'invité ne peut plus migrer à chaud.';

  @override
  String virtHwIommuGroup(int group) {
    return 'Groupe IOMMU $group';
  }

  @override
  String virtHwIommuShared(int count) {
    return '$count périphériques partagent son groupe IOMMU et sont transmis ensemble';
  }

  @override
  String get virtHwNoHostDevices =>
      'Aucun périphérique à transmettre sur cet hôte';

  @override
  String get virtHwMappingsOnly =>
      'Seuls les mappages de ressources sont utilisables ici : PVE ne laisse que root@pam, connecté avec son mot de passe, transmettre un périphérique brut. Créez des mappages sous Centre de données → Mappages de ressources.';

  @override
  String get virtHwTpmNote => 'Windows 11 exige TPM 2.0.';

  @override
  String get virtHwDisplay => 'Affichage';

  @override
  String get virtHwProtocol => 'Protocole';

  @override
  String get virtHwListen => 'Écoute';

  @override
  String get virtHwGpu => 'Carte graphique';

  @override
  String get virtHwListenAllTitle => 'La console est ouverte au réseau';

  @override
  String get virtHwListenAllBody =>
      'Écouter sur toutes les adresses permet à quiconque atteint l\'hôte d\'ouvrir la console. Gardez 127.0.0.1 et connectez-vous via un tunnel SSH.';

  @override
  String get virtHwFirmware => 'Micrologiciel';

  @override
  String get virtHwUefiSub =>
      'OVMF · compatible Secure Boot, exigé par Windows 11';

  @override
  String get virtHwBiosSub => 'SeaBIOS · anciens systèmes et disques MBR';

  @override
  String get virtHwSecureBootNote =>
      'Ne démarre que des noyaux et chargeurs signés';

  @override
  String get virtHwFirmwareWarnTitle =>
      'Ne changez pas le micrologiciel d\'un système installé';

  @override
  String get virtHwFirmwareWarnBody =>
      'Passer de UEFI à BIOS ou l\'inverse empêche un système installé de démarrer.';

  @override
  String get virtHwFirmwareStopped =>
      'Le micrologiciel ne change que lorsque l\'invité est arrêté.';

  @override
  String get virtHwSecureBootVars =>
      'Activer ou désactiver Secure Boot recrée les variables EFI ; les entrées de démarrage qui y sont enregistrées sont perdues.';

  @override
  String get virtHwEfiStorage => 'Où vont les variables EFI';

  @override
  String virtHwSwitchFirmwareAsk(String guest, String firmware) {
    return 'Passer $guest en $firmware ?';
  }

  @override
  String get virtCloneName => 'Nouveau nom';

  @override
  String get virtCloneFull => 'Clone complet';

  @override
  String get virtCloneCopyDisks => 'Copier le contenu des disques';

  @override
  String get virtCloneLinkedNote =>
      'Désactivé : un clone lié, qui dépend des disques du modèle';

  @override
  String get virtCloneFullOnly => 'Seul un modèle peut être cloné en clone lié';

  @override
  String get virtCloneEmptyNote =>
      'Désactivé : de nouveaux disques vides de même taille';

  @override
  String get virtCloneStopFirst => 'Éteignez-la avant de la cloner.';

  @override
  String get virtCloneFullShort => 'Complet';

  @override
  String get virtCloneLinkedShort => 'Lié';

  @override
  String get virtCloneEmptyShort => 'Disques vides';

  @override
  String get virtCloning => 'Clonage…';

  @override
  String virtCloned(String name) {
    return 'Cloné sous $name';
  }

  @override
  String get virtBackupPlan => 'Planification';

  @override
  String get virtBackupPlanWhere => 'Centre de données → Sauvegarde';

  @override
  String get virtBackupNoPlanShort => 'Aucune planification';

  @override
  String get virtBackupNoPlan =>
      'Aucune tâche de sauvegarde planifiée n\'inclut cet invité.';

  @override
  String get virtBackupKeep => 'Conservation';

  @override
  String get virtBackupJobDisabled => 'Cette tâche est désactivée.';

  @override
  String virtBackupCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count sauvegardes',
      one: '1 sauvegarde',
    );
    return '$_temp0';
  }

  @override
  String virtSnapshotCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count instantanés',
      one: '1 instantané',
    );
    return '$_temp0';
  }

  @override
  String get virtBackupNoStorage =>
      'Aucun stockage de ce nœud ne contient de sauvegardes.';

  @override
  String get virtBackupLiveTip =>
      'VM en cours d’exécution : sauvegarde en mode snapshot, sans interruption';

  @override
  String get virtBackupStoppedTip => 'Arrêté : sauvegardé tel quel';

  @override
  String get virtBackupNow => 'Sauvegarder maintenant';

  @override
  String get virtBackupNotes => 'Notes';

  @override
  String get virtBackupProtected =>
      'Protégée : elle ne peut pas être supprimée tant que la protection n\'est pas retirée dans PVE.';

  @override
  String virtBackupVerified(String state) {
    return 'Vérification : $state';
  }

  @override
  String get virtBackupRestoreOverwrites =>
      'La restauration écrase les disques actuels';

  @override
  String get virtBackupStopFirst => 'Éteignez-la avant de restaurer.';

  @override
  String get virtBackupRestoreAgain =>
      'Les disques et la configuration de l\'invité sont remplacés par ceux de la sauvegarde.';

  @override
  String get virtBackupDeleteConfirm => 'Supprimer la sauvegarde';

  @override
  String get virtBackupRestoreNew => 'Restaurer en nouveau';

  @override
  String get virtBackupRestoreConfirm => 'Restaurer par-dessus';

  @override
  String get virtBackupDone => 'Sauvegarde terminée';

  @override
  String get virtBackupDeleted => 'Sauvegarde supprimée';

  @override
  String virtBackupRestored(String time) {
    return 'Restauré depuis $time';
  }

  @override
  String pveNeedsPrivilege(
    String account,
    String privilege,
    String path,
    String command,
  ) {
    return '$account n\'a pas $privilege sur $path. Accordez-le sur l\'hôte PVE :\n$command';
  }

  @override
  String get virtCanDelete => 'Peut être supprimé';

  @override
  String get virtInUse => 'Utilisé';

  @override
  String get virtOps => 'Opérations';

  @override
  String get virtPool => 'Pool de stockage';

  @override
  String get virtPoolNew => 'Nouveau pool de stockage';

  @override
  String get virtStorageAdd => 'Ajouter un stockage';

  @override
  String virtPoolUsedPct(String pct) {
    return '$pct % utilisé';
  }

  @override
  String get virtPoolInUse =>
      'Une VM utilise un volume ici : le pool ne peut être ni arrêté ni supprimé.';

  @override
  String get virtPoolDelete => 'Supprimer le pool';

  @override
  String get virtStorageRemove => 'Retirer le stockage';

  @override
  String virtPoolDeleteAsk(String name) {
    return 'Supprimer le pool $name ? Sa définition disparaît ; ses volumes restent où ils sont.';
  }

  @override
  String virtStorageRemoveAsk(String name) {
    return 'Retirer le stockage $name de la configuration de PVE ? Son contenu est conservé.';
  }

  @override
  String virtPoolDeleteKeepsVolumes(int count) {
    return 'Ses $count volumes restent sur le disque.';
  }

  @override
  String get virtPoolDeleteStorage =>
      'Supprimer aussi son répertoire (seulement s\'il est vide)';

  @override
  String virtPoolStopAsk(String name) {
    return 'Arrêter le pool $name ? Ses volumes ne pourront être ni listés ni créés avant son redémarrage.';
  }

  @override
  String get virtStorageClusterWide =>
      'Cela s\'applique à chaque nœud du cluster qui a ce stockage.';

  @override
  String get virtStorageDisable => 'Désactiver';

  @override
  String get virtStorageEnable => 'Activer';

  @override
  String virtStorageDisableAsk(String name) {
    return 'Désactiver le stockage $name ? Les VM ayant des disques dessus ne démarreront pas avant sa réactivation.';
  }

  @override
  String get virtPoolLogicalNote =>
      'Un groupe de volumes existant est utilisé tel quel ; rien n\'est formaté.';

  @override
  String get virtPoolMountPoint => 'Point de montage';

  @override
  String get virtPoolSourceNfs => 'Source (hôte:/chemin)';

  @override
  String get virtPoolSourceVg => 'Groupe de volumes';

  @override
  String get virtPoolSourceThin => 'Groupe de volumes / thin pool';

  @override
  String get virtPoolSourceZfs => 'Pool ZFS';

  @override
  String get virtPoolTypeVg => 'Groupe de volumes LVM';

  @override
  String get virtResNameEmpty => 'Saisissez un nom';

  @override
  String get virtResNotFound => 'N’est plus sur cet hôte';

  @override
  String get virtResUnsupported => 'Cet hôte ne le permet pas';

  @override
  String get virtResNameInvalid =>
      'Nom refusé par cet hôte (lettres, chiffres, . _ -)';

  @override
  String get virtResSourceInvalid => 'Chemin ou source non valide';

  @override
  String get virtResTargetInvalid => 'Un chemin absolu';

  @override
  String get virtResCidrInvalid =>
      'Une adresse avec son préfixe, p. ex. 192.168.150.1/24';

  @override
  String get virtResDhcpInvalid =>
      'Deux adresses du réseau, dans l\'ordre, sans celle de l\'hôte';

  @override
  String get virtResSubnetTaken => 'Un autre réseau ici est sur ce sous-réseau';

  @override
  String get virtResBridgeInvalid => 'Pas un nom d\'interface';

  @override
  String get virtResFormat => 'Ce pool n\'accepte pas ce format';

  @override
  String get virtVolNew => 'Nouveau volume';

  @override
  String virtVolCount(int count) {
    return '$count volumes';
  }

  @override
  String get virtVolNone => 'Ce pool n\'a encore aucun volume.';

  @override
  String get virtVolEmptyAttach =>
      'Un nouveau volume peut être attaché plus tard à n\'importe quelle VM';

  @override
  String get virtVolEmptyUpload =>
      'Un ISO peut aussi être téléversé directement';

  @override
  String get virtVolPveName =>
      'PVE nomme un volume d\'après sa VM : vm-<VMID>-disk-<N>';

  @override
  String get virtVolUsers => 'Utilisé par';

  @override
  String get virtVolAllocated => 'Alloué';

  @override
  String get virtVolGrowFromGuest =>
      'Une VM l\'utilise : agrandissez-le depuis la vue Matériel de cette VM';

  @override
  String get virtVolInUse => 'Une VM utilise ce volume';

  @override
  String virtVolBackingOf(String names) {
    return 'Fichier de base de $names';
  }

  @override
  String get virtVolIsBase =>
      'D\'autres volumes reposent sur celui-ci ; le supprimer les casserait';

  @override
  String get virtVolAttach => 'Attacher à la VM';

  @override
  String get virtVolAttachNote =>
      'Attaché comme nouveau disque, sur le bus de son premier disque';

  @override
  String virtVolAttached(String name) {
    return 'Attaché à $name';
  }

  @override
  String get virtVolInsert => 'Insérer dans le CD-ROM';

  @override
  String virtVolInserted(String name) {
    return 'Inséré dans le lecteur CD-ROM de $name';
  }

  @override
  String virtVolNoCdrom(String name) {
    return '$name n\'a pas de lecteur CD-ROM';
  }

  @override
  String virtVolDeleteAsk(String name, String pool) {
    return 'Supprimer le volume $name de $pool ? Son contenu sera définitivement perdu.';
  }

  @override
  String get virtUploadIso => 'Téléverser un ISO';

  @override
  String virtUploadTo(String pool) {
    return 'Téléverser vers $pool';
  }

  @override
  String virtUploadDone(String name) {
    return '$name téléversé';
  }

  @override
  String get virtNetConfig => 'Configuration';

  @override
  String get virtNetConfigFile => 'Fichier de configuration';

  @override
  String get virtNetInternal => 'Interne';

  @override
  String get virtNetBridgePorts => 'Ports du pont';

  @override
  String get virtNetHostBridge => 'Pont de l\'hôte';

  @override
  String get virtNetPortsHint => 'eno2 ; vide pour un pont interne';

  @override
  String get virtNetDhcpRange => 'Plage DHCP';

  @override
  String get virtNetDhcpTip => 'dnsmasq attribue les adresses des VM';

  @override
  String get virtNetVlanTip =>
      'Les cartes réseau des VM peuvent porter une étiquette VLAN';

  @override
  String get virtNetNatTip => 'Via l\'hôte : les VM sortent, rien n\'entre';

  @override
  String get virtNetRoutedTip =>
      'Routé par l\'hôte sans NAT : le LAN a besoin d\'une route de retour';

  @override
  String get virtNetIsolatedTip =>
      'Seuls les VM et l\'hôte communiquent entre eux';

  @override
  String get virtNetBridgedTip =>
      'Les VM rejoignent un pont de l\'hôte, sur son réseau physique';

  @override
  String get virtNetNew => 'Nouveau réseau';

  @override
  String get virtNetNewBridge => 'Nouveau pont Linux';

  @override
  String get virtNetVirtual => 'Réseau virtuel';

  @override
  String get virtNetDelete => 'Supprimer le réseau';

  @override
  String virtNetDeleteAsk(String name) {
    return 'Supprimer le réseau $name ? Il est arrêté et sa définition supprimée.';
  }

  @override
  String virtNetDeleteAskPve(String name, String node) {
    return 'Retirer le pont $name de $node ? Il quitte maintenant la configuration en attente, et l\'hôte une fois celle-ci appliquée.';
  }

  @override
  String virtNetInUse(int count) {
    return 'VM dessus : $count. Impossible de le supprimer.';
  }

  @override
  String virtNetStopAsk(String name, int count) {
    return 'Arrêter $name ? Les $count VM dessus perdent le réseau jusqu\'à son redémarrage.';
  }

  @override
  String get virtNetInactivePve =>
      'Inactif : un nouveau pont attend dans la configuration en attente jusqu\'à son application.';

  @override
  String get virtNetPveApplyNote =>
      'Enregistré comme modification en attente : effectif à l\'application de la configuration (ifreload -a).';

  @override
  String get virtNetPendingSaved =>
      'Enregistré en attente : appliquez la configuration pour que cela prenne effet';

  @override
  String virtNetPendingTitle(String node) {
    return 'Modifications réseau en attente sur $node';
  }

  @override
  String get virtNetPendingTip =>
      'PVE garde les modifications réseau dans interfaces.new jusqu\'à leur application.';

  @override
  String get virtNetPendingShow => 'Voir les modifications';

  @override
  String get virtNetApply => 'Appliquer la configuration';

  @override
  String virtNetApplyAsk(String node) {
    return 'Appliquer la configuration réseau en attente sur $node ? PVE recharge le réseau de l\'hôte (ifreload -a) : une erreur peut couper l\'hôte.';
  }

  @override
  String virtNetRevertAsk(String node) {
    return 'Abandonner la configuration réseau en attente sur $node ?';
  }

  @override
  String get pveTokenTipStorage =>
      'Gérer le stockage nécessite Datastore.Allocate sur /storage (ajout, désactivation, retrait), Datastore.AllocateSpace (volumes) et Datastore.AllocateTemplate (téléversements) ; les ponts Linux et l\'application de la configuration réseau nécessitent Sys.Modify sur le nœud.';

  @override
  String get virtCreateUnnamed => 'Sans nom';

  @override
  String get virtCreateNotChosen => 'Non choisi';

  @override
  String get virtCreateKindVmSub => 'qm · une machine virtuelle KVM complète';

  @override
  String get virtCreateKindLxcSub =>
      'pct · partage le noyau de l\'hôte, plus léger';

  @override
  String get virtCloudImage => 'Image cloud';

  @override
  String get virtCloudImageTip =>
      'Il s’agit d’une image disque avec un système déjà installé. Lors de la création de la VM, elle est copiée puis agrandie à la taille indiquée dans « Stockage » ; cloud-init la configure au premier démarrage. L’image d’origine reste inchangée.';

  @override
  String get virtNoCloudImagesLibvirt =>
      'Aucune image cloud disponible. Placez une image qcow2 ou raw dans un pool de stockage (vous pouvez l’envoyer depuis « Stockage ») et vérifiez qu’aucune VM ne l’utilise.';

  @override
  String get virtNoCloudImagesPve =>
      'Aucune image cloud disponible. Envoyez une image qcow2, raw ou vmdk vers un stockage prenant en charge le type de contenu « Import » (PVE 8.2 ou ultérieur requis).';

  @override
  String get virtCreateWindowsTitle => 'Windows 11 exige UEFI et TPM 2.0';

  @override
  String get virtCreateWindowsBody =>
      'Choisissez UEFI et activez le TPM ci-dessus.';

  @override
  String get virtCreateWindowsNoTpm =>
      'Cet hôte n\'a pas de TPM logiciel (swtpm) : installez-le pour en donner un à la VM.';

  @override
  String virtCreateImageSize(String size) {
    return 'L\'image fait $size : le disque doit être au moins aussi grand.';
  }

  @override
  String get virtCreateImageMissing => 'Choisissez une image cloud.';

  @override
  String get virtCreateIncomplete =>
      'Complétez d’abord tous les champs marqués en orange.';

  @override
  String virtCreateOn(String host) {
    return 'Créé sur $host';
  }

  @override
  String get virtCiTip =>
      'Créez un compte avec les droits sudo, accessible par mot de passe, clé SSH ou les deux.';

  @override
  String get virtCiUserInvalid =>
      'Minuscules, chiffres, _ et -, commençant par une lettre ou _';

  @override
  String get virtCiCredentialsMissing =>
      'Définissez un mot de passe ou une clé SSH.';

  @override
  String get virtCiHostnamePve => 'Le nom d\'hôte est le nom de la VM.';

  @override
  String get virtCiStatic => 'Statique';

  @override
  String get virtCiAddressInvalid =>
      'Une adresse IPv4 avec son préfixe, comme 10.0.0.5/24';

  @override
  String get virtCiGatewayInvalid => 'Une adresse IPv4, comme 10.0.0.1';

  @override
  String get virtCiDnsFromDhcp => 'Vide : depuis DHCP';

  @override
  String get virtCiDnsInvalid =>
      'Adresses IP, séparées par des espaces ou des virgules';

  @override
  String get virtCiSearch => 'Domaine de recherche';

  @override
  String get virtCiSeedNote =>
      'Les réglages sont écrits dans un petit fichier ISO à côté du disque, monté comme CD-ROM et supprimé avec la VM. Seul le hachage du mot de passe est conservé.';

  @override
  String get virtCiNoToolTitle =>
      'Aucun outil sur l\'hôte pour créer les données cloud-init';

  @override
  String virtCiNoToolBody(String tools) {
    return 'Installez l’un des outils suivants sur l’hôte : $tools. Sans cloud-init, l’image démarre sans compte permettant de se connecter.';
  }

  @override
  String get virtHwCloudInitNote =>
      'Ce que cloud-init lit au premier démarrage. Pas un support d\'installation : rien à insérer ici.';

  @override
  String get virtHwCdromLater =>
      'Tant qu\'elle tourne, le lecteur est ajouté au prochain démarrage (SATA et IDE n\'en acceptent pas à chaud).';

  @override
  String virtCreateDiskKept(String size) {
    return 'Le disque est resté à $size, la taille de l\'image elle-même, plus que demandé : un disque n\'est jamais réduit sous le système qu\'il contient.';
  }

  @override
  String get virtCiEditTip =>
      'Configurez les paramètres cloud-init de cette VM : un compte avec sudo, le mode de connexion, le nom d’hôte et l’adresse.';

  @override
  String get virtCiForeignTitle =>
      'Ce seed contient plus que ce que cette app écrit';

  @override
  String get virtCiForeignBody =>
      'Les réglages écrits par d’autres outils (paquets, commandes, autres comptes) ne sont pas affichés ici. En enregistrant, le seed sera remplacé par les réglages affichés sur cette page.';

  @override
  String get virtCiPasswordKept => 'Défini. Laisser vide pour le garder';

  @override
  String get virtCiRemovePassword => 'Supprimer le mot de passe';

  @override
  String get virtCiRemovePasswordNote => 'Connexion par clé SSH uniquement';

  @override
  String get virtCiKeysAdded =>
      'Les clés sont ajoutées au compte. Une clé retirée ici reste sur le système et doit en être supprimée séparément. Changer le nom d’utilisateur crée un nouveau compte et conserve l’ancien.';

  @override
  String get virtCiEffectTitle => 'Prend effet au prochain démarrage';

  @override
  String get virtCiEffectLibvirt =>
      'Enregistrer écrit un nouveau seed avec un nouvel ID d\'instance.';

  @override
  String get virtCiEffectPve =>
      'PVE réécrit immédiatement son lecteur cloud-init. L’ID d’instance est généré à partir de ces réglages ; toute modification en crée donc un nouveau.';

  @override
  String get virtCiNewInstance =>
      'Au prochain démarrage, cloud-init traite le système comme une nouvelle instance : il redéfinit le nom d\'hôte, crée le compte s\'il manque, définit son mot de passe, ajoute les clés et réécrit la configuration réseau. Il crée aussi de nouvelles clés d\'hôte SSH : les clients SSH signaleront que la clé d\'hôte a changé. Rien ne change avant ce démarrage.';

  @override
  String get virtCiSaved => 'Enregistré. Prend effet au prochain démarrage.';

  @override
  String get virtSnapshotExternal => 'Disques seuls à chaud';

  @override
  String get virtSnapshotExternalTip =>
      'La VM continue de fonctionner. Une surcouche qcow2 est créée pour chaque disque dans le pool choisi, et la VM continue d’utiliser cette chaîne de snapshots.';

  @override
  String get virtSnapshotFormInternal => 'Interne (dans l\'image)';

  @override
  String get virtSnapshotOverlayPool => 'Pool de surcouches';

  @override
  String get virtSnapshotOverlayBeside => 'À côté de chaque disque';

  @override
  String get virtSnapshotExternalNoMemory =>
      'Un instantané externe ne contient jamais la mémoire : l\'invité n\'est pas arrêté.';

  @override
  String get virtSnapshotChain => 'Chaîne de disques';

  @override
  String virtSnapshotChainDepth(String count) {
    return '$count couches';
  }

  @override
  String get virtSnapshotChainFile => 'Fichier';

  @override
  String get virtSnapshotChainActive => 'Utilisé actuellement';

  @override
  String get virtSnapshotChainBase => 'Image de base';

  @override
  String get virtSnapshotNoSupport =>
      'Le stockage de l\'invité ne prend pas en charge les instantanés ; aucun ne peut être créé.';

  @override
  String get virtSnapshotRevertChain =>
      'Restaurer un snapshot dans une chaîne fusionne la surcouche active avec l’image et rend inutilisables les snapshots suivants. Seul le snapshot le plus récent peut être restauré.';

  @override
  String get virtSnapshotRevertHasChildren =>
      'Refusé tant qu’un instantané ultérieur repose sur celui-ci.';

  @override
  String get virtSnapshotDiff => 'Différences avec maintenant';

  @override
  String get virtSnapshotDiffNone =>
      'La configuration n\'a pas changé depuis cet instantané.';

  @override
  String get virtSnapshotDiffShow => 'Comparer avec maintenant';

  @override
  String get virtSnapshotDiffGroupCpu => 'Processeur';

  @override
  String get virtSnapshotDiffGroupMemory => 'Mémoire';

  @override
  String get virtSnapshotDiffGroupDisks => 'Disques';

  @override
  String get virtSnapshotDiffGroupNic => 'Interfaces';

  @override
  String get virtSnapshotDiffGroupFirmware => 'Micrologiciel';

  @override
  String get virtSnapshotDiffGroupBoot => 'Démarrage';

  @override
  String get virtSnapshotDiffGroupOther => 'Autre';

  @override
  String virtSnapshotDiffValue(String after, String before) {
    return '$before → $after';
  }

  @override
  String get virtSnapshotDiffRemoved => 'supprimé';

  @override
  String get virtSnapshotDiffAdded => 'ajouté';

  @override
  String virtSnapshotDiffAsk(String snapshot) {
    return 'Ce qui change en revenant à $snapshot :';
  }

  @override
  String virtSnapshotDiffHost(String error) {
    return 'L\'hôte n\'a pas pu dire ce qui diffère : $error';
  }

  @override
  String virtSnapshotExternalExists(String count) {
    return 'L\'invité est déjà sur $count couches ; cet instantané en ajoute une.';
  }

  @override
  String get virtToTemplate => 'Convertir en modèle';

  @override
  String get virtToTemplateNote =>
      'Un modèle ne peut être démarré ni reconverti en invité. Ses disques deviennent des images de base, ce qu\'un clone lié partage.';

  @override
  String virtToTemplateConfirm(String name) {
    return 'Convertir $name en modèle ?';
  }

  @override
  String get virtToTemplateIrreversible =>
      'Cela est irréversible : un modèle ne peut pas redevenir un invité.';

  @override
  String get virtToTemplateStopped => 'Éteignez-le d\'abord.';

  @override
  String get virtToTemplateSnapshots =>
      'Un invité avec des instantanés ne peut pas devenir un modèle.';

  @override
  String virtTemplateCreated(String name) {
    return '$name est maintenant un modèle';
  }

  @override
  String get virtTemplateTip => 'Un modèle ne s\'exécute qu\'une fois cloné.';

  @override
  String get virtCloneStorageSame => 'Comme la source';

  @override
  String get virtCloneNodeSame => 'Comme la source';

  @override
  String get virtCloneStorageContent =>
      'Ce stockage ne contient pas de disques de VM.';

  @override
  String get virtCloneStorageShared =>
      'Copier vers un autre nœud nécessite un stockage partagé.';

  @override
  String get virtCloneNodeUnknown => 'Cet hôte n\'a pas ce nœud.';

  @override
  String get virtCloneLinkedTarget =>
      'Un clone lié partage les disques du modèle : il ne peut indiquer ni stockage ni nœud.';

  @override
  String get virtBackupJobs => 'Tâches de sauvegarde';

  @override
  String get virtBackupJobsNone =>
      'Aucune tâche de sauvegarde planifiée. Ajoutez-en une pour sauvegarder les invités régulièrement.';

  @override
  String get virtBackupJobNew => 'Nouvelle tâche';

  @override
  String get virtBackupJobRun => 'Exécuter maintenant';

  @override
  String get virtBackupJobRunAsk =>
      'Lancer cette tâche de sauvegarde maintenant ?';

  @override
  String virtBackupJobDeleteAsk(String id) {
    return 'Supprimer la tâche de sauvegarde $id ? Les sauvegardes restent.';
  }

  @override
  String get virtBackupJobSaved => 'Tâche enregistrée';

  @override
  String get virtBackupJobDeleted => 'Tâche supprimée';

  @override
  String get virtBackupJobStarted => 'Tâche de sauvegarde lancée';

  @override
  String get virtBackupSchedule => 'Planification';

  @override
  String get virtBackupScheduleHelp =>
      'Un sous-ensemble des événements de calendrier systemd : 02:30, mon..fri 02:30, sat 03:00, daily, hourly, */15.';

  @override
  String get virtBackupScheduleInvalid =>
      'L\'hôte n\'accepte pas cette planification.';

  @override
  String virtBackupScheduleNext(String times) {
    return 'Prochaines exécutions : $times';
  }

  @override
  String get virtBackupSelection => 'Invités';

  @override
  String get virtBackupSelectionAll => 'Tous les invités';

  @override
  String get virtBackupSelectionList => 'Invités sélectionnés';

  @override
  String get virtBackupSelectionNone => 'Choisissez au moins un invité.';

  @override
  String get virtBackupMail => 'Notification';

  @override
  String get virtBackupNotesTemplate => 'Notes de sauvegarde';

  @override
  String virtBackupNotesTemplateTip(String vars) {
    return 'Les notes sont ajoutées à chaque sauvegarde de la tâche. Remplacés : $vars.';
  }

  @override
  String get virtBackupPrune => 'Rétention';

  @override
  String get virtBackupPruneTip =>
      'Les options de rétention de PVE, par ex. keep-last=7,keep-daily=4. Vide : celles du stockage ou du nœud.';

  @override
  String get virtBackupJobNode => 'Nœud';

  @override
  String get virtBackupJobNodeAny => 'Tous les nœuds';

  @override
  String get virtBackupEnabled => 'Activée';

  @override
  String get virtBackupOptions => 'Options';

  @override
  String get virtBackupProtect => 'Protéger';

  @override
  String get virtBackupProtectTip =>
      'Une sauvegarde protégée n\'est pas élaguée et ne peut être supprimée tant que la protection est active.';

  @override
  String get virtBackupEditNotes => 'Notes';

  @override
  String get virtBackupSaveNotes => 'Enregistrer';

  @override
  String get virtBackupEdited => 'Sauvegarde mise à jour';

  @override
  String get virtBackupRestoreStorage => 'Restaurer vers le stockage';

  @override
  String get virtBackupRestoreStorageSame => 'Comme dans la sauvegarde';

  @override
  String get virtCloneStorageMissing =>
      'Aucun stockage de ce nœud ne contient de disques de VM.';

  @override
  String get virtBackupCompress => 'Compression';

  @override
  String get virtBackupUnprotect => 'Déprotéger';

  @override
  String get virtBackupModeStops =>
      'suspend et stop interrompent un invité en cours d\'exécution pendant la copie.';

  @override
  String get virtBackupScheduleValidate => 'Vérifier auprès de l\'hôte';

  @override
  String virtBackupSelected(int count) {
    return '$count sélectionnés';
  }

  @override
  String get virtBackupExcludeTip =>
      'Tous les invités du nœud sont pris. Désactivez-en un pour l\'exclure.';

  @override
  String virtNetEditAsk(int count) {
    return 'Le réseau en cours d’exécution ne change pas avant son redémarrage. Celui-ci coupe la connexion des $count VM qui l’utilisent.';
  }

  @override
  String get virtNetEditAskNoGuest =>
      'Le réseau en cours d’exécution ne change pas avant son redémarrage.';

  @override
  String get virtNetEditRestart => 'Le redémarrer pour appliquer maintenant';

  @override
  String get virtNetEditRestartNote =>
      'Les VM qui y sont perdent le réseau pendant le redémarrage.';

  @override
  String get virtNetEditPending =>
      'La définition contient une modification que le réseau en cours n\'a pas encore prise.';

  @override
  String get virtNetRestart => 'Redémarrer';

  @override
  String virtNetRestartAsk(String name, int count) {
    return 'Redémarrer $name ? Les VM qui y sont ($count) perdent le réseau jusqu\'à son retour.';
  }

  @override
  String virtNetRestartAskNone(String name) {
    return 'Redémarrer $name ? Rien n\'y est connecté.';
  }

  @override
  String get virtNetHosts => 'Adresses statiques';

  @override
  String get virtNetHostAdd => 'Ajouter une adresse';

  @override
  String get virtNetHostMac => 'MAC';

  @override
  String get virtNetHostIp => 'Adresse';

  @override
  String get virtNetHostName => 'Nom (facultatif)';

  @override
  String get virtNetHostEmpty =>
      'Aucune adresse IP fixe n’est attribuée à une MAC ; toutes les VM en recevront une dans la plage DHCP.';

  @override
  String get virtNetHostOthers =>
      'Les autres VM en reçoivent une de la plage DHCP.';

  @override
  String get virtNetHostInvalid =>
      'Une MAC, une adresse ou un nom que l\'hôte refuserait, ou la même MAC deux fois.';

  @override
  String get virtNetManagementIface =>
      'Cette interface porte l\'adresse de l\'hôte lui-même. La modifier ou l\'appliquer couperait l\'accès à l\'hôte.';

  @override
  String get virtNetManagementTip =>
      'Cette interface transporte le trafic d’administration de l’hôte ou dépend d’une interface qui le transporte ; l’app ne la modifie pas.';

  @override
  String get virtNetPhysicalTip =>
      'Une interface physique appartient à l\'hôte : l\'app ne modifie que les ponts.';

  @override
  String get virtNetVlanAware => 'Compatible VLAN';

  @override
  String get virtCiExpire => 'Le mot de passe expire';

  @override
  String get virtCiExpireNote =>
      'La première connexion avec lui doit en définir un nouveau. libvirt uniquement : PVE écrit \"expire: false\" et n\'a pas d\'option pour cela.';

  @override
  String get virtCiSearchHint => 'lab.example dev.lab.example';

  @override
  String get virtCiSearchTip =>
      'Plusieurs, séparés par un espace ; resolv.conf garde les premiers.';

  @override
  String virtCiNicsTip(int count) {
    return '$count cartes réseau dans la configuration réseau du seed ; le formulaire modifie la première.';
  }

  @override
  String get virtUsbByVendor => 'Par fabricant et produit';

  @override
  String get virtUsbByAddress => 'Par adresse';

  @override
  String get virtUsbAddressTip =>
      'Le périphérique suit cette adresse : ce qui y est branché est donné à la VM. libvirt désigne un hostdev USB par numéro de bus et de périphérique.';

  @override
  String virtUsbPortNote(int bus, String port) {
    return 'bus $bus · port $port';
  }

  @override
  String get virtSbUnsupported =>
      'Les descripteurs de firmware de l\'hôte n\'ont aucun firmware Secure Boot avec des clés enregistrées, donc un domaine qui l\'utilise ne peut pas démarrer.';

  @override
  String get virtCreateSecureBoot => 'Secure Boot';

  @override
  String get virtCreateSecureBootNote =>
      'Seuls les noyaux et chargeurs d\'amorçage signés sont démarrés.';

  @override
  String virtUsbAddressNote(int bus, int device) {
    return 'bus $bus · périphérique $device';
  }

  @override
  String get virtHwRevertPendingTitle =>
      'Abandonner les modifications en attente';

  @override
  String virtHwRevertPendingBody(String name) {
    return '$name est remis sur ce qu\'il exécute : la définition est réécrite à partir de celle en cours, et le prochain démarrage obtient exactement ce que celui-ci a. Son fichier NVRAM et son firmware restent tels quels.';
  }

  @override
  String virtHwRevertAllAsk(String name) {
    return 'Abandonner toutes les modifications en attente du prochain démarrage de $name ?';
  }

  @override
  String get virtBackupPlanNew => 'Nouveau plan';

  @override
  String get virtBackupPlanNewTip =>
      'Une planification qui sauvegarde cet invité seul.';

  @override
  String virtBackupPlanOthers(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Sauvegarde aussi $count autres invités',
      one: 'Sauvegarde aussi 1 autre invité',
      zero: 'Aucun autre invité',
    );
    return '$_temp0';
  }

  @override
  String get reduceMotion => 'Réduire les animations';

  @override
  String get copyLink => 'Copier le lien';

  @override
  String funcNeedsAgentHttps(String func) {
    return '$func nécessite une connexion HTTPS à ce Monitor, ou que HTTP soit autorisé à la fois sur le Monitor et dans l’app.';
  }

  @override
  String get monitorAccess => 'Accès';

  @override
  String get monitorChangePassword => 'Changer le mot de passe';

  @override
  String get monitorNewPassword => 'Nouveau mot de passe';

  @override
  String get monitorCurrentPassword => 'Votre mot de passe actuel';

  @override
  String get monitorPasswordTooShort => 'Au moins 8 caractères';

  @override
  String get monitorPasswordMismatch =>
      'Les mots de passe ne correspondent pas';

  @override
  String get monitorErrReauth => 'Votre mot de passe était incorrect.';

  @override
  String get monitorPasswordNotSaved =>
      'Le mot de passe a été modifié sur le Monitor, mais l\'application n\'a pas pu l\'enregistrer. Mettez à jour le mot de passe Monitor dans les réglages de ce serveur.';

  @override
  String get firewall => 'Pare-feu';

  @override
  String get firewallLinuxOnly =>
      'La gestion du pare-feu prend en charge les serveurs Linux avec ufw ou firewalld.';

  @override
  String get firewallNeedsRoot =>
      'La lecture des règles du pare-feu nécessite root. Saisissez le mot de passe sudo pour continuer.';

  @override
  String get firewallIncoming => 'Entrant';

  @override
  String get firewallOutgoing => 'Sortant';

  @override
  String get firewallRouted => 'Routé';

  @override
  String get firewallDefaultPolicy => 'Politique par défaut';

  @override
  String get firewallLogging => 'Journalisation';

  @override
  String get firewallRules => 'Règles';

  @override
  String get firewallRule => 'Règle';

  @override
  String get firewallAddRule => 'Ajouter une règle';

  @override
  String get firewallAnywhere => 'N\'importe où';

  @override
  String firewallFromFmt(String source) {
    return 'depuis $source';
  }

  @override
  String get firewallFrom => 'De';

  @override
  String get firewallTo => 'Vers';

  @override
  String get firewallProtocol => 'Protocole';

  @override
  String get firewallInterface => 'Interface';

  @override
  String get firewallComment => 'Commentaire';

  @override
  String get firewallAppProfile => 'Profil d\'application';

  @override
  String get firewallPrepend => 'Placer avant toutes les autres règles';

  @override
  String get firewallIpv6Off =>
      'IPv6 est désactivé (IPV6=no) : les règles v6 ne sont pas chargées.';

  @override
  String get firewallReload => 'Recharger';

  @override
  String get firewallNothingMatched =>
      'Saisissez un port, un profil d\'application, une adresse ou une interface.';

  @override
  String get firewallInvalidPort =>
      'Port non valide. Utilisez 22, 80,443 ou 6000:6010.';

  @override
  String get firewallTooManyPorts =>
      'Au plus 15 ports ; une plage compte pour deux.';

  @override
  String get firewallPortsNeedProtocol =>
      'Une liste ou une plage de ports nécessite tcp ou udp.';

  @override
  String get firewallInvalidAddress =>
      'Adresse non valide. Utilisez une adresse IP ou un réseau comme 192.168.1.0/24.';

  @override
  String get firewallMixedIpVersions =>
      'De et Vers doivent être tous deux en IPv4 ou tous deux en IPv6.';

  @override
  String get firewallInvalidInterface => 'Nom d\'interface non valide.';

  @override
  String get firewallInvalidComment =>
      'Le commentaire ne peut pas contenir \' ni de saut de ligne.';

  @override
  String get firewallInvalidProtocol => 'Protocole non pris en charge.';

  @override
  String get firewallInterfaceIn => 'Interface d\'entrée';

  @override
  String get firewallInterfaceOut => 'Interface de sortie';

  @override
  String get firewallSourcePort => 'Port source';

  @override
  String get firewallMoreOptions => 'Plus d\'options';

  @override
  String get firewallNoneInstalled =>
      'Ni ufw ni firewalld n\'est installé sur ce serveur. Installez-en un avec le gestionnaire de paquets du système, par exemple `apt install ufw` ou `dnf install firewalld`.';

  @override
  String get firewallKeepAccess =>
      'Garder d\'abord ouverts les ports de cette app';

  @override
  String firewallWillRefuseFmt(String access) {
    return '$access : les nouvelles connexions de cette app seront refusées. La connexion en cours reste ouverte tant qu\'elle ne tombe pas.';
  }

  @override
  String firewallMayRefuseFmt(String access) {
    return '$access : les nouvelles connexions à cette app pourraient être refusées selon l’adresse IP source ou l’interface réseau d’entrée ; l’app ne peut pas le déterminer à l’avance.';
  }

  @override
  String firewallRateLimitedFmt(String access) {
    return '$access : les connexions seront limitées. Une adresse qui en ouvre 6 ou plus en 30 secondes est refusée, et cette app peut se reconnecter aussi souvent.';
  }

  @override
  String get firewallConflict =>
      'ufw et firewalld sont tous deux actifs. Chacun écrit les règles du noyau, et le dernier chargé décide de ce qui passe.';

  @override
  String get firewallDefaultZone => 'Zone par défaut';

  @override
  String get firewallZone => 'Zone';

  @override
  String get firewallTarget => 'Cible';

  @override
  String get firewallMasquerade => 'Mascarade';

  @override
  String get firewallServices => 'Services';

  @override
  String get firewallPorts => 'Ports';

  @override
  String get firewallSources => 'Sources';

  @override
  String get firewallInterfaces => 'Interfaces';

  @override
  String get firewallRichRules => 'Règles enrichies';

  @override
  String get firewallForwardPorts => 'Ports redirigés';

  @override
  String get firewallRuntimeOnly => 'runtime uniquement';

  @override
  String get firewallPermanentOnly => 'permanent uniquement';

  @override
  String get firewallThisConnection => 'cette connexion';

  @override
  String get firewallDefaultTag => 'par défaut';

  @override
  String get firewallDrift =>
      'Ce qui est en vigueur diffère de ce qui est enregistré. Un reload ou un redémarrage le remplace par la configuration enregistrée.';

  @override
  String firewallDriftLockoutFmt(String access) {
    return 'Après un reload ou un redémarrage, $access sera refusé : la configuration enregistrée ne le laisse pas passer.';
  }

  @override
  String get firewallSaveRuntime => 'Enregistrer en permanent';

  @override
  String get firewallReloadLoses =>
      'Les changements non enregistrés en permanent seront perdus.';

  @override
  String get firewallPanic =>
      'Le mode panic est actif : tous les paquets sont rejetés.';

  @override
  String get firewallPanicOff => 'Désactiver le mode panic';

  @override
  String get firewallStoppedNote =>
      'firewalld est arrêté. Les changements sont enregistrés et s\'appliquent à son démarrage.';

  @override
  String get firewallInvalidSource =>
      'Source non valide. Utilisez une adresse, un réseau comme 192.168.1.0/24, ipset:NOM ou une adresse MAC.';

  @override
  String get firewallInvalidRichRule =>
      'Une rich rule commence par « rule » et tient sur une ligne.';

  @override
  String get firewallInvalidForwardPort =>
      'Utilisez port=80:proto=tcp:toport=8080, avec toport, toaddr ou les deux.';

  @override
  String get virtCreateVmidInvalid => 'Un VMID de 100 à 999999999.';

  @override
  String get virtCreateNodeOffline => 'Ce nœud n\'est pas en ligne.';

  @override
  String get virtCreateMediaMissing =>
      'Ce support d\'installation n\'est pas sur cet hôte.';

  @override
  String get virtCreateNetworkMissing =>
      'Un nouvel invité ne peut pas utiliser ce réseau.';

  @override
  String get virtCreateNotOffered =>
      'Cet hôte ne propose pas cela pour une nouvelle VM.';

  @override
  String get virtCreateSecureBootNeedsUefi => 'Secure Boot nécessite UEFI.';

  @override
  String get virtGuestNotStopped => 'Éteignez-le d\'abord.';

  @override
  String get virtGuestIsTemplate => 'C\'est déjà un modèle.';

  @override
  String get virtCreateImageBigger =>
      'L\'image est plus grande que le disque : faites le disque au moins aussi grand.';

  @override
  String get virtBackupIssueStorage =>
      'Ce stockage ne contient pas de sauvegardes sur ce nœud.';

  @override
  String get virtBackupIssueOption =>
      'Ce n\'est pas un mode ou une compression que PVE accepte.';

  @override
  String get virtBackupIssueNodeOffline =>
      'Le nœud de la tâche n\'est pas en ligne.';

  @override
  String get programWaiting => 'En attente de votre action';

  @override
  String get programWaitingPermission => 'En attente de votre approbation';

  @override
  String get programWaitingQuestion => 'En attente de votre réponse';

  @override
  String get programWaitingAuth => 'En attente de votre connexion';

  @override
  String get programStatus => 'État du programme';

  @override
  String get programIdle => 'Inactif';

  @override
  String get programThisShell => 'Ce shell';

  @override
  String get programProgress => 'Progression';

  @override
  String get programCommandRunning => 'Une commande est en cours d’exécution';

  @override
  String get programCommandSucceeded => 'La dernière commande a réussi';

  @override
  String programCommandFailed(int code) {
    return 'La dernière commande s’est terminée avec le code $code';
  }

  @override
  String get programStatusAlerts =>
      'Me prévenir lorsqu’un programme a besoin de vous';

  @override
  String get programStatusAlertsTip =>
      'Pour un terminal hors écran : lorsqu’un programme indique qu’il vous attend, qu’il a terminé ou échoué (OSC 7501, OSC 9;4), ou lorsqu’une commande exécutée pendant au moins 30 secondes se termine (OSC 133).';

  @override
  String get termLineHeight => 'Hauteur de ligne';

  @override
  String get termLineHeightTip =>
      'L’espace occupé par une ligne du terminal, exprimé en multiple de la taille de police, de 1,0 à 2,0. Comme la taille de police, ce réglage modifie le nombre de lignes affichées.';

  @override
  String get termFontTip =>
      'Si aucun fichier de police n’est sélectionné, le terminal utilise la police à chasse fixe du système, puis des polices contenant les glyphes CJK et emoji manquants.';

  @override
  String get termPalette => 'Palette';

  @override
  String get termPaletteLight => 'Palette claire';

  @override
  String get termPaletteDark => 'Palette sombre';

  @override
  String get termPaletteTip =>
      'Importez des palettes Windows Terminal, iTerm2 ou JSON ServerBox. Les packs de thème (.fsbt) ne modifient pas les couleurs du terminal.';

  @override
  String get termPaletteApplyBoth => 'Appliquer en clair et sombre';

  @override
  String termPaletteShowAll(int count) {
    return 'Tout afficher ($count)';
  }

  @override
  String get termPaletteCollapse => 'Afficher moins';

  @override
  String get termPaletteDragHere => 'Glisser ici';

  @override
  String get termPaletteFileTooLarge =>
      'Le fichier de palette est trop volumineux.';

  @override
  String termPaletteLimitReached(int max) {
    return 'Nombre maximal de palettes importées ($max) atteint. Supprimez d’abord une palette personnalisée.';
  }

  @override
  String get termPaletteEmptyFile => 'Le fichier de palette est vide.';

  @override
  String get termPaletteBinaryUnsupported =>
      'Ce fichier n’est pas un texte UTF-8. Les fichiers .itermcolors binaires ne sont pas pris en charge ; exportez en XML .itermcolors ou JSON.';

  @override
  String get termPaletteUnsupportedFormat =>
      'Ce fichier n’est ni une palette ServerBox, ni un schéma Windows Terminal, ni un fichier de couleurs iTerm2.';

  @override
  String termPaletteUnsupportedVersion(String version) {
    return 'Version de palette non prise en charge ($version).';
  }

  @override
  String get termPaletteMissingLightDark =>
      'Une palette ServerBox doit contenir les tables de couleurs sombre et claire.';

  @override
  String get termPaletteNoWtSchemes =>
      'Aucun schéma Windows Terminal valide trouvé dans ce fichier.';

  @override
  String termPaletteInvalidColor(String key) {
    return 'Couleur « $key » manquante ou invalide.';
  }

  @override
  String termPaletteUnsupportedColorSpace(String space) {
    return 'Espace colorimétrique iTerm2 non pris en charge « $space ». Seuls sRGB et Calibrated sont pris en charge.';
  }

  @override
  String get termFollowAppBg => 'Suivre l’arrière-plan du thème de l’app';

  @override
  String get termFollowAppBgTip =>
      'Utiliser la couleur d’arrière-plan du thème de l’app au lieu de celle de la palette lorsque les deux utilisent le même mode clair ou sombre.';

  @override
  String get netSpeed => 'Débit réseau';

  @override
  String get inRange => 'sur la période';

  @override
  String threadsFmt(int count) {
    return '$count threads';
  }

  @override
  String get workspace => 'Espace de travail';

  @override
  String get workspaceTroubleshoot => 'Dépannage';

  @override
  String workspaceNotConnected(String server) {
    return '$server n\'est pas connecté';
  }

  @override
  String get workspaceConnectHint =>
      'Ce serveur est configuré pour ne pas se connecter au démarrage.';

  @override
  String workspaceAllTabs(int count) {
    return 'Tous les onglets ($count)';
  }

  @override
  String get workspaceAsleep => 'Non connecté';

  @override
  String workspaceClosed(String what) {
    return 'Élément fermé : $what';
  }

  @override
  String get workspaceClosePane => 'Fermer le volet';

  @override
  String get workspaceClosePaneHint =>
      'Ferme tous ses onglets ; peut être annulé';

  @override
  String get workspaceDropLeft => 'Gauche';

  @override
  String get workspaceDropRight => 'Droite';

  @override
  String get workspaceDropTop => 'Haut';

  @override
  String get workspaceDropBottom => 'Bas';

  @override
  String get workspaceDropMerge => 'Rejoindre ce volet';

  @override
  String get workspaceEmpty => 'Espace de travail vide';

  @override
  String get workspaceEmptyTemplate =>
      'Un espace de travail vide n\'a aucune disposition à enregistrer';

  @override
  String workspaceFromTemplate(String template, String server) {
    return 'Nouvel espace de travail depuis « $template » sur $server';
  }

  @override
  String get workspaceHidden => 'Masqué';

  @override
  String get workspaceMaximize => 'Agrandir';

  @override
  String workspaceMaximized(int pane, int hidden) {
    return 'Volet $pane agrandi, $hidden masqués';
  }

  @override
  String workspaceMaximizeHint(String keys) {
    return '$keys, ou double-cliquez sur la barre d\'onglets';
  }

  @override
  String get workspaceNewEmpty => 'Nouvel espace de travail vide';

  @override
  String get workspaceNewPane => 'Nouveau volet';

  @override
  String get workspaceNewTab => 'Nouvel onglet';

  @override
  String get workspaceNewTabFocused => 'Nouvel onglet · dans le volet actif';

  @override
  String get workspaceNoMatch => 'Aucun résultat';

  @override
  String get workspaceNothingToReopen => 'Rien à rouvrir';

  @override
  String workspacePane(int index) {
    return 'Volet $index';
  }

  @override
  String get workspacePaneActions => 'Actions du volet';

  @override
  String workspacePaneCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count volets',
      one: '1 volet',
    );
    return '$_temp0';
  }

  @override
  String get workspacePanes => 'Volets';

  @override
  String workspacePanesHead(String workspace) {
    return '$workspace · deux volets sont affichés ; celui touché reçoit le focus';
  }

  @override
  String workspacePaneTabs(int index) {
    return 'Onglets du volet $index';
  }

  @override
  String workspacePickView(String server) {
    return 'Nouvel onglet sur $server · choisir une vue';
  }

  @override
  String get workspaceQuickOpen => 'Ouverture rapide';

  @override
  String get workspaceQuickOpenHead =>
      'Ouverture rapide · Enter ouvre le premier';

  @override
  String get workspaceQuickOpenHint =>
      'Serveurs, vues, onglets ou espaces de travail, p. ex. db docker';

  @override
  String get workspaceRestore => 'Restaurer';

  @override
  String get workspaceSaveTemplate => 'Enregistrer la disposition comme modèle';

  @override
  String get workspaceSeamTip =>
      'Faites glisser pour redimensionner, double-cliquez pour égaliser';

  @override
  String get workspaceSplitDown => 'Diviser vers le bas';

  @override
  String get workspaceSplitRight => 'Diviser à droite';

  @override
  String get workspaceSwitchTo => 'Basculer vers';

  @override
  String get workspaceSwitchWorkspace => 'Changer d\'espace de travail';

  @override
  String workspaceSyncBar(int count) {
    return 'Saisie synchronisée : la saisie est envoyée aux $count terminaux de cet espace de travail';
  }

  @override
  String get workspaceSyncOff => 'Arrêter la synchronisation de la saisie';

  @override
  String get workspaceSyncOn => 'Synchroniser la saisie sur tous les terminaux';

  @override
  String get workspaceSyncOnToast =>
      'Saisie synchronisée activée : la saisie dans un terminal est envoyée à tous les terminaux de cet espace de travail';

  @override
  String get workspaceSyncOffToast => 'Saisie synchronisée désactivée';

  @override
  String workspaceTemplateOf(String workspace) {
    return 'Disposition de $workspace';
  }

  @override
  String workspaceTemplateSaved(String name) {
    return 'Modèle « $name » enregistré';
  }

  @override
  String get workspaceTemplatesHead =>
      'Modèles de disposition · nouvel espace de travail sur le serveur du volet actif';

  @override
  String get workspaceMoveTo => 'Déplacer vers un espace de travail';

  @override
  String workspaceMoved(String server, String workspace) {
    return 'Terminal $server déplacé vers « $workspace », toujours connecté';
  }

  @override
  String get workspaceNew => 'Nouvel espace de travail';

  @override
  String get workspaceIntoFocused => 'Dans le volet actif';

  @override
  String get keybindings => 'Raccourcis clavier';

  @override
  String get kbSearchHint => 'Rechercher des commandes, touches ou portées';

  @override
  String get kbOnlyModified => 'Modifiés uniquement';

  @override
  String get kbResetAll => 'Tout réinitialiser';

  @override
  String get kbResetAllAsk =>
      'Réinitialiser tous les raccourcis de cette plateforme à leur valeur par défaut ?';

  @override
  String get kbResetDone => 'Raccourcis par défaut restaurés';

  @override
  String get kbResetOne => 'Réinitialiser';

  @override
  String get kbUnassigned => 'Non attribué';

  @override
  String get kbFixed => 'Fixe';

  @override
  String get kbModified => 'Modifié';

  @override
  String get kbDefault => 'Par défaut';

  @override
  String get kbFixedHint => 'Ces touches ne peuvent pas être modifiées';

  @override
  String get kbNote =>
      'Dans un espace de travail, un terminal laisse à l\'app les combinaisons de l\'espace de travail et les combinaisons globales ; les autres combinaisons d\'ici parviennent au shell. Des commandes de portées différentes peuvent partager une combinaison.';

  @override
  String kbCurrent(String keys, String scope) {
    return 'Actuel : $keys · Portée : $scope';
  }

  @override
  String get kbPress => 'Appuyez sur une combinaison de touches';

  @override
  String get kbRecordHint =>
      'Enter pour confirmer, Esc pour annuler. Si le focus est perdu, touchez la zone ci-dessus et appuyez à nouveau.';

  @override
  String kbConflict(String name, String scope) {
    return 'En conflit avec « $name » ($scope)';
  }

  @override
  String get kbConflictNote =>
      'La confirmation retire cette combinaison de la commande en conflit.';

  @override
  String get kbRemove => 'Supprimer le raccourci';

  @override
  String kbChanged(String name, String keys) {
    return '« $name » est maintenant $keys';
  }

  @override
  String get kbScopeGlobal => 'Global';

  @override
  String get kbScopeSettings => 'Page des réglages';

  @override
  String get kbScopeServerTab => 'Onglet serveurs';

  @override
  String get kbWsSplitRight => 'Espace de travail : diviser à droite';

  @override
  String get kbWsSplitDown => 'Espace de travail : diviser vers le bas';

  @override
  String get kbWsFocusLeft => 'Espace de travail : activer le volet de gauche';

  @override
  String get kbWsFocusRight => 'Espace de travail : activer le volet de droite';

  @override
  String get kbWsFocusUp => 'Espace de travail : activer le volet du dessus';

  @override
  String get kbWsFocusDown => 'Espace de travail : activer le volet du dessous';

  @override
  String get kbWsNewTab => 'Espace de travail : nouvel onglet';

  @override
  String get kbWsCloseTab => 'Espace de travail : fermer l\'onglet';

  @override
  String get kbWsNextTab => 'Espace de travail : onglet suivant';

  @override
  String get kbWsPrevTab => 'Espace de travail : onglet précédent';

  @override
  String get kbWsTabs => 'Espace de travail : onglets du volet actif';

  @override
  String get kbWsReopenTab => 'Espace de travail : rouvrir l\'onglet fermé';

  @override
  String get kbWsMaximize =>
      'Espace de travail : agrandir ou restaurer le volet';

  @override
  String get kbWsSync =>
      'Espace de travail : synchroniser la saisie sur tous les terminaux';

  @override
  String get kbWsQuickOpen => 'Espace de travail : ouverture rapide';

  @override
  String get kbWsSwitcher => 'Espace de travail : changer d\'espace de travail';

  @override
  String get kbHomeTab => 'Accueil : aller à l\'onglet 1–9';

  @override
  String get kbAppSettings => 'Ouvrir les réglages';

  @override
  String get kbSettingsSearch => 'Réglages : rechercher';

  @override
  String get kbServerPrev => 'Serveurs : serveur précédent';

  @override
  String get kbServerNext => 'Serveurs : serveur suivant';

  @override
  String get kbServerList => 'Serveurs : liste des serveurs';

  @override
  String get kbServerClose => 'Serveurs : fermer les détails';

  @override
  String get storageTitle => 'Stockage';

  @override
  String get storageLinuxOnly =>
      'La gestion du stockage prend actuellement en charge les serveurs Linux.';

  @override
  String get storageDisks => 'Disques';

  @override
  String get storageRaid => 'Grappe RAID';

  @override
  String get storagePools => 'Pools ZFS';

  @override
  String get storageNoFilesystem => 'Aucun système de fichiers';

  @override
  String storageUsage(Object total, Object used) {
    return '$used sur $total';
  }

  @override
  String storageFree(Object size) {
    return '$size libre';
  }

  @override
  String get storageBusyMounted => 'Utilisé';

  @override
  String get storageBusySwap => 'Mémoire d’échange';

  @override
  String get storageBusyRaid => 'Dans une grappe RAID';

  @override
  String get storageBusyPool => 'Dans un pool';

  @override
  String get storageBusyVolume => 'Contient un volume';

  @override
  String get storageBusyReadOnly => 'Lecture seule';

  @override
  String get storageBusySystem => 'Partition système';

  @override
  String get storageSystemMount =>
      'Le système utilise ce point de montage ; il reste monté.';

  @override
  String get storageNotMounted => 'Plus rien n’y est monté.';

  @override
  String get storageMount => 'Monter';

  @override
  String get storageUnmount => 'Démonter';

  @override
  String get storageFormat => 'Formater';

  @override
  String get storageInitialize => 'Initialiser';

  @override
  String get storageSmartTest => 'Test SMART';

  @override
  String get storageFilesystem => 'Système de fichiers';

  @override
  String get storageLabel => 'Étiquette';

  @override
  String get storageMountpoint => 'Point de montage';

  @override
  String get storageMountPersist => 'Remonter à chaque démarrage (/etc/fstab)';

  @override
  String get storageMountOwn =>
      'Autoriser ServerBox à écrire ici (pour les sauvegardes)';

  @override
  String get storageName => 'Nom';

  @override
  String get storageLevel => 'Niveau';

  @override
  String get storageLayout => 'Disposition';

  @override
  String storagePickDevices(Object count) {
    return 'Choisissez au moins $count périphériques. Leur contenu sera perdu.';
  }

  @override
  String get storageCreateRaid => 'Créer une grappe RAID';

  @override
  String storageCreateRaidBody(Object devices, Object level, Object name) {
    return 'Crée /dev/$name (RAID $level) avec $devices. Toutes les données qu’ils contiennent seront perdues.';
  }

  @override
  String get storageCreatePool => 'Créer un pool';

  @override
  String storageCreatePoolBody(Object devices, Object layout, Object name) {
    return 'Crée le pool $name ($layout) avec $devices. Toutes les données qu’ils contiennent seront perdues.';
  }

  @override
  String storageFormatBody(Object device) {
    return 'Crée un nouveau système de fichiers sur $device. Tout son contenu sera perdu.';
  }

  @override
  String storageInitializeBody(Object device) {
    return 'Efface $device et crée une partition qui occupe tout le disque. Tout son contenu sera perdu.';
  }

  @override
  String storageMountBody(Object device, Object mountpoint) {
    return 'Monte $device sur $mountpoint.';
  }

  @override
  String storageUnmountBody(Object mountpoint) {
    return 'Démonte $mountpoint et désactive son montage au démarrage.';
  }

  @override
  String storageSmartTestBody(Object device) {
    return 'Lance un autotest court sur $device. Il dure quelques minutes ; sa progression et son résultat s’affichent ici.';
  }

  @override
  String get storageAddMember => 'Ajouter un disque';

  @override
  String storageAddMemberBody(Object array, Object device) {
    return 'Ajoute $device à /dev/$array : il remplace un membre défaillant ou attend comme disque de secours. Son contenu sera perdu.';
  }

  @override
  String get storageRemoveMember => 'Retirer';

  @override
  String storageRemoveMemberBody(Object array, Object device) {
    return 'Marque $device comme défaillant et le retire de /dev/$array. La grappe continue sans lui et passe en mode dégradé s’il s’agissait d’un membre actif.';
  }

  @override
  String get storageDeleteRaid => 'Supprimer la grappe RAID';

  @override
  String storageDeleteRaidBody(Object array) {
    return 'Arrête /dev/$array et efface les signatures RAID de ses membres. Les données seront perdues.';
  }

  @override
  String get storageDestroyPool => 'Détruire le pool';

  @override
  String storageDestroyPoolBody(Object name) {
    return 'Détruit le pool $name et tout son contenu.';
  }

  @override
  String get storageScrub => 'Vérification et réparation';

  @override
  String storageScrubBody(Object name) {
    return 'Lit tout le pool $name et répare ce qui peut l’être. L’opération s’exécute en arrière-plan.';
  }

  @override
  String get storageState => 'État';

  @override
  String get storageHealthy => 'Sain';

  @override
  String get storageDegraded => 'Dégradé';

  @override
  String storageSync(Object action) {
    return 'Synchronisation ($action)';
  }

  @override
  String get storageFaulty => 'Défaillant';

  @override
  String get storageSpare => 'Secours';

  @override
  String get storageActive => 'Actif';

  @override
  String get storageScan => 'Dernière analyse';

  @override
  String storageErrors(Object count) {
    return '$count erreurs';
  }

  @override
  String get storageNoDisks => 'Aucun disque';

  @override
  String get storageNoArrays => 'Aucune grappe';

  @override
  String get storageNoPools => 'Aucun pool';

  @override
  String get storageNoMdadm =>
      'mdadm n’est pas installé : les grappes ne peuvent pas être créées ni modifiées ici.';

  @override
  String get storageNoZfs => 'ZFS (zfsutils) n’est pas installé.';

  @override
  String storageTypeToConfirm(Object word) {
    return 'Saisissez $word pour confirmer';
  }

  @override
  String get storageConfirmationMismatch =>
      'Le texte de confirmation ne correspond pas.';

  @override
  String storageInUse(Object device) {
    return '$device est utilisé.';
  }

  @override
  String get storageHealthRead => 'Lire l’état du disque';

  @override
  String get storageHealthWearing => 'Usure';

  @override
  String get storageHealthFailing => 'Défaillant';

  @override
  String get storageHealthAsleep => 'En veille';

  @override
  String get storageHealthUnsupported => 'Pas de SMART';

  @override
  String storageTemperature(Object value) {
    return '$value °C';
  }

  @override
  String storagePowerOn(Object hours) {
    return '$hours h sous tension';
  }

  @override
  String storageBadSectors(Object count) {
    return '$count secteurs défectueux';
  }

  @override
  String storageTesting(Object percent) {
    return 'Autotest : $percent % restants';
  }

  @override
  String get storageGrowPartition => 'Agrandir la partition';

  @override
  String storageGrowPartitionBody(Object device) {
    return 'Étend $device dans l’espace libre qui le suit. Agrandissez ensuite son système de fichiers.';
  }

  @override
  String get storageEncrypt => 'Chiffrer (LUKS)';

  @override
  String get storagePassphrase => 'Phrase secrète';

  @override
  String get storagePassphraseAgain => 'Répéter';

  @override
  String get storagePassphraseHint =>
      'Au moins 8 caractères. Sans elle, les données sont illisibles : gardez-la en lieu sûr.';

  @override
  String get storageInvalidPassphrase =>
      'La phrase secrète doit contenir de 8 à 512 caractères sur une seule ligne.';

  @override
  String get storagePassphrasesDiffer =>
      'Les phrases secrètes sont différentes.';

  @override
  String get storageEncrypted => 'Chiffré';

  @override
  String get storageLocked => 'Verrouillé';

  @override
  String get storageUnlock => 'Déverrouiller';

  @override
  String storageUnlockBody(Object device) {
    return 'Ouvre $device avec sa phrase secrète.';
  }

  @override
  String get storageLock => 'Verrouiller';

  @override
  String storageLockBody(Object device) {
    return 'Ferme $device. Son système de fichiers doit être démonté.';
  }

  @override
  String get storageReplace => 'Remplacer';

  @override
  String storageReplaceBody(Object name, Object old, Object replacement) {
    return 'Remplace $old dans le pool $name par $replacement. Le pool y copie ses données ; le contenu de $replacement sera perdu.';
  }

  @override
  String get storageAttach => 'Dupliquer';

  @override
  String storageAttachBody(Object existing, Object replacement) {
    return 'Duplique $existing sur $replacement. Le contenu de $replacement sera perdu.';
  }

  @override
  String get storageAddSpare => 'Ajouter un disque de secours';

  @override
  String storageAddSpareBody(Object devices, Object name) {
    return 'Ajoute $devices au pool $name comme disques de secours. Leur contenu sera perdu.';
  }

  @override
  String get storageRemoveDevice => 'Retirer';

  @override
  String storageRemoveDeviceBody(Object device, Object name) {
    return 'Retire $device du pool $name.';
  }

  @override
  String get storageOnline => 'Remettre en ligne';

  @override
  String storageOnlineBody(Object device, Object name) {
    return 'Réintègre $device au pool $name et l’étend à tout le disque.';
  }

  @override
  String get storageDetails => 'Détails';

  @override
  String get storageAttributes => 'Attributs';

  @override
  String get storageAttrValue => 'Valeur';

  @override
  String get storageAttrWorst => 'Pire valeur';

  @override
  String get storageAttrThresh => 'Seuil';

  @override
  String get storageSelfTests => 'Auto-tests';

  @override
  String get storageTestShort => 'Court';

  @override
  String get storageTestLong => 'Long';

  @override
  String get storageTestPassed => 'Réussi';

  @override
  String get storageTestFailed => 'Échoué';

  @override
  String get storageTestAborted => 'Arrêté';

  @override
  String storageAtHours(Object hours) {
    return 'à $hours h';
  }

  @override
  String get storageNothingToShow => 'Rien à afficher';

  @override
  String get storageLongTest => 'Test long';

  @override
  String storageSmartLongTestBody(Object device) {
    return 'Lance un auto-test long sur $device. Il lit tout le disque : plusieurs heures pour un grand disque.';
  }

  @override
  String get storageMountedInside =>
      'Démontez d’abord son système de fichiers.';

  @override
  String get storageNotRemovable =>
      'Seuls les disques de secours ou de cache peuvent être retirés ici.';

  @override
  String get storageNotGrowable =>
      'Ce périphérique ne peut pas être agrandi ici.';

  @override
  String get storageOverlapping =>
      'Choisissez des périphériques qui ne se chevauchent pas.';

  @override
  String get storageInvalidDevice =>
      'Le périphérique est invalide ou n’est plus disponible.';

  @override
  String get storageInvalidMountpoint => 'Le point de montage est invalide.';

  @override
  String get storageInvalidName => 'Le nom est invalide.';

  @override
  String get storageInvalidFilesystem =>
      'Le système de fichiers n’est pas pris en charge.';

  @override
  String get storageInvalidLabel => 'L’étiquette est invalide.';

  @override
  String get storageInvalidLevel =>
      'Le niveau RAID ou la disposition du pool est invalide.';

  @override
  String get storageTooFewDevices =>
      'Pas assez de périphériques valides sélectionnés.';

  @override
  String get storageKeyRequired => 'Une phrase secrète est requise.';

  @override
  String get storageExpand => 'Étendre';

  @override
  String storageExpandBody(Object device) {
    return 'Étend le système de fichiers de $device pour qu’il occupe tout le périphérique. Il reste monté.';
  }

  @override
  String get storageGrowRaid => 'Agrandir';

  @override
  String storageGrowRaidBody(Object array, Object device) {
    return 'Ajoute $device à /dev/$array comme membre actif supplémentaire. RAID 1 gagne un miroir ; RAID 5 et 6 gagnent de l’espace une fois la reconstruction terminée, ce qui peut prendre plusieurs heures. Étendez ensuite son système de fichiers. Le contenu de $device sera perdu.';
  }

  @override
  String get storageAddToPool => 'Ajouter des disques';

  @override
  String storageAddToPoolBody(Object devices, Object layout, Object name) {
    return 'Ajoute $devices avec la disposition $layout au pool $name pour gagner de l’espace. Ils ne pourront plus être retirés et leur contenu sera perdu.';
  }

  @override
  String get sharingTitle => 'Partages';

  @override
  String get sharingSmb => 'SMB';

  @override
  String get sharingNfs => 'NFS';

  @override
  String get sharingService => 'Service';

  @override
  String get sharingRunning => 'En cours d’exécution';

  @override
  String get sharingStopped => 'Arrêté';

  @override
  String get sharingNfsServer => 'Serveur NFS';

  @override
  String get sharingNoSamba =>
      'Samba n’est pas installé. Windows, macOS et Linux peuvent ouvrir des partages SMB.';

  @override
  String get sharingNoNfs =>
      'Le serveur NFS n’est pas installé. Linux et macOS peuvent monter des exports NFS.';

  @override
  String get sharingInstallSamba => 'Installer Samba';

  @override
  String get sharingInstallSambaBody =>
      'Installe Samba avec le gestionnaire de paquets de la machine.';

  @override
  String get sharingInstallNfs => 'Installer le serveur NFS';

  @override
  String get sharingInstallNfsBody =>
      'Installe le serveur NFS avec le gestionnaire de paquets de la machine.';

  @override
  String get sharingAddShare => 'Ajouter un partage';

  @override
  String get sharingAddExport => 'Ajouter un export';

  @override
  String get sharingEdit => 'Modifier';

  @override
  String get sharingRemove => 'Retirer';

  @override
  String get sharingSave => 'Enregistrer';

  @override
  String sharingSaveSmbBody(Object name, Object path) {
    return 'Partage $path via SMB sous le nom $name, puis recharge Samba.';
  }

  @override
  String sharingSaveNfsBody(Object path) {
    return 'Exporte $path via NFS, puis recharge les exports.';
  }

  @override
  String sharingRemoveSmbBody(Object name) {
    return 'Arrête le partage $name. Le dossier et ses fichiers sont conservés.';
  }

  @override
  String sharingRemoveNfsBody(Object path) {
    return 'Arrête l’export de $path. Le dossier et ses fichiers sont conservés.';
  }

  @override
  String get sharingElsewhere => 'Configurer en dehors de ServerBox';

  @override
  String get sharingNoShares => 'Aucun partage SMB';

  @override
  String get sharingNoExports => 'Aucun export NFS';

  @override
  String get sharingReadOnly => 'Lecture seule';

  @override
  String get sharingReadWrite => 'Lecture et écriture';

  @override
  String get sharingGuest => 'Invités';

  @override
  String get sharingGuestLabel =>
      'Autoriser toute personne du réseau à accéder sans compte';

  @override
  String get sharingUsersHint =>
      'Comptes autorisés (si aucun n’est coché : tous les comptes avec un mot de passe SMB) :';

  @override
  String get sharingFolder => 'Dossier';

  @override
  String get sharingFolderHint =>
      'Un dossier sur le serveur, par exemple un disque monté dans Stockage.';

  @override
  String get sharingComment => 'Description';

  @override
  String get sharingPasswords => 'Mots de passe SMB';

  @override
  String get sharingPasswordsBody =>
      'Samba gère ses propres mots de passe : définissez-en un pour chaque compte qui se connecte.';

  @override
  String get sharingSetPassword => 'Définir un mot de passe';

  @override
  String get sharingNewPassword => 'Nouveau mot de passe SMB';

  @override
  String get sharingNewPasswordAgain => 'Saisir à nouveau';

  @override
  String get sharingPasswordsDiffer =>
      'Les deux mots de passe sont différents.';

  @override
  String get sharingClientsHint =>
      'Qui peut le monter : * pour tout le monde, un hôte, une adresse ou un réseau comme 192.168.1.0/24.';

  @override
  String get sharingClient => 'Client';

  @override
  String get sharingAddClient => 'Ajouter un client';

  @override
  String get sharingSquashRoot => 'root devient nobody';

  @override
  String get sharingSquashAll => 'Tout le monde devient nobody';

  @override
  String get sharingSquashNone => 'root reste root';

  @override
  String sharingNotAFolder(Object path) {
    return '$path n’est pas un dossier sur le serveur.';
  }

  @override
  String sharingRefused(Object detail) {
    return 'La configuration a été refusée et la précédente a été rétablie : $detail';
  }

  @override
  String get sharingDuplicate =>
      'Un autre partage utilise déjà ce nom ou ce dossier.';

  @override
  String get sharingInvalidName =>
      'Un nom peut contenir des lettres, des chiffres et _ . - (32 caractères maximum).';

  @override
  String get sharingInvalidPath =>
      'Le dossier doit être un chemin absolu sans guillemets, barres obliques inverses ni ..';

  @override
  String get sharingInvalidClient =>
      'Un client peut être *, un hôte, une adresse ou un réseau.';

  @override
  String get sharingInvalidPassword =>
      'Ce mot de passe ne peut pas être utilisé.';

  @override
  String get sharingTimeMachineOption => 'Sauvegardes Time Machine (Mac)';

  @override
  String get sharingRecycleOption =>
      'Conserver les fichiers supprimés dans .recycle';

  @override
  String get sharingTimeMachine => 'Time Machine';

  @override
  String get sharingRecycle => 'Corbeille';

  @override
  String get sharingConnectedNow => 'Connectés maintenant';

  @override
  String get sharingNobodyConnected => 'Personne n’est connecté';

  @override
  String get sharingShowConnections => 'Afficher les connexions';

  @override
  String get sharingShowConnectionsBody =>
      'Lit les connexions en tant que root.';

  @override
  String get sharingConnectionsLinuxOnly =>
      'La gestion du partage prend actuellement en charge les serveurs Linux.';

  @override
  String get agentThisDevice => 'Cet appareil';

  @override
  String get agentSource => 'Source';

  @override
  String agentDeleteRemoteTip(String server) {
    return 'La tâche sera supprimée sur $server.';
  }

  @override
  String get agentPlan => 'Planification';

  @override
  String get agentRemoteGone => 'Cette tâche ne se trouve plus sur le serveur.';

  @override
  String agentRemoteReplyHint(String server) {
    return 'Répondre à la tâche sur $server';
  }

  @override
  String agentRemoteStatus(String server, String status) {
    String _temp0 = intl.Intl.selectLogic(status, {
      'queued': 'En attente',
      'running': 'En cours',
      'waiting': 'En attente de votre réponse',
      'done': 'Terminée',
      'failed': 'Échec',
      'cancelled': 'Arrêtée',
      'other': '',
    });
    return '$server · $_temp0';
  }

  @override
  String agentRemoteAlways(String rule) {
    return 'Toujours autoriser $rule';
  }

  @override
  String agentRemoteTypeToRun(String name) {
    return 'Saisissez $name pour exécuter';
  }

  @override
  String get agentRemoteRunAnyway => 'Exécuter quand même';

  @override
  String agentRemoteSudoFor(String user) {
    return 'Mot de passe de $user';
  }

  @override
  String get agentRemoteSudoWrong => 'Mot de passe incorrect';

  @override
  String get agentRemoteSudoRemember => 'Mémoriser pendant 15 minutes';

  @override
  String agentNewOn(String place) {
    return 'Nouvelle conversation : $place';
  }

  @override
  String agentRemoteNewHint(String server) {
    return 'Posez une question à l’agent sur $server ou confiez-lui une tâche.';
  }

  @override
  String get agentModeBypassWarn =>
      'Tout autoriser : les suppressions, redémarrages et modifications de configuration s’exécutent sans demander.';

  @override
  String get webApps => 'Applications web';

  @override
  String get webAppUnhealthy => 'Défaillante';

  @override
  String get webAppDown => 'Hors service';

  @override
  String get webAppInstalling => 'Installation en cours';

  @override
  String get webAppsEmpty =>
      'Aucune application web pour l\'instant. Déployez-les depuis l\'App Store du panneau Monitor.';

  @override
  String get deskAppOpensInPanel => 'S’ouvre dans le panneau';

  @override
  String get webAppVersion => 'Version';

  @override
  String get webAppHomepage => 'Site web';

  @override
  String webAppUpdate(String version) {
    return 'La version $version est disponible. Mettez-la à jour depuis le panneau Monitor.';
  }

  @override
  String noticeStackDown(String app) {
    return '$app est arrêté';
  }

  @override
  String noticeStackDownBody(String services) {
    return 'À l’arrêt : $services.';
  }

  @override
  String get noticeStackDownBodyEmpty => 'Aucun conteneur ne fonctionne.';

  @override
  String noticeStackUnhealthy(String app) {
    return '$app est en mauvais état';
  }

  @override
  String noticeStackUnhealthyBody(String services) {
    return 'Échec du contrôle de santé : $services.';
  }

  @override
  String noticeStackBack(String app) {
    return '$app fonctionne de nouveau';
  }

  @override
  String get noticeStackBackBody => 'Tous les conteneurs fonctionnent.';

  @override
  String noticeStackUpdate(String app) {
    return 'Une mise à jour de $app est disponible';
  }

  @override
  String noticeStackUpdateBody(String project, String version, String current) {
    return '$project $version peut être installé (actuellement : $current).';
  }

  @override
  String noticeStorageArrayDegraded(String array) {
    return '/dev/$array est dégradée';
  }

  @override
  String get noticeStorageArrayDegradedBody =>
      'Un membre est défaillant ou manquant ; la grappe fonctionne sans redondance.';

  @override
  String noticeStorageArrayBack(String array) {
    return '/dev/$array est de nouveau en bon état';
  }

  @override
  String get noticeStorageArrayBackBody => 'Tous les membres fonctionnent.';

  @override
  String noticeStoragePoolUnhealthy(String pool, String health) {
    return 'Le pool $pool est $health';
  }

  @override
  String get noticeStoragePoolUnhealthyBody =>
      'Ouvrez Stockage pour voir quel périphérique est concerné.';

  @override
  String noticeStoragePoolBack(String pool) {
    return 'Le pool $pool est de nouveau en ligne';
  }

  @override
  String get noticeStoragePoolBackBody =>
      'Tous les périphériques fonctionnent.';

  @override
  String noticeStorageDiskFailing(String device) {
    return '$device est défaillant';
  }

  @override
  String get noticeStorageDiskFailingBody =>
      'Le contrôle SMART ou l’autotest a échoué : copiez son contenu ailleurs et remplacez le disque.';

  @override
  String noticeStorageDiskSectors(String device, int count) {
    return '$device a $count secteurs défectueux';
  }

  @override
  String noticeStorageDiskSectorsBody(int was) {
    return 'Il en avait $was. Un disque qui perd des secteurs tombe souvent bientôt en panne.';
  }

  @override
  String noticeStorageMaintenanceFailed(String task) {
    return 'La maintenance du stockage n’a pas été exécutée : $task';
  }

  @override
  String get storageTaskScrub => 'Vérifier les pools et les grappes RAID';

  @override
  String get storageTaskSmartShort => 'Autotest SMART court';

  @override
  String get storageTaskSmartLong => 'Autotest SMART long';

  @override
  String get storageNeedsSudo =>
      'sudo a demandé un mot de passe : lancez le Monitor en tant que root ou autorisez les commandes ci-dessus.';

  @override
  String get monitorTab => 'Monitor';

  @override
  String get monitorOverview => 'Vue d’ensemble';

  @override
  String get monitorNotices => 'Notifications';

  @override
  String get monitorAudit => 'Journal d’audit';

  @override
  String get monitorLive => 'Sessions et appareils';

  @override
  String get monitorNoAgents =>
      'Aucun serveur n’est encore joint par un Monitor.';

  @override
  String get monitorNotOffered =>
      'Cette version du Monitor ne le propose pas. Mettez le Monitor à jour.';

  @override
  String get monitorAlertsNotOffered =>
      'Cette version du Monitor ne signale pas les alertes.';

  @override
  String get monitorAlertsNone => 'Aucune règle ne se déclenche.';

  @override
  String monitorFiringFor(String duration) {
    return 'depuis $duration';
  }

  @override
  String monitorAgentUpdate(String version) {
    return '$version disponible';
  }

  @override
  String monitorUnread(int count) {
    return '$count non lues';
  }

  @override
  String monitorAppsUnwell(int count) {
    return 'Apps en difficulté : $count';
  }

  @override
  String monitorAppsUpdates(int count) {
    return 'Mises à jour d’apps : $count';
  }

  @override
  String get monitorUpdatesOnly => 'Mises à jour seulement';

  @override
  String get monitorNoUpdates => 'Aucune app n’a de mise à jour.';

  @override
  String get monitorNoticesEmpty => 'Aucune notification.';

  @override
  String get monitorMarkAllRead => 'Tout marquer comme lu';

  @override
  String get monitorAuditExec => 'Commandes';

  @override
  String get monitorAuditMachine => 'Gestion de la machine';

  @override
  String get monitorAuditListen => 'Ports en écoute';

  @override
  String get monitorAuditTicket => 'Tickets de connexion';

  @override
  String get monitorAuditPush => 'Canaux de notification';

  @override
  String get monitorAuditAdmin => 'Compte';

  @override
  String get monitorAuditDenied => 'Refusé';

  @override
  String get monitorLoadMore => 'Charger plus';

  @override
  String get monitorLiveSessions => 'Sessions de terminal';

  @override
  String get monitorLiveConnections => 'Connexions';

  @override
  String get monitorLiveWatchTokens => 'Jetons de montre et de widget';

  @override
  String get monitorLiveDevices => 'Appareils connectés';

  @override
  String get monitorLiveDevicesTip =>
      'Un appareil oublié voit sa prochaine connexion comptée dans la limite d’échecs de tout le compte. Il n’est pas déconnecté pour autant : un appareil qui a le mot de passe se reconnecte. Changez le mot de passe pour tenir un appareil à l’écart.';

  @override
  String get monitorLiveAttached => 'Attachée';

  @override
  String get monitorLiveDetached => 'Détachée';

  @override
  String get monitorLiveEnd => 'Terminer';

  @override
  String get monitorLiveRevoke => 'Révoquer';

  @override
  String get monitorLiveForget => 'Oublier';

  @override
  String monitorLiveEndSessionConfirm(String name) {
    return 'Terminer la session de terminal « $name » ? Ce qui y tourne s’arrête.';
  }

  @override
  String monitorLiveEndConnectionConfirm(String name) {
    return 'Terminer la connexion à $name ?';
  }

  @override
  String monitorLiveRevokeConfirm(String name) {
    return 'Révoquer le jeton de $name ? Il ne se met plus à jour tant qu’il n’est pas reconfiguré.';
  }

  @override
  String monitorLiveForgetConfirm(String name) {
    return 'Oublier $name ?';
  }

  @override
  String monitorLiveExpires(String time) {
    return 'Expire : $time';
  }

  @override
  String get monitorLiveStream => 'Connexion relayée';

  @override
  String get monitorLiveAccepted => 'Connexion transférée';

  @override
  String get monitorLiveConsole => 'Console';

  @override
  String monitorAgentsCount(int count) {
    return '$count Monitors';
  }

  @override
  String get monitorStatOnline => 'En ligne';

  @override
  String get monitorStatFiring => 'Alertes actives';

  @override
  String get monitorStatUnread => 'Non lues';

  @override
  String get monitorStatUpdates => 'Mises à jour';

  @override
  String get monitorAuditEmpty => 'Aucune entrée ne correspond.';

  @override
  String get monitorLiveNoSessions =>
      'Aucune session de terminal n’est ouverte.';

  @override
  String get monitorLiveNoConnections => 'Rien n’est transféré ni relayé.';

  @override
  String get monitorLiveNoTokens => 'Aucune montre ni widget n’est associé.';

  @override
  String get monitorLiveNoDevices => 'Aucun appareil ne s’est connecté.';

  @override
  String get monitorUpdateAgent => 'Mettre le Monitor à jour';

  @override
  String get monitorAgentTooOldTip =>
      'L’onglet Monitor donne les étapes pour le mettre à jour.';

  @override
  String get monitorAgentTooOldBody =>
      'ce Monitor date d’avant le mot de passe unique et l’app ne peut pas s’y connecter. Après la mise à jour, son mot de passe est celui de son plus ancien compte administrateur.';

  @override
  String monitorAgentOutdatedBody(String latest, String running) {
    return '$latest est sorti ; ce Monitor exécute $running.';
  }

  @override
  String get monitorUpdateRunHint =>
      'À lancer sur le serveur, avec le compte qui a installé le Monitor :';

  @override
  String get monitorUpdateSshHint =>
      'Le terminal l\'exécute. Si le Monitor est installé pour tout le système et que le terminal passe par SSH, sudo y demande son mot de passe.';

  @override
  String get monitorUpdateNoSsh =>
      'L\'application ne peut pas ouvrir de terminal sur ce serveur : exécutez-la vous-même sur place.';

  @override
  String get monitorUpdateDocker =>
      'Dans Docker ? Récupérez la nouvelle image et recréez le conteneur.';

  @override
  String get monitorUpdateAfter =>
      'Une fois redémarré, actualisez l’onglet Monitor.';

  @override
  String get monitorUpdateInTerminal => 'Lancer dans un terminal';

  @override
  String get monitorHowToUpdate => 'Comment mettre à jour';

  @override
  String get monitorUpdateNix =>
      'Installé par le module NixOS : mettez-le à jour via la configuration du système, puis reconstruisez.';

  @override
  String get noticeAgentUpdate => 'Une mise à jour du Monitor est disponible';

  @override
  String get monitorUpdateLegacyUser => 'Nom du compte';

  @override
  String get monitorUpdateLegacyHint =>
      'ce Monitor se connecte encore avec un nom de compte et un mot de passe : le nom que cette application utilisait (souvent admin) et le mot de passe enregistré.';

  @override
  String get monitorUpdateNow => 'Mettre à jour';

  @override
  String get monitorUpdating => 'Mise à jour…';

  @override
  String get monitorUpdateRestarting =>
      'le Monitor redémarre ; la connexion revient dans quelques secondes…';

  @override
  String monitorUpdateDone(String version) {
    return 'Mis à jour : le Monitor exécute $version.';
  }

  @override
  String get monitorUpdateFailed =>
      'La mise à jour a échoué. Sa sortie est ci-dessus.';

  @override
  String get monitorUpdateAgentHint =>
      'le Monitor exécute l\'installateur à part, donc son redémarrage n\'interrompt pas la mise à jour. La connexion est coupée quelques secondes pendant ce temps ; cette fenêtre suit la mise à jour au-delà du redémarrage.';

  @override
  String get monitorUpdateSudoPassword => 'Mot de passe sudo';

  @override
  String get monitorUpdateSudoHint =>
      'Ici, l\'installateur a besoin de root (un service OpenRC). Le mot de passe sert une fois et n\'est pas enregistré.';

  @override
  String get monitorUpdateSudoRefused => 'sudo a refusé ce mot de passe.';

  @override
  String get monitorUpdateNoAnswer =>
      'le Monitor n\'est pas revenu. Vérifiez-le sur le serveur.';

  @override
  String get keyArrowDown => 'Flèche bas';

  @override
  String get keyArrowLeft => 'Flèche gauche';

  @override
  String get keyArrowRight => 'Flèche droite';

  @override
  String get keyArrowUp => 'Flèche haut';

  @override
  String get keyControl => 'Contrôle';

  @override
  String get keyEscape => 'Échap';

  @override
  String get keyPageDown => 'Page suivante';

  @override
  String get keyPageUp => 'Page précédente';

  @override
  String get termTextView => 'Afficher en texte';

  @override
  String termTextLetGo(int count) {
    return 'Lignes antérieures non conservées : $count';
  }

  @override
  String get systemGroups => 'Groupes';

  @override
  String get userGid => 'GID';

  @override
  String get userGroupMembers => 'Membres';

  @override
  String get userPrimaryMembers => 'Membres principaux';

  @override
  String get userSystemGroup => 'Groupe système';

  @override
  String get userMembersHint => 'alice,bob';

  @override
  String get userRegularGroup => 'Standard';

  @override
  String get termMetricsBar => 'Mesures du serveur sous le terminal';

  @override
  String get termMetricsBarTip =>
      'CPU, mémoire, réseau et disque, comme sur la carte du serveur. Sur téléphone, au-dessus des touches virtuelles.';

  @override
  String get launchFailedTitle => 'ServerBox n\'a pas pu démarrer';

  @override
  String get launchFailedBody =>
      'Copiez l\'erreur ci-dessous et signalez-la dans une issue GitHub, avec les fichiers journaux.';

  @override
  String launchFailedLogs(String path) {
    return 'Journaux : $path';
  }

  @override
  String get reconnect => 'Reconnecter';

  @override
  String get reconnectEndsShell =>
      'Aucune session tmux à rattacher : reconnecter ferme ce shell et tout ce qui s’y exécute encore, et efface sa sortie de l’écran.';

  @override
  String get handedness => 'Main dominante';

  @override
  String get handednessLeft => 'Main gauche';

  @override
  String get handednessRight => 'Main droite';

  @override
  String get handednessTip =>
      'Du côté de la main qui tient l\'appareil, les onglets se placent dans la colonne à côté de la barre d\'état, comme les barres du système.';

  @override
  String get storeUnreadableTitle =>
      'Impossible d\'ouvrir les données précédentes';

  @override
  String get storeUnreadableKeyLost =>
      'La clé qui chiffre les données de ServerBox n\'est plus dans le magasin de clés du système. Cela arrive quand le système réinitialise le magasin de clés, quand le service de trousseau n\'est pas disponible, ou quand les données de l\'app ont été copiées depuis un autre appareil, par exemple avec un outil de migration. Sans cette clé, les données ne peuvent pas être déchiffrées : ServerBox a donc démarré sans données.';

  @override
  String get storeUnreadableKeyRejected =>
      'La clé du magasin de clés du système n\'ouvre pas les données de ServerBox : elles ont été chiffrées avec une autre clé, ou le fichier est endommagé. ServerBox a démarré sans données.';

  @override
  String storeUnreadableKept(String path) {
    return 'L\'ancien fichier est conservé ici :\n$path\nRestaurez une sauvegarde pour récupérer vos serveurs.';
  }

  @override
  String get storeKeyLostAsk =>
      'La clé qui chiffre les données de ServerBox n\'est pas dans le magasin de clés du système. Si le magasin de clés ou le trousseau est seulement indisponible pour le moment, par exemple pas encore déverrouillé, réessayez. Sinon, ServerBox peut démarrer sans données ; l\'ancien fichier est conservé.';

  @override
  String get storeKeyLostStartEmpty => 'Démarrer sans données';

  @override
  String get storeVaultFailedAsk =>
      'Le magasin de clés du système n\'a pas pu déchiffrer la clé qui chiffre les données de ServerBox. Si l\'erreur est ponctuelle, réessayez, au besoin après avoir redémarré l\'appareil. Si elle se produit à chaque fois, les données ne peuvent pas être déchiffrées et ServerBox peut démarrer sans données ; l\'ancien fichier est conservé. Démarrer sans données efface aussi le mot de passe de sauvegarde, les identifiants WebDAV et GitHub et les mots de passe sudo enregistrés.';

  @override
  String get storeVaultFailedRootHint =>
      'Sur un appareil rooté, un module qui intercepte le magasin de clés (comme TrickyStore) provoque cette erreur. Retirez cette application de la liste cible du module, puis démarrez sans données.';

  @override
  String get storeUnreadableVaultFailed =>
      'Le magasin de clés du système n\'a pas pu déchiffrer la clé qui chiffre les données de ServerBox. ServerBox a donc réinitialisé ses entrées dans le magasin de clés et démarré sans données. Le mot de passe de sauvegarde, les identifiants WebDAV et GitHub et les mots de passe sudo enregistrés doivent être saisis à nouveau.';

  @override
  String get hostCertAuthorities => 'Autorités de certification d\'hôte';

  @override
  String get hostCertAuthoritiesTip =>
      'Un hôte dont le certificat a été signé par l\'une d\'elles est approuvé sans demande, comme avec @cert-authority d\'OpenSSH ; les autres hôtes sont demandés à la première connexion, comme avant. Les hôtes sont des motifs séparés par des virgules avec * et ?, et ! pour exclure ; un port autre que 22 est comparé sous la forme [host]:port.';

  @override
  String get hostCertAuthorityInvalid =>
      'Clé publique SSH non prise en charge (ssh-ed25519, ssh-rsa ou ecdsa-sha2-*)';

  @override
  String get hostCertAuthorityNoHosts =>
      'Indiquez les hôtes qu\'elle garantit, par exemple *';

  @override
  String get hostCertAuthorityExists => 'Déjà dans la liste';

  @override
  String get addToHomeScreen => 'Ajouter à l\'écran d\'accueil';

  @override
  String transfersActive(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count transferts',
      one: '1 transfert',
    );
    return '$_temp0';
  }

  @override
  String get syncKeyRotate => 'Remplacer la clé de synchronisation';

  @override
  String get discoverIntro => 'Trouver des machines à ajouter comme serveurs.';

  @override
  String get lan => 'Réseau local';

  @override
  String get discoveryScan => 'Analyser';

  @override
  String get discoveryScanAgain => 'Analyser à nouveau';

  @override
  String get discoveryScanning => 'Analyse…';

  @override
  String discoveryFound(int count) {
    return '$count trouvé(s)';
  }

  @override
  String discoverySelected(int count) {
    return '$count sélectionné(s)';
  }

  @override
  String discoveryAddN(int count) {
    return 'Ajouter $count';
  }

  @override
  String discoveryAddedN(int count) {
    return '$count ajouté(s)';
  }

  @override
  String get discoveryAdded => 'Ajouté';

  @override
  String get discoveryExists => 'Existe déjà';

  @override
  String get localServerNoSsh => 'Sans SSH';

  @override
  String get introWelcome =>
      'État, terminal, fichiers et conteneurs pour les serveurs Linux, Unix et Windows, via SSH ou le Monitor.';

  @override
  String get security => 'Sécurité';

  @override
  String get sshConfig => 'Config SSH';

  @override
  String get tailscaleStopped => 'Tailscale n\'est pas lancé';

  @override
  String get tailscaleStoppedTip =>
      'Installé sur cet appareil, mais connecté à aucun tailnet.';

  @override
  String get cloudflareApiToken => 'Jeton API';

  @override
  String get cloudflareApiTokenTip =>
      'Nécessite Account · Cloudflare Tunnel · Read.';

  @override
  String get discoveryChooseFile => 'Choisir un fichier';

  @override
  String get discoveryOnline => 'En ligne';

  @override
  String get discoveryOffline => 'Hors ligne';

  @override
  String get discoverySelectAll => 'Tout sélectionner';

  @override
  String get discoveryFilter => 'Filtrer par nom ou adresse';

  @override
  String get discoverySameMachine => 'Même machine, plusieurs adresses';

  @override
  String get discoveryPrimaryAddress => 'Adresse principale';

  @override
  String get discoveryAlternateAddress => 'Adresse de secours';

  @override
  String get agentPermsGroup => 'Agent';

  @override
  String get discardUnsaved =>
      'Abandonner les modifications non enregistrées ?';

  @override
  String get syncAuto => 'Synchronisation automatique';

  @override
  String get syncOff => 'Désactivée';

  @override
  String get syncDone => 'Synchronisé';

  @override
  String syncLastAt(String time) {
    return 'Dernière synchronisation $time';
  }

  @override
  String get syncNow => 'Synchroniser maintenant';

  @override
  String syncSwitchBody(String name) {
    return 'La synchronisation automatique avec $name sera désactivée. Les sauvegardes existantes seront conservées.';
  }

  @override
  String get bakPwdSet => 'Défini';

  @override
  String get bakPwdNotSet => 'Non défini';

  @override
  String get syncChannel => 'Canal';

  @override
  String get syncStateFailed => 'Échec de la synchronisation';

  @override
  String get syncStatePassword => 'Mot de passe différent';

  @override
  String get syncStateUpdate => 'Mise à jour requise';

  @override
  String get syncStateRunning => 'Synchronisation…';

  @override
  String syncRefused(String reason) {
    return 'LK Cloud a refusé la synchronisation ($reason)';
  }

  @override
  String get sshAgent => 'ssh-agent';

  @override
  String get sshAgentForward => 'Transférer au serveur';

  @override
  String sshAgentUnset(String name) {
    return 'Aucun socket ssh-agent ne peut être trouvé à partir de $name';
  }

  @override
  String get sshAgentUnsupported =>
      'Cet appareil ne peut pas utiliser de ssh-agent';

  @override
  String sshAgentNotPipe(String path) {
    return 'Sous Windows, un ssh-agent se joint par un named pipe, et $path n\'en est pas un';
  }

  @override
  String sshAgentUnreachable(String path, String reason) {
    return 'Impossible de joindre le ssh-agent à $path : $reason';
  }

  @override
  String get bmcLocator => 'Voyant de localisation';

  @override
  String get bmcBoot => 'Remplacement de démarrage';

  @override
  String get bmcBootDisabled => 'Ordre par défaut';

  @override
  String get bmcBootOnce => 'Prochain démarrage seulement';

  @override
  String get bmcBootContinuous => 'Chaque démarrage';

  @override
  String get bmcBootTarget => 'Périphérique';

  @override
  String get bmcVirtualMedia => 'Média virtuel';

  @override
  String get bmcInsertMedia => 'Insérer';

  @override
  String get bmcEjectMedia => 'Éjecter';

  @override
  String get bmcImageUrl => 'URL de l\'image';

  @override
  String get bmcImageUrlInvalid =>
      'Il faut une URL http(s), NFS ou SMB de l\'image, sans identifiants';

  @override
  String get bmcDrives => 'Disques';

  @override
  String get bmcNoStorage => 'Le service n\'indique aucun stockage';

  @override
  String bmcClearLogConfirm(String log, String server) {
    return 'Vider $log sur $server ?';
  }

  @override
  String get bmcEntriesTruncated =>
      'Seules les entrées les plus récentes sont affichées';

  @override
  String get bmcDrivesTruncated => 'Seuls les premiers disques sont affichés';

  @override
  String get shareStatus => 'Partager l\'état';

  @override
  String get hideServerName => 'Masquer le nom du serveur';

  @override
  String get hideSystemVersion => 'Masquer la version du système';

  @override
  String get average => 'moyenne';

  @override
  String get monitorMcpAccess => 'Accès MCP';

  @override
  String get monitorMcpEndpoint => 'Point de terminaison';

  @override
  String get monitorMcpGlobalPolicy => 'Permissions globales';

  @override
  String get monitorMcpTokens => 'Jetons';

  @override
  String get monitorMcpNewToken => 'Nouveau jeton';

  @override
  String get monitorMcpDays => 'Jours';

  @override
  String get monitorMcpCreated => 'Jeton';

  @override
  String get monitorMcpRevoke => 'Révoquer';

  @override
  String monitorMcpRevokeHint(String name) {
    return 'Révoquer $name ?';
  }

  @override
  String get monitorMcpLastUsed => 'Dernière utilisation';

  @override
  String get monitorMcpNeverUsed => 'Jamais utilisé';

  @override
  String get monitorMcpExpires => 'Expire';

  @override
  String get monitorMcpExpired => 'Expiré';

  @override
  String get monitorMcpNoTokens => 'Aucun jeton';

  @override
  String get monitorMcpAllScopes => 'Toutes les permissions';

  @override
  String get monitorMcpAllowlist => 'Liste blanche';

  @override
  String get monitorMcpScopeRead => 'Lectures';

  @override
  String get monitorMcpScopeFsRead => 'Lire les fichiers';

  @override
  String get monitorMcpScopeFsWrite => 'Écrire les fichiers';

  @override
  String get monitorMcpScopeExec => 'Exécuter des commandes';

  @override
  String get monitorMcpScopeProcess => 'Processus';

  @override
  String get monitorMcpScopeService => 'Services';

  @override
  String get monitorMcpScopeContainer => 'Conteneurs';

  @override
  String get monitorMcpScopeCron => 'Cron';

  @override
  String get monitorMcpScopeVirt => 'Virtualisation';

  @override
  String get monitorMcpScopeStacks => 'Applications web';

  @override
  String get monitorMcpScopePower => 'Alimentation';

  @override
  String get monitorMcpNameRequired => 'Saisissez un nom.';

  @override
  String get monitorMcpScopesRequired => 'Choisissez au moins une permission.';

  @override
  String get monitorMcpPasswordRequired => 'Saisissez le mot de passe.';

  @override
  String get appMcpServer => 'Serveur MCP';

  @override
  String get appMcpClient => 'Outils et client MCP';

  @override
  String get appMcpAddress => 'IPv4:port / [IPv6]:port';

  @override
  String get appMcpRegistry => 'Registre de jetons MCP invalide.';

  @override
  String get appMcpName => 'Saisissez un nom de jeton.';

  @override
  String get appMcpBusy => 'Une modification des jetons est en cours.';

  @override
  String get appMcpProtect => 'Impossible de protéger le registre de jetons.';

  @override
  String get appMcpListenBusy => 'Le serveur MCP change d’état.';

  @override
  String get appMcpInvalidAddress =>
      'Saisissez une adresse IP et un port, par exemple 0.0.0.0:49762 ou [::]:49762.';

  @override
  String get uptimer => 'Uptimer';

  @override
  String get uptimerStatusUp => 'En ligne';

  @override
  String get uptimerStatusDown => 'Hors ligne';

  @override
  String get uptimerStatusMaintenance => 'Maintenance';

  @override
  String get uptimerStatusPaused => 'En pause';

  @override
  String get uptimerStatusUnknown => 'Inconnu';

  @override
  String get uptimerTest => 'Tester';

  @override
  String get uptimerPause => 'Mettre en pause';

  @override
  String get uptimerResume => 'Reprendre';

  @override
  String get uptimerLatency => 'Latence';

  @override
  String get uptimerOutages => 'Pannes';

  @override
  String get uptimerNoOutages => 'Aucune panne';

  @override
  String get uptimerOngoing => 'En cours';

  @override
  String get uptimerUpcoming => 'À venir';

  @override
  String get uptimerInterval => 'Intervalle';

  @override
  String get uptimerTimeout => 'Délai d\'expiration';

  @override
  String get uptimerGracePeriod => 'Délai de grâce';

  @override
  String get uptimerGroup => 'Groupe';

  @override
  String get uptimerDisplayUrl => 'URL affichée';

  @override
  String get uptimerTarget => 'Cible';

  @override
  String get uptimerType => 'Type';

  @override
  String get uptimerPublic => 'Page de statut publique';

  @override
  String get uptimerActive => 'Actif';

  @override
  String get uptimerMethod => 'Méthode';

  @override
  String get uptimerFollowRedirects => 'Suivre les redirections';

  @override
  String get uptimerExpectedStatus => 'Codes d\'état attendus';

  @override
  String get uptimerForbiddenStatus => 'Codes d\'état interdits';

  @override
  String get uptimerHeaders => 'En-têtes';

  @override
  String get uptimerBody => 'Corps';

  @override
  String get uptimerKeyword => 'Mot-clé requis';

  @override
  String get uptimerForbiddenKeyword => 'Mot-clé interdit';

  @override
  String get uptimerMatchContains => 'Contient';

  @override
  String get uptimerMatchRegex => 'Regex';

  @override
  String get uptimerPushUrl => 'URL de push';

  @override
  String get uptimerRotatePushUrl => 'Renouveler l\'URL de push';

  @override
  String uptimerRotatePushUrlConfirm(String name) {
    return 'Renouveler l\'URL de push pour $name ? L\'ancienne URL cessera de fonctionner immédiatement.';
  }

  @override
  String get uptimerPushUrlOnce =>
      'Affichée une seule fois. Enregistrez cette URL avant de fermer.';

  @override
  String get uptimerDowntime => 'Temps d\'arrêt';

  @override
  String get uptimerLoadMore => 'Charger plus';

  @override
  String uptimerMinIntervalHint(int sec) {
    return 'Min. $sec s';
  }

  @override
  String get uptimerSchedule => 'Planification';

  @override
  String get uptimerHttpRequest => 'Requête HTTP';

  @override
  String get uptimerResponseValidation => 'Validation de la réponse';

  @override
  String get sshTooManyKeysWarning =>
      'Sélectionner trop de clés peut atteindre la limite de tentatives d\'authentification du serveur ou déclencher un bannissement IP.';

  @override
  String get webdavRemoveConfirm =>
      'Effacer l\'URL et les identifiants WebDAV enregistrés ? Les sauvegardes distantes ne seront pas supprimées.';

  @override
  String get webdavRemoveActiveConfirm =>
      'Effacer l\'URL et les identifiants WebDAV enregistrés et désactiver la synchronisation automatique ? Les sauvegardes distantes ne seront pas supprimées.';

  @override
  String get sshProxy => 'Proxy';

  @override
  String get sshProxies => 'Proxys';

  @override
  String get sshRouteDirect => 'Direct';

  @override
  String get sshRouteCommand => 'Commande';

  @override
  String get sshRouteTailcat => 'Tailcat';

  @override
  String get tailcatAddress => 'Adresse Tailcat';

  @override
  String get tailcatDerpMapUrl => 'URL de carte DERP personnalisée';

  @override
  String get tailcatAddressInvalid =>
      'Adresse Tailcat invalide (tc... attendu)';

  @override
  String get tailcatDerpMapUrlInvalid =>
      'URL de carte DERP invalide (utilisez https://, ou http:// uniquement pour les hôtes loopback ou privés, sans identifiants intégrés)';

  @override
  String get tailcatScanQr => 'Scanner le QR Tailcat';

  @override
  String get shareOmittedMissingProxy =>
      'Le proxy SSH, car il ne figure pas dans la liste des proxys de cet appareil.';

  @override
  String get shareOmittedTailscale => 'L’association au réseau Tailscale.';

  @override
  String get shareOmittedCloudflareToken =>
      'Le jeton de service Cloudflare, car il n\'est pas encore synchronisé sur cet appareil.';

  @override
  String get settingsCredentials => 'Identifiants';

  @override
  String get tray => 'Barre d\'état';

  @override
  String get mosh => 'Mosh';

  @override
  String get moshTip =>
      'Terminal UDP avec prédiction d\'écho local et itinérance. Nécessite mosh-server et un accès UDP direct.';

  @override
  String get moshPrediction => 'Prédiction';

  @override
  String get moshPredictionAdaptive => 'Adaptative';

  @override
  String get moshPredictionAlways => 'Toujours';

  @override
  String get moshPredictionNever => 'Jamais';

  @override
  String get moshUdpPort => 'Port UDP';

  @override
  String get moshServerPath => 'Chemin de mosh-server';

  @override
  String get moshUnavailableViaProxy =>
      'Indisponible avec un serveur de rebond, un proxy, Tailscale, Tailcat ou ProxyCommand.';

  @override
  String moshLastContactFmt(int sec) {
    return 'Mosh · Dernier contact il y a $sec s';
  }

  @override
  String get moshUseSsh => 'Utiliser SSH';

  @override
  String get moshServerNotFound =>
      'mosh-server est introuvable sur le serveur.';

  @override
  String get moshUdpTimeout =>
      'La négociation UDP a expiré. Vérifiez que les ports UDP 60000–61000 sont ouverts.';

  @override
  String get appleWatchApp => 'Application Watch';

  @override
  String get settingsGroupPreferences => 'Préférences';

  @override
  String get settingsGroupDataAbout => 'Données et à propos';

  @override
  String get syncReset => 'Réinitialiser la synchronisation';

  @override
  String get syncResetLocal => 'Réinitialiser l\'état local';

  @override
  String syncResetLocalTip(String remote) {
    return 'Effacer l\'état local de synchronisation et récupérer à nouveau depuis $remote. Les données cloud sont conservées.';
  }

  @override
  String get syncResetRemote => 'Réinitialiser les données cloud';

  @override
  String syncResetRemoteTip(String remote) {
    return 'Supprimer les données synchronisées et la clé sur $remote, puis téléverser depuis cet appareil.';
  }

  @override
  String syncResetRemoteConfirm(String remote) {
    return 'Supprimer les données synchronisées et la clé de synchronisation sur $remote, puis les renvoyer depuis cet appareil ? Les autres appareils auront besoin du mot de passe de sauvegarde actuel pour se synchroniser à nouveau.';
  }

  @override
  String get aboutOtherApps => 'Autres applications';

  @override
  String get aboutMosaicItDesc =>
      'Masquage de confidentialité hors ligne sur l\'appareil';

  @override
  String get aboutLlmBoxDesc => 'Client IA multimodèle multiplateforme';

  @override
  String get aboutMFuseDesc => 'Utilitaire léger de médias et de fichiers';

  @override
  String get aboutAcknowledgements => 'Remerciements';

  @override
  String get aboutContributors => 'Contributeurs';

  @override
  String get aboutParticipants => 'Participants';

  @override
  String get aboutMapData => 'Données cartographiques';

  @override
  String get tagManage => 'Gérer les tags';

  @override
  String get tagHidden => 'Masqué';

  @override
  String get tagDuplicate => 'Ce tag existe déjà';

  @override
  String get tagHideInstead => 'Masquer à la place';

  @override
  String tagDeleteInUseTip(String tag, int count) {
    return 'Retire #$tag de $count éléments sans supprimer les éléments eux-mêmes.';
  }

  @override
  String tagDeleteUnusedTip(String tag) {
    return 'Aucun élément n\'utilise actuellement #$tag. Désactivez plutôt son interrupteur si vous souhaitez le conserver.';
  }

  @override
  String tagHiddenToast(String tag) {
    return '#$tag masqué';
  }

  @override
  String tagEnabledToast(String tag) {
    return '#$tag activé';
  }

  @override
  String get tagBuiltIn => 'Intégré';

  @override
  String tagEmptyState(String tag) {
    return 'Aucun élément sous #$tag';
  }

  @override
  String tagDeleteHiddenTip(String tag) {
    return 'Aucun élément n\'utilise actuellement #$tag.';
  }

  @override
  String get tagAllHidden => 'Tous les tags sont masqués';

  @override
  String get tailscaleAccount => 'Compte Tailscale';

  @override
  String get tailscaleAccounts => 'Tailscale';

  @override
  String get tailscaleAuthMode => 'Authentification';

  @override
  String get tailscaleAuthInteractive => 'Connexion interactive';

  @override
  String get tailscaleAuthKey => 'Clé d’authentification';

  @override
  String get tailscaleControlUrl => 'URL du serveur de contrôle';

  @override
  String get tailscaleHostname => 'Nom d’hôte du nœud';

  @override
  String get tailscaleEphemeral => 'Nœud éphémère';

  @override
  String get tailscaleSignIn => 'Se connecter';

  @override
  String get tailscaleConnect => 'Connecter';

  @override
  String get tailscaleDisconnect => 'Déconnecter';

  @override
  String get tailscaleLogout => 'Se déconnecter';

  @override
  String get tailscaleLogoutConfirm =>
      'Déconnecter cet appareil du tailnet et effacer son état local de nœud Tailscale ?';

  @override
  String get tailscaleStateConnected => 'Connecté';

  @override
  String get tailscaleStateConnecting => 'Connexion';

  @override
  String get tailscaleStateNeedsLogin => 'Connexion requise';

  @override
  String get tailscaleStateNeedsApproval => 'Approbation requise';

  @override
  String get tailscaleStateDisconnected => 'Déconnecté';

  @override
  String get tailscaleUnavailable =>
      'Tailscale en espace utilisateur n’est pas disponible dans cette version.';

  @override
  String get tailscalePeers => 'Pairs';

  @override
  String get tailscaleNoPeers => 'Aucun pair dans ce tailnet.';

  @override
  String tailscalePeersOnline(int online, int total) {
    return '$online/$total en ligne';
  }

  @override
  String tailscaleViewAllPeers(int count) {
    return 'Tout afficher ($count)';
  }

  @override
  String tailscaleShowMobileDevices(int count) {
    return 'Afficher les mobiles ($count)';
  }

  @override
  String get tailscaleBatchImport => 'Import groupé';

  @override
  String termLiveSessions(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count actives',
      one: '1 active',
    );
    return '$_temp0';
  }

  @override
  String get termNewShellHere => 'Nouveau terminal ici';

  @override
  String get hideHostAndIp => 'Masquer l’hôte et l’IP';

  @override
  String get sharePlainText => 'Texte brut';

  @override
  String get filePreviewHex => 'Hex';

  @override
  String get filePreviewText => 'Texte';

  @override
  String get filePreviewTree => 'Arbre';

  @override
  String get filePreviewFormatted => 'Formaté';

  @override
  String get filePreviewOpenExternal => 'Ouvrir avec l\'application système';

  @override
  String get filePreviewHead => 'Début';

  @override
  String get filePreviewTail => 'Fin';

  @override
  String get filePreviewJumpOffset => 'Aller à l\'offset';

  @override
  String filePreviewTruncated(int count) {
    return 'Affichage des $count premiers éléments';
  }

  @override
  String filePreviewDownloading(String name) {
    return 'Téléchargement de $name';
  }

  @override
  String get filePreviewNotFound => 'Aucun résultat';

  @override
  String get remoteDesktopShortcuts => 'Raccourcis';

  @override
  String get remoteDesktopHideToolbar => 'Masquer la barre';

  @override
  String get remoteDesktopDirect => 'Direct';

  @override
  String get remoteDesktopViaServer => 'Via serveur';

  @override
  String get remoteDesktopRightClick => 'Clic droit';

  @override
  String get remoteDesktopMiddleClick => 'Clic central';

  @override
  String get remoteDesktopHideKeyboard => 'Masquer le clavier';

  @override
  String get settingsNetwork => 'Réseau';

  @override
  String get settingsGroupConnections => 'Connexions';

  @override
  String get smartNoPerm => 'Autorisation requise';

  @override
  String get smartStopSudo => 'Désactiver sudo sans mot de passe';

  @override
  String get smartConfigure => 'Configurer';

  @override
  String get smartPermSheetTitle => 'Configurer l\'accès S.M.A.R.T.';

  @override
  String get smartPermSheetSub =>
      'smartctl doit pouvoir lire les périphériques bloc. Choisissez comment accorder l\'accès sans déclencher d\'e-mails d\'alerte sudo :';

  @override
  String get smartPermTabDisk => 'groupe disk';

  @override
  String get smartPermTabSudo => 'NOPASSWD';

  @override
  String get smartPermDiskNote =>
      'Ajoute le compte au groupe disk et reconnecte SSH pour que le nouveau groupe prenne effet immédiatement.';

  @override
  String get smartPermMonitorDiskNote =>
      'Ajoutez le compte du service Monitor au groupe disk (SATA/SCSI uniquement) et redémarrez le service Monitor pour que le nouveau groupe prenne effet.';

  @override
  String get smartPermSudoNote =>
      'Écrit un fichier sudoers dédié (/etc/sudoers.d/zz-serverbox-smartctl, 0440) et active sudo sans mot de passe pour smartctl.';

  @override
  String get smartPermMonitorSudoNote =>
      'Après l\'écriture de sudoers, définissez SBM_SMARTCTL_SUDO=1 pour le service Monitor et redémarrez-le.';

  @override
  String get smartPermApply => 'Configurer maintenant';

  @override
  String get smartPermApplying => 'Configuration…';

  @override
  String get smartPermApplied => 'Accès S.M.A.R.T. configuré';

  @override
  String get smartPermFailed => 'Échec de la configuration';

  @override
  String get smartPermEnableRecheck => 'Activer et revérifier';

  @override
  String get smartPermRecheck => 'Revérifier';

  @override
  String get smartOpenTerminal => 'Ouvrir un terminal SSH';

  @override
  String permGrantGroupTitle(String group) {
    return 'Accorder l\'accès du groupe $group';
  }

  @override
  String permGrantGroupSub(String group) {
    return 'Ajoutez ce compte au groupe $group et reconnectez SSH pour que l\'accès fonctionne sans demander sudo à chaque fois.';
  }

  @override
  String permGrantGroupNote(String group) {
    return 'Ajoute le compte au groupe $group et reconnecte SSH pour que le nouveau groupe prenne effet immédiatement.';
  }

  @override
  String permGrantGroupApplied(String group) {
    return 'Ajouté au groupe $group';
  }

  @override
  String get routeDialMode => 'Mode de connexion';

  @override
  String get routeDialModeGlobal => 'Suivre le réglage global';

  @override
  String get routeDialModeSequential => 'Séquentiel';

  @override
  String get routeDialModeRace => 'Course';

  @override
  String get routeEditorSimple => 'Simple';

  @override
  String get routeEditorAdvanced => 'Avancé';

  @override
  String get routeAddRoute => 'Ajouter une route';

  @override
  String get routeHop => 'Saut';

  @override
  String get routeHopThroughServer => 'Via un serveur';

  @override
  String get routeHopThisDeviceTailscale => 'Tailscale de cet appareil';

  @override
  String get routePromoteToShared => 'Promouvoir en partagé';

  @override
  String get routeSharedBadge => 'Partagé';

  @override
  String get routePrivateBadge => 'Privé';

  @override
  String get routeUseSharedCredential => 'Utiliser un identifiant partagé';

  @override
  String get routeUseSharedNode => 'Utiliser un nœud partagé';

  @override
  String get routePickServerNode => 'Choisir un point de terminaison';

  @override
  String get sharedCredentials => 'Identifiants partagés';

  @override
  String get sharedNodes => 'Nœuds partagés';

  @override
  String routeAffectedServers(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Affecte $count serveurs',
      one: 'Affecte 1 serveur',
      zero: 'Utilisé par aucun serveur',
    );
    return '$_temp0';
  }

  @override
  String routeAffectedNodes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Utilisé par $count nœuds',
      one: 'Utilisé par 1 nœud',
    );
    return '$_temp0';
  }

  @override
  String routeDeleteServerAffected(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count autres serveurs passent par ce serveur. Leurs routes affectées seront supprimées.',
      one: '1 autre serveur passe par ce serveur. Ses routes affectées seront supprimées.',
    );
    return '$_temp0';
  }

  @override
  String routeDeleteServerLeftEmpty(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count serveurs n\'auront plus aucune route active :',
      one: '1 serveur n\'aura plus aucune route active :',
    );
    return '$_temp0';
  }

  @override
  String get routeDeleteSharedInUseTitle =>
      'Suppression impossible : élément utilisé';

  @override
  String routeDeleteSharedInUseBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Encore référencé par $count serveurs. Retirez d\'abord les références.',
      one: 'Encore référencé par 1 serveur. Retirez d\'abord la référence.',
    );
    return '$_temp0';
  }

  @override
  String routeDeleteSharedNodesInUse(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Encore référencé par $count nœuds. Retirez d\'abord les références.',
      one: 'Encore référencé par 1 nœud. Retirez d\'abord la référence.',
    );
    return '$_temp0';
  }

  @override
  String routeDeleteKeyInUse(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Utilisée par $count identifiants. La suppression retirera cette clé.',
      one: 'Utilisée par 1 identifiant. La suppression retirera cette clé.',
    );
    return '$_temp0';
  }

  @override
  String get routeErrEmpty => 'Ajoutez au moins une route.';

  @override
  String get routeErrNoEnabled => 'Activez au moins une route.';

  @override
  String get routeErrNonDestination =>
      'La destination d\'une route doit être SSH, Monitor ou Local.';

  @override
  String get routeErrLocalNotSole =>
      'Local ne peut pas être activé avec d\'autres routes.';

  @override
  String get routeErrLocalAsVia => 'Local ne peut pas être utilisé comme saut.';

  @override
  String get routeErrDeviceLocalHasVia =>
      'Tailscale, Tailcat et ProxyCommand ne peuvent pas utiliser de saut.';

  @override
  String get routeErrTailcatOnlySsh => 'Tailcat ne prend en charge que SSH.';

  @override
  String get routeErrCommandOnlySsh =>
      'ProxyCommand ne prend en charge que SSH.';

  @override
  String get routeErrViaCycle => 'La chaîne de sauts contient une boucle.';

  @override
  String get routeErrMissingNode => 'Un nœud référencé n\'existe plus.';

  @override
  String get routeErrMissingCredential =>
      'Un identifiant référencé n\'existe plus.';

  @override
  String get routeErrMissingTailscale =>
      'Un compte Tailscale référencé n\'existe plus.';

  @override
  String get routeErrPendingRef =>
      'Un objet référencé est encore en cours de synchronisation.';

  @override
  String get routeErrCredKindMismatch =>
      'Le type d\'identifiant ne correspond pas au nœud.';

  @override
  String get routeErrInvalidOwnership =>
      'Les objets partagés ne peuvent pas référencer d\'objets privés.';

  @override
  String get routeWarnTitle => 'Vérifier les routes avant d\'enregistrer';

  @override
  String get routeWarnSaveAnyway => 'Enregistrer quand même';

  @override
  String routeWarnExcessiveDepth(int depth) {
    return 'La profondeur de la chaîne de sauts ($depth) dépasse 8.';
  }

  @override
  String routeWarnTailnetNoHop(String host) {
    return '$host ressemble à une adresse Tailscale, mais n\'a ni compte Tailscale ni saut.';
  }

  @override
  String routeWarnTailscaleNotInPeers(String host, String account) {
    return '$host ne figure pas parmi les pairs de $account. Si un autre serveur l\'atteint via son propre Tailscale, passez plutôt par ce serveur.';
  }

  @override
  String get routeCanvasTitle => 'Topologie';

  @override
  String get routeCanvasFitView => 'Ajuster la vue';

  @override
  String get routeCanvasAddRouteVia => 'Ajouter un itinéraire via ce saut';

  @override
  String get routeCanvasChangeHop => 'Changer de saut';

  @override
  String get routeCanvasDeviceAnchored => 'Appareil uniquement';

  @override
  String get routeBatchApply => 'Appliquer aux serveurs';

  @override
  String get routeBatchApplyReplace => 'Remplacer les itinéraires';

  @override
  String get routeBatchApplyAppend => 'Ajouter les itinéraires';

  @override
  String get routeBatchKeepEndpoints =>
      'Conserver l\'adresse et les identifiants de chaque serveur';

  @override
  String routeBatchAppliedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Itinéraires appliqués à $count serveurs',
      one: 'Itinéraires appliqués à 1 serveur',
    );
    return '$_temp0';
  }

  @override
  String routeBatchSkippedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count serveurs ignorés',
      one: '1 serveur ignoré',
    );
    return '$_temp0';
  }

  @override
  String get resolved => 'Résolu';

  @override
  String get termTitleFormat => 'Format du titre du terminal';

  @override
  String get termTitleFormatVars => 'Variables';

  @override
  String get termTitleFormatPresets => 'Préréglages';

  @override
  String get termTitleVarDir => 'Dossier court';

  @override
  String get termTitleVarFullDir => 'Chemin complet';

  @override
  String get termTitleVarBin => 'Binaire';

  @override
  String get termTitleVarOsc => 'Titre OSC';

  @override
  String get termTitleVarServer => 'Serveur';

  @override
  String get termTitleVarProto => 'Protocole';

  @override
  String get termTitleModeBlocks => 'Blocs';

  @override
  String get termTitleModeTemplate => 'Modèle';

  @override
  String get termTitleOrder => 'Ordre';

  @override
  String get termTitleSeparator => 'Séparateur';

  @override
  String get termTitleSepSpace => 'Espace';

  @override
  String get termTitleEmptyTrack => 'Appuyez sur un champ ci-dessous';

  @override
  String get sshRouteCloudflare => 'Cloudflare';

  @override
  String get cloudflareHostname => 'Nom d\'hôte personnalisé';

  @override
  String get cloudflareAuthBrowser => 'Connexion navigateur';

  @override
  String get cloudflareAuthServiceToken => 'Jeton de service';

  @override
  String get cloudflareServiceTokenId => 'ID client';

  @override
  String get cloudflareServiceTokenSecret => 'Secret client';

  @override
  String get cloudflareServiceTokenIncomplete =>
      'L\'ID client et le secret client sont tous deux requis';

  @override
  String get cloudflareSignInTitle => 'Cloudflare Access';

  @override
  String get cloudflareOpenBrowser => 'Ouvrir le navigateur';

  @override
  String get cloudflareBrowserNotOpened => 'Le navigateur ne s\'est pas ouvert';

  @override
  String get cloudflareWaitingLogin => 'En attente de connexion...';

  @override
  String get cloudflareSignedIn => 'Connecté';

  @override
  String get cloudflareNotSignedIn => 'Non connecté';

  @override
  String get cloudflareSignInRequired =>
      'Connexion à Cloudflare Access requise';

  @override
  String get cloudflareAccessDenied => 'Cloudflare Access a refusé la requête';

  @override
  String get cloudflareSignOut => 'Déconnexion';

  @override
  String get cloudflareNoPolicy =>
      'Aucune politique Cloudflare Access sur cet hôte';

  @override
  String get cloudflareLoginTimeout =>
      'Délai de connexion à Cloudflare Access dépassé';

  @override
  String get cloudflareMetadataInvalid =>
      'Impossible de vérifier l\'application Cloudflare Access';

  @override
  String get cloudflareInvalidHost => 'Nom d\'hôte Cloudflare Tunnel invalide';

  @override
  String get cloudflareInvalidCredential =>
      'Jeton de service Cloudflare invalide';

  @override
  String get cloudflareTunnelFailed =>
      'Échec de la connexion Cloudflare Tunnel';

  @override
  String get routeErrCloudflareOnlySsh =>
      'Cloudflare Access ne peut transporter que SSH.';

  @override
  String get localShell => 'Shell local';

  @override
  String get localShellNotFound => 'Exécutable du shell introuvable';

  @override
  String get hostHintTailscaleTitle => 'Adresse Tailscale';

  @override
  String get hostHintTailscaleTip =>
      'La connexion directe nécessite un VPN système ; passez en mode Avancé pour utiliser un saut Tailscale.';

  @override
  String get hostHintCloudflareTip =>
      'Passez en mode Avancé pour vous connecter via un saut Cloudflare Access.';

  @override
  String get hostHintTailcatTip =>
      'Passez en mode Avancé pour utiliser cette adresse comme saut Tailcat.';

  @override
  String hostHintUseHop(String hop) {
    return 'Utiliser $hop';
  }

  @override
  String get hostHintSwitchAdvanced => 'Passer en Avancé';

  @override
  String get hostHintProbeCloudflare => 'Tester';

  @override
  String get viewConnectionTrace => 'Voir la trace';

  @override
  String get traceTopology => 'Chemin de route';

  @override
  String get traceTimeline => 'Durée par étape';

  @override
  String get traceThisDevice => 'Appareil';

  @override
  String get traceNotReached => 'Non atteint';

  @override
  String get traceCancelled => 'Annulé';

  @override
  String get traceEmpty => 'Aucune trace en mémoire';

  @override
  String get traceStageTransport => 'transport';

  @override
  String get traceStageVerify => 'vérif.';

  @override
  String get traceStageAuth => 'auth';

  @override
  String get traceStageConfig => 'config';

  @override
  String get traceModeRace => 'Course';

  @override
  String get traceModeSequential => 'Séquentiel';

  @override
  String traceHops(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count sauts',
      one: '1 saut',
    );
    return '$_temp0';
  }

  @override
  String get traceOutcomeOk => 'OK';

  @override
  String get traceOutcomeSkip => 'Ignoré';

  @override
  String get traceNetWifi => 'Wi-Fi';

  @override
  String get traceNetCellular => 'Cellulaire';

  @override
  String get traceNetEthernet => 'Ethernet';

  @override
  String get traceNetVpn => 'VPN';

  @override
  String get traceNetBluetooth => 'Bluetooth';

  @override
  String get traceNetSatellite => 'Satellite';

  @override
  String get traceNetOther => 'Autre';

  @override
  String get traceNetNone => 'Hors ligne';

  @override
  String get traceNetUnknown => 'Inconnu';

  @override
  String get traceFailUnreachable => 'Injoignable';

  @override
  String get traceFailVerifyMismatch => 'Clé différente';

  @override
  String get traceFailFirstContact => 'Non vérifié';

  @override
  String get traceFailAuth => 'Échec d\'auth';

  @override
  String get traceFailProxyDenial => 'Proxy refusé';

  @override
  String get traceFailUserDecision => 'Annulé';

  @override
  String get traceFailConfig => 'Erreur de config.';

  @override
  String get traceNodeLocal => 'Local';
}
