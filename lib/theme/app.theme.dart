import 'package:flutter/material.dart';

import 'package:splitshell/theme/metrics.theme.dart';
import 'package:splitshell/theme/palette.theme.dart';
import 'package:splitshell/theme/typography.theme.dart';

/// Accesso rapido alla palette: `context.palette.accent`.
extension AppThemeContext on BuildContext
{
	AppPalette get palette => Theme.of(this).extension<AppPalette>() ?? AppPalette.dark;
}

/// Costruisce il [ThemeData] di Flutter a partire da palette, font e misure.
class AppTheme
{
	AppTheme._();

	/// Tema scuro. [accent] null = verde predefinito.
	static ThemeData dark({Color? accent}) => build(accent == null ? AppPalette.dark : AppPalette.dark.withAccent(accent), Brightness.dark);

	/// Tema chiaro. [accent] null = verde predefinito del tema chiaro (più scuro, leggibile su bianco).
	static ThemeData light({Color? accent}) => build(accent == null ? AppPalette.light : AppPalette.light.withAccent(accent), Brightness.light);

	static ThemeData build(AppPalette p, Brightness brightness)
	{
		final scheme = ColorScheme(
			brightness: brightness,
			primary: p.accent,
			onPrimary: p.onAccent,
			secondary: p.surfaceHigh,
			onSecondary: p.textStrong,
			error: p.danger,
			onError: p.onAccent,
			surface: p.surface,
			onSurface: p.text,
			surfaceContainerLowest: p.background,
			surfaceContainerLow: p.field,
			surfaceContainer: p.surface,
			surfaceContainerHigh: p.surfaceRaised,
			surfaceContainerHighest: p.surfaceHigh,
			onSurfaceVariant: p.textSoft,
			outline: p.border,
			outlineVariant: p.borderSoft,
			shadow: p.shadow,
		);

		final fieldBorder = OutlineInputBorder(
			borderRadius: AppMetrics.borderRadiusControl,
			borderSide: BorderSide(color: p.border, width: AppMetrics.borderWidth),
		);

		return ThemeData(
			useMaterial3: true,
			brightness: brightness,
			colorScheme: scheme,
			scaffoldBackgroundColor: p.background,
			canvasColor: p.background,
			fontFamily: AppFonts.ui,
			fontFamilyFallback: AppFonts.uiFallback,
			textTheme: _textTheme(p),
			extensions: [p],
			dividerColor: p.borderSoft,
			dividerTheme: DividerThemeData(color: p.borderSoft, thickness: 1, space: 1),
			hoverColor: p.textStrong.withValues(alpha: 0.06),
			splashFactory: NoSplash.splashFactory,
			textSelectionTheme: TextSelectionThemeData(
				cursorColor: p.accent,
				selectionColor: p.termSelection,
				selectionHandleColor: p.accent,
			),
			inputDecorationTheme: InputDecorationTheme(
				filled: true,
				fillColor: p.field,
				isDense: true,
				contentPadding: const EdgeInsets.symmetric(horizontal: AppMetrics.space14, vertical: AppMetrics.space12),
				hintStyle: AppText.body.copyWith(color: p.placeholder),
				labelStyle: AppText.body.copyWith(color: p.textSoft),
				border: fieldBorder,
				enabledBorder: fieldBorder,
				focusedBorder: fieldBorder.copyWith(borderSide: BorderSide(color: p.accent, width: AppMetrics.borderWidth)),
				errorBorder: fieldBorder.copyWith(borderSide: BorderSide(color: p.danger, width: AppMetrics.borderWidth)),
				focusedErrorBorder: fieldBorder.copyWith(borderSide: BorderSide(color: p.danger, width: AppMetrics.borderWidth)),
				errorStyle: AppText.small.copyWith(color: p.danger),
			),
			dialogTheme: DialogThemeData(
				backgroundColor: p.surface,
				surfaceTintColor: Colors.transparent,
				shape: const RoundedRectangleBorder(borderRadius: AppMetrics.borderRadiusOuter),
				titleTextStyle: AppText.section.copyWith(color: p.text),
				contentTextStyle: AppText.bodyLight.copyWith(color: p.textSoft),
			),
			popupMenuTheme: PopupMenuThemeData(
				color: p.surfaceRaised,
				surfaceTintColor: Colors.transparent,
				shape: const RoundedRectangleBorder(borderRadius: AppMetrics.borderRadiusGroup),
				textStyle: AppText.body.copyWith(color: p.text),
				labelTextStyle: WidgetStatePropertyAll(AppText.body.copyWith(color: p.text)),
			),
			menuTheme: MenuThemeData(
				style: MenuStyle(
					backgroundColor: WidgetStatePropertyAll(p.surfaceRaised),
					surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
					shape: const WidgetStatePropertyAll(RoundedRectangleBorder(borderRadius: AppMetrics.borderRadiusGroup)),
				),
			),
			tooltipTheme: TooltipThemeData(
				decoration: BoxDecoration(color: p.surfaceHigh, borderRadius: AppMetrics.borderRadiusSmall),
				textStyle: AppText.small.copyWith(color: p.text),
				waitDuration: const Duration(milliseconds: 500),
			),
			scrollbarTheme: ScrollbarThemeData(
				thumbColor: WidgetStatePropertyAll(p.borderSoft),
				radius: const Radius.circular(AppMetrics.radiusSmall),
			),
			snackBarTheme: SnackBarThemeData(
				backgroundColor: p.surfaceRaised,
				contentTextStyle: AppText.body.copyWith(color: p.text),
				behavior: SnackBarBehavior.floating,
				shape: const RoundedRectangleBorder(borderRadius: AppMetrics.borderRadiusControl),
			),
			progressIndicatorTheme: ProgressIndicatorThemeData(color: p.accent),
		);
	}

	static TextTheme _textTheme(AppPalette p)
	{
		final base = AppText.body.copyWith(color: p.text);
		return TextTheme(
			displayLarge: AppText.heading.copyWith(color: p.text),
			displayMedium: AppText.heading.copyWith(color: p.text),
			displaySmall: AppText.heading.copyWith(color: p.text),
			headlineLarge: AppText.heading.copyWith(color: p.text),
			headlineMedium: AppText.section.copyWith(color: p.text),
			headlineSmall: AppText.section.copyWith(color: p.text),
			titleLarge: AppText.section.copyWith(color: p.text),
			titleMedium: AppText.title.copyWith(color: p.text),
			titleSmall: AppText.title.copyWith(color: p.text),
			bodyLarge: base,
			bodyMedium: base,
			bodySmall: AppText.small.copyWith(color: p.textSoft),
			labelLarge: AppText.button.copyWith(color: p.text),
			labelMedium: AppText.caption.copyWith(color: p.text),
			labelSmall: AppText.small.copyWith(color: p.textMuted),
		);
	}
}
