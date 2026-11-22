import 'package:flutter/material.dart';

import '../controlador.dart';
import '../estadisticas.dart';
import '../graficas.dart';
import '../modelos.dart';

class HoyTab extends StatelessWidget {
  const HoyTab({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: ctrl,
      builder: (context, _) {
        final hoy = deHoy(ctrl.eventos);
        final c = conteo(hoy);
        return ListView(padding: const EdgeInsets.all(16), children: [
          if (ctrl.pideEmocion)
            Card(
              color: Colors.blue.shade50,
              child: const ListTile(
                leading: Icon(Icons.notifications_active, color: Colors.blue),
                title: Text('¿Cómo te sientes ahora?'),
                subtitle: Text('Anota tu emoción'),
              ),
            ),
          Row(children: [
            for (final t in [Tipo.bien, Tipo.regular, Tipo.disgusto]) Expanded(child: _BotonEmocion(t, c[t]!)),
          ]),
          const SizedBox(height: 12),
          if (ctrl.alertaActiva)
            Card(
              color: Colors.red.shade100,
              child: ListTile(
                leading: const Icon(Icons.warning_amber_rounded, color: Colors.red, size: 36),
                title: const Text('ALERTA ACTIVA', style: TextStyle(fontWeight: FontWeight.bold)),
                trailing: FilledButton(onPressed: ctrl.cancelarAlerta, child: const Text('Cancelar')),
              ),
            )
          else
            SizedBox(
              height: 72,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: const Color(0xFF9B1C1C)),
                onPressed: ctrl.alertaDesdeApp,
                icon: const Icon(Icons.warning_amber_rounded),
                label: const Text('AYUDA (alerta máxima)', style: TextStyle(fontSize: 20)),
              ),
            ),
          Card(
            margin: const EdgeInsets.only(top: 12),
            child: SwitchListTile(
              secondary: Icon(Icons.directions_walk, color: ctrl.reposo ? Colors.orange : Colors.grey),
              title: const Text('Modo reposo'),
              subtitle: Text(ctrl.reposo
                  ? 'Vigilando... movimientos hoy: ${c[Tipo.movimiento]}'
                  : 'Actívalo para que te avise si el llavero detecta movimiento'),
              value: ctrl.reposo,
              onChanged: ctrl.setReposo,
            ),
          ),
          Seccion('Emociones por hora (hoy)', GraficaHorasApilada(porHora(hoy))),
        ]);
      },
    );
  }
}

class _BotonEmocion extends StatelessWidget {
  const _BotonEmocion(this.t, this.n);
  final Tipo t;
  final int n;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(4),
        child: Material(
          color: t.color,
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () => ctrl.emocionDesdeApp(t),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Column(children: [
                Icon(t.icono, color: t.texto, size: 32),
                const SizedBox(height: 4),
                Text(t.nombre, style: TextStyle(color: t.texto, fontWeight: FontWeight.bold, fontSize: 13)),
                Text('$n', style: TextStyle(color: t.texto, fontWeight: FontWeight.bold, fontSize: 30)),
              ]),
            ),
          ),
        ),
      );
}
