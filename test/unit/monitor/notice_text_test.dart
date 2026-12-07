import 'package:flutter_test/flutter_test.dart';
import 'package:server_box/core/extension/context/locale.dart';
import 'package:server_box/data/model/server/monitor/monitor_overview.dart';
import 'package:server_box/generated/l10n/l10n_en.dart';
import 'package:server_box/view/page/monitor/notice_text.dart';

MonitorNotice _notice({
  String? kind,
  Map<String, dynamic> params = const {},
  String subject = 'Fallback Subject',
  String body = 'Fallback Body',
}) => MonitorNotice(
  id: 1,
  level: 'warning',
  source: 'test',
  subject: subject,
  body: body,
  read: false,
  kind: kind,
  params: params,
);

void main() {
  setUpAll(() {
    l10n = AppLocalizationsEn();
  });

  group('noticeText', () {
    test('resolves localized app title by exact locale, language fallback, en fallback, then app param', () {
      final exact = _notice(
        kind: 'stack.back',
        params: {
          'app': 'fallback-app',
          'titles': {'en': 'English App', 'zh': 'Chinese App', 'zh-CN': 'Simplified App'},
        },
      );
      expect(noticeText(exact, 'zh-CN').$1, l10n.noticeStackBack('Simplified App'));
      expect(noticeText(exact, 'zh-TW').$1, l10n.noticeStackBack('Chinese App'));
      expect(noticeText(exact, 'fr-FR').$1, l10n.noticeStackBack('English App'));

      final noTitles = _notice(kind: 'stack.back', params: {'app': 'nginx'});
      expect(noticeText(noTitles, 'en').$1, l10n.noticeStackBack('nginx'));
    });

    test('formats stack.down with and without services list', () {
      final withSvc = _notice(
        kind: 'stack.down',
        params: {'app': 'App', 'services': ['web', 'db']},
      );
      expect(
        noticeText(withSvc, 'en'),
        (l10n.noticeStackDown('App'), l10n.noticeStackDownBody('web, db')),
      );

      final emptySvc = _notice(kind: 'stack.down', params: {'app': 'App'});
      expect(
        noticeText(emptySvc, 'en'),
        (l10n.noticeStackDown('App'), l10n.noticeStackDownBodyEmpty),
      );
    });

    test('formats stack.unhealthy, stack.update, and agent.update', () {
      expect(
        noticeText(
          _notice(kind: 'stack.unhealthy', params: {'app': 'Wiki', 'services': ['api']}),
          'en',
        ),
        (l10n.noticeStackUnhealthy('Wiki'), l10n.noticeStackUnhealthyBody('api')),
      );

      expect(
        noticeText(
          _notice(
            kind: 'stack.update',
            params: {'app': 'Wiki', 'project': 'wiki-js', 'version': '2.1', 'current': '2.0'},
          ),
          'en',
        ),
        (l10n.noticeStackUpdate('Wiki'), l10n.noticeStackUpdateBody('wiki-js', '2.1', '2.0')),
      );

      expect(
        noticeText(
          _notice(kind: 'agent.update', params: {'version': '1.5.0', 'current': '1.4.0'}),
          'en',
        ),
        (l10n.noticeAgentUpdate, l10n.monitorAgentOutdatedBody('1.5.0', '1.4.0')),
      );
    });

    test('formats storage notices including sector counts and maintenance task/error mappings', () {
      expect(
        noticeText(_notice(kind: 'storage.arrayDegraded', params: {'array': 'md0'}), 'en'),
        (l10n.noticeStorageArrayDegraded('md0'), l10n.noticeStorageArrayDegradedBody),
      );
      expect(
        noticeText(_notice(kind: 'storage.arrayBack', params: {'array': 'md0'}), 'en'),
        (l10n.noticeStorageArrayBack('md0'), l10n.noticeStorageArrayBackBody),
      );
      expect(
        noticeText(
          _notice(kind: 'storage.poolUnhealthy', params: {'pool': 'tank', 'health': 'DEGRADED'}),
          'en',
        ),
        (l10n.noticeStoragePoolUnhealthy('tank', 'DEGRADED'), l10n.noticeStoragePoolUnhealthyBody),
      );
      expect(
        noticeText(_notice(kind: 'storage.poolBack', params: {'pool': 'tank'}), 'en'),
        (l10n.noticeStoragePoolBack('tank'), l10n.noticeStoragePoolBackBody),
      );
      expect(
        noticeText(_notice(kind: 'storage.diskFailing', params: {'device': '/dev/sda'}), 'en'),
        (l10n.noticeStorageDiskFailing('/dev/sda'), l10n.noticeStorageDiskFailingBody),
      );
      expect(
        noticeText(
          _notice(
            kind: 'storage.diskSectors',
            params: {'device': '/dev/sda', 'count': 12, 'was': 4},
          ),
          'en',
        ),
        (l10n.noticeStorageDiskSectors('/dev/sda', 12), l10n.noticeStorageDiskSectorsBody(4)),
      );

      expect(
        noticeText(
          _notice(
            kind: 'storage.maintenanceFailed',
            params: {'task': 'scrub', 'error': 'sudoNeedsPassword'},
          ),
          'en',
        ),
        (l10n.noticeStorageMaintenanceFailed(l10n.storageTaskScrub), l10n.storageNeedsSudo),
      );
      expect(
        noticeText(
          _notice(
            kind: 'storage.maintenanceFailed',
            params: {'task': 'smartShort', 'error': 'io error'},
          ),
          'en',
        ),
        (l10n.noticeStorageMaintenanceFailed(l10n.storageTaskSmartShort), 'io error'),
      );
      expect(
        noticeText(
          _notice(
            kind: 'storage.maintenanceFailed',
            params: {'task': 'smartLong', 'error': 'timeout'},
          ),
          'en',
        ),
        (l10n.noticeStorageMaintenanceFailed(l10n.storageTaskSmartLong), 'timeout'),
      );
      expect(
        noticeText(
          _notice(
            kind: 'storage.maintenanceFailed',
            params: {'task': 'customTask', 'error': 'boom'},
          ),
          'en',
        ),
        (l10n.noticeStorageMaintenanceFailed('customTask'), 'boom'),
      );
    });

    test('falls back to raw subject and body for unknown or null kind', () {
      expect(
        noticeText(_notice(kind: 'future.kind', subject: 'S', body: 'B'), 'en'),
        ('S', 'B'),
      );
      expect(
        noticeText(_notice(kind: null, subject: 'Legacy', body: 'Text'), 'en'),
        ('Legacy', 'Text'),
      );
    });
  });
}
