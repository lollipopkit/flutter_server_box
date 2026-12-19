// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'l10n.dart';

// ignore_for_file: type=lint

/// The translations for Korean (`ko`).
class AppLocalizationsKo extends AppLocalizations {
  AppLocalizationsKo([String locale = 'ko']) : super(locale);

  @override
  String get crashCollect => '진단 데이터';

  @override
  String get crashCollectIntro =>
      'ServerBox는 문제를 조사하고 해결하는 데 도움이 되도록 실행 중 정보를 기록합니다.';

  @override
  String get crashCollectNone => '전송 안 함';

  @override
  String get crashCollectNoneTip => '보고서는 이 기기에만 저장됩니다. 충돌 후 직접 전송할 수 있습니다.';

  @override
  String get crashCollectBasic => '기본 정보';

  @override
  String get crashCollectBasicTip =>
      '충돌 정보만 포함하며 로그나 성능 데이터는 포함하지 않습니다. **앱 개선과 버그 수정에 도움이 됩니다.**';

  @override
  String get crashCollectFooter =>
      '선택한 수준과 관계없이 기록 시 알려진 서버 이름, 주소, 사용자 이름은 자리표시자로 대체됩니다. 수집 수준은 나중에 설정에서 변경할 수 있습니다.';

  @override
  String get privacy => '개인정보';

  @override
  String get privacyPolicy => '개인정보 처리방침';

  @override
  String get crashLastRunFailed => 'ServerBox가 마지막 실행 중 예기치 않게 종료되었습니다.';

  @override
  String get crashReportTitle => '충돌 보고서';

  @override
  String get crashReportHint =>
      '이전 실행의 로그입니다. 알려진 서버 이름과 주소는 자리 표시자로 대체되었지만 다른 정보가 남아 있을 수 있습니다. 제출하기 전에 주의 깊게 읽어 보세요.';

  @override
  String get crashReportSubmit => '복사 후 보고';

  @override
  String get preReleaseUpdates => '프리릴리스 업데이트 받기';

  @override
  String get addSystemPrivateKeyTip =>
      '현재 개인 키가 없습니다. 시스템 기본 키(~/.ssh/id_rsa)를 추가하시겠습니까?';

  @override
  String get added2List => '작업 목록에 추가되었습니다';

  @override
  String get askAi => 'AI에게 질문';

  @override
  String get askAiInsertTerminal => '터미널에 삽입';

  @override
  String get remoteDesktop => '원격 데스크톱';

  @override
  String get askAiRiskReadOnly => '읽기 전용';

  @override
  String get askAiRiskCaution => '시스템 변경';

  @override
  String get askAiRiskUnvetted => '미검증 호스트';

  @override
  String get askAiRiskDestructive => '높은 위험';

  @override
  String get askAiHistory => '대화 기록';

  @override
  String get askAiNewConversation => '새 대화';

  @override
  String get askAiUntitledConversation => '제목 없음';

  @override
  String get askAiRenameConversation => '대화 이름 바꾸기';

  @override
  String get askAiDeleteConversationTitle => '이 대화를 삭제할까요?';

  @override
  String get askAiDeleteConversationTip => '이 기기에서 삭제합니다. 되돌릴 수 없습니다.';

  @override
  String get agentNoConversations => '저장된 대화 없음';

  @override
  String get agentClearTerminalHistoryTitle => '이 터미널의 대화를 지울까요?';

  @override
  String get agentClearTerminalHistoryTip =>
      '이 서버 터미널의 대화가 이 기기에서 삭제됩니다. 되돌릴 수 없습니다.';

  @override
  String get agentClearAllHistoryTitle => '이 기기의 모든 대화를 지울까요?';

  @override
  String get agentClearAllHistoryTip =>
      '각 서버 터미널의 대화를 포함해 이 기기의 모든 Agent 대화가 삭제됩니다. 되돌릴 수 없습니다.';

  @override
  String get agentTransfer => '가져오기 또는 내보내기';

  @override
  String get agentExportMarkdown => 'Markdown으로 내보내기';

  @override
  String get agentExportJson => 'JSON으로 내보내기';

  @override
  String get agentExportListMarkdown => '목록을 Markdown으로 내보내기';

  @override
  String get agentExportListJson => '목록을 JSON으로 내보내기';

  @override
  String get agentExportAll => '모든 대화 내보내기';

  @override
  String get agentImport => '대화 가져오기';

  @override
  String get agentImportInvalid => '이 파일은 Agent 대화 내보내기 파일이 아닙니다.';

  @override
  String get agentImportNone => '가져올 새 대화가 없습니다.';

  @override
  String agentImportResult(int imported, int skipped) {
    return '$imported개 가져옴. 이미 존재하는 $skipped개 건너뜀.';
  }

  @override
  String get agentSshTerminal => '터미널';

  @override
  String get agentCommandMayStillRun => '중지한 명령이 서버에서 아직 실행 중일 수 있습니다.';

  @override
  String get agentToolShell => '셸';

  @override
  String get agentToolReadFile => '파일 읽기';

  @override
  String get agentToolWriteFile => '파일 쓰기';

  @override
  String get floatOverTabs => '다른 탭 위에 띄우기';

  @override
  String get agentToolSshConnect => 'SSH 연결';

  @override
  String get agentToolSshDisconnect => 'SSH 연결 끊기';

  @override
  String get agentSshConnectTitle => '새 호스트에 연결';

  @override
  String get agentAuthMethod => '인증 방식';

  @override
  String get agentSshConnectTip => 'Agent가 SSH 연결을 요청했습니다. 여기에 비밀번호를 입력하세요.';

  @override
  String get agentAdHocSessions => '임시 연결';

  @override
  String get agentSaveServerTitle => '서버로 저장';

  @override
  String get agentSaveServerTip => '이 호스트의 정보와 입력한 비밀번호는 이 기기에 저장됩니다.';

  @override
  String get agentMonitorOptional => 'Monitor(선택)';

  @override
  String get authFailTip => '인증에 실패했습니다. 정보를 확인하세요';

  @override
  String get autoConnect => '자동 연결';

  @override
  String get autoRun => '자동 실행';

  @override
  String get autoUpdateHomeWidget => '홈 위젯 자동 업데이트';

  @override
  String get availableTabs => '사용 가능한 탭';

  @override
  String get backupEncrypted => '백업이 암호화되어 있습니다';

  @override
  String get backupPassword => '백업 비밀번호';

  @override
  String get backupPasswordRemoveSynced =>
      '동일한 iCloud 키체인을 사용하는 모든 기기에서 백업 비밀번호가 삭제됩니다. 새 비밀번호를 설정할 때까지 동기화가 일시 중지됩니다.';

  @override
  String get backupPasswordRemoved => '백업 비밀번호가 제거되었습니다';

  @override
  String get backupPasswordSet => '백업 비밀번호가 설정되었습니다';

  @override
  String get backupPasswordTip =>
      '백업 및 동기화 데이터를 암호화합니다. 모든 기기에서 동일한 비밀번호를 사용하므로, 한 기기에서 변경하면 다른 기기에서도 새 비밀번호를 입력해 주세요.';

  @override
  String get backupPasswordRequired => '백업에는 백업 비밀번호가 필요합니다';

  @override
  String get backupPasswordWrong => '백업 비밀번호가 올바르지 않습니다';

  @override
  String get connectAll => '모두 연결';

  @override
  String get disconnectAll => '모두 연결 해제';

  @override
  String get distIcon => '배포판 표시';

  @override
  String get distIconIntroLegal =>
      '마크는 이 기기가 원격 시스템에서 읽은 내용만을 나타내며, 그 정보는 틀리거나 오래되었을 수 있고 파생판·재빌드·특정 버전을 뜻하지도 않습니다. 알 수 없을 때는 일반 아이콘을 표시합니다.\n\n각 마크는 해당 소유자의 상표이며, 여기서는 그것이 가리키는 시스템을 지칭하는 데에만 사용됩니다.';

  @override
  String get distIconTip => '각 서버 옆에 실행 중으로 보이는 시스템의 작은 표시를 보여줍니다';

  @override
  String get distNameMap => '이름 매핑';

  @override
  String get distNameMapTip =>
      '배포판의 마크 파일 이름이 호스트 위치에서 앱이 사용하는 이름과 다를 때만 설정하세요. 키에는 앱 내 이름을, 값에는 실제 파일 이름을 입력합니다. 마크가 누락되지 않았다면 비워 두세요.';

  @override
  String get logoUrl => '로고 주소';

  @override
  String get logoUrlTip => '서버 상세 페이지 상단의 큰 이미지. 원래 색 그대로 표시합니다.';

  @override
  String get globe => '지구본';

  @override
  String get locationTip =>
      '지구본에서 이 서버를 그릴 위치. 위도, 경도 순으로 도 단위로 입력합니다. 예: 39.9042, 116.4074';

  @override
  String get markUrl => '마크 주소';

  @override
  String get markUrlTip =>
      '목록에서 서버 이름 옆에 표시되는 작은 마크. 비워 두면 표시하지 않습니다.\n\n로고와 같은 이미지가 아닙니다';

  @override
  String get navTabMenuTip =>
      '탭을 길게 누르거나 마우스 오른쪽 버튼으로 클릭하면 해당 탭의 모든 서버를 한 번에 연결하거나 연결 해제할 수 있습니다.';

  @override
  String nTags(int count) {
    return '태그 $count개';
  }

  @override
  String get remoteBackupPasswordRequired => '원격 백업에는 비어 있지 않은 백업 비밀번호가 필요합니다';

  @override
  String get monitorHttpsRequired =>
      '원격 Monitor에는 HTTPS가 필요합니다. 해당 Monitor에 HTTP를 허용한 경우는 예외입니다.';

  @override
  String get monitorAllowInsecureHttp => 'HTTP 허용';

  @override
  String get plainHttpTitle => '이 Monitor는 암호화되지 않은 HTTP로 제공됩니다.';

  @override
  String get plainHttpTip =>
      '비밀번호와 앱이 요청하는 모든 데이터가 암호화되지 않은 상태로 전송됩니다. 연결을 허용하기 전에는 데이터가 전송되지 않습니다.';

  @override
  String get allowForThisServer => '이 서버에만 허용';

  @override
  String get viewError => '오류 보기';

  @override
  String get copyConnectionTrace => '연결 추적 복사';

  @override
  String get monitorAllowInsecureHttpTip =>
      'HTTP 외에 전송 자체가 암호화되는 신뢰할 수 있는 사설망에서만. 예를 들어 Tailscale';

  @override
  String monitorHttpTip(String url) {
    return 'SSH로 명령을 실행하는 대신 **Monitor**의 HTTP API를 통해 이 서버의 상태를 읽습니다.\n\n먼저 서버에 Monitor를 설치해야 합니다. 차트, Watch 앱, 홈 화면 위젯은 Monitor가 있어야 사용할 수 있습니다.\n\n[Monitor 설치 방법]($url)';
  }

  @override
  String get backupThemesNotRestored =>
      '복원했지만 다음 테마는 복원되지 않았습니다. 테마 스토어나 원본 파일에서 다시 설치하세요.';

  @override
  String get icloudBackupStateConflict => '충돌 감지됨';

  @override
  String get bgRun => '백그라운드 실행';

  @override
  String get bgRunTip =>
      '이 스위치는 프로그램이 백그라운드에서 실행을 시도한다는 의미입니다. 실제 백그라운드 실행 가능 여부는 권한 활성화 여부에 따라 다릅니다. AOSP 기반 Android ROM의 경우, 이 앱의 \"배터리 최적화\"를 비활성화해 주세요. MIUI / HyperOS의 경우, 절전 정책을 \"무제한\"으로 변경해 주세요.';

  @override
  String get trayReadings => '측정값';

  @override
  String get trayChart => '차트';

  @override
  String get trayChartNone => '없음';

  @override
  String get trayCompact => '간결한 행';

  @override
  String get trayCompactTip =>
      '차트 없이 서버당 한 줄로 표시합니다. Linux는 패널 메뉴를 D-Bus로 전송하며 사용자 지정 레이아웃 대신 레이블을 전달하므로 항상 한 줄 레이아웃을 사용하지만, 선택한 차트를 이미지로 포함할 수 있습니다.';

  @override
  String get trayKeepRunning => '트레이에서 계속 실행';

  @override
  String get trayKeepRunningTip =>
      '창을 닫아도 앱이 메뉴 막대 또는 알림 영역에 남아 서버를 계속 모니터링합니다. 끄면 닫기 버튼으로 앱이 종료됩니다.';

  @override
  String get desktopStartup => '시작';

  @override
  String get launchAtLogin => '로그인 시 자동 실행';

  @override
  String get startMinimized => '트레이로 최소화하여 시작';

  @override
  String get bgRunNeedsNotification =>
      '백그라운드 실행에는 상주 알림이 필요하지만, 이 앱에는 알림 권한이 없습니다. 눌러서 알림을 허용하세요.';

  @override
  String get clearAllStatsContent => '모든 서버 연결 통계를 삭제하시겠습니까? 이 작업은 되돌릴 수 없습니다.';

  @override
  String get clearAllStatsTitle => '모든 통계 삭제';

  @override
  String get clearAllSettings => '모든 설정 지우기';

  @override
  String clearServerStatsContent(String serverName) {
    return '서버 \"$serverName\"의 연결 통계를 삭제하시겠습니까? 이 작업은 되돌릴 수 없습니다.';
  }

  @override
  String clearServerStatsTitle(String serverName) {
    return '$serverName 통계 삭제';
  }

  @override
  String get clearThisServerStats => '이 서버의 통계 삭제';

  @override
  String get closeAfterSave => '저장 후 닫기';

  @override
  String get collapseUITip => 'UI의 긴 목록을 기본적으로 접을지 여부';

  @override
  String get connectionDetails => '연결 상세 정보';

  @override
  String get connectionStats => '연결 통계';

  @override
  String get connectionStatsDesc => '서버 연결 성공률 및 기록 보기';

  @override
  String get containerTrySudoTip =>
      '예를 들어 앱의 사용자 이름은 aaa인데 Docker가 root 사용자로 설치되어 있다면 이 옵션을 사용 설정하세요.';

  @override
  String get containerSudoPasswordRequired =>
      'Docker에 접근하려면 sudo 비밀번호가 필요합니다. 비밀번호를 입력하세요.';

  @override
  String get containerSudoPasswordIncorrect =>
      'sudo 비밀번호가 잘못되었거나 현재 계정에 sudo 권한이 없습니다. 다시 시도하세요.';

  @override
  String get copyPath => '경로 복사';

  @override
  String get customCmd => '사용자 정의 명령어';

  @override
  String get deleteServers => '서버 일괄 삭제';

  @override
  String get deleteDirRecursive => '폴더와 그 안의 모든 항목 삭제';

  @override
  String get dirEmpty => '폴더가 비어 있는지 확인해 주세요.';

  @override
  String get discoverSshServers => 'SSH 서버 검색';

  @override
  String get discoveryFailed => '검색 실패';

  @override
  String get distro => '배포판';

  @override
  String get diskHealth => '디스크 상태';

  @override
  String dl2Local(String fileName) {
    return '$fileName을(를) 로컬에 다운로드하시겠습니까?';
  }

  @override
  String get dockerEmptyRunningItems =>
      '실행 중인 컨테이너가 없습니다.\n다음과 같은 원인이 있을 수 있습니다:\n- Docker 설치 사용자와 앱에 설정된 사용자 이름이 다릅니다.\n- 환경 변수 DOCKER_HOST가 올바르게 읽히지 않았습니다. 터미널에서 `echo \$DOCKER_HOST`를 실행하여 확인할 수 있습니다.';

  @override
  String get dockerProjectOther => '기타';

  @override
  String get dockerPruneTip => '사용하지 않는 데이터를 제거하여 디스크 공간을 확보합니다';

  @override
  String get editVirtKeys => '가상 키';

  @override
  String get editorHighlightTip =>
      '현재 코드 하이라이팅 성능이 이상적이지 않습니다. 성능 향상을 위해 선택적으로 끌 수 있습니다.';

  @override
  String get envVars => '환경 변수';

  @override
  String get extraArgs => '추가 인수';

  @override
  String fileTooLarge(String file, String size, String sizeMax) {
    return '파일 “$file”의 크기 $size이(가) 최대 크기 $sizeMax을(를) 초과합니다.';
  }

  @override
  String changedElsewhereOverwrite(String name) {
    return '\'$name\'이(가) 연 이후 다른 곳에서 변경되었습니다. 덮어쓸까요?';
  }

  @override
  String fileChangedOverwrite(String file) {
    return '\'$file\'이(가) 연 이후 서버에서 변경되었습니다. 덮어쓸까요?';
  }

  @override
  String get fileDirGone => '이 폴더는 더 이상 없습니다';

  @override
  String get fileDirGoneTip => '삭제되었거나 이름이 바뀌었습니다';

  @override
  String get fullScreen => '전체 화면';

  @override
  String get fullScreenAllServers => '모든 서버';

  @override
  String get fullScreenOneServer => '서버 하나';

  @override
  String fullScreenConnectedFmt(int connected, int total) {
    return '$connected / $total 연결됨';
  }

  @override
  String get fullScreenExit => '전체 화면 종료';

  @override
  String get fullScreenJitter => '번인 방지';

  @override
  String get fullScreenTip =>
      '기기를 가로 모드로 회전할 때 전체 화면 모드를 활성화하시겠습니까? 이 옵션은 서버 탭에만 적용됩니다.';

  @override
  String get goto => '이동';

  @override
  String get homeTabs => '홈 탭';

  @override
  String get homeTabsCustomizeDesc => '홈 페이지에 표시할 탭과 순서를 사용자 지정합니다';

  @override
  String get image => '이미지';

  @override
  String get macDmgImportDenied => 'macOS가 이전 버전의 데이터를 읽도록 허용하지 않았습니다';

  @override
  String get macDmgImported => '이전 버전의 데이터를 가져왔습니다';

  @override
  String get macDmgImportFailed => '이전 버전의 데이터를 읽지 못했습니다';

  @override
  String get macDmgTitle => 'DMG 버전';

  @override
  String get showHiddenFiles => '숨김 파일 표시';

  @override
  String get sshKeyAlgorithm => '알고리즘';

  @override
  String get sshKeyComment => '설명';

  @override
  String get sshKeyGenerate => '키 쌍 생성';

  @override
  String get sshKeyGenerating => '생성 중…';

  @override
  String sshKeyLockedFmt(String name) {
    return '개인 키 [$name]의 잠금이 해제되지 않았습니다.';
  }

  @override
  String get sshKeyPassphraseTip =>
      '선택 사항. 암호를 설정하면 개인 키가 암호화되어 저장되며, 연결에서 이 키를 처음 사용할 때 입력을 요구합니다.';

  @override
  String get sshKeyPassphraseWrong => '암호가 올바르지 않습니다.';

  @override
  String get sshKeyPublicKey => '공개 키';

  @override
  String get sshKeyPublicKeyTip => '이 줄을 서버의 ~/.ssh/authorized_keys에 추가하세요.';

  @override
  String get sshKeyRecommended => '권장';

  @override
  String get rememberKeyPassphrase => '키 암호 문구 기억';

  @override
  String get rememberKeyPassphraseTip =>
      '암호화된 개인 키의 암호를 저장하여 앱을 다시 시작해도 다시 묻지 않습니다. 이 옵션을 끄면 기기에 저장된 암호가 삭제됩니다.';

  @override
  String sshKeyUnlockTip(String name) {
    return '개인 키 [$name]의 암호를 입력하세요.';
  }

  @override
  String get ungrouped => '그룹 없음';

  @override
  String get containerReclaimable => '회수 가능';

  @override
  String get unused => '미사용';

  @override
  String get dangling => '댕글링';

  @override
  String get pruneUnusedImages => '미사용 이미지 정리';

  @override
  String get pruneDanglingImages => '댕글링 이미지 정리';

  @override
  String get pruneImages => '이미지 정리';

  @override
  String get unusedTaggedImages => '사용하지 않는 태그 이미지';

  @override
  String get pruneDanglingImagesTip => '댕글링 이미지만 제거합니다.';

  @override
  String get pruneUnusedImagesTip => '어떤 컨테이너에서도 사용하지 않는 태그 이미지도 제거합니다.';

  @override
  String get includeUnusedVolumesTip => '어떤 컨테이너에서도 사용하지 않는 볼륨도 제거합니다.';

  @override
  String get pruneCommandPreview => '명령 미리보기';

  @override
  String get pruneForceSshTip => '-f는 대화형 확인을 건너뛰며 SSH 실행에서 항상 활성화됩니다.';

  @override
  String get pruneVolumes => '볼륨 정리';

  @override
  String get pruneUnusedData => '사용하지 않는 데이터 정리';

  @override
  String get pull => '풀';

  @override
  String get invalidHostFormat => '잘못된 호스트 형식입니다. IPv4, IPv6, 도메인 문자만 허용됩니다.';

  @override
  String nameAlreadyExistsFmt(String name) {
    return '\'$name\'은(는) 이미 존재합니다';
  }

  @override
  String get noJumpServerAvailable => '사용 가능한 점프 서버가 없습니다.';

  @override
  String get keepForeground => '앱을 포그라운드에 유지해 주세요!';

  @override
  String get keepStatusWhenErr => '마지막 서버 상태 유지';

  @override
  String get keepStatusWhenErrTip => '스크립트 실행 중 오류가 발생한 경우에만';

  @override
  String get keyAuth => '키 인증';

  @override
  String get lastFailure => '마지막 실패';

  @override
  String get lastSuccess => '마지막 성공';

  @override
  String get letterCache => '일반 키보드 입력';

  @override
  String get letterCacheTip =>
      '이 옵션을 켜면 입력 내용이 일반 IME를 거치며, 일부 시스템에서는 터미널의 보안 키보드 안내를 피할 수 있습니다.';

  @override
  String get linuxShellTip => '터미널을 시작할 셸. 비우면 /bin/sh로 돌아갑니다.';

  @override
  String get linuxDnsTip => 'DNS 서버입니다. 비워 두면 기본 설정을 사용합니다.';

  @override
  String get linuxMirrorTip => '선택한 배포판의 패키지 미러입니다. 비워 두면 기본 미러를 사용합니다.';

  @override
  String linuxMirrorOf(String distro) {
    return '$distro 미러';
  }

  @override
  String madeWithLove(String myGithub) {
    return '$myGithub가 ❤️를 담아 만들었습니다.';
  }

  @override
  String get maxRetryCount => '서버 재연결 시도 최대 횟수';

  @override
  String get mirror => '미러';

  @override
  String get needRestart => '앱을 다시 시작해야 합니다';

  @override
  String get newContainer => '새 컨테이너';

  @override
  String get noConnectionStatsData => '연결 통계 데이터가 없습니다';

  @override
  String get noPrivateKeyTip => '개인 키가 존재하지 않습니다. 삭제되었거나 설정 오류일 수 있습니다.';

  @override
  String get noPromptAgain => '다시 묻지 않기';

  @override
  String get openLastPath => '마지막 경로 열기';

  @override
  String get openLastPathTip => '서버마다 다른 기록이 있으며, 기록은 종료 시의 경로입니다';

  @override
  String get parseContainerStatsTip => 'Docker 점유 상태 파싱이 비교적 느립니다.';

  @override
  String get privateKey => '개인 키';

  @override
  String privateKeyNotFoundFmt(String keyId) {
    return '개인 키 [$keyId]을(를) 찾을 수 없습니다.';
  }

  @override
  String get bmcPowerOnAction => '전원 켜기';

  @override
  String get bmcShutdown => '종료';

  @override
  String get bmcForceOff => '강제 종료';

  @override
  String get restart => '재시작';

  @override
  String get bmcPowerCycle => '전원 재투입';

  @override
  String bmcPowerConfirm(String server, String resetType) {
    return '$server에 실행할까요? 서비스에 \"$resetType\"을 보냅니다';
  }

  @override
  String get bmcPowerDone => '전원 상태가 바뀌었습니다';

  @override
  String get bmcPowerAccepted =>
      '접수되었지만 전원 상태는 아직 바뀌지 않았습니다. graceful 동작은 OS에 달려 있습니다';

  @override
  String get bmcPowerUnsupported => '이 서비스는 이 유형의 작업을 지원하지 않습니다.';

  @override
  String get bmcUnauthorized => 'BMC가 이 계정을 거부했습니다';

  @override
  String get bmcAccountMissing => '이 BMC에 계정이 설정되지 않았습니다';

  @override
  String get bmcPowerOn => '전원 켜짐';

  @override
  String get bmcPowerOff => '전원 꺼짐';

  @override
  String get bmcCertRejected => '인증서가 거부됨 — 서버 설정에서 확인하세요';

  @override
  String get bmcNotAService => '이 주소에는 Redfish 서비스가 없습니다';

  @override
  String get bmcNoSystem => '서비스에서 시스템 정보를 보고하지 않았습니다.';

  @override
  String get bmcSensorsTruncated => '앞쪽 센서만 표시됩니다';

  @override
  String get bmcMultipleSystems => '첫 번째 시스템만 표시됩니다';

  @override
  String get bmcTip =>
      'BMC는 메인보드에 있는 별도의 컴퓨터로, 호스트 OS가 응답하지 않아도 접근할 수 있습니다. 여기서 설정하면 서버가 꺼져 있거나 멈춰 있어도 전원 상태와 하드웨어 센서를 읽을 수 있습니다. Redfish가 필요하며 대략 2016년 이후 기업용 하드웨어는 대부분 지원합니다.';

  @override
  String get bmcCert => '인증서';

  @override
  String get bmcCertPinned => '확인 후 고정됨';

  @override
  String get bmcCertUnreviewed => '아직 확인하지 않음 — 눌러서 인증서 보기';

  @override
  String get bmcCertExpired => '만료되었습니다.';

  @override
  String get bmcAddrInvalid => 'BMC 주소는 URL이어야 합니다. 예: https://10.0.0.9';

  @override
  String privateKeyFileUnreadable(String path, String reason) {
    return '개인 키 파일 $path을(를) 읽을 수 없습니다: $reason';
  }

  @override
  String get pushToken => '푸시 토큰';

  @override
  String get liveActivity => '실시간 활동';

  @override
  String get liveActivityTip =>
      '잠금 화면과 Dynamic Island에 터미널 세션을 표시합니다. 기기를 잠금 해제하지 않아도 서버 이름과 연결 상태를 확인할 수 있습니다.';

  @override
  String get liveActivitySystemDisabled =>
      'iOS에서 허용하지 않습니다. 스위치는 설정 › ServerBox › 실시간 활동과 설정 › Face ID 및 암호 › 실시간 활동에 있습니다.';

  @override
  String get proxyCommandNeedsLinux =>
      'ProxyCommand는 이 기기의 Linux 환경에서 실행됩니다. 먼저 Linux 시스템을 설치하세요.';

  @override
  String get pvePasswordRequired => 'PVE 비밀번호가 필요합니다. 서버 설정에서 설정해 주세요.';

  @override
  String get pveOtpRequired =>
      '이 PVE 서버에는 2단계 인증이 활성화되어 있습니다. OTP 코드를 입력해 주세요.';

  @override
  String get pveOtpCodeRequired => 'OTP 코드가 필요합니다.';

  @override
  String get pveOtpVerificationFailed => 'OTP 인증에 실패했습니다. 새 코드로 다시 시도해 주세요.';

  @override
  String get pveOtpTitle => 'OTP 인증';

  @override
  String get pveOtpLabel => 'OTP 코드';

  @override
  String get pveInvalidResponseBody => 'PVE 로그인이 잘못된 응답 본문을 반환했습니다.';

  @override
  String get pveInvalidResponseData => 'PVE 로그인 응답에 유효한 data 필드가 없습니다.';

  @override
  String get pveMissingAuthTicket => 'PVE 로그인은 성공했지만 인증 티켓이 반환되지 않았습니다.';

  @override
  String get pveLoadingConnect => '연결하는 중...';

  @override
  String get pvePassword => 'PVE 비밀번호';

  @override
  String get pvePasswordHint => 'SSH 키 인증을 사용하는 경우에도 입력해야 합니다.';

  @override
  String get read => '읽기';

  @override
  String get recentConnections => '최근 연결';

  @override
  String get rememberPwdInMem => '메모리에 비밀번호 저장';

  @override
  String get rememberPwdInMemTip => '컨테이너 관리, 일시 중지 등의 작업에 이 비밀번호가 필요합니다.';

  @override
  String get remotePath => '원격 경로';

  @override
  String rootfsUpdateTip(
    String distro,
    String installed,
    String latest,
    String pm,
  ) {
    return '현재 $distro $installed이(가) 설치되어 있으며 $latest(으)로 업데이트할 수 있습니다. 업데이트하면 컨테이너 전체를 다시 다운로드하고 교체하므로 $pm의 데이터가 삭제됩니다.';
  }

  @override
  String linuxSystemInUse(String name) {
    return '$name의 터미널을 닫은 뒤 삭제하세요';
  }

  @override
  String get rootfsSubtitle => '이 기기의 Linux 사용자 공간';

  @override
  String rootfsInstallTip(String distro, String version, int size) {
    return '$distro $version(약 $size MB)을 내려받아 이 기기에 풉니다.';
  }

  @override
  String get sameIdServerExist => 'ID가 같은 서버가 이미 있습니다.';

  @override
  String get second => '초';

  @override
  String get serverFilesUnavailableTip =>
      '이 서버에 SSH로 연결하거나 Monitor를 설치하고 파일 API를 사용 설정해야 합니다.';

  @override
  String get back => '뒤로';

  @override
  String get history => '기록';

  @override
  String get homeDir => '홈';

  @override
  String selected(int count) {
    return '$count개 선택됨';
  }

  @override
  String get sendTo => '보낼 위치…';

  @override
  String get serverFuncBtns => '서버 기능 버튼';

  @override
  String get serverOrder => '서버 순서';

  @override
  String get serverOverview => '서버 개요';

  @override
  String get serverOverviewTip => '서버 목록 상단에 개요를, 열린 서버 위에 서버 전환 막대를 표시합니다';

  @override
  String get serverTabEmpty => '아직 서버가 없습니다';

  @override
  String get serverTabConnBadge => '서버 탭에 표시할 연결 수';

  @override
  String get serverTabConnBadgeTip => '연결된 서버 수입니다(예: 2/4).';

  @override
  String get serverTabRequired => '서버 탭은 제거할 수 없습니다';

  @override
  String get shareCodeHint => '이 숫자는 수신자에게 별도로 알려 주세요. QR 코드에는 포함되어 있지 않습니다.';

  @override
  String get shareCodePrompt => '6자리 코드';

