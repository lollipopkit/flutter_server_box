// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'l10n.dart';

// ignore_for_file: type=lint

/// The translations for Spanish Castilian (`es`).
class AppLocalizationsEs extends AppLocalizations {
  AppLocalizationsEs([String locale = 'es']) : super(locale);

  @override
  String get crashCollect => 'Datos de diagnóstico';

  @override
  String get crashCollectIntro =>
      'ServerBox registra información durante su ejecución para ayudarnos a investigar y solucionar problemas.';

  @override
  String get crashCollectNone => 'Nada';

  @override
  String get crashCollectNoneTip =>
      'El informe solo se guarda en este dispositivo. Si la app falla, puedes enviarlo manualmente.';

  @override
  String get crashCollectBasic => 'Información básica';

  @override
  String get crashCollectBasicTip =>
      'Solo se incluye información sobre el fallo; no se incluyen registros ni datos de rendimiento. **Esta información nos ayuda a mejorar la app y corregir errores.**';

  @override
  String get crashCollectFooter =>
      'Sea cual sea el nivel elegido, al registrar la información se sustituyen los nombres, las direcciones y los nombres de usuario de servidores conocidos por marcadores. Puedes cambiar el nivel de recopilación más adelante en Ajustes.';

  @override
  String get privacy => 'Privacidad';

  @override
  String get privacyPolicy => 'Política de privacidad';

  @override
  String get crashLastRunFailed =>
      'ServerBox se cerró inesperadamente durante la última ejecución.';

  @override
  String get crashReportTitle => 'Informe de fallo';

  @override
  String get crashReportHint =>
      'Este es el registro de la ejecución anterior. Los nombres y direcciones de servidor conocidos se han sustituido por marcadores, pero pueden quedar otros datos. Lee el informe detenidamente antes de enviarlo.';

  @override
  String get crashReportSubmit => 'Copiar e informar';

  @override
  String get preReleaseUpdates => 'Recibir actualizaciones preliminares';

  @override
  String get addSystemPrivateKeyTip =>
      'Actualmente no hay ninguna llave privada, ¿quieres agregar la que viene por defecto en el sistema (~/.ssh/id_rsa)?';

  @override
  String get added2List => 'Añadido a la lista de tareas';

  @override
  String get askAi => 'Preguntar a la IA';

  @override
  String get askAiInsertTerminal => 'Insertar en el terminal';

  @override
  String get remoteDesktop => 'Escritorio remoto';

  @override
  String get askAiRiskReadOnly => 'Solo lectura';

  @override
  String get askAiRiskCaution => 'Modifica el sistema';

  @override
  String get askAiRiskUnvetted => 'Host no verificado';

  @override
  String get askAiRiskDestructive => 'Riesgo alto';

  @override
  String get askAiHistory => 'Historial de conversaciones';

  @override
  String get askAiNewConversation => 'Nueva conversación';

  @override
  String get askAiUntitledConversation => 'Sin título';

  @override
  String get askAiRenameConversation => 'Renombrar conversación';

  @override
  String get askAiDeleteConversationTitle => '¿Eliminar esta conversación?';

  @override
  String get askAiDeleteConversationTip =>
      'La borra de este dispositivo. No se puede deshacer.';

  @override
  String get agentNoConversations => 'No hay conversaciones guardadas';

  @override
  String get agentClearTerminalHistoryTitle =>
      '¿Borrar las conversaciones de este terminal?';

  @override
  String get agentClearTerminalHistoryTip =>
      'Las conversaciones del terminal de este servidor se eliminarán de este dispositivo. Esta acción no se puede deshacer.';

  @override
  String get agentClearAllHistoryTitle =>
      '¿Borrar todas las conversaciones de este dispositivo?';

  @override
  String get agentClearAllHistoryTip =>
      'Se eliminarán todas las conversaciones del Agent en este dispositivo, incluidas las del terminal de cada servidor. Esta acción no se puede deshacer.';

  @override
  String get agentTransfer => 'Importar o exportar';

  @override
  String get agentExportMarkdown => 'Exportar como Markdown';

  @override
  String get agentExportJson => 'Exportar como JSON';

  @override
  String get agentExportListMarkdown => 'Exportar lista como Markdown';

  @override
  String get agentExportListJson => 'Exportar lista como JSON';

  @override
  String get agentExportAll => 'Exportar todas las conversaciones';

  @override
  String get agentImport => 'Importar conversaciones';

  @override
  String get agentImportInvalid =>
      'Este archivo no es una exportación de conversaciones del Agent.';

  @override
  String get agentImportNone => 'No hay conversaciones nuevas para importar.';

  @override
  String agentImportResult(int imported, int skipped) {
    return 'Se importaron $imported. Se omitieron $skipped que ya existían.';
  }

  @override
  String get agentSshTerminal => 'Terminal';

  @override
  String get agentCommandMayStillRun =>
      'Es posible que el comando detenido siga ejecutándose en el servidor.';

  @override
  String get agentToolShell => 'Shell';

  @override
  String get agentToolReadFile => 'Leer archivo';

  @override
  String get agentToolWriteFile => 'Escribir archivo';

  @override
  String get floatOverTabs => 'Flotar sobre otras pestañas';

  @override
  String get agentToolSshConnect => 'Conectar por SSH';

  @override
  String get agentToolSshDisconnect => 'Desconectar SSH';

  @override
  String get agentSshConnectTitle => 'Conectar a un host nuevo';

  @override
  String get agentAuthMethod => 'Autenticación';

  @override
  String get agentSshConnectTip =>
      'El Agent solicita establecer una conexión SSH. Introduce aquí la contraseña.';

  @override
  String get agentAdHocSessions => 'Conexiones temporales';

  @override
  String get agentSaveServerTitle => 'Guardar como servidor';

  @override
  String get agentSaveServerTip =>
      'La información de este host y la contraseña que introduzcas se guardarán en este dispositivo.';

  @override
  String get agentMonitorOptional => 'Monitor (opcional)';

  @override
  String get authFailTip => 'Fallo de autenticación. Comprueba los datos';

  @override
  String get autoConnect => 'Conexión automática';

  @override
  String get autoRun => 'Ejecución automática';

  @override
  String get autoUpdateHomeWidget =>
      'Actualizar automáticamente el widget del escritorio';

  @override
  String get availableTabs => 'Pestañas disponibles';

  @override
  String get backupEncrypted => 'El respaldo está encriptado';

  @override
  String get backupPassword => 'Contraseña de respaldo';

  @override
  String get backupPasswordRemoveSynced =>
      'Se eliminará la contraseña de copia de seguridad en todos los dispositivos que usen el mismo Llavero de iCloud. La sincronización se pausará hasta que se configure una nueva contraseña.';

  @override
  String get backupPasswordRemoved => 'Contraseña de respaldo eliminada';

  @override
  String get backupPasswordSet => 'Contraseña de respaldo establecida';

  @override
  String get backupPasswordTip =>
      'Cifra las copias de seguridad y los datos sincronizados. Todos los dispositivos deben usar la misma contraseña; si la cambias en uno, introduce la nueva en los demás.';

  @override
  String get backupPasswordRequired =>
      'Las copias de seguridad requieren una contraseña de copia';

  @override
  String get backupPasswordWrong => 'Contraseña de respaldo incorrecta';

  @override
  String get connectAll => 'Conectar todo';

  @override
  String get disconnectAll => 'Desconectar todo';

  @override
  String get distIcon => 'Marcas de distribución';

  @override
  String get distIconIntroLegal =>
      'Una marca solo indica lo que este dispositivo leyó del sistema remoto, información que puede ser errónea o estar desactualizada, y no identifica ni un derivado, ni una recompilación, ni una versión concreta. Cuando no se puede identificar, se dibuja un icono genérico.\n\nCada marca es una marca registrada de su respectivo propietario y aquí solo se usa para referirse al sistema que identifica.';

  @override
  String get distIconTip =>
      'Mostrar junto a cada servidor una pequeña marca del sistema que parece estar ejecutando';

  @override
  String get distNameMap => 'Correspondencia de nombres';

  @override
  String get distNameMapTip =>
      'Configúralo solo si el archivo del icono de una distribución tiene un nombre distinto en el servidor donde se aloja. La clave es el nombre que usa la app y el valor, el nombre real del archivo. Déjalo vacío si no falta ningún icono.';

  @override
  String get logoUrl => 'URL del logotipo';

  @override
  String get logoUrlTip =>
      'La imagen grande en la parte superior de la página de un servidor, en sus propios colores.';

  @override
  String get globe => 'Globo';

  @override
  String get locationTip =>
      'Dónde se dibuja este servidor en el globo. Latitud y luego longitud, en grados — por ejemplo 39.9042, 116.4074.';

  @override
  String get markUrl => 'URL de la marca';

  @override
  String get markUrlTip =>
      'La marca pequeña junto al nombre de un servidor en las listas. Vacío: ninguna.\n\nNo es la misma imagen que el logotipo';

  @override
  String get navTabMenuTip =>
      'Mantén pulsada una pestaña o haz clic en ella con el botón derecho para conectar o desconectar de una vez todos sus servidores.';

  @override
  String nTags(int count) {
    return '$count etiquetas';
  }

  @override
  String get remoteBackupPasswordRequired =>
      'Las copias de seguridad remotas requieren una contraseña de copia no vacía';

  @override
  String get monitorHttpsRequired =>
      'Un Monitor remoto necesita HTTPS, salvo que se permita HTTP para él.';

  @override
  String get monitorAllowInsecureHttp => 'Permitir HTTP';

  @override
  String get plainHttpTitle => 'Este Monitor usa HTTP sin cifrar';

  @override
  String get plainHttpTip =>
      'La contraseña y todos los datos que solicita la app se transmitirán sin cifrar. No se enviarán datos hasta que permitas la conexión.';

  @override
  String get allowForThisServer => 'Permitir para este servidor';

  @override
  String get viewError => 'Ver el error';

  @override
  String get copyConnectionTrace => 'Copiar traza';

  @override
  String get monitorAllowInsecureHttpTip =>
      'Solo en una red privada de confianza que cifre el transporte por sí misma, como Tailscale';

  @override
  String monitorHttpTip(String url) {
    return 'Consulta el estado de este servidor mediante la API HTTP del **Monitor**, en lugar de ejecutar comandos por SSH.\n\nPrimero hay que instalar el Monitor en el servidor; es lo que hace posibles los gráficos, la app del reloj y los widgets de la pantalla de inicio.\n\n[Cómo instalar el Monitor]($url)';
  }

  @override
  String get backupThemesNotRestored =>
      'Restaurado todo, excepto estos temas. Vuelve a instalarlos desde la tienda de temas o desde el archivo de origen.';

  @override
  String get icloudBackupStateConflict => 'Conflicto detectado';

  @override
  String get bgRun => 'Ejecución en segundo plano';

  @override
  String get bgRunTip =>
      'Este interruptor solo indica que la aplicación intentará correr en segundo plano, si puede hacerlo o no depende de si tiene el permiso correspondiente. En Android puro, por favor desactiva la “optimización de batería” para esta app, en MIUI por favor cambia la estrategia de ahorro de energía a “Sin restricciones”.';

  @override
  String get trayReadings => 'Lecturas';

  @override
  String get trayChart => 'Gráfico';

  @override
  String get trayChartNone => 'Ninguno';

  @override
  String get trayCompact => 'Filas compactas';

  @override
  String get trayCompactTip =>
      'Una línea por servidor, sin el gráfico. Linux siempre utiliza un diseño de una sola línea porque su menú del panel se envía mediante D-Bus, que transporta una etiqueta en lugar de un diseño personalizado; aun así, puede incluir el gráfico seleccionado como imagen.';

  @override
  String get trayKeepRunning => 'Seguir ejecutándose en la bandeja';

  @override
  String get trayKeepRunningTip =>
      'Al cerrar la ventana, la aplicación permanece en la bandeja del sistema y sigue supervisando tus servidores. Desactiva esta opción para que el botón de cierre termine la aplicación.';

  @override
  String get desktopStartup => 'Inicio';

  @override
  String get launchAtLogin => 'Iniciar al iniciar sesión';

  @override
  String get startMinimized => 'Iniciar minimizado en la bandeja';

  @override
  String get bgRunNeedsNotification =>
      'Para ejecutarse en segundo plano hace falta una notificación permanente, y esta app no tiene permiso de notificaciones. Toca para concederlo.';

  @override
  String get clearAllStatsContent =>
      '¿Estás seguro de que quieres limpiar todas las estadísticas de conexión del servidor? Esta acción no se puede deshacer.';

  @override
  String get clearAllStatsTitle => 'Limpiar todas las estadísticas';

  @override
  String get clearAllSettings => 'Borrar todos los ajustes';

  @override
  String clearServerStatsContent(String serverName) {
    return '¿Estás seguro de que quieres limpiar las estadísticas de conexión del servidor \"$serverName\"? Esta acción no se puede deshacer.';
  }

  @override
  String clearServerStatsTitle(String serverName) {
    return 'Limpiar estadísticas de $serverName';
  }

  @override
  String get clearThisServerStats => 'Limpiar estadísticas de este servidor';

  @override
  String get closeAfterSave => 'Guardar y cerrar';

  @override
  String get collapseUITip =>
      '¿Colapsar por defecto las listas largas en la UI?';

  @override
  String get connectionDetails => 'Detalles de conexión';

  @override
  String get connectionStats => 'Estadísticas de conexión';

  @override
  String get connectionStatsDesc =>
      'Ver la tasa de éxito de conexión del servidor e historial';

  @override
  String get containerTrySudoTip =>
      'Por ejemplo, si en la app has configurado el usuario aaa, pero Docker está instalado con el usuario root, activa esta opción.';

  @override
  String get containerSudoPasswordRequired =>
      'Se necesita la contraseña de sudo para acceder a Docker. Introdúcela.';

  @override
  String get containerSudoPasswordIncorrect =>
      'La contraseña de sudo es incorrecta o esta cuenta no tiene permiso para usar sudo. Inténtalo de nuevo.';

  @override
  String get copyPath => 'Copiar ruta';

  @override
  String get customCmd => 'Comandos personalizados';

  @override
  String get deleteServers => 'Eliminar servidores en lote';

  @override
  String get deleteDirRecursive => 'Eliminar la carpeta y todo su contenido';

  @override
  String get dirEmpty => 'Asegúrate de que el directorio esté vacío';

  @override
  String get discoverSshServers => 'Buscar servidores SSH';

  @override
  String get discoveryFailed => 'Falló el descubrimiento';

  @override
  String get distro => 'Distribución';

  @override
  String get diskHealth => 'Salud del disco';

  @override
  String dl2Local(String fileName) {
    return '¿Descargar $fileName a local?';
  }

  @override
  String get dockerEmptyRunningItems =>
      'No hay contenedores en ejecución.\nEsto podría deberse a que:\n- El usuario con el que se instaló Docker es diferente al configurado en la app\n- La variable de entorno DOCKER_HOST no se ha leído correctamente. Puedes obtenerla ejecutando `echo \$DOCKER_HOST` en el terminal.';

  @override
  String get dockerProjectOther => 'Otros';

  @override
  String get dockerPruneTip =>
      'Elimina los datos no utilizados para liberar espacio en disco';

  @override
  String get editVirtKeys => 'Teclas virtuales';

  @override
  String get editorHighlightTip =>
      'El rendimiento del resaltado de código es bastante pobre actualmente, puedes elegir desactivarlo para mejorar.';

  @override
  String get envVars => 'Variable de entorno';

  @override
  String get extraArgs => 'Argumentos extra';

  @override
  String fileTooLarge(String file, String size, String sizeMax) {
    return 'El archivo “$file” ocupa $size, por encima del límite de $sizeMax.';
  }

  @override
  String changedElsewhereOverwrite(String name) {
    return '\'$name\' se modificó en otro lugar después de abrirse. ¿Sobrescribirlo?';
  }

  @override
  String fileChangedOverwrite(String file) {
    return '\'$file\' cambió en el servidor después de abrirse. ¿Sobrescribirlo?';
  }

  @override
  String get fileDirGone => 'Esta carpeta ya no está aquí';

  @override
  String get fileDirGoneTip => 'Se eliminó o se renombró';

  @override
  String get fullScreen => 'Pantalla completa';

  @override
  String get fullScreenAllServers => 'Todos los servidores';

  @override
  String get fullScreenOneServer => 'Un servidor';

  @override
  String fullScreenConnectedFmt(int connected, int total) {
    return '$connected / $total conectados';
  }

  @override
  String get fullScreenExit => 'Salir de pantalla completa';

  @override
  String get fullScreenJitter => 'Protección contra quemado';

  @override
  String get fullScreenTip =>
      '¿Debe habilitarse el modo de pantalla completa cuando el dispositivo se rote al modo horizontal? Esta opción solo se aplica a la pestaña del servidor.';

  @override
  String get goto => 'Ir a';

  @override
  String get homeTabs => 'Pestañas de inicio';

  @override
  String get homeTabsCustomizeDesc =>
      'Personaliza qué pestañas aparecen en la página de inicio y su orden';

  @override
  String get image => 'Imagen';

  @override
  String get macDmgImportDenied =>
      'macOS no dejó leer los datos de la versión anterior';

  @override
  String get macDmgImported => 'Datos de la versión anterior importados';

  @override
  String get macDmgImportFailed =>
      'No se pudieron leer los datos de la versión anterior';

  @override
  String get macDmgTitle => 'Versión DMG';

  @override
  String get showHiddenFiles => 'Mostrar archivos ocultos';

  @override
  String get sshKeyAlgorithm => 'Algoritmo';

  @override
  String get sshKeyComment => 'Comentario';

  @override
  String get sshKeyGenerate => 'Generar par de claves';

  @override
  String get sshKeyGenerating => 'Generando…';

  @override
  String sshKeyLockedFmt(String name) {
    return 'La clave privada [$name] no se ha desbloqueado.';
  }

  @override
  String get sshKeyPassphraseTip =>
      'Opcional. Una clave con frase de contraseña se guarda cifrada y se pide la primera vez que una conexión la usa.';

  @override
  String get sshKeyPassphraseWrong => 'Frase de contraseña incorrecta.';

  @override
  String get sshKeyPublicKey => 'Clave pública';

  @override
  String get sshKeyPublicKeyTip =>
      'Añade esta línea a ~/.ssh/authorized_keys en el servidor.';

  @override
  String get sshKeyRecommended => 'Recomendado';

  @override
  String get rememberKeyPassphrase => 'Recordar frases de contraseña de claves';

  @override
  String get rememberKeyPassphraseTip =>
      'Guarda las frases de contraseña de las claves privadas cifradas para no tener que volver a introducirlas tras reiniciar. Al desactivarlo, se eliminan las frases guardadas en este dispositivo.';

  @override
  String sshKeyUnlockTip(String name) {
    return 'Introduce la frase de contraseña de la clave privada [$name].';
  }

  @override
  String get ungrouped => 'Sin agrupar';

  @override
  String get containerReclaimable => 'Recuperable';

  @override
  String get unused => 'Sin usar';

  @override
  String get dangling => 'Colgante';

  @override
  String get pruneUnusedImages => 'Limpiar imágenes sin usar';

  @override
  String get pruneDanglingImages => 'Limpiar imágenes colgantes';

  @override
  String get pruneImages => 'Limpiar imágenes';

  @override
  String get unusedTaggedImages => 'Etiquetadas sin usar';

  @override
  String get pruneDanglingImagesTip => 'Elimina solo las imágenes colgantes.';

  @override
  String get pruneUnusedImagesTip =>
      'También elimina imágenes etiquetadas que ningún contenedor utiliza.';

  @override
  String get includeUnusedVolumesTip =>
      'También elimina volúmenes que ningún contenedor utiliza.';

  @override
  String get pruneCommandPreview => 'Vista previa del comando';

  @override
  String get pruneForceSshTip =>
      '-f omite la confirmación interactiva y siempre está activado al ejecutar por SSH.';

  @override
  String get pruneVolumes => 'Limpiar volúmenes';

  @override
  String get pruneUnusedData => 'Limpiar datos sin usar';

  @override
  String get pull => 'Extraer';

  @override
  String get invalidHostFormat =>
      'Formato de host no válido. Solo se permiten caracteres de IPv4, IPv6 y dominios.';

  @override
  String nameAlreadyExistsFmt(String name) {
    return '«$name» ya existe';
  }

  @override
  String get noJumpServerAvailable =>
      'No hay ningún servidor de salto disponible.';

  @override
  String get keepForeground => '¡Por favor, mantén la app en primer plano!';

  @override
  String get keepStatusWhenErr => 'Mantener el estado anterior del servidor';

  @override
  String get keepStatusWhenErrTip =>
      'Solo aplica cuando hay errores al ejecutar scripts';

  @override
  String get keyAuth => 'Autenticación con llave';

  @override
  String get lastFailure => 'Último fallo';

  @override
  String get lastSuccess => 'Último éxito';

  @override
  String get letterCache => 'Entrada normal del teclado';

  @override
  String get letterCacheTip =>
      'Cuando está activado, la entrada pasa por el IME normal, lo que puede evitar avisos de teclado seguro en el terminal en algunos sistemas.';

  @override
  String get linuxShellTip =>
      'Con qué shell arranca un terminal. Vacío restaura /bin/sh.';

  @override
  String get linuxDnsTip =>
      'Servidores DNS. Déjalo vacío para usar los valores predeterminados.';

  @override
  String get linuxMirrorTip =>
      'Mirror de paquetes de la distribución seleccionada. Déjalo vacío para usar el predeterminado.';

  @override
  String linuxMirrorOf(String distro) {
    return 'Mirror de $distro';
  }

  @override
  String madeWithLove(String myGithub) {
    return 'Hecho con ❤️ por $myGithub';
  }

  @override
  String get maxRetryCount =>
      'Número máximo de intentos de reconexión al servidor';

  @override
  String get mirror => 'Espejo';

  @override
  String get needRestart => 'Necesita reiniciar la app';

  @override
  String get newContainer => 'Crear contenedor nuevo';

  @override
  String get noConnectionStatsData =>
      'No hay datos de estadísticas de conexión';

  @override
  String get noPrivateKeyTip =>
      'La clave privada no existe, puede haber sido eliminada o hay un error de configuración.';

  @override
  String get noPromptAgain => 'No volver a preguntar';

  @override
  String get openLastPath => 'Abrir el último camino';

  @override
  String get openLastPathTip =>
      'Los diferentes servidores tendrán diferentes registros, y lo que se registra es la ruta de salida';

  @override
  String get parseContainerStatsTip =>
      'El análisis del estado de uso de Docker es bastante lento';

  @override
  String get privateKey => 'Llave privada';

  @override
  String privateKeyNotFoundFmt(String keyId) {
    return 'No se encontró la clave privada [$keyId].';
  }

  @override
  String get bmcPowerOnAction => 'Encender';

  @override
  String get bmcShutdown => 'Apagar';

  @override
  String get bmcForceOff => 'Forzar apagado';

  @override
  String get restart => 'Reiniciar';

  @override
  String get bmcPowerCycle => 'Ciclo de energía';

  @override
  String bmcPowerConfirm(String server, String resetType) {
    return '¿Enviar esto a $server? Se pedirá \"$resetType\" al servicio';
  }

  @override
  String get bmcPowerDone => 'El estado de energía cambió';

  @override
  String get bmcPowerAccepted =>
      'Aceptado, pero el estado de energía no ha cambiado. Una operación suave depende del sistema operativo';

  @override
  String get bmcPowerUnsupported =>
      'Este servicio no admite este tipo de operación.';

  @override
  String get bmcUnauthorized => 'El BMC rechazó la cuenta';

  @override
  String get bmcAccountMissing =>
      'No hay ninguna cuenta configurada para este BMC';

  @override
  String get bmcPowerOn => 'Encendido';

  @override
  String get bmcPowerOff => 'Apagado';

  @override
  String get bmcCertRejected =>
      'Certificado rechazado: revísalo en los ajustes del servidor';

  @override
  String get bmcNotAService => 'No hay servicio Redfish en esta dirección';

  @override
  String get bmcNoSystem => 'El servicio no ha informado de ningún sistema.';

  @override
  String get bmcSensorsTruncated => 'Solo se muestran los primeros sensores';

  @override
  String get bmcMultipleSystems => 'Solo se muestra el primer sistema';

  @override
  String get bmcTip =>
      'El BMC es un ordenador aparte en la placa base, accesible cuando el sistema operativo del host no lo está. Configurado aquí, informa del estado de energía y de los sensores de hardware mientras el servidor está apagado o bloqueado. Necesita Redfish, presente en la mayoría del hardware empresarial desde alrededor de 2016.';

  @override
  String get bmcCert => 'Certificado';

  @override
  String get bmcCertPinned => 'Revisado y fijado';

  @override
  String get bmcCertUnreviewed =>
      'Aún sin revisar: toca para ver el certificado';

  @override
  String get bmcCertExpired => 'Caducado.';

  @override
  String get bmcAddrInvalid =>
      'La dirección del BMC debe ser una URL, p. ej. https://10.0.0.9';

  @override
  String privateKeyFileUnreadable(String path, String reason) {
    return 'No se puede leer el archivo de clave privada $path: $reason';
  }

  @override
  String get pushToken => 'Token de notificaciones';

  @override
  String get liveActivity => 'Actividad en vivo';

  @override
  String get liveActivityTip =>
      'Muestra las sesiones de terminal en la pantalla bloqueada y en Dynamic Island. El nombre del servidor y el estado de la conexión se muestran allí sin desbloquear el dispositivo.';

  @override
  String get liveActivitySystemDisabled =>
      'iOS no lo permite. Los interruptores están en Ajustes › ServerBox › Actividades en vivo y Ajustes › Face ID y código › Actividades en vivo.';

  @override
  String get proxyCommandNeedsLinux =>
      'ProxyCommand se ejecuta en el entorno Linux de este dispositivo. Instala primero un sistema Linux.';

  @override
  String get pvePasswordRequired =>
      'Se requiere la contraseña de PVE. Configúrala en los ajustes del servidor.';

  @override
  String get pveOtpRequired =>
      'Este servidor PVE tiene la autenticación en dos pasos activada. Introduce el código OTP.';

  @override
  String get pveOtpCodeRequired => 'Se requiere el código OTP.';

  @override
  String get pveOtpVerificationFailed =>
      'Falló la verificación del OTP. Inténtalo con un código nuevo.';

  @override
  String get pveOtpTitle => 'Verificación OTP';

  @override
  String get pveOtpLabel => 'Código OTP';

  @override
  String get pveInvalidResponseBody =>
      'El inicio de sesión de PVE devolvió un cuerpo de respuesta no válido.';

  @override
  String get pveInvalidResponseData =>
      'La respuesta de inicio de sesión de PVE no contiene un campo data válido.';

  @override
  String get pveMissingAuthTicket =>
      'El inicio de sesión de PVE se completó, pero no se devolvió ningún ticket de autenticación.';

  @override
  String get pveLoadingConnect => 'Conectando...';

  @override
  String get pvePassword => 'Contraseña de PVE';

  @override
  String get pvePasswordHint =>
      'También es necesaria cuando se usa autenticación SSH con clave.';

  @override
  String get read => 'Leer';

  @override
  String get recentConnections => 'Conexiones recientes';

  @override
  String get rememberPwdInMem => 'Recordar contraseña en la memoria';

  @override
  String get rememberPwdInMemTip =>
      'Esta contraseña se necesita para gestionar contenedores, suspender el sistema y otras operaciones.';

  @override
  String get remotePath => 'Ruta remota';

  @override
  String rootfsUpdateTip(
    String distro,
    String installed,
    String latest,
    String pm,
  ) {
    return 'Actualmente está instalado $distro $installed; está disponible $latest. La actualización vuelve a descargar y sustituye todo el contenedor, por lo que se perderán los datos de $pm.';
  }

  @override
  String linuxSystemInUse(String name) {
    return 'Cierra los terminales de $name antes de borrarlo';
  }

  @override
  String get rootfsSubtitle =>
      'Un espacio de usuario Linux en este dispositivo';

  @override
  String rootfsInstallTip(String distro, String version, int size) {
    return 'Descarga $distro $version (unos $size MB) y lo descomprime en este dispositivo.';
  }

  @override
  String get sameIdServerExist => 'Ya existe un servidor con el mismo ID.';

  @override
  String get second => 'Segundo';

  @override
  String get serverFilesUnavailableTip =>
      'Necesitas conectarte a este servidor por SSH o instalar Monitor y activar su API de archivos.';

  @override
  String get back => 'Atrás';

  @override
  String get history => 'Historial';

  @override
  String get homeDir => 'Inicio';

  @override
  String selected(int count) {
    return '$count seleccionados';
  }

  @override
  String get sendTo => 'Enviar a…';

  @override
  String get serverFuncBtns => 'Botones de función del servidor';

  @override
  String get serverOrder => 'Orden del servidor';

  @override
  String get serverOverview => 'Resumen de servidores';

  @override
  String get serverOverviewTip =>
      'Muestra el resumen en la parte superior de la lista de servidores y la barra de servidores sobre uno abierto';

  @override
  String get serverTabEmpty => 'Aún no hay servidores';

  @override
  String get serverTabConnBadge =>
      'Número de conexiones en la pestaña del servidor';

  @override
  String get serverTabConnBadgeTip =>
      'Número de servidores conectados, por ejemplo, 2/4.';

  @override
  String get serverTabRequired =>
      'La pestaña del servidor no se puede eliminar';

  @override
  String get shareCodeHint =>
      'Comunica estos dígitos al destinatario por separado. No están incluidos en el código QR.';

  @override
  String get shareCodePrompt => 'Código de 6 dígitos';

  @override
  String get shareCodeTitle => 'Código de un solo uso';

