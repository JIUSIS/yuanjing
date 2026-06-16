import 'package:flutter_test/flutter_test.dart';
import 'package:pcbeta_native/models/auth_session.dart';
import 'package:pcbeta_native/models/profile_edit.dart';
import 'package:pcbeta_native/services/discuz_parser.dart';

void main() {
  test('parses login form and logged-in session', () {
    final parser = DiscuzParser();
    final form = parser.parseLoginForm(
      '''
      <form method="post" id="loginform_LPaCr"
        action="member.php?mod=logging&amp;action=login&amp;loginsubmit=yes&amp;loginhash=LPaCr">
        <input type="hidden" name="formhash" value="0fa27a0d" />
        <input type="hidden" name="referer" value="https://www.pcbeta.com/" />
      </form>
      ''',
      'https://www.pcbeta.com/member.php?mod=logging&action=login',
    );

    expect(
      form.actionUrl,
      'https://www.pcbeta.com/member.php?mod=logging&action=login&loginsubmit=yes&loginhash=LPaCr&inajax=1',
    );
    expect(form.formHash, '0fa27a0d');
    expect(form.loginHash, 'LPaCr');

    final session = parser.parseAuthSession(
      '''
      <div id="um"><div class="usernav">
        <strong><a href="https://i.pcbeta.com/space-uid-10000.html" title="访问我的空间">测试用户</a></strong>
        <a href="member.php?mod=logging&amp;action=logout&amp;formhash=f2e2c10d">退出</a>
      </div></div>
      ''',
      'https://www.pcbeta.com/',
    );

    expect(session?.username, '测试用户');
    expect(session?.logoutUrl, contains('action=logout'));
  });

  test('parses logged-in home header from captured desktop shape', () {
    final parser = DiscuzParser();
    final session = parser.parseAuthSession(
      '''
      <div id="um">
        <div class="usernav">
          <strong><a href="https://i.pcbeta.com/space-uid-10000.html" target="_blank" title="访问我的空间">测试用户</a></strong>
          <span class="pipe">|</span><a href="https://i.pcbeta.com/home.php?mod=spacecp">设置</a>
          <span class="pipe">|</span><a href="member.php?mod=logging&amp;action=logout&amp;formhash=f2e2c10d">退出</a>
        </div>
      </div>
      ''',
      'https://www.pcbeta.com/',
    );

    expect(session?.username, '测试用户');
    expect(
      session?.profileUrl,
      'https://i.pcbeta.com/space-uid-10000.html',
    );
    expect(
      session?.logoutUrl,
      'https://www.pcbeta.com/member.php?mod=logging&action=logout&formhash=f2e2c10d',
    );
  });

  test('parses mobile login form', () {
    final parser = DiscuzParser();
    final form = parser.parseLoginForm(
      '''
      <form id="loginform" method="post"
        action="member.php?mod=logging&amp;action=login&amp;loginsubmit=yes&amp;loginhash=LTdax&amp;mobile=2">
        <input type="hidden" name="formhash" id="formhash" value="5b47301d" />
        <input type="hidden" name="referer" id="referer" value="https://www.pcbeta.com/./" />
        <input type="hidden" name="fastloginfield" value="username" />
        <input type="hidden" name="cookietime" value="2592000" />
        <input type="text" name="username" />
        <input type="password" name="password" />
        <select id="questionid_LTdax" name="questionid"></select>
        <input type="text" name="answer" id="answer_LTdax" />
        <button value="true" name="submit" type="submit">Login</button>
      </form>
      ''',
      'https://www.pcbeta.com/member.php?mod=logging&action=login',
    );

    expect(
      form.actionUrl,
      'https://www.pcbeta.com/member.php?mod=logging&action=login&loginsubmit=yes&loginhash=LTdax&mobile=2&inajax=1',
    );
    expect(form.formHash, '5b47301d');
    expect(form.loginHash, 'LTdax');
    expect(form.formFields['fastloginfield'], 'username');
    expect(form.formFields['submit'], 'true');
  });

  test('parses account overview pages', () {
    final parser = DiscuzParser();
    final overview = parser.parseAccountOverview(
      session: const AuthSession(username: '测试用户'),
      profileHtml: '''
      <table>
        <tr><th>用户名</th><td>测试用户</td></tr>
        <tr><th>性别</th><td>保密</td></tr>
        <tr><th>居住地</th><td>火星</td></tr>
      </table>
      ''',
      creditHtml: '''
      <ul>
        <li><em>PB币:</em> 100</li>
        <li><em>威望:</em> 2</li>
        <li><em>贡献:</em> 3</li>
        <li><em>技术:</em> 4</li>
        <li><em>活跃:</em> 5</li>
        <li><em>积分:</em> 70</li>
      </ul>
      ''',
      groupHtml: '''
      <div>我的主用户组 - PCBETA Milestone</div>
      <p>积分: 70</p>
      <p>您升级到此用户组还需积分 130</p>
      ''',
    );

    expect(overview.profileFields.map((field) => field.label), contains('性别'));
    expect(overview.credits.map((field) => field.label), contains('PB币'));
    expect(overview.groupName, 'PCBETA Milestone');
    expect(overview.groupProgress, contains('130'));
    expect(overview.shortcuts, hasLength(6));
  });

  test('parses mobile account center as the primary account overview', () {
    final parser = DiscuzParser();
    final overview = parser.parseAccountOverview(
      session: const AuthSession(
        username: '旧用户名',
        profileUrl: 'https://i.pcbeta.com/space-uid-4818514.html',
      ),
      profileHtml: '',
      creditHtml: '',
      groupHtml: '',
      centerHtml: '''
      <html>
        <body>
          <div class="userinfo">
            <h2 class="name">伊拾柒</h2>
            <div class="user_box cl">
              <ul>
                <li><span>70</span>积分</li>
                <li><span>398 </span>PB币</li>
                <li><span>0 </span>威望</li>
                <li><span>194 </span>活跃</li>
              </ul>
            </div>
            <div class="myinfo_list_ico cl">
              <ul>
                <li><a href="home.php?mod=space&amp;uid=4818514&amp;do=thread&amp;view=me">我的主题</a></li>
                <li><a href="home.php?mod=space&amp;uid=4818514&amp;do=blog&amp;view=me">我的日志</a></li>
                <li><a href="home.php?mod=space&amp;uid=4818514&amp;do=favorite&amp;view=me&amp;type=thread">我的收藏</a></li>
              </ul>
            </div>
            <div class="myinfo_list cl">
              <ul>
                <li><b>个人资料</b><span><a href="home.php?mod=spacecp">设置</a></span></li>
                <li>UID<span>4818514</span></li>
                <li>用户组<span><font color="#55D3C3">PCBETA Milestone</font></span></li>
                <li>性别<span>男</span></li>
                <li>居住地<span>中国 重庆市</span></li>
              </ul>
            </div>
          </div>
        </body>
      </html>
      ''',
      centerUrl:
          'https://i.pcbeta.com/home.php?mod=space&uid=4818514&do=profile&mycenter=1',
    );

    expect(overview.session.username, '伊拾柒');
    expect(overview.groupName, 'PCBETA Milestone');
    expect(overview.credits.map((field) => field.label), contains('PB币'));
    expect(
      overview.profileFields
          .where((field) => field.label == 'UID')
          .single
          .value,
      '4818514',
    );
    expect(
      overview.shortcuts.map((shortcut) => shortcut.title).take(3),
      ['我的主题', '我的日志', '我的收藏'],
    );
  });

  test('parses profile edit form fields and defaults', () {
    final parser = DiscuzParser();
    final form = parser.parseProfileEditForm(
      '''
      <form id="profileform" method="post"
        action="home.php?mod=spacecp&amp;ac=profile&amp;op=base">
        <input type="hidden" name="formhash" value="abc123" />
        <table>
          <tr id="tr_gender">
            <th>性别</th>
            <td>
              <select name="gender">
                <option value="0">保密</option>
                <option value="1" selected>男</option>
                <option value="2">女</option>
              </select>
            </td>
          </tr>
          <tr id="tr_realname">
            <th>真实姓名</th>
            <td><input type="text" name="realname" value="测试" /></td>
          </tr>
          <tr id="tr_residecity">
            <th>居住地</th>
            <td><input type="text" name="residecity" value="重庆" /></td>
          </tr>
        </table>
        <input type="hidden" name="profilesubmit" value="true" />
        <button type="submit" name="profilesubmitbtn" value="true">保存</button>
      </form>
      ''',
      'https://i.pcbeta.com/home.php?mod=spacecp&ac=profile',
    );

    expect(
      form.actionUrl,
      'https://i.pcbeta.com/home.php?mod=spacecp&ac=profile&op=base',
    );
    expect(form.formFields['formhash'], 'abc123');
    expect(form.formFields['profilesubmit'], 'true');
    expect(form.fields.map((field) => field.name), ['gender', 'realname']);

    final gender = form.fields.first;
    expect(gender.type, ProfileEditFieldType.select);
    expect(gender.value, '1');
    expect(gender.options.map((option) => option.label), ['保密', '男', '女']);

    final realname = form.fields.last;
    expect(realname.type, ProfileEditFieldType.text);
    expect(realname.value, '测试');
  });

  test('parses generic account page items', () {
    final parser = DiscuzParser();
    final page = parser.parseAccountPage(
      '''
      <html>
        <head><title>任务 - 远景论坛</title></head>
        <body>
          <div id="ct"><div class="mn">
            <ul>
              <li><a href="home.php?mod=task&amp;do=view&amp;id=435">每日打卡</a><span>可申请</span></li>
              <li><a href="home.php?mod=space&amp;do=notice&amp;view=mypost">帖子提醒</a></li>
            </ul>
            <table>
              <tr><th>PB币</th><td>+1</td><td>2026-06-15</td></tr>
            </table>
          </div></div>
        </body>
      </html>
      ''',
      'https://i.pcbeta.com/home.php?mod=task',
    );

    expect(page.title, '任务');
    expect(page.items.map((item) => item.title), contains('每日打卡'));
    expect(page.items.first.url, contains('do=view'));
  });

  test('parses info center notice categories and items', () {
    final parser = DiscuzParser();
    final page = parser.parseInfoPage(
      '''
      <html>
        <head><title>提醒 - 远景论坛</title></head>
        <body>
          <div id="ct">
            <div class="appl">
              <div class="tbn">
                <ul>
                  <li><a href="home.php?mod=space&amp;do=pm">消息</a></li>
                  <li><a href="home.php?mod=space&amp;do=notice">全部提醒</a></li>
                  <li><a href="home.php?mod=space&amp;do=notice&amp;view=mypost">我的帖子</a></li>
                  <li><a href="home.php?mod=space&amp;do=notice&amp;view=interactive">坛友互动</a></li>
                  <li><a href="home.php?mod=space&amp;do=notice&amp;view=system">系统提醒</a></li>
                  <li><a href="home.php?mod=space&amp;do=notice&amp;view=app">应用提醒</a></li>
                </ul>
              </div>
            </div>
            <div class="mn">
              <h1 class="mt">全部提醒</h1>
              <div class="nts">
                <dl class="cl" notice="18552260" id="notice_18552260">
                  <dd class="m avt mbn">
                    <a href="https://i.pcbeta.com/space-uid-472791.html">
                      <img src="https://uc.pcbeta.com/images/noavatar.svg" />
                    </a>
                  </dd>
                  <dt>
                    <a class="d b" href="home.php?mod=spacecp&amp;ac=common&amp;op=ignore" title="屏蔽">屏蔽</a>
                    <span class="xg1 xw0">2026-5-31 11:31</span>
                  </dt>
                  <dd class="ntc_body">
                    <a href="https://i.pcbeta.com/space-uid-472791.html">hzh-fa</a>
                    回复了您的帖子
                    <a href="https://bbs.pcbeta.com/forum.php?mod=redirect&amp;goto=findpost&amp;ptid=2063639&amp;pid=58082783">专业工作站和专业版有什么区别？</a>
                    <a href="https://bbs.pcbeta.com/forum.php?mod=redirect&amp;goto=findpost&amp;pid=58082783&amp;ptid=2063639" class="lit">查看</a>
                  </dd>
                </dl>
              </div>
            </div>
          </div>
        </body>
      </html>
      ''',
      'https://i.pcbeta.com/home.php?mod=space&do=notice',
    );

    expect(page.title, '全部提醒');
    expect(
      page.categories.map((category) => category.id),
      ['pm', 'all', 'mypost', 'interactive', 'system', 'app'],
    );
    expect(page.items, hasLength(1));

    final item = page.items.single;
    expect(item.id, '18552260');
    expect(item.time, '2026-5-31 11:31');
    expect(item.actor, 'hzh-fa');
    expect(item.summary, '回复了您的帖子');
    expect(item.actorUrl, 'https://i.pcbeta.com/space-uid-472791.html');
    expect(item.avatarUrl, 'https://uc.pcbeta.com/images/noavatar.svg');
    expect(item.targetTitle, '专业工作站和专业版有什么区别？');
    expect(item.targetUrl, contains('ptid=2063639'));
    expect(item.viewUrl, contains('pid=58082783'));
    expect(item.iconHint, 'post');
  });

  test('parses private messages as pm conversations', () {
    final parser = DiscuzParser();
    final page = parser.parseInfoPage(
      '''
      <html>
        <body>
          <div id="ct" class="ct2_a wp cl">
            <div class="mn">
              <h1 class="mt">消息</h1>
              <ul class="tb cl">
                <li class="y"><a href="home.php?mod=space&amp;do=pm&amp;subop=setting">短消息设置</a></li>
                <li class="a"><a href="home.php?mod=space&amp;do=pm&amp;filter=privatepm">私人消息</a></li>
                <li><a href="home.php?mod=space&amp;do=pm&amp;filter=announcepm">公共消息</a></li>
                <li class="o"><a href="home.php?mod=spacecp&amp;ac=pm">发送消息</a></li>
              </ul>
              <form id="deletepmform">
                <div class="xld xlda pml mtm mbm">
                  <dl id="pmlist_158419" class="bbda cur1 cl">
                    <dd class="m avt">
                      <div class="newpm_avt" title="有未读消息"></div>
                      <a href="https://i.pcbeta.com/space-uid-4773198.html">
                        <img src="https://uc.pcbeta.com/images/noavatar.svg" />
                      </a>
                    </dd>
                    <dd class="ptm pm_c">
                      <div class="o"><input type="checkbox" name="deletepm_deluid[]" value="4773198" /></div>
                      <a href="https://i.pcbeta.com/space-uid-4773198.html" class="xw1">liendong1977</a>
                      对 <span class="xi2">您</span> 说 :<br />
                      楼主能共享efi 文件么？谢谢 &nbsp; <br />
                      <span class="xg1">2018-4-6 21:50</span> &nbsp;
                      <span class="pm_o y">
                        <div id="pm_o_158419_menu" class="p_pop">
                          <ul>
                            <li><a href="javascript:;">删除</a></li>
                            <li><a href="home.php?mod=spacecp&amp;ac=pm&amp;op=pm_ignore&amp;username=liendong1977">忽略</a></li>
                          </ul>
                        </div>
                        <span class="xg1 z">共 1 条</span>
                        <a href="javascript:;" id="pm_o_158419" class="o">菜单</a>
                        |
                        <a href="home.php?mod=space&amp;do=pm&amp;subop=view&amp;touid=4773198#last" id="pmlist_158419_a">回复</a>
                      </span>
                    </dd>
                  </dl>
                </div>
              </form>
            </div>
            <div class="appl"><div class="tbn">
              <ul>
                <li class="a"><em class="notice_pm"></em><a href="https://i.pcbeta.com/home.php?mod=space&amp;do=pm">消息</a></li>
                <li><em class="notice_all"></em><a href="https://i.pcbeta.com/home.php?mod=space&amp;do=notice">全部提醒</a></li>
                <li><em class="notice_mypost"></em><a href="https://i.pcbeta.com/home.php?mod=space&amp;do=notice&amp;view=mypost">我的帖子</a></li>
                <li><em class="notice_interactive"></em><a href="https://i.pcbeta.com/home.php?mod=space&amp;do=notice&amp;view=interactive">坛友互动</a></li>
                <li><em class="notice_system"></em><a href="https://i.pcbeta.com/home.php?mod=space&amp;do=notice&amp;view=system">系统提醒</a></li>
                <li><em class="notice_app"></em><a href="https://i.pcbeta.com/home.php?mod=space&amp;do=notice&amp;view=app">应用提醒</a></li>
              </ul>
            </div></div>
          </div>
        </body>
      </html>
      ''',
      'https://i.pcbeta.com/home.php?mod=space&do=pm',
    );

    expect(page.title, '消息');
    expect(
      page.categories.map((category) => category.id),
      ['pm', 'all', 'mypost', 'interactive', 'system', 'app'],
    );
    expect(page.items, hasLength(1));

    final item = page.items.single;
    expect(item.id, '158419');
    expect(item.time, '2018-4-6 21:50');
    expect(item.actor, 'liendong1977');
    expect(item.actorUrl, 'https://i.pcbeta.com/space-uid-4773198.html');
    expect(item.avatarUrl, 'https://uc.pcbeta.com/images/noavatar.svg');
    expect(item.summary, '楼主能共享efi 文件么？谢谢');
    expect(item.viewUrl, contains('subop=view'));
    expect(item.viewUrl, contains('touid=4773198'));
    expect(item.summary, isNot(contains('删除')));
    expect(item.summary, isNot(contains('忽略')));
    expect(item.summary, isNot(contains('菜单')));
    expect(item.iconHint, 'pm');
  });

  test('parses private message conversation detail and reply form', () {
    final parser = DiscuzParser();
    final thread = parser.parsePrivateMessageThread(
      '''
      <html>
        <body>
          <div id="ct">
            <div class="mn">
              <ul class="tb cl">
                <li class="a"><a href="home.php?mod=space&amp;do=pm&amp;filter=privatepm">私人消息</a></li>
                <li><a href="home.php?mod=space&amp;do=pm&amp;filter=announcepm">公共消息</a></li>
                <li class="o"><a href="home.php?mod=spacecp&amp;ac=pm">发送消息</a></li>
              </ul>
              <div class="tbmu pml pm_op_r cl">
                <div class="xw1">
                  共有 <span id="membernum" class="xi1">1</span> 条与
                  <a href="https://i.pcbeta.com/space-uid-4773198.html">liendong1977</a>
                  的交谈记录
                </div>
              </div>
              <div id="pm_ul" class="xld xlda mbm pml">
                <dl id="pmlist_416787" class="bbda cl">
                  <dd class="y mtm pm_o"><a href="javascript:;">删除</a></dd>
                  <dd class="m avt" id="bottom">
                    <a href="https://i.pcbeta.com/space-uid-4773198.html">
                      <img src="https://uc.pcbeta.com/images/noavatar.svg" />
                    </a>
                  </dd>
                  <dd class="ptm">
                    <a href="https://i.pcbeta.com/space-uid-4773198.html" class="xw1">liendong1977</a><br />
                    楼主能共享efi 文件么？谢谢<br />
                    <span class="xg1">2018-4-6 21:50</span>
                  </dd>
                </dl>
              </div>
              <form id="pmform" method="post"
                action="home.php?mod=spacecp&amp;ac=pm&amp;op=send&amp;pmid=416787&amp;daterange=0&amp;handlekey=pmsend&amp;pmsubmit=yes">
                <textarea name="message" id="replymessage"></textarea>
                <button name="pmsubmit" value="true">发送</button>
                <input type="hidden" name="formhash" value="f2e2c10d" />
                <input type="hidden" name="topmuid" value="4773198" />
              </form>
            </div>
          </div>
        </body>
      </html>
      ''',
      'https://i.pcbeta.com/home.php?mod=space&do=pm&subop=view&touid=4773198',
    );

    expect(thread.title, '与 liendong1977 的私信');
    expect(thread.participantName, 'liendong1977');
    expect(
        thread.participantUrl, 'https://i.pcbeta.com/space-uid-4773198.html');
    expect(thread.messageCount, 1);
    expect(thread.messages, hasLength(1));

    final message = thread.messages.single;
    expect(message.id, '416787');
    expect(message.author, 'liendong1977');
    expect(message.authorUrl, 'https://i.pcbeta.com/space-uid-4773198.html');
    expect(message.avatarUrl, 'https://uc.pcbeta.com/images/noavatar.svg');
    expect(message.time, '2018-4-6 21:50');
    expect(message.html, contains('楼主能共享efi 文件么？谢谢'));
    expect(message.html, isNot(contains('删除')));
    expect(message.html, isNot(contains('2018-4-6 21:50')));

    expect(thread.replyForm, isNotNull);
    expect(thread.replyForm!.actionUrl, contains('ac=pm'));
    expect(thread.replyForm!.actionUrl, contains('op=send'));
    expect(thread.replyForm!.formFields['formhash'], 'f2e2c10d');
    expect(thread.replyForm!.formFields['topmuid'], '4773198');
    expect(thread.replyForm!.formFields, isNot(contains('message')));
  });

  test('parses private message compose form', () {
    final parser = DiscuzParser();
    final form = parser.parsePrivateMessageComposeForm(
      '''
      <html>
        <body>
          <h1 class="mt">发送消息</h1>
          <form id="pmform_0" method="post"
            action="home.php?mod=spacecp&amp;ac=pm&amp;op=send&amp;touid=0&amp;pmid=0">
            <input type="hidden" name="referer" value="https://i.pcbeta.com/home.php?mod=space&amp;do=pm&amp;filter=announcepm" />
            <input type="hidden" name="pmsubmit" value="true" />
            <input type="hidden" name="formhash" value="f2e2c10d" />
            <input type="text" name="username" id="username" />
            <textarea name="message" id="sendmessage"></textarea>
            <button type="submit" name="pmsubmit_btn" value="true">发送</button>
          </form>
        </body>
      </html>
      ''',
      'https://i.pcbeta.com/home.php?mod=spacecp&ac=pm',
    );

    expect(form.pageUrl, 'https://i.pcbeta.com/home.php?mod=spacecp&ac=pm');
    expect(form.actionUrl, contains('op=send'));
    expect(form.formFields['formhash'], 'f2e2c10d');
    expect(form.formFields['pmsubmit'], 'true');
    expect(form.formFields, isNot(contains('username')));
    expect(form.formFields, isNot(contains('message')));
  });

  test('parses review notices without treating action links as actors', () {
    final parser = DiscuzParser();
    final page = parser.parseInfoPage(
      '''
      <html>
        <body>
          <div id="ct">
            <div class="mn">
              <div class="nts">
                <dl class="cl" notice="18560000" id="notice_18560000">
                  <dt><span class="xg1 xw0">2026-6-15 17:14</span></dt>
                  <dd class="ntc_body">
                    您发表的回复 已由管理团队 正义羊 审核通过！
                    回复内容： UOS除了政府我想不到谁会用 ...
                    <a href="https://bbs.pcbeta.com/forum.php?mod=redirect&amp;goto=findpost&amp;ptid=2064000&amp;pid=58100000" class="lit">查看 ›</a>
                  </dd>
                </dl>
              </div>
            </div>
          </div>
        </body>
      </html>
      ''',
      'https://i.pcbeta.com/home.php?mod=space&do=notice',
    );

    expect(page.items, hasLength(1));

    final item = page.items.single;
    expect(item.id, '18560000');
    expect(item.time, '2026-6-15 17:14');
    expect(item.actor, isNull);
    expect(item.targetTitle, isNull);
    expect(item.summary, contains('审核通过'));
    expect(item.summary, isNot(contains('查看')));
    expect(item.viewUrl, contains('pid=58100000'));
    expect(item.iconHint, 'review');
  });

  test('parses forum home section row boards', () {
    final parser = DiscuzParser();
    final sections = parser.parseForumHome(
      '''
      <div id="fg_196" class="bm bmw cl">
        <div class="bm_h cl">
          <span class="y">分区版主: <a style="color:#008000">admin</a></span>
          <h2><a href="https://bbs.pcbeta.com/forum.php?gid=196">华为论坛</a></h2>
        </div>
        <div id="category_196" class="bm_c">
          <table class="fl_tb col_0">
            <tr>
              <td class="fl_icn">
                <a href="https://bbs.pcbeta.com/forum-HarmonyOS-1.html">
                  <img src="/data/attachment/common/f0/common_574_icon.svg" alt="华为鸿蒙 - HarmonyOS 论坛" />
                </a>
              </td>
              <td class="fl_ei">
                <dl>
                  <dt><a href="https://bbs.pcbeta.com/forum-HarmonyOS-1.html">华为鸿蒙 - HarmonyOS 论坛</a><em title="今日"> (2)</em></dt>
                  <dd><em>主题: 437</em>, <em>帖数: <span title="10537">1万</span></em></dd>
                  <dd><a href="forum.php?mod=redirect&amp;tid=1&amp;goto=lastpost#lastpost">想弄个手机鸿蒙系统玩玩，请问还 ...</a><cite>2026-6-15 10:24 <a>智简</a></cite></dd>
                </dl>
              </td>
              <td class="fl_n">
                <h2><a href="https://bbs.pcbeta.com/forum-HarmonyOS-1.html" style="color:#c00000">华为鸿蒙 - HarmonyOS 论坛</a><em title="今日"> (2)</em></h2>
                <p class="xg2">这里汇聚了鸿蒙系统交流。</p>
                <p>版主: <a style="color:#3366ff">admin</a></p>
              </td>
              <td class="fl_i"><span class="xi2">437</span><span class="xg1"> / <span title="10537">1万</span></span></td>
              <td class="fl_by">
                <div><a class="xi2" href="forum.php?mod=redirect&amp;tid=1&amp;goto=lastpost#lastpost">想弄个手机鸿蒙系统玩玩，请问还 ...</a>
                <cite>2026-6-15 10:24 <a style="color:#aa00cc">智简</a></cite></div>
              </td>
            </tr>
          </table>
        </div>
      </div>
      ''',
    );

    expect(sections, hasLength(1));
    expect(sections.single.title, '华为论坛');
    expect(sections.single.moderators, 'admin');
    expect(sections.single.moderatorsColorValue, 0xff008000);
    expect(sections.single.boards, hasLength(1));

    final board = sections.single.boards.single;
    expect(board.name, '华为鸿蒙 - HarmonyOS 论坛');
    expect(board.url, 'https://bbs.pcbeta.com/forum-HarmonyOS-1.html');
    expect(board.description, '这里汇聚了鸿蒙系统交流。');
    expect(board.todayCount, 2);
    expect(board.threadCount, 437);
    expect(board.postCount, 10537);
    expect(board.lastPostTitle, '想弄个手机鸿蒙系统玩玩，请问还 ...');
    expect(board.lastPostAt, '2026-6-15 10:24');
    expect(board.lastPostAuthor, '智简');
    expect(board.nameColorValue, 0xffc00000);
    expect(board.lastPostTitleColorValue, 0xff1f7fc4);
    expect(board.lastPostAuthorColorValue, 0xffaa00cc);
    expect(board.moderatorsColorValue, 0xff3366ff);
    expect(
      board.iconUrl,
      'https://bbs.pcbeta.com/data/attachment/common/f0/common_574_icon.svg',
    );
  });

  test('parses forum home compact grid boards', () {
    final parser = DiscuzParser();
    final sections = parser.parseForumHome(
      '''
      <div id="fg_562" class="bm bmw cl">
        <div class="bm_h cl">
          <h2><a href="forum.php?gid=562">Windows 论坛</a></h2>
        </div>
        <div id="category_562" class="bm_c">
          <table class="fl_tb">
            <tr>
              <td class="fl_g" width="32.9%">
                <div class="fl_icn_g" style="width: 64px;">
                  <a href="https://bbs.pcbeta.com/forum-win11-1.html">
                    <img src="/data/attachment/common/8e/common_563_icon.svg" alt="Windows 11 论坛" />
                  </a>
                </div>
                <dl style="margin-left: 64px;">
                  <dt><a href="https://bbs.pcbeta.com/forum-win11-1.html">Windows 11 论坛</a><em title="今日"> (328)</em></dt>
                  <dd><em>主题: <span title="55322">5万</span></em>, <em>帖数: <span title="1310358">131万</span></em></dd>
                  <dd><a href="forum.php?mod=redirect&amp;tid=2&amp;goto=lastpost#lastpost">最后发表: 2026-6-15 13:19</a></dd>
                </dl>
              </td>
            </tr>
          </table>
        </div>
      </div>
      ''',
    );

    expect(sections, hasLength(1));
    expect(sections.single.title, 'Windows 论坛');

    final board = sections.single.boards.single;
    expect(board.name, 'Windows 11 论坛');
    expect(board.todayCount, 328);
    expect(board.threadCount, 55322);
    expect(board.postCount, 1310358);
    expect(board.lastPostTitle, isNull);
    expect(board.lastPostAt, '2026-6-15 13:19');
    expect(board.lastPostUrl, contains('goto=lastpost'));
  });

  test('parses board thread rows', () {
    final parser = DiscuzParser();
    final page = parser.parseBoardPage(
      '''
      <html>
        <head><title>Windows 11 论坛 - 远景论坛</title></head>
        <body>
          <h1 class="xs2"><a href="https://bbs.pcbeta.com/forum-win11-1.html">Windows 11 论坛</a></h1>
          <table>
            <tbody id="normalthread_2037306">
              <tr>
                <th class="new">
                  <em>[<a href="forum.php?mod=forumdisplay&amp;fid=563&amp;filter=typeid&amp;typeid=1403">公告</a>]</em>
                  <a href="https://bbs.pcbeta.com/viewthread-2037306-1-1.html" class="s xst">近期 windows11 资源汇总</a>
                  <p class="ei">
                    <a href="https://i.pcbeta.com/space-uid-2573430.html">subaobao_ok</a>
                    <span class="pipe">•</span><span>2025-3-27 22:23</span>
                    <span class="pipe">•</span><span>6 / 122304</span>
                  </p>
                </th>
                <td class="num"><a href="viewthread-2037306-1-1.html">6</a><em>122304</em></td>
                <td class="by"><cite><a>kissmewen</a></cite><em><a>2026-7-1 20:24</a></em></td>
              </tr>
            </tbody>
          </table>
          <div class="pg"><a href="https://bbs.pcbeta.com/forum-win11-2.html" class="nxt">下一页</a></div>
        </body>
      </html>
      ''',
      'https://bbs.pcbeta.com/forum-win11-1.html',
    );

    expect(page.board.name, 'Windows 11 论坛');
    expect(page.threads, hasLength(1));
    expect(page.threads.single.id, '2037306');
    expect(page.threads.single.category, '公告');
    expect(page.threads.single.author, 'subaobao_ok');
    expect(page.threads.single.replies, 6);
    expect(page.threads.single.views, 122304);
    expect(page.nextPageUrl, 'https://bbs.pcbeta.com/forum-win11-2.html');
  });

  test('keeps sticky threads before normal threads', () {
    final parser = DiscuzParser();
    final page = parser.parseBoardPage(
      '''
      <html><body><table>
        <tbody id="normalthread_2">
          <tr><th><a href="viewthread-2-1-1.html" class="xst">Normal topic</a></th></tr>
        </tbody>
        <tbody id="stickthread_1">
          <tr><th><a href="viewthread-1-1-1.html" class="xst">Sticky topic</a></th></tr>
        </tbody>
      </table></body></html>
      ''',
      'https://bbs.pcbeta.com/forum-win11-1.html',
    );

    expect(page.threads.map((thread) => thread.title), [
      'Sticky topic',
      'Normal topic',
    ]);
    expect(page.threads.first.isSticky, isTrue);
    expect(page.threads.last.isSticky, isFalse);
  });

  test('separates desktop thread author from last reply author', () {
    final parser = DiscuzParser();
    final page = parser.parseBoardPage(
      '''
      <html><body><table>
        <tbody id="normalthread_88">
          <tr>
            <th>
              <a href="viewthread-88-1-1.html" class="xst">Two by cells</a>
            </th>
            <td class="by">
              <cite><a style="color:#008000">threadAuthor</a></cite>
              <em><span>2026-06-15 09:00</span></em>
            </td>
            <td class="num"><a>9</a><em>800</em></td>
            <td class="by">
              <cite><a style="color:#aa00cc">replyAuthor</a></cite>
              <em><a>2026-06-16 10:00</a></em>
            </td>
          </tr>
        </tbody>
      </table></body></html>
      ''',
      'https://bbs.pcbeta.com/forum-win11-1.html',
    );

    final thread = page.threads.single;
    expect(thread.author, 'threadAuthor');
    expect(thread.createdAt, '2026-06-15 09:00');
    expect(thread.lastAuthor, 'replyAuthor');
    expect(thread.lastReplyAt, '2026-06-16 10:00');
    expect(thread.authorColorValue, 0xff008000);
    expect(thread.lastAuthorColorValue, 0xffaa00cc);
  });

  test('does not treat the single last-reply column as thread author', () {
    final parser = DiscuzParser();
    final page = parser.parseBoardPage(
      '''
      <html><body><table>
        <tbody id="normalthread_89">
          <tr>
            <th>
              <a href="viewthread-89-1-1.html" class="xst">Last only</a>
            </th>
            <td class="num"><a>2</a><em>20</em></td>
            <td class="by">
              <cite><a>lastOnlyUser</a></cite>
              <em><a>2026-06-16 10:00</a></em>
            </td>
          </tr>
        </tbody>
      </table></body></html>
      ''',
      'https://bbs.pcbeta.com/forum-win11-1.html',
    );

    final thread = page.threads.single;
    expect(thread.author, isNull);
    expect(thread.lastAuthor, 'lastOnlyUser');
    expect(thread.lastReplyAt, '2026-06-16 10:00');
  });

  test('parses thread title and username colors from desktop rows', () {
    final parser = DiscuzParser();
    final page = parser.parseBoardPage(
      '''
      <html>
        <body>
          <table>
            <tbody id="normalthread_99">
              <tr>
                <th>
                  <a href="viewthread-99-1-1.html" class="xst">
                    <font color="#ff0000">Important topic</font>
                  </a>
                  <p class="ei">
                    <a href="https://i.pcbeta.com/space-uid-1.html">
                      <font color="#55c3d3">authorName</font>
                    </a>
                    <span class="pipe">|</span><span>2026-06-16</span>
                  </p>
                </th>
                <td class="num"><a>3</a><em>120</em></td>
                <td class="by">
                  <cite><a style="color:#aa00cc">lastName</a></cite>
                  <em><a>2026-06-16 10:00</a></em>
                </td>
              </tr>
            </tbody>
          </table>
        </body>
      </html>
      ''',
      'https://bbs.pcbeta.com/forum-win11-1.html',
    );

    final thread = page.threads.single;
    expect(thread.title, 'Important topic');
    expect(thread.author, 'authorName');
    expect(thread.lastAuthor, 'lastName');
    expect(thread.titleColorValue, 0xffff0000);
    expect(thread.authorColorValue, 0xff55c3d3);
    expect(thread.lastAuthorColorValue, 0xffaa00cc);
  });

  test('parses thread posts', () {
    final parser = DiscuzParser();
    final detail = parser.parseThreadDetail(
      '''
      <html>
        <body>
          <div id="postlist">
            <div class="hm"><span>查看:</span><span>651380</span><span>回复:</span><span>0</span></div>
          </div>
          <span id="thread_subject">论坛管理章程</span>
          <div id="post_28761011">
            <table><tr><td>
              <div class="authi">
                <a class="xi2 an" href="https://i.pcbeta.com/space-uid-317.html">prince-yu317</a>
                <em id="authorposton28761011">发表于 2012-7-26 10:55</em>
              </div>
              <div class="avatar"><img src="https://uc.pcbeta.com/avatar/317.jpg" /></div>
              <a id="postnum28761011" href="forum.php?mod=redirect&amp;goto=findpost&amp;ptid=1079227&amp;pid=28761011">楼主</a>
              <table><tr><td class="t_f" id="postmessage_28761011">
                <div>请仔细阅读以下内容</div>
                <a href="javascript:;" onclick="showWindow()">操作按钮</a>
                <img src="static/image/common/example.png" />
                <div class="sign">这里是签名，不应该进入正文</div>
                <dl class="t_attach">
                  <dt><a href="forum.php?mod=attachment&amp;aid=abc123">chapter.pdf</a></dt>
                  <dd>2 MB, 下载次数 5</dd>
                </dl>
              </td></tr></table>
            </td></tr></table>
          </div>
        </body>
      </html>
      ''',
      'https://bbs.pcbeta.com/viewthread-1079227-1-1.html',
    );

    expect(detail.title, '论坛管理章程');
    expect(detail.posts, hasLength(1));
    expect(detail.posts.single.author, 'prince-yu317');
    expect(detail.posts.single.floor, '楼主');
    expect(detail.posts.single.postedAt, '2012-7-26 10:55');
    expect(
      detail.posts.single.authorProfileUrl,
      'https://i.pcbeta.com/space-uid-317.html',
    );
    expect(detail.posts.single.postUrl, contains('goto=findpost'));
    expect(
        detail.posts.single.avatarUrl, 'https://uc.pcbeta.com/avatar/317.jpg');
    expect(detail.posts.single.attachments, hasLength(1));
    expect(detail.posts.single.attachments.single.title, 'chapter.pdf');
    expect(
        detail.posts.single.attachments.single.url, contains('mod=attachment'));
    expect(detail.posts.single.html, contains('请仔细阅读'));
    expect(
        detail.posts.single.html, contains('static/image/common/example.png'));
    expect(detail.posts.single.html, isNot(contains('javascript:')));
    expect(detail.posts.single.html, isNot(contains('这里是签名')));
    expect(detail.posts.single.html, isNot(contains('chapter.pdf')));
  });

  test('parses permission denied thread notice', () {
    final parser = DiscuzParser();
    final detail = parser.parseThreadDetail(
      '''
      <html>
        <head><title>提示信息 - 远景论坛</title></head>
        <body>
          <div class="f_c altw">
            <div id="messagetext" class="alert_error">
              <p>您需要满足以下条件才能访问这个版块</p>
            </div>
            <div>
              <p><b>访问条件： </b><br />发帖数 &gt; 500 <b>并且</b> 威望 &gt; 10<br />
              <b>您的信息： </b><br />发帖数: 178<br />威望: 0</p>
              <script>document.write('[ 点击这里返回上一页 ]')</script>
            </div>
          </div>
        </body>
      </html>
      ''',
      'https://bbs.pcbeta.com/viewthread-1444851-1-1.html',
    );

    expect(detail.posts, isEmpty);
    expect(detail.accessNotice?.isPermissionDenied, isTrue);
    expect(detail.accessNotice?.title, '您需要满足以下条件才能访问这个版块');
    expect(detail.accessNotice?.message, contains('发帖数 > 500'));
    expect(detail.accessNotice?.message, contains('威望 > 10'));
    expect(detail.accessNotice?.message, contains('发帖数: 178'));
  });

  test('normalizes thread post colors and lazy avatars', () {
    final parser = DiscuzParser();
    final detail = parser.parseThreadDetail(
      '''
      <html>
        <body>
          <span id="thread_subject">Color topic</span>
          <div id="post_99">
            <div class="authi">
              <a class="xi2 an" href="//i.pcbeta.com/space-uid-99.html">
                <font color="#ff0000">colorUser</font>
              </a>
              <em id="authorposton99">Published 2026-06-16</em>
            </div>
            <div class="avatar">
              <img src="/static/image/common/noavatar.svg" data-original="//uc.pcbeta.com/avatar/99.jpg" />
            </div>
            <a id="postnum99" href="forum.php?mod=redirect&amp;goto=findpost&amp;ptid=1&amp;pid=99">1#</a>
            <table><tr><td class="t_f" id="postmessage_99">
              <font color="red" face="Arial" size="4">
                <span class="xi1 fc-red" style="color:#f00" bgcolor="#fff000">Colored text</span>
              </font>
              <span class="xg1" style="background:yellow">Muted text</span>
              <a href="javascript:;" style="color:green">bad link</a>
            </td></tr></table>
          </div>
        </body>
      </html>
      ''',
      'https://bbs.pcbeta.com/viewthread-1-1-1.html',
    );

    final post = detail.posts.single;
    expect(post.author, 'colorUser');
    expect(post.authorColorValue, 0xffff0000);
    expect(post.avatarUrl, 'https://uc.pcbeta.com/avatar/99.jpg');
    expect(post.html, contains('Colored text'));
    expect(post.html, contains('Muted text'));
    expect(post.html, isNot(contains('color=')));
    expect(post.html, isNot(contains('style=')));
    expect(post.html, isNot(contains('class="xi1')));
    expect(post.html, isNot(contains('fc-red')));
    expect(post.html, isNot(contains('face=')));
    expect(post.html, isNot(contains('size=')));
    expect(post.html, isNot(contains('bgcolor=')));
    expect(post.html, isNot(contains('javascript:')));
  });

  test('parses mobile thread posts when desktop message ids are absent', () {
    final parser = DiscuzParser();
    final detail = parser.parseThreadDetail(
      '''
      <html>
        <head><title>Mobile Topic - PCBETA</title></head>
        <body>
          <div class="postlist">
            <div id="post_42" class="post">
              <div class="post_user">
                <a href="home.php?mod=space&amp;uid=7">mobileUser</a>
              </div>
              <span class="postno">
                <a href="forum.php?mod=redirect&amp;goto=findpost&amp;pid=42">2#</a>
              </span>
              <span class="post_time">2026-06-15 15:30</span>
              <div class="post_msg">
                Mobile body
                <img src="static/image/common/example.png" />
              </div>
            </div>
          </div>
        </body>
      </html>
      ''',
      'https://bbs.pcbeta.com/forum.php?mod=viewthread&tid=1',
    );

    expect(detail.title, 'Mobile Topic');
    expect(detail.posts, hasLength(1));
    expect(detail.posts.single.id, '42');
    expect(detail.posts.single.author, 'mobileUser');
    expect(detail.posts.single.floor, '2#');
    expect(detail.posts.single.postedAt, '2026-06-15 15:30');
    expect(detail.posts.single.authorProfileUrl, contains('uid=7'));
    expect(detail.posts.single.postUrl, contains('pid=42'));
    expect(detail.posts.single.html, contains('Mobile body'));
    expect(
      detail.posts.single.html,
      contains('https://bbs.pcbeta.com/static/image/common/example.png'),
    );
  });

  test('parses fast reply form fields', () {
    final parser = DiscuzParser();
    final form = parser.parseReplyForm(
      '''
      <form id="fastpostform"
        action="forum.php?mod=post&amp;action=reply&amp;fid=1&amp;tid=2&amp;extra=page%3D1&amp;replysubmit=yes">
        <input type="hidden" name="formhash" value="abc123" />
        <input type="hidden" name="posttime" value="123456" />
        <input type="hidden" name="usesig" value="1" />
        <input type="text" name="subject" value="  " />
        <textarea name="message"></textarea>
        <button name="replysubmit" value="yes">Reply</button>
      </form>
      ''',
      'https://bbs.pcbeta.com/viewthread-2-1-1.html',
    );

    expect(
      form.actionUrl,
      'https://bbs.pcbeta.com/forum.php?mod=post&action=reply&fid=1&tid=2&extra=page%3D1&replysubmit=yes&inajax=1',
    );
    expect(form.formFields['formhash'], 'abc123');
    expect(form.formFields['posttime'], '123456');
    expect(form.formFields['usesig'], '1');
    expect(form.formFields['subject'], '  ');
    expect(form.formFields['replysubmit'], 'yes');
    expect(form.formFields, isNot(contains('message')));
  });

  test('parses reply form url from the top reply button', () {
    final parser = DiscuzParser();
    final url = parser.parseReplyFormUrl(
      '''
      <a id="post_reply" href="javascript:;"
        onclick="showWindow('reply', 'forum.php?mod=post&amp;action=reply&amp;fid=509&amp;tid=1040228')">回复</a>
      ''',
      'https://bbs.pcbeta.com/viewthread-1040228-1-1.html',
    );

    expect(url, isNotNull);
    final uri = Uri.parse(url!);
    expect(uri.toString(), startsWith('https://bbs.pcbeta.com/forum.php'));
    expect(uri.queryParameters['mod'], 'post');
    expect(uri.queryParameters['action'], 'reply');
    expect(uri.queryParameters['fid'], '509');
    expect(uri.queryParameters['tid'], '1040228');
    expect(uri.queryParameters['infloat'], 'yes');
    expect(uri.queryParameters['handlekey'], 'reply');
    expect(uri.queryParameters['inajax'], '1');
  });

  test('parses cdata reply form payloads from reply windows', () {
    final parser = DiscuzParser();
    final form = parser.parseReplyForm(
      '''
      <?xml version="1.0" encoding="utf-8"?>
      <root><![CDATA[
        <form id="postform" method="post"
          action="forum.php?mod=post&amp;action=reply&amp;fid=509&amp;tid=1040228&amp;replysubmit=yes">
          <input type="hidden" name="formhash" value="replyhash" />
          <input type="hidden" name="posttime" value="1718520000" />
          <textarea name="message"></textarea>
          <button name="replysubmit" value="yes">发表回复</button>
        </form>
      ]]></root>
      ''',
      'https://bbs.pcbeta.com/forum.php?mod=post&action=reply&fid=509&tid=1040228',
    );

    expect(
      form.actionUrl,
      'https://bbs.pcbeta.com/forum.php?mod=post&action=reply&fid=509&tid=1040228&replysubmit=yes&inajax=1',
    );
    expect(form.formFields['formhash'], 'replyhash');
    expect(form.formFields['posttime'], '1718520000');
    expect(form.formFields['replysubmit'], 'yes');
    expect(form.formFields, isNot(contains('message')));
  });

  test('parses poll thread results and vote choices', () {
    final parser = DiscuzParser();
    final resultDetail = parser.parseThreadDetail(
      '''
      <html><body>
        <span id="thread_subject">Poll Topic</span>
        <form id="poll" action="forum.php?mod=misc&amp;action=votepoll&amp;tid=1040228">
          <table>
            <tr>
              <td><label for="option_1">1. Windows 11</label></td>
            </tr>
            <tr>
              <td><div class="pbg"><div class="pbr" style="width: 66.7%; background: #1F7FC4;"></div></div>66.7% (20)</td>
            </tr>
            <tr>
              <td><label for="option_2">2. Windows 10</label></td>
            </tr>
            <tr>
              <td><div class="pbg"><div class="pbr" style="width: 33.3%; background-color: #55D3C3;"></div></div>33.3% (10)</td>
            </tr>
          </table>
          <p class="pinf">已有 30 人参与投票，您已经投过票。</p>
        </form>
        <div id="post_1"><div class="authi"><a class="xw1">tester</a></div><a id="postnum1">1#</a><table><tr><td class="t_f" id="postmessage_1">Body</td></tr></table></div>
      </body></html>
      ''',
      'https://bbs.pcbeta.com/viewthread-1040228-1-1.html',
    );

    expect(resultDetail.poll, isNotNull);
    final resultPoll = resultDetail.poll!;
    expect(resultPoll.info, contains('30'));
    expect(resultPoll.canVote, isFalse);
    expect(resultPoll.hasVoted, isTrue);
    expect(resultPoll.options, hasLength(2));
    expect(resultPoll.options.first.text, 'Windows 11');
    expect(resultPoll.options.first.percent, 66.7);
    expect(resultPoll.options.first.votes, 20);
    expect(resultPoll.options.first.colorValue, 0xff1f7fc4);

    final voteDetail = parser.parseThreadDetail(
      '''
      <html><body>
        <span id="thread_subject">Vote Topic</span>
        <form id="poll" action="forum.php?mod=misc&amp;action=votepoll&amp;tid=1040229">
          <input type="hidden" name="formhash" value="pollhash" />
          <table>
            <tr>
              <td>
                <input id="option_11" type="checkbox" name="pollanswers[]" value="11" />
                <label for="option_11">A option</label>
              </td>
            </tr>
            <tr>
              <td>
                <input id="option_12" type="checkbox" name="pollanswers[]" value="12" />
                <label for="option_12">B option</label>
              </td>
            </tr>
          </table>
          <p class="pinf">多选投票: 最多可选 2 项</p>
          <button name="pollsubmit" value="true">提交</button>
        </form>
        <div id="post_2"><div class="authi"><a class="xw1">tester</a></div><a id="postnum2">1#</a><table><tr><td class="t_f" id="postmessage_2">Body</td></tr></table></div>
      </body></html>
      ''',
      'https://bbs.pcbeta.com/viewthread-1040229-1-1.html',
    );

    expect(voteDetail.poll, isNotNull);
    final votePoll = voteDetail.poll!;
    expect(votePoll.canVote, isTrue);
    expect(votePoll.multiple, isTrue);
    expect(votePoll.actionUrl, contains('action=votepoll'));
    expect(votePoll.actionUrl, contains('inajax=1'));
    expect(votePoll.formFields['formhash'], 'pollhash');
    expect(votePoll.formFields, isNot(contains('pollanswers[]')));
    expect(votePoll.formFields, isNot(contains('pollsubmit')));
    expect(votePoll.options.map((option) => option.id), ['11', '12']);
    expect(votePoll.options.map((option) => option.text),
        ['A option', 'B option']);
  });

  test('parses reply submit success and error handles', () {
    final parser = DiscuzParser();

    final success = parser.parseReplySubmitResult(
      '<script>succeedhandle_fastpost("ok", "posted");</script>',
    );
    expect(success.success, isTrue);

    final failure = parser.parseReplySubmitResult(
      '<script>errorhandle_fastpost("error", "wait");</script>',
    );
    expect(failure.success, isFalse);
  });

  test('parses new thread entry, form and submit result', () {
    final parser = DiscuzParser();
    final newThreadUrl = parser.parseNewThreadUrl(
      '''
      <a id="newspecial"
        href="forum.php?mod=post&amp;action=newthread&amp;fid=563">发新帖</a>
      ''',
      'https://bbs.pcbeta.com/forum-win11-1.html',
    );

    expect(
      newThreadUrl,
      'https://bbs.pcbeta.com/forum.php?mod=post&action=newthread&fid=563',
    );

    final form = parser.parseNewThreadForm(
      '''
      <form id="postform" method="post"
        action="forum.php?mod=post&amp;action=newthread&amp;fid=563&amp;extra=&amp;topicsubmit=yes">
        <input type="hidden" name="formhash" value="abc123" />
        <input type="hidden" name="posttime" value="123456" />
        <input type="hidden" name="wysiwyg" value="1" />
        <input type="text" name="subject" value="" />
        <select name="typeid">
          <option value="0">选择分类</option>
          <option value="1403" selected>公告</option>
        </select>
        <textarea name="message"></textarea>
        <button name="topicsubmit" value="yes">发表帖子</button>
      </form>
      ''',
      newThreadUrl,
    );

    expect(
      form.actionUrl,
      'https://bbs.pcbeta.com/forum.php?mod=post&action=newthread&fid=563&extra&topicsubmit=yes&inajax=1',
    );
    expect(form.formFields['formhash'], 'abc123');
    expect(form.formFields['posttime'], '123456');
    expect(form.formFields['wysiwyg'], '1');
    expect(form.formFields['typeid'], '1403');
    expect(form.formFields['topicsubmit'], 'yes');
    expect(form.formFields, isNot(contains('subject')));
    expect(form.formFields, isNot(contains('message')));
    expect(form.typeOptions.map((option) => option.value), contains('1403'));
    expect(form.typeOptions.map((option) => option.label), contains('公告'));

    final result = parser.parseNewThreadSubmitResult(
      '<script>succeedhandle_newthread("ok", "forum.php?mod=viewthread&tid=987");</script>',
      newThreadUrl,
    );

    expect(result.success, isTrue);
    expect(result.threadUrl, contains('tid=987'));
  });

  test('parses discover entries from the mobile find box only', () {
    final parser = DiscuzParser();
    final page = parser.parseDiscoverPage(
      '''
      <html>
        <head><title>发现 - 远景论坛</title></head>
        <body>
          <div class="findbox cl">
            <ul>
              <li><a href="https://i.pcbeta.com/home.php?mod=task"><i></i>任务中心</a></li>
              <li><a href="https://i.pcbeta.com/home.php?mod=magic"><i></i>道具商店</a></li>
              <li><a href="https://i.pcbeta.com/home.php?mod=medal"><i></i>勋章中心</a></li>
            </ul>
          </div>
          <div class="footer">
            <a href="forum.php">论坛</a>
            <a href="search.php">搜索</a>
          </div>
        </body>
      </html>
      ''',
      'https://bbs.pcbeta.com/forum.php?mod=find',
    );

    expect(page.title, '发现');
    expect(
      page.items.map((item) => item.title),
      ['任务中心', '道具商店', '勋章中心'],
    );
    expect(page.items.map((item) => item.url), [
      'https://i.pcbeta.com/home.php?mod=task',
      'https://i.pcbeta.com/home.php?mod=magic',
      'https://i.pcbeta.com/home.php?mod=medal',
    ]);
  });

  test('renders image attachments inline instead of download attachments', () {
    final parser = DiscuzParser();
    final detail = parser.parseThreadDetail(
      '''
      <html>
        <body>
          <span id="thread_subject">Image attachment topic</span>
          <div id="post_12">
            <div class="authi">
              <a class="xw1" href="https://i.pcbeta.com/space-uid-12.html">tester</a>
              <em id="authorposton12">2026-06-16</em>
            </div>
            <a id="postnum12" href="forum.php?mod=redirect&amp;goto=findpost&amp;pid=12">1#</a>
            <table><tr><td class="t_f" id="postmessage_12">
              Body before image.
              <dl class="t_attach">
                <dt>
                  <a href="forum.php?mod=attachment&amp;aid=imageAid">
                    <img src="forum.php?mod=attachment&amp;aid=imageAid&amp;noupdate=yes" alt="photo.png" />
                  </a>
                </dt>
                <dd>photo.png</dd>
              </dl>
              <dl class="t_attach">
                <dt><a href="forum.php?mod=attachment&amp;aid=fileAid">chapter.pdf</a></dt>
                <dd>2 MB</dd>
              </dl>
            </td></tr></table>
          </div>
        </body>
      </html>
      ''',
      'https://bbs.pcbeta.com/viewthread-12-1-1.html',
    );

    final post = detail.posts.single;
    expect(post.attachments, hasLength(1));
    expect(post.attachments.single.title, 'chapter.pdf');
    expect(post.html, contains('<img'));
    expect(post.html, contains('aid=imageAid'));
    expect(post.html, isNot(contains('photo.png</dd>')));
  });

  test('renders anchor-only image attachments inline from zoomfile metadata',
      () {
    final parser = DiscuzParser();
    final detail = parser.parseThreadDetail(
      '''
      <html>
        <body>
          <span id="thread_subject">Image attachment metadata topic</span>
          <div id="post_14">
            <div class="authi">
              <a class="xw1" href="https://i.pcbeta.com/space-uid-14.html">tester</a>
              <em id="authorposton14">2026-06-16</em>
            </div>
            <a id="postnum14" href="forum.php?mod=redirect&amp;goto=findpost&amp;pid=14">1#</a>
            <table><tr><td class="t_f" id="postmessage_14">
              Body before image.
              <dl class="t_attach">
                <dt>
                  <a
                    href="forum.php?mod=attachment&amp;aid=imageAid"
                    zoomfile="data/attachment/forum/202606/16/photo.jpg"
                    file="data/attachment/forum/202606/16/photo.jpg"
                    title="photo.jpg"
                  >photo.jpg</a>
                </dt>
                <dd>photo.jpg (123 KB)</dd>
              </dl>
              <dl class="t_attach">
                <dt><a href="forum.php?mod=attachment&amp;aid=fileAid">chapter.pdf</a></dt>
                <dd>2 MB</dd>
              </dl>
            </td></tr></table>
          </div>
        </body>
      </html>
      ''',
      'https://bbs.pcbeta.com/viewthread-14-1-1.html',
    );

    final post = detail.posts.single;
    expect(post.attachments, hasLength(1));
    expect(post.attachments.single.title, 'chapter.pdf');
    expect(post.html, contains('<img'));
    expect(
      post.html,
      contains(
        'https://bbs.pcbeta.com/data/attachment/forum/202606/16/photo.jpg',
      ),
    );
    expect(post.html, isNot(contains('photo.jpg (123 KB)')));
  });

  test('renders placeholder aimg attachments from zoomfile metadata', () {
    final parser = DiscuzParser();
    final detail = parser.parseThreadDetail(
      '''
      <html>
        <body>
          <span id="thread_subject">Discuz aimg topic</span>
          <div id="post_15">
            <div class="authi"><a class="xw1">tester</a></div>
            <a id="postnum15">1#</a>
            <table><tr><td class="t_f" id="postmessage_15">
              <ignore_js_op>
                <img
                  id="aimg_15"
                  src="static/image/common/none.gif"
                  zoomfile="data/attachment/forum/202606/16/full.png"
                  file="data/attachment/forum/202606/16/full.png"
                  alt="full.png" />
              </ignore_js_op>
            </td></tr></table>
          </div>
        </body>
      </html>
      ''',
      'https://bbs.pcbeta.com/viewthread-15-1-1.html',
    );

    final html = detail.posts.single.html;
    expect(
      html,
      contains(
        'https://bbs.pcbeta.com/data/attachment/forum/202606/16/full.png',
      ),
    );
    expect(html, isNot(contains('static/image/common/none.gif')));
  });

  test('skips aimg tip download links when the image is rendered inline', () {
    final parser = DiscuzParser();
    final detail = parser.parseThreadDetail(
      '''
      <html>
        <body>
          <span id="thread_subject">Discuz image tip topic</span>
          <div id="post_18">
            <div class="authi"><a class="xw1">tester</a></div>
            <a id="postnum18">1#</a>
            <table><tr><td class="t_f" id="postmessage_18">
              <ignore_js_op>
                <img
                  id="aimg_4630219"
                  aid="4630219"
                  src="static/image/common/none.gif"
                  zoomfile="/data/attachment/forum/202606/15/104109f5ffg0g24njg905d.jpg"
                  file="/data/attachment/forum/202606/15/104109f5ffg0g24njg905d.jpg"
                  class="zoom"
                  alt="10.8.4.jpg" />
                <div class="tip tip_4 aimg_tip" id="aimg_4630219_menu">
                  <div class="xs0">
                    <p><strong>10.8.4.jpg</strong> <em>(984.02 KB, 下载次数: 0)</em></p>
                    <p>
                      <a href="https://bbs.pcbeta.com/forum.php?mod=attachment&amp;aid=NDYzMDIxOXwwYmViNDllYXwxNzgxNTQ5MzkwfDQ2NDU5MzN8MjA3MzMwMA%3D%3D&amp;nothumb=yes">下载附件</a>
                    </p>
                  </div>
                </div>
              </ignore_js_op>
            </td></tr></table>
          </div>
        </body>
      </html>
      ''',
      'https://bbs.pcbeta.com/viewthread-2073300-1-1.html',
    );

    final post = detail.posts.single;
    expect(post.attachments, isEmpty);
    expect(
      post.html,
      contains(
        'https://bbs.pcbeta.com/data/attachment/forum/202606/15/104109f5ffg0g24njg905d.jpg',
      ),
    );
    expect(post.html, isNot(contains('下载附件')));
    expect(post.html, isNot(contains('mod=attachment')));
    expect(post.html, isNot(contains('NDYzMDIx')));
  });

  test('renders desktop attachment images appended outside postmessage', () {
    final parser = DiscuzParser();
    final detail = parser.parseThreadDetail(
      '''
      <html>
        <body>
          <span id="thread_subject">Desktop outside attachment topic</span>
          <div id="post_17">
            <div class="authi"><a class="xw1">tester</a></div>
            <a id="postnum17">1#</a>
            <table><tr><td class="t_f" id="postmessage_17">
              Body before outside attachment.
            </td></tr></table>
            <div class="pattl">
              <ignore_js_op>
                <dl class="tattl attm">
                  <dd>
                    <p class="mbn">
                      <a href="forum.php?mod=attachment&amp;aid=imageAid&amp;nothumb=yes">11-3.png</a>
                      <em>(843.95 KB, 下载次数: 1)</em>
                    </p>
                    <div class="mbn savephotop">
                      <img
                        id="aimg_4630203"
                        aid="4630203"
                        src="static/image/common/none.gif"
                        zoomfile="/data/attachment/forum/202606/15/094103d2fbidffcyon2u80.png"
                        file="/data/attachment/forum/202606/15/094103d2fbidffcyon2u80.png"
                        alt="11-3.png" />
                    </div>
                  </dd>
                </dl>
              </ignore_js_op>
            </div>
          </div>
        </body>
      </html>
      ''',
      'https://bbs.pcbeta.com/viewthread-17-1-1.html',
    );

    final post = detail.posts.single;
    expect(post.attachments, isEmpty);
    expect(post.html, contains('Body before outside attachment.'));
    expect(
      post.html,
      contains(
        'https://bbs.pcbeta.com/data/attachment/forum/202606/15/094103d2fbidffcyon2u80.png',
      ),
    );
    expect(post.html, isNot(contains('none.gif')));
    expect(post.html, isNot(contains('下载附件')));
    expect(post.html, isNot(contains('mod=attachment')));
  });

  test(
      'renders attachment images through their attachment url when only the '
      'file name identifies the image', () {
    final parser = DiscuzParser();
    final detail = parser.parseThreadDetail(
      '''
      <html>
        <body>
          <span id="thread_subject">Placeholder attachment topic</span>
          <div id="post_16">
            <div class="authi"><a class="xw1">tester</a></div>
            <a id="postnum16">1#</a>
            <table><tr><td class="t_f" id="postmessage_16">
              <dl class="t_attach">
                <dt>
                  <a href="forum.php?mod=attachment&amp;aid=imageAid">
                    <img src="static/image/common/none.gif" alt="" />
                  </a>
                </dt>
                <dd>photo.webp (123 KB)</dd>
              </dl>
            </td></tr></table>
          </div>
        </body>
      </html>
      ''',
      'https://bbs.pcbeta.com/viewthread-16-1-1.html',
    );

    final post = detail.posts.single;
    expect(post.attachments, isEmpty);
    expect(post.html, contains('<img'));
    expect(post.html, contains('forum.php?mod=attachment&amp;aid=imageAid'));
    expect(post.html, isNot(contains('none.gif')));
  });

  test('auto-links naked urls in post bodies without touching anchors', () {
    final parser = DiscuzParser();
    final detail = parser.parseThreadDetail(
      '''
      <html>
        <body>
          <span id="thread_subject">Links topic</span>
          <div id="post_13">
            <div class="authi"><a class="xw1">tester</a></div>
            <a id="postnum13">1#</a>
            <table><tr><td class="t_f" id="postmessage_13">
              Visit https://example.com/path?a=1 and www.pcbeta.com now.
              <a href="https://already.example/">already linked</a>
            </td></tr></table>
          </div>
        </body>
      </html>
      ''',
      'https://bbs.pcbeta.com/viewthread-13-1-1.html',
    );

    final html = detail.posts.single.html;
    expect(
      html,
      contains(
        '<a href="https://example.com/path?a=1">https://example.com/path?a=1</a>',
      ),
    );
    expect(
      html,
      contains('<a href="https://www.pcbeta.com">www.pcbeta.com</a>'),
    );
    expect(
      html,
      contains('<a href="https://already.example/">already linked</a>'),
    );
  });

  test('parses public profile pages without using generic account lists', () {
    final parser = DiscuzParser();
    final profile = parser.parsePublicProfile(
      '''
      <html>
        <head><title>bmt的空间 - 远景论坛</title></head>
        <body>
          <h1 id="spacename">bmt的个人空间</h1>
          <div id="profile_content">
            <div class="hm">
              <p><img src="https://uc.pcbeta.com/images/noavatar.svg" /></p>
              <h2><a href="https://i.pcbeta.com/space-uid-267713.html">bmt</a></h2>
            </div>
            <ul>
              <li><a href="home.php?mod=space&amp;uid=267713&amp;do=thread&amp;view=me">主题</a></li>
              <li><a href="home.php?mod=spacecp&amp;ac=pm&amp;op=showmsg&amp;touid=267713">发消息</a></li>
            </ul>
          </div>
          <a id="domainurl" href="https://i.pcbeta.com/space-uid-267713.html">空间地址</a>
          <div id="statistic">
            <p class="mbm xw1">已有 30017 人来访过</p>
            <div id="statistic_content">
              <ul>
                <li>积分: 3317</li>
                <li>好友: <a href="home.php?mod=space&amp;uid=267713&amp;do=friend">9</a></li>
                <li>主题: 14</li>
              </ul>
            </div>
          </div>
          <div id="personalinfo">
            <ul id="pprl">
              <li><em>UID</em>267713</li>
              <li><em>用户组</em>PCBETA RC2</li>
              <li><em>注册时间</em>2008-10-1</li>
            </ul>
          </div>
          <div id="thread_content">
            <ul>
              <li><a href="https://bbs.pcbeta.com/viewthread-100-1-1.html">最近主题 A</a></li>
              <li><a href="forum.php?mod=viewthread&amp;tid=101">最近主题 B</a></li>
            </ul>
          </div>
        </body>
      </html>
      ''',
      'https://i.pcbeta.com/space-uid-267713.html',
    );

    expect(profile.username, 'bmt');
    expect(profile.uid, '267713');
    expect(profile.avatarUrl, 'https://uc.pcbeta.com/images/noavatar.svg');
    expect(profile.spaceUrl, 'https://i.pcbeta.com/space-uid-267713.html');
    expect(profile.visitCount, 30017);
    expect(profile.stats.map((field) => field.label), contains('积分'));
    expect(profile.stats.map((field) => field.value), contains('3317'));
    expect(
      profile.profileFields.where((field) => field.label == 'UID').single.value,
      '267713',
    );
    expect(profile.actions.map((item) => item.title), contains('发消息'));
    expect(profile.recentThreads.map((item) => item.title), [
      '最近主题 A',
      '最近主题 B',
    ]);
    expect(profile.recentThreads.last.url, contains('tid=101'));
  });
}
