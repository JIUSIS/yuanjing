import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html_parser;

import '../core/constants.dart';
import '../core/url_tools.dart';
import '../models/account_overview.dart';
import '../models/account_page.dart';
import '../models/auth_session.dart';
import '../models/forum_board.dart';
import '../models/forum_new_thread.dart';
import '../models/forum_post.dart';
import '../models/forum_reply.dart';
import '../models/forum_thread.dart';
import '../models/info_center.dart';
import '../models/profile_edit.dart';
import '../models/private_message.dart';
import '../models/public_profile.dart';
import 'html_cleaner.dart';

class DiscuzParser {
  LoginFormInfo parseLoginForm(String source, String url) {
    final document = html_parser.parse(source);
    final form = document.querySelector('form[id^="loginform_"]') ??
        document.querySelector('form#loginform') ??
        document.querySelector(
          'form[action*="mod=logging"][action*="action=login"]',
        );
    if (form == null) {
      throw const FormatException('没有找到登录表单');
    }

    final action = form.attributes['action'];
    final formHash =
        form.querySelector('input[name="formhash"]')?.attributes['value'];
    final referer =
        form.querySelector('input[name="referer"]')?.attributes['value'];
    final id = form.id;
    final loginHash = RegExp(r'loginform_([A-Za-z0-9]+)')
            .firstMatch(id)
            ?.group(1) ??
        RegExp(r'_(\w+)$')
            .firstMatch(form.querySelector('[name="questionid"]')?.id ?? '')
            ?.group(1) ??
        RegExp(r'loginhash=([A-Za-z0-9]+)').firstMatch(action ?? '')?.group(1);

    if (action == null || formHash == null || loginHash == null) {
      throw const FormatException('登录表单字段不完整');
    }

    final actionUrl = _withAjaxFlag(resolvePcbetaUri(action, base: url));
    return LoginFormInfo(
      actionUrl: actionUrl,
      formHash: formHash,
      loginHash: loginHash,
      referer: referer ?? PcbetaUrls.siteHome,
      formFields: _parseFormDefaults(form),
    );
  }

  AuthSession? parseAuthSession(String source, String url) {
    final document = html_parser.parse(source);
    final userLink =
        document.querySelector('#um .usernav strong a[href*="space-uid"]') ??
            document.querySelector('#um .usernav a[title*="空间"]');
    final username = textOf(userLink);
    if (username.isEmpty) return null;

    final profileHref = userLink?.attributes['href'];
    final logoutHref = document
        .querySelector('#um .usernav a[href*="action=logout"]')
        ?.attributes['href'];

    return AuthSession(
      username: username,
      profileUrl: profileHref == null
          ? null
          : resolvePcbetaUri(profileHref, base: url).toString(),
      logoutUrl: logoutHref == null
          ? null
          : resolvePcbetaUri(logoutHref, base: url).toString(),
    );
  }

  String parseLoginMessage(String source) {
    if (source.trim().isEmpty) return '';
    final document = html_parser.parse(source);
    final cdataText = RegExp(r'<!\[CDATA\[(.*?)\]\]>', dotAll: true)
        .firstMatch(source)
        ?.group(1);
    return _firstNonEmpty([
      textOf(document.querySelector('root')),
      cdataText == null ? '' : html_parser.parseFragment(cdataText).text ?? '',
      document.body?.text ?? '',
    ]);
  }

  ReplyFormInfo parseReplyForm(String source, String url) {
    final document = html_parser.parse(_htmlPayload(source));
    final form = document.querySelector('form#fastpostform') ??
        document.querySelector('form[name="fastpostform"]') ??
        document.querySelector('form#postform[action*="action=reply"]') ??
        document.querySelector(
          'form[action*="mod=post"][action*="action=reply"]',
        );
    final action = form?.attributes['action'];
    if (form == null || action == null || action.trim().isEmpty) {
      throw const FormatException('没有找到回复表单');
    }

    final fields = _parseFormDefaults(form)..remove('message');
    return ReplyFormInfo(
      actionUrl: _withAjaxFlag(resolvePcbetaUri(action, base: url)),
      formFields: fields,
    );
  }

  String? parseReplyFormUrl(String source, String url) {
    final document = html_parser.parse(_htmlPayload(source));
    final anchors = [
      document.querySelector('a#post_reply[href]'),
      document.querySelector('a[id^="post_reply"][href]'),
      document.querySelector('a[href*="mod=post"][href*="action=reply"]'),
    ];
    for (final anchor in anchors) {
      final href = anchor?.attributes['href'];
      final direct = _resolveOptionalUrl(href, url);
      if (direct != null) return direct;

      final onclick = anchor?.attributes['onclick'];
      final fromOnclick = _urlFromJavaScriptCall(onclick, url);
      if (fromOnclick != null) return _withReplyWindowFlags(fromOnclick);
    }

    final fallback = _urlFromJavaScriptCall(source, url);
    return fallback == null ? null : _withReplyWindowFlags(fallback);
  }

  ReplySubmitResult parseReplySubmitResult(String source) {
    final message = parseLoginMessage(source);
    final compact = _normalizeSubmitText(message.isEmpty ? source : message);
    final lowerCompact = compact.toLowerCase();
    final lowerSource = source.toLowerCase();
    final success = lowerSource.contains('succeedhandle_fastpost') ||
        lowerSource.contains('succeedhandle_post') ||
        lowerSource.contains('post_reply_succeed') ||
        lowerSource.contains('reply_succeed') ||
        compact.contains('发布成功') ||
        compact.contains('回复发布成功') ||
        compact.contains('帖子发布成功');
    final failed = lowerSource.contains('errorhandle') ||
        lowerSource.contains('showerror') ||
        lowerCompact.contains('error') ||
        lowerCompact.contains('failed') ||
        compact.contains('失败') ||
        compact.contains('错误') ||
        compact.contains('抱歉') ||
        compact.contains('未登录') ||
        compact.contains('没有权限');

    return ReplySubmitResult(
      success: success && !failed,
      message: compact.isEmpty ? null : compact,
    );
  }

  PrivateMessageThread parsePrivateMessageThread(String source, String url) {
    final document = html_parser.parse(source);
    final header = document.querySelector('.tbmu .xw1') ??
        document.querySelector('.pm_op_r .xw1');
    final participantAnchor = header?.querySelector('a[href]') ??
        document.querySelector('#pm_ul dd.ptm a.xw1[href]');
    final participantName = textOf(participantAnchor);
    final headerText = textOf(header);
    final messageCount = int.tryParse(
      RegExp(r'共有\s*(\d+)\s*条').firstMatch(headerText)?.group(1) ?? '',
    );

    final messages = <PrivateMessageEntry>[];
    final seen = <String>{};
    for (final root in document.querySelectorAll(
      '#pm_ul dl[id^="pmlist_"], .pml dl[id^="pmlist_"]',
    )) {
      final message = _parsePrivateMessageEntry(root, url);
      if (message == null || !seen.add(message.id)) continue;
      messages.add(message);
    }

    final replyForm = _parsePrivateMessageForm(document, url);
    final title = participantName.isNotEmpty
        ? '与 $participantName 的私信'
        : _firstNonEmpty([
            textOf(document.querySelector('#ct .mn h1.mt')),
            _titleFromDocument(document),
            '私信详情',
          ]);

    return PrivateMessageThread(
      title: title,
      url: url,
      participantName: participantName.isEmpty ? null : participantName,
      participantUrl: _resolveOptionalUrl(
        participantAnchor?.attributes['href'],
        url,
      ),
      messageCount: messageCount,
      messages: messages,
      replyForm: replyForm,
    );
  }

  PrivateMessageFormInfo parsePrivateMessageComposeForm(
    String source,
    String url,
  ) {
    final document = html_parser.parse(source);
    final form = _parsePrivateMessageForm(document, url, compose: true);
    if (form == null) {
      throw const FormatException('没有找到发送消息表单');
    }
    return form;
  }

  PrivateMessageSubmitResult parsePrivateMessageSubmitResult(String source) {
    final message = parseLoginMessage(source);
    final compact = _normalizeSubmitText(message.isEmpty ? source : message);
    final lowerCompact = compact.toLowerCase();
    final lowerSource = source.toLowerCase();
    final success = lowerSource.contains('succeedhandle') ||
        lowerSource.contains('pmsend') ||
        compact.contains('发送成功') ||
        compact.contains('短消息发送成功') ||
        compact.contains('消息已发送');
    final failed = lowerSource.contains('errorhandle') ||
        lowerSource.contains('showerror') ||
        lowerCompact.contains('error') ||
        lowerCompact.contains('failed') ||
        compact.contains('失败') ||
        compact.contains('错误') ||
        compact.contains('抱歉') ||
        compact.contains('未登录') ||
        compact.contains('没有权限');

    return PrivateMessageSubmitResult(
      success: success && !failed,
      message: compact.isEmpty ? null : compact,
    );
  }

  String parseNewThreadUrl(String source, String url) {
    final document = html_parser.parse(source);
    final anchor = document.querySelector(
          'a#newspecial[href*="action=newthread"]',
        ) ??
        document.querySelector(
          'a[href*="mod=post"][href*="action=newthread"]',
        ) ??
        document.querySelector(
          'a[href*="action=newthread"][href*="fid="]',
        );
    final href = anchor?.attributes['href'];
    if (href != null && href.trim().isNotEmpty) {
      return resolvePcbetaUri(href, base: url).toString();
    }

    final rawHref = RegExp(
      r'''["']([^"']*forum\.php\?mod=post(?:&amp;|&)action=newthread[^"']*)["']''',
      caseSensitive: false,
    ).firstMatch(source)?.group(1);
    if (rawHref != null && rawHref.trim().isNotEmpty) {
      return resolvePcbetaUri(rawHref, base: url).toString();
    }

    final fid = _fidFromBoardPage(source, url);
    if (fid != null) {
      return resolvePcbetaUri(
        'forum.php?mod=post&action=newthread&fid=$fid',
        base: url,
      ).toString();
    }

    throw const FormatException('没有找到发帖入口');
  }

  NewThreadFormInfo parseNewThreadForm(String source, String url) {
    final document = html_parser.parse(source);
    final form = document.querySelector('form#postform') ??
        document.querySelector('form[name="postform"]') ??
        document.querySelector('form[action*="action=newthread"]') ??
        document.querySelector(
          'form[action*="mod=post"][action*="topicsubmit"]',
        );
    final action = form?.attributes['action'];
    if (form == null || action == null || action.trim().isEmpty) {
      throw const FormatException('没有找到发帖表单');
    }

    final fields = _parseFormDefaults(form)
      ..remove('subject')
      ..remove('message');
    return NewThreadFormInfo(
      pageUrl: url,
      actionUrl: _withAjaxFlag(resolvePcbetaUri(action, base: url)),
      formFields: fields,
      typeOptions: _parseThreadTypeOptions(form),
    );
  }

  NewThreadSubmitResult parseNewThreadSubmitResult(
    String source,
    String baseUrl,
  ) {
    final message = parseLoginMessage(source);
    final compact = _normalizeSubmitText(message.isEmpty ? source : message);
    final lowerCompact = compact.toLowerCase();
    final lowerSource = source.toLowerCase();
    final threadUrl = _submittedThreadUrl(source, baseUrl);
    final success = lowerSource.contains('succeedhandle_newthread') ||
        lowerSource.contains('succeedhandle_post') ||
        lowerSource.contains('post_newthread_succeed') ||
        lowerSource.contains('newthread_succeed') ||
        threadUrl != null ||
        compact.contains('发布成功') ||
        compact.contains('发帖成功') ||
        compact.contains('帖子发布成功');
    final failed = lowerSource.contains('errorhandle') ||
        lowerSource.contains('showerror') ||
        lowerCompact.contains('error') ||
        lowerCompact.contains('failed') ||
        compact.contains('失败') ||
        compact.contains('错误') ||
        compact.contains('抱歉') ||
        compact.contains('未登录') ||
        compact.contains('没有权限');

    return NewThreadSubmitResult(
      success: success && !failed,
      message: compact.isEmpty ? null : compact,
      threadUrl: threadUrl,
    );
  }

