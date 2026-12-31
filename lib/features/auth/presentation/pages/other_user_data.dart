import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:jevvels/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:jevvels/features/auth/presentation/bloc/auth_event.dart';
import 'package:jevvels/core/ui/ui.dart';

/// Asks whether to delete another user's unsaved data ([description]) and log
/// in, and passes the answer on.
Future<void> askAboutOtherUserData(
    BuildContext context, String description) async {
  final bloc = context.read<AuthBloc>();
  final delete = await showJevConfirm(
    context,
    icon: Icons.warning_amber,
    title: 'Unsaved entries',
    message: 'Someone else used Jevvels on this phone and has $description '
        'not saved online yet. Logging in will delete that for good.\n\n'
        'To keep it, they need to log in first.',
    confirmLabel: 'Delete and log in',
    cancelLabel: "Don't log in",
    danger: true,
    dismissible: false,
  );
  bloc.add(AuthOtherUserDataAnswered(delete: delete));
}
