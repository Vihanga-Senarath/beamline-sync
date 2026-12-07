import 'package:material_ui/material_ui.dart';

class NeumorphicPalette {
  static const Color canvas = Color(0xFFEFF4FA);
  static const Color surface = Color(0xFFF3F7FC);
  static const Color insetSurface = Color(0xFFE6EFF8);
  static const Color lightShadow = Color(0xFFFFFFFF);
  static const Color darkShadow = Color(0xFFCFDDEE);
  static const Color borderLight = Color(0xFFDCE8F4);

  static const Color primaryBlue = Color(0xFF2B7DE9);
  static const Color accentBlue = Color(0xFF4EA1FF);
  static const Color deepBlue = Color(0xFF1A56A8);

  static const Color textPrimary = Color(0xFF16324F);
  static const Color textSecondary = Color(0xFF54718E);

  static const Color success = Color.fromARGB(255, 0, 145, 101);
  static const Color warning = Color(0xFFD47A12);
  static const Color danger = Color(0xFFD63E4D);
}

class NeumorphicTheme {
  static ThemeData lightTheme() {
    const colorScheme = ColorScheme(
      brightness: Brightness.light,
      primary: NeumorphicPalette.primaryBlue,
      onPrimary: Colors.white,
      primaryContainer: Color(0xFFDCEBFF),
      onPrimaryContainer: NeumorphicPalette.deepBlue,
      secondary: NeumorphicPalette.accentBlue,
      onSecondary: Colors.white,
      secondaryContainer: Color(0xFFE2F0FF),
      onSecondaryContainer: NeumorphicPalette.textPrimary,
      error: NeumorphicPalette.danger,
      onError: Colors.white,
      surface: NeumorphicPalette.surface,
      onSurface: NeumorphicPalette.textPrimary,
      onSurfaceVariant: NeumorphicPalette.textSecondary,
      outline: NeumorphicPalette.borderLight,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: NeumorphicPalette.canvas,
      textTheme: const TextTheme().apply(
        bodyColor: NeumorphicPalette.textPrimary,
        displayColor: NeumorphicPalette.textPrimary,
      ),
    );
  }
}

class NeuContainer extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final BorderRadius borderRadius;
  final bool inset;
  final bool highlightBorder;
  final Color? color;

  const NeuContainer({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(14),
    this.borderRadius = const BorderRadius.all(Radius.circular(18)),
    this.inset = false,
    this.highlightBorder = false,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final baseColor = color ??
        (inset ? NeumorphicPalette.insetSurface : NeumorphicPalette.surface);

    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: baseColor,
        borderRadius: borderRadius,
        border: Border.all(
          color: highlightBorder
              ? NeumorphicPalette.accentBlue
              : NeumorphicPalette.borderLight,
          width: highlightBorder ? 1.5 : 1.0,
        ),
        boxShadow: inset
            ? const [
                BoxShadow(
                  color: NeumorphicPalette.darkShadow,
                  offset: Offset(2, 2),
                  blurRadius: 5,
                  spreadRadius: -2,
                ),
                BoxShadow(
                  color: NeumorphicPalette.lightShadow,
                  offset: Offset(-2, -2),
                  blurRadius: 5,
                  spreadRadius: -2,
                ),
              ]
            : const [
                BoxShadow(
                  color: NeumorphicPalette.lightShadow,
                  offset: Offset(-6, -6),
                  blurRadius: 12,
                ),
                BoxShadow(
                  color: NeumorphicPalette.darkShadow,
                  offset: Offset(6, 6),
                  blurRadius: 14,
                ),
              ],
      ),
      child: child,
    );
  }
}

class NeuButton extends StatefulWidget {
  final Widget child;
  final VoidCallback? onPressed;
  final bool active;
  final bool primary;
  final EdgeInsetsGeometry padding;

  const NeuButton({
    super.key,
    required this.child,
    required this.onPressed,
    this.active = false,
    this.primary = false,
    this.padding = const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
  });

  @override
  State<NeuButton> createState() => _NeuButtonState();
}

class _NeuButtonState extends State<NeuButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final isDown = _pressed || widget.active;
    final bgColor = widget.primary
        ? NeumorphicPalette.primaryBlue
        : (isDown ? NeumorphicPalette.insetSurface : NeumorphicPalette.surface);
    final fgColor = widget.primary
        ? Colors.white
        : (widget.active
            ? NeumorphicPalette.deepBlue
            : NeumorphicPalette.textPrimary);

    return GestureDetector(
      onTapDown: widget.onPressed == null
          ? null
          : (_) => setState(() => _pressed = true),
      onTapUp: widget.onPressed == null
          ? null
          : (_) {
              setState(() => _pressed = false);
              widget.onPressed?.call();
            },
      onTapCancel: () => setState(() => _pressed = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 90),
        padding: widget.padding,
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: widget.primary
                ? NeumorphicPalette.primaryBlue
                : (widget.active
                    ? NeumorphicPalette.accentBlue
                    : NeumorphicPalette.borderLight),
          ),
          boxShadow: isDown
              ? const [
                  BoxShadow(
                    color: NeumorphicPalette.darkShadow,
                    offset: Offset(2, 2),
                    blurRadius: 4,
                  ),
                  BoxShadow(
                    color: NeumorphicPalette.lightShadow,
                    offset: Offset(-2, -2),
                    blurRadius: 4,
                  ),
                ]
              : const [
                  BoxShadow(
                    color: NeumorphicPalette.lightShadow,
                    offset: Offset(-4, -4),
                    blurRadius: 8,
                  ),
                  BoxShadow(
                    color: NeumorphicPalette.darkShadow,
                    offset: Offset(4, 4),
                    blurRadius: 9,
                  ),
                ],
        ),
        child: DefaultTextStyle.merge(
          style: TextStyle(color: fgColor, fontWeight: FontWeight.w600),
          child: IconTheme.merge(
            data: IconThemeData(color: fgColor, size: 18),
            child: widget.child,
          ),
        ),
      ),
    );
  }
}
