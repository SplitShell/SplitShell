import 'dart:math' show max, min;
import 'dart:typed_data';

import 'package:xterm/src/core/buffer/cell_offset.dart';
import 'package:xterm/src/core/cell.dart';
import 'package:xterm/src/core/cursor.dart';
import 'package:xterm/src/utils/circular_buffer.dart';
import 'package:xterm/src/utils/unicode_v11.dart';

const _cellSize = 4;

const _cellForeground = 0;

const _cellBackground = 1;

const _cellAttributes = 2;

const _cellContent = 3;

/// SplitShell patch: cells are allocated only up to the last one written, and
/// lines that leave the screen are packed (see [pack]). The original always
/// kept 16 bytes for each cell, for at least 64 cells: tens of MB per terminal.
class BufferLine with IndexedItem {
  BufferLine(
    this._length, {
    this.isWrapped = false,
  });

  static final _noData = Uint32List(0);

  int _length;

  /// The first cells of the line, the missing ones are empty. Has no elements
  /// if the line is packed.
  Uint32List _data = _noData;

  /// The cells of the line, if it is packed.
  _PackedCells? _packed;

  Uint32List get data {
    _reserve(_length);
    return _data;
  }

  var isWrapped = false;

  int get length => _length;

  static const _noAnchors = <CellAnchor>[];

  /// Most lines never have anchors: the list is created with the first one.
  List<CellAnchor> _anchors = _noAnchors;

  List<CellAnchor> get anchors => _anchors;

  void _addAnchor(CellAnchor anchor) {
    if (identical(_anchors, _noAnchors)) _anchors = [];
    _anchors.add(anchor);
  }

  /// Number of cells stored, the next ones are empty.
  int get _stored => _packed?.length ?? _data.length ~/ _cellSize;

  /// Makes the first [cells] cells writable.
  @pragma('vm:prefer-inline')
  void _reserve(int cells) {
    if (cells * _cellSize > _data.length || _packed != null) _grow(cells);
  }

  void _grow(int cells) {
    final packed = _packed;
    if (packed != null) cells = max(cells, packed.length);

    var capacity = max(_data.length ~/ _cellSize, 32);
    while (capacity < cells) {
      capacity *= 2;
    }
    // Never more than needed: the length of the line is its usual limit.
    capacity = max(min(capacity, _length), cells);

    if (packed != null) {
      _data = Uint32List(capacity * _cellSize);
      packed.copyTo(_data);
      _packed = null;
    } else if (capacity * _cellSize > _data.length) {
      _data = Uint32List(capacity * _cellSize)..setAll(0, _data);
    }
  }

  /// Stores the line in as little memory as possible. To be called on lines
  /// that are not likely to change; writing on them unpacks them.
  void pack() {
    if (_packed != null) return;

    var cells = min(_data.length ~/ _cellSize, _length);
    while (cells > 0 && _isEmptyCell(cells - 1)) {
      cells--;
    }

    _packed = cells == 0 ? null : _PackedCells(_data, cells);
    _data = _noData;
  }

  bool _isEmptyCell(int index) {
    final offset = index * _cellSize;
    return _data[offset] |
            _data[offset + 1] |
            _data[offset + 2] |
            _data[offset + 3] ==
        0;
  }

  @pragma('vm:prefer-inline')
  int _get(int index, int field) {
    final offset = index * _cellSize + field;
    if (offset < _data.length) return _data[offset];
    return _packed?.get(index, field) ?? 0;
  }

  @pragma('vm:prefer-inline')
  void _set(int index, int field, int value) {
    _reserve(index + 1);
    _data[index * _cellSize + field] = value;
  }

  int getForeground(int index) => _get(index, _cellForeground);

  int getBackground(int index) => _get(index, _cellBackground);

  int getAttributes(int index) => _get(index, _cellAttributes);

  int getContent(int index) => _get(index, _cellContent);

  int getCodePoint(int index) {
    return _get(index, _cellContent) & CellContent.codepointMask;
  }

  int getWidth(int index) {
    return _get(index, _cellContent) >> CellContent.widthShift;
  }

  void getCellData(int index, CellData cellData) {
    final offset = index * _cellSize;
    if (offset < _data.length) {
      cellData.foreground = _data[offset + _cellForeground];
      cellData.background = _data[offset + _cellBackground];
      cellData.flags = _data[offset + _cellAttributes];
      cellData.content = _data[offset + _cellContent];
      return;
    }

    final packed = _packed;
    if (packed != null) {
      packed.getCellData(index, cellData);
      return;
    }

    cellData.foreground = 0;
    cellData.background = 0;
    cellData.flags = 0;
    cellData.content = 0;
  }

