import 'package:material_ui/material_ui.dart'
    show Icons, InputBorder, InputDecoration, Material, MaterialType, TextField;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'glass.dart';
import 'theme.dart';

/// A rounded text field for use inside a pane or sheet.
class LiquidTextField extends StatelessWidget {
  /// Creates a text field.
  const LiquidTextField({
    super.key,
    this.controller,
    this.focusNode,
    this.placeholder,
    this.onChanged,
    this.onSubmitted,
    this.autofocus = false,
    this.maxLines = 1,
    this.minLines,
    this.keyboardType,
    this.textInputAction,
    this.textCapitalization = TextCapitalization.sentences,
    this.inputFormatters,
    this.obscureText = false,
    this.enabled = true,
    this.leading,
    this.trailing,
  });

  /// Holds the text.
  final TextEditingController? controller;

  /// Controls focus.
  final FocusNode? focusNode;

  /// Shown while empty. Also names the field for screen readers.
  final String? placeholder;

  /// Called on every edit.
  final ValueChanged<String>? onChanged;

  /// Called on the keyboard action.
  final ValueChanged<String>? onSubmitted;

  /// Whether to take focus when first shown.
  final bool autofocus;

  /// Most lines before scrolling. Null grows without limit.
  final int? maxLines;

  /// Fewest lines.
  final int? minLines;

  /// The keyboard.
  final TextInputType? keyboardType;

  /// The keyboard action.
  final TextInputAction? textInputAction;

  /// Automatic capitals.
  final TextCapitalization textCapitalization;

  /// Filters edits.
  final List<TextInputFormatter>? inputFormatters;

  /// Whether to hide the text.
  final bool obscureText;

  /// Whether the field can be edited.
  final bool enabled;

  /// A widget before the text.
  final Widget? leading;

  /// A widget after the text.
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final style = LiquidTheme.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Color(style.dark ? 0x3d767680 : 0x1f767680),
        borderRadius: BorderRadius.circular(18),
      ),
      child: _Editor(this),
    );
  }
}

class _Editor extends StatelessWidget {
  const _Editor(this.field);

  final LiquidTextField field;

  @override
  Widget build(BuildContext context) {
    final style = LiquidTheme.of(context);
    return Material(
      type: MaterialType.transparency,
      child: Row(
        children: [
          if (field.leading != null)
            Padding(
              padding: const EdgeInsetsDirectional.only(start: 14),
              child: field.leading,
            ),
          Expanded(
            child: TextField(
              controller: field.controller,
              focusNode: field.focusNode,
              onChanged: field.onChanged,
              onSubmitted: field.onSubmitted,
              autofocus: field.autofocus,
              maxLines: field.maxLines,
              minLines: field.minLines,
              keyboardType: field.keyboardType,
              textInputAction: field.textInputAction,
              textCapitalization: field.textCapitalization,
              inputFormatters: field.inputFormatters,
              obscureText: field.obscureText,
              enabled: field.enabled,
              cursorColor: style.accent,
              style: style.text(17),
              decoration: InputDecoration(
                hintText: field.placeholder,
                hintStyle: style.text(
                  17,
                  color: style.muted.withValues(alpha: 0.8),
                ),
                border: InputBorder.none,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 14,
                ),
              ),
            ),
          ),
          ?field.trailing,
        ],
      ),
    );
  }
}

/// A glass search capsule with a clear button.
class LiquidSearchField extends StatefulWidget {
  /// Creates a search field.
  const LiquidSearchField({
    super.key,
    this.controller,
    this.focusNode,
    this.placeholder = 'Search',
    this.clearLabel = 'Clear search',
    this.onChanged,
    this.onSubmitted,
    this.autofocus = false,
  });

  /// Holds the query.
  final TextEditingController? controller;

  /// Controls focus.
  final FocusNode? focusNode;

  /// Shown while empty.
  final String placeholder;

  /// Accessible name of the clear button.
  final String clearLabel;

  /// Called on every edit, including clearing.
  final ValueChanged<String>? onChanged;

  /// Called on the keyboard action.
  final ValueChanged<String>? onSubmitted;

  /// Whether to take focus when first shown.
  final bool autofocus;

  @override
  State<LiquidSearchField> createState() => _LiquidSearchFieldState();
}

class _LiquidSearchFieldState extends State<LiquidSearchField> {
  TextEditingController? _own;

  TextEditingController get _controller =>
      widget.controller ?? (_own ??= TextEditingController());

  @override
  void dispose() {
    _own?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final style = LiquidTheme.of(context);
    return LiquidGlass(
      radius: 25,
      child: _Editor(
        LiquidTextField(
          controller: _controller,
          focusNode: widget.focusNode,
          placeholder: widget.placeholder,
          onChanged: widget.onChanged,
          onSubmitted: widget.onSubmitted,
          autofocus: widget.autofocus,
          textInputAction: TextInputAction.search,
          textCapitalization: TextCapitalization.none,
          leading: Icon(Icons.search_rounded, size: 22, color: style.muted),
          trailing: ValueListenableBuilder(
            valueListenable: _controller,
            builder: (context, value, _) => value.text.isEmpty
                ? const SizedBox(width: 8)
                : Semantics(
                    button: true,
                    label: widget.clearLabel,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () {
                        _controller.clear();
                        widget.onChanged?.call('');
                      },
                      child: SizedBox.square(
                        dimension: 48,
                        child: Icon(
                          Icons.cancel_rounded,
                          size: 20,
                          color: style.muted,
                        ),
                      ),
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}