  AccountOverview parseAccountOverview({
    required AuthSession session,
    required String profileHtml,
    required String creditHtml,
    required String groupHtml,
    String? centerHtml,
    String? centerUrl,
  }) {
    final groupDocument = html_parser.parse(groupHtml);
    final centerDocument = centerHtml?.trim().isNotEmpty == true
        ? html_parser.parse(centerHtml!)
        : null;
    final centerProfileFields = _parseCenterProfileFields(centerDocument);
    final centerCredits = _parseCenterCreditFields(centerDocument);
    final centerShortcuts = _parseCenterShortcuts(
      centerDocument,
      centerUrl ?? session.profileUrl ?? PcbetaUrls.siteHome,
    );
    final centerUsername = _parseCenterUsername(centerDocument);
    final centerLogoutUrl = _resolveOptionalUrl(
      centerDocument
          ?.querySelector('a[href*="action=logout"]')
          ?.attributes['href'],
      centerUrl ?? session.profileUrl ?? PcbetaUrls.siteHome,
    );
    final groupName = _firstNonEmpty([
      _fieldValue(centerProfileFields, '用户组'),
      _parseGroupName(groupDocument) ?? '',
    ]);

    return AccountOverview(
      session: AuthSession(
        username: centerUsername.isEmpty ? session.username : centerUsername,
        profileUrl: centerUrl ?? session.profileUrl,
        logoutUrl: centerLogoutUrl ?? session.logoutUrl,
      ),
      profileFields: _mergeAccountFields(
        centerProfileFields,
        _parseProfileFields(profileHtml),
      ),
      credits:
          _mergeAccountFields(centerCredits, _parseCreditFields(creditHtml)),
      groupName: groupName.isEmpty ? null : groupName,
      groupProgress: _parseGroupProgress(groupDocument),
      shortcuts: centerShortcuts.isEmpty
          ? _defaultAccountShortcuts()
          : centerShortcuts,
      avatarUrl: _parseCenterAvatarUrl(
            centerDocument,
            centerUrl ?? session.profileUrl ?? PcbetaUrls.siteHome,
          ) ??
          PcbetaUrls.defaultAvatar,
    );
  }

  ProfileEditFormInfo parseProfileEditForm(String source, String url) {
    final document = html_parser.parse(source);
    final form = document
            .querySelector('form[action*="ac=profile"][action*="op=base"]') ??
        document.querySelector('form[action*="mod=spacecp"]') ??
        document.querySelector('form');
    final action = form?.attributes['action'];
    if (form == null || action == null || action.trim().isEmpty) {
      throw const FormatException('没有找到资料编辑表单');
    }

    final fields = _parseProfileEditFields(form);
    if (fields.isEmpty) {
      throw const FormatException('没有找到可编辑资料字段');
    }

    return ProfileEditFormInfo(
      pageUrl: url,
      actionUrl: resolvePcbetaUri(action, base: url).toString(),
      formFields: _parseFormDefaults(form),
      fields: fields,
    );
  }

  ProfileSubmitResult parseProfileSubmitResult(String source) {
    final message = parseLoginMessage(source);
    final compact = _normalizeSubmitText(message.isEmpty ? source : message);
    final lowerSource = source.toLowerCase();
    final failed = lowerSource.contains('errorhandle') ||
        lowerSource.contains('showerror') ||
        compact.contains('失败') ||
        compact.contains('错误') ||
        compact.contains('抱歉') ||
        compact.contains('没有权限') ||
        compact.contains('未登录');
    final explicitSuccess = lowerSource.contains('succeedhandle') ||
        compact.contains('保存成功') ||
        compact.contains('更新成功') ||
        compact.contains('资料更新');

    return ProfileSubmitResult(
      success: !failed && (explicitSuccess || compact.isNotEmpty),
      message: compact.isEmpty ? null : compact,
    );
  }

  AccountPage parseAccountPage(String source, String url) {
    final document = html_parser.parse(source);
    return AccountPage(
      title: _titleFromDocument(document),
      url: url,
      items: _parseAccountPageItems(document, url),
    );
  }

  PublicProfile parsePublicProfile(String source, String url) {
    final document = html_parser.parse(source);
    final uid = pcbetaUserIdFromUri(resolvePcbetaUri(url));
    final username = _firstNonEmpty([
      textOf(document.querySelector('#profile_content .hm h2 a')),
      textOf(document.querySelector('#spacename'))
          .replaceFirst(RegExp(r'的个人空间$'), ''),
      _titleFromDocument(document).replaceFirst(RegExp(r'的空间$'), ''),
      '远景用户',
    ]);
    final avatarUrl = _imageUrlFrom(
      document.querySelector('#profile_content .hm img'),
      url,
    );
    final domainUrl = _resolveOptionalUrl(
      document.querySelector('#domainurl')?.attributes['href'],
      url,
    );
    final visitText = textOf(document.querySelector('#statistic .mbm.xw1'));

    return PublicProfile(
      title: _firstNonEmpty([
        textOf(document.querySelector('#spacename')),
        '$username的个人空间',
      ]),
      url: url,
      username: username,
      uid: uid,
      avatarUrl: avatarUrl,
      spaceUrl: domainUrl,
      visitCount: parseCompactInt(
        RegExp(r'(\d+)\s*人来访').firstMatch(visitText)?.group(1),
      ),
      stats: _parsePublicProfileStats(document),
      profileFields: _parsePublicProfileFields(document),
      actions: _parsePublicProfileActions(document, url),
      recentThreads: _parsePublicProfileThreads(document, url),
    );
  }

  AccountPage parseDiscoverPage(String source, String url) {
    final document = html_parser.parse(source);
    final items = _parseDiscoverItems(document, url);
    return AccountPage(
      title: _firstNonEmpty([
        textOf(document.querySelector('.findbox h1, .findbox h2')),
        _titleFromDocument(document),
        '发现',
      ]),
      url: url,
      items: items.isEmpty ? _defaultDiscoverItems() : items,
    );
  }

  InfoPage parseInfoPage(String source, String url) {
    final document = html_parser.parse(source);
    final categories = _parseInfoCategories(document, url);
    final items = _parseInfoItems(document, url);
    final isPmPage = _isPmPageUrl(url);
    return InfoPage(
      title: _firstNonEmpty([
        textOf(document.querySelector('#ct .mn h1.mt')),
        _titleFromDocument(document),
        '信息',
      ]),
      url: url,
      categories: categories.isEmpty ? _defaultInfoCategories() : categories,
      items: items.isEmpty && !isPmPage
          ? _parseLooseInfoItems(document, url)
          : items,
      nextPageUrl: _nextPageUrl(document, url),
    );
  }

  List<ForumBoard> parseHomeBoards(String source) {
    final sections = parseForumHome(source, useFallback: false);
    if (sections.isNotEmpty) {
      return sections.expand((section) => section.boards).take(48).toList();
    }
    final boards = _parseLooseHomeBoards(source);
    return boards.isEmpty ? defaultBoards : boards;
  }

  List<ForumSection> parseForumHome(
    String source, {
    bool useFallback = true,
  }) {
    final document = html_parser.parse(source);
    final sections = <ForumSection>[];

    for (final root in document.querySelectorAll('div[id^="fg_"]')) {
      final titleAnchor = root.querySelector('.bm_h h2 a');
      final title = _firstNonEmpty([
        textOf(titleAnchor),
        textOf(root.querySelector('.bm_h h2')),
      ]);
      if (title.isEmpty) continue;

      final category = root.querySelector('div[id^="category_"]') ?? root;
      final boards = <String, ForumBoard>{};

      for (final cell in category.querySelectorAll('td.fl_g')) {
        final board = _parseCompactBoardCell(cell);
        if (board != null) boards[board.url] = board;
      }

      for (final row in category.querySelectorAll('tr')) {
        if (row.querySelector('td.fl_g') != null) continue;
        final board = _parseForumHomeRow(row);
        if (board != null) boards[board.url] = board;
      }

      if (boards.isEmpty) continue;
      final href = titleAnchor?.attributes['href'];
      sections.add(
        ForumSection(
          title: title,
          url: href == null
              ? null
              : resolvePcbetaUri(href, base: PcbetaUrls.forumHome).toString(),
          moderators: _cleanModerators(textOf(root.querySelector('.bm_h .y'))),
          moderatorsColorValue: _displayColorValue(
            root.querySelector('.bm_h .y a') ?? root.querySelector('.bm_h .y'),
          ),
          boards: boards.values.toList(),
        ),
      );
    }

    if (sections.isEmpty && useFallback) return defaultSections;
    return sections;
  }

  List<ForumBoard> _parseLooseHomeBoards(String source) {
    final document = html_parser.parse(source);
    final boards = <String, ForumBoard>{};

    for (final anchor in document.querySelectorAll('a[href*="forum-"]')) {
      final href = anchor.attributes['href'];
      final name = textOf(anchor);
      if (href == null || name.isEmpty) continue;
      if (!_looksLikeBoardUrl(href)) continue;
      final uri = resolvePcbetaUri(href, base: PcbetaUrls.forumHome);
      boards[uri.toString()] = ForumBoard(name: name, url: uri.toString());
    }

    if (boards.isEmpty) return defaultBoards;
    return boards.values
        .where((board) => !RegExp(r'^\d+$').hasMatch(board.name))
        .take(24)
        .toList();
  }

  ForumBoard? _parseCompactBoardCell(dom.Element cell) {
    final titleAnchor = cell.querySelector('dt a[href*="forum-"]') ??
        cell.querySelector('dt a[href*="mod=forumdisplay"]');
    final href = titleAnchor?.attributes['href'];
    final name = textOf(titleAnchor);
    if (href == null || name.isEmpty || !_looksLikeBoardUrl(href)) return null;

    final icon = _imageUrlFrom(
      cell.querySelector('.fl_icn_g img, img'),
      PcbetaUrls.forumHome,
    );
    final lastAnchor = _lastPostAnchor(cell);
    final lastText = textOf(lastAnchor);
    final lastCite = cell.querySelector('cite');
    final lastAuthorLink = lastCite?.querySelector('a');
    final lastAuthor = textOf(lastAuthorLink);
    final lastAt = _firstNonEmpty([
      textOf(lastCite).replaceAll(lastAuthor, ''),
      _lastPostTime(cell) ?? '',
    ]);

    return ForumBoard(
      name: name,
      url: resolvePcbetaUri(href, base: PcbetaUrls.forumHome).toString(),
      todayCount: _todayCount(cell),
      threadCount: _metricCount(cell, '主题'),
      postCount: _metricCount(cell, '帖数'),
      lastPostTitle: _isOnlyLastPostTime(lastText) ? null : lastText,
      lastPostUrl: _resolveOptionalUrl(
        lastAnchor?.attributes['href'],
        PcbetaUrls.forumHome,
      ),
      lastPostAt: lastAt.isEmpty ? null : lastAt,
      lastPostAuthor: lastAuthor.isEmpty ? null : lastAuthor,
      iconUrl: icon,
      nameColorValue: _displayColorValue(titleAnchor),
      lastPostTitleColorValue: _displayColorValue(lastAnchor),
      lastPostAuthorColorValue: _displayColorValue(lastAuthorLink),
    );
  }

