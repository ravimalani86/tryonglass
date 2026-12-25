import 'package:flutter/material.dart';
import '../models/glasses.dart';
import 'theme.dart';

enum AdjustMode { all, rotation, scale, move }

Future<void> showAdjustment(
  BuildContext context, Adjustment initial, ValueChanged<Adjustment> onChange,
  {AdjustMode mode = AdjustMode.all}
) async {
  var current = initial;
  await showModalBottomSheet<void>(
    context: context, showDragHandle: true, isScrollControlled: true,
    backgroundColor: Colors.white,
    builder: (context) => StatefulBuilder(
      builder: (context, setSheetState) {
        void update(Adjustment next) {
          setSheetState(() => current = next);
          onChange(next);
        }
        Widget slider(String title, double value, double min, double max, ValueChanged<double> change, String unit) =>
          Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
                  Text(unit, style: const TextStyle(color: blue, fontWeight: FontWeight.w700)),
                ],
              ),
              Slider(value: value.clamp(min, max).toDouble(), min: min, max: max, onChanged: change),
            ],
          );
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Adjust Glasses', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                const SizedBox(height: 20),
                if (mode == AdjustMode.all || mode == AdjustMode.scale)
                  slider('Size', current.scale, .55, 1.65, (v) => update(current.copyWith(scale: v)), '${(current.scale*100).round()}%'),
                if (mode == AdjustMode.all || mode == AdjustMode.rotation)
                  slider('Rotation', current.rotation, -45, 45, (v) => update(current.copyWith(rotation: v)), '${current.rotation.round()}°'),
                if (mode == AdjustMode.all || mode == AdjustMode.move) ...[
                  slider('Horizontal position', current.x, -.5, .5, (v) => update(current.copyWith(x: v)), '${(current.x*100).round()}%'),
                  slider('Vertical position', current.y, -.5, .5, (v) => update(current.copyWith(y: v)), '${(current.y*100).round()}%'),
                ],
                Row(children: [
                  Expanded(child: OutlinedButton(onPressed: () => update(const Adjustment()), child: const Text('Reset'))),
                  const SizedBox(width: 12),
                  Expanded(child: FilledButton(onPressed: () => Navigator.pop(context), child: const Text('Done'))),
                ]),
              ],
            ),
          ),
        );
      },
    ),
  );
}