  @override
  String get shareCodeTitle => '일회용 코드';

  @override
  String get shareExpired => '이 공유는 만료되었습니다. 새 공유를 요청하세요.';

  @override
  String get shareImportFile => '공유 파일에서 가져오기';

  @override
  String get shareImportTitle => '공유 서버 가져오기';

  @override
  String get shareIncludesKey => '공유 데이터에 개인 키가 포함되어 있습니다.';

  @override
  String get shareOmittedBmc => 'BMC 인증 정보. 주소는 포함되지만 인증 정보는 포함되지 않습니다.';

  @override
  String get shareOmittedJump => '점프 서버. 이 기기에 별도의 서버로 저장되어 있기 때문입니다.';

  @override
  String get shareOmittedKeyPath => '키 파일. 해당 경로는 이 기기에서만 유효하기 때문입니다.';

  @override
  String get shareOmittedMissingKey => '개인 키. 이 기기의 키 저장소에 없기 때문입니다.';

  @override
  String get shareOmittedTip => '포함되지 않은 항목이며 수신자가 직접 설정해야 합니다:';

  @override
  String get sharePassphraseTip =>
      '이 암호로 파일을 암호화합니다. 서버를 가져올 때 수신자가 입력해야 하며 복구할 수 없습니다.';

  @override
  String shareQrTip(int minutes) {
    return '이 QR 코드의 연결 정보는 암호화되어 있습니다. 공유는 $minutes분 후 만료됩니다.';
  }

  @override
  String get shareScanQr => 'QR 코드 스캔';

  @override
  String shareServerExists(String name) {
    return '이 기기의 “$name” 서버가 이미 이 주소를 사용하고 있습니다. 그래도 가져올까요?';
  }

  @override
  String get shareTooBigForQr => 'QR 코드에 담기에는 너무 큽니다. 대신 파일로 공유하세요.';

  @override
  String get shareTooNew =>
      '이 공유는 더 최신 버전의 ServerBox에서 생성되었습니다. 앱을 업데이트한 후 열어 주세요.';

  @override
  String get shareUnreadable => '유효한 ServerBox 공유 데이터가 아닙니다.';

  @override
  String get shareVia => '공유 방법';

  @override
  String get sftpDlPrepare => '연결 준비 중...';

  @override
  String get sftpEditorTip =>
      '비워 두면 앱 내장 편집기를 사용합니다. `vim` 같은 편집기를 지정할 수도 있습니다(`EDITOR` 환경 변수에서 자동으로 가져오는 것을 권장).';

  @override
  String get sftpRmrDirSummary => 'SFTP에서 `rm -r`을 사용하여 폴더를 삭제합니다.';

  @override
  String get sftpSSHConnected => 'SFTP 연결됨';

  @override
  String get sftpShowFoldersFirst => '폴더 우선 표시';

  @override
  String get sftpUnavailableUseScp =>
      '많은 임베디드 장비처럼 이 호스트에 SFTP 하위 시스템이 없다면, 서버 설정에서 파일 전송을 SCP로 바꾸세요.';

  @override
  String get sshFileTransportTip =>
      '요즘 장비는 SFTP를 쓰세요. SSH 서버에 SFTP 하위 시스템이 없는 오래된 장비나 임베디드 장비는 SCP를 고르면 됩니다. `scp` 명령과, `find`·`stat`·`mv`·`chmod` 같은 일반적인 파일 명령이 갖춰진 셸 환경이 필요합니다.';

  @override
  String get specifyDev => '장치 지정';

  @override
  String get specifyDevTip => '네트워크 트래픽은 기본적으로 모든 장치를 합칩니다. 여기서 지정할 수 있습니다';

  @override
  String get tempIsCelsiusTip =>
      '사용 설정하면 온도를 밀리섭씨가 아닌 섭씨로 처리합니다. 온도가 잘못 표시될 때만 사용하세요(예: 실제로는 58°C인데 0.1°C로 표시되는 경우).';

  @override
  String get diskCountsNetwork => '네트워크 파일 시스템을 합계에 포함';

  @override
  String get diskCountsNetworkTip =>
      'NFS, SMB 등의 네트워크 마운트는 항상 목록에 표시됩니다. 다른 컴퓨터의 저장 공간이므로 기본적으로 디스크 합계에 포함되지 않습니다. 이 설정은 SSH로 상태를 수집할 때 적용됩니다. Monitor를 사용하는 경우에는 Monitor 자체 설정을 따릅니다.';

  @override
  String get diskCountsNetworkAgentTip =>
      'NFS, SMB 등의 네트워크 마운트는 항상 목록에 표시됩니다. 다른 컴퓨터의 저장 공간이므로 기본적으로 디스크 합계에 포함되지 않습니다. Monitor가 기록을 저장하고 디스크 알림을 판단할 때도 이 합계를 사용합니다.';

  @override
  String spentTime(String time) {
    return '소요 시간: $time';
  }

  @override
  String get sshConfigFound => '시스템에서 SSH 설정을 찾았습니다.';

  @override
  String get sshConfigImport => 'SSH 설정 가져오기';

  @override
  String get sshConfigImportPermission =>
      '~/.ssh/config를 읽고 서버 설정을 자동으로 가져오도록 허용할까요?';

  @override
  String get sshConfigImportTip => '첫 서버 생성 시 ~/.ssh/config 읽기 안내';

  @override
  String sshHostKeyChangedDesc(String serverName) {
    return '$serverName의 SSH 호스트 키가 변경되었습니다. 이 서버를 신뢰하는 경우에만 연결을 계속하세요.';
  }

  @override
  String get sshHostKeyType => 'SSH 호스트 키 유형';

  @override
  String get sshKnownHostKeys => '알려진 호스트';

  @override
  String get sshKnownHostKeysTip => '이 앱이 수락한 호스트 키';

  @override
  String sshHostKeyNewDesc(String serverName) {
    return '$serverName에서 새 SSH 호스트 키를 받았습니다. 신뢰하기 전에 fingerprint를 확인하세요.';
  }

  @override
  String sshHostKeyStoredFingerprint(String fingerprint) {
    return '저장된 지문: $fingerprint';
  }

  @override
  String get sshVerificationCode => '인증 코드';

  @override
  String get sshConfigManualSelect => 'SSH 설정 파일을 수동으로 선택하시겠습니까?';

  @override
  String get sshConfigPermissionDenied =>
      'macOS 권한으로 인해 SSH 설정 파일에 접근할 수 없습니다.';

  @override
  String get sshTermHelp =>
      '터미널이 스크롤 가능할 때, 가로로 드래그하면 텍스트를 선택할 수 있습니다. 키보드 버튼을 누르면 키보드가 켜지거나 꺼집니다. 파일 아이콘은 현재 경로를 SFTP로 엽니다. 클립보드 버튼은 텍스트가 선택되어 있을 때 내용을 복사하고, 텍스트가 선택되어 있지 않고 클립보드에 내용이 있을 때 터미널에 붙여넣습니다. 코드 아이콘은 코드 스니펫을 터미널에 붙여넣고 실행합니다.';

  @override
  String get sshVirtualKeyAutoOff => '가상 키 자동 전환';

  @override
  String get supportFmtArgs => '다음 형식 매개변수가 지원됩니다:';

  @override
  String get suspendTip => 'suspend 기능을 사용하려면 root 권한과 systemd가 필요합니다.';

  @override
  String switchTo(String val) {
    return '$val(으)로 전환';
  }

  @override
  String get syncedData => '동기화 데이터';

  @override
  String get syncSecrets => 'sudo 비밀번호 및 API 키';

  @override
  String get keyPassphrases => '키 암호';

  @override
  String get syncFiles => '글꼴, 이미지 및 Skills';

  @override
  String get syncRemoteTooNew =>
      '상위 버전의 ServerBox에서 생성된 동기화 데이터입니다. 계속 동기화하려면 앱을 업데이트하세요.';

  @override
  String get syncPasswordMismatch =>
      '동기화 데이터가 다른 백업 비밀번호로 암호화되어 있습니다. 다른 기기에서 사용 중인 백업 비밀번호를 입력하세요.';

  @override
  String get syncUnreachable => '동기화 서버에 연결할 수 없습니다. 네트워크 연결을 확인한 후 다시 시도하세요.';

  @override
  String get termFontSizeTip =>
      '이 설정은 터미널 크기(너비 및 높이)에 영향을 줍니다. 현재 세션의 글꼴 크기를 조정하려면 터미널 페이지에서 확대/축소할 수 있습니다.';

  @override
  String get textScalerTip =>
      '1.0 => 100% (원래 크기), 서버 페이지의 일부 글꼴에만 적용되며 변경을 권장하지 않습니다.';

  @override
  String get times => '회';

  @override
  String get trySudo => 'sudo 사용 시도';

  @override
  String get sudoPromptNotFound => 'sudo 비밀번호 프롬프트가 없습니다.';

  @override
  String get updateServerStatusInterval => '서버 상태 업데이트 간격';

  @override
  String get useNoPwd => '비밀번호 사용 안 함';

  @override
  String get usePodmanByDefault => '기본적으로 Podman 사용';

  @override
  String get priority => '우선순위';

  @override
  String get used => '사용됨';

  @override
  String get viewDetails => '상세 보기';

  @override
  String get virtKeyHelpIME => '키보드 켜기/끄기';

  @override
  String get virtKeyHelpSFTP => '현재 디렉토리를 SFTP로 열기.';

  @override
  String get virtKeyHelpSnippet => '스니펫을 골라 이 터미널에서 실행합니다.';

  @override
  String get virtKeyHelpTmux => 'tmux 세션과 창을 전환합니다.';

  @override
  String get virtKeyIntroActions => '바로가기';

  @override
  String get virtKeyIntroActionsTip =>
      '이 키들은 문자를 입력하지 않고 기능을 엽니다. 길게 누르면 설명을 볼 수 있습니다.';

  @override
  String get virtKeyIntroCustomizeTip =>
      '터미널 설정에서 순서를 바꾸거나, 키를 더 켜거나(파일, sudo, F1–F12 등), 쓰지 않는 키를 숨길 수 있습니다.';

  @override
  String get virtKeyIntroModifiers => '조합 키';

  @override
  String get virtKeyIntroModifiersTip =>
      '한 번 눌러 켠 다음 키보드의 글자를 누르세요. 바로 다음 한 키에만 적용됩니다.';

  @override
  String get virtKeyIntroNav => '커서 이동';

  @override
  String get virtKeyIntroNavTip => '이 키들은 커서를 옮깁니다. 방향키를 길게 누르면 반복됩니다.';

  @override
  String get virtKeyIntroSelect => '터미널에 스크롤할 내용이 있으면 가로로 끌어 텍스트를 선택할 수 있습니다.';

  @override
  String get virtKeyRows => '한 번에 표시할 줄 수';

  @override
  String get virtKeyRowsTip => '나머지는 별도의 페이지에 놓이며 옆으로 밀어 넘깁니다.';

  @override
  String get waitConnection => '연결이 설정될 때까지 기다려 주세요.';

  @override
  String get wakeLock => '화면 깨우기 유지';

  @override
  String get watchNotPaired => '페어링된 Apple Watch가 없습니다';

  @override
  String get webdavSettingEmpty => 'WebDav 설정이 비어 있습니다';

  @override
  String get whenOpenApp => '앱을 열 때';

  @override
  String get wolTip => 'WOL (Wake-on-LAN)을 설정하면 서버에 연결할 때마다 WOL 요청이 전송됩니다.';

  @override
  String get write => '쓰기';

  @override
  String get writeScriptFailTip =>
      '스크립트 작성에 실패했습니다. 권한이 부족하거나 디렉토리가 존재하지 않을 수 있습니다.';

  @override
  String get sshPasswordChangeRequiredTip =>
      '비밀번호가 만료되었습니다. 터미널을 열어 비밀번호를 변경한 다음 저장된 비밀번호를 업데이트하세요.';

  @override
  String get writeScriptTip =>
      'SSH로 연결된 서버에만 적용됩니다. 연결 후 시스템 상태를 모니터링하기 위한 스크립트가 `~/.config/server_box` \n | `/tmp/server_box`에 작성됩니다. 스크립트 내용을 확인할 수 있습니다.';

  @override
  String get menuGitHubRepository => 'GitHub 저장소';

  @override
  String get podmanDockerEmulationDetected =>
      'Podman Docker 에뮬레이션이 감지되었습니다. 설정에서 Podman으로 전환해 주세요.';

  @override
  String get betaTip => '이 기능은 아직 베타 테스트 중입니다. 정상 동작이 보장되지 않습니다.';

  @override
  String get portForward_startPrompt => '포트 포워딩 규칙을 추가하여 시작하세요';

  @override
  String get portForward_localHost => '로컬 호스트';

  @override
  String get portForward_localPort => '로컬 포트';

  @override
  String get portForward_remoteHost => '원격 호스트';

  @override
  String get portForward_remotePort => '원격 포트';

  @override
  String portForward_deleteConfirmFmt(String name) {
    return '$name을(를) 삭제하시겠습니까?';
  }

  @override
  String get sponsor => '후원';

  @override
  String get sortByJoinTime => '가입 시간순';

  @override
  String get tmuxAutoAttach => 'tmux 자동 연결';

  @override
  String get tmuxAuto => '자동 tmux';

  @override
  String get tmuxAutoTip => 'SSH로 접속할 때 tmux를 자동으로 시작하거나 연결합니다';

  @override
  String get tmuxSessionSelector => '세션 선택기';

  @override
  String get tmuxSessionSelectorTip => '접속할 때 세션 선택기를 표시합니다';

  @override
  String get tmuxDefaultSessionName => '기본 세션 이름';

  @override
  String get tmuxSessionName => '세션 이름';

  @override
  String get tmuxNewSession => '새 세션';

  @override
  String get tmuxNewWindow => '새 창';

  @override
  String get tmuxNoWindowsFound => '창을 찾을 수 없습니다';