  CellData createCellData(int index) {
    final cellData = CellData.empty();
    setCellData(index, cellData);
    return cellData;
  }

  void setForeground(int index, int value) {
    _set(index, _cellForeground, value);
  }

  void setBackground(int index, int value) {
    _set(index, _cellBackground, value);
  }

  void setAttributes(int index, int value) {
    _set(index, _cellAttributes, value);
  }

  void setContent(int index, int value) {
    _set(index, _cellContent, value);
  }

  void setCodePoint(int index, int char) {
    final width = unicodeV11.wcwidth(char);
    setContent(index, char | (width << CellContent.widthShift));
  }

  void setCell(int index, int char, int witdh, CursorStyle style) {
    _reserve(index + 1);
    final offset = index * _cellSize;
    _data[offset + _cellForeground] = style.foreground;
    _data[offset + _cellBackground] = style.background;
    _data[offset + _cellAttributes] = style.attrs;
    _data[offset + _cellContent] = char | (witdh << CellContent.widthShift);
  }

  void setCellData(int index, CellData cellData) {
    _reserve(index + 1);
    final offset = index * _cellSize;
    _data[offset + _cellForeground] = cellData.foreground;
    _data[offset + _cellBackground] = cellData.background;
    _data[offset + _cellAttributes] = cellData.flags;
    _data[offset + _cellContent] = cellData.content;
  }

  void eraseCell(int index, CursorStyle style) {
    // Missing cells are already empty: only a style has to be stored.
    if (index >= _stored &&
        style.foreground | style.background | style.attrs == 0) {
      return;
    }
    _reserve(index + 1);
    final offset = index * _cellSize;
    _data[offset + _cellForeground] = style.foreground;
    _data[offset + _cellBackground] = style.background;
    _data[offset + _cellAttributes] = style.attrs;
    _data[offset + _cellContent] = 0;
  }

  void resetCell(int index) {
    if (index >= _stored) return;
    _reserve(index + 1);
    final offset = index * _cellSize;
    _data[offset + _cellForeground] = 0;
    _data[offset + _cellBackground] = 0;
    _data[offset + _cellAttributes] = 0;
    _data[offset + _cellContent] = 0;
  }

  /// Erase cells whose index satisfies [start] <= index < [end]. Erased cells
  /// are filled with [style].
  void eraseRange(int start, int end, CursorStyle style) {
    // reset cell one to the left if start is second cell of a wide char
    if (start > 0 && getWidth(start - 1) == 2) {
      eraseCell(start - 1, style);
    }

    // reset cell one to the right if end is second cell of a wide char
    if (end < _length && getWidth(end - 1) == 2) {
      eraseCell(end - 1, style);
    }

    end = min(end, _length);
    for (var i = start; i < end; i++) {
      eraseCell(i, style);
    }
  }

  /// Remove [count] cells starting at [start]. Cells that are empty after the
  /// removal are filled with [style].
  void removeCells(int start, int count, [CursorStyle? style]) {
    assert(start >= 0 && start < _length);
    assert(count >= 0 && start + count <= _length);

    style ??= CursorStyle.empty;
    _reserve(_length);

    if (start + count < _length) {
      final moveStart = start * _cellSize;
      final moveEnd = (_length - count) * _cellSize;
      final moveOffset = count * _cellSize;
      for (var i = moveStart; i < moveEnd; i++) {
        _data[i] = _data[i + moveOffset];
      }
    }

    for (var i = _length - count; i < _length; i++) {
      eraseCell(i, style);
    }

    if (start > 0 && getWidth(start - 1) == 2) {
      eraseCell(start - 1, style);
    }

    // Update anchors, remove anchors that are inside the removed range.
    // SplitShell patch: iterate on a copy, dispose() modifies the list.
    for (final anchor in _anchors.toList()) {
      if (anchor.x >= start) {
        if (anchor.x < start + count) {
          anchor.dispose();
        } else {
          anchor.reposition(anchor.x - count);
        }
      }
    }
  }

