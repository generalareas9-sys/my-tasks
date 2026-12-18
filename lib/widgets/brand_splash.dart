import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

class BrandSplash extends StatelessWidget {
  const BrandSplash({super.key});

  static const _background = Color(0xFF080711);
  static const _primaryText = Color(0xFFF7F2FF);
  static const _secondaryText = Color(0xFFB9A8D8);

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
    value: const SystemUiOverlayStyle(
      statusBarColor: _background,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: _background,
      systemNavigationBarIconBrightness: Brightness.light,
    ),
    child: Scaffold(
      backgroundColor: _background,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset(
              'assets/brand/my_tasks_logo.png',
              width: 140,
              height: 140,
              semanticLabel: 'My Tasks check-list logo',
            ),
            const SizedBox(height: 4),
            Text(
              'My Tasks',
              style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                color: _primaryText,
                fontWeight: FontWeight.w800,
                letterSpacing: -.5,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'A little more focus, every day.',
              style: Theme.of(context).textTheme.bodyMedium
                  ?.copyWith(color: _secondaryText),
            ),
          ],
        ),
      ),
    ),
  );
}
