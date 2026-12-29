import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:xterm/src/core/buffer/cell_offset.dart';
import 'package:xterm/src/core/mouse/button.dart';
import 'package:xterm/src/core/mouse/button_state.dart';
import 'package:xterm/src/terminal_view.dart';
import 'package:xterm/src/ui/controller.dart';
import 'package:xterm/src/ui/gesture/gesture_detector.dart';
import 'package:xterm/src/ui/pointer_input.dart';
import 'package:xterm/src/ui/render.dart';

class TerminalGestureHandler extends StatefulWidget {
  const TerminalGestureHandler({
    super.key,
    required this.terminalView,
    required this.terminalController,
    this.child,
    this.onTapUp,
    this.onSingleTapUp,
    this.onTapDown,
    this.onSecondaryTapDown,
    this.onSecondaryTapUp,
    this.onTertiaryTapDown,
    this.onTertiaryTapUp,
    this.readOnly = false,
  });

  final TerminalViewState terminalView;

  final TerminalController terminalController;

  final Widget? child;

  final GestureTapUpCallback? onTapUp;

  final GestureTapUpCallback? onSingleTapUp;

  final GestureTapDownCallback? onTapDown;

  final GestureTapDownCallback? onSecondaryTapDown;

  final GestureTapUpCallback? onSecondaryTapUp;

  final GestureTapDownCallback? onTertiaryTapDown;

  final GestureTapUpCallback? onTertiaryTapUp;

  final bool readOnly;

  @override
  State<TerminalGestureHandler> createState() => _TerminalGestureHandlerState();
}

class _TerminalGestureHandlerState extends State<TerminalGestureHandler> {
  TerminalViewState get terminalView => widget.terminalView;

  RenderTerminal get renderTerminal => terminalView.renderTerminal;