  @override
  String tmuxWindowCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '창 $count개',
    );
    return '$_temp0';
  }

  @override
  String get tmuxAttached => '연결됨';

  @override
  String get tmuxSkip => '건너뛰기';

  @override
  String get tmuxNotAvailable => 'tmux를 사용할 수 없습니다';

  @override
  String containerSegmentsMismatch(int count) {
    return '컨테이너 응답 세그먼트 수가 예상과 다릅니다: $count';
  }

  @override
  String get containerOperationInProgress => '다른 컨테이너 작업이 이미 진행 중입니다';

  @override
  String processCount(int count) {
    return '프로세스 $count개';
  }

  @override
  String get processParseUnsupportedOutput => '이 프로세스 목록 형식은 지원되지 않습니다.';

  @override
  String get processParseInvalidRows => '일부 프로세스 항목을 읽을 수 없습니다.';

  @override
  String get processParseInvalidWindowsJson => 'Windows 프로세스 응답을 읽을 수 없습니다.';

  @override
  String get processParseInvalidWindowsRows => '일부 Windows 프로세스 항목을 읽을 수 없습니다.';

  @override
  String get processKillTargetChanged =>
      '프로세스가 변경되었거나 종료되었습니다. 목록을 새로 고친 후 다시 시도하세요.';

  @override
  String get processSearchHint => '이름, 사용자 또는 PID';

  @override
  String processShowKernelThreads(int count) {
    return '커널 스레드 $count개 표시';
  }

  @override
  String get processForceKill => '강제 종료';

  @override
  String get processStarted => '시작됨';

  @override
  String get processThreads => '스레드';

  @override
  String get watchServers => '워치에 표시할 서버';

  @override
  String get watchServersTip =>
      '시계는 스스로 Monitor에서 가져오므로 Monitor가 설정된 서버만 고를 수 있습니다.';

  @override
  String get watchNoMonitorServer => 'Monitor가 설정된 서버가 없습니다.';

  @override
  String get legacyStatusGoneTitle => '상태 URL이 더 이상 작동하지 않습니다';

  @override
  String get legacyStatusGoneBody =>
      '워치 앱과 홈 위젯은 직접 입력한 `/status` 주소를 읽었습니다. 이 엔드포인트는 제거되었습니다. 현재 값을 텍스트로만 반환할 수 있었고, 그래서 그래프를 표시할 수 없었습니다.\n\n이제는 Monitor의 인증된 API를 읽으므로 추이를 그리고 앱과 자동으로 동기화됩니다. 앱에서 서버를 한 번 설정하면 모든 워치와 위젯이 이를 가져옵니다.';

  @override
  String get services => '서비스';

  @override
  String get status => '상태';

  @override
  String get enable => '활성화';

  @override
  String get disable => '비활성화';

  @override
  String get starting => '시작 중';

  @override
  String get stopping => '중지 중';

  @override
  String get serviceManagerUnsupported => '지원되지 않는 서비스 관리자';

  @override
  String get serviceManagerUnsupportedTip =>
      '이 서버의 서비스 관리자는 아직 ServerBox에서 지원되지 않습니다. systemd, procd 및 OpenRC를 지원합니다.';

  @override
  String serviceManagerFmt(String manager) {
    return '$manager에서 관리';
  }

  @override
  String get serviceListFailed => '서비스 목록을 가져올 수 없습니다';

  @override
  String get serviceDetailsUnavailable => '일부 서비스 세부 정보를 사용할 수 없습니다';

  @override
  String get serviceDetailsUnavailableTip =>
      '서비스 목록은 사용할 수 있지만 상태 또는 자동 시작 정보가 모두 반환되지 않았습니다.';

  @override
  String get systemdUserScopeMissing => '사용자 unit이 나열되지 않았습니다';

  @override
  String get systemdUserScopeMissingTip =>
      '이 계정에는 서버에 사용자 세션 버스가 없어 시스템 unit만 표시됩니다.';

  @override
  String get serviceSearchHint => '유닛 이름';

  @override
  String get serviceNeedsAttention => '확인 필요';

  @override
  String serviceOtherUnits(int count) {
    return '다른 unit $count개';
  }

  @override
  String get serviceUnit => '유닛';

  @override
  String get serviceUnitType => '유형';

  @override
  String get serviceScope => '범위';

  @override
  String get serviceStartup => '시작 설정';

  @override
  String serviceUpFor(String duration) {
    return '$duration 동안 실행 중';
  }

  @override
  String serviceDownFor(String duration) {
    return '$duration 동안 중지됨';
  }

  @override
  String serviceNextIn(String duration) {
    return '다음 실행까지 $duration';
  }

  @override
  String serviceStoppedAgo(String duration) {
    return '$duration 전에 중지됨';
  }

  @override
  String serviceExitStatus(int code) {
    return '종료 상태 $code';
  }

  @override
  String get serviceFullJournal => '전체 로그';

  @override
  String get serviceUnitFile => '유닛 파일';

  @override
  String serviceJournalRecent(int count) {
    return '최근 $count행';
  }

  @override
  String get serviceJournalUnreadable => '이 계정은 journal을 읽을 수 없습니다';

  @override
  String get serverUnreachable => '이 서버에서 명령을 실행할 수 없습니다';

  @override
  String get containerNoRuntime => '컨테이너 런타임이 없습니다';

  @override
  String get containerNoRuntimeTip =>
      '이 머신에서 `docker`와 `podman` 모두 응답하지 않았습니다. 다른 계정에 설치되어 있다면 설정에서 \"sudo 사용 시도\"를 켜세요.';

  @override
  String get containerUnreadable => '컨테이너 런타임이 예상과 다른 형식으로 응답했습니다';

  @override
  String get power => '전원';

  @override
  String get fan => '팬';

  @override
  String get clockSpeed => '클럭';

  @override
  String get vendor => '제조사';

  @override
  String get continueInTerminal => '터미널에서 계속하기';

  @override
  String get askAiRiskUnknown => '분류되지 않음';

  @override
  String get agentLocalExec => '이 기기에서 명령 실행';

  @override
  String get agentLocalExecTip =>
      'ServerBox를 실행하는 기기에서 Agent가 작업하도록 허용합니다. 명령은 권한 모드를 따릅니다';

  @override
  String get agentLocalExecRootfsTip =>
      'Agent를 로컬에서 동작하게 하며, 범위는 ServerBox가 설치한 Linux 컨테이너 안으로 제한됩니다';

  @override
  String get agentRedact => '보내기 전에 비밀값 가리기';

  @override
  String macDmgImportedPartly(String path) {
    return '이전에 설치된 빌드의 데이터를 가져왔습니다. 다운로드한 파일은 $path에 그대로 있습니다.';
  }

  @override
  String get bmcAccount => '계정';

  @override
  String get bmcAccountUnset => '선택되지 않음 — 탭하여 선택하거나 새로 만들기';

  @override
  String bmcAccountShared(int count) {
    return '$count대의 서버에서 사용 중';
  }

  @override
  String get bmcAccounts => 'BMC 계정';

  @override
  String get bmcAccountSharedTip => '여기서 수정하면 모두에게 적용됩니다.';

  @override
  String bmcAccountInUse(int count) {
    return '$count대의 서버가 사용 중입니다. 주소는 남고 계정은 사라집니다.';
  }

  @override
  String get bmcStaleWrite => '쓰는 동안 BMC가 변경되었습니다. 다시 시도하세요.';

  @override
  String get bmcWriteInProgress => '다른 BMC 쓰기 작업이 이미 진행 중입니다.';

  @override
  String get privacyBlur => '백그라운드 개인정보 보호';

  @override
  String get privacyBlurTip => '앱 전환기에서 앱 내용 숨기기';

  @override
  String get floatReturnToTab => '탭으로 되돌리기';

  @override
  String get termInFloatWindow => '이 터미널은 플로팅 창에 있습니다';

  @override
  String get globeEnabledTip =>
      '서버를 주소가 있는 위치에 따라 지구본에 표시합니다. 끄면 버튼이 사라지고 어떤 조회도 하지 않습니다.';

  @override
  String get geoShardsConsentAttribution =>
      'IP 위치 정보 제공: [DB-IP](https://db-ip.com), CC BY 4.0.';

  @override
  String get geoMissPrivate => '사설 주소';

  @override
  String get geoMissNoData => '위치 데이터 없음';

  @override
  String get globeGuide => '여기를 누르면 서버를 주소의 위치에 따라 지구본 위에 표시합니다.';

  @override
  String get publicIp => '공용 IP';

  @override
  String get geoData => '도시 단위 데이터';

  @override
  String get geoDataTip =>
      '다운로드 후 모든 위치 조회에는 이 기기에 저장된 데이터가 사용됩니다. 서버 주소나 조회 활동은 다운로드 서비스로 전송되지 않습니다.';

  @override
  String get geoDataMissing => '내려받지 않음';

  @override
  String get geoDataUnreachable => '데이터를 가져오지 못했습니다.';

  @override
  String get geoDataRemoveFailed => '데이터를 삭제하지 못했습니다.';

  @override
  String geoDataCurrent(String month) {
    return '이미 $month 데이터입니다.';
  }

  @override
  String geoDataConsent(String download, String disk) {
    return '**다운로드: $download · 기기 저장 공간: $disk.** 전체 데이터 세트가 이 기기에 저장되며, 이후의 모든 위치 조회는 로컬에서 처리됩니다. 서버 주소나 조회 활동은 다운로드 서비스로 전송되지 않습니다.\n\n매월 업데이트됩니다. 새 버전은 설치된 데이터를 대체하며 추가 사본을 남기지 않습니다. 언제든지 삭제할 수 있습니다.';
  }

  @override
  String get benchmark => '벤치마크';

  @override
  String get benchmarkNoRuns => '아직 벤치마크 결과가 없습니다.';

  @override
  String get benchmarkRunning => '벤치마크 실행 중';

  @override
  String get benchmarkStartFailed => '벤치마크를 시작하지 못했습니다';

  @override
  String get benchmarkCancelConfirm => '이 벤치마크를 중지할까요? 지금까지 측정한 결과는 사라집니다.';

  @override
  String get benchmarkDeleteConfirm => '이 벤치마크 결과를 삭제할까요?';

  @override
  String get benchmarkNothingSelected =>
      '모든 테스트 단계가 꺼져 있습니다. 시스템 정보만 수집하며 몇 초 안에 완료됩니다.';

  @override
  String get benchmarkDiskTip =>
      '네 가지 블록 크기로 fio를 실행하며 약 3분이 걸립니다. 작업 디렉터리에 2GB 테스트 파일을 쓰므로 그만큼의 여유 공간이 필요합니다.';

  @override
  String get benchmarkNetworkTip => '공개 서버를 대상으로 iperf3를 실행하며 약 4분이 걸립니다.';

  @override
  String get benchmarkReducedNetwork => '테스트 위치 줄이기';

  @override
  String benchmarkReducedNetworkTip(String full, String reduced) {
    return '일곱 곳 대신 세 곳에서 테스트합니다. 예상 트래픽이 $full에서 $reduced(으)로 줄어듭니다.';
  }

  @override
  String get benchmarkCpuTip =>
      '독점 프로그램인 Geekbench를 다운로드하고 결과를 geekbench.com의 공개 페이지에 게시합니다. CPU 모델, 코어 수, 메모리 정보도 포함됩니다.';

  @override
  String get benchmarkIpInfoTip =>
      '이 서버의 공인 IP 주소를 암호화되지 않은 HTTP를 통해 ip-api.com으로 전송합니다.';

  @override
  String get benchmarkIpInfo => 'IP 소유자 조회';

  @override
  String get benchmarkPreferBin => 'fio 및 iperf3 다운로드';

  @override
  String get benchmarkPreferBinTip =>
      '호스트의 패키지 대신 GitHub에서 다운로드합니다. 호스트에 두 프로그램이 모두 설치되어 있지 않을 때만 켜세요.';

  @override
  String get benchmarkWorkDir => '작업 디렉터리';

  @override
  String get benchmarkWorkDirTip =>
      '디스크 테스트에서 측정할 파일 시스템을 결정합니다. 비워 두면 로그인 계정의 홈 디렉터리를 사용합니다.';

  @override
  String get benchmarkAdvanced => '고급';

  @override
  String get benchmarkCompare => '비교';

  @override
  String get benchmarkRerun => '다시 실행';

  @override
  String get benchmarkThroughput => '처리량';

  @override
  String get benchmarkBlockSize => '블록';

  @override
  String get benchmarkPeakDisk => '최대 디스크 속도';

  @override
  String get benchmarkBestDown => '최고 다운로드';

  @override
  String get benchmarkPublicBadge => 'geekbench.com에 공개';

  @override
  String get benchmarkPlainHttpBadge => '평문 HTTP';

  @override
  String get benchmarkPublic => '공개';

  @override
  String get benchmarkCopySummary => 'Markdown 요약';

  @override
  String get benchmarkCopyJson => '원본 JSON';

  @override
  String get benchmarkFilterIssues => '문제';

  @override
  String get benchmarkPickCompare => '비교할 실행 선택';

  @override
  String get benchmarkNoComparable => '비교하려면 완료된 실행이 최소 두 개 필요합니다.';

  @override
  String benchmarkEstimatedTime(int minutes) {
    return '약 $minutes분';
  }

  @override
  String benchmarkEstimatedTraffic(String size) {
    return '트래픽 약 $size';
  }

  @override
  String get benchmarkPhaseSystem => '시스템 정보 읽는 중';

  @override
  String get benchmarkPhaseDisk => '디스크 테스트 중';

  @override
  String get benchmarkPhaseNetwork => '네트워크 테스트 중';

  @override
  String get benchmarkPhaseCpu => 'CPU 테스트 중';

  @override
  String get benchmarkPhaseDone => '마무리 중';

  @override
  String get benchmarkResultUnreadable =>
      '이 결과를 JSON으로 읽을 수 없습니다. 아래에 원본 텍스트를 표시합니다.';

  @override
  String get benchmarkViewOnGeekbench => 'Geekbench에서 보기';

  @override
  String get benchmarkSingleCore => '싱글 코어';

  @override
  String get benchmarkMultiCore => '멀티 코어';

  @override
  String get benchmarkIops => 'IOPS';

  @override
  String get benchmarkSend => '업로드';

  @override
  String get benchmarkRecv => '다운로드';

  @override
  String get benchmarkLatency => '지연 시간';

  @override
  String get benchmarkVirt => '가상화';

  @override
  String get benchmarkRawLog => '실행 로그';

  @override
  String benchmarkUpstream(String version) {
    return 'Yet Another Bench Script ($version) 기반';
  }

  @override
  String get benchmarkPhaseStarting => '시작 중';

  @override
  String get benchmarkNoOutputYet =>
      '아직 출력이 없습니다. YABS는 첫 줄을 출력하기 전에 google.com과 icanhazip.com에 연결할 수 있는지 확인합니다. 둘 중 하나를 차단하는 네트워크에서는 몇 분이 걸릴 수 있습니다.';

  @override
  String get tagsEmptyTip => '아직 태그가 없습니다. 서버를 편집할 때 태그를 추가하면 여기에 표시됩니다.';

  @override
  String get benchmarkNoServers => '먼저 서버를 추가한 다음 돌아와 벤치마크를 실행하세요.';

  @override
  String get schemaTooNewTitle => '이 데이터는 앱보다 최신 버전에서 생성되었습니다';

  @override
  String schemaTooNewBody(int stored, int supported) {
    return '더 최신 버전의 ServerBox에서 작성된 데이터입니다(저장 형식 v$stored). 이 버전은 v$supported까지 읽을 수 있습니다. 데이터는 변경되지 않았습니다.';
  }

  @override
  String get schemaTooNewReinstall => '최신 버전을 다시 설치하면 모든 데이터를 이전처럼 열 수 있습니다.';

  @override
  String get schemaTooNewPwdRepeat => '비밀번호 다시 입력';

  @override
  String get schemaTooNewPwdMismatch => '비밀번호가 일치하지 않습니다';

  @override
  String get schemaTooNewWipe => '모든 데이터 삭제';

  @override
  String get schemaTooNewWipeConfirm =>
      '이 기기의 모든 서버, 키, 스니펫 및 설정이 삭제되며 되돌릴 수 없습니다. 여기서 내보낸 백업이 남는 유일한 사본이 됩니다.';

  @override
  String get schemaTooNewWipeDone => '데이터가 삭제되었습니다. 앱을 다시 열어 처음부터 시작하세요.';

  @override
  String get schemaTooNewWipeFailed =>
      '일부 데이터를 삭제하지 못했으며, 이 버전은 남은 데이터도 열 수 없습니다. 최신 버전을 다시 설치하여 접근하세요.';

  @override
  String get systemUsers => '사용자';

  @override
  String get userManagerLinuxOnly => '시스템 사용자 관리는 현재 Linux 서버만 지원합니다.';

  @override
  String get userRegularAccount => '일반 계정';

  @override
  String get userCurrentAccount => '현재 계정';

  @override
  String get userSystemAccount => '시스템 계정';

  @override
  String get userUid => 'UID';

  @override
  String get userLoginStatus => '상태';

  @override
  String get userLoginEnabled => '로그인 허용';

  @override
  String get userDetailAccount => '계정';

  @override
  String get userDetailSecurity => '보안';

  @override
  String get userSshKeys => 'SSH 키';

  @override
  String get userExpires => '만료일';

  @override
  String get userNever => '만료 없음';

  @override
  String get userPasswordSet => '설정됨';

  @override
  String get userPasswordLocked => '잠김';

  @override
  String get userPasswordNone => '없음';

  @override
  String get userSuperuser => '슈퍼유저';

  @override
  String get userOpenShell => '셸 열기';

  @override
  String get userRootChangesWarning => 'root 변경 사항은 모든 세션에 즉시 적용됩니다.';

  @override
  String get userComment => '설명';

  @override
  String get userPrimaryGroup => '주 그룹';

  @override
  String get userSupplementaryGroups => '보조 그룹';

  @override
  String get userLoginShell => '로그인 셸';

  @override
  String get userCreateHome => '홈 디렉터리 생성';

  @override
  String get userMoveHome => '경로를 바꿀 때 기존 홈 디렉터리도 이동';

  @override
  String get userRemoveHome => '홈 디렉터리 삭제';

  @override
  String get userPasswordCreateTip => '비밀번호를 비우면 비밀번호 로그인이 잠긴 계정을 만듭니다.';

  @override
  String get userPasswordEditTip => '기존 비밀번호를 유지하려면 비워 두세요.';

  @override
  String funcUnavailableFmt(String func) {
    return '$func은(는) 이 서버의 연결 방식에서 사용할 수 없습니다.';
  }

  @override
  String get rangeLive => '실시간';

  @override
  String get diskIo => '디스크 I/O';

  @override
  String get peak => '최고';

  @override
  String get hardware => '하드웨어';

  @override
  String get cores => '코어';

  @override
  String get historyNoStored =>
      '기록은 Monitor만 저장합니다. 이 연결에서는 앱이 연결된 뒤 수집한 데이터만 유지됩니다.';

  @override
  String get noHistoryYet => '아직 측정값이 없습니다';

  @override
  String get noData => '데이터 없음';

  @override
  String get from => '시작';

  @override
  String get to => '끝';

  @override
  String get beyondRetention => '이 Monitor가 보관한 범위를 벗어났습니다.';

  @override
  String agentRetentionFmt(String kept) {
    return 'Monitor 데이터 보관 기간: $kept';
  }

  @override
  String get agentServerTools => '서버 도구';

  @override
  String get agentServerToolsTip =>
      '서버에서 명령을 실행하고 파일을 읽고 쓰거나, SSH로 다른 호스트에 연결하고 ServerBox 기능을 사용할 수 있습니다.';

  @override
  String get agentTerminalTools => '터미널';

  @override
  String get agentTerminalToolsTip => '터미널 세션에서 화면 내용을 읽고 해당 서버에서 명령을 실행합니다.';

  @override
  String get agentToolTerminalScreen => '화면 읽기';

  @override
  String get agentProviders => '제공자';

  @override
  String get agentProvidersTip => 'API 키, 모델, 새 채팅에 쓰는 모델';

  @override
  String get agentToolsTip => 'Agent가 쓸 수 있는 도구와 MCP 서버';

  @override
  String get agentSnippetToolsTip => 'snippet을 나열하고 추가, 수정 또는 삭제합니다.';

  @override
  String get agentVirtToolsTip => '가상화 탭이 불러온 VM과 컨테이너를 읽습니다.';

  @override
  String get agentBenchmarkToolsTip => '벤치마크 결과를 읽고, 승인 후 벤치마크를 실행하거나 중지합니다.';

  @override
  String get agentRemoteDesktopToolsTip =>
      '원격 데스크톱 프로필을 보고, 승인 후 연결하거나 연결을 끊습니다.';

  @override
  String get agentSkills => '스킬';

  @override
  String get agentSkillsTip => '특정 작업을 위한 지침, GitHub 또는 링크에서 설치';

  @override
  String get agentPermissions => '권한';

  @override
  String get agentEmptyHint => '서버에 대해 묻거나 Agent에게 서버에서 작업을 실행하도록 요청하세요.';

  @override
  String get agentTerminalEmptyHint =>
      '이 서버에 대해 물어보세요. Agent는 이 터미널을 읽고 여기에서 명령을 실행할 수 있습니다.';

  @override
  String oldestSampleFmt(String time) {
    return '가장 오래된 샘플 $time';
  }

  @override
  String get rangeEndsBeforeItStarts => '범위의 끝은 시작보다 뒤여야 합니다.';

  @override
  String get samples => '샘플';

  @override
  String get unavailable => '사용할 수 없음';

  @override
  String get metricUnavailableTip =>
      '이 페이지의 나머지는 영향을 받지 않습니다. 호스트에서 이 값을 가져오는 명령을 확인하세요.';

  @override
  String get waitingFirstSample => '첫 샘플을 기다리는 중';

  @override
  String atTimeFmt(String time) {
    return '$time 기준';
  }

  @override
  String get stored => '저장됨';

  @override
  String lastSampleFmt(String ago) {
    return '마지막 샘플: $ago';
  }

  @override
  String staleSinceFmt(String ago, String time) {
    return '아래 값은 모두 $time 기준입니다($ago).';
  }

  @override
  String noDataBeforeFmt(String time) {
    return '$time 이전 데이터 없음';
  }

  @override
  String loadingRangeFmt(String range) {
    return '$range 불러오는 중…';
  }

  @override
  String noStoredHistoryFor(String metric) {
    return '$metric의 저장된 기록이 없습니다';
  }

  @override
  String devicesFmt(int count) {
    return '장치 $count개';
  }

  @override
  String devicesBusiestFmt(int count, String name) {
    return '장치 $count개 · 가장 바쁜 것은 $name';
  }

  @override
  String devicesPlottedFmt(int plotted, int total) {
    return '$total개 중 $plotted개 장치';
  }

  @override
  String sensorsHottestFmt(int count, String name) {
    return '센서 $count개 · 최고 $name';
  }

  @override
  String get oneDeviceAtLeast => '차트에는 장치를 최소 하나 남깁니다.';

  @override
  String showAllFmt(int count) {
    return '모두 보기 ($count)';
  }

  @override
  String shownOfFmt(int shown, int total, String what) {
    return '$what $total개 중 $shown개';
  }

  @override
  String countOfFmt(int count, String what) {
    return '$what $count개';
  }

  @override
  String get filesystems => '파일 시스템';

  @override
  String get blockDevices => '블록 장치';

  @override
  String get notMounted => '마운트되지 않음';

  @override
  String get unitDevices => '장치';

  @override
  String get unitBatteries => '배터리';

  @override
  String get unitCommands => '명령';

  @override
  String get hottest => '최고';

  @override
  String get oldest => '최장';

  @override
  String get notApplicable => '해당 없음';

  @override
  String get attributes => '속성';

  @override
  String get powerOnHours => '전원 켠 시간';

  @override
  String get powerCycles => '전원 사이클';

  @override
  String get lifeLeft => '남은 수명';

  @override
  String get lifetimeWrite => '총 쓰기';

  @override
  String get lifetimeRead => '총 읽기';

  @override
  String get averageErase => '평균 지우기';

  @override
  String get unsafeShutdowns => '비정상 종료';

  @override
  String get diskAllPassed => '모두 PASSED';

  @override
  String diskWarningFmt(int count) {
    return '경고 $count개';
  }

  @override
  String diskWrongOfFmt(int total, int wrong) {
    return '$total개 중 $wrong개';
  }

  @override
  String get diskSmartSortedTip => '나쁜 순';

  @override
  String readAgoFmt(String ago) {
    return '$ago 읽음';
  }

  @override
  String processesFmt(int count) {
    return '프로세스 $count개';
  }

  @override
  String diskFailingFmt(int count) {
    return '$count개 불량';
  }

  @override
  String get diskSmartOpenTip => '탭하면 속성을 봅니다';

  @override
  String get cycle => '사이클';

  @override
  String get window => '기간';

  @override
  String ofFmt(String total) {
    return '$total 중';
  }

  @override
  String get serverDetailCards => '상세 페이지 카드';

  @override
  String get connection => '연결';

  @override
  String get transportNoneOn => '둘 다 꺼져 있습니다 — 이 서버에는 연결할 수 없습니다.';

  @override
  String get thisDevice => '이 기기';

  @override
  String get localServerTip =>
      '상태 스크립트를 이 기기에서 실행해 직접 읽습니다. SSH와 Monitor는 사용하지 않으며 해당 설정은 유지됩니다.';

  @override
  String get localServerUnsupported =>
      '이 플랫폼에서는 이 기기를 서버로 읽을 수 없습니다. Linux, Windows, macOS DMG 버전에서 지원됩니다.';

  @override
  String get transportSectionOff => '꺼져 있습니다. 다시 켤 때를 위해 아래 항목은 그대로 보관됩니다.';

  @override
  String get monitorAgent => 'Monitor';

  @override
  String get plainHttpEditTip =>
      '자격 증명과 측정값이 암호화되지 않은 채 네트워크를 지납니다. LAN이나 Tailscale 주소로 제한하거나, Monitor를 TLS 뒤에 두세요.';

  @override
  String get behaviour => '동작';

  @override
  String get optional => '선택';

  @override
  String get sshAdvanced => 'SSH 고급';

  @override
  String get sshAdvancedTip => '파일 전송, Mosh, 원격 경로, 시스템 유형';

  @override
  String get sshLegacyAlgorithms => '레거시 알고리즘';

  @override
  String get appearanceAndPlace => '모양과 위치';

  @override
  String get appearanceAndPlaceTip => '로고, 좌표';

  @override
  String get statusCollection => '상태 수집';

  @override
  String get statusCollectionTip => '실행할 명령, 사용자 명령, 읽을 장치';

  @override
  String get tagNewHint => '새 태그';

  @override
  String tagCreateFmt(String tag) {
    return '#$tag 만들기';
  }

  @override
  String get scheduledTasks => '예약 작업';

  @override
  String get scheduledTaskLinuxOnly => '예약 작업 관리는 현재 Linux 서버만 지원합니다.';

  @override
  String get scheduledTaskUnavailable => '이 서버에서 crontab을 사용할 수 없습니다.';

  @override
  String get scheduledTaskPreserveTip =>
      '이 crontab의 주석, 환경 변수, 인식할 수 없는 행은 그대로 보존됩니다.';

  @override
  String get scheduledTaskSchedule => '일정';

  @override
  String get scheduledTaskAdd => '작업 추가';

  @override
  String get scheduledTaskNextRun => '다음 실행';

  @override
  String scheduledTaskNextInFmt(String time) {
    return '$time 후';
  }

  @override
  String get scheduledTaskEnabled => '사용 중';

  @override
  String get scheduledTaskCommentedOut => '주석 처리됨';

  @override
  String scheduledTaskSummaryFmt(int enabled, int total) {
    return '작업 $total개 · $enabled개 활성화';
  }

  @override
  String get scheduledTaskFilterHint => '작업 필터링';

  @override
  String get scheduledTaskPreserved => '유지된 줄';

  @override
  String get scheduledTaskRaw => '원본 crontab';

  @override
  String get scheduledTaskEnableNow => '지금 활성화';

  @override
  String get scheduledTaskEnableNowTip => '끄면 해당 행을 주석 처리해 저장합니다.';

  @override
  String scheduledTaskEmptyFmt(String user) {
    return '$user의 예약 작업이 없습니다. 여기서 추가한 내용은 해당 계정의 crontab에 쓰입니다.';
  }

  @override
  String get scheduledTaskFieldMinute => '분';

  @override
  String get scheduledTaskFieldHour => '시간';

  @override
  String get scheduledTaskFieldDayOfMonth => '일';

  @override
  String get scheduledTaskFieldMonth => '월';

  @override
  String get scheduledTaskFieldDayOfWeek => '요일';

  @override
  String get cronErrScheduleEmpty => '실행 주기가 필요합니다.';

  @override
  String get cronErrCommandEmpty => '명령이 필요합니다.';

  @override
  String get cronErrLineBreak => 'crontab 한 행에는 줄바꿈을 넣을 수 없습니다.';

  @override
  String get cronErrMacro => 'macro는 @reboot처럼 한 단어여야 합니다.';

  @override
  String get cronErrFieldCount => 'cron 주기는 다섯 필드 또는 @reboot처럼 macro로 지정합니다.';

  @override
  String get cronAtBoot => '부팅 시';

  @override
  String get cronEveryMin => '매분';

  @override
  String cronEveryMinsFmt(int minutes) {
    return '$minutes분마다';
  }

  @override
  String cronHourlyAtFmt(String minute) {
    return '매시간 $minute분에 실행';
  }

  @override
  String cronEveryHoursFmt(int hours) {
    return '$hours시간마다';
  }

  @override
  String cronEveryHoursAtFmt(int hours, String minute) {
    return '$hours시간마다 $minute분에 실행';
  }

  @override
  String cronDailyAtFmt(String time) {
    return '매일 $time';
  }

  @override
  String cronWeekdaysAtFmt(String time) {
    return '평일 $time';
  }

  @override
  String cronWeekdayAtFmt(String day, String time) {
    return '매주 $day $time';
  }

  @override
  String cronMonthlyAtFmt(int day, String time) {
    return '매월 $day일 $time';
  }

  @override
  String get monitorSettings => 'Monitor 설정';

  @override
  String get monitorAgentDefault => 'Monitor 기본값';

  @override
  String get monitorNeedsRestart => 'Monitor를 다시 시작한 후 적용';

  @override
  String get monitorCollection => '수집';

  @override
  String get extendedInterval => '확장 수집 주기';

  @override
  String get idlePause => '보는 클라이언트가 없을 때 일시 중지';

  @override
  String get idlePauseTip =>
      '확장 수집은 smartctl, sensors, amd-smi를 실행합니다. 클라이언트가 조회하지 않을 때 멈추면 아무도 읽지 않는 데이터 때문에 디스크가 깨어나는 것을 막을 수 있습니다.';

  @override
  String get idlePauseThreshold => '유휴 기준 시간';

  @override
  String get monitorAlerts => '알림';

  @override
  String get monitoringRules => '알림 규칙';

  @override
  String get ruleMonitorType => '지표';

  @override
  String get ruleThreshold => '임계값';

  @override
  String get ruleMatcher => '매칭';

  @override
  String get ruleTip =>
      '지표: cpu / memory / swap / disk / network / temperature. 대상: 단일 코어는 cpu0, memory는 used / free / avail, network는 rx / tx를 사용하며 disk와 temperature는 이 필드를 무시합니다. 임계값은 >=80%, >=70c, >10m/s처럼 비교 연산자와 값을 입력합니다.';

  @override
  String get pushChannels => '알림 채널';

  @override
  String get pushType => '유형';

  @override
  String get pushRate => '전송 속도 제한';

  @override
  String get pushHeaders => '헤더';

  @override
  String get pushSecretSet => 'Monitor에 설정되어 있어 표시하지 않습니다.';

  @override
  String get pushSecretKeep => '기존 값을 유지하려면 비워 두세요';

  @override
  String get pushTestTip => '저장 여부와 관계없이 현재 화면의 설정으로 이 채널에 알림 하나를 보냅니다.';

  @override
  String get pushTestSent => '채널이 알림을 수락했습니다';

  @override
  String get pushTestFailed => '채널이 알림을 거부했습니다';

  @override
  String get pushTestMessage => 'ServerBox Monitor 테스트 알림';

  @override
  String get pushUnknownType =>
      '이 Monitor에는 해당 채널 유형의 전송 기능이 없어 설정을 표시하지 않습니다. 여기서 삭제하거나 Monitor의 config.toml에서 수정할 수 있습니다.';

  @override
  String get pushJsonInvalid => '유효한 JSON이 아닙니다';

  @override
  String get dataRetention => '데이터 보관';

  @override
  String get dataRetentionTip =>
      '사용 중지하면 Monitor가 아무것도 삭제하지 않아 데이터베이스가 제한 없이 커집니다.';

  @override
  String get retentionMetrics => '지표 보관';

  @override
  String get retentionAlerts => '알림 보관';

  @override
  String get retentionCleanup => '정리 실행 주기';

  @override
  String get retentionMaxDbSize => '데이터베이스 크기 상한';

  @override
  String get corsOrigins => 'CORS 허용 origin';

  @override
  String get corsOriginsTip =>
      '브라우저 패널이 이 Monitor를 호출할 수 있는 origin입니다. 비워 두면 same-origin만 허용합니다.';

  @override
  String get monitorNoRemoteAccess =>
      '이 Monitor는 암호화되지 않은 HTTP에서는 모니터링 외의 작업을 거부합니다. HTTPS로 연결하거나 Monitor와 이 앱 모두에서 HTTP를 허용하세요.';

  @override
  String get monitorAgentTooOld =>
      '이 Monitor는 현재 ServerBox 버전이 지원하는 것보다 오래되었습니다. 서버에서 Monitor를 업데이트하세요.';

  @override
  String get monitorClientTooOld =>
      '이 Monitor는 더 이상 현재 ServerBox 버전을 지원하지 않습니다. 앱을 업데이트하세요.';

  @override
  String get alerts => '알림';

  @override
  String get online => '온라인';

  @override
  String get densityCards => '카드';

  @override
  String get densityRows => '행';

  @override
  String get densityGrid => '그리드';

  @override
  String get statusLayoutStyle => '레이아웃 스타일';

  @override
  String get layoutStyleBento => 'Bento';

  @override
  String get layoutStyleCrisp => 'Crisp';

  @override
  String get connect => '연결';

  @override
  String get disconnect => '연결 해제';

  @override
  String get searchServerTip => '이름과 주소를 검색합니다. 편집 화면에서 가장 먼저 묻는 두 항목입니다.';

  @override
  String get addServerTip => '하나를 입력하거나 QR 코드를 스캔하거나 다른 사람이 공유한 파일을 가져오세요.';

  @override
  String get move => '이동';

  @override
  String get moveToTop => '맨 위로 이동';

  @override
  String get moveToBottom => '맨 아래로 이동';

  @override
  String get groupByTag => '태그로 그룹화';

  @override
  String get connecting => '연결 중…';

  @override
  String get authShort => '인증';

  @override
  String get remoteDesktopFitToWindow => '창에 맞춤';

  @override
  String get remoteDesktopActualSize => '실제 크기';

  @override
  String get remoteDesktopZoom => '확대/축소';

  @override
  String get remoteDesktopViewOnly => '보기 전용';

  @override
  String get remoteDesktopDisableViewOnly => '보기 전용 해제';

  @override
  String get remoteDesktopSendClipboardText => '클립보드 텍스트 보내기';

  @override
  String get remoteDesktopShowKeyboard => '키보드 표시';

  @override
  String get remoteDesktopMoreControls => '추가 제어';

  @override
  String get remoteDesktopUseDirectPointer => '직접 포인터 사용';

  @override
  String get remoteDesktopUseTouchpadPointer => '터치패드 포인터 사용';

  @override
  String get remoteDesktopSendCtrlAltDelete => 'Ctrl+Alt+Delete 보내기';

  @override
  String get remoteDesktopReconnect => '다시 연결';

  @override
  String get remoteDesktopFullScreen => '전체 화면';

  @override
  String get remoteDesktopExitFullScreen => '전체 화면 종료';

  @override
  String get remoteDesktopCloseSession => '세션 닫기';

  @override
  String get remoteDesktopConnected => '연결됨';

  @override
  String get remoteDesktopConnecting => '연결 중';

  @override
  String get remoteDesktopReconnecting => '다시 연결 중';

  @override
  String get remoteDesktopDisconnected => '연결 끊김';

  @override
  String get remoteDesktopGuideTouch => '터치패드';

  @override
  String get remoteDesktopGuideTouchTip =>
      '한 손가락으로 터치패드처럼 포인터를 움직이고, 탭하면 클릭합니다. 두 손가락 탭은 오른쪽 클릭, 두 손가락 드래그는 스크롤, 핀치는 확대/축소입니다. 두 번 탭한 뒤 손가락을 떼지 않고 움직이면 드래그합니다.';

  @override
  String get remoteDesktopGuideKeyboardTip =>
      '화면 키보드를 엽니다. 입력한 내용은 원격 데스크톱으로 전송됩니다.';

  @override
  String get remoteDesktopGuideViewOnlyTip =>
      '포인터와 키 입력 전송을 멈춰 실수로 클릭하지 않고 화면을 볼 수 있습니다.';

  @override
  String get remoteDesktopGuideMoreTip =>
      'Ctrl+Alt+Delete, 다시 연결 및 도구 모음에 들어가지 않는 제어 항목이 여기에 있습니다. 공간이 충분하면 전체 화면은 도구 모음의 별도 버튼으로 표시됩니다.';

  @override
  String get remoteDesktopVncClipboardLatin1Only =>
      'VNC 클립보드는 Latin-1 텍스트만 지원합니다.';

  @override
  String get remoteDesktopAddProfile => '프로필 추가';

  @override
  String get remoteDesktopNoProfiles => '원격 데스크톱 프로필이 없습니다';

  @override
  String get remoteDesktopAdd => '원격 데스크톱 추가';

  @override
  String get remoteDesktopEdit => '원격 데스크톱 편집';

  @override
  String get remoteDesktopDomain => '도메인(선택)';

  @override
  String get remoteDesktopPassword => '비밀번호(선택)';

  @override
  String get remoteDesktopSavePassword => '비밀번호 저장';

  @override
  String get remoteDesktopSavePasswordTip =>
      '암호화된 데이터베이스에 저장됩니다. 백업에는 저장된 비밀번호가 포함되며 항상 암호화됩니다.';

  @override
  String get remoteDesktopShareSession => '세션 공유';

  @override
  String get remoteDesktopProtocol => '프로토콜';

  @override
  String get remoteDesktopUniqueName => '이 서버에서는 프로필 이름이 중복될 수 없습니다.';

  @override
  String get remoteDesktopNameRequired => '프로필 이름을 입력하세요.';

  @override
  String get remoteDesktopHostRequired => '대상 호스트를 입력하세요.';

  @override
  String get remoteDesktopPortRequired => '올바른 포트를 입력하세요.';

  @override
  String get remoteDesktopUsernameRequired => 'RDP 사용자 이름을 입력하세요.';

  @override
  String get remoteDesktopNameInvalid => '프로필 이름은 64자 이하이며 줄바꿈을 쓸 수 없습니다.';

  @override
  String get remoteDesktopHostInvalid => '대상 호스트에는 공백이나 줄바꿈을 쓸 수 없습니다.';

  @override
  String get remoteDesktopProtocolInvalid => '지원하지 않는 프로토콜입니다.';

  @override
  String get remoteDesktopCredentialInvalid =>
      '사용자 이름과 도메인은 256자 이하이며 줄바꿈을 쓸 수 없습니다.';

  @override
  String get remoteDesktopVncPasswordHint => '클래식 VNC는 처음 8자만 사용합니다';

  @override
  String get remoteDesktopVncPasswordAscii =>
      '클래식 VNC 비밀번호는 ASCII 문자만 포함할 수 있습니다.';

  @override
  String get remoteDesktopCertificateRequired => '인증서 확인이 필요합니다';

  @override
  String get remoteDesktopWaiting => '데스크톱을 기다리는 중…';

  @override
  String get remoteDesktopFailStandardRdpSecurityOnly =>
      '서버가 Standard RDP Security(RC4)만 제공하며, 이는 지원되지 않습니다. xrdp.ini에서 security_layer=tls(또는 negotiate)로 설정하고 xrdp가 TLS 인증서를 읽을 수 있는지 확인하세요.';

  @override
  String get remoteDesktopFailServerCertificateMissing =>
      '서버에 TLS 인증서가 없습니다. 서버에 인증서를 설치하세요. xrdp의 경우 xrdp.ini에서 certificate와 key_file을 설정하세요.';

  @override
  String get remoteDesktopFailClientCertificateRequired =>
      '서버가 클라이언트 인증서(스마트 카드 로그온)를 요구하며, 이는 지원되지 않습니다.';

  @override
  String get remoteDesktopFailWrongCredentials => '사용자 이름 또는 비밀번호가 잘못되었습니다.';

  @override
  String get remoteDesktopFailAccountLockedOut =>
      '계정이 잠겼습니다. 나중에 다시 시도하거나 관리자에게 잠금 해제를 요청하세요.';

  @override
  String get remoteDesktopFailAccountDisabled => '계정이 비활성화되었습니다.';

  @override
  String get remoteDesktopFailAccountExpired => '계정이 만료되었습니다.';

  @override
  String get remoteDesktopFailPasswordExpired =>
      '비밀번호가 만료되었거나 변경해야 합니다. 먼저 서버에서 비밀번호를 변경하세요.';

  @override
  String get remoteDesktopFailLogonRestricted =>
      '이 계정은 현재 시간이나 이 기기에서 로그온할 수 없거나, 빈 비밀번호로는 원격 로그온할 수 없습니다.';

  @override
  String get remoteDesktopFailRemoteLogonDenied =>
      '이 계정은 원격 데스크톱을 통한 로그온이 허용되지 않습니다. 서버에서 Remote Desktop Users 그룹에 추가하세요.';

  @override
  String get remoteDesktopFailFreshCredentialsRequired =>
      '서버가 저장된 자격 증명을 허용하지 않습니다. 비밀번호를 다시 입력하세요.';

  @override
  String get remoteDesktopFailIdleTimeout => '서버의 유휴 시간 제한으로 세션 연결이 끊어졌습니다.';

  @override
  String get remoteDesktopFailSessionTimeLimit => '세션이 서버의 시간 제한에 도달했습니다.';

  @override
  String get remoteDesktopFailReplacedByOtherConnection =>
      '다른 연결이 이 세션을 가져갔습니다.';

  @override
  String get remoteDesktopFailDisconnectedOnServer => '서버에서 세션 연결이 끊어졌습니다.';

  @override
  String get remoteDesktopFailLoggedOffByAdministrator => '관리자가 세션을 로그오프했습니다.';

  @override
  String get remoteDesktopFailLoggedOff => '세션이 로그오프되었습니다.';

  @override
  String get remoteDesktopFailServerShutdown => '서버가 종료 중입니다.';

  @override
  String get remoteDesktopFailServerReboot => '서버가 다시 시작 중입니다.';

  @override
  String get remoteDesktopFailServerDeniedConnection => '서버가 연결을 거부했습니다.';

  @override
  String get remoteDesktopFailLicensingFailed =>
      '서버의 원격 데스크톱 라이선스 확인에 실패했습니다. 라이선스 서버와 클라이언트 액세스 라이선스(CAL)를 확인하세요.';

  @override
  String get remoteDesktopFailVncSecurityUnsupported =>
      'VNC 서버가 지원되는 보안 유형을 제공하지 않습니다. VNC 비밀번호 또는 인증 없음만 지원됩니다. TigerVNC는 SecurityTypes=VncAuth로 설정하세요.';

  @override
  String get remoteDesktopFailPasswordRequired => 'VNC 서버에 비밀번호가 필요합니다.';

  @override
  String get tcpTargetUnreachable =>
      '서버가 이 주소에 연결할 수 없습니다. 서비스가 실행 중이고 해당 포트에서 수신 대기 중인지 확인하세요.';

  @override
  String get sshTcpForwardingProhibited =>
      'SSH 서버가 이 연결의 포워딩을 거부했습니다. sshd_config의 AllowTcpForwarding과 PermitOpen, 그리고 authorized_keys에서 해당 키의 no-port-forwarding 또는 permitopen 옵션을 확인하세요.';

  @override
  String get monitorRelayForbidden =>
      'Monitor가 이 연결을 거부했습니다. 비밀번호가 변경되었거나 암호화되지 않은 HTTP 연결을 받지 않습니다. 다시 로그인하거나 HTTPS로 연결하세요.';

  @override
  String get remoteDesktopCertificateChanged => '원격 데스크톱 인증서가 변경되었습니다';

  @override
  String get remoteDesktopTrustCertificate => '인증서를 신뢰할까요?';

  @override
  String get remoteDesktopCertificateChangedTip =>
      '인증서 지문이 저장된 값과 더 이상 일치하지 않습니다. 신뢰를 교체하기 전에 새 지문을 확인하세요.';

  @override
  String get remoteDesktopCertificateUnverifiedTip =>
      '시스템이 이 인증서를 확인할 수 없습니다. 계속하기 전에 SHA-256 지문을 확인하세요.';

  @override
  String get remoteDesktopReplaceTrust => '신뢰 교체';

  @override
  String get remoteDesktopTrustReconnect => '신뢰하고 다시 연결';

  @override
  String get certTrust => '신뢰';

  @override
  String remoteDesktopDeleteProfile(String name) {
    return '원격 데스크톱 프로필 “$name”을(를) 삭제할까요?';
  }

  @override
  String remoteDesktopReconnectAttempt(int attempt) {
    return '다시 연결하는 중 ($attempt/3)…';
  }

  @override
  String remoteDesktopPreviousCertificate(String fingerprint) {
    return '이전에 신뢰한 지문\n$fingerprint';
  }

  @override
  String remoteDesktopCertificateSubject(String subject) {
    return '주체: $subject';
  }

  @override
  String remoteDesktopCertificateIssuer(String issuer) {
    return '발급자: $issuer';
  }

  @override
  String remoteDesktopCertificateValidity(String start, String end) {
    return '유효 기간: $start – $end';
  }

  @override
  String get pveAuthToken => 'API 토큰';

  @override
  String get pveVersionLow =>
      '이 기능은 현재 테스트 단계이며 PVE 8+에서만 테스트되었습니다. 주의하여 사용해 주세요.';

  @override
  String get pveTokenId => '토큰 ID';

  @override
  String get pveTokenSecret => '토큰 시크릿';

  @override
  String get pveTokenTip =>
      'PVE의 데이터센터 → 권한 → API 토큰에서 만듭니다. 표시할 경로에 VM.Audit, VM.PowerMgmt, VM.Console, VM.Snapshot, VM.Snapshot.Rollback, Datastore.Audit, Sys.Audit 권한이 필요하며, 권한 분리가 켜져 있으면 토큰 자체에 부여해야 합니다.';

  @override
  String pveTokenNoPrivileges(String account, String command) {
    return '토큰 $account은(는) 이 호스트에서 아무것도 볼 수 없습니다. 권한 분리가 켜진 토큰은 사용자의 권한을 물려받지 않으므로 PVE 호스트에서 권한을 부여하세요:\n$command\n또는 토큰의 \"Privilege Separation\"을 해제하세요.';
  }

  @override
  String pveUserNoPrivileges(String account, String command) {
    return '$account은(는) 이 호스트에서 아무것도 볼 수 없습니다. PVE 호스트에서 권한을 부여하세요:\n$command';
  }

  @override
  String get pveTokenIdInvalid => '토큰 ID는 user@realm!tokenid 형식이어야 합니다';

  @override
  String get pvePasswordAuthTip =>
      'SSH 사용자로 PAM 영역에 SSH 비밀번호로 로그인합니다. SSH가 키를 사용하면 아래의 PVE 비밀번호를 사용합니다. 필요하면 2단계 인증 코드를 요청합니다.';

  @override
  String get pveCertUnpinned =>
      '아직 확인되지 않았습니다. 신뢰할 수 있는 CA가 서명하지 않았다면 다음 연결 시 인증서를 표시해 확인을 요청합니다.';

  @override
  String get pveCertForget => '인증서 잊기';

  @override
  String get pveCertForgetTip => '다음 연결 시 PVE 인증서를 다시 표시해 확인을 요청합니다.';

  @override
  String get virtualization => '가상화';

  @override
  String get virtGuests => '가상 머신';

  @override
  String get virtHosts => '호스트';

  @override
  String get virtCheckServer => '이 서버 확인';

  @override
  String get virtCheckAll => '모든 서버 확인';

  @override
  String get virtProbeNotChecked => '아직 확인 안 됨';

  @override
  String get virtProbeAbsent => '호스트 아님';

  @override
  String virtProbeContainer(String kind) {
    return '$kind 컨테이너';
  }

  @override
  String get virtProbeContainerTip =>
      '이 서버는 컨테이너에서 실행되므로 호스트가 아니라 게스트입니다. 이를 실행하는 호스트에서 관리하세요.';

  @override
  String get virtProbePve => 'PVE, 설정 안 됨';

  @override
  String virtPveSetupTip(String version) {
    return '이 서버에서 $version이(가) 실행 중입니다. 서버 설정에서 API 접근 정보(API 토큰 권장)를 입력하면 여기에서 가상 머신과 컨테이너를 관리할 수 있습니다.';
  }

  @override
  String get virtNoHosts => '가상화 호스트 없음';

  @override
  String get virtNoHostsTip =>
      'Proxmox VE가 실행되고 API 접근 정보가 입력된 서버와 virsh가 응답하는 서버가 호스트입니다. 다른 서버는 호스트 전환기에서 확인할 수 있습니다.';

  @override
  String get virtNoGuests => '가상 머신이나 컨테이너 없음';

  @override
  String get virtPaused => '일시 중지됨';

  @override
  String get virtStarting => '시작 중…';

  @override
  String get virtStopping => '중지 중…';

  @override
  String get virtRebooting => '재부팅 중…';

  @override
  String get virtMigrating => '마이그레이션 중…';

  @override
  String get virtBackingUp => '백업 중…';

  @override
  String get virtResume => '재개';

  @override
  String get virtOverview => '개요';

  @override
  String get virtConsole => '콘솔';

  @override
  String get virtConsoleNone => '이 게스트에 설정된 콘솔이 없습니다';

  @override
  String get virtConsoleGraphical => '그래픽';

  @override
  String get virtVncPasswordNeeded => '이 디스플레이는 암호가 필요합니다';

  @override
  String get virtConsoleSerialTip =>
      '호스트에서 virsh로 게스트의 시리얼 콘솔을 엽니다. 연결 끊기 또는 Ctrl+]로 호스트 셸로 돌아갑니다.';

  @override
  String virtConsoleVia(String transport) {
    return '$transport 경유';
  }

  @override
  String get virtConsoleEnterTip => '출력이 없나요? Enter를 누르세요';

  @override
  String virtConsoleAutoEnter(int seconds) {
    return '$seconds초 후 Enter를 눌러 프롬프트를 표시합니다';
  }

  @override
  String get virtConsoleEnterNow => '지금';

  @override
  String get virtOffTip => '시작하면 여기에서 CPU, 메모리, 디스크, 네트워크를 실시간으로 볼 수 있습니다.';

  @override
  String get virtAllocated => '할당됨';

  @override
  String virtRunningCount(int running, int total) {
    return '$running개 실행 중 · 총 $total개';
  }

  @override
  String get virtTemplate => '템플릿';

  @override
  String get virtAutostart => '호스트와 함께 시작';

  @override
  String get virtErrUnreachable => '이 호스트에 연결할 수 없음';

  @override
  String get virtErrNotConfigured => '이 서버의 PVE 설정이 불완전합니다';

  @override
  String get virtErrNotConfiguredTip => '서버 설정에서 주소와 비밀번호 또는 API 토큰을 확인하세요.';

  @override
  String get virtErrAuthFailed => '호스트가 로그인을 거부했습니다';

  @override
  String get virtErrCertUnconfirmed => '호스트 인증서를 확인하세요';

  @override
  String get virtErrCertChanged => '호스트 인증서가 변경되었습니다';

  @override
  String get virtErrRelayNotGranted =>
      'Monitor는 이 연결을 통해 서버에서 TCP 연결을 열지 않습니다.';

  @override
  String get virtErrExecNotGranted => 'Monitor가 명령을 실행하지 않습니다';

  @override
  String get virtErrNotInstalled => '이 서버에 virsh가 설치되어 있지 않습니다';

  @override
  String get virtErrServerRemoved => '이 서버는 더 이상 존재하지 않습니다';

  @override
  String get virtErrSudoRequired => 'libvirt에 접근하려면 sudo 비밀번호가 필요합니다';

  @override
  String get virtErrSudoRejected => 'sudo가 비밀번호를 거부했습니다';

  @override
  String get virtErrInvalidResponse => '호스트가 예상치 못한 형식으로 응답했습니다';

  @override
  String get virtErrActionFailed => '호스트가 작업을 거부했습니다';

  @override
  String get remoteSessionIdleTimeout => '떠나면 닫기';

  @override
  String get remoteSessionIdleTimeoutTip =>
      '원격 데스크톱이나 VM 콘솔을 떠난 뒤에도 연결을 일정 시간 유지합니다. 종료 전에 알림이 표시되며, 10초 안에 연결을 유지하도록 선택할 수 있습니다.';

  @override
  String get remoteSessionKeepAlive => '유지';

  @override
  String get remoteSessionClosedAway => '유휴 상태로 닫힘';

  @override
  String remoteSessionClosingIn(int seconds) {
    return '$seconds초 후 닫힘';
  }

  @override
  String get virtSnapshots => '스냅샷';

  @override
  String get virtSnapshotCreate => '스냅샷 만들기';

  @override
  String get virtSnapshotNone => '아직 스냅샷이 없습니다';

  @override
  String get virtSnapshotWithMemory => '디스크와 메모리';

  @override
  String get virtSnapshotDiskOnly => '디스크만';

  @override
  String get virtSnapshotParent => '상위';

  @override
  String get virtSnapshotRevert => '되돌리기';

  @override
  String get virtSnapshotMemory => '메모리 포함';

  @override
  String get virtSnapshotMemoryTip => '되돌리면 이 시점부터 게스트가 다시 실행됩니다.';

  @override
  String get virtSnapshotMemoryAlways => '여기서는 실행 중인 게스트의 스냅샷에 항상 메모리가 포함됩니다.';

  @override
  String get virtSnapshotMemoryOff => '게스트가 실행 중이 아니므로 디스크만 저장됩니다.';

  @override
  String get virtSnapshotNameInvalid => '영문자로 시작하고 영문자, 숫자, - 또는 _, 2~40자.';

  @override
  String get virtSnapshotNameTaken => '이 이름의 스냅샷이 이미 있습니다.';

  @override
  String get virtSnapshotRevertTip => '되돌리면 스냅샷 이후의 모든 변경 사항이 사라집니다.';

  @override
  String virtSnapshotRevertAsk(String guest, String snapshot) {
    return '$guest을(를) $snapshot(으)로 되돌릴까요? 이후의 모든 변경 사항이 사라집니다.';
  }

  @override
  String virtSnapshotRevertStops(String guest) {
    return '이 스냅샷에는 메모리가 없습니다: $guest이(가) 중지됩니다.';
  }

  @override
  String get virtSnapshotStartAfter => '이후 시작';

  @override
  String get virtVolumes => '볼륨';

  @override
  String get virtNoPools => '스토리지 풀 없음';

  @override
  String get virtNoNetworks => '네트워크 없음';

  @override
  String get virtPoolInactive => '풀이 활성 상태가 아니어서 볼륨을 나열할 수 없습니다.';

  @override
  String get virtShared => '노드 간 공유';

  @override
  String get virtBackingFile => '백킹 파일';

  @override
  String get virtNetIsolated => '격리';

  @override
  String get virtNetBridged => '브리지';

  @override
  String get virtNetRouted => '라우팅';

  @override
  String get virtBridge => '브리지';

  @override
  String get virtPorts => '포트';

  @override
  String get virtAttachedGuests => '연결된 게스트';

  @override
  String get virtNoAttachedGuests => '연결된 게스트 없음';

  @override
  String get virtCreateVm => '새 가상 머신';

  @override
  String get virtCreateLxc => '새 컨테이너';

  @override
  String get virtCreateGuest => '새 가상 머신 또는 컨테이너';

  @override
  String get virtKindVm => '가상 머신';

  @override
  String get virtKindLxc => '컨테이너';

  @override
  String get virtHostname => '호스트 이름';

  @override
  String get virtInstallMedia => '설치 미디어';

  @override
  String get virtNoIsos => '이 호스트에 ISO 이미지가 없습니다';

  @override
  String get virtNoTemplates =>
      '이 호스트에 컨테이너 템플릿이 없습니다. PVE에서 스토리지의 CT 템플릿으로 내려받을 수 있습니다.';

  @override
  String get virtNoDiskStorage => '이 호스트에 새 디스크를 만들 수 있는 스토리지가 없습니다';

  @override
  String get virtStartAfterCreate => '생성 후 시작';

  @override
  String get virtUnprivileged => '비특권 컨테이너';

  @override
  String get virtUnprivilegedTip => '컨테이너의 root는 호스트의 일반 사용자입니다.';

  @override
  String get virtSshKeys => 'SSH 공개 키';

  @override
  String get virtCredentialsTip => 'root 비밀번호, SSH 키, 또는 둘 다.';

  @override
  String virtCreated(String name) {
    return '$name 생성됨';
  }

  @override
  String virtCreatedNotStarted(String name) {
    return '$name이(가) 생성되었지만 시작되지 않았습니다';
  }

  @override
  String get virtErrExists => '같은 이름의 게스트나 디스크가 이미 있습니다';

  @override
  String get virtCreateNameInvalidLibvirt =>
      '영문자, 숫자, ., _, -, 영문자나 숫자로 시작; 최대 63자.';

  @override
  String get virtCreateNameInvalidPve => '영문자, 숫자, -, 점으로 구분된 부분; 최대 63자.';

  @override
  String get virtCreateNameTaken => '같은 이름의 게스트가 있습니다.';

  @override
  String get virtCreateVmidTaken => '이 VMID는 사용 중입니다.';

  @override
  String get virtCreateCoresInvalid => '이 호스트가 허용하는 것보다 코어가 많습니다.';

  @override
  String get virtCreateMemoryInvalid => '사용 가능한 메모리가 부족합니다.';

  @override
  String get virtCreateStorageMissing => '디스크를 저장할 위치를 선택하세요.';

  @override
  String get virtCreateDiskInvalid => '1 GiB에서 64 TiB까지.';

  @override
  String get virtCreateTemplateMissing => '템플릿을 선택하세요.';

  @override
  String get virtCreateCredentialsMissing => 'root 비밀번호 또는 SSH 공개 키를 설정하세요.';

  @override
  String virtCreatePasswordShort(int min) {
    return '최소 $min자.';
  }

  @override
  String get virtCreateSshKeysInvalid => '한 줄에 OpenSSH 공개 키 하나.';

  @override
  String get virtDeleteDisks => '디스크도 함께 삭제';

  @override
  String get virtDeleteDisksPve => '디스크는 함께 삭제되고, 설치 미디어는 유지됩니다.';

  @override
  String virtDeleted(String name) {
    return '$name 삭제됨';
  }

  @override
  String get pveTokenTipCreate =>
      '게스트를 만들고 삭제하려면 VM.Allocate, VM.Config.*, Datastore.AllocateSpace, SDN.Use도 필요합니다.';

  @override
  String get pveTokenTipHardware =>
      '하드웨어 편집에는 VM.Config.CPU, VM.Config.Memory, VM.Config.Disk, VM.Config.CDROM, VM.Config.Network, VM.Config.Options가 필요하며, 디스크와 인터페이스를 추가하려면 Datastore.AllocateSpace와 SDN.Use도 필요합니다. 그래픽 카드와 USB·PCI 장치에는 VM.Config.HWType도 필요합니다. 리소스 매핑으로 넘기는 장치에는 해당 매핑의 Mapping.Use가, 매핑 목록에는 Mapping.Audit가 필요합니다.';

  @override
  String get pveTokenTipBackup =>
      '복제에는 VM.Clone, 백업과 복원에는 VM.Backup, 템플릿화에는 VM.Allocate가 필요합니다. 백업 작업을 읽으려면 Sys.Audit, 만들고 편집하고 삭제하려면 / 에 대한 Sys.Modify도 필요하며, 복사본이나 백업이 가는 곳에는 Datastore.AllocateSpace가 필요합니다.';

  @override
  String get virtErrConflict => '다른 곳에서 변경됨';

  @override
  String get virtErrConflictTip =>
      '여기서 읽은 뒤 다른 사람이 이 구성을 변경해서 아무것도 바꾸지 않았습니다. 다시 읽었으니 여전히 필요하면 다시 변경하세요.';

  @override
  String get virtHardware => '하드웨어';

  @override
  String get virtHwAddDisk => '디스크 추가';

  @override
  String get virtHwAddMount => '마운트 지점 추가';

  @override
  String get virtHwAddNic => '네트워크 인터페이스 추가';

  @override
  String get virtHwAppliesOnRestart => '저장했습니다. 다음 시작 시 적용됩니다.';

  @override
  String get virtHwAutostart => '호스트와 함께 시작';

  @override
  String get virtHwAutostartPve => 'onboot · VMID 순서로 시작';

  @override
  String get virtHwBalloonLibvirt => '현재 메모리';

  @override
  String get virtHwBalloonNote => '메모리가 부족할 때 호스트가 게스트의 유휴 메모리를 회수하도록 허용';

  @override
  String get virtHwBoot => '부팅';

  @override
  String get virtHwBootOrder => '부팅 순서';

  @override
  String get virtHwBootTip => '화살표로 순서를 바꾸고, 탭하면 그 장치로 부팅할지 전환합니다.';

  @override
  String get virtHwCdrom => 'CD-ROM';

  @override
  String get virtHwConfigFile => '구성 파일';

  @override
  String get virtHwCores => '코어';

  @override
  String get virtHwCpuTypeDefault => '기본값';

  @override
  String get virtHwDeleteVolume => '볼륨도 삭제';

  @override
  String get virtHwDetach => '분리';

  @override
  String get virtHwDiskHotplug => '핫플러그 지원: 실행 중에도 추가 가능';

  @override
  String get virtHwDisksLxc => '루트 디스크와 마운트 지점';

  @override
  String get virtHwEject => '꺼내기';

  @override
  String get virtHwEmpty => '미디어 없음';

  @override
  String get virtHwFirewall => '방화벽';

  @override
  String virtHwFree(String size) {
    return '여유 $size';
  }

  @override
  String get virtHwGrow => '확장';

  @override
  String get virtHwGrowNote => '디스크는 현재 용량에서 확장만 가능합니다.';

  @override
  String get virtHwGrowNoteRunning =>
      '확장만 가능합니다. 실행 중에 확장했다면 게스트 안에서 파티션을 확장해야 합니다.';

  @override
  String get virtHwGuestUsed => '게스트 사용량';

  @override
  String virtHwHostCpus(int threads, int allocated) {
    return '호스트 $threads 스레드 · 할당됨 $allocated';
  }

  @override
  String virtHwHostMem(String total, String allocated) {
    return '호스트 $total · 할당됨 $allocated';
  }

  @override
  String get virtHwHotplugNow => '핫플러그: 즉시 적용됩니다.';

  @override
  String get virtHwIssueBootEmpty => '장치를 하나 이상 체크하세요';

  @override
  String virtHwIssueCpuCount(int max) {
    return 'vCPU 합계는 1~$max';
  }

  @override
  String get virtHwIssueCpuOnline => '온라인 vCPU는 1~합계';

  @override
  String get virtHwIssueDiskShrink => '현재보다 커야 함: 디스크는 확장만 가능';

  @override
  String get virtHwIssueDiskSize => '1~65536 GiB';

  @override
  String virtHwIssueMemory(int min, int max) {
    return '$min~$max MiB';
  }

  @override
  String get virtHwIssueMemoryMin => '메모리보다 클 수 없음';

  @override
  String get virtHwIssueMountPoint => '/data 같은 절대 경로';

  @override
  String get virtHwIssueStorageSpace => '스토리지 여유 공간보다 큼';

  @override
  String get virtHwLater => '재시작 후 적용';

  @override
  String get virtHwLess => '줄이기';

  @override
  String get virtHwLinkDown => '연결 끊김';

  @override
  String get virtHwLinkNote => '끄면 게스트에게 케이블이 뽑힌 것처럼 보입니다. 재시작 필요 없음';

  @override
  String get virtHwLinkUp => '연결됨';

  @override
  String get virtHwMac => 'MAC 주소';

  @override
  String get virtHwModel => '모델';

  @override
  String get virtHwMore => '늘리기';

  @override
  String get virtHwMountFromPool => '마운트 지점은 스토리지에서 바로 할당됩니다';

  @override
  String get virtHwMountPoint => '마운트 지점';

  @override
  String get virtHwMoveDown => '아래로';

  @override
  String get virtHwMoveUp => '위로';

  @override
  String get virtHwNewDisk => '새 디스크';

  @override
  String get virtHwNewMount => '새 마운트 지점';

  @override
  String get virtHwNewNic => '새 네트워크 인터페이스';

  @override
  String get virtHwNicHotplug => 'virtio NIC는 핫플러그를 지원합니다';

  @override
  String get virtHwNics => '네트워크 인터페이스';

  @override
  String get virtHwNoMedia => '미디어 없음';

  @override
  String get virtHwNoNetworks => '네트워크나 브리지가 없습니다';

  @override
  String get virtHwNoStorage => '디스크를 둘 수 있는 스토리지가 없습니다';

  @override
  String get virtHwOnline => '온라인 vCPU';

  @override
  String get virtHwPendingBanner => '일부 하드웨어 변경은 재시작 후 적용됩니다';

  @override
  String get virtHwPickNet => '네트워크 선택';

  @override
  String get virtHwPickPool => '스토리지와 용량 선택';

  @override
  String get virtHwProcessor => '프로세서';

  @override
  String get virtHwRemove => '제거';

  @override
  String get virtHwRemoveCdrom => 'CD-ROM 제거';

  @override
  String virtHwRemoveDiskAsk(String disk, String guest) {
    return '$guest에서 $disk을(를) 제거할까요?';
  }

  @override
  String virtHwRemoveNicAsk(String nic, String guest) {
    return '$guest에서 $nic을(를) 제거할까요?';
  }

  @override
  String get virtHwResources => '리소스';

  @override
  String get virtHwRestartNow => '지금 재시작';

  @override
  String get virtHwRevert => '되돌리기';

  @override
  String get virtHwRevertAll => '모두 되돌리기';

  @override
  String get virtSetRenameStopped =>
      '이름을 바꾸려면 게스트를 종료하세요: libvirt는 실행 중이 아닌 게스트만 이름을 바꿀 수 있습니다.';

  @override
  String virtSetIssueDescription(int max) {
    return '최대 $max바이트(UTF-8), 제어 문자는 사용할 수 없습니다.';
  }

  @override
  String get virtSetManualStart => '수동 시작';

  @override
  String get virtSetProtection => '보호';

  @override
  String get virtSetProtectionNote => '게스트 삭제와 디스크 변경을 막습니다';

  @override
  String get virtSetIrreversible => '되돌릴 수 없음';

  @override
  String get virtSetDeleteStopFirst => '삭제하기 전에 종료하세요.';

  @override
  String get virtSetDeleteProtected => '보호가 켜져 있습니다: 먼저 일반에서 끄세요.';

  @override
  String get virtSetDeleteAgain => '확인하려면 한 번 더 누르세요';

  @override
  String virtSetDeleteConfirm(String name) {
    return '$name 삭제';
  }

  @override
  String get virtSetDeleteVm => '가상 머신 삭제';

  @override
  String get virtSetDeleteLxc => '컨테이너 삭제';

  @override
  String get virtHwSockets => '소켓';

  @override
  String get virtHwSource => '소스';

  @override
  String get virtHwSwap => '스왑';

  @override
  String get virtHwTopology => '소켓 × 코어';

  @override
  String virtHwTopologyValue(int sockets, int cores, int threads) {
    return '$sockets 소켓 × $cores 코어 × $threads 스레드';
  }

  @override
  String virtHwTotal(String size) {
    return '총 $size';
  }

  @override
  String get virtHwVolumeKept =>
      '디스크 설정은 제거했지만 실행 중인 VM이 계속 사용 중이므로 볼륨을 보존했습니다. VM을 다음에 시작할 때 분리됩니다.';

  @override
  String get virtHwBus => '버스';

  @override
  String get virtHwCache => '캐시';

  @override
  String get virtHwBusStopped => '버스는 게스트가 중지된 상태에서만 바꿀 수 있습니다.';

  @override
  String get virtHwMacGenerate => '생성';

  @override
  String get virtHwIssueMac => '유니캐스트 MAC 주소여야 합니다(예: 52:54:00:12:34:56)';

  @override
  String get virtHwIssueStopFirst => '먼저 게스트를 중지하세요';

  @override
  String get virtHwIssueStorageMissing => '먼저 스토리지를 선택하세요';

  @override
  String get virtHwIssueDevice => '먼저 장치를 선택하세요';

  @override
  String get virtHwDevices => 'CD-ROM 및 패스스루';

  @override
  String get virtHwDevicesEmpty => 'USB 및 PCI 패스스루, CD-ROM, TPM';

  @override
  String get virtHwAddDevice => '장치 추가';

  @override
  String get virtHwNewDevice => '새 장치';

  @override
  String get virtHwUsbHotplug => 'USB 패스스루는 핫플러그를 지원합니다.';

  @override
  String get virtHwPci => 'PCI 패스스루';

  @override
  String get virtHwIommuOffTitle => '호스트에 IOMMU가 없습니다';

  @override
  String get virtHwIommuOffBody =>
      '먼저 호스트 BIOS에서 VT-d 또는 AMD-Vi를, 커널에서 IOMMU를 켜세요. 그 전에는 PCI 장치를 단 게스트가 시작되지 않습니다.';

  @override
  String get virtHwPciTitle => '호스트에 IOMMU가 필요합니다';

  @override
  String get virtHwPciBody =>
      '패스스루하면 호스트는 해당 장치를 쓸 수 없고 게스트는 실행 중 마이그레이션할 수 없습니다.';

  @override
  String virtHwIommuGroup(int group) {
    return 'IOMMU 그룹 $group';
  }

  @override
  String virtHwIommuShared(int count) {
    return '같은 IOMMU 그룹의 장치 $count개가 함께 패스스루됩니다';
  }

  @override
  String get virtHwNoHostDevices => '이 호스트에 패스스루할 장치가 없습니다';

  @override
  String get virtHwMappingsOnly =>
      '여기서는 리소스 매핑만 쓸 수 있습니다. PVE는 비밀번호로 로그인한 root@pam만 원시 장치를 패스스루하도록 허용합니다. 데이터센터 → 리소스 매핑에서 매핑을 만드세요.';

  @override
  String get virtHwTpmNote => 'Windows 11에는 TPM 2.0이 필요합니다.';

  @override
  String get virtHwDisplay => '디스플레이';

  @override
  String get virtHwProtocol => '프로토콜';

  @override
  String get virtHwListen => '수신 대기';

  @override
  String get virtHwGpu => '그래픽 카드';

  @override
  String get virtHwListenAllTitle => '콘솔이 네트워크에 노출됩니다';

  @override
  String get virtHwListenAllBody =>
      '모든 주소에서 수신 대기하면 호스트에 닿는 누구나 콘솔에 접속할 수 있습니다. 127.0.0.1을 유지하고 SSH 터널로 접속하세요.';

  @override
  String get virtHwFirmware => '펌웨어';

  @override
  String get virtHwUefiSub => 'OVMF · Secure Boot 지원, Windows 11에 필요';

  @override
  String get virtHwBiosSub => 'SeaBIOS · 오래된 시스템과 MBR 디스크';

  @override
  String get virtHwSecureBootNote => '서명된 커널과 부트로더만 부팅합니다';

  @override
  String get virtHwFirmwareWarnTitle => '설치된 시스템의 펌웨어를 바꾸지 마세요';

  @override
  String get virtHwFirmwareWarnBody => 'UEFI와 BIOS를 서로 바꾸면 설치된 시스템이 부팅되지 않습니다.';

  @override
  String get virtHwFirmwareStopped => '펌웨어는 게스트가 중지된 상태에서만 바꿀 수 있습니다.';

  @override
  String get virtHwSecureBootVars =>
      'Secure Boot를 켜거나 끄면 EFI 변수가 새로 만들어지며, 저장된 부팅 항목은 사라집니다.';

  @override
  String get virtHwEfiStorage => 'EFI 변수 저장 위치';

  @override
  String virtHwSwitchFirmwareAsk(String guest, String firmware) {
    return '$guest을(를) $firmware(으)로 전환할까요?';
  }

  @override
  String get virtCloneName => '새 이름';

  @override
  String get virtCloneFull => '전체 복제';

  @override
  String get virtCloneCopyDisks => '디스크 내용 복사';

  @override
  String get virtCloneLinkedNote => '끄면 템플릿 디스크에 의존하는 연결 복제';

  @override
  String get virtCloneFullOnly => '연결 복제는 템플릿에서만 가능합니다';

  @override
  String get virtCloneEmptyNote => '끄면 같은 크기의 빈 디스크를 새로 만듭니다';

  @override
  String get virtCloneStopFirst => '복제하기 전에 종료하세요.';

  @override
  String get virtCloneFullShort => '전체';

  @override
  String get virtCloneLinkedShort => '연결';

  @override
  String get virtCloneEmptyShort => '빈 디스크';

  @override
  String get virtCloning => '복제 중…';

  @override
  String virtCloned(String name) {
    return '$name(으)로 복제했습니다';
  }

  @override
  String get virtBackupPlan => '일정';

  @override
  String get virtBackupPlanWhere => '데이터센터 → 백업';

  @override
  String get virtBackupNoPlanShort => '일정 없음';

  @override
  String get virtBackupNoPlan => '이 게스트를 포함하는 예약 백업 작업이 없습니다.';

  @override
  String get virtBackupKeep => '보존';

  @override
  String get virtBackupJobDisabled => '이 작업은 비활성화되어 있습니다.';

  @override
  String virtBackupCount(int count) {
    return '$count개';
  }

  @override
  String virtSnapshotCount(int count) {
    return '$count개';
  }

  @override
  String get virtBackupNoStorage => '이 노드에는 백업을 저장할 스토리지가 없습니다.';

  @override
  String get virtBackupLiveTip => 'VM 실행 중에도 snapshot 모드로 백업하며 중단이 없습니다.';

  @override
  String get virtBackupStoppedTip => '중지됨: 현재 상태로 백업';

  @override
  String get virtBackupNow => '지금 백업';

  @override
  String get virtBackupNotes => '메모';

  @override
  String get virtBackupProtected => '보호됨: PVE에서 보호를 해제하기 전에는 삭제할 수 없습니다.';

  @override
  String virtBackupVerified(String state) {
    return '검증: $state';
  }

  @override
  String get virtBackupRestoreOverwrites => '복원하면 현재 디스크를 덮어씁니다';

  @override
  String get virtBackupStopFirst => '복원하기 전에 종료하세요.';

  @override
  String get virtBackupRestoreAgain => '게스트의 디스크와 구성이 백업의 것으로 바뀝니다.';

  @override
  String get virtBackupDeleteConfirm => '백업 삭제';

  @override
  String get virtBackupRestoreNew => '새로 복원';

  @override
  String get virtBackupRestoreConfirm => '덮어써서 복원';

  @override
  String get virtBackupDone => '백업 완료';

  @override
  String get virtBackupDeleted => '백업을 삭제했습니다';

  @override
  String virtBackupRestored(String time) {
    return '$time에서 복원했습니다';
  }

  @override
  String pveNeedsPrivilege(
    String account,
    String privilege,
    String path,
    String command,
  ) {
    return '$account에게 $path의 $privilege 권한이 없습니다. PVE 호스트에서 부여하세요:\n$command';
  }

  @override
  String get virtCanDelete => '삭제할 수 있음';

  @override
  String get virtInUse => '사용 중';

  @override
  String get virtOps => '작업';

  @override
  String get virtPool => '스토리지 풀';

  @override
  String get virtPoolNew => '새 스토리지 풀';

  @override
  String get virtStorageAdd => '스토리지 추가';

  @override
  String virtPoolUsedPct(String pct) {
    return '$pct% 사용';
  }

  @override
  String get virtPoolInUse => '가상 머신이 여기 볼륨을 사용 중이라 풀을 중지하거나 제거할 수 없습니다.';

  @override
  String get virtPoolDelete => '풀 삭제';

  @override
  String get virtStorageRemove => '스토리지 제거';

  @override
  String virtPoolDeleteAsk(String name) {
    return '풀 $name을(를) 제거할까요? 정의는 삭제되고 볼륨은 그대로 남습니다.';
  }

  @override
  String virtStorageRemoveAsk(String name) {
    return 'PVE 설정에서 스토리지 $name을(를) 제거할까요? 안의 데이터는 남습니다.';
  }

  @override
  String virtPoolDeleteKeepsVolumes(int count) {
    return '볼륨 $count개는 디스크에 남습니다.';
  }

  @override
  String get virtPoolDeleteStorage => '디렉터리도 삭제(비어 있을 때만)';

  @override
  String virtPoolStopAsk(String name) {
    return '풀 $name을(를) 중지할까요? 다시 시작할 때까지 볼륨을 나열하거나 만들 수 없습니다.';
  }

  @override
  String get virtStorageClusterWide => '이 저장소가 있는 클러스터의 모든 노드에 적용됩니다.';

  @override
  String get virtStorageDisable => '비활성화';

  @override
  String get virtStorageEnable => '활성화';

  @override
  String virtStorageDisableAsk(String name) {
    return '스토리지 $name을(를) 비활성화할까요? 다시 활성화할 때까지 여기에 디스크가 있는 가상 머신은 시작할 수 없습니다.';
  }

  @override
  String get virtPoolLogicalNote => '기존 볼륨 그룹을 그대로 사용하며 아무것도 포맷하지 않습니다.';

  @override
  String get virtPoolMountPoint => '마운트 지점';

  @override
  String get virtPoolSourceNfs => '소스 (host:/path)';

  @override
  String get virtPoolSourceVg => '볼륨 그룹';

  @override
  String get virtPoolSourceThin => '볼륨 그룹 / thin pool';

  @override
  String get virtPoolSourceZfs => 'ZFS 풀';

  @override
  String get virtPoolTypeVg => 'LVM 볼륨 그룹';

  @override
  String get virtResNameEmpty => '이름을 입력하세요';

  @override
  String get virtResNotFound => '이 호스트에 더 이상 없습니다';

  @override
  String get virtResUnsupported => '이 호스트에서는 할 수 없습니다';

  @override
  String get virtResNameInvalid => '이 호스트가 받지 않는 이름입니다(문자, 숫자, . _ -)';

  @override
  String get virtResSourceInvalid => '유효한 경로나 소스가 아닙니다';

  @override
  String get virtResTargetInvalid => '절대 경로여야 합니다';

  @override
  String get virtResCidrInvalid => '접두사가 있는 주소(예: 192.168.150.1/24)';

  @override
  String get virtResDhcpInvalid => '네트워크 안의 두 주소(순서대로, 호스트 주소 제외)';

  @override
  String get virtResSubnetTaken => '다른 네트워크가 이 서브넷을 사용 중입니다';

  @override
  String get virtResBridgeInvalid => '인터페이스 이름이 아닙니다';

  @override
  String get virtResFormat => '이 풀은 해당 형식을 지원하지 않습니다';

  @override
  String get virtVolNew => '새 볼륨';

  @override
  String virtVolCount(int count) {
    return '볼륨 $count개';
  }

  @override
  String get virtVolNone => '이 풀에는 아직 볼륨이 없습니다.';

  @override
  String get virtVolEmptyAttach => '새 볼륨은 나중에 어느 가상 머신에든 연결할 수 있습니다';

  @override
  String get virtVolEmptyUpload => 'ISO를 바로 업로드할 수도 있습니다';

  @override
  String get virtVolPveName =>
      'PVE는 볼륨 이름을 소속 가상 머신 기준으로 짓습니다: vm-<VMID>-disk-<N>';

  @override
  String get virtVolUsers => '사용 중인 곳';

  @override
  String get virtVolAllocated => '할당됨';

  @override
  String get virtVolGrowFromGuest => '가상 머신이 사용 중입니다. 해당 가상 머신의 하드웨어 화면에서 늘리세요';

  @override
  String get virtVolInUse => '가상 머신이 이 볼륨을 사용 중입니다';

  @override
  String virtVolBackingOf(String names) {
    return '$names의 백킹 파일';
  }

  @override
  String get virtVolIsBase => '이 볼륨을 기반으로 하는 다른 볼륨이 있어 삭제하면 손상됩니다';

  @override
  String get virtVolAttach => '가상 머신에 연결';

  @override
  String get virtVolAttachNote => '첫 번째 디스크와 같은 버스에 새 디스크로 연결됩니다';

  @override
  String virtVolAttached(String name) {
    return '$name에 연결했습니다';
  }

  @override
  String get virtVolInsert => 'CD-ROM에 삽입';

  @override
  String virtVolInserted(String name) {
    return '$name의 CD-ROM에 삽입했습니다';
  }

  @override
  String virtVolNoCdrom(String name) {
    return '$name에는 CD-ROM 드라이브가 없습니다';
  }

  @override
  String virtVolDeleteAsk(String name, String pool) {
    return '$pool에서 볼륨 $name을(를) 삭제할까요? 안의 데이터는 영구히 사라집니다.';
  }

  @override
  String get virtUploadIso => 'ISO 업로드';

  @override
  String virtUploadTo(String pool) {
    return '$pool에 업로드';
  }

  @override
  String virtUploadDone(String name) {
    return '$name 업로드 완료';
  }

  @override
  String get virtNetConfig => '구성';

  @override
  String get virtNetConfigFile => '구성 파일';

  @override
  String get virtNetInternal => '내부';

  @override
  String get virtNetBridgePorts => '브리지 포트';

  @override
  String get virtNetHostBridge => '호스트 브리지';

  @override
  String get virtNetPortsHint => 'eno2, 비우면 내부 브리지';

  @override
  String get virtNetDhcpRange => 'DHCP 범위';

  @override
  String get virtNetDhcpTip => 'dnsmasq가 가상 머신에 주소를 할당합니다';

  @override
  String get virtNetVlanTip => '가상 머신 NIC에 VLAN 태그를 쓸 수 있습니다';

  @override
  String get virtNetNatTip => '호스트 경유: 가상 머신은 밖으로 나가지만 밖에서는 들어올 수 없습니다';

  @override
  String get virtNetRoutedTip => 'NAT 없이 호스트가 라우팅: LAN에 돌아오는 경로가 필요합니다';

  @override
  String get virtNetIsolatedTip => '가상 머신끼리와 호스트만 서로 통신합니다';

  @override
  String get virtNetBridgedTip => '가상 머신이 호스트 브리지에 붙어 물리 네트워크에 연결됩니다';

  @override
  String get virtNetNew => '새 네트워크';

  @override
  String get virtNetNewBridge => '새 Linux 브리지';

  @override
  String get virtNetVirtual => '가상 네트워크';

  @override
  String get virtNetDelete => '네트워크 삭제';

  @override
  String virtNetDeleteAsk(String name) {
    return '네트워크 $name을(를) 삭제할까요? 중지되고 정의가 제거됩니다.';
  }

  @override
  String virtNetDeleteAskPve(String name, String node) {
    return '$node에서 브리지 $name을(를) 제거할까요? 지금은 대기 중인 구성에서 빠지고, 적용하면 호스트에서 사라집니다.';
  }

  @override
  String virtNetInUse(int count) {
    return '연결된 가상 머신: $count. 삭제할 수 없습니다.';
  }

  @override
  String virtNetStopAsk(String name, int count) {
    return '$name을(를) 중지할까요? 연결된 가상 머신 $count대는 다시 시작할 때까지 네트워크를 잃습니다.';
  }

  @override
  String get virtNetInactivePve => '비활성: 새 브리지는 적용될 때까지 대기 중인 구성에 있습니다.';

  @override
  String get virtNetPveApplyNote =>
      '대기 중인 변경으로 저장되며, 구성을 적용하면 반영됩니다(ifreload -a).';

  @override
  String get virtNetPendingSaved => '대기 중으로 저장했습니다. 구성을 적용해야 반영됩니다';

  @override
  String virtNetPendingTitle(String node) {
    return '$node의 대기 중인 네트워크 변경';
  }

  @override
  String get virtNetPendingTip =>
      'PVE는 네트워크 변경을 적용할 때까지 interfaces.new에 보관합니다.';

  @override
  String get virtNetPendingShow => '변경 보기';

  @override
  String get virtNetApply => '구성 적용';

  @override
  String virtNetApplyAsk(String node) {
    return '$node의 대기 중인 네트워크 구성을 적용할까요? PVE가 호스트 네트워크를 다시 불러옵니다(ifreload -a). 잘못되면 호스트 연결이 끊길 수 있습니다.';
  }

  @override
  String virtNetRevertAsk(String node) {
    return '$node의 대기 중인 네트워크 구성을 버릴까요?';
  }

  @override
  String get pveTokenTipStorage =>
      '스토리지 관리에는 /storage의 Datastore.Allocate(추가, 비활성화, 제거), Datastore.AllocateSpace(볼륨), Datastore.AllocateTemplate(업로드)가 필요하고, Linux 브리지와 네트워크 구성 적용에는 노드의 Sys.Modify가 필요합니다.';

  @override
  String get virtCreateUnnamed => '이름 없음';

  @override
  String get virtCreateNotChosen => '선택 안 됨';

  @override
  String get virtCreateKindVmSub => 'qm · 완전한 KVM 가상 머신';

  @override
  String get virtCreateKindLxcSub => 'pct · 호스트 커널 공유, 더 가벼움';

  @override
  String get virtCloudImage => '클라우드 이미지';

  @override
  String get virtCloudImageTip =>
      'OS가 설치된 디스크 이미지입니다. VM 생성 시 복사한 뒤 저장소에서 지정한 크기로 확장하고, 첫 부팅 때 cloud-init이 설정합니다. 원본 이미지는 변경되지 않습니다.';

  @override
  String get virtNoCloudImagesLibvirt =>
      '사용할 수 있는 cloud image가 없습니다. qcow2 또는 raw 이미지를 저장소 풀에 업로드하고, 어떤 VM도 사용하지 않는지 확인하세요.';

  @override
  String get virtNoCloudImagesPve =>
      '사용할 수 있는 cloud image가 없습니다. Import 콘텐츠 유형을 지원하는 저장소에 qcow2, raw 또는 vmdk 이미지를 업로드하세요(PVE 8.2 이상).';

  @override
  String get virtCreateWindowsTitle => 'Windows 11에는 UEFI와 TPM 2.0이 필요합니다';

  @override
  String get virtCreateWindowsBody => '위에서 UEFI를 선택하고 TPM을 켜세요.';

  @override
  String get virtCreateWindowsNoTpm =>
      '이 호스트에는 소프트웨어 TPM(swtpm)이 없습니다. VM에 주려면 설치하세요.';

  @override
  String virtCreateImageSize(String size) {
    return '이미지가 $size입니다. 디스크는 최소 그만큼 커야 합니다.';
  }

  @override
  String get virtCreateImageMissing => '클라우드 이미지를 선택하세요.';

  @override
  String get virtCreateIncomplete => '주황색으로 표시된 항목을 모두 입력하세요.';

  @override
  String virtCreateOn(String host) {
    return '$host에 생성';
  }

  @override
  String get virtCiTip =>
      'sudo 권한이 있는 계정을 만들고 비밀번호, SSH 키 또는 둘 다로 로그인할 수 있습니다.';

  @override
  String get virtCiUserInvalid => '소문자, 숫자, _, -만 가능하며 문자 또는 _로 시작';

  @override
  String get virtCiCredentialsMissing => '비밀번호나 SSH 키를 설정하세요.';

  @override
  String get virtCiHostnamePve => '호스트 이름은 VM 이름입니다.';

  @override
  String get virtCiStatic => '고정';

  @override
  String get virtCiAddressInvalid => '접두사가 있는 IPv4 주소(예: 10.0.0.5/24)';

  @override
  String get virtCiGatewayInvalid => 'IPv4 주소(예: 10.0.0.1)';

  @override
  String get virtCiDnsFromDhcp => '비우면 DHCP에서';

  @override
  String get virtCiDnsInvalid => 'IP 주소(공백이나 쉼표로 구분)';

  @override
  String get virtCiSearch => '검색 도메인';

  @override
  String get virtCiSeedNote =>
      '설정은 작은 ISO 파일에 기록되어 CD-ROM으로 연결됩니다. VM을 삭제하면 이 파일도 삭제됩니다. 비밀번호는 해시만 저장합니다.';

  @override
  String get virtCiNoToolTitle => '호스트에 cloud-init 데이터를 만들 도구가 없습니다';

  @override
  String virtCiNoToolBody(String tools) {
    return '호스트에 $tools 중 하나를 설치하세요. 그렇지 않으면 cloud-init이 설정을 만들 수 없어 이미지로 부팅한 뒤 로그인할 계정이 없습니다.';
  }

  @override
  String get virtHwCloudInitNote =>
      'cloud-init이 첫 부팅 때 읽는 데이터입니다. 설치 미디어가 아니므로 여기서 넣을 것이 없습니다.';

  @override
  String get virtHwCdromLater =>
      '실행 중에는 다음 시작 때 드라이브가 추가됩니다(SATA와 IDE는 핫플러그 불가).';

  @override
  String virtCreateDiskKept(String size) {
    return '디스크는 이미지 자체 크기인 $size로 유지됐습니다(요청보다 큼). 디스크를 안의 시스템보다 작게 줄이지 않습니다.';
  }

  @override
  String get virtCiEditTip =>
      '이 VM의 cloud-init 설정( sudo 권한 계정, 로그인 방법, 호스트 이름, 주소)을 구성합니다.';

  @override
  String get virtCiForeignTitle => '이 seed에는 이 앱이 쓰지 않는 설정이 있습니다';

  @override
  String get virtCiForeignBody =>
      '다른 도구가 작성한 설정(예: 패키지, 명령, 다른 계정)은 여기에 표시되지 않습니다. 저장하면 seed가 현재 화면의 설정으로 바뀝니다.';

  @override
  String get virtCiPasswordKept => '설정됨. 비워 두면 유지합니다';

  @override
  String get virtCiRemovePassword => '비밀번호 제거';

  @override
  String get virtCiRemovePasswordNote => 'SSH 키로만 로그인';

  @override
  String get virtCiKeysAdded =>
      '키는 계정에 추가됩니다. 여기서 키를 제거해도 시스템에서는 삭제되지 않으므로 별도로 삭제해야 합니다. 사용자 이름을 바꾸면 새 계정이 만들어지고 기존 계정은 유지됩니다.';

  @override
  String get virtCiEffectTitle => '다음 부팅 때 적용';

  @override
  String get virtCiEffectLibvirt => '저장하면 새 인스턴스 ID로 새 seed를 씁니다.';

  @override
  String get virtCiEffectPve =>
      'PVE는 cloud-init 드라이브를 즉시 다시 작성합니다. 인스턴스 ID는 이 설정으로 생성되므로 변경할 때마다 새 ID가 만들어집니다.';

  @override
  String get virtCiNewInstance =>
      '다음 부팅 때 cloud-init은 시스템을 새 인스턴스로 다룹니다. 호스트 이름을 다시 설정하고, 계정이 없으면 만들고, 비밀번호를 설정하고, 키를 추가하고, 네트워크 설정을 다시 씁니다. SSH 호스트 키도 새로 만들므로 SSH 클라이언트가 호스트 키가 바뀌었다고 경고합니다. 그 부팅 전에는 아무것도 바뀌지 않습니다.';

  @override
  String get virtCiSaved => '저장했습니다. 다음 부팅 때 적용됩니다.';

  @override
  String get virtSnapshotExternal => '실행 중 디스크만';

  @override
  String get virtSnapshotExternalTip =>
      'VM은 계속 실행됩니다. 각 디스크에 선택한 저장소 풀의 qcow2 overlay가 생성되며, VM은 이후에도 이 snapshot chain을 사용합니다.';

  @override
  String get virtSnapshotFormInternal => '내부(이미지 안)';

  @override
  String get virtSnapshotOverlayPool => '오버레이 풀';

  @override
  String get virtSnapshotOverlayBeside => '각 디스크와 같은 위치';

  @override
  String get virtSnapshotExternalNoMemory =>
      '외부 스냅샷은 메모리를 저장하지 않습니다. 게스트는 중지되지 않습니다.';

  @override
  String get virtSnapshotChain => '디스크 체인';

  @override
  String virtSnapshotChainDepth(String count) {
    return '$count개 계층';
  }

  @override
  String get virtSnapshotChainFile => '파일';

  @override
  String get virtSnapshotChainActive => '현재 사용 중';

  @override
  String get virtSnapshotChainBase => '기본 이미지';

  @override
  String get virtSnapshotNoSupport => '게스트의 스토리지가 스냅샷을 지원하지 않아 만들 수 없습니다.';

  @override
  String get virtSnapshotRevertChain =>
      'chain의 snapshot을 복원하면 실행 중인 overlay가 이미지에 병합되어 이후 snapshot을 사용할 수 없게 됩니다. 최신 snapshot만 복원할 수 있습니다.';

  @override
  String get virtSnapshotRevertHasChildren => '이후 스냅샷이 이 위에 있는 동안은 거부됩니다.';

  @override
  String get virtSnapshotDiff => '현재와의 차이';

  @override
  String get virtSnapshotDiffNone => '이 스냅샷 이후 구성이 바뀌지 않았습니다.';

  @override
  String get virtSnapshotDiffShow => '현재와 비교';

  @override
  String get virtSnapshotDiffGroupCpu => '프로세서';

  @override
  String get virtSnapshotDiffGroupMemory => '메모리';

  @override
  String get virtSnapshotDiffGroupDisks => '디스크';

  @override
  String get virtSnapshotDiffGroupNic => '인터페이스';

  @override
  String get virtSnapshotDiffGroupFirmware => '펌웨어';

  @override
  String get virtSnapshotDiffGroupBoot => '부팅';

  @override
  String get virtSnapshotDiffGroupOther => '기타';

  @override
  String virtSnapshotDiffValue(String after, String before) {
    return '$before → $after';
  }

  @override
  String get virtSnapshotDiffRemoved => '제거됨';

  @override
  String get virtSnapshotDiffAdded => '추가됨';

  @override
  String virtSnapshotDiffAsk(String snapshot) {
    return '$snapshot(으)로 되돌리면 바뀌는 내용:';
  }

  @override
  String virtSnapshotDiffHost(String error) {
    return '호스트가 차이를 알려주지 못했습니다: $error';
  }

  @override
  String virtSnapshotExternalExists(String count) {
    return '게스트는 이미 $count개 계층에 있습니다. 이 스냅샷이 하나를 더 추가합니다.';
  }

  @override
  String get virtToTemplate => '템플릿으로 만들기';

  @override
  String get virtToTemplateNote =>
      '템플릿은 시작할 수 없고 게스트로 되돌릴 수도 없습니다. 디스크는 기본 이미지가 되며 링크 클론이 이를 공유합니다.';

  @override
  String virtToTemplateConfirm(String name) {
    return '$name을(를) 템플릿으로 만들까요?';
  }

  @override
  String get virtToTemplateIrreversible => '되돌릴 수 없습니다. 템플릿은 게스트로 되돌릴 수 없습니다.';

  @override
  String get virtToTemplateStopped => '먼저 종료하세요.';

  @override
  String get virtToTemplateSnapshots => '스냅샷이 있는 게스트는 템플릿이 될 수 없습니다.';

  @override
  String virtTemplateCreated(String name) {
    return '$name이(가) 템플릿이 되었습니다';
  }

  @override
  String get virtTemplateTip => '템플릿은 복제한 뒤에야 실행됩니다.';

  @override
  String get virtCloneStorageSame => '원본과 동일';

  @override
  String get virtCloneNodeSame => '원본과 동일';

  @override
  String get virtCloneStorageContent => '이 스토리지는 VM 디스크를 담지 않습니다.';

  @override
  String get virtCloneStorageShared => '다른 노드로 복사하려면 공유 스토리지가 필요합니다.';

  @override
  String get virtCloneNodeUnknown => '이 호스트에는 해당 노드가 없습니다.';

  @override
  String get virtCloneLinkedTarget =>
      '링크 클론은 템플릿의 디스크를 공유하므로 스토리지나 노드를 지정할 수 없습니다.';

  @override
  String get virtBackupJobs => '백업 작업';

  @override
  String get virtBackupJobsNone => '예약된 백업 작업이 없습니다. 추가하면 게스트를 정기적으로 백업합니다.';

  @override
  String get virtBackupJobNew => '새 작업';

  @override
  String get virtBackupJobRun => '지금 실행';

  @override
  String get virtBackupJobRunAsk => '이 백업 작업을 지금 시작할까요?';

  @override
  String virtBackupJobDeleteAsk(String id) {
    return '백업 작업 $id을(를) 삭제할까요? 만들어진 백업은 남습니다.';
  }

  @override
  String get virtBackupJobSaved => '작업을 저장했습니다';

  @override
  String get virtBackupJobDeleted => '작업을 삭제했습니다';

  @override
  String get virtBackupJobStarted => '백업 작업을 시작했습니다';

  @override
  String get virtBackupSchedule => '일정';

  @override
  String get virtBackupScheduleHelp =>
      'systemd 캘린더 이벤트의 하위 집합: 02:30, mon..fri 02:30, sat 03:00, daily, hourly, */15.';

  @override
  String get virtBackupScheduleInvalid => '호스트가 받아들이지 않는 일정입니다.';

  @override
  String virtBackupScheduleNext(String times) {
    return '다음 실행: $times';
  }

  @override
  String get virtBackupSelection => '게스트';

  @override
  String get virtBackupSelectionAll => '모든 게스트';

  @override
  String get virtBackupSelectionList => '선택한 게스트';

  @override
  String get virtBackupSelectionNone => '게스트를 하나 이상 선택하세요.';

  @override
  String get virtBackupMail => '알림';

  @override
  String get virtBackupNotesTemplate => '백업 메모';

  @override
  String virtBackupNotesTemplateTip(String vars) {
    return '메모는 작업이 만드는 각 백업에 추가됩니다. 값으로 바뀌는 것은 $vars 입니다.';
  }

  @override
  String get virtBackupPrune => '보존';

  @override
  String get virtBackupPruneTip =>
      'PVE 보존 옵션, 예: keep-last=7,keep-daily=4. 비우면 스토리지나 노드 설정을 따릅니다.';

  @override
  String get virtBackupJobNode => '노드';

  @override
  String get virtBackupJobNodeAny => '모든 노드';

  @override
  String get virtBackupEnabled => '사용';

  @override
  String get virtBackupOptions => '옵션';

  @override
  String get virtBackupProtect => '보호';

  @override
  String get virtBackupProtectTip =>
      '보호된 백업은 정리 대상이 아니며 보호를 해제할 때까지 삭제할 수 없습니다.';

  @override
  String get virtBackupEditNotes => '메모';

  @override
  String get virtBackupSaveNotes => '저장';

  @override
  String get virtBackupEdited => '백업을 갱신했습니다';

  @override
  String get virtBackupRestoreStorage => '스토리지로 복원';

  @override
  String get virtBackupRestoreStorageSame => '백업과 동일';

  @override
  String get virtCloneStorageMissing => '이 노드에는 VM 디스크를 담는 스토리지가 없습니다.';

  @override
  String get virtBackupCompress => '압축';

  @override
  String get virtBackupUnprotect => '보호 해제';

  @override
  String get virtBackupModeStops => 'suspend와 stop은 복사하는 동안 실행 중인 게스트를 중단합니다.';

  @override
  String get virtBackupScheduleValidate => '호스트에서 확인';

  @override
  String virtBackupSelected(int count) {
    return '$count개 선택';
  }

  @override
  String get virtBackupExcludeTip => '노드의 모든 게스트가 대상입니다. 끄면 제외됩니다.';

  @override
  String virtNetEditAsk(int count) {
    return '재시작하기 전까지 실행 중인 네트워크에는 변경 사항이 적용되지 않습니다. 재시작하면 연결된 VM $count대의 네트워크가 끊깁니다.';
  }

  @override
  String get virtNetEditAskNoGuest =>
      '재시작하기 전까지 실행 중인 네트워크에는 변경 사항이 적용되지 않습니다.';

  @override
  String get virtNetEditRestart => '재시작하여 지금 적용';

  @override
  String get virtNetEditRestartNote => '재시작하는 동안 연결된 가상 머신은 네트워크를 잃습니다.';

  @override
  String get virtNetEditPending => '정의에 실행 중인 네트워크에 아직 반영되지 않은 변경이 있습니다.';

  @override
  String get virtNetRestart => '재시작';

  @override
  String virtNetRestartAsk(String name, int count) {
    return '$name을(를) 재시작할까요? 연결된 가상 머신($count)은 다시 올라올 때까지 네트워크를 잃습니다.';
  }

  @override
  String virtNetRestartAskNone(String name) {
    return '$name을(를) 재시작할까요? 연결된 것이 없습니다.';
  }

  @override
  String get virtNetHosts => '고정 주소';

  @override
  String get virtNetHostAdd => '주소 추가';

  @override
  String get virtNetHostMac => 'MAC';

  @override
  String get virtNetHostIp => '주소';

  @override
  String get virtNetHostName => '이름(선택)';

  @override
  String get virtNetHostEmpty =>
      '고정 IP가 할당된 MAC 주소가 없습니다. 모든 VM은 DHCP 범위에서 IP를 받습니다.';

  @override
  String get virtNetHostOthers => '다른 모든 가상 머신은 DHCP 범위에서 주소를 받습니다.';

  @override
  String get virtNetHostInvalid =>
      '호스트가 거부할 MAC, 주소 또는 이름이 있거나 같은 MAC이 두 번 있습니다.';

  @override
  String get virtNetManagementIface =>
      '이 인터페이스에는 호스트 자체 주소가 있습니다. 편집하거나 적용하면 호스트 연결이 끊깁니다.';

  @override
  String get virtNetManagementTip =>
      '호스트 관리 트래픽이 이 인터페이스를 사용하거나 관리 인터페이스가 여기에 연결되어 있습니다. 앱에서는 수정하지 않습니다.';

  @override
  String get virtNetPhysicalTip => '물리 인터페이스는 호스트 자체의 것입니다: 앱은 브리지만 편집합니다.';

  @override
  String get virtNetVlanAware => 'VLAN 인식';

  @override
  String get virtCiExpire => '비밀번호 만료';

  @override
  String get virtCiExpireNote =>
      '이 비밀번호로 처음 로그인할 때 새 비밀번호를 설정해야 합니다. libvirt 전용: PVE는 \"expire: false\"를 기록하며 이 옵션이 없습니다.';

  @override
  String get virtCiSearchHint => 'lab.example dev.lab.example';

  @override
  String get virtCiSearchTip => '여러 개는 공백으로 구분합니다. resolv.conf에는 앞의 몇 개만 남습니다.';

  @override
  String virtCiNicsTip(int count) {
    return 'seed 네트워크 구성에 NIC $count개가 있습니다. 양식은 첫 번째를 편집합니다.';
  }

  @override
  String get virtUsbByVendor => '공급업체와 제품으로';

  @override
  String get virtUsbByAddress => '주소로';

  @override
  String get virtUsbAddressTip =>
      '장치는 이 주소를 따릅니다: 그 자리에 꽂힌 것이 가상 머신에 전달됩니다. libvirt는 USB hostdev를 버스 번호와 장치 번호로 지정합니다.';

  @override
  String virtUsbPortNote(int bus, String port) {
    return '버스 $bus · 포트 $port';
  }

  @override
  String get virtSbUnsupported =>
      '호스트 펌웨어 디스크립터에 키가 등록된 Secure Boot 펌웨어가 없어, 이를 사용하는 도메인은 시작할 수 없습니다.';

  @override
  String get virtCreateSecureBoot => 'Secure Boot';

  @override
  String get virtCreateSecureBootNote => '서명된 커널과 부트로더만 부팅합니다.';

  @override
  String virtUsbAddressNote(int bus, int device) {
    return '버스 $bus · 장치 $device';
  }

  @override
  String get virtHwRevertPendingTitle => '대기 중인 변경 취소';

  @override
  String virtHwRevertPendingBody(String name) {
    return '$name을(를) 실행 중인 상태로 되돌립니다: 실행 중인 정의로 정의를 다시 작성하므로 다음 시작은 현재와 똑같은 구성을 갖습니다. NVRAM 파일과 펌웨어는 그대로 유지됩니다.';
  }

  @override
  String virtHwRevertAllAsk(String name) {
    return '$name의 다음 시작을 기다리는 변경을 모두 버릴까요?';
  }

  @override
  String get virtBackupPlanNew => '새 계획';

  @override
  String get virtBackupPlanNewTip => '이 게스트만 백업하는 일정입니다.';

  @override
  String virtBackupPlanOthers(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '다른 게스트 $count대도 백업합니다',
      zero: '다른 게스트 없음',
    );
    return '$_temp0';
  }

  @override
  String get reduceMotion => '동작 줄이기';

  @override
  String get copyLink => '링크 복사';

  @override
  String funcNeedsAgentHttps(String func) {
    return '$func을(를) 사용하려면 이 Monitor에 HTTPS로 연결해야 합니다. 또는 Monitor와 앱 양쪽에서 HTTP를 허용하세요.';
  }

  @override
  String get monitorAccess => '접근';

  @override
  String get monitorChangePassword => '비밀번호 변경';

  @override
  String get monitorNewPassword => '새 비밀번호';

  @override
  String get monitorCurrentPassword => '현재 비밀번호';

  @override
  String get monitorPasswordTooShort => '8자 이상';

  @override
  String get monitorPasswordMismatch => '비밀번호가 일치하지 않습니다';

  @override
  String get monitorErrReauth => '비밀번호가 틀렸습니다.';

  @override
  String get monitorPasswordNotSaved =>
      'Monitor의 비밀번호는 변경되었지만 앱에 저장하지 못했습니다. 이 서버 설정에서 Monitor 비밀번호를 업데이트하세요.';

  @override
  String get firewall => '방화벽';

  @override
  String get firewallLinuxOnly =>
      '방화벽 관리는 ufw 또는 firewalld가 설치된 Linux 서버를 지원합니다.';

  @override
  String get firewallNeedsRoot =>
      '방화벽 규칙을 읽으려면 root 권한이 필요합니다. 계속하려면 sudo 비밀번호를 입력하세요.';

  @override
  String get firewallIncoming => '수신';

  @override
  String get firewallOutgoing => '발신';

  @override
  String get firewallRouted => '전달';

  @override
  String get firewallDefaultPolicy => '기본 정책';

  @override
  String get firewallLogging => '로깅';

  @override
  String get firewallRules => '규칙';

  @override
  String get firewallRule => '규칙';

  @override
  String get firewallAddRule => '규칙 추가';

  @override
  String get firewallAnywhere => '모든 곳';

  @override
  String firewallFromFmt(String source) {
    return '출발지 $source';
  }

  @override
  String get firewallFrom => '출발지';

  @override
  String get firewallTo => '목적지';

  @override
  String get firewallProtocol => '프로토콜';

  @override
  String get firewallInterface => '인터페이스';

  @override
  String get firewallComment => '설명';

  @override
  String get firewallAppProfile => '앱 프로필';

  @override
  String get firewallPrepend => '다른 모든 규칙보다 앞에 두기';

  @override
  String get firewallIpv6Off => 'IPv6가 꺼져 있습니다(IPV6=no). v6 규칙은 로드되지 않습니다.';

  @override
  String get firewallReload => '다시 불러오기';

  @override
  String get firewallNothingMatched => '포트, 앱 프로필, 주소 또는 인터페이스를 입력하세요.';

  @override
  String get firewallInvalidPort =>
      '잘못된 포트입니다. 22, 80,443 또는 6000:6010 형식을 사용하세요.';

  @override
  String get firewallTooManyPorts => '포트는 최대 15개이며, 범위는 2개로 계산됩니다.';

  @override
  String get firewallPortsNeedProtocol => '포트 목록이나 범위에는 tcp 또는 udp가 필요합니다.';

  @override
  String get firewallInvalidAddress =>
      '잘못된 주소입니다. IP 주소나 192.168.1.0/24 같은 네트워크를 사용하세요.';

  @override
  String get firewallMixedIpVersions => '출발지와 목적지는 모두 IPv4이거나 모두 IPv6이어야 합니다.';

  @override
  String get firewallInvalidInterface => '잘못된 인터페이스 이름입니다.';

  @override
  String get firewallInvalidComment => '설명에는 \' 또는 줄바꿈을 넣을 수 없습니다.';

  @override
  String get firewallInvalidProtocol => '지원하지 않는 프로토콜입니다.';

  @override
  String get firewallInterfaceIn => '수신 인터페이스';

  @override
  String get firewallInterfaceOut => '발신 인터페이스';

  @override
  String get firewallSourcePort => '출발지 포트';

  @override
  String get firewallMoreOptions => '추가 옵션';

  @override
  String get firewallNoneInstalled =>
      '이 서버에는 ufw도 firewalld도 설치되어 있지 않습니다. 시스템 패키지 관리자로 둘 중 하나를 설치하세요(예: `apt install ufw`, `dnf install firewalld`).';

  @override
  String get firewallKeepAccess => '먼저 이 앱의 포트를 열어 두기';

  @override
  String firewallWillRefuseFmt(String access) {
    return '$access: 이 앱의 새 연결이 거부됩니다. 사용 중인 연결은 끊기기 전까지 유지됩니다.';
  }

  @override
  String firewallMayRefuseFmt(String access) {
    return '$access: 원본 IP 주소나 인바운드 네트워크 인터페이스에 따라 이 앱에 대한 새 연결이 거부될 수 있습니다. 앱에서는 미리 확인할 수 없습니다.';
  }

  @override
  String firewallRateLimitedFmt(String access) {
    return '$access: 연결 속도가 제한됩니다. 30초 안에 6번 이상 연결하는 주소는 거부되며, 이 앱은 그만큼 자주 다시 연결할 수 있습니다.';
  }

  @override
  String get firewallConflict =>
      'ufw와 firewalld가 모두 켜져 있습니다. 둘 다 커널 규칙을 쓰며, 마지막에 로드된 쪽이 통과 여부를 결정합니다.';

  @override
  String get firewallDefaultZone => '기본 zone';

  @override
  String get firewallZone => '영역';

  @override
  String get firewallTarget => '대상 정책';

  @override
  String get firewallMasquerade => '마스커레이드';

  @override
  String get firewallServices => '서비스';

  @override
  String get firewallPorts => '포트';

  @override
  String get firewallSources => '출발지';

  @override
  String get firewallInterfaces => '인터페이스';

  @override
  String get firewallRichRules => '리치 규칙';

  @override
  String get firewallForwardPorts => '포트 전달';

  @override
  String get firewallRuntimeOnly => 'runtime 전용';

  @override
  String get firewallPermanentOnly => 'permanent 전용';

  @override
  String get firewallThisConnection => '현재 연결';

  @override
  String get firewallDefaultTag => '기본';

  @override
  String get firewallDrift =>
      '현재 적용 중인 설정이 저장된 설정과 다릅니다. reload 또는 재부팅하면 저장된 설정으로 바뀝니다.';

  @override
  String firewallDriftLockoutFmt(String access) {
    return 'reload 또는 재부팅 후 $access이(가) 거부됩니다. 저장된 설정이 허용하지 않습니다.';
  }

  @override
  String get firewallSaveRuntime => 'permanent로 저장';

  @override
  String get firewallReloadLoses => 'permanent로 저장하지 않은 변경 사항은 사라집니다.';

  @override
  String get firewallPanic => 'panic 모드가 켜져 있습니다. 모든 패킷이 버려집니다.';

  @override
  String get firewallPanicOff => 'panic 모드 끄기';

  @override
  String get firewallStoppedNote =>
      'firewalld가 중지되어 있습니다. 변경 사항은 저장되며 시작될 때 적용됩니다.';

  @override
  String get firewallInvalidSource =>
      '잘못된 출발지입니다. 주소, 192.168.1.0/24 같은 네트워크, ipset:이름 또는 MAC 주소를 사용하세요.';

  @override
  String get firewallInvalidRichRule => 'rich rule은 \"rule\"로 시작하고 한 줄이어야 합니다.';

  @override
  String get firewallInvalidForwardPort =>
      'port=80:proto=tcp:toport=8080 형식을 사용하고 toport, toaddr 또는 둘 다 지정하세요.';

  @override
  String get virtCreateVmidInvalid => 'VMID는 100부터 999999999까지입니다.';

  @override
  String get virtCreateNodeOffline => '해당 노드가 온라인이 아닙니다.';

  @override
  String get virtCreateMediaMissing => '해당 설치 미디어가 이 호스트에 없습니다.';

  @override
  String get virtCreateNetworkMissing => '새 게스트는 해당 네트워크를 사용할 수 없습니다.';

  @override
  String get virtCreateNotOffered => '이 호스트는 새 VM에 그것을 제공하지 않습니다.';

  @override
  String get virtCreateSecureBootNeedsUefi => 'Secure Boot에는 UEFI가 필요합니다.';

  @override
  String get virtGuestNotStopped => '먼저 종료하세요.';

  @override
  String get virtGuestIsTemplate => '이미 템플릿입니다.';

  @override
  String get virtCreateImageBigger => '이미지가 디스크보다 큽니다. 디스크를 최소한 그만큼 크게 하세요.';

  @override
  String get virtBackupIssueStorage => '해당 스토리지는 이 노드에서 백업을 보관하지 않습니다.';

  @override
  String get virtBackupIssueOption => 'PVE가 받는 모드나 압축이 아닙니다.';

  @override
  String get virtBackupIssueNodeOffline => '작업의 노드가 온라인이 아닙니다.';

  @override
  String get programWaiting => '작업을 기다리는 중';

  @override
  String get programWaitingPermission => '승인을 기다리는 중';

  @override
  String get programWaitingQuestion => '답변을 기다리는 중';

  @override
  String get programWaitingAuth => '로그인을 기다리는 중';

  @override
  String get programStatus => '프로그램 상태';

  @override
  String get programIdle => '유휴';

  @override
  String get programThisShell => '이 shell';

  @override
  String get programProgress => '진행률';

  @override
  String get programCommandRunning => '명령 실행 중';

  @override
  String get programCommandSucceeded => '마지막 명령이 성공했습니다';

  @override
  String programCommandFailed(int code) {
    return '마지막 명령이 종료 코드 $code(으)로 종료되었습니다';
  }

  @override
  String get programStatusAlerts => '프로그램이 사용자를 필요로 할 때 알림';

  @override
  String get programStatusAlertsTip =>
      '화면에 보이지 않는 터미널에서 프로그램이 대기, 완료 또는 실패를 보고할 때(OSC 7501, OSC 9;4), 또는 30초 이상 실행된 명령이 종료될 때(OSC 133) 알립니다.';

  @override
  String get termLineHeight => '줄 높이';

  @override
  String get termLineHeightTip =>
      '터미널 한 줄이 차지하는 공간을 글꼴 크기의 배수로 지정합니다(1.0~2.0). 글꼴 크기와 마찬가지로 표시할 수 있는 줄 수에 영향을 줍니다.';

  @override
  String get termFontTip =>
      '글꼴 파일을 선택하지 않으면 터미널은 시스템 고정폭 글꼴을 사용하고, 없는 글리프는 CJK 및 emoji 글리프가 포함된 글꼴로 표시합니다.';

  @override
  String get termPalette => '팔레트';

  @override
  String get termPaletteLight => '라이트 팔레트';

  @override
  String get termPaletteDark => '다크 팔레트';

  @override
  String get termPaletteTip =>
      'Windows Terminal, iTerm2 또는 ServerBox JSON 팔레트를 가져올 수 있습니다. 테마 패키지(.fsbt)는 터미널 색상을 변경하지 않습니다.';

  @override
  String get termPaletteApplyBoth => '라이트 및 다크에 적용';

  @override
  String termPaletteShowAll(int count) {
    return '모두 보기 ($count)';
  }

  @override
  String get termPaletteCollapse => '접기';

  @override
  String get termPaletteDragHere => '여기로 드래그';

  @override
  String get termPaletteFileTooLarge => '팔레트 파일이 너무 큽니다.';

  @override
  String termPaletteLimitReached(int max) {
    return '가져온 팔레트 최대 개수($max개)에 도달했습니다. 기존 사용자 지정 팔레트를 먼저 삭제하세요.';
  }

  @override
  String get termPaletteEmptyFile => '팔레트 파일이 비어 있습니다.';

  @override
  String get termPaletteBinaryUnsupported =>
      'UTF-8 텍스트 파일이 아닙니다. 바이너리 .itermcolors 파일은 지원되지 않으므로 XML .itermcolors 또는 JSON으로 내보내세요.';

  @override
  String get termPaletteUnsupportedFormat =>
      '유효한 ServerBox 터미널 팔레트, Windows Terminal 구성표 또는 iTerm2 색상 파일이 아닙니다.';

  @override
  String termPaletteUnsupportedVersion(String version) {
    return '지원되지 않는 팔레트 버전($version)입니다.';
  }

  @override
  String get termPaletteMissingLightDark =>
      'ServerBox 팔레트에는 다크 및 라이트 색상 맵이 모두 필요합니다.';

  @override
  String get termPaletteNoWtSchemes =>
      '이 파일에서 유효한 Windows Terminal 구성표를 찾을 수 없습니다.';

  @override
  String termPaletteInvalidColor(String key) {
    return '색상 \"$key\"이(가) 누락되었거나 잘못되었습니다.';
  }

  @override
  String termPaletteUnsupportedColorSpace(String space) {
    return '지원되지 않는 iTerm2 색 공간 \"$space\"입니다. sRGB 및 Calibrated만 지원됩니다.';
  }

  @override
  String get termFollowAppBg => '앱 테마 배경 따르기';

  @override
  String get termFollowAppBgTip =>
      '라이트/다크 모드가 일치할 때 팔레트 배경색 대신 앱 테마의 배경색을 사용합니다.';

  @override
  String get netSpeed => '네트워크 속도';

  @override
  String get inRange => '기간 내';

  @override
  String threadsFmt(int count) {
    return '스레드 $count개';
  }

  @override
  String get workspace => '작업 공간';

  @override
  String get workspaceTroubleshoot => '문제 해결';

  @override
  String workspaceNotConnected(String server) {
    return '$server에 연결되지 않음';
  }

  @override
  String get workspaceConnectHint => '이 서버는 시작할 때 자동으로 연결하지 않도록 설정되어 있습니다.';

  @override
  String workspaceAllTabs(int count) {
    return '모든 탭 ($count)';
  }

  @override
  String get workspaceAsleep => '연결되지 않음';

  @override
  String workspaceClosed(String what) {
    return '$what을(를) 닫았습니다.';
  }

  @override
  String get workspaceClosePane => '패널 닫기';

  @override
  String get workspaceClosePaneHint => '안의 탭을 모두 닫습니다. 실행 취소할 수 있습니다';

  @override
  String get workspaceDropLeft => '왼쪽';

  @override
  String get workspaceDropRight => '오른쪽';

  @override
  String get workspaceDropTop => '위쪽';

  @override
  String get workspaceDropBottom => '아래쪽';

  @override
  String get workspaceDropMerge => '이 패널에 합치기';

  @override
  String get workspaceEmpty => '빈 작업 공간';

  @override
  String get workspaceEmptyTemplate => '빈 작업 공간에는 저장할 레이아웃이 없습니다';

  @override
  String workspaceFromTemplate(String template, String server) {
    return '$server에서 “$template” 템플릿으로 새 작업 공간을 만들었습니다';
  }

  @override
  String get workspaceHidden => '숨김';

  @override
  String get workspaceMaximize => '최대화';

  @override
  String workspaceMaximized(int pane, int hidden) {
    return '패널 $pane 최대화됨, $hidden개 숨김';
  }

  @override
  String workspaceMaximizeHint(String keys) {
    return '$keys 또는 탭 바를 더블클릭';
  }

  @override
  String get workspaceNewEmpty => '새 빈 작업 공간';

  @override
  String get workspaceNewPane => '새 패널';

  @override
  String get workspaceNewTab => '새 탭';

  @override
  String get workspaceNewTabFocused => '새 탭 · 포커스된 패널에';

  @override
  String get workspaceNoMatch => '일치하는 항목 없음';

  @override
  String get workspaceNothingToReopen => '다시 열 탭이 없습니다';

  @override
  String workspacePane(int index) {
    return '패널 $index';
  }

  @override
  String get workspacePaneActions => '패널 작업';

  @override
  String workspacePaneCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '패널 $count개',
    );
    return '$_temp0';
  }

  @override
  String get workspacePanes => '패널 목록';

  @override
  String workspacePanesHead(String workspace) {
    return '$workspace · 패널 두 개가 표시됩니다. 탭한 패널이 포커스를 받습니다';
  }

  @override
  String workspacePaneTabs(int index) {
    return '패널 $index의 탭';
  }

  @override
  String workspacePickView(String server) {
    return '$server에 새 탭 · 화면 선택';
  }

  @override
  String get workspaceQuickOpen => '빠른 열기';

  @override
  String get workspaceQuickOpenHead => '빠른 열기 · Enter로 첫 항목 열기';

  @override
  String get workspaceQuickOpenHint => '서버, 화면, 탭 또는 작업 공간 (예: db docker)';

  @override
  String get workspaceRestore => '복원';

  @override
  String get workspaceSaveTemplate => '레이아웃을 템플릿으로 저장';

  @override
  String get workspaceSeamTip => '드래그하여 크기 조정, 더블클릭하여 균등 분할';

  @override
  String get workspaceSplitDown => '아래로 분할';

  @override
  String get workspaceSplitRight => '오른쪽으로 분할';

  @override
  String get workspaceSwitchTo => '전환';

  @override
  String get workspaceSwitchWorkspace => '작업 공간 전환';

  @override
  String workspaceSyncBar(int count) {
    return '입력 동기화: 입력한 내용이 이 작업 공간의 터미널 $count개로 전송됩니다';
  }

  @override
  String get workspaceSyncOff => '입력 동기화 중지';

  @override
  String get workspaceSyncOn => '모든 터미널에 입력 동기화';

  @override
  String get workspaceSyncOnToast =>
      '입력 동기화 켜짐: 어느 터미널에 입력해도 이 작업 공간의 모든 터미널로 전송됩니다';

  @override
  String get workspaceSyncOffToast => '입력 동기화 꺼짐';

  @override
  String workspaceTemplateOf(String workspace) {
    return '$workspace 레이아웃';
  }

  @override
  String workspaceTemplateSaved(String name) {
    return '템플릿 “$name” 저장됨';
  }

  @override
  String get workspaceTemplatesHead => '레이아웃 템플릿 · 포커스된 패널의 서버로 새 작업 공간 만들기';

  @override
  String get workspaceMoveTo => '작업 공간으로 이동';

  @override
  String workspaceMoved(String server, String workspace) {
    return '터미널 $server을(를) “$workspace”(으)로 이동했습니다. 연결은 유지됩니다';
  }

  @override
  String get workspaceNew => '새 작업 공간';

  @override
  String get workspaceIntoFocused => '포커스된 패널로';

  @override
  String get keybindings => '키보드 단축키';

  @override
  String get kbSearchHint => '명령, 키 또는 적용 범위 검색';

  @override
  String get kbOnlyModified => '변경된 항목만';

  @override
  String get kbResetAll => '모두 기본값으로 재설정';

  @override
  String get kbResetAllAsk => '이 플랫폼의 모든 단축키를 기본값으로 재설정할까요?';

  @override
  String get kbResetDone => '기본 단축키로 복원됨';

  @override
  String get kbResetOne => '기본값으로 재설정';

  @override
  String get kbUnassigned => '할당되지 않음';

  @override
  String get kbFixed => '고정';

  @override
  String get kbModified => '변경됨';

  @override
  String get kbDefault => '기본값';

  @override
  String get kbFixedHint => '이 키는 변경할 수 없습니다';

  @override
  String get kbNote =>
      '워크스페이스의 터미널에서는 워크스페이스 및 전역 조합을 앱이 처리합니다. 여기의 다른 조합은 shell로 전달됩니다. 적용 범위가 다른 명령은 같은 조합을 사용할 수 있습니다.';

  @override
  String kbCurrent(String keys, String scope) {
    return '현재: $keys · 적용 범위: $scope';
  }

  @override
  String get kbPress => '키 조합을 누르세요';

  @override
  String get kbRecordHint =>
      'Enter로 확인, Esc로 취소. 포커스가 벗어나면 위의 상자를 탭하고 다시 누르세요.';

  @override
  String kbConflict(String name, String scope) {
    return '“$name”($scope)과(와) 충돌';
  }

  @override
  String get kbConflictNote => '확인하면 충돌하는 명령에서 이 조합이 제거됩니다.';

  @override
  String get kbRemove => '단축키 제거';

  @override
  String kbChanged(String name, String keys) {
    return '“$name”이(가) 이제 $keys입니다';
  }

  @override
  String get kbScopeGlobal => '전역';

  @override
  String get kbScopeSettings => '설정 페이지';

  @override
  String get kbScopeServerTab => '서버 탭';

  @override
  String get kbWsSplitRight => '작업 공간: 오른쪽으로 분할';

  @override
  String get kbWsSplitDown => '작업 공간: 아래로 분할';

  @override
  String get kbWsFocusLeft => '작업 공간: 왼쪽 패널로 포커스 이동';

  @override
  String get kbWsFocusRight => '작업 공간: 오른쪽 패널로 포커스 이동';

  @override
  String get kbWsFocusUp => '작업 공간: 위쪽 패널로 포커스 이동';

  @override
  String get kbWsFocusDown => '작업 공간: 아래쪽 패널로 포커스 이동';

  @override
  String get kbWsNewTab => '작업 공간: 새 탭';

  @override
  String get kbWsCloseTab => '작업 공간: 탭 닫기';

  @override
  String get kbWsNextTab => '작업 공간: 다음 탭';

  @override
  String get kbWsPrevTab => '작업 공간: 이전 탭';

  @override
  String get kbWsTabs => '작업 공간: 포커스된 패널의 탭 목록';

  @override
  String get kbWsReopenTab => '작업 공간: 닫은 탭 다시 열기';

  @override
  String get kbWsMaximize => '작업 공간: 패널 최대화 또는 복원';

  @override
  String get kbWsSync => '작업 공간: 모든 터미널에 입력 동기화';

  @override
  String get kbWsQuickOpen => '작업 공간: 빠른 열기';

  @override
  String get kbWsSwitcher => '작업 공간: 작업 공간 전환';

  @override
  String get kbHomeTab => '홈: 탭 1–9로 이동';

  @override
  String get kbAppSettings => '설정 열기';

  @override
  String get kbSettingsSearch => '설정: 검색';

  @override
  String get kbServerPrev => '서버: 이전 서버';

  @override
  String get kbServerNext => '서버: 다음 서버';

  @override
  String get kbServerList => '서버: 서버 목록';

  @override
  String get kbServerClose => '서버: 상세 정보 닫기';

  @override
  String get storageTitle => '저장소';

  @override
  String get storageLinuxOnly => '스토리지 관리는 현재 Linux 서버만 지원합니다.';

  @override
  String get storageDisks => '디스크';

  @override
  String get storageRaid => 'RAID 어레이';

  @override
  String get storagePools => 'ZFS 풀';

  @override
  String get storageNoFilesystem => '파일 시스템 없음';

  @override
  String storageUsage(Object total, Object used) {
    return '$total 중 $used';
  }

  @override
  String storageFree(Object size) {
    return '$size 여유';
  }

  @override
  String get storageBusyMounted => '사용 중';

  @override
  String get storageBusySwap => '스왑';

  @override
  String get storageBusyRaid => 'RAID 어레이에 포함';

  @override
  String get storageBusyPool => '풀에 포함';

  @override
  String get storageBusyVolume => '볼륨을 포함';

  @override
  String get storageBusyReadOnly => '읽기 전용';

  @override
  String get storageBusySystem => '시스템 파티션';

  @override
  String get storageSystemMount => '시스템에서 사용하는 마운트 지점이며 마운트된 상태로 유지됩니다.';

  @override
  String get storageNotMounted => '더 이상 마운트된 항목이 없습니다.';

  @override
  String get storageMount => '마운트';

  @override
  String get storageUnmount => '마운트 해제';

  @override
  String get storageFormat => '포맷';

  @override
  String get storageInitialize => '초기화';

  @override
  String get storageSmartTest => 'SMART 테스트';

  @override
  String get storageFilesystem => '파일 시스템';

  @override
  String get storageLabel => '레이블';

  @override
  String get storageMountpoint => '마운트 지점';

  @override
  String get storageMountPersist => '시작할 때마다 다시 마운트 (/etc/fstab)';

  @override
  String get storageMountOwn => 'ServerBox가 여기에 쓸 수 있도록 허용 (백업용)';

  @override
  String get storageName => '이름';

  @override
  String get storageLevel => '레벨';

  @override
  String get storageLayout => '레이아웃';

  @override
  String storagePickDevices(Object count) {
    return '장치를 $count개 이상 선택하세요. 저장된 데이터가 모두 사라집니다.';
  }

  @override
  String get storageCreateRaid => 'RAID 어레이 만들기';

  @override
  String storageCreateRaidBody(Object devices, Object level, Object name) {
    return '$devices로 /dev/$name (RAID $level)을 만듭니다. 장치의 모든 데이터가 사라집니다.';
  }

  @override
  String get storageCreatePool => '풀 만들기';

  @override
  String storageCreatePoolBody(Object devices, Object layout, Object name) {
    return '$devices로 풀 $name ($layout)을 만듭니다. 장치의 모든 데이터가 사라집니다.';
  }

  @override
  String storageFormatBody(Object device) {
    return '$device에 새 파일 시스템을 만듭니다. 모든 데이터가 사라집니다.';
  }

  @override
  String storageInitializeBody(Object device) {
    return '$device를 지우고 디스크 전체를 사용하는 파티션 하나를 만듭니다. 모든 데이터가 사라집니다.';
  }

  @override
  String storageMountBody(Object device, Object mountpoint) {
    return '$device를 $mountpoint에 마운트합니다.';
  }

  @override
  String storageUnmountBody(Object mountpoint) {
    return '$mountpoint를 마운트 해제하고 시작할 때 자동 마운트를 중지합니다.';
  }

  @override
  String storageSmartTestBody(Object device) {
    return '$device에서 짧은 자체 테스트를 시작합니다. 몇 분 정도 걸리며 진행 상황과 결과가 여기에 표시됩니다.';
  }

  @override
  String get storageAddMember => '디스크 추가';

  @override
  String storageAddMemberBody(Object array, Object device) {
    return '$device를 /dev/$array에 추가합니다. 고장 난 멤버를 교체하거나 예비 장치로 대기합니다. 저장된 데이터가 사라집니다.';
  }

  @override
  String get storageRemoveMember => '제거';

  @override
  String storageRemoveMemberBody(Object array, Object device) {
    return '$device를 고장으로 표시하고 /dev/$array에서 제거합니다. 어레이는 계속 작동하며, 활성 멤버였다면 성능 저하 상태가 됩니다.';
  }

  @override
  String get storageDeleteRaid => 'RAID 어레이 삭제';

  @override
  String storageDeleteRaidBody(Object array) {
    return '/dev/$array를 중지하고 멤버의 RAID 서명을 지웁니다. 데이터가 사라집니다.';
  }

  @override
  String get storageDestroyPool => '풀 제거';

  @override
  String storageDestroyPoolBody(Object name) {
    return '풀 $name과 그 안의 모든 데이터를 제거합니다.';
  }

  @override
  String get storageScrub => '스크럽';

  @override
  String storageScrubBody(Object name) {
    return '풀 $name 전체를 읽고 가능한 항목을 복구합니다. 백그라운드에서 실행됩니다.';
  }

  @override
  String get storageState => '상태';

  @override
  String get storageHealthy => '정상';

  @override
  String get storageDegraded => '성능 저하';

  @override
  String storageSync(Object action) {
    return '동기화 ($action)';
  }

  @override
  String get storageFaulty => '고장';

  @override
  String get storageSpare => '예비';

  @override
  String get storageActive => '작동 중';

  @override
  String get storageScan => '마지막 검사';

  @override
  String storageErrors(Object count) {
    return '오류 $count개';
  }

  @override
  String get storageNoDisks => '디스크 없음';

  @override
  String get storageNoArrays => '어레이 없음';

  @override
  String get storageNoPools => '풀 없음';

  @override
  String get storageNoMdadm => 'mdadm이 설치되지 않아 여기서 어레이를 만들거나 변경할 수 없습니다.';

  @override
  String get storageNoZfs => 'ZFS (zfsutils)가 설치되지 않았습니다.';

  @override
  String storageTypeToConfirm(Object word) {
    return '확인하려면 $word 입력';
  }

  @override
  String get storageConfirmationMismatch => '확인 텍스트가 일치하지 않습니다.';

  @override
  String storageInUse(Object device) {
    return '$device 사용 중입니다.';
  }

  @override
  String get storageHealthRead => '디스크 상태 읽기';

  @override
  String get storageHealthWearing => '마모 중';

  @override
  String get storageHealthFailing => '고장 임박';

  @override
  String get storageHealthAsleep => '절전 중';

  @override
  String get storageHealthUnsupported => 'SMART 없음';

  @override
  String storageTemperature(Object value) {
    return '$value °C';
  }

  @override
  String storagePowerOn(Object hours) {
    return '전원 켜짐 $hours시간';
  }

  @override
  String storageBadSectors(Object count) {
    return '$count개 불량 섹터';
  }

  @override
  String storageTesting(Object percent) {
    return '자체 테스트: $percent% 남음';
  }

  @override
  String get storageGrowPartition => '파티션 확장';

  @override
  String storageGrowPartitionBody(Object device) {
    return '$device를 뒤쪽의 빈 공간까지 확장합니다. 이후 파일 시스템도 확장하세요.';
  }

  @override
  String get storageEncrypt => '암호화 (LUKS)';

  @override
  String get storagePassphrase => '암호 구문';

  @override
  String get storagePassphraseAgain => '다시 입력';

  @override
  String get storagePassphraseHint =>
      '8자 이상이어야 합니다. 없으면 데이터를 읽을 수 없으니 안전하게 보관하세요.';

  @override
  String get storageInvalidPassphrase => '암호 구문은 한 줄로 8~512자여야 합니다.';

  @override
  String get storagePassphrasesDiffer => '암호 구문이 일치하지 않습니다.';

  @override
  String get storageEncrypted => '암호화됨';

  @override
  String get storageLocked => '잠김';

  @override
  String get storageUnlock => '잠금 해제';

  @override
  String storageUnlockBody(Object device) {
    return '암호 구문으로 $device를 엽니다.';
  }

  @override
  String get storageLock => '잠금';

  @override
  String storageLockBody(Object device) {
    return '$device를 닫습니다. 파일 시스템을 먼저 마운트 해제해야 합니다.';
  }

  @override
  String get storageReplace => '교체';

  @override
  String storageReplaceBody(Object name, Object old, Object replacement) {
    return '풀 $name의 $old를 $replacement(으)로 교체합니다. 풀이 데이터를 복사하며 $replacement의 내용은 손실됩니다.';
  }

  @override
  String get storageAttach => '미러링';

  @override
  String storageAttachBody(Object existing, Object replacement) {
    return '$existing을 $replacement(으)로 미러링합니다. $replacement의 내용은 손실됩니다.';
  }

  @override
  String get storageAddSpare => '예비 장치 추가';

  @override
  String storageAddSpareBody(Object devices, Object name) {
    return '$devices을(를) 풀 $name에 예비 장치로 추가합니다. 내용이 손실됩니다.';
  }

  @override
  String get storageRemoveDevice => '제거';

  @override
  String storageRemoveDeviceBody(Object device, Object name) {
    return '풀 $name에서 $device를 제거합니다.';
  }

  @override
  String get storageOnline => '온라인으로 전환';

  @override
  String storageOnlineBody(Object device, Object name) {
    return '$device를 풀 $name에 다시 추가하고 디스크 전체로 확장합니다.';
  }

  @override
  String get storageDetails => '세부 정보';

  @override
  String get storageAttributes => '속성';

  @override
  String get storageAttrValue => '값';

  @override
  String get storageAttrWorst => '최저값';

  @override
  String get storageAttrThresh => '임계값';

  @override
  String get storageSelfTests => '자가 테스트';

  @override
  String get storageTestShort => '짧게';

  @override
  String get storageTestLong => '길게';

  @override
  String get storageTestPassed => '통과';

  @override
  String get storageTestFailed => '실패';

  @override
  String get storageTestAborted => '중지됨';

  @override
  String storageAtHours(Object hours) {
    return '$hours시간에';
  }

  @override
  String get storageNothingToShow => '표시할 내용 없음';

  @override
  String get storageLongTest => '장시간 테스트';

  @override
  String storageSmartLongTestBody(Object device) {
    return '$device에서 장시간 자가 테스트를 시작합니다. 디스크 전체를 읽으므로 대용량 디스크는 몇 시간 걸립니다.';
  }

  @override
  String get storageMountedInside => '먼저 파일 시스템을 마운트 해제하세요.';

  @override
  String get storageNotRemovable => '여기서는 예비 또는 캐시 장치만 제거할 수 있습니다.';

  @override
  String get storageNotGrowable => '이 장치는 여기서 확장할 수 없습니다.';

  @override
  String get storageOverlapping => '서로 겹치지 않는 장치를 선택하세요.';

  @override
  String get storageInvalidDevice => '장치가 유효하지 않거나 더 이상 사용할 수 없습니다.';

  @override
  String get storageInvalidMountpoint => '마운트 지점이 유효하지 않습니다.';

  @override
  String get storageInvalidName => '이름이 유효하지 않습니다.';

  @override
  String get storageInvalidFilesystem => '지원하지 않는 파일시스템입니다.';

  @override
  String get storageInvalidLabel => '레이블이 유효하지 않습니다.';

  @override
  String get storageInvalidLevel => 'RAID 수준 또는 풀 레이아웃이 유효하지 않습니다.';

  @override
  String get storageTooFewDevices => '선택된 유효한 장치가 부족합니다.';

  @override
  String get storageKeyRequired => '암호 구문이 필요합니다.';

  @override
  String get storageExpand => '확장';

  @override
  String storageExpandBody(Object device) {
    return '$device의 파일 시스템을 장치 전체 크기로 확장합니다. 마운트된 상태로 유지됩니다.';
  }

  @override
  String get storageGrowRaid => '확장';

  @override
  String storageGrowRaidBody(Object array, Object device) {
    return '$device를 /dev/$array의 추가 작동 멤버로 추가합니다. RAID 1은 미러가 하나 더 생기고, RAID 5와 6은 재구성이 끝나면 공간이 늘어납니다. 재구성에는 몇 시간이 걸릴 수 있습니다. 이후 파일 시스템을 확장하세요. $device에 저장된 데이터는 사라집니다.';
  }

  @override
  String get storageAddToPool => '디스크 추가';

  @override
  String storageAddToPoolBody(Object devices, Object layout, Object name) {
    return '공간을 늘리기 위해 $devices를 $layout 레이아웃으로 풀 $name에 추가합니다. 추가 후에는 제거할 수 없으며 저장된 데이터가 사라집니다.';
  }

  @override
  String get sharingTitle => '공유';

  @override
  String get sharingSmb => 'SMB';

  @override
  String get sharingNfs => 'NFS';

  @override
  String get sharingService => '서비스';

  @override
  String get sharingRunning => '실행 중';

  @override
  String get sharingStopped => '중지됨';

  @override
  String get sharingNfsServer => 'NFS 서버';

  @override
  String get sharingNoSamba =>
      'Samba가 설치되지 않았습니다. Windows, macOS, Linux에서 SMB 공유를 열 수 있습니다.';

  @override
  String get sharingNoNfs =>
      'NFS 서버가 설치되지 않았습니다. Linux와 macOS에서 NFS 내보내기를 마운트할 수 있습니다.';

  @override
  String get sharingInstallSamba => 'Samba 설치';

  @override
  String get sharingInstallSambaBody => '시스템 패키지 관리자로 Samba를 설치합니다.';

  @override
  String get sharingInstallNfs => 'NFS 서버 설치';

  @override
  String get sharingInstallNfsBody => '시스템 패키지 관리자로 NFS 서버를 설치합니다.';

  @override
  String get sharingAddShare => '공유 추가';

  @override
  String get sharingAddExport => '내보내기 추가';

  @override
  String get sharingEdit => '편집';

  @override
  String get sharingRemove => '제거';

  @override
  String get sharingSave => '저장';

  @override
  String sharingSaveSmbBody(Object name, Object path) {
    return '$path를 SMB에서 $name(으)로 공유한 후 Samba를 다시 불러옵니다.';
  }

  @override
  String sharingSaveNfsBody(Object path) {
    return '$path를 NFS로 내보낸 후 내보내기 목록을 다시 불러옵니다.';
  }

  @override
  String sharingRemoveSmbBody(Object name) {
    return '$name 공유를 중지합니다. 폴더와 파일은 그대로 유지됩니다.';
  }

  @override
  String sharingRemoveNfsBody(Object path) {
    return '$path 내보내기를 중지합니다. 폴더와 파일은 그대로 유지됩니다.';
  }

  @override
  String get sharingElsewhere => 'ServerBox 외부에서 설정';

  @override
  String get sharingNoShares => 'SMB 공유가 없습니다';

  @override
  String get sharingNoExports => 'NFS 내보내기가 없습니다';

  @override
  String get sharingReadOnly => '읽기 전용';

  @override
  String get sharingReadWrite => '읽기 및 쓰기';

  @override
  String get sharingGuest => '게스트';

  @override
  String get sharingGuestLabel => '네트워크의 누구나 계정 없이 접근하도록 허용';

  @override
  String get sharingUsersHint => '접근을 허용할 계정 (선택하지 않으면 SMB 비밀번호가 있는 모든 계정):';

  @override
  String get sharingFolder => '폴더';

  @override
  String get sharingFolderHint => '서버의 폴더입니다. 예: 저장소에서 마운트한 디스크.';

  @override
  String get sharingComment => '설명';

  @override
  String get sharingPasswords => 'SMB 비밀번호';

  @override
  String get sharingPasswordsBody =>
      'Samba는 별도의 비밀번호를 사용합니다. 연결할 계정마다 비밀번호를 설정하세요.';

  @override
  String get sharingSetPassword => '비밀번호 설정';

  @override
  String get sharingNewPassword => '새 SMB 비밀번호';

  @override
  String get sharingNewPasswordAgain => '비밀번호 다시 입력';

  @override
  String get sharingPasswordsDiffer => '두 비밀번호가 일치하지 않습니다.';

  @override
  String get sharingClientsHint =>
      '마운트할 수 있는 대상: *는 모두, 호스트, 주소 또는 192.168.1.0/24와 같은 네트워크입니다.';

  @override
  String get sharingClient => '클라이언트';

  @override
  String get sharingAddClient => '클라이언트 추가';

  @override
  String get sharingSquashRoot => 'root를 nobody로 매핑';

  @override
  String get sharingSquashAll => '모두를 nobody로 매핑';

  @override
  String get sharingSquashNone => 'root를 root로 유지';

  @override
  String sharingNotAFolder(Object path) {
    return '$path은(는) 서버의 폴더가 아닙니다.';
  }

  @override
  String sharingRefused(Object detail) {
    return '설정이 거부되어 이전 설정으로 복원되었습니다: $detail';
  }

  @override
  String get sharingDuplicate => '다른 공유에서 이미 이 이름 또는 폴더를 사용 중입니다.';

  @override
  String get sharingInvalidName => '이름에는 문자, 숫자, _ . -만 사용할 수 있습니다 (최대 32자).';

  @override
  String get sharingInvalidPath => '폴더는 따옴표, 백슬래시, ..가 없는 절대 경로여야 합니다.';

  @override
  String get sharingInvalidClient => '클라이언트는 *, 호스트, 주소 또는 네트워크일 수 있습니다.';

  @override
  String get sharingInvalidPassword => '이 비밀번호는 사용할 수 없습니다.';

  @override
  String get sharingTimeMachineOption => 'Time Machine 백업 (Mac)';

  @override
  String get sharingRecycleOption => '삭제한 파일을 .recycle에 보관';

  @override
  String get sharingTimeMachine => 'Time Machine';

  @override
  String get sharingRecycle => '휴지통';

  @override
  String get sharingConnectedNow => '현재 연결';

  @override
  String get sharingNobodyConnected => '연결된 사용자가 없습니다';

  @override
  String get sharingShowConnections => '연결 표시';

  @override
  String get sharingShowConnectionsBody => 'root 권한으로 연결 정보를 읽습니다.';

  @override
  String get sharingConnectionsLinuxOnly => '공유 관리는 현재 Linux 서버만 지원합니다.';

  @override
  String get agentThisDevice => '이 기기';

  @override
  String get agentSource => '출처';

  @override
  String agentDeleteRemoteTip(String server) {
    return '$server에서 작업을 삭제합니다.';
  }

  @override
  String get agentPlan => '계획';

  @override
  String get agentRemoteGone => '이 작업은 더 이상 서버에 없습니다.';

  @override
  String agentRemoteReplyHint(String server) {
    return '$server의 작업에 답장';
  }

  @override
  String agentRemoteStatus(String server, String status) {
    String _temp0 = intl.Intl.selectLogic(status, {
      'queued': '대기 중',
      'running': '실행 중',
      'waiting': '응답 대기 중',
      'done': '완료',
      'failed': '실패',
      'cancelled': '중지됨',
      'other': '',
    });
    return '$server · $_temp0';
  }

  @override
  String agentRemoteAlways(String rule) {
    return '$rule 항상 허용';
  }

  @override
  String agentRemoteTypeToRun(String name) {
    return '실행하려면 $name 입력';
  }

  @override
  String get agentRemoteRunAnyway => '그래도 실행';

  @override
  String agentRemoteSudoFor(String user) {
    return '$user의 비밀번호';
  }

  @override
  String get agentRemoteSudoWrong => '비밀번호가 틀렸습니다';

  @override
  String get agentRemoteSudoRemember => '15분 동안 기억';

  @override
  String agentNewOn(String place) {
    return '$place에서 새 대화 시작';
  }

  @override
  String agentRemoteNewHint(String server) {
    return '$server의 agent에게 질문하거나 작업을 맡기세요.';
  }

  @override
  String get agentModeBypassWarn => '모두 허용: 삭제, 재시작, 설정 변경이 확인 없이 실행됩니다.';

  @override
  String get webApps => '웹 앱';

  @override
  String get webAppUnhealthy => '비정상';

  @override
  String get webAppDown => '다운';

  @override
  String get webAppInstalling => '설치 중';

  @override
  String get webAppsEmpty => '아직 웹 앱이 없습니다. Monitor 패널의 App Store에서 배포하세요.';

  @override
  String get deskAppOpensInPanel => '패널에서 열립니다';

  @override
  String get webAppVersion => '버전';

  @override
  String get webAppHomepage => '홈페이지';

  @override
  String webAppUpdate(String version) {
    return '$version 버전을 사용할 수 있습니다. Monitor 패널에서 업데이트하세요.';
  }

  @override
  String noticeStackDown(String app) {
    return '$app이(가) 중지됨';
  }

  @override
  String noticeStackDownBody(String services) {
    return '실행 중이 아님: $services.';
  }

  @override
  String get noticeStackDownBodyEmpty => '실행 중인 컨테이너가 없습니다.';

  @override
  String noticeStackUnhealthy(String app) {
    return '$app 상태가 비정상임';
  }

  @override
  String noticeStackUnhealthyBody(String services) {
    return '상태 확인 실패: $services.';
  }

  @override
  String noticeStackBack(String app) {
    return '$app이(가) 다시 실행 중임';
  }

  @override
  String get noticeStackBackBody => '모든 컨테이너가 실행 중입니다.';

  @override
  String noticeStackUpdate(String app) {
    return '$app 업데이트 사용 가능';
  }

  @override
  String noticeStackUpdateBody(String project, String version, String current) {
    return '$project $version을(를) 설치할 수 있습니다 (현재: $current).';
  }

  @override
  String noticeStorageArrayDegraded(String array) {
    return '/dev/$array 성능 저하';
  }

  @override
  String get noticeStorageArrayDegradedBody =>
      '멤버가 고장 났거나 누락되어 어레이가 중복성 없이 작동합니다.';

  @override
  String noticeStorageArrayBack(String array) {
    return '/dev/$array 정상 복구';
  }

  @override
  String get noticeStorageArrayBackBody => '모든 멤버가 작동합니다.';

  @override
  String noticeStoragePoolUnhealthy(String pool, String health) {
    return '풀 $pool 상태: $health';
  }

  @override
  String get noticeStoragePoolUnhealthyBody => '저장소를 열어 어떤 장치인지 확인하세요.';

  @override
  String noticeStoragePoolBack(String pool) {
    return '풀 $pool 온라인 복구';
  }

  @override
  String get noticeStoragePoolBackBody => '모든 장치가 작동합니다.';

  @override
  String noticeStorageDiskFailing(String device) {
    return '$device 고장 임박';
  }

  @override
  String get noticeStorageDiskFailingBody =>
      'SMART 확인 또는 자체 테스트에 실패했습니다. 저장된 데이터를 다른 곳에 복사하고 디스크를 교체하세요.';

  @override
  String noticeStorageDiskSectors(String device, int count) {
    return '$device에 불량 섹터 $count개 있음';
  }

  @override
  String noticeStorageDiskSectorsBody(int was) {
    return '이전에는 $was개였습니다. 섹터가 손실되는 디스크는 곧 고장 날 수 있습니다.';
  }

  @override
  String noticeStorageMaintenanceFailed(String task) {
    return '저장소 유지 관리가 실행되지 않음: $task';
  }

  @override
  String get storageTaskScrub => '풀 스크럽 및 어레이 확인';

  @override
  String get storageTaskSmartShort => '짧은 SMART 테스트';

  @override
  String get storageTaskSmartLong => '긴 SMART 테스트';

  @override
  String get storageNeedsSudo =>
      'sudo에서 비밀번호를 요청했습니다. Monitor를 root로 실행하거나 위 명령을 허용하세요.';

  @override
  String get monitorTab => 'Monitor';

  @override
  String get monitorOverview => '개요';

  @override
  String get monitorNotices => '알림';

  @override
  String get monitorAudit => '감사 로그';

  @override
  String get monitorLive => '세션 및 기기';

  @override
  String get monitorNoAgents => '아직 Monitor로 연결된 서버가 없습니다.';

  @override
  String get monitorNotOffered =>
      '이 Monitor 버전은 이 기능을 제공하지 않습니다. Monitor를 업데이트하세요.';

  @override
  String get monitorAlertsNotOffered => '이 Monitor 버전은 알림을 보고하지 않습니다.';

  @override
  String get monitorAlertsNone => '발생 중인 규칙이 없습니다.';

  @override
  String monitorFiringFor(String duration) {
    return '$duration 동안 지속';
  }

  @override
  String monitorAgentUpdate(String version) {
    return '$version 사용 가능';
  }

  @override
  String monitorUnread(int count) {
    return '읽지 않음 $count개';
  }

  @override
  String monitorAppsUnwell(int count) {
    return '문제가 있는 앱: $count';
  }

  @override
  String monitorAppsUpdates(int count) {
    return '앱 업데이트: $count';
  }

  @override
  String get monitorUpdatesOnly => '업데이트만';

  @override
  String get monitorNoUpdates => '업데이트가 있는 앱이 없습니다.';

  @override
  String get monitorNoticesEmpty => '알림이 없습니다.';

  @override
  String get monitorMarkAllRead => '모두 읽음으로 표시';

  @override
  String get monitorAuditExec => '명령';

  @override
  String get monitorAuditMachine => '머신 관리';

  @override
  String get monitorAuditListen => '수신 대기 포트';

  @override
  String get monitorAuditTicket => '연결 티켓';

  @override
  String get monitorAuditPush => '알림 채널';

  @override
  String get monitorAuditAdmin => '계정';

  @override
  String get monitorAuditDenied => '거부됨';

  @override
  String get monitorLoadMore => '더 불러오기';

  @override
  String get monitorLiveSessions => '터미널 세션';

  @override
  String get monitorLiveConnections => '연결';

  @override
  String get monitorLiveWatchTokens => '워치 및 위젯 토큰';

  @override
  String get monitorLiveDevices => '로그인한 기기';

  @override
  String get monitorLiveDevicesTip =>
      '기기를 잊으면 다음 로그인부터 계정 전체의 실패 시도 제한이 적용됩니다. 기기가 로그아웃되지는 않습니다. 비밀번호를 가진 기기는 다시 로그인합니다. 기기를 차단하려면 비밀번호를 변경하세요.';

  @override
  String get monitorLiveAttached => '연결됨';

  @override
  String get monitorLiveDetached => '분리됨';

  @override
  String get monitorLiveEnd => '종료';

  @override
  String get monitorLiveRevoke => '취소';

  @override
  String get monitorLiveForget => '삭제';

  @override
  String monitorLiveEndSessionConfirm(String name) {
    return '터미널 세션 \"$name\"을(를) 종료할까요? 그 안에서 실행 중인 것은 중지됩니다.';
  }

  @override
  String monitorLiveEndConnectionConfirm(String name) {
    return '$name 연결을 종료할까요?';
  }

  @override
  String monitorLiveRevokeConfirm(String name) {
    return '$name의 토큰을 취소할까요? 다시 설정할 때까지 업데이트가 멈춥니다.';
  }

  @override
  String monitorLiveForgetConfirm(String name) {
    return '$name을(를) 삭제할까요?';
  }

  @override
  String monitorLiveExpires(String time) {
    return '$time에 만료';
  }

  @override
  String get monitorLiveStream => '중계 연결';

  @override
  String get monitorLiveAccepted => '포워딩된 연결';

  @override
  String get monitorLiveConsole => '콘솔';

  @override
  String monitorAgentsCount(int count) {
    return 'Monitor $count개';
  }

  @override
  String get monitorStatOnline => '온라인';

  @override
  String get monitorStatFiring => '발생 중인 알림';

  @override
  String get monitorStatUnread => '읽지 않음';

  @override
  String get monitorStatUpdates => '앱 업데이트';

  @override
  String get monitorAuditEmpty => '일치하는 기록이 없습니다.';

  @override
  String get monitorLiveNoSessions => '열려 있는 터미널 세션이 없습니다.';

  @override
  String get monitorLiveNoConnections => '전달 또는 중계 중인 연결이 없습니다.';

  @override
  String get monitorLiveNoTokens => '페어링된 워치나 위젯이 없습니다.';

  @override
  String get monitorLiveNoDevices => '로그인한 기기가 없습니다.';

  @override
  String get monitorUpdateAgent => 'Monitor 업데이트';

  @override
  String get monitorAgentTooOldTip => '업데이트 방법은 Monitor 탭에 있습니다.';

  @override
  String get monitorAgentTooOldBody =>
      '이 Monitor는 단일 비밀번호 이전 버전이라 앱에서 로그인할 수 없습니다. 업데이트 후 비밀번호는 가장 오래된 관리자 계정의 비밀번호가 됩니다.';

  @override
  String monitorAgentOutdatedBody(String latest, String running) {
    return '$latest이(가) 나왔습니다. 이 Monitor는 $running입니다.';
  }

  @override
  String get monitorUpdateRunHint => '서버에서, Monitor를 설치한 계정으로 실행하세요:';

  @override
  String get monitorUpdateSshHint =>
      '터미널에서 실행합니다. 시스템 전체에 설치된 Monitor를 SSH 터미널에서 업데이트하면 sudo가 그곳에서 비밀번호를 요구합니다.';

  @override
  String get monitorUpdateNoSsh => '앱이 이 서버에서 터미널을 열 수 없습니다. 서버에서 직접 실행하세요.';

  @override
  String get monitorUpdateDocker => 'Docker인가요? 새 이미지를 받아 컨테이너를 다시 만드세요.';

  @override
  String get monitorUpdateAfter => '다시 시작되면 Monitor 탭을 새로 고치세요.';

  @override
  String get monitorUpdateInTerminal => '터미널에서 실행';

  @override
  String get monitorHowToUpdate => '업데이트 방법';

  @override
  String get monitorUpdateNix =>
      'NixOS 모듈로 설치됨: 시스템 구성에서 업데이트하고 다시 rebuild하세요.';

  @override
  String get noticeAgentUpdate => 'Monitor 업데이트가 있습니다';

  @override
  String get monitorUpdateLegacyUser => '계정 이름';

  @override
  String get monitorUpdateLegacyHint =>
      '이 Monitor는 아직 계정 이름과 비밀번호로 로그인합니다. 앱이 전에 쓰던 이름(보통 admin)과 저장된 비밀번호를 사용합니다.';

  @override
  String get monitorUpdateNow => '지금 업데이트';

  @override
  String get monitorUpdating => '업데이트 중…';

  @override
  String get monitorUpdateRestarting => 'Monitor가 재시작 중입니다. 몇 초 후 연결이 돌아옵니다…';

  @override
  String monitorUpdateDone(String version) {
    return '업데이트됨: Monitor가 $version으로 실행 중입니다.';
  }

  @override
  String get monitorUpdateFailed => '업데이트에 실패했습니다. 출력은 위에 있습니다.';

  @override
  String get monitorUpdateAgentHint =>
      'Monitor는 설치 스크립트를 자신과 분리해 실행하므로 재시작해도 업데이트가 멈추지 않습니다. 그동안 Monitor 연결이 몇 초 끊기며, 이 창은 재시작 이후에도 진행을 따라갑니다.';

  @override
  String get monitorUpdateSudoPassword => 'sudo 비밀번호';

  @override
  String get monitorUpdateSudoHint =>
      '여기서는 설치 스크립트에 root가 필요합니다(OpenRC 서비스). 비밀번호는 한 번만 쓰고 저장하지 않습니다.';

  @override
  String get monitorUpdateSudoRefused => 'sudo가 이 비밀번호를 받아들이지 않았습니다.';

  @override
  String get monitorUpdateNoAnswer => 'Monitor가 돌아오지 않았습니다. 서버에서 확인하세요.';

  @override
  String get keyArrowDown => '아래쪽 화살표';

  @override
  String get keyArrowLeft => '왼쪽 화살표';

  @override
  String get keyArrowRight => '오른쪽 화살표';

  @override
  String get keyArrowUp => '위쪽 화살표';

  @override
  String get keyControl => 'Ctrl 키';

  @override
  String get keyEscape => 'Esc 키';

  @override
  String get keyPageDown => '페이지 다운';

  @override
  String get keyPageUp => '페이지 업';

  @override
  String get termTextView => '텍스트로 보기';

  @override
  String termTextLetGo(int count) {
    return '더 이상 보관되지 않는 이전 줄: $count';
  }

  @override
  String get systemGroups => '그룹';

  @override
  String get userGid => 'GID';

  @override
  String get userGroupMembers => '구성원';

  @override
  String get userPrimaryMembers => '기본 구성원';

  @override
  String get userSystemGroup => '시스템 그룹';

  @override
  String get userMembersHint => 'alice,bob';

  @override
  String get userRegularGroup => '일반 그룹';

  @override
  String get termMetricsBar => '터미널 아래에 서버 상태 표시';

  @override
  String get termMetricsBarTip =>
      'CPU, 메모리, 네트워크, 디스크를 서버 카드와 같은 형식으로 표시합니다. 휴대폰에서는 가상 키 위에 표시됩니다.';

  @override
  String get launchFailedTitle => 'ServerBox를 시작할 수 없습니다';

  @override
  String get launchFailedBody => '아래 오류를 복사해 로그 파일과 함께 GitHub 이슈로 알려 주세요.';

  @override
  String launchFailedLogs(String path) {
    return '로그: $path';
  }

  @override
  String get reconnect => '다시 연결';

  @override
  String get reconnectEndsShell =>
      '다시 연결할 tmux 세션이 없으므로, 다시 연결하면 이 셸과 그 안에서 아직 실행 중인 작업이 종료되고 화면의 출력도 지워집니다.';

  @override
  String get handedness => '주로 쓰는 손';

  @override
  String get handednessLeft => '왼손';

  @override
  String get handednessRight => '오른손';

  @override
  String get handednessTip =>
      '기기를 쥔 손 쪽에 시스템 세로 막대가 있으면 탭이 상태 표시줄 아래의 세로 막대에 놓입니다. 시스템 막대와 같은 위치입니다.';

  @override
  String get storeUnreadableTitle => '이전 데이터를 열 수 없습니다';

  @override
  String get storeUnreadableKeyLost =>
      'ServerBox 데이터를 암호화한 키가 시스템 키 저장소에 없습니다. 시스템이 키 저장소를 초기화했거나, 키링 서비스를 사용할 수 없거나, 기기 이전 도구 등으로 다른 기기에서 앱 데이터를 복사한 경우 발생합니다. 이 키가 없으면 데이터를 복호화할 수 없으므로 ServerBox가 빈 데이터로 시작되었습니다.';

  @override
  String get storeUnreadableKeyRejected =>
      '시스템 키 저장소의 키로 ServerBox 데이터를 열 수 없습니다. 데이터가 다른 키로 암호화되었거나 파일이 손상되었습니다. ServerBox가 빈 데이터로 시작되었습니다.';

  @override
  String storeUnreadableKept(String path) {
    return '이전 파일은 다음 위치에 보관되어 있습니다:\n$path\n백업을 복원하면 서버를 되찾을 수 있습니다.';
  }

  @override
  String get storeKeyLostAsk =>
      'ServerBox 데이터를 암호화하는 키가 시스템 키 저장소에 없습니다. 키 저장소나 키링을 일시적으로 사용할 수 없는 경우(예: 아직 잠금 해제되지 않음) 다시 시도하세요. 그렇지 않으면 데이터 없이 시작할 수 있으며, 이전 파일은 보존됩니다.';

  @override
  String get storeKeyLostStartEmpty => '데이터 없이 시작';

  @override
  String get storeVaultFailedAsk =>
      '시스템 키 저장소가 ServerBox 데이터를 암호화하는 키를 복호화하지 못했습니다. 일시적인 오류라면 필요 시 기기를 재시작한 뒤 다시 시도하세요. 매번 실패한다면 데이터를 복호화할 수 없으므로 데이터 없이 시작할 수 있으며, 이전 파일은 보관됩니다. 데이터 없이 시작하면 백업 비밀번호, WebDAV 및 GitHub 자격 증명, 저장된 sudo 비밀번호도 삭제됩니다.';

  @override
  String get storeVaultFailedRootHint =>
      '루팅된 기기에서는 키 저장소를 가로채는 모듈(예: TrickyStore)이 원인입니다. 이 앱을 모듈의 대상 목록에서 제외한 뒤 데이터 없이 시작하세요.';

  @override
  String get storeUnreadableVaultFailed =>
      '시스템 키 저장소가 ServerBox 데이터를 암호화하는 키를 복호화하지 못해 ServerBox가 키 저장소 항목을 초기화하고 데이터 없이 시작했습니다. 백업 비밀번호, WebDAV 및 GitHub 자격 증명, 저장된 sudo 비밀번호를 다시 입력해야 합니다.';

  @override
  String get hostCertAuthorities => '호스트 인증서 발급 기관';

  @override
  String get hostCertAuthoritiesTip =>
      '이 기관이 서명한 인증서를 가진 호스트는 확인 없이 신뢰됩니다(OpenSSH의 @cert-authority와 동일). 다른 호스트는 이전처럼 첫 연결 시 확인합니다. 호스트는 쉼표로 구분한 패턴이며 * 와 ? 를 쓸 수 있고 ! 로 제외합니다. 22가 아닌 포트는 [host]:port 로 대조합니다.';

  @override
  String get hostCertAuthorityInvalid =>
      '지원하지 않는 SSH 공개 키입니다(ssh-ed25519, ssh-rsa 또는 ecdsa-sha2-*)';

  @override
  String get hostCertAuthorityNoHosts => '보증할 호스트를 입력하세요(예: *)';

  @override
  String get hostCertAuthorityExists => '이미 목록에 있습니다';

  @override
  String get addToHomeScreen => '홈 화면에 추가';

  @override
  String transfersActive(int count) {
    return '전송 $count개';
  }

  @override
  String get syncKeyRotate => '동기화 키 교체';

  @override
  String get discoverIntro => '서버로 추가할 수 있는 머신을 찾습니다.';

  @override
  String get lan => 'LAN';

  @override
  String get discoveryScan => '스캔';

  @override
  String get discoveryScanAgain => '다시 스캔';

  @override
  String get discoveryScanning => '스캔 중…';

  @override
  String discoveryFound(int count) {
    return '$count대 발견';
  }

  @override
  String discoverySelected(int count) {
    return '$count대 선택됨';
  }

  @override
  String discoveryAddN(int count) {
    return '$count대 추가';
  }

  @override
  String discoveryAddedN(int count) {
    return '$count대 추가됨';
  }

  @override
  String get discoveryAdded => '추가됨';

  @override
  String get discoveryExists => '이미 있음';

  @override
  String get localServerNoSsh => 'SSH 없이 실행';

  @override
  String get introWelcome =>
      'SSH 또는 Monitor를 통해 Linux, Unix, Windows 서버의 상태, 터미널, 파일, 컨테이너를 다룹니다.';

  @override
  String get security => '보안';

  @override
  String get sshConfig => 'SSH 설정';

  @override
  String get tailscaleStopped => 'Tailscale이 실행 중이 아닙니다';

  @override
  String get tailscaleStoppedTip => '이 기기에 설치되어 있지만 tailnet에 연결되어 있지 않습니다.';

  @override
  String get cloudflareApiToken => 'API 토큰';

  @override
  String get cloudflareApiTokenTip =>
      'Account · Cloudflare Tunnel · Read 권한이 필요합니다.';

  @override
  String get discoveryChooseFile => '파일 선택';

  @override
  String get discoveryOnline => '온라인';

  @override
  String get discoveryOffline => '오프라인';

  @override
  String get discoverySelectAll => '모두 선택';

  @override
  String get discoveryFilter => '이름 또는 주소로 필터';

  @override
  String get discoverySameMachine => '같은 머신, 여러 주소';

  @override
  String get discoveryPrimaryAddress => '기본 주소';

  @override
  String get discoveryAlternateAddress => '대체 주소';

  @override
  String get agentPermsGroup => 'Agent';

  @override
  String get discardUnsaved => '저장하지 않은 변경 사항을 버릴까요?';

  @override
  String get syncAuto => '자동 동기화';

  @override
  String get syncOff => '끄기';

  @override
  String get syncDone => '동기화됨';

  @override
  String syncLastAt(String time) {
    return '마지막 동기화 $time';
  }

  @override
  String get syncNow => '지금 동기화';

  @override
  String syncSwitchBody(String name) {
    return '$name 자동 동기화가 해제됩니다. $name에 저장된 기존 백업은 유지됩니다.';
  }

  @override
  String get bakPwdSet => '설정됨';

  @override
  String get bakPwdNotSet => '설정 안 됨';

  @override
  String get syncChannel => '채널';

  @override
  String get syncStateFailed => '동기화 실패';

  @override
  String get syncStatePassword => '비밀번호 불일치';

  @override
  String get syncStateUpdate => '업데이트 필요';

  @override
  String get syncStateRunning => '동기화 중';

  @override
  String syncRefused(String reason) {
    return 'LK Cloud가 동기화를 거부했습니다 ($reason)';
  }

  @override
  String get sshAgent => 'ssh-agent';

  @override
  String get sshAgentForward => '서버로 전달';

  @override
  String sshAgentUnset(String name) {
    return '$name에서 ssh-agent 소켓을 찾을 수 없습니다';
  }

  @override
  String get sshAgentUnsupported => '이 기기에서는 ssh-agent를 사용할 수 없습니다';

  @override
  String sshAgentNotPipe(String path) {
    return 'Windows에서는 named pipe로 ssh-agent에 연결하는데, $path은(는) named pipe가 아닙니다';
  }

  @override
  String sshAgentUnreachable(String path, String reason) {
    return '$path의 ssh-agent에 연결할 수 없습니다: $reason';
  }

  @override
  String get bmcLocator => '위치 표시등';

  @override
  String get bmcBoot => '부팅 재정의';

  @override
  String get bmcBootDisabled => '기본 순서';

  @override
  String get bmcBootOnce => '다음 부팅만';

  @override
  String get bmcBootContinuous => '매 부팅';

  @override
  String get bmcBootTarget => '장치';

  @override
  String get bmcVirtualMedia => '가상 미디어';

  @override
  String get bmcInsertMedia => '삽입';

  @override
  String get bmcEjectMedia => '꺼내기';

  @override
  String get bmcImageUrl => '이미지 URL';

  @override
  String get bmcImageUrlInvalid =>
      '자격 증명이 없는 이미지의 http(s), NFS 또는 SMB URL이 필요합니다';

  @override
  String get bmcDrives => '드라이브';

  @override
  String get bmcNoStorage => '이 서비스는 스토리지를 보고하지 않습니다';

  @override
  String bmcClearLogConfirm(String log, String server) {
    return '$server의 $log을(를) 비울까요?';
  }

  @override
  String get bmcEntriesTruncated => '최신 항목만 표시됩니다';

  @override
  String get bmcDrivesTruncated => '처음 몇 개의 드라이브만 표시됩니다';

  @override
  String get shareStatus => '상태 공유';

  @override
  String get hideServerName => '서버 이름 숨기기';

  @override
  String get hideSystemVersion => '시스템 버전 숨기기';

  @override
  String get average => '평균';

  @override
  String get monitorMcpAccess => 'MCP 액세스';

  @override
  String get monitorMcpEndpoint => '엔드포인트';

  @override
  String get monitorMcpGlobalPolicy => '전역 권한';

  @override
  String get monitorMcpTokens => '토큰';

  @override
  String get monitorMcpNewToken => '새 토큰';

  @override
  String get monitorMcpDays => '일수';

  @override
  String get monitorMcpCreated => '토큰';

  @override
  String get monitorMcpRevoke => '폐기';

  @override
  String monitorMcpRevokeHint(String name) {
    return '$name 토큰을 폐기할까요?';
  }

  @override
  String get monitorMcpLastUsed => '마지막 사용';

  @override
  String get monitorMcpNeverUsed => '사용 안 함';

  @override
  String get monitorMcpExpires => '만료';

  @override
  String get monitorMcpExpired => '만료됨';

  @override
  String get monitorMcpNoTokens => '토큰 없음';

  @override
  String get monitorMcpAllScopes => '모든 권한';

  @override
  String get monitorMcpAllowlist => '허용 목록';

  @override
  String get monitorMcpScopeRead => '상태 읽기';

  @override
  String get monitorMcpScopeFsRead => '파일 읽기';

  @override
  String get monitorMcpScopeFsWrite => '파일 쓰기';

  @override
  String get monitorMcpScopeExec => '명령 실행';

  @override
  String get monitorMcpScopeProcess => '프로세스';

  @override
  String get monitorMcpScopeService => '서비스';

  @override
  String get monitorMcpScopeContainer => '컨테이너';

  @override
  String get monitorMcpScopeCron => 'Cron';

  @override
  String get monitorMcpScopeVirt => '가상화';

  @override
  String get monitorMcpScopeStacks => '웹 앱';

  @override
  String get monitorMcpScopePower => '전원';

  @override
  String get monitorMcpNameRequired => '이름을 입력하세요.';

  @override
  String get monitorMcpScopesRequired => '하나 이상의 권한을 선택하세요.';

  @override
  String get monitorMcpPasswordRequired => '비밀번호를 입력하세요.';

  @override
  String get appMcpServer => 'MCP 서버';

  @override
  String get appMcpClient => '도구 및 MCP 클라이언트';

  @override
  String get appMcpAddress => 'IPv4:포트 / [IPv6]:포트';

  @override
  String get appMcpRegistry => 'MCP 토큰 저장소 형식이 잘못되었습니다.';

  @override
  String get appMcpName => '토큰 이름을 입력하세요.';

  @override
  String get appMcpBusy => '다른 토큰 변경 사항을 저장하고 있습니다.';

  @override
  String get appMcpProtect => '토큰 파일을 보호할 수 없습니다.';

  @override
  String get appMcpListenBusy => 'MCP 서버 상태를 변경하고 있습니다.';

  @override
  String get appMcpInvalidAddress =>
      'IP 주소와 포트를 입력하세요. 예: 0.0.0.0:49762 또는 [::]:49762.';

  @override
  String get uptimer => 'Uptimer';

  @override
  String get uptimerStatusUp => '정상';

  @override
  String get uptimerStatusDown => '다운';

  @override
  String get uptimerStatusMaintenance => '점검 중';

  @override
  String get uptimerStatusPaused => '일시 중지됨';

  @override
  String get uptimerStatusUnknown => '알 수 없음';

  @override
  String get uptimerTest => '테스트';

  @override
  String get uptimerPause => '일시 중지';

  @override
  String get uptimerResume => '재개';

  @override
  String get uptimerLatency => '지연 시간';

  @override
  String get uptimerOutages => '장애 기록';

  @override
  String get uptimerNoOutages => '장애 기록 없음';

  @override
  String get uptimerOngoing => '진행 중';

  @override
  String get uptimerUpcoming => '예정됨';

  @override
  String get uptimerInterval => '확인 간격';

  @override
  String get uptimerTimeout => '시간 초과';

  @override
  String get uptimerGracePeriod => '유예 기간';

  @override
  String get uptimerGroup => '그룹';

  @override
  String get uptimerDisplayUrl => '표시 URL';

  @override
  String get uptimerTarget => '대상';

  @override
  String get uptimerType => '유형';

  @override
  String get uptimerPublic => '공개 상태 페이지';

  @override
  String get uptimerActive => '활성';

  @override
  String get uptimerMethod => '메서드';

  @override
  String get uptimerFollowRedirects => '리디렉션 따르기';

  @override
  String get uptimerExpectedStatus => '예상 상태 코드';

  @override
  String get uptimerForbiddenStatus => '금지 상태 코드';

  @override
  String get uptimerHeaders => '헤더';

  @override
  String get uptimerBody => '본문';

  @override
  String get uptimerKeyword => '필수 키워드';

  @override
  String get uptimerForbiddenKeyword => '금지 키워드';

  @override
  String get uptimerMatchContains => '포함';

  @override
  String get uptimerMatchRegex => '정규식';

  @override
  String get uptimerPushUrl => '푸시 URL';

  @override
  String get uptimerRotatePushUrl => '푸시 URL 재발급';

  @override
  String uptimerRotatePushUrlConfirm(String name) {
    return '$name의 푸시 URL을 재발급하시겠습니까? 이전 URL은 즉시 무효화됩니다.';
  }

  @override
  String get uptimerPushUrlOnce => '한 번만 표시됩니다. 닫기 전에 이 URL을 저장하세요.';

  @override
  String get uptimerDowntime => '다운타임';

  @override
  String get uptimerLoadMore => '더 불러오기';

  @override
  String uptimerMinIntervalHint(int sec) {
    return '최소 $sec초';
  }

  @override
  String get uptimerSchedule => '일정';

  @override
  String get uptimerHttpRequest => 'HTTP 요청';

  @override
  String get uptimerResponseValidation => '응답 검증';

  @override
  String get sshTooManyKeysWarning =>
      '키를 너무 많이 선택하면 서버의 인증 시도 제한에 도달하거나 IP 차단이 발생할 수 있습니다.';

  @override
  String get webdavRemoveConfirm =>
      '저장된 WebDAV URL과 인증 정보를 지울까요? 원격 백업은 삭제되지 않습니다.';

  @override
  String get webdavRemoveActiveConfirm =>
      '저장된 WebDAV URL과 인증 정보를 지우고 자동 동기화를 끌까요? 원격 백업은 삭제되지 않습니다.';

  @override
  String get sshProxy => '프록시';

  @override
  String get sshProxies => '프록시';

  @override
  String get sshRouteDirect => '직접 연결';

  @override
  String get sshRouteCommand => '명령';

  @override
  String get sshRouteTailcat => 'Tailcat';

  @override
  String get tailcatAddress => 'Tailcat 주소';

  @override
  String get tailcatDerpMapUrl => '사용자 지정 DERP 맵 URL';

  @override
  String get tailcatAddressInvalid => '유효하지 않은 Tailcat 주소입니다 (tc... 형식이어야 함)';

  @override
  String get tailcatDerpMapUrlInvalid =>
      '유효하지 않은 DERP 맵 URL입니다 (https://를 사용하세요. http://는 루프백 또는 사설 IP 호스트에서만 허용되며 인증 정보를 포함할 수 없습니다)';

  @override
  String get tailcatScanQr => 'Tailcat QR 스캔';

  @override
  String get shareOmittedMissingProxy => 'SSH 프록시. 이 기기의 프록시 목록에 없기 때문입니다.';

  @override
  String get shareOmittedTailscale => 'Tailscale 네트워크 연결.';

  @override
  String get shareOmittedCloudflareToken =>
      'Cloudflare 서비스 토큰(아직 이 기기에 동기화되지 않음).';

  @override
  String get settingsCredentials => '인증 정보';

  @override
  String get tray => '트레이';

  @override
  String get mosh => 'Mosh';

  @override
  String get moshTip =>
      '로컬 에코 예측과 로밍을 지원하는 UDP 터미널입니다. mosh-server와 직접 UDP 접근이 필요합니다.';

  @override
  String get moshPrediction => '예측';

  @override
  String get moshPredictionAdaptive => '자동';

  @override
  String get moshPredictionAlways => '항상';

  @override
  String get moshPredictionNever => '사용 안 함';

  @override
  String get moshUdpPort => 'UDP 포트';

  @override
  String get moshServerPath => 'mosh-server 경로';

  @override
  String get moshUnavailableViaProxy =>
      '점프 서버, 프록시, Tailscale, Tailcat 또는 ProxyCommand와 함께 사용할 수 없습니다.';

  @override
  String moshLastContactFmt(int sec) {
    return 'Mosh · 마지막 응답 $sec초 전';
  }

  @override
  String get moshUseSsh => 'SSH 사용';

  @override
  String get moshServerNotFound => '서버에서 mosh-server를 찾을 수 없습니다.';

  @override
  String get moshUdpTimeout =>
      'UDP 핸드셰이크 시간이 초과되었습니다. UDP 포트 60000–61000이 열려 있는지 확인하세요.';

  @override
  String get appleWatchApp => '워치 앱';

  @override
  String get settingsGroupPreferences => '환경설정';

  @override
  String get settingsGroupDataAbout => '데이터 및 정보';

  @override
  String get syncReset => '동기화 초기화';

  @override
  String get syncResetLocal => '로컬 상태 초기화';

  @override
  String syncResetLocalTip(String remote) {
    return '로컬 동기화 상태를 지우고 $remote에서 다시 가져옵니다. 클라우드 데이터는 유지됩니다.';
  }

  @override
  String get syncResetRemote => '클라우드 데이터 초기화';

  @override
  String syncResetRemoteTip(String remote) {
    return '$remote의 동기화 데이터와 키를 삭제한 뒤 이 기기에서 업로드합니다.';
  }

  @override
  String syncResetRemoteConfirm(String remote) {
    return '$remote의 동기화 데이터와 동기화 키를 삭제하고 이 기기에서 다시 업로드할까요? 다른 기기에서 다시 동기화하려면 현재 백업 비밀번호가 필요합니다.';
  }

  @override
  String get aboutOtherApps => '다른 앱';

  @override
  String get aboutMosaicItDesc => '온디바이스 오프라인 개인정보 모자이크';

  @override
  String get aboutLlmBoxDesc => '크로스 플랫폼 멀티모델 AI 클라이언트';

  @override
  String get aboutMFuseDesc => '가벼운 미디어 및 파일 유틸리티';

  @override
  String get aboutAcknowledgements => '감사의 글';

  @override
  String get aboutContributors => '기여자';

  @override
  String get aboutParticipants => '참여자';

  @override
  String get aboutMapData => '지도 데이터';

  @override
  String get tagManage => '태그 관리';

  @override
  String get tagHidden => '숨김';

  @override
  String get tagDuplicate => '이미 존재하는 태그입니다';

  @override
  String get tagHideInstead => '대신 숨기기';

  @override
  String tagDeleteInUseTip(String tag, int count) {
    return '항목 자체는 삭제하지 않고 $count개 항목에서 #$tag만 제거합니다.';
  }

  @override
  String tagDeleteUnusedTip(String tag) {
    return '현재 #$tag을(를) 사용하는 항목이 없습니다. 나중에 다시 쓰려면 대신 스위치를 끄세요.';
  }

  @override
  String tagHiddenToast(String tag) {
    return '#$tag 숨김';
  }

  @override
  String tagEnabledToast(String tag) {
    return '#$tag 활성화됨';
  }

  @override
  String get tagBuiltIn => '기본 제공';

  @override
  String tagEmptyState(String tag) {
    return '#$tag 아래 항목 없음';
  }

  @override
  String tagDeleteHiddenTip(String tag) {
    return '현재 #$tag을(를) 사용하는 항목이 없습니다.';
  }

  @override
  String get tagAllHidden => '모든 태그가 숨겨져 있습니다';

  @override
  String get tailscaleAccount => 'Tailscale 계정';

  @override
  String get tailscaleAccounts => 'Tailscale';

  @override
  String get tailscaleAuthMode => '인증 방식';

  @override
  String get tailscaleAuthInteractive => '대화형 로그인';

  @override
  String get tailscaleAuthKey => 'Auth 키';

  @override
  String get tailscaleControlUrl => '제어 서버 URL';

  @override
  String get tailscaleHostname => '노드 호스트명';

  @override
  String get tailscaleEphemeral => '임시 노드';

  @override
  String get tailscaleSignIn => '로그인';

  @override
  String get tailscaleConnect => '연결';

  @override
  String get tailscaleDisconnect => '연결 해제';

  @override
  String get tailscaleLogout => '로그아웃';

  @override
  String get tailscaleLogoutConfirm =>
      '이 기기를 tailnet에서 로그아웃하고 로컬 Tailscale 노드 상태를 삭제할까요?';

  @override
  String get tailscaleStateConnected => '연결됨';

  @override
  String get tailscaleStateConnecting => '연결 중';

  @override
  String get tailscaleStateNeedsLogin => '로그인 필요';

  @override
  String get tailscaleStateNeedsApproval => '승인 필요';

  @override
  String get tailscaleStateDisconnected => '연결 안 됨';

  @override
  String get tailscaleUnavailable => '이 빌드에서는 사용자 공간 Tailscale을 사용할 수 없습니다.';

  @override
  String get tailscalePeers => '피어';

  @override
  String get tailscaleNoPeers => '이 tailnet에 피어가 없습니다.';

  @override
  String tailscalePeersOnline(int online, int total) {
    return '$online/$total 온라인';
  }

  @override
  String tailscaleViewAllPeers(int count) {
    return '전체 보기 ($count)';
  }

  @override
  String tailscaleShowMobileDevices(int count) {
    return '모바일 표시 ($count)';
  }

  @override
  String get tailscaleBatchImport => '일괄 가져오기';

  @override
  String termLiveSessions(int count) {
    return '$count개 활성';
  }

  @override
  String get termNewShellHere => '여기서 새 터미널';

  @override
  String get hideHostAndIp => '호스트 및 IP 숨기기';

  @override
  String get sharePlainText => '텍스트';

  @override
  String get filePreviewHex => '16진수';

  @override
  String get filePreviewText => '텍스트';

  @override
  String get filePreviewTree => '트리';

  @override
  String get filePreviewFormatted => '서식 지정';

  @override
  String get filePreviewOpenExternal => '시스템 앱으로 열기';

  @override
  String get filePreviewHead => '처음';

  @override
  String get filePreviewTail => '끝';

  @override
  String get filePreviewJumpOffset => '오프셋으로 이동';

  @override
  String filePreviewTruncated(int count) {
    return '처음 $count개 항목 표시';
  }

  @override
  String filePreviewDownloading(String name) {
    return '$name 다운로드 중';
  }

  @override
  String get filePreviewNotFound => '일치하는 항목 없음';

  @override
  String get remoteDesktopShortcuts => '단축키';

  @override
  String get remoteDesktopHideToolbar => '도구 모음 숨기기';

  @override
  String get remoteDesktopDirect => '직접 연결';

  @override
  String get remoteDesktopViaServer => '서버 경유';

  @override
  String get remoteDesktopRightClick => '우클릭';

  @override
  String get remoteDesktopMiddleClick => '가운데 클릭';

  @override
  String get remoteDesktopHideKeyboard => '키보드 숨기기';

  @override
  String get settingsNetwork => '네트워크';

  @override
  String get settingsGroupConnections => '연결';

  @override
  String get smartNoPerm => '권한 필요';

  @override
  String get smartStopSudo => '암호 없는 sudo 끄기';

  @override
  String get smartConfigure => '설정';

  @override
  String get smartPermSheetTitle => 'S.M.A.R.T. 접근 설정';

  @override
  String get smartPermSheetSub =>
      'smartctl은 블록 장치를 읽을 권한이 필요합니다. sudo 경고 메일이 발생하지 않도록 권한을 주는 방법을 선택하세요:';

  @override
  String get smartPermTabDisk => 'disk 그룹';

  @override
  String get smartPermTabSudo => 'NOPASSWD';

  @override
  String get smartPermDiskNote =>
      '계정을 disk 그룹에 추가하고 SSH를 다시 연결해 새 그룹이 바로 적용되게 합니다.';

  @override
  String get smartPermMonitorDiskNote =>
      'Monitor 서비스 계정을 disk 그룹에 추가하고(SATA/SCSI만) Monitor 서비스를 다시 시작해 새 그룹이 적용되게 하세요.';

  @override
  String get smartPermSudoNote =>
      '전용 sudoers 파일(/etc/sudoers.d/zz-serverbox-smartctl, 0440)을 쓰고 smartctl에 암호 없는 sudo를 켭니다.';

  @override
  String get smartPermMonitorSudoNote =>
      'sudoers를 쓴 뒤 Monitor 서비스에 SBM_SMARTCTL_SUDO=1을 설정하고 다시 시작하세요.';

  @override
  String get smartPermApply => '지금 설정';

  @override
  String get smartPermApplying => '설정 중…';

  @override
  String get smartPermApplied => 'S.M.A.R.T. 접근이 설정되었습니다';

  @override
  String get smartPermFailed => '설정 실패';

  @override
  String get smartPermEnableRecheck => '켜고 다시 확인';

  @override
  String get smartPermRecheck => '다시 확인';

  @override
  String get smartOpenTerminal => 'SSH 터미널 열기';

  @override
  String permGrantGroupTitle(String group) {
    return '$group 그룹 접근 권한 부여';
  }

  @override
  String permGrantGroupSub(String group) {
    return '이 계정을 $group 그룹에 추가하고 SSH를 다시 연결하면 매번 sudo를 묻지 않고 접근할 수 있습니다.';
  }

  @override
  String permGrantGroupNote(String group) {
    return '계정을 $group 그룹에 추가하고 SSH를 다시 연결해 새 그룹이 바로 적용되게 합니다.';
  }

  @override
  String permGrantGroupApplied(String group) {
    return '$group 그룹에 추가됨';
  }

  @override
  String get routeDialMode => '연결 방식';

  @override
  String get routeDialModeGlobal => '전역 설정 따르기';

  @override
  String get routeDialModeSequential => '순차';

  @override
  String get routeDialModeRace => '경합';

  @override
  String get routeEditorSimple => '간편';

  @override
  String get routeEditorAdvanced => '고급';

  @override
  String get routeAddRoute => '경로 추가';

  @override
  String get routeHop => '홉';

  @override
  String get routeHopThroughServer => '서버 경유';

  @override
  String get routeHopThisDeviceTailscale => '이 기기의 Tailscale';

  @override
  String get routePromoteToShared => '공유 항목으로 승격';

  @override
  String get routeSharedBadge => '공유';

  @override
  String get routePrivateBadge => '전용';

  @override
  String get routeUseSharedCredential => '공유 자격 증명 사용';

  @override
  String get routeUseSharedNode => '공유 노드 사용';

  @override
  String get routePickServerNode => '서버 엔드포인트 선택';

  @override
  String get sharedCredentials => '공유 자격 증명';

  @override
  String get sharedNodes => '공유 노드';

  @override
  String routeAffectedServers(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '서버 $count대에 영향',
      zero: '사용 중인 서버 없음',
    );
    return '$_temp0';
  }

  @override
  String routeAffectedNodes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '노드 $count개에서 사용 중',
    );
    return '$_temp0';
  }

  @override
  String routeDeleteServerAffected(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '다른 서버 $count대가 이 서버를 경유합니다. 해당 경로가 함께 삭제됩니다.',
    );
    return '$_temp0';
  }

  @override
  String routeDeleteServerLeftEmpty(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '다음 서버 $count대에 활성화된 경로가 남지 않습니다:',
    );
    return '$_temp0';
  }

  @override
  String get routeDeleteSharedInUseTitle => '사용 중이라 삭제할 수 없음';

  @override
  String routeDeleteSharedInUseBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '서버 $count대에서 참조 중입니다. 먼저 참조를 해제하세요.',
    );
    return '$_temp0';
  }

  @override
  String routeDeleteSharedNodesInUse(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '노드 $count개에서 참조 중입니다. 먼저 참조를 해제하세요.',
    );
    return '$_temp0';
  }

  @override
  String routeDeleteKeyInUse(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '자격 증명 $count개에서 사용 중입니다. 삭제하면 해당 자격 증명과 목록에서 이 키가 제거됩니다.',
    );
    return '$_temp0';
  }

  @override
  String get routeErrEmpty => '경로를 하나 이상 추가하세요.';

  @override
  String get routeErrNoEnabled => '경로를 하나 이상 활성화하세요.';

  @override
  String get routeErrNonDestination => '경로 대상은 SSH, Monitor 또는 로컬이어야 합니다.';

  @override
  String get routeErrLocalNotSole => '로컬 경로는 다른 경로와 함께 활성화할 수 없습니다.';

  @override
  String get routeErrLocalAsVia => '로컬 노드는 홉으로 사용할 수 없습니다.';

  @override
  String get routeErrDeviceLocalHasVia =>
      'Tailscale, Tailcat, ProxyCommand에는 홉을 지정할 수 없습니다.';

  @override
  String get routeErrTailcatOnlySsh => 'Tailcat은 SSH만 전달할 수 있습니다.';

  @override
  String get routeErrCommandOnlySsh => 'ProxyCommand는 SSH만 전달할 수 있습니다.';

  @override
  String get routeErrViaCycle => '홉 체인에 순환이 있습니다.';

  @override
  String get routeErrMissingNode => '참조된 노드가 더 이상 존재하지 않습니다.';

  @override
  String get routeErrMissingCredential => '참조된 자격 증명이 더 이상 존재하지 않습니다.';

  @override
  String get routeErrMissingTailscale => '참조된 Tailscale 계정이 더 이상 존재하지 않습니다.';

  @override
  String get routeErrPendingRef => '참조된 항목이 아직 동기화 중입니다.';

  @override
  String get routeErrCredKindMismatch => '자격 증명 유형이 노드와 일치하지 않습니다.';

  @override
  String get routeErrInvalidOwnership => '공유 항목은 전용 항목을 참조할 수 없습니다.';

  @override
  String get routeWarnTitle => '저장 전 경로 확인';

  @override
  String get routeWarnSaveAnyway => '그래도 저장';

  @override
  String routeWarnExcessiveDepth(int depth) {
    return '홉 체인 깊이($depth)가 8을 초과합니다.';
  }

  @override
  String routeWarnTailnetNoHop(String host) {
    return '$host는 Tailscale 주소로 보이지만 Tailscale 계정이나 홉이 설정되지 않았습니다.';
  }

  @override
  String routeWarnTailscaleNotInPeers(String host, String account) {
    return '$host는 $account의 피어 목록에 없습니다. 다른 서버의 Tailscale을 통해 접근한다면 해당 서버 경유로 연결하세요.';
  }

  @override
  String get routeCanvasTitle => '토폴로지';

  @override
  String get routeCanvasFitView => '화면에 맞추기';

  @override
  String get routeCanvasAddRouteVia => '이 홉을 통해 경로 추가';

  @override
  String get routeCanvasChangeHop => '홉 변경';

  @override
  String get routeCanvasDeviceAnchored => '이 기기 전용';

  @override
  String get routeBatchApply => '서버에 적용';

  @override
  String get routeBatchApplyReplace => '경로 교체';

  @override
  String get routeBatchApplyAppend => '경로 추가';

  @override
  String get routeBatchKeepEndpoints => '각 서버의 주소 및 자격 증명 유지';

  @override
  String routeBatchAppliedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count개 서버에 경로를 적용했습니다',
    );
    return '$_temp0';
  }

  @override
  String routeBatchSkippedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count개 서버를 건너뛰었습니다',
    );
    return '$_temp0';
  }

  @override
  String get resolved => '해결됨';

  @override
  String get termTitleFormat => '터미널 제목 형식';

  @override
  String get termTitleFormatVars => '변수';

  @override
  String get termTitleFormatPresets => '프리셋';

  @override
  String get termTitleVarDir => '축약 경로';

  @override
  String get termTitleVarFullDir => '전체 경로';

  @override
  String get termTitleVarBin => '실행 파일';

  @override
  String get termTitleVarOsc => 'OSC 제목';

  @override
  String get termTitleVarServer => '서버';

  @override
  String get termTitleVarProto => '프로토콜';

  @override
  String get termTitleModeBlocks => '블록';

  @override
  String get termTitleModeTemplate => '템플릿';

  @override
  String get termTitleOrder => '순서';

  @override
  String get termTitleSeparator => '구분자';

  @override
  String get termTitleSepSpace => '공백';

  @override
  String get termTitleEmptyTrack => '아래 항목을 눌러 추가';

  @override
  String get sshRouteCloudflare => 'Cloudflare';

  @override
  String get cloudflareHostname => '호스트 이름 재정의';

  @override
  String get cloudflareAuthBrowser => '브라우저 로그인';

  @override
  String get cloudflareAuthServiceToken => '서비스 토큰';

  @override
  String get cloudflareServiceTokenId => '클라이언트 ID';

  @override
  String get cloudflareServiceTokenSecret => '클라이언트 시크릿';

  @override
  String get cloudflareServiceTokenIncomplete =>
      '클라이언트 ID와 클라이언트 시크릿이 모두 필요합니다';

  @override
  String get cloudflareSignInTitle => 'Cloudflare Access';

  @override
  String get cloudflareOpenBrowser => '브라우저 열기';

  @override
  String get cloudflareBrowserNotOpened => '브라우저를 열지 못했습니다';

  @override
  String get cloudflareWaitingLogin => '로그인 대기 중...';

  @override
  String get cloudflareSignedIn => '로그인됨';

  @override
  String get cloudflareNotSignedIn => '로그인되지 않음';

  @override
  String get cloudflareSignInRequired => 'Cloudflare Access 로그인이 필요합니다';

  @override
  String get cloudflareAccessDenied => 'Cloudflare Access가 요청을 거부했습니다';

  @override
  String get cloudflareSignOut => '로그아웃';

  @override
  String get cloudflareNoPolicy => '이 호스트에는 Cloudflare Access 정책이 없습니다';

  @override
  String get cloudflareLoginTimeout => 'Cloudflare Access 로그인 시간이 초과되었습니다';

  @override
  String get cloudflareMetadataInvalid =>
      'Cloudflare Access 애플리케이션을 확인할 수 없습니다';

  @override
  String get cloudflareInvalidHost => '잘못된 Cloudflare Tunnel 호스트 이름';

  @override
  String get cloudflareInvalidCredential => '잘못된 Cloudflare 서비스 토큰';

  @override
  String get cloudflareTunnelFailed => 'Cloudflare Tunnel 연결 실패';

  @override
  String get routeErrCloudflareOnlySsh => 'Cloudflare Access는 SSH만 지원합니다.';

  @override
  String get localShell => '로컬 셸';

  @override
  String get localShellNotFound => '셸 실행 파일을 찾을 수 없습니다';

  @override
  String get hostHintTailscaleTitle => 'Tailscale 주소';

  @override
  String get hostHintTailscaleTip =>
      '직접 연결에는 시스템 VPN이 필요합니다. 고급 모드로 전환하여 Tailscale 홉을 사용할 수 있습니다.';

  @override
  String get hostHintCloudflareTip =>
      '고급 모드로 전환하여 Cloudflare Access 홉을 통해 연결하세요.';

  @override
  String get hostHintTailcatTip => '고급 모드로 전환하여 이 주소를 Tailcat 홉으로 연결하세요.';

  @override
  String hostHintUseHop(String hop) {
    return '$hop 사용';
  }

  @override
  String get hostHintSwitchAdvanced => '고급 모드로 전환';

  @override
  String get hostHintProbeCloudflare => '탐지';

  @override
  String get viewConnectionTrace => '추적 보기';

  @override
  String get traceTopology => '경로 토폴로지';

  @override
  String get traceTimeline => '단계별 시간';

  @override
  String get traceThisDevice => '기기';

  @override
  String get traceNotReached => '미도달';

  @override
  String get traceCancelled => '취소됨';

  @override
  String get traceEmpty => '메모리에 추적 기록 없음';

  @override
  String get traceStageTransport => '연결';

  @override
  String get traceStageVerify => '검증';

  @override
  String get traceStageAuth => '인증';

  @override
  String get traceStageConfig => '설정';

  @override
  String get traceModeRace => '병렬';

  @override
  String get traceModeSequential => '순차';

  @override
  String traceHops(int count) {
    return '$count 홉';
  }

  @override
  String get traceOutcomeOk => '성공';

  @override
  String get traceOutcomeSkip => '건너뜀';

  @override
  String get traceNetWifi => 'Wi-Fi';

  @override
  String get traceNetCellular => '셀룰러';

  @override
  String get traceNetEthernet => '이더넷';

  @override
  String get traceNetVpn => 'VPN';

  @override
  String get traceNetBluetooth => '블루투스';

  @override
  String get traceNetSatellite => '위성';

  @override
  String get traceNetOther => '기타';

  @override
  String get traceNetNone => '오프라인';

  @override
  String get traceNetUnknown => '알 수 없음';

  @override
  String get traceFailUnreachable => '연결 불가';

  @override
  String get traceFailVerifyMismatch => '키 불일치';

  @override
  String get traceFailFirstContact => '미확인';

  @override
  String get traceFailAuth => '인증 실패';

  @override
  String get traceFailProxyDenial => '프록시 거부';

  @override
  String get traceFailUserDecision => '취소됨';

  @override
  String get traceFailConfig => '설정 오류';

  @override
  String get traceNodeLocal => '로컬';
}