  ForumBoard? _parseForumHomeRow(dom.Element row) {
    final titleAnchor = row.querySelector('.fl_n h2 a[href*="forum-"]') ??
        row.querySelector('.fl_n h2 a[href*="mod=forumdisplay"]') ??
        row.querySelector('.fl_ei dt a[href*="forum-"]') ??
        row.querySelector('.fl_ei dt a[href*="mod=forumdisplay"]');
    final href = titleAnchor?.attributes['href'];
    final name = textOf(titleAnchor);
    if (href == null || name.isEmpty || !_looksLikeBoardUrl(href)) return null;

    final countCell = row.querySelector('td.fl_i');
    final lastCell = row.querySelector('td.fl_by') ?? _lastDescriptionLine(row);
    final lastAnchor = _lastPostAnchor(lastCell);
    final lastCite = lastCell?.querySelector('cite');
    final lastAuthorLink = lastCite?.querySelector('a');
    final lastAuthor = textOf(lastAuthorLink);
    final lastAt = _firstNonEmpty([
      textOf(lastCite).replaceAll(lastAuthor, ''),
      _lastPostTime(lastCell) ?? '',
    ]);
    final moderatorsElement = _rowModeratorsElement(row);

    return ForumBoard(
      name: name,
      url: resolvePcbetaUri(href, base: PcbetaUrls.forumHome).toString(),
      description: textOf(row.querySelector('.fl_n p.xg2')),
      todayCount: _todayCount(row),
      threadCount: parseCompactInt(textOf(countCell?.querySelector('.xi2'))) ??
          _metricCount(row, '主题'),
      postCount: _titleCount(countCell?.querySelector('.xg1')) ??
          parseCompactInt(textOf(countCell?.querySelector('.xg1'))) ??
          _metricCount(row, '帖数'),
      lastPostTitle: textOf(lastAnchor),
      lastPostUrl: _resolveOptionalUrl(
        lastAnchor?.attributes['href'],
        PcbetaUrls.forumHome,
      ),
      lastPostAt: lastAt.isEmpty ? null : lastAt,
      lastPostAuthor: lastAuthor.isEmpty ? null : lastAuthor,
      iconUrl: _imageUrlFrom(
        row.querySelector(
          'td.fl_icn img, .fl_icn img, td.fl_icn_g img, .fl_icn_g img',
        ),
        PcbetaUrls.forumHome,
      ),
      moderators: _cleanModerators(textOf(moderatorsElement)),
      nameColorValue: _displayColorValue(titleAnchor),
      lastPostTitleColorValue: _displayColorValue(lastAnchor),
      lastPostAuthorColorValue: _displayColorValue(lastAuthorLink),
      moderatorsColorValue: _displayColorValue(
        moderatorsElement?.querySelector('a') ?? moderatorsElement,
      ),
    );
  }

  BoardPage parseBoardPage(String source, String url) {
    final document = html_parser.parse(source);
    final title = _firstNonEmpty([
      textOf(document.querySelector('h1.xs2 a')),
      _titleFromDocument(document),
      '远景论坛',
    ]);

    final threads = <String, ForumThread>{};
    for (final row in document.querySelectorAll('tbody[id^="stickthread_"]')) {
      final thread = _parseThreadRow(row, isSticky: true);
      if (thread != null) threads.putIfAbsent(thread.id, () => thread);
    }
    for (final row in document.querySelectorAll('tbody[id^="normalthread_"]')) {
      final thread = _parseThreadRow(row, isSticky: false);
      if (thread != null) threads.putIfAbsent(thread.id, () => thread);
    }

    if (threads.isEmpty) {
      for (final anchor in document.querySelectorAll(
        'a[href*="viewthread-"], a[href*="mod=viewthread"]',
      )) {
        final href = anchor.attributes['href'];
        final title = textOf(anchor);
        if (href == null || title.length < 4) continue;
        final fullUrl = resolvePcbetaUri(href, base: url).toString();
        final id = _threadIdFromUrl(fullUrl) ?? fullUrl;
        threads[id] = ForumThread(id: id, title: title, url: fullUrl);
      }
    }

    return BoardPage(
      board: ForumBoard(name: title, url: url),
      threads: threads.values.toList(),
      nextPageUrl: _nextPageUrl(document, url),
    );
  }

  ThreadDetail parseThreadDetail(String source, String url) {
    final document = html_parser.parse(source);
    final title = _firstNonEmpty([
      textOf(document.querySelector('#thread_subject')),
      _titleFromDocument(document),
      '帖子详情',
    ]);

    final statsText = textOf(document.querySelector('#postlist .hm'));
    final views = RegExp(r'查看:\s*(\d+)').firstMatch(statsText)?.group(1);
    final replies = RegExp(r'回复:\s*(\d+)').firstMatch(statsText)?.group(1);
    final accessNotice = _parseThreadAccessNotice(document);
    final poll = _parseThreadPoll(document, url);

    final posts = <ForumPost>[];
    for (final postRoot in document.querySelectorAll('div[id^="post_"]')) {
      final post = _parsePost(postRoot, url);
      if (post != null) posts.add(post);
    }

    if (posts.isEmpty) {
      for (final message in document.querySelectorAll('[id^="postmessage_"]')) {
        posts.add(
          ForumPost(
            id: message.id.replaceFirst('postmessage_', ''),
            floor: '${posts.length + 1}楼',
            author: '未知用户',
            postedAt: '',
            html: cleanHtmlFragment(message, baseUrl: url),
          ),
        );
      }
    }

    if (posts.isEmpty) {
      posts.addAll(_parseMobilePosts(document, url));
    }

    return ThreadDetail(
      title: title,
      url: url,
      posts: posts,
      poll: poll,
      titleColorValue: _displayColorValue(
        document.querySelector('#thread_subject'),
      ),
      views: parseCompactInt(views),
      replies: parseCompactInt(replies),
      nextPageUrl: _nextPageUrl(document, url),
      accessNotice: accessNotice,
    );
  }

  ThreadAccessNotice? _parseThreadAccessNotice(dom.Document document) {
    final root = document.querySelector('#messagetext') ??
        document.querySelector('.alert_error, .alert_info, .alert_right');
    final pageText = textOf(document.body);
    final hasPermissionText = pageText.contains('您需要满足以下条件') ||
        pageText.contains('无权访问') ||
        pageText.contains('没有权限') ||
        pageText.contains('权限不足');
    if (root == null && !hasPermissionText) return null;

    final title = _firstNonEmpty([
      _elementText(root?.querySelector('p')),
      _elementText(root),
      hasPermissionText ? '权限不足' : '',
    ]);
    final message = _firstNonEmpty([
      _noticeSiblingText(root),
      if (root == null) pageText,
    ]);
    final compactMessage = _cleanNoticeMessage(message, title);
    final combined = '$title $compactMessage $pageText';

    return ThreadAccessNotice(
      title: title.isEmpty ? '提示信息' : title,
      message: compactMessage.isEmpty ? title : compactMessage,
      isPermissionDenied: combined.contains('您需要满足以下条件') ||
          combined.contains('无权访问') ||
          combined.contains('没有权限') ||
          combined.contains('权限不足'),
    );
  }

  ThreadPoll? _parseThreadPoll(dom.Document document, String baseUrl) {
    final form = document.querySelector('form#poll') ??
        document.querySelector('form[name="poll"]') ??
        document.querySelector('form[action*="votepoll"]');
    if (form == null) return null;

    final options = _parsePollOptions(form);
    if (options.isEmpty) return null;

    final action = form.attributes['action'];
    final inputs = form.querySelectorAll('input[name="pollanswers[]"]');
    final info = _firstNonEmpty([
      textOf(form.querySelector('.pinf')),
      '投票',
    ]);
    final formFields = _parseFormDefaults(form)
      ..remove('pollanswers[]')
      ..remove('pollsubmit');

    return ThreadPoll(
      info: info,
      options: options,
      canVote: inputs.isNotEmpty,
      actionUrl: action == null
          ? null
          : _withAjaxFlag(resolvePcbetaUri(action, base: baseUrl)),
      formFields: formFields,
      multiple: inputs.any((input) => input.attributes['type'] == 'checkbox') ||
          info.contains('多选'),
      hasVoted: textOf(form).contains('已经投过票'),
    );
  }

  List<PollOption> _parsePollOptions(dom.Element form) {
    final rows = form.querySelectorAll('tr');
    final options = <PollOption>[];
    final seen = <String>{};

    for (var index = 0; index < rows.length; index++) {
      final row = rows[index];
      final label = row.querySelector('label[for^="option_"]');
      if (label == null) continue;

      final input = row.querySelector('input[name="pollanswers[]"]');
      final resultRow = index + 1 < rows.length &&
              rows[index + 1].querySelector('.pbr') != null
          ? rows[index + 1]
          : null;
      final id = _firstNonEmpty([
        input?.attributes['value'] ?? '',
        label.attributes['for'] ?? '',
        '${options.length + 1}',
      ]);
      if (!seen.add(id)) continue;

      options.add(
        PollOption(
          id: id,
          text: _cleanPollOptionText(textOf(label)),
          percent: _pollPercent(resultRow),
          votes: _pollVotes(resultRow),
          colorValue: _pollColorValue(resultRow),
        ),
      );
    }

    return options;
  }

