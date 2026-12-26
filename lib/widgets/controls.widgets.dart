import 'package:flutter/material.dart';

import 'package:splitshell/theme/app.theme.dart';
import 'package:splitshell/theme/metrics.theme.dart';
import 'package:splitshell/theme/palette.theme.dart';
import 'package:splitshell/theme/typography.theme.dart';

/// Componenti base dell'interfaccia (pulsanti, interruttori, voci di elenco...).
/// Tutti i colori e le misure arrivano da `theme/`.

// ----------------------------- //
// ----------------------------- //
// ---------- BUTTONS ---------- //
// ----------------------------- //
// ----------------------------- //

enum AppButtonKind { primary, secondary, ghost, danger }

class AppButton extends StatelessWidget
{
	final String label;
	final VoidCallback? onPressed;
	final AppButtonKind kind;
	final IconData? icon;
	final double height;
	final Widget? trailing;
	final bool autofocus;

	const AppButton({
		super.key,
		required this.label,
		required this.onPressed,
		this.kind = AppButtonKind.secondary,
		this.icon,
		this.height = AppMetrics.buttonHeight,
		this.trailing,
		this.autofocus = false,
	});

	@override
	Widget build(BuildContext context)
	{
		final p = context.palette;
		final (background, foreground) = switch (kind)
		{
			AppButtonKind.primary => (p.accent, p.onAccent),
			AppButtonKind.secondary => (p.surfaceHigh, p.text),
			AppButtonKind.ghost => (Colors.transparent, p.text),
			AppButtonKind.danger => (Colors.transparent, p.danger),
		};
		final strong = kind == AppButtonKind.primary;

		return TextButton(
			onPressed: onPressed,
			autofocus: autofocus,
			style: TextButton.styleFrom(
				backgroundColor: background,
				foregroundColor: foreground,
				disabledBackgroundColor: kind == AppButtonKind.primary ? p.surfaceHigh : background,
				disabledForegroundColor: p.textMuted,
				minimumSize: Size(0, height),
				fixedSize: Size.fromHeight(height),
				padding: EdgeInsets.symmetric(horizontal: strong ? AppMetrics.space20 : AppMetrics.space14),
				shape: const RoundedRectangleBorder(borderRadius: AppMetrics.borderRadiusControl),
				textStyle: strong ? AppText.buttonStrong : AppText.button,
			),
			child: Row(
				mainAxisSize: MainAxisSize.min,
				children: [
					if (icon != null) ...[Icon(icon, size: AppMetrics.iconSize + 2), const SizedBox(width: AppMetrics.space8)],
					Text(label, maxLines: 1),
					if (trailing != null) ...[const SizedBox(width: AppMetrics.space8), trailing!],
				],
			),
		);
	}
}

/// Pulsante quadrato con sola icona.
class AppIconButton extends StatelessWidget
{
	final IconData? icon;
	final Widget? child;
	final String tooltip;
	final VoidCallback? onPressed;
	final double size;
	final Color? color;
	final Color? background;

	const AppIconButton({
		super.key,
		this.icon,
		this.child,
		required this.tooltip,
		required this.onPressed,
		this.size = AppMetrics.iconButton,
		this.color,
		this.background,
	});

	@override
	Widget build(BuildContext context)
	{
		final p = context.palette;
		return Tooltip(
			message: tooltip,
			child: SizedBox.square(
				dimension: size,
				child: Material(
					color: background ?? Colors.transparent,
					borderRadius: BorderRadius.circular(size <= AppMetrics.iconButtonSmall ? AppMetrics.radiusTiny : AppMetrics.radiusSmall),
					clipBehavior: Clip.antiAlias,
					child: InkWell(
						onTap: onPressed,
						child: Center(child: child ?? Icon(icon, size: AppMetrics.iconSize, color: color ?? p.icon)),
					),
				),
			),
		);
	}
}

// ------------------------------- //
// ------------------------------- //
// ---------- SELECTORS ---------- //
// ------------------------------- //
// ------------------------------- //

/// Gruppo di opzioni affiancate (es. Use / Edit, Dark / Light).
class SegmentedToggle<T> extends StatelessWidget
{
	final List<(T, String)> options;
	final T selected;
	final ValueChanged<T> onChanged;

	/// Opzioni non ancora disponibili, con il motivo (tooltip).
	final Map<T, String> disabled;

	const SegmentedToggle({super.key, required this.options, required this.selected, required this.onChanged, this.disabled = const {}});

	@override
	Widget build(BuildContext context)
	{
		final p = context.palette;
		return Container(
			padding: const EdgeInsets.all(AppMetrics.space4),
			decoration: BoxDecoration(color: p.background, borderRadius: AppMetrics.borderRadiusGroup),
			child: Row(
				mainAxisSize: MainAxisSize.min,
				children: [
					for (final (value, label) in options) ...[
						if (value != options.first.$1) const SizedBox(width: AppMetrics.space4),
						_segment(p, value, label),
					],
				],
			),
		);
	}

