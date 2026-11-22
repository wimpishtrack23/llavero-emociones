import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../controlador.dart';

class AjustesTab extends StatefulWidget {
  const AjustesTab({super.key});

  @override
  State<AjustesTab> createState() => _AjustesTabState();
}

class _AjustesTabState extends State<AjustesTab> {
  final _contacto = TextEditingController(text: ctrl.contacto);

  static const _opciones = {
    30: '30 segundos (presentación)',
    60: '1 minuto',
    300: '5 minutos',
    1800: '30 minutos',
    3600: '1 hora',
    86400: '1 día (uso real)',
  };

  void _aviso(String t) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: ctrl,
      builder: (context, _) => ListView(padding: const EdgeInsets.all(16), children: [
        const Text('Llavero (Bluetooth)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Icon(ctrl.conectado ? Icons.bluetooth_connected : Icons.bluetooth_searching,
              color: ctrl.conectado ? Colors.green : Colors.grey),
          title: Text(ctrl.estadoBt),
        ),
        if (kIsWeb) ...[
          const Text(
            '1) En Windows: empareja "Llavero" en Configuración > Bluetooth y dispositivos.\n'
                '2) Revisa que exista un puerto COM saliente del llavero (Más opciones de Bluetooth > Puertos COM).\n'
                '3) Cierra la app del celular (el llavero acepta una sola conexión).\n'
                '4) Aquí pulsa "Conectar" y elige ese puerto COM.',
            style: TextStyle(fontSize: 13),
          ),
          const SizedBox(height: 8),
          FilledButton.tonalIcon(
            icon: const Icon(Icons.usb),
            label: const Text('Conectar (puerto serie Bluetooth)'),
            onPressed: ctrl.conectado ? null : ctrl.conectarWeb,
          ),
        ] else ...[
          const Text(
            '1) Empareja "Llavero" en los Ajustes Bluetooth del celular.\n2) Aquí pulsa "Ver emparejados" y toca el llavero.',
            style: TextStyle(fontSize: 13),
          ),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(
              child: FilledButton.tonalIcon(
                icon: const Icon(Icons.bluetooth_searching),
                label: const Text('Ver emparejados'),
                onPressed: ctrl.conectado ? null : ctrl.cargarEmparejados,
              ),
            ),
            const SizedBox(width: 8),
            OutlinedButton(onPressed: ctrl.abrirAjustesBt, child: const Text('Ajustes BT')),
          ]),
        ],
        if (ctrl.conectado)
          OutlinedButton(onPressed: ctrl.desconectar, child: const Text('Desconectar')),
        if (ctrl.ultimaDireccion != null) ...[
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Conexión automática'),
            subtitle: Text(ctrl.autoConectar ? 'El llavero se conecta solo' : 'Apagada: conecta a mano con Ver emparejados'),
            value: ctrl.autoConectar,
            onChanged: ctrl.setAutoConectar,
          ),
          TextButton(onPressed: ctrl.olvidarLlavero, child: const Text('Olvidar llavero guardado')),
        ],
        if (!ctrl.conectado)
          for (final d in ctrl.emparejados)
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.bluetooth),
              title: Text(d['nombre']!.isEmpty ? '(sin nombre)' : d['nombre']!),
              subtitle: Text(d['direccion']!),
              onTap: () => ctrl.conectarA(d['direccion']!, d['nombre']!),
            ),
        if (ctrl.conectado || ctrl.bitacora.isNotEmpty) ...[
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Lo que manda el llavero', style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 4),
                Text(
                  ctrl.bitacora.isEmpty
                      ? 'Aún no llega nada. Pulsa un botón del llavero: si no aparece aquí, '
                      'el llavero no está mandando datos a esta página.'
                      : ctrl.bitacora.join('\n'),
                  style: const TextStyle(fontSize: 13, fontFamily: 'monospace'),
                ),
              ]),
            ),
          ),
        ],
        if (ctrl.conectado) ...[
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Prueba de conexión', style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 4),
                const Text('Manda "1" o "0" al ESP32 (sketch gerardo, LED azul).', style: TextStyle(fontSize: 13)),
                const SizedBox(height: 8),
                Row(children: [
                  Expanded(
                    child: FilledButton.icon(
                      icon: const Icon(Icons.lightbulb),
                      label: const Text('Encender LED'),
                      onPressed: () async {
                        final ok = await ctrl.comando(1);
                        _aviso(ok ? 'Mandé 1' : 'No se pudo enviar');
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.lightbulb_outline),
                      label: const Text('Apagar LED'),
                      onPressed: () async {
                        final ok = await ctrl.comando(0);
                        _aviso(ok ? 'Mandé 0' : 'No se pudo enviar');
                      },
                    ),
                  ),
                ]),
              ]),
            ),
          ),
        ],
        const Divider(height: 32),
        const Text('Contacto de emergencia', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        const SizedBox(height: 8),
        TextField(
          controller: _contacto,
          keyboardType: TextInputType.phone,
          decoration: const InputDecoration(
            labelText: 'Número de la persona',
            helperText: '10 dígitos (se agrega +52) o con código de país',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 8),
        FilledButton.tonal(
          onPressed: () {
            ctrl.guardarContacto(_contacto.text);
            _aviso('Contacto guardado');
          },
          child: const Text('Guardar contacto'),
        ),
        const Divider(height: 32),
        const Text('Recordatorio de emoción', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        const SizedBox(height: 8),
        DropdownButton<int>(
          isExpanded: true,
          value: ctrl.intervaloSeg,
          items: [
            for (final e in _opciones.entries) DropdownMenuItem(value: e.key, child: Text(e.value)),
          ],
          onChanged: (v) {
            if (v != null) ctrl.guardarIntervalo(v);
          },
        ),
        const Divider(height: 32),
        const Text('Datos', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          icon: const Icon(Icons.auto_awesome),
          label: const Text('Cargar datos de ejemplo'),
          onPressed: () {
            ctrl.cargarEjemplo();
            _aviso('Datos de ejemplo agregados');
          },
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          icon: const Icon(Icons.delete_outline, color: Colors.red),
          label: const Text('Borrar todos los datos', style: TextStyle(color: Colors.red)),
          onPressed: () async {
            final ok = await showDialog<bool>(
              context: context,
              builder: (dc) => AlertDialog(
                title: const Text('¿Borrar todo?'),
                content: const Text('Se eliminan todas las emociones, alertas y movimientos.'),
                actions: [
                  TextButton(onPressed: () => Navigator.pop(dc, false), child: const Text('No')),
                  FilledButton(onPressed: () => Navigator.pop(dc, true), child: const Text('Sí, borrar')),
                ],
              ),
            );
            if (ok == true) {
              await ctrl.borrarTodo();
              _aviso('Datos borrados');
            }
          },
        ),
      ]),
    );
  }
}