// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'l10n.dart';

// ignore_for_file: type=lint

/// The translations for Portuguese (`pt`).
class AppLocalizationsPt extends AppLocalizations {
  AppLocalizationsPt([String locale = 'pt']) : super(locale);

  @override
  String get crashCollect => 'Dados de diagnóstico';

  @override
  String get crashCollectIntro =>
      'O ServerBox registra informações durante a execução para ajudar a investigar e corrigir problemas.';

  @override
  String get crashCollectNone => 'Nada';

  @override
  String get crashCollectNoneTip =>
      'O relatório fica salvo somente neste dispositivo. Você pode enviá-lo manualmente após uma falha.';

  @override
  String get crashCollectBasic => 'Informações básicas';

  @override
  String get crashCollectBasicTip =>
      'Inclui apenas informações sobre falhas, sem logs ou dados de desempenho. **Isso ajuda a melhorar o app e corrigir erros.**';

  @override
  String get crashCollectFooter =>
      'Independentemente do nível escolhido, nomes de servidores, endereços e nomes de usuário conhecidos são substituídos por marcadores ao registrar os dados. Você pode alterar o nível de coleta depois em Configurações.';

  @override
  String get privacy => 'Privacidade';

  @override
  String get privacyPolicy => 'Política de privacidade';

  @override
  String get crashLastRunFailed =>
      'O ServerBox fechou inesperadamente durante a última execução.';

  @override
  String get crashReportTitle => 'Relatório de falha';

  @override
  String get crashReportHint =>
      'Este é o registro da execução anterior. Nomes e endereços de servidor conhecidos foram substituídos por marcadores, mas outros detalhes podem permanecer. Leia-o com atenção antes de enviá-lo.';

  @override
  String get crashReportSubmit => 'Copiar e relatar';

  @override
  String get preReleaseUpdates => 'Receber atualizações de pré-lançamento';

  @override
  String get addSystemPrivateKeyTip =>
      'Atualmente, não há nenhuma chave privada. Gostaria de adicionar a chave do sistema (~/.ssh/id_rsa)?';

  @override
  String get added2List => 'Adicionado à lista de tarefas';

  @override
  String get askAi => 'Perguntar à IA';

  @override
  String get askAiInsertTerminal => 'Inserir no terminal';

  @override
  String get remoteDesktop => 'Área de trabalho remota';

  @override
  String get askAiRiskReadOnly => 'Somente leitura';

  @override
  String get askAiRiskCaution => 'Altera o sistema';

  @override
  String get askAiRiskUnvetted => 'Host não verificado';

  @override
  String get askAiRiskDestructive => 'Alto risco';

  @override
  String get askAiHistory => 'Histórico de conversas';

  @override
  String get askAiNewConversation => 'Nova conversa';

  @override
  String get askAiUntitledConversation => 'Sem título';

  @override
  String get askAiRenameConversation => 'Renomear conversa';

  @override
  String get askAiDeleteConversationTitle => 'Excluir esta conversa?';

  @override
  String get askAiDeleteConversationTip =>
      'Apaga-a deste dispositivo. Não pode ser desfeito.';

  @override
  String get agentNoConversations => 'Nenhuma conversa salva';

  @override
  String get agentClearTerminalHistoryTitle =>
      'Limpar as conversas deste terminal?';

  @override
  String get agentClearTerminalHistoryTip =>
      'As conversas no terminal deste servidor serão removidas deste dispositivo. Esta ação não pode ser desfeita.';

  @override
  String get agentClearAllHistoryTitle =>
      'Limpar todas as conversas neste dispositivo?';

  @override
  String get agentClearAllHistoryTip =>
      'Todas as conversas do Agent neste dispositivo, incluindo as do terminal de cada servidor, serão removidas. Esta ação não pode ser desfeita.';

  @override
  String get agentTransfer => 'Importar ou exportar';

  @override
  String get agentExportMarkdown => 'Exportar como Markdown';

  @override
  String get agentExportJson => 'Exportar como JSON';

  @override
  String get agentExportListMarkdown => 'Exportar lista como Markdown';

  @override
  String get agentExportListJson => 'Exportar lista como JSON';

  @override
  String get agentExportAll => 'Exportar todas as conversas';

  @override
  String get agentImport => 'Importar conversas';

  @override
  String get agentImportInvalid =>
      'Este arquivo não é uma exportação de conversas do Agent.';

  @override
  String get agentImportNone => 'Nenhuma conversa nova para importar.';

  @override
  String agentImportResult(int imported, int skipped) {
    return '$imported importadas. $skipped ignoradas por já existirem.';
  }

  @override
  String get agentSshTerminal => 'Terminal';

  @override
  String get agentCommandMayStillRun =>
      'O comando interrompido pode ainda estar em execução no servidor.';

  @override
  String get agentToolShell => 'Shell';

  @override
  String get agentToolReadFile => 'Ler arquivo';

  @override
  String get agentToolWriteFile => 'Gravar arquivo';

  @override
  String get floatOverTabs => 'Flutuar sobre as outras abas';

  @override
  String get agentToolSshConnect => 'Conectar por SSH';

  @override
  String get agentToolSshDisconnect => 'Desconectar SSH';

  @override
  String get agentSshConnectTitle => 'Conectar a um novo host';

  @override
  String get agentAuthMethod => 'Autenticação';

  @override
  String get agentSshConnectTip =>
      'O Agent solicitou uma conexão SSH. Digite a senha aqui.';

  @override
  String get agentAdHocSessions => 'Conexões temporárias';

  @override
  String get agentSaveServerTitle => 'Salvar como servidor';

  @override
  String get agentSaveServerTip =>
      'As informações deste host e a senha digitada serão salvas neste dispositivo.';

  @override
  String get agentMonitorOptional => 'Monitor (opcional)';

  @override
  String get authFailTip => 'Falha na autenticação. Verifique os dados';

  @override
  String get autoConnect => 'Conexão automática';

  @override
  String get autoRun => 'Execução automática';

  @override
  String get autoUpdateHomeWidget =>
      'Atualização automática do widget da tela inicial';

  @override
  String get availableTabs => 'Abas disponíveis';

  @override
  String get backupEncrypted => 'Backup está criptografado';

  @override
  String get backupPassword => 'Senha de backup';

  @override
  String get backupPasswordRemoveSynced =>
      'A senha de backup será removida de todos os dispositivos que usam as mesmas Chaves do iCloud. A sincronização ficará pausada até que uma nova senha seja definida.';

  @override
  String get backupPasswordRemoved => 'Senha de backup removida';

  @override
  String get backupPasswordSet => 'Senha de backup definida';

  @override
  String get backupPasswordTip =>
      'Criptografa backups e dados sincronizados. Todos os dispositivos devem usar a mesma senha; se você alterá-la em um dispositivo, insira a nova senha nos demais.';

  @override
  String get backupPasswordRequired => 'Backups exigem uma senha de backup';

  @override
  String get backupPasswordWrong => 'Senha de backup incorreta';

  @override
  String get connectAll => 'Conectar tudo';

  @override
  String get disconnectAll => 'Desconectar tudo';

  @override
  String get distIcon => 'Marcas de distribuição';

  @override
  String get distIconIntroLegal =>
      'Uma marca indica apenas o que este dispositivo leu do sistema remoto, informação que pode estar errada ou desatualizada, e não identifica um derivado, uma recompilação nem uma versão específica. Quando não é possível identificar, é desenhado um ícone genérico.\n\nCada marca é uma marca registrada de seu respectivo proprietário e é usada aqui apenas para se referir ao sistema que identifica.';

  @override
  String get distIconTip =>
      'Mostrar ao lado de cada servidor uma pequena marca do sistema que ele parece executar';

  @override
  String get distNameMap => 'Correspondência de nomes';

  @override
  String get distNameMapTip =>
      'Configure somente se o nome do arquivo do ícone da distribuição no host for diferente do nome usado pelo app. Use o nome do app como chave e o nome real do arquivo como valor. Deixe em branco se nenhum ícone estiver faltando.';

  @override
  String get logoUrl => 'URL do logotipo';

  @override
  String get logoUrlTip =>
      'A imagem grande no topo da página de um servidor, nas cores originais.';

  @override
  String get globe => 'Globo';

  @override
  String get locationTip =>
      'Onde este servidor é desenhado no globo. Latitude e depois longitude, em graus — por exemplo 39.9042, 116.4074.';

  @override
  String get markUrl => 'URL da marca';

  @override
  String get markUrlTip =>
      'A marca pequena ao lado do nome de um servidor nas listas. Vazio: nenhuma.\n\nNão é a mesma imagem do logotipo';

  @override
  String get navTabMenuTip =>
      'Mantenha uma aba pressionada ou clique nela com o botão direito para conectar ou desconectar todos os servidores dessa aba de uma só vez.';

  @override
  String nTags(int count) {
    return '$count tags';
  }

  @override
  String get remoteBackupPasswordRequired =>
      'Backups remotos exigem uma senha de backup não vazia';

  @override
  String get monitorHttpsRequired =>
      'Um Monitor remoto precisa de HTTPS, a não ser que HTTP seja permitido para ele.';

  @override
  String get monitorAllowInsecureHttp => 'Permitir HTTP';

  @override
  String get plainHttpTitle => 'Este Monitor usa HTTP sem criptografia.';

  @override
  String get plainHttpTip =>
      'Senhas e todos os dados solicitados pelo app serão enviados sem criptografia. Nenhum dado será enviado antes de você permitir a conexão.';

  @override
  String get allowForThisServer => 'Permitir para este servidor';

  @override
  String get viewError => 'Ver o erro';

  @override
  String get copyConnectionTrace => 'Copiar rastreamento';

  @override
  String get monitorAllowInsecureHttpTip =>
      'Apenas numa rede privada de confiança que cifre o transporte, como a Tailscale';

  @override
  String monitorHttpTip(String url) {
    return 'Leia o estado deste servidor pela interface HTTP do **Monitor**, em vez de executar comandos por SSH.\n\nO Monitor tem de estar instalado no servidor primeiro; é ele que torna possíveis as tendências, a app do relógio e os widgets do ecrã inicial.\n\n[Configurar o Monitor]($url)';
  }

  @override
  String get backupThemesNotRestored =>
      'Restaurado, exceto estes temas. Instale-os novamente pela loja de temas ou pelo arquivo de origem.';

  @override
  String get icloudBackupStateConflict => 'Conflito detectado';

  @override
  String get bgRun => 'Execução em segundo plano';

  @override
  String get bgRunTip =>
      'Este interruptor indica que o programa tentará rodar em segundo plano, mas a capacidade de fazer isso depende das permissões concedidas. No Android nativo, desative a \'Otimização de bateria\' para este app, no MIUI, altere a estratégia de economia de energia para \'Sem restrições\'.';

  @override
  String get trayReadings => 'Leituras';

  @override
  String get trayChart => 'Gráfico';

  @override
  String get trayChartNone => 'Nenhum';

  @override
  String get trayCompact => 'Linhas compactas';

  @override
  String get trayCompactTip =>
      'Uma linha por servidor, sem o gráfico. O Linux usa sempre um esquema de linha única porque o menu do painel é enviado através do D-Bus, que transporta uma etiqueta em vez de um esquema personalizado; ainda pode incluir o gráfico selecionado como imagem.';

  @override
  String get trayKeepRunning => 'Continuar em execução na bandeja';

  @override
  String get trayKeepRunningTip =>
      'Ao fechar a janela, a app permanece na barra de menus ou na área de notificação e continua a monitorizar os seus servidores. Desative esta opção para que o botão de fechar encerre a app.';

  @override
  String get desktopStartup => 'Inicialização';

  @override
  String get launchAtLogin => 'Iniciar ao fazer login';

  @override
  String get startMinimized => 'Iniciar minimizado na bandeja';

  @override
  String get bgRunNeedsNotification =>
      'Correr em segundo plano precisa de uma notificação permanente, e esta app não tem permissão de notificações. Toca para a conceder.';

  @override
  String get clearAllStatsContent =>
      'Tem certeza de que deseja limpar todas as estatísticas de conexão do servidor? Esta ação não pode ser desfeita.';

  @override
  String get clearAllStatsTitle => 'Limpar todas as estatísticas';

  @override
  String get clearAllSettings => 'Limpar todas as configurações';

  @override
  String clearServerStatsContent(String serverName) {
    return 'Tem certeza de que deseja limpar as estatísticas de conexão para o servidor \"$serverName\"? Esta ação não pode ser desfeita.';
  }

  @override
  String clearServerStatsTitle(String serverName) {
    return 'Limpar estatísticas de $serverName';
  }

  @override
  String get clearThisServerStats => 'Limpar estatísticas deste servidor';

  @override
  String get closeAfterSave => 'Salvar e fechar';

  @override
  String get collapseUITip => 'Deve colapsar listas longas na UI por padrão?';

  @override
  String get connectionDetails => 'Detalhes da conexão';

  @override
  String get connectionStats => 'Estatísticas de conexão';

  @override
  String get connectionStatsDesc =>
      'Ver taxa de sucesso de conexão do servidor e histórico';

  @override
  String get containerTrySudoTip =>
      'Por exemplo, se o usuário configurado no app for aaa, mas o Docker estiver instalado como root, ative esta opção.';

  @override
  String get containerSudoPasswordRequired =>
      'É necessária uma senha sudo para acessar o Docker. Digite a senha.';

  @override
  String get containerSudoPasswordIncorrect =>
      'A senha sudo está incorreta ou esta conta não tem permissão para usar sudo. Tente novamente.';

  @override
  String get copyPath => 'Copiar caminho';

  @override
  String get customCmd => 'Comandos personalizados';

  @override
  String get deleteServers => 'Excluir servidores em lote';

  @override
  String get deleteDirRecursive => 'Eliminar a pasta e todo o seu conteúdo';

  @override
  String get dirEmpty => 'Certifique-se de que a pasta está vazia';

  @override
  String get discoverSshServers => 'Descobrir servidores SSH';

  @override
  String get discoveryFailed => 'Descoberta falhou';

  @override
  String get distro => 'Distribuição';

  @override
  String get diskHealth => 'Saúde do disco';

  @override
  String dl2Local(String fileName) {
    return 'Baixar $fileName para o local?';
  }

  @override
  String get dockerEmptyRunningItems =>
      'Não há contêineres em execução.\nIsso pode ser porque:\n- O usuário que instalou o Docker difere do usuário configurado no app\n- A variável de ambiente DOCKER_HOST não foi lida corretamente. Você pode verificar isso executando `echo \$DOCKER_HOST` no terminal.';

  @override
  String get dockerProjectOther => 'Outros';

  @override
  String get dockerPruneTip =>
      'Remova os dados não utilizados para liberar espaço em disco';

  @override
  String get editVirtKeys => 'Teclas virtuais';

  @override
  String get editorHighlightTip =>
      'O desempenho do destaque de código atualmente é ruim, pode optar por desativá-lo para melhorar.';

  @override
  String get envVars => 'Variável de ambiente';

  @override
  String get extraArgs => 'Argumentos extras';

  @override
  String fileTooLarge(String file, String size, String sizeMax) {
    return 'O arquivo “$file” tem $size, acima do limite de $sizeMax.';
  }

  @override
  String changedElsewhereOverwrite(String name) {
    return '\'$name\' foi alterado em outro lugar depois de ser aberto. Substituir?';
  }

  @override
  String fileChangedOverwrite(String file) {
    return '\'$file\' foi alterado no servidor depois de ser aberto. Substituir?';
  }

  @override
  String get fileDirGone => 'Esta pasta já não está aqui';

  @override
  String get fileDirGoneTip => 'Foi eliminado ou renomeado';

  @override
  String get fullScreen => 'Tela cheia';

  @override
  String get fullScreenAllServers => 'Todos os servidores';

  @override
  String get fullScreenOneServer => 'Um servidor';

  @override
  String fullScreenConnectedFmt(int connected, int total) {
    return '$connected / $total conectados';
  }

  @override
  String get fullScreenExit => 'Sair da tela cheia';

  @override
  String get fullScreenJitter => 'Proteção contra burn-in';

  @override
  String get fullScreenTip =>
      'Deve ser ativado o modo de tela cheia quando o dispositivo é girado para o modo paisagem? Esta opção aplica-se apenas à aba do servidor.';

  @override
  String get goto => 'Ir para';

  @override
  String get homeTabs => 'Abas iniciais';

  @override
  String get homeTabsCustomizeDesc =>
      'Personalize quais abas aparecem na página inicial e sua ordem';

  @override
  String get image => 'Imagem';

  @override
  String get macDmgImportDenied =>
      'O macOS não permitiu ler os dados da versão anterior';

  @override
  String get macDmgImported => 'Dados da versão anterior importados';

  @override
  String get macDmgImportFailed =>
      'Não foi possível ler os dados da versão anterior';

  @override
  String get macDmgTitle => 'Versão DMG';

  @override
  String get showHiddenFiles => 'Mostrar ficheiros ocultos';

  @override
  String get sshKeyAlgorithm => 'Algoritmo';

  @override
  String get sshKeyComment => 'Comentário';

  @override
  String get sshKeyGenerate => 'Gerar par de chaves';

  @override
  String get sshKeyGenerating => 'A gerar…';

  @override
  String sshKeyLockedFmt(String name) {
    return 'A chave privada [$name] não foi desbloqueada.';
  }

  @override
  String get sshKeyPassphraseTip =>
      'Opcional. Uma chave com frase-passe é guardada cifrada e esta é pedida na primeira vez que uma ligação a usa.';

  @override
  String get sshKeyPassphraseWrong => 'Frase-passe incorreta.';

  @override
  String get sshKeyPublicKey => 'Chave pública';

  @override
  String get sshKeyPublicKeyTip =>
      'Acrescente esta linha a ~/.ssh/authorized_keys no servidor.';

  @override
  String get sshKeyRecommended => 'Recomendado';

  @override
  String get rememberKeyPassphrase => 'Lembrar frases-senha das chaves';

  @override
  String get rememberKeyPassphraseTip =>
      'Salva as frases-senha das chaves privadas criptografadas para não precisar digitá-las novamente após reiniciar. Ao desativar, as frases-senha salvas neste dispositivo são removidas.';

  @override
  String sshKeyUnlockTip(String name) {
    return 'Introduza a frase-passe da chave privada [$name].';
  }

  @override
  String get ungrouped => 'Sem grupo';

  @override
  String get containerReclaimable => 'Recuperável';

  @override
  String get unused => 'Não utilizado';

  @override
  String get dangling => 'Sem referência';

  @override
  String get pruneUnusedImages => 'Limpar imagens não utilizadas';

  @override
  String get pruneDanglingImages => 'Limpar imagens sem referência';

  @override
  String get pruneImages => 'Limpar imagens';

  @override
  String get unusedTaggedImages => 'Etiquetadas não utilizadas';

  @override
  String get pruneDanglingImagesTip => 'Remove apenas as imagens pendentes.';

  @override
  String get pruneUnusedImagesTip =>
      'Também remove imagens etiquetadas não utilizadas por nenhum contêiner.';

  @override
  String get includeUnusedVolumesTip =>
      'Também remove volumes não utilizados por nenhum contêiner.';

  @override
  String get pruneCommandPreview => 'Pré-visualização do comando';

  @override
  String get pruneForceSshTip =>
      '-f ignora a confirmação interativa e fica sempre ativado na execução por SSH.';

  @override
  String get pruneVolumes => 'Limpar volumes';

  @override
  String get pruneUnusedData => 'Limpar dados não utilizados';

  @override
  String get pull => 'Puxar';

  @override
  String get invalidHostFormat =>
      'Formato de host inválido. São permitidos apenas caracteres de IPv4, IPv6 e domínio.';

  @override
  String nameAlreadyExistsFmt(String name) {
    return '\"$name\" já existe';
  }

  @override
  String get noJumpServerAvailable => 'Nenhum servidor de salto disponível.';

  @override
  String get keepForeground => 'Por favor, mantenha o app em primeiro plano!';

  @override
  String get keepStatusWhenErr => 'Manter o status anterior do servidor';

  @override
  String get keepStatusWhenErrTip => 'Limitado a erros de execução de scripts';

  @override
  String get keyAuth => 'Autenticação por chave';

  @override
  String get lastFailure => 'Última falha';

  @override
  String get lastSuccess => 'Último sucesso';

  @override
  String get letterCache => 'Entrada normal do teclado';

  @override
  String get letterCacheTip =>
      'Quando ativada, a entrada passa pelo IME normal, o que pode evitar avisos de teclado seguro no terminal em alguns sistemas.';

  @override
  String get linuxShellTip =>
      'Com que shell arranca um terminal. Vazio repõe /bin/sh.';

  @override
  String get linuxDnsTip => 'Servidor DNS. Deixe em branco para usar o padrão.';

  @override
  String get linuxMirrorTip =>
      'Espelho de pacotes da distribuição selecionada. Deixe em branco para usar o padrão.';

  @override
  String linuxMirrorOf(String distro) {
    return 'Espelho do $distro';
  }

  @override
  String madeWithLove(String myGithub) {
    return 'Feito por $myGithub com ❤️';
  }

  @override
  String get maxRetryCount =>
      'Número máximo de tentativas de reconexão ao servidor';

  @override
  String get mirror => 'Espelho';

  @override
  String get needRestart => 'Necessita reiniciar o app';

  @override
  String get newContainer => 'Novo contêiner';

  @override
  String get noConnectionStatsData => 'Não há dados de estatísticas de conexão';

  @override
  String get noPrivateKeyTip =>
      'A chave privada não existe, pode ter sido deletada ou há um erro de configuração.';

  @override
  String get noPromptAgain => 'Não perguntar novamente';

  @override
  String get openLastPath => 'Abrir o último caminho';

  @override
  String get openLastPathTip =>
      'Registros diferentes para servidores diferentes, e registra o caminho ao sair';

  @override
  String get parseContainerStatsTip =>
      'Análise de status do Docker pode ser lenta';

  @override
  String get privateKey => 'Chave privada';

  @override
  String privateKeyNotFoundFmt(String keyId) {
    return 'Chave privada [$keyId] não encontrada.';
  }

  @override
  String get bmcPowerOnAction => 'Ligar';

  @override
  String get bmcShutdown => 'Desligar';

  @override
  String get bmcForceOff => 'Forçar desligamento';

  @override
  String get restart => 'Reiniciar';

  @override
  String get bmcPowerCycle => 'Ciclo de energia';

  @override
  String bmcPowerConfirm(String server, String resetType) {
    return 'Enviar isto para $server? Será pedido \"$resetType\" ao serviço';
  }

  @override
  String get bmcPowerDone => 'O estado de energia mudou';

  @override
  String get bmcPowerAccepted =>
      'Aceite, mas o estado de energia não mudou. Uma operação suave depende do sistema operativo';

  @override
  String get bmcPowerUnsupported =>
      'Este serviço não oferece suporte a esse tipo de operação.';

  @override
  String get bmcUnauthorized => 'O BMC recusou a conta';

  @override
  String get bmcAccountMissing => 'Nenhuma conta definida para este BMC';

  @override
  String get bmcPowerOn => 'Ligado';

  @override
  String get bmcPowerOff => 'Desligado';

  @override
  String get bmcCertRejected =>
      'Certificado recusado — verifique-o nas definições do servidor';

  @override
  String get bmcNotAService => 'Não há serviço Redfish neste endereço';

  @override
  String get bmcNoSystem => 'O serviço não informou nenhum sistema.';

  @override
  String get bmcSensorsTruncated => 'Só são mostrados os primeiros sensores';

  @override
  String get bmcMultipleSystems => 'Apenas o primeiro sistema é mostrado';

  @override
  String get bmcTip =>
      'O BMC é um computador à parte na placa principal, alcançável quando o sistema operativo do anfitrião não está. Configurado aqui, reporta o estado de energia e os sensores de hardware enquanto o servidor está desligado ou bloqueado. Requer Redfish, presente na maioria do hardware empresarial desde cerca de 2016.';

  @override
  String get bmcCert => 'Certificado';

  @override
  String get bmcCertPinned => 'Verificado e fixado';

  @override
  String get bmcCertUnreviewed =>
      'Ainda não revisto — toque para ver o certificado';

  @override
  String get bmcCertExpired => 'Expirado.';

  @override
  String get bmcAddrInvalid =>
      'O endereço do BMC tem de ser um URL, p. ex. https://10.0.0.9';

  @override
  String privateKeyFileUnreadable(String path, String reason) {
    return 'Não foi possível ler o arquivo de chave privada $path: $reason';
  }

  @override
  String get pushToken => 'Token de notificação push';

  @override
  String get liveActivity => 'Atividade ao vivo';

  @override
  String get liveActivityTip =>
      'Mostra sessões do terminal na Tela Bloqueada e na Dynamic Island. O nome do servidor e o estado da conexão ficam visíveis sem desbloquear o dispositivo.';

  @override
  String get liveActivitySystemDisabled =>
      'O iOS não está permitindo. Os controles estão em Ajustes › ServerBox › Atividades ao Vivo e Ajustes › Face ID e Código › Atividades ao Vivo.';

  @override
  String get proxyCommandNeedsLinux =>
      'O ProxyCommand é executado no ambiente Linux deste dispositivo. Instale primeiro um sistema Linux.';

  @override
  String get pvePasswordRequired =>
      'A senha do PVE é obrigatória. Defina-a nas configurações do servidor.';

  @override
  String get pveOtpRequired =>
      'A autenticação em duas etapas está ativa neste servidor PVE. Informe o código OTP.';

  @override
  String get pveOtpCodeRequired => 'O código OTP é obrigatório.';

  @override
  String get pveOtpVerificationFailed =>
      'Falha na verificação do OTP. Tente novamente com um código novo.';

  @override
  String get pveOtpTitle => 'Verificação OTP';

  @override
  String get pveOtpLabel => 'Código OTP';

  @override
  String get pveInvalidResponseBody =>
      'O login do PVE retornou um corpo de resposta inválido.';

  @override
  String get pveInvalidResponseData =>
      'A resposta de login do PVE não contém um campo data válido.';

  @override
  String get pveMissingAuthTicket =>
      'O login do PVE funcionou, mas nenhum ticket de autenticação foi retornado.';

  @override
  String get pveLoadingConnect => 'Conectando...';

  @override
  String get pvePassword => 'Senha do PVE';

  @override
  String get pvePasswordHint =>
      'Também é necessário ao usar autenticação por chave SSH.';

  @override
  String get read => 'Ler';

  @override
  String get recentConnections => 'Conexões recentes';

  @override
  String get rememberPwdInMem => 'Lembrar senha na memória';

  @override
  String get rememberPwdInMemTip =>
      'Esta senha é necessária para gerenciar contêineres, suspender e realizar operações semelhantes.';

  @override
  String get remotePath => 'Caminho remoto';

  @override
  String rootfsUpdateTip(
    String distro,
    String installed,
    String latest,
    String pm,
  ) {
    return '$distro $installed está instalado e pode ser atualizado para $latest. A atualização baixa e substitui o contêiner inteiro, apagando os dados de $pm.';
  }

  @override
  String linuxSystemInUse(String name) {
    return 'Feche os terminais em $name antes de o eliminar';
  }

  @override
  String get rootfsSubtitle => 'Um espaço de usuário Linux neste dispositivo';

  @override
  String rootfsInstallTip(String distro, String version, int size) {
    return 'Descarrega $distro $version (cerca de $size MB) e extrai neste dispositivo.';
  }

  @override
  String get sameIdServerExist => 'Já existe um servidor com o mesmo ID.';

  @override
  String get second => 'Segundo';

  @override
  String get serverFilesUnavailableTip =>
      'Conecte-se a este servidor por SSH ou instale o Monitor e ative a API de arquivos.';

  @override
  String get back => 'Voltar';

  @override
  String get history => 'Histórico';

  @override
  String get homeDir => 'Pasta pessoal';

  @override
  String selected(int count) {
    return '$count selecionados';
  }

  @override
  String get sendTo => 'Enviar para…';

  @override
  String get serverFuncBtns => 'Botões de função do servidor';

  @override
  String get serverOrder => 'Ordem do servidor';

  @override
  String get serverOverview => 'Visão geral dos servidores';

  @override
  String get serverOverviewTip =>
      'Mostra o resumo no topo da lista de servidores e a barra de servidores acima de um servidor aberto';

  @override
  String get serverTabEmpty => 'Ainda não há servidores';

  @override
  String get serverTabConnBadge =>
      'Número de conexões exibido na aba do servidor';

  @override
  String get serverTabConnBadgeTip =>
      'Quantidade de servidores conectados, por exemplo, 2/4.';

  @override
  String get serverTabRequired => 'A aba do servidor não pode ser removida';

  @override
  String get shareCodeHint =>
      'Informe estes dígitos separadamente ao destinatário. Eles não estão incluídos no código QR.';

  @override
  String get shareCodePrompt => 'Código de 6 dígitos';

  @override
  String get shareCodeTitle => 'Código de uso único';

  @override
  String get shareExpired => 'Este compartilhamento expirou. Solicite um novo.';

  @override
  String get shareImportFile => 'De um arquivo compartilhado';

  @override
  String get shareImportTitle => 'Importar servidor compartilhado';

