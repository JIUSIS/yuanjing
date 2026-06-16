import '../core/constants.dart';
import '../models/account_overview.dart';
import '../models/account_page.dart';
import '../models/auth_session.dart';
import '../models/forum_board.dart';
import '../models/forum_new_thread.dart';
import '../models/forum_post.dart';
import '../models/forum_reply.dart';
import '../models/info_center.dart';
import '../models/profile_edit.dart';
import '../models/private_message.dart';
import '../models/public_profile.dart';
import 'discuz_parser.dart';
import 'forum_client.dart';

class ForumRepository {
  ForumRepository(this._client, {DiscuzParser? parser})
      : _parser = parser ?? DiscuzParser();

  final ForumClient _client;
  final DiscuzParser _parser;
  AuthSession? _session;

  AuthSession? get session => _session;
  bool get isLoggedIn => _session != null;

  Future<List<ForumSection>> fetchForumHome() async {
    try {
      final html = await _client.getText(
        PcbetaUrls.forumHome,
        extraHeaders: _desktopHeaders,
      );
      final sections = _parser.parseForumHome(html);
      return sections.isEmpty ? defaultSections : sections;
    } catch (_) {
      return defaultSections;
    }
  }

  Future<List<ForumBoard>> fetchBoards() async {
    try {
      final sections = await fetchForumHome();
      final boards = sections.expand((section) => section.boards).toList();
      return boards.isEmpty ? defaultBoards : boards;
    } catch (_) {
      return defaultBoards;
    }
  }

  Future<BoardPage> fetchBoard(String url, {String? referer}) async {
    final html = await _client.getText(
      url,
      referer: referer,
      extraHeaders: _desktopHeaders,
    );
    return _parser.parseBoardPage(html, url);
  }

  Future<ThreadDetail> fetchThread(String url, {String? referer}) async {
    final html = await _client.getText(
      url,
      referer: referer,
      extraHeaders: _desktopHeaders,
    );
    return _parser.parseThreadDetail(html, url);
  }

  Future<ReplySubmitResult> submitReply({
    required String threadUrl,
    required String message,
    String? referer,
  }) async {
    final trimmed = message.trim();
    if (trimmed.isEmpty) {
      return const ReplySubmitResult(success: false, message: '回复内容不能为空');
    }

    final session = _session ?? await refreshSession();
    if (session == null) {
      throw const ForumAuthException('请先登录');
    }

    final pageHtml = await _client.getText(
      threadUrl,
      referer: referer,
      extraHeaders: _desktopHeaders,
    );
    final form = await _replyFormFromThreadPage(pageHtml, threadUrl);

    final fields = <String, String>{
      ...form.formFields,
      'message': trimmed,
    };
    fields.putIfAbsent('replysubmit', () => 'yes');
    fields.putIfAbsent('subject', () => '  ');
    fields.removeWhere((key, _) => key.startsWith('attach'));

    final response = await _client.postForm(
      form.actionUrl,
      referer: threadUrl,
      extraHeaders: _desktopHeaders,
      fields: fields,
    );
    return _parser.parseReplySubmitResult(response);
  }

  Future<ReplyFormInfo> _replyFormFromThreadPage(
    String pageHtml,
    String threadUrl,
  ) async {
    try {
      return _parser.parseReplyForm(pageHtml, threadUrl);
    } on FormatException {
      final formUrl = _parser.parseReplyFormUrl(pageHtml, threadUrl);
      if (formUrl == null) rethrow;
      final formHtml = await _client.getText(
        formUrl,
        referer: threadUrl,
        extraHeaders: _desktopHeaders,
      );
      return _parser.parseReplyForm(formHtml, formUrl);
    }
  }

  Future<NewThreadFormInfo> prepareNewThreadForm({
    required String boardUrl,
    String? referer,
  }) async {
    final session = _session ?? await refreshSession();
    if (session == null) {
      throw const ForumAuthException('请先登录');
    }

    final boardHtml = await _client.getText(
      boardUrl,
      referer: referer,
      extraHeaders: _desktopHeaders,
    );
    final formUrl = _parser.parseNewThreadUrl(boardHtml, boardUrl);
    final formHtml = await _client.getText(
      formUrl,
      referer: boardUrl,
      extraHeaders: _desktopHeaders,
    );
    return _parser.parseNewThreadForm(formHtml, formUrl);
  }

