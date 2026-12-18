import 'package:flutter_animate/flutter_animate.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../core/theme.dart';
import 'common.dart';

/// Briques des formulaires (dépôt, recherche, profil) : mêmes espacements partout.
class FormGap {
  static const section = 14.0; // entre deux cartes
  static const field = 18.0; // entre deux champs d'une carte
  static const label = 8.0; // entre un libellé et son champ
}

/// Carte de rubrique : icône + titre, puis les champs.
class FormSection extends StatelessWidget {
  final String title;
  final IconData icon;
  final String? subtitle;
  final List<Widget> children;
  const FormSection({super.key, required this.title, required this.icon, this.subtitle, required this.children});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: FormGap.section),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(icon, color: AppColors.primary, size: 19),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5, color: AppColors.secondary)),
              if (subtitle != null)
                Text(subtitle!, style: TextStyle(fontSize: 12, color: AppColors.textMuted)),
            ]),
          ),
        ]),
        const SizedBox(height: 14),
        ...children,
      ]),
    ).animate().fadeIn(duration: 300.ms).slideY(begin: 0.06, curve: Curves.easeOutCubic);
  }
}

/// Libellé + champ, avec l'espacement standard sous le champ.
class LabeledField extends StatelessWidget {
  final String label;
  final bool required;
  final String? hint;
  final Widget child;
  final bool last;
  const LabeledField({super.key, required this.label, required this.child, this.required = false, this.hint, this.last = false});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: last ? 0 : FormGap.field),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text.rich(TextSpan(children: [
          TextSpan(text: label),
          if (required) const TextSpan(text: ' *', style: TextStyle(color: AppColors.primary)),
        ]), style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5, color: AppColors.secondary)),
        if (hint != null)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(hint!, style: TextStyle(fontSize: 12, color: AppColors.textMuted)),
          ),
        const SizedBox(height: FormGap.label),
        child,
      ]),
    );
  }
}

/// Bulles de choix (unique ou multiple).
class PillChoices extends StatelessWidget {
  final List<(String, String)> options;
  final bool Function(String id) isSelected;
  final ValueChanged<String> onTap;
  final Color? color;
  const PillChoices({super.key, required this.options, required this.isSelected, required this.onTap, this.color});

  @override
  Widget build(BuildContext context) {
    return Wrap(spacing: 8, runSpacing: 8, children: [
      for (final o in options)
        ChoicePill(label: o.$2, color: color ?? AppColors.primary, selected: isSelected(o.$1), onTap: () => onTap(o.$1)),
    ]);
  }
}

/// Compteur – / + .
class CounterField extends StatelessWidget {
  final String label;
  final int value;
  final ValueChanged<int> onChanged;
  final bool required;
  const CounterField({super.key, required this.label, required this.value, required this.onChanged, this.required = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.only(left: 14, right: 4),
      height: 54,
      decoration: BoxDecoration(
        color: AppColors.surfaceAlt,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(children: [
        Expanded(
          child: Text.rich(
            TextSpan(children: [
              TextSpan(text: label),
              if (required) const TextSpan(text: ' *', style: TextStyle(color: AppColors.primary)),
            ]),
            style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5, color: AppColors.secondary),
          ),
        ),
        IconButton(
          onPressed: value > 0 ? () => onChanged(value - 1) : null,
          icon: const Icon(Icons.remove_circle_outline_rounded),
          color: AppColors.primary,
        ),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 200),
          transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
          child: SizedBox(
            key: ValueKey(value),
            width: 26,
            child: Text('$value',
                textAlign: TextAlign.center,
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: AppColors.secondary)),
          ),
        ),
        IconButton(
          onPressed: () => onChanged(value + 1),
          icon: const Icon(Icons.add_circle_outline_rounded),
          color: AppColors.primary,
        ),
      ]),
    );
  }
}

/// Interrupteur avec libellé.
class ToggleField extends StatelessWidget {
  final String label;
  final String? hint;
  final bool value;
  final ValueChanged<bool> onChanged;
  const ToggleField({super.key, required this.label, required this.value, required this.onChanged, this.hint});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
      constraints: const BoxConstraints(minHeight: 54),
      decoration: BoxDecoration(color: AppColors.surfaceAlt, borderRadius: BorderRadius.circular(16)),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(label, style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5, color: AppColors.secondary)),
            if (hint != null) Text(hint!, style: TextStyle(fontSize: 11.5, color: AppColors.textMuted)),
          ]),
        ),
        Switch(value: value, onChanged: onChanged),
      ]),
    );
  }
}

/// Sélecteur de date.
class DateField extends StatelessWidget {
  final DateTime? value;
  final ValueChanged<DateTime?> onChanged;
  final String hint;
  const DateField({super.key, required this.value, required this.onChanged, this.hint = 'Choisir une date'});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () async {
        final now = DateTime.now();
        final d = await showDatePicker(
          context: context,
          initialDate: value ?? now,
          firstDate: DateTime(now.year, now.month, now.day),
          lastDate: DateTime(now.year + 5),
          locale: const Locale('fr'),
        );
        if (d != null) onChanged(d);
      },
      child: InputDecorator(
        decoration: InputDecoration(
          prefixIcon: const Icon(Icons.event_outlined),
          suffixIcon: value == null
              ? null
              : IconButton(onPressed: () => onChanged(null), icon: const Icon(Icons.close_rounded, size: 18)),
        ),
        child: Text(
          value == null ? hint : DateFormat('d MMMM yyyy', 'fr').format(value!),
          style: TextStyle(color: value == null ? AppColors.textMuted : AppColors.text, fontSize: 14.5),
        ),
      ),
    );
  }
}
