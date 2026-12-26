import 'package:flutter/material.dart';

import 'package:splitshell/theme/app.theme.dart';
import 'package:splitshell/theme/typography.theme.dart';

/// Campo di testo con un menu di valori suggeriti (si può comunque scrivere altro).
class ChoiceField extends StatelessWidget
{
	final TextEditingController controller;
	final List<String> choices;
	final String? hint;
	final bool autofocus;
	final bool monospace;
	final ValueChanged<String>? onChanged;
	final ValueChanged<String>? onSubmitted;

	const ChoiceField({
		super.key,
		required this.controller,
		this.choices = const [],
		this.hint,
		this.autofocus = false,
		this.monospace = false,
		this.onChanged,
		this.onSubmitted,
	});

	@override
	Widget build(BuildContext context)
	{
		final p = context.palette;
		return TextField(
			controller: controller,
			autofocus: autofocus,
			style: (monospace ? AppText.code : AppText.body).copyWith(color: p.text),
			onChanged: onChanged,
			onSubmitted: onSubmitted,
			decoration: InputDecoration(
				hintText: hint,
				suffixIcon: choices.isEmpty
					? null
					: PopupMenuButton<String>(
						tooltip: 'Pick a value',
						icon: Icon(Icons.arrow_drop_down, color: p.icon),
						onSelected: (value)
						{
							controller.text = value;
							onChanged?.call(value);
						},
						itemBuilder: (context) => [
							for (final c in choices) PopupMenuItem(value: c, child: Text(c)),
						],
					),
			),
		);
	}
}
