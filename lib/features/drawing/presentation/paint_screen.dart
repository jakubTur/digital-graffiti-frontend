import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:frontend/core/widgets/confirmation_dialog.dart';
import 'package:frontend/features/drawing/presentation/canvas_background_image.dart';
import 'package:frontend/features/drawing/presentation/canvas_exporter.dart';
import 'package:frontend/features/drawing/presentation/paint_canvas.dart';
import 'package:frontend/features/drawing/presentation/paint_gesture_surface.dart';
import 'package:frontend/features/drawing/presentation/paint_ui.dart';
import 'package:frontend/features/drawing/presentation/state/brush_settings.dart';
import 'package:frontend/features/drawing/presentation/state/paint_model.dart';
import 'package:frontend/features/drawing/presentation/text_edit_overlay.dart';
import 'package:provider/provider.dart';

// main class for the paint screen.
// wires together all the other paint-related widgets with the model that manages their state.
class PaintScreen extends StatelessWidget {
  final List<ImageProvider> backgroundLayers;
  final bool exportWithBackground;

  // updates the canvas with the created image stored as raw bytes.
  final ValueChanged<Uint8List> onImageCreated;

  // on-screen size of newly spawned text, in logical pixels (independent of canvas resolution/zoom).
  static const _newTextScreenSize = 36.0;

  const PaintScreen({
    super.key,
    this.backgroundLayers = const [],
    this.exportWithBackground = false,
    required this.onImageCreated,
  });

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      key: ObjectKey(backgroundLayers),
      providers: [
        ChangeNotifierProvider(create: (_) => BrushSettings()),
        ChangeNotifierProvider(
          create: (context) => PaintModel(
            brushSettings: context.read<BrushSettings>(),
            exporter: CanvasExporter(),
            backgroundLayers: backgroundLayers,
          ),
        ),
        // pan/zoom of the canvas. shared by the gesture surface, the canvas and the text tool.
        // only ever read (not watched), so panning/zooming doesn't rebuild anything.
        ChangeNotifierProvider(create: (_) => TransformationController()),
      ],
      child: Builder(
        builder: (context) {
          final paintModel = context.read<PaintModel>();
          final viewTransform = context.read<TransformationController>();
          return Selector<PaintModel, (bool, bool)>(
            selector: (_, model) => (model.hasContent, model.isEditingText),
            builder: (context, state, scaffold) {
              final (hasContent, isEditingText) = state;
              return PopScope(
                // ask before throwing away a drawing; "Done" pops directly and skips this.
                canPop: !hasContent && !isEditingText,
                onPopInvokedWithResult: (didPop, _) async {
                  if (didPop) return;
                  // back while typing just closes the text editor.
                  if (paintModel.isEditingText) {
                    paintModel.finishTextEdit();
                    return;
                  }
                  if (await ConfirmationDialog.showDiscardChanges(context) &&
                      context.mounted) {
                    Navigator.of(context).pop();
                  }
                },
                child: scaffold!,
              );
            },
            child: Scaffold(
              // the keyboard (text tool) must not resize the canvas viewport:
              // that would re-fit the canvas and lose the user's zoom/pan.
              resizeToAvoidBottomInset: false,
              body: Stack(
                children: [
                  Selector<PaintModel, (Size, bool)>(
                    selector: (_, model) =>
                        (model.canvasSize, model.selectedText != null),
                    builder: (context, state, _) {
                      final (canvasSize, isTextSelected) = state;
                      return PaintGestureSurface(
                        sceneSize: canvasSize,
                        transformationController: viewTransform,
                        onStrokeStart: paintModel.beginStroke,
                        onStrokeUpdate: paintModel.extendStroke,
                        onStrokeEnd: paintModel.finishStroke,
                        onStrokeCancel: paintModel.cancelStroke,
                        isTextSelected: isTextSelected,
                        hitTestText: paintModel.hitTestText,
                        onTextTap: paintModel.handleTextTap,
                        onTextGestureStart: paintModel.beginTextGesture,
                        onTextTransform: paintModel.transformText,
                        onTextGestureEnd: paintModel.endTextGesture,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            CanvasBackgroundImage(paintModel: paintModel),
                            PaintCanvas(
                              paintModel: paintModel,
                              size: canvasSize,
                              viewTransform: viewTransform,
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                  Consumer2<PaintModel, BrushSettings>(
                    builder: (context, model, settings, _) {
                      final selectedText = model.selectedText;
                      return PaintUi(
                        canUndo: model.canUndo,
                        canRedo: model.canRedo,
                        canClear: model.canClear,
                        onUndo: model.undo,
                        onRedo: model.redo,
                        onClear: () async {
                          if (await ConfirmationDialog.showStartOver(context) &&
                              context.mounted) {
                            paintModel.clear();
                          }
                        },
                        isExporting: model.isExporting,
                        onDone: () =>
                            _exportImage(context, paintModel, onImageCreated),
                        brush: settings.brush,
                        isErasing: settings.isErasing,
                        // while a text is selected, the color button edits that text.
                        color: selectedText?.color ?? settings.color,
                        width: settings.width,
                        onBrushChanged: settings.setBrush,
                        onErasingChanged: settings.setErasing,
                        onColorChanged: selectedText != null
                            ? model.setSelectedTextColor
                            : settings.setColor,
                        onWidthChanged: settings.setWidth,
                        isTextSelected: selectedText != null,
                        textAlign: selectedText?.align ?? TextAlign.center,
                        onTextAlignChanged: model.setSelectedTextAlign,
                        onAddText: () =>
                            _addText(context, model, viewTransform),
                        onDeselectText: model.deselectText,
                      );
                    },
                  ),
                  // text editor, on top of everything while a text is being edited.
                  Positioned.fill(
                    child: Selector<PaintModel, int?>(
                      selector: (_, model) => model.editingTextId,
                      builder: (context, editingId, _) {
                        final text = paintModel.selectedText;
                        if (editingId == null || text == null) {
                          return const SizedBox.shrink();
                        }
                        return TextEditOverlay(
                          key: ValueKey(editingId),
                          initialText: paintModel.editDraft,
                          color: text.color,
                          align: text.align,
                          onChanged: paintModel.updateTextDraft,
                          onDone: paintModel.finishTextEdit,
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  /// spawns a text in the middle of the screen, at a constant on-screen size.
  void _addText(
    BuildContext context,
    PaintModel model,
    TransformationController viewTransform,
  ) {
    final screenCenter = MediaQuery.sizeOf(context).center(Offset.zero);
    model.addText(
      center: viewTransform.toScene(screenCenter),
      fontSize: _newTextScreenSize / viewTransform.value.getMaxScaleOnAxis(),
    );
  }

  Future<void> _exportImage(
    BuildContext context,
    PaintModel model,
    ValueChanged<Uint8List> onImageCreated,
  ) async {
    try {
      final image = await model.exportImage(
        includeBackground: exportWithBackground,
      );
      if (context.mounted) onImageCreated(image);
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to export post: $error')),
        );
      }
    }
  }
}
