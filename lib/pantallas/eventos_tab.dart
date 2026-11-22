import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../controlador.dart';
import '../modelos.dart';

class EventosTab extends StatefulWidget {
  const EventosTab({super.key});

  @override
  State<EventosTab> createState() => _EventosTabState();
}

class _EventosTabState extends State<EventosTab> {
  Tipo? _filtro;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: ctrl,
      builder: (context, _) {
        final lista = ctrl.eventos.where((e) => _filtro == null || e.tipo == _filtro).toList();
        return Column(children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Wrap(spacing: 8, children: [
              ChoiceChip(
                label: const Text('Todos'),
                selected: _filtro == null,
                onSelected: (_) => setState(() => _filtro = null),
              ),
              for (final t in [Tipo.alerta, Tipo.movimiento, Tipo.bien, Tipo.regular, Tipo.disgusto])
                ChoiceChip(
                  label: Text(t.nombre),
                  selected: _filtro == t,
                  onSelected: (_) => setState(() => _filtro = t),
                ),
            ]),
          ),
          Expanded(
            child: lista.isEmpty
                ? const Center(child: Text('Sin eventos'))
                : ListView.builder(
                    itemCount: lista.length,
                    itemBuilder: (_, i) {
                      final e = lista[i];
                      return ListTile(
                        leading: CircleAvatar(
                          backgroundColor: e.tipo.color,
                          child: Icon(e.tipo.icono, color: e.tipo.texto),
                        ),
                        title: Text(e.tipo.nombre),
                        subtitle: Text('${DateFormat('EEE d MMM, HH:mm:ss', 'es').format(e.ts)} · ${e.origen}'),
                        trailing: e.lat == null
                            ? null
                            : IconButton(
                                icon: const Icon(Icons.map),
                                tooltip: 'Ver en el mapa',
                                onPressed: () => launchUrl(
                                  Uri.parse('https://www.google.com/maps?q=${e.lat},${e.lon}'),
                                  mode: LaunchMode.externalApplication,
                                ),
                              ),
                      );
                    },
                  ),
          ),
        ]);
      },
    );
  }
}
