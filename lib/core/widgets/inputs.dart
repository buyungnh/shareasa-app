import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_theme.dart';

/// Label form `.form-label` dengan tanda wajib oranye.
class ShFieldLabel extends StatelessWidget {
  const ShFieldLabel(this.label, {super.key, this.required = false, this.dark = false});

  final String label;
  final bool required;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    return Text.rich(
      TextSpan(
        text: label,
        style: AppText.label.copyWith(color: dark ? const Color(0xE0FFFFFF) : AppColors.textPrimary),
        children: [
          if (required) TextSpan(text: ' *', style: AppText.label.copyWith(color: AppColors.orange600)),
        ],
      ),
    );
  }
}

InputDecoration shInputDecoration({
  String? hint,
  bool dark = false,
  Widget? suffix,
  Widget? prefix,
}) {
  OutlineInputBorder border(Color c, [double w = 1.5]) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        borderSide: BorderSide(color: c, width: w),
      );
  return InputDecoration(
    hintText: hint,
    hintStyle: AppText.body.copyWith(color: dark ? const Color(0x94FFFFFF) : AppColors.textMuted),
    filled: true,
    fillColor: dark ? const Color(0x1AFFFFFF) : AppColors.white,
    isDense: true,
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
    suffixIcon: suffix,
    prefixIcon: prefix,
    border: border(dark ? const Color(0x2EFFFFFF) : AppColors.border),
    enabledBorder: border(dark ? const Color(0x2EFFFFFF) : AppColors.border),
    focusedBorder: border(dark ? AppColors.orange500 : AppColors.forest700),
    errorBorder: border(AppColors.error),
    focusedErrorBorder: border(AppColors.error),
    errorStyle: AppText.micro.copyWith(
      color: dark ? const Color(0xFFFFB4A8) : AppColors.error,
      fontSize: 11.5,
    ),
    errorMaxLines: 2,
  );
}

/// `.form-group` — label + input + pesan galat (TextFormField).
class ShTextField extends StatefulWidget {
  const ShTextField({
    super.key,
    required this.label,
    this.controller,
    this.initialValue,
    this.hint,
    this.helper,
    this.validator,
    this.keyboardType,
    this.obscure = false,
    this.dark = false,
    this.required = false,
    this.maxLines = 1,
    this.minLines,
    this.onChanged,
    this.textInputAction,
    this.inputFormatters,
    this.readOnly = false,
    this.onTap,
    this.suffix,
    this.autofillHints,
  });

  final String label;
  final TextEditingController? controller;
  final String? initialValue;
  final String? hint;
  final String? helper;
  final FormFieldValidator<String>? validator;
  final TextInputType? keyboardType;
  final bool obscure;
  final bool dark;
  final bool required;
  final int maxLines;
  final int? minLines;
  final ValueChanged<String>? onChanged;
  final TextInputAction? textInputAction;
  final List<TextInputFormatter>? inputFormatters;
  final bool readOnly;
  final VoidCallback? onTap;
  final Widget? suffix;
  final Iterable<String>? autofillHints;

  @override
  State<ShTextField> createState() => _ShTextFieldState();
}

class _ShTextFieldState extends State<ShTextField> {
  late bool _hidden = widget.obscure;

  @override
  Widget build(BuildContext context) {
    final textColor = widget.dark ? AppColors.white : AppColors.textPrimary;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ShFieldLabel(widget.label, required: widget.required, dark: widget.dark),
        const SizedBox(height: 6),
        TextFormField(
          controller: widget.controller,
          initialValue: widget.controller == null ? widget.initialValue : null,
          validator: widget.validator,
          keyboardType: widget.maxLines > 1 ? TextInputType.multiline : widget.keyboardType,
          obscureText: _hidden,
          maxLines: widget.obscure ? 1 : widget.maxLines,
          minLines: widget.minLines,
          onChanged: widget.onChanged,
          readOnly: widget.readOnly,
          onTap: widget.onTap,
          inputFormatters: widget.inputFormatters,
          textInputAction: widget.textInputAction,
          autofillHints: widget.autofillHints,
          style: AppText.body.copyWith(color: textColor),
          cursorColor: widget.dark ? AppColors.orange500 : AppColors.forest700,
          decoration: shInputDecoration(
            hint: widget.hint,
            dark: widget.dark,
            suffix: widget.obscure
                ? IconButton(
                    tooltip: _hidden ? 'Tampilkan kata sandi' : 'Sembunyikan kata sandi',
                    icon: Icon(
                      _hidden ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                      size: 20,
                      color: widget.dark ? const Color(0xB3FFFFFF) : AppColors.textMuted,
                    ),
                    onPressed: () => setState(() => _hidden = !_hidden),
                  )
                : widget.suffix,
          ),
        ),
        if (widget.helper != null) ...[
          const SizedBox(height: 4),
          Text(widget.helper!, style: AppText.micro.muted.copyWith(fontWeight: FontWeight.w400, fontSize: 11.5)),
        ],
      ],
    );
  }
}

