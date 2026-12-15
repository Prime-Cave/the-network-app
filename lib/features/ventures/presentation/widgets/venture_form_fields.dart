import 'package:flutter/material.dart';
import 'package:the_network_app/core/config/app_config.dart';
import 'package:the_network_app/core/theme/app_spacing.dart';
import 'package:the_network_app/core/theme/theme_context.dart';
import 'package:the_network_app/core/utils/validators.dart';
import 'package:the_network_app/core/widgets/app_input_decoration.dart';
import 'package:the_network_app/core/widgets/cg/app_button.dart';
import 'package:the_network_app/core/widgets/form_widgets.dart';
import 'package:the_network_app/features/ventures/domain/venture.dart';

/// Every field of a venture: what it is, what it does, and how to reach it.
///
/// Holds only the text controllers. Each change is reported through
/// [onChanged] as a whole [VentureDraft], and [errors] (computed by the
/// owning cubit) are shown under the matching fields.
class VentureFormFields extends StatefulWidget {
  const VentureFormFields({
    super.key,
    required this.initial,
    required this.errors,
    required this.onChanged,
  });

  final VentureDraft initial;
  final Map<VentureField, String> errors;
  final ValueChanged<VentureDraft> onChanged;

  @override
  State<VentureFormFields> createState() => _VentureFormFieldsState();
}

class _VentureFormFieldsState extends State<VentureFormFields> {
  late VentureDraft _draft;
  late final TextEditingController _name;
  late final TextEditingController _description;
  late final TextEditingController _mission;
  late final TextEditingController _location;
  late final TextEditingController _website;
  late final TextEditingController _email;
  late final TextEditingController _phone;
  late final TextEditingController _year;
  final TextEditingController _newLink = TextEditingController();
  String? _linkError;

  @override
  void initState() {
    super.initState();
    _draft = widget.initial;
    _name = TextEditingController(text: _draft.name);
    _description = TextEditingController(text: _draft.description);
    _mission = TextEditingController(text: _draft.mission);
    _location = TextEditingController(text: _draft.location);
    _website = TextEditingController(text: _draft.website);
    _email = TextEditingController(text: _draft.email);
    _phone = TextEditingController(text: _draft.phone);
    _year = TextEditingController(text: _draft.yearEstablished);
  }

