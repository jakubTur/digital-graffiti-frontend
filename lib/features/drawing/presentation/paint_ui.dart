import 'package:flutter/material.dart';
import 'package:frontend/core/icons/phosphor_icons.dart';
import 'package:frontend/features/drawing/presentation/state/brush_settings.dart';
import 'package:frontend/features/drawing/domain/entities/brushes/brush.dart';
import 'package:frontend/features/drawing/presentation/brush_picker.dart';
import 'package:frontend/features/drawing/presentation/brush_width_slider.dart';
import 'package:frontend/features/drawing/presentation/color_palette.dart';
import 'package:frontend/features/drawing/presentation/text_align_picker.dart';
import 'package:frontend/features/drawing/presentation/tool_drawer.dart';

enum _Menu { brush, color, width }

// UI for the paint screen.
class PaintUi extends StatefulWidget {
  // callbacks for UI buttons; if you add any buttons pass their callbacks here.
  // this level of abstraction may be unnecessary but to keep things consistent try not to reference the model directly.
  final bool canUndo;
  final bool canRedo;
  final bool canClear;
  final VoidCallback onUndo;
  final VoidCallback onRedo;
  final VoidCallback onClear;
  final bool isExporting;
  final VoidCallback onDone;
  final Brush brush;
  final bool isErasing;
  final Color color;
  final double width;
  final ValueChanged<Brush> onBrushChanged;
  final ValueChanged<bool> onErasingChanged;
  final ValueChanged<Color> onColorChanged;
  final ValueChanged<double> onWidthChanged;

  // text tool. while a text is selected, [color] / [onColorChanged] refer to that text.
  final bool isTextSelected;
  final TextAlign textAlign;
  final ValueChanged<TextAlign> onTextAlignChanged;
  final VoidCallback onAddText;
  final VoidCallback onDeselectText;

  const PaintUi({
    super.key,
    required this.canUndo,
    required this.canRedo,
    required this.canClear,
    required this.onUndo,
    required this.onRedo,
    required this.onClear,
    required this.isExporting,
    required this.onDone,
    required this.brush,
    required this.isErasing,
    required this.color,
    required this.width,
    required this.onBrushChanged,
    required this.onErasingChanged,
    required this.onColorChanged,
    required this.onWidthChanged,
    required this.isTextSelected,
    required this.textAlign,
    required this.onTextAlignChanged,
    required this.onAddText,
    required this.onDeselectText,
  });

  @override
  State<PaintUi> createState() => _PaintUiState();
}

class _PaintUiState extends State<PaintUi> {
  static const _iconSize = 28.0;
  static const _minWidthDot = 4.0;

  /// size shared by all buttons at the top of the screen.
  static const _topIconSize = 32.0;

  _Menu? _openMenu;

  void _toggle(_Menu menu) =>
      setState(() => _openMenu = _openMenu == menu ? null : menu);

  // drawing tools (brush, eraser, width) mean the user wants to draw: drop the text selection first.
  VoidCallback _drawingTool(VoidCallback action) => () {
    if (widget.isTextSelected) widget.onDeselectText();
    action();
  };

  void _close() => setState(() => _openMenu = null);

  ValueChanged<T> _thenClose<T>(ValueChanged<T> callback) => (value) {
    callback(value);
    _close();
  };

  double get _widthDotDiameter {
    final fraction =
        (widget.width - BrushSettings.minWidth) /
        (BrushSettings.maxWidth - BrushSettings.minWidth);
    return _minWidthDot + fraction * (_iconSize - _minWidthDot);
  }

