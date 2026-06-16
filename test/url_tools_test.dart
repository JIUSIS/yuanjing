import 'package:flutter_test/flutter_test.dart';
import 'package:pcbeta_native/core/url_tools.dart';

void main() {
  test('recognizes pc beta thread urls', () {
    final staticThread = resolvePcbetaUri(
      'https://bbs.pcbeta.com/viewthread-2073300-1-1.html',
    );
    final redirectThread = resolvePcbetaUri(
      'https://bbs.pcbeta.com/forum.php?mod=redirect&goto=findpost&ptid=2063639&pid=58082783',
    );

    expect(isPcbetaForumUri(staticThread), isTrue);
    expect(pcbetaThreadIdFromUri(staticThread), '2073300');
    expect(pcbetaThreadIdFromUri(redirectThread), '2063639');
  });

  test('recognizes pc beta user space urls', () {
    final staticProfile = resolvePcbetaUri(
      'https://i.pcbeta.com/space-uid-267713.html',
    );
    final queryProfile = resolvePcbetaUri(
      'https://i.pcbeta.com/home.php?mod=space&uid=267713',
    );
    final shortProfile = resolvePcbetaUri('https://i.pcbeta.com/?267713');
    final settings =
        resolvePcbetaUri('https://i.pcbeta.com/home.php?uid=267713');

    expect(isPcbetaUserSpaceUri(staticProfile), isTrue);
    expect(pcbetaUserIdFromUri(staticProfile), '267713');
    expect(isPcbetaUserSpaceUri(queryProfile), isTrue);
    expect(pcbetaUserIdFromUri(queryProfile), '267713');
    expect(isPcbetaUserSpaceUri(shortProfile), isTrue);
    expect(pcbetaUserIdFromUri(shortProfile), '267713');
    expect(isPcbetaUserSpaceUri(settings), isFalse);
  });
}