  String _cleanPollOptionText(String value) {
    return value
        .replaceAll('\u00a0', ' ')
        .replaceFirst(RegExp(r'^\d+\.\s*'), '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  double? _pollPercent(dom.Element? row) {
    if (row == null) return null;
    final style = row.querySelector('.pbr')?.attributes['style'] ?? '';
    final styled = RegExp(r'width\s*:\s*([\d.]+)%', caseSensitive: false)
        .firstMatch(style)
        ?.group(1);
    final fromStyle = double.tryParse(styled ?? '');
    if (fromStyle != null) return fromStyle;
    return double.tryParse(
      RegExp(r'([\d.]+)%').firstMatch(textOf(row))?.group(1) ?? '',
    );
  }

  int? _pollVotes(dom.Element? row) {
    if (row == null) return null;
    return parseCompactInt(
      RegExp(r'\(([^()]+)\)').firstMatch(textOf(row))?.group(1),
    );
  }

  int? _pollColorValue(dom.Element? row) {
    final style = row?.querySelector('.pbr')?.attributes['style'];
    if (style == null) return null;
    final color = RegExp(
      r'background(?:-color)?\s*:\s*([^;]+)',
      caseSensitive: false,
    ).firstMatch(style)?.group(1);
    return _parseColorValue(color);
  }

  int? _todayCount(dom.Element root) {
    final today = textOf(root.querySelector('em[title="今日"]'));
    return parseCompactInt(today);
  }

  int? _metricCount(dom.Element? root, String label) {
    if (root == null) return null;
    final matcher = RegExp('$label[:：]\\s*([^,，\\s]+)');
    for (final element in root.querySelectorAll('em')) {
      final text = textOf(element);
      if (!text.contains(label)) continue;
      final titled = element.querySelector('[title]')?.attributes['title'];
      final titledCount = parseCompactInt(titled);
      if (titledCount != null) return titledCount;
      final match = matcher.firstMatch(text);
      final count = parseCompactInt(match?.group(1));
      if (count != null) return count;
    }
    for (final element in root.querySelectorAll('dd, td')) {
      final text = textOf(element);
      if (!text.contains(label)) continue;
      final match = matcher.firstMatch(text);
      final count = parseCompactInt(match?.group(1));
      if (count != null) return count;
    }
    final match = matcher.firstMatch(textOf(root));
    return parseCompactInt(match?.group(1));
  }

  int? _titleCount(dom.Element? root) {
    if (root == null) return null;
    for (final element in [root, ...root.querySelectorAll('[title]')]) {
      final count = parseCompactInt(element.attributes['title']);
      if (count != null) return count;
    }
    return null;
  }

  dom.Element? _lastPostAnchor(dom.Element? root) {
    if (root == null) return null;
    return root.querySelector('.fl_by a.xi2[href]') ??
        root.querySelector('a.xi2[href*="viewthread"]') ??
        root.querySelector('a[href*="viewthread"]') ??
        root.querySelector('a[href*="goto=lastpost"]');
  }

  String? _lastPostTime(dom.Element? root) {
    if (root == null) return null;
    final cite = textOf(root.querySelector('cite'));
    final citeTime = RegExp(r'\d{4}-\d{1,2}-\d{1,2}\s+\d{1,2}:\d{2}')
        .firstMatch(cite)
        ?.group(0);
    if (citeTime != null) return citeTime;

    final text = textOf(root);
    final prefixed =
        RegExp(r'最后发表[:：]\s*([\d-]+\s+\d{1,2}:\d{2})').firstMatch(text);
    if (prefixed != null) return prefixed.group(1);
    return RegExp(r'\d{4}-\d{1,2}-\d{1,2}\s+\d{1,2}:\d{2}')
        .firstMatch(text)
        ?.group(0);
  }

  bool _isOnlyLastPostTime(String value) {
    final normalized = value.replaceFirst(RegExp(r'^最后发表[:：]\s*'), '');
    return RegExp(r'^\d{4}-\d{1,2}-\d{1,2}\s+\d{1,2}:\d{2}$')
        .hasMatch(normalized);
  }

  dom.Element? _lastDescriptionLine(dom.Element root) {
    final lines = root.querySelectorAll('.fl_ei dd');
    return lines.isEmpty ? null : lines.last;
  }

  dom.Element? _rowModeratorsElement(dom.Element row) {
    for (final paragraph in row.querySelectorAll('.fl_n p')) {
      final text = textOf(paragraph);
      if (text.startsWith('版主:') || text.startsWith('版主：')) {
        return paragraph;
      }
    }
    return null;
  }

  String? _cleanModerators(String raw) {
    final text = raw
        .replaceFirst(RegExp(r'^分区版主[:：]\s*'), '')
        .replaceFirst(RegExp(r'^版主[:：]\s*'), '')
        .trim();
    return text.isEmpty ? null : text;
  }

  String _noticeSiblingText(dom.Element? root) {
    final parent = root?.parent;
    if (root == null || parent == null) return '';

    final children = parent.children;
    final index = children.indexOf(root);
    if (index < 0 || index + 1 >= children.length) return '';

    final parts = <String>[];
    for (final child in children.skip(index + 1)) {
      final text = _elementText(child);
      if (text.isNotEmpty) parts.add(text);
    }
    return parts.join(' ');
  }

  String _elementText(dom.Element? element) {
    if (element == null) return '';
    final clone = element.clone(true);
    for (final node in clone.querySelectorAll('script, style')) {
      node.remove();
    }
    return textOf(clone);
  }

  String _cleanNoticeMessage(String raw, String title) {
    var text = raw.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (title.isNotEmpty && text.startsWith(title)) {
      text = text.substring(title.length).trim();
    }
    text = text
        .replaceAll(RegExp(r'\[\s*点击这里返回上一页\s*\]'), '')
        .replaceAll(RegExp(r'\[\s*远景论坛.*?首页\s*\]'), '')
        .trim();
    return text;
  }

  String? _resolveOptionalUrl(String? raw, String base) {
    if (raw == null || raw.trim().isEmpty || raw.startsWith('javascript:')) {
      return null;
    }
    return resolvePcbetaUri(raw, base: base).toString();
  }

  String? _imageUrlFrom(dom.Element? image, String baseUrl) {
    if (image == null) return null;
    for (final name in [
      'data-original',
      'data-src',
      'data-lazy-src',
      'file',
      'zoomfile',
      'src',
    ]) {
      final url = _resolveOptionalUrl(image.attributes[name], baseUrl);
      if (url != null) return url;
    }
    return null;
  }

  int? _displayColorValue(dom.Element? root) {
    if (root == null) return null;
    for (final element in [root, ...root.querySelectorAll('*')]) {
      final value = _colorValueFromAttributes(element);
      if (value != null) return value;
    }
    for (final element in [root, ...root.querySelectorAll('*')]) {
      final value = _colorValueFromClasses(element);
      if (value != null) return value;
    }
    return null;
  }

  int? _colorValueFromAttributes(dom.Element element) {
    final style = element.attributes['style'];
    if (style != null) {
      final match = RegExp(
        r'(?:^|;)\s*color\s*:\s*([^;]+)',
        caseSensitive: false,
      ).firstMatch(style);
      final value = _parseColorValue(match?.group(1));
      if (value != null) return value;
    }

    for (final name in ['color', 'data-color']) {
      final value = _parseColorValue(element.attributes[name]);
      if (value != null) return value;
    }
    return null;
  }

  int? _colorValueFromClasses(dom.Element element) {
    for (final name in element.classes.map((value) => value.toLowerCase())) {
      final value = _discuzClassColors[name];
      if (value != null) return value;
    }
    return null;
  }

  int? _parseColorValue(String? raw) {
    if (raw == null) return null;
    final normalized =
        raw.trim().toLowerCase().replaceAll('!important', '').trim();
    if (normalized.isEmpty || normalized == 'inherit' || normalized == 'none') {
      return null;
    }

    final named = _namedColors[normalized];
    if (named != null) return named;

    final rgb =
        RegExp(r'^rgb\((\d+),\s*(\d+),\s*(\d+)\)$').firstMatch(normalized);
    if (rgb != null) {
      final red = int.tryParse(rgb.group(1)!);
      final green = int.tryParse(rgb.group(2)!);
      final blue = int.tryParse(rgb.group(3)!);
      if (red != null && green != null && blue != null) {
        return _argb(red, green, blue);
      }
    }

    var hex = normalized;
    if (hex.startsWith('#')) hex = hex.substring(1);
    if (hex.length == 3) {
      hex = hex.split('').map((char) => '$char$char').join();
    }
    if (!RegExp(r'^[0-9a-f]{6}$').hasMatch(hex)) return null;
    return 0xff000000 | int.parse(hex, radix: 16);
  }

  int _argb(int red, int green, int blue) {
    if (red < 0 ||
        red > 255 ||
        green < 0 ||
        green > 255 ||
        blue < 0 ||
        blue > 255) {
      return 0xff172033;
    }
    return (0xff << 24) | (red << 16) | (green << 8) | blue;
  }

  static const _namedColors = {
    'red': 0xffff0000,
    'green': 0xff008000,
    'blue': 0xff0000ff,
    'black': 0xff000000,
    'white': 0xffffffff,
    'purple': 0xff800080,
    'orange': 0xffffa500,
  };

  static const _discuzClassColors = {
    'xi1': 0xffff0000,
    'xi2': 0xff1f7fc4,
    'xg1': 0xff66758a,
    'fc-l': 0xffffa500,
    'fc-v': 0xff1f9d55,
    'fc-i': 0xff66758a,
    'fc-red': 0xffff0000,
  };

  ForumThread? _parseThreadRow(dom.Element row, {required bool isSticky}) {
    final titleAnchor = row.querySelector('a.xst') ??
        row.querySelector('th a[href*="viewthread-"]') ??
        row.querySelector('th a[href*="mod=viewthread"]');
    final href = titleAnchor?.attributes['href'];
    final title = textOf(titleAnchor);
    if (href == null || title.isEmpty) return null;

    final url = resolvePcbetaUri(href, base: PcbetaUrls.forumHome).toString();
    final id = _threadIdFromUrl(url) ??
        row.id.replaceFirst(RegExp(r'^(normal|stick)thread_'), '');

    final byCells = row.querySelectorAll('td.by');
    final authorCell = byCells.length > 1 ? byCells.first : null;
    final category = textOf(row.querySelector('th em a'));
    final authorLink = row.querySelector('th .ei a[href]') ??
        row.querySelector('th .ei a') ??
        authorCell?.querySelector('cite a');
    final infoText = textOf(row.querySelector('th .ei'));
    final infoParts = infoText
        .split(RegExp(r'[•|]'))
        .map((part) => part.trim())
        .where((part) => part.isNotEmpty)
        .toList();

    final author = _firstNonEmpty([
      textOf(authorLink),
      if (infoParts.isNotEmpty) infoParts.first,
      textOf(authorCell?.querySelector('cite a')),
    ]);
    final createdAt = _firstNonEmpty([
      if (infoParts.length > 1) infoParts[1],
      textOf(authorCell?.querySelector('em a, em span, em')),
    ]);

    int? replies;
    int? views;
    if (infoParts.length > 2 && infoParts[2].contains('/')) {
      final values = infoParts[2].split('/');
      replies = parseCompactInt(values.first);
      views = parseCompactInt(values.last);
    }
    replies ??= parseCompactInt(textOf(row.querySelector('td.num a')));
    views ??= parseCompactInt(textOf(row.querySelector('td.num em')));

    final lastCell = byCells.isEmpty ? null : byCells.last;
    final lastAuthorElement =
        lastCell?.querySelector('cite a') ?? lastCell?.querySelector('cite');

    return ForumThread(
      id: id,
      title: title,
      url: url,
      author: author.isEmpty ? null : author,
      createdAt: createdAt.isEmpty ? null : createdAt,
      lastAuthor: textOf(lastAuthorElement),
      lastReplyAt: textOf(lastCell?.querySelector('em a, em span, em')),
      titleColorValue: _displayColorValue(titleAnchor),
      authorColorValue: _displayColorValue(authorLink),
      lastAuthorColorValue: _displayColorValue(lastAuthorElement),
      category: category.isEmpty ? null : category,
      replies: replies,
      views: views,
      isSticky: isSticky,
      isLocked: row.querySelector('[title*="关闭"]') != null,
    );
  }

  ForumPost? _parsePost(dom.Element postRoot, String baseUrl) {
    final message = postRoot.querySelector('[id^="postmessage_"]');
    if (message == null) return null;

    final id = message.id.replaceFirst('postmessage_', '');
    final authorLink = postRoot.querySelector('.pls .authi a[href]') ??
        postRoot.querySelector('.authi a.xw1[href]') ??
        postRoot.querySelector('.authi .an[href]') ??
        postRoot.querySelector('a[href*="space-uid"]');
    final floorAnchor = postRoot.querySelector('[id^="postnum"]');
    final author = _firstNonEmpty([
      textOf(authorLink),
      textOf(postRoot.querySelector('.authi .an')),
      textOf(postRoot.querySelector('.pls .authi a')),
      textOf(postRoot.querySelector('a.xw1')),
      '未知用户',
    ]);
    final postedAt = _cleanPostedAt(
      textOf(postRoot.querySelector('[id^="authorposton"]')),
    );
    final floor = _firstNonEmpty([
      textOf(floorAnchor),
      id.isEmpty ? '' : '#$id',
      '楼层',
    ]);
    final avatar = _imageUrlFrom(
      postRoot.querySelector('.avatar img, .avtm img'),
      baseUrl,
    );

    return ForumPost(
      id: id,
      floor: floor,
      author: author,
      postedAt: postedAt,
      authorColorValue: _displayColorValue(authorLink),
      avatarUrl: avatar,
      authorProfileUrl: _resolveOptionalUrl(
        authorLink?.attributes['href'],
        baseUrl,
      ),
      postUrl: _resolveOptionalUrl(
        floorAnchor?.attributes['href'],
        baseUrl,
      ),
      attachments: _parsePostAttachments(postRoot, baseUrl),
      html: _cleanPostHtml(postRoot, message, baseUrl),
    );
  }

  String _cleanPostHtml(
    dom.Element postRoot,
    dom.Element message,
    String baseUrl,
  ) {
    final outsideAttachments =
        _outsideImageAttachmentContainers(postRoot, message);
    if (outsideAttachments.isEmpty) {
      return cleanHtmlFragment(message, baseUrl: baseUrl);
    }

    final wrapper = dom.Element.tag('div');
    for (final node in message.nodes) {
      wrapper.nodes.add(node.clone(true));
    }
    for (final attachment in outsideAttachments) {
      wrapper.append(attachment.clone(true));
    }
    return cleanHtmlFragment(wrapper, baseUrl: baseUrl);
  }

  List<dom.Element> _outsideImageAttachmentContainers(
    dom.Element postRoot,
    dom.Element message,
  ) {
    final containers = <dom.Element>[];
    for (final element in postRoot.querySelectorAll(
      '.pattl, .t_attach, .tattl, ignore_js_op',
    )) {
      if (_isDescendantOf(element, message)) continue;
      if (containers.any((container) => _isDescendantOf(element, container))) {
        continue;
      }
      if (!_isImageAttachmentContainer(element)) continue;
      containers.add(element);
    }
    return containers;
  }

  bool _isDescendantOf(dom.Element element, dom.Element ancestor) {
    if (identical(element, ancestor)) return true;
    var current = element.parent;
    while (current != null) {
      if (identical(current, ancestor)) return true;
      current = current.parent;
    }
    return false;
  }

  bool _isImageAttachmentContainer(dom.Element element) {
    if (_hasImageAttachmentEvidence(element)) return true;
    return element.querySelector(
          'img[zoomfile], img[file], img[data-original], '
          'img[data-src], img[data-lazy-src]',
        ) !=
        null;
  }

  List<ForumPost> _parseMobilePosts(dom.Document document, String baseUrl) {
    final roots = <dom.Element>[];
    final seen = <String>{};

    for (final selector in [
      '#postlist [id^="post_"]',
      '.postlist [id^="post_"]',
      '[id^="post_"]',
      '.postlist > .post',
      '.postlist > li',
      '.postlist > div',
      '.post',
    ]) {
      for (final root in document.querySelectorAll(selector)) {
        final message = _mobileMessageElement(root);
        if (message == null || textOf(message).isEmpty) continue;
        final key = _mobilePostKey(root, message);
        if (seen.add(key)) roots.add(root);
      }
    }

    if (roots.isEmpty) {
      for (final message in document.querySelectorAll(
        '.post_msg, .message, .postmessage, .t_msgfont',
      )) {
        if (textOf(message).isEmpty) continue;
        final root = _nearestMobilePostRoot(message);
        final key = _mobilePostKey(root, message);
        if (seen.add(key)) roots.add(root);
      }
    }

    final posts = <ForumPost>[];
    for (final root in roots) {
      final message = _mobileMessageElement(root);
      if (message == null) continue;

      final id = _mobilePostId(root, message, posts.length);
      final authorLink = root.querySelector(
        '.authi a[href], .post_user a[href], .user a[href], '
        '.avatar a[href], a[href*="space-uid"], a[href*="mod=space"]',
      );
      final floorElement = root.querySelector(
        '[id^="postnum"], .postno, .floor',
      );
      final postLinkAnchor = root.querySelector(
        '[id^="postnum"][href], .postno a[href], .floor a[href], '
        'a[href*="findpost"], a[href*="pid="]',
      );
      final avatar = _imageUrlFrom(
        root.querySelector('.avatar img, .avtm img, img.avatar'),
        baseUrl,
      );

      posts.add(
        ForumPost(
          id: id,
          floor: _firstNonEmpty([
            textOf(floorElement),
            '#${posts.length + 1}',
          ]),
          author: _firstNonEmpty([
            textOf(authorLink),
            textOf(root.querySelector('.authi, .post_user, .user')),
            'Unknown user',
          ]),
          postedAt: _cleanPostedAt(
            _firstNonEmpty([
              textOf(root.querySelector('[id^="authorposton"]')),
              textOf(root.querySelector('.authi em')),
              textOf(root.querySelector('.post_time, .time, .date')),
            ]),
          ),
          authorColorValue: _displayColorValue(authorLink),
          avatarUrl: avatar,
          authorProfileUrl: _resolveOptionalUrl(
            authorLink?.attributes['href'],
            baseUrl,
          ),
          postUrl: _resolveOptionalUrl(
            postLinkAnchor?.attributes['href'],
            baseUrl,
          ),
          attachments: _parsePostAttachments(root, baseUrl),
          html: _cleanPostHtml(root, message, baseUrl),
        ),
      );
    }

    return posts;
  }

  dom.Element? _mobileMessageElement(dom.Element root) {
    if (root.classes.contains('post_msg') ||
        root.classes.contains('message') ||
        root.classes.contains('postmessage') ||
        root.classes.contains('t_msgfont')) {
      return root;
    }
    return root.querySelector('.post_msg') ??
        root.querySelector('.message') ??
        root.querySelector('.postmessage') ??
        root.querySelector('.t_msgfont') ??
        root.querySelector('.t_fsz') ??
        root.querySelector('.pcb');
  }

  dom.Element _nearestMobilePostRoot(dom.Element element) {
    var current = element.parent;
    while (current != null && current.localName != 'body') {
      if (current.id.startsWith('post_') || current.classes.contains('post')) {
        return current;
      }
      current = current.parent;
    }
    return element;
  }

  String _mobilePostKey(dom.Element root, dom.Element message) {
    if (root.id.isNotEmpty) return root.id;
    if (message.id.isNotEmpty) return message.id;
    return '${identityHashCode(root)}:${identityHashCode(message)}';
  }

  String _mobilePostId(dom.Element root, dom.Element message, int index) {
    if (root.id.startsWith('post_')) return root.id.replaceFirst('post_', '');
    if (message.id.startsWith('postmessage_')) {
      return message.id.replaceFirst('postmessage_', '');
    }
    final href = root.querySelector('a[href*="pid="]')?.attributes['href'];
    final pid = RegExp(r'pid=(\d+)').firstMatch(href ?? '')?.group(1);
    return pid ?? 'mobile_${index + 1}';
  }

  String _cleanPostedAt(String raw) {
    return raw
        .replaceFirst(RegExp(r'^发表于\s*'), '')
        .replaceFirst(RegExp(r'^发布于\s*'), '')
        .trim();
  }

  List<PostAttachment> _parsePostAttachments(
    dom.Element postRoot,
    String baseUrl,
  ) {
    final attachments = <String, PostAttachment>{};
    for (final anchor in postRoot.querySelectorAll('a[href]')) {
      final href = anchor.attributes['href'];
      if (href == null || !_looksLikeAttachmentUrl(href)) continue;
      if (_isImageAttachmentAnchor(anchor, href)) continue;
      if (_isAimgTipDownloadAnchor(anchor)) continue;
      final title = _firstNonEmpty([
        textOf(anchor),
        anchor.attributes['title'] ?? '',
        '附件',
      ]);
      final url = resolvePcbetaUri(href, base: baseUrl).toString();
      attachments[url] = PostAttachment(
        title: _limitText(title, 80),
        url: url,
        meta: _attachmentMeta(anchor),
      );
    }
    return attachments.values.toList();
  }

  bool _looksLikeAttachmentUrl(String href) {
    if (href.startsWith('javascript:')) return false;
    return href.contains('mod=attachment') ||
        href.contains('aid=') ||
        href.contains('/attachment.php');
  }

  bool _isAimgTipDownloadAnchor(dom.Element anchor) {
    final title = textOf(anchor);
    if (!title.contains('下载附件')) return false;

    var current = anchor.parent;
    for (var depth = 0; depth < 8 && current != null; depth++) {
      if (current.classes.contains('aimg_tip')) return true;
      if (RegExp(r'^aimg_\d+_menu$').hasMatch(current.id)) return true;
      current = current.parent;
    }
    return false;
  }

  bool _isImageAttachmentAnchor(dom.Element anchor, String href) {
    if (_looksLikeImageReference(href)) return true;
    if (anchor.querySelector('img') != null) return true;
    if (_hasImageAttachmentEvidence(anchor)) return true;

    final evidenceRoot = _attachmentEvidenceRoot(anchor);
    if (evidenceRoot.querySelector('img') != null) return true;
    return _hasImageAttachmentEvidence(evidenceRoot);
  }

  dom.Element _attachmentEvidenceRoot(dom.Element anchor) {
    var current = anchor.parent;
    for (var depth = 0; depth < 5 && current != null; depth++) {
      final tag = current.localName?.toLowerCase();
      if (tag == 'dl' || tag == 'li' || tag == 'tr') return current;
      if (current.classes.contains('t_attach') ||
          current.classes.contains('tattl')) {
        return current;
      }
      current = current.parent;
    }
    return anchor;
  }

  bool _hasImageAttachmentEvidence(dom.Element element) {
    for (final value in [
      for (final name in _imageSourceAttributes) element.attributes[name] ?? '',
      element.attributes['title'] ?? '',
      element.attributes['alt'] ?? '',
      element.attributes['download'] ?? '',
      textOf(element),
    ]) {
      if (_looksLikeImageReference(value)) return true;
    }
    return false;
  }

  bool _looksLikeImageReference(String value) {
    final decoded = _decodeLoose(value).replaceAll('&amp;', '&').toLowerCase();
    final normalized = decoded.trim();
    if (normalized.isEmpty) return false;
    final path = normalized.split('?').first.split('#').first.trim();
    if (_imageExtensionAtEnd.hasMatch(path)) return true;
    return _imageExtensionAnywhere.hasMatch(normalized);
  }

  String _decodeLoose(String value) {
    try {
      return Uri.decodeFull(value);
    } on FormatException {
      return value;
    } on ArgumentError {
      return value;
    }
  }

  String? _attachmentMeta(dom.Element anchor) {
    final parent = anchor.parent;
    if (parent == null) return null;
    final text = _limitText(textOf(parent), 120);
    if (text.isEmpty || text == textOf(anchor)) return null;
    return text;
  }

  String? _nextPageUrl(dom.Document document, String base) {
    final next = document.querySelector('.pg a.nxt') ??
        document.querySelector('#autopbn[rel]');
    final href = next?.attributes['href'] ?? next?.attributes['rel'];
    if (href == null || href.isEmpty || href == 'javascript:;') return null;
    return resolvePcbetaUri(href, base: base).toString();
  }

  List<InfoCategory> _parseInfoCategories(dom.Document document, String url) {
    final categories = <InfoCategory>[];
    final seen = <String>{};
    final roots = [
      ...document.querySelectorAll('.appl .tbn li a[href]'),
      ...document.querySelectorAll('#ct .mn .tb li a[href]'),
    ];

    for (final anchor in roots) {
      final href = anchor.attributes['href'];
      final title = textOf(anchor);
      if (href == null || title.isEmpty) continue;
      if (!_looksLikeInfoCategory(title, href)) continue;
      final resolved = resolvePcbetaUri(href, base: url).toString();
      final id = _infoCategoryId(title, resolved);
      if (!seen.add(id)) continue;
      categories.add(InfoCategory(id: id, title: title, url: resolved));
    }

    return _mergeInfoCategories(categories);
  }

  List<InfoCategory> _mergeInfoCategories(List<InfoCategory> parsed) {
    final byId = {for (final category in parsed) category.id: category};
    return [
      for (final category in _defaultInfoCategories())
        byId[category.id] ?? category,
    ];
  }

  List<InfoCategory> _defaultInfoCategories() {
    return const [
      InfoCategory(
        id: 'pm',
        title: '消息',
        url: PcbetaUrls.pm,
      ),
      InfoCategory(
        id: 'all',
        title: '全部提醒',
        url: PcbetaUrls.notice,
      ),
      InfoCategory(
        id: 'mypost',
        title: '我的帖子',
        url: 'https://i.pcbeta.com/home.php?mod=space&do=notice&view=mypost',
      ),
      InfoCategory(
        id: 'interactive',
        title: '坛友互动',
        url:
            'https://i.pcbeta.com/home.php?mod=space&do=notice&view=interactive',
      ),
      InfoCategory(
        id: 'system',
        title: '系统提醒',
        url: 'https://i.pcbeta.com/home.php?mod=space&do=notice&view=system',
      ),
      InfoCategory(
        id: 'app',
        title: '应用提醒',
        url: 'https://i.pcbeta.com/home.php?mod=space&do=notice&view=app',
      ),
    ];
  }

  bool _looksLikeInfoCategory(String title, String href) {
    if (href.startsWith('javascript:')) return false;
    final normalized = title.trim();
    const titles = {
      '消息',
      '全部提醒',
      '我的帖子',
      '坛友互动',
      '好友互动',
      '系统提醒',
      '应用提醒',
    };
    return titles.contains(normalized);
  }

  String _infoCategoryId(String title, String url) {
    final normalized = title.trim();
    if (normalized == '消息' || url.contains('do=pm')) return 'pm';
    if (normalized == '全部提醒') return 'all';
    if (normalized == '我的帖子' || url.contains('view=mypost')) {
      return 'mypost';
    }
    if (normalized == '坛友互动' ||
        normalized == '好友互动' ||
        url.contains('view=interactive')) {
      return 'interactive';
    }
    if (normalized == '系统提醒' || url.contains('view=system')) {
      return 'system';
    }
    if (normalized == '应用提醒' || url.contains('view=app')) return 'app';
    return normalized;
  }

  List<InfoItem> _parseInfoItems(dom.Document document, String url) {
    if (_isPmPageUrl(url)) return _parsePmItems(document, url);

    final items = <InfoItem>[];
    for (final root
        in document.querySelectorAll('.nts > dl, dl[id^="notice_"]')) {
      final item = _parseInfoItem(root, url);
      if (item != null) items.add(item);
    }
    if (items.isNotEmpty) return items;

    return _parsePmItems(document, url);
  }

  bool _isPmPageUrl(String url) {
    final normalized = url.replaceAll('&amp;', '&');
    return normalized.contains('do=pm') ||
        normalized.contains('mod=spacecp&ac=pm');
  }

  InfoItem? _parseInfoItem(dom.Element root, String url) {
    final body = root.querySelector('.ntc_body') ?? root.querySelector('dd');
    if (body == null) return null;

    final bodyText = textOf(body);
    if (bodyText.isEmpty) return null;
    final anchors = body.querySelectorAll('a[href]');
    final actorAnchor = anchors.cast<dom.Element?>().firstWhere(
          (anchor) =>
              anchor != null &&
              !_isNoticeActionAnchor(anchor) &&
              _looksLikeProfileUrl(anchor.attributes['href'] ?? ''),
          orElse: () => null,
        );
    final viewAnchor = anchors.cast<dom.Element?>().firstWhere(
          (anchor) => anchor != null && _isNoticeViewAnchor(anchor),
          orElse: () => null,
        );
    final targetAnchor = anchors.cast<dom.Element?>().firstWhere(
          (anchor) =>
              anchor != null &&
              anchor != actorAnchor &&
              !_isNoticeActionAnchor(anchor),
          orElse: () => null,
        );
    final avatar = root.querySelector('.avt img, img')?.attributes['src'];
    final ignore = root.querySelector('a[id^="a_note_"], a[title="屏蔽"]');
    final time = textOf(root.querySelector('dt .xg1, .xg1.xw0, time'));
    final id = _firstNonEmpty([
      root.attributes['notice'] ?? '',
      root.id.replaceFirst('notice_', ''),
      '${time}_${bodyText.hashCode}',
    ]);

    return InfoItem(
      id: id,
      time: time,
      summary: _noticeSummary(body, actorAnchor, targetAnchor, viewAnchor),
      actor: textOf(actorAnchor).isEmpty ? null : textOf(actorAnchor),
      actorUrl: _resolveOptionalUrl(actorAnchor?.attributes['href'], url),
      avatarUrl: _resolveOptionalUrl(avatar, url),
      targetTitle: textOf(targetAnchor).isEmpty ? null : textOf(targetAnchor),
      targetUrl: _resolveOptionalUrl(targetAnchor?.attributes['href'], url),
      viewUrl: _resolveOptionalUrl(
        viewAnchor?.attributes['href'] ?? targetAnchor?.attributes['href'],
        url,
      ),
      ignoreUrl: _resolveOptionalUrl(ignore?.attributes['href'], url),
      iconHint: _infoIconHint(bodyText),
    );
  }

  bool _isNoticeViewAnchor(dom.Element anchor) {
    return textOf(anchor).replaceAll('›', '').trim() == '查看';
  }

  bool _isNoticeActionAnchor(dom.Element anchor) {
    final text = textOf(anchor).replaceAll('›', '').trim();
    return text == '查看' || text == '屏蔽';
  }

  bool _looksLikeProfileUrl(String href) {
    return href.contains('space-uid') ||
        href.contains('mod=space&uid=') ||
        href.contains('uid=');
  }

  String _noticeSummary(
    dom.Element body,
    dom.Element? actorAnchor,
    dom.Element? targetAnchor,
    dom.Element? viewAnchor,
  ) {
    var summary = textOf(body);
    for (final text in [
      textOf(actorAnchor),
      textOf(targetAnchor),
      textOf(viewAnchor),
    ]) {
      if (text.isNotEmpty) {
        summary = summary.replaceFirst(text, '').trim();
      }
    }
    summary = summary
        .replaceAll(RegExp(r'\s+'), ' ')
        .replaceAll(RegExp(r'^[，,、\s]+'), '')
        .trim();
    return summary.isEmpty ? textOf(body) : _limitText(summary, 120);
  }

  List<InfoItem> _parsePmItems(dom.Document document, String url) {
    final items = <InfoItem>[];
    final seen = <String>{};
    for (final root in document.querySelectorAll(
      'dl[id^="pmlist_"], .pmlist > dl',
    )) {
      final item = _parsePmItem(root, url);
      if (item == null || !seen.add(item.id)) continue;
      items.add(item);
    }
    if (items.isNotEmpty) return items;

    for (final root in document.querySelectorAll('.pmlist li')) {
      final item = _parsePmItem(root, url);
      if (item == null || !seen.add(item.id)) continue;
      items.add(item);
    }
    return items;
  }

  InfoItem? _parsePmItem(dom.Element root, String url) {
    final content = root.querySelector('.pm_c') ?? root;
    final text = textOf(root);
    if (text.isEmpty) return null;
    final actorAnchor = content.querySelector('a.xw1[href]') ??
        root.querySelector('.avt a[href], a[href*="space-uid"]');
    final viewAnchor = root.querySelector(
      'a[href*="do=pm"][href*="subop=view"], a[id^="pmlist_"][href]',
    );
    final avatar = root.querySelector('img')?.attributes['src'];
    final time = textOf(content.querySelector('.xg1, .xg2, time'));
    final summary = _pmSummary(content);
    final id = _firstNonEmpty([
      root.id.replaceFirst('pmlist_', ''),
      viewAnchor?.attributes['href'] ?? '',
      '${summary.hashCode}',
    ]);

    return InfoItem(
      id: id,
      time: time,
      summary: _limitText(summary, 120),
      actor: textOf(actorAnchor).isEmpty ? null : textOf(actorAnchor),
      actorUrl: _resolveOptionalUrl(actorAnchor?.attributes['href'], url),
      avatarUrl: _resolveOptionalUrl(avatar, url),
      viewUrl: _resolveOptionalUrl(viewAnchor?.attributes['href'], url),
      iconHint: 'pm',
    );
  }

  String _pmSummary(dom.Element content) {
    final clone = content.clone(true);
    for (final selector in [
      '.pm_o',
      '.p_pop',
      '.o',
      '.xg1',
      '.xg2',
      'input',
      'button',
      'script',
    ]) {
      clone.querySelectorAll(selector).forEach((node) => node.remove());
    }

    var summary = textOf(clone);
    summary = summary
        .replaceFirst(RegExp(r'^.*?说\s*[:：]\s*'), '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    return summary.isEmpty ? textOf(content) : summary;
  }

  PrivateMessageEntry? _parsePrivateMessageEntry(
    dom.Element root,
    String url,
  ) {
    final content = root.querySelector('dd.ptm') ??
        root.querySelector('.pm_c') ??
        root.querySelector('dd') ??
        root;
    final bodyText = textOf(content);
    if (bodyText.isEmpty) return null;

    final authorAnchor = content.querySelector('a.xw1[href]') ??
        root.querySelector('.avt a[href], a[href*="space-uid"]');
    final author = _firstNonEmpty([textOf(authorAnchor), '远景用户']);
    final time = textOf(content.querySelector('.xg1, .xg2, time'));
    final avatar = _imageUrlFrom(
      root.querySelector('.avt img, dd.m img, img'),
      url,
    );
    final id = _firstNonEmpty([
      root.id.replaceFirst('pmlist_', ''),
      '${author}_${time}_${bodyText.hashCode}',
    ]);

    final body = content.clone(true);
    for (final selector in [
      'a.xw1',
      '.xg1',
      '.xg2',
      '.pm_o',
      '.p_pop',
      '.o',
      'input',
      'button',
      'script',
      'style',
    ]) {
      body.querySelectorAll(selector).forEach((node) => node.remove());
    }

    final html = cleanHtmlFragment(body, baseUrl: url).trim();
    return PrivateMessageEntry(
      id: id,
      author: author,
      authorUrl: _resolveOptionalUrl(authorAnchor?.attributes['href'], url),
      avatarUrl: avatar,
      time: time.isEmpty ? null : time,
      html: html.isEmpty ? bodyText : html,
    );
  }

  PrivateMessageFormInfo? _parsePrivateMessageForm(
    dom.Document document,
    String url, {
    bool compose = false,
  }) {
    final form = compose
        ? document.querySelector('form[id^="pmform"]') ??
            document.querySelector('form[action*="ac=pm"]')
        : document.querySelector('form#pmform') ??
            document.querySelector(
              'form[action*="ac=pm"][action*="op=send"]',
            );
    final action = form?.attributes['action'];
    if (form == null || action == null || action.trim().isEmpty) return null;

    final fields = _parseFormDefaults(form)
      ..remove('message')
      ..remove('username');
    final recipientName = _firstNonEmpty([
      form.querySelector('input[name="username"]')?.attributes['value'] ?? '',
      textOf(document.querySelector('.tbmu .xw1 a[href]')),
    ]);

    return PrivateMessageFormInfo(
      pageUrl: url,
      actionUrl: _withAjaxFlag(resolvePcbetaUri(action, base: url)),
      formFields: fields,
      recipientName: recipientName.isEmpty ? null : recipientName,
    );
  }

  List<AccountField> _parsePublicProfileStats(dom.Document document) {
    final fields = <AccountField>[];
    final seen = <String>{};
    final root = document.querySelector('#statistic_content') ??
        document.querySelector('#statistic');
    if (root == null) return fields;

    for (final item in root.querySelectorAll('li')) {
      final text = textOf(item);
      final match = RegExp(r'^([^:：]+)[:：]\s*(.+)$').firstMatch(text);
      final label = _cleanLabel(match?.group(1) ?? '');
      final value = _firstNonEmpty([
        textOf(item.querySelector('a')),
        match?.group(2) ?? '',
      ]);
      if (label.isEmpty || value.isEmpty || !seen.add(label)) continue;
      fields.add(AccountField(label: label, value: value));
    }
    return fields;
  }

  List<AccountField> _parsePublicProfileFields(dom.Document document) {
    final fields = <AccountField>[];
    final seen = <String>{};
    for (final item in document.querySelectorAll('#personalinfo #pprl li')) {
      final label = _cleanLabel(textOf(item.querySelector('em')));
      final value = textOf(item)
          .replaceFirst(textOf(item.querySelector('em')), '')
          .trim();
      if (label.isEmpty || value.isEmpty || !seen.add(label)) continue;
      fields.add(AccountField(label: label, value: value));
    }
    return fields;
  }

  List<AccountPageItem> _parsePublicProfileActions(
    dom.Document document,
    String baseUrl,
  ) {
    final actions = <AccountPageItem>[];
    final seen = <String>{};
    for (final anchor
        in document.querySelectorAll('#profile_content ul a[href]')) {
      final title = textOf(anchor);
      final href = anchor.attributes['href'];
      if (title.isEmpty || href == null || href.startsWith('javascript:')) {
        continue;
      }
      final url = resolvePcbetaUri(href, base: baseUrl).toString();
      if (!seen.add('$title|$url')) continue;
      actions.add(AccountPageItem(title: title, url: url));
    }
    return actions;
  }

  List<AccountPageItem> _parsePublicProfileThreads(
    dom.Document document,
    String baseUrl,
  ) {
    final threads = <AccountPageItem>[];
    final seen = <String>{};
    for (final anchor in document.querySelectorAll('#thread_content a[href]')) {
      final title = textOf(anchor);
      final href = anchor.attributes['href'];
      if (title.isEmpty || href == null) continue;
      final url = resolvePcbetaUri(href, base: baseUrl).toString();
      if (!seen.add(url)) continue;
      threads.add(AccountPageItem(title: _limitText(title, 80), url: url));
    }
    return threads;
  }

  List<InfoItem> _parseLooseInfoItems(dom.Document document, String url) {
    final root = document.querySelector('#ct .mn') ?? document.body;
    if (root == null) return const [];

    final items = <InfoItem>[];
    for (final row in root.querySelectorAll('li, tr, dl')) {
      final text = textOf(row);
      if (text.length < 6) continue;
      final anchor = row.querySelector('a[href]');
      items.add(
        InfoItem(
          id: row.id.isEmpty ? '${items.length}_${text.hashCode}' : row.id,
          time: textOf(row.querySelector('.xg1, .xg2, time')),
          summary: _limitText(text, 120),
          targetTitle: textOf(anchor).isEmpty ? null : textOf(anchor),
          targetUrl: _resolveOptionalUrl(anchor?.attributes['href'], url),
          viewUrl: _resolveOptionalUrl(anchor?.attributes['href'], url),
          iconHint: _infoIconHint(text),
        ),
      );
      if (items.length >= 40) break;
    }
    return items;
  }

  String _infoIconHint(String text) {
    if (text.contains('消息') || text.contains('短消息')) return 'pm';
    if (text.contains('审核')) return 'review';
    if (text.contains('系统')) return 'system';
    if (text.contains('好友') || text.contains('互动')) return 'interactive';
    if (text.contains('回复') || text.contains('帖子') || text.contains('主题')) {
      return 'post';
    }
    if (text.contains('应用')) return 'app';
    return 'notice';
  }

  List<AccountPageItem> _parseDiscoverItems(
    dom.Document document,
    String baseUrl,
  ) {
    final root = document.querySelector('.findbox');
    if (root == null) return const [];

    final items = <AccountPageItem>[];
    final seen = <String>{};
    for (final anchor in root.querySelectorAll('a[href]')) {
      final href = anchor.attributes['href'];
      final title = textOf(anchor);
      if (href == null || href.startsWith('javascript:') || title.isEmpty) {
        continue;
      }

      final resolved = resolvePcbetaUri(href, base: baseUrl).toString();
      final key = '$title|$resolved';
      if (!seen.add(key)) continue;
      items.add(
        AccountPageItem(
          title: _limitText(title, 48),
          subtitle: _discoverSubtitle(title, resolved),
          url: resolved,
        ),
      );
    }
    return items;
  }

  List<AccountPageItem> _defaultDiscoverItems() {
    return const [
      AccountPageItem(
        title: '任务中心',
        subtitle: '每日任务和论坛奖励',
        url: PcbetaUrls.task,
      ),
      AccountPageItem(
        title: '道具商店',
        subtitle: '浏览论坛道具',
        url: PcbetaUrls.magic,
      ),
      AccountPageItem(
        title: '勋章中心',
        subtitle: '查看可获得的论坛勋章',
        url: PcbetaUrls.medal,
      ),
    ];
  }

  String? _discoverSubtitle(String title, String url) {
    if (url.contains('mod=task') || title.contains('任务')) {
      return '每日任务和论坛奖励';
    }
    if (url.contains('mod=magic') || title.contains('道具')) {
      return '浏览论坛道具';
    }
    if (url.contains('mod=medal') || title.contains('勋章')) {
      return '查看可获得的论坛勋章';
    }
    return null;
  }

  List<AccountPageItem> _parseAccountPageItems(
    dom.Document document,
    String baseUrl,
  ) {
    final root = document.querySelector('#ct .mn') ??
        document.querySelector('#ct') ??
        document.body;
    if (root == null) return const [];

    final items = <AccountPageItem>[];
    final seen = <String>{};
    for (final anchor in root.querySelectorAll('a[href]')) {
      final title = textOf(anchor);
      final href = anchor.attributes['href'];
      if (href == null || !_isUsefulAccountLink(title, href)) continue;
      final resolved = resolvePcbetaUri(href, base: baseUrl).toString();
      final key = '$title|$resolved';
      if (!seen.add(key)) continue;

      final parentText = _limitText(textOf(anchor.parent), 96);
      final subtitle =
          parentText == title || parentText.isEmpty ? null : parentText;
      items.add(
        AccountPageItem(
          title: _limitText(title, 48),
          subtitle: subtitle,
          url: resolved,
        ),
      );
      if (items.length >= 40) return items;
    }

    for (final row in root.querySelectorAll('tr')) {
      final cells = row
          .querySelectorAll('th, td')
          .map(textOf)
          .where((text) => text.isNotEmpty)
          .toList();
      if (cells.length < 2) continue;
      final title = _limitText(cells.first, 48);
      final subtitle = _limitText(cells.skip(1).join(' · '), 120);
      if (title.isEmpty || subtitle.isEmpty) continue;
      if (!seen.add('$title|$subtitle')) continue;
      items.add(AccountPageItem(title: title, subtitle: subtitle));
      if (items.length >= 40) return items;
    }

    return items;
  }

  String _parseCenterUsername(dom.Document? document) {
    if (document == null) return '';
    return _firstNonEmpty([
      textOf(document.querySelector('.userinfo .name')),
      textOf(document.querySelector('.avatar_bg .name')),
      textOf(document.querySelector('h2.name')),
    ]);
  }

  String? _parseCenterAvatarUrl(dom.Document? document, String baseUrl) {
    if (document == null) return null;
    return _imageUrlFrom(
          document.querySelector(
            '.userinfo .avatar img, .avatar_bg img, .avtm img, .avt img',
          ),
          baseUrl,
        ) ??
        PcbetaUrls.defaultAvatar;
  }

  List<AccountField> _parseCenterCreditFields(dom.Document? document) {
    if (document == null) return const [];

    final fields = <AccountField>[];
    final seen = <String>{};
    for (final item in document.querySelectorAll('.user_box li')) {
      final value = textOf(item.querySelector('span'));
      final label = textOf(item).replaceFirst(value, '').trim();
      if (label.isEmpty || value.isEmpty || !seen.add(label)) continue;
      fields.add(AccountField(label: label, value: value));
    }
    return fields;
  }

  List<AccountField> _parseCenterProfileFields(dom.Document? document) {
    if (document == null) return const [];

    final fields = <AccountField>[];
    final seen = <String>{};
    for (final item in document.querySelectorAll('.myinfo_list li')) {
      if (item.querySelector('b') != null) continue;
      final value = textOf(item.querySelector('span'));
      if (value.isEmpty) continue;
      final label = _cleanLabel(ownText(item));
      if (label.isEmpty || !_isUsefulProfileLabel(label)) continue;
      if (!seen.add(label)) continue;
      fields.add(AccountField(label: label, value: value));
    }
    return fields;
  }

  List<AccountShortcut> _parseCenterShortcuts(
    dom.Document? document,
    String baseUrl,
  ) {
    if (document == null) return const [];

    final shortcuts = <AccountShortcut>[];
    final seen = <String>{};
    for (final anchor
        in document.querySelectorAll('.myinfo_list_ico a[href]')) {
      final title = textOf(anchor);
      final href = anchor.attributes['href'];
      if (title.isEmpty || href == null || href.startsWith('javascript:')) {
        continue;
      }
      final resolved = resolvePcbetaUri(href, base: baseUrl).toString();
      final normalizedTitle = _normalizeAccountShortcutTitle(title);
      final key = '$normalizedTitle|$resolved';
      if (!seen.add(key)) continue;
      shortcuts.add(
        AccountShortcut(
          title: normalizedTitle,
          subtitle: _accountShortcutSubtitle(normalizedTitle, resolved),
          url: resolved,
        ),
      );
    }

    final merged = <AccountShortcut>[
      ...shortcuts,
      for (final fallback in _defaultAccountShortcuts())
        if (!shortcuts.any((item) => item.title == fallback.title)) fallback,
    ];
    return merged.where((shortcut) {
      final title = shortcut.title;
      return !title.contains('消息') &&
          !title.contains('提醒') &&
          !title.contains('个人资料');
    }).toList();
  }

  List<ProfileEditField> _parseProfileEditFields(dom.Element form) {
    final fields = <ProfileEditField>[];
    final seen = <String>{};
    for (final row in form.querySelectorAll('tr[id^="tr_"], tr')) {
      final field = _parseProfileEditField(row);
      if (field == null || !seen.add(field.name)) continue;
      fields.add(field);
    }
    return fields;
  }

  ProfileEditField? _parseProfileEditField(dom.Element row) {
    final control = _firstEditableProfileControl(row);
    if (control == null) return null;
    final name = control.attributes['name']?.trim();
    if (name == null || name.isEmpty || !_isEditableProfileField(name)) {
      return null;
    }

    final label = _cleanLabel(textOf(row.querySelector('th')));
    if (label.isEmpty) return null;
    final help = textOf(row.querySelector('p.d'));
    if (control.localName == 'select') {
      final options = _parseSelectOptions(control);
      if (options.isEmpty) return null;
      return ProfileEditField(
        name: name,
        label: label,
        value: _selectedValue(control),
        type: ProfileEditFieldType.select,
        options: options,
        help: help.isEmpty ? null : help,
      );
    }

    return ProfileEditField(
      name: name,
      label: label,
      value: control.attributes['value'] ?? '',
      type: ProfileEditFieldType.text,
      help: help.isEmpty ? null : help,
    );
  }

  dom.Element? _firstEditableProfileControl(dom.Element row) {
    for (final control in row.querySelectorAll('input[name], select[name]')) {
      final name = control.attributes['name'] ?? '';
      final type = (control.attributes['type'] ?? 'text').toLowerCase();
      if (type == 'hidden' || type == 'submit' || type == 'button') continue;
      if (_isEditableProfileField(name)) return control;
    }
    return null;
  }

  bool _isEditableProfileField(String name) {
    const editable = {
      'gender',
      'realname',
      'lookingfor',
      'affectivestatus',
      'bloodtype',
      'birthyear',
      'birthmonth',
      'birthday',
    };
    return editable.contains(name);
  }

  List<ProfileEditOption> _parseSelectOptions(dom.Element select) {
    final options = <ProfileEditOption>[];
    final seen = <String>{};
    for (final option in select.querySelectorAll('option')) {
      final value = option.attributes['value'] ?? '';
      final label = textOf(option);
      if (label.isEmpty || !seen.add(value)) continue;
      options.add(ProfileEditOption(value: value, label: label));
    }
    return options;
  }

  String _selectedValue(dom.Element select) {
    final selected = select.querySelector('option[selected]');
    final first = select.querySelector('option');
    return selected?.attributes['value'] ?? first?.attributes['value'] ?? '';
  }

  List<AccountField> _mergeAccountFields(
    List<AccountField> primary,
    List<AccountField> fallback,
  ) {
    final fields = <AccountField>[];
    final seen = <String>{};
    for (final field in [...primary, ...fallback]) {
      if (field.label.trim().isEmpty || field.value.trim().isEmpty) continue;
      if (!seen.add(field.label)) continue;
      fields.add(field);
    }
    return fields;
  }

  String _fieldValue(List<AccountField> fields, String label) {
    for (final field in fields) {
      if (field.label == label) return field.value;
    }
    return '';
  }

  List<AccountShortcut> _defaultAccountShortcuts() {
    return const [
      AccountShortcut(
        title: '我的主题',
        subtitle: '查看自己发布的主题',
        url: 'https://i.pcbeta.com/home.php?mod=space&do=thread&view=me',
      ),
      AccountShortcut(
        title: '我的收藏',
        subtitle: '帖子、板块与文章收藏',
        url: 'https://i.pcbeta.com/home.php?mod=space&do=favorite&view=me',
      ),
      AccountShortcut(
        title: '消息提醒',
        subtitle: '查看站内消息和提醒',
        url: 'https://i.pcbeta.com/home.php?mod=space&do=notice',
      ),
      AccountShortcut(
        title: '任务',
        subtitle: '查看可申请与已完成任务',
        url: PcbetaUrls.task,
      ),
      AccountShortcut(
        title: '我的好友',
        subtitle: '查看好友与互动',
        url: 'https://i.pcbeta.com/home.php?mod=space&do=friend',
      ),
      AccountShortcut(
        title: '个人资料',
        subtitle: '查看资料与账户设置',
        url: 'https://i.pcbeta.com/home.php?mod=spacecp',
      ),
    ];
  }

  String _normalizeAccountShortcutTitle(String title) {
    final normalized = title.replaceAll(RegExp(r'\s+'), '').trim();
    if (normalized == '我的帖子') return '我的主题';
    if (normalized == '私信' || normalized == '提醒') return '消息提醒';
    return title.trim();
  }

  String _accountShortcutSubtitle(String title, String url) {
    if (title.contains('主题') || url.contains('do=thread')) {
      return '查看自己发布的主题';
    }
    if (title.contains('日志') || url.contains('do=blog')) {
      return '查看自己的日志';
    }
    if (title.contains('收藏') || url.contains('do=favorite')) {
      return '帖子、板块与文章收藏';
    }
    if (title.contains('消息') ||
        title.contains('提醒') ||
        url.contains('do=notice') ||
        url.contains('do=pm')) {
      return '查看站内消息和提醒';
    }
    if (title.contains('好友') || url.contains('do=friend')) {
      return '查看好友与互动';
    }
    if (title.contains('任务') || url.contains('mod=task')) {
      return '查看可申请与已完成任务';
    }
    return '打开个人中心入口';
  }

  List<AccountField> _parseProfileFields(String source) {
    final document = html_parser.parse(source);
    final fields = <AccountField>[];
    final seen = <String>{};

    for (final row in document.querySelectorAll('tr')) {
      final label = _cleanLabel(textOf(row.querySelector('th')));
      final value = textOf(row.querySelector('td'));
      if (label.isEmpty || value.isEmpty) continue;
      if (!_isUsefulProfileLabel(label)) continue;
      if (!seen.add(label)) continue;
      fields.add(AccountField(label: label, value: value));
      if (fields.length >= 8) break;
    }

    return fields;
  }

  List<AccountField> _parseCreditFields(String source) {
    final document = html_parser.parse(source);
    final fields = <AccountField>[];
    final bodyText = textOf(document.body);

    const labels = ['PB币', '威望', '贡献', '技术', '活跃', '积分'];
    for (final label in labels) {
      var value = '';
      for (final element in document.querySelectorAll('li, p, span, div')) {
        final text = textOf(element);
        final match = RegExp('$label[:：]\\s*([^\\s]+)').firstMatch(text);
        if (match != null) {
          value = match.group(1) ?? '';
          break;
        }
      }
      value = value.isEmpty
          ? RegExp('$label[:：]\\s*([^\\s]+)').firstMatch(bodyText)?.group(1) ??
              ''
          : value;
      if (value.isNotEmpty) {
        fields.add(AccountField(label: label, value: value));
      }
    }

    return fields;
  }

  String? _parseGroupName(dom.Document document) {
    final text = textOf(document.body);
    final match = RegExp(
      r'我的主用户组\s*[-－:：]\s*(.+?)(?=\s+积分[:：]|\s+您升级|$)',
    ).firstMatch(text);
    return match?.group(1)?.trim();
  }

  String? _parseGroupProgress(dom.Document document) {
    final text = textOf(document.body);
    final upgrade = RegExp(r'您升级到此用户组还需积分\s*\d+').firstMatch(text);
    final score = RegExp(r'积分[:：]\s*\d+').firstMatch(text);
    return _firstNonEmpty([
      upgrade?.group(0) ?? '',
      score?.group(0) ?? '',
    ]);
  }

  bool _isUsefulProfileLabel(String label) {
    const labels = {
      'UID',
      '用户组',
      '用户名',
      '性别',
      '居住地',
      '真实姓名',
      '交友目的',
      '毕业学校',
      '学历',
      '情感状态',
      '血型',
      '生日',
      '出生地',
      '注册时间',
      '最后访问',
    };
    return labels.contains(label);
  }

  String _cleanLabel(String value) {
    return value
        .replaceAll(RegExp(r'[:：]\s*$'), '')
        .replaceAll('&nbsp;', ' ')
        .trim();
  }

  bool _isUsefulAccountLink(String title, String href) {
    if (title.length < 2 || href.isEmpty || href.startsWith('javascript:')) {
      return false;
    }
    const ignoredTitles = {
      '首页',
      '论坛',
      '搜索',
      '高级搜索',
      '快捷导航',
      '我的',
      '设置',
      '退出',
      '返回',
      '顶部',
      '上一页',
      '下一页',
    };
    if (ignoredTitles.contains(title)) return false;
    if (RegExp(r'^\d+$').hasMatch(title)) return false;
    return href.contains('home.php') ||
        href.contains('space-uid') ||
        href.contains('viewthread') ||
        href.contains('forum.php') ||
        href.contains('search.php');
  }

  String _limitText(String value, int maxLength) {
    final normalized = value.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (normalized.length <= maxLength) return normalized;
    return '${normalized.substring(0, maxLength - 1)}…';
  }

  String? _threadIdFromUrl(String url) {
    return RegExp(r'(?:viewthread-|tid=)(\d+)').firstMatch(url)?.group(1);
  }

  String? _fidFromBoardPage(String source, String url) {
    final queryFid = Uri.tryParse(url)?.queryParameters['fid'];
    if (queryFid != null && RegExp(r'^\d+$').hasMatch(queryFid)) {
      return queryFid;
    }

    final staticFid =
        RegExp(r'forum-(\d+)-\d+\.html').firstMatch(url)?.group(1);
    if (staticFid != null) return staticFid;

    return RegExp(r'''(?:fid|forumfid)["']?\s*[:=]\s*["']?(\d+)''')
        .firstMatch(source)
        ?.group(1);
  }

  List<ThreadTypeOption> _parseThreadTypeOptions(dom.Element form) {
    final select = form.querySelector('select[name="typeid"]');
    if (select == null) return const [];

    final options = <ThreadTypeOption>[];
    final seen = <String>{};
    for (final option in select.querySelectorAll('option')) {
      final value = option.attributes['value'] ?? '';
      final label = textOf(option);
      if (label.isEmpty || !seen.add(value)) continue;
      options.add(ThreadTypeOption(value: value, label: label));
    }
    return options;
  }

  String? _submittedThreadUrl(String source, String baseUrl) {
    final direct = RegExp(
      r'''https?://[^"'<>\s]+(?:viewthread-\d+-\d+-\d+\.html|forum\.php\?mod=viewthread[^"'<>\s]*)''',
      caseSensitive: false,
    ).firstMatch(source)?.group(0);
    if (direct != null) {
      return resolvePcbetaUri(direct, base: baseUrl).toString();
    }

    final relative = RegExp(
      r'''(?:viewthread-\d+-\d+-\d+\.html|forum\.php\?mod=viewthread[^"'<>\s]*)''',
      caseSensitive: false,
    ).firstMatch(source)?.group(0);
    if (relative != null) {
      return resolvePcbetaUri(relative, base: baseUrl).toString();
    }

    final tid = RegExp(r'''(?:tid=|tid['"]?\s*[:=]\s*['"]?)(\d+)''')
        .firstMatch(source)
        ?.group(1);
    if (tid == null) return null;
    return resolvePcbetaUri(
      'forum.php?mod=viewthread&tid=$tid',
      base: baseUrl,
    ).toString();
  }

  bool _looksLikeBoardUrl(String href) {
    return RegExp(r'forum-[A-Za-z0-9_]+-\d+\.html').hasMatch(href);
  }

  String _titleFromDocument(dom.Document document) {
    final title = textOf(document.querySelector('title'));
    if (title.isEmpty) return '';
    return title.split(' - ').first.trim();
  }

  String _firstNonEmpty(Iterable<String> values) {
    for (final value in values) {
      if (value.trim().isNotEmpty) return value.trim();
    }
    return '';
  }

  String _normalizeSubmitText(String value) {
    final cdata = RegExp(r'<!\[CDATA\[(.*?)\]\]>', dotAll: true)
        .firstMatch(value)
        ?.group(1);
    final raw = cdata ?? value;
    return (html_parser.parseFragment(raw).text ?? raw)
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  String _htmlPayload(String source) {
    return RegExp(r'<!\[CDATA\[(.*?)\]\]>', dotAll: true)
            .firstMatch(source)
            ?.group(1) ??
        source;
  }

  String? _urlFromJavaScriptCall(String? source, String baseUrl) {
    if (source == null || source.isEmpty) return null;
    for (final match
        in RegExp(r'''['"]([^'"]*mod=post[^'"]*action=reply[^'"]*)['"]''')
            .allMatches(source)) {
      final raw = match.group(1);
      if (raw == null || raw.isEmpty) continue;
      return resolvePcbetaUri(raw, base: baseUrl).toString();
    }
    return null;
  }

  String _withReplyWindowFlags(String rawUrl) {
    final uri = Uri.parse(rawUrl);
    final query = Map<String, String>.from(uri.queryParameters);
    query.putIfAbsent('extra', () => '');
    query.putIfAbsent('page', () => '1');
    query.putIfAbsent('infloat', () => 'yes');
    query.putIfAbsent('handlekey', () => 'reply');
    query.putIfAbsent('inajax', () => '1');
    return uri.replace(queryParameters: query).toString();
  }

  Map<String, String> _parseFormDefaults(dom.Element form) {
    final fields = <String, String>{};
    for (final input in form.querySelectorAll('input[name]')) {
      final name = input.attributes['name'];
      if (name == null || name.isEmpty) continue;

      final type = (input.attributes['type'] ?? 'text').toLowerCase();
      if ((type == 'checkbox' || type == 'radio') &&
          !input.attributes.containsKey('checked')) {
        continue;
      }
      fields[name] = input.attributes['value'] ?? '';
    }

    for (final select in form.querySelectorAll('select[name]')) {
      final name = select.attributes['name'];
      if (name == null || name.isEmpty) continue;
      if (select.attributes.containsKey('multiple')) {
        final selected = select.querySelectorAll('option[selected]');
        if (selected.isEmpty) continue;
        fields[name] = selected.first.attributes['value'] ?? '';
        continue;
      }
      final selected = select.querySelector('option[selected]');
      final first = select.querySelector('option');
      fields[name] =
          selected?.attributes['value'] ?? first?.attributes['value'] ?? '';
    }

    for (final button in form.querySelectorAll('button[name]')) {
      final name = button.attributes['name'];
      if (name == null || name.isEmpty) continue;
      fields[name] = button.attributes['value'] ?? textOf(button);
    }

    for (final textarea in form.querySelectorAll('textarea[name]')) {
      final name = textarea.attributes['name'];
      if (name == null || name.isEmpty) continue;
      fields[name] = textarea.text;
    }

    return fields;
  }

  String _withAjaxFlag(Uri uri) {
    if (uri.queryParameters.containsKey('inajax')) {
      return uri.toString();
    }
    return uri.replace(
      queryParameters: {...uri.queryParameters, 'inajax': '1'},
    ).toString();
  }
}

const _imageSourceAttributes = [
  'data-original',
  'data-src',
  'data-lazy-src',
  'file',
  'zoomfile',
  'src',
  'href',
];
final _imageExtensionAtEnd = RegExp(
  r'\.(?:jpg|jpeg|png|gif|webp|bmp|svg)$',
);
final _imageExtensionAnywhere = RegExp(
  r'''\.(?:jpg|jpeg|png|gif|webp|bmp|svg)(?:[\s&?#"')\]]|$)''',
);

class BoardPage {
  const BoardPage({
    required this.board,
    required this.threads,
    this.nextPageUrl,
  });

  final ForumBoard board;
  final List<ForumThread> threads;
  final String? nextPageUrl;
}

const defaultBoards = [
  ForumBoard(
      name: 'Windows 11 论坛', url: 'https://bbs.pcbeta.com/forum-win11-1.html'),
  ForumBoard(
      name: 'Windows 10 论坛', url: 'https://bbs.pcbeta.com/forum-win10-1.html'),
  ForumBoard(
      name: 'Windows 8 论坛',
      url: 'https://bbs.pcbeta.com/forum-windows8-1.html'),
  ForumBoard(
      name: 'Windows 7 论坛',
      url: 'https://bbs.pcbeta.com/forum-windows7-1.html'),
  ForumBoard(name: 'Office 论坛', url: 'https://bbs.pcbeta.com/forum-518-1.html'),
];

const defaultSections = [
  ForumSection(title: '常用板块', boards: defaultBoards),
];