  /// Inserts [count] cells at [start]. New cells are initialized with [style].
  void insertCells(int start, int count, [CursorStyle? style]) {
    style ??= CursorStyle.empty;
    _reserve(_length);

    if (start > 0 && getWidth(start - 1) == 2) {
      eraseCell(start - 1, style);
    }

    if (start + count < _length) {
      final moveStart = start * _cellSize;
      final moveEnd = (_length - count) * _cellSize;
      final moveOffset = count * _cellSize;
      for (var i = moveEnd - 1; i >= moveStart; i--) {
        _data[i + moveOffset] = _data[i];
      }
    }

    final end = min(start + count, _length);
    for (var i = start; i < end; i++) {
      eraseCell(i, style);
    }

    if (getWidth(_length - 1) == 2) {
      eraseCell(_length - 1, style);
    }

    // Update anchors, move anchors that are after the insertion point.
    // SplitShell patch: iterate on a copy, dispose() modifies the list; anchors
    // between [start] and [start] + [count] move too.
    for (final anchor in _anchors.toList()) {
      if (anchor.x >= start) {
        anchor.reposition(anchor.x + count);

        // Remove anchors that are now outside the buffer.
        if (anchor.x >= _length) {
          anchor.dispose();
        }
      }
    }
  }

  void resize(int length) {
    assert(length >= 0);

    if (length == _length) {
      return;
    }

    _length = length;

    for (var i = 0; i < _anchors.length; i++) {
      final anchor = _anchors[i];
      if (anchor.x > _length) {
        anchor.reposition(_length);
      }
    }
  }

  /// Returns the offset of the last cell that has content from the start of
  /// the line.
  int getTrimmedLength([int? cols]) {
    final maxCols = _stored;

    if (cols == null || cols > maxCols) {
      cols = maxCols;
    }

    if (cols <= 0) {
      return 0;
    }

    for (var i = cols - 1; i >= 0; i--) {
      var codePoint = getCodePoint(i);

      if (codePoint != 0) {
        // we are at the last cell in this line that has content.
        // the length of this line is the index of this cell + 1
        // the only exception is that if that last cell is wider
        // than 1 then we have to add the diff
        final lastCellWidth = getWidth(i);
        return i + lastCellWidth;
      }
    }
    return 0;
  }

  /// Copies [len] cells from [src] starting at [srcCol] to [dstCol] at this
  /// line.
  void copyFrom(BufferLine src, int srcCol, int dstCol, int len) {
    resize(dstCol + len);
    src._reserve(srcCol + len);
    _reserve(dstCol + len);

    // data.setRange(
    //   dstCol * _cellSize,
    //   (dstCol + len) * _cellSize,
    //   Uint32List.sublistView(src.data, srcCol * _cellSize, len * _cellSize),
    // );

    var srcOffset = srcCol * _cellSize;
    var dstOffset = dstCol * _cellSize;

    for (var i = 0; i < len * _cellSize; i++) {
      _data[dstOffset++] = src._data[srcOffset++];
    }
  }

  String getText([int? from, int? to]) {
    if (from == null || from < 0) {
      from = 0;
    }

    if (to == null || to > _length) {
      to = _length;
    }

    // SplitShell patch: cells skipped by moving the cursor are empty, but on
    // screen they are spaces. They are written only if some text follows.
    final builder = StringBuffer();
    var gap = 0;
    for (var i = from; i < to; i++) {
      final codePoint = getCodePoint(i);
      final width = getWidth(i);
      if (codePoint == 0) {
        // The second half of a wide character is empty too.
        if (i == 0 || getWidth(i - 1) != 2) gap++;
      } else if (i + width <= to) {
        builder.write(' ' * gap);
        gap = 0;
        builder.writeCharCode(codePoint);
      }
    }

    return builder.toString();
  }

  CellAnchor createAnchor(int offset) {
    final anchor = CellAnchor(offset, owner: this);
    _addAnchor(anchor);
    return anchor;
  }

  void dispose() {
    for (final anchor in _anchors) {
      anchor.dispose();
    }
  }

  @override
  String toString() {
    return getText();
  }
}

/// SplitShell patch: read-only cells of a packed [BufferLine]. Characters take 1,
/// 2 or 4 bytes each, colors and attributes are stored once for each run of
/// cells that share them.
class _PackedCells {
  _PackedCells(Uint32List data, this.length)
      : _contents = _packContents(data, length),
        _runs = _packRuns(data, length);

  final int length;

  /// Characters. [Uint8List] and [Uint16List] use their own format, see [_decode].
  final List<int> _contents;

  /// [_runSize] elements for each run: index of the cell after the last one,
  /// foreground, background, attributes. Null if all the cells have no style.
  final Uint32List? _runs;

  static const _runSize = 4;

  static const _singleWidth = 1 << CellContent.widthShift;

  /// Bits for the code point in the 16 bits format, followed by the width.
  static const _shortBits = 14;

