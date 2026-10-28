import 'package:flutter/material.dart';

/// Foglio nativo: trascinamento e flick restano gestiti da Flutter.
/// Il pulsante offre lo stesso gesto a chi non usa lo swipe.
Future<T?> showAppBottomSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool isScrollControlled = false,
  bool useRootNavigator = false,
  bool useSafeArea = true,
  bool? showDragHandle,
  Color? backgroundColor,
  ShapeBorder? shape,
  bool includeCloseButton = true,
}) => showModalBottomSheet<T>(
  context: context,
  isScrollControlled: isScrollControlled,
  useRootNavigator: useRootNavigator,
  useSafeArea: useSafeArea,
  showDragHandle: showDragHandle,
  backgroundColor: backgroundColor,
  shape: shape,
  sheetAnimationStyle: MediaQuery.disableAnimationsOf(context)
      ? AnimationStyle.noAnimation
      : null,
  builder: (sheetContext) => SafeArea(
    top: false,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (includeCloseButton)
          Align(
            alignment: Alignment.centerRight,
            child: CloseButton(
              onPressed: () => Navigator.of(sheetContext).pop(),
            ),
          ),
        Flexible(fit: FlexFit.loose, child: builder(sheetContext)),
      ],
    ),
  ),
);
