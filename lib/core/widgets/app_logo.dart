import 'package:material_ui/material_ui.dart';

/// Logo adaptativo de la aplicación según el brillo actual del tema (claro/oscuro).
class AppLogo extends StatelessWidget {
  const AppLogo({super.key, this.size = 40, this.semanticLabel});

  final double size;
  final String? semanticLabel;

  static const String lightAsset = 'assets/branding/logo_light.png';
  static const String darkAsset = 'assets/branding/logo_dark.png';

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Image.asset(
      isDark ? darkAsset : lightAsset,
      width: size,
      height: size,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.high,
      semanticLabel: semanticLabel ?? 'Responsabilidad Financiera',
    );
  }
}
