import 'dart:ui';

import 'package:flutter/widgets.dart';
import 'package:xterm/src/ui/terminal_text_style.dart';

/// A cache of laid out [Paragraph]s. This is used to avoid laying out the same
/// text multiple times, which is expensive.
///
/// SplitShell patch: rewritten. Terminals with the same font share one cache,
/// the maximum size is lower and discarded paragraphs release their native
/// memory at once instead of waiting for the garbage collector.
class ParagraphCache {
  ParagraphCache._(this._font);

  /// Paragraphs are kept in two generations of this size: when the recent one is
  /// full it becomes the old one, and what was not used in the meantime is
  /// discarded. Unlike an LRU list, reading a recent paragraph costs nothing.
  static const generationSize = 512;

  static final _shared = <Object, ParagraphCache>{};

  final Object _font;

  var _users = 0;

  var _recent = <int, Paragraph>{};

  var _old = <int, Paragraph>{};

  /// The cache for this font. Call [release] when it is no longer needed.
  factory ParagraphCache.acquire(TerminalStyle style, TextScaler textScaler) {
    final font = (
      style.fontFamily,
      style.fontFamilyFallback.join(','),
      style.fontSize,
      style.height,
      textScaler,
    );
    final cache = _shared.putIfAbsent(font, () => ParagraphCache._(font));
    cache._users++;
    return cache;
  }

  void release() {
    if (--_users > 0) return;
    clear();
    _shared.remove(_font);
  }

  /// Returns a [Paragraph] for the given [key]. [key] is the same as the
  /// key argument to [performAndCacheLayout].
  Paragraph? getLayoutFromCache(int key) {
    final recent = _recent[key];
    if (recent != null) return recent;
    final old = _old.remove(key);
    if (old != null) _add(key, old);
    return old;
  }

  /// Applies [style] and [textScaler] to [text] and lays it out to create
  /// a [Paragraph]. The [Paragraph] is cached and can be retrieved with the
  /// same [key] by calling [getLayoutFromCache].
  Paragraph performAndCacheLayout(
    String text,
    TextStyle style,
    TextScaler textScaler,
    int key,
  ) {
    final builder = ParagraphBuilder(style.getParagraphStyle());
    builder.pushStyle(style.getTextStyle(textScaler: textScaler));
    builder.addText(text);

    final paragraph = builder.build();
    paragraph.layout(ParagraphConstraints(width: double.infinity));

    _add(key, paragraph);
    return paragraph;
  }

  void _add(int key, Paragraph paragraph) {
    if (_recent.length >= generationSize) {
      _disposeAll(_old);
      _old = _recent;
      _recent = {};
    }
    _recent[key] = paragraph;
  }

  static void _disposeAll(Map<int, Paragraph> paragraphs) {
    for (final paragraph in paragraphs.values) {
      paragraph.dispose();
    }
  }

  /// Clears the cache. This should be called when the same text and style
  /// pair no longer produces the same layout. For example, when a font is
  /// loaded.
  void clear() {
    _disposeAll(_recent);
    _disposeAll(_old);
    _recent = {};
    _old = {};
  }

  /// Returns the number of [Paragraph]s in the cache.
  int get length {
    return _recent.length + _old.length;
  }
}