	Widget _segment(AppPalette p, T value, String label)
	{
		final on = value == selected;
		final reason = disabled[value];
		final button = TextButton(
			onPressed: reason != null ? null : () => onChanged(value),
			style: TextButton.styleFrom(
				backgroundColor: on ? p.surfaceHigh : Colors.transparent,
				foregroundColor: on ? p.textStrong : p.textSoft,
				disabledForegroundColor: p.idle,
				minimumSize: const Size(0, AppMetrics.tabHeight),
				fixedSize: const Size.fromHeight(AppMetrics.tabHeight),
				padding: const EdgeInsets.symmetric(horizontal: AppMetrics.space14),
				shape: const RoundedRectangleBorder(borderRadius: AppMetrics.borderRadiusSmall),
				textStyle: AppText.button,
			),
			child: Text(label),
		);
		return reason == null ? button : Tooltip(message: reason, child: button);
	}
}

/// Scelte a "pastiglia" (es. valori di un parametro, dove eseguire).
class ChoiceChips<T> extends StatelessWidget
{
	final List<(T, String)> options;
	final T? selected;
	final ValueChanged<T> onChanged;

	const ChoiceChips({super.key, required this.options, required this.selected, required this.onChanged});

	@override
	Widget build(BuildContext context)
	{
		final p = context.palette;
		return Wrap(
			spacing: AppMetrics.space6,
			runSpacing: AppMetrics.space6,
			children: [
				for (final (value, label) in options)
					OutlinedButton(
						onPressed: () => onChanged(value),
						style: OutlinedButton.styleFrom(
							backgroundColor: value == selected ? p.accentSoft : Colors.transparent,
							foregroundColor: value == selected ? p.textStrong : p.icon,
							side: BorderSide(color: value == selected ? p.accent : p.border),
							minimumSize: const Size(0, AppMetrics.buttonHeight),
							padding: const EdgeInsets.symmetric(horizontal: AppMetrics.space16),
							shape: const RoundedRectangleBorder(borderRadius: AppMetrics.borderRadiusControl),
							textStyle: AppText.button,
						),
						child: Text(label),
					),
			],
		);
	}
}

/// Interruttore on/off.
class AppSwitch extends StatelessWidget
{
	final bool value;
	final ValueChanged<bool>? onChanged;
	final String semanticLabel;

	const AppSwitch({super.key, required this.value, required this.onChanged, required this.semanticLabel});

	@override
	Widget build(BuildContext context)
	{
		final p = context.palette;
		const knob = AppMetrics.switchHeight - AppMetrics.space6;
		return Semantics(
			toggled: value,
			label: semanticLabel,
			child: GestureDetector(
				onTap: onChanged == null ? null : () => onChanged!(!value),
				child: MouseRegion(
					cursor: SystemMouseCursors.click,
					child: AnimatedContainer(
						duration: const Duration(milliseconds: 120),
						width: AppMetrics.switchWidth,
						height: AppMetrics.switchHeight,
						padding: const EdgeInsets.all(3),
						alignment: value ? Alignment.centerRight : Alignment.centerLeft,
						decoration: BoxDecoration(color: value ? p.accent : p.border, borderRadius: BorderRadius.circular(AppMetrics.switchHeight / 2)),
						child: Container(
							width: knob,
							height: knob,
							decoration: BoxDecoration(color: value ? p.onAccent : p.text, shape: BoxShape.circle),
						),
					),
				),
			),
		);
	}
}

/// Cerchio di selezione (radio).
class RadioDot extends StatelessWidget
{
	final bool selected;

	const RadioDot({super.key, required this.selected});

	@override
	Widget build(BuildContext context)
	{
		final p = context.palette;
		return Container(
			width: 18,
			height: 18,
			decoration: BoxDecoration(
				shape: BoxShape.circle,
				border: Border.all(color: selected ? p.accent : p.idle, width: selected ? 5 : 2),
			),
		);
	}
}

// --------------------------- //
// --------------------------- //
// ---------- LISTS ---------- //
// --------------------------- //
// --------------------------- //

/// Voce di una colonna laterale (sezioni, categorie, raccolte).
class NavItem extends StatelessWidget
{
	final String label;
	final bool selected;
	final VoidCallback onTap;
	final String? trailing;
	final Widget? leading;
	final void Function(Offset position)? onSecondaryTap;
	final EdgeInsets padding;
	final TextStyle? style;
	final Color? selectedColor;

	const NavItem({
		super.key,
		required this.label,
		required this.selected,
		required this.onTap,
		this.trailing,
		this.leading,
		this.onSecondaryTap,
		this.padding = const EdgeInsets.symmetric(horizontal: AppMetrics.space12, vertical: AppMetrics.space10),
		this.style,
		this.selectedColor,
	});

