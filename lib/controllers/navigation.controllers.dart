import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Le tre sezioni principali dell'app.
enum AppSection
{
	sessions('Sessions'),
	commands('Saved commands'),
	settings('Settings');

	final String label;

	const AppSection(this.label);
}

final sectionProvider = NotifierProvider<SectionController, AppSection>(SectionController.new);

class SectionController extends Notifier<AppSection>
{
	@override
	AppSection build() => AppSection.sessions;

	void go(AppSection section) => state = section;
}

/// Palette "Insert command" (Ctrl+K) aperta o chiusa.
final commandPaletteProvider = NotifierProvider<CommandPaletteController, bool>(CommandPaletteController.new);

class CommandPaletteController extends Notifier<bool>
{
	@override
	bool build() => false;

	void open() => state = true;

	void close() => state = false;

	/// Una sola finestra sospesa alla volta: aprendo questa si chiude l'altra.
	void toggle()
	{
		state = !state;
		if (state) ref.read(windowSwitcherProvider.notifier).close();
	}
}

/// Navigazione veloce tra sessioni e finestre (prefisso + w) aperta o chiusa.
final windowSwitcherProvider = NotifierProvider<WindowSwitcherController, bool>(WindowSwitcherController.new);

class WindowSwitcherController extends Notifier<bool>
{
	@override
	bool build() => false;

	void close() => state = false;

	void toggle()
	{
		state = !state;
		if (state) ref.read(commandPaletteProvider.notifier).close();
	}
}

/// Modalità Focus: nasconde colonna sessioni e barra di stato, restano solo i terminali.
final focusModeProvider = NotifierProvider<FocusModeController, bool>(FocusModeController.new);

class FocusModeController extends Notifier<bool>
{
	@override
	bool build() => false;

	void toggle() => state = !state;
}
