import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import 'modelos.dart';

const _sinTitulos = AxisTitles(sideTitles: SideTitles(showTitles: false));

class Seccion extends StatelessWidget {
  const Seccion(this.titulo, this.child, {super.key});
  final String titulo;
  final Widget child;

  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.only(top: 12),
    child: Padding(
      padding: const EdgeInsets.all(14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(titulo, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        const SizedBox(height: 12),
        child,
      ]),
    ),
  );
}

class Leyenda extends StatelessWidget {
  const Leyenda({super.key});

  @override
  Widget build(BuildContext context) => Wrap(spacing: 14, children: [
    for (final t in [Tipo.bien, Tipo.regular, Tipo.disgusto])
      Row(mainAxisSize: MainAxisSize.min, children: [
        CircleAvatar(radius: 6, backgroundColor: t.color),
        const SizedBox(width: 4),
        Text(t.nombre, style: const TextStyle(fontSize: 12)),
      ]),
  ]);
}

Widget _txt(String s) => Text(s, style: const TextStyle(fontSize: 10));

/// Barras apiladas: cuántas emociones de cada tipo hubo en cada hora.
class GraficaHorasApilada extends StatelessWidget {
  const GraficaHorasApilada(this.datos, {super.key});
  final List<List<int>> datos; // 24 x [bien, regular, disgusto]

  static const double _alto = 170; // alto de la zona de barras

  int _total(int h) => datos[h][0] + datos[h][1] + datos[h][2];

  Widget _barra(int h, int maxTot, bool mejor) {
    final t = _total(h);
    if (t == 0) {
      return Container(
        height: 4,
        decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(2)),
      );
    }
    final altoBarra = (_alto - 20) * t / maxTot;
    final partes = <Widget>[
      if (datos[h][2] > 0) Expanded(flex: datos[h][2], child: Container(color: Tipo.disgusto.color)),
      if (datos[h][1] > 0) Expanded(flex: datos[h][1], child: Container(color: Tipo.regular.color)),
      if (datos[h][0] > 0) Expanded(flex: datos[h][0], child: Container(color: Tipo.bien.color)),
    ];
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Text('$t', style: TextStyle(fontSize: 11, fontWeight: mejor ? FontWeight.bold : FontWeight.normal)),
      const SizedBox(height: 2),
      SizedBox(
        height: altoBarra < 8 ? 8 : altoBarra,
        width: double.infinity,
        child: ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
          child: Column(children: partes),
        ),
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    var maxTot = 0;
    var mejor = 0;
    var primera = -1;
    var ultima = -1;
    for (var h = 0; h < 24; h++) {
      final t = _total(h);
      if (t > 0) {
        if (primera < 0) primera = h;
        ultima = h;
      }
      if (t > maxTot) {
        maxTot = t;
        mejor = h;
      }
    }
    if (maxTot == 0) {
      return const Padding(
        padding: EdgeInsets.all(16),
        child: Center(child: Text('Todavía no hay registros')),
      );
    }

    // Solo mostramos las horas con actividad (y un poco de margen), no las 24.
    var ini = (primera - 1).clamp(0, 23).toInt();
    var fin = (ultima + 1).clamp(0, 23).toInt();
    while (fin - ini < 7) {
      if (ini > 0) ini--;
      if (fin - ini < 7 && fin < 23) fin++;
    }
    final saltar = (fin - ini) > 12;

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(
        'Hora con más registros: ${mejor}h ($maxTot)',
        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
      ),
      const SizedBox(height: 8),
      Container(
        height: _alto + 22,
        padding: const EdgeInsets.only(top: 4),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: Colors.grey.shade400)),
        ),
        child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          for (var h = ini; h <= fin; h++)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                  Expanded(child: Align(alignment: Alignment.bottomCenter, child: _barra(h, maxTot, h == mejor))),
                  const SizedBox(height: 4),
                  SizedBox(
                    height: 14,
                    child: Text(
                      (saltar && (h - ini) % 2 == 1) ? '' : '${h}h',
                      style: TextStyle(fontSize: 10, fontWeight: h == mejor ? FontWeight.bold : FontWeight.normal),
                    ),
                  ),
                ]),
              ),
            ),
        ]),
      ),
      const SizedBox(height: 10),
      const Center(child: Leyenda()),
    ]);
  }
}

