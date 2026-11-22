import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../controlador.dart';
import '../estadisticas.dart';
import '../graficas.dart';
import '../modelos.dart';

/// Emoción que corresponde a un promedio de 1 a 3.
Tipo _tipoDe(double p) => p >= 2.5 ? Tipo.bien : (p >= 1.75 ? Tipo.regular : Tipo.disgusto);

class MesTab extends StatelessWidget {
  const MesTab({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: ctrl,
      builder: (context, _) {
        final ev = ctrl.eventos;
        final c = conteo(ev);
        final emo = emociones(ev);
        final ahora = DateTime.now();
        final dias = DateUtils.getDaysInMonth(ahora.year, ahora.month);
        final prom = emo.isEmpty
            ? null
            : emo.map((e) => e.tipo.puntaje).reduce((a, b) => a + b) / emo.length;
        final porDia = promedioPorDia(ev);

        return ListView(padding: const EdgeInsets.all(16), children: [
          Text(DateFormat.yMMMM('es').format(ahora), style: Theme.of(context).textTheme.titleLarge),
          Text('Han pasado ${ahora.day} de $dias días', style: const TextStyle(fontSize: 13)),
          const SizedBox(height: 8),
          _PromedioMes(prom: prom, c: c, registros: emo.length),
          Row(children: [
            _Dato('Registros', '${emo.length}', Icons.edit_note),
            _Dato('Alertas', '${c[Tipo.alerta]}', Icons.warning_amber_rounded),
            _Dato('Movim.', '${c[Tipo.movimiento]}', Icons.directions_walk),
          ]),
          Seccion(
            'Días del mes (toca uno para ver el detalle)',
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Leyenda(),
              const SizedBox(height: 10),
              _Calendario(ahora: ahora, dias: dias, porDia: porDia),
            ]),
          ),
          if (emo.isEmpty)
            const Padding(
              padding: EdgeInsets.all(32),
              child: Center(
                child: Text('Todavía no hay registros este mes.\nPrueba "Cargar datos de ejemplo" en Ajustes.',
                    textAlign: TextAlign.center),
              ),
            )
          else ...[
            Seccion('Cómo va el mes', GraficaPastel(c)),
            Seccion('Cómo estuvo cada día', GraficaDias(porDia, dias)),
            Seccion('¿A qué hora te sientes mejor o peor?', GraficaMomentosDia(ev)),
          ],
        ]);
      },
    );
  }
}

/// Tarjeta grande con la emoción promedio del mes y cuántas hubo de cada una.
class _PromedioMes extends StatelessWidget {
  const _PromedioMes({required this.prom, required this.c, required this.registros});
  final double? prom;
  final Map<Tipo, int> c;
  final int registros;

  @override
  Widget build(BuildContext context) {
    if (prom == null) {
      return const Card(
        child: ListTile(
          leading: Icon(Icons.insights),
          title: Text('Emoción promedio del mes'),
          subtitle: Text('Todavía no hay registros'),
        ),
      );
    }
    final t = _tipoDe(prom!);
    return Card(
      color: t.color,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(children: [
          Row(children: [
            Icon(t.icono, color: t.texto, size: 44),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Emoción promedio del mes', style: TextStyle(color: t.texto, fontSize: 12)),
                Text(t.nombre,
                    style: TextStyle(color: t.texto, fontWeight: FontWeight.bold, fontSize: 24)),
                Text('${prom!.toStringAsFixed(1)} de 3 · $registros registros',
                    style: TextStyle(color: t.texto, fontSize: 12)),
              ]),
            ),
          ]),
          const SizedBox(height: 10),
          Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
            for (final x in [Tipo.bien, Tipo.regular, Tipo.disgusto])
              Column(children: [
                Text('${c[x]}', style: TextStyle(color: t.texto, fontWeight: FontWeight.bold, fontSize: 20)),
                Text(x.nombre, style: TextStyle(color: t.texto, fontSize: 11)),
              ]),
          ]),
        ]),
      ),
    );
  }
}

/// Cuadrícula del mes: cada día lleva el color de su emoción promedio.
class _Calendario extends StatelessWidget {
  const _Calendario({required this.ahora, required this.dias, required this.porDia});
  final DateTime ahora;
  final int dias;
  final Map<int, double> porDia;

  @override
  Widget build(BuildContext context) {
    final desfase = DateTime(ahora.year, ahora.month, 1).weekday - 1; // lunes = 0
    const letras = ['L', 'M', 'M', 'J', 'V', 'S', 'D'];
    return Column(children: [
      Row(children: [
        for (final l in letras)
          Expanded(child: Center(child: Text(l, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold)))),
      ]),
      const SizedBox(height: 4),
      GridView.count(
        crossAxisCount: 7,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 4,
        crossAxisSpacing: 4,
        childAspectRatio: 1.15,
        children: [
          for (var i = 0; i < desfase; i++) const SizedBox.shrink(),
          for (var d = 1; d <= dias; d++) _Celda(fecha: DateTime(ahora.year, ahora.month, d), prom: porDia[d], futuro: d > ahora.day),
        ],
      ),
    ]);
  }
}

