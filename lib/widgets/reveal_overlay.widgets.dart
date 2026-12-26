import 'dart:async';

import 'package:flutter/material.dart';

import 'package:splitshell/theme/metrics.theme.dart';

/// Modalità Focus: una striscia invisibile sul bordo (in alto o in basso).
/// Al passaggio del mouse compare [child] sopra i terminali; sparisce quando
/// il mouse si allontana.
class RevealOverlay extends StatefulWidget
{
	final Widget child;

	/// True = bordo superiore, false = bordo inferiore.
	final bool fromTop;

	const RevealOverlay({super.key, required this.child, required this.fromTop});

	@override
	State<RevealOverlay> createState() => _RevealOverlayState();
}

class _RevealOverlayState extends State<RevealOverlay>
{
	// -------------------------- //
	// -------------------------- //
	// ---------- DATA ---------- //
	// -------------------------- //
	// -------------------------- //

	static const _hideDelay = Duration(milliseconds: 350);
	static const _animation = Duration(milliseconds: 160);

	bool _visible = false;
	Timer? _hideTimer;

	// ------------------------------- //
	// ------------------------------- //
	// ---------- LIFECYCLE ---------- //
	// ------------------------------- //
	// ------------------------------- //

	@override
	void dispose()
	{
		_hideTimer?.cancel();
		super.dispose();
	}

	// ----------------------------- //
	// ----------------------------- //
	// ---------- METHODS ---------- //
	// ----------------------------- //
	// ----------------------------- //

	void _show()
	{
		_hideTimer?.cancel();
		if (!_visible) setState(() => _visible = true);
	}

	/// Piccolo ritardo: evita che sparisca mentre il mouse passa dal bordo alla barra.
	void _scheduleHide()
	{
		_hideTimer?.cancel();
		_hideTimer = Timer(_hideDelay, ()
		{
			if (mounted) setState(() => _visible = false);
		});
	}

	// ------------------------ //
	// ------------------------ //
	// ---------- UI ---------- //
	// ------------------------ //
	// ------------------------ //

	@override
	Widget build(BuildContext context)
	{
		return MouseRegion(
			onEnter: (_) => _show(),
			onExit: (_) => _scheduleHide(),
			// Nascosta: solo la striscia sensibile. Visibile: il contenuto intero.
			child: AnimatedSize(
				duration: _animation,
				curve: Curves.easeOut,
				alignment: widget.fromTop ? Alignment.topCenter : Alignment.bottomCenter,
				child: _visible
					? widget.child
					: const SizedBox(height: AppMetrics.revealStripHeight, width: double.infinity),
			),
		);
	}
}
