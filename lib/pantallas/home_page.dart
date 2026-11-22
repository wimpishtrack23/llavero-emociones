import 'dart:async';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:url_launcher/url_launcher.dart';

import '../controlador.dart';
import 'ajustes_tab.dart';
import 'eventos_tab.dart';
import 'hoy_tab.dart';
import 'mes_tab.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int _i = 0;
  StreamSubscription<Aviso>? _sub;

  @override
  void initState() {
    super.initState();
    _sub = ctrl.avisos.listen(_mostrar);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final p = await Geolocator.checkPermission();
      if (p == LocationPermission.denied) await Geolocator.requestPermission();
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  void _mostrar(Aviso a) {
    if (!mounted) return;
    if (a.esAlerta) {
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (dc) => AlertDialog(
          backgroundColor: Colors.red.shade50,
          icon: const Icon(Icons.warning_amber_rounded, color: Colors.red, size: 48),
          title: const Text('¡ALERTA MÁXIMA!'),
          content: Text(a.lat == null
              ? 'No se pudo obtener la ubicación.'
              : 'Ubicación: ${a.lat!.toStringAsFixed(5)}, ${a.lon!.toStringAsFixed(5)}'),
          actions: [
            if (a.lat != null)
              TextButton(
                onPressed: () => launchUrl(
                  Uri.parse('https://www.google.com/maps?q=${a.lat},${a.lon}'),
                  mode: LaunchMode.externalApplication,
                ),
                child: const Text('Abrir mapa'),
              ),
            if (ctrl.contacto.isNotEmpty) ...[
              TextButton.icon(
                icon: const Icon(Icons.chat),
                onPressed: () => ctrl.enviarWhatsApp(ctrl.mensajeAyuda(a.lat, a.lon)),
                label: const Text('WhatsApp'),
              ),
              TextButton.icon(
                icon: const Icon(Icons.sms),
                onPressed: () => ctrl.enviarSms(ctrl.mensajeAyuda(a.lat, a.lon)),
                label: const Text('SMS'),
              ),
            ] else
              const Text('Agrega un contacto en Ajustes', style: TextStyle(fontSize: 12)),
            TextButton(onPressed: () => Navigator.pop(dc), child: const Text('Cerrar')),
            FilledButton(
              onPressed: () {
                ctrl.cancelarAlerta();
                Navigator.pop(dc);
              },
              child: const Text('Cancelar alerta'),
            ),
          ],
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(a.texto, style: const TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: Colors.orange.shade800,
        duration: const Duration(seconds: 6),
      ));
    }
  }

  void _ir(int v) => setState(() => _i = v);

  @override
  Widget build(BuildContext context) {
    const tabs = [HoyTab(), MesTab(), EventosTab(), AjustesTab()];
    return LayoutBuilder(builder: (context, caja) {
      // Pantalla ancha (laptop / navegador): menú lateral y contenido centrado.
      final ancha = caja.maxWidth >= 800;
      final contenido = Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: IndexedStack(index: _i, children: tabs),
        ),
      );
      return Scaffold(
        appBar: AppBar(
          title: const Text('Mis emociones'),
          actions: [
            ListenableBuilder(
              listenable: ctrl,
              builder: (_, __) => Padding(
                padding: const EdgeInsets.only(right: 14),
                child: Tooltip(
                  message: ctrl.estadoBt,
                  child: Icon(ctrl.conectado ? Icons.bluetooth_connected : Icons.bluetooth_disabled,
                      color: ctrl.conectado ? Colors.green : Colors.grey),
                ),
              ),
            ),
          ],
        ),
        body: ancha
            ? Row(children: [
          NavigationRail(
            selectedIndex: _i,
            onDestinationSelected: _ir,
            labelType: NavigationRailLabelType.all,
            destinations: const [
              NavigationRailDestination(icon: Icon(Icons.today), label: Text('Hoy')),
              NavigationRailDestination(icon: Icon(Icons.bar_chart), label: Text('Mes')),
              NavigationRailDestination(icon: Icon(Icons.list_alt), label: Text('Eventos')),
              NavigationRailDestination(icon: Icon(Icons.settings), label: Text('Ajustes')),
            ],
          ),
          const VerticalDivider(width: 1),
          Expanded(child: contenido),
        ])
            : contenido,
        bottomNavigationBar: ancha
            ? null
            : NavigationBar(
          selectedIndex: _i,
          onDestinationSelected: _ir,
          destinations: const [
            NavigationDestination(icon: Icon(Icons.today), label: 'Hoy'),
            NavigationDestination(icon: Icon(Icons.bar_chart), label: 'Mes'),
            NavigationDestination(icon: Icon(Icons.list_alt), label: 'Eventos'),
            NavigationDestination(icon: Icon(Icons.settings), label: 'Ajustes'),
          ],
        ),
      );
    });
  }
}