  LongPressStartDetails? _lastLongPressStartDetails;

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerDown: _onPointerDown,
      onPointerMove: _onPointerMove,
      onPointerUp: _onPointerUp,
      onPointerCancel: _onPointerUp,
      onPointerHover: _onPointerHover,
      child: _buildGestures(),
    );
  }

  Widget _buildGestures() {
    return TerminalGestureDetector(
      child: widget.child,
      onTapUp: widget.onTapUp,
      onSingleTapUp: onSingleTapUp,
      onTapDown: onTapDown,
      onSecondaryTapDown: onSecondaryTapDown,
      onSecondaryTapUp: onSecondaryTapUp,
      onTertiaryTapDown: onSecondaryTapDown,
      onTertiaryTapUp: onSecondaryTapUp,
      onLongPressStart: onLongPressStart,
      onLongPressMoveUpdate: onLongPressMoveUpdate,
      // onLongPressUp: onLongPressUp,
      onDragStart: onDragStart,
      onDragUpdate: onDragUpdate,
      onDragEnd: onDragEnd,
      onDoubleTapDown: onDoubleTapDown,
    );
  }

  /// SplitShell patch: true if the last press belongs to the program in the
  /// terminal. Its click and drag are sent as they happen, and the gestures
  /// (selection included) are ignored. Decided on press, so it never changes
  /// during a drag.
  var _programOwnsPress = false;

  /// True if Shift was held on the last press: the mouse is for the terminal,
  /// even if the program reads it.
  var _shiftPress = false;

  /// Button held down for the program.
  TerminalMouseButton? _heldButton;

  /// Last cell sent: moving inside the same cell sends nothing.
  CellOffset? _lastCell;

  void _onPointerDown(PointerDownEvent event) {
    final isMouse = event.kind == PointerDeviceKind.mouse;
    final button = switch (event.buttons) {
      kPrimaryMouseButton => TerminalMouseButton.left,
      kSecondaryMouseButton => TerminalMouseButton.right,
      kMiddleMouseButton => TerminalMouseButton.middle,
      _ => null,
    };
    _shiftPress = isMouse && HardwareKeyboard.instance.isShiftPressed;
    _programOwnsPress = isMouse &&
        button != null &&
        _shouldSendTapEvent &&
        widget.terminalController.shouldSendPointerInput(PointerInput.drag) &&
        terminalView.widget.terminal.mouseMode.reportScroll;
    if (!_programOwnsPress) return;

    _heldButton = button;
    _lastCell = renderTerminal.getScreenCell(event.localPosition);
    renderTerminal.mouseEvent(
      button!,
      TerminalMouseButtonState.down,
      event.localPosition,
    );
  }

  void _onPointerMove(PointerMoveEvent event) {
    if (_heldButton != null) _sendMotion(event.localPosition);
  }

  void _onPointerUp(PointerEvent event) {
    final button = _heldButton;
    if (button == null) return;
    _heldButton = null;
    renderTerminal.mouseEvent(
      button,
      TerminalMouseButtonState.up,
      event.localPosition,
    );
  }

  void _onPointerHover(PointerHoverEvent event) {
    if (widget.readOnly || event.kind != PointerDeviceKind.mouse) return;
    if (!widget.terminalController.shouldSendPointerInput(PointerInput.move)) {
      return;
    }
    _sendMotion(event.localPosition);
  }

  void _sendMotion(Offset position) {
    final cell = renderTerminal.getScreenCell(position);
    if (cell == _lastCell) return;
    final sent = terminalView.widget.terminal.mouseMotion(_heldButton, cell);
    _lastCell = sent ? cell : null;
  }

  bool get _shouldSendTapEvent =>
      !widget.readOnly &&
      !_shiftPress &&
      widget.terminalController.shouldSendPointerInput(PointerInput.tap);

  void _tapDown(
    GestureTapDownCallback? callback,
    TapDownDetails details,
    TerminalMouseButton button, {
    bool forceCallback = false,
  }) {
    // Check if the terminal should and can handle the tap down event.
    var handled = _programOwnsPress;
    if (!handled && _shouldSendTapEvent) {
      handled = renderTerminal.mouseEvent(
        button,
        TerminalMouseButtonState.down,
        details.localPosition,
      );
    }
    // If the event was not handled by the terminal, use the supplied callback.
    if (!handled || forceCallback) {
      callback?.call(details);
    }
  }

  void _tapUp(
    GestureTapUpCallback? callback,
    TapUpDetails details,
    TerminalMouseButton button, {
    bool forceCallback = false,
  }) {
    // Check if the terminal should and can handle the tap up event.
    var handled = _programOwnsPress;
    if (!handled && _shouldSendTapEvent) {
      handled = renderTerminal.mouseEvent(
        button,
        TerminalMouseButtonState.up,
        details.localPosition,
      );
    }
    // If the event was not handled by the terminal, use the supplied callback.
    if (!handled || forceCallback) {
      callback?.call(details);
    }
  }

  void onTapDown(TapDownDetails details) {
    // onTapDown is special, as it will always call the supplied callback.
    // The TerminalView depends on it to bring the terminal into focus.
    _tapDown(
      widget.onTapDown,
      details,
      TerminalMouseButton.left,
      forceCallback: true,
    );
  }

  void onSingleTapUp(TapUpDetails details) {
    _tapUp(widget.onSingleTapUp, details, TerminalMouseButton.left);
  }

  void onSecondaryTapDown(TapDownDetails details) {
    _tapDown(widget.onSecondaryTapDown, details, TerminalMouseButton.right);
  }

  void onSecondaryTapUp(TapUpDetails details) {
    _tapUp(widget.onSecondaryTapUp, details, TerminalMouseButton.right);
  }

  void onTertiaryTapDown(TapDownDetails details) {
    _tapDown(widget.onTertiaryTapDown, details, TerminalMouseButton.middle);
  }

  void onTertiaryTapUp(TapUpDetails details) {
    _tapUp(widget.onTertiaryTapUp, details, TerminalMouseButton.right);
  }

  void onDoubleTapDown(TapDownDetails details) {
    if (_programOwnsPress) return;
    renderTerminal.selectWord(details.localPosition);
  }

  void onLongPressStart(LongPressStartDetails details) {
    _lastLongPressStartDetails = details;
    renderTerminal.selectWord(details.localPosition);
  }

  void onLongPressMoveUpdate(LongPressMoveUpdateDetails details) {
    renderTerminal.selectWord(
      _lastLongPressStartDetails!.localPosition,
      details.localPosition,
    );
  }

  // void onLongPressUp() {}

  void onDragStart(DragStartDetails details) {
    if (_programOwnsPress) return;
    // SplitShell patch: the start is a cell, not a pixel position (see
    // [RenderTerminal.startSelection]).
    renderTerminal.startSelection(details.localPosition);
  }

  void onDragUpdate(DragUpdateDetails details) {
    if (_programOwnsPress) return;
    renderTerminal.updateSelection(details.localPosition);
  }

  void onDragEnd() {
    // The drag can be cancelled because the terminal is being removed.
    if (mounted) renderTerminal.endSelection();
  }
}