class GraficaPastel extends StatelessWidget {
  const GraficaPastel(this.c, {super.key});
  final Map<Tipo, int> c;

  @override
  Widget build(BuildContext context) => Column(children: [
    SizedBox(
      height: 180,
      child: PieChart(PieChartData(
        sectionsSpace: 2,
        centerSpaceRadius: 34,
        sections: [
          for (final t in [Tipo.bien, Tipo.regular, Tipo.disgusto])
            if (c[t]! > 0)
              PieChartSectionData(
                value: c[t]!.toDouble(),
                color: t.color,
                radius: 56,
                title: '${c[t]}',
                titleStyle: TextStyle(color: t.texto, fontWeight: FontWeight.bold, fontSize: 16),
              ),
        ],
      )),
    ),
    const SizedBox(height: 8),
    const Leyenda(),
  ]);
}

/// Línea: promedio de cada día del mes (3 = bien, 1 = disgusto).
class GraficaPromedioDias extends StatelessWidget {
  const GraficaPromedioDias(this.datos, this.dias, {super.key});
  final Map<int, double> datos;
  final int dias;

  @override
  Widget build(BuildContext context) {
    final spots = (datos.entries.toList()..sort((a, b) => a.key.compareTo(b.key)))
        .map((e) => FlSpot(e.key.toDouble(), e.value))
        .toList();
    return SizedBox(
      height: 200,
      child: LineChart(LineChartData(
        minX: 1,
        maxX: dias.toDouble(),
        minY: 1,
        maxY: 3,
        borderData: FlBorderData(show: false),
        lineBarsData: [
          LineChartBarData(
            spots: spots,
            isCurved: true,
            color: Colors.indigo,
            barWidth: 3,
            dotData: const FlDotData(show: true),
            belowBarData: BarAreaData(show: true, color: Colors.indigo.withAlpha(30)),
          ),
        ],
        titlesData: FlTitlesData(
          topTitles: _sinTitulos,
          rightTitles: _sinTitulos,
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 52,
              interval: 1,
              getTitlesWidget: (v, m) => _txt(v == 3 ? 'Bien' : (v == 2 ? 'Regular' : 'Disgusto')),
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              interval: 5,
              getTitlesWidget: (v, m) => _txt('${v.toInt()}'),
            ),
          ),
        ),
      )),
    );
  }
}

/// Barras: promedio de cada hora del día usando todo el mes.
class GraficaPromedioHoras extends StatelessWidget {
  const GraficaPromedioHoras(this.datos, {super.key});
  final List<double?> datos;

  Color _color(double v) => v >= 2.5 ? Tipo.bien.color : (v >= 1.75 ? Tipo.regular.color : Tipo.disgusto.color);

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 200,
    child: BarChart(BarChartData(
      minY: 0,
      maxY: 3,
      borderData: FlBorderData(show: false),
      barGroups: [
        for (var h = 0; h < 24; h++)
          BarChartGroupData(x: h, barRods: [
            BarChartRodData(
              toY: datos[h] ?? 0,
              width: 7,
              color: datos[h] == null ? Colors.transparent : _color(datos[h]!),
              borderRadius: BorderRadius.zero,
            ),
          ]),
      ],
      titlesData: FlTitlesData(
        topTitles: _sinTitulos,
        rightTitles: _sinTitulos,
        leftTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            reservedSize: 24,
            interval: 1,
            getTitlesWidget: (v, m) => _txt(v.toInt().toString()),
          ),
        ),
        bottomTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            interval: 3,
            getTitlesWidget: (v, m) => _txt('${v.toInt()}h'),
          ),
        ),
      ),
    )),
  );
}

// ---------------------------------------------------------------------------
// Gráficas simples (sin ejes ni cuadrículas) para entender el mes de un vistazo
// ---------------------------------------------------------------------------

Color _colorDePromedio(double v) =>
    v >= 2.5 ? Tipo.bien.color : (v >= 1.75 ? Tipo.regular.color : Tipo.disgusto.color);

Widget _nota(String t) => Padding(
  padding: const EdgeInsets.only(bottom: 10),
  child: Text(t, style: TextStyle(fontSize: 12, color: Colors.grey.shade700)),
);

