import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pcbeta_native/core/constants.dart';
import 'package:pcbeta_native/main.dart';
import 'package:pcbeta_native/services/forum_client.dart';
import 'package:pcbeta_native/services/forum_repository.dart';

void main() {
  testWidgets('app starts on the board list', (WidgetTester tester) async {
    final repository = ForumRepository(
      ForumClient(
        httpClient: MockClient((request) async {
          if (request.url == Uri.parse(PcbetaUrls.siteHome)) {
            return http.Response(
              '<html><body>guest</body></html>',
              200,
              headers: {'content-type': 'text/html; charset=utf-8'},
            );
          }
          return http.Response(
            '''
            <div id="fg_1">
              <div class="bm_h"><h2><a href="forum.php?gid=1">测试分区</a></h2></div>
              <div id="category_1">
                <table><tr><td class="fl_g">
                  <dl><dt><a href="forum-test-1.html">测试板块</a></dt></dl>
                </td></tr></table>
              </div>
            </div>
            ''',
            200,
            headers: {'content-type': 'text/html; charset=utf-8'},
          );
        }),
      ),
    );

    await tester.pumpWidget(PcbetaApp(repository: repository));
    await tester.pumpAndSettle();

    expect(find.text('远景论坛'), findsWidgets);
    expect(find.text('论坛首页 · 分区浏览'), findsOneWidget);
  });
}
