import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';

import 'package:splitshell/models/shell.models.dart';
import 'package:splitshell/services/utils.services.dart';
import 'package:splitshell/theme/app.theme.dart';
import 'package:splitshell/theme/metrics.theme.dart';
import 'package:splitshell/theme/typography.theme.dart';
import 'package:splitshell/widgets/controls.widgets.dart';

/// Finestra per aggiungere una shell personalizzata (es. un'altra versione di bash).
Future<ShellInfo?> showShellDialog(BuildContext context)
{
	return showDialog<ShellInfo>(context: context, builder: (context) => const ShellDialog());
}

class ShellDialog extends StatefulWidget
{
	const ShellDialog({super.key});

	@override
	State<ShellDialog> createState() => _ShellDialogState();
}

class _ShellDialogState extends State<ShellDialog>
{
	// -------------------------- //
	// -------------------------- //
	// ---------- DATA ---------- //
	// -------------------------- //
	// -------------------------- //

	final _formKey = GlobalKey<FormState>();
	final _name = TextEditingController();
	final _path = TextEditingController();
	final _args = TextEditingController();

	// ------------------------------- //
	// ------------------------------- //
	// ---------- LIFECYCLE ---------- //
	// ------------------------------- //
	// ------------------------------- //

	@override
	void dispose()
	{
		_name.dispose();
		_path.dispose();
		_args.dispose();
		super.dispose();
	}

	// ----------------------------- //
	// ----------------------------- //
	// ---------- METHODS ---------- //
	// ----------------------------- //
	// ----------------------------- //

	Future<void> _browse() async
	{
		final file = await openFile(
			acceptedTypeGroups: [
				if (Utils.isWindows) const XTypeGroup(label: 'Programs', extensions: ['exe']),
			],
			confirmButtonText: 'Select',
		);
		if (file == null) return;
		setState(()
		{
			_path.text = file.path;
			if (_name.text.trim().isEmpty) _name.text = file.name.replaceAll(RegExp(r'\.exe$', caseSensitive: false), '');
		});
	}

	void _submit()
	{
		if (!_formKey.currentState!.validate()) return;

		Navigator.of(context).pop(ShellInfo(
			id: Utils.newId('custom'),
			name: _name.text.trim(),
			executable: _path.text.trim(),
			arguments: Utils.splitArgs(_args.text),
			isCustom: true,
		));
	}

	static String? _required(String? value) => (value == null || value.trim().isEmpty) ? 'Required' : null;

	static String? _validatePath(String? value)
	{
		final path = value?.trim() ?? '';
		if (path.isEmpty) return 'Required';
		if (!File(path).existsSync()) return 'File not found';
		return null;
	}

	// ------------------------ //
	// ------------------------ //
	// ---------- UI ---------- //
	// ------------------------ //
	// ------------------------ //

	@override
	Widget build(BuildContext context)
	{
		final p = context.palette;
		final text = AppText.body.copyWith(color: p.text);
		final code = AppText.code.copyWith(color: p.text);

		return AlertDialog(
			title: const Text('Add a shell'),
			content: SizedBox(
				width: AppMetrics.dialogWidth,
				child: Form(
					key: _formKey,
					child: Column(
						mainAxisSize: MainAxisSize.min,
						crossAxisAlignment: CrossAxisAlignment.stretch,
						children: [
							const FieldLabel('Name'),
							const SizedBox(height: AppMetrics.space6),
							TextFormField(
								controller: _name,
								autofocus: true,
								style: text,
								decoration: InputDecoration(hintText: Utils.isWindows ? 'e.g. MSYS2 bash' : 'e.g. fish'),
								validator: _required,
							),
							const SizedBox(height: AppMetrics.space14),
							const FieldLabel('Executable'),
							const SizedBox(height: AppMetrics.space6),
							Row(
								crossAxisAlignment: CrossAxisAlignment.start,
								children: [
									Expanded(
										child: TextFormField(
											controller: _path,
											style: code,
											decoration: InputDecoration(hintText: Utils.isWindows ? r'e.g. C:\msys64\usr\bin\bash.exe' : 'e.g. /usr/bin/fish'),
											validator: _validatePath,
										),
									),
									const SizedBox(width: AppMetrics.space8),
									AppButton(label: 'Browse', onPressed: _browse, height: AppMetrics.fieldHeight),
								],
							),
							const SizedBox(height: AppMetrics.space14),
							const FieldLabel('Arguments (optional)'),
							const SizedBox(height: AppMetrics.space6),
							TextFormField(
								controller: _args,
								style: code,
								decoration: const InputDecoration(
									hintText: 'e.g. --login -i',
									helperText: 'Separated by spaces. Use double quotes for values with spaces.',
								),
							),
						],
					),
				),
			),
			actions: [
				AppButton(label: 'Cancel', kind: AppButtonKind.ghost, onPressed: () => Navigator.of(context).pop()),
				AppButton(label: 'Add', kind: AppButtonKind.primary, onPressed: _submit),
			],
		);
	}
}
