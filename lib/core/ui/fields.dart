import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:jevvels/core/ui/colors.dart';
import 'package:jevvels/core/ui/typography.dart';

class _Labelled extends StatelessWidget {
  final String label;
  final bool optional;
  final Widget child;
  const _Labelled(
      {required this.label, this.optional = false, required this.child});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text.rich(TextSpan(
          text: label,
          style: context.jevText.bodyStrong,
          children: [
            if (optional)
              TextSpan(
                text: '  Optional',
                style: context.jevText.small
                    .copyWith(color: context.jevColors.textMuted),
              ),
          ],
        )),
        const SizedBox(height: 5),
        child,
      ],
    );
  }
}

/// A text field with its label above. Required unless it is [optional] or
/// [validator] says otherwise.
class JevTextField extends StatefulWidget {
  final String label;
  final TextEditingController? controller;
  final String? initialValue;
  final TextInputType keyboardType;
  final ValueChanged<String>? onChanged;
  final int maxLines;
  final String? hint;

  /// Hides the text and adds a button to show it.
  final bool isPassword;

  /// Shows the number keypad and ignores anything that can't be in a number.
  final bool isNumber;

  /// Marks the label, and allows it to be empty.
  final bool optional;

  final FormFieldValidator<String>? validator;

  const JevTextField({
    super.key,
    required this.label,
    this.controller,
    this.initialValue,
    this.keyboardType = TextInputType.text,
    this.onChanged,
    this.maxLines = 1,
    this.hint,
    this.isPassword = false,
    this.isNumber = false,
    this.optional = false,
    this.validator,
  });

  @override
  State<JevTextField> createState() => _JevTextFieldState();
}

class _JevTextFieldState extends State<JevTextField> {
  bool _hidden = true;

  @override
  Widget build(BuildContext context) {
    return _Labelled(
      label: widget.label,
      optional: widget.optional,
      child: TextFormField(
        obscureText: widget.isPassword && _hidden,
        controller: widget.controller,
        initialValue: widget.controller == null ? widget.initialValue : null,
        onChanged: widget.onChanged,
        maxLines: widget.isPassword ? 1 : widget.maxLines,
        keyboardType: widget.isNumber
            ? const TextInputType.numberWithOptions(decimal: true)
            : widget.keyboardType,
        inputFormatters: [
          if (widget.isNumber)
            FilteringTextInputFormatter.allow(RegExp('[0-9.,]')),
        ],
        style: context.jevText.body,
        decoration: InputDecoration(
          hintText: widget.hint,
          suffixIcon: widget.isPassword
              ? IconButton(
                  icon: Icon(
                    _hidden ? Icons.visibility_off : Icons.visibility,
                    color: context.jevColors.accentText,
                  ),
                  onPressed: () => setState(() => _hidden = !_hidden),
                )
              : null,
        ),
        validator: widget.validator ??
            (value) => !widget.optional && (value == null || value.isEmpty)
                ? 'Required'
                : null,
      ),
    );
  }
}

/// A dropdown that matches [JevTextField]. A saved [value] that isn't one of
/// the [options] is offered too.
class JevDropdown extends StatelessWidget {
  final String? label;
  final String? value;
  final List<String> options;
  final ValueChanged<String?> onChanged;
  final FormFieldValidator<String>? validator;

  const JevDropdown({
    super.key,
    this.label,
    required this.value,
    required this.options,
    required this.onChanged,
    this.validator,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.jevColors;
    final field = DropdownButtonFormField<String>(
      value: value,
      isExpanded: true,
      dropdownColor: colors.surface,
      iconEnabledColor: colors.accentText,
      style: context.jevText.body,
      validator: validator,
      onChanged: onChanged,
      items: [
        for (final option in {...options, if (value != null) value!})
          DropdownMenuItem(value: option, child: Text(option)),
      ],
    );
    return label == null ? field : _Labelled(label: label!, child: field);
  }
}