/// Una barra por día. Más alta y más verde = mejor día. Gris = no hubo registros.
class GraficaDias extends StatelessWidget {
  const GraficaDias(this.datos, this.dias, {super.key});
  final Map<int, double> datos; // día -> promedio (1 a 3)
  final int dias;

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _nota('Cada barra es un día. Más alta y más verde significa que te sentiste mejor.'),
      const Leyenda(),
      const SizedBox(height: 10),
      SizedBox(
        height: 140,
        child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          for (var d = 1; d <= dias; d++)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 1),
                child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                  Container(
                    height: datos[d] == null ? 3 : 30 + (datos[d]! - 1) / 2 * 80,
                    decoration: BoxDecoration(
                      color: datos[d] == null ? Colors.grey.shade300 : _colorDePromedio(datos[d]!),
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(3)),
                    ),
                  ),
                  const SizedBox(height: 4),
                  SizedBox(
                    height: 14,
                    child: Text(
                      (d == 1 || d % 5 == 0) ? '$d' : '',
                      softWrap: false,
                      overflow: TextOverflow.visible,
                      style: const TextStyle(fontSize: 10),
                    ),
                  ),
                ]),
              ),
            ),
        ]),
      ),
      const Padding(
        padding: EdgeInsets.only(top: 4),
        child: Text('Día del mes', style: TextStyle(fontSize: 11)),
      ),
    ]);
  }
}

/// Reparte el día en 4 momentos y muestra cuántas emociones hubo de cada tipo.
class GraficaMomentosDia extends StatelessWidget {
  const GraficaMomentosDia(this.eventos, {super.key});
  final List<Evento> eventos;

  static const _bloques = [
    ('Madrugada', '0 a 6 h', 0, 6),
    ('Mañana', '6 a 12 h', 6, 12),
    ('Tarde', '12 a 18 h', 12, 18),
    ('Noche', '18 a 24 h', 18, 24),
  ];

  @override
  Widget build(BuildContext context) {
    final emo = eventos.where((e) => e.tipo.esEmocion).toList();
    final filas = <Widget>[];
    String? mejor;
    String? peor;
    double mejorP = -1;
    double peorP = 99;

    for (final b in _bloques) {
      final delBloque = emo.where((e) => e.ts.hour >= b.$3 && e.ts.hour < b.$4).toList();
      final n = {
        for (final t in [Tipo.bien, Tipo.regular, Tipo.disgusto])
          t: delBloque.where((e) => e.tipo == t).length,
      };
      final total = delBloque.length;
      if (total > 0) {
        final p = delBloque.map((e) => e.tipo.puntaje).reduce((a, b) => a + b) / total;
        if (p > mejorP) {
          mejorP = p;
          mejor = b.$1;
        }
        if (p < peorP) {
          peorP = p;
          peor = b.$1;
        }
      }
      filas.add(Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(children: [
          SizedBox(
            width: 84,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(b.$1, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
              Text(b.$2, style: const TextStyle(fontSize: 11)),
            ]),
          ),
          Expanded(
            child: total == 0
                ? Container(
              height: 28,
              alignment: Alignment.centerLeft,
              padding: const EdgeInsets.only(left: 8),
              decoration: BoxDecoration(
                color: Colors.grey.shade200,
                borderRadius: BorderRadius.circular(6),
              ),
              child: const Text('Sin registros', style: TextStyle(fontSize: 11)),
            )
                : ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: SizedBox(
                height: 28,
                child: Row(children: [
                  for (final t in [Tipo.bien, Tipo.regular, Tipo.disgusto])
                    if (n[t]! > 0)
                      Expanded(
                        flex: n[t]!,
                        child: Container(
                          color: t.color,
                          alignment: Alignment.center,
                          child: Text('${n[t]}',
                              style: TextStyle(color: t.texto, fontWeight: FontWeight.bold)),
                        ),
                      ),
                ]),
              ),
            ),
          ),
        ]),
      ));
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _nota('Cada barra junta todas las emociones del mes en ese momento del día. '
          'El número es cuántas veces ocurrió.'),
      const Leyenda(),
      const SizedBox(height: 6),
      ...filas,
      if (mejor != null && peor != null && mejor != peor) ...[
        const SizedBox(height: 10),
        Text('Mejor momento: $mejor · Más difícil: $peor',
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
      ],
    ]);
  }
}