import 'package:html/dom.dart' as dom;

import '../core/constants.dart';
import '../core/url_tools.dart';

String textOf(dom.Element? element) {
  if (element == null) return '';
  return _normalize(element.text);
}

String ownText(dom.Element? element) {
  if (element == null) return '';
  final buffer = StringBuffer();
  for (final node in element.nodes) {
    if (node.nodeType == dom.Node.TEXT_NODE) {
      buffer.write(node.text);
    }
  }
  return _normalize(buffer.toString());
}

String cleanHtmlFragment(
  dom.Element element, {
  String baseUrl = PcbetaUrls.forumHome,
}) {
  final clone = element.clone(true);
  _inlineImageAttachments(clone, baseUrl);
  for (final selector in [
    'script',
    'style',
    'iframe',
    'form',
    'input',
    'button',
    'select',
    'textarea',
    'object',
    'embed',
    '.a_pt',
    '.pstatus',
    '.po',
    '.pob',
    '.ratl',
    '.rate',
    '.sign',
    '.modact',
    '.t_attach',
    '.pattl',
    '.attnm',
    '.tattl',
    '.aimg_tip',
    'ignore_js_op',
    '.attach_nopermission',
    '.locked',
    '.showhide',
    '.jammer',
  ]) {
    clone.querySelectorAll(selector).forEach((node) => node.remove());
  }

  for (final img in clone.querySelectorAll('img')) {
    final src = _firstImageSource(img);
    if (src != null) {
      img.attributes['src'] = resolvePcbetaUri(src, base: baseUrl).toString();
    }
    img.attributes.remove('onload');
    img.attributes.remove('onclick');
    img.attributes.remove('style');
  }

  for (final element in clone.querySelectorAll('*')) {
    final href = element.attributes['href'];
    if (href != null && href.isNotEmpty) {
      if (href.startsWith('javascript:')) {
        element.attributes.remove('href');
      } else {
        element.attributes['href'] =
            resolvePcbetaUri(href, base: baseUrl).toString();
      }
    }
    element.attributes.removeWhere(
      (key, value) {
        final name = key.toString();
        return name.startsWith('on') ||
            _strippedPostAttributes.contains(name.toLowerCase());
      },
    );
    _normalizeClassAttribute(element);
  }

  _autoLinkTextNodes(clone);

  return clone.innerHtml.replaceAll('&nbsp;', ' ').replaceAll(
        RegExp(r'<br\s*/?>\s*<br\s*/?>', caseSensitive: false),
        '<br>',
      );
}

String? _firstImageSource(dom.Element img) {
  for (final name in [
    'data-original',
    'data-src',
    'data-lazy-src',
    'zoomfile',
    'file',
    'src',
  ]) {
    final value = img.attributes[name]?.trim();
    if (value != null && value.isNotEmpty && !_isPlaceholderImage(value)) {
      return value;
    }
  }
  return null;
}

void _inlineImageAttachments(dom.Element root, String baseUrl) {
  for (final attachment in root.querySelectorAll(
    '.t_attach, .pattl, .tattl, ignore_js_op',
  )) {
    final images = _attachmentImageSources(attachment).toList();
    if (images.isEmpty) continue;

    final parent = attachment.parentNode;
    if (parent == null) continue;

    for (final image in images) {
      final inline = dom.Element.tag('img');
      inline.attributes['src'] =
          resolvePcbetaUri(image.source, base: baseUrl).toString();
      if (image.alt.trim().isNotEmpty) {
        inline.attributes['alt'] = image.alt.trim();
      }
      parent.insertBefore(inline, attachment);
    }
  }
}

