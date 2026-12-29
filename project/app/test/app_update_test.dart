import 'package:boardgame_app/update/app_update.dart';
import 'package:flutter_test/flutter_test.dart';

Map release(String version,
        {String abi = 'arm64-v8a', bool draft = false, String? digest}) =>
    {
      'tag_name': 'v$version',
      'draft': draft,
      'prerelease': true,
      'assets': [
        {
          'name': 'TableUp-$version-$abi.apk',
          'id': 123,
          'state': 'uploaded',
          'size': 16500000,
          'digest': digest ?? 'sha256:${'3' * 64}',
          'browser_download_url': 'https://example.org/evil'
        }
      ],
    };
void main() {
  test('numeric version order, prereleases, fixed origin and no downgrade', () {
    final feed = [
      release('0.2.10'),
      release('0.3.0', draft: true),
      release('1.0.0-rc1'),
      release('0.2.9')
    ];
    final asset = selectUpdate(feed, '0.2.2', 'arm64-v8a')!;
    expect(asset.version, '0.2.10');
    expect(asset.apiUrl.toString(),
        'https://api.github.com/repos/Yangchenyang1001/board-game-app/releases/assets/123');
    expect(asset.url.toString(),
        'https://github.com/Yangchenyang1001/board-game-app/releases/download/v0.2.10/TableUp-0.2.10-arm64-v8a.apk');
    expect(selectUpdate(feed, '0.2.10', 'arm64-v8a'), isNull);
    expect(selectUpdate(feed, '1.0.0', 'arm64-v8a'), isNull);
  });
  test('do not download a different ABI or unverified file', () {
    for (final entry in [
      release('0.3.0', abi: 'x86_64'),
      release('0.3.0', digest: 'sha256:abc')
    ]) {
      expect(() => selectUpdate([entry], '0.2.2', 'arm64-v8a'),
          throwsA(isA<UpdateError>()));
    }
    for (final abi in ['x86_64', 'armeabi-v7a', 'arm64-v8a']) {
      expect(selectUpdate([release('0.3.0', abi: abi)], '0.2.2', abi)!.name,
          endsWith('$abi.apk'));
    }
  });
  test('allow only approved HTTPS hosts', () {
    expect(
        trustedUpdateUri(
            Uri.parse('https://release-assets.githubusercontent.com/a')),
        isTrue);
    for (final url in [
      'http://github.com',
      'https://github.com.attacker.org',
      'https://github.com:123/',
      'https://github.com@attacker.org'
    ]) {
      expect(trustedUpdateUri(Uri.parse(url)), isFalse);
    }
  });
}
