import 'package:flutter/material.dart';
import 'package:the_network_app/core/widgets/form_widgets.dart';
import 'package:the_network_app/features/profile/domain/country.dart';
import 'package:the_network_app/features/profile/domain/intake.dart';

/// Picks the intake a student started in. Reports the intake's id, such as
/// "2025-09".
class IntakeSelectField extends StatelessWidget {
  const IntakeSelectField({
    super.key,
    required this.options,
    required this.value,
    required this.onChanged,
    this.errorText,
  });

  final List<Intake> options;

  /// The selected intake's id, or null.
  final String? value;
  final ValueChanged<String> onChanged;
  final String? errorText;

  @override
  Widget build(BuildContext context) {
    return SelectField(
      title: 'Intake',
      hint: 'When did you start?',
      options: [for (final option in options) option.label],
      value: Intake.tryParse(value)?.label,
      onChanged: (label) {
        for (final option in options) {
          if (option.label == label) {
            onChanged(option.id);
            return;
          }
        }
      },
      errorText: errorText,
    );
  }
}

/// Picks the country a student is from, with a search box. Reports the
/// country code, such as "NG".
class CountrySelectField extends StatelessWidget {
  const CountrySelectField({
    super.key,
    required this.value,
    required this.onChanged,
    this.errorText,
  });

  /// The selected country code, or null.
  final String? value;
  final ValueChanged<String> onChanged;
  final String? errorText;

  static String labelFor(Country country) => '${country.flag}  ${country.name}';

  @override
  Widget build(BuildContext context) {
    final country = Countries.byCode(value);
    return SelectField(
      title: 'Where are you from?',
      hint: 'Select the country you are from',
      searchable: true,
      options: [for (final option in Countries.all) labelFor(option)],
      value: country == null ? null : labelFor(country),
      onChanged: (label) {
        for (final option in Countries.all) {
          if (labelFor(option) == label) {
            onChanged(option.code);
            return;
          }
        }
      },
      errorText: errorText,
    );
  }
}
