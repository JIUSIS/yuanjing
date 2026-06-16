import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pcbeta_native/core/constants.dart';
import 'package:pcbeta_native/services/forum_client.dart';
import 'package:pcbeta_native/services/forum_repository.dart';

void main() {
  test('fetchBoard requests the desktop forum template', () async {
    final repository = ForumRepository(
      ForumClient(
        httpClient: MockClient((request) async {
          expect(request.headers['User-Agent'], PcbetaUrls.desktopUserAgent);
          return http.Response(
            '''
            <html>
              <head><title>Windows 11 Forum</title></head>
              <body>
                <tbody id="normalthread_1">
                  <tr><th><a class="xst" href="viewthread-1-1-1.html">Hello thread</a></th></tr>
                </tbody>
              </body>
            </html>
            ''',
            200,
            headers: {'content-type': 'text/html; charset=utf-8'},
          );
        }),
      ),
    );

    final page = await repository.fetchBoard(
      'https://bbs.pcbeta.com/forum-win11-1.html',
    );

    expect(page.threads.single.title, 'Hello thread');
  });

  test('fetchThread requests the desktop forum template', () async {
    final repository = ForumRepository(
      ForumClient(
        httpClient: MockClient((request) async {
          expect(request.headers['User-Agent'], PcbetaUrls.desktopUserAgent);
          return http.Response(
            '''
            <html>
              <body>
                <span id="thread_subject">Hello detail</span>
                <div id="post_1">
                  <a id="postnum1">1#</a>
                  <div class="authi">
                    <a class="xw1" href="https://i.pcbeta.com/space-uid-1.html">tester</a>
                    <em id="authorposton1">posted 2026-06-15 10:00</em>
                  </div>
                  <table><tr><td class="t_f" id="postmessage_1">Body text</td></tr></table>
                </div>
              </body>
            </html>
            ''',
            200,
            headers: {'content-type': 'text/html; charset=utf-8'},
          );
        }),
      ),
    );

    final detail = await repository.fetchThread(
      'https://bbs.pcbeta.com/viewthread-1-1-1.html',
    );

    expect(detail.title, 'Hello detail');
    expect(detail.posts.single.html, contains('Body text'));
  });

  test('fetchDiscoverPage builds account shortcuts from the mobile profile',
      () async {
    final repository = ForumRepository(
      ForumClient(
        httpClient: MockClient((request) async {
          if (request.url == Uri.parse(PcbetaUrls.siteHome)) {
            expect(request.headers['User-Agent'], PcbetaUrls.desktopUserAgent);
            return http.Response(
              '''
              <div id="um"><div class="usernav">
                <strong><a href="https://i.pcbeta.com/space-uid-4818514.html">tester</a></strong>
              </div></div>
              ''',
              200,
              headers: {'content-type': 'text/html; charset=utf-8'},
            );
          }

          if (request.url ==
              Uri.parse(
                'https://i.pcbeta.com/home.php?mod=space&uid=4818514&do=profile&mycenter=1',
              )) {
            expect(request.headers['User-Agent'], PcbetaUrls.defaultUserAgent);
            return http.Response(
              '''
              <html>
                <body>
                  <div class="userinfo">
                    <h2 class="name">伊拾柒</h2>
                    <div class="user_box">
                      <ul>
                        <li><span>70</span>积分</li>
                        <li><span>398</span>PB币</li>
                      </ul>
                    </div>
                    <div class="myinfo_list_ico">
                      <ul>
                        <li><a href="home.php?mod=space&amp;uid=4818514&amp;do=thread&amp;view=me">我的主题</a></li>
                        <li><a href="home.php?mod=space&amp;uid=4818514&amp;do=favorite&amp;view=me&amp;type=thread">我的收藏</a></li>
                        <li><a href="home.php?mod=space&amp;do=pm">消息提醒</a></li>
                      </ul>
                    </div>
                    <div class="myinfo_list">
                      <ul>
                        <li>用户组<span>PCBETA Milestone</span></li>
                      </ul>
                    </div>
                  </div>
                </body>
              </html>
              ''',
              200,
              headers: {'content-type': 'text/html; charset=utf-8'},
            );
          }

          if (request.url ==
              Uri.parse(
                'https://i.pcbeta.com/home.php?mod=spacecp&ac=profile',
              )) {
            expect(request.headers['User-Agent'], PcbetaUrls.desktopUserAgent);
            return http.Response('<table></table>', 200);
          }

          if (request.url ==
              Uri.parse(
                'https://i.pcbeta.com/home.php?mod=spacecp&ac=credit',
              )) {
            expect(request.headers['User-Agent'], PcbetaUrls.desktopUserAgent);
            return http.Response('<ul></ul>', 200);
          }

          if (request.url ==
              Uri.parse(
                'https://i.pcbeta.com/home.php?mod=spacecp&ac=usergroup',
              )) {
            expect(request.headers['User-Agent'], PcbetaUrls.desktopUserAgent);
            return http.Response('<div></div>', 200);
          }

          fail('Unexpected request: ${request.method} ${request.url}');
        }),
      ),
    );

    final page = await repository.fetchDiscoverPage();

    expect(page.title, '发现');
    expect(
      page.items.map((item) => item.title),
      ['我的主题', '我的收藏', '任务'],
    );
    expect(repository.session?.username, '伊拾柒');
  });

  test('fetchDiscoverPage requires login', () async {
    final repository = ForumRepository(
      ForumClient(
        httpClient: MockClient((request) async {
          return http.Response(
            '''
            <html>
              <body>
                <div id="um"><div class="usernav">
                  <a href="member.php?mod=logging&amp;action=login">登录</a>
                </div></div>
              </body>
            </html>
            ''',
            200,
            headers: {'content-type': 'text/html; charset=utf-8'},
          );
        }),
      ),
    );

    expect(
      repository.fetchDiscoverPage,
      throwsA(isA<ForumAuthException>()),
    );
  });

  test('submitReply posts the captured fast reply form', () async {
    final threadUrl = Uri.parse('https://bbs.pcbeta.com/viewthread-2-1-1.html');
    final actionUrl = Uri.parse(
      'https://bbs.pcbeta.com/forum.php?mod=post&action=reply&fid=1&tid=2&replysubmit=yes&inajax=1',
    );

    final repository = ForumRepository(
      ForumClient(
        httpClient: MockClient((request) async {
          expect(request.headers['User-Agent'], PcbetaUrls.desktopUserAgent);

          if (request.method == 'GET' &&
              request.url == Uri.parse(PcbetaUrls.siteHome)) {
            return http.Response(
              '''
              <div id="um"><div class="usernav">
                <strong><a href="https://i.pcbeta.com/space-uid-10000.html">tester</a></strong>
              </div></div>
              ''',
              200,
              headers: {'content-type': 'text/html; charset=utf-8'},
            );
          }

          if (request.method == 'GET' && request.url == threadUrl) {
            return http.Response(
              '''
              <form id="fastpostform"
                action="forum.php?mod=post&amp;action=reply&amp;fid=1&amp;tid=2&amp;replysubmit=yes">
                <input type="hidden" name="formhash" value="abc123" />
                <input type="hidden" name="posttime" value="123456" />
                <input type="hidden" name="usesig" value="1" />
                <input type="text" name="subject" value="  " />
                <textarea name="message"></textarea>
                <button name="replysubmit" value="yes">Reply</button>
              </form>
              ''',
              200,
              headers: {'content-type': 'text/html; charset=utf-8'},
            );
          }

          if (request.method == 'POST' && request.url == actionUrl) {
            expect(request.headers['Referer'], threadUrl.toString());
            expect(request.bodyFields['formhash'], 'abc123');
            expect(request.bodyFields['posttime'], '123456');
            expect(request.bodyFields['usesig'], '1');
            expect(request.bodyFields['subject'], '  ');
            expect(request.bodyFields['replysubmit'], 'yes');
            expect(request.bodyFields['message'], 'Native reply body');
            return http.Response(
              '<script>succeedhandle_fastpost("ok", "posted");</script>',
              200,
              headers: {'content-type': 'text/html; charset=utf-8'},
            );
          }

          fail('Unexpected request: ${request.method} ${request.url}');
        }),
      ),
    );

    final result = await repository.submitReply(
      threadUrl: threadUrl.toString(),
      message: 'Native reply body',
    );

    expect(result.success, isTrue);
  });

  test('submitReply fetches the popup reply form when fast reply is absent',
      () async {
    final threadUrl =
        Uri.parse('https://bbs.pcbeta.com/viewthread-1040228-1-1.html');
    final actionUrl = Uri.parse(
      'https://bbs.pcbeta.com/forum.php?mod=post&action=reply&fid=509&tid=1040228&replysubmit=yes&inajax=1',
    );

    var sawPopupFormGet = false;
    final repository = ForumRepository(
      ForumClient(
        httpClient: MockClient((request) async {
          expect(request.headers['User-Agent'], PcbetaUrls.desktopUserAgent);

          if (request.method == 'GET' &&
              request.url == Uri.parse(PcbetaUrls.siteHome)) {
            return http.Response(
              '''
              <div id="um"><div class="usernav">
                <strong><a href="https://i.pcbeta.com/space-uid-10000.html">tester</a></strong>
              </div></div>
              ''',
              200,
              headers: {'content-type': 'text/html; charset=utf-8'},
            );
          }

          if (request.method == 'GET' && request.url == threadUrl) {
            return http.Response(
              '''
              <html><body>
                <a id="post_reply" href="javascript:;"
                  onclick="showWindow('reply', 'forum.php?mod=post&amp;action=reply&amp;fid=509&amp;tid=1040228')">回复</a>
              </body></html>
              ''',
              200,
              headers: {'content-type': 'text/html; charset=utf-8'},
            );
          }

          if (request.method == 'GET' &&
              request.url.host == 'bbs.pcbeta.com' &&
              request.url.queryParameters['mod'] == 'post' &&
              request.url.queryParameters['action'] == 'reply' &&
              request.url.queryParameters['fid'] == '509' &&
              request.url.queryParameters['tid'] == '1040228') {
            sawPopupFormGet = true;
            expect(request.headers['Referer'], threadUrl.toString());
            expect(request.url.queryParameters['infloat'], 'yes');
            expect(request.url.queryParameters['handlekey'], 'reply');
            expect(request.url.queryParameters['inajax'], '1');
            return http.Response(
              '''
              <?xml version="1.0" encoding="utf-8"?>
              <root><![CDATA[
                <form id="postform" method="post"
                  action="forum.php?mod=post&amp;action=reply&amp;fid=509&amp;tid=1040228&amp;replysubmit=yes">
                  <input type="hidden" name="formhash" value="replyhash" />
                  <input type="hidden" name="posttime" value="1718520000" />
                  <input type="text" name="subject" value="  " />
                  <textarea name="message"></textarea>
                  <button name="replysubmit" value="yes">Reply</button>
                </form>
              ]]></root>
              ''',
              200,
              headers: {'content-type': 'text/xml; charset=utf-8'},
            );
          }

          if (request.method == 'POST' && request.url == actionUrl) {
            expect(sawPopupFormGet, isTrue);
            expect(request.headers['Referer'], threadUrl.toString());
            expect(request.bodyFields['formhash'], 'replyhash');
            expect(request.bodyFields['posttime'], '1718520000');
            expect(request.bodyFields['subject'], '  ');
            expect(request.bodyFields['replysubmit'], 'yes');
            expect(request.bodyFields['message'], 'Popup reply body');
            return http.Response(
              '<script>succeedhandle_post("ok", "posted");</script>',
              200,
              headers: {'content-type': 'text/html; charset=utf-8'},
            );
          }

          fail('Unexpected request: ${request.method} ${request.url}');
        }),
      ),
    );

    final result = await repository.submitReply(
      threadUrl: threadUrl.toString(),
      message: 'Popup reply body',
    );

    expect(result.success, isTrue);
    expect(sawPopupFormGet, isTrue);
  });

  test('submitThread prepares and posts the captured new thread form',
      () async {
    final boardUrl = Uri.parse('https://bbs.pcbeta.com/forum-win11-1.html');
    final formUrl = Uri.parse(
      'https://bbs.pcbeta.com/forum.php?mod=post&action=newthread&fid=563',
    );
    final actionUrl = Uri.parse(
      'https://bbs.pcbeta.com/forum.php?mod=post&action=newthread&fid=563&topicsubmit=yes&inajax=1',
    );

    final repository = ForumRepository(
      ForumClient(
        httpClient: MockClient((request) async {
          expect(request.headers['User-Agent'], PcbetaUrls.desktopUserAgent);

          if (request.method == 'GET' &&
              request.url == Uri.parse(PcbetaUrls.siteHome)) {
            return http.Response(
              '''
              <div id="um"><div class="usernav">
                <strong><a href="https://i.pcbeta.com/space-uid-10000.html">tester</a></strong>
              </div></div>
              ''',
              200,
              headers: {'content-type': 'text/html; charset=utf-8'},
            );
          }

          if (request.method == 'GET' && request.url == boardUrl) {
            return http.Response(
              '''
              <a id="newspecial"
                href="forum.php?mod=post&amp;action=newthread&amp;fid=563">发新帖</a>
              ''',
              200,
              headers: {'content-type': 'text/html; charset=utf-8'},
            );
          }

          if (request.method == 'GET' && request.url == formUrl) {
            expect(request.headers['Referer'], boardUrl.toString());
            return http.Response(
              '''
              <form id="postform"
                action="forum.php?mod=post&amp;action=newthread&amp;fid=563&amp;topicsubmit=yes">
                <input type="hidden" name="formhash" value="abc123" />
                <input type="hidden" name="posttime" value="123456" />
                <input type="hidden" name="wysiwyg" value="1" />
                <select name="typeid">
                  <option value="0">选择分类</option>
                  <option value="1403" selected>公告</option>
                </select>
                <input type="text" name="subject" value="" />
                <textarea name="message"></textarea>
                <button name="topicsubmit" value="yes">发表帖子</button>
              </form>
              ''',
              200,
              headers: {'content-type': 'text/html; charset=utf-8'},
            );
          }

          if (request.method == 'POST' && request.url == actionUrl) {
            expect(request.headers['Referer'], formUrl.toString());
            expect(request.bodyFields['formhash'], 'abc123');
            expect(request.bodyFields['posttime'], '123456');
            expect(request.bodyFields['wysiwyg'], '1');
            expect(request.bodyFields['typeid'], '1403');
            expect(request.bodyFields['topicsubmit'], 'yes');
            expect(request.bodyFields['subject'], 'Native thread title');
            expect(request.bodyFields['message'], 'Native thread body');
            return http.Response(
              '<script>succeedhandle_newthread("ok", "forum.php?mod=viewthread&tid=987");</script>',
              200,
              headers: {'content-type': 'text/html; charset=utf-8'},
            );
          }

          fail('Unexpected request: ${request.method} ${request.url}');
        }),
      ),
    );

    final form = await repository.prepareNewThreadForm(
      boardUrl: boardUrl.toString(),
    );
    expect(form.typeOptions.map((option) => option.value), contains('1403'));

    final result = await repository.submitThread(
      form: form,
      title: 'Native thread title',
      message: 'Native thread body',
      typeId: '1403',
    );

    expect(result.success, isTrue);
    expect(result.threadUrl, contains('tid=987'));
  });
}