  @override
  String get shareIncludesKey => 'O compartilhamento inclui a chave privada.';

  @override
  String get shareOmittedBmc =>
      'As credenciais do BMC. O endereço está incluído, mas as credenciais não.';

  @override
  String get shareOmittedJump =>
      'O servidor de salto, pois ele está salvo como outro servidor neste dispositivo.';

  @override
  String get shareOmittedKeyPath =>
      'O arquivo de chave, pois o caminho só é válido neste dispositivo.';

  @override
  String get shareOmittedMissingKey =>
      'A chave privada, pois ela não está no armazenamento de chaves deste dispositivo.';

  @override
  String get shareOmittedTip =>
      'Não incluído; o destinatário precisa configurar:';

  @override
  String get sharePassphraseTip =>
      'Esta senha criptografa o arquivo. O destinatário precisa dela para importar o servidor, e ela não pode ser recuperada.';

  @override
  String shareQrTip(int minutes) {
    return 'Os dados de conexão deste código QR estão criptografados. O compartilhamento expira em $minutes minutos.';
  }

  @override
  String get shareScanQr => 'Ler um código QR';

  @override
  String shareServerExists(String name) {
    return '“$name” já usa este endereço neste dispositivo. Importar mesmo assim?';
  }

  @override
  String get shareTooBigForQr =>
      'Grande demais para um código QR. Compartilhe como arquivo.';

  @override
  String get shareTooNew =>
      'Este compartilhamento foi criado com uma versão mais recente do ServerBox. Atualize o aplicativo para abri-lo.';

  @override
  String get shareUnreadable =>
      'Os dados compartilhados não são válidos para o ServerBox.';

  @override
  String get shareVia => 'Compartilhar via';

  @override
  String get sftpDlPrepare => 'Preparando para conectar ao servidor...';

  @override
  String get sftpEditorTip =>
      'Deixe em branco para usar o editor integrado do app. Você também pode indicar um editor, como `vim` (recomendamos configurá-lo pela variável de ambiente `EDITOR`).';

  @override
  String get sftpRmrDirSummary => 'Usar `rm -r` em SFTP para excluir pastas';

  @override
  String get sftpSSHConnected => 'SFTP conectado...';

  @override
  String get sftpShowFoldersFirst => 'Mostrar pastas primeiro';

  @override
  String get sftpUnavailableUseScp =>
      'Se este host não tiver subsistema SFTP, como acontece em muitos dispositivos embarcados, mude a transferência de ficheiros para SCP nas definições do servidor.';

  @override
  String get sshFileTransportTip =>
      'SFTP serve para qualquer equipamento atual. Escolhe SCP para um host antigo ou embarcado cujo servidor SSH não tem subsistema SFTP: precisa do comando `scp` e de uma shell que tenha também os utilitários de ficheiros habituais (`find`, `stat`, `mv`, `chmod`).';

  @override
  String get specifyDev => 'Especificar dispositivo';

  @override
  String get specifyDevTip =>
      'O tráfego de rede conta todos os dispositivos; indique um aqui';

  @override
  String get tempIsCelsiusTip =>
      'Quando ativado, as temperaturas são lidas em graus Celsius, em vez de milésimos de grau. Ative somente se a temperatura estiver incorreta (por exemplo, 0,1 °C quando deveria ser 58 °C).';

  @override
  String get diskCountsNetwork =>
      'Contar sistemas de arquivos de rede no total';

  @override
  String get diskCountsNetworkTip =>
      'Montagens de rede como NFS e SMB sempre aparecem na lista. O armazenamento pertence a outra máquina e não entra no total de discos por padrão. Esta opção só se aplica quando o estado é coletado por SSH; pelo Monitor, vale a configuração do próprio Monitor.';

  @override
  String get diskCountsNetworkAgentTip =>
      'Montagens de rede como NFS e SMB sempre aparecem na lista. O armazenamento pertence a outra máquina e não entra no total de discos por padrão — é esse o total que o Monitor guarda no histórico e usa para os alertas de disco.';

  @override
  String spentTime(String time) {
    return 'Tempo gasto: $time';
  }

  @override
  String get sshConfigFound => 'Configuração SSH encontrada no sistema.';

  @override
  String get sshConfigImport => 'Importar Configuração SSH';

  @override
  String get sshConfigImportPermission =>
      'Permitir que o app leia ~/.ssh/config e importe automaticamente as configurações de servidor?';

  @override
  String get sshConfigImportTip =>
      'Sugestão para ler ~/.ssh/config na criação do primeiro servidor';

  @override
  String sshHostKeyChangedDesc(String serverName) {
    return 'A chave de host SSH de $serverName mudou. Continue somente se você confiar neste servidor.';
  }

  @override
  String get sshHostKeyType => 'Tipo de chave de host SSH';

  @override
  String get sshKnownHostKeys => 'Anfitriões conhecidos';

  @override
  String get sshKnownHostKeysTip => 'As chaves de host que esta app aceitou';

  @override
  String sshHostKeyNewDesc(String serverName) {
    return 'Uma nova chave de host SSH foi recebida de $serverName. Confira a fingerprint antes de confiar nela.';
  }

  @override
  String sshHostKeyStoredFingerprint(String fingerprint) {
    return 'Impressão digital armazenada: $fingerprint';
  }

  @override
  String get sshVerificationCode => 'Código de verificação';

  @override
  String get sshConfigManualSelect =>
      'Gostaria de selecionar manualmente o arquivo de configuração SSH?';

  @override
  String get sshConfigPermissionDenied =>
      'Não é possível acessar o arquivo de configuração SSH devido às permissões do macOS.';

  @override
  String get sshTermHelp =>
      'Quando o terminal é rolável, arrastar horizontalmente pode selecionar texto. Clicar no botão do teclado ativa/desativa o teclado. O ícone de arquivo abre o SFTP do caminho atual. O botão da área de transferência copia o conteúdo quando o texto é selecionado e cola o conteúdo da área de transferência no terminal quando nenhum texto é selecionado e há conteúdo na área de transferência. O ícone de código cola trechos de código no terminal e os executa.';

  @override
  String get sshVirtualKeyAutoOff =>
      'Desativação automática das teclas virtuais';

  @override
  String get supportFmtArgs => 'Suporta os seguintes argumentos formatados:';

  @override
  String get suspendTip =>
      'O recurso suspend requer privilégios de root e systemd.';

  @override
  String switchTo(String val) {
    return 'Mudar para $val';
  }

  @override
  String get syncedData => 'Dados sincronizados';

  @override
  String get syncSecrets => 'Senhas sudo e chaves de API';

  @override
  String get keyPassphrases => 'Frases-senha das chaves';

  @override
  String get syncFiles => 'Fontes, imagens e skills';

  @override
  String get syncRemoteTooNew =>
      'Os dados sincronizados foram criados por uma versão mais recente do ServerBox. Atualize o aplicativo para continuar sincronizando.';

  @override
  String get syncPasswordMismatch =>
      'Os dados sincronizados estão criptografados com outra senha de backup. Insira a senha de backup usada nos seus outros dispositivos.';

  @override
  String get syncUnreachable =>
      'Não foi possível conectar ao serviço de sincronização. Verifique sua conexão de rede e tente novamente.';

  @override
  String get termFontSizeTip =>
      'Esta configuração afetará o tamanho do terminal (largura e altura). Você pode dar zoom na página do terminal para ajustar o tamanho da fonte da sessão atual.';

  @override
  String get textScalerTip =>
      '1.0 => 100% (tamanho original), afeta apenas algumas fontes na página do servidor, não é recomendado alterar.';

  @override
  String get times => 'Vezes';

  @override
  String get trySudo => 'Tentar usar sudo';

  @override
  String get sudoPromptNotFound =>
      'Nenhuma solicitação de senha sudo está ativa.';

  @override
  String get updateServerStatusInterval =>
      'Intervalo de atualização do estado do servidor';

  @override
  String get useNoPwd => 'Não usar senha';

  @override
  String get usePodmanByDefault => 'Usar Podman por padrão';

  @override
  String get priority => 'Prioridade';

  @override
  String get used => 'Usado';

  @override
  String get viewDetails => 'Ver detalhes';

  @override
  String get virtKeyHelpIME => 'Ligar/desligar o teclado';

  @override
  String get virtKeyHelpSFTP => 'Abre o caminho atual em SFTP.';

  @override
  String get virtKeyHelpSnippet =>
      'Escolha um trecho e execute-o neste terminal.';

  @override
  String get virtKeyHelpTmux => 'Alterne entre sessões e janelas do tmux.';

  @override
  String get virtKeyIntroActions => 'Atalhos';

  @override
  String get virtKeyIntroActionsTip =>
      'Estas teclas não escrevem, abrem algo. Mantenha uma pressionada para ler o que ela faz.';

  @override
  String get virtKeyIntroCustomizeTip =>
      'Nas configurações do terminal você pode reordená-las, ativar outras (arquivos, sudo, F1–F12…) ou ocultar as que nunca usa.';

  @override
  String get virtKeyIntroModifiers => 'Modificadores';

  @override
  String get virtKeyIntroModifiersTip =>
      'Toque em uma para ativá-la e depois em uma letra do teclado. Vale só para essa tecla.';

  @override
  String get virtKeyIntroNav => 'Navegação';

  @override
  String get virtKeyIntroNavTip =>
      'Estas teclas movem o cursor. Mantenha uma seta pressionada para repeti-la.';

  @override
  String get virtKeyIntroSelect =>
      'Enquanto o terminal tiver algo a rolar, arraste na horizontal para selecionar texto.';

  @override
  String get virtKeyRows => 'Linhas exibidas de uma vez';

  @override
  String get virtKeyRowsTip =>
      'O restante fica em uma página própria, deslizada para o lado.';

  @override
  String get waitConnection => 'Por favor, aguarde a conexão ser estabelecida';

  @override
  String get wakeLock => 'Manter acordado';

  @override
  String get watchNotPaired => 'Não há Apple Watch pareado';

  @override
  String get webdavSettingEmpty => 'Configurações de Webdav estão vazias';

  @override
  String get whenOpenApp => 'Ao abrir o app';

  @override
  String get wolTip =>
      'Após configurar o WOL (Wake-on-LAN), um pedido de WOL é enviado cada vez que o servidor é conectado.';

  @override
  String get write => 'Escrita';

  @override
  String get writeScriptFailTip =>
      'Falha ao escrever no script, possivelmente devido à falta de permissões ou o diretório não existe.';

  @override
  String get sshPasswordChangeRequiredTip =>
      'A senha expirou. Abra o terminal para alterá-la e depois atualize a senha salva.';

  @override
  String get writeScriptTip =>
      'Apenas para servidores conectados via SSH: após conectar, um script será escrito em `~/.config/server_box` \n | `/tmp/server_box` para monitorar o status do sistema. Você pode revisar o conteúdo do script.';

  @override
  String get menuGitHubRepository => 'Repositório no GitHub';

  @override
  String get podmanDockerEmulationDetected =>
      'Emulação Podman Docker detectada. Por favor, alterne para Podman nas configurações.';

  @override
  String get betaTip =>
      'Este recurso ainda está em beta. O funcionamento não é garantido.';

  @override
  String get portForward_startPrompt =>
      'Adicione uma regra de encaminhamento de porta para começar';

  @override
  String get portForward_localHost => 'Host local';

  @override
  String get portForward_localPort => 'Porta local';

  @override
  String get portForward_remoteHost => 'Host remoto';

  @override
  String get portForward_remotePort => 'Porta remota';

  @override
  String portForward_deleteConfirmFmt(String name) {
    return 'Excluir $name?';
  }

  @override
  String get sponsor => 'Patrocinador';

  @override
  String get sortByJoinTime => 'Por data de adição';

  @override
  String get tmuxAutoAttach => 'Anexar ao tmux automaticamente';

  @override
  String get tmuxAuto => 'tmux automático';

  @override
  String get tmuxAutoTip =>
      'Iniciar ou anexar o tmux automaticamente ao conectar por SSH';

  @override
  String get tmuxSessionSelector => 'Seletor de sessão';

  @override
  String get tmuxSessionSelectorTip =>
      'Mostrar o seletor de sessão ao conectar';

  @override
  String get tmuxDefaultSessionName => 'Nome de sessão padrão';

  @override
  String get tmuxSessionName => 'Nome da sessão';

  @override
  String get tmuxNewSession => 'Nova sessão';

  @override
  String get tmuxNewWindow => 'Nova janela';

  @override
  String get tmuxNoWindowsFound => 'Nenhuma janela encontrada';