	@override
	Widget build(BuildContext context)
	{
		final p = context.palette;
		return Material(
			color: selected ? (selectedColor ?? p.surfaceRaised) : Colors.transparent,
			borderRadius: AppMetrics.borderRadiusControl,
			clipBehavior: Clip.antiAlias,
			child: InkWell(
				onTap: onTap,
				onSecondaryTapUp: onSecondaryTap == null ? null : (d) => onSecondaryTap!(d.globalPosition),
				child: Padding(
					padding: padding,
					child: Row(
						children: [
							if (leading != null) ...[leading!, const SizedBox(width: AppMetrics.space10)],
							Expanded(
								child: Text(
									label,
									maxLines: 1,
									overflow: TextOverflow.ellipsis,
									style: (style ?? AppText.body).copyWith(color: selected ? p.textStrong : p.icon),
								),
							),
							if (trailing != null) Text(trailing!, style: AppText.small.copyWith(color: p.textMuted)),
						],
					),
				),
			),
		);
	}
}

/// Titolo in cima a una colonna, con un'eventuale azione a destra.
class ColumnTitle extends StatelessWidget
{
	final String text;
	final Widget? trailing;

	const ColumnTitle(this.text, {super.key, this.trailing});

	@override
	Widget build(BuildContext context)
	{
		return SizedBox(
			height: AppMetrics.columnTitleHeight,
			child: Padding(
				padding: const EdgeInsets.only(left: AppMetrics.space4),
				child: Row(
					children: [
						Expanded(child: Text(text, style: AppText.title.copyWith(color: context.palette.text))),
						?trailing,
					],
				),
			),
		);
	}
}

/// Etichetta sopra un campo.
class FieldLabel extends StatelessWidget
{
	final String text;

	const FieldLabel(this.text, {super.key});

	@override
	Widget build(BuildContext context) => Text(text, style: AppText.body.copyWith(color: context.palette.text));
}

/// Tasto o combinazione (es. `Ctrl+B`).
class KeyBadge extends StatelessWidget
{
	final String text;

	const KeyBadge(this.text, {super.key});

	@override
	Widget build(BuildContext context)
	{
		final p = context.palette;
		return Container(
			padding: const EdgeInsets.symmetric(horizontal: AppMetrics.space12, vertical: AppMetrics.space8),
			decoration: BoxDecoration(color: p.background, borderRadius: BorderRadius.circular(AppMetrics.radiusTiny + 1)),
			child: Text(text, style: AppText.codeStrong.copyWith(color: p.text)),
		);
	}
}

/// "Card" sospesa sopra i terminali (barre che compaiono in modalità Focus).
class FloatingCard extends StatelessWidget
{
	final Widget child;

	const FloatingCard({super.key, required this.child});

	@override
	Widget build(BuildContext context)
	{
		final p = context.palette;
		return Container(
			margin: const EdgeInsets.all(AppMetrics.space8),
			clipBehavior: Clip.antiAlias,
			decoration: BoxDecoration(
				color: p.surfaceRaised,
				borderRadius: AppMetrics.borderRadiusGroup,
				boxShadow: [BoxShadow(color: p.shadow, blurRadius: 30, offset: const Offset(0, 8))],
			),
			child: child,
		);
	}
}

/// Elemento mentre lo si trascina per riordinarlo (sessioni, finestre):
/// si solleva un poco, con ombra e sfondo, come una card presa in mano.
class DragProxy extends StatelessWidget
{
	final Animation<double> animation;
	final Widget child;

	const DragProxy({super.key, required this.animation, required this.child});

	@override
	Widget build(BuildContext context)
	{
		final p = context.palette;
		return AnimatedBuilder(
			animation: animation,
			child: child,
			builder: (context, child)
			{
				final t = Curves.easeOut.transform(animation.value);
				return Transform.scale(
					scale: 1 + AppMetrics.dragLift * t,
					child: Material(
						color: Color.lerp(Colors.transparent, p.surfaceRaised, t),
						borderRadius: AppMetrics.borderRadiusCard,
						shadowColor: p.shadow,
						elevation: AppMetrics.dragElevation * t,
						child: child,
					),
				);
			},
		);
	}
}

/// Logo dell'app.
class LogoMark extends StatelessWidget
{
	final double size;

	const LogoMark({super.key, this.size = AppMetrics.logoSize});

	@override
	Widget build(BuildContext context)
	{
		return Image.asset('assets/app/logo.png', width: size, height: size, filterQuality: FilterQuality.medium);
	}
}

// --------------------------- //
// --------------------------- //
// ---------- MENUS ---------- //
// --------------------------- //
// --------------------------- //

/// Voce di un menu contestuale (tasto destro).
class MenuAction
{
	final String label;
	final VoidCallback onSelected;
	final bool danger;

	const MenuAction(this.label, this.onSelected, {this.danger = false});
}

/// Mostra un menu contestuale nella posizione [position] (coordinate globali).
Future<void> showContextActions(BuildContext context, Offset position, List<MenuAction> actions) async
{
	final p = context.palette;
	final overlay = Overlay.of(context).context.findRenderObject() as RenderBox;
	final selected = await showMenu<int>(
		context: context,
		position: RelativeRect.fromRect(position & const Size(1, 1), Offset.zero & overlay.size),
		items: [
			for (final (i, action) in actions.indexed)
				PopupMenuItem(
					value: i,
					height: AppMetrics.fieldHeightSmall,
					child: Text(action.label, style: AppText.body.copyWith(color: action.danger ? p.danger : p.text)),
				),
		],
	);
	if (selected != null) actions[selected].onSelected();
}