  static List<int> _packContents(Uint32List data, int length) {
    var fits8 = true;
    var fits16 = true;
    for (var i = 0; i < length; i++) {
      final content = data[i * _cellSize + _cellContent];
      if (content == 0) continue;
      final codePoint = content & CellContent.codepointMask;
      final width = content >> CellContent.widthShift;
      if (codePoint == 0 || codePoint > 0xff || width != 1) fits8 = false;
      if (codePoint >= 1 << _shortBits || width > 3) {
        fits16 = false;
        break;
      }
    }

    final List<int> contents = !fits16
        ? Uint32List(length)
        : fits8
            ? Uint8List(length)
            : Uint16List(length);
    for (var i = 0; i < length; i++) {
      final content = data[i * _cellSize + _cellContent];
      final codePoint = content & CellContent.codepointMask;
      final width = content >> CellContent.widthShift;
      contents[i] = !fits16
          ? content
          : fits8
              ? codePoint
              : codePoint | width << _shortBits;
    }
    return contents;
  }

  static Uint32List? _packRuns(Uint32List data, int length) {
    bool sameStyle(int a, int b) =>
        data[a] == data[b] &&
        data[a + 1] == data[b + 1] &&
        data[a + 2] == data[b + 2];

    var count = 1;
    for (var i = 1; i < length; i++) {
      if (!sameStyle(i * _cellSize, (i - 1) * _cellSize)) count++;
    }
    if (count == 1 && data[0] | data[1] | data[2] == 0) return null;

    final runs = Uint32List(count * _runSize);
    var run = 0;
    for (var i = 1; i <= length; i++) {
      final offset = (i - 1) * _cellSize;
      if (i < length && sameStyle(i * _cellSize, offset)) continue;
      runs[run] = i;
      runs[run + 1] = data[offset + _cellForeground];
      runs[run + 2] = data[offset + _cellBackground];
      runs[run + 3] = data[offset + _cellAttributes];
      run += _runSize;
    }
    return runs;
  }

  int _decode(int index) {
    final contents = _contents;
    final value = contents[index];
    if (contents is Uint8List) return value == 0 ? 0 : value | _singleWidth;
    if (contents is Uint16List) {
      return value & (1 << _shortBits) - 1 |
          value >> _shortBits << CellContent.widthShift;
    }
    return value;
  }

  /// Offset in [_runs] of the run of the cell at [index].
  int _runOf(Uint32List runs, int index) {
    var run = 0;
    while (runs[run] <= index) {
      run += _runSize;
    }
    return run;
  }

  int get(int index, int field) {
    if (index >= length) return 0;
    if (field == _cellContent) return _decode(index);
    final runs = _runs;
    return runs == null ? 0 : runs[_runOf(runs, index) + 1 + field];
  }

  void getCellData(int index, CellData cellData) {
    final runs = _runs;
    if (runs == null || index >= length) {
      cellData.foreground = 0;
      cellData.background = 0;
      cellData.flags = 0;
    } else {
      final run = _runOf(runs, index);
      cellData.foreground = runs[run + 1];
      cellData.background = runs[run + 2];
      cellData.flags = runs[run + 3];
    }
    cellData.content = index >= length ? 0 : _decode(index);
  }

  void copyTo(Uint32List data) {
    final runs = _runs;
    var run = 0;
    for (var i = 0; i < length; i++) {
      final offset = i * _cellSize;
      if (runs != null) {
        if (runs[run] <= i) run += _runSize;
        data[offset + _cellForeground] = runs[run + 1];
        data[offset + _cellBackground] = runs[run + 2];
        data[offset + _cellAttributes] = runs[run + 3];
      }
      data[offset + _cellContent] = _decode(i);
    }
  }
}

/// A handle to a cell in a [BufferLine] that can be used to track the location
/// of the cell. Anchors are guaranteed to be stable, retaining their relative
/// position to each other after mutations to the buffer.
class CellAnchor {
  CellAnchor(int offset, {BufferLine? owner})
      : _offset = offset,
        _owner = owner;

  int _offset;

  int get x {
    return _offset;
  }

  int get y {
    assert(attached);
    return _owner!.index;
  }

  CellOffset get offset {
    assert(attached);
    return CellOffset(_offset, _owner!.index);
  }

  BufferLine? _owner;

  BufferLine? get line => _owner;

  bool get attached => _owner?.attached ?? false;

  void reparent(BufferLine owner, int offset) {
    _owner?._anchors.remove(this);
    _owner = owner;
    owner._addAnchor(this);
    _offset = offset;
  }

  void reposition(int offset) {
    _offset = offset;
  }

  void dispose() {
    _owner?._anchors.remove(this);
    _owner = null;
  }

  @override
  String toString() {
    if (attached) {
      return 'CellAnchor($x, $y)';
    } else {
      return 'CellAnchor($x, detached)';
    }
  }
}
