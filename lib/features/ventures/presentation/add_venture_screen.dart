import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:the_network_app/core/theme/app_spacing.dart';
import 'package:the_network_app/core/theme/theme_context.dart';
import 'package:the_network_app/core/widgets/cg/app_toast.dart';
import 'package:the_network_app/core/widgets/cg/screen_header.dart';
import 'package:the_network_app/core/widgets/primary_button.dart';
import 'package:the_network_app/features/ventures/domain/venture.dart';
import 'package:the_network_app/features/ventures/presentation/add_venture_cubit.dart';
import 'package:the_network_app/features/ventures/presentation/widgets/venture_form_fields.dart';

/// Adds a venture, NGO or business run by the signed-in student.
///
/// Expects an [AddVentureCubit] to be provided above it.
class AddVentureScreen extends StatelessWidget {
  const AddVentureScreen({super.key});

  void _onStateChanged(BuildContext context, AddVentureState state) {
    final failure = state.failure;
    if (state.status == AddVentureStatus.saved) {
      showAppToast(context, 'Venture added');
      Navigator.of(context).maybePop();
    } else if (state.status == AddVentureStatus.failure && failure != null) {
      showAppToast(context, failure.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<AddVentureCubit>();

    return BlocListener<AddVentureCubit, AddVentureState>(
      listenWhen: (previous, current) => previous.status != current.status,
      listener: _onStateChanged,
      child: Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              const ScreenHeader(title: 'Add a venture'),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpace.s4,
                    AppSpace.s3,
                    AppSpace.s4,
                    AppSpace.s5,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Only the name, kind, category and description are '
                        'required.',
                        style: context.textStyles.bodyMedium?.copyWith(
                          color: context.colors.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: AppSpace.s5),
                      BlocSelector<
                        AddVentureCubit,
                        AddVentureState,
                        Map<VentureField, String>
                      >(
                        selector: (state) => state.errors,
                        builder: (context, errors) {
                          return VentureFormFields(
                            initial: cubit.state.draft,
                            errors: errors,
                            onChanged: cubit.draftChanged,
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpace.s4,
                  AppSpace.s2,
                  AppSpace.s4,
                  AppSpace.s5,
                ),
                child: BlocSelector<AddVentureCubit, AddVentureState, bool>(
                  selector: (state) => state.isSaving,
                  builder: (context, isSaving) {
                    return PrimaryButton(
                      label: 'Save venture',
                      isLoading: isSaving,
                      onPressed: cubit.submit,
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
