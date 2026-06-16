import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pcbeta_native/models/forum_board.dart';
import 'package:pcbeta_native/screens/board_screen.dart';
import 'package:pcbeta_native/services/forum_client.dart';
import 'package:pcbeta_native/services/forum_repository.dart';

void main() {
  testWidgets('renders announcement threads as a board banner only',
      (tester) async {
    final repository = ForumRepository(
      ForumClient(
        httpClient: MockClient((request) async {
          return http.Response(
            '''
            <html>
              <body>
                <h1 class="xs2"><a href="https://bbs.pcbeta.com/forum-win11-1.html">Windows 11 论坛</a></h1>
                <table>
                  <tbody id="stickthread_1">
                    <tr>
                      <th>
                        <em>[<a href="forum.php?mod=forumdisplay&amp;filter=typeid">公告</a>]</em>
                        <a class="xst" href="viewthread-1-1-1.html">Important notice</a>
                        <p class="ei">
                          <a href="https://i.pcbeta.com/space-uid-1.html">admin</a>
                          <span class="pipe">•</span><span>2026-06-16</span>
                        </p>
                      </th>
                    </tr>
                  </tbody>
                  <tbody id="normalthread_2">
                    <tr>
                      <th>
                        <a class="xst" href="viewthread-2-1-1.html">Normal topic</a>
                        <p class="ei">
                          <a href="https://i.pcbeta.com/space-uid-2.html">tester</a>
                          <span class="pipe">•</span><span>2026-06-16</span>
                        </p>
                      </th>
                    </tr>
                  </tbody>
                </table>
              </body>
            </html>
            ''',
            200,
            headers: {'content-type': 'text/html; charset=utf-8'},
          );
        }),
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: BoardScreen(
          repository: repository,
          board: const ForumBoard(
            name: 'Windows 11 论坛',
            url: 'https://bbs.pcbeta.com/forum-win11-1.html',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('板块公告'), findsOneWidget);
    expect(find.text('Important notice'), findsOneWidget);
    expect(find.text('Normal topic'), findsOneWidget);
  });
}