  Future<NewThreadSubmitResult> submitThread({
    required NewThreadFormInfo form,
    required String title,
    required String message,
    String? typeId,
  }) async {
    final trimmedTitle = title.trim();
    final trimmedMessage = message.trim();
    if (trimmedTitle.isEmpty) {
      return const NewThreadSubmitResult(success: false, message: '标题不能为空');
    }
    if (trimmedMessage.isEmpty) {
      return const NewThreadSubmitResult(success: false, message: '正文不能为空');
    }

    final session = _session ?? await refreshSession();
    if (session == null) {
      throw const ForumAuthException('请先登录');
    }

    final fields = <String, String>{
      ...form.formFields,
      'subject': trimmedTitle,
      'message': trimmedMessage,
    };
    fields.putIfAbsent('topicsubmit', () => 'yes');
    if (typeId != null && typeId.isNotEmpty) {
      fields['typeid'] = typeId;
    }
    fields.removeWhere((key, _) => key.startsWith('attach'));

    final response = await _client.postForm(
      form.actionUrl,
      referer: form.pageUrl,
      extraHeaders: _desktopHeaders,
      fields: fields,
    );
    return _parser.parseNewThreadSubmitResult(response, form.pageUrl);
  }

  Future<AuthSession?> refreshSession() async {
    final html = await _client.getText(
      PcbetaUrls.siteHome,
      extraHeaders: _desktopHeaders,
    );
    _session = _parser.parseAuthSession(html, PcbetaUrls.siteHome);
    return _session;
  }

  Future<AccountOverview> fetchAccountOverview() async {
    final session = _session ?? await refreshSession();
    if (session == null) {
      throw const ForumAuthException('请先登录');
    }

    final centerUrl = _accountCenterUrl(session);
    final centerHtml = centerUrl == null
        ? ''
        : await _client.getText(
            centerUrl,
            referer: PcbetaUrls.siteHome,
          );
    final profileHtml = await _client.getText(
      'https://i.pcbeta.com/home.php?mod=spacecp&ac=profile',
      referer: centerUrl ?? PcbetaUrls.siteHome,
      extraHeaders: _desktopHeaders,
    );
    final creditHtml = await _client.getText(
      'https://i.pcbeta.com/home.php?mod=spacecp&ac=credit',
      referer: 'https://i.pcbeta.com/home.php?mod=spacecp&ac=profile',
      extraHeaders: _desktopHeaders,
    );
    final groupHtml = await _client.getText(
      'https://i.pcbeta.com/home.php?mod=spacecp&ac=usergroup',
      referer: 'https://i.pcbeta.com/home.php?mod=spacecp&ac=credit',
      extraHeaders: _desktopHeaders,
    );

    final overview = _parser.parseAccountOverview(
      session: session,
      profileHtml: profileHtml,
      creditHtml: creditHtml,
      groupHtml: groupHtml,
      centerHtml: centerHtml,
      centerUrl: centerUrl,
    );
    _session = overview.session;
    return overview;
  }

  Future<AccountPage> fetchAccountPage(String url, {String? referer}) async {
    final session = _session ?? await refreshSession();
    if (session == null) {
      throw const ForumAuthException('请先登录');
    }

    final html = await _client.getText(
      url,
      referer: referer ?? 'https://i.pcbeta.com/home.php?mod=spacecp',
      extraHeaders: _desktopHeaders,
    );
    return _parser.parseAccountPage(html, url);
  }

  Future<ProfileEditFormInfo> prepareProfileEditForm() async {
    final session = _session ?? await refreshSession();
    if (session == null) {
      throw const ForumAuthException('请先登录');
    }

    final html = await _client.getText(
      PcbetaUrls.profileEdit,
      referer: 'https://i.pcbeta.com/home.php?mod=spacecp',
      extraHeaders: _desktopHeaders,
    );
    return _parser.parseProfileEditForm(html, PcbetaUrls.profileEdit);
  }

