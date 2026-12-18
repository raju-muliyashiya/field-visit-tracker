import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/app_routes.dart';
import '../../../../core/errors/app_exceptions.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/app_primary_button.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../../domain/entities/visit.dart';
import '../providers/log_visit_controller.dart';

class LogVisitScreen extends ConsumerStatefulWidget {
  const LogVisitScreen({super.key});

  @override
  ConsumerState<LogVisitScreen> createState() => _LogVisitScreenState();
}

class _LogVisitScreenState extends ConsumerState<LogVisitScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _shopNameController = TextEditingController();
  final TextEditingController _noteController = TextEditingController();
  final FocusNode _shopNameFocus = FocusNode();
  final FocusNode _outcomeFocus = FocusNode();
  final FocusNode _noteFocus = FocusNode();

  VisitOutcome? _outcome;
  bool _submitted = false;

  late final List<DropdownMenuItem<VisitOutcome>> _outcomeItems = VisitOutcome
      .values
      .map(
        (outcome) => DropdownMenuItem<VisitOutcome>(
          value: outcome,
          child: Row(
            children: <Widget>[
              Icon(_outcomeIcon(outcome), color: AppColors.primary, size: 20),
              const SizedBox(width: AppSpacing.sm),
              Expanded(child: Text(outcome.label)),
            ],
          ),
        ),
      )
      .toList(growable: false);

  @override
  void dispose() {
    _shopNameController.dispose();
    _noteController.dispose();
    _shopNameFocus.dispose();
    _outcomeFocus.dispose();
    _noteFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final saveState = ref.watch(logVisitControllerProvider);
    final isSaving = saveState.isLoading;
    final errorMessage = saveState.hasError
        ? _friendlyError(saveState.error)
        : null;
    final autovalidateMode = _submitted
        ? AutovalidateMode.onUserInteraction
        : AutovalidateMode.disabled;
    final horizontalPadding = MediaQuery.sizeOf(context).width >= 700
        ? AppSpacing.xl
        : AppSpacing.lg;

    return PopScope(
      canPop: !isSaving,
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            onPressed: isSaving ? null : context.pop,
            tooltip: 'Back to today’s visits',
            icon: const Icon(Icons.arrow_back_rounded),
          ),
          title: const Text('Log a visit'),
        ),
        body: SafeArea(
          child: SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: EdgeInsets.fromLTRB(
              horizontalPadding,
              AppSpacing.lg,
              horizontalPadding,
              AppSpacing.xxl,
            ),
            child: Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'Record the visit while the details are fresh.',
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        'Saving does not depend on a network connection.',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                      const SizedBox(height: AppSpacing.xl),
                      AppTextField(
                        key: const Key('shopNameField'),
                        controller: _shopNameController,
                        focusNode: _shopNameFocus,
                        label: 'Shop Name',
                        hintText: 'e.g. Sharma General Store',
                        textCapitalization: TextCapitalization.words,
                        textInputAction: TextInputAction.next,
                        maxLength: 80,
                        enabled: !isSaving,
                        autovalidateMode: autovalidateMode,
                        validator: _validateShopName,
                        onFieldSubmitted: (_) {
                          _outcomeFocus.requestFocus();
                        },
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      DropdownButtonFormField<VisitOutcome>(
                        key: const Key('outcomeField'),
                        initialValue: _outcome,
                        focusNode: _outcomeFocus,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Outcome',
                          hintText: 'Select an outcome',
                        ),
                        items: _outcomeItems,
                        onChanged: isSaving
                            ? null
                            : (outcome) {
                                setState(() => _outcome = outcome);
                              },
                        validator: (outcome) =>
                            outcome == null ? 'Select an outcome.' : null,
                        autovalidateMode: autovalidateMode,
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      AppTextField(
                        key: const Key('noteField'),
                        controller: _noteController,
                        focusNode: _noteFocus,
                        label: 'Note',
                        hintText: 'Add useful context for the next visit. This is optional.',
                        textCapitalization: TextCapitalization.sentences,
                        keyboardType: TextInputType.multiline,
                        textInputAction: TextInputAction.newline,
                        minLines: 4,
                        maxLines: 6,
                        maxLength: 500,
                        enabled: !isSaving,
                        autovalidateMode: autovalidateMode,
                        validator: _validateNote,
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      const _LocalSaveAssurance(),
                      if (errorMessage != null) ...<Widget>[
                        const SizedBox(height: AppSpacing.lg),
                        _FormErrorBanner(message: errorMessage),
                      ],
                      const SizedBox(height: AppSpacing.xl),
                      AppPrimaryButton(
                        key: const Key('saveVisitButton'),
                        label: 'Save Visit',
                        icon: Icons.save_outlined,
                        isLoading: isSaving,
                        onPressed: _save,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _save() async {
    setState(() => _submitted = true);
    final form = _formKey.currentState;
    if (form == null || !form.validate() || _outcome == null) {
      return;
    }

    try {
      await ref
          .read(logVisitControllerProvider.notifier)
          .saveVisit(
            shopName: _shopNameController.text,
            outcome: _outcome!,
            note: _noteController.text,
          );
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text('Visit saved on this device.')),
        );
      context.goNamed(AppRoute.today.name);
    } on Object {
      // The controller exposes a friendly error state without leaving the form.
    }
  }

  String? _validateShopName(String? value) {
    final shopName = value?.trim() ?? '';
    if (shopName.isEmpty) {
      return 'Enter a shop name.';
    }
    if (shopName.length < 2) {
      return 'Use at least 2 characters.';
    }
    if (shopName.length > 80) {
      return 'Use 80 characters or fewer.';
    }
    return null;
  }

  String? _validateNote(String? value) {
    if ((value ?? '').trim().length > 500) {
      return 'Use 500 characters or fewer.';
    }
    return null;
  }

  String _friendlyError(Object? error) {
    if (error is VisitPersistenceException) {
      return error.message;
    }
    return 'The visit could not be saved on this device. Please try again.';
  }

  IconData _outcomeIcon(VisitOutcome outcome) {
    return switch (outcome) {
      VisitOutcome.successful => Icons.check_circle_outline_rounded,
      VisitOutcome.followUpRequired => Icons.event_repeat_rounded,
      VisitOutcome.notAvailable => Icons.storefront_outlined,
      VisitOutcome.rejected => Icons.do_not_disturb_alt_outlined,
    };
  }
}

class _LocalSaveAssurance extends StatelessWidget {
  const _LocalSaveAssurance();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.primarySoft,
        borderRadius: BorderRadius.circular(AppRadii.control),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Icon(
            Icons.offline_pin_outlined,
            color: AppColors.primary,
            size: 22,
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Text(
              'This visit is stored locally before any sync attempt.',
              style: Theme.of(context).textTheme.bodyMedium
                  ?.copyWith(color: AppColors.ink),
            ),
          ),
        ],
      ),
    );
  }
}

class _FormErrorBanner extends StatelessWidget {
  const _FormErrorBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.failedSoft,
        borderRadius: BorderRadius.circular(AppRadii.control),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Icon(
            Icons.error_outline_rounded,
            color: AppColors.failed,
            size: 22,
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Text(
              message,
              style: Theme.of(context).textTheme.bodyMedium
                  ?.copyWith(color: AppColors.failed),
            ),
          ),
        ],
      ),
    );
  }
}