Iterable<_AttachmentImageSource> _attachmentImageSources(
  dom.Element attachment,
) sync* {
  final seen = <String>{};

  for (final image in [
    if (attachment.localName == 'img') attachment,
    ...attachment.querySelectorAll('img'),
  ]) {
    final source = _firstImageSource(image);
    if (source == null || !seen.add(source)) continue;
    yield _AttachmentImageSource(
      source,
      image.attributes['alt'] ?? image.attributes['title'] ?? '',
    );
  }

  for (final anchor in attachment.querySelectorAll('a[href]')) {
    final image = anchor.querySelector('img');
    if (image != null && _firstImageSource(image) != null) continue;
    final source = _imageSourceFromAttachmentAnchor(anchor, attachment);
    if (source == null || !seen.add(source)) continue;
    yield _AttachmentImageSource(
      source,
      _firstNonEmpty([
        anchor.attributes['title'] ?? '',
        anchor.attributes['alt'] ?? '',
        textOf(anchor),
      ]),
    );
  }
}

String? _imageSourceFromAttachmentAnchor(
  dom.Element anchor,
  dom.Element attachment,
) {
  for (final name in _imageSourceAttributes) {
    final value = anchor.attributes[name]?.trim();
    if (value != null &&
        value.isNotEmpty &&
        !_isPlaceholderImage(value) &&
        _looksLikeImageReference(value)) {
      return value;
    }
  }

  final href = anchor.attributes['href']?.trim();
  if (href == null || href.isEmpty || !_looksLikeAttachmentUrl(href)) {
    return null;
  }
  final evidenceRoot = _attachmentEvidenceRoot(anchor, attachment);
  if (_hasDirectImageSource(evidenceRoot)) return null;
  if (_hasImageReference(anchor) ||
      _hasImageReference(anchor.parent) ||
      _hasImageReference(evidenceRoot)) {
    return href;
  }
  return null;
}

bool _isPlaceholderImage(String value) {
  final normalized = value.replaceAll('&amp;', '&').toLowerCase().trim();
  if (normalized.isEmpty) return true;
  return normalized.endsWith('/none.gif') ||
      normalized.endsWith('none.gif') ||
      normalized.endsWith('/loading.gif') ||
      normalized.endsWith('loading.gif') ||
      normalized.endsWith('/blank.gif') ||
      normalized.endsWith('blank.gif') ||
      normalized.contains('static/image/common/none.gif') ||
      normalized.contains('static/image/common/loading.gif') ||
      normalized.contains('static/image/common/blank.gif');
}

dom.Element _attachmentEvidenceRoot(
  dom.Element anchor,
  dom.Element attachment,
) {
  var current = anchor.parent;
  while (current != null && current != attachment) {
    final tag = current.localName?.toLowerCase();
    if (tag == 'dl' || tag == 'li' || tag == 'tr') return current;
    if (current.classes.contains('t_attach') ||
        current.classes.contains('tattl')) {
      return current;
    }
    current = current.parent;
  }
  return attachment;
}

bool _hasDirectImageSource(dom.Element element) {
  for (final image in [
    if (element.localName == 'img') element,
    ...element.querySelectorAll('img'),
  ]) {
    if (_firstImageSource(image) != null) return true;
  }
  return false;
}