  Future<ProfileSubmitResult> submitProfileEdit({
    required ProfileEditFormInfo form,
    required Map<String, String> values,
  }) async {
    final session = _session ?? await refreshSession();
    if (session == null) {
      throw const ForumAuthException('请先登录');
    }

    final fields = <String, String>{
      ...form.formFields,
      ...values,
    };
    fields.putIfAbsent('profilesubmit', () => 'true');
    fields.putIfAbsent('profilesubmitbtn', () => 'true');

    final response = await _client.postForm(
      form.actionUrl,
      referer: form.pageUrl,
      extraHeaders: _desktopHeaders,
      fields: fields,
    );
    return _parser.parseProfileSubmitResult(response);
  }

  Future<InfoPage> fetchInfoPage(String url, {String? referer}) async {
    final session = _session ?? await refreshSession();
    if (session == null) {
      throw const ForumAuthException('请先登录');
    }

    final html = await _client.getText(
      url,
      referer: referer ?? PcbetaUrls.notice,
      extraHeaders: _desktopHeaders,
    );
    return _parser.parseInfoPage(html, url);
  }

  Future<PrivateMessageThread> fetchPrivateMessageThread(
    String url, {
    String? referer,
  }) async {
    final session = _session ?? await refreshSession();
    if (session == null) {
      throw const ForumAuthException('请先登录');
    }

    final html = await _client.getText(
      url,
      referer: referer ?? PcbetaUrls.pmPrivate,
      extraHeaders: _desktopHeaders,
    );
    return _parser.parsePrivateMessageThread(html, url);
  }

  Future<PrivateMessageFormInfo> preparePrivateMessageComposeForm({
    String? referer,
  }) async {
    final session = _session ?? await refreshSession();
    if (session == null) {
      throw const ForumAuthException('请先登录');
    }

    final html = await _client.getText(
      PcbetaUrls.pmCompose,
      referer: referer ?? PcbetaUrls.pmPrivate,
      extraHeaders: _desktopHeaders,
    );
    return _parser.parsePrivateMessageComposeForm(html, PcbetaUrls.pmCompose);
  }

  Future<PrivateMessageSubmitResult> submitPrivateMessageReply({
    required PrivateMessageFormInfo form,
    required String message,
  }) async {
    final trimmed = message.trim();
    if (trimmed.isEmpty) {
      return const PrivateMessageSubmitResult(
        success: false,
        message: '消息内容不能为空',
      );
    }

    final session = _session ?? await refreshSession();
    if (session == null) {
      throw const ForumAuthException('请先登录');
    }

    final fields = <String, String>{
      ...form.formFields,
      'message': trimmed,
    };
    fields.putIfAbsent('pmsubmit', () => 'true');
    fields.putIfAbsent('pmsubmit_btn', () => 'true');

    final response = await _client.postForm(
      form.actionUrl,
      referer: form.pageUrl,
      extraHeaders: _desktopHeaders,
      fields: fields,
    );
    return _parser.parsePrivateMessageSubmitResult(response);
  }

  Future<PrivateMessageSubmitResult> submitPrivateMessage({
    required PrivateMessageFormInfo form,
    required String recipient,
    required String message,
  }) async {
    final trimmedRecipient = recipient.trim();
    final trimmedMessage = message.trim();
    if (trimmedRecipient.isEmpty) {
      return const PrivateMessageSubmitResult(
        success: false,
        message: '收件人不能为空',
      );
    }
    if (trimmedMessage.isEmpty) {
      return const PrivateMessageSubmitResult(
        success: false,
        message: '消息内容不能为空',
      );
    }

    final session = _session ?? await refreshSession();
    if (session == null) {
      throw const ForumAuthException('请先登录');
    }

    final fields = <String, String>{
      ...form.formFields,
      'username': trimmedRecipient,
      'message': trimmedMessage,
    };
    fields.putIfAbsent('pmsubmit', () => 'true');
    fields.putIfAbsent('pmsubmit_btn', () => 'true');

    final response = await _client.postForm(
      form.actionUrl,
      referer: form.pageUrl,
      extraHeaders: _desktopHeaders,
      fields: fields,
    );
    return _parser.parsePrivateMessageSubmitResult(response);
  }

  Future<AccountPage> fetchPublicPage(String url, {String? referer}) async {
    final html = await _client.getText(
      url,
      referer: referer ?? PcbetaUrls.forumHome,
      extraHeaders: _desktopHeaders,
    );
    return _parser.parseAccountPage(html, url);
  }