  @override
  String tmuxWindowCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count janelas',
      one: '1 janela',
    );
    return '$_temp0';
  }

  @override
  String get tmuxAttached => 'Anexada';

  @override
  String get tmuxSkip => 'Pular';

  @override
  String get tmuxNotAvailable => 'o tmux não está disponível';

  @override
  String containerSegmentsMismatch(int count) {
    return 'Número inesperado de segmentos na resposta do contêiner: $count';
  }

  @override
  String get containerOperationInProgress =>
      'Outra operação de contêiner já está em andamento';

  @override
  String processCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count processos',
      one: '1 processo',
    );
    return '$_temp0';
  }

  @override
  String get processParseUnsupportedOutput =>
      'O formato da lista de processos não é compatível.';

  @override
  String get processParseInvalidRows =>
      'Não foi possível ler algumas entradas de processos.';

  @override
  String get processParseInvalidWindowsJson =>
      'Não foi possível ler a resposta de processos do Windows.';

  @override
  String get processParseInvalidWindowsRows =>
      'Não foi possível ler algumas entradas de processos do Windows.';

  @override
  String get processKillTargetChanged =>
      'O processo foi alterado ou terminou. Atualize a lista e tente novamente.';

  @override
  String get processSearchHint => 'Nome, usuário ou PID';

  @override
  String processShowKernelThreads(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Mostrar $count threads do kernel',
      one: 'Mostrar 1 thread do kernel',
    );
    return '$_temp0';
  }

  @override
  String get processForceKill => 'Encerrar à força';

  @override
  String get processStarted => 'Iniciado';

  @override
  String get processThreads => 'Threads';

  @override
  String get watchServers => 'Servidores no relógio';

  @override
  String get watchServersTip =>
      'O relógio consulta o Monitor sozinho, por isso só se podem escolher servidores com o Monitor.';

  @override
  String get watchNoMonitorServer =>
      'Nenhum servidor está configurado com o Monitor.';

  @override
  String get legacyStatusGoneTitle => 'As URLs de estado deixaram de funcionar';

  @override
  String get legacyStatusGoneBody =>
      'A app do relógio e os widgets liam um endereço `/status` escrito à mão. Esse endpoint foi removido: só conseguia devolver valores atuais como texto, e por isso nunca puderam mostrar um gráfico.\n\nAgora leem a API autenticada do Monitor, desenham tendências e mantêm-se sincronizados com a app sozinhos. Configure o servidor uma vez na app e cada relógio e widget passa a usá-lo.';

  @override
  String get services => 'Serviços';

  @override
  String get status => 'Estado';

  @override
  String get enable => 'Ativar';

  @override
  String get disable => 'Desativar';

  @override
  String get starting => 'A iniciar';

  @override
  String get stopping => 'A parar';

  @override
  String get serviceManagerUnsupported => 'Gestor de serviços não suportado';

  @override
  String get serviceManagerUnsupportedTip =>
      'Este servidor usa um gestor que o ServerBox ainda não suporta. systemd, procd e OpenRC são suportados.';

  @override
  String serviceManagerFmt(String manager) {
    return 'Gerido por $manager';
  }

  @override
  String get serviceListFailed => 'Não foi possível listar os serviços';

  @override
  String get serviceDetailsUnavailable =>
      'Alguns detalhes dos serviços não estão disponíveis';

  @override
  String get serviceDetailsUnavailableTip =>
      'A lista pode ser usada, mas o gestor não devolveu todas as informações de estado ou arranque.';

  @override
  String get systemdUserScopeMissing => 'As units de usuário não são listadas';

  @override
  String get systemdUserScopeMissingTip =>
      'Esta conta não tem barramento de sessão de usuário no servidor, então apenas as units do sistema são exibidas.';

  @override
  String get serviceSearchHint => 'Nome da unidade';

  @override
  String get serviceNeedsAttention => 'Requer atenção';

  @override
  String serviceOtherUnits(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count outras unidades',
      one: '1 outra unidade',
    );
    return '$_temp0';
  }

  @override
  String get serviceUnit => 'Unidade';

  @override
  String get serviceUnitType => 'Tipo';

  @override
  String get serviceScope => 'Escopo';

  @override
  String get serviceStartup => 'Inicialização';

  @override
  String serviceUpFor(String duration) {
    return 'Em execução há $duration';
  }

  @override
  String serviceDownFor(String duration) {
    return 'Parado há $duration';
  }

  @override
  String serviceNextIn(String duration) {
    return 'Próxima execução em $duration';
  }

  @override
  String serviceStoppedAgo(String duration) {
    return 'Parado há $duration';
  }

  @override
  String serviceExitStatus(int code) {
    return 'status de saída $code';
  }

  @override
  String get serviceFullJournal => 'Journal completo';

  @override
  String get serviceUnitFile => 'Arquivo da unidade';

  @override
  String serviceJournalRecent(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Últimas $count linhas',
      one: 'Última linha',
    );
    return '$_temp0';
  }

  @override
  String get serviceJournalUnreadable => 'Esta conta não pode ler o journal';

  @override
  String get serverUnreachable =>
      'Não foi possível executar um comando neste servidor';

  @override
  String get containerNoRuntime => 'Nenhum runtime de contêiner aqui';

  @override
  String get containerNoRuntimeTip =>
      'Nem `docker` nem `podman` responderam nesta máquina. Se um deles estiver instalado para outra conta, ative \"Tentar usar sudo\" nas configurações.';

  @override
  String get containerUnreadable =>
      'O runtime de contêiner respondeu em um formato inesperado';

  @override
  String get power => 'Energia';

  @override
  String get fan => 'Ventoinha';

  @override
  String get clockSpeed => 'Frequência';

  @override
  String get vendor => 'Fabricante';

  @override
  String get continueInTerminal => 'Continuar no terminal';

  @override
  String get askAiRiskUnknown => 'Não classificado';

  @override
  String get agentLocalExec => 'Executar comandos neste dispositivo';

  @override
  String get agentLocalExecTip =>
      'Permite que o Agent trabalhe na máquina que executa o ServerBox. Seus comandos seguem o modo de permissão';

  @override
  String get agentLocalExecRootfsTip =>
      'Deixa o Agent trabalhar localmente, limitado ao contentor Linux que o ServerBox instalou';

  @override
  String get agentRedact => 'Ocultar segredos antes de enviar';

  @override
  String macDmgImportedPartly(String path) {
    return 'Os dados da versão instalada anteriormente foram importados. Os ficheiros transferidos ficaram em $path.';
  }

  @override
  String get bmcAccount => 'Conta';

  @override
  String get bmcAccountUnset =>
      'Nenhuma selecionada — toque para escolher ou criar uma';

  @override
  String bmcAccountShared(int count) {
    return 'Usada por $count servidores';
  }

  @override
  String get bmcAccounts => 'Contas de BMC';

  @override
  String get bmcAccountSharedTip => 'Editá-la muda o que todos eles usam.';

  @override
  String bmcAccountInUse(int count) {
    return '$count servidores a usam. Mantêm o endereço e perdem a conta.';
  }

  @override
  String get bmcStaleWrite =>
      'O BMC mudou durante a gravação. Tente novamente.';

  @override
  String get bmcWriteInProgress => 'Outra gravação BMC já está em andamento.';

  @override
  String get privacyBlur => 'Privacidade em segundo plano';

  @override
  String get privacyBlurTip => 'Ocultar o conteúdo do app no alternador';

  @override
  String get floatReturnToTab => 'Voltar para a aba';

  @override
  String get termInFloatWindow => 'Este terminal está na janela flutuante';

  @override
  String get globeEnabledTip =>
      'Desenhar os servidores num globo, onde estão os seus endereços. Desligado remove o botão e para todas as pesquisas.';

  @override
  String get geoShardsConsentAttribution =>
      'Geolocalização de IP por [DB-IP](https://db-ip.com), CC BY 4.0.';

  @override
  String get geoMissPrivate => 'Endereço privado';

  @override
  String get geoMissNoData => 'Sem dados de localização';

  @override
  String get globeGuide =>
      'Toque aqui para ver os servidores num globo, onde ficam os seus endereços.';

  @override
  String get publicIp => 'IP público';

  @override
  String get geoData => 'Dados ao nível da cidade';

  @override
  String get geoDataTip =>
      'Após o download, todas as consultas de localização usam os dados armazenados neste dispositivo. Nenhum endereço de servidor ou atividade de consulta é enviado ao serviço de download.';

  @override
  String get geoDataMissing => 'Não transferidos';

  @override
  String get geoDataUnreachable => 'Não foi possível obter os dados.';

  @override
  String get geoDataRemoveFailed => 'Não foi possível excluir os dados.';

  @override
  String geoDataCurrent(String month) {
    return '$month já está instalado.';
  }

  @override
  String geoDataConsent(String download, String disk) {
    return '**Download: $download · Armazenamento no dispositivo: $disk.** O conjunto de dados completo fica armazenado neste dispositivo e todas as consultas de localização posteriores são feitas localmente. Nenhum endereço de servidor ou atividade de consulta é enviado ao serviço de download.\n\nAtualizado mensalmente. Uma versão mais recente substitui os dados instalados sem manter uma cópia adicional. Você pode excluí-los a qualquer momento.';
  }

  @override
  String get benchmark => 'Teste de desempenho';

  @override
  String get benchmarkNoRuns => 'Ainda não há testes de desempenho.';

  @override
  String get benchmarkRunning => 'Teste de desempenho em andamento';

  @override
  String get benchmarkStartFailed =>
      'Não foi possível iniciar o teste de desempenho';

  @override
  String get benchmarkCancelConfirm =>
      'Interromper este teste? Todas as medições feitas até agora serão perdidas.';

  @override
  String get benchmarkDeleteConfirm => 'Excluir o resultado deste teste?';

  @override
  String get benchmarkNothingSelected =>
      'Todas as etapas estão desativadas. Apenas as informações do sistema serão coletadas, o que leva alguns segundos.';

  @override
  String get benchmarkDiskTip =>
      'fio com quatro tamanhos de bloco; cerca de 3 minutos. Grava um arquivo de teste de 2 GB no diretório de trabalho e requer esse espaço livre.';

  @override
  String get benchmarkNetworkTip =>
      'iperf3 com servidores públicos; cerca de 4 minutos.';

  @override
  String get benchmarkReducedNetwork => 'Menos locais';

  @override
  String benchmarkReducedNetworkTip(String full, String reduced) {
    return 'Três locais em vez de sete. O tráfego estimado cai de $full para $reduced.';
  }

  @override
  String get benchmarkCpuTip =>
      'Baixa o Geekbench, um programa proprietário, e publica o resultado em uma página pública no geekbench.com, incluindo modelo da CPU, número de núcleos e memória.';

  @override
  String get benchmarkIpInfoTip =>
      'Envia o endereço público deste servidor ao ip-api.com por HTTP sem criptografia.';

  @override
  String get benchmarkIpInfo => 'Consultar proprietário do IP';

  @override
  String get benchmarkPreferBin => 'Baixar fio e iperf3';

  @override
  String get benchmarkPreferBinTip =>
      'Baixa os programas do GitHub em vez de usar os pacotes do host. Ative somente se nenhum dos dois estiver instalado no host.';

  @override
  String get benchmarkWorkDir => 'Diretório de trabalho';

  @override
  String get benchmarkWorkDirTip =>
      'Determina qual sistema de arquivos será medido pelo teste de disco. Se ficar vazio, usa o diretório inicial da conta de login.';

  @override
  String get benchmarkAdvanced => 'Avançado';

  @override
  String get benchmarkCompare => 'Comparar';

  @override
  String get benchmarkRerun => 'Executar novamente';

  @override
  String get benchmarkThroughput => 'Taxa de transferência';

  @override
  String get benchmarkBlockSize => 'Bloco';

  @override
  String get benchmarkPeakDisk => 'Pico de disco';

  @override
  String get benchmarkBestDown => 'Melhor download';

  @override
  String get benchmarkPublicBadge => 'Público em geekbench.com';

  @override
  String get benchmarkPlainHttpBadge => 'HTTP sem criptografia';

  @override
  String get benchmarkPublic => 'Público';

  @override
  String get benchmarkCopySummary => 'Resumo em Markdown';

  @override
  String get benchmarkCopyJson => 'JSON bruto';

  @override
  String get benchmarkFilterIssues => 'Problemas';

  @override
  String get benchmarkPickCompare => 'Escolher execução para comparar';

  @override
  String get benchmarkNoComparable =>
      'São necessárias pelo menos duas execuções concluídas para comparar.';

  @override
  String benchmarkEstimatedTime(int minutes) {
    return 'Cerca de $minutes min';
  }

  @override
  String benchmarkEstimatedTraffic(String size) {
    return 'Cerca de $size de tráfego';
  }

  @override
  String get benchmarkPhaseSystem => 'Lendo informações do sistema';

  @override
  String get benchmarkPhaseDisk => 'Testando o disco';

  @override
  String get benchmarkPhaseNetwork => 'Testando a rede';

  @override
  String get benchmarkPhaseCpu => 'Testando a CPU';

  @override
  String get benchmarkPhaseDone => 'Finalizando';

  @override
  String get benchmarkResultUnreadable =>
      'Não foi possível ler este resultado como JSON. O texto original está abaixo.';

  @override
  String get benchmarkViewOnGeekbench => 'Ver no Geekbench';

  @override
  String get benchmarkSingleCore => 'Núcleo único';

  @override
  String get benchmarkMultiCore => 'Vários núcleos';

  @override
  String get benchmarkIops => 'IOPS';

  @override
  String get benchmarkSend => 'Upload';

  @override
  String get benchmarkRecv => 'Download';

  @override
  String get benchmarkLatency => 'Latência';

  @override
  String get benchmarkVirt => 'Virtualização';

  @override
  String get benchmarkRawLog => 'Log de execução';

  @override
  String benchmarkUpstream(String version) {
    return 'Desenvolvido com Yet Another Bench Script ($version)';
  }

  @override
  String get benchmarkPhaseStarting => 'Iniciando';

  @override
  String get benchmarkNoOutputYet =>
      'Ainda não há saída. Antes de exibir a primeira linha, o YABS verifica se google.com e icanhazip.com estão acessíveis. Em redes que bloqueiam qualquer um desses sites, isso pode levar vários minutos.';

  @override
  String get tagsEmptyTip =>
      'Ainda não há tags. Adicione uma ao editar um servidor, e ela aparecerá aqui.';

  @override
  String get benchmarkNoServers =>
      'Adicione um servidor primeiro e volte depois para executar o benchmark.';

  @override
  String get schemaTooNewTitle => 'Estes dados são mais recentes que o app';

  @override
  String schemaTooNewBody(int stored, int supported) {
    return 'Eles foram gravados por uma versão mais recente do ServerBox (armazenamento v$stored); esta versão lê até v$supported. Nada foi alterado.';
  }

  @override
  String get schemaTooNewReinstall =>
      'Reinstale a versão mais recente para abrir tudo como antes.';

  @override
  String get schemaTooNewPwdRepeat => 'Repita a senha';

  @override
  String get schemaTooNewPwdMismatch => 'As senhas não coincidem';

  @override
  String get schemaTooNewWipe => 'Excluir todos os dados';

  @override
  String get schemaTooNewWipeConfirm =>
      'Todos os servidores, chaves, snippets e configurações deste dispositivo serão excluídos, sem possibilidade de desfazer. Um backup exportado aqui seria a única cópia restante.';

  @override
  String get schemaTooNewWipeDone =>
      'Dados excluídos. Abra o app novamente para começar do zero.';

  @override
  String get schemaTooNewWipeFailed =>
      'Não foi possível excluir alguns dados, e esta versão ainda não consegue abrir o que restou. Reinstale a versão mais recente para acessá-los.';

  @override
  String get systemUsers => 'Usuários';

  @override
  String get userManagerLinuxOnly =>
      'No momento, o gerenciamento de usuários do sistema é compatível apenas com servidores Linux.';

  @override
  String get userRegularAccount => 'Comum';

  @override
  String get userCurrentAccount => 'Conta atual';

  @override
  String get userSystemAccount => 'Conta do sistema';

  @override
  String get userUid => 'UID';

  @override
  String get userLoginStatus => 'Estado';

  @override
  String get userLoginEnabled => 'Login ativado';

  @override
  String get userDetailAccount => 'Conta';

  @override
  String get userDetailSecurity => 'Segurança';

  @override
  String get userSshKeys => 'Chaves SSH';

  @override
  String get userExpires => 'Expira';

  @override
  String get userNever => 'Nunca';

  @override
  String get userPasswordSet => 'Definida';

  @override
  String get userPasswordLocked => 'Bloqueada';

  @override
  String get userPasswordNone => 'Nenhuma';

  @override
  String get userSuperuser => 'Superusuário';

  @override
  String get userOpenShell => 'Abrir shell';

  @override
  String get userRootChangesWarning =>
      'As alterações no root entram em vigor imediatamente em todas as sessões.';

  @override
  String get userComment => 'Comentário';

  @override
  String get userPrimaryGroup => 'Grupo principal';

  @override
  String get userSupplementaryGroups => 'Grupos suplementares';

  @override
  String get userLoginShell => 'Shell de login';

  @override
  String get userCreateHome => 'Criar diretório home';

  @override
  String get userMoveHome =>
      'Mover o diretório home existente quando o caminho mudar';

  @override
  String get userRemoveHome => 'Remover o diretório home';

  @override
  String get userPasswordCreateTip =>
      'Deixe a senha vazia para criar uma conta com login por senha bloqueado.';

  @override
  String get userPasswordEditTip =>
      'Deixe a senha vazia para manter a senha atual.';

  @override
  String funcUnavailableFmt(String func) {
    return '$func não está disponível pela conexão deste servidor.';
  }

  @override
  String get rangeLive => 'Ao vivo';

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
      'Apenas o Monitor guarda histórico. Esta conexão mantém o que a app viu desde que se conectou.';

  @override
  String get noHistoryYet => 'Nada medido ainda';

  @override
  String get noData => 'sem dados';

  @override
  String get from => 'De';

  @override
  String get to => 'Até';

  @override
  String get beyondRetention =>
      'Fora do período de dados mantidos por este Monitor';

  @override
  String agentRetentionFmt(String kept) {
    return 'O Monitor mantém $kept';
  }

  @override
  String get agentServerTools => 'Ferramentas de servidor';

  @override
  String get agentServerToolsTip =>
      'Execute comandos no servidor, leia e grave arquivos, conecte-se a outros hosts por SSH e use os recursos do ServerBox.';

  @override
  String get agentTerminalTools => 'Terminal';

  @override
  String get agentTerminalToolsTip =>
      'Leia o conteúdo exibido no terminal e execute comandos no servidor correspondente.';

  @override
  String get agentToolTerminalScreen => 'Ler a tela';

  @override
  String get agentProviders => 'Provedores';

  @override
  String get agentProvidersTip =>
      'Chaves de API, modelos e o modelo de um chat novo';

  @override
  String get agentToolsTip => 'O que o Agent pode usar e seus servidores MCP';

  @override
  String get agentSnippetToolsTip =>
      'Liste, adicione, edite e remova snippets.';

  @override
  String get agentVirtToolsTip =>
      'Ler as VMs e contêineres carregados pela aba Virtualização.';

  @override
  String get agentBenchmarkToolsTip =>
      'Ler resultados de benchmark e, com sua aprovação, executar ou parar um.';

  @override
  String get agentRemoteDesktopToolsTip =>
      'Listar perfis de área de trabalho remota e, com sua aprovação, conectar ou desconectar.';

  @override
  String get agentSkills => 'Competências';

  @override
  String get agentSkillsTip =>
      'Instruções para tarefas específicas, instaladas do GitHub ou de um link';

  @override
  String get agentPermissions => 'Permissões';

  @override
  String get agentEmptyHint => 'Execute operações no servidor.';

  @override
  String get agentTerminalEmptyHint =>
      'Leia o terminal atual e execute comandos nele.';

  @override
  String oldestSampleFmt(String time) {
    return 'amostra mais antiga $time';
  }

  @override
  String get rangeEndsBeforeItStarts =>
      'O fim do intervalo precisa ser depois do início.';

  @override
  String get samples => 'amostras';

  @override
  String get unavailable => 'indisponível';

  @override
  String get metricUnavailableTip =>
      'O resto da página não é afetado. Verifique no host o comando de onde vem esta leitura.';

  @override
  String get waitingFirstSample => 'Aguardando a primeira amostra';

  @override
  String atTimeFmt(String time) {
    return 'às $time';
  }

  @override
  String get stored => 'armazenado';

  @override
  String lastSampleFmt(String ago) {
    return 'Última amostra: $ago';
  }

  @override
  String staleSinceFmt(String ago, String time) {
    return 'Tudo abaixo é de $time, $ago.';
  }

  @override
  String noDataBeforeFmt(String time) {
    return 'sem dados antes de $time';
  }

  @override
  String loadingRangeFmt(String range) {
    return 'Carregando $range…';
  }

  @override
  String noStoredHistoryFor(String metric) {
    return 'Sem histórico armazenado de $metric';
  }

  @override
  String devicesFmt(int count) {
    return '$count dispositivos';
  }

  @override
  String devicesBusiestFmt(int count, String name) {
    return '$count dispositivos · $name o mais ocupado';
  }

  @override
  String devicesPlottedFmt(int plotted, int total) {
    return '$plotted de $total dispositivos';
  }

  @override
  String sensorsHottestFmt(int count, String name) {
    return '$count sensores · $name o mais quente';
  }

  @override
  String get oneDeviceAtLeast =>
      'Pelo menos um dispositivo permanece no gráfico.';

  @override
  String showAllFmt(int count) {
    return 'Mostrar todos ($count)';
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
  String get filesystems => 'Sistemas de arquivos';

  @override
  String get blockDevices => 'Dispositivos de bloco';

  @override
  String get notMounted => 'Não montado';

  @override
  String get unitDevices => 'dispositivos';

  @override
  String get unitBatteries => 'baterias';

  @override
  String get unitCommands => 'comandos';

  @override
  String get hottest => 'o mais quente';

  @override
  String get oldest => 'o mais antigo';

  @override
  String get notApplicable => 'não aplicável';

  @override
  String get attributes => 'atributos';

  @override
  String get powerOnHours => 'Horas ligado';

  @override
  String get powerCycles => 'Ciclos de energia';

  @override
  String get lifeLeft => 'Vida restante';

  @override
  String get lifetimeWrite => 'Escrita total';

  @override
  String get lifetimeRead => 'Leitura total';

  @override
  String get averageErase => 'Apagamentos médios';

  @override
  String get unsafeShutdowns => 'Desligamentos inseguros';

  @override
  String get diskAllPassed => 'todos PASSED';

  @override
  String diskWarningFmt(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count avisos',
      one: '1 aviso',
    );
    return '$_temp0';
  }

  @override
  String diskWrongOfFmt(int total, int wrong) {
    return '$wrong de $total dispositivos';
  }

  @override
  String get diskSmartSortedTip => 'Piores primeiro';

  @override
  String readAgoFmt(String ago) {
    return 'lido $ago';
  }

  @override
  String processesFmt(int count) {
    return '$count processos';
  }

  @override
  String diskFailingFmt(int count) {
    return '$count com falha';
  }

  @override
  String get diskSmartOpenTip => 'Toque para ver os atributos';

  @override
  String get cycle => 'Ciclos';

  @override
  String get window => 'janela';

  @override
  String ofFmt(String total) {
    return 'de $total';
  }

  @override
  String get serverDetailCards => 'Cartões da página de detalhes';

  @override
  String get connection => 'Conexão';

  @override
  String get transportNoneOn =>
      'Ambos estão desligados — não é possível conectar a este servidor.';

  @override
  String get thisDevice => 'Este dispositivo';

  @override
  String get localServerTip =>
      'Lê este dispositivo diretamente, executando aqui o script de status. SSH e o Monitor não são usados, e as suas configurações são mantidas.';

  @override
  String get localServerUnsupported =>
      'Esta plataforma não consegue ler este dispositivo como servidor. Linux, Windows e a versão DMG do macOS conseguem.';

  @override
  String get transportSectionOff =>
      'Desligado. Os campos abaixo ficam guardados para quando você ligar de novo.';

  @override
  String get monitorAgent => 'Monitor';

  @override
  String get plainHttpEditTip =>
      'Credenciais e métricas atravessam a rede sem criptografia. Mantenha isso em uma LAN ou em um endereço Tailscale, ou coloque o Monitor atrás de TLS.';

  @override
  String get behaviour => 'Comportamento';

  @override
  String get optional => 'Opcional';

  @override
  String get sshAdvanced => 'SSH avançado';

  @override
  String get sshAdvancedTip =>
      'Transporte de arquivos, Mosh, caminho remoto, tipo de sistema';

  @override
  String get sshLegacyAlgorithms => 'Algoritmos obsoletos';

  @override
  String get appearanceAndPlace => 'Aparência e local';

  @override
  String get appearanceAndPlaceTip => 'Logotipo, coordenadas';

  @override
  String get statusCollection => 'Coleta de status';

  @override
  String get statusCollectionTip =>
      'Quais comandos rodam, comandos próprios, qual dispositivo ler';

  @override
  String get tagNewHint => 'Nova tag';

  @override
  String tagCreateFmt(String tag) {
    return 'Criar #$tag';
  }

  @override
  String get scheduledTasks => 'Tarefas agendadas';

  @override
  String get scheduledTaskLinuxOnly =>
      'No momento, o gerenciamento de tarefas agendadas é compatível apenas com servidores Linux.';

  @override
  String get scheduledTaskUnavailable =>
      'O crontab não está disponível neste servidor.';

  @override
  String get scheduledTaskPreserveTip =>
      'Os comentários, as variáveis de ambiente e as linhas não reconhecidas deste crontab serão preservados.';

  @override
  String get scheduledTaskSchedule => 'Agendamento';

  @override
  String get scheduledTaskAdd => 'Adicionar tarefa';

  @override
  String get scheduledTaskNextRun => 'Próxima execução';

  @override
  String scheduledTaskNextInFmt(String time) {
    return 'em $time';
  }

  @override
  String get scheduledTaskEnabled => 'Ativada';

  @override
  String get scheduledTaskCommentedOut => 'Comentada';

  @override
  String scheduledTaskSummaryFmt(int enabled, int total) {
    String _temp0 = intl.Intl.pluralLogic(
      total,
      locale: localeName,
      other: '$total tarefas',
      one: '1 tarefa',
      zero: '$total tarefas',
    );
    String _temp1 = intl.Intl.pluralLogic(
      enabled,
      locale: localeName,
      other: '$enabled ativadas',
      one: '1 ativada',
      zero: '$enabled ativadas',
    );
    return '$_temp0 · $_temp1';
  }

  @override
  String get scheduledTaskFilterHint => 'Filtrar tarefas';

  @override
  String get scheduledTaskPreserved => 'Linhas preservadas';

  @override
  String get scheduledTaskRaw => 'crontab bruto';

  @override
  String get scheduledTaskEnableNow => 'Ativar agora';

  @override
  String get scheduledTaskEnableNowTip =>
      'Quando desativada, a linha é gravada como comentário.';

  @override
  String scheduledTaskEmptyFmt(String user) {
    return 'Não há tarefas agendadas para $user. O que for adicionado aqui será gravado no crontab dessa conta.';
  }

  @override
  String get scheduledTaskFieldMinute => 'Minuto';

  @override
  String get scheduledTaskFieldHour => 'Hora';

  @override
  String get scheduledTaskFieldDayOfMonth => 'Dia do mês';

  @override
  String get scheduledTaskFieldMonth => 'Mês';

  @override
  String get scheduledTaskFieldDayOfWeek => 'Dia da semana';

  @override
  String get cronErrScheduleEmpty => 'É necessário informar um agendamento.';

  @override
  String get cronErrCommandEmpty => 'É necessário informar um comando.';

  @override
  String get cronErrLineBreak =>
      'Uma linha do crontab não pode conter quebras de linha.';

  @override
  String get cronErrMacro => 'Uma macro é uma única palavra, como @reboot.';

  @override
  String get cronErrFieldCount =>
      'Um agendamento cron tem cinco campos ou uma macro, como @reboot.';

  @override
  String get cronAtBoot => 'Na inicialização';

  @override
  String get cronEveryMin => 'A cada minuto';

  @override
  String cronEveryMinsFmt(int minutes) {
    return 'A cada $minutes minutos';
  }

  @override
  String cronHourlyAtFmt(String minute) {
    return 'A cada hora, no minuto $minute';
  }

  @override
  String cronEveryHoursFmt(int hours) {
    return 'A cada $hours horas';
  }

  @override
  String cronEveryHoursAtFmt(int hours, String minute) {
    return 'A cada $hours horas, no minuto $minute';
  }

  @override
  String cronDailyAtFmt(String time) {
    return 'Todos os dias às $time';
  }

  @override
  String cronWeekdaysAtFmt(String time) {
    return 'Nos dias úteis às $time';
  }

  @override
  String cronWeekdayAtFmt(String day, String time) {
    return 'Toda $day às $time';
  }

  @override
  String cronMonthlyAtFmt(int day, String time) {
    return 'Todo dia $day de cada mês às $time';
  }

  @override
  String get monitorSettings => 'Definições do Monitor';

  @override
  String get monitorAgentDefault => 'Predefinição do Monitor';

  @override
  String get monitorNeedsRestart => 'Entra em vigor após reiniciar o Monitor';

  @override
  String get monitorCollection => 'Coleta';

  @override
  String get extendedInterval => 'Intervalo do ciclo estendido';

  @override
  String get idlePause => 'Pausar quando não houver clientes consultando';

  @override
  String get idlePauseTip =>
      'O ciclo estendido executa smartctl, sensors e amd-smi. Pausá-lo quando nenhum cliente estiver consultando evita que um disco seja ativado para coletar dados que ninguém está lendo.';

  @override
  String get idlePauseThreshold => 'Inativo após';

  @override
  String get monitorAlerts => 'Alertas';

  @override
  String get monitoringRules => 'Regras de alerta';

  @override
  String get ruleMonitorType => 'Métrica';

  @override
  String get ruleThreshold => 'Limite';

  @override
  String get ruleMatcher => 'Correspondência';

  @override
  String get ruleTip =>
      'Métrica: cpu / memory / swap / disk / network / temperature. Correspondência: cpu0 para um núcleo, used / free / avail para memória, rx / tx para rede; disco e temperatura ignoram este campo. Limite: um operador de comparação e um valor, como >=80%, >=70c ou >10m/s.';

  @override
  String get pushChannels => 'Canais de notificação';

  @override
  String get pushType => 'Tipo';

  @override
  String get pushRate => 'Limite de frequência';

  @override
  String get pushHeaders => 'Cabeçalhos';

  @override
  String get pushSecretSet => 'Configurado no Monitor; não é exibido.';

  @override
  String get pushSecretKeep => 'Deixe em branco para manter';

  @override
  String get pushTestTip =>
      'Envia uma notificação por este canal com as configurações atuais, salvas ou não.';

  @override
  String get pushTestSent => 'O canal aceitou a notificação';

  @override
  String get pushTestFailed => 'O canal recusou a notificação';

  @override
  String get pushTestMessage => 'Notificação de teste do ServerBox Monitor';

  @override
  String get pushUnknownType =>
      'Este Monitor não tem um remetente para este tipo de canal, então a configuração não é exibida. Você pode removê-la aqui ou editá-la no config.toml do Monitor.';

  @override
  String get pushJsonInvalid => 'não é um JSON válido';

  @override
  String get dataRetention => 'Retenção de dados';

  @override
  String get dataRetentionTip =>
      'Desativado significa que o Monitor nunca exclui nada e o seu banco de dados cresce sem limite.';

  @override
  String get retentionMetrics => 'Manter métricas';

  @override
  String get retentionAlerts => 'Manter alertas';

  @override
  String get retentionCleanup => 'Executar limpeza a cada';

  @override
  String get retentionMaxDbSize => 'Limite de tamanho do banco de dados';

  @override
  String get corsOrigins => 'Origens permitidas pelo CORS';

  @override
  String get corsOriginsTip =>
      'Origens a partir das quais um painel no navegador pode acessar este Monitor. Se ficar vazio, apenas a mesma origem será permitida.';

  @override
  String get monitorNoRemoteAccess =>
      'Este Monitor recusa por HTTP não cifrado tudo o que vá além da monitorização. Ligue-se por HTTPS ou permita HTTP tanto no Monitor como nesta app.';

  @override
  String get monitorAgentTooOld =>
      'Este Monitor é mais antigo do que esta versão do ServerBox suporta. Atualize o Monitor no servidor.';

  @override
  String get monitorClientTooOld =>
      'Este Monitor já não suporta esta versão do ServerBox. Atualize a aplicação.';

  @override
  String get alerts => 'Alertas';

  @override
  String get online => 'online';

  @override
  String get densityCards => 'Cartões';

  @override
  String get densityRows => 'Linhas';

  @override
  String get densityGrid => 'Grelha';

  @override
  String get statusLayoutStyle => 'Estilo de layout';

  @override
  String get layoutStyleBento => 'Bento';

  @override
  String get layoutStyleCrisp => 'Crisp';

  @override
  String get connect => 'Ligar';

  @override
  String get disconnect => 'Desligar';

  @override
  String get searchServerTip =>
      'Pesquisa nomes e endereços — os dois dados que o editor pede primeiro.';

  @override
  String get addServerTip =>
      'Preencha um, leia um código QR ou importe um ficheiro partilhado por alguém.';

  @override
  String get move => 'Mover';

  @override
  String get moveToTop => 'Mover para o início';

  @override
  String get moveToBottom => 'Mover para o fim';

  @override
  String get groupByTag => 'Agrupar por tag';

  @override
  String get connecting => 'A ligar…';

  @override
  String get authShort => 'Autent.';

  @override
  String get remoteDesktopFitToWindow => 'Ajustar à janela';

  @override
  String get remoteDesktopActualSize => 'Tamanho real';

  @override
  String get remoteDesktopZoom => 'Ampliação';

  @override
  String get remoteDesktopViewOnly => 'Somente visualização';

  @override
  String get remoteDesktopDisableViewOnly => 'Desativar somente visualização';

  @override
  String get remoteDesktopSendClipboardText =>
      'Enviar texto da área de transferência';

  @override
  String get remoteDesktopShowKeyboard => 'Mostrar teclado';

  @override
  String get remoteDesktopMoreControls => 'Mais controles';

  @override
  String get remoteDesktopUseDirectPointer => 'Usar ponteiro direto';

  @override
  String get remoteDesktopUseTouchpadPointer => 'Usar ponteiro do touchpad';

  @override
  String get remoteDesktopSendCtrlAltDelete => 'Enviar Ctrl+Alt+Delete';

  @override
  String get remoteDesktopReconnect => 'Reconectar';

  @override
  String get remoteDesktopFullScreen => 'Tela cheia';

  @override
  String get remoteDesktopExitFullScreen => 'Sair da tela cheia';

  @override
  String get remoteDesktopCloseSession => 'Fechar sessão';

  @override
  String get remoteDesktopConnected => 'Conectado';

  @override
  String get remoteDesktopConnecting => 'Conectando';

  @override
  String get remoteDesktopReconnecting => 'Reconectando';

  @override
  String get remoteDesktopDisconnected => 'Desconectado';

  @override
  String get remoteDesktopGuideTouch => 'Touchpad';

  @override
  String get remoteDesktopGuideTouchTip =>
      'Um dedo move o ponteiro como um touchpad e um toque clica. Toque com dois dedos para clique direito, arraste com dois para rolar e faça pinça para zoom. Toque duas vezes e mantenha o dedo para arrastar.';

  @override
  String get remoteDesktopGuideKeyboardTip =>
      'Abre o teclado na tela. O que você digitar é enviado para a área de trabalho remota.';

  @override
  String get remoteDesktopGuideViewOnlyTip =>
      'Para de enviar o ponteiro e as teclas, para você olhar sem clicar por engano.';

  @override
  String get remoteDesktopGuideMoreTip =>
      'Ctrl+Alt+Del, reconectar e os controles que não cabem na barra ficam aqui. Quando há espaço, tela cheia aparece como botão próprio na barra.';

  @override
  String get remoteDesktopVncClipboardLatin1Only =>
      'A área de transferência VNC só aceita texto Latin-1.';

  @override
  String get remoteDesktopAddProfile => 'Adicionar perfil';

  @override
  String get remoteDesktopNoProfiles =>
      'Nenhum perfil de área de trabalho remota';

  @override
  String get remoteDesktopAdd => 'Adicionar área de trabalho remota';

  @override
  String get remoteDesktopEdit => 'Editar área de trabalho remota';

  @override
  String get remoteDesktopDomain => 'Domínio (opcional)';

  @override
  String get remoteDesktopPassword => 'Senha (opcional)';

  @override
  String get remoteDesktopSavePassword => 'Salvar senha';

  @override
  String get remoteDesktopSavePasswordTip =>
      'Armazenada no banco de dados criptografado. Os backups incluem senhas salvas e são sempre criptografados.';

  @override
  String get remoteDesktopShareSession => 'Compartilhar sessão';

  @override
  String get remoteDesktopProtocol => 'Protocolo';

  @override
  String get remoteDesktopUniqueName =>
      'Os nomes de perfil devem ser únicos para este servidor.';

  @override
  String get remoteDesktopNameRequired => 'Informe um nome de perfil.';

  @override
  String get remoteDesktopHostRequired => 'Informe um host de destino.';

  @override
  String get remoteDesktopPortRequired => 'Informe uma porta válida.';

  @override
  String get remoteDesktopUsernameRequired =>
      'Informe o nome de usuário do RDP.';

  @override
  String get remoteDesktopNameInvalid =>
      'O nome do perfil pode ter até 64 caracteres e não pode conter quebras de linha.';

  @override
  String get remoteDesktopHostInvalid =>
      'O host de destino não pode conter espaços nem quebras de linha.';

  @override
  String get remoteDesktopProtocolInvalid => 'Protocolo não suportado.';

  @override
  String get remoteDesktopCredentialInvalid =>
      'O usuário e o domínio podem ter até 256 caracteres e não podem conter quebras de linha.';

  @override
  String get remoteDesktopVncPasswordHint =>
      'O VNC clássico usa apenas os primeiros 8 caracteres';

  @override
  String get remoteDesktopVncPasswordAscii =>
      'As senhas VNC clássicas podem conter apenas caracteres ASCII.';

  @override
  String get remoteDesktopCertificateRequired =>
      'Confirmação do certificado necessária';

  @override
  String get remoteDesktopWaiting => 'Aguardando a área de trabalho…';

  @override
  String get remoteDesktopFailStandardRdpSecurityOnly =>
      'O servidor oferece apenas Standard RDP Security (RC4), que não é suportado. Em xrdp.ini, defina security_layer=tls (ou negotiate) e verifique se o xrdp consegue ler o seu certificado TLS.';

  @override
  String get remoteDesktopFailServerCertificateMissing =>
      'O servidor não tem certificado TLS. Instale um no servidor; no xrdp, defina certificate e key_file em xrdp.ini.';

  @override
  String get remoteDesktopFailClientCertificateRequired =>
      'O servidor exige um certificado de cliente (início de sessão com smart card), que não é suportado.';

  @override
  String get remoteDesktopFailWrongCredentials =>
      'Nome de utilizador ou palavra-passe incorretos.';

  @override
  String get remoteDesktopFailAccountLockedOut =>
      'A conta está bloqueada. Tente novamente mais tarde ou peça a um administrador para a desbloquear.';

  @override
  String get remoteDesktopFailAccountDisabled => 'A conta está desativada.';

  @override
  String get remoteDesktopFailAccountExpired => 'A conta expirou.';

  @override
  String get remoteDesktopFailPasswordExpired =>
      'A palavra-passe expirou ou tem de ser alterada. Altere-a primeiro no servidor.';

  @override
  String get remoteDesktopFailLogonRestricted =>
      'A conta não pode iniciar sessão a esta hora ou a partir deste dispositivo, ou a sua palavra-passe vazia não é permitida para início de sessão remoto.';

  @override
  String get remoteDesktopFailRemoteLogonDenied =>
      'A conta não tem permissão para iniciar sessão através do Ambiente de Trabalho Remoto. Adicione-a ao grupo Remote Desktop Users no servidor.';

  @override
  String get remoteDesktopFailFreshCredentialsRequired =>
      'O servidor não aceita credenciais guardadas. Introduza novamente a palavra-passe.';

  @override
  String get remoteDesktopFailIdleTimeout =>
      'A sessão foi desligada após o limite de inatividade do servidor.';

  @override
  String get remoteDesktopFailSessionTimeLimit =>
      'A sessão atingiu o limite de tempo do servidor.';

  @override
  String get remoteDesktopFailReplacedByOtherConnection =>
      'Outra ligação assumiu esta sessão.';

  @override
  String get remoteDesktopFailDisconnectedOnServer =>
      'A sessão foi desligada no servidor.';

  @override
  String get remoteDesktopFailLoggedOffByAdministrator =>
      'Um administrador terminou a sessão.';

  @override
  String get remoteDesktopFailLoggedOff => 'A sessão foi terminada.';

  @override
  String get remoteDesktopFailServerShutdown => 'O servidor está a encerrar.';

  @override
  String get remoteDesktopFailServerReboot => 'O servidor está a reiniciar.';

  @override
  String get remoteDesktopFailServerDeniedConnection =>
      'O servidor recusou a ligação.';

  @override
  String get remoteDesktopFailLicensingFailed =>
      'O licenciamento do Ambiente de Trabalho Remoto falhou no servidor. Verifique o servidor de licenças e as licenças de acesso de cliente (CAL).';

  @override
  String get remoteDesktopFailVncSecurityUnsupported =>
      'O servidor VNC não oferece nenhum tipo de segurança suportado; apenas palavra-passe VNC ou nenhum são suportados. No TigerVNC, defina SecurityTypes=VncAuth.';

  @override
  String get remoteDesktopFailPasswordRequired =>
      'O servidor VNC requer uma palavra-passe.';

  @override
  String get tcpTargetUnreachable =>
      'O servidor não conseguiu ligar-se a este endereço. Verifique se o serviço está em execução e à escuta nessa porta.';

  @override
  String get sshTcpForwardingProhibited =>
      'O servidor SSH recusou reencaminhar esta ligação. Verifique AllowTcpForwarding e PermitOpen no respetivo sshd_config, e qualquer opção no-port-forwarding ou permitopen da chave em authorized_keys.';

  @override
  String get monitorRelayForbidden =>
      'O Monitor recusou esta ligação: a palavra-passe foi alterada ou não aceita ligações por HTTP não cifrado. Inicie sessão novamente ou ligue-se por HTTPS.';

  @override
  String get remoteDesktopCertificateChanged =>
      'O certificado da área de trabalho remota mudou';

  @override
  String get remoteDesktopTrustCertificate => 'Confiar no certificado?';

  @override
  String get remoteDesktopCertificateChangedTip =>
      'A impressão digital do certificado não corresponde mais ao valor salvo. Verifique a nova impressão digital antes de substituir a confiança.';

  @override
  String get remoteDesktopCertificateUnverifiedTip =>
      'O sistema não conseguiu verificar este certificado. Verifique a impressão digital SHA-256 antes de continuar.';

  @override
  String get remoteDesktopReplaceTrust => 'Substituir confiança';

  @override
  String get remoteDesktopTrustReconnect => 'Confiar e reconectar';

  @override
  String get certTrust => 'Confiar';

  @override
  String remoteDesktopDeleteProfile(String name) {
    return 'Excluir o perfil de área de trabalho remota “$name”?';
  }

  @override
  String remoteDesktopReconnectAttempt(int attempt) {
    return 'Reconectando ($attempt/3)…';
  }

  @override
  String remoteDesktopPreviousCertificate(String fingerprint) {
    return 'Confiança anterior\n$fingerprint';
  }

  @override
  String remoteDesktopCertificateSubject(String subject) {
    return 'Assunto: $subject';
  }

  @override
  String remoteDesktopCertificateIssuer(String issuer) {
    return 'Emissor: $issuer';
  }

  @override
  String remoteDesktopCertificateValidity(String start, String end) {
    return 'Válido: $start – $end';
  }

  @override
  String get pveAuthToken => 'Token de API';

  @override
  String get pveVersionLow =>
      'Esta funcionalidade está atualmente em fase de teste e foi testada apenas no PVE 8+. Por favor, use com cautela.';

  @override
  String get pveTokenId => 'ID do token';

  @override
  String get pveTokenSecret => 'Segredo do token';

  @override
  String get pveTokenTip =>
      'Crie um no PVE em Datacenter → Permissões → API Tokens. Ele precisa de VM.Audit, VM.PowerMgmt, VM.Console, VM.Snapshot, VM.Snapshot.Rollback, Datastore.Audit e Sys.Audit nos caminhos a mostrar; com a separação de privilégios ativa, conceda-os ao próprio token.';

  @override
  String pveTokenNoPrivileges(String account, String command) {
    return 'O token $account não pode ver nada neste host. Um token com separação de privilégios não tem as permissões do usuário; conceda-as no host PVE:\n$command\nou desmarque \"Privilege Separation\" no token.';
  }

  @override
  String pveUserNoPrivileges(String account, String command) {
    return '$account não pode ver nada neste host. Conceda permissões no host PVE:\n$command';
  }

  @override
  String get pveTokenIdInvalid =>
      'O ID do token deve ter a forma user@realm!tokenid';

  @override
  String get pvePasswordAuthTip =>
      'Entra como o usuário SSH no realm PAM, com a senha SSH, ou com a senha do PVE abaixo quando o SSH usa uma chave. Um código de dois fatores é pedido quando necessário.';

  @override
  String get pveCertUnpinned =>
      'Nenhum confirmado ainda. A menos que uma CA confiável o tenha assinado, a próxima conexão mostrará o certificado para confirmação.';

  @override
  String get pveCertForget => 'Esquecer certificado';

  @override
  String get pveCertForgetTip =>
      'A próxima conexão mostrará novamente o certificado do PVE para confirmação.';

  @override
  String get virtualization => 'Virtualização';

  @override
  String get virtGuests => 'Máquinas virtuais';

  @override
  String get virtHosts => 'Hosts';

  @override
  String get virtCheckServer => 'Verificar este servidor';

  @override
  String get virtCheckAll => 'Verificar todos os servidores';

  @override
  String get virtProbeNotChecked => 'Ainda não verificado';

  @override
  String get virtProbeAbsent => 'Não é um host';

  @override
  String virtProbeContainer(String kind) {
    return 'Contêiner $kind';
  }

  @override
  String get virtProbeContainerTip =>
      'Este servidor roda em um contêiner, então é um convidado e não um host. Ele é gerenciado pelo host que o executa.';

  @override
  String get virtProbePve => 'PVE, não configurado';

  @override
  String virtPveSetupTip(String version) {
    return '$version está rodando neste servidor. Preencha o acesso à API nas configurações do servidor (recomenda-se um token de API) para gerenciar aqui suas máquinas virtuais e contêineres.';
  }

  @override
  String get virtNoHosts => 'Nenhum host de virtualização';

  @override
  String get virtNoHostsTip =>
      'Um servidor com Proxmox VE e acesso à API preenchido é um host, assim como um onde o virsh responde. Os outros servidores podem ser verificados no seletor de hosts.';

  @override
  String get virtNoGuests => 'Nenhuma máquina virtual ou contêiner';

  @override
  String get virtPaused => 'Pausada';

  @override
  String get virtStarting => 'Iniciando…';

  @override
  String get virtStopping => 'Parando…';

  @override
  String get virtRebooting => 'Reiniciando…';

  @override
  String get virtMigrating => 'Migrando…';

  @override
  String get virtBackingUp => 'Fazendo backup…';

  @override
  String get virtResume => 'Retomar';

  @override
  String get virtOverview => 'Visão geral';

  @override
  String get virtConsole => 'Console';

  @override
  String get virtConsoleNone =>
      'Nenhum console configurado para este convidado';

  @override
  String get virtConsoleGraphical => 'Gráfico';

  @override
  String get virtVncPasswordNeeded => 'Esta tela pede uma senha';

  @override
  String get virtConsoleSerialTip =>
      'Abre o console serial do convidado com virsh no host. Desconectar, ou Ctrl+], volta ao shell do host.';

  @override
  String virtConsoleVia(String transport) {
    return 'via $transport';
  }

  @override
  String get virtConsoleEnterTip => 'Sem saída? Pressione Enter';

  @override
  String virtConsoleAutoEnter(int seconds) {
    String _temp0 = intl.Intl.pluralLogic(
      seconds,
      locale: localeName,
      other: '$seconds segundos',
      one: '1 segundo',
    );
    return 'Enter será pressionado em $_temp0 para mostrar o prompt';
  }

  @override
  String get virtConsoleEnterNow => 'Agora';

  @override
  String get virtOffTip =>
      'Inicie-a para ver aqui CPU, memória, disco e rede ao vivo.';

  @override
  String get virtAllocated => 'Alocado';

  @override
  String virtRunningCount(int running, int total) {
    return '$running em execução · $total no total';
  }

  @override
  String get virtTemplate => 'Modelo';

  @override
  String get virtAutostart => 'Inicia com o host';

  @override
  String get virtErrUnreachable => 'Não foi possível acessar este host';

  @override
  String get virtErrNotConfigured =>
      'As configurações de PVE deste servidor estão incompletas';

  @override
  String get virtErrNotConfiguredTip =>
      'Verifique o endereço e a senha ou o token de API nas configurações do servidor.';

  @override
  String get virtErrAuthFailed => 'O host recusou o login';

  @override
  String get virtErrCertUnconfirmed => 'Confirme o certificado do host';

  @override
  String get virtErrCertChanged => 'O certificado do host mudou';

  @override
  String get virtErrRelayNotGranted =>
      'O Monitor não abre ligações TCP a partir do servidor através desta ligação.';

  @override
  String get virtErrExecNotGranted => 'O Monitor não executa comandos';

  @override
  String get virtErrNotInstalled => 'O virsh não está instalado neste servidor';

  @override
  String get virtErrServerRemoved => 'Este servidor já não existe';

  @override
  String get virtErrSudoRequired =>
      'O sudo precisa de uma senha para acessar o libvirt';

  @override
  String get virtErrSudoRejected => 'O sudo recusou a senha';

  @override
  String get virtErrInvalidResponse => 'O host respondeu de forma inesperada';

  @override
  String get virtErrActionFailed => 'O host recusou a ação';

  @override
  String get remoteSessionIdleTimeout => 'Fechar ao sair';

  @override
  String get remoteSessionIdleTimeoutTip =>
      'A conexão continua ativa por um tempo depois que você sai da área de trabalho remota ou do console da VM. Um aviso aparece antes de fechar, e você tem 10 segundos para mantê-la aberta.';

  @override
  String get remoteSessionKeepAlive => 'Manter';

  @override
  String get remoteSessionClosedAway => 'Fechado por inatividade';

  @override
  String remoteSessionClosingIn(int seconds) {
    return 'Fecha em $seconds s';
  }

  @override
  String get virtSnapshots => 'Snapshots';

  @override
  String get virtSnapshotCreate => 'Criar snapshot';

  @override
  String get virtSnapshotNone => 'Ainda não há snapshots';

  @override
  String get virtSnapshotWithMemory => 'Discos e memória';

  @override
  String get virtSnapshotDiskOnly => 'Apenas discos';

  @override
  String get virtSnapshotParent => 'Pai';

  @override
  String get virtSnapshotRevert => 'Reverter';

  @override
  String get virtSnapshotMemory => 'Incluir memória';

  @override
  String get virtSnapshotMemoryTip =>
      'Reverter retoma o convidado a partir deste momento.';

  @override
  String get virtSnapshotMemoryAlways =>
      'Aqui, um snapshot de um convidado em execução inclui sempre a memória.';

  @override
  String get virtSnapshotMemoryOff =>
      'O convidado não está em execução, então apenas os discos são salvos.';

  @override
  String get virtSnapshotNameInvalid =>
      'Primeiro uma letra, depois letras, dígitos, - ou _; de 2 a 40 caracteres.';

  @override
  String get virtSnapshotNameTaken => 'Já existe um snapshot com este nome.';

  @override
  String get virtSnapshotRevertTip =>
      'Reverter descarta todas as alterações feitas desde o snapshot.';

  @override
  String virtSnapshotRevertAsk(String guest, String snapshot) {
    return 'Reverter $guest para $snapshot? Todas as alterações desde então serão perdidas.';
  }

  @override
  String virtSnapshotRevertStops(String guest) {
    return 'Este snapshot não tem memória: $guest será parado.';
  }

  @override
  String get virtSnapshotStartAfter => 'Iniciá-lo depois';

  @override
  String get virtVolumes => 'Volumes';

  @override
  String get virtNoPools => 'Nenhum pool de armazenamento';

  @override
  String get virtNoNetworks => 'Nenhuma rede';

  @override
  String get virtPoolInactive =>
      'O pool não está ativo, então os volumes não podem ser listados.';

  @override
  String get virtShared => 'Compartilhado entre nós';

  @override
  String get virtBackingFile => 'Arquivo base';

  @override
  String get virtNetIsolated => 'Isolada';

  @override
  String get virtNetBridged => 'Em ponte';

  @override
  String get virtNetRouted => 'Roteada';

  @override
  String get virtBridge => 'Ponte';

  @override
  String get virtPorts => 'Portas';

  @override
  String get virtAttachedGuests => 'Convidados nela';

  @override
  String get virtNoAttachedGuests => 'Nenhum convidado nela';

  @override
  String get virtCreateVm => 'Nova máquina virtual';

  @override
  String get virtCreateLxc => 'Novo contêiner';

  @override
  String get virtCreateGuest => 'Nova máquina virtual ou contêiner';

  @override
  String get virtKindVm => 'Máquina virtual';

  @override
  String get virtKindLxc => 'Contêiner';

  @override
  String get virtHostname => 'Nome do host';

  @override
  String get virtInstallMedia => 'Mídia de instalação';

  @override
  String get virtNoIsos => 'Não há imagens ISO neste host';

  @override
  String get virtNoTemplates =>
      'Não há modelos de contêiner neste host. Os modelos CT de um armazenamento no PVE permitem baixar um.';

  @override
  String get virtNoDiskStorage =>
      'Nenhum armazenamento deste host aceita um disco novo';

  @override
  String get virtStartAfterCreate => 'Iniciar depois de criar';

  @override
  String get virtUnprivileged => 'Contêiner não privilegiado';

  @override
  String get virtUnprivilegedTip => 'O root dele é um usuário comum no host.';

  @override
  String get virtSshKeys => 'Chaves públicas SSH';

  @override
  String get virtCredentialsTip => 'Uma senha de root, chaves SSH ou ambas.';

  @override
  String virtCreated(String name) {
    return '$name criado';
  }

  @override
  String virtCreatedNotStarted(String name) {
    return '$name foi criado mas não iniciou';
  }

  @override
  String get virtErrExists => 'Já existe um convidado ou disco com este nome';

  @override
  String get virtCreateNameInvalidLibvirt =>
      'Letras, dígitos, ., _ e -, começando com uma letra ou um dígito; até 63 caracteres.';

  @override
  String get virtCreateNameInvalidPve =>
      'Letras, dígitos e -, em partes separadas por pontos; até 63 caracteres.';

  @override
  String get virtCreateNameTaken => 'Já existe um convidado com este nome.';

  @override
  String get virtCreateVmidTaken => 'Este VMID está em uso.';

  @override
  String get virtCreateCoresInvalid => 'Mais núcleos do que este host permite.';

  @override
  String get virtCreateMemoryInvalid => 'Memória disponível insuficiente.';

  @override
  String get virtCreateStorageMissing => 'Escolha onde armazenar o disco.';

  @override
  String get virtCreateDiskInvalid => 'De 1 GiB a 64 TiB.';

  @override
  String get virtCreateTemplateMissing => 'Escolha um modelo.';

  @override
  String get virtCreateCredentialsMissing =>
      'Defina uma senha de root ou uma chave pública SSH.';

  @override
  String virtCreatePasswordShort(int min) {
    return 'Pelo menos $min caracteres.';
  }

  @override
  String get virtCreateSshKeysInvalid => 'Uma chave pública OpenSSH por linha.';

  @override
  String get virtDeleteDisks => 'Excluir também os discos';

  @override
  String get virtDeleteDisksPve =>
      'Os discos são excluídos junto; a mídia de instalação é mantida.';

  @override
  String virtDeleted(String name) {
    return '$name excluído';
  }

  @override
  String get pveTokenTipCreate =>
      'Criar e excluir convidados também requer VM.Allocate, VM.Config.*, Datastore.AllocateSpace e SDN.Use.';

  @override
  String get pveTokenTipHardware =>
      'Editar o hardware requer VM.Config.CPU, VM.Config.Memory, VM.Config.Disk, VM.Config.CDROM, VM.Config.Network e VM.Config.Options; novos discos e interfaces também requerem Datastore.AllocateSpace e SDN.Use. A placa de vídeo e os dispositivos USB e PCI também precisam de VM.Config.HWType; um dispositivo repassado por um mapeamento de recursos precisa de Mapping.Use nele, e Mapping.Audit para listá-los.';

  @override
  String get pveTokenTipBackup =>
      'Clonar exige VM.Clone, copiar e restaurar VM.Backup, e converter em modelo VM.Allocate; as tarefas de cópia também exigem Sys.Audit para as ler e Sys.Modify em / para as criar, editar e eliminar, com Datastore.AllocateSpace onde a cópia ou a cópia de segurança vai.';

  @override
  String get virtErrConflict => 'Alterado em outro lugar';

  @override
  String get virtErrConflictTip =>
      'Alguém alterou esta configuração depois que ela foi lida aqui, então nada foi alterado. Ela foi lida de novo: refaça a alteração se ainda for o caso.';

  @override
  String get virtHardware => 'Hardware';

  @override
  String get virtHwAddDisk => 'Adicionar disco';

  @override
  String get virtHwAddMount => 'Adicionar ponto de montagem';

  @override
  String get virtHwAddNic => 'Adicionar interface de rede';

  @override
  String get virtHwAppliesOnRestart =>
      'Salvo. Vale a partir da próxima inicialização.';

  @override
  String get virtHwAutostart => 'Iniciar com o host';

  @override
  String get virtHwAutostartPve => 'onboot · iniciados na ordem de VMID';

  @override
  String get virtHwBalloonLibvirt => 'Memória atual';

  @override
  String get virtHwBalloonNote =>
      'Permite ao host recuperar a memória ociosa do convidado quando falta memória';

  @override
  String get virtHwBoot => 'Inicialização';

  @override
  String get virtHwBootOrder => 'Ordem de inicialização';

  @override
  String get virtHwBootTip =>
      'As setas movem um dispositivo; tocar liga ou desliga a inicialização por ele.';

  @override
  String get virtHwCdrom => 'CD-ROM';

  @override
  String get virtHwConfigFile => 'Arquivo de configuração';

  @override
  String get virtHwCores => 'Núcleos';

  @override
  String get virtHwCpuTypeDefault => 'Padrão';

  @override
  String get virtHwDeleteVolume => 'Excluir também o volume';

  @override
  String get virtHwDetach => 'Desanexar';

  @override
  String get virtHwDiskHotplug => 'Hot-plug: pode ser adicionado em execução';

  @override
  String get virtHwDisksLxc => 'Disco raiz e pontos de montagem';

  @override
  String get virtHwEject => 'Ejetar';

  @override
  String get virtHwEmpty => 'Sem mídia';

  @override
  String get virtHwFirewall => 'Firewall';

  @override
  String virtHwFree(String size) {
    return '$size livres';
  }

  @override
  String get virtHwGrow => 'Aumentar';

  @override
  String get virtHwGrowNote => 'Discos só crescem a partir do tamanho atual.';

  @override
  String get virtHwGrowNoteRunning =>
      'Discos só crescem. Aumentado em execução, a partição precisa ser estendida dentro do convidado.';

  @override
  String get virtHwGuestUsed => 'Usada pelo convidado';

  @override
  String virtHwHostCpus(int threads, int allocated) {
    return 'Host $threads threads · $allocated alocados';
  }

  @override
  String virtHwHostMem(String total, String allocated) {
    return 'Host $total · $allocated alocados';
  }

  @override
  String get virtHwHotplugNow => 'Hot-plug: vale na hora.';

  @override
  String get virtHwIssueBootEmpty => 'Marque pelo menos um dispositivo';

  @override
  String virtHwIssueCpuCount(int max) {
    return 'De 1 a $max vCPUs no total';
  }

  @override
  String get virtHwIssueCpuOnline => 'vCPUs ativas: de 1 ao total';

  @override
  String get virtHwIssueDiskShrink => 'Maior que o atual: discos só aumentam';

  @override
  String get virtHwIssueDiskSize => 'De 1 a 65536 GiB';

  @override
  String virtHwIssueMemory(int min, int max) {
    return 'De $min a $max MiB';
  }

  @override
  String get virtHwIssueMemoryMin => 'Não mais que a memória';

  @override
  String get virtHwIssueMountPoint => 'Um caminho absoluto, como /data';

  @override
  String get virtHwIssueStorageSpace => 'Mais do que o armazenamento tem livre';

  @override
  String get virtHwLater => 'Vale após reiniciar';

  @override
  String get virtHwLess => 'Menos';

  @override
  String get virtHwLinkDown => 'Desconectada';

  @override
  String get virtHwLinkNote =>
      'Desligado, o convidado vê o cabo desconectado; sem reiniciar';

  @override
  String get virtHwLinkUp => 'Conectada';

  @override
  String get virtHwMac => 'Endereço MAC';

  @override
  String get virtHwModel => 'Modelo';

  @override
  String get virtHwMore => 'Mais';

  @override
  String get virtHwMountFromPool =>
      'Os pontos de montagem são alocados direto de um armazenamento';

  @override
  String get virtHwMountPoint => 'Ponto de montagem';

  @override
  String get virtHwMoveDown => 'Mover para baixo';

  @override
  String get virtHwMoveUp => 'Mover para cima';

  @override
  String get virtHwNewDisk => 'Novo disco';

  @override
  String get virtHwNewMount => 'Novo ponto de montagem';

  @override
  String get virtHwNewNic => 'Nova interface de rede';

  @override
  String get virtHwNicHotplug => 'Interfaces virtio aceitam hot-plug';

  @override
  String get virtHwNics => 'Interfaces de rede';

  @override
  String get virtHwNoMedia => 'Sem mídia';

  @override
  String get virtHwNoNetworks => 'Nenhuma rede ou bridge aqui';

  @override
  String get virtHwNoStorage => 'Nenhum armazenamento aqui aceita discos';

  @override
  String get virtHwOnline => 'vCPUs ativas';

  @override
  String get virtHwPendingBanner =>
      'Algumas mudanças de hardware valem após reiniciar';

  @override
  String get virtHwPickNet => 'Escolha uma rede';

  @override
  String get virtHwPickPool => 'Escolha um armazenamento e um tamanho';

  @override
  String get virtHwProcessor => 'Processador';

  @override
  String get virtHwRemove => 'Remover';

  @override
  String get virtHwRemoveCdrom => 'Remover CD-ROM';

  @override
  String virtHwRemoveDiskAsk(String disk, String guest) {
    return 'Remover $disk de $guest?';
  }

  @override
  String virtHwRemoveNicAsk(String nic, String guest) {
    return 'Remover $nic de $guest?';
  }

  @override
  String get virtHwResources => 'Recursos';

  @override
  String get virtHwRestartNow => 'Reiniciar agora';

  @override
  String get virtHwRevert => 'Reverter';

  @override
  String get virtHwRevertAll => 'Reverter tudo';

  @override
  String get virtSetRenameStopped =>
      'Desligue o convidado para renomeá-lo: o libvirt só renomeia um convidado que não está em execução.';

  @override
  String virtSetIssueDescription(int max) {
    return 'No máximo $max bytes (UTF-8), sem caracteres de controle.';
  }

  @override
  String get virtSetManualStart => 'Iniciado manualmente';

  @override
  String get virtSetProtection => 'Proteção';

  @override
  String get virtSetProtectionNote =>
      'Impede excluir o convidado e alterar seus discos';

  @override
  String get virtSetIrreversible => 'Não pode ser desfeito';

  @override
  String get virtSetDeleteStopFirst => 'Desligue-o antes de excluí-lo.';

  @override
  String get virtSetDeleteProtected =>
      'A proteção está ativada: desative-a primeiro em Geral.';

  @override
  String get virtSetDeleteAgain => 'Pressione de novo para confirmar';

  @override
  String virtSetDeleteConfirm(String name) {
    return 'Excluir $name';
  }

  @override
  String get virtSetDeleteVm => 'Excluir máquina virtual';

  @override
  String get virtSetDeleteLxc => 'Excluir contêiner';

  @override
  String get virtHwSockets => 'Soquetes';

  @override
  String get virtHwSource => 'Origem';

  @override
  String get virtHwSwap => 'Memória swap';

  @override
  String get virtHwTopology => 'Sockets × núcleos';

  @override
  String virtHwTopologyValue(int sockets, int cores, int threads) {
    return '$sockets sockets × $cores núcleos × $threads threads';
  }

  @override
  String virtHwTotal(String size) {
    return '$size no total';
  }

  @override
  String get virtHwVolumeKept =>
      'A configuração do disco foi removida, mas a VM em execução ainda o utiliza; por isso, o volume foi mantido. Ele será desconectado na próxima inicialização da VM.';

  @override
  String get virtHwBus => 'Barramento';

  @override
  String get virtHwCache => 'Cache';

  @override
  String get virtHwBusStopped => 'O barramento só muda com o convidado parado.';

  @override
  String get virtHwMacGenerate => 'Gerar';

  @override
  String get virtHwIssueMac =>
      'Deve ser um endereço MAC unicast, como 52:54:00:12:34:56';

  @override
  String get virtHwIssueStopFirst => 'Pare o convidado primeiro';

  @override
  String get virtHwIssueStorageMissing => 'Escolha um armazenamento primeiro';

  @override
  String get virtHwIssueDevice => 'Escolha um dispositivo primeiro';

  @override
  String get virtHwDevices => 'CD-ROM e passthrough';

  @override
  String get virtHwDevicesEmpty => 'Passthrough USB e PCI, CD-ROM, TPM';

  @override
  String get virtHwAddDevice => 'Adicionar dispositivo';

  @override
  String get virtHwNewDevice => 'Novo dispositivo';

  @override
  String get virtHwUsbHotplug => 'O passthrough USB permite conexão a quente.';

  @override
  String get virtHwPci => 'Passthrough PCI';

  @override
  String get virtHwIommuOffTitle => 'O host não tem IOMMU';

  @override
  String get virtHwIommuOffBody =>
      'Ative primeiro VT-d ou AMD-Vi na BIOS do host e a IOMMU no kernel. Até lá, um convidado com dispositivo PCI não inicia.';

  @override
  String get virtHwPciTitle => 'Requer IOMMU no host';

  @override
  String get virtHwPciBody =>
      'Após o passthrough, o host não pode usar o dispositivo e o convidado não migra em execução.';

  @override
  String virtHwIommuGroup(int group) {
    return 'Grupo IOMMU $group';
  }

  @override
  String virtHwIommuShared(int count) {
    return '$count dispositivos compartilham o grupo IOMMU e são repassados juntos';
  }

  @override
  String get virtHwNoHostDevices =>
      'Nenhum dispositivo para repassar neste host';

  @override
  String get virtHwMappingsOnly =>
      'Aqui só é possível usar mapeamentos de recursos: o PVE só deixa root@pam, com sua senha, repassar um dispositivo bruto. Crie mapeamentos em Datacenter → Mapeamentos de recursos.';

  @override
  String get virtHwTpmNote => 'O Windows 11 exige TPM 2.0.';

  @override
  String get virtHwDisplay => 'Tela';

  @override
  String get virtHwProtocol => 'Protocolo';

  @override
  String get virtHwListen => 'Escuta';

  @override
  String get virtHwGpu => 'Placa de vídeo';

  @override
  String get virtHwListenAllTitle => 'O console fica exposto à rede';

  @override
  String get virtHwListenAllBody =>
      'Escutando em todos os endereços, qualquer um que alcance o host pode abrir o console. Mantenha 127.0.0.1 e conecte por um túnel SSH.';

  @override
  String get virtHwFirmware => 'Firmware';

  @override
  String get virtHwUefiSub =>
      'OVMF · compatível com Secure Boot, exigido pelo Windows 11';

  @override
  String get virtHwBiosSub => 'SeaBIOS · sistemas antigos e discos MBR';

  @override
  String get virtHwSecureBootNote =>
      'Inicia só kernels e carregadores assinados';

  @override
  String get virtHwFirmwareWarnTitle =>
      'Não troque o firmware de um sistema instalado';

  @override
  String get virtHwFirmwareWarnBody =>
      'Trocar entre UEFI e BIOS deixa um sistema instalado sem inicializar.';

  @override
  String get virtHwFirmwareStopped =>
      'O firmware só muda com o convidado parado.';

  @override
  String get virtHwSecureBootVars =>
      'Ativar ou desativar o Secure Boot recria as variáveis EFI; as entradas de inicialização salvas nelas são perdidas.';

  @override
  String get virtHwEfiStorage => 'Onde ficam as variáveis EFI';

  @override
  String virtHwSwitchFirmwareAsk(String guest, String firmware) {
    return 'Mudar $guest para $firmware?';
  }

  @override
  String get virtCloneName => 'Novo nome';

  @override
  String get virtCloneFull => 'Clone completo';

  @override
  String get virtCloneCopyDisks => 'Copiar o conteúdo dos discos';

  @override
  String get virtCloneLinkedNote =>
      'Desligado: um clone vinculado, que depende dos discos do modelo';

  @override
  String get virtCloneFullOnly =>
      'Só um modelo pode ser clonado como clone vinculado';

  @override
  String get virtCloneEmptyNote =>
      'Desligado: discos novos vazios do mesmo tamanho';

  @override
  String get virtCloneStopFirst => 'Desligue antes de clonar.';

  @override
  String get virtCloneFullShort => 'Completo';

  @override
  String get virtCloneLinkedShort => 'Vinculado';

  @override
  String get virtCloneEmptyShort => 'Discos vazios';

  @override
  String get virtCloning => 'Clonando…';

  @override
  String virtCloned(String name) {
    return 'Clonado como $name';
  }

  @override
  String get virtBackupPlan => 'Plano';

  @override
  String get virtBackupPlanWhere => 'Datacenter → Backup';

  @override
  String get virtBackupNoPlanShort => 'Sem plano';

  @override
  String get virtBackupNoPlan =>
      'Nenhuma tarefa agendada de backup inclui este convidado.';

  @override
  String get virtBackupKeep => 'Manter';

  @override
  String get virtBackupJobDisabled => 'Esta tarefa está desativada.';

  @override
  String virtBackupCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count backups',
      one: '1 backup',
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
      'Nenhum armazenamento deste nó guarda backups.';

  @override
  String get virtBackupLiveTip =>
      'Faça backup no modo snapshot enquanto a VM está em execução, sem interrupção.';

  @override
  String get virtBackupStoppedTip => 'Desligado: copiado como está';

  @override
  String get virtBackupNow => 'Fazer backup agora';

  @override
  String get virtBackupNotes => 'Notas';

  @override
  String get virtBackupProtected =>
      'Protegido: não pode ser excluído até a proteção ser removida no PVE.';

  @override
  String virtBackupVerified(String state) {
    return 'Verificação: $state';
  }

  @override
  String get virtBackupRestoreOverwrites =>
      'Restaurar sobrescreve os discos atuais';

  @override
  String get virtBackupStopFirst => 'Desligue antes de restaurar.';

  @override
  String get virtBackupRestoreAgain =>
      'Os discos e a configuração do convidado são substituídos pelos do backup.';

  @override
  String get virtBackupDeleteConfirm => 'Excluir backup';

  @override
  String get virtBackupRestoreNew => 'Restaurar como novo';

  @override
  String get virtBackupRestoreConfirm => 'Restaurar por cima';

  @override
  String get virtBackupDone => 'Backup concluído';

  @override
  String get virtBackupDeleted => 'Backup excluído';

  @override
  String virtBackupRestored(String time) {
    return 'Restaurado de $time';
  }

  @override
  String pveNeedsPrivilege(
    String account,
    String privilege,
    String path,
    String command,
  ) {
    return '$account não tem $privilege em $path. Conceda-o no host PVE:\n$command';
  }

  @override
  String get virtCanDelete => 'Pode ser eliminado';

  @override
  String get virtInUse => 'Em uso';

  @override
  String get virtOps => 'Operações';

  @override
  String get virtPool => 'Pool de armazenamento';

  @override
  String get virtPoolNew => 'Novo pool de armazenamento';

  @override
  String get virtStorageAdd => 'Adicionar armazenamento';

  @override
  String virtPoolUsedPct(String pct) {
    return '$pct% usado';
  }

  @override
  String get virtPoolInUse =>
      'Uma VM usa um volume aqui, por isso o pool não pode ser parado nem removido.';

  @override
  String get virtPoolDelete => 'Eliminar pool';

  @override
  String get virtStorageRemove => 'Remover armazenamento';

  @override
  String virtPoolDeleteAsk(String name) {
    return 'Remover o pool $name? A definição é apagada; os volumes ficam onde estão.';
  }

  @override
  String virtStorageRemoveAsk(String name) {
    return 'Remover o armazenamento $name da configuração do PVE? O conteúdo mantém-se.';
  }

  @override
  String virtPoolDeleteKeepsVolumes(int count) {
    return 'Os seus $count volumes mantêm-se no disco.';
  }

  @override
  String get virtPoolDeleteStorage =>
      'Eliminar também o diretório (só se estiver vazio)';

  @override
  String virtPoolStopAsk(String name) {
    return 'Parar o pool $name? Não será possível listar nem criar volumes até voltar a iniciar.';
  }

  @override
  String get virtStorageClusterWide =>
      'Isto se aplica a todos os nós do cluster que têm este armazenamento.';

  @override
  String get virtStorageDisable => 'Desativar';

  @override
  String get virtStorageEnable => 'Ativar';

  @override
  String virtStorageDisableAsk(String name) {
    return 'Desativar o armazenamento $name? As VM com discos nele não arrancam até ser reativado.';
  }

  @override
  String get virtPoolLogicalNote =>
      'Usa-se um grupo de volumes existente tal como está; nada é formatado.';

  @override
  String get virtPoolMountPoint => 'Ponto de montagem';

  @override
  String get virtPoolSourceNfs => 'Origem (host:/caminho)';

  @override
  String get virtPoolSourceVg => 'Grupo de volumes';

  @override
  String get virtPoolSourceThin => 'Grupo de volumes / thin pool';

  @override
  String get virtPoolSourceZfs => 'Pool ZFS';

  @override
  String get virtPoolTypeVg => 'Grupo de volumes LVM';

  @override
  String get virtResNameEmpty => 'Introduza um nome';

  @override
  String get virtResNotFound => 'Já não está neste host';

  @override
  String get virtResUnsupported => 'Este host não o permite';

  @override
  String get virtResNameInvalid =>
      'Não é um nome aceite por este host (letras, dígitos, . _ -)';

  @override
  String get virtResSourceInvalid => 'Não é um caminho ou origem válido';

  @override
  String get virtResTargetInvalid => 'Um caminho absoluto';

  @override
  String get virtResCidrInvalid =>
      'Um endereço com prefixo, p. ex. 192.168.150.1/24';

  @override
  String get virtResDhcpInvalid =>
      'Dois endereços da rede, por ordem, sem o do host';

  @override
  String get virtResSubnetTaken => 'Outra rede aqui está nesta sub-rede';

  @override
  String get virtResBridgeInvalid => 'Não é um nome de interface';

  @override
  String get virtResFormat => 'Este pool não suporta esse formato';

  @override
  String get virtVolNew => 'Novo volume';

  @override
  String virtVolCount(int count) {
    return '$count volumes';
  }

  @override
  String get virtVolNone => 'Este pool ainda não tem volumes.';

  @override
  String get virtVolEmptyAttach =>
      'Um volume novo pode ser ligado mais tarde a qualquer VM';

  @override
  String get virtVolEmptyUpload =>
      'Também é possível carregar um ISO diretamente';

  @override
  String get virtVolPveName =>
      'O PVE nomeia um volume pela sua VM: vm-<VMID>-disk-<N>';

  @override
  String get virtVolUsers => 'Usado por';

  @override
  String get virtVolAllocated => 'Alocado';

  @override
  String get virtVolGrowFromGuest =>
      'Uma VM usa-o: aumente-o na vista Hardware dessa VM';

  @override
  String get virtVolInUse => 'Uma VM usa este volume';

  @override
  String virtVolBackingOf(String names) {
    return 'Arquivo base de $names';
  }

  @override
  String get virtVolIsBase =>
      'Outros volumes se baseiam neste; excluí-lo os danificaria';

  @override
  String get virtVolAttach => 'Ligar à VM';

  @override
  String get virtVolAttachNote =>
      'Ligado como disco novo, no barramento do primeiro disco';

  @override
  String virtVolAttached(String name) {
    return 'Ligado a $name';
  }

  @override
  String get virtVolInsert => 'Inserir no CD-ROM';

  @override
  String virtVolInserted(String name) {
    return 'Inserido no CD-ROM de $name';
  }

  @override
  String virtVolNoCdrom(String name) {
    return '$name não tem unidade de CD-ROM';
  }

  @override
  String virtVolDeleteAsk(String name, String pool) {
    return 'Eliminar o volume $name de $pool? O conteúdo perde-se para sempre.';
  }

  @override
  String get virtUploadIso => 'Carregar ISO';

  @override
  String virtUploadTo(String pool) {
    return 'Carregar para $pool';
  }

  @override
  String virtUploadDone(String name) {
    return '$name carregado';
  }

  @override
  String get virtNetConfig => 'Configuração';

  @override
  String get virtNetConfigFile => 'Arquivo de configuração';

  @override
  String get virtNetInternal => 'Interna';

  @override
  String get virtNetBridgePorts => 'Portas da bridge';

  @override
  String get virtNetHostBridge => 'Bridge do host';

  @override
  String get virtNetPortsHint => 'eno2; vazio para uma bridge interna';

  @override
  String get virtNetDhcpRange => 'Intervalo DHCP';

  @override
  String get virtNetDhcpTip => 'O dnsmasq atribui os endereços das VM';

  @override
  String get virtNetVlanTip => 'As NIC das VM podem levar etiqueta VLAN';

  @override
  String get virtNetNatTip =>
      'Através do host: as VM saem, de fora não se entra';

  @override
  String get virtNetRoutedTip =>
      'Encaminhado pelo host sem NAT: a LAN precisa de uma rota de volta';

  @override
  String get virtNetIsolatedTip => 'Só as VM e o host comunicam entre si';

  @override
  String get virtNetBridgedTip =>
      'As VM ligam-se a uma bridge do host, na rede física';

  @override
  String get virtNetNew => 'Nova rede';

  @override
  String get virtNetNewBridge => 'Nova Linux bridge';

  @override
  String get virtNetVirtual => 'Rede virtual';

  @override
  String get virtNetDelete => 'Eliminar rede';

  @override
  String virtNetDeleteAsk(String name) {
    return 'Eliminar a rede $name? É parada e a definição removida.';
  }

  @override
  String virtNetDeleteAskPve(String name, String node) {
    return 'Remover a bridge $name de $node? Sai agora da configuração pendente, e do host quando esta for aplicada.';
  }

  @override
  String virtNetInUse(int count) {
    return 'VM ligadas: $count. Não pode ser eliminada.';
  }

  @override
  String virtNetStopAsk(String name, int count) {
    return 'Parar $name? As $count VM ligadas perdem a rede até voltar a iniciar.';
  }

  @override
  String get virtNetInactivePve =>
      'Inativo: uma bridge nova espera na configuração pendente até ser aplicada.';

  @override
  String get virtNetPveApplyNote =>
      'Guardado como alteração pendente: tem efeito quando a configuração for aplicada (ifreload -a).';

  @override
  String get virtNetPendingSaved =>
      'Guardado como pendente: aplique a configuração para ter efeito';

  @override
  String virtNetPendingTitle(String node) {
    return 'Alterações de rede pendentes em $node';
  }

  @override
  String get virtNetPendingTip =>
      'O PVE guarda as alterações de rede em interfaces.new até serem aplicadas.';

  @override
  String get virtNetPendingShow => 'Ver alterações';

  @override
  String get virtNetApply => 'Aplicar configuração';

  @override
  String virtNetApplyAsk(String node) {
    return 'Aplicar a configuração de rede pendente em $node? O PVE recarrega a rede do host (ifreload -a): um erro pode deixar o host inacessível.';
  }

  @override
  String virtNetRevertAsk(String node) {
    return 'Descartar a configuração de rede pendente em $node?';
  }

  @override
  String get pveTokenTipStorage =>
      'Gerir o armazenamento requer Datastore.Allocate em /storage (adicionar, desativar, remover), Datastore.AllocateSpace (volumes) e Datastore.AllocateTemplate (carregamentos); as Linux bridges e aplicar a configuração de rede requerem Sys.Modify no nó.';

  @override
  String get virtCreateUnnamed => 'Sem nome';

  @override
  String get virtCreateNotChosen => 'Não escolhido';

  @override
  String get virtCreateKindVmSub => 'qm · uma máquina virtual KVM completa';

  @override
  String get virtCreateKindLxcSub =>
      'pct · partilha o kernel do host, mais leve';

  @override
  String get virtCloudImage => 'Imagem cloud';

  @override
  String get virtCloudImageTip =>
      'Esta é uma imagem de disco com o sistema instalado. Ao criar a VM, ela será copiada e ampliada até o tamanho definido em Armazenamento; o cloud-init fará a configuração na primeira inicialização. A imagem original não será alterada.';

  @override
  String get virtNoCloudImagesLibvirt =>
      'Nenhuma imagem de nuvem disponível. Envie uma imagem qcow2 ou raw ao pool de armazenamento e confirme que nenhuma VM a está usando.';

  @override
  String get virtNoCloudImagesPve =>
      'Nenhuma imagem de nuvem disponível. Envie uma imagem qcow2, raw ou vmdk para um armazenamento com tipo de conteúdo Import (requer PVE 8.2 ou posterior).';

  @override
  String get virtCreateWindowsTitle => 'O Windows 11 exige UEFI e TPM 2.0';

  @override
  String get virtCreateWindowsBody => 'Escolha UEFI e ative o TPM acima.';

  @override
  String get virtCreateWindowsNoTpm =>
      'Este host não tem TPM por software (swtpm): instale-o para dar um à VM.';

  @override
  String virtCreateImageSize(String size) {
    return 'A imagem tem $size: o disco tem de ser pelo menos desse tamanho.';
  }

  @override
  String get virtCreateImageMissing => 'Escolha uma imagem cloud.';

  @override
  String get virtCreateIncomplete =>
      'Preencha primeiro todos os campos marcados em laranja.';

  @override
  String virtCreateOn(String host) {
    return 'Criado em $host';
  }

  @override
  String get virtCiTip =>
      'Crie uma conta com privilégios sudo. O login pode usar senha, chave SSH ou ambos.';

  @override
  String get virtCiUserInvalid =>
      'Minúsculas, dígitos, _ e -, a começar por uma letra ou _';

  @override
  String get virtCiCredentialsMissing =>
      'Defina uma palavra-passe ou uma chave SSH.';

  @override
  String get virtCiHostnamePve => 'O nome de anfitrião é o nome da VM.';

  @override
  String get virtCiStatic => 'Estático';

  @override
  String get virtCiAddressInvalid =>
      'Um endereço IPv4 com prefixo, como 10.0.0.5/24';

  @override
  String get virtCiGatewayInvalid => 'Um endereço IPv4, como 10.0.0.1';

  @override
  String get virtCiDnsFromDhcp => 'Vazio: do DHCP';

  @override
  String get virtCiDnsInvalid =>
      'Endereços IP, separados por espaços ou vírgulas';

  @override
  String get virtCiSearch => 'Domínio de pesquisa';

  @override
  String get virtCiSeedNote =>
      'As configurações são gravadas em um pequeno arquivo ISO e conectado como CD-ROM. O arquivo também é excluído ao remover a VM. Somente o hash da senha é armazenado.';

  @override
  String get virtCiNoToolTitle =>
      'Não há ferramenta no host para criar os dados do cloud-init';

  @override
  String virtCiNoToolBody(String tools) {
    return 'Instale uma das ferramentas $tools no host. Sem isso, o cloud-init não poderá gerar a configuração e não haverá uma conta para login após a inicialização.';
  }

  @override
  String get virtHwCloudInitNote =>
      'O que o cloud-init lê no primeiro arranque. Não é um meio de instalação: nada a inserir aqui.';

  @override
  String get virtHwCdromLater =>
      'Enquanto está a correr, a unidade é adicionada no próximo arranque (SATA e IDE não aceitam a quente).';

  @override
  String virtCreateDiskKept(String size) {
    return 'O disco ficou com $size, o tamanho da própria imagem, mais do que o pedido: um disco nunca é cortado abaixo do sistema que contém.';
  }

  @override
  String get virtCiEditTip =>
      'Configure o cloud-init desta VM, incluindo uma conta com sudo, método de login, nome do host e endereço.';

  @override
  String get virtCiForeignTitle =>
      'Este seed contém mais do que esta app escreve';

  @override
  String get virtCiForeignBody =>
      'Configurações gravadas por outras ferramentas, como pacotes, comandos e outras contas, não aparecem aqui. Ao salvar, o seed será substituído pelas configurações desta página.';

  @override
  String get virtCiPasswordKept => 'Definida. Deixe vazio para a manter';

  @override
  String get virtCiRemovePassword => 'Remover a palavra-passe';

  @override
  String get virtCiRemovePasswordNote => 'Iniciar sessão só com chave SSH';

  @override
  String get virtCiKeysAdded =>
      'As chaves são adicionadas à conta. Removê-las daqui não as exclui do sistema; faça isso separadamente. Alterar o nome de usuário cria uma nova conta e mantém a antiga.';

  @override
  String get virtCiEffectTitle => 'Aplica-se no próximo arranque';

  @override
  String get virtCiEffectLibvirt =>
      'Guardar escreve um seed novo com um ID de instância novo.';

  @override
  String get virtCiEffectPve =>
      'O PVE regrava a unidade cloud-init imediatamente. O ID da instância é gerado com base nessas configurações, então qualquer alteração cria um novo ID.';

  @override
  String get virtCiNewInstance =>
      'No próximo arranque, o cloud-init trata o sistema como uma instância nova: volta a definir o nome do host, cria a conta se faltar, define a palavra-passe, adiciona as chaves e reescreve a configuração de rede. Também gera chaves de host SSH novas, por isso os clientes SSH avisam que a chave do host mudou. Nada muda antes desse arranque.';

  @override
  String get virtCiSaved => 'Guardado. Aplica-se no próximo arranque.';

  @override
  String get virtSnapshotExternal => 'Apenas discos em execução';

  @override
  String get virtSnapshotExternalTip =>
      'A VM continua em execução. Cada disco recebe uma camada qcow2 no pool escolhido, e a VM continua usando essa cadeia de snapshots.';

  @override
  String get virtSnapshotFormInternal => 'Interna (na imagem)';

  @override
  String get virtSnapshotOverlayPool => 'Pool de sobreposição';

  @override
  String get virtSnapshotOverlayBeside => 'Ao lado de cada disco';

  @override
  String get virtSnapshotExternalNoMemory =>
      'Um snapshot externo nunca guarda a memória: o convidado não é parado.';

  @override
  String get virtSnapshotChain => 'Cadeia de discos';

  @override
  String virtSnapshotChainDepth(String count) {
    return '$count camadas';
  }

  @override
  String get virtSnapshotChainFile => 'Ficheiro';

  @override
  String get virtSnapshotChainActive => 'Em uso agora';

  @override
  String get virtSnapshotChainBase => 'Imagem base';

  @override
  String get virtSnapshotNoSupport =>
      'O armazenamento do convidado não suporta snapshots, por isso nenhum pode ser criado.';

  @override
  String get virtSnapshotRevertChain =>
      'Restaurar um snapshot da cadeia mescla a camada ativa à imagem e torna os snapshots posteriores inutilizáveis. Somente o snapshot mais recente pode ser restaurado.';

  @override
  String get virtSnapshotRevertHasChildren =>
      'Recusado enquanto um snapshot posterior assentar neste.';

  @override
  String get virtSnapshotDiff => 'Diferenças face a agora';

  @override
  String get virtSnapshotDiffNone =>
      'A configuração não mudou desde este snapshot.';

  @override
  String get virtSnapshotDiffShow => 'Comparar com agora';

  @override
  String get virtSnapshotDiffGroupCpu => 'Processador';

  @override
  String get virtSnapshotDiffGroupMemory => 'Memória';

  @override
  String get virtSnapshotDiffGroupDisks => 'Discos';

  @override
  String get virtSnapshotDiffGroupNic => 'Interfaces';

  @override
  String get virtSnapshotDiffGroupFirmware => 'Firmware';

  @override
  String get virtSnapshotDiffGroupBoot => 'Arranque';

  @override
  String get virtSnapshotDiffGroupOther => 'Outros';

  @override
  String virtSnapshotDiffValue(String after, String before) {
    return '$before → $after';
  }

  @override
  String get virtSnapshotDiffRemoved => 'removido';

  @override
  String get virtSnapshotDiffAdded => 'adicionado';

  @override
  String virtSnapshotDiffAsk(String snapshot) {
    return 'O que muda ao reverter para $snapshot:';
  }

  @override
  String virtSnapshotDiffHost(String error) {
    return 'O anfitrião não pôde dizer o que difere: $error';
  }

  @override
  String virtSnapshotExternalExists(String count) {
    return 'O convidado já está em $count camadas; este snapshot adiciona mais uma.';
  }

  @override
  String get virtToTemplate => 'Converter em modelo';

  @override
  String get virtToTemplateNote =>
      'Um modelo não pode ser iniciado nem voltar a ser um convidado. Os seus discos tornam-se imagens base, que um clone ligado partilha.';

  @override
  String virtToTemplateConfirm(String name) {
    return 'Converter $name em modelo?';
  }

  @override
  String get virtToTemplateIrreversible =>
      'Isto não pode ser desfeito: um modelo não pode voltar a ser um convidado.';

  @override
  String get virtToTemplateStopped => 'Desligue-o primeiro.';

  @override
  String get virtToTemplateSnapshots =>
      'Um convidado com snapshots não pode tornar-se um modelo.';

  @override
  String virtTemplateCreated(String name) {
    return '$name é agora um modelo';
  }

  @override
  String get virtTemplateTip => 'Um modelo só é executado depois de clonado.';

  @override
  String get virtCloneStorageSame => 'Igual à origem';

  @override
  String get virtCloneNodeSame => 'Igual à origem';

  @override
  String get virtCloneStorageContent =>
      'Este armazenamento não guarda discos de VM.';

  @override
  String get virtCloneStorageShared =>
      'Copiar para outro nó exige armazenamento partilhado.';

  @override
  String get virtCloneNodeUnknown => 'Este host não tem esse nó.';

  @override
  String get virtCloneLinkedTarget =>
      'Um clone ligado partilha os discos do modelo, por isso não pode indicar armazenamento nem nó.';

  @override
  String get virtBackupJobs => 'Tarefas de cópia';

  @override
  String get virtBackupJobsNone =>
      'Nenhuma tarefa de cópia agendada. Adicione uma para copiar convidados periodicamente.';

  @override
  String get virtBackupJobNew => 'Nova tarefa';

  @override
  String get virtBackupJobRun => 'Executar agora';

  @override
  String get virtBackupJobRunAsk => 'Iniciar esta tarefa de cópia agora?';

  @override
  String virtBackupJobDeleteAsk(String id) {
    return 'Eliminar a tarefa de cópia $id? As cópias feitas ficam.';
  }

  @override
  String get virtBackupJobSaved => 'Tarefa guardada';

  @override
  String get virtBackupJobDeleted => 'Tarefa eliminada';

  @override
  String get virtBackupJobStarted => 'Tarefa de cópia iniciada';

  @override
  String get virtBackupSchedule => 'Agendamento';

  @override
  String get virtBackupScheduleHelp =>
      'Um subconjunto dos eventos de calendário do systemd: 02:30, mon..fri 02:30, sat 03:00, daily, hourly, */15.';

  @override
  String get virtBackupScheduleInvalid => 'O host não aceita este agendamento.';

  @override
  String virtBackupScheduleNext(String times) {
    return 'Próximas execuções: $times';
  }

  @override
  String get virtBackupSelection => 'Convidados';

  @override
  String get virtBackupSelectionAll => 'Todos os convidados';

  @override
  String get virtBackupSelectionList => 'Convidados selecionados';

  @override
  String get virtBackupSelectionNone => 'Escolha pelo menos um convidado.';

  @override
  String get virtBackupMail => 'Notificação';

  @override
  String get virtBackupNotesTemplate => 'Notas da cópia';

  @override
  String virtBackupNotesTemplateTip(String vars) {
    return 'As notas são adicionadas a cada cópia da tarefa. São substituídos: $vars.';
  }

  @override
  String get virtBackupPrune => 'Retenção';

  @override
  String get virtBackupPruneTip =>
      'As opções de retenção da PVE, p. ex. keep-last=7,keep-daily=4. Vazio: as do armazenamento ou do nó.';

  @override
  String get virtBackupJobNode => 'Nó';

  @override
  String get virtBackupJobNodeAny => 'Todos os nós';

  @override
  String get virtBackupEnabled => 'Ativada';

  @override
  String get virtBackupOptions => 'Opções';

  @override
  String get virtBackupProtect => 'Proteger';

  @override
  String get virtBackupProtectTip =>
      'Uma cópia protegida não é eliminada pela retenção e não pode ser apagada enquanto estiver protegida.';

  @override
  String get virtBackupEditNotes => 'Notas';

  @override
  String get virtBackupSaveNotes => 'Guardar';

  @override
  String get virtBackupEdited => 'Cópia atualizada';

  @override
  String get virtBackupRestoreStorage => 'Restaurar para armazenamento';

  @override
  String get virtBackupRestoreStorageSame => 'Como na cópia';

  @override
  String get virtCloneStorageMissing =>
      'Nenhum armazenamento deste nó guarda discos de VM.';

  @override
  String get virtBackupCompress => 'Compressão';

  @override
  String get virtBackupUnprotect => 'Remover proteção';

  @override
  String get virtBackupModeStops =>
      'suspend e stop interrompem um convidado em execução durante a cópia.';

  @override
  String get virtBackupScheduleValidate => 'Verificar com o host';

  @override
  String virtBackupSelected(int count) {
    return '$count selecionados';
  }

  @override
  String get virtBackupExcludeTip =>
      'Todos os convidados do nó são incluídos. Desative um para o excluir.';

  @override
  String virtNetEditAsk(int count) {
    return 'A rede em execução não muda até a reinicialização. Reiniciar desconectará temporariamente $count VMs conectadas.';
  }

  @override
  String get virtNetEditAskNoGuest =>
      'A rede em execução não muda até a reinicialização.';

  @override
  String get virtNetEditRestart => 'Reiniciar para aplicar agora';

  @override
  String get virtNetEditRestartNote =>
      'As VM ligadas perdem a rede enquanto reinicia.';

  @override
  String get virtNetEditPending =>
      'A definição tem uma alteração que a rede em execução ainda não aplicou.';

  @override
  String get virtNetRestart => 'Reiniciar';

  @override
  String virtNetRestartAsk(String name, int count) {
    return 'Reiniciar $name? As VM ligadas ($count) perdem a rede até ela voltar.';
  }

  @override
  String virtNetRestartAskNone(String name) {
    return 'Reiniciar $name? Não há nada ligado.';
  }

  @override
  String get virtNetHosts => 'Endereços estáticos';

  @override
  String get virtNetHostAdd => 'Adicionar um endereço';

  @override
  String get virtNetHostMac => 'MAC';

  @override
  String get virtNetHostIp => 'Endereço';

  @override
  String get virtNetHostName => 'Nome (opcional)';

  @override
  String get virtNetHostEmpty =>
      'Nenhum endereço IP fixo foi atribuído a um MAC; todas as VMs receberão um IP do intervalo DHCP.';

  @override
  String get virtNetHostOthers => 'As demais VMs recebem um do intervalo DHCP.';

  @override
  String get virtNetHostInvalid =>
      'Um MAC, endereço ou nome que o host recusaria, ou o mesmo MAC duas vezes.';

  @override
  String get virtNetManagementIface =>
      'Esta interface tem o endereço do próprio host. Editá-la ou aplicá-la cortaria o acesso ao host.';

  @override
  String get virtNetManagementTip =>
      'Esta interface transporta o tráfego de gerenciamento do host ou está abaixo da interface de gerenciamento. O app não a modifica.';

  @override
  String get virtNetPhysicalTip =>
      'Uma interface física é do próprio host: a app só edita bridges.';

  @override
  String get virtNetVlanAware => 'Com suporte a VLAN';

  @override
  String get virtCiExpire => 'A palavra-passe expira';

  @override
  String get virtCiExpireNote =>
      'O primeiro início de sessão com ela tem de definir uma nova. Só libvirt: o PVE escreve \"expire: false\" e não tem opção para isso.';

  @override
  String get virtCiSearchHint => 'lab.example dev.lab.example';

  @override
  String get virtCiSearchTip =>
      'Vários, separados por um espaço; o resolv.conf mantém os primeiros.';

  @override
  String virtCiNicsTip(int count) {
    return '$count NIC na configuração de rede do seed; o formulário edita a primeira.';
  }

  @override
  String get virtUsbByVendor => 'Por fabricante e produto';

  @override
  String get virtUsbByAddress => 'Por endereço';

  @override
  String get virtUsbAddressTip =>
      'O dispositivo segue este endereço: o que estiver ligado aí é entregue à VM. O libvirt identifica um hostdev USB pelo número de bus e de dispositivo.';

  @override
  String virtUsbPortNote(int bus, String port) {
    return 'bus $bus · porta $port';
  }

  @override
  String get virtSbUnsupported =>
      'Os descritores de firmware do host não têm firmware Secure Boot com chaves inscritas, por isso um domínio com ele não arranca.';

  @override
  String get virtCreateSecureBoot => 'Secure Boot';

  @override
  String get virtCreateSecureBootNote =>
      'Só arrancam kernels e carregadores de arranque assinados.';

  @override
  String virtUsbAddressNote(int bus, int device) {
    return 'bus $bus · dispositivo $device';
  }

  @override
  String get virtHwRevertPendingTitle => 'Descartar as alterações pendentes';

  @override
  String virtHwRevertPendingBody(String name) {
    return '$name volta ao que está a executar: a definição é reescrita a partir da que está em execução, e o próximo arranque recebe exatamente o que este tem. O ficheiro NVRAM e o firmware ficam como estão.';
  }

  @override
  String virtHwRevertAllAsk(String name) {
    return 'Descartar todas as alterações à espera do próximo arranque de $name?';
  }

  @override
  String get virtBackupPlanNew => 'Novo plano';

  @override
  String get virtBackupPlanNewTip =>
      'Um agendamento que faz backup apenas deste convidado.';

  @override
  String virtBackupPlanOthers(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Também faz backup de $count outros convidados',
      one: 'Também faz backup de 1 outro convidado',
      zero: 'Nenhum outro convidado',
    );
    return '$_temp0';
  }

  @override
  String get reduceMotion => 'Reduzir movimento';

  @override
  String get copyLink => 'Copiar link';

  @override
  String funcNeedsAgentHttps(String func) {
    return '$func requer uma conexão HTTPS com este Monitor. Como alternativa, permita HTTP tanto no Monitor quanto no app.';
  }

  @override
  String get monitorAccess => 'Acesso';

  @override
  String get monitorChangePassword => 'Alterar senha';

  @override
  String get monitorNewPassword => 'Nova senha';

  @override
  String get monitorCurrentPassword => 'Sua senha atual';

  @override
  String get monitorPasswordTooShort => 'Pelo menos 8 caracteres';

  @override
  String get monitorPasswordMismatch => 'As senhas não coincidem';

  @override
  String get monitorErrReauth => 'Sua senha estava errada.';

  @override
  String get monitorPasswordNotSaved =>
      'A senha foi alterada no Monitor, mas o app não conseguiu salvá-la. Atualize a senha do Monitor nas configurações deste servidor.';

  @override
  String get firewall => 'Firewall';

  @override
  String get firewallLinuxOnly =>
      'A gestão da firewall suporta servidores Linux com ufw ou firewalld.';

  @override
  String get firewallNeedsRoot =>
      'Ler as regras da firewall requer root. Introduza a palavra-passe do sudo para continuar.';

  @override
  String get firewallIncoming => 'Entrada';

  @override
  String get firewallOutgoing => 'Saída';

  @override
  String get firewallRouted => 'Encaminhado';

  @override
  String get firewallDefaultPolicy => 'Política predefinida';

  @override
  String get firewallLogging => 'Registo';

  @override
  String get firewallRules => 'Regras';

  @override
  String get firewallRule => 'Regra';

  @override
  String get firewallAddRule => 'Adicionar regra';

  @override
  String get firewallAnywhere => 'Qualquer lugar';

  @override
  String firewallFromFmt(String source) {
    return 'de $source';
  }

  @override
  String get firewallFrom => 'De';

  @override
  String get firewallTo => 'Para';

  @override
  String get firewallProtocol => 'Protocolo';

  @override
  String get firewallInterface => 'Interface';

  @override
  String get firewallComment => 'Comentário';

  @override
  String get firewallAppProfile => 'Perfil de aplicação';

  @override
  String get firewallPrepend => 'Colocar antes de todas as outras regras';

  @override
  String get firewallIpv6Off =>
      'O IPv6 está desativado (IPV6=no): as regras v6 não são carregadas.';

  @override
  String get firewallReload => 'Recarregar';

  @override
  String get firewallNothingMatched =>
      'Introduza uma porta, um perfil de aplicação, um endereço ou uma interface.';

  @override
  String get firewallInvalidPort =>
      'Porta inválida. Use 22, 80,443 ou 6000:6010.';

  @override
  String get firewallTooManyPorts =>
      'No máximo 15 portas; um intervalo conta como duas.';

  @override
  String get firewallPortsNeedProtocol =>
      'Uma lista ou intervalo de portas requer tcp ou udp.';

  @override
  String get firewallInvalidAddress =>
      'Endereço inválido. Use um endereço IP ou uma rede como 192.168.1.0/24.';

  @override
  String get firewallMixedIpVersions =>
      'De e Para têm de ser ambos IPv4 ou ambos IPv6.';

  @override
  String get firewallInvalidInterface => 'Nome de interface inválido.';

  @override
  String get firewallInvalidComment =>
      'O comentário não pode conter \' nem quebras de linha.';

  @override
  String get firewallInvalidProtocol => 'Protocolo não suportado.';

  @override
  String get firewallInterfaceIn => 'Interface de entrada';

  @override
  String get firewallInterfaceOut => 'Interface de saída';

  @override
  String get firewallSourcePort => 'Porta de origem';

  @override
  String get firewallMoreOptions => 'Mais opções';

  @override
  String get firewallNoneInstalled =>
      'Nem o ufw nem o firewalld estão instalados neste servidor. Instale um deles com o gestor de pacotes do sistema, por exemplo `apt install ufw` ou `dnf install firewalld`.';

  @override
  String get firewallKeepAccess =>
      'Manter primeiro abertas as portas desta app';

  @override
  String firewallWillRefuseFmt(String access) {
    return '$access: as novas ligações desta app serão recusadas. A ligação em uso mantém-se até cair.';
  }

  @override
  String firewallMayRefuseFmt(String access) {
    return '$access: novas conexões com este app podem ser recusadas dependendo do IP de origem ou da interface de rede de entrada. O app não consegue prever isso.';
  }

  @override
  String firewallRateLimitedFmt(String access) {
    return '$access: as ligações terão limite de frequência. Um endereço que abra 6 ou mais em 30 segundos é recusado, e esta app pode voltar a ligar-se com essa frequência.';
  }

  @override
  String get firewallConflict =>
      'O ufw e o firewalld estão ambos ativos. Ambos escrevem as regras do kernel, e o último a carregar decide o que passa.';

  @override
  String get firewallDefaultZone => 'Zona predefinida';

  @override
  String get firewallZone => 'Zona';

  @override
  String get firewallTarget => 'Destino';

  @override
  String get firewallMasquerade => 'Mascaramento';

  @override
  String get firewallServices => 'Serviços';

  @override
  String get firewallPorts => 'Portas';

  @override
  String get firewallSources => 'Origens';

  @override
  String get firewallInterfaces => 'Interfaces';

  @override
  String get firewallRichRules => 'Regras avançadas';

  @override
  String get firewallForwardPorts => 'Portas reencaminhadas';

  @override
  String get firewallRuntimeOnly => 'só runtime';

  @override
  String get firewallPermanentOnly => 'só permanent';

  @override
  String get firewallThisConnection => 'esta ligação';

  @override
  String get firewallDefaultTag => 'predefinida';

  @override
  String get firewallDrift =>
      'O que está em vigor difere do que está guardado. Um reload ou um reinício substitui-o pela configuração guardada.';

  @override
  String firewallDriftLockoutFmt(String access) {
    return 'Após um reload ou um reinício, $access será recusado: a configuração guardada não o deixa passar.';
  }

  @override
  String get firewallSaveRuntime => 'Guardar como permanent';

  @override
  String get firewallReloadLoses =>
      'As alterações não guardadas como permanent serão perdidas.';

  @override
  String get firewallPanic =>
      'O modo panic está ativo: todos os pacotes são descartados.';

  @override
  String get firewallPanicOff => 'Desativar o modo panic';

  @override
  String get firewallStoppedNote =>
      'O firewalld está parado. As alterações são guardadas e aplicam-se quando arrancar.';

  @override
  String get firewallInvalidSource =>
      'Origem inválida. Use um endereço, uma rede como 192.168.1.0/24, ipset:NOME ou um endereço MAC.';

  @override
  String get firewallInvalidRichRule =>
      'Uma rich rule começa por \"rule\" e ocupa uma só linha.';

  @override
  String get firewallInvalidForwardPort =>
      'Use port=80:proto=tcp:toport=8080, com toport, toaddr ou ambos.';

  @override
  String get virtCreateVmidInvalid => 'Um VMID de 100 a 999999999.';

  @override
  String get virtCreateNodeOffline => 'Esse nó não está online.';

  @override
  String get virtCreateMediaMissing =>
      'Essa mídia de instalação não está neste host.';

  @override
  String get virtCreateNetworkMissing =>
      'Um novo convidado não pode usar essa rede.';

  @override
  String get virtCreateNotOffered =>
      'Este host não oferece isso para uma nova VM.';

  @override
  String get virtCreateSecureBootNeedsUefi => 'Secure Boot requer UEFI.';

  @override
  String get virtGuestNotStopped => 'Desligue-o primeiro.';

  @override
  String get virtGuestIsTemplate => 'Já é um modelo.';

  @override
  String get virtCreateImageBigger =>
      'A imagem é maior que o disco: faça o disco pelo menos do mesmo tamanho.';

  @override
  String get virtBackupIssueStorage =>
      'Esse armazenamento não guarda backups neste nó.';

  @override
  String get virtBackupIssueOption =>
      'Não é um modo ou compressão que o PVE aceite.';

  @override
  String get virtBackupIssueNodeOffline => 'O nó da tarefa não está online.';

  @override
  String get programWaiting => 'Aguardando sua ação';

  @override
  String get programWaitingPermission => 'Aguardando sua aprovação';

  @override
  String get programWaitingQuestion => 'Aguardando sua resposta';

  @override
  String get programWaitingAuth => 'Aguardando seu login';

  @override
  String get programStatus => 'Status do programa';

  @override
  String get programIdle => 'Inativo';

  @override
  String get programThisShell => 'Este shell';

  @override
  String get programProgress => 'Progresso';

  @override
  String get programCommandRunning => 'Um comando está em execução';

  @override
  String get programCommandSucceeded =>
      'O último comando foi concluído com sucesso';

  @override
  String programCommandFailed(int code) {
    return 'O último comando terminou com o código $code';
  }

  @override
  String get programStatusAlerts =>
      'Notificar quando um programa precisar de você';

  @override
  String get programStatusAlertsTip =>
      'Para um terminal fora de vista: quando um programa informar que está aguardando você, que terminou ou falhou (OSC 7501, OSC 9;4), ou quando terminar um comando que foi executado por 30 segundos ou mais (OSC 133).';

  @override
  String get termLineHeight => 'Altura da linha';

  @override
  String get termLineHeightTip =>
      'O espaço ocupado por uma linha do terminal, como múltiplo do tamanho da fonte, de 1,0 a 2,0. Assim como o tamanho da fonte, isso altera quantas linhas cabem.';

  @override
  String get termFontTip =>
      'Sem um arquivo de fonte selecionado, o terminal usa a fonte monoespaçada do sistema e, para os glifos ausentes, fontes com glifos CJK e emoji.';

  @override
  String get termPalette => 'Paleta';

  @override
  String get termPaletteLight => 'Paleta clara';

  @override
  String get termPaletteDark => 'Paleta escura';

  @override
  String get termPaletteTip =>
      'Importe paletas do Windows Terminal, iTerm2 ou JSON do ServerBox. Pacotes de tema (.fsbt) não alteram as cores do terminal.';

  @override
  String get termPaletteApplyBoth => 'Aplicar a claro e escuro';

  @override
  String termPaletteShowAll(int count) {
    return 'Mostrar tudo ($count)';
  }

  @override
  String get termPaletteCollapse => 'Mostrar menos';

  @override
  String get termPaletteDragHere => 'Arraste aqui';

  @override
  String get termPaletteFileTooLarge => 'O arquivo de paleta é muito grande.';

  @override
  String termPaletteLimitReached(int max) {
    return 'Número máximo de paletas importadas ($max) atingido. Exclua primeiro uma paleta personalizada.';
  }

  @override
  String get termPaletteEmptyFile => 'O arquivo de paleta está vazio.';

  @override
  String get termPaletteBinaryUnsupported =>
      'Este arquivo não é texto UTF-8. Arquivos .itermcolors binários não são suportados; exporte como XML .itermcolors ou JSON.';

  @override
  String get termPaletteUnsupportedFormat =>
      'Não é uma paleta de terminal ServerBox, esquema do Windows Terminal nem arquivo de cores do iTerm2.';

  @override
  String termPaletteUnsupportedVersion(String version) {
    return 'Versão de paleta não suportada ($version).';
  }

  @override
  String get termPaletteMissingLightDark =>
      'Uma paleta ServerBox deve conter mapas de cores escuro e claro.';

  @override
  String get termPaletteNoWtSchemes =>
      'Nenhum esquema válido do Windows Terminal encontrado neste arquivo.';

  @override
  String termPaletteInvalidColor(String key) {
    return 'Cor \"$key\" ausente ou inválida.';
  }

  @override
  String termPaletteUnsupportedColorSpace(String space) {
    return 'Espaço de cor do iTerm2 não suportado \"$space\". Apenas sRGB e Calibrated são suportados.';
  }

  @override
  String get termFollowAppBg => 'Seguir o fundo do tema do app';

  @override
  String get termFollowAppBgTip =>
      'Usa a cor de fundo do tema do app em vez da paleta quando ambos estão no mesmo modo claro ou escuro.';

  @override
  String get netSpeed => 'Velocidade de rede';

  @override
  String get inRange => 'no período';

  @override
  String threadsFmt(int count) {
    return '$count threads';
  }

  @override
  String get workspace => 'Espaço de trabalho';

  @override
  String get workspaceTroubleshoot => 'Diagnóstico';

  @override
  String workspaceNotConnected(String server) {
    return '$server não está conectado';
  }

  @override
  String get workspaceConnectHint =>
      'Este servidor está definido para não se ligar ao iniciar.';

  @override
  String workspaceAllTabs(int count) {
    return 'Todas as abas ($count)';
  }

  @override
  String get workspaceAsleep => 'Não conectado';

  @override
  String workspaceClosed(String what) {
    return '$what fechado';
  }

  @override
  String get workspaceClosePane => 'Fechar painel';

  @override
  String get workspaceClosePaneHint =>
      'Fecha todas as abas dele; pode ser desfeito';

  @override
  String get workspaceDropLeft => 'Esquerda';

  @override
  String get workspaceDropRight => 'Direita';

  @override
  String get workspaceDropTop => 'Acima';

  @override
  String get workspaceDropBottom => 'Abaixo';

  @override
  String get workspaceDropMerge => 'Juntar a este painel';

  @override
  String get workspaceEmpty => 'Espaço de trabalho vazio';

  @override
  String get workspaceEmptyTemplate =>
      'Um espaço de trabalho vazio não tem layout para salvar';

  @override
  String workspaceFromTemplate(String template, String server) {
    return 'Novo espaço de trabalho a partir de “$template” em $server';
  }

  @override
  String get workspaceHidden => 'Oculto';

  @override
  String get workspaceMaximize => 'Maximizar';

  @override
  String workspaceMaximized(int pane, int hidden) {
    return 'Painel $pane maximizado, $hidden ocultos';
  }

  @override
  String workspaceMaximizeHint(String keys) {
    return '$keys, ou clique duas vezes na barra de abas';
  }

  @override
  String get workspaceNewEmpty => 'Novo espaço de trabalho vazio';

  @override
  String get workspaceNewPane => 'Novo painel';

  @override
  String get workspaceNewTab => 'Nova aba';

  @override
  String get workspaceNewTabFocused => 'Nova aba · no painel em foco';

  @override
  String get workspaceNoMatch => 'Nenhum resultado';

  @override
  String get workspaceNothingToReopen => 'Nada para reabrir';

  @override
  String workspacePane(int index) {
    return 'Painel $index';
  }

  @override
  String get workspacePaneActions => 'Ações do painel';

  @override
  String workspacePaneCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count painéis',
      one: '1 painel',
    );
    return '$_temp0';
  }

  @override
  String get workspacePanes => 'Painéis';

  @override
  String workspacePanesHead(String workspace) {
    return '$workspace · dois painéis são exibidos; o tocado recebe o foco';
  }

  @override
  String workspacePaneTabs(int index) {
    return 'Abas do painel $index';
  }

  @override
  String workspacePickView(String server) {
    return 'Nova aba em $server · escolha uma visualização';
  }

  @override
  String get workspaceQuickOpen => 'Abertura rápida';

  @override
  String get workspaceQuickOpenHead =>
      'Abertura rápida · Enter abre o primeiro';

  @override
  String get workspaceQuickOpenHint =>
      'Servidores, visualizações, abas ou espaços de trabalho, ex.: db docker';

  @override
  String get workspaceRestore => 'Restaurar';

  @override
  String get workspaceSaveTemplate => 'Salvar layout como modelo';

  @override
  String get workspaceSeamTip =>
      'Arraste para redimensionar, clique duas vezes para igualar';

  @override
  String get workspaceSplitDown => 'Dividir para baixo';

  @override
  String get workspaceSplitRight => 'Dividir à direita';

  @override
  String get workspaceSwitchTo => 'Alternar para';

  @override
  String get workspaceSwitchWorkspace => 'Trocar de espaço de trabalho';

  @override
  String workspaceSyncBar(int count) {
    return 'Entrada sincronizada: o que você digita vai para os $count terminais deste espaço de trabalho';
  }

  @override
  String get workspaceSyncOff => 'Parar de sincronizar a entrada';

  @override
  String get workspaceSyncOn => 'Sincronizar a entrada em todos os terminais';

  @override
  String get workspaceSyncOnToast =>
      'Entrada sincronizada ativada: o que você digita em qualquer terminal vai para todos os terminais deste espaço de trabalho';

  @override
  String get workspaceSyncOffToast => 'Entrada sincronizada desativada';

  @override
  String workspaceTemplateOf(String workspace) {
    return 'Layout de $workspace';
  }

  @override
  String workspaceTemplateSaved(String name) {
    return 'Modelo “$name” salvo';
  }

  @override
  String get workspaceTemplatesHead =>
      'Modelos de layout · novo espaço de trabalho no servidor do painel em foco';

  @override
  String get workspaceMoveTo => 'Mover para espaço de trabalho';

  @override
  String workspaceMoved(String server, String workspace) {
    return 'Terminal $server movido para “$workspace”, ainda conectado';
  }

  @override
  String get workspaceNew => 'Novo espaço de trabalho';

  @override
  String get workspaceIntoFocused => 'No painel em foco';

  @override
  String get keybindings => 'Atalhos de teclado';

  @override
  String get kbSearchHint => 'Pesquisar comandos, teclas ou escopos';

  @override
  String get kbOnlyModified => 'Somente modificados';

  @override
  String get kbResetAll => 'Redefinir tudo para o padrão';

  @override
  String get kbResetAllAsk =>
      'Redefinir todos os atalhos desta plataforma para o padrão?';

  @override
  String get kbResetDone => 'Atalhos padrão restaurados';

  @override
  String get kbResetOne => 'Redefinir para o padrão';

  @override
  String get kbUnassigned => 'Não atribuído';

  @override
  String get kbFixed => 'Fixo';

  @override
  String get kbModified => 'Modificado';

  @override
  String get kbDefault => 'Padrão';

  @override
  String get kbFixedHint => 'Estas teclas não podem ser alteradas';

  @override
  String get kbNote =>
      'Um terminal em um espaço de trabalho deixa para o app as combinações do espaço de trabalho e as globais; as demais combinações daqui chegam ao shell. Comandos de escopos diferentes podem compartilhar uma combinação.';

  @override
  String kbCurrent(String keys, String scope) {
    return 'Atual: $keys · Escopo: $scope';
  }

  @override
  String get kbPress => 'Pressione uma combinação de teclas';

  @override
  String get kbRecordHint =>
      'Enter para confirmar, Esc para cancelar. Se o foco sair, toque na caixa acima e pressione novamente.';

  @override
  String kbConflict(String name, String scope) {
    return 'Conflita com “$name” ($scope)';
  }

  @override
  String get kbConflictNote =>
      'Ao confirmar, esta combinação é removida do comando em conflito.';

  @override
  String get kbRemove => 'Remover atalho';

  @override
  String kbChanged(String name, String keys) {
    return '“$name” agora é $keys';
  }

  @override
  String get kbScopeGlobal => 'Global';

  @override
  String get kbScopeSettings => 'Página de configurações';

  @override
  String get kbScopeServerTab => 'Aba de servidores';

  @override
  String get kbWsSplitRight => 'Espaço de trabalho: dividir à direita';

  @override
  String get kbWsSplitDown => 'Espaço de trabalho: dividir para baixo';

  @override
  String get kbWsFocusLeft => 'Espaço de trabalho: focar o painel à esquerda';

  @override
  String get kbWsFocusRight => 'Espaço de trabalho: focar o painel à direita';

  @override
  String get kbWsFocusUp => 'Espaço de trabalho: focar o painel acima';

  @override
  String get kbWsFocusDown => 'Espaço de trabalho: focar o painel abaixo';

  @override
  String get kbWsNewTab => 'Espaço de trabalho: nova aba';

  @override
  String get kbWsCloseTab => 'Espaço de trabalho: fechar aba';

  @override
  String get kbWsNextTab => 'Espaço de trabalho: próxima aba';

  @override
  String get kbWsPrevTab => 'Espaço de trabalho: aba anterior';

  @override
  String get kbWsTabs => 'Espaço de trabalho: abas do painel em foco';

  @override
  String get kbWsReopenTab => 'Espaço de trabalho: reabrir aba fechada';

  @override
  String get kbWsMaximize =>
      'Espaço de trabalho: maximizar ou restaurar painel';

  @override
  String get kbWsSync =>
      'Espaço de trabalho: sincronizar a entrada em todos os terminais';

  @override
  String get kbWsQuickOpen => 'Espaço de trabalho: abertura rápida';

  @override
  String get kbWsSwitcher => 'Espaço de trabalho: trocar de espaço de trabalho';

  @override
  String get kbHomeTab => 'Início: ir para a aba 1–9';

  @override
  String get kbAppSettings => 'Abrir configurações';

  @override
  String get kbSettingsSearch => 'Configurações: pesquisar';

  @override
  String get kbServerPrev => 'Servidores: servidor anterior';

  @override
  String get kbServerNext => 'Servidores: próximo servidor';

  @override
  String get kbServerList => 'Servidores: lista de servidores';

  @override
  String get kbServerClose => 'Servidores: fechar detalhes';

  @override
  String get storageTitle => 'Armazenamento';

  @override
  String get storageLinuxOnly =>
      'O gerenciamento de armazenamento suporta atualmente servidores Linux.';

  @override
  String get storageDisks => 'Discos';

  @override
  String get storageRaid => 'Array RAID';

  @override
  String get storagePools => 'Pools ZFS';

  @override
  String get storageNoFilesystem => 'Sem sistema de ficheiros';

  @override
  String storageUsage(Object total, Object used) {
    return '$used de $total';
  }

  @override
  String storageFree(Object size) {
    return '$size livres';
  }

  @override
  String get storageBusyMounted => 'Em utilização';

  @override
  String get storageBusySwap => 'Memória swap';

  @override
  String get storageBusyRaid => 'Num array RAID';

  @override
  String get storageBusyPool => 'Num pool';

  @override
  String get storageBusyVolume => 'Contém um volume';

  @override
  String get storageBusyReadOnly => 'Só de leitura';

  @override
  String get storageBusySystem => 'Partição do sistema';

  @override
  String get storageSystemMount =>
      'O sistema usa este ponto de montagem; mantém-se montado.';

  @override
  String get storageNotMounted => 'Já não está nada montado nesse ponto.';

  @override
  String get storageMount => 'Montar';

  @override
  String get storageUnmount => 'Desmontar';

  @override
  String get storageFormat => 'Formatar';

  @override
  String get storageInitialize => 'Inicializar';

  @override
  String get storageSmartTest => 'Teste SMART';

  @override
  String get storageFilesystem => 'Sistema de ficheiros';

  @override
  String get storageLabel => 'Etiqueta';

  @override
  String get storageMountpoint => 'Ponto de montagem';

  @override
  String get storageMountPersist =>
      'Montar novamente em cada arranque (/etc/fstab)';

  @override
  String get storageMountOwn =>
      'Permitir que ServerBox escreva aqui (para cópias de segurança)';

  @override
  String get storageName => 'Nome';

  @override
  String get storageLevel => 'Nível';

  @override
  String get storageLayout => 'Disposição';

  @override
  String storagePickDevices(Object count) {
    return 'Escolha pelo menos $count dispositivos. Os dados que contêm serão perdidos.';
  }

  @override
  String get storageCreateRaid => 'Criar array RAID';

  @override
  String storageCreateRaidBody(Object devices, Object level, Object name) {
    return 'Cria /dev/$name (RAID $level) a partir de $devices. Todos os dados contidos serão perdidos.';
  }

  @override
  String get storageCreatePool => 'Criar pool';

  @override
  String storageCreatePoolBody(Object devices, Object layout, Object name) {
    return 'Cria o pool $name ($layout) a partir de $devices. Todos os dados contidos serão perdidos.';
  }

  @override
  String storageFormatBody(Object device) {
    return 'Cria um novo sistema de ficheiros em $device. Todos os dados serão perdidos.';
  }

  @override
  String storageInitializeBody(Object device) {
    return 'Apaga $device e cria uma partição que ocupa o disco inteiro. Todos os dados serão perdidos.';
  }

  @override
  String storageMountBody(Object device, Object mountpoint) {
    return 'Monta $device em $mountpoint.';
  }

  @override
  String storageUnmountBody(Object mountpoint) {
    return 'Desmonta $mountpoint e deixa de o montar no arranque.';
  }

  @override
  String storageSmartTestBody(Object device) {
    return 'Inicia um autoteste curto em $device. Demora alguns minutos; o progresso e o resultado aparecem aqui.';
  }

  @override
  String get storageAddMember => 'Adicionar disco';

  @override
  String storageAddMemberBody(Object array, Object device) {
    return 'Adiciona $device a /dev/$array: substitui um membro avariado ou fica à espera como reserva. Os dados que contém serão perdidos.';
  }

  @override
  String get storageRemoveMember => 'Remover';

  @override
  String storageRemoveMemberBody(Object array, Object device) {
    return 'Marca $device como avariado e retira-o de /dev/$array. O array continua a funcionar sem ele; fica degradado se era um membro ativo.';
  }

  @override
  String get storageDeleteRaid => 'Eliminar array RAID';

  @override
  String storageDeleteRaidBody(Object array) {
    return 'Para /dev/$array e apaga as assinaturas RAID dos membros. Os dados serão perdidos.';
  }

  @override
  String get storageDestroyPool => 'Destruir pool';

  @override
  String storageDestroyPoolBody(Object name) {
    return 'Destrói o pool $name e tudo o que contém.';
  }

  @override
  String get storageScrub => 'Verificação e reparação';

  @override
  String storageScrubBody(Object name) {
    return 'Lê todo o pool $name e repara o que for possível. É executado em segundo plano.';
  }

  @override
  String get storageState => 'Estado';

  @override
  String get storageHealthy => 'Saudável';

  @override
  String get storageDegraded => 'Degradado';

  @override
  String storageSync(Object action) {
    return 'Sincronização ($action)';
  }

  @override
  String get storageFaulty => 'Avariado';

  @override
  String get storageSpare => 'Reserva';

  @override
  String get storageActive => 'Ativo';

  @override
  String get storageScan => 'Última análise';

  @override
  String storageErrors(Object count) {
    return '$count erros';
  }

  @override
  String get storageNoDisks => 'Sem discos';

  @override
  String get storageNoArrays => 'Sem arrays';

  @override
  String get storageNoPools => 'Sem pools';

  @override
  String get storageNoMdadm =>
      'O mdadm não está instalado: não é possível criar nem alterar arrays aqui.';

  @override
  String get storageNoZfs => 'O ZFS (zfsutils) não está instalado.';

  @override
  String storageTypeToConfirm(Object word) {
    return 'Escreva $word para confirmar';
  }

  @override
  String get storageConfirmationMismatch =>
      'O texto de confirmação não coincide.';

  @override
  String storageInUse(Object device) {
    return '$device está em utilização.';
  }

  @override
  String get storageHealthRead => 'Ler estado do disco';

  @override
  String get storageHealthWearing => 'Desgaste';

  @override
  String get storageHealthFailing => 'A falhar';

  @override
  String get storageHealthAsleep => 'Suspenso';

  @override
  String get storageHealthUnsupported => 'Sem SMART';

  @override
  String storageTemperature(Object value) {
    return '$value °C';
  }

  @override
  String storagePowerOn(Object hours) {
    return '$hours h ligado';
  }

  @override
  String storageBadSectors(Object count) {
    return '$count setores danificados';
  }

  @override
  String storageTesting(Object percent) {
    return 'Autoteste: faltam $percent%';
  }

  @override
  String get storageGrowPartition => 'Aumentar partição';

  @override
  String storageGrowPartitionBody(Object device) {
    return 'Amplia $device para o espaço livre adjacente. Depois, amplie o sistema de arquivos.';
  }

  @override
  String get storageEncrypt => 'Encriptar (LUKS)';

  @override
  String get storagePassphrase => 'Frase secreta';

  @override
  String get storagePassphraseAgain => 'Repetir';

  @override
  String get storagePassphraseHint =>
      'Pelo menos 8 caracteres. Sem ela, os dados não podem ser lidos: guarde-a em segurança.';

  @override
  String get storageInvalidPassphrase =>
      'A frase secreta deve ter entre 8 e 512 caracteres numa única linha.';

  @override
  String get storagePassphrasesDiffer => 'As frases secretas não coincidem.';

  @override
  String get storageEncrypted => 'Encriptado';

  @override
  String get storageLocked => 'Bloqueado';

  @override
  String get storageUnlock => 'Desbloquear';

  @override
  String storageUnlockBody(Object device) {
    return 'Abre $device com a frase secreta.';
  }

  @override
  String get storageLock => 'Bloquear';

  @override
  String storageLockBody(Object device) {
    return 'Fecha $device. O sistema de arquivos tem de ser desmontado.';
  }

  @override
  String get storageReplace => 'Substituir';

  @override
  String storageReplaceBody(Object name, Object old, Object replacement) {
    return 'Substitui $old no pool $name por $replacement. O pool copia os dados para lá; o conteúdo de $replacement será perdido.';
  }

  @override
  String get storageAttach => 'Espelhar';

  @override
  String storageAttachBody(Object existing, Object replacement) {
    return 'Espelha $existing em $replacement. O conteúdo de $replacement será perdido.';
  }

  @override
  String get storageAddSpare => 'Adicionar reserva';

  @override
  String storageAddSpareBody(Object devices, Object name) {
    return 'Adiciona $devices ao pool $name como reservas. O conteúdo será perdido.';
  }

  @override
  String get storageRemoveDevice => 'Remover';

  @override
  String storageRemoveDeviceBody(Object device, Object name) {
    return 'Retira $device do pool $name.';
  }

  @override
  String get storageOnline => 'Colocar online';

  @override
  String storageOnlineBody(Object device, Object name) {
    return 'Volta a adicionar $device ao pool $name, expandindo-o para todo o disco.';
  }

  @override
  String get storageDetails => 'Detalhes';

  @override
  String get storageAttributes => 'Atributos';

  @override
  String get storageAttrValue => 'Valor';

  @override
  String get storageAttrWorst => 'Pior';

  @override
  String get storageAttrThresh => 'Limite';

  @override
  String get storageSelfTests => 'Autotestes';

  @override
  String get storageTestShort => 'Curto';

  @override
  String get storageTestLong => 'Longo';

  @override
  String get storageTestPassed => 'Aprovado';

  @override
  String get storageTestFailed => 'Falhou';

  @override
  String get storageTestAborted => 'Interrompido';

  @override
  String storageAtHours(Object hours) {
    return 'às $hours h';
  }

  @override
  String get storageNothingToShow => 'Nada para mostrar';

  @override
  String get storageLongTest => 'Teste longo';

  @override
  String storageSmartLongTestBody(Object device) {
    return 'Inicia um autoteste longo em $device. Lê o disco inteiro: pode demorar horas num disco grande.';
  }

  @override
  String get storageMountedInside => 'Desmonte primeiro o sistema de arquivos.';

  @override
  String get storageNotRemovable =>
      'Só é possível remover aqui dispositivos de reserva ou cache.';

  @override
  String get storageNotGrowable =>
      'Este dispositivo não pode ser expandido aqui.';

  @override
  String get storageOverlapping =>
      'Escolha dispositivos que não se sobreponham.';

  @override
  String get storageInvalidDevice =>
      'O dispositivo é inválido ou não está mais disponível.';

  @override
  String get storageInvalidMountpoint => 'O ponto de montagem é inválido.';

  @override
  String get storageInvalidName => 'O nome é inválido.';

  @override
  String get storageInvalidFilesystem =>
      'O sistema de arquivos não é suportado.';

  @override
  String get storageInvalidLabel => 'O rótulo é inválido.';

  @override
  String get storageInvalidLevel =>
      'O nível RAID ou layout do pool é inválido.';

  @override
  String get storageTooFewDevices =>
      'Não foram selecionados dispositivos válidos suficientes.';

  @override
  String get storageKeyRequired => 'É necessária uma frase-passe.';

  @override
  String get storageExpand => 'Expandir';

  @override
  String storageExpandBody(Object device) {
    return 'Expande o sistema de ficheiros em $device para ocupar todo o dispositivo. Mantém-se montado.';
  }

  @override
  String get storageGrowRaid => 'Expandir';

  @override
  String storageGrowRaidBody(Object array, Object device) {
    return 'Adiciona $device a /dev/$array como mais um membro ativo. O RAID 1 ganha outro espelho; o RAID 5 e 6 ganham espaço quando a reorganização terminar, o que pode demorar horas. Depois, expanda o sistema de ficheiros. Os dados em $device serão perdidos.';
  }

  @override
  String get storageAddToPool => 'Adicionar discos';

  @override
  String storageAddToPoolBody(Object devices, Object layout, Object name) {
    return 'Adiciona $devices com a disposição $layout ao pool $name para obter mais espaço. Não podem ser retirados e os dados que contêm serão perdidos.';
  }

  @override
  String get sharingTitle => 'Partilhas';

  @override
  String get sharingSmb => 'SMB';

  @override
  String get sharingNfs => 'NFS';

  @override
  String get sharingService => 'Serviço';

  @override
  String get sharingRunning => 'Em execução';

  @override
  String get sharingStopped => 'Parado';

  @override
  String get sharingNfsServer => 'Servidor NFS';

  @override
  String get sharingNoSamba =>
      'O Samba não está instalado. Windows, macOS e Linux podem abrir partilhas SMB.';

  @override
  String get sharingNoNfs =>
      'O servidor NFS não está instalado. Linux e macOS podem montar exportações NFS.';

  @override
  String get sharingInstallSamba => 'Instalar Samba';

  @override
  String get sharingInstallSambaBody =>
      'Instala o Samba com o gestor de pacotes da máquina.';

  @override
  String get sharingInstallNfs => 'Instalar servidor NFS';

  @override
  String get sharingInstallNfsBody =>
      'Instala o servidor NFS com o gestor de pacotes da máquina.';

  @override
  String get sharingAddShare => 'Adicionar partilha';

  @override
  String get sharingAddExport => 'Adicionar exportação';

  @override
  String get sharingEdit => 'Editar';

  @override
  String get sharingRemove => 'Remover';

  @override
  String get sharingSave => 'Guardar';

  @override
  String sharingSaveSmbBody(Object name, Object path) {
    return 'Partilha $path por SMB como $name e, em seguida, recarrega o Samba.';
  }

  @override
  String sharingSaveNfsBody(Object path) {
    return 'Exporta $path por NFS e, em seguida, recarrega as exportações.';
  }

  @override
  String sharingRemoveSmbBody(Object name) {
    return 'Deixa de partilhar $name. A pasta e os ficheiros mantêm-se.';
  }

  @override
  String sharingRemoveNfsBody(Object path) {
    return 'Deixa de exportar $path. A pasta e os ficheiros mantêm-se.';
  }

  @override
  String get sharingElsewhere => 'Configurar fora do ServerBox';

  @override
  String get sharingNoShares => 'Sem partilhas SMB';

  @override
  String get sharingNoExports => 'Sem exportações NFS';

  @override
  String get sharingReadOnly => 'Só de leitura';

  @override
  String get sharingReadWrite => 'Leitura e escrita';

  @override
  String get sharingGuest => 'Convidados';

  @override
  String get sharingGuestLabel =>
      'Permitir que qualquer pessoa na rede aceda sem uma conta';

  @override
  String get sharingUsersHint =>
      'Contas autorizadas (nenhuma selecionada: todas as contas com palavra-passe SMB):';

  @override
  String get sharingFolder => 'Pasta';

  @override
  String get sharingFolderHint =>
      'Uma pasta no servidor, por exemplo, um disco montado em Armazenamento.';

  @override
  String get sharingComment => 'Descrição';

  @override
  String get sharingPasswords => 'Palavras-passe SMB';

  @override
  String get sharingPasswordsBody =>
      'O Samba mantém as suas próprias palavras-passe: defina uma para cada conta que se liga.';

  @override
  String get sharingSetPassword => 'Definir palavra-passe';

  @override
  String get sharingNewPassword => 'Nova palavra-passe SMB';

  @override
  String get sharingNewPasswordAgain => 'Repetir palavra-passe';

  @override
  String get sharingPasswordsDiffer => 'As duas palavras-passe são diferentes.';

  @override
  String get sharingClientsHint =>
      'Quem pode montar: * para todos, um anfitrião, um endereço ou uma rede como 192.168.1.0/24.';

  @override
  String get sharingClient => 'Cliente';

  @override
  String get sharingAddClient => 'Adicionar cliente';

  @override
  String get sharingSquashRoot => 'root passa a nobody';

  @override
  String get sharingSquashAll => 'Todos passam a nobody';

  @override
  String get sharingSquashNone => 'root mantém-se root';

  @override
  String sharingNotAFolder(Object path) {
    return '$path não é uma pasta no servidor.';
  }

  @override
  String sharingRefused(Object detail) {
    return 'A configuração foi recusada e a anterior foi restaurada: $detail';
  }

  @override
  String get sharingDuplicate => 'Outra partilha já usa este nome ou pasta.';

  @override
  String get sharingInvalidName =>
      'Um nome pode conter letras, números e _ . - (máximo de 32 caracteres).';

  @override
  String get sharingInvalidPath =>
      'A pasta tem de ser um caminho absoluto sem aspas, barras invertidas nem ..';

  @override
  String get sharingInvalidClient =>
      'Um cliente pode ser *, um anfitrião, um endereço ou uma rede.';

  @override
  String get sharingInvalidPassword => 'Esta palavra-passe não pode ser usada.';

  @override
  String get sharingTimeMachineOption => 'Cópias do Time Machine (Mac)';

  @override
  String get sharingRecycleOption => 'Manter ficheiros eliminados em .recycle';

  @override
  String get sharingTimeMachine => 'Time Machine';

  @override
  String get sharingRecycle => 'Reciclagem';

  @override
  String get sharingConnectedNow => 'Ligados agora';

  @override
  String get sharingNobodyConnected => 'Ninguém está ligado';

  @override
  String get sharingShowConnections => 'Mostrar ligações';

  @override
  String get sharingShowConnectionsBody => 'Lê quem está ligado como root.';

  @override
  String get sharingConnectionsLinuxOnly =>
      'O gerenciamento de compartilhamento suporta atualmente servidores Linux.';

  @override
  String get agentThisDevice => 'Este dispositivo';

  @override
  String get agentSource => 'Origem';

  @override
  String agentDeleteRemoteTip(String server) {
    return 'A tarefa será eliminada em $server.';
  }

  @override
  String get agentPlan => 'Plano';

  @override
  String get agentRemoteGone => 'Esta tarefa já não está no servidor.';

  @override
  String agentRemoteReplyHint(String server) {
    return 'Responder à tarefa em $server';
  }

  @override
  String agentRemoteStatus(String server, String status) {
    String _temp0 = intl.Intl.selectLogic(status, {
      'queued': 'Na fila',
      'running': 'Em execução',
      'waiting': 'À espera da sua resposta',
      'done': 'Concluída',
      'failed': 'Falhou',
      'cancelled': 'Parada',
      'other': '',
    });
    return '$server · $_temp0';
  }

  @override
  String agentRemoteAlways(String rule) {
    return 'Permitir sempre $rule';
  }

  @override
  String agentRemoteTypeToRun(String name) {
    return 'Escreva $name para executar';
  }

  @override
  String get agentRemoteRunAnyway => 'Executar mesmo assim';

  @override
  String agentRemoteSudoFor(String user) {
    return 'Palavra-passe de $user';
  }

  @override
  String get agentRemoteSudoWrong => 'Palavra-passe incorreta';

  @override
  String get agentRemoteSudoRemember => 'Memorizar durante 15 minutos';

  @override
  String agentNewOn(String place) {
    return 'Nova conversa: $place';
  }

  @override
  String agentRemoteNewHint(String server) {
    return 'Pergunte ao agente em $server ou atribua uma tarefa.';
  }

  @override
  String get agentModeBypassWarn =>
      'Permitir tudo: exclusões, reinicializações e alterações de configuração são executadas sem perguntar.';

  @override
  String get webApps => 'Apps web';

  @override
  String get webAppUnhealthy => 'Com falhas';

  @override
  String get webAppDown => 'Fora do ar';

  @override
  String get webAppInstalling => 'Instalando';

  @override
  String get webAppsEmpty =>
      'Ainda não há apps web. Implante-os pela App Store do painel do Monitor.';

  @override
  String get deskAppOpensInPanel => 'Abre no painel';

  @override
  String get webAppVersion => 'Versão';

  @override
  String get webAppHomepage => 'Site';

  @override
  String webAppUpdate(String version) {
    return 'A versão $version está disponível. Atualize pelo painel do Monitor.';
  }

  @override
  String noticeStackDown(String app) {
    return '$app está parado';
  }

  @override
  String noticeStackDownBody(String services) {
    return 'Não estão em execução: $services.';
  }

  @override
  String get noticeStackDownBodyEmpty => 'Nenhum contentor está em execução.';

  @override
  String noticeStackUnhealthy(String app) {
    return '$app está com problemas';
  }

  @override
  String noticeStackUnhealthyBody(String services) {
    return 'Falha na verificação de saúde: $services.';
  }

  @override
  String noticeStackBack(String app) {
    return '$app voltou a funcionar';
  }

  @override
  String get noticeStackBackBody => 'Todos os contentores estão em execução.';

  @override
  String noticeStackUpdate(String app) {
    return 'Há uma atualização disponível para $app';
  }

  @override
  String noticeStackUpdateBody(String project, String version, String current) {
    return '$project $version pode ser instalado (atual: $current).';
  }

  @override
  String noticeStorageArrayDegraded(String array) {
    return '/dev/$array está degradado';
  }

  @override
  String get noticeStorageArrayDegradedBody =>
      'Um membro falhou ou está em falta; o array funciona sem redundância.';

  @override
  String noticeStorageArrayBack(String array) {
    return '/dev/$array voltou a estar saudável';
  }

  @override
  String get noticeStorageArrayBackBody =>
      'Todos os membros estão a funcionar.';

  @override
  String noticeStoragePoolUnhealthy(String pool, String health) {
    return 'O pool $pool está $health';
  }

  @override
  String get noticeStoragePoolUnhealthyBody =>
      'Abra Armazenamento para ver qual é o dispositivo.';

  @override
  String noticeStoragePoolBack(String pool) {
    return 'O pool $pool voltou a estar online';
  }

  @override
  String get noticeStoragePoolBackBody =>
      'Todos os dispositivos estão a funcionar.';

  @override
  String noticeStorageDiskFailing(String device) {
    return '$device está a falhar';
  }

  @override
  String get noticeStorageDiskFailingBody =>
      'A verificação SMART ou o autoteste falhou: copie os dados para outro local e substitua o disco.';

  @override
  String noticeStorageDiskSectors(String device, int count) {
    return '$device tem $count setores danificados';
  }

  @override
  String noticeStorageDiskSectorsBody(int was) {
    return 'Antes tinha $was. Um disco a perder setores costuma avariar em breve.';
  }

  @override
  String noticeStorageMaintenanceFailed(String task) {
    return 'A manutenção do armazenamento não foi executada: $task';
  }

  @override
  String get storageTaskScrub => 'Verificar pools e arrays';

  @override
  String get storageTaskSmartShort => 'Autoteste SMART curto';

  @override
  String get storageTaskSmartLong => 'Autoteste SMART longo';

  @override
  String get storageNeedsSudo =>
      'O sudo pediu uma palavra-passe: execute o Monitor como root ou permita os comandos acima.';

  @override
  String get monitorTab => 'Monitor';

  @override
  String get monitorOverview => 'Visão geral';

  @override
  String get monitorNotices => 'Notificações';

  @override
  String get monitorAudit => 'Registo de auditoria';

  @override
  String get monitorLive => 'Sessões e dispositivos';

  @override
  String get monitorNoAgents =>
      'Ainda nenhum servidor é acedido através do Monitor.';

  @override
  String get monitorNotOffered =>
      'Esta versão do Monitor não oferece isto. Atualize o Monitor.';

  @override
  String get monitorAlertsNotOffered =>
      'Esta versão do Monitor não comunica alertas.';

  @override
  String get monitorAlertsNone => 'Nenhuma regra está a disparar.';

  @override
  String monitorFiringFor(String duration) {
    return 'ativo há $duration';
  }

  @override
  String monitorAgentUpdate(String version) {
    return '$version disponível';
  }

  @override
  String monitorUnread(int count) {
    return '$count por ler';
  }

  @override
  String monitorAppsUnwell(int count) {
    return 'Apps com problemas: $count';
  }

  @override
  String monitorAppsUpdates(int count) {
    return 'Atualizações de apps: $count';
  }

  @override
  String get monitorUpdatesOnly => 'Só atualizações';

  @override
  String get monitorNoUpdates => 'Nenhuma app tem atualização.';

  @override
  String get monitorNoticesEmpty => 'Sem notificações.';

  @override
  String get monitorMarkAllRead => 'Marcar tudo como lido';

  @override
  String get monitorAuditExec => 'Comandos';

  @override
  String get monitorAuditMachine => 'Gestão da máquina';

  @override
  String get monitorAuditListen => 'Portas em escuta';

  @override
  String get monitorAuditTicket => 'Bilhetes de ligação';

  @override
  String get monitorAuditPush => 'Canais de notificação';

  @override
  String get monitorAuditAdmin => 'Conta';

  @override
  String get monitorAuditDenied => 'Recusado';

  @override
  String get monitorLoadMore => 'Carregar mais';

  @override
  String get monitorLiveSessions => 'Sessões de terminal';

  @override
  String get monitorLiveConnections => 'Ligações';

  @override
  String get monitorLiveWatchTokens => 'Tokens de relógio e widgets';

  @override
  String get monitorLiveDevices => 'Dispositivos com sessão iniciada';

  @override
  String get monitorLiveDevicesTip =>
      'Esquecer um dispositivo faz com que o próximo início de sessão conte para o limite de tentativas falhadas da conta. Não termina a sessão: um dispositivo que tem a palavra-passe volta a entrar. Altere a palavra-passe para manter um dispositivo de fora.';

  @override
  String get monitorLiveAttached => 'Ligada';

  @override
  String get monitorLiveDetached => 'Desligada';

  @override
  String get monitorLiveEnd => 'Terminar';

  @override
  String get monitorLiveRevoke => 'Revogar';

  @override
  String get monitorLiveForget => 'Esquecer';

  @override
  String monitorLiveEndSessionConfirm(String name) {
    return 'Terminar a sessão de terminal \"$name\"? O que está a correr nela para.';
  }

  @override
  String monitorLiveEndConnectionConfirm(String name) {
    return 'Terminar a ligação a $name?';
  }

  @override
  String monitorLiveRevokeConfirm(String name) {
    return 'Revogar o token de $name? Deixa de atualizar até ser configurado de novo.';
  }

  @override
  String monitorLiveForgetConfirm(String name) {
    return 'Esquecer $name?';
  }

  @override
  String monitorLiveExpires(String time) {
    return 'Expira: $time';
  }

  @override
  String get monitorLiveStream => 'Ligação retransmitida';

  @override
  String get monitorLiveAccepted => 'Ligação reencaminhada';

  @override
  String get monitorLiveConsole => 'Consola';

  @override
  String monitorAgentsCount(int count) {
    return '$count Monitors';
  }

  @override
  String get monitorStatOnline => 'Online';

  @override
  String get monitorStatFiring => 'Alertas ativos';

  @override
  String get monitorStatUnread => 'Por ler';

  @override
  String get monitorStatUpdates => 'Atualizações';

  @override
  String get monitorAuditEmpty => 'Nenhum registo corresponde.';

  @override
  String get monitorLiveNoSessions => 'Nenhuma sessão de terminal aberta.';

  @override
  String get monitorLiveNoConnections => 'Nada está a ser reencaminhado.';

  @override
  String get monitorLiveNoTokens => 'Nenhum relógio ou widget emparelhado.';

  @override
  String get monitorLiveNoDevices => 'Nenhum dispositivo iniciou sessão.';

  @override
  String get monitorUpdateAgent => 'Atualizar o Monitor';

  @override
  String get monitorAgentTooOldTip =>
      'O separador Monitor tem os passos para o atualizar.';

  @override
  String get monitorAgentTooOldBody =>
      'Este Monitor é anterior à palavra-passe única e a app não consegue entrar. Após a atualização, a palavra-passe é a da conta de administrador mais antiga.';

  @override
  String monitorAgentOutdatedBody(String latest, String running) {
    return 'Saiu a $latest; este Monitor executa a $running.';
  }

  @override
  String get monitorUpdateRunHint =>
      'Execute no servidor, com a conta a partir da qual o Monitor foi instalado:';

  @override
  String get monitorUpdateSshHint =>
      'O terminal executa-o. Se o Monitor foi instalado para todo o sistema e o terminal usa SSH, o sudo pede a senha ali.';

  @override
  String get monitorUpdateNoSsh =>
      'O app não consegue abrir um terminal neste servidor: execute-o lá você mesmo.';

  @override
  String get monitorUpdateDocker =>
      'Em Docker? Obtenha a nova imagem e recrie o contentor.';

  @override
  String get monitorUpdateAfter =>
      'Depois de reiniciar, atualize o separador Monitor.';

  @override
  String get monitorUpdateInTerminal => 'Executar num terminal';

  @override
  String get monitorHowToUpdate => 'Como atualizar';

  @override
  String get monitorUpdateNix =>
      'Instalado pelo módulo NixOS: atualize-o na configuração do sistema e reconstrua.';

  @override
  String get noticeAgentUpdate => 'Há uma atualização do Monitor';

  @override
  String get monitorUpdateLegacyUser => 'Nome da conta';

  @override
  String get monitorUpdateLegacyHint =>
      'Este Monitor ainda entra com nome de conta e senha: o nome que este app usava antes (geralmente admin) e a senha salva.';

  @override
  String get monitorUpdateNow => 'Atualizar agora';

  @override
  String get monitorUpdating => 'Atualizando…';

  @override
  String get monitorUpdateRestarting =>
      'O Monitor está reiniciando; a conexão volta em alguns segundos…';

  @override
  String monitorUpdateDone(String version) {
    return 'Atualizado: o Monitor executa $version.';
  }

  @override
  String get monitorUpdateFailed => 'A atualização falhou. A saída está acima.';

  @override
  String get monitorUpdateAgentHint =>
      'O Monitor executa o instalador separado de si, então o reinício não interrompe a atualização. Enquanto isso a conexão cai por alguns segundos; esta janela acompanha a atualização durante o reinício.';

  @override
  String get monitorUpdateSudoPassword => 'Senha do sudo';

  @override
  String get monitorUpdateSudoHint =>
      'Aqui o instalador precisa de root (um serviço OpenRC). A senha é usada uma vez e não é salva.';

  @override
  String get monitorUpdateSudoRefused => 'O sudo não aceitou esta senha.';

  @override
  String get monitorUpdateNoAnswer =>
      'O Monitor não voltou. Verifique-o no servidor.';

  @override
  String get keyArrowDown => 'Seta para baixo';

  @override
  String get keyArrowLeft => 'Seta para a esquerda';

  @override
  String get keyArrowRight => 'Seta para a direita';

  @override
  String get keyArrowUp => 'Seta para cima';

  @override
  String get keyControl => 'Control';

  @override
  String get keyEscape => 'Esc';

  @override
  String get keyPageDown => 'Página abaixo';

  @override
  String get keyPageUp => 'Página acima';

  @override
  String get termTextView => 'Ver como texto';

  @override
  String termTextLetGo(int count) {
    return 'Linhas anteriores que já não são guardadas: $count';
  }

  @override
  String get systemGroups => 'Grupos';

  @override
  String get userGid => 'GID';

  @override
  String get userGroupMembers => 'Membros';

  @override
  String get userPrimaryMembers => 'Membros primários';

  @override
  String get userSystemGroup => 'Grupo do sistema';

  @override
  String get userMembersHint => 'alice,bob';

  @override
  String get userRegularGroup => 'Comum';

  @override
  String get termMetricsBar => 'Leituras do servidor sob o terminal';

  @override
  String get termMetricsBarTip =>
      'CPU, memória, rede e disco, como no cartão do servidor. No telefone, acima das teclas virtuais.';

  @override
  String get launchFailedTitle => 'O ServerBox não conseguiu iniciar';

  @override
  String get launchFailedBody =>
      'Copie o erro abaixo e relate-o numa issue do GitHub, com os arquivos de log.';

  @override
  String launchFailedLogs(String path) {
    return 'Registros: $path';
  }

  @override
  String get reconnect => 'Reconectar';

  @override
  String get reconnectEndsShell =>
      'Não há uma sessão do tmux para reanexar, então reconectar encerra este shell e tudo o que ainda estiver em execução nele, e apaga a saída da tela.';

  @override
  String get handedness => 'Mão dominante';

  @override
  String get handednessLeft => 'Mão esquerda';

  @override
  String get handednessRight => 'Mão direita';

  @override
  String get handednessTip =>
      'Do lado da mão com que você o segura, as abas ficam na coluna ao lado da barra de status, como as barras do sistema.';

  @override
  String get storeUnreadableTitle =>
      'Não foi possível abrir os dados anteriores';

  @override
  String get storeUnreadableKeyLost =>
      'A chave que criptografa os dados do ServerBox não está mais no repositório de chaves do sistema. Isso acontece quando o sistema redefine o repositório de chaves, quando o serviço de chaveiro não está disponível ou quando os dados do app foram copiados de outro dispositivo, por exemplo com uma ferramenta de migração. Sem essa chave os dados não podem ser descriptografados, então o ServerBox iniciou sem dados.';

  @override
  String get storeUnreadableKeyRejected =>
      'A chave no repositório de chaves do sistema não abre os dados do ServerBox: eles foram criptografados com outra chave, ou o arquivo está danificado. O ServerBox iniciou sem dados.';

  @override
  String storeUnreadableKept(String path) {
    return 'O arquivo anterior foi mantido em:\n$path\nRestaure um backup para recuperar seus servidores.';
  }

  @override
  String get storeKeyLostAsk =>
      'A chave que criptografa os dados do ServerBox não está no armazenamento de chaves do sistema. Se o armazenamento de chaves ou o chaveiro estiver apenas indisponível no momento, por exemplo ainda não desbloqueado, tente novamente. Caso contrário, o ServerBox pode iniciar sem dados; o arquivo antigo é mantido.';

  @override
  String get storeKeyLostStartEmpty => 'Iniciar sem dados';

  @override
  String get storeVaultFailedAsk =>
      'O repositório de chaves do sistema não conseguiu decifrar a chave que cifra os dados do ServerBox. Se a falha foi pontual, tente novamente, se necessário depois de reiniciar o dispositivo. Se falhar sempre, os dados não podem ser decifrados e o ServerBox pode iniciar sem dados; o arquivo antigo é mantido. Iniciar sem dados também apaga a senha de backup, as credenciais do WebDAV e do GitHub e as senhas de sudo salvas.';

  @override
  String get storeVaultFailedRootHint =>
      'Em um dispositivo com root, um módulo que intercepta o repositório de chaves (como o TrickyStore) causa este erro. Remova este app da lista de alvos do módulo e depois inicie sem dados.';

  @override
  String get storeUnreadableVaultFailed =>
      'O repositório de chaves do sistema não conseguiu decifrar a chave que cifra os dados do ServerBox, então o ServerBox redefiniu suas entradas no repositório de chaves e iniciou sem dados. A senha de backup, as credenciais do WebDAV e do GitHub e as senhas de sudo salvas precisam ser inseridas novamente.';

  @override
  String get hostCertAuthorities => 'Autoridades de certificação de host';

  @override
  String get hostCertAuthoritiesTip =>
      'Um host cujo certificado foi assinado por uma destas é confiável sem perguntar, como no @cert-authority do OpenSSH; os demais hosts são perguntados na primeira conexão, como antes. Hosts são padrões separados por vírgula com * e ?, e ! para excluir; uma porta diferente de 22 é comparada como [host]:port.';

  @override
  String get hostCertAuthorityInvalid =>
      'Não é uma chave pública SSH compatível (ssh-ed25519, ssh-rsa ou ecdsa-sha2-*)';

  @override
  String get hostCertAuthorityNoHosts =>
      'Informe os hosts que ela garante, por exemplo *';

  @override
  String get hostCertAuthorityExists => 'Já está na lista';

  @override
  String get addToHomeScreen => 'Adicionar à tela inicial';

  @override
  String transfersActive(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count transferências',
      one: '1 transferência',
    );
    return '$_temp0';
  }

  @override
  String get syncKeyRotate => 'Substituir a chave de sincronização';

  @override
  String get discoverIntro =>
      'Encontre máquinas para adicionar como servidores.';

  @override
  String get lan => 'LAN';

  @override
  String get discoveryScan => 'Verificar';

  @override
  String get discoveryScanAgain => 'Verificar novamente';

  @override
  String get discoveryScanning => 'Verificando…';

  @override
  String discoveryFound(int count) {
    return '$count encontrados';
  }

  @override
  String discoverySelected(int count) {
    return '$count selecionados';
  }

  @override
  String discoveryAddN(int count) {
    return 'Adicionar $count';
  }

  @override
  String discoveryAddedN(int count) {
    return '$count adicionados';
  }

  @override
  String get discoveryAdded => 'Adicionado';

  @override
  String get discoveryExists => 'Já existe';

  @override
  String get localServerNoSsh => 'Sem SSH';

  @override
  String get introWelcome =>
      'Estado, terminal, arquivos e contêineres para servidores Linux, Unix e Windows, por SSH ou pelo Monitor.';

  @override
  String get security => 'Segurança';

  @override
  String get sshConfig => 'Config. SSH';

  @override
  String get tailscaleStopped => 'O Tailscale não está em execução';

  @override
  String get tailscaleStoppedTip =>
      'Instalado neste dispositivo, mas não conectado a uma tailnet.';

  @override
  String get cloudflareApiToken => 'Token de API';

  @override
  String get cloudflareApiTokenTip =>
      'Requer Account · Cloudflare Tunnel · Read.';

  @override
  String get discoveryChooseFile => 'Escolher arquivo';

  @override
  String get discoveryOnline => 'Online';

  @override
  String get discoveryOffline => 'Offline';

  @override
  String get discoverySelectAll => 'Selecionar tudo';

  @override
  String get discoveryFilter => 'Filtrar por nome ou endereço';

  @override
  String get discoverySameMachine => 'A mesma máquina em vários endereços';

  @override
  String get discoveryPrimaryAddress => 'Endereço principal';

  @override
  String get discoveryAlternateAddress => 'Endereço alternativo';

  @override
  String get agentPermsGroup => 'Agent';

  @override
  String get discardUnsaved => 'Descartar as alterações não salvas?';

  @override
  String get syncAuto => 'Sincronização automática';

  @override
  String get syncOff => 'Desativada';

  @override
  String get syncDone => 'Sincronizado';

  @override
  String syncLastAt(String time) {
    return 'Última sincronização $time';
  }

  @override
  String get syncNow => 'Sincronizar agora';

  @override
  String syncSwitchBody(String name) {
    return 'A sincronização automática com $name será desativada. Os backups existentes serão mantidos.';
  }

  @override
  String get bakPwdSet => 'Definida';

  @override
  String get bakPwdNotSet => 'Não definida';

  @override
  String get syncChannel => 'Canal';

  @override
  String get syncStateFailed => 'Falha na sincronização';

  @override
  String get syncStatePassword => 'Senha diferente';

  @override
  String get syncStateUpdate => 'Atualização necessária';

  @override
  String get syncStateRunning => 'Sincronizando';

  @override
  String syncRefused(String reason) {
    return 'O LK Cloud recusou a sincronização ($reason)';
  }

  @override
  String get sshAgent => 'ssh-agent';

  @override
  String get sshAgentForward => 'Encaminhar para o servidor';

  @override
  String sshAgentUnset(String name) {
    return 'Nenhum socket de ssh-agent encontrado a partir de $name';
  }

  @override
  String get sshAgentUnsupported =>
      'Este dispositivo não pode usar um ssh-agent';

  @override
  String sshAgentNotPipe(String path) {
    return 'No Windows, um ssh-agent é acessado por um named pipe, e $path não é um';
  }

  @override
  String sshAgentUnreachable(String path, String reason) {
    return 'Não foi possível acessar o ssh-agent em $path: $reason';
  }

  @override
  String get bmcLocator => 'Luz de localização';

  @override
  String get bmcBoot => 'Substituição de arranque';

  @override
  String get bmcBootDisabled => 'Ordem padrão';

  @override
  String get bmcBootOnce => 'Apenas o próximo arranque';

  @override
  String get bmcBootContinuous => 'Todos os arranques';

  @override
  String get bmcBootTarget => 'Dispositivo';

  @override
  String get bmcVirtualMedia => 'Mídia virtual';

  @override
  String get bmcInsertMedia => 'Inserir';

  @override
  String get bmcEjectMedia => 'Ejetar';

  @override
  String get bmcImageUrl => 'URL da imagem';

  @override
  String get bmcImageUrlInvalid =>
      'É preciso um URL http(s), NFS ou SMB da imagem, sem credenciais';

  @override
  String get bmcDrives => 'Discos';

  @override
  String get bmcNoStorage => 'O serviço não informa armazenamento';

  @override
  String bmcClearLogConfirm(String log, String server) {
    return 'Limpar $log em $server?';
  }

  @override
  String get bmcEntriesTruncated =>
      'Apenas as entradas mais recentes são mostradas';

  @override
  String get bmcDrivesTruncated => 'Apenas os primeiros discos são mostrados';

  @override
  String get shareStatus => 'Compartilhar status';

  @override
  String get hideServerName => 'Ocultar nome do servidor';

  @override
  String get hideSystemVersion => 'Ocultar versão do sistema';

  @override
  String get average => 'média';

  @override
  String get monitorMcpAccess => 'Acesso MCP';

  @override
  String get monitorMcpEndpoint => 'Ponto de extremidade';

  @override
  String get monitorMcpGlobalPolicy => 'Permissões globais';

  @override
  String get monitorMcpTokens => 'Tokens';

  @override
  String get monitorMcpNewToken => 'Novo token';

  @override
  String get monitorMcpDays => 'Dias';

  @override
  String get monitorMcpCreated => 'Token';

  @override
  String get monitorMcpRevoke => 'Revogar';

  @override
  String monitorMcpRevokeHint(String name) {
    return 'Revogar $name?';
  }

  @override
  String get monitorMcpLastUsed => 'Último uso';

  @override
  String get monitorMcpNeverUsed => 'Nunca usado';

  @override
  String get monitorMcpExpires => 'Expira';

  @override
  String get monitorMcpExpired => 'Expirado';

  @override
  String get monitorMcpNoTokens => 'Sem tokens';

  @override
  String get monitorMcpAllScopes => 'Todas as permissões';

  @override
  String get monitorMcpAllowlist => 'Lista de permissões';

  @override
  String get monitorMcpScopeRead => 'Leituras';

  @override
  String get monitorMcpScopeFsRead => 'Ler arquivos';

  @override
  String get monitorMcpScopeFsWrite => 'Gravar arquivos';

  @override
  String get monitorMcpScopeExec => 'Executar comandos';

  @override
  String get monitorMcpScopeProcess => 'Processos';

  @override
  String get monitorMcpScopeService => 'Serviços';

  @override
  String get monitorMcpScopeContainer => 'Contêineres';

  @override
  String get monitorMcpScopeCron => 'Cron';

  @override
  String get monitorMcpScopeVirt => 'Virtualização';

  @override
  String get monitorMcpScopeStacks => 'Apps web';

  @override
  String get monitorMcpScopePower => 'Energia';

  @override
  String get monitorMcpNameRequired => 'Digite um nome.';

  @override
  String get monitorMcpScopesRequired => 'Escolha pelo menos uma permissão.';

  @override
  String get monitorMcpPasswordRequired => 'Digite a senha.';

  @override
  String get appMcpServer => 'Servidor MCP';

  @override
  String get appMcpClient => 'Ferramentas e cliente MCP';

  @override
  String get appMcpAddress => 'IPv4:porta / [IPv6]:porta';

  @override
  String get appMcpRegistry => 'Registro de tokens MCP inválido.';

  @override
  String get appMcpName => 'Insira um nome para o token.';

  @override
  String get appMcpBusy => 'Outra alteração de token está sendo salva.';

  @override
  String get appMcpProtect => 'Não foi possível proteger o registro de tokens.';

  @override
  String get appMcpListenBusy => 'O servidor MCP está mudando de estado.';

  @override
  String get appMcpInvalidAddress =>
      'Insira o IP e a porta, por exemplo 0.0.0.0:49762 ou [::]:49762.';

  @override
  String get uptimer => 'Uptimer';

  @override
  String get uptimerStatusUp => 'Online';

  @override
  String get uptimerStatusDown => 'Fora do ar';

  @override
  String get uptimerStatusMaintenance => 'Manutenção';

  @override
  String get uptimerStatusPaused => 'Pausado';

  @override
  String get uptimerStatusUnknown => 'Desconhecido';

  @override
  String get uptimerTest => 'Testar';

  @override
  String get uptimerPause => 'Pausar';

  @override
  String get uptimerResume => 'Retomar';

  @override
  String get uptimerLatency => 'Latência';

  @override
  String get uptimerOutages => 'Interrupções';

  @override
  String get uptimerNoOutages => 'Sem interrupções';

  @override
  String get uptimerOngoing => 'Em andamento';

  @override
  String get uptimerUpcoming => 'Próxima';

  @override
  String get uptimerInterval => 'Intervalo';

  @override
  String get uptimerTimeout => 'Tempo limite';

  @override
  String get uptimerGracePeriod => 'Período de tolerância';

  @override
  String get uptimerGroup => 'Grupo';

  @override
  String get uptimerDisplayUrl => 'URL de exibição';

  @override
  String get uptimerTarget => 'Destino';

  @override
  String get uptimerType => 'Tipo';

  @override
  String get uptimerPublic => 'Página de status pública';

  @override
  String get uptimerActive => 'Ativo';

  @override
  String get uptimerMethod => 'Método';

  @override
  String get uptimerFollowRedirects => 'Seguir redirecionamentos';

  @override
  String get uptimerExpectedStatus => 'Códigos de status esperados';

  @override
  String get uptimerForbiddenStatus => 'Códigos de status proibidos';

  @override
  String get uptimerHeaders => 'Cabeçalhos';

  @override
  String get uptimerBody => 'Corpo';

  @override
  String get uptimerKeyword => 'Palavra-chave obrigatória';

  @override
  String get uptimerForbiddenKeyword => 'Palavra-chave proibida';

  @override
  String get uptimerMatchContains => 'Contém';

  @override
  String get uptimerMatchRegex => 'Regex';

  @override
  String get uptimerPushUrl => 'URL de push';

  @override
  String get uptimerRotatePushUrl => 'Rotacionar URL de push';

  @override
  String uptimerRotatePushUrlConfirm(String name) {
    return 'Rotacionar a URL de push de $name? A URL anterior deixará de funcionar imediatamente.';
  }

  @override
  String get uptimerPushUrlOnce =>
      'Exibida apenas uma vez. Salve esta URL antes de fechar.';

  @override
  String get uptimerDowntime => 'Tempo de inatividade';

  @override
  String get uptimerLoadMore => 'Carregar mais';

  @override
  String uptimerMinIntervalHint(int sec) {
    return 'Mín. $sec s';
  }

  @override
  String get uptimerSchedule => 'Agendamento';

  @override
  String get uptimerHttpRequest => 'Requisição HTTP';

  @override
  String get uptimerResponseValidation => 'Validação da resposta';

  @override
  String get sshTooManyKeysWarning =>
      'Selecionar muitas chaves pode atingir o limite de tentativas de autenticação do servidor ou causar bloqueio de IP.';

  @override
  String get webdavRemoveConfirm =>
      'Limpar a URL e as credenciais do WebDAV salvas? Os backups remotos não serão excluídos.';

  @override
  String get webdavRemoveActiveConfirm =>
      'Limpar a URL e as credenciais do WebDAV salvas e desativar a sincronização automática? Os backups remotos não serão excluídos.';

  @override
  String get sshProxy => 'Proxy';

  @override
  String get sshProxies => 'Servidores proxy';

  @override
  String get sshRouteDirect => 'Direta';

  @override
  String get sshRouteCommand => 'Comando';

  @override
  String get sshRouteTailcat => 'Tailcat';

  @override
  String get tailcatAddress => 'Endereço Tailcat';

  @override
  String get tailcatDerpMapUrl => 'URL personalizada do mapa DERP';

  @override
  String get tailcatAddressInvalid =>
      'Endereço Tailcat inválido (esperado tc...)';

  @override
  String get tailcatDerpMapUrlInvalid =>
      'URL do mapa DERP inválida (use https://, ou http:// apenas para hosts loopback ou privados, sem credenciais incorporadas)';

  @override
  String get tailcatScanQr => 'Ler QR do Tailcat';

  @override
  String get shareOmittedMissingProxy =>
      'O proxy SSH, porque ele não está no armazenamento de proxies deste dispositivo.';

  @override
  String get shareOmittedTailscale => 'O vínculo de rede Tailscale.';

  @override
  String get shareOmittedCloudflareToken =>
      'O token de serviço do Cloudflare, porque ainda não foi sincronizado com este dispositivo.';

  @override
  String get settingsCredentials => 'Credenciais';

  @override
  String get tray => 'Bandeja';

  @override
  String get mosh => 'Mosh';

  @override
  String get moshTip =>
      'Terminal UDP com previsão de eco local e roaming. Requer mosh-server e acesso UDP direto.';

  @override
  String get moshPrediction => 'Previsão';

  @override
  String get moshPredictionAdaptive => 'Adaptativa';

  @override
  String get moshPredictionAlways => 'Sempre';

  @override
  String get moshPredictionNever => 'Nunca';

  @override
  String get moshUdpPort => 'Porta UDP';

  @override
  String get moshServerPath => 'Caminho do mosh-server';

  @override
  String get moshUnavailableViaProxy =>
      'Indisponível com servidor de salto, proxy, Tailscale, Tailcat ou ProxyCommand.';

  @override
  String moshLastContactFmt(int sec) {
    return 'Mosh · Último contato há ${sec}s';
  }

  @override
  String get moshUseSsh => 'Usar SSH';

  @override
  String get moshServerNotFound =>
      'mosh-server não foi encontrado no servidor.';

  @override
  String get moshUdpTimeout =>
      'Tempo limite do handshake UDP esgotado. Verifique se as portas UDP 60000–61000 estão abertas.';

  @override
  String get appleWatchApp => 'App do Watch';

  @override
  String get settingsGroupPreferences => 'Preferências';

  @override
  String get settingsGroupDataAbout => 'Dados e sobre';

  @override
  String get syncReset => 'Redefinir sincronização';

  @override
  String get syncResetLocal => 'Redefinir estado local';

  @override
  String syncResetLocalTip(String remote) {
    return 'Limpa o estado local de sincronização e baixa novamente de $remote. Os dados na nuvem são mantidos.';
  }

  @override
  String get syncResetRemote => 'Redefinir dados na nuvem';

  @override
  String syncResetRemoteTip(String remote) {
    return 'Exclui os dados sincronizados e a chave em $remote, depois envia a partir deste dispositivo.';
  }

  @override
  String syncResetRemoteConfirm(String remote) {
    return 'Excluir os dados sincronizados e a chave de sincronização em $remote, e reenviar a partir deste dispositivo? Outros dispositivos precisarão da senha de backup atual para sincronizar novamente.';
  }

  @override
  String get aboutOtherApps => 'Outros aplicativos';

  @override
  String get aboutMosaicItDesc =>
      'Ocultação de privacidade offline no dispositivo';

  @override
  String get aboutLlmBoxDesc => 'Cliente de IA multimodelo multiplataforma';

  @override
  String get aboutMFuseDesc => 'Utilitário leve de mídia e arquivos';

  @override
  String get aboutAcknowledgements => 'Agradecimentos';

  @override
  String get aboutContributors => 'Contribuidores';

  @override
  String get aboutParticipants => 'Participantes';

  @override
  String get aboutMapData => 'Dados de mapa';

  @override
  String get tagManage => 'Gerenciar tags';

  @override
  String get tagHidden => 'Oculta';

  @override
  String get tagDuplicate => 'A tag já existe';

  @override
  String get tagHideInstead => 'Ocultar em vez disso';

  @override
  String tagDeleteInUseTip(String tag, int count) {
    return 'Remove #$tag de $count itens sem excluir os próprios itens.';
  }

  @override
  String tagDeleteUnusedTip(String tag) {
    return 'Nenhum item usa #$tag atualmente. Desative a chave dela se quiser mantê-la para depois.';
  }

  @override
  String tagHiddenToast(String tag) {
    return '#$tag oculta';
  }

  @override
  String tagEnabledToast(String tag) {
    return '#$tag ativada';
  }

  @override
  String get tagBuiltIn => 'Integrada';

  @override
  String tagEmptyState(String tag) {
    return 'Nenhum item em #$tag';
  }

  @override
  String tagDeleteHiddenTip(String tag) {
    return 'Nenhum item usa #$tag atualmente.';
  }

  @override
  String get tagAllHidden => 'Todas as tags estão ocultas';

  @override
  String get tailscaleAccount => 'Conta Tailscale';

  @override
  String get tailscaleAccounts => 'Tailscale';

  @override
  String get tailscaleAuthMode => 'Autenticação';

  @override
  String get tailscaleAuthInteractive => 'Login interativo';

  @override
  String get tailscaleAuthKey => 'Chave de autenticação';

  @override
  String get tailscaleControlUrl => 'URL do servidor de controle';

  @override
  String get tailscaleHostname => 'Nome de host do nó';

  @override
  String get tailscaleEphemeral => 'Nó efêmero';

  @override
  String get tailscaleSignIn => 'Entrar';

  @override
  String get tailscaleConnect => 'Conectar';

  @override
  String get tailscaleDisconnect => 'Desconectar';

  @override
  String get tailscaleLogout => 'Sair';

  @override
  String get tailscaleLogoutConfirm =>
      'Sair com este dispositivo da tailnet e limpar o estado local do nó Tailscale?';

  @override
  String get tailscaleStateConnected => 'Conectado';

  @override
  String get tailscaleStateConnecting => 'Conectando';

  @override
  String get tailscaleStateNeedsLogin => 'Login necessário';

  @override
  String get tailscaleStateNeedsApproval => 'Aprovação necessária';

  @override
  String get tailscaleStateDisconnected => 'Desconectado';

  @override
  String get tailscaleUnavailable =>
      'Tailscale em espaço de usuário não está disponível nesta compilação.';

  @override
  String get tailscalePeers => 'Pares';

  @override
  String get tailscaleNoPeers => 'Nenhum par nesta tailnet.';

  @override
  String tailscalePeersOnline(int online, int total) {
    return '$online/$total online';
  }

  @override
  String tailscaleViewAllPeers(int count) {
    return 'Ver todos ($count)';
  }

  @override
  String tailscaleShowMobileDevices(int count) {
    return 'Mostrar móveis ($count)';
  }

  @override
  String get tailscaleBatchImport => 'Importar em lote';

  @override
  String termLiveSessions(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ativas',
      one: '1 ativa',
    );
    return '$_temp0';
  }

  @override
  String get termNewShellHere => 'Novo terminal aqui';

  @override
  String get hideHostAndIp => 'Ocultar host e IP';

  @override
  String get sharePlainText => 'Texto simples';

  @override
  String get filePreviewHex => 'Hex';

  @override
  String get filePreviewText => 'Texto';

  @override
  String get filePreviewTree => 'Árvore';

  @override
  String get filePreviewFormatted => 'Formatado';

  @override
  String get filePreviewOpenExternal => 'Abrir com aplicativo do sistema';

  @override
  String get filePreviewHead => 'Início';

  @override
  String get filePreviewTail => 'Fim';

  @override
  String get filePreviewJumpOffset => 'Ir para deslocamento';

  @override
  String filePreviewTruncated(int count) {
    return 'Exibindo os primeiros $count itens';
  }

  @override
  String filePreviewDownloading(String name) {
    return 'Baixando $name';
  }

  @override
  String get filePreviewNotFound => 'Nenhuma correspondência encontrada';

  @override
  String get remoteDesktopShortcuts => 'Atalhos';

  @override
  String get remoteDesktopHideToolbar => 'Ocultar barra';

  @override
  String get remoteDesktopDirect => 'Direto';

  @override
  String get remoteDesktopViaServer => 'Via servidor';

  @override
  String get remoteDesktopRightClick => 'Botão direito';

  @override
  String get remoteDesktopMiddleClick => 'Botão do meio';

  @override
  String get remoteDesktopHideKeyboard => 'Ocultar teclado';

  @override
  String get settingsNetwork => 'Rede';

  @override
  String get settingsGroupConnections => 'Conexões';

  @override
  String get smartNoPerm => 'Permissão necessária';

  @override
  String get smartStopSudo => 'Desativar sudo sem senha';

  @override
  String get smartConfigure => 'Configurar';

  @override
  String get smartPermSheetTitle => 'Configurar acesso S.M.A.R.T.';

  @override
  String get smartPermSheetSub =>
      'O smartctl precisa ler os dispositivos de bloco. Escolha como conceder o acesso sem gerar e-mails de alerta do sudo:';

  @override
  String get smartPermTabDisk => 'grupo disk';

  @override
  String get smartPermTabSudo => 'NOPASSWD';

  @override
  String get smartPermDiskNote =>
      'Adiciona a conta ao grupo disk e reconecta o SSH para que o novo grupo valha de imediato.';

  @override
  String get smartPermMonitorDiskNote =>
      'Adicione a conta do serviço Monitor ao grupo disk (apenas SATA/SCSI) e reinicie o serviço Monitor para que o novo grupo valha.';

  @override
  String get smartPermSudoNote =>
      'Grava um arquivo sudoers próprio (/etc/sudoers.d/zz-serverbox-smartctl, 0440) e ativa sudo sem senha para o smartctl.';

  @override
  String get smartPermMonitorSudoNote =>
      'Depois de gravar o sudoers, defina SBM_SMARTCTL_SUDO=1 no serviço Monitor e reinicie-o.';

  @override
  String get smartPermApply => 'Configurar agora';

  @override
  String get smartPermApplying => 'Configurando…';

  @override
  String get smartPermApplied => 'Acesso S.M.A.R.T. configurado';

  @override
  String get smartPermFailed => 'Falha na configuração';

  @override
  String get smartPermEnableRecheck => 'Ativar e verificar de novo';

  @override
  String get smartPermRecheck => 'Verificar de novo';

  @override
  String get smartOpenTerminal => 'Abrir terminal SSH';

  @override
  String permGrantGroupTitle(String group) {
    return 'Conceder acesso do grupo $group';
  }

  @override
  String permGrantGroupSub(String group) {
    return 'Adicione esta conta ao grupo $group e reconecte o SSH para que o acesso funcione sem pedir sudo toda vez.';
  }

  @override
  String permGrantGroupNote(String group) {
    return 'Adiciona a conta ao grupo $group e reconecta o SSH para que o novo grupo valha de imediato.';
  }

  @override
  String permGrantGroupApplied(String group) {
    return 'Adicionada ao grupo $group';
  }

  @override
  String get routeDialMode => 'Modo de conexão';

  @override
  String get routeDialModeGlobal => 'Seguir configuração global';

  @override
  String get routeDialModeSequential => 'Sequencial';

  @override
  String get routeDialModeRace => 'Corrida';

  @override
  String get routeEditorSimple => 'Simples';

  @override
  String get routeEditorAdvanced => 'Avançado';

  @override
  String get routeAddRoute => 'Adicionar rota';

  @override
  String get routeHop => 'Salto';

  @override
  String get routeHopThroughServer => 'Por um servidor';

  @override
  String get routeHopThisDeviceTailscale => 'Tailscale deste dispositivo';

  @override
  String get routePromoteToShared => 'Promover a compartilhado';

  @override
  String get routeSharedBadge => 'Compartilhado';

  @override
  String get routePrivateBadge => 'Privado';

  @override
  String get routeUseSharedCredential => 'Usar credencial compartilhada';

  @override
  String get routeUseSharedNode => 'Usar nó compartilhado';

  @override
  String get routePickServerNode => 'Selecionar endpoint do servidor';

  @override
  String get sharedCredentials => 'Credenciais compartilhadas';

  @override
  String get sharedNodes => 'Nós compartilhados';

  @override
  String routeAffectedServers(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Afeta $count servidores',
      one: 'Afeta 1 servidor',
      zero: 'Não usado por nenhum servidor',
    );
    return '$_temp0';
  }

  @override
  String routeAffectedNodes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Usado por $count nós',
      one: 'Usado por 1 nó',
    );
    return '$_temp0';
  }

  @override
  String routeDeleteServerAffected(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count outros servidores roteiam por este servidor. Suas rotas afetadas serão removidas.',
      one: '1 outro servidor roteia por este servidor. Suas rotas afetadas serão removidas.',
    );
    return '$_temp0';
  }

  @override
  String routeDeleteServerLeftEmpty(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count servidores ficarão sem rotas ativas:',
      one: '1 servidor ficará sem rotas ativas:',
    );
    return '$_temp0';
  }

  @override
  String get routeDeleteSharedInUseTitle =>
      'Não é possível excluir enquanto estiver em uso';

  @override
  String routeDeleteSharedInUseBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Ainda referenciado por $count servidores. Remova as referências primeiro.',
      one: 'Ainda referenciado por 1 servidor. Remova a referência primeiro.',
    );
    return '$_temp0';
  }

  @override
  String routeDeleteSharedNodesInUse(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Ainda referenciado por $count nós. Remova as referências primeiro.',
      one: 'Ainda referenciado por 1 nó. Remova a referência primeiro.',
    );
    return '$_temp0';
  }

  @override
  String routeDeleteKeyInUse(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Usada por $count credenciais. Excluir removerá esta chave delas.',
      one: 'Usada por 1 credencial. Excluir removerá esta chave dela.',
    );
    return '$_temp0';
  }

  @override
  String get routeErrEmpty => 'Adicione pelo menos uma rota.';

  @override
  String get routeErrNoEnabled => 'Ative pelo menos uma rota.';

  @override
  String get routeErrNonDestination =>
      'O destino de uma rota deve ser SSH, Monitor ou Local.';

  @override
  String get routeErrLocalNotSole =>
      'Local não pode ser ativado junto com outras rotas.';

  @override
  String get routeErrLocalAsVia => 'Local não pode ser usado como salto.';

  @override
  String get routeErrDeviceLocalHasVia =>
      'Tailscale, Tailcat e ProxyCommand não podem usar um salto.';

  @override
  String get routeErrTailcatOnlySsh => 'Tailcat suporta apenas SSH.';

  @override
  String get routeErrCommandOnlySsh => 'ProxyCommand suporta apenas SSH.';

  @override
  String get routeErrViaCycle => 'A cadeia de saltos contém um ciclo.';

  @override
  String get routeErrMissingNode => 'Um nó referenciado não existe mais.';

  @override
  String get routeErrMissingCredential =>
      'Uma credencial referenciada não existe mais.';

  @override
  String get routeErrMissingTailscale =>
      'Uma conta Tailscale referenciada não existe mais.';

  @override
  String get routeErrPendingRef =>
      'Um objeto referenciado ainda está sincronizando.';

  @override
  String get routeErrCredKindMismatch =>
      'O tipo de credencial não corresponde ao nó.';

  @override
  String get routeErrInvalidOwnership =>
      'Objetos compartilhados não podem referenciar objetos privados.';

  @override
  String get routeWarnTitle => 'Verifique as rotas antes de salvar';

  @override
  String get routeWarnSaveAnyway => 'Salvar mesmo assim';

  @override
  String routeWarnExcessiveDepth(int depth) {
    return 'A profundidade da cadeia de saltos ($depth) excede 8.';
  }

  @override
  String routeWarnTailnetNoHop(String host) {
    return '$host parece um endereço Tailscale, mas não tem conta Tailscale nem salto.';
  }

  @override
  String routeWarnTailscaleNotInPeers(String host, String account) {
    return '$host não está entre os peers de $account. Se outro servidor alcançá-lo pelo próprio Tailscale, conecte-se por esse servidor.';
  }

  @override
  String get routeCanvasTitle => 'Topologia';

  @override
  String get routeCanvasFitView => 'Ajustar visualização';

  @override
  String get routeCanvasAddRouteVia => 'Adicionar rota por este salto';

  @override
  String get routeCanvasChangeHop => 'Alterar salto';

  @override
  String get routeCanvasDeviceAnchored => 'Somente este dispositivo';

  @override
  String get routeBatchApply => 'Aplicar aos servidores';

  @override
  String get routeBatchApplyReplace => 'Substituir rotas';

  @override
  String get routeBatchApplyAppend => 'Anexar rotas';

  @override
  String get routeBatchKeepEndpoints =>
      'Manter endereço e credenciais de cada servidor';

  @override
  String routeBatchAppliedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Rotas aplicadas a $count servidores',
      one: 'Rotas aplicadas a 1 servidor',
    );
    return '$_temp0';
  }

  @override
  String routeBatchSkippedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count servidores ignorados',
      one: '1 servidor ignorado',
    );
    return '$_temp0';
  }

  @override
  String get resolved => 'Resolvido';

  @override
  String get termTitleFormat => 'Formato do título do terminal';

  @override
  String get termTitleFormatVars => 'Variáveis';

  @override
  String get termTitleFormatPresets => 'Predefinições';

  @override
  String get termTitleVarDir => 'Dir. curto';

  @override
  String get termTitleVarFullDir => 'Dir. completo';

  @override
  String get termTitleVarBin => 'Binário';

  @override
  String get termTitleVarOsc => 'Título OSC';

  @override
  String get termTitleVarServer => 'Servidor';

  @override
  String get termTitleVarProto => 'Protocolo';

  @override
  String get termTitleModeBlocks => 'Blocos';

  @override
  String get termTitleModeTemplate => 'Modelo';

  @override
  String get termTitleOrder => 'Ordem';

  @override
  String get termTitleSeparator => 'Separador';

  @override
  String get termTitleSepSpace => 'Espaço';

  @override
  String get termTitleEmptyTrack => 'Toque nos campos abaixo para adicionar';

  @override
  String get sshRouteCloudflare => 'Cloudflare';

  @override
  String get cloudflareHostname => 'Substituir hostname';

  @override
  String get cloudflareAuthBrowser => 'Login no navegador';

  @override
  String get cloudflareAuthServiceToken => 'Token de serviço';

  @override
  String get cloudflareServiceTokenId => 'ID do cliente';

  @override
  String get cloudflareServiceTokenSecret => 'Segredo do cliente';

  @override
  String get cloudflareServiceTokenIncomplete =>
      'O ID e o segredo do cliente são obrigatórios';

  @override
  String get cloudflareSignInTitle => 'Cloudflare Access';

  @override
  String get cloudflareOpenBrowser => 'Abrir navegador';

  @override
  String get cloudflareBrowserNotOpened => 'O navegador não abriu';

  @override
  String get cloudflareWaitingLogin => 'Aguardando login...';

  @override
  String get cloudflareSignedIn => 'Conectado';

  @override
  String get cloudflareNotSignedIn => 'Não conectado';

  @override
  String get cloudflareSignInRequired =>
      'Login no Cloudflare Access necessário';

  @override
  String get cloudflareAccessDenied => 'Cloudflare Access negou a solicitação';

  @override
  String get cloudflareSignOut => 'Sair';

  @override
  String get cloudflareNoPolicy =>
      'Nenhuma política do Cloudflare Access neste host';

  @override
  String get cloudflareLoginTimeout => 'O login no Cloudflare Access expirou';

  @override
  String get cloudflareMetadataInvalid =>
      'Não foi possível verificar o aplicativo Cloudflare Access';

  @override
  String get cloudflareInvalidHost =>
      'Nome de host do Cloudflare Tunnel inválido';

  @override
  String get cloudflareInvalidCredential =>
      'Token de serviço do Cloudflare inválido';

  @override
  String get cloudflareTunnelFailed => 'Falha na conexão do Cloudflare Tunnel';

  @override
  String get routeErrCloudflareOnlySsh =>
      'Cloudflare Access só pode transportar SSH.';

  @override
  String get localShell => 'Shell local';

  @override
  String get localShellNotFound => 'Executável do shell não encontrado';

  @override
  String get hostHintTailscaleTitle => 'Endereço Tailscale';

  @override
  String get hostHintTailscaleTip =>
      'A conexão direta requer uma VPN do sistema; mude para o modo Avançado para usar um salto Tailscale.';

  @override
  String get hostHintCloudflareTip =>
      'Mude para o modo Avançado para conectar através de um salto Cloudflare Access.';

  @override
  String get hostHintTailcatTip =>
      'Mude para o modo Avançado para usar este endereço como salto Tailcat.';

  @override
  String hostHintUseHop(String hop) {
    return 'Usar $hop';
  }

  @override
  String get hostHintSwitchAdvanced => 'Mudar para Avançado';

  @override
  String get hostHintProbeCloudflare => 'Detectar';

  @override
  String get viewConnectionTrace => 'Ver rastreamento';

  @override
  String get traceTopology => 'Caminho da rota';

  @override
  String get traceTimeline => 'Tempo por etapa';

  @override
  String get traceThisDevice => 'Dispositivo';

  @override
  String get traceNotReached => 'Não alcançado';

  @override
  String get traceCancelled => 'Cancelado';

  @override
  String get traceEmpty => 'Sem rastreamento na memória';

  @override
  String get traceStageTransport => 'transporte';

  @override
  String get traceStageVerify => 'verificação';

  @override
  String get traceStageAuth => 'auth';

  @override
  String get traceStageConfig => 'config';

  @override
  String get traceModeRace => 'Paralelo';

  @override
  String get traceModeSequential => 'Sequencial';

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
  String get traceOutcomeSkip => 'Ignorar';

  @override
  String get traceNetWifi => 'Wi-Fi';

  @override
  String get traceNetCellular => 'Celular';

  @override
  String get traceNetEthernet => 'Ethernet';

  @override
  String get traceNetVpn => 'VPN';

  @override
  String get traceNetBluetooth => 'Bluetooth';

  @override
  String get traceNetSatellite => 'Satélite';

  @override
  String get traceNetOther => 'Outro';

  @override
  String get traceNetNone => 'Offline';

  @override
  String get traceNetUnknown => 'Desconhecida';

  @override
  String get traceFailUnreachable => 'Inacessível';

  @override
  String get traceFailVerifyMismatch => 'Chave divergente';

  @override
  String get traceFailFirstContact => 'Não verificado';

  @override
  String get traceFailAuth => 'Falha de auth';

  @override
  String get traceFailProxyDenial => 'Proxy negado';

  @override
  String get traceFailUserDecision => 'Cancelado';

  @override
  String get traceFailConfig => 'Erro de config.';

  @override
  String get traceNodeLocal => 'Local';
}
