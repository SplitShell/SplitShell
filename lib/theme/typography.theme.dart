import 'package:flutter/material.dart';

/// Font e stili di testo. I colori NON sono qui: si aggiungono con `.copyWith(color: ...)`
/// prendendoli dalla palette, oppure arrivano dal tema.
class AppFonts
{
	AppFonts._();

	static const ui = 'Quicksand';
	static const uiFallback = ['Segoe UI', 'Arial', 'Noto Sans', 'DejaVu Sans'];

	static const mono = 'JetBrains Mono';
	static const monoFallback = ['Cascadia Mono', 'Consolas', 'Courier New', 'DejaVu Sans Mono', 'Liberation Mono', 'monospace'];

	/// Font predefinito del terminale (modificabile nelle impostazioni).
	static const terminalDefault = mono;
}

/// Dimensioni del testo.
class AppTextSize
{
	AppTextSize._();

	static const tiny = 12.5;
	static const small = 13.0;
	static const caption = 13.5;
	static const body = 15.0;
	static const title = 17.0;
	static const section = 22.0;
	static const heading = 24.0;

	static const mono = 13.5;
	static const monoLarge = 14.5;

	/// Sezioni nella barra in alto.
	static const tab = 12.0;
}

/// Stili di testo pronti.
class AppText
{
	AppText._();

	static TextStyle ui(double size, {FontWeight weight = FontWeight.w600, double? height, double? letterSpacing})
	{
		return TextStyle(
			fontFamily: AppFonts.ui,
			fontFamilyFallback: AppFonts.uiFallback,
			fontSize: size,
			fontWeight: weight,
			height: height,
			letterSpacing: letterSpacing,
		);
	}

	static TextStyle mono(double size, {FontWeight weight = FontWeight.w400, double? height, double? letterSpacing})
	{
		return TextStyle(
			fontFamily: AppFonts.mono,
			fontFamilyFallback: AppFonts.monoFallback,
			fontSize: size,
			fontWeight: weight,
			height: height,
			letterSpacing: letterSpacing,
		);
	}

	/// Testo normale dell'interfaccia.
	static final body = ui(AppTextSize.body);
	static final bodyLight = ui(AppTextSize.body, weight: FontWeight.w500);
	static final small = ui(AppTextSize.small);
	static final caption = ui(AppTextSize.caption);
	static final captionLight = ui(AppTextSize.caption, weight: FontWeight.w500);

	/// Nome dell'app nella barra in alto.
	static final brand = ui(AppTextSize.title, weight: FontWeight.w700, letterSpacing: -0.5);

	/// Titolo delle colonne (Sessions, Collections, Settings).
	static final title = ui(AppTextSize.title, weight: FontWeight.w700);

	/// Titolo di una sezione delle impostazioni.
	static final section = ui(AppTextSize.section, weight: FontWeight.w700, letterSpacing: -0.4);

	/// Titolo grande (nome del comando).
	static final heading = ui(AppTextSize.heading, weight: FontWeight.w700, height: 1.2, letterSpacing: -0.5);

	static final button = ui(AppTextSize.body, weight: FontWeight.w600);
	static final buttonStrong = ui(AppTextSize.body, weight: FontWeight.w700);

	/// Codice / comandi.
	static final code = mono(AppTextSize.mono);
	static final codeSmall = mono(AppTextSize.small, height: 1.5);
	static final codeLarge = mono(AppTextSize.monoLarge, height: 1.6);
	static final codeStrong = mono(AppTextSize.mono, weight: FontWeight.w600);

	/// Sezioni nella barra in alto (in maiuscolo).
	static final sectionTab = mono(AppTextSize.tab, weight: FontWeight.w600, letterSpacing: 1.2);
}