  Future<PublicProfile> fetchPublicProfile(
    String url, {
    String? referer,
  }) async {
    final html = await _client.getText(
      url,
      referer: referer ?? PcbetaUrls.forumHome,
      extraHeaders: _desktopHeaders,
    );
    return _parser.parsePublicProfile(html, url);
  }

  Future<AccountPage> fetchDiscoverPage() async {
    final overview = await fetchAccountOverview();
    return AccountPage(
      title: '发现',
      url: overview.session.profileUrl ?? PcbetaUrls.siteHome,
      items: _discoverItemsFromOverview(overview),
    );
  }

  Future<LoginResult> login({
    required String username,
    required String password,
    String loginField = 'username',
    String questionId = '0',
    String answer = '',
    bool remember = true,
  }) async {
    final loginPage = await _client.getText(
      '${PcbetaUrls.siteHome}member.php?mod=logging&action=login',
      referer: PcbetaUrls.siteHome,
      extraHeaders: _desktopHeaders,
    );
    final form = _parser.parseLoginForm(
      loginPage,
      '${PcbetaUrls.siteHome}member.php?mod=logging&action=login',
    );

    final fields = <String, String>{
      ...form.formFields,
      'formhash': form.formHash,
      'referer': form.referer,
      'loginfield': loginField,
      'fastloginfield': loginField,
      'username': username,
      'password': password,
      'questionid': questionId,
      'answer': answer,
    };
    if (remember) {
      fields['cookietime'] = '2592000';
    } else {
      fields.remove('cookietime');
    }

    final response = await _client.postForm(
      form.actionUrl,
      referer: '${PcbetaUrls.siteHome}member.php?mod=logging&action=login',
      extraHeaders: _desktopHeaders,
      fields: fields,
    );

    final session = await refreshSession();
    if (session != null) {
      return LoginResult(success: true, session: session);
    }

    final message = _parser.parseLoginMessage(response);
    return LoginResult(
      success: false,
      message: message.isEmpty ? '登录失败，请检查账号、密码或安全提问' : message,
    );
  }

  Future<void> logout() async {
    final logoutUrl = _session?.logoutUrl;
    if (logoutUrl != null) {
      try {
        await _client.getText(logoutUrl, referer: PcbetaUrls.siteHome);
      } catch (_) {
        // Local logout still clears the in-memory session.
      }
    }
    _session = null;
    await _client.clearCookies();
  }

  static const _desktopHeaders = {'User-Agent': PcbetaUrls.desktopUserAgent};

  String? _accountCenterUrl(AuthSession session) {
    final profileUrl = session.profileUrl;
    if (profileUrl == null || profileUrl.isEmpty) return null;
    final uid =
        RegExp(r'(?:space-uid-|uid=)(\d+)').firstMatch(profileUrl)?.group(1);
    if (uid == null) return profileUrl;
    return 'https://i.pcbeta.com/home.php?mod=space&uid=$uid&do=profile&mycenter=1';
  }

  List<AccountPageItem> _discoverItemsFromOverview(AccountOverview overview) {
    final shortcuts = overview.shortcuts
        .where((shortcut) => shortcut.url.trim().isNotEmpty)
        .toList();
    final preferred = <String>['我的主题', '我的收藏', '任务'];
    final items = <AccountPageItem>[];
    final seen = <String>{};

    for (final title in preferred) {
      final index = shortcuts.indexWhere((shortcut) => shortcut.title == title);
      if (index < 0) continue;
      final shortcut = shortcuts[index];
      if (!seen.add(shortcut.url)) continue;
      items.add(
        AccountPageItem(
          title: shortcut.title,
          subtitle: shortcut.subtitle,
          url: shortcut.url,
        ),
      );
    }

    for (final shortcut in shortcuts) {
      if (items.length >= 3) break;
      if (!seen.add(shortcut.url)) continue;
      items.add(
        AccountPageItem(
          title: shortcut.title,
          subtitle: shortcut.subtitle,
          url: shortcut.url,
        ),
      );
    }
    return items;
  }
}

class ForumAuthException implements Exception {
  const ForumAuthException(this.message);

  final String message;

  @override
  String toString() => message;
}