class _Celda extends StatelessWidget {
  const _Celda({required this.fecha, required this.prom, required this.futuro});
  final DateTime fecha;
  final double? prom;
  final bool futuro;

  @override
  Widget build(BuildContext context) {
    final t = prom == null ? null : _tipoDe(prom!);
    final fondo = futuro
        ? Colors.grey.shade100
        : (t?.color ?? Colors.grey.shade300);
    final texto = futuro ? Colors.grey : (t?.texto ?? Colors.black54);
    return Material(
      color: fondo,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: futuro
            ? null
            : () => Navigator.push(context, MaterialPageRoute(builder: (_) => DiaPage(fecha: fecha))),
        child: Center(
          child: Text('${fecha.day}', style: TextStyle(color: texto, fontWeight: FontWeight.bold)),
        ),
      ),
    );
  }
}

/// Detalle de un día: qué emociones hubo y a qué hora.
class DiaPage extends StatelessWidget {
  const DiaPage({super.key, required this.fecha});
  final DateTime fecha;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(DateFormat("EEEE d 'de' MMMM", 'es').format(fecha))),
      body: ListenableBuilder(
        listenable: ctrl,
        builder: (context, _) {
          final delDia = ctrl.eventos.where((e) => mismoDia(e.ts, fecha)).toList();
          final emo = emociones(delDia);
          final linea = delDia.where((e) => e.tipo != Tipo.movimiento).toList()
            ..sort((a, b) => a.ts.compareTo(b.ts));
          final c = conteo(delDia);

          if (linea.isEmpty) {
            return const Center(child: Text('No hubo registros este día'));
          }

          final prom = emo.isEmpty
              ? null
              : emo.map((e) => e.tipo.puntaje).reduce((a, b) => a + b) / emo.length;

          return ListView(padding: const EdgeInsets.all(16), children: [
            _PromedioDia(prom: prom, c: c),
            if (emo.isNotEmpty)
              Seccion('Emociones por hora', GraficaHorasApilada(porHora(delDia))),
            Seccion(
              'Línea del día',
              Column(children: [
                for (final e in linea)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: CircleAvatar(
                      backgroundColor: e.tipo.color,
                      child: Icon(e.tipo.icono, color: e.tipo.texto),
                    ),
                    title: Text(e.tipo.nombre),
                    subtitle: Text(e.origen),
                    trailing: Text(DateFormat('HH:mm').format(e.ts),
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                  ),
              ]),
            ),
          ]);
        },
      ),
    );
  }
}

class _PromedioDia extends StatelessWidget {
  const _PromedioDia({required this.prom, required this.c});
  final double? prom;
  final Map<Tipo, int> c;

  @override
  Widget build(BuildContext context) {
    if (prom == null) {
      return Card(
        child: ListTile(
          leading: const Icon(Icons.warning_amber_rounded, color: Colors.red),
          title: const Text('Solo hubo alertas este día'),
          subtitle: Text('${c[Tipo.alerta]} alerta(s)'),
        ),
      );
    }
    final t = _tipoDe(prom!);
    return Card(
      color: t.color,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(children: [
          Row(children: [
            Icon(t.icono, color: t.texto, size: 44),
            const SizedBox(width: 12),
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Emoción promedio del día', style: TextStyle(color: t.texto, fontSize: 12)),
              Text(t.nombre, style: TextStyle(color: t.texto, fontWeight: FontWeight.bold, fontSize: 24)),
              Text('${prom!.toStringAsFixed(1)} de 3', style: TextStyle(color: t.texto, fontSize: 12)),
            ]),
          ]),
          const SizedBox(height: 10),
          Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
            for (final x in [Tipo.bien, Tipo.regular, Tipo.disgusto])
              Column(children: [
                Text('${c[x]}', style: TextStyle(color: t.texto, fontWeight: FontWeight.bold, fontSize: 20)),
                Text(x.nombre, style: TextStyle(color: t.texto, fontSize: 11)),
              ]),
          ]),
        ]),
      ),
    );
  }
}

class _Dato extends StatelessWidget {
  const _Dato(this.label, this.valor, this.icono);
  final String label;
  final String valor;
  final IconData icono;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Column(children: [
          Icon(icono, size: 20),
          Text(valor, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
          Text(label, style: const TextStyle(fontSize: 11)),
        ]),
      ),
    ),
  );
}