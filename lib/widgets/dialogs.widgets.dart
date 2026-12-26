import 'package:flutter/material.dart';

import 'package:splitshell/theme/app.theme.dart';
import 'package:splitshell/theme/metrics.theme.dart';
import 'package:splitshell/widgets/controls.widgets.dart';

/// Finestre di dialogo semplici: conferma, informazione, testo.

Future<bool> showConfirmDialog(
	BuildContext context, {
	required String title,
	required String message,
	String confirmLabel = 'Confirm',
	String cancelLabel = 'Cancel',
	bool danger = false,
})
async
{
	final result = await showDialog<bool>(
		context: context,
		builder: (context) => AlertDialog(
			title: Text(title),
			content: SizedBox(width: AppMetrics.dialogWidth, child: Text(message)),
			actions: [
				AppButton(label: cancelLabel, kind: AppButtonKind.ghost, onPressed: () => Navigator.of(context).pop(false)),
				AppButton(
					label: confirmLabel,
					kind: danger ? AppButtonKind.danger : AppButtonKind.primary,
					autofocus: true,
					onPressed: () => Navigator.of(context).pop(true),
				),
			],
		),
	);
	return result ?? false;
}

Future<void> showInfoDialog(BuildContext context, {required String title, required String message, String buttonLabel = 'OK'})
{
	return showDialog<void>(
		context: context,
		builder: (context) => AlertDialog(
			title: Text(title),
			content: SizedBox(width: AppMetrics.dialogWidth, child: Text(message)),
			actions: [
				AppButton(label: buttonLabel, kind: AppButtonKind.primary, autofocus: true, onPressed: () => Navigator.of(context).pop()),
			],
		),
	);
}

/// Chiede un testo (es. rinomina). Restituisce null se annullato.
Future<String?> showTextInputDialog(BuildContext context, {required String title, required String label, String initial = '', String confirmLabel = 'Save'})
{
	return showDialog<String>(
		context: context,
		builder: (context) => _TextInputDialog(title: title, label: label, initial: initial, confirmLabel: confirmLabel),
	);
}

class _TextInputDialog extends StatefulWidget
{
	final String title;
	final String label;
	final String initial;
	final String confirmLabel;

	const _TextInputDialog({required this.title, required this.label, required this.initial, required this.confirmLabel});

	@override
	State<_TextInputDialog> createState() => _TextInputDialogState();
}

class _TextInputDialogState extends State<_TextInputDialog>
{
	// -------------------------- //
	// -------------------------- //
	// ---------- DATA ---------- //
	// -------------------------- //
	// -------------------------- //

	late final _controller = TextEditingController(text: widget.initial)..selection = TextSelection(baseOffset: 0, extentOffset: widget.initial.length);

	// ------------------------------- //
	// ------------------------------- //
	// ---------- LIFECYCLE ---------- //
	// ------------------------------- //
	// ------------------------------- //

	@override
	void dispose()
	{
		_controller.dispose();
		super.dispose();
	}

	// ----------------------------- //
	// ----------------------------- //
	// ---------- METHODS ---------- //
	// ----------------------------- //
	// ----------------------------- //

	void _submit()
	{
		final text = _controller.text.trim();
		if (text.isEmpty) return;
		Navigator.of(context).pop(text);
	}

	// ------------------------ //
	// ------------------------ //
	// ---------- UI ---------- //
	// ------------------------ //
	// ------------------------ //

	@override
	Widget build(BuildContext context)
	{
		return AlertDialog(
			title: Text(widget.title),
			content: SizedBox(
				width: AppMetrics.dialogWidth,
				child: Column(
					mainAxisSize: MainAxisSize.min,
					crossAxisAlignment: CrossAxisAlignment.stretch,
					children: [
						FieldLabel(widget.label),
						const SizedBox(height: AppMetrics.space6),
						TextField(
							controller: _controller,
							autofocus: true,
							style: TextStyle(color: context.palette.text),
							onSubmitted: (_) => _submit(),
						),
					],
				),
			),
			actions: [
				AppButton(label: 'Cancel', kind: AppButtonKind.ghost, onPressed: () => Navigator.of(context).pop()),
				AppButton(label: widget.confirmLabel, kind: AppButtonKind.primary, onPressed: _submit),
			],
		);
	}
}
