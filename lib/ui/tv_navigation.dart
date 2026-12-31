import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class AdaptiveDropdown<T extends Object> extends StatelessWidget {
  final T initialSelection;
  final Widget? label;
  final List<DropdownMenuEntry<T>> dropdownMenuEntries;
  final ValueChanged<T?> onSelected;

  const AdaptiveDropdown({
    super.key,
    required this.initialSelection,
    this.label,
    required this.dropdownMenuEntries,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    if (context.findAncestorWidgetOfExactType<TvNavigation>() == null) {
      return DropdownMenu<T>(
        initialSelection: initialSelection,
        expandedInsets: EdgeInsets.zero,
        label: label,
        dropdownMenuEntries: dropdownMenuEntries,
        onSelected: onSelected,
      );
    }
    return DropdownButtonFormField<T>(
      initialValue: initialSelection,
      isExpanded: true,
      decoration: InputDecoration(label: label),
      items: [
        for (final entry in dropdownMenuEntries)
          DropdownMenuItem<T>(
            value: entry.value,
            enabled: entry.enabled,
            child: Text(entry.label, overflow: TextOverflow.ellipsis),
          ),
      ],
      onChanged: onSelected,
    );
  }
}

class TvNavigation extends StatefulWidget {
  final Widget child;
  const TvNavigation({super.key, required this.child});

  @override
  State<TvNavigation> createState() => _TvNavigationState();
}

class _TvNavigationState extends State<TvNavigation> {
  final _outline = ValueNotifier<Rect?>(null);
  bool _pending = false;

  @override
  void initState() {
    super.initState();
    FocusManager.instance.addListener(_scheduleOutline);
  }

  void _scheduleOutline() {
    if (_pending) return;
    _pending = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _pending = false;
      if (mounted) _outline.value = _focusRect();
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  Rect? _focusRect() {
    final node = FocusManager.instance.primaryFocus;
    if (node == null || node is FocusScopeNode || node.context?.mounted != true) {
      return null;
    }
    final target = node.context!.findRenderObject();
    final root = context.findRenderObject();
    if (target is! RenderBox || !target.attached || !target.hasSize || root is! RenderBox) {
      return null;
    }
    return node.rect.shift(-root.localToGlobal(Offset.zero));
  }

  @override
  void dispose() {
    FocusManager.instance.removeListener(_scheduleOutline);
    _outline.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _scheduleOutline();
    return Shortcuts(
      shortcuts: const {
        SingleActivator(LogicalKeyboardKey.arrowDown): NextFocusIntent(),
        SingleActivator(LogicalKeyboardKey.arrowUp): PreviousFocusIntent(),
      },
      child: NotificationListener<ScrollNotification>(
        onNotification: (notification) {
          _scheduleOutline();
          return false;
        },
        child: CustomPaint(
          foregroundPainter: _FocusOutline(_outline),
          child: widget.child,
        ),
      ),
    );
  }
}

class _FocusOutline extends CustomPainter {
  final ValueNotifier<Rect?> bounds;

  _FocusOutline(this.bounds) : super(repaint: bounds);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = bounds.value;
    if (rect == null || !rect.isFinite || rect.isEmpty || !rect.overlaps(Offset.zero & size)) return;
    final radius = rect.width == rect.height ? rect.height / 2 + 3 : 16.0;
    final outline = RRect.fromRectAndRadius(rect.inflate(3), Radius.circular(radius));
    final pen = Paint()..style = PaintingStyle.stroke;
    canvas.drawRRect(outline, pen..color = Colors.white..strokeWidth = 6);
    canvas.drawRRect(outline, pen..color = Colors.indigoAccent..strokeWidth = 4);
  }

  @override
  bool shouldRepaint(_FocusOutline oldDelegate) => bounds != oldDelegate.bounds;
}
