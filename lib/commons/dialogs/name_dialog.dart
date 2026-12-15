import 'package:flutter/material.dart';
import 'package:issel_code_widgets/issel_code_widgets.dart';

import '../widgets/access_form_layout.dart';
import 'vision_dialog.dart';

class NameDialog extends StatefulWidget {
  const NameDialog({
    super.key,
    required this.title,
    required this.field,
    required this.action,
    required this.icon,
    this.initialValue = '',
    this.validator = requiredField,
  });

  final String title;
  final String field;
  final String action;
  final IconData icon;
  final String initialValue;
  final FormFieldValidator<String> validator;

  @override
  State<NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<NameDialog> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.initialValue);

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Form(
      key: _form,
      child: VisionDialog(
        title: widget.title,
        badge: Icon(widget.icon),
        content: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 6,
          children: [
            ExcludeSemantics(
              child: Text(widget.field, style: theme.textTheme.bodyMedium),
            ),
            Semantics(
              label: widget.field,
              child: IsselTextFormField(
                controller: _name,
                hintText: '',
                autofocus: true,
                fillColor: theme.colorScheme.surfaceContainer,
                height: 52,
                textInputAction: TextInputAction.done,
                validator: widget.validator,
                onChanged: (_) => _form.currentState?.validate(),
                onSubmitted: (_) => _submit(),
              ),
            ),
          ],
        ),
        actionText: widget.action,
        onAction: _submit,
        onCancel: () => Navigator.of(context).pop(),
      ),
    );
  }

  void _submit() {
    if (_form.currentState!.validate()) {
      Navigator.of(context).pop(_name.text.trim());
    }
  }
}