  Widget? get _drawerContent => switch (_openMenu) {
    _Menu.brush => BrushPicker(
      selectedBrush: widget.brush,
      onBrushSelected: _thenClose(widget.onBrushChanged),
    ),
    _Menu.color => ColorPalette(
      selectedColor: widget.color,
      onColorSelected: _thenClose(widget.onColorChanged),
    ),
    _Menu.width => BrushWidthSlider(
      width: widget.width,
      onChanged: widget.onWidthChanged,
      onChangeEnd: (_) => _close(),
    ),
    // an open menu (e.g. color) temporarily replaces the text options.
    null when widget.isTextSelected => TextAlignPicker(
      selectedAlign: widget.textAlign,
      onAlignSelected: widget.onTextAlignChanged,
    ),
    null => null,
  };

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      if (_openMenu != null)
        Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: (_) => _close(),
        ),
      SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(10.0),
          child: Stack(
            children: [
              Align(
                alignment: Alignment.topLeft,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // maybePop goes through PaintScreen's PopScope (unsaved drawing prompt).
                    _topButton(
                      'Back',
                      PhosphorIconsRegular.arrowLeft,
                      () => Navigator.maybePop(context),
                    ),
                    _topButton(
                      'Start over',
                      PhosphorIconsRegular.trash,
                      widget.canClear ? widget.onClear : null,
                    ),
                  ],
                ),
              ),
              Align(
                alignment: Alignment.topCenter,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _topButton(
                      'Undo',
                      PhosphorIconsRegular.arrowCounterClockwise,
                      widget.canUndo ? widget.onUndo : null,
                    ),
                    _topButton(
                      'Redo',
                      PhosphorIconsRegular.arrowClockwise,
                      widget.canRedo ? widget.onRedo : null,
                    ),
                  ],
                ),
              ),
              Align(
                alignment: Alignment.topRight,
                child: _topButton(
                  'Done',
                  PhosphorIconsRegular.check,
                  widget.isExporting ? null : widget.onDone,
                ),
              ),
            ],
          ),
        ),
      ),
      Align(
        alignment: Alignment.bottomCenter,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ToolDrawer(child: _drawerContent),
            _buildBottomBar(),
          ],
        ),
      ),
    ],
  );

  Widget _buildBottomBar() => Material(
    elevation: 8,
    color: Colors.deepPurple,
    child: SafeArea(
      top: false,
      child: IconButtonTheme(
        data: IconButtonThemeData(
          style: ButtonStyle(
            iconSize: const WidgetStatePropertyAll(_iconSize),
            visualDensity: VisualDensity.compact,
            foregroundColor: WidgetStateProperty.resolveWith(
              (states) => states.contains(WidgetState.disabled)
                  ? Colors.white38
                  : Colors.white,
            ),
            // highlight for the selected tool / open menu
            backgroundColor: WidgetStateProperty.resolveWith(
              (states) =>
                  states.contains(WidgetState.selected) ? Colors.white24 : null,
            ),
            overlayColor: const WidgetStatePropertyAll(Colors.white12),
            // square highlight instead of the default pill shape.
            shape: WidgetStatePropertyAll(
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
            ),
            fixedSize: const WidgetStatePropertyAll(Size.square(44)),
            padding: const WidgetStatePropertyAll(EdgeInsets.zero),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _buildMenuButton(
              _Menu.brush,
              'Brush',
              Icon(widget.brush.icon),
              deselectsText: true,
            ),
            IconButton(
              tooltip: 'Eraser',
              icon: const Icon(PhosphorIconsRegular.eraser),
              isSelected: widget.isErasing,
              onPressed: _drawingTool(
                () => widget.onErasingChanged(!widget.isErasing),
              ),
            ),
            IconButton(
              tooltip: 'Text',
              icon: const Icon(PhosphorIconsRegular.textT),
              isSelected: widget.isTextSelected,
              onPressed: widget.onAddText,
            ),
            _buildMenuButton(
              _Menu.color,
              'Color',
              _Dot(color: widget.color, diameter: _iconSize),
              enabled: !widget.isErasing || widget.isTextSelected,
            ),
            _buildMenuButton(
              _Menu.width,
              'Width',
              _Dot(color: Colors.white, diameter: _widthDotDiameter),
              deselectsText: true,
            ),
          ],
        ),
      ),
    ),
  );

  // color is set on the button (not the icon) so disabled buttons grey out.
  Widget _topButton(String tooltip, IconData icon, VoidCallback? onPressed) =>
      IconButton(
        tooltip: tooltip,
        iconSize: _topIconSize,
        color: Colors.black,
        icon: Icon(icon),
        onPressed: onPressed,
      );

  Widget _buildMenuButton(
    _Menu menu,
    String tooltip,
    Widget icon, {
    bool enabled = true,
    bool deselectsText = false,
  }) => IconButton(
    tooltip: tooltip,
    icon: SizedBox.square(
      dimension: _iconSize,
      child: Center(
        child: Opacity(opacity: enabled ? 1 : 0.38, child: icon),
      ),
    ),
    isSelected: _openMenu == menu,
    onPressed: !enabled
        ? null
        : deselectsText
        ? _drawingTool(() => _toggle(menu))
        : () => _toggle(menu),
  );
}

class _Dot extends StatelessWidget {
  final Color color;
  final double diameter;

  const _Dot({required this.color, required this.diameter});

  @override
  Widget build(BuildContext context) => Container(
    width: diameter,
    height: diameter,
    decoration: BoxDecoration(
      color: color,
      shape: BoxShape.circle,
      border: Border.all(color: Colors.white70),
    ),
  );
}
