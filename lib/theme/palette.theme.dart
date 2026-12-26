import 'package:flutter/material.dart';

/// Colori dell'app. Per un nuovo tema basta una nuova istanza (vedi [AppPalette.dark] e [AppPalette.light]).
/// Nei widget si leggono con `context.palette` (vedi app.theme.dart).
class AppPalette extends ThemeExtension<AppPalette>
{
	// -------------------------- //
	// -------------------------- //
	// ---------- DATA ---------- //
	// -------------------------- //
	// -------------------------- //

	// Superfici: sfondo dell'app, campi, pannelli, elementi in rilievo, selezione.
	final Color background;
	final Color field;
	final Color surface;
	final Color surfaceRaised;
	final Color surfaceHigh;

	// Bordi.
	final Color border;
	final Color borderSoft;

	// Testo e icone.
	final Color text;
	final Color textStrong;
	final Color textSoft;
	final Color textMuted;
	final Color placeholder;
	final Color icon;
	final Color idle;

	// Accento e stati.
	final Color accent;
	final Color onAccent;
	final Color accentSoft;
	final Color danger;
	final Color warning;
	final Color info;
	final Color shadow;

	// Logo.
	final Color logoLight;
	final Color logoDark;

	// Terminale (16 colori ANSI + base).
	final Color termForeground;
	final Color termBackground;
	final Color termCursor;
	final Color termSelection;
	final List<Color> ansi;

	const AppPalette({
		required this.background,
		required this.field,
		required this.surface,
		required this.surfaceRaised,
		required this.surfaceHigh,
		required this.border,
		required this.borderSoft,
		required this.text,
		required this.textStrong,
		required this.textSoft,
		required this.textMuted,
		required this.placeholder,
		required this.icon,
		required this.idle,
		required this.accent,
		required this.onAccent,
		required this.accentSoft,
		required this.danger,
		required this.warning,
		required this.info,
		required this.shadow,
		required this.logoLight,
		required this.logoDark,
		required this.termForeground,
		required this.termBackground,
		required this.termCursor,
		required this.termSelection,
		required this.ansi,
	});

	/// Palette scura (dal mockup).
	static const dark = AppPalette(
		background: Color(0xFF0E1513),
		field: Color(0xFF14201C),
		surface: Color(0xFF1B2824),
		surfaceRaised: Color(0xFF24342F),
		surfaceHigh: Color(0xFF2E423B),
		border: Color(0xFF4A6159),
		borderSoft: Color(0xFF3A4F48),
		text: Color(0xFFE6EFEB),
		textStrong: Color(0xFFFFFFFF),
		textSoft: Color(0xFFB9C9C3),
		textMuted: Color(0xFFA9BBB4),
		placeholder: Color(0xFF93A69E),
		icon: Color(0xFFC9D6D1),
		idle: Color(0xFF7F958D),
		accent: Color(0xFF35EE3F),
		onAccent: Color(0xFF0E1513),
		accentSoft: Color(0xFF24402E),
		danger: Color(0xFFFF9A8B),
		warning: Color(0xFFFFD479),
		info: Color(0xFF8CC8FF),
		shadow: Color(0x8C000000),
		logoLight: Color(0xFFFFFFFF),
		logoDark: Color(0xFF1B2824),
		termForeground: Color(0xFFE6EFEB),
		termBackground: Color(0xFF1B2824),
		termCursor: Color(0xFF35EE3F),
		termSelection: Color(0x5935EE3F),
		ansi: [
			// normali: black, red, green, yellow, blue, magenta, cyan, white
			Color(0xFF0E1513),
			Color(0xFFFF7A6B),
			Color(0xFF2BC434),
			Color(0xFFE8B850),
			Color(0xFF5AA9F0),
			Color(0xFFC792EA),
			Color(0xFF4FD1C5),
			Color(0xFFC9D6D1),
			// brillanti
			Color(0xFF7F958D),
			Color(0xFFFF9A8B),
			Color(0xFF35EE3F),
			Color(0xFFFFD479),
			Color(0xFF8CC8FF),
			Color(0xFFDDB3FF),
			Color(0xFF8AE8DE),
			Color(0xFFFFFFFF),
		],
	);