/// `.form-select`.
class ShDropdown<T> extends StatelessWidget {
  const ShDropdown({
    super.key,
    required this.label,
    required this.value,
    required this.items,
    required this.onChanged,
    this.itemLabel,
    this.required = false,
    this.hint,
    this.validator,
  });

  final String label;
  final T value;
  final List<T> items;
  final ValueChanged<T> onChanged;
  final String Function(T)? itemLabel;
  final bool required;
  final String? hint;
  final FormFieldValidator<T>? validator;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ShFieldLabel(label, required: required),
        const SizedBox(height: 6),
        DropdownButtonFormField<T>(
          initialValue: items.contains(value) ? value : null,
          isExpanded: true,
          icon: const Icon(Icons.keyboard_arrow_down_rounded, color: AppColors.textSecondary),
          style: AppText.body,
          borderRadius: BorderRadius.circular(AppRadius.md),
          dropdownColor: AppColors.white,
          decoration: shInputDecoration(hint: hint),
          validator: validator,
          items: [
            for (final i in items)
              DropdownMenuItem<T>(
                value: i,
                child: Text(itemLabel?.call(i) ?? '$i', overflow: TextOverflow.ellipsis),
              ),
          ],
          onChanged: (v) {
            if (v != null) onChanged(v);
          },
        ),
      ],
    );
  }
}

/// `.search-bar` — pill 44px; bisa jadi pemicu (read-only) dengan [onTap].
class ShSearchBar extends StatelessWidget {
  const ShSearchBar({
    super.key,
    this.controller,
    this.hint = 'Cari makanan atau UMKM...',
    this.onChanged,
    this.onSubmitted,
    this.onTap,
    this.onClear,
    this.autofocus = false,
  });

  final TextEditingController? controller;
  final String hint;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final VoidCallback? onTap;
  final VoidCallback? onClear;
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    final readOnly = onTap != null;
    return Container(
      constraints: const BoxConstraints(minHeight: 44),
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: AppColors.white,
        border: Border.all(color: AppColors.border, width: 1.5),
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Row(
        children: [
          const Icon(Icons.search_rounded, size: 20, color: AppColors.textMuted),
          const SizedBox(width: 10),
          Expanded(
            child: readOnly
                ? GestureDetector(
                    onTap: onTap,
                    behavior: HitTestBehavior.opaque,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Text(hint, style: AppText.body.muted),
                    ),
                  )
                : TextField(
                    controller: controller,
                    autofocus: autofocus,
                    onChanged: onChanged,
                    onSubmitted: onSubmitted,
                    textInputAction: TextInputAction.search,
                    style: AppText.body,
                    decoration: InputDecoration(
                      hintText: hint,
                      hintStyle: AppText.body.muted,
                      border: InputBorder.none,
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
          ),
          if (onClear != null && (controller?.text.isNotEmpty ?? false))
            GestureDetector(
              onTap: onClear,
              child: const Icon(Icons.close_rounded, size: 18, color: AppColors.textMuted),
            ),
        ],
      ),
    );
  }
}

/// `.chip-row` — chip horizontal yang bisa digulir.
class ChipRow extends StatelessWidget {
  const ChipRow({
    super.key,
    required this.options,
    required this.selected,
    required this.onSelected,
    this.padding = EdgeInsets.zero,
  });

  final List<String> options;
  final String selected;
  final ValueChanged<String> onSelected;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: padding,
      child: Row(
        children: [
          for (final o in options) ...[
            ShChip(label: o, active: o == selected, onTap: () => onSelected(o)),
            if (o != options.last) const SizedBox(width: 8),
          ],
        ],
      ),
    );
  }
}

class ShChip extends StatelessWidget {
  const ShChip({super.key, required this.label, required this.active, required this.onTap});

  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: active ? AppColors.forest700 : AppColors.white,
      shape: StadiumBorder(side: BorderSide(color: active ? AppColors.forest700 : AppColors.border)),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          child: Text(
            label,
            style: AppText.label.copyWith(color: active ? AppColors.white : AppColors.textSecondary),
          ),
        ),
      ),
    );
  }
}

/// `.segmented` — saklar pill 2 opsi.
class ShSegmented extends StatelessWidget {
  const ShSegmented({super.key, required this.options, required this.index, required this.onChanged});

