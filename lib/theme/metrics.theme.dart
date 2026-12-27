import 'package:flutter/widgets.dart';

/// Misure dell'interfaccia: spaziature, raggi, altezze, larghezze.
class AppMetrics
{
	AppMetrics._();

	// ----------------------------- //
	// ----------------------------- //
	// ---------- SPACING ---------- //
	// ----------------------------- //
	// ----------------------------- //

	static const space2 = 2.0;
	static const space4 = 4.0;
	static const space6 = 6.0;
	static const space8 = 8.0;
	static const space10 = 10.0;
	static const space12 = 12.0;
	static const space14 = 14.0;
	static const space16 = 16.0;
	static const space18 = 18.0;
	static const space20 = 20.0;
	static const space24 = 24.0;
	static const space26 = 26.0;
	static const space32 = 32.0;

	/// Margine esterno del contenuto delle sezioni.
	static const pagePadding = space12;

	/// Spazio tra due pannelli di terminale (è anche la zona per trascinare).
	static const paneGap = space8;

	// --------------------------- //
	// --------------------------- //
	// ---------- RADII ---------- //
	// --------------------------- //
	// --------------------------- //

	/// Angolo esterno dei blocchi grandi (pannelli, colonne).
	static const radiusOuter = 22.0;

	/// Angolo interno, dove due blocchi si toccano.
	static const radiusInner = 7.0;

	static const radiusPopover = 16.0;
	static const radiusCard = 14.0;
	static const radiusGroup = 12.0;
	static const radiusControl = 10.0;
	static const radiusSmall = 9.0;
	static const radiusTiny = 7.0;
	static const radiusMini = 2.0;

	static const borderRadiusControl = BorderRadius.all(Radius.circular(radiusControl));
	static const borderRadiusSmall = BorderRadius.all(Radius.circular(radiusSmall));
	static const borderRadiusGroup = BorderRadius.all(Radius.circular(radiusGroup));
	static const borderRadiusCard = BorderRadius.all(Radius.circular(radiusCard));
	static const borderRadiusOuter = BorderRadius.all(Radius.circular(radiusOuter));

	// ----------------------------- //
	// ----------------------------- //
	// ---------- HEIGHTS ---------- //
	// ----------------------------- //
	// ----------------------------- //

	static const headerHeight = 48.0;
	static const footerHeight = 36.0;
	static const columnTitleHeight = 40.0;
	static const paneHeaderHeight = 38.0;

	static const fieldHeight = 42.0;
	static const fieldHeightSmall = 38.0;
	static const buttonHeight = 40.0;
	static const tabHeight = 34.0;
	static const sectionTabHeight = 36.0;
	static const iconButton = 32.0;
	static const iconButtonSmall = 28.0;
	static const windowButtonWidth = 46.0;
	static const switchWidth = 50.0;
	static const switchHeight = 28.0;
	static const choiceRowHeight = 50.0;
	static const colorSwatchSize = 26.0;
	static const hexFieldWidth = 104.0;

	/// Schede delle finestre nella barra di stato.
	static const statusChipHeight = 26.0;

	/// Striscia sensibile in basso che, in modalità Focus, fa comparire la barra di stato.
	static const revealStripHeight = 16.0;

	/// Larghezza minima per mostrare il promemoria delle scorciatoie nella barra di stato.
	static const statusHintsMinWidth = 1100.0;

	/// Suggerimento "ultimo comando" nell'intestazione del pannello.
	static const recallChipHeight = 24.0;
	static const recallChipMaxWidth = 280.0;

	/// Sotto questa larghezza il pannello mostra solo l'icona del suggerimento.
	static const recallCompactPaneWidth = 460.0;

	static const iconSize = 16.0;
	static const logoSize = 24.0;
	static const borderWidth = 1.0;
	static const activeBorderWidth = 2.0;

	// ---------------------------- //
	// ---------------------------- //
	// ---------- WIDTHS ---------- //
	// ---------------------------- //
	// ---------------------------- //

	static const brandWidth = 226.0;
	static const sessionsSidebarWidth = 236.0;
	static const collectionsWidth = 200.0;
	static const commandListWidth = 420.0;
	static const commandListMinWidth = 300.0;
	static const settingsCategoriesWidth = 236.0;
	static const settingsContentMaxWidth = 780.0;
	static const paletteWidth = 380.0;

	/// Navigazione veloce tra le finestre (prefisso + w).
	static const switcherMaxWidth = 1100.0;
	static const switcherMaxHeight = 560.0;
	static const switcherListWidth = 250.0;

	static const dialogWidth = 480.0;

	/// Elemento trascinato per riordinarlo: quanto si ingrandisce e quanto si alza.
	static const dragLift = 0.03;
	static const dragElevation = 10.0;

	static const minWindowSize = Size(960, 640);
	static const defaultWindowSize = Size(1360, 820);
}