  @override
  String get shareExpired =>
      'Este contenido compartido ha caducado. Solicita uno nuevo.';

  @override
  String get shareImportFile => 'Desde un archivo compartido';

  @override
  String get shareImportTitle => 'Importar servidor compartido';

  @override
  String get shareIncludesKey =>
      'El contenido compartido incluye la clave privada.';

  @override
  String get shareOmittedBmc =>
      'Las credenciales de BMC. La dirección está incluida, pero las credenciales no.';

  @override
  String get shareOmittedJump =>
      'El servidor de salto, porque está guardado como otro servidor en este dispositivo.';

  @override
  String get shareOmittedKeyPath =>
      'El archivo de clave, porque su ruta solo es válida en este dispositivo.';

  @override
  String get shareOmittedMissingKey =>
      'La clave privada, porque no está en el almacén de claves de este dispositivo.';

  @override
  String get shareOmittedTip =>
      'No se incluye; el destinatario debe configurar:';

  @override
  String get sharePassphraseTip =>
      'Esta contraseña cifra el archivo. El destinatario la necesita para importar el servidor y no se puede recuperar.';

  @override
  String shareQrTip(int minutes) {
    return 'Los datos de conexión de este código QR están cifrados. El contenido compartido caduca en $minutes minutos.';
  }

  @override
  String get shareScanQr => 'Escanear un código QR';

  @override
  String shareServerExists(String name) {
    return '«$name» ya utiliza esta dirección en este dispositivo. ¿Importarlo de todos modos?';
  }

  @override
  String get shareTooBigForQr =>
      'Es demasiado grande para un código QR. Compártelo como archivo.';

  @override
  String get shareTooNew =>
      'Este contenido se creó con una versión más reciente de ServerBox. Actualiza la aplicación para abrirlo.';

  @override
  String get shareUnreadable =>
      'No es un archivo compartido válido de ServerBox.';

  @override
  String get shareVia => 'Compartir mediante';

  @override
  String get sftpDlPrepare => 'Preparando para conectar al servidor...';

  @override
  String get sftpEditorTip =>
      'Déjalo vacío para usar el editor integrado de la app. También puedes indicar otro, como `vim` (se recomienda configurarlo a partir de la variable de entorno `EDITOR`).';

  @override
  String get sftpRmrDirSummary =>
      'Usar `rm -r` en SFTP para eliminar directorios';

  @override
  String get sftpSSHConnected => 'SFTP conectado...';

  @override
  String get sftpShowFoldersFirst => 'Mostrar carpetas primero';

  @override
  String get sftpUnavailableUseScp =>
      'Si este host no tiene subsistema SFTP, como ocurre en muchos dispositivos embebidos, cambia su transferencia de archivos a SCP en los ajustes del servidor.';

  @override
  String get sshFileTransportTip =>
      'SFTP sirve para cualquier equipo actual. Elige SCP para un host antiguo o embebido cuyo servidor SSH no tiene subsistema SFTP: necesita el comando `scp` y un shell que además tenga las utilidades de archivos habituales (`find`, `stat`, `mv`, `chmod`).';

  @override
  String get specifyDev => 'Especificar dispositivo';

  @override
  String get specifyDevTip =>
      'El tráfico de red cuenta todos los dispositivos por defecto; indica uno aquí';

  @override
  String get tempIsCelsiusTip =>
      'Si se activa, la temperatura se interpretará en grados Celsius, no en milésimas de grado Celsius. Actívalo solo si la temperatura se muestra mal (por ejemplo, 0,1 °C en lugar de 58 °C).';

  @override
  String get diskCountsNetwork =>
      'Contar los sistemas de archivos de red en el total';

  @override
  String get diskCountsNetworkTip =>
      'Los montajes NFS, SMB y similares siempre aparecen en la lista. Su capacidad pertenece a otra máquina, así que por defecto no se incluye en el total del disco. Este ajuste solo se aplica cuando el estado se recopila por SSH; si se recopila mediante el Monitor, se usa el ajuste del propio Monitor.';

  @override
  String get diskCountsNetworkAgentTip =>
      'Los montajes NFS, SMB y similares siempre aparecen en la lista. Su capacidad pertenece a otra máquina, así que por defecto no se incluye en el total del disco. El Monitor también usa este total para guardar el historial y evaluar las alertas de disco.';

  @override
  String spentTime(String time) {
    return 'Tiempo gastado: $time';
  }

  @override
  String get sshConfigFound =>
      'Se ha encontrado una configuración SSH en el sistema.';

  @override
  String get sshConfigImport => 'Importar Configuración SSH';

  @override
  String get sshConfigImportPermission =>
      '¿Permites leer ~/.ssh/config e importar automáticamente la configuración de los servidores que contiene?';

  @override
  String get sshConfigImportTip =>
      'Sugerencia para leer ~/.ssh/config al crear el primer servidor';

  @override
  String sshHostKeyChangedDesc(String serverName) {
    return 'La clave de host SSH de $serverName ha cambiado. Continúa solo si estás seguro de que confías en este servidor.';
  }

  @override
  String get sshHostKeyType => 'Tipo de clave de host SSH';

  @override
  String get sshKnownHostKeys => 'Hosts conocidos';

  @override
  String get sshKnownHostKeysTip =>
      'Las claves de host que esta app ha aceptado';

  @override
  String sshHostKeyNewDesc(String serverName) {
    return 'Se ha recibido una nueva clave de host SSH de $serverName. Comprueba la huella antes de decidir si confías en ella.';
  }

  @override
  String sshHostKeyStoredFingerprint(String fingerprint) {
    return 'Huella almacenada: $fingerprint';
  }

  @override
  String get sshVerificationCode => 'Código de verificación';

  @override
  String get sshConfigManualSelect =>
      '¿Te gustaría seleccionar manualmente el archivo de configuración SSH?';

  @override
  String get sshConfigPermissionDenied =>
      'No se puede acceder al archivo de configuración SSH debido a los permisos de macOS.';

  @override
  String get sshTermHelp =>
      'Cuando el terminal es desplazable, arrastrar horizontalmente puede seleccionar texto. Hacer clic en el botón del teclado enciende/apaga el teclado. El icono de archivo abre el SFTP de la ruta actual. El botón del portapapeles copia el contenido cuando se selecciona texto y pega el contenido del portapapeles en el terminal cuando no se selecciona texto y hay contenido en el portapapeles. El icono de código pega fragmentos de código en el terminal y los ejecuta.';

  @override
  String get sshVirtualKeyAutoOff =>
      'Desactivación automática de teclas virtuales';

  @override
  String get supportFmtArgs => 'Soporta los siguientes argumentos de formato:';

  @override
  String get suspendTip =>
      'La función suspend requiere permisos de root y systemd.';

  @override
  String switchTo(String val) {
    return 'Cambiar a $val';
  }

  @override
  String get syncedData => 'Datos sincronizados';

  @override
  String get syncSecrets => 'Contraseñas sudo y claves API';

  @override
  String get keyPassphrases => 'Frases de contraseña de claves';

  @override
  String get syncFiles => 'Fuentes, imágenes y skills';

  @override
  String get syncRemoteTooNew =>
      'Los datos sincronizados provienen de una versión más reciente de ServerBox. Actualiza la aplicación para seguir sincronizando.';

  @override
  String get syncPasswordMismatch =>
      'Los datos sincronizados están cifrados con otra contraseña de copia de seguridad. Introduce la contraseña que usas en tus otros dispositivos.';

  @override
  String get syncUnreachable =>
      'No se pudo conectar con el servicio de sincronización. Comprueba tu conexión de red e inténtalo de nuevo.';

  @override
  String get termFontSizeTip =>
      'Este ajuste afectará el tamaño del terminal (ancho y alto). Puedes hacer zoom en la página del terminal para ajustar el tamaño de fuente de la sesión actual.';

  @override
  String get textScalerTip =>
      '1.0 => 100% (tamaño original), solo afecta a ciertas fuentes en la página del servidor, no se recomienda modificar.';

  @override
  String get times => 'Veces';

  @override
  String get trySudo => 'Intentar con sudo';

  @override
  String get sudoPromptNotFound =>
      'No hay solicitud de contraseña de sudo activa.';

  @override
  String get updateServerStatusInterval =>
      'Intervalo de actualización del estado del servidor';

  @override
  String get useNoPwd => 'No usar contraseña';

  @override
  String get usePodmanByDefault => 'Usar Podman por defecto';

  @override
  String get priority => 'Prioridad';

  @override
  String get used => 'Usado';

  @override
  String get viewDetails => 'Ver detalles';

  @override
  String get virtKeyHelpIME => 'Encender/apagar el teclado';

  @override
  String get virtKeyHelpSFTP => 'Abrir la ruta actual en SFTP.';

  @override
  String get virtKeyHelpSnippet =>
      'Elige un fragmento y ejecútalo en esta terminal.';

  @override
  String get virtKeyHelpTmux => 'Cambia entre sesiones y ventanas de tmux.';

  @override
  String get virtKeyIntroActions => 'Atajos';

  @override
  String get virtKeyIntroActionsTip =>
      'Estas teclas no escriben, abren algo. Mantén pulsada una para leer qué hace.';

  @override
  String get virtKeyIntroCustomizeTip =>
      'En los ajustes de la terminal puedes reordenarlas, activar más (archivos, sudo, F1–F12…) u ocultar las que no uses.';

  @override
  String get virtKeyIntroModifiers => 'Modificadores';

  @override
  String get virtKeyIntroModifiersTip =>
      'Pulsa una para activarla y luego una letra del teclado. Se aplica solo a esa tecla.';

  @override
  String get virtKeyIntroNav => 'Navegación';

  @override
  String get virtKeyIntroNavTip =>
      'Estas teclas mueven el cursor. Mantén pulsada una flecha para repetirla.';

  @override
  String get virtKeyIntroSelect =>
      'Mientras la terminal tenga contenido que desplazar, arrastra en horizontal para seleccionar texto.';

  @override
  String get virtKeyRows => 'Filas visibles a la vez';

  @override
  String get virtKeyRowsTip =>
      'El resto va en una página aparte, que se desliza lateralmente.';

  @override
  String get waitConnection =>
      'Por favor, espera a que la conexión se establezca';

  @override
  String get wakeLock => 'Mantener despierto';

  @override
  String get watchNotPaired => 'No hay un Apple Watch emparejado';

  @override
  String get webdavSettingEmpty => 'La configuración de Webdav está vacía';

  @override
  String get whenOpenApp => 'Al abrir la App';

  @override
  String get wolTip =>
      'Después de configurar WOL (Wake-on-LAN), se envía una solicitud de WOL cada vez que se conecta el servidor.';

  @override
  String get write => 'Escribir';

  @override
  String get writeScriptFailTip =>
      'La escritura en el script falló, posiblemente por falta de permisos o porque el directorio no existe.';

  @override
  String get sshPasswordChangeRequiredTip =>
      'La contraseña ha caducado. Abre la terminal para cambiarla y luego actualiza la contraseña guardada.';

  @override
  String get writeScriptTip =>
      'Solo para servidores conectados por SSH: después de conectarse, se escribirá un script en `~/.config/server_box` \n | `/tmp/server_box` para monitorear el estado del sistema. Puedes revisar el contenido del script.';

  @override
  String get menuGitHubRepository => 'Repositorio de GitHub';

  @override
  String get podmanDockerEmulationDetected =>
      'Detectada emulación de Podman Docker. Por favor, cambie a Podman en la configuración.';

  @override
  String get betaTip =>
      'Esta función sigue en fase beta. No se garantiza su funcionamiento.';

  @override
  String get portForward_startPrompt =>
      'Añade una regla de reenvío de puertos para empezar';

  @override
  String get portForward_localHost => 'Host local';

  @override
  String get portForward_localPort => 'Puerto local';

  @override
  String get portForward_remoteHost => 'Host remoto';

  @override
  String get portForward_remotePort => 'Puerto remoto';

  @override
  String portForward_deleteConfirmFmt(String name) {
    return '¿Eliminar $name?';
  }

  @override
  String get sponsor => 'Patrocinador';

  @override
  String get sortByJoinTime => 'Por fecha de adición';

  @override
  String get tmuxAutoAttach => 'Conexión automática a tmux';

  @override
  String get tmuxAuto => 'tmux automático';

  @override
  String get tmuxAutoTip =>
      'Iniciar o adjuntar tmux automáticamente al conectar por SSH';

  @override
  String get tmuxSessionSelector => 'Selector de sesiones';

  @override
  String get tmuxSessionSelectorTip =>
      'Mostrar el selector de sesiones al conectar';

  @override
  String get tmuxDefaultSessionName => 'Nombre de sesión por defecto';

  @override
  String get tmuxSessionName => 'Nombre de la sesión';

  @override
  String get tmuxNewSession => 'Nueva sesión';

  @override
  String get tmuxNewWindow => 'Nueva ventana';

  @override
  String get tmuxNoWindowsFound => 'No se encontraron ventanas';