  final List<String> options;
  final int index;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: AppColors.cream100, borderRadius: BorderRadius.circular(AppRadius.pill)),
      child: Row(
        children: [
          for (var i = 0; i < options.length; i++) ...[
            Expanded(
              child: GestureDetector(
                onTap: () => onChanged(i),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                  decoration: BoxDecoration(
                    color: i == index ? AppColors.forest700 : Colors.transparent,
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                    boxShadow: i == index ? AppShadows.xs : null,
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    options[i],
                    textAlign: TextAlign.center,
                    style: AppText.bodySm.w700.copyWith(
                      color: i == index ? AppColors.white : AppColors.textSecondary,
                    ),
                  ),
                ),
              ),
            ),
            if (i < options.length - 1) const SizedBox(width: 4),
          ],
        ],
      ),
    );
  }
}

/// `.tabs-underline`.
class ShUnderlineTabs extends StatelessWidget {
  const ShUnderlineTabs({super.key, required this.labels, required this.index, required this.onChanged});

  final List<String> labels;
  final int index;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.white,
        border: Border(bottom: BorderSide(color: AppColors.border)),
      ),
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++)
            Expanded(
              child: InkWell(
                onTap: () => onChanged(i),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
                  decoration: BoxDecoration(
                    border: Border(
                      bottom: BorderSide(
                        color: i == index ? AppColors.forest700 : Colors.transparent,
                        width: 2.5,
                      ),
                    ),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    labels[i],
                    style: AppText.bodySm.w700.copyWith(
                      color: i == index ? AppColors.forest700 : AppColors.textMuted,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// `.stepper` — tombol −/+ dengan batas min/maks.
class ShStepper extends StatelessWidget {
  const ShStepper({
    super.key,
    required this.value,
    required this.onChanged,
    this.min = 1,
    this.max = 100,
  });

  final int value;
  final int min;
  final int max;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    Widget btn(IconData icon, bool enabled, int next, String label) => Semantics(
          button: true,
          label: label,
          child: Material(
            color: AppColors.white,
            shape: const CircleBorder(side: BorderSide(color: AppColors.border)),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: enabled ? () => onChanged(next) : null,
              child: SizedBox(
                width: 32,
                height: 32,
                child: Icon(icon, size: 18, color: enabled ? AppColors.forest700 : AppColors.brown200),
              ),
            ),
          ),
        );

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.cream50,
        border: Border.all(color: AppColors.border),
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          btn(Icons.remove_rounded, value > min, value - 1, 'Kurangi'),
          SizedBox(
            width: 44,
            child: Text('$value', textAlign: TextAlign.center, style: AppText.cardTitle.w800.num),
          ),
          btn(Icons.add_rounded, value < max, value + 1, 'Tambah'),
        ],
      ),
    );
  }
}

/// `.toggle` — saklar 44×24 forest.
class ShToggle extends StatelessWidget {
  const ShToggle({super.key, required this.value, required this.onChanged});

  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      toggled: value,
      child: GestureDetector(
        onTap: () => onChanged(!value),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          width: 44,
          height: 24,
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            color: value ? AppColors.forest700 : AppColors.brown200,
            borderRadius: BorderRadius.circular(99),
          ),
          child: AnimatedAlign(
            duration: const Duration(milliseconds: 150),
            alignment: value ? Alignment.centerRight : Alignment.centerLeft,
            child: Container(
              width: 18,
              height: 18,
              decoration: const BoxDecoration(
                color: AppColors.white,
                shape: BoxShape.circle,
                boxShadow: AppShadows.xs,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// `.option-card` — kartu pilihan dengan radio.
class OptionCard extends StatelessWidget {
  const OptionCard({
    super.key,
    required this.selected,
    required this.onTap,
    required this.title,
    this.subtitle,
    this.leading,
    this.trailing,
    this.alignTop = false,
  });

  final bool selected;
  final VoidCallback onTap;
  final String title;
  final String? subtitle;
  final Widget? leading;
  final Widget? trailing;
  final bool alignTop;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppColors.sage50 : AppColors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        side: BorderSide(color: selected ? AppColors.forest700 : AppColors.border, width: 1.5),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          child: Row(
            crossAxisAlignment: alignTop ? CrossAxisAlignment.start : CrossAxisAlignment.center,
            children: [
              if (leading != null) ...[leading!, const SizedBox(width: 12)],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: AppText.bodySm.w700),
                    if (subtitle != null) ...[
                      const SizedBox(height: 2),
                      Text(subtitle!, style: AppText.caption),
                    ],
                  ],
                ),
              ),
              if (trailing != null) ...[const SizedBox(width: 8), trailing!],
              const SizedBox(width: 12),
              Padding(
                padding: EdgeInsets.only(top: alignTop ? 4 : 0),
                child: RadioDot(selected: selected),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class RadioDot extends StatelessWidget {
  const RadioDot({super.key, required this.selected});
  final bool selected;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 20,
      height: 20,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: selected ? AppColors.forest700 : AppColors.borderStrong, width: 2),
      ),
      child: selected
          ? Container(
              width: 10,
              height: 10,
              decoration: const BoxDecoration(color: AppColors.forest700, shape: BoxShape.circle),
            )
          : null,
    );
  }
}
