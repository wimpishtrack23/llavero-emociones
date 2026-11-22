import 'modelos.dart';

List<Evento> emociones(List<Evento> l) => l.where((e) => e.tipo.esEmocion).toList();

bool mismoDia(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

List<Evento> deHoy(List<Evento> l) {
  final n = DateTime.now();
  return l.where((e) => mismoDia(e.ts, n)).toList();
}

Map<Tipo, int> conteo(List<Evento> l) {
  final m = {for (final t in Tipo.values) t: 0};
  for (final e in l) {
    m[e.tipo] = m[e.tipo]! + 1;
  }
  return m;
}

/// Para cada hora 0..23: [bien, regular, disgusto]
List<List<int>> porHora(List<Evento> l) {
  final r = List.generate(24, (_) => [0, 0, 0]);
  for (final e in emociones(l)) {
    r[e.ts.hour][e.tipo.index]++;
  }
  return r;
}

/// Promedio (1 a 3) de cada día del mes
Map<int, double> promedioPorDia(List<Evento> l) {
  final s = <int, List<int>>{};
  for (final e in emociones(l)) {
    s.putIfAbsent(e.ts.day, () => []).add(e.tipo.puntaje);
  }
  return s.map((d, v) => MapEntry(d, v.reduce((a, b) => a + b) / v.length));
}

/// Promedio (1 a 3) de cada hora del día, con todos los registros del mes
List<double?> promedioPorHora(List<Evento> l) {
  final s = List.generate(24, (_) => <int>[]);
  for (final e in emociones(l)) {
    s[e.ts.hour].add(e.tipo.puntaje);
  }
  return s.map((v) => v.isEmpty ? null : v.reduce((a, b) => a + b) / v.length).toList();
}
