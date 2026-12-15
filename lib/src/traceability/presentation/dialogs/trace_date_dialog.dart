import 'package:flutter/material.dart';
import 'package:issel_code_widgets/issel_code_widgets.dart';

class TraceDateDialog extends StatefulWidget {
  const TraceDateDialog({super.key, required this.initialDate});

  final DateTime initialDate;

  @override
  State<TraceDateDialog> createState() => _TraceDateDialogState();
}

class _TraceDateDialogState extends State<TraceDateDialog> {
  late DateTime _date = widget.initialDate;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Dialog(
      backgroundColor: colors.surface,
      insetPadding: const EdgeInsets.all(24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: SizedBox(
        width: 390,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(22, 20, 22, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 18,
            children: [
              Text('Seleccionar fecha', style: theme.textTheme.titleMedium),
              DecoratedBox(
                decoration: BoxDecoration(
                  color: colors.surfaceContainer,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: CalendarDatePicker(
                  initialDate: widget.initialDate,
                  firstDate: DateTime(1),
                  lastDate: DateTime(9999, 12, 31),
                  currentDate: DateUtils.dateOnly(DateTime.now()),
                  onDateChanged: (date) => setState(() => _date = date),
                ),
              ),
              Row(
                spacing: 10,
                children: [
                  Expanded(
                    child: IsselButton(
                      text: 'Cancelar',
                      height: 44,
                      color: Colors.transparent,
                      textColor: colors.primary,
                      onTap: () => Navigator.of(context).pop(),
                    ),
                  ),
                  Expanded(
                    child: IsselButton(
                      text: 'Seleccionar',
                      height: 44,
                      onTap: () => Navigator.of(context).pop(_date),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
