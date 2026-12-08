import 'package:drift/drift.dart' show Value;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/database.dart';
import '../../providers.dart';
import '../common.dart';

class CycleFormScreen extends ConsumerStatefulWidget {
  const CycleFormScreen({
    super.key,
    required this.careerId,
    required this.nextNumber,
    this.existing,
  });

  final int careerId;
  final int nextNumber;
  final Cycle? existing;

  @override
  ConsumerState<CycleFormScreen> createState() => _CycleFormScreenState();
}

class _CycleFormScreenState extends ConsumerState<CycleFormScreen> {
  final _form = GlobalKey<FormState>();
  late final _number = TextEditingController(
    text: '${widget.existing?.number ?? widget.nextNumber}',
  );
  late final _name = TextEditingController(
    text: widget.existing?.name ?? 'Ciclo ${widget.nextNumber}',
  );
  late DateTime? _start = widget.existing?.startDate;
  late DateTime? _end = widget.existing?.endDate;
  late bool _current = widget.existing?.isCurrent ?? false;

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    if (_start != null && _end != null && _end!.isBefore(_start!)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('La fecha de fin debe ser después del inicio.'),
        ),
      );
      return;
    }
    final db = ref.read(databaseProvider);
    final id = await db.saveCycle(
      CyclesCompanion(
        id: widget.existing == null
            ? const Value.absent()
            : Value(widget.existing!.id),
        careerId: Value(widget.careerId),
        number: Value(int.parse(_number.text)),
        name: Value(_name.text.trim()),
        startDate: Value(_start),
        endDate: Value(_end),
      ),
    );
    if (_current) await db.setCurrentCycle(id);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.existing == null ? 'Nuevo ciclo' : 'Editar ciclo'),
        actions: [TextButton(onPressed: _save, child: const Text('Guardar'))],
      ),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Row(
              children: [
                SizedBox(
                  width: 100,
                  child: TextFormField(
                    controller: _number,
                    decoration: const InputDecoration(labelText: 'Número'),
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    validator: (v) =>
                        int.tryParse(v ?? '') == null ? 'Número' : null,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: _name,
                    decoration: const InputDecoration(labelText: 'Nombre'),
                    validator: (v) => (v == null || v.trim().isEmpty)
                        ? 'Completa el nombre'
                        : null,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.play_circle_outline),
              title: const Text('Inicio de clases'),
              subtitle: Text(fmtDate(_start)),
              onTap: () async {
                final d = await pickDate(context, _start);
                if (d == null) return;
                setState(() {
                  _start = d;
                  _end ??= d.add(const Duration(days: 7 * 16));
                });
              },
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.flag_outlined),
              title: const Text('Fin de ciclo'),
              subtitle: Text(fmtDate(_end)),
              onTap: () async {
                final d = await pickDate(context, _end ?? _start);
                if (d != null) setState(() => _end = d);
              },
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Es mi ciclo actual'),
              value: _current,
              onChanged: (v) => setState(() => _current = v),
            ),
          ],
        ),
      ),
    );
  }
}