  @override
  String tmuxWindowCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ventanas',
      one: '1 ventana',
    );
    return '$_temp0';
  }

  @override
  String get tmuxAttached => 'Adjuntada';

  @override
  String get tmuxSkip => 'Omitir';

  @override
  String get tmuxNotAvailable => 'tmux no está disponible';

  @override
  String containerSegmentsMismatch(int count) {
    return 'Número inesperado de segmentos en la respuesta del contenedor: $count';
  }

  @override
  String get containerOperationInProgress =>
      'Ya hay otra operación de contenedor en curso';

  @override
  String processCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count procesos',
      one: '1 proceso',
    );
    return '$_temp0';
  }

  @override
  String get processParseUnsupportedOutput =>
      'El formato de la lista de procesos no es compatible.';

  @override
  String get processParseInvalidRows =>
      'No se pudieron leer algunas entradas de procesos.';

  @override
  String get processParseInvalidWindowsJson =>
      'No se pudo leer la respuesta de procesos de Windows.';

  @override
  String get processParseInvalidWindowsRows =>
      'No se pudieron leer algunas entradas de procesos de Windows.';

  @override
  String get processKillTargetChanged =>
      'El proceso cambió o finalizó. Actualiza la lista e inténtalo de nuevo.';

  @override
  String get processSearchHint => 'Nombre, usuario o PID';

  @override
  String processShowKernelThreads(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count hilos del kernel',
      one: '1 hilo del kernel',
    );
    return 'Mostrar $_temp0';
  }

  @override
  String get processForceKill => 'Forzar cierre';

  @override
  String get processStarted => 'Iniciada';

  @override
  String get processThreads => 'Hilos';

  @override
  String get watchServers => 'Servidores en el reloj';

  @override
  String get watchServersTip =>
      'El reloj consulta al Monitor por su cuenta, así que solo se pueden elegir servidores con el Monitor.';

  @override
  String get watchNoMonitorServer =>
      'Ningún servidor tiene el Monitor configurado.';

  @override
  String get legacyStatusGoneTitle => 'Las URL de estado ya no funcionan';

  @override
  String get legacyStatusGoneBody =>
      'La app del reloj y los widgets leían una dirección `/status` escrita a mano. Ese endpoint se ha eliminado: solo podía devolver valores actuales como texto, por eso nunca pudieron mostrar una gráfica.\n\nAhora leen la API autenticada del Monitor, dibujan tendencias y se mantienen sincronizados con la app por sí solos. Configura el servidor una vez en la app y cada reloj y widget lo recogerá.';

  @override
  String get services => 'Servicios';

  @override
  String get status => 'Estado';

  @override
  String get enable => 'Habilitar';

  @override
  String get disable => 'Deshabilitar';

  @override
  String get starting => 'Iniciando';

  @override
  String get stopping => 'Deteniendo';

  @override
  String get serviceManagerUnsupported => 'Gestor de servicios no compatible';

  @override
  String get serviceManagerUnsupportedTip =>
      'Este servidor utiliza un gestor de servicios que ServerBox aún no admite. Se admiten systemd, procd y OpenRC.';

  @override
  String serviceManagerFmt(String manager) {
    return 'Gestionado por $manager';
  }

  @override
  String get serviceListFailed => 'No se pudieron listar los servicios';

  @override
  String get serviceDetailsUnavailable =>
      'Algunos detalles del servicio no están disponibles';

  @override
  String get serviceDetailsUnavailableTip =>
      'La lista se puede usar, pero el gestor no devolvió toda la información de estado o inicio automático.';

  @override
  String get systemdUserScopeMissing => 'No se listan las unidades de usuario';

  @override
  String get systemdUserScopeMissingTip =>
      'Esta cuenta no tiene bus de sesión de usuario en el servidor, por lo que solo se muestran las unidades del sistema.';

  @override
  String get serviceSearchHint => 'Nombre de la unidad';

  @override
  String get serviceNeedsAttention => 'Requiere atención';

  @override
  String serviceOtherUnits(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count unidades más',
      one: '1 unidad más',
    );
    return '$_temp0';
  }

  @override
  String get serviceUnit => 'Unidad';

  @override
  String get serviceUnitType => 'Tipo';

  @override
  String get serviceScope => 'Ámbito';

  @override
  String get serviceStartup => 'Inicio';

  @override
  String serviceUpFor(String duration) {
    return 'En funcionamiento desde hace $duration';
  }

  @override
  String serviceDownFor(String duration) {
    return 'Detenido desde hace $duration';
  }

  @override
  String serviceNextIn(String duration) {
    return 'Próxima ejecución en $duration';
  }

  @override
  String serviceStoppedAgo(String duration) {
    return 'Detenido hace $duration';
  }

  @override
  String serviceExitStatus(int code) {
    return 'estado de salida $code';
  }

  @override
  String get serviceFullJournal => 'Journal completo';

  @override
  String get serviceUnitFile => 'Archivo de unidad';

  @override
  String serviceJournalRecent(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Últimas $count líneas',
      one: 'Última línea',
    );
    return '$_temp0';
  }

  @override
  String get serviceJournalUnreadable => 'Esta cuenta no puede leer el journal';

  @override
  String get serverUnreachable =>
      'No se pudo ejecutar ningún comando en este servidor';

  @override
  String get containerNoRuntime =>
      'Aquí no hay entorno de ejecución de contenedores';

  @override
  String get containerNoRuntimeTip =>
      'Ni `docker` ni `podman` respondieron en esta máquina. Si uno está instalado para otra cuenta, activa «Intentar con sudo» en los ajustes.';

  @override
  String get containerUnreadable =>
      'El entorno de ejecución de contenedores respondió de forma inesperada';

  @override
  String get power => 'Energía';

  @override
  String get fan => 'Ventilador';

  @override
  String get clockSpeed => 'Reloj';

  @override
  String get vendor => 'Fabricante';

  @override
  String get continueInTerminal => 'Continuar en la terminal';

  @override
  String get askAiRiskUnknown => 'Sin clasificar';

  @override
  String get agentLocalExec => 'Ejecutar comandos en este dispositivo';

  @override
  String get agentLocalExecTip =>
      'Permite que el Agent trabaje en la máquina donde se ejecuta ServerBox. Sus comandos siguen el modo de permisos';

  @override
  String get agentLocalExecRootfsTip =>
      'Deja que el Agent trabaje en local, limitado al contenedor Linux que instaló ServerBox';

  @override
  String get agentRedact => 'Ocultar secretos antes de enviar';

  @override
  String macDmgImportedPartly(String path) {
    return 'Se importaron los datos de la versión instalada anteriormente. Los archivos descargados se quedaron en $path.';
  }

  @override
  String get bmcAccount => 'Cuenta';

  @override
  String get bmcAccountUnset =>
      'Ninguna seleccionada: toca para elegir o crear una';

  @override
  String bmcAccountShared(int count) {
    return 'Usada por $count servidores';
  }

  @override
  String get bmcAccounts => 'Cuentas de BMC';

  @override
  String get bmcAccountSharedTip => 'Editarla cambia lo que todos ellos usan.';

  @override
  String bmcAccountInUse(int count) {
    return '$count servidores la usan. Conservan su dirección y pierden la cuenta.';
  }

  @override
  String get bmcStaleWrite =>
      'El BMC cambió mientras se escribía. Inténtalo de nuevo.';

  @override
  String get bmcWriteInProgress => 'Ya hay otra escritura de BMC en curso.';

  @override
  String get privacyBlur => 'Privacidad en segundo plano';

  @override
  String get privacyBlurTip => 'Ocultar el contenido de la app en el selector';

  @override
  String get floatReturnToTab => 'Volver a la pestaña';

  @override
  String get termInFloatWindow => 'Esta terminal está en la ventana flotante';

  @override
  String get globeEnabledTip =>
      'Dibujar los servidores en un globo, donde están sus direcciones. Desactivado quita el botón y detiene toda consulta.';

  @override
  String get geoShardsConsentAttribution =>
      'Geolocalización IP por [DB-IP](https://db-ip.com), CC BY 4.0.';

  @override
  String get geoMissPrivate => 'Dirección privada';

  @override
  String get geoMissNoData => 'Sin datos de ubicación';

  @override
  String get globeGuide =>
      'Toca aquí para ver tus servidores en un globo, donde están sus direcciones.';

  @override
  String get publicIp => 'IP pública';

  @override
  String get geoData => 'Datos a nivel de ciudad';

  @override
  String get geoDataTip =>
      'Tras la descarga, todas las consultas de ubicación usan los datos guardados en este dispositivo. No se envían al servicio de descarga direcciones de servidores ni actividad de consulta.';

  @override
  String get geoDataMissing => 'No descargados';

  @override
  String get geoDataUnreachable => 'No se han podido obtener los datos.';

  @override
  String get geoDataRemoveFailed => 'No se han podido eliminar los datos.';

  @override
  String geoDataCurrent(String month) {
    return '$month ya está instalado.';
  }

  @override
  String geoDataConsent(String download, String disk) {
    return '**Descarga: $download · Almacenamiento en el dispositivo: $disk.** El conjunto de datos completo se guarda en este dispositivo y todas las consultas de ubicación posteriores se realizan localmente. No se envían al servicio de descarga direcciones de servidores ni actividad de consulta.\n\nSe actualiza cada mes. Una versión más reciente sustituye los datos instalados sin conservar una copia adicional. Puedes eliminarlos en cualquier momento.';
  }

  @override
  String get benchmark => 'Prueba de rendimiento';

  @override
  String get benchmarkNoRuns => 'Aún no hay pruebas de rendimiento.';

  @override
  String get benchmarkRunning => 'Prueba de rendimiento en curso';

  @override
  String get benchmarkStartFailed =>
      'No se pudo iniciar la prueba de rendimiento';

  @override
  String get benchmarkCancelConfirm =>
      '¿Detener esta prueba? Se perderán todas las mediciones realizadas hasta ahora.';

  @override
  String get benchmarkDeleteConfirm => '¿Eliminar el resultado de esta prueba?';

  @override
  String get benchmarkNothingSelected =>
      'Todas las fases están desactivadas. Solo se recopilará información del sistema y tardará unos segundos.';

  @override
  String get benchmarkDiskTip =>
      'fio con cuatro tamaños de bloque; unos 3 minutos. Escribe un archivo de prueba de 2 GB en el directorio de trabajo y necesita ese espacio libre.';

  @override
  String get benchmarkNetworkTip =>
      'iperf3 contra servidores públicos; unos 4 minutos.';

  @override
  String get benchmarkReducedNetwork => 'Menos ubicaciones';

  @override
  String benchmarkReducedNetworkTip(String full, String reduced) {
    return 'Tres ubicaciones en lugar de siete. El tráfico aproximado baja de $full a $reduced.';
  }

  @override
  String get benchmarkCpuTip =>
      'Descarga Geekbench, un programa propietario, y publica el resultado en una página pública de geekbench.com, incluidos el modelo de CPU, el número de núcleos y la memoria.';

  @override
  String get benchmarkIpInfoTip =>
      'Envía la dirección pública de este servidor a ip-api.com mediante HTTP sin cifrar.';

  @override
  String get benchmarkIpInfo => 'Consultar propietario de la IP';

  @override
  String get benchmarkPreferBin => 'Descargar fio e iperf3';

  @override
  String get benchmarkPreferBinTip =>
      'Los descarga de GitHub en lugar de usar los paquetes del host. Actívalo solo si el host no tiene instalado ninguno de los dos.';

  @override
  String get benchmarkWorkDir => 'Directorio de trabajo';

  @override
  String get benchmarkWorkDirTip =>
      'Determina qué sistema de archivos mide la prueba de disco. Si se deja vacío, se usa el directorio personal de la cuenta de inicio de sesión.';

  @override
  String get benchmarkAdvanced => 'Avanzado';

  @override
  String get benchmarkCompare => 'Comparar';

  @override
  String get benchmarkRerun => 'Volver a ejecutar';

  @override
  String get benchmarkThroughput => 'Rendimiento';

  @override
  String get benchmarkBlockSize => 'Bloque';

  @override
  String get benchmarkPeakDisk => 'Pico de disco';

  @override
  String get benchmarkBestDown => 'Mejor descarga';

  @override
  String get benchmarkPublicBadge => 'Público en geekbench.com';

  @override
  String get benchmarkPlainHttpBadge => 'HTTP sin cifrar';

  @override
  String get benchmarkPublic => 'Público';

  @override
  String get benchmarkCopySummary => 'Resumen en Markdown';

  @override
  String get benchmarkCopyJson => 'JSON sin procesar';

  @override
  String get benchmarkFilterIssues => 'Incidencias';

  @override
  String get benchmarkPickCompare => 'Elegir ejecución para comparar';

  @override
  String get benchmarkNoComparable =>
      'Se necesitan al menos dos ejecuciones completadas para comparar.';

  @override
  String benchmarkEstimatedTime(int minutes) {
    return 'Unos $minutes min';
  }

  @override
  String benchmarkEstimatedTraffic(String size) {
    return 'Unos $size de tráfico';
  }

  @override
  String get benchmarkPhaseSystem => 'Leyendo información del sistema';

  @override
  String get benchmarkPhaseDisk => 'Probando el disco';

  @override
  String get benchmarkPhaseNetwork => 'Probando la red';

  @override
  String get benchmarkPhaseCpu => 'Probando la CPU';

  @override
  String get benchmarkPhaseDone => 'Finalizando';

  @override
  String get benchmarkResultUnreadable =>
      'No se pudo interpretar este resultado como JSON. El texto original aparece abajo.';

  @override
  String get benchmarkViewOnGeekbench => 'Ver en Geekbench';

  @override
  String get benchmarkSingleCore => 'Un núcleo';

  @override
  String get benchmarkMultiCore => 'Varios núcleos';

  @override
  String get benchmarkIops => 'IOPS';

  @override
  String get benchmarkSend => 'Subida';

  @override
  String get benchmarkRecv => 'Bajada';

  @override
  String get benchmarkLatency => 'Latencia';

  @override
  String get benchmarkVirt => 'Virtualización';

  @override
  String get benchmarkRawLog => 'Registro de ejecución';

  @override
  String benchmarkUpstream(String version) {
    return 'Con tecnología de Yet Another Bench Script ($version)';
  }

  @override
  String get benchmarkPhaseStarting => 'Iniciando';

  @override
  String get benchmarkNoOutputYet =>
      'Aún no hay salida. Antes de mostrar la primera línea, YABS comprueba si se puede acceder a google.com e icanhazip.com. En redes que bloquean cualquiera de estos sitios, puede tardar varios minutos.';

  @override
  String get tagsEmptyTip =>
      'Aún no hay etiquetas. Añade una al editar un servidor y aparecerá aquí.';

  @override
  String get benchmarkNoServers =>
      'Añade primero un servidor y vuelve después para ejecutar el benchmark.';

  @override
  String get schemaTooNewTitle =>
      'Estos datos son más recientes que la aplicación';

  @override
  String schemaTooNewBody(int stored, int supported) {
    return 'Los escribió una versión más reciente de ServerBox (almacenamiento v$stored); esta versión puede leer hasta v$supported. No se ha modificado nada.';
  }

  @override
  String get schemaTooNewReinstall =>
      'Vuelve a instalar esa versión más reciente y todo se abrirá como antes.';

  @override
  String get schemaTooNewPwdRepeat => 'Repite la contraseña';

  @override
  String get schemaTooNewPwdMismatch => 'Las contraseñas no coinciden';

  @override
  String get schemaTooNewWipe => 'Eliminar todos los datos';

  @override
  String get schemaTooNewWipeConfirm =>
      'Se eliminarán todos los servidores, claves, fragmentos y ajustes de este dispositivo, y no se podrá deshacer. Una copia de seguridad exportada aquí sería la única copia restante.';

  @override
  String get schemaTooNewWipeDone =>
      'Datos eliminados. Abre la aplicación de nuevo para empezar desde cero.';

  @override
  String get schemaTooNewWipeFailed =>
      'No se han podido eliminar algunos datos y esta versión aún no puede abrir lo que queda. Vuelve a instalar la versión más reciente para acceder a ellos.';

  @override
  String get systemUsers => 'Usuarios';

  @override
  String get userManagerLinuxOnly =>
      'La gestión de usuarios del sistema solo admite servidores Linux por ahora.';

  @override
  String get userRegularAccount => 'Estándar';

  @override
  String get userCurrentAccount => 'Cuenta actual';

  @override
  String get userSystemAccount => 'Cuenta del sistema';

  @override
  String get userUid => 'UID';

  @override
  String get userLoginStatus => 'Estado';

  @override
  String get userLoginEnabled => 'Inicio de sesión habilitado';

  @override
  String get userDetailAccount => 'Cuenta';

  @override
  String get userDetailSecurity => 'Seguridad';

  @override
  String get userSshKeys => 'Claves SSH';

  @override
  String get userExpires => 'Caduca';

  @override
  String get userNever => 'Nunca';

  @override
  String get userPasswordSet => 'Definido';

  @override
  String get userPasswordLocked => 'Bloqueado';

  @override
  String get userPasswordNone => 'Ninguno';

  @override
  String get userSuperuser => 'Superusuario';

  @override
  String get userOpenShell => 'Abrir shell';

  @override
  String get userRootChangesWarning =>
      'Los cambios en root se aplican inmediatamente a todas las sesiones.';

  @override
  String get userComment => 'Comentario';

  @override
  String get userPrimaryGroup => 'Grupo principal';

  @override
  String get userSupplementaryGroups => 'Grupos adicionales';

  @override
  String get userLoginShell => 'Shell de inicio de sesión';

  @override
  String get userCreateHome => 'Crear el directorio personal';

  @override
  String get userMoveHome =>
      'Mover el directorio personal existente al cambiar la ruta';

  @override
  String get userRemoveHome => 'Eliminar el directorio personal';

  @override
  String get userPasswordCreateTip =>
      'Deja la contraseña vacía para crear una cuenta con el acceso por contraseña bloqueado.';

  @override
  String get userPasswordEditTip =>
      'Deja la contraseña vacía para conservar la actual.';

  @override
  String funcUnavailableFmt(String func) {
    return '$func no está disponible con la conexión de este servidor.';
  }

  @override
  String get rangeLive => 'En vivo';

  @override
  String get diskIo => 'E/S de disco';

  @override
  String get peak => 'pico';

  @override
  String get hardware => 'Hardware';

  @override
  String get cores => 'Núcleos';

  @override
  String get historyNoStored =>
      'Solo el Monitor guarda datos históricos. Con esta conexión, la app solo muestra los datos recopilados desde que se conectó.';

  @override
  String get noHistoryYet => 'Aún no hay mediciones';

  @override
  String get noData => 'sin datos';

  @override
  String get from => 'Desde';

  @override
  String get to => 'Hasta';

  @override
  String get beyondRetention =>
      'Fuera del intervalo de datos guardado por este Monitor';

  @override
  String agentRetentionFmt(String kept) {
    return 'El Monitor conserva los datos durante $kept';
  }

  @override
  String get agentServerTools => 'Herramientas de servidor';

  @override
  String get agentServerToolsTip =>
      'Ejecuta comandos y lee o escribe archivos en tus servidores, conéctate a otros hosts por SSH y usa las funciones propias de ServerBox.';

  @override
  String get agentTerminalTools => 'Terminal';

  @override
  String get agentTerminalToolsTip =>
      'En una sesión de terminal, lee el contenido de la pantalla y ejecuta comandos en el servidor correspondiente.';

  @override
  String get agentToolTerminalScreen => 'Leer la pantalla';

  @override
  String get agentProviders => 'Proveedores';

  @override
  String get agentProvidersTip =>
      'Claves de API, modelos y el modelo de un chat nuevo';

  @override
  String get agentToolsTip => 'Lo que el Agent puede usar y sus servidores MCP';

  @override
  String get agentSnippetToolsTip =>
      'Lista, añade, modifica y elimina fragmentos de código.';

  @override
  String get agentVirtToolsTip =>
      'Leer las VM y contenedores que ha cargado la pestaña Virtualización.';

  @override
  String get agentBenchmarkToolsTip =>
      'Leer resultados de benchmark y, con tu aprobación, ejecutar o detener uno.';

  @override
  String get agentRemoteDesktopToolsTip =>
      'Listar perfiles de escritorio remoto y, con tu aprobación, conectar o desconectar.';

  @override
  String get agentSkills => 'Habilidades';

  @override
  String get agentSkillsTip =>
      'Instrucciones para tareas concretas, instaladas desde GitHub o un enlace';

  @override
  String get agentPermissions => 'Permisos';

  @override
  String get agentEmptyHint => 'Ejecuta acciones en el servidor.';

  @override
  String get agentTerminalEmptyHint =>
      'Lee el contenido del terminal actual y ejecuta comandos en él.';

  @override
  String oldestSampleFmt(String time) {
    return 'muestra más antigua $time';
  }

  @override
  String get rangeEndsBeforeItStarts =>
      'El fin del intervalo debe ser posterior a su inicio.';

  @override
  String get samples => 'muestras';

  @override
  String get unavailable => 'no disponible';

  @override
  String get metricUnavailableTip =>
      'El resto de la página no está afectado. Revisa en el host el comando del que procede esta lectura.';

  @override
  String get waitingFirstSample => 'Esperando la primera muestra';

  @override
  String atTimeFmt(String time) {
    return 'a las $time';
  }

  @override
  String get stored => 'almacenado';

  @override
  String lastSampleFmt(String ago) {
    return 'Última muestra: $ago';
  }

  @override
  String staleSinceFmt(String ago, String time) {
    return 'Todo lo de abajo es de $time, $ago.';
  }

  @override
  String noDataBeforeFmt(String time) {
    return 'sin datos antes de $time';
  }

  @override
  String loadingRangeFmt(String range) {
    return 'Cargando $range…';
  }

  @override
  String noStoredHistoryFor(String metric) {
    return 'No hay historial almacenado de $metric';
  }

  @override
  String devicesFmt(int count) {
    return '$count dispositivos';
  }

  @override
  String devicesBusiestFmt(int count, String name) {
    return '$count dispositivos · $name el más ocupado';
  }

  @override
  String devicesPlottedFmt(int plotted, int total) {
    return '$plotted de $total dispositivos';
  }

  @override
  String sensorsHottestFmt(int count, String name) {
    return '$count sensores · $name el más caliente';
  }

  @override
  String get oneDeviceAtLeast =>
      'Al menos un dispositivo permanece en el gráfico.';

  @override
  String showAllFmt(int count) {
    return 'Mostrar los $count';
  }

  @override
  String shownOfFmt(int shown, int total, String what) {
    return '$shown de $total $what';
  }

  @override
  String countOfFmt(int count, String what) {
    return '$count $what';
  }

  @override
  String get filesystems => 'Sistemas de archivos';

  @override
  String get blockDevices => 'Dispositivos de bloque';

  @override
  String get notMounted => 'Sin montar';

  @override
  String get unitDevices => 'dispositivos';

  @override
  String get unitBatteries => 'baterías';

  @override
  String get unitCommands => 'comandos';

  @override
  String get hottest => 'el más caliente';

  @override
  String get oldest => 'el más antiguo';

  @override
  String get notApplicable => 'no aplicable';

  @override
  String get attributes => 'atributos';

  @override
  String get powerOnHours => 'Horas encendido';

  @override
  String get powerCycles => 'Ciclos de encendido';

  @override
  String get lifeLeft => 'Vida restante';

  @override
  String get lifetimeWrite => 'Escritura total';

  @override
  String get lifetimeRead => 'Lectura total';

  @override
  String get averageErase => 'Borrados medios';

  @override
  String get unsafeShutdowns => 'Apagados inseguros';

  @override
  String get diskAllPassed => 'todos PASSED';

  @override
  String diskWarningFmt(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count advertencias',
      one: '1 advertencia',
    );
    return '$_temp0';
  }

  @override
  String diskWrongOfFmt(int total, int wrong) {
    return '$wrong de $total dispositivos';
  }

  @override
  String get diskSmartSortedTip => 'Peor primero';

  @override
  String readAgoFmt(String ago) {
    return 'leído $ago';
  }

  @override
  String processesFmt(int count) {
    return '$count procesos';
  }

  @override
  String diskFailingFmt(int count) {
    return '$count con fallos';
  }

  @override
  String get diskSmartOpenTip => 'Toca uno para ver sus atributos';

  @override
  String get cycle => 'Ciclos';

  @override
  String get window => 'ventana';

  @override
  String ofFmt(String total) {
    return 'de $total';
  }

  @override
  String get serverDetailCards => 'Tarjetas de la página de detalles';

  @override
  String get connection => 'Conexión';

  @override
  String get transportNoneOn =>
      'Ambos están desactivados: no se puede conectar con este servidor.';

  @override
  String get thisDevice => 'Este dispositivo';

  @override
  String get localServerTip =>
      'Lee este dispositivo directamente ejecutando aquí el script de estado. No se usan SSH ni el Monitor, y su configuración se conserva.';

  @override
  String get localServerUnsupported =>
      'Esta plataforma no puede leer este dispositivo como servidor. Linux, Windows y la versión DMG de macOS sí pueden.';

  @override
  String get transportSectionOff =>
      'Desactivado. Los campos de abajo se conservan para cuando vuelvas a activarlo.';

  @override
  String get monitorAgent => 'Monitor';

  @override
  String get plainHttpEditTip =>
      'Las credenciales y las métricas cruzan la red sin cifrar. Limítalo a una LAN o a una dirección de Tailscale, o pon el Monitor detrás de TLS.';

  @override
  String get behaviour => 'Comportamiento';

  @override
  String get optional => 'Opcional';

  @override
  String get sshAdvanced => 'SSH avanzado';

  @override
  String get sshAdvancedTip =>
      'Transporte de archivos, Mosh, ruta remota, tipo de sistema';

  @override
  String get sshLegacyAlgorithms => 'Algoritmos obsoletos';

  @override
  String get appearanceAndPlace => 'Apariencia y ubicación';

  @override
  String get appearanceAndPlaceTip => 'Logotipo, coordenadas';

  @override
  String get statusCollection => 'Recogida de estado';

  @override
  String get statusCollectionTip =>
      'Qué comandos se ejecutan, comandos propios, qué dispositivo se lee';

  @override
  String get tagNewHint => 'Nueva etiqueta';

  @override
  String tagCreateFmt(String tag) {
    return 'Crear #$tag';
  }

  @override
  String get scheduledTasks => 'Tareas programadas';

  @override
  String get scheduledTaskLinuxOnly =>
      'La gestión de tareas programadas solo admite servidores Linux por ahora.';

  @override
  String get scheduledTaskUnavailable =>
      'crontab no está disponible en este servidor.';

  @override
  String get scheduledTaskPreserveTip =>
      'Se conservan los comentarios, las variables de entorno y las líneas no reconocidas de este crontab.';

  @override
  String get scheduledTaskSchedule => 'Programación';

  @override
  String get scheduledTaskAdd => 'Añadir tarea';

  @override
  String get scheduledTaskNextRun => 'Próxima ejecución';

  @override
  String scheduledTaskNextInFmt(String time) {
    return 'en $time';
  }

  @override
  String get scheduledTaskEnabled => 'Activada';

  @override
  String get scheduledTaskCommentedOut => 'Comentada';

  @override
  String scheduledTaskSummaryFmt(int enabled, int total) {
    String _temp0 = intl.Intl.pluralLogic(
      total,
      locale: localeName,
      other: '$total tareas',
      one: '1 tarea',
    );
    String _temp1 = intl.Intl.pluralLogic(
      enabled,
      locale: localeName,
      other: '$enabled activadas',
      one: '1 activada',
    );
    return '$_temp0 · $_temp1';
  }

  @override
  String get scheduledTaskFilterHint => 'Filtrar tareas';

  @override
  String get scheduledTaskPreserved => 'Líneas conservadas';

  @override
  String get scheduledTaskRaw => 'crontab sin procesar';

  @override
  String get scheduledTaskEnableNow => 'Activar ahora';

  @override
  String get scheduledTaskEnableNowTip =>
      'Al desactivarla, la línea se guarda como comentario.';

  @override
  String scheduledTaskEmptyFmt(String user) {
    return 'No hay tareas programadas para $user. Lo que añadas aquí se escribirá en el crontab de esa cuenta.';
  }

  @override
  String get scheduledTaskFieldMinute => 'Minuto';

  @override
  String get scheduledTaskFieldHour => 'Hora';

  @override
  String get scheduledTaskFieldDayOfMonth => 'Día del mes';

  @override
  String get scheduledTaskFieldMonth => 'Mes';

  @override
  String get scheduledTaskFieldDayOfWeek => 'Día de la semana';

  @override
  String get cronErrScheduleEmpty => 'Debes indicar una programación.';

  @override
  String get cronErrCommandEmpty => 'Debes indicar un comando.';

  @override
  String get cronErrLineBreak =>
      'Una línea de crontab no puede contener saltos de línea.';

  @override
  String get cronErrMacro =>
      'Una macro consta de una sola palabra, como @reboot.';

  @override
  String get cronErrFieldCount =>
      'Una programación cron tiene cinco campos, o una macro como @reboot.';

  @override
  String get cronAtBoot => 'Al arrancar';

  @override
  String get cronEveryMin => 'Cada minuto';

  @override
  String cronEveryMinsFmt(int minutes) {
    return 'Cada $minutes minutos';
  }

  @override
  String cronHourlyAtFmt(String minute) {
    return 'Cada hora, en el minuto $minute';
  }

  @override
  String cronEveryHoursFmt(int hours) {
    return 'Cada $hours horas';
  }

  @override
  String cronEveryHoursAtFmt(int hours, String minute) {
    return 'Cada $hours horas, en el minuto $minute';
  }

  @override
  String cronDailyAtFmt(String time) {
    return 'Todos los días a las $time';
  }

  @override
  String cronWeekdaysAtFmt(String time) {
    return 'De lunes a viernes a las $time';
  }

  @override
  String cronWeekdayAtFmt(String day, String time) {
    return 'Cada $day a las $time';
  }

  @override
  String cronMonthlyAtFmt(int day, String time) {
    return 'El día $day de cada mes a las $time';
  }

  @override
  String get monitorSettings => 'Ajustes del Monitor';

  @override
  String get monitorAgentDefault => 'Predeterminado del Monitor';

  @override
  String get monitorNeedsRestart => 'Se aplica después de reiniciar el Monitor';

  @override
  String get monitorCollection => 'Recolección';

  @override
  String get extendedInterval => 'Intervalo de recopilación ampliada';

  @override
  String get idlePause => 'Pausar cuando nadie esté consultando';

  @override
  String get idlePauseTip =>
      'La recopilación ampliada ejecuta smartctl, sensors y amd-smi. Pausarla cuando ningún cliente consulta evita activar un disco para obtener datos que nadie está leyendo.';

  @override
  String get idlePauseThreshold => 'Inactivo tras';

  @override
  String get monitorAlerts => 'Alertas';

  @override
  String get monitoringRules => 'Reglas de alerta';

  @override
  String get ruleMonitorType => 'Métrica';

  @override
  String get ruleThreshold => 'Umbral';

  @override
  String get ruleMatcher => 'Coincidencia';

  @override
  String get ruleTip =>
      'Métrica: cpu / memory / swap / disk / network / temperature. Coincidencia: cpu0 para un núcleo, used / free / avail para memoria y rx / tx para red; disk y temperature ignoran este campo. Umbral: un comparador y un valor, como >=80%, >=70c o >10m/s.';

  @override
  String get pushChannels => 'Canales de notificación';

  @override
  String get pushType => 'Tipo';

  @override
  String get pushRate => 'Límite de frecuencia';

  @override
  String get pushHeaders => 'Encabezados';

  @override
  String get pushSecretSet => 'Configurado en el Monitor; no se muestra';

  @override
  String get pushSecretKeep => 'Dejar en blanco para conservar';

  @override
  String get pushTestTip =>
      'Envía una notificación por este canal con la configuración que aparece aquí, esté guardada o no.';

  @override
  String get pushTestSent => 'El canal aceptó la notificación';

  @override
  String get pushTestFailed => 'El canal rechazó la notificación';

  @override
  String get pushTestMessage => 'Notificación de prueba de ServerBox Monitor';

  @override
  String get pushUnknownType =>
      'Este Monitor no puede enviar notificaciones de este tipo de canal, por lo que no se muestra su configuración. Puedes eliminarlo aquí o editarlo en el config.toml del Monitor.';

  @override
  String get pushJsonInvalid => 'no es JSON válido';

  @override
  String get dataRetention => 'Retención de datos';

  @override
  String get dataRetentionTip =>
      'Si se desactiva, el Monitor no elimina ningún dato y su base de datos sigue creciendo sin límite.';

  @override
  String get retentionMetrics => 'Conservar métricas';

  @override
  String get retentionAlerts => 'Conservar alertas';

  @override
  String get retentionCleanup => 'Ejecutar limpieza cada';

  @override
  String get retentionMaxDbSize => 'Límite de tamaño de la base de datos';

  @override
  String get corsOrigins => 'Orígenes permitidos por CORS';

  @override
  String get corsOriginsTip =>
      'Orígenes desde los que un panel web puede llamar a este Monitor. Vacío significa que solo se permite el mismo origen.';

  @override
  String get monitorNoRemoteAccess =>
      'Este Monitor rechaza por HTTP sin cifrar todo lo que no sea supervisión. Conéctate por HTTPS o permite HTTP tanto en el Monitor como en esta app.';

  @override
  String get monitorAgentTooOld =>
      'Este Monitor es más antiguo de lo que admite esta versión de ServerBox. Actualiza el Monitor en el servidor.';

  @override
  String get monitorClientTooOld =>
      'Este Monitor ya no admite esta versión de ServerBox. Actualiza la app.';

  @override
  String get alerts => 'Alertas';

  @override
  String get online => 'en línea';

  @override
  String get densityCards => 'Tarjetas';

  @override
  String get densityRows => 'Filas';

  @override
  String get densityGrid => 'Cuadrícula';

  @override
  String get statusLayoutStyle => 'Estilo de diseño';

  @override
  String get layoutStyleBento => 'Bento';

  @override
  String get layoutStyleCrisp => 'Crisp';

  @override
  String get connect => 'Conectar';

  @override
  String get disconnect => 'Desconectar';

  @override
  String get searchServerTip =>
      'Busca nombres y direcciones: los dos datos que el editor solicita primero.';

  @override
  String get addServerTip =>
      'Rellena uno, escanea un código QR o importa un archivo que alguien haya compartido.';

  @override
  String get move => 'Mover';

  @override
  String get moveToTop => 'Mover al principio';

  @override
  String get moveToBottom => 'Mover al final';

  @override
  String get groupByTag => 'Agrupar por etiqueta';

  @override
  String get connecting => 'Conectando…';

  @override
  String get authShort => 'Autent.';

  @override
  String get remoteDesktopFitToWindow => 'Ajustar a la ventana';

  @override
  String get remoteDesktopActualSize => 'Tamaño real';

  @override
  String get remoteDesktopZoom => 'Ampliación';

  @override
  String get remoteDesktopViewOnly => 'Solo lectura';

  @override
  String get remoteDesktopDisableViewOnly => 'Desactivar solo lectura';

  @override
  String get remoteDesktopSendClipboardText => 'Enviar texto del portapapeles';

  @override
  String get remoteDesktopShowKeyboard => 'Mostrar teclado';

  @override
  String get remoteDesktopMoreControls => 'Más controles';

  @override
  String get remoteDesktopUseDirectPointer => 'Usar puntero directo';

  @override
  String get remoteDesktopUseTouchpadPointer => 'Usar puntero del panel táctil';

  @override
  String get remoteDesktopSendCtrlAltDelete => 'Enviar Ctrl+Alt+Supr';

  @override
  String get remoteDesktopReconnect => 'Reconectar';

  @override
  String get remoteDesktopFullScreen => 'Pantalla completa';

  @override
  String get remoteDesktopExitFullScreen => 'Salir de pantalla completa';

  @override
  String get remoteDesktopCloseSession => 'Cerrar sesión';

  @override
  String get remoteDesktopConnected => 'Conectado';

  @override
  String get remoteDesktopConnecting => 'Conectando';

  @override
  String get remoteDesktopReconnecting => 'Reconectando';

  @override
  String get remoteDesktopDisconnected => 'Desconectado';

  @override
  String get remoteDesktopGuideTouch => 'Panel táctil';

  @override
  String get remoteDesktopGuideTouchTip =>
      'Un dedo mueve el puntero como un panel táctil y un toque hace clic. Toca con dos dedos para clic derecho, arrastra con dos para desplazarte y pellizca para hacer zoom. Toca dos veces y mantén el dedo para arrastrar.';

  @override
  String get remoteDesktopGuideKeyboardTip =>
      'Abre el teclado en pantalla. Lo que escribas se envía al escritorio remoto.';

  @override
  String get remoteDesktopGuideViewOnlyTip =>
      'Deja de enviar el puntero y las teclas, para mirar sin hacer clic por accidente.';

  @override
  String get remoteDesktopGuideMoreTip =>
      'Aquí están Ctrl+Alt+Supr, reconectar y los controles que no caben en la barra. Si hay espacio, pantalla completa aparece como botón propio en la barra.';

  @override
  String get remoteDesktopVncClipboardLatin1Only =>
      'El portapapeles VNC solo admite texto Latin-1.';

  @override
  String get remoteDesktopAddProfile => 'Añadir perfil';

  @override
  String get remoteDesktopNoProfiles => 'No hay perfiles de escritorio remoto';

  @override
  String get remoteDesktopAdd => 'Añadir escritorio remoto';

  @override
  String get remoteDesktopEdit => 'Editar escritorio remoto';

  @override
  String get remoteDesktopDomain => 'Dominio (opcional)';

  @override
  String get remoteDesktopPassword => 'Contraseña (opcional)';

  @override
  String get remoteDesktopSavePassword => 'Guardar contraseña';

  @override
  String get remoteDesktopSavePasswordTip =>
      'Se guarda en la base de datos cifrada. Las copias de seguridad incluyen las contraseñas guardadas y siempre están cifradas.';

  @override
  String get remoteDesktopShareSession => 'Compartir sesión';

  @override
  String get remoteDesktopProtocol => 'Protocolo';

  @override
  String get remoteDesktopUniqueName =>
      'Los nombres de perfil deben ser únicos para este servidor.';

  @override
  String get remoteDesktopNameRequired => 'Introduce un nombre de perfil.';

  @override
  String get remoteDesktopHostRequired => 'Introduce un host de destino.';

  @override
  String get remoteDesktopPortRequired => 'Introduce un puerto válido.';

  @override
  String get remoteDesktopUsernameRequired =>
      'Introduce el nombre de usuario RDP.';

  @override
  String get remoteDesktopNameInvalid =>
      'El nombre del perfil puede tener hasta 64 caracteres y no puede contener saltos de línea.';

  @override
  String get remoteDesktopHostInvalid =>
      'El host de destino no puede contener espacios ni saltos de línea.';

  @override
  String get remoteDesktopProtocolInvalid => 'Protocolo no compatible.';

  @override
  String get remoteDesktopCredentialInvalid =>
      'El usuario y el dominio pueden tener hasta 256 caracteres y no pueden contener saltos de línea.';

  @override
  String get remoteDesktopVncPasswordHint =>
      'El VNC clásico solo usa los primeros 8 caracteres';

  @override
  String get remoteDesktopVncPasswordAscii =>
      'Las contraseñas VNC clásicas solo pueden contener caracteres ASCII.';

  @override
  String get remoteDesktopCertificateRequired =>
      'Se requiere confirmar el certificado';

  @override
  String get remoteDesktopWaiting => 'Esperando al escritorio…';

  @override
  String get remoteDesktopFailStandardRdpSecurityOnly =>
      'El servidor solo ofrece Standard RDP Security (RC4), que no es compatible. En xrdp.ini, establezca security_layer=tls (o negotiate) y asegúrese de que xrdp pueda leer su certificado TLS.';

  @override
  String get remoteDesktopFailServerCertificateMissing =>
      'El servidor no tiene certificado TLS. Instale uno en el servidor; para xrdp, configure certificate y key_file en xrdp.ini.';

  @override
  String get remoteDesktopFailClientCertificateRequired =>
      'El servidor exige un certificado de cliente (inicio de sesión con tarjeta inteligente), que no es compatible.';

  @override
  String get remoteDesktopFailWrongCredentials =>
      'Nombre de usuario o contraseña incorrectos.';

  @override
  String get remoteDesktopFailAccountLockedOut =>
      'La cuenta está bloqueada. Inténtelo más tarde o pida a un administrador que la desbloquee.';

  @override
  String get remoteDesktopFailAccountDisabled =>
      'La cuenta está deshabilitada.';

  @override
  String get remoteDesktopFailAccountExpired => 'La cuenta ha caducado.';

  @override
  String get remoteDesktopFailPasswordExpired =>
      'La contraseña ha caducado o debe cambiarse. Cámbiela primero en el servidor.';

  @override
  String get remoteDesktopFailLogonRestricted =>
      'La cuenta no puede iniciar sesión a esta hora o desde este dispositivo, o su contraseña vacía no está permitida para el inicio de sesión remoto.';

  @override
  String get remoteDesktopFailRemoteLogonDenied =>
      'La cuenta no tiene permiso para iniciar sesión mediante Escritorio remoto. Agréguela al grupo Remote Desktop Users en el servidor.';

  @override
  String get remoteDesktopFailFreshCredentialsRequired =>
      'El servidor no acepta credenciales guardadas. Vuelva a introducir la contraseña.';

  @override
  String get remoteDesktopFailIdleTimeout =>
      'La sesión se desconectó tras el límite de inactividad del servidor.';

  @override
  String get remoteDesktopFailSessionTimeLimit =>
      'La sesión alcanzó el límite de tiempo del servidor.';

  @override
  String get remoteDesktopFailReplacedByOtherConnection =>
      'Otra conexión tomó el control de esta sesión.';

  @override
  String get remoteDesktopFailDisconnectedOnServer =>
      'La sesión se desconectó en el servidor.';

  @override
  String get remoteDesktopFailLoggedOffByAdministrator =>
      'Un administrador cerró la sesión.';

  @override
  String get remoteDesktopFailLoggedOff => 'Se cerró la sesión.';

  @override
  String get remoteDesktopFailServerShutdown => 'El servidor se está apagando.';

  @override
  String get remoteDesktopFailServerReboot =>
      'El servidor se está reiniciando.';

  @override
  String get remoteDesktopFailServerDeniedConnection =>
      'El servidor rechazó la conexión.';

  @override
  String get remoteDesktopFailLicensingFailed =>
      'Falló la concesión de licencias de Escritorio remoto en el servidor. Compruebe su servidor de licencias y las licencias de acceso de cliente (CAL).';

  @override
  String get remoteDesktopFailVncSecurityUnsupported =>
      'El servidor VNC no ofrece ningún tipo de seguridad compatible; solo se admite contraseña VNC o ninguno. En TigerVNC, configure SecurityTypes=VncAuth.';

  @override
  String get remoteDesktopFailPasswordRequired =>
      'El servidor VNC requiere una contraseña.';

  @override
  String get tcpTargetUnreachable =>
      'El servidor no pudo conectarse a esta dirección. Compruebe que el servicio está en ejecución y escucha en ese puerto.';

  @override
  String get sshTcpForwardingProhibited =>
      'El servidor SSH rechazó reenviar esta conexión. Compruebe AllowTcpForwarding y PermitOpen en su sshd_config, y cualquier opción no-port-forwarding o permitopen de la clave en authorized_keys.';

  @override
  String get monitorRelayForbidden =>
      'El Monitor rechazó esta conexión: ha cambiado su contraseña o no acepta conexiones por HTTP sin cifrar. Inicia sesión de nuevo o conéctate por HTTPS.';

  @override
  String get remoteDesktopCertificateChanged =>
      'El certificado del escritorio remoto ha cambiado';

  @override
  String get remoteDesktopTrustCertificate => '¿Confiar en el certificado?';

  @override
  String get remoteDesktopCertificateChangedTip =>
      'La huella del certificado ya no coincide con el valor guardado. Verifica la nueva huella antes de reemplazar la confianza.';

  @override
  String get remoteDesktopCertificateUnverifiedTip =>
      'El sistema no pudo verificar este certificado. Verifica su huella SHA-256 antes de continuar.';

  @override
  String get remoteDesktopReplaceTrust => 'Reemplazar confianza';

  @override
  String get remoteDesktopTrustReconnect => 'Confiar y reconectar';

  @override
  String get certTrust => 'Confiar';

  @override
  String remoteDesktopDeleteProfile(String name) {
    return '¿Eliminar el perfil de escritorio remoto “$name”?';
  }

  @override
  String remoteDesktopReconnectAttempt(int attempt) {
    return 'Reconectando ($attempt/3)…';
  }

  @override
  String remoteDesktopPreviousCertificate(String fingerprint) {
    return 'Confiado anteriormente\n$fingerprint';
  }

  @override
  String remoteDesktopCertificateSubject(String subject) {
    return 'Sujeto: $subject';
  }

  @override
  String remoteDesktopCertificateIssuer(String issuer) {
    return 'Emisor: $issuer';
  }

  @override
  String remoteDesktopCertificateValidity(String start, String end) {
    return 'Válido: $start – $end';
  }

  @override
  String get pveAuthToken => 'Token de API';

  @override
  String get pveVersionLow =>
      'Esta función está actualmente en fase de prueba y solo se ha probado en PVE 8+. Úsela con precaución.';

  @override
  String get pveTokenId => 'ID del token';

  @override
  String get pveTokenSecret => 'Secreto del token';

  @override
  String get pveTokenTip =>
      'Créalo en PVE en Centro de datos → Permisos → API Tokens. Necesita VM.Audit, VM.PowerMgmt, VM.Console, VM.Snapshot, VM.Snapshot.Rollback, Datastore.Audit y Sys.Audit en las rutas que se mostrarán; con la separación de privilegios activada, concédelos al propio token.';

  @override
  String pveTokenNoPrivileges(String account, String command) {
    return 'El token $account no puede ver nada en este host. Un token con separación de privilegios no tiene los permisos de su usuario; concédeselos en el host PVE:\n$command\no desmarca «Privilege Separation» en el token.';
  }

  @override
  String pveUserNoPrivileges(String account, String command) {
    return '$account no puede ver nada en este host. Concédele permisos en el host PVE:\n$command';
  }

  @override
  String get pveTokenIdInvalid =>
      'El ID del token debe tener la forma user@realm!tokenid';

  @override
  String get pvePasswordAuthTip =>
      'Inicia sesión como el usuario SSH en el realm PAM, con la contraseña SSH, o con la contraseña de PVE de abajo cuando SSH usa una clave. Se pide un código de doble factor cuando hace falta.';

  @override
  String get pveCertUnpinned =>
      'Ninguno confirmado todavía. Salvo que lo firme una CA de confianza, la próxima conexión mostrará el certificado para confirmarlo.';

  @override
  String get pveCertForget => 'Olvidar certificado';

  @override
  String get pveCertForgetTip =>
      'La próxima conexión volverá a mostrar el certificado de PVE para confirmarlo.';

  @override
  String get virtualization => 'Virtualización';

  @override
  String get virtGuests => 'Máquinas virtuales';

  @override
  String get virtHosts => 'Hosts';

  @override
  String get virtCheckServer => 'Comprobar este servidor';

  @override
  String get virtCheckAll => 'Comprobar todos los servidores';

  @override
  String get virtProbeNotChecked => 'Aún sin comprobar';

  @override
  String get virtProbeAbsent => 'No es un host';

  @override
  String virtProbeContainer(String kind) {
    return 'Contenedor $kind';
  }

  @override
  String get virtProbeContainerTip =>
      'Este servidor se ejecuta en un contenedor, así que es un invitado y no un host. Se gestiona desde el host que lo ejecuta.';

  @override
  String get virtProbePve => 'PVE, sin configurar';

  @override
  String virtPveSetupTip(String version) {
    return 'En este servidor se ejecuta $version. Completa su acceso a la API en los ajustes del servidor (se recomienda un token de API) para gestionar aquí sus máquinas virtuales y contenedores.';
  }

  @override
  String get virtNoHosts => 'No hay hosts de virtualización';

  @override
  String get virtNoHostsTip =>
      'Un servidor con Proxmox VE y su acceso a la API completado es un host, y también uno donde virsh responde. Los demás servidores se pueden comprobar desde el selector de hosts.';

  @override
  String get virtNoGuests => 'No hay máquinas virtuales ni contenedores';

  @override
  String get virtPaused => 'En pausa';

  @override
  String get virtStarting => 'Iniciando…';

  @override
  String get virtStopping => 'Deteniendo…';

  @override
  String get virtRebooting => 'Reiniciando…';

  @override
  String get virtMigrating => 'Migrando…';

  @override
  String get virtBackingUp => 'Haciendo copia de seguridad…';

  @override
  String get virtResume => 'Reanudar';

  @override
  String get virtOverview => 'Resumen';

  @override
  String get virtConsole => 'Consola';

  @override
  String get virtConsoleNone =>
      'Este invitado no tiene ninguna consola configurada';

  @override
  String get virtConsoleGraphical => 'Gráfica';

  @override
  String get virtVncPasswordNeeded => 'Esta pantalla pide una contraseña';

  @override
  String get virtConsoleSerialTip =>
      'Abre la consola serie del invitado con virsh en el host. Desconectar, o Ctrl+], vuelve al shell del host.';

  @override
  String virtConsoleVia(String transport) {
    return 'vía $transport';
  }

  @override
  String get virtConsoleEnterTip => '¿Sin salida? Pulsa Intro';

  @override
  String virtConsoleAutoEnter(int seconds) {
    String _temp0 = intl.Intl.pluralLogic(
      seconds,
      locale: localeName,
      other: '$seconds segundos',
      one: '1 segundo',
    );
    return 'Se pulsará Intro en $_temp0 para mostrar el indicador';
  }

  @override
  String get virtConsoleEnterNow => 'Ahora';

  @override
  String get virtOffTip =>
      'Iníciala para ver aquí la CPU, la memoria, el disco y la red en directo.';

  @override
  String get virtAllocated => 'Asignado';

  @override
  String virtRunningCount(int running, int total) {
    return '$running en ejecución · $total en total';
  }

  @override
  String get virtTemplate => 'Plantilla';

  @override
  String get virtAutostart => 'Se inicia con el host';

  @override
  String get virtErrUnreachable => 'No se pudo acceder a este host';

  @override
  String get virtErrNotConfigured =>
      'La configuración de PVE de este servidor está incompleta';

  @override
  String get virtErrNotConfiguredTip =>
      'Revisa la dirección y la contraseña o el token de API en la configuración del servidor.';

  @override
  String get virtErrAuthFailed => 'El host rechazó el inicio de sesión';

  @override
  String get virtErrCertUnconfirmed => 'Confirma el certificado del host';

  @override
  String get virtErrCertChanged => 'El certificado del host ha cambiado';

  @override
  String get virtErrRelayNotGranted =>
      'El Monitor no abre conexiones TCP desde el servidor a través de este enlace.';

  @override
  String get virtErrExecNotGranted => 'El Monitor no ejecuta comandos';

  @override
  String get virtErrNotInstalled => 'virsh no está instalado en este servidor';

  @override
  String get virtErrServerRemoved => 'Este servidor ya no existe';

  @override
  String get virtErrSudoRequired =>
      'sudo necesita una contraseña para acceder a libvirt';

  @override
  String get virtErrSudoRejected => 'sudo rechazó la contraseña';

  @override
  String get virtErrInvalidResponse => 'El host respondió de forma inesperada';

  @override
  String get virtErrActionFailed => 'El host rechazó la acción';

  @override
  String get remoteSessionIdleTimeout => 'Cerrar al dejarla inactiva';

  @override
  String get remoteSessionIdleTimeoutTip =>
      'Indica cuánto tiempo permanece conectada una sesión de escritorio remoto o de consola después de salir. Antes de cerrarla, aparecerá un aviso que te dará 10 segundos para mantenerla abierta.';

  @override
  String get remoteSessionKeepAlive => 'Mantener';

  @override
  String get remoteSessionClosedAway => 'Cerrado por inactividad';

  @override
  String remoteSessionClosingIn(int seconds) {
    return 'Se cierra en $seconds s';
  }

  @override
  String get virtSnapshots => 'Instantáneas';

  @override
  String get virtSnapshotCreate => 'Crear instantánea';

  @override
  String get virtSnapshotNone => 'Aún no hay instantáneas';

  @override
  String get virtSnapshotWithMemory => 'Discos y memoria';

  @override
  String get virtSnapshotDiskOnly => 'Solo discos';

  @override
  String get virtSnapshotParent => 'Padre';

  @override
  String get virtSnapshotRevert => 'Revertir';

  @override
  String get virtSnapshotMemory => 'Incluir memoria';

  @override
  String get virtSnapshotMemoryTip =>
      'Al revertir, el invitado continúa desde este momento.';

  @override
  String get virtSnapshotMemoryAlways =>
      'Aquí, una instantánea de un invitado en ejecución siempre incluye su memoria.';

  @override
  String get virtSnapshotMemoryOff =>
      'El invitado no está en ejecución, así que solo se guardan sus discos.';

  @override
  String get virtSnapshotNameInvalid =>
      'Primero una letra y luego letras, dígitos, - o _; de 2 a 40 caracteres.';

  @override
  String get virtSnapshotNameTaken =>
      'Ya existe una instantánea con este nombre.';

  @override
  String get virtSnapshotRevertTip =>
      'Revertir descarta todos los cambios hechos desde la instantánea.';

  @override
  String virtSnapshotRevertAsk(String guest, String snapshot) {
    return '¿Revertir $guest a $snapshot? Se perderán todos los cambios desde entonces.';
  }

  @override
  String virtSnapshotRevertStops(String guest) {
    return 'Esta instantánea no tiene memoria: $guest se detendrá.';
  }

  @override
  String get virtSnapshotStartAfter => 'Iniciarlo después';

  @override
  String get virtVolumes => 'Volúmenes';

  @override
  String get virtNoPools => 'No hay grupos de almacenamiento';

  @override
  String get virtNoNetworks => 'No hay redes';

  @override
  String get virtPoolInactive =>
      'El grupo no está activo, así que no se pueden listar sus volúmenes.';

  @override
  String get virtShared => 'Compartido entre nodos';

  @override
  String get virtBackingFile => 'Archivo base';

  @override
  String get virtNetIsolated => 'Aislada';

  @override
  String get virtNetBridged => 'Puente';

  @override
  String get virtNetRouted => 'Enrutada';

  @override
  String get virtBridge => 'Puente';

  @override
  String get virtPorts => 'Puertos';

  @override
  String get virtAttachedGuests => 'Invitados en ella';

  @override
  String get virtNoAttachedGuests => 'Ningún invitado en ella';

  @override
  String get virtCreateVm => 'Nueva máquina virtual';

  @override
  String get virtCreateLxc => 'Nuevo contenedor';

  @override
  String get virtCreateGuest => 'Nueva máquina virtual o contenedor';

  @override
  String get virtKindVm => 'Máquina virtual';

  @override
  String get virtKindLxc => 'Contenedor';

  @override
  String get virtHostname => 'Nombre de host';

  @override
  String get virtInstallMedia => 'Medio de instalación';

  @override
  String get virtNoIsos => 'No hay imágenes ISO en este host';

  @override
  String get virtNoTemplates =>
      'No hay plantillas de contenedor en este host. En PVE, las plantillas CT de un almacenamiento permiten descargar una.';

  @override
  String get virtNoDiskStorage =>
      'Ningún almacenamiento de este host admite un disco nuevo';

  @override
  String get virtStartAfterCreate => 'Iniciarla al crearla';

  @override
  String get virtUnprivileged => 'Contenedor sin privilegios';

  @override
  String get virtUnprivilegedTip => 'Su root es un usuario normal en el host.';

  @override
  String get virtSshKeys => 'Claves públicas SSH';

  @override
  String get virtCredentialsTip =>
      'Una contraseña de root, claves SSH o ambas.';

  @override
  String virtCreated(String name) {
    return '$name creado';
  }

  @override
  String virtCreatedNotStarted(String name) {
    return '$name se creó pero no se inició';
  }

  @override
  String get virtErrExists =>
      'Ya existe un invitado o un disco con este nombre';

  @override
  String get virtCreateNameInvalidLibvirt =>
      'Letras, dígitos, ., _ y -, empezando por una letra o un dígito; hasta 63 caracteres.';

  @override
  String get virtCreateNameInvalidPve =>
      'Letras, dígitos y -, en partes separadas por puntos; hasta 63 caracteres.';

  @override
  String get virtCreateNameTaken => 'Ya existe un invitado con este nombre.';

  @override
  String get virtCreateVmidTaken => 'Este VMID está ocupado.';

  @override
  String get virtCreateCoresInvalid =>
      'Más núcleos de los que permite este host.';

  @override
  String get virtCreateMemoryInvalid => 'No hay suficiente memoria disponible.';

  @override
  String get virtCreateStorageMissing => 'Elige dónde guardar el disco.';

  @override
  String get virtCreateDiskInvalid => 'De 1 GiB a 64 TiB.';

  @override
  String get virtCreateTemplateMissing => 'Elige una plantilla.';

  @override
  String get virtCreateCredentialsMissing =>
      'Establece una contraseña de root o una clave pública SSH.';

  @override
  String virtCreatePasswordShort(int min) {
    return 'Al menos $min caracteres.';
  }

  @override
  String get virtCreateSshKeysInvalid => 'Una clave pública OpenSSH por línea.';

  @override
  String get virtDeleteDisks => 'Eliminar también sus discos';

  @override
  String get virtDeleteDisksPve =>
      'Sus discos se eliminan con él; el medio de instalación se conserva.';

  @override
  String virtDeleted(String name) {
    return '$name eliminado';
  }

  @override
  String get pveTokenTipCreate =>
      'Crear y eliminar invitados también requiere VM.Allocate, VM.Config.*, Datastore.AllocateSpace y SDN.Use.';

  @override
  String get pveTokenTipHardware =>
      'Editar el hardware requiere VM.Config.CPU, VM.Config.Memory, VM.Config.Disk, VM.Config.CDROM, VM.Config.Network y VM.Config.Options; los discos e interfaces nuevos requieren además Datastore.AllocateSpace y SDN.Use. La tarjeta gráfica y los dispositivos USB y PCI también necesitan VM.Config.HWType; un dispositivo pasado mediante una asignación de recursos necesita Mapping.Use sobre ella, y Mapping.Audit para listarlas.';

  @override
  String get pveTokenTipBackup =>
      'Clonar necesita VM.Clone, copiar y restaurar VM.Backup, y convertir en plantilla VM.Allocate; las tareas de copia también necesitan Sys.Audit para leerlas y Sys.Modify en / para crearlas, editarlas y borrarlas, con Datastore.AllocateSpace donde vaya la copia o la copia de seguridad.';

  @override
  String get virtErrConflict => 'Cambiado en otro lugar';

  @override
  String get virtErrConflictTip =>
      'Alguien cambió esta configuración después de leerla aquí, así que no se cambió nada. Se ha vuelto a leer: repite el cambio si aún procede.';

  @override
  String get virtHardware => 'Hardware';

  @override
  String get virtHwAddDisk => 'Añadir disco';

  @override
  String get virtHwAddMount => 'Añadir punto de montaje';

  @override
  String get virtHwAddNic => 'Añadir interfaz de red';

  @override
  String get virtHwAppliesOnRestart =>
      'Guardado. Se aplica en el próximo arranque.';

  @override
  String get virtHwAutostart => 'Arrancar con el host';

  @override
  String get virtHwAutostartPve => 'onboot · se arrancan por orden de VMID';

  @override
  String get virtHwBalloonLibvirt => 'Memoria actual';

  @override
  String get virtHwBalloonNote =>
      'Permite al host recuperar la memoria libre del invitado cuando escasea';

  @override
  String get virtHwBoot => 'Arranque';

  @override
  String get virtHwBootOrder => 'Orden de arranque';

  @override
  String get virtHwBootTip =>
      'Las flechas mueven un dispositivo; al tocarlo se activa o no el arranque desde él.';

  @override
  String get virtHwCdrom => 'CD-ROM';

  @override
  String get virtHwConfigFile => 'Archivo de configuración';

  @override
  String get virtHwCores => 'Núcleos';

  @override
  String get virtHwCpuTypeDefault => 'Predeterminado';

  @override
  String get virtHwDeleteVolume => 'Eliminar también su volumen';

  @override
  String get virtHwDetach => 'Desconectar';

  @override
  String get virtHwDiskHotplug =>
      'Conectable en caliente: se puede añadir en ejecución';

  @override
  String get virtHwDisksLxc => 'Disco raíz y puntos de montaje';

  @override
  String get virtHwEject => 'Expulsar';

  @override
  String get virtHwEmpty => 'Sin medio';

  @override
  String get virtHwFirewall => 'Cortafuegos';

  @override
  String virtHwFree(String size) {
    return '$size libres';
  }

  @override
  String get virtHwGrow => 'Ampliar';

  @override
  String get virtHwGrowNote => 'Los discos solo crecen a partir de su tamaño.';

  @override
  String get virtHwGrowNoteRunning =>
      'Los discos solo crecen. Ampliado en ejecución, hay que ampliar la partición dentro del invitado.';

  @override
  String get virtHwGuestUsed => 'Usada por el invitado';

  @override
  String virtHwHostCpus(int threads, int allocated) {
    return 'Host $threads hilos · $allocated asignados';
  }

  @override
  String virtHwHostMem(String total, String allocated) {
    return 'Host $total · $allocated asignados';
  }

  @override
  String get virtHwHotplugNow => 'En caliente: se aplica al instante.';

  @override
  String get virtHwIssueBootEmpty => 'Marca al menos un dispositivo';

  @override
  String virtHwIssueCpuCount(int max) {
    return 'Entre 1 y $max vCPU en total';
  }

  @override
  String get virtHwIssueCpuOnline => 'vCPU activas: de 1 al total';

  @override
  String get virtHwIssueDiskShrink => 'Mayor que ahora: los discos solo crecen';

  @override
  String get virtHwIssueDiskSize => 'De 1 a 65536 GiB';

  @override
  String virtHwIssueMemory(int min, int max) {
    return 'De $min a $max MiB';
  }

  @override
  String get virtHwIssueMemoryMin => 'No más que la memoria';

  @override
  String get virtHwIssueMountPoint => 'Una ruta absoluta, como /data';

  @override
  String get virtHwIssueStorageSpace =>
      'Más de lo que el almacenamiento tiene libre';

  @override
  String get virtHwLater => 'Se aplica al reiniciar';

  @override
  String get virtHwLess => 'Menos';

  @override
  String get virtHwLinkDown => 'Desconectada';

  @override
  String get virtHwLinkNote =>
      'Apagado, el invitado ve el cable desenchufado; no hace falta reiniciar';

  @override
  String get virtHwLinkUp => 'Conectada';

  @override
  String get virtHwMac => 'Dirección MAC';

  @override
  String get virtHwModel => 'Modelo';

  @override
  String get virtHwMore => 'Más';

  @override
  String get virtHwMountFromPool =>
      'Los puntos de montaje se asignan directamente desde un almacenamiento';

  @override
  String get virtHwMountPoint => 'Punto de montaje';

  @override
  String get virtHwMoveDown => 'Bajar';

  @override
  String get virtHwMoveUp => 'Subir';

  @override
  String get virtHwNewDisk => 'Nuevo disco';

  @override
  String get virtHwNewMount => 'Nuevo punto de montaje';

  @override
  String get virtHwNewNic => 'Nueva interfaz de red';

  @override
  String get virtHwNicHotplug =>
      'Las interfaces virtio admiten conexión en caliente';

  @override
  String get virtHwNics => 'Interfaces de red';

  @override
  String get virtHwNoMedia => 'Sin medio';

  @override
  String get virtHwNoNetworks => 'No hay redes ni puentes aquí';

  @override
  String get virtHwNoStorage => 'Ningún almacenamiento aquí admite discos';

  @override
  String get virtHwOnline => 'vCPU activas';

  @override
  String get virtHwPendingBanner =>
      'Algunos cambios de hardware se aplican al reiniciar';

  @override
  String get virtHwPickNet => 'Elige una red';

  @override
  String get virtHwPickPool => 'Elige un almacenamiento y un tamaño';

  @override
  String get virtHwProcessor => 'Procesador';

  @override
  String get virtHwRemove => 'Quitar';

  @override
  String get virtHwRemoveCdrom => 'Quitar CD-ROM';

  @override
  String virtHwRemoveDiskAsk(String disk, String guest) {
    return '¿Quitar $disk de $guest?';
  }

  @override
  String virtHwRemoveNicAsk(String nic, String guest) {
    return '¿Quitar $nic de $guest?';
  }

  @override
  String get virtHwResources => 'Recursos';

  @override
  String get virtHwRestartNow => 'Reiniciar ahora';

  @override
  String get virtHwRevert => 'Revertir';

  @override
  String get virtHwRevertAll => 'Revertir todo';

  @override
  String get virtSetRenameStopped =>
      'Apaga el invitado para renombrarlo: libvirt solo renombra un invitado que no está en ejecución.';

  @override
  String virtSetIssueDescription(int max) {
    return 'Como máximo $max bytes (UTF-8), sin caracteres de control.';
  }

  @override
  String get virtSetManualStart => 'Inicio manual';

  @override
  String get virtSetProtection => 'Protección';

  @override
  String get virtSetProtectionNote =>
      'Impide eliminar el invitado y modificar sus discos';

  @override
  String get virtSetIrreversible => 'No se puede deshacer';

  @override
  String get virtSetDeleteStopFirst => 'Apágalo antes de eliminarlo.';

  @override
  String get virtSetDeleteProtected =>
      'La protección está activada: desactívala primero en General.';

  @override
  String get virtSetDeleteAgain => 'Pulsa de nuevo para confirmar';

  @override
  String virtSetDeleteConfirm(String name) {
    return 'Eliminar $name';
  }

  @override
  String get virtSetDeleteVm => 'Eliminar máquina virtual';

  @override
  String get virtSetDeleteLxc => 'Eliminar contenedor';

  @override
  String get virtHwSockets => 'Sockets';

  @override
  String get virtHwSource => 'Origen';

  @override
  String get virtHwSwap => 'Memoria de intercambio';

  @override
  String get virtHwTopology => 'Sockets × núcleos';

  @override
  String virtHwTopologyValue(int sockets, int cores, int threads) {
    return '$sockets sockets × $cores núcleos × $threads hilos';
  }

  @override
  String virtHwTotal(String size) {
    return '$size en total';
  }

  @override
  String get virtHwVolumeKept =>
      'Se quitó la configuración del disco, pero la máquina virtual en ejecución todavía lo usa, así que el volumen se conserva por ahora. Se desconectará la próxima vez que se inicie la máquina.';

  @override
  String get virtHwBus => 'Bus';

  @override
  String get virtHwCache => 'Caché';

  @override
  String get virtHwBusStopped => 'El bus solo cambia con el invitado detenido.';

  @override
  String get virtHwMacGenerate => 'Generar';

  @override
  String get virtHwIssueMac =>
      'Debe ser una dirección MAC unicast, como 52:54:00:12:34:56';

  @override
  String get virtHwIssueStopFirst => 'Detén primero el invitado';

  @override
  String get virtHwIssueStorageMissing => 'Elige primero un almacenamiento';

  @override
  String get virtHwIssueDevice => 'Elige primero un dispositivo';

  @override
  String get virtHwDevices => 'CD-ROM y paso directo';

  @override
  String get virtHwDevicesEmpty => 'Paso directo USB y PCI, CD-ROM, TPM';

  @override
  String get virtHwAddDevice => 'Añadir dispositivo';

  @override
  String get virtHwNewDevice => 'Nuevo dispositivo';

  @override
  String get virtHwUsbHotplug =>
      'El paso directo USB admite conexión en caliente.';

  @override
  String get virtHwPci => 'Paso directo PCI';

  @override
  String get virtHwIommuOffTitle => 'El host no tiene IOMMU';

  @override
  String get virtHwIommuOffBody =>
      'Activa primero VT-d o AMD-Vi en la BIOS del host y la IOMMU en su kernel. Hasta entonces, un invitado con un dispositivo PCI no arrancará.';

  @override
  String get virtHwPciTitle => 'Requiere IOMMU en el host';

  @override
  String get virtHwPciBody =>
      'Una vez pasado, el host no puede usar el dispositivo y el invitado no puede migrar en caliente.';

  @override
  String virtHwIommuGroup(int group) {
    return 'Grupo IOMMU $group';
  }

  @override
  String virtHwIommuShared(int count) {
    return '$count dispositivos comparten su grupo IOMMU y se pasan juntos';
  }

  @override
  String get virtHwNoHostDevices =>
      'No hay dispositivos para pasar en este host';

  @override
  String get virtHwMappingsOnly =>
      'Aquí solo se pueden usar asignaciones de recursos: PVE solo deja a root@pam, con su contraseña, pasar un dispositivo directo. Crea asignaciones en Centro de datos → Asignaciones de recursos.';

  @override
  String get virtHwTpmNote => 'Windows 11 necesita TPM 2.0.';

  @override
  String get virtHwDisplay => 'Pantalla';

  @override
  String get virtHwProtocol => 'Protocolo';

  @override
  String get virtHwListen => 'Escucha';

  @override
  String get virtHwGpu => 'Tarjeta gráfica';

  @override
  String get virtHwListenAllTitle => 'La consola queda expuesta a la red';

  @override
  String get virtHwListenAllBody =>
      'Escuchar en todas las direcciones permite que cualquiera que alcance el host abra la consola. Mantén 127.0.0.1 y conéctate por un túnel SSH.';

  @override
  String get virtHwFirmware => 'Firmware';

  @override
  String get virtHwUefiSub =>
      'OVMF · compatible con Secure Boot, lo requiere Windows 11';

  @override
  String get virtHwBiosSub => 'SeaBIOS · sistemas antiguos y discos MBR';

  @override
  String get virtHwSecureBootNote =>
      'Solo arranca kernels y cargadores firmados';

  @override
  String get virtHwFirmwareWarnTitle =>
      'No cambies el firmware de un sistema instalado';

  @override
  String get virtHwFirmwareWarnBody =>
      'Cambiar entre UEFI y BIOS impide arrancar un sistema instalado.';

  @override
  String get virtHwFirmwareStopped =>
      'El firmware solo cambia con el invitado detenido.';

  @override
  String get virtHwSecureBootVars =>
      'Activar o desactivar Secure Boot vuelve a crear las variables EFI; se pierden las entradas de arranque guardadas en ellas.';

  @override
  String get virtHwEfiStorage => 'Dónde van las variables EFI';

  @override
  String virtHwSwitchFirmwareAsk(String guest, String firmware) {
    return '¿Cambiar $guest a $firmware?';
  }

  @override
  String get virtCloneName => 'Nombre nuevo';

  @override
  String get virtCloneFull => 'Clon completo';

  @override
  String get virtCloneCopyDisks => 'Copiar el contenido de los discos';

  @override
  String get virtCloneLinkedNote =>
      'Desactivado: un clon enlazado, que depende de los discos de la plantilla';

  @override
  String get virtCloneFullOnly =>
      'Solo una plantilla puede clonarse como clon enlazado';

  @override
  String get virtCloneEmptyNote =>
      'Desactivado: discos nuevos vacíos del mismo tamaño';

  @override
  String get virtCloneStopFirst => 'Apágala antes de clonarla.';

  @override
  String get virtCloneFullShort => 'Completo';

  @override
  String get virtCloneLinkedShort => 'Enlazado';

  @override
  String get virtCloneEmptyShort => 'Discos vacíos';

  @override
  String get virtCloning => 'Clonando…';

  @override
  String virtCloned(String name) {
    return 'Clonado como $name';
  }

  @override
  String get virtBackupPlan => 'Plan';

  @override
  String get virtBackupPlanWhere => 'Centro de datos → Copia de seguridad';

  @override
  String get virtBackupNoPlanShort => 'Sin plan';

  @override
  String get virtBackupNoPlan =>
      'Ninguna tarea programada de copia incluye este invitado.';

  @override
  String get virtBackupKeep => 'Conservar';

  @override
  String get virtBackupJobDisabled => 'Esta tarea está desactivada.';

  @override
  String virtBackupCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count copias',
      one: '1 copia',
    );
    return '$_temp0';
  }

  @override
  String virtSnapshotCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count instantáneas',
      one: '1 instantánea',
    );
    return '$_temp0';
  }

  @override
  String get virtBackupNoStorage =>
      'Ningún almacenamiento de este nodo admite copias.';

  @override
  String get virtBackupLiveTip =>
      'La máquina virtual sigue en marcha: copia de seguridad en modo snapshot, sin interrupciones.';

  @override
  String get virtBackupStoppedTip => 'Apagado: se copia tal como está';

  @override
  String get virtBackupNow => 'Copiar ahora';

  @override
  String get virtBackupNotes => 'Notas';

  @override
  String get virtBackupProtected =>
      'Protegida: no se puede eliminar hasta quitar la protección en PVE.';

  @override
  String virtBackupVerified(String state) {
    return 'Verificación: $state';
  }

  @override
  String get virtBackupRestoreOverwrites =>
      'Restaurar sobrescribe los discos actuales';

  @override
  String get virtBackupStopFirst => 'Apágala antes de restaurar.';

  @override
  String get virtBackupRestoreAgain =>
      'Los discos y la configuración del invitado se reemplazan por los de la copia.';

  @override
  String get virtBackupDeleteConfirm => 'Eliminar copia';

  @override
  String get virtBackupRestoreNew => 'Restaurar como nuevo';

  @override
  String get virtBackupRestoreConfirm => 'Restaurar encima';

  @override
  String get virtBackupDone => 'Copia terminada';

  @override
  String get virtBackupDeleted => 'Copia eliminada';

  @override
  String virtBackupRestored(String time) {
    return 'Restaurado desde $time';
  }

  @override
  String pveNeedsPrivilege(
    String account,
    String privilege,
    String path,
    String command,
  ) {
    return 'A $account le falta $privilege en $path. Concédalo en el host PVE:\n$command';
  }

  @override
  String get virtCanDelete => 'Se puede eliminar';

  @override
  String get virtInUse => 'En uso';

  @override
  String get virtOps => 'Operaciones';

  @override
  String get virtPool => 'Pool de almacenamiento';

  @override
  String get virtPoolNew => 'Nuevo pool de almacenamiento';

  @override
  String get virtStorageAdd => 'Añadir almacenamiento';

  @override
  String virtPoolUsedPct(String pct) {
    return '$pct % usado';
  }

  @override
  String get virtPoolInUse =>
      'Una VM usa un volumen de aquí, así que el pool no se puede detener ni eliminar.';

  @override
  String get virtPoolDelete => 'Eliminar pool';

  @override
  String get virtStorageRemove => 'Quitar almacenamiento';

  @override
  String virtPoolDeleteAsk(String name) {
    return '¿Eliminar el pool $name? Se borra su definición; sus volúmenes se quedan donde están.';
  }

  @override
  String virtStorageRemoveAsk(String name) {
    return '¿Quitar el almacenamiento $name de la configuración de PVE? Lo que contiene se conserva.';
  }

  @override
  String virtPoolDeleteKeepsVolumes(int count) {
    return 'Sus $count volúmenes se conservan en el disco.';
  }

  @override
  String get virtPoolDeleteStorage =>
      'Eliminar también su directorio (solo si está vacío)';

  @override
  String virtPoolStopAsk(String name) {
    return '¿Detener el pool $name? No se podrán listar ni crear volúmenes hasta que vuelva a iniciarse.';
  }

  @override
  String get virtStorageClusterWide =>
      'Se aplica a todos los nodos del clúster que tienen este almacenamiento.';

  @override
  String get virtStorageDisable => 'Desactivar';

  @override
  String get virtStorageEnable => 'Activar';

  @override
  String virtStorageDisableAsk(String name) {
    return '¿Desactivar el almacenamiento $name? Las VM con discos en él no arrancarán hasta que se active de nuevo.';
  }

  @override
  String get virtPoolLogicalNote =>
      'Se usa un grupo de volúmenes existente tal cual; no se formatea nada.';

  @override
  String get virtPoolMountPoint => 'Punto de montaje';

  @override
  String get virtPoolSourceNfs => 'Origen (host:/ruta)';

  @override
  String get virtPoolSourceVg => 'Grupo de volúmenes';

  @override
  String get virtPoolSourceThin => 'Grupo de volúmenes / thin pool';

  @override
  String get virtPoolSourceZfs => 'Pool ZFS';

  @override
  String get virtPoolTypeVg => 'Grupo de volúmenes LVM';

  @override
  String get virtResNameEmpty => 'Introduzca un nombre';

  @override
  String get virtResNotFound => 'Ya no está en este host';

  @override
  String get virtResUnsupported => 'Este host no lo admite';

  @override
  String get virtResNameInvalid =>
      'No es un nombre que admita este host (letras, dígitos, . _ -)';

  @override
  String get virtResSourceInvalid => 'No es una ruta u origen válido';

  @override
  String get virtResTargetInvalid => 'Una ruta absoluta';

  @override
  String get virtResCidrInvalid =>
      'Una dirección con prefijo, p. ej. 192.168.150.1/24';

  @override
  String get virtResDhcpInvalid =>
      'Dos direcciones de la red, en orden, sin la del host';

  @override
  String get virtResSubnetTaken => 'Otra red de aquí está en esta subred';

  @override
  String get virtResBridgeInvalid => 'No es un nombre de interfaz';

  @override
  String get virtResFormat => 'Este pool no admite ese formato';

  @override
  String get virtVolNew => 'Nuevo volumen';

  @override
  String virtVolCount(int count) {
    return '$count volúmenes';
  }

  @override
  String get virtVolNone => 'Este pool aún no tiene volúmenes.';

  @override
  String get virtVolEmptyAttach =>
      'Un volumen nuevo puede conectarse después a cualquier VM';

  @override
  String get virtVolEmptyUpload => 'También se puede subir un ISO directamente';

  @override
  String get virtVolPveName =>
      'PVE nombra un volumen según su VM: vm-<VMID>-disk-<N>';

  @override
  String get virtVolUsers => 'Usado por';

  @override
  String get virtVolAllocated => 'Asignado';

  @override
  String get virtVolGrowFromGuest =>
      'Lo usa una VM: amplíelo desde la vista Hardware de esa VM';

  @override
  String get virtVolInUse => 'Una VM usa este volumen';

  @override
  String virtVolBackingOf(String names) {
    return 'Archivo base de $names';
  }

  @override
  String get virtVolIsBase =>
      'Otros volúmenes se basan en este; eliminarlo los rompería';

  @override
  String get virtVolAttach => 'Conectar a VM';

  @override
  String get virtVolAttachNote =>
      'Se conecta como disco nuevo, en el bus de su primer disco';

  @override
  String virtVolAttached(String name) {
    return 'Conectado a $name';
  }

  @override
  String get virtVolInsert => 'Insertar en el CD-ROM';

  @override
  String virtVolInserted(String name) {
    return 'Insertado en el CD-ROM de $name';
  }

  @override
  String virtVolNoCdrom(String name) {
    return '$name no tiene unidad de CD-ROM';
  }

  @override
  String virtVolDeleteAsk(String name, String pool) {
    return '¿Eliminar el volumen $name de $pool? Su contenido se pierde para siempre.';
  }

  @override
  String get virtUploadIso => 'Subir ISO';

  @override
  String virtUploadTo(String pool) {
    return 'Subir a $pool';
  }

  @override
  String virtUploadDone(String name) {
    return '$name subido';
  }

  @override
  String get virtNetConfig => 'Configuración';

  @override
  String get virtNetConfigFile => 'Archivo de configuración';

  @override
  String get virtNetInternal => 'Interna';

  @override
  String get virtNetBridgePorts => 'Puertos del puente';

  @override
  String get virtNetHostBridge => 'Puente del host';

  @override
  String get virtNetPortsHint => 'eno2; vacío para un puente interno';

  @override
  String get virtNetDhcpRange => 'Rango DHCP';

  @override
  String get virtNetDhcpTip => 'dnsmasq asigna las direcciones de las VM';

  @override
  String get virtNetVlanTip => 'Las NIC de las VM pueden llevar etiqueta VLAN';

  @override
  String get virtNetNatTip =>
      'A través del host: las VM salen, desde fuera no se entra';

  @override
  String get virtNetRoutedTip =>
      'Enrutado por el host sin NAT: la LAN necesita una ruta de vuelta';

  @override
  String get virtNetIsolatedTip =>
      'Solo las VM y el host se comunican entre sí';

  @override
  String get virtNetBridgedTip =>
      'Las VM se unen a un puente del host, en su red física';

  @override
  String get virtNetNew => 'Nueva red';

  @override
  String get virtNetNewBridge => 'Nuevo Linux bridge';

  @override
  String get virtNetVirtual => 'Red virtual';

  @override
  String get virtNetDelete => 'Eliminar red';

  @override
  String virtNetDeleteAsk(String name) {
    return '¿Eliminar la red $name? Se detiene y se borra su definición.';
  }

  @override
  String virtNetDeleteAskPve(String name, String node) {
    return '¿Quitar el puente $name de $node? Sale ahora de la configuración pendiente y del host cuando esta se aplique.';
  }

  @override
  String virtNetInUse(int count) {
    return 'VM en ella: $count. No se puede eliminar.';
  }

  @override
  String virtNetStopAsk(String name, int count) {
    return '¿Detener $name? Las $count VM en ella pierden la red hasta que vuelva a iniciarse.';
  }

  @override
  String get virtNetInactivePve =>
      'Inactivo: un puente nuevo espera en la configuración pendiente hasta que se aplique.';

  @override
  String get virtNetPveApplyNote =>
      'Se guarda como cambio pendiente: surte efecto al aplicar la configuración (ifreload -a).';

  @override
  String get virtNetPendingSaved =>
      'Guardado como pendiente: aplique la configuración para que surta efecto';

  @override
  String virtNetPendingTitle(String node) {
    return 'Cambios de red pendientes en $node';
  }

  @override
  String get virtNetPendingTip =>
      'PVE guarda los cambios de red en interfaces.new hasta que se aplican.';

  @override
  String get virtNetPendingShow => 'Ver cambios';

  @override
  String get virtNetApply => 'Aplicar configuración';

  @override
  String virtNetApplyAsk(String node) {
    return '¿Aplicar la configuración de red pendiente en $node? PVE recarga la red del host (ifreload -a): un error puede dejar el host incomunicado.';
  }

  @override
  String virtNetRevertAsk(String node) {
    return '¿Descartar la configuración de red pendiente en $node?';
  }

  @override
  String get pveTokenTipStorage =>
      'Gestionar el almacenamiento necesita Datastore.Allocate en /storage (añadir, desactivar, quitar), Datastore.AllocateSpace (volúmenes) y Datastore.AllocateTemplate (subidas); los Linux bridges y aplicar la configuración de red necesitan Sys.Modify en el nodo.';

  @override
  String get virtCreateUnnamed => 'Sin nombre';

  @override
  String get virtCreateNotChosen => 'Sin elegir';

  @override
  String get virtCreateKindVmSub => 'qm · una máquina virtual KVM completa';

  @override
  String get virtCreateKindLxcSub =>
      'pct · comparte el kernel del host, más ligero';

  @override
  String get virtCloudImage => 'Imagen cloud';

  @override
  String get virtCloudImageTip =>
      'Es una imagen de disco con el sistema ya instalado. Al crear la máquina virtual, se copia y se amplía al tamaño indicado en «Almacenamiento»; cloud-init la configura en el primer arranque. La imagen original no se modifica.';

  @override
  String get virtNoCloudImagesLibvirt =>
      'No hay imágenes cloud disponibles. Añade una imagen qcow2 o raw a un pool de almacenamiento (puedes subirla desde «Almacenamiento») y asegúrate de que ninguna máquina virtual la esté usando.';

  @override
  String get virtNoCloudImagesPve =>
      'No hay imágenes cloud disponibles. Sube una imagen qcow2, raw o vmdk a un almacenamiento que admita el tipo de contenido «Import» (se requiere PVE 8.2 o posterior).';

  @override
  String get virtCreateWindowsTitle => 'Windows 11 necesita UEFI y TPM 2.0';

  @override
  String get virtCreateWindowsBody => 'Elija UEFI y active el TPM arriba.';

  @override
  String get virtCreateWindowsNoTpm =>
      'Este host no tiene TPM por software (swtpm): instálelo para dar uno a la VM.';

  @override
  String virtCreateImageSize(String size) {
    return 'La imagen ocupa $size: el disco debe ser al menos así de grande.';
  }

  @override
  String get virtCreateImageMissing => 'Elija una imagen cloud.';

  @override
  String get virtCreateIncomplete =>
      'Completa primero todos los campos marcados en naranja.';

  @override
  String virtCreateOn(String host) {
    return 'Se crea en $host';
  }

  @override
  String get virtCiTip =>
      'Crea una cuenta con permisos de sudo, a la que se puede acceder con contraseña, clave SSH o ambas.';

  @override
  String get virtCiUserInvalid =>
      'Minúsculas, dígitos, _ y -, empezando por una letra o _';

  @override
  String get virtCiCredentialsMissing =>
      'Defina una contraseña o una clave SSH.';

  @override
  String get virtCiHostnamePve => 'El nombre de host es el nombre de la VM.';

  @override
  String get virtCiStatic => 'Estática';

  @override
  String get virtCiAddressInvalid =>
      'Una dirección IPv4 con su prefijo, como 10.0.0.5/24';

  @override
  String get virtCiGatewayInvalid => 'Una dirección IPv4, como 10.0.0.1';

  @override
  String get virtCiDnsFromDhcp => 'Vacío: desde DHCP';

  @override
  String get virtCiDnsInvalid =>
      'Direcciones IP, separadas por espacios o comas';

  @override
  String get virtCiSearch => 'Dominio de búsqueda';

  @override
  String get virtCiSeedNote =>
      'Los ajustes se escriben en un pequeño archivo ISO junto al disco, que se monta como CD-ROM y se elimina con la máquina virtual. Solo se guarda el hash de la contraseña.';

  @override
  String get virtCiNoToolTitle =>
      'No hay herramienta en el host para crear los datos de cloud-init';

  @override
  String virtCiNoToolBody(String tools) {
    return 'Instala uno de estos programas en el host: $tools. Sin cloud-init, la imagen se iniciará sin ninguna cuenta con la que puedas acceder.';
  }

  @override
  String get virtHwCloudInitNote =>
      'Lo que lee cloud-init en el primer arranque. No es un medio de instalación: aquí no se inserta nada.';

  @override
  String get virtHwCdromLater =>
      'Mientras funciona, la unidad se añade en el próximo arranque (SATA e IDE no admiten conexión en caliente).';

  @override
  String virtCreateDiskKept(String size) {
    return 'El disco se quedó en $size, el tamaño propio de la imagen, mayor que el pedido: un disco nunca se recorta por debajo del sistema que contiene.';
  }

  @override
  String get virtCiEditTip =>
      'Configura los ajustes de cloud-init de esta máquina virtual: una cuenta con sudo, el método de acceso, el nombre de host y la dirección.';

  @override
  String get virtCiForeignTitle =>
      'Este seed contiene más de lo que escribe esta app';

  @override
  String get virtCiForeignBody =>
      'Aquí no se muestran los ajustes escritos por otras herramientas (como paquetes, comandos y otras cuentas). Al guardar, el seed se sustituirá por los ajustes que aparecen en esta página.';

  @override
  String get virtCiPasswordKept => 'Establecida. Déjela vacía para conservarla';

  @override
  String get virtCiRemovePassword => 'Quitar la contraseña';

  @override
  String get virtCiRemovePasswordNote => 'Entrar solo con una clave SSH';

  @override
  String get virtCiKeysAdded =>
      'Las claves se añaden a la cuenta. Si quitas una clave aquí, seguirá en el sistema y tendrás que eliminarla allí por separado. Cambiar el nombre de usuario crea una cuenta nueva y conserva la anterior.';

  @override
  String get virtCiEffectTitle => 'Se aplica en el próximo arranque';

  @override
  String get virtCiEffectLibvirt =>
      'Guardar escribe un seed nuevo con un ID de instancia nuevo.';

  @override
  String get virtCiEffectPve =>
      'PVE reescribe la unidad de cloud-init de inmediato. El ID de instancia se genera a partir de estos ajustes, así que cualquier cambio crea un ID nuevo.';

  @override
  String get virtCiNewInstance =>
      'En el próximo arranque, cloud-init trata el sistema como una instancia nueva: vuelve a poner el nombre de host, crea la cuenta si falta, pone su contraseña, añade las claves y vuelve a escribir la configuración de red. También genera claves de host SSH nuevas, así que los clientes SSH avisarán de que la clave de host cambió. Nada cambia antes de ese arranque.';

  @override
  String get virtCiSaved => 'Guardado. Se aplica en el próximo arranque.';

  @override
  String get virtSnapshotExternal => 'Solo discos en ejecución';

  @override
  String get virtSnapshotExternalTip =>
      'La máquina virtual sigue en marcha. Se crea una capa qcow2 para cada disco en el pool elegido, y la máquina continúa usando esa cadena de instantáneas.';

  @override
  String get virtSnapshotFormInternal => 'Interna (en la imagen)';

  @override
  String get virtSnapshotOverlayPool => 'Pool de capas';

  @override
  String get virtSnapshotOverlayBeside => 'Junto a cada disco';

  @override
  String get virtSnapshotExternalNoMemory =>
      'Una instantánea externa nunca guarda la memoria: el invitado no se detiene.';

  @override
  String get virtSnapshotChain => 'Cadena de discos';

  @override
  String virtSnapshotChainDepth(String count) {
    return '$count capas';
  }

  @override
  String get virtSnapshotChainFile => 'Archivo';

  @override
  String get virtSnapshotChainActive => 'En uso ahora';

  @override
  String get virtSnapshotChainBase => 'Imagen base';

  @override
  String get virtSnapshotNoSupport =>
      'El almacenamiento del invitado no admite instantáneas, así que no se puede crear ninguna.';

  @override
  String get virtSnapshotRevertChain =>
      'Al restaurar una instantánea de una cadena, la capa activa se fusiona con la imagen y las instantáneas posteriores dejan de ser válidas. Solo se puede restaurar la instantánea más reciente.';

  @override
  String get virtSnapshotRevertHasChildren =>
      'Rechazado mientras una instantánea posterior dependa de esta.';

  @override
  String get virtSnapshotDiff => 'Diferencias con ahora';

  @override
  String get virtSnapshotDiffNone =>
      'La configuración no ha cambiado desde esta instantánea.';

  @override
  String get virtSnapshotDiffShow => 'Comparar con ahora';

  @override
  String get virtSnapshotDiffGroupCpu => 'Procesador';

  @override
  String get virtSnapshotDiffGroupMemory => 'Memoria';

  @override
  String get virtSnapshotDiffGroupDisks => 'Discos';

  @override
  String get virtSnapshotDiffGroupNic => 'Interfaces';

  @override
  String get virtSnapshotDiffGroupFirmware => 'Firmware';

  @override
  String get virtSnapshotDiffGroupBoot => 'Arranque';

  @override
  String get virtSnapshotDiffGroupOther => 'Otros';

  @override
  String virtSnapshotDiffValue(String after, String before) {
    return '$before → $after';
  }

  @override
  String get virtSnapshotDiffRemoved => 'eliminado';

  @override
  String get virtSnapshotDiffAdded => 'añadido';

  @override
  String virtSnapshotDiffAsk(String snapshot) {
    return 'Qué cambia si revierte a $snapshot:';
  }

  @override
  String virtSnapshotDiffHost(String error) {
    return 'El host no pudo decir qué difiere: $error';
  }

  @override
  String virtSnapshotExternalExists(String count) {
    return 'El invitado ya está en $count capas; esta instantánea añade una más.';
  }

  @override
  String get virtToTemplate => 'Convertir en plantilla';

  @override
  String get virtToTemplateNote =>
      'Una plantilla no se puede iniciar ni volver a convertir en invitado. Sus discos pasan a ser imágenes base, que es lo que comparte un clon enlazado.';

  @override
  String virtToTemplateConfirm(String name) {
    return '¿Convertir $name en plantilla?';
  }

  @override
  String get virtToTemplateIrreversible =>
      'Esto no se puede deshacer: una plantilla no puede volver a ser un invitado.';

  @override
  String get virtToTemplateStopped => 'Apágalo primero.';

  @override
  String get virtToTemplateSnapshots =>
      'Un invitado con instantáneas no puede convertirse en plantilla.';

  @override
  String virtTemplateCreated(String name) {
    return '$name es ahora una plantilla';
  }

  @override
  String get virtTemplateTip =>
      'Una plantilla solo se ejecuta una vez clonada.';

  @override
  String get virtCloneStorageSame => 'Igual que el origen';

  @override
  String get virtCloneNodeSame => 'Igual que el origen';

  @override
  String get virtCloneStorageContent =>
      'Este almacenamiento no admite discos de VM.';

  @override
  String get virtCloneStorageShared =>
      'Copiar a otro nodo necesita un almacenamiento compartido.';

  @override
  String get virtCloneNodeUnknown => 'Este host no tiene ese nodo.';

  @override
  String get virtCloneLinkedTarget =>
      'Un clon enlazado comparte los discos de la plantilla, así que no puede indicar almacenamiento ni nodo.';

  @override
  String get virtBackupJobs => 'Tareas de copia';

  @override
  String get virtBackupJobsNone =>
      'Ninguna tarea de copia programada. Añada una para copiar invitados periódicamente.';

  @override
  String get virtBackupJobNew => 'Nueva tarea';

  @override
  String get virtBackupJobRun => 'Ejecutar ahora';

  @override
  String get virtBackupJobRunAsk => '¿Iniciar esta tarea de copia ahora?';

  @override
  String virtBackupJobDeleteAsk(String id) {
    return '¿Eliminar la tarea de copia $id? Las copias hechas permanecen.';
  }

  @override
  String get virtBackupJobSaved => 'Tarea guardada';

  @override
  String get virtBackupJobDeleted => 'Tarea eliminada';

  @override
  String get virtBackupJobStarted => 'Tarea de copia iniciada';

  @override
  String get virtBackupSchedule => 'Programación';

  @override
  String get virtBackupScheduleHelp =>
      'Un subconjunto de los eventos de calendario de systemd: 02:30, mon..fri 02:30, sat 03:00, daily, hourly, */15.';

  @override
  String get virtBackupScheduleInvalid =>
      'El host no acepta esta programación.';

  @override
  String virtBackupScheduleNext(String times) {
    return 'Próximas ejecuciones: $times';
  }

  @override
  String get virtBackupSelection => 'Invitados';

  @override
  String get virtBackupSelectionAll => 'Todos los invitados';

  @override
  String get virtBackupSelectionList => 'Invitados seleccionados';

  @override
  String get virtBackupSelectionNone => 'Elija al menos un invitado.';

  @override
  String get virtBackupMail => 'Notificación';

  @override
  String get virtBackupNotesTemplate => 'Notas de la copia';

  @override
  String virtBackupNotesTemplateTip(String vars) {
    return 'Las notas se añaden a cada copia de la tarea. Se sustituyen: $vars.';
  }

  @override
  String get virtBackupPrune => 'Retención';

  @override
  String get virtBackupPruneTip =>
      'Las opciones de retención de PVE, p. ej. keep-last=7,keep-daily=4. Vacío: las del almacenamiento o del nodo.';

  @override
  String get virtBackupJobNode => 'Nodo';

  @override
  String get virtBackupJobNodeAny => 'Todos los nodos';

  @override
  String get virtBackupEnabled => 'Activada';

  @override
  String get virtBackupOptions => 'Opciones';

  @override
  String get virtBackupProtect => 'Proteger';

  @override
  String get virtBackupProtectTip =>
      'Una copia protegida no se poda y no puede eliminarse mientras siga protegida.';

  @override
  String get virtBackupEditNotes => 'Notas';

  @override
  String get virtBackupSaveNotes => 'Guardar';

  @override
  String get virtBackupEdited => 'Copia actualizada';

  @override
  String get virtBackupRestoreStorage => 'Restaurar en el almacenamiento';

  @override
  String get virtBackupRestoreStorageSame => 'Como en la copia';

  @override
  String get virtCloneStorageMissing =>
      'Ningún almacenamiento de este nodo admite discos de VM.';

  @override
  String get virtBackupCompress => 'Compresión';

  @override
  String get virtBackupUnprotect => 'Desproteger';

  @override
  String get virtBackupModeStops =>
      'suspend y stop interrumpen un invitado en ejecución mientras se copia.';

  @override
  String get virtBackupScheduleValidate => 'Comprobar con el host';

  @override
  String virtBackupSelected(int count) {
    return '$count seleccionados';
  }

  @override
  String get virtBackupExcludeTip =>
      'Se copian todos los invitados del nodo. Desactive uno para excluirlo.';

  @override
  String virtNetEditAsk(int count) {
    return 'La red en ejecución no cambiará hasta que se reinicie. Al reiniciarla, se interrumpirá la conexión de las $count máquinas virtuales que la usan.';
  }

  @override
  String get virtNetEditAskNoGuest =>
      'La red en ejecución no cambiará hasta que se reinicie.';

  @override
  String get virtNetEditRestart => 'Reiniciarla para aplicar ahora';

  @override
  String get virtNetEditRestartNote =>
      'Las VM en ella pierden la red mientras se reinicia.';

  @override
  String get virtNetEditPending =>
      'La definición tiene un cambio que la red en ejecución aún no aplica.';

  @override
  String get virtNetRestart => 'Reiniciar';

  @override
  String virtNetRestartAsk(String name, int count) {
    return '¿Reiniciar $name? Las VM en ella ($count) pierden la red hasta que vuelva.';
  }

  @override
  String virtNetRestartAskNone(String name) {
    return '¿Reiniciar $name? No hay nada en ella.';
  }

  @override
  String get virtNetHosts => 'Direcciones estáticas';

  @override
  String get virtNetHostAdd => 'Añadir una dirección';

  @override
  String get virtNetHostMac => 'MAC';

  @override
  String get virtNetHostIp => 'Dirección';

  @override
  String get virtNetHostName => 'Nombre (opcional)';

  @override
  String get virtNetHostEmpty =>
      'Aún no se ha asignado una IP fija a ninguna dirección MAC; todas las máquinas virtuales obtendrán una IP del rango DHCP.';

  @override
  String get virtNetHostOthers => 'Las demás VM reciben una del rango DHCP.';

  @override
  String get virtNetHostInvalid =>
      'Una MAC, dirección o nombre que el host rechazaría, o la misma MAC dos veces.';

  @override
  String get virtNetManagementIface =>
      'Esta interfaz lleva la dirección propia del host. Editarla o aplicarla dejaría al host sin conexión.';

  @override
  String get virtNetManagementTip =>
      'Esta interfaz transporta el tráfico de gestión del host o depende de otra interfaz que lo transporta. La app no la modifica.';

  @override
  String get virtNetPhysicalTip =>
      'Una interfaz física es propia del host: la app solo edita puentes.';

  @override
  String get virtNetVlanAware => 'Compatible con VLAN';

  @override
  String get virtCiExpire => 'La contraseña caduca';

  @override
  String get virtCiExpireNote =>
      'El primer inicio de sesión con ella debe establecer una nueva. Solo libvirt: PVE escribe \"expire: false\" y no tiene opción para ello.';

  @override
  String get virtCiSearchHint => 'lab.example dev.lab.example';

  @override
  String get virtCiSearchTip =>
      'Varios, separados por un espacio; resolv.conf conserva los primeros.';

  @override
  String virtCiNicsTip(int count) {
    return '$count NIC en la configuración de red del seed; el formulario edita la primera.';
  }

  @override
  String get virtUsbByVendor => 'Por fabricante y producto';

  @override
  String get virtUsbByAddress => 'Por dirección';

  @override
  String get virtUsbAddressTip =>
      'El dispositivo sigue esta dirección: lo que esté conectado ahí se entrega a la VM. libvirt nombra un hostdev USB por número de bus y de dispositivo.';

  @override
  String virtUsbPortNote(int bus, String port) {
    return 'bus $bus · puerto $port';
  }

  @override
  String get virtSbUnsupported =>
      'Los descriptores de firmware del host no tienen firmware Secure Boot con claves inscritas, así que un dominio con él no puede arrancar.';

  @override
  String get virtCreateSecureBoot => 'Secure Boot';

  @override
  String get virtCreateSecureBootNote =>
      'Solo arrancan kernels y cargadores de arranque firmados.';

  @override
  String virtUsbAddressNote(int bus, int device) {
    return 'bus $bus · dispositivo $device';
  }

  @override
  String get virtHwRevertPendingTitle => 'Descartar los cambios pendientes';

  @override
  String virtHwRevertPendingBody(String name) {
    return '$name vuelve a lo que está ejecutando: la definición se reescribe a partir de la que está en ejecución, y el próximo arranque obtiene exactamente lo que tiene este. Su archivo NVRAM y su firmware quedan como están.';
  }

  @override
  String virtHwRevertAllAsk(String name) {
    return '¿Descartar todos los cambios que esperan al próximo arranque de $name?';
  }

  @override
  String get virtBackupPlanNew => 'Nuevo plan';

  @override
  String get virtBackupPlanNewTip =>
      'Una programación que respalda solo este invitado.';

  @override
  String virtBackupPlanOthers(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'También respalda $count invitados más',
      one: 'También respalda 1 invitado más',
      zero: 'Ningún otro invitado',
    );
    return '$_temp0';
  }

  @override
  String get reduceMotion => 'Reducir movimiento';

  @override
  String get copyLink => 'Copiar enlace';

  @override
  String funcNeedsAgentHttps(String func) {
    return '$func requiere conectarse a este Monitor por HTTPS o permitir HTTP tanto en el Monitor como en la app.';
  }

  @override
  String get monitorAccess => 'Acceso';

  @override
  String get monitorChangePassword => 'Cambiar contraseña';

  @override
  String get monitorNewPassword => 'Nueva contraseña';

  @override
  String get monitorCurrentPassword => 'Tu contraseña actual';

  @override
  String get monitorPasswordTooShort => 'Al menos 8 caracteres';

  @override
  String get monitorPasswordMismatch => 'Las contraseñas no coinciden';

  @override
  String get monitorErrReauth => 'Tu contraseña era incorrecta.';

  @override
  String get monitorPasswordNotSaved =>
      'La contraseña se cambió en el Monitor, pero la app no pudo guardarla. Actualiza la contraseña del Monitor en los ajustes de este servidor.';

  @override
  String get firewall => 'Cortafuegos';

  @override
  String get firewallLinuxOnly =>
      'La gestión del cortafuegos admite servidores Linux con ufw o firewalld.';

  @override
  String get firewallNeedsRoot =>
      'Leer las reglas del cortafuegos requiere root. Introduce la contraseña de sudo para continuar.';

  @override
  String get firewallIncoming => 'Entrante';

  @override
  String get firewallOutgoing => 'Saliente';

  @override
  String get firewallRouted => 'Reenviado';

  @override
  String get firewallDefaultPolicy => 'Política predeterminada';

  @override
  String get firewallLogging => 'Registro';

  @override
  String get firewallRules => 'Reglas';

  @override
  String get firewallRule => 'Regla';

  @override
  String get firewallAddRule => 'Añadir regla';

  @override
  String get firewallAnywhere => 'Cualquiera';

  @override
  String firewallFromFmt(String source) {
    return 'desde $source';
  }

  @override
  String get firewallFrom => 'Desde';

  @override
  String get firewallTo => 'Hacia';

  @override
  String get firewallProtocol => 'Protocolo';

  @override
  String get firewallInterface => 'Interfaz';

  @override
  String get firewallComment => 'Comentario';

  @override
  String get firewallAppProfile => 'Perfil de aplicación';

  @override
  String get firewallPrepend => 'Colocar antes de todas las demás reglas';

  @override
  String get firewallIpv6Off =>
      'IPv6 está desactivado (IPV6=no): las reglas v6 no se cargan.';

  @override
  String get firewallReload => 'Recargar';

  @override
  String get firewallNothingMatched =>
      'Introduce un puerto, un perfil de aplicación, una dirección o una interfaz.';

  @override
  String get firewallInvalidPort =>
      'Puerto no válido. Usa 22, 80,443 o 6000:6010.';

  @override
  String get firewallTooManyPorts =>
      'Como máximo 15 puertos; un rango cuenta como dos.';

  @override
  String get firewallPortsNeedProtocol =>
      'Una lista o un rango de puertos requiere tcp o udp.';

  @override
  String get firewallInvalidAddress =>
      'Dirección no válida. Usa una dirección IP o una red como 192.168.1.0/24.';

  @override
  String get firewallMixedIpVersions =>
      'Desde y Hacia deben ser ambos IPv4 o ambos IPv6.';

  @override
  String get firewallInvalidInterface => 'Nombre de interfaz no válido.';

  @override
  String get firewallInvalidComment =>
      'El comentario no puede contener \' ni saltos de línea.';

  @override
  String get firewallInvalidProtocol => 'Protocolo no admitido.';

  @override
  String get firewallInterfaceIn => 'Interfaz de entrada';

  @override
  String get firewallInterfaceOut => 'Interfaz de salida';

  @override
  String get firewallSourcePort => 'Puerto de origen';

  @override
  String get firewallMoreOptions => 'Más opciones';

  @override
  String get firewallNoneInstalled =>
      'Ni ufw ni firewalld están instalados en este servidor. Instala uno con el gestor de paquetes del sistema, por ejemplo `apt install ufw` o `dnf install firewalld`.';

  @override
  String get firewallKeepAccess =>
      'Mantener abiertos primero los puertos de esta app';

  @override
  String firewallWillRefuseFmt(String access) {
    return '$access: las conexiones nuevas de esta app serán rechazadas. La conexión en uso se mantiene hasta que se corte.';
  }

  @override
  String firewallMayRefuseFmt(String access) {
    return '$access: las nuevas conexiones a esta app podrían rechazarse, según la IP de origen o la interfaz de red de entrada; la app no puede determinarlo de antemano.';
  }

  @override
  String firewallRateLimitedFmt(String access) {
    return '$access: las conexiones tendrán un límite de frecuencia. Una dirección que abra 6 o más en 30 segundos será rechazada, y esta app puede reconectarse con esa frecuencia.';
  }

  @override
  String get firewallConflict =>
      'ufw y firewalld están activos a la vez. Ambos escriben las reglas del kernel, y el último en cargarse decide qué pasa.';

  @override
  String get firewallDefaultZone => 'Zona predeterminada';

  @override
  String get firewallZone => 'Zona';

  @override
  String get firewallTarget => 'Destino';

  @override
  String get firewallMasquerade => 'Enmascaramiento';

  @override
  String get firewallServices => 'Servicios';

  @override
  String get firewallPorts => 'Puertos';

  @override
  String get firewallSources => 'Orígenes';

  @override
  String get firewallInterfaces => 'Interfaces';

  @override
  String get firewallRichRules => 'Reglas enriquecidas';

  @override
  String get firewallForwardPorts => 'Puertos reenviados';

  @override
  String get firewallRuntimeOnly => 'solo runtime';

  @override
  String get firewallPermanentOnly => 'solo permanent';

  @override
  String get firewallThisConnection => 'esta conexión';

  @override
  String get firewallDefaultTag => 'predeterminada';

  @override
  String get firewallDrift =>
      'Lo que está en vigor difiere de lo guardado. Un reload o un reinicio lo sustituye por la configuración guardada.';

  @override
  String firewallDriftLockoutFmt(String access) {
    return 'Tras un reload o un reinicio, $access será rechazado: la configuración guardada no lo permite.';
  }

  @override
  String get firewallSaveRuntime => 'Guardar como permanent';

  @override
  String get firewallReloadLoses =>
      'Se perderán los cambios no guardados como permanent.';

  @override
  String get firewallPanic =>
      'El modo panic está activado: se descartan todos los paquetes.';

  @override
  String get firewallPanicOff => 'Desactivar el modo panic';

  @override
  String get firewallStoppedNote =>
      'firewalld está detenido. Los cambios se guardan y se aplican cuando se inicie.';

  @override
  String get firewallInvalidSource =>
      'Origen no válido. Usa una dirección, una red como 192.168.1.0/24, ipset:NOMBRE o una dirección MAC.';

  @override
  String get firewallInvalidRichRule =>
      'Una rich rule empieza por \"rule\" y ocupa una sola línea.';

  @override
  String get firewallInvalidForwardPort =>
      'Usa port=80:proto=tcp:toport=8080, con toport, toaddr o ambos.';

  @override
  String get virtCreateVmidInvalid => 'Un VMID entre 100 y 999999999.';

  @override
  String get virtCreateNodeOffline => 'Ese nodo no está en línea.';

  @override
  String get virtCreateMediaMissing =>
      'Ese medio de instalación no está en este host.';

  @override
  String get virtCreateNetworkMissing =>
      'Un invitado nuevo no puede usar esa red.';

  @override
  String get virtCreateNotOffered =>
      'Este host no ofrece eso para una VM nueva.';

  @override
  String get virtCreateSecureBootNeedsUefi => 'Secure Boot necesita UEFI.';

  @override
  String get virtGuestNotStopped => 'Apágalo primero.';

  @override
  String get virtGuestIsTemplate => 'Ya es una plantilla.';

  @override
  String get virtCreateImageBigger =>
      'La imagen es más grande que el disco: haz el disco al menos igual de grande.';

  @override
  String get virtBackupIssueStorage =>
      'Ese almacenamiento no guarda copias de seguridad en este nodo.';

  @override
  String get virtBackupIssueOption =>
      'No es un modo o compresión que admita PVE.';

  @override
  String get virtBackupIssueNodeOffline =>
      'El nodo de la tarea no está en línea.';

  @override
  String get programWaiting => 'Esperando tu acción';

  @override
  String get programWaitingPermission => 'Esperando tu aprobación';

  @override
  String get programWaitingQuestion => 'Esperando tu respuesta';

  @override
  String get programWaitingAuth => 'Esperando a que inicies sesión';

  @override
  String get programStatus => 'Estado del programa';

  @override
  String get programIdle => 'Inactivo';

  @override
  String get programThisShell => 'Este shell';

  @override
  String get programProgress => 'Progreso';

  @override
  String get programCommandRunning => 'Se está ejecutando un comando';

  @override
  String get programCommandSucceeded =>
      'El último comando se completó correctamente';

  @override
  String programCommandFailed(int code) {
    return 'El último comando terminó con el código $code';
  }

  @override
  String get programStatusAlerts => 'Avisar cuando un programa te necesite';

  @override
  String get programStatusAlertsTip =>
      'Para un terminal que no está a la vista: cuando un programa te espera, termina o falla, según lo que comunica (OSC 7501, OSC 9;4), o cuando termina un comando que llevaba al menos 30 segundos ejecutándose (OSC 133).';

  @override
  String get termLineHeight => 'Altura de línea';

  @override
  String get termLineHeightTip =>
      'El espacio que ocupa una línea del terminal, como múltiplo del tamaño de fuente, de 1,0 a 2,0. Al igual que el tamaño de fuente, determina cuántas líneas caben.';

  @override
  String get termFontTip =>
      'Si no se selecciona un archivo de fuente, el terminal usa la fuente monoespaciada del sistema y, para los glifos que falten, fuentes con glifos CJK y emoji.';

  @override
  String get termPalette => 'Paleta';

  @override
  String get termPaletteLight => 'Paleta clara';

  @override
  String get termPaletteDark => 'Paleta oscura';

  @override
  String get termPaletteTip =>
      'Importa paletas de Windows Terminal, iTerm2 o JSON de ServerBox. Los paquetes de temas (.fsbt) no cambian los colores del terminal.';

  @override
  String get termPaletteApplyBoth => 'Aplicar a claro y oscuro';

  @override
  String termPaletteShowAll(int count) {
    return 'Mostrar todo ($count)';
  }

  @override
  String get termPaletteCollapse => 'Mostrar menos';

  @override
  String get termPaletteDragHere => 'Arrastra aquí';

  @override
  String get termPaletteFileTooLarge =>
      'El archivo de paleta es demasiado grande.';

  @override
  String termPaletteLimitReached(int max) {
    return 'Se alcanzó el máximo de paletas importadas ($max). Elimina primero una paleta personalizada.';
  }

  @override
  String get termPaletteEmptyFile => 'El archivo de paleta está vacío.';

  @override
  String get termPaletteBinaryUnsupported =>
      'Este archivo no es texto UTF-8. Los archivos .itermcolors binarios no son compatibles; expórtalo como XML .itermcolors o JSON.';

  @override
  String get termPaletteUnsupportedFormat =>
      'No es una paleta de terminal de ServerBox, un esquema de Windows Terminal ni un archivo de color de iTerm2.';

  @override
  String termPaletteUnsupportedVersion(String version) {
    return 'Versión de paleta no compatible ($version).';
  }

  @override
  String get termPaletteMissingLightDark =>
      'Una paleta de ServerBox debe incluir mapas de colores oscuros y claros.';

  @override
  String get termPaletteNoWtSchemes =>
      'No se encontraron esquemas válidos de Windows Terminal en este archivo.';

  @override
  String termPaletteInvalidColor(String key) {
    return 'Falta el color «$key» o no es válido.';
  }

  @override
  String termPaletteUnsupportedColorSpace(String space) {
    return 'Espacio de color de iTerm2 no compatible «$space». Solo se admiten sRGB y Calibrated.';
  }

  @override
  String get termFollowAppBg => 'Seguir el fondo del tema de la app';

  @override
  String get termFollowAppBgTip =>
      'Usa el color de fondo del tema de la app en lugar del de la paleta cuando ambos usan el mismo modo claro u oscuro.';

  @override
  String get netSpeed => 'Velocidad de red';

  @override
  String get inRange => 'en el período';

  @override
  String threadsFmt(int count) {
    return '$count hilos';
  }

  @override
  String get workspace => 'Espacio de trabajo';

  @override
  String get workspaceTroubleshoot => 'Diagnóstico';

  @override
  String workspaceNotConnected(String server) {
    return '$server no está conectado';
  }

  @override
  String get workspaceConnectHint =>
      'Este servidor está configurado para no conectarse al iniciar.';

  @override
  String workspaceAllTabs(int count) {
    return 'Todas las pestañas ($count)';
  }

  @override
  String get workspaceAsleep => 'No conectado';

  @override
  String workspaceClosed(String what) {
    return '$what se cerró';
  }

  @override
  String get workspaceClosePane => 'Cerrar panel';

  @override
  String get workspaceClosePaneHint =>
      'Cierra todas sus pestañas; se puede deshacer';

  @override
  String get workspaceDropLeft => 'Izquierda';

  @override
  String get workspaceDropRight => 'Derecha';

  @override
  String get workspaceDropTop => 'Arriba';

  @override
  String get workspaceDropBottom => 'Abajo';

  @override
  String get workspaceDropMerge => 'Unir a este panel';

  @override
  String get workspaceEmpty => 'Espacio de trabajo vacío';

  @override
  String get workspaceEmptyTemplate =>
      'Un espacio de trabajo vacío no tiene diseño que guardar';

  @override
  String workspaceFromTemplate(String template, String server) {
    return 'Nuevo espacio de trabajo con “$template” en $server';
  }

  @override
  String get workspaceHidden => 'Oculto';

  @override
  String get workspaceMaximize => 'Maximizar';

  @override
  String workspaceMaximized(int pane, int hidden) {
    return 'Panel $pane maximizado, $hidden ocultos';
  }

  @override
  String workspaceMaximizeHint(String keys) {
    return '$keys, o doble clic en la barra de pestañas';
  }

  @override
  String get workspaceNewEmpty => 'Nuevo espacio de trabajo vacío';

  @override
  String get workspaceNewPane => 'Nuevo panel';

  @override
  String get workspaceNewTab => 'Nueva pestaña';

  @override
  String get workspaceNewTabFocused => 'Nueva pestaña · en el panel enfocado';

  @override
  String get workspaceNoMatch => 'Sin resultados';

  @override
  String get workspaceNothingToReopen => 'Nada que reabrir';

  @override
  String workspacePane(int index) {
    return 'Panel $index';
  }

  @override
  String get workspacePaneActions => 'Acciones del panel';

  @override
  String workspacePaneCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count paneles',
      one: '1 panel',
    );
    return '$_temp0';
  }

  @override
  String get workspacePanes => 'Paneles';

  @override
  String workspacePanesHead(String workspace) {
    return '$workspace · se muestran dos paneles; el que toques recibe el foco';
  }

  @override
  String workspacePaneTabs(int index) {
    return 'Pestañas del panel $index';
  }

  @override
  String workspacePickView(String server) {
    return 'Nueva pestaña en $server · elige una vista';
  }

  @override
  String get workspaceQuickOpen => 'Apertura rápida';

  @override
  String get workspaceQuickOpenHead =>
      'Apertura rápida · Enter abre el primero';

  @override
  String get workspaceQuickOpenHint =>
      'Servidores, vistas, pestañas o espacios de trabajo, p. ej. db docker';

  @override
  String get workspaceRestore => 'Restaurar';

  @override
  String get workspaceSaveTemplate => 'Guardar diseño como plantilla';

  @override
  String get workspaceSeamTip =>
      'Arrastra para cambiar el tamaño, doble clic para igualar';

  @override
  String get workspaceSplitDown => 'Dividir hacia abajo';

  @override
  String get workspaceSplitRight => 'Dividir a la derecha';

  @override
  String get workspaceSwitchTo => 'Cambiar a';

  @override
  String get workspaceSwitchWorkspace => 'Cambiar de espacio de trabajo';

  @override
  String workspaceSyncBar(int count) {
    return 'Entrada sincronizada: lo que escribas va a los $count terminales de este espacio de trabajo';
  }

  @override
  String get workspaceSyncOff => 'Dejar de sincronizar la entrada';

  @override
  String get workspaceSyncOn =>
      'Sincronizar la entrada en todos los terminales';

  @override
  String get workspaceSyncOnToast =>
      'Entrada sincronizada activada: lo que escribas en un terminal va a todos los terminales de este espacio de trabajo';

  @override
  String get workspaceSyncOffToast => 'Entrada sincronizada desactivada';

  @override
  String workspaceTemplateOf(String workspace) {
    return 'Diseño de $workspace';
  }

  @override
  String workspaceTemplateSaved(String name) {
    return 'Plantilla “$name” guardada';
  }

  @override
  String get workspaceTemplatesHead =>
      'Plantillas de diseño · nuevo espacio de trabajo en el servidor del panel enfocado';

  @override
  String get workspaceMoveTo => 'Mover a un espacio de trabajo';

  @override
  String workspaceMoved(String server, String workspace) {
    return 'Terminal $server movido a “$workspace”, sigue conectado';
  }

  @override
  String get workspaceNew => 'Nuevo espacio de trabajo';

  @override
  String get workspaceIntoFocused => 'Al panel enfocado';

  @override
  String get keybindings => 'Atajos de teclado';

  @override
  String get kbSearchHint => 'Buscar comandos, teclas o ámbitos';

  @override
  String get kbOnlyModified => 'Solo modificados';

  @override
  String get kbResetAll => 'Restablecer todo';

  @override
  String get kbResetAllAsk =>
      '¿Restablecer todos los atajos de esta plataforma a sus valores predeterminados?';

  @override
  String get kbResetDone => 'Atajos predeterminados restaurados';

  @override
  String get kbResetOne => 'Restablecer';

  @override
  String get kbUnassigned => 'Sin asignar';

  @override
  String get kbFixed => 'Fijo';

  @override
  String get kbModified => 'Modificado';

  @override
  String get kbDefault => 'Predeterminado';

  @override
  String get kbFixedHint => 'Estas teclas no se pueden cambiar';

  @override
  String get kbNote =>
      'Un terminal en un espacio de trabajo deja a la app las combinaciones del espacio de trabajo y las globales; las demás combinaciones de aquí llegan a la shell. Los comandos de distintos ámbitos pueden compartir una combinación.';

  @override
  String kbCurrent(String keys, String scope) {
    return 'Actual: $keys · Ámbito: $scope';
  }

  @override
  String get kbPress => 'Pulsa una combinación de teclas';

  @override
  String get kbRecordHint =>
      'Enter para confirmar, Esc para cancelar. Si se pierde el foco, toca el cuadro de arriba y vuelve a pulsar.';

  @override
  String kbConflict(String name, String scope) {
    return 'Entra en conflicto con “$name” ($scope)';
  }

  @override
  String get kbConflictNote =>
      'Al confirmar, esta combinación se quita del comando en conflicto.';

  @override
  String get kbRemove => 'Quitar atajo';

  @override
  String kbChanged(String name, String keys) {
    return '“$name” ahora es $keys';
  }

  @override
  String get kbScopeGlobal => 'Global';

  @override
  String get kbScopeSettings => 'Página de ajustes';

  @override
  String get kbScopeServerTab => 'Pestaña de servidores';

  @override
  String get kbWsSplitRight => 'Espacio de trabajo: dividir a la derecha';

  @override
  String get kbWsSplitDown => 'Espacio de trabajo: dividir hacia abajo';

  @override
  String get kbWsFocusLeft =>
      'Espacio de trabajo: enfocar el panel de la izquierda';

  @override
  String get kbWsFocusRight =>
      'Espacio de trabajo: enfocar el panel de la derecha';

  @override
  String get kbWsFocusUp => 'Espacio de trabajo: enfocar el panel de arriba';

  @override
  String get kbWsFocusDown => 'Espacio de trabajo: enfocar el panel de abajo';

  @override
  String get kbWsNewTab => 'Espacio de trabajo: nueva pestaña';

  @override
  String get kbWsCloseTab => 'Espacio de trabajo: cerrar pestaña';

  @override
  String get kbWsNextTab => 'Espacio de trabajo: pestaña siguiente';

  @override
  String get kbWsPrevTab => 'Espacio de trabajo: pestaña anterior';

  @override
  String get kbWsTabs => 'Espacio de trabajo: pestañas del panel enfocado';

  @override
  String get kbWsReopenTab => 'Espacio de trabajo: reabrir pestaña cerrada';

  @override
  String get kbWsMaximize => 'Espacio de trabajo: maximizar o restaurar panel';

  @override
  String get kbWsSync =>
      'Espacio de trabajo: sincronizar la entrada en todos los terminales';

  @override
  String get kbWsQuickOpen => 'Espacio de trabajo: apertura rápida';

  @override
  String get kbWsSwitcher =>
      'Espacio de trabajo: cambiar de espacio de trabajo';

  @override
  String get kbHomeTab => 'Inicio: ir a la pestaña 1–9';

  @override
  String get kbAppSettings => 'Abrir ajustes';

  @override
  String get kbSettingsSearch => 'Ajustes: buscar';

  @override
  String get kbServerPrev => 'Servidores: servidor anterior';

  @override
  String get kbServerNext => 'Servidores: servidor siguiente';

  @override
  String get kbServerList => 'Servidores: lista de servidores';

  @override
  String get kbServerClose => 'Servidores: cerrar detalles';

  @override
  String get storageTitle => 'Almacenamiento';

  @override
  String get storageLinuxOnly =>
      'La gestión de almacenamiento actualmente admite servidores Linux.';

  @override
  String get storageDisks => 'Discos';

  @override
  String get storageRaid => 'Matriz RAID';

  @override
  String get storagePools => 'Pools ZFS';

  @override
  String get storageNoFilesystem => 'Sin sistema de archivos';

  @override
  String storageUsage(Object total, Object used) {
    return '$used de $total';
  }

  @override
  String storageFree(Object size) {
    return '$size libre';
  }

  @override
  String get storageBusyMounted => 'En uso';

  @override
  String get storageBusySwap => 'Memoria de intercambio';

  @override
  String get storageBusyRaid => 'En una matriz RAID';

  @override
  String get storageBusyPool => 'En un pool';

  @override
  String get storageBusyVolume => 'Contiene un volumen';

  @override
  String get storageBusyReadOnly => 'Solo lectura';

  @override
  String get storageBusySystem => 'Partición del sistema';

  @override
  String get storageSystemMount =>
      'El sistema usa este punto de montaje; se mantiene montado.';

  @override
  String get storageNotMounted => 'Ya no hay nada montado ahí.';

  @override
  String get storageMount => 'Montar';

  @override
  String get storageUnmount => 'Desmontar';

  @override
  String get storageFormat => 'Formatear';

  @override
  String get storageInitialize => 'Inicializar';

  @override
  String get storageSmartTest => 'Prueba SMART';

  @override
  String get storageFilesystem => 'Sistema de archivos';

  @override
  String get storageLabel => 'Etiqueta';

  @override
  String get storageMountpoint => 'Punto de montaje';

  @override
  String get storageMountPersist =>
      'Montar de nuevo en cada inicio (/etc/fstab)';

  @override
  String get storageMountOwn =>
      'Permitir que ServerBox escriba aquí (para copias de seguridad)';

  @override
  String get storageName => 'Nombre';

  @override
  String get storageLevel => 'Nivel';

  @override
  String get storageLayout => 'Distribución';

  @override
  String storagePickDevices(Object count) {
    return 'Elige al menos $count dispositivos. Se perderán sus datos.';
  }

  @override
  String get storageCreateRaid => 'Crear matriz RAID';

  @override
  String storageCreateRaidBody(Object devices, Object level, Object name) {
    return 'Crea /dev/$name (RAID $level) con $devices. Se perderán todos los datos que contienen.';
  }

  @override
  String get storageCreatePool => 'Crear pool';

  @override
  String storageCreatePoolBody(Object devices, Object layout, Object name) {
    return 'Crea el pool $name ($layout) con $devices. Se perderán todos los datos que contienen.';
  }

  @override
  String storageFormatBody(Object device) {
    return 'Crea un sistema de archivos nuevo en $device. Se perderán todos sus datos.';
  }

  @override
  String storageInitializeBody(Object device) {
    return 'Borra $device y crea una partición que ocupa todo el disco. Se perderán todos sus datos.';
  }

  @override
  String storageMountBody(Object device, Object mountpoint) {
    return 'Monta $device en $mountpoint.';
  }

  @override
  String storageUnmountBody(Object mountpoint) {
    return 'Desmonta $mountpoint y deja de montarlo al iniciar.';
  }

  @override
  String storageSmartTestBody(Object device) {
    return 'Inicia una prueba automática breve en $device. Tarda unos minutos; aquí se muestran el progreso y el resultado.';
  }

  @override
  String get storageAddMember => 'Añadir disco';

  @override
  String storageAddMemberBody(Object array, Object device) {
    return 'Añade $device a /dev/$array: reemplaza un miembro averiado o queda como repuesto. Se perderán sus datos.';
  }

  @override
  String get storageRemoveMember => 'Quitar';

  @override
  String storageRemoveMemberBody(Object array, Object device) {
    return 'Marca $device como averiado y lo quita de /dev/$array. La matriz sigue funcionando sin él; queda degradada si era un miembro activo.';
  }

  @override
  String get storageDeleteRaid => 'Eliminar matriz RAID';

  @override
  String storageDeleteRaidBody(Object array) {
    return 'Detiene /dev/$array y borra las firmas RAID de sus miembros. Se perderán los datos.';
  }

  @override
  String get storageDestroyPool => 'Destruir pool';

  @override
  String storageDestroyPoolBody(Object name) {
    return 'Destruye el pool $name y todo lo que contiene.';
  }

  @override
  String get storageScrub => 'Verificar y reparar';

  @override
  String storageScrubBody(Object name) {
    return 'Lee todo el pool $name y repara lo que puede. Se ejecuta en segundo plano.';
  }

  @override
  String get storageState => 'Estado';

  @override
  String get storageHealthy => 'Correcto';

  @override
  String get storageDegraded => 'Degradado';

  @override
  String storageSync(Object action) {
    return 'Sincronización ($action)';
  }

  @override
  String get storageFaulty => 'Averiado';

  @override
  String get storageSpare => 'Repuesto';

  @override
  String get storageActive => 'Activo';

  @override
  String get storageScan => 'Último análisis';

  @override
  String storageErrors(Object count) {
    return '$count errores';
  }

  @override
  String get storageNoDisks => 'No hay discos';

  @override
  String get storageNoArrays => 'No hay matrices';

  @override
  String get storageNoPools => 'No hay pools';

  @override
  String get storageNoMdadm =>
      'mdadm no está instalado: aquí no se pueden crear ni cambiar matrices.';

  @override
  String get storageNoZfs => 'ZFS (zfsutils) no está instalado.';

  @override
  String storageTypeToConfirm(Object word) {
    return 'Escribe $word para confirmar';
  }

  @override
  String get storageConfirmationMismatch =>
      'El texto de confirmación no coincide.';

  @override
  String storageInUse(Object device) {
    return '$device está en uso.';
  }

  @override
  String get storageHealthRead => 'Leer estado del disco';

  @override
  String get storageHealthWearing => 'Desgastándose';

  @override
  String get storageHealthFailing => 'Con fallos';

  @override
  String get storageHealthAsleep => 'En reposo';

  @override
  String get storageHealthUnsupported => 'Sin SMART';

  @override
  String storageTemperature(Object value) {
    return '$value °C';
  }

  @override
  String storagePowerOn(Object hours) {
    return '$hours h encendido';
  }

  @override
  String storageBadSectors(Object count) {
    return '$count sectores defectuosos';
  }

  @override
  String storageTesting(Object percent) {
    return 'Prueba automática: queda $percent%';
  }

  @override
  String get storageGrowPartition => 'Ampliar partición';

  @override
  String storageGrowPartitionBody(Object device) {
    return 'Amplía $device al espacio libre contiguo. Después, amplía su sistema de archivos.';
  }

  @override
  String get storageEncrypt => 'Cifrar (LUKS)';

  @override
  String get storagePassphrase => 'Frase de contraseña';

  @override
  String get storagePassphraseAgain => 'Repetir';

  @override
  String get storagePassphraseHint =>
      'Al menos 8 caracteres. Sin ella no se pueden leer los datos: guárdala en un lugar seguro.';

  @override
  String get storageInvalidPassphrase =>
      'La frase de contraseña debe tener entre 8 y 512 caracteres y ocupar una sola línea.';

  @override
  String get storagePassphrasesDiffer =>
      'Las frases de contraseña no coinciden.';

  @override
  String get storageEncrypted => 'Cifrado';

  @override
  String get storageLocked => 'Bloqueado';

  @override
  String get storageUnlock => 'Desbloquear';

  @override
  String storageUnlockBody(Object device) {
    return 'Abre $device con su frase de contraseña.';
  }

  @override
  String get storageLock => 'Bloquear';

  @override
  String storageLockBody(Object device) {
    return 'Cierra $device. Primero hay que desmontar su sistema de archivos.';
  }

  @override
  String get storageReplace => 'Reemplazar';

  @override
  String storageReplaceBody(Object name, Object old, Object replacement) {
    return 'Reemplaza $old del pool $name por $replacement. El pool copia allí sus datos; se perderá el contenido de $replacement.';
  }

  @override
  String get storageAttach => 'Duplicar';

  @override
  String storageAttachBody(Object existing, Object replacement) {
    return 'Duplica $existing en $replacement. Se perderá el contenido de $replacement.';
  }

  @override
  String get storageAddSpare => 'Añadir repuesto';

  @override
  String storageAddSpareBody(Object devices, Object name) {
    return 'Añade $devices al pool $name como repuestos. Se perderá su contenido.';
  }

  @override
  String get storageRemoveDevice => 'Quitar';

  @override
  String storageRemoveDeviceBody(Object device, Object name) {
    return 'Quita $device del pool $name.';
  }

  @override
  String get storageOnline => 'Poner en línea';

  @override
  String storageOnlineBody(Object device, Object name) {
    return 'Vuelve a añadir $device al pool $name y lo amplía a todo el disco.';
  }

  @override
  String get storageDetails => 'Detalles';

  @override
  String get storageAttributes => 'Atributos';

  @override
  String get storageAttrValue => 'Valor';

  @override
  String get storageAttrWorst => 'Peor valor';

  @override
  String get storageAttrThresh => 'Umbral';

  @override
  String get storageSelfTests => 'Aut pruebas';

  @override
  String get storageTestShort => 'Corta';

  @override
  String get storageTestLong => 'Larga';

  @override
  String get storageTestPassed => 'Superada';

  @override
  String get storageTestFailed => 'Fallida';

  @override
  String get storageTestAborted => 'Interrumpida';

  @override
  String storageAtHours(Object hours) {
    return 'a las $hours h';
  }

  @override
  String get storageNothingToShow => 'Nada que mostrar';

  @override
  String get storageLongTest => 'Prueba larga';

  @override
  String storageSmartLongTestBody(Object device) {
    return 'Inicia una prueba automática larga en $device. Lee todo el disco: puede tardar horas en uno grande.';
  }

  @override
  String get storageMountedInside => 'Desmonta primero su sistema de archivos.';

  @override
  String get storageNotRemovable =>
      'Aquí solo se pueden retirar dispositivos de reserva o caché.';

  @override
  String get storageNotGrowable => 'Este dispositivo no se puede ampliar aquí.';

  @override
  String get storageOverlapping => 'Elige dispositivos que no se solapen.';

  @override
  String get storageInvalidDevice =>
      'El dispositivo no es válido o ya no está disponible.';

  @override
  String get storageInvalidMountpoint => 'El punto de montaje no es válido.';

  @override
  String get storageInvalidName => 'El nombre no es válido.';

  @override
  String get storageInvalidFilesystem =>
      'El sistema de archivos no es compatible.';

  @override
  String get storageInvalidLabel => 'La etiqueta no es válida.';

  @override
  String get storageInvalidLevel =>
      'El nivel RAID o el diseño del pool no es válido.';

  @override
  String get storageTooFewDevices =>
      'No se seleccionaron suficientes dispositivos válidos.';

  @override
  String get storageKeyRequired => 'Se requiere una frase de contraseña.';

  @override
  String get storageExpand => 'Ampliar';

  @override
  String storageExpandBody(Object device) {
    return 'Amplía el sistema de archivos de $device para ocupar todo el dispositivo. Permanece montado.';
  }

  @override
  String get storageGrowRaid => 'Ampliar';

  @override
  String storageGrowRaidBody(Object array, Object device) {
    return 'Añade $device a /dev/$array como otro miembro activo. RAID 1 obtiene otro espejo; RAID 5 y 6 ganan espacio cuando termina la reconstrucción, que puede tardar horas. Después, amplía su sistema de archivos. Se perderán los datos de $device.';
  }

  @override
  String get storageAddToPool => 'Añadir discos';

  @override
  String storageAddToPoolBody(Object devices, Object layout, Object name) {
    return 'Añade $devices con la distribución $layout al pool $name para obtener más espacio. No se pueden retirar después y se perderán los datos que contienen.';
  }

  @override
  String get sharingTitle => 'Recursos compartidos';

  @override
  String get sharingSmb => 'SMB';

  @override
  String get sharingNfs => 'NFS';

  @override
  String get sharingService => 'Servicio';

  @override
  String get sharingRunning => 'En ejecución';

  @override
  String get sharingStopped => 'Detenido';

  @override
  String get sharingNfsServer => 'Servidor NFS';

  @override
  String get sharingNoSamba =>
      'Samba no está instalado. Windows, macOS y Linux pueden abrir recursos compartidos SMB.';

  @override
  String get sharingNoNfs =>
      'El servidor NFS no está instalado. Linux y macOS pueden montar exportaciones NFS.';

  @override
  String get sharingInstallSamba => 'Instalar Samba';

  @override
  String get sharingInstallSambaBody =>
      'Instala Samba con el gestor de paquetes del sistema.';

  @override
  String get sharingInstallNfs => 'Instalar servidor NFS';

  @override
  String get sharingInstallNfsBody =>
      'Instala el servidor NFS con el gestor de paquetes del sistema.';

  @override
  String get sharingAddShare => 'Añadir recurso compartido';

  @override
  String get sharingAddExport => 'Añadir exportación';

  @override
  String get sharingEdit => 'Editar';

  @override
  String get sharingRemove => 'Quitar';

  @override
  String get sharingSave => 'Guardar';

  @override
  String sharingSaveSmbBody(Object name, Object path) {
    return 'Comparte $path por SMB como $name y luego vuelve a cargar Samba.';
  }

  @override
  String sharingSaveNfsBody(Object path) {
    return 'Exporta $path por NFS y luego vuelve a cargar las exportaciones.';
  }

  @override
  String sharingRemoveSmbBody(Object name) {
    return 'Deja de compartir $name. La carpeta y sus archivos se conservan.';
  }

  @override
  String sharingRemoveNfsBody(Object path) {
    return 'Deja de exportar $path. La carpeta y sus archivos se conservan.';
  }

  @override
  String get sharingElsewhere => 'Configurar fuera de ServerBox';

  @override
  String get sharingNoShares => 'No hay recursos compartidos SMB';

  @override
  String get sharingNoExports => 'No hay exportaciones NFS';

  @override
  String get sharingReadOnly => 'Solo lectura';

  @override
  String get sharingReadWrite => 'Lectura y escritura';

  @override
  String get sharingGuest => 'Invitados';

  @override
  String get sharingGuestLabel =>
      'Permitir el acceso a cualquier persona de la red sin una cuenta';

  @override
  String get sharingUsersHint =>
      'Cuentas autorizadas (si no marcas ninguna: todas las cuentas con contraseña SMB):';

  @override
  String get sharingFolder => 'Carpeta';

  @override
  String get sharingFolderHint =>
      'Una carpeta del servidor, por ejemplo, un disco montado en Almacenamiento.';

  @override
  String get sharingComment => 'Descripción';

  @override
  String get sharingPasswords => 'Contraseñas SMB';

  @override
  String get sharingPasswordsBody =>
      'Samba mantiene sus propias contraseñas: establece una para cada cuenta que se conecte.';

  @override
  String get sharingSetPassword => 'Establecer contraseña';

  @override
  String get sharingNewPassword => 'Nueva contraseña SMB';

  @override
  String get sharingNewPasswordAgain => 'Repetir contraseña';

  @override
  String get sharingPasswordsDiffer => 'Las dos contraseñas no coinciden.';

  @override
  String get sharingClientsHint =>
      'Quién puede montarlo: * para cualquiera, un host, una dirección o una red como 192.168.1.0/24.';

  @override
  String get sharingClient => 'Cliente';

  @override
  String get sharingAddClient => 'Añadir cliente';

  @override
  String get sharingSquashRoot => 'root se convierte en nobody';

  @override
  String get sharingSquashAll => 'Todos se convierten en nobody';

  @override
  String get sharingSquashNone => 'root sigue siendo root';

  @override
  String sharingNotAFolder(Object path) {
    return '$path no es una carpeta del servidor.';
  }

  @override
  String sharingRefused(Object detail) {
    return 'Se rechazó la configuración y se restauró la anterior: $detail';
  }

  @override
  String get sharingDuplicate =>
      'Otro recurso compartido ya usa este nombre o carpeta.';

  @override
  String get sharingInvalidName =>
      'El nombre admite letras, números y _ . - (máximo 32 caracteres).';

  @override
  String get sharingInvalidPath =>
      'La carpeta debe ser una ruta absoluta sin comillas, barras invertidas ni ..';

  @override
  String get sharingInvalidClient =>
      'Un cliente puede ser *, un host, una dirección o una red.';

  @override
  String get sharingInvalidPassword => 'No se puede usar esta contraseña.';

  @override
  String get sharingTimeMachineOption => 'Copias de Time Machine (Mac)';

  @override
  String get sharingRecycleOption =>
      'Conservar archivos eliminados en .recycle';

  @override
  String get sharingTimeMachine => 'Time Machine';

  @override
  String get sharingRecycle => 'Papelera';

  @override
  String get sharingConnectedNow => 'Conectados ahora';

  @override
  String get sharingNobodyConnected => 'No hay nadie conectado';

  @override
  String get sharingShowConnections => 'Mostrar conexiones';

  @override
  String get sharingShowConnectionsBody =>
      'Lee quién está conectado como root.';

  @override
  String get sharingConnectionsLinuxOnly =>
      'La gestión de uso compartido actualmente admite servidores Linux.';

  @override
  String get agentThisDevice => 'Este dispositivo';

  @override
  String get agentSource => 'Origen';

  @override
  String agentDeleteRemoteTip(String server) {
    return 'La tarea se eliminará en $server.';
  }

  @override
  String get agentPlan => 'Plan';

  @override
  String get agentRemoteGone => 'Esta tarea ya no está en el servidor.';

  @override
  String agentRemoteReplyHint(String server) {
    return 'Responder a la tarea en $server';
  }

  @override
  String agentRemoteStatus(String server, String status) {
    String _temp0 = intl.Intl.selectLogic(status, {
      'queued': 'En cola',
      'running': 'En ejecución',
      'waiting': 'Esperando tu respuesta',
      'done': 'Completada',
      'failed': 'Error',
      'cancelled': 'Detenida',
      'other': '',
    });
    return '$server · $_temp0';
  }

  @override
  String agentRemoteAlways(String rule) {
    return 'Permitir siempre $rule';
  }

  @override
  String agentRemoteTypeToRun(String name) {
    return 'Escribe $name para ejecutar';
  }

  @override
  String get agentRemoteRunAnyway => 'Ejecutar de todos modos';

  @override
  String agentRemoteSudoFor(String user) {
    return 'Contraseña de $user';
  }

  @override
  String get agentRemoteSudoWrong => 'Contraseña incorrecta';

  @override
  String get agentRemoteSudoRemember => 'Recordar durante 15 minutos';

  @override
  String agentNewOn(String place) {
    return 'Nuevo chat: $place';
  }

  @override
  String agentRemoteNewHint(String server) {
    return 'Pregúntale al agente de $server o asígnale una tarea.';
  }

  @override
  String get agentModeBypassWarn =>
      'Permitir todo: las eliminaciones, los reinicios y los cambios de configuración se ejecutan sin preguntar.';

  @override
  String get webApps => 'Apps web';

  @override
  String get webAppUnhealthy => 'Con fallos';

  @override
  String get webAppDown => 'Caída';

  @override
  String get webAppInstalling => 'Instalando';

  @override
  String get webAppsEmpty =>
      'Aún no hay apps web. Despliégalas desde la App Store del panel de Monitor.';

  @override
  String get deskAppOpensInPanel => 'Se abre en el panel';

  @override
  String get webAppVersion => 'Versión';

  @override
  String get webAppHomepage => 'Sitio web';

  @override
  String webAppUpdate(String version) {
    return 'La versión $version está disponible. Actualízala desde el panel de Monitor.';
  }

  @override
  String noticeStackDown(String app) {
    return '$app no está disponible';
  }

  @override
  String noticeStackDownBody(String services) {
    return 'No están en ejecución: $services.';
  }

  @override
  String get noticeStackDownBodyEmpty => 'Ningún contenedor está en ejecución.';

  @override
  String noticeStackUnhealthy(String app) {
    return '$app no está en buen estado';
  }

  @override
  String noticeStackUnhealthyBody(String services) {
    return 'Falló la comprobación de estado: $services.';
  }

  @override
  String noticeStackBack(String app) {
    return '$app vuelve a estar en ejecución';
  }

  @override
  String get noticeStackBackBody => 'Todos los contenedores están activos.';

  @override
  String noticeStackUpdate(String app) {
    return 'Hay una actualización de $app';
  }

  @override
  String noticeStackUpdateBody(String project, String version, String current) {
    return 'Se puede instalar $project $version (actual: $current).';
  }

  @override
  String noticeStorageArrayDegraded(String array) {
    return '/dev/$array está degradada';
  }

  @override
  String get noticeStorageArrayDegradedBody =>
      'Un miembro ha fallado o no está disponible; la matriz funciona sin redundancia.';

  @override
  String noticeStorageArrayBack(String array) {
    return '/dev/$array vuelve a estar en buen estado';
  }

  @override
  String get noticeStorageArrayBackBody => 'Todos los miembros funcionan.';

  @override
  String noticeStoragePoolUnhealthy(String pool, String health) {
    return 'El pool $pool está $health';
  }

  @override
  String get noticeStoragePoolUnhealthyBody =>
      'Abre Almacenamiento para ver qué dispositivo está afectado.';

  @override
  String noticeStoragePoolBack(String pool) {
    return 'El pool $pool vuelve a estar en línea';
  }

  @override
  String get noticeStoragePoolBackBody => 'Todos los dispositivos funcionan.';

  @override
  String noticeStorageDiskFailing(String device) {
    return '$device está fallando';
  }

  @override
  String get noticeStorageDiskFailingBody =>
      'La comprobación SMART o la prueba automática han fallado: copia sus datos en otro lugar y sustituye el disco.';

  @override
  String noticeStorageDiskSectors(String device, int count) {
    return '$device tiene $count sectores defectuosos';
  }

  @override
  String noticeStorageDiskSectorsBody(int was) {
    return 'Antes tenía $was. Los discos que acumulan sectores defectuosos suelen fallar pronto.';
  }

  @override
  String noticeStorageMaintenanceFailed(String task) {
    return 'No se ejecutó el mantenimiento del almacenamiento: $task';
  }

  @override
  String get storageTaskScrub => 'Limpiar pools y comprobar matrices';

  @override
  String get storageTaskSmartShort => 'Prueba SMART breve';

  @override
  String get storageTaskSmartLong => 'Prueba SMART larga';

  @override
  String get storageNeedsSudo =>
      'sudo ha pedido una contraseña: ejecuta el Monitor como root o permite estos comandos (arriba).';

  @override
  String get monitorTab => 'Monitor';

  @override
  String get monitorOverview => 'Resumen';

  @override
  String get monitorNotices => 'Notificaciones';

  @override
  String get monitorAudit => 'Registro de auditoría';

  @override
  String get monitorLive => 'Sesiones y dispositivos';

  @override
  String get monitorNoAgents =>
      'Todavía no hay ningún servidor conectado mediante Monitor.';

  @override
  String get monitorNotOffered =>
      'Esta versión del Monitor no ofrece esto. Actualiza el Monitor.';

  @override
  String get monitorAlertsNotOffered =>
      'Esta versión del Monitor no informa de alertas.';

  @override
  String get monitorAlertsNone => 'Ninguna regla se está activando.';

  @override
  String monitorFiringFor(String duration) {
    return 'activa desde hace $duration';
  }

  @override
  String monitorAgentUpdate(String version) {
    return '$version disponible';
  }

  @override
  String monitorUnread(int count) {
    return '$count sin leer';
  }

  @override
  String monitorAppsUnwell(int count) {
    return 'Apps con problemas: $count';
  }

  @override
  String monitorAppsUpdates(int count) {
    return 'Actualizaciones de apps: $count';
  }

  @override
  String get monitorUpdatesOnly => 'Solo actualizaciones';

  @override
  String get monitorNoUpdates => 'Ninguna app tiene actualizaciones.';

  @override
  String get monitorNoticesEmpty => 'No hay notificaciones.';

  @override
  String get monitorMarkAllRead => 'Marcar todo como leído';

  @override
  String get monitorAuditExec => 'Comandos';

  @override
  String get monitorAuditMachine => 'Gestión del equipo';

  @override
  String get monitorAuditListen => 'Puertos en escucha';

  @override
  String get monitorAuditTicket => 'Tickets de conexión';

  @override
  String get monitorAuditPush => 'Canales de notificación';

  @override
  String get monitorAuditAdmin => 'Cuenta';

  @override
  String get monitorAuditDenied => 'Denegado';

  @override
  String get monitorLoadMore => 'Cargar más';

  @override
  String get monitorLiveSessions => 'Sesiones de terminal';

  @override
  String get monitorLiveConnections => 'Conexiones';

  @override
  String get monitorLiveWatchTokens => 'Tokens de reloj y widgets';

  @override
  String get monitorLiveDevices => 'Dispositivos con sesión iniciada';

  @override
  String get monitorLiveDevicesTip =>
      'Al olvidar un dispositivo, su próximo inicio de sesión cuenta para el límite de intentos fallidos de la cuenta. No cierra su sesión: un dispositivo que tiene la contraseña vuelve a entrar. Cambia la contraseña para dejar fuera un dispositivo.';

  @override
  String get monitorLiveAttached => 'Conectada';

  @override
  String get monitorLiveDetached => 'Desconectada';

  @override
  String get monitorLiveEnd => 'Terminar';

  @override
  String get monitorLiveRevoke => 'Revocar';

  @override
  String get monitorLiveForget => 'Olvidar';

  @override
  String monitorLiveEndSessionConfirm(String name) {
    return '¿Terminar la sesión de terminal «$name»? Lo que se ejecuta en ella se detiene.';
  }

  @override
  String monitorLiveEndConnectionConfirm(String name) {
    return '¿Terminar la conexión con $name?';
  }

  @override
  String monitorLiveRevokeConfirm(String name) {
    return '¿Revocar el token de $name? Dejará de actualizarse hasta que se configure de nuevo.';
  }

  @override
  String monitorLiveForgetConfirm(String name) {
    return '¿Olvidar $name?';
  }

  @override
  String monitorLiveExpires(String time) {
    return 'Caduca: $time';
  }

  @override
  String get monitorLiveStream => 'Conexión retransmitida';

  @override
  String get monitorLiveAccepted => 'Conexión reenviada';

  @override
  String get monitorLiveConsole => 'Consola';

  @override
  String monitorAgentsCount(int count) {
    return '$count Monitors';
  }

  @override
  String get monitorStatOnline => 'En línea';

  @override
  String get monitorStatFiring => 'Alertas activas';

  @override
  String get monitorStatUnread => 'Sin leer';

  @override
  String get monitorStatUpdates => 'Actualizaciones';

  @override
  String get monitorAuditEmpty => 'Ningún registro coincide.';

  @override
  String get monitorLiveNoSessions =>
      'No hay ninguna sesión de terminal abierta.';

  @override
  String get monitorLiveNoConnections =>
      'No hay nada reenviado ni retransmitido.';

  @override
  String get monitorLiveNoTokens => 'No hay ningún reloj ni widget vinculado.';

  @override
  String get monitorLiveNoDevices => 'Ningún dispositivo ha iniciado sesión.';

  @override
  String get monitorUpdateAgent => 'Actualizar el Monitor';

  @override
  String get monitorAgentTooOldTip =>
      'La pestaña Monitor tiene los pasos para actualizarlo.';

  @override
  String get monitorAgentTooOldBody =>
      'Este Monitor es anterior a tener una sola contraseña y la app no puede iniciar sesión. Tras actualizarlo, su contraseña es la de su cuenta de administrador más antigua.';

  @override
  String monitorAgentOutdatedBody(String latest, String running) {
    return 'Ya está $latest; este Monitor ejecuta $running.';
  }

  @override
  String get monitorUpdateRunHint =>
      'Ejecútalo en el servidor, con la cuenta desde la que se instaló el Monitor:';

  @override
  String get monitorUpdateSshHint =>
      'El terminal lo ejecuta. Si el Monitor se instaló para todo el sistema y el terminal va por SSH, sudo pedirá allí su contraseña.';

  @override
  String get monitorUpdateNoSsh =>
      'La app no puede abrir un terminal en este servidor: ejecútelo allí usted mismo.';

  @override
  String get monitorUpdateDocker =>
      '¿En Docker? Descarga la imagen nueva y vuelve a crear el contenedor.';

  @override
  String get monitorUpdateAfter =>
      'Cuando se haya reiniciado, actualiza la pestaña Monitor.';

  @override
  String get monitorUpdateInTerminal => 'Ejecutar en un terminal';

  @override
  String get monitorHowToUpdate => 'Cómo actualizar';

  @override
  String get monitorUpdateNix =>
      'Instalado con el módulo de NixOS: actualícelo desde la configuración del sistema y reconstruya.';

  @override
  String get noticeAgentUpdate => 'El Monitor tiene una actualización';

  @override
  String get monitorUpdateLegacyUser => 'Nombre de la cuenta';

  @override
  String get monitorUpdateLegacyHint =>
      'Este Monitor aún inicia sesión con nombre de cuenta y contraseña: el nombre que esta app usaba antes (a menudo admin) y la contraseña guardada.';

  @override
  String get monitorUpdateNow => 'Actualizar ahora';

  @override
  String get monitorUpdating => 'Actualizando…';

  @override
  String get monitorUpdateRestarting =>
      'El Monitor se está reiniciando; la conexión vuelve en unos segundos…';

  @override
  String monitorUpdateDone(String version) {
    return 'Actualizado: el Monitor ejecuta $version.';
  }

  @override
  String get monitorUpdateFailed =>
      'La actualización falló. Su salida está arriba.';

  @override
  String get monitorUpdateAgentHint =>
      'El Monitor ejecuta el instalador aparte de sí mismo, así que su reinicio no detiene la actualización. Mientras tanto la conexión se corta unos segundos; esta ventana sigue la actualización a través del reinicio.';

  @override
  String get monitorUpdateSudoPassword => 'Contraseña de sudo';

  @override
  String get monitorUpdateSudoHint =>
      'Aquí el instalador necesita root (un servicio OpenRC). La contraseña se usa una vez y no se guarda.';

  @override
  String get monitorUpdateSudoRefused => 'sudo no aceptó esta contraseña.';

  @override
  String get monitorUpdateNoAnswer =>
      'El Monitor no ha vuelto. Revíselo en el servidor.';

  @override
  String get keyArrowDown => 'Flecha abajo';

  @override
  String get keyArrowLeft => 'Flecha izquierda';

  @override
  String get keyArrowRight => 'Flecha derecha';

  @override
  String get keyArrowUp => 'Flecha arriba';

  @override
  String get keyControl => 'Control';

  @override
  String get keyEscape => 'Esc';

  @override
  String get keyPageDown => 'Avanzar página';

  @override
  String get keyPageUp => 'Retroceder página';

  @override
  String get termTextView => 'Ver como texto';

  @override
  String termTextLetGo(int count) {
    return 'Líneas anteriores que ya no se conservan: $count';
  }

  @override
  String get systemGroups => 'Grupos';

  @override
  String get userGid => 'GID';

  @override
  String get userGroupMembers => 'Miembros';

  @override
  String get userPrimaryMembers => 'Miembros primarios';

  @override
  String get userSystemGroup => 'Grupo del sistema';

  @override
  String get userMembersHint => 'alice,bob';

  @override
  String get userRegularGroup => 'Estándar';

  @override
  String get termMetricsBar => 'Lecturas del servidor bajo el terminal';

  @override
  String get termMetricsBarTip =>
      'CPU, memoria, red y disco, como en la tarjeta del servidor. En el teléfono, sobre las teclas virtuales.';

  @override
  String get launchFailedTitle => 'ServerBox no pudo iniciarse';

  @override
  String get launchFailedBody =>
      'Copia el error de abajo y repórtalo en un issue de GitHub, junto con los archivos de registro.';

  @override
  String launchFailedLogs(String path) {
    return 'Registros: $path';
  }

  @override
  String get reconnect => 'Reconectar';

  @override
  String get reconnectEndsShell =>
      'No hay una sesión de tmux a la que volver, así que reconectar cierra esta shell y todo lo que siga ejecutándose en ella, y borra su salida de la pantalla.';

  @override
  String get handedness => 'Mano dominante';

  @override
  String get handednessLeft => 'Mano izquierda';

  @override
  String get handednessRight => 'Mano derecha';

  @override
  String get handednessTip =>
      'En el lado de la mano con que lo sostienes, las pestañas van en la columna junto a la barra de estado, como las barras del sistema.';

  @override
  String get storeUnreadableTitle =>
      'No se pudieron abrir los datos anteriores';

  @override
  String get storeUnreadableKeyLost =>
      'La clave que cifra los datos de ServerBox ya no está en el almacén de claves del sistema. Ocurre cuando el sistema restablece el almacén de claves, cuando el servicio de llavero no está disponible o cuando los datos de la app se copiaron desde otro dispositivo, por ejemplo con una herramienta de migración. Sin esa clave los datos no se pueden descifrar, así que ServerBox se inició sin datos.';

  @override
  String get storeUnreadableKeyRejected =>
      'La clave del almacén de claves del sistema no abre los datos de ServerBox: se cifraron con otra clave o el archivo está dañado. ServerBox se inició sin datos.';

  @override
  String storeUnreadableKept(String path) {
    return 'El archivo anterior se conserva en:\n$path\nRestaura una copia de seguridad para recuperar tus servidores.';
  }

  @override
  String get storeKeyLostAsk =>
      'La clave que cifra los datos de ServerBox no está en el almacén de claves del sistema. Si el almacén o el llavero solo no está disponible ahora mismo, por ejemplo porque aún no se ha desbloqueado, vuelve a intentarlo. Si no, ServerBox puede iniciarse sin datos; el archivo anterior se conserva.';

  @override
  String get storeKeyLostStartEmpty => 'Iniciar sin datos';

  @override
  String get storeVaultFailedAsk =>
      'El almacén de claves del sistema no pudo descifrar la clave que cifra los datos de ServerBox. Si el fallo fue puntual, vuelve a intentarlo, si hace falta tras reiniciar el dispositivo. Si falla siempre, los datos no se pueden descifrar y ServerBox puede iniciarse sin datos; el archivo antiguo se conserva. Iniciar sin datos también borra la contraseña de copia de seguridad, las credenciales de WebDAV y GitHub y las contraseñas de sudo guardadas.';

  @override
  String get storeVaultFailedRootHint =>
      'En un dispositivo rooteado, un módulo que intercepta el almacén de claves (como TrickyStore) provoca este error. Quita esta app de la lista de objetivos del módulo y luego inicia sin datos.';

  @override
  String get storeUnreadableVaultFailed =>
      'El almacén de claves del sistema no pudo descifrar la clave que cifra los datos de ServerBox, así que ServerBox restableció sus entradas en el almacén de claves y se inició sin datos. Hay que volver a introducir la contraseña de copia de seguridad, las credenciales de WebDAV y GitHub y las contraseñas de sudo guardadas.';

  @override
  String get hostCertAuthorities => 'Autoridades de certificación de host';

  @override
  String get hostCertAuthoritiesTip =>
      'Se confía sin preguntar en un host cuyo certificado haya firmado una de estas, como con @cert-authority de OpenSSH; por los demás hosts se pregunta en la primera conexión, como antes. Los hosts son patrones separados por comas con * y ?, y ! para excluir; un puerto distinto de 22 se compara como [host]:port.';

  @override
  String get hostCertAuthorityInvalid =>
      'No es una clave pública SSH compatible (ssh-ed25519, ssh-rsa o ecdsa-sha2-*)';

  @override
  String get hostCertAuthorityNoHosts =>
      'Indica los hosts que avala, por ejemplo *';

  @override
  String get hostCertAuthorityExists => 'Ya está en la lista';

  @override
  String get addToHomeScreen => 'Añadir a la pantalla de inicio';

  @override
  String transfersActive(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count transferencias',
      one: '1 transferencia',
    );
    return '$_temp0';
  }

  @override
  String get syncKeyRotate => 'Reemplazar la clave de sincronización';

  @override
  String get discoverIntro => 'Encuentra máquinas para añadir como servidores.';

  @override
  String get lan => 'LAN';

  @override
  String get discoveryScan => 'Escanear';

  @override
  String get discoveryScanAgain => 'Escanear de nuevo';

  @override
  String get discoveryScanning => 'Escaneando…';

  @override
  String discoveryFound(int count) {
    return '$count encontrados';
  }

  @override
  String discoverySelected(int count) {
    return '$count seleccionados';
  }

  @override
  String discoveryAddN(int count) {
    return 'Añadir $count';
  }

  @override
  String discoveryAddedN(int count) {
    return '$count añadidos';
  }

  @override
  String get discoveryAdded => 'Añadido';

  @override
  String get discoveryExists => 'Ya existe';

  @override
  String get localServerNoSsh => 'Sin SSH';

  @override
  String get introWelcome =>
      'Estado, terminal, archivos y contenedores para servidores Linux, Unix y Windows, por SSH o el Monitor.';

  @override
  String get security => 'Seguridad';

  @override
  String get sshConfig => 'Config. SSH';

  @override
  String get tailscaleStopped => 'Tailscale no está en ejecución';

  @override
  String get tailscaleStoppedTip =>
      'Instalado en este dispositivo, pero sin conexión a un tailnet.';

  @override
  String get cloudflareApiToken => 'Token de API';

  @override
  String get cloudflareApiTokenTip =>
      'Requiere Account · Cloudflare Tunnel · Read.';

  @override
  String get discoveryChooseFile => 'Elegir archivo';

  @override
  String get discoveryOnline => 'En línea';

  @override
  String get discoveryOffline => 'Sin conexión';

  @override
  String get discoverySelectAll => 'Seleccionar todo';

  @override
  String get discoveryFilter => 'Filtrar por nombre o dirección';

  @override
  String get discoverySameMachine => 'La misma máquina en varias direcciones';

  @override
  String get discoveryPrimaryAddress => 'Dirección principal';

  @override
  String get discoveryAlternateAddress => 'Dirección alternativa';

  @override
  String get agentPermsGroup => 'Agent';

  @override
  String get discardUnsaved => '¿Descartar los cambios sin guardar?';

  @override
  String get syncAuto => 'Sincronización automática';

  @override
  String get syncOff => 'Desactivada';

  @override
  String get syncDone => 'Sincronizado';

  @override
  String syncLastAt(String time) {
    return 'Última sincronización $time';
  }

  @override
  String get syncNow => 'Sincronizar ahora';

  @override
  String syncSwitchBody(String name) {
    return 'Se desactivará la sincronización automática con $name. Las copias de seguridad existentes se conservarán.';
  }

  @override
  String get bakPwdSet => 'Establecida';

  @override
  String get bakPwdNotSet => 'Sin establecer';

  @override
  String get syncChannel => 'Canal';

  @override
  String get syncStateFailed => 'Error de sincronización';

  @override
  String get syncStatePassword => 'La contraseña no coincide';

  @override
  String get syncStateUpdate => 'Actualización necesaria';

  @override
  String get syncStateRunning => 'Sincronizando';

  @override
  String syncRefused(String reason) {
    return 'LK Cloud rechazó la sincronización ($reason)';
  }

  @override
  String get sshAgent => 'ssh-agent';

  @override
  String get sshAgentForward => 'Reenviar al servidor';

  @override
  String sshAgentUnset(String name) {
    return 'No se encuentra ningún socket de ssh-agent a partir de $name';
  }

  @override
  String get sshAgentUnsupported =>
      'Este dispositivo no puede usar un ssh-agent';

  @override
  String sshAgentNotPipe(String path) {
    return 'En Windows se llega a un ssh-agent mediante una named pipe, y $path no lo es';
  }

  @override
  String sshAgentUnreachable(String path, String reason) {
    return 'No se puede conectar con el ssh-agent en $path: $reason';
  }

  @override
  String get bmcLocator => 'Luz de localización';

  @override
  String get bmcBoot => 'Anulación de arranque';

  @override
  String get bmcBootDisabled => 'Orden predeterminado';

  @override
  String get bmcBootOnce => 'Solo el próximo arranque';

  @override
  String get bmcBootContinuous => 'Cada arranque';

  @override
  String get bmcBootTarget => 'Dispositivo';

  @override
  String get bmcVirtualMedia => 'Medios virtuales';

  @override
  String get bmcInsertMedia => 'Insertar';

  @override
  String get bmcEjectMedia => 'Expulsar';

  @override
  String get bmcImageUrl => 'URL de la imagen';

  @override
  String get bmcImageUrlInvalid =>
      'Se necesita una URL http(s), NFS o SMB de la imagen, sin credenciales';

  @override
  String get bmcDrives => 'Discos';

  @override
  String get bmcNoStorage => 'El servicio no informa de almacenamiento';

  @override
  String bmcClearLogConfirm(String log, String server) {
    return '¿Vaciar $log en $server?';
  }

  @override
  String get bmcEntriesTruncated =>
      'Solo se muestran las entradas más recientes';

  @override
  String get bmcDrivesTruncated => 'Solo se muestran los primeros discos';

  @override
  String get shareStatus => 'Compartir estado';

  @override
  String get hideServerName => 'Ocultar nombre del servidor';

  @override
  String get hideSystemVersion => 'Ocultar versión del sistema';

  @override
  String get average => 'promedio';

  @override
  String get monitorMcpAccess => 'Acceso MCP';

  @override
  String get monitorMcpEndpoint => 'Punto de conexión';

  @override
  String get monitorMcpGlobalPolicy => 'Permisos globales';

  @override
  String get monitorMcpTokens => 'Tokens';

  @override
  String get monitorMcpNewToken => 'Nuevo token';

  @override
  String get monitorMcpDays => 'Días';

  @override
  String get monitorMcpCreated => 'Token';

  @override
  String get monitorMcpRevoke => 'Revocar';

  @override
  String monitorMcpRevokeHint(String name) {
    return '¿Revocar $name?';
  }

  @override
  String get monitorMcpLastUsed => 'Último uso';

  @override
  String get monitorMcpNeverUsed => 'Nunca usado';

  @override
  String get monitorMcpExpires => 'Vence';

  @override
  String get monitorMcpExpired => 'Vencido';

  @override
  String get monitorMcpNoTokens => 'Sin tokens';

  @override
  String get monitorMcpAllScopes => 'Todos los permisos';

  @override
  String get monitorMcpAllowlist => 'Lista blanca';

  @override
  String get monitorMcpScopeRead => 'Lecturas';

  @override
  String get monitorMcpScopeFsRead => 'Leer archivos';

  @override
  String get monitorMcpScopeFsWrite => 'Escribir archivos';

  @override
  String get monitorMcpScopeExec => 'Ejecutar comandos';

  @override
  String get monitorMcpScopeProcess => 'Procesos';

  @override
  String get monitorMcpScopeService => 'Servicios';

  @override
  String get monitorMcpScopeContainer => 'Contenedores';

  @override
  String get monitorMcpScopeCron => 'Cron';

  @override
  String get monitorMcpScopeVirt => 'Virtualización';

  @override
  String get monitorMcpScopeStacks => 'Apps web';

  @override
  String get monitorMcpScopePower => 'Energía';

  @override
  String get monitorMcpNameRequired => 'Introduce un nombre.';

  @override
  String get monitorMcpScopesRequired => 'Elige al menos un permiso.';

  @override
  String get monitorMcpPasswordRequired => 'Introduce la contraseña.';

  @override
  String get appMcpServer => 'Servidor MCP';

  @override
  String get appMcpClient => 'Herramientas y cliente MCP';

  @override
  String get appMcpAddress => 'IPv4:puerto / [IPv6]:puerto';

  @override
  String get appMcpRegistry => 'Registro de tokens MCP no válido.';

  @override
  String get appMcpName => 'Introduce un nombre para el token.';

  @override
  String get appMcpBusy => 'Se está guardando otro cambio en los tokens.';

  @override
  String get appMcpProtect => 'No se pudo proteger el registro de tokens.';

  @override
  String get appMcpListenBusy => 'El servidor MCP está cambiando de estado.';

  @override
  String get appMcpInvalidAddress =>
      'Introduce una IP y un puerto, por ejemplo 0.0.0.0:49762 o [::]:49762.';

  @override
  String get uptimer => 'Uptimer';

  @override
  String get uptimerStatusUp => 'En línea';

  @override
  String get uptimerStatusDown => 'Caído';

  @override
  String get uptimerStatusMaintenance => 'Mantenimiento';

  @override
  String get uptimerStatusPaused => 'Pausado';

  @override
  String get uptimerStatusUnknown => 'Desconocido';

  @override
  String get uptimerTest => 'Probar';

  @override
  String get uptimerPause => 'Pausar';

  @override
  String get uptimerResume => 'Reanudar';

  @override
  String get uptimerLatency => 'Latencia';

  @override
  String get uptimerOutages => 'Interrupciones';

  @override
  String get uptimerNoOutages => 'Sin interrupciones';

  @override
  String get uptimerOngoing => 'En curso';

  @override
  String get uptimerUpcoming => 'Próximo';

  @override
  String get uptimerInterval => 'Intervalo';

  @override
  String get uptimerTimeout => 'Tiempo de espera';

  @override
  String get uptimerGracePeriod => 'Periodo de gracia';

  @override
  String get uptimerGroup => 'Grupo';

  @override
  String get uptimerDisplayUrl => 'URL visible';

  @override
  String get uptimerTarget => 'Destino';

  @override
  String get uptimerType => 'Tipo';

  @override
  String get uptimerPublic => 'Página de estado pública';

  @override
  String get uptimerActive => 'Activo';

  @override
  String get uptimerMethod => 'Método';

  @override
  String get uptimerFollowRedirects => 'Seguir redirecciones';

  @override
  String get uptimerExpectedStatus => 'Códigos de estado esperados';

  @override
  String get uptimerForbiddenStatus => 'Códigos de estado prohibidos';

  @override
  String get uptimerHeaders => 'Encabezados';

  @override
  String get uptimerBody => 'Cuerpo';

  @override
  String get uptimerKeyword => 'Palabra clave requerida';

  @override
  String get uptimerForbiddenKeyword => 'Palabra clave prohibida';

  @override
  String get uptimerMatchContains => 'Contiene';

  @override
  String get uptimerMatchRegex => 'Regex';

  @override
  String get uptimerPushUrl => 'URL de envío';

  @override
  String get uptimerRotatePushUrl => 'Rotar URL de envío';

  @override
  String uptimerRotatePushUrlConfirm(String name) {
    return '¿Rotar la URL de envío de $name? La URL anterior dejará de funcionar de inmediato.';
  }

  @override
  String get uptimerPushUrlOnce =>
      'Se muestra una sola vez. Guarda esta URL antes de cerrar.';

  @override
  String get uptimerDowntime => 'Tiempo de inactividad';

  @override
  String get uptimerLoadMore => 'Cargar más';

  @override
  String uptimerMinIntervalHint(int sec) {
    return 'Mín. $sec s';
  }

  @override
  String get uptimerSchedule => 'Programación';

  @override
  String get uptimerHttpRequest => 'Solicitud HTTP';

  @override
  String get uptimerResponseValidation => 'Validación de respuesta';

  @override
  String get sshTooManyKeysWarning =>
      'Seleccionar demasiadas claves puede superar el límite de intentos de autenticación del servidor o provocar el bloqueo de tu IP.';

  @override
  String get webdavRemoveConfirm =>
      '¿Borrar la URL y las credenciales de WebDAV guardadas? No se eliminarán las copias de seguridad remotas.';

  @override
  String get webdavRemoveActiveConfirm =>
      '¿Borrar la URL y las credenciales de WebDAV guardadas y desactivar la sincronización automática? No se eliminarán las copias de seguridad remotas.';

  @override
  String get sshProxy => 'Proxy';

  @override
  String get sshProxies => 'Servidores proxy';

  @override
  String get sshRouteDirect => 'Directa';

  @override
  String get sshRouteCommand => 'Comando';

  @override
  String get sshRouteTailcat => 'Tailcat';

  @override
  String get tailcatAddress => 'Dirección Tailcat';

  @override
  String get tailcatDerpMapUrl => 'URL personalizada del mapa DERP';

  @override
  String get tailcatAddressInvalid =>
      'Dirección Tailcat no válida (se esperaba tc...)';

  @override
  String get tailcatDerpMapUrlInvalid =>
      'URL del mapa DERP no válida (usa https://, o http:// solo para hosts loopback o privados, sin credenciales integradas)';

  @override
  String get tailcatScanQr => 'Escanear QR de Tailcat';

  @override
  String get shareOmittedMissingProxy =>
      'El proxy SSH, porque no está en el almacén de proxies de este dispositivo.';

  @override
  String get shareOmittedTailscale => 'La vinculación de red de Tailscale.';

  @override
  String get shareOmittedCloudflareToken =>
      'El token de servicio de Cloudflare, porque aún no se ha sincronizado con este dispositivo.';

  @override
  String get settingsCredentials => 'Credenciales';

  @override
  String get tray => 'Bandeja';

  @override
  String get mosh => 'Mosh';

  @override
  String get moshTip =>
      'Terminal UDP con predicción de eco local e itinerancia. Requiere mosh-server y acceso UDP directo.';

  @override
  String get moshPrediction => 'Predicción';

  @override
  String get moshPredictionAdaptive => 'Adaptativa';

  @override
  String get moshPredictionAlways => 'Siempre';

  @override
  String get moshPredictionNever => 'Nunca';

  @override
  String get moshUdpPort => 'Puerto UDP';

  @override
  String get moshServerPath => 'Ruta de mosh-server';

  @override
  String get moshUnavailableViaProxy =>
      'No disponible con servidor de salto, proxy, Tailscale, Tailcat o ProxyCommand.';

  @override
  String moshLastContactFmt(int sec) {
    return 'Mosh · Último contacto hace $sec s';
  }

  @override
  String get moshUseSsh => 'Usar SSH';

  @override
  String get moshServerNotFound => 'No se encontró mosh-server en el servidor.';

  @override
  String get moshUdpTimeout =>
      'Se agotó el tiempo de espera del enlace UDP. Asegúrate de que los puertos UDP 60000–61000 estén abiertos.';

  @override
  String get appleWatchApp => 'App del reloj';

  @override
  String get settingsGroupPreferences => 'Preferencias';

  @override
  String get settingsGroupDataAbout => 'Datos y acerca de';

  @override
  String get syncReset => 'Restablecer sincronización';

  @override
  String get syncResetLocal => 'Restablecer estado local';

  @override
  String syncResetLocalTip(String remote) {
    return 'Borra el estado de sincronización local y vuelve a descargar desde $remote. Los datos en la nube se conservan.';
  }

  @override
  String get syncResetRemote => 'Restablecer datos en la nube';

  @override
  String syncResetRemoteTip(String remote) {
    return 'Elimina los datos sincronizados y la clave en $remote, y vuelve a subirlos desde este dispositivo.';
  }

  @override
  String syncResetRemoteConfirm(String remote) {
    return '¿Eliminar los datos sincronizados y la clave de sincronización en $remote, y volver a subirlos desde este dispositivo? Los demás dispositivos necesitarán la contraseña de copia de seguridad actual para volver a sincronizar.';
  }

  @override
  String get aboutOtherApps => 'Otras apps';

  @override
  String get aboutMosaicItDesc =>
      'Censura de privacidad sin conexión en el dispositivo';

  @override
  String get aboutLlmBoxDesc => 'Cliente de IA multimodelo multiplataforma';

  @override
  String get aboutMFuseDesc => 'Utilidad ligera de archivos y multimedia';

  @override
  String get aboutAcknowledgements => 'Agradecimientos';

  @override
  String get aboutContributors => 'Colaboradores';

  @override
  String get aboutParticipants => 'Participantes';

  @override
  String get aboutMapData => 'Datos de mapas';

  @override
  String get tagManage => 'Gestionar etiquetas';

  @override
  String get tagHidden => 'Oculta';

  @override
  String get tagDuplicate => 'La etiqueta ya existe';

  @override
  String get tagHideInstead => 'Ocultar en su lugar';

  @override
  String tagDeleteInUseTip(String tag, int count) {
    return 'Quita #$tag de $count elementos sin eliminar los propios elementos.';
  }

  @override
  String tagDeleteUnusedTip(String tag) {
    return 'Ningún elemento usa #$tag actualmente. Desactiva su interruptor si prefieres conservarla para más adelante.';
  }

  @override
  String tagHiddenToast(String tag) {
    return 'Ocultada #$tag';
  }

  @override
  String tagEnabledToast(String tag) {
    return 'Activada #$tag';
  }

  @override
  String get tagBuiltIn => 'Integrada';

  @override
  String tagEmptyState(String tag) {
    return 'No hay elementos bajo #$tag';
  }

  @override
  String tagDeleteHiddenTip(String tag) {
    return 'Ningún elemento usa #$tag actualmente.';
  }

  @override
  String get tagAllHidden => 'Todas las etiquetas están ocultas';

  @override
  String get tailscaleAccount => 'Cuenta de Tailscale';

  @override
  String get tailscaleAccounts => 'Tailscale';

  @override
  String get tailscaleAuthMode => 'Autenticación';

  @override
  String get tailscaleAuthInteractive => 'Inicio de sesión interactivo';

  @override
  String get tailscaleAuthKey => 'Clave de autenticación';

  @override
  String get tailscaleControlUrl => 'URL del servidor de control';

  @override
  String get tailscaleHostname => 'Nombre de host del nodo';

  @override
  String get tailscaleEphemeral => 'Nodo efímero';

  @override
  String get tailscaleSignIn => 'Iniciar sesión';

  @override
  String get tailscaleConnect => 'Conectar';

  @override
  String get tailscaleDisconnect => 'Desconectar';

  @override
  String get tailscaleLogout => 'Cerrar sesión';

  @override
  String get tailscaleLogoutConfirm =>
      '¿Cerrar sesión de este dispositivo en el tailnet y borrar su estado local de nodo Tailscale?';

  @override
  String get tailscaleStateConnected => 'Conectado';

  @override
  String get tailscaleStateConnecting => 'Conectando';

  @override
  String get tailscaleStateNeedsLogin => 'Inicio de sesión requerido';

  @override
  String get tailscaleStateNeedsApproval => 'Aprobación requerida';

  @override
  String get tailscaleStateDisconnected => 'Desconectado';

  @override
  String get tailscaleUnavailable =>
      'Tailscale en espacio de usuario no está disponible en esta compilación.';

  @override
  String get tailscalePeers => 'Pares';

  @override
  String get tailscaleNoPeers => 'No hay pares en este tailnet.';

  @override
  String tailscalePeersOnline(int online, int total) {
    return '$online/$total en línea';
  }

  @override
  String tailscaleViewAllPeers(int count) {
    return 'Ver todos ($count)';
  }

  @override
  String tailscaleShowMobileDevices(int count) {
    return 'Mostrar móviles ($count)';
  }

  @override
  String get tailscaleBatchImport => 'Importación por lotes';

  @override
  String termLiveSessions(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count activas',
      one: '1 activa',
    );
    return '$_temp0';
  }

  @override
  String get termNewShellHere => 'Nueva terminal aquí';

  @override
  String get hideHostAndIp => 'Ocultar host e IP';

  @override
  String get sharePlainText => 'Texto plano';

  @override
  String get filePreviewHex => 'Hex';

  @override
  String get filePreviewText => 'Texto';

  @override
  String get filePreviewTree => 'Árbol';

  @override
  String get filePreviewFormatted => 'Formateado';

  @override
  String get filePreviewOpenExternal => 'Abrir con aplicación del sistema';

  @override
  String get filePreviewHead => 'Inicio';

  @override
  String get filePreviewTail => 'Final';

  @override
  String get filePreviewJumpOffset => 'Ir al desplazamiento';

  @override
  String filePreviewTruncated(int count) {
    return 'Mostrando los primeros $count elementos';
  }

  @override
  String filePreviewDownloading(String name) {
    return 'Descargando $name';
  }

  @override
  String get filePreviewNotFound => 'No se encontraron coincidencias';

  @override
  String get remoteDesktopShortcuts => 'Atajos';

  @override
  String get remoteDesktopHideToolbar => 'Ocultar barra';

  @override
  String get remoteDesktopDirect => 'Directo';

  @override
  String get remoteDesktopViaServer => 'Vía servidor';

  @override
  String get remoteDesktopRightClick => 'Clic derecho';

  @override
  String get remoteDesktopMiddleClick => 'Clic central';

  @override
  String get remoteDesktopHideKeyboard => 'Ocultar teclado';

  @override
  String get settingsNetwork => 'Red';

  @override
  String get settingsGroupConnections => 'Conexiones';

  @override
  String get smartNoPerm => 'Se requiere permiso';

  @override
  String get smartStopSudo => 'Desactivar sudo sin contraseña';

  @override
  String get smartConfigure => 'Configurar';

  @override
  String get smartPermSheetTitle => 'Configurar el acceso a S.M.A.R.T.';

  @override
  String get smartPermSheetSub =>
      'smartctl necesita leer los dispositivos de bloque. Elige cómo conceder el permiso sin generar correos de alerta de sudo:';

  @override
  String get smartPermTabDisk => 'grupo disk';

  @override
  String get smartPermTabSudo => 'NOPASSWD';

  @override
  String get smartPermDiskNote =>
      'Añade la cuenta al grupo disk y reconecta SSH para que el nuevo grupo surta efecto de inmediato.';

  @override
  String get smartPermMonitorDiskNote =>
      'Añade la cuenta del servicio Monitor al grupo disk (solo SATA/SCSI) y reinicia el servicio Monitor para que el nuevo grupo surta efecto.';

  @override
  String get smartPermSudoNote =>
      'Escribe un archivo sudoers propio (/etc/sudoers.d/zz-serverbox-smartctl, 0440) y activa sudo sin contraseña para smartctl.';

  @override
  String get smartPermMonitorSudoNote =>
      'Tras escribir sudoers, define SBM_SMARTCTL_SUDO=1 en el servicio Monitor y reinícialo.';

  @override
  String get smartPermApply => 'Configurar ahora';

  @override
  String get smartPermApplying => 'Configurando…';

  @override
  String get smartPermApplied => 'Acceso a S.M.A.R.T. configurado';

  @override
  String get smartPermFailed => 'Error de configuración';

  @override
  String get smartPermEnableRecheck => 'Activar y volver a comprobar';

  @override
  String get smartPermRecheck => 'Volver a comprobar';

  @override
  String get smartOpenTerminal => 'Abrir terminal SSH';

  @override
  String permGrantGroupTitle(String group) {
    return 'Conceder acceso del grupo $group';
  }

  @override
  String permGrantGroupSub(String group) {
    return 'Añade esta cuenta al grupo $group y reconecta SSH para que el acceso funcione sin pedir sudo cada vez.';
  }

  @override
  String permGrantGroupNote(String group) {
    return 'Añade la cuenta al grupo $group y reconecta SSH para que el nuevo grupo surta efecto de inmediato.';
  }

  @override
  String permGrantGroupApplied(String group) {
    return 'Añadida al grupo $group';
  }

  @override
  String get routeDialMode => 'Modo de conexión';

  @override
  String get routeDialModeGlobal => 'Seguir ajuste global';

  @override
  String get routeDialModeSequential => 'Secuencial';

  @override
  String get routeDialModeRace => 'Carrera';

  @override
  String get routeEditorSimple => 'Simple';

  @override
  String get routeEditorAdvanced => 'Avanzado';

  @override
  String get routeAddRoute => 'Añadir ruta';

  @override
  String get routeHop => 'Salto';

  @override
  String get routeHopThroughServer => 'A través de un servidor';

  @override
  String get routeHopThisDeviceTailscale => 'Tailscale de este dispositivo';

  @override
  String get routePromoteToShared => 'Convertir en compartido';

  @override
  String get routeSharedBadge => 'Compartido';

  @override
  String get routePrivateBadge => 'Privado';

  @override
  String get routeUseSharedCredential => 'Usar credencial compartida';

  @override
  String get routeUseSharedNode => 'Usar nodo compartido';

  @override
  String get routePickServerNode => 'Seleccionar extremo del servidor';

  @override
  String get sharedCredentials => 'Credenciales compartidas';

  @override
  String get sharedNodes => 'Nodos compartidos';

  @override
  String routeAffectedServers(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Afecta a $count servidores',
      one: 'Afecta a 1 servidor',
      zero: 'Sin uso en servidores',
    );
    return '$_temp0';
  }

  @override
  String routeAffectedNodes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Usado por $count nodos',
      one: 'Usado por 1 nodo',
    );
    return '$_temp0';
  }

  @override
  String routeDeleteServerAffected(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count otros servidores enrutan a través de este servidor. Se eliminarán sus rutas afectadas.',
      one: 'Otro servidor enruta a través de este servidor. Se eliminarán sus rutas afectadas.',
    );
    return '$_temp0';
  }

  @override
  String routeDeleteServerLeftEmpty(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count servidores quedarán sin rutas activas:',
      one: '1 servidor quedará sin rutas activas:',
    );
    return '$_temp0';
  }

  @override
  String get routeDeleteSharedInUseTitle =>
      'No se puede eliminar mientras esté en uso';

  @override
  String routeDeleteSharedInUseBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Aún lo usan $count servidores. Quita las referencias primero.',
      one: 'Aún lo usa 1 servidor. Quita la referencia primero.',
    );
    return '$_temp0';
  }

  @override
  String routeDeleteSharedNodesInUse(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Aún lo usan $count nodos. Quita las referencias primero.',
      one: 'Aún lo usa 1 nodo. Quita la referencia primero.',
    );
    return '$_temp0';
  }

  @override
  String routeDeleteKeyInUse(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Usada por $count credenciales. Al eliminarla se quitará de ellas.',
      one: 'Usada por 1 credencial. Al eliminarla se quitará de ella.',
    );
    return '$_temp0';
  }

  @override
  String get routeErrEmpty => 'Añade al menos una ruta.';

  @override
  String get routeErrNoEnabled => 'Activa al menos una ruta.';

  @override
  String get routeErrNonDestination =>
      'El destino de una ruta debe ser SSH, Monitor o Local.';

  @override
  String get routeErrLocalNotSole =>
      'Local no puede activarse junto con otras rutas.';

  @override
  String get routeErrLocalAsVia => 'Local no puede usarse como salto.';

  @override
  String get routeErrDeviceLocalHasVia =>
      'Tailscale, Tailcat y ProxyCommand no pueden usar un salto.';

  @override
  String get routeErrTailcatOnlySsh => 'Tailcat solo puede transportar SSH.';

  @override
  String get routeErrCommandOnlySsh =>
      'ProxyCommand solo puede transportar SSH.';

  @override
  String get routeErrViaCycle => 'La cadena de saltos contiene un ciclo.';

  @override
  String get routeErrMissingNode => 'Un nodo referenciado ya no existe.';

  @override
  String get routeErrMissingCredential =>
      'Una credencial referenciada ya no existe.';

  @override
  String get routeErrMissingTailscale =>
      'Una cuenta de Tailscale referenciada ya no existe.';

  @override
  String get routeErrPendingRef =>
      'Un objeto referenciado aún se está sincronizando.';

  @override
  String get routeErrCredKindMismatch =>
      'El tipo de credencial no coincide con el nodo.';

  @override
  String get routeErrInvalidOwnership =>
      'Los objetos compartidos no pueden referenciar objetos privados.';

  @override
  String get routeWarnTitle => 'Revisa las rutas antes de guardar';

  @override
  String get routeWarnSaveAnyway => 'Guardar de todos modos';

  @override
  String routeWarnExcessiveDepth(int depth) {
    return 'La profundidad de la cadena de saltos ($depth) supera 8.';
  }

  @override
  String routeWarnTailnetNoHop(String host) {
    return '$host parece una dirección Tailscale, pero no tiene cuenta Tailscale ni salto.';
  }

  @override
  String routeWarnTailscaleNotInPeers(String host, String account) {
    return '$host no está entre los pares de $account. Si otro servidor llega a él mediante su propio Tailscale, conéctate a través de ese servidor.';
  }

  @override
  String get routeCanvasTitle => 'Topología';

  @override
  String get routeCanvasFitView => 'Ajustar vista';

  @override
  String get routeCanvasAddRouteVia => 'Añadir ruta a través de este salto';

  @override
  String get routeCanvasChangeHop => 'Cambiar salto';

  @override
  String get routeCanvasDeviceAnchored => 'Solo este dispositivo';

  @override
  String get routeBatchApply => 'Aplicar a servidores';

  @override
  String get routeBatchApplyReplace => 'Reemplazar rutas';

  @override
  String get routeBatchApplyAppend => 'Añadir rutas';

  @override
  String get routeBatchKeepEndpoints =>
      'Mantener la dirección y credenciales de cada servidor';

  @override
  String routeBatchAppliedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Rutas aplicadas a $count servidores',
      one: 'Rutas aplicadas a 1 servidor',
    );
    return '$_temp0';
  }

  @override
  String routeBatchSkippedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count servidores omitidos',
      one: '1 servidor omitido',
    );
    return '$_temp0';
  }

  @override
  String get resolved => 'Resuelto';

  @override
  String get termTitleFormat => 'Formato del título del terminal';

  @override
  String get termTitleFormatVars => 'Variables';

  @override
  String get termTitleFormatPresets => 'Preajustes';

  @override
  String get termTitleVarDir => 'Dir. corto';

  @override
  String get termTitleVarFullDir => 'Dir. completo';

  @override
  String get termTitleVarBin => 'Binario';

  @override
  String get termTitleVarOsc => 'Título OSC';

  @override
  String get termTitleVarServer => 'Servidor';

  @override
  String get termTitleVarProto => 'Protocolo';

  @override
  String get termTitleModeBlocks => 'Bloques';

  @override
  String get termTitleModeTemplate => 'Plantilla';

  @override
  String get termTitleOrder => 'Orden';

  @override
  String get termTitleSeparator => 'Separador';

  @override
  String get termTitleSepSpace => 'Espacio';

  @override
  String get termTitleEmptyTrack => 'Toca los campos abajo para añadir';

  @override
  String get sshRouteCloudflare => 'Cloudflare';

  @override
  String get cloudflareHostname => 'Anular nombre de host';

  @override
  String get cloudflareAuthBrowser => 'Iniciar sesión en navegador';

  @override
  String get cloudflareAuthServiceToken => 'Token de servicio';

  @override
  String get cloudflareServiceTokenId => 'ID de cliente';

  @override
  String get cloudflareServiceTokenSecret => 'Secreto de cliente';

  @override
  String get cloudflareServiceTokenIncomplete =>
      'Se requieren tanto el ID de cliente como el secreto de cliente';

  @override
  String get cloudflareSignInTitle => 'Cloudflare Access';

  @override
  String get cloudflareOpenBrowser => 'Abrir navegador';

  @override
  String get cloudflareBrowserNotOpened => 'No se abrió el navegador';

  @override
  String get cloudflareWaitingLogin => 'Esperando inicio de sesión...';

  @override
  String get cloudflareSignedIn => 'Sesión iniciada';

  @override
  String get cloudflareNotSignedIn => 'Sin iniciar sesión';

  @override
  String get cloudflareSignInRequired =>
      'Se requiere iniciar sesión en Cloudflare Access';

  @override
  String get cloudflareAccessDenied => 'Cloudflare Access rechazó la solicitud';

  @override
  String get cloudflareSignOut => 'Cerrar sesión';

  @override
  String get cloudflareNoPolicy =>
      'No hay política de Cloudflare Access en este host';

  @override
  String get cloudflareLoginTimeout =>
      'Se agotó el tiempo de inicio de sesión de Cloudflare Access';

  @override
  String get cloudflareMetadataInvalid =>
      'No se pudo verificar la aplicación de Cloudflare Access';

  @override
  String get cloudflareInvalidHost =>
      'Nombre de host de Cloudflare Tunnel no válido';

  @override
  String get cloudflareInvalidCredential =>
      'Token de servicio de Cloudflare no válido';

  @override
  String get cloudflareTunnelFailed => 'Falló la conexión de Cloudflare Tunnel';

  @override
  String get routeErrCloudflareOnlySsh =>
      'Cloudflare Access solo puede transportar SSH.';

  @override
  String get localShell => 'Shell local';

  @override
  String get localShellNotFound => 'No se encontró el ejecutable del shell';

  @override
  String get hostHintTailscaleTitle => 'Dirección de Tailscale';

  @override
  String get hostHintTailscaleTip =>
      'La conexión directa requiere una VPN del sistema; cambia al modo Avanzado para usar un salto de Tailscale.';

  @override
  String get hostHintCloudflareTip =>
      'Cambia al modo Avanzado para conectarte mediante un salto de Cloudflare Access.';

  @override
  String get hostHintTailcatTip =>
      'Cambia al modo Avanzado para usar esta dirección como salto de Tailcat.';

  @override
  String hostHintUseHop(String hop) {
    return 'Usar $hop';
  }

  @override
  String get hostHintSwitchAdvanced => 'Cambiar a Avanzado';

  @override
  String get hostHintProbeCloudflare => 'Comprobar';

  @override
  String get viewConnectionTrace => 'Ver traza';

  @override
  String get traceTopology => 'Ruta de conexión';

  @override
  String get traceTimeline => 'Tiempos por etapa';

  @override
  String get traceThisDevice => 'Dispositivo';

  @override
  String get traceNotReached => 'No alcanzado';

  @override
  String get traceCancelled => 'Cancelado';

  @override
  String get traceEmpty => 'Sin traza en memoria';

  @override
  String get traceStageTransport => 'transporte';

  @override
  String get traceStageVerify => 'verificación';

  @override
  String get traceStageAuth => 'autenticación';

  @override
  String get traceStageConfig => 'config';

  @override
  String get traceModeRace => 'Paralelo';

  @override
  String get traceModeSequential => 'Secuencial';

  @override
  String traceHops(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count saltos',
      one: '1 salto',
    );
    return '$_temp0';
  }

  @override
  String get traceOutcomeOk => 'OK';

  @override
  String get traceOutcomeSkip => 'Omitir';

  @override
  String get traceNetWifi => 'Wi-Fi';

  @override
  String get traceNetCellular => 'Datos móviles';

  @override
  String get traceNetEthernet => 'Ethernet';

  @override
  String get traceNetVpn => 'VPN';

  @override
  String get traceNetBluetooth => 'Bluetooth';

  @override
  String get traceNetSatellite => 'Satélite';

  @override
  String get traceNetOther => 'Otra';

  @override
  String get traceNetNone => 'Sin conexión';

  @override
  String get traceNetUnknown => 'Desconocida';

  @override
  String get traceFailUnreachable => 'Inalcanzable';

  @override
  String get traceFailVerifyMismatch => 'Clave no coincide';

  @override
  String get traceFailFirstContact => 'Sin verificar';

  @override
  String get traceFailAuth => 'Fallo de auth';

  @override
  String get traceFailProxyDenial => 'Proxy denegado';

  @override
  String get traceFailUserDecision => 'Cancelado';

  @override
  String get traceFailConfig => 'Error de config.';

  @override
  String get traceNodeLocal => 'Local';
}
