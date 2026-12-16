/// Form inputs replicating .app-form-control (+ label, password eye toggle
/// from the website's login/signup JS), the OTP boxes and text areas.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/app_typography.dart';

class DcTextField extends StatefulWidget {
  const DcTextField({
    super.key,
    required this.controller,
    this.label,
    this.hint,
    this.validator,
    this.obscureText = false,
    this.keyboardType,
    this.maxLines = 1,
    this.enabled = true,
    this.inputFormatters,
    this.textInputAction,
    this.onFieldSubmitted,
    this.suffix,
  });

  final TextEditingController controller;
  final String? label;
  final String? hint;
  final String? Function(String?)? validator;
  final bool obscureText;
  final TextInputType? keyboardType;
  final int maxLines;
  final bool enabled;
  final List<TextInputFormatter>? inputFormatters;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onFieldSubmitted;
  final Widget? suffix;

  @override
  State<DcTextField> createState() => _DcTextFieldState();
}

class _DcTextFieldState extends State<DcTextField> {
  late bool _obscure = widget.obscureText;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (widget.label != null) ...[
          Text(
            widget.label!,
            style: DcType.body(size: 14.4, weight: FontWeight.w600),
          ),
          const SizedBox(height: 6),
        ],
        TextFormField(
          controller: widget.controller,
          validator: widget.validator,
          obscureText: _obscure,
          keyboardType: widget.keyboardType,
          maxLines: widget.obscureText ? 1 : widget.maxLines,
          enabled: widget.enabled,
          inputFormatters: widget.inputFormatters,
          textInputAction: widget.textInputAction,
          onFieldSubmitted: widget.onFieldSubmitted,
          style: DcType.body(size: 15),
          decoration: InputDecoration(
            hintText: widget.hint,
            // Website injects an eye/eye-off toggle on password fields.
            suffixIcon: widget.obscureText
                ? IconButton(
                    icon: Icon(
                      _obscure
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                      size: 18,
                      color: DcColors.textMuted,
                    ),
                    onPressed: () => setState(() => _obscure = !_obscure),
                  )
                : widget.suffix,
          ),
        ),
      ],
    );
  }
}

/// The 6-box OTP group from the website's verify-otp page
/// (3.05rem × 3.7rem boxes, mono 1.5rem, caret primary).
///
/// The first box autofocuses when the step appears, and pasting the whole
/// 6-digit code into any box distributes the digits across the group.
class OtpBoxes extends StatefulWidget {
  const OtpBoxes({super.key, required this.controllers});

  final List<TextEditingController> controllers;

  @override
  State<OtpBoxes> createState() => _OtpBoxesState();
}

class _OtpBoxesState extends State<OtpBoxes> {
  late final List<FocusNode> _nodes =
      List.generate(widget.controllers.length, (_) => FocusNode());

  @override
  void dispose() {
    for (final n in _nodes) {
      n.dispose();
    }
    super.dispose();
  }

  /// Multi-digit input (paste, or fast typing) → spread across the boxes.
  void _distribute(int from, String value) {
    final controllers = widget.controllers;
    var idx = from;
    for (final ch in value.runes) {
      if (idx >= controllers.length) break;
      controllers[idx].text = String.fromCharCode(ch);
      idx++;
    }
    final last = (idx - 1).clamp(0, controllers.length - 1);
    if (idx >= controllers.length) {
      // Every box is filled — drop the keyboard, the user can verify now.
      _nodes[last].requestFocus();
      FocusManager.instance.primaryFocus?.unfocus();
    } else {
      _nodes[last].requestFocus();
    }
  }

  @override
  Widget build(BuildContext context) {
    final controllers = widget.controllers;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = 0; i < controllers.length; i++)
          Container(
            width: 44,
            height: 52,
            margin: const EdgeInsets.symmetric(horizontal: 3),
            child: TextFormField(
              controller: controllers[i],
              focusNode: _nodes[i],
              // The keyboard opens as soon as the verify step appears.
              autofocus: i == 0,
              keyboardType: TextInputType.number,
              textAlign: TextAlign.center,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              style: TextStyle(
                fontFamily: DcType.monoFamily,
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: DcColors.text,
              ),
              decoration: InputDecoration(
                counterText: '',
                contentPadding: EdgeInsets.zero,
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(DcRadii.md),
                  borderSide: const BorderSide(color: DcColors.primary, width: 1.5),
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(DcRadii.md),
                  borderSide: const BorderSide(color: DcColors.borderStrong),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(DcRadii.md),
                  borderSide: const BorderSide(color: DcColors.borderStrong),
                ),
              ),
              onChanged: (v) {
                if (v.length > 1) {
                  _distribute(i, v);
                } else if (v.isNotEmpty && i < controllers.length - 1) {
                  _nodes[i + 1].requestFocus();
                } else if (v.isEmpty && i > 0) {
                  _nodes[i - 1].requestFocus();
                }
              },
            ),
          ),
      ],
    );
  }
}