	/// Palette chiara. L'accento è un verde più scuro del logo: su sfondo bianco
	/// si legge come testo e regge il testo bianco sopra (contrasto ~4.5:1).
	static const light = AppPalette(
		background: Color(0xFFE3EBE7),
		field: Color(0xFFF6F9F7),
		surface: Color(0xFFFFFFFF),
		surfaceRaised: Color(0xFFCBD9D2),
		surfaceHigh: Color(0xFFD3E0DA),
		border: Color(0xFF7A9187),
		borderSoft: Color(0xFFB7C7C0),
		text: Color(0xFF1B2824),
		textStrong: Color(0xFF1B2824),
		textSoft: Color(0xFF4F625A),
		textMuted: Color(0xFF4F625A),
		placeholder: Color(0xFF4F625A),
		icon: Color(0xFF33453E),
		idle: Color(0xFF6F857C),
		accent: Color(0xFF0B8A24),
		onAccent: Color(0xFFFFFFFF),
		accentSoft: Color(0xFFDDFBDF),
		danger: Color(0xFFB3261E),
		warning: Color(0xFF7A5000),
		info: Color(0xFF0B5CAD),
		shadow: Color(0x471B2824),
		logoLight: Color(0xFF1B2824),
		logoDark: Color(0xFFFFFFFF),
		termForeground: Color(0xFF1B2824),
		termBackground: Color(0xFFFFFFFF),
		termCursor: Color(0xFF0B8A24),
		termSelection: Color(0x590B8A24),
		ansi: [
			// normali: black, red, green, yellow, blue, magenta, cyan, white
			Color(0xFF1B2824),
			Color(0xFFB3261E),
			Color(0xFF08701E),
			Color(0xFF7A5000),
			Color(0xFF0B5CAD),
			Color(0xFF8A3FA8),
			Color(0xFF0B6E69),
			Color(0xFF4F625A),
			// brillanti (white e bright white sono scuri: su sfondo bianco sparirebbero)
			Color(0xFF64796F),
			Color(0xFFC93A2E),
			Color(0xFF0B8526),
			Color(0xFF8F6000),
			Color(0xFF1F6FC9),
			Color(0xFFA04CC0),
			Color(0xFF0C7F79),
			Color(0xFF33453E),
		],
	);

	// ----------------------------- //
	// ----------------------------- //
	// ---------- METHODS ---------- //
	// ----------------------------- //
	// ----------------------------- //

	/// Colore d'accento predefinito (il verde del logo).
	static const defaultAccent = Color(0xFF35EE3F);

	/// Colori d'accento proposti nelle impostazioni (il primo è quello predefinito).
	static const accentPresets = [
		defaultAccent,
		Color(0xFF3DD6F5),
		Color(0xFF5B9DFF),
		Color(0xFFB48CFF),
		Color(0xFFFF7AC6),
		Color(0xFFFF9F43),
		Color(0xFFFFD23F),
	];

	/// Stessa palette con un altro colore d'accento. Da [accent] si ricavano:
	/// sfondo delle selezioni, cursore e selezione del terminale, testo sopra l'accento.
	/// I colori ANSI del terminale restano uguali (hanno un significato: verde = ok, rosso = errore).
	AppPalette withAccent(Color accent)
	{
		if (accent.toARGB32() == this.accent.toARGB32()) return this;
		return AppPalette(
			background: background,
			field: field,
			surface: surface,
			surfaceRaised: surfaceRaised,
			surfaceHigh: surfaceHigh,
			border: border,
			borderSoft: borderSoft,
			text: text,
			textStrong: textStrong,
			textSoft: textSoft,
			textMuted: textMuted,
			placeholder: placeholder,
			icon: icon,
			idle: idle,
			accent: accent,
			onAccent: onAccentFor(accent),
			accentSoft: Color.lerp(surface, accent, 0.18)!,
			danger: danger,
			warning: warning,
			info: info,
			shadow: shadow,
			logoLight: logoLight,
			logoDark: logoDark,
			termForeground: termForeground,
			termBackground: termBackground,
			termCursor: accent,
			termSelection: accent.withValues(alpha: 0.35),
			ansi: ansi,
		);
	}

	/// Testo leggibile sopra l'accento: scuro su colori chiari, bianco su colori scuri.
	/// Colori fissi, uguali in tutti i temi (nel tema chiaro `background`/`textStrong` sono invertiti).
	Color onAccentFor(Color accent) => accent.computeLuminance() > 0.3 ? _ink : _white;

	static const _ink = Color(0xFF0E1513);
	static const _white = Color(0xFFFFFFFF);

	@override
	AppPalette copyWith() => this;

	@override
	AppPalette lerp(covariant AppPalette? other, double t) => (other == null || t < 0.5) ? this : other;
}