  @override
  void dispose() {
    for (final controller in [
      _name,
      _description,
      _mission,
      _location,
      _website,
      _email,
      _phone,
      _year,
      _newLink,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  void _update(VentureDraft draft) {
    setState(() => _draft = draft);
    widget.onChanged(draft);
  }

  void _syncText() {
    _update(
      _draft.copyWith(
        name: _name.text,
        description: _description.text,
        mission: _mission.text,
        location: _location.text,
        website: _website.text,
        email: _email.text,
        phone: _phone.text,
        yearEstablished: _year.text,
      ),
    );
  }

  void _addLink() {
    final link = Validators.normalizeLink(_newLink.text.trim());
    String? error;
    if (link == null) {
      error = 'Enter a valid link, like instagram.com/yourventure.';
    } else if (_draft.socialLinks.contains(link)) {
      error = 'That link is already added.';
    } else if (_draft.socialLinks.length >= AppConfig.maxVentureSocialLinks) {
      error = 'Add up to ${AppConfig.maxVentureSocialLinks} links.';
    }
    if (error != null || link == null) {
      setState(() => _linkError = error);
      return;
    }
    _newLink.clear();
    setState(() => _linkError = null);
    _update(_draft.copyWith(socialLinks: [..._draft.socialLinks, link]));
  }

  void _removeLink(int index) {
    final links = [..._draft.socialLinks]..removeAt(index);
    _update(_draft.copyWith(socialLinks: links));
  }

  Widget _textField({
    required String label,
    required TextEditingController controller,
    required String hint,
    VentureField? field,
    int maxLines = 1,
    int? maxLength,
    TextInputType? keyboardType,
    TextCapitalization capitalization = TextCapitalization.none,
    bool optional = false,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.s5),
      child: LabeledField(
        label: optional ? '$label (optional)' : label,
        child: TextField(
          controller: controller,
          minLines: maxLines > 1 ? 3 : 1,
          maxLines: maxLines,
          maxLength: maxLength,
          keyboardType: keyboardType,
          textCapitalization: capitalization,
          onChanged: (_) => _syncText(),
          decoration: appInputDecoration(
            context,
            hintText: hint,
            errorText: field == null ? null : widget.errors[field],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final errors = widget.errors;
    final text = context.textStyles;
    final colors = context.colors;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _textField(
          label: 'Name',
          controller: _name,
          hint: 'What is it called?',
          field: VentureField.name,
          maxLength: AppConfig.ventureNameMaxLength,
          capitalization: TextCapitalization.words,
        ),
        LabeledField(
          label: 'What kind is it?',
          child: Wrap(
            spacing: AppSpace.s2,
            runSpacing: AppSpace.s2,
            children: [
              for (final type in VentureType.values)
                SelectableChip(
                  label: type.label,
                  selected: _draft.type == type,
                  onTap: () => _update(_draft.copyWith(type: type)),
                ),
            ],
          ),
        ),
        if (errors[VentureField.type] case final error?)
          Padding(
            padding: const EdgeInsets.only(top: AppSpace.s1),
            child: Text(
              error,
              style: text.bodySmall?.copyWith(color: colors.error),
            ),
          ),
        const SizedBox(height: AppSpace.s5),
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpace.s5),
          child: LabeledField(
            label: 'Category',
            child: SelectField(
              title: 'Category',
              hint: 'Choose a category',
              options: VentureCategories.all,
              value: _draft.category,
              onChanged: (category) =>
                  _update(_draft.copyWith(category: category)),
              errorText: errors[VentureField.category],
            ),
          ),
        ),
        _textField(
          label: 'Description',
          controller: _description,
          hint: 'What does it do, and for whom?',
          field: VentureField.description,
          maxLines: 6,
          maxLength: AppConfig.ventureDescriptionMaxLength,
          capitalization: TextCapitalization.sentences,
        ),
        _textField(
          label: 'Mission',
          controller: _mission,
          hint: 'The change you want to make, in one line',
          field: VentureField.mission,
          maxLines: 3,
          maxLength: AppConfig.ventureMissionMaxLength,
          capitalization: TextCapitalization.sentences,
          optional: true,
        ),
        _textField(
          label: 'Location',
          controller: _location,
          hint: 'City, Country',
          capitalization: TextCapitalization.words,
          optional: true,
        ),
        _textField(
          label: 'Year established',
          controller: _year,
          hint: 'e.g. 2025',
          field: VentureField.yearEstablished,
          keyboardType: TextInputType.number,
          optional: true,
        ),
        _textField(
          label: 'Website',
          controller: _website,
          hint: 'example.com',
          field: VentureField.website,
          keyboardType: TextInputType.url,
          optional: true,
        ),
        _textField(
          label: 'Email',
          controller: _email,
          hint: 'hello@example.com',
          field: VentureField.email,
          keyboardType: TextInputType.emailAddress,
          optional: true,
        ),
        _textField(
          label: 'Phone',
          controller: _phone,
          hint: '+250 788 000 000',
          field: VentureField.phone,
          keyboardType: TextInputType.phone,
          optional: true,
        ),
        LabeledField(
          label: 'Social links (optional)',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var index = 0; index < _draft.socialLinks.length; index++)
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        _draft.socialLinks[index],
                        style: text.bodyMedium,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    IconButton(
                      onPressed: () => _removeLink(index),
                      tooltip: 'Remove ${_draft.socialLinks[index]}',
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: TextField(
                      controller: _newLink,
                      keyboardType: TextInputType.url,
                      onSubmitted: (_) => _addLink(),
                      onChanged: (_) {
                        if (_linkError != null) {
                          setState(() => _linkError = null);
                        }
                      },
                      decoration: appInputDecoration(
                        context,
                        hintText: 'instagram.com/yourventure',
                        errorText:
                            _linkError ?? errors[VentureField.socialLinks],
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpace.s2),
                  AppButton.quiet(label: 'Add', onPressed: _addLink),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}