bool _hasImageReference(dom.Element? element) {
  if (element == null) return false;
  if (element.querySelector('img') != null) return true;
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

bool _looksLikeAttachmentUrl(String href) {
  if (href.startsWith('javascript:')) return false;
  return href.contains('mod=attachment') ||
      href.contains('aid=') ||
      href.contains('/attachment.php');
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

String _firstNonEmpty(Iterable<String> values) {
  for (final value in values) {
    final normalized = value.trim();
    if (normalized.isNotEmpty) return normalized;
  }
  return '';
}

class _AttachmentImageSource {
  const _AttachmentImageSource(this.source, this.alt);

  final String source;
  final String alt;
}

void _autoLinkTextNodes(dom.Element root) {
  final textNodes = <dom.Text>[];
  void collect(dom.Node node) {
    if (node is dom.Text) {
      textNodes.add(node);
      return;
    }
    if (node is dom.Element && _shouldSkipAutoLink(node)) return;
    for (final child in node.nodes) {
      collect(child);
    }
  }

  collect(root);
  for (final textNode in textNodes) {
    _replaceTextNodeWithLinks(textNode);
  }
}

bool _shouldSkipAutoLink(dom.Element element) {
  final tag = element.localName?.toLowerCase();
  return tag == 'a' ||
      tag == 'script' ||
      tag == 'style' ||
      tag == 'pre' ||
      tag == 'code';
}

void _replaceTextNodeWithLinks(dom.Text textNode) {
  final text = textNode.text;
  if (!_autoLinkPattern.hasMatch(text)) return;

  final parent = textNode.parentNode;
  if (parent == null) return;

  var offset = 0;
  var changed = false;
  final nodes = <dom.Node>[];
  for (final match in _autoLinkPattern.allMatches(text)) {
    final raw = match.group(0);
    if (raw == null || raw.isEmpty) continue;

    final before = text.substring(offset, match.start);
    if (before.isNotEmpty) nodes.add(dom.Text(before));

    final linkText = _trimTrailingUrlPunctuation(raw);
    final trailing = raw.substring(linkText.length);
    if (linkText.isEmpty) {
      nodes.add(dom.Text(raw));
    } else {
      final anchor = dom.Element.tag('a');
      anchor.attributes['href'] = _hrefForAutoLink(linkText);
      anchor.append(dom.Text(linkText));
      nodes.add(anchor);
      if (trailing.isNotEmpty) nodes.add(dom.Text(trailing));
      changed = true;
    }
    offset = match.end;
  }

  final after = text.substring(offset);
  if (after.isNotEmpty) nodes.add(dom.Text(after));
  if (!changed || nodes.isEmpty) return;

  for (final node in nodes) {
    parent.insertBefore(node, textNode);
  }
  textNode.remove();
}

String _trimTrailingUrlPunctuation(String value) {
  var end = value.length;
  while (end > 0 && _trailingUrlPunctuation.contains(value[end - 1])) {
    end--;
  }
  return value.substring(0, end);
}

String _hrefForAutoLink(String value) {
  if (value.toLowerCase().startsWith('www.')) return 'https://$value';
  return value;
}

final _autoLinkPattern = RegExp(
  r'(?:(?:https?://)|(?:www\.))[^\s<>"\u3000]+',
  caseSensitive: false,
);
final _imageExtensionAtEnd = RegExp(
  r'\.(?:jpg|jpeg|png|gif|webp|bmp|svg)$',
);
final _imageExtensionAnywhere = RegExp(
  r'''\.(?:jpg|jpeg|png|gif|webp|bmp|svg)(?:[\s&?#"')\]]|$)''',
);

const _trailingUrlPunctuation = {'.', ',', ';', ':', '!', '?', ')', ']', '}'};
const _imageSourceAttributes = [
  'data-original',
  'data-src',
  'data-lazy-src',
  'file',
  'zoomfile',
  'src',
  'href',
];

const _strippedPostAttributes = {
  'style',
  'id',
  'color',
  'bgcolor',
  'face',
  'size',
  'align',
};

void _normalizeClassAttribute(dom.Element element) {
  final classValue = element.attributes['class'];
  if (classValue == null || classValue.trim().isEmpty) return;

  final kept = classValue
      .split(RegExp(r'\s+'))
      .where(_isStructuralPostClass)
      .toList(growable: false);
  if (kept.isEmpty) {
    element.attributes.remove('class');
  } else {
    element.attributes['class'] = kept.join(' ');
  }
}

bool _isStructuralPostClass(String value) {
  final normalized = value.toLowerCase();
  return normalized == 'quote' ||
      normalized == 'blockquote' ||
      normalized == 'blockcode';
}

int? parseCompactInt(String? raw) {
  if (raw == null) return null;
  final value = raw.replaceAll(',', '').trim();
  if (value.isEmpty) return null;
  final match = RegExp(r'(\d+(?:\.\d+)?)').firstMatch(value);
  if (match == null) return null;
  final number = double.tryParse(match.group(1)!);
  if (number == null) return null;
  if (value.contains('万')) return (number * 10000).round();
  return number.round();
}

String _normalize(String value) {
  return value.replaceAll('\u00a0', ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
}
