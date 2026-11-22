import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

enum Tipo { bien, regular, disgusto, alerta, movimiento }

extension TipoX on Tipo {
  String get nombre {
    switch (this) {
      case Tipo.bien:
        return 'Bien';
      case Tipo.regular:
        return 'Más o menos';
      case Tipo.disgusto:
        return 'Disgusto';
      case Tipo.alerta:
        return 'ALERTA';
      case Tipo.movimiento:
        return 'Movimiento';
    }
  }

  Color get color {
    switch (this) {
      case Tipo.bien:
        return const Color(0xFF2FA66A);
      case Tipo.regular:
        return const Color(0xFFF2B705);
      case Tipo.disgusto:
        return const Color(0xFFE0483E);
      case Tipo.alerta:
        return const Color(0xFF9B1C1C);
      case Tipo.movimiento:
        return const Color(0xFF1F6FEB);
    }
  }

  Color get texto => this == Tipo.regular ? const Color(0xFF3A2A00) : Colors.white;

  IconData get icono {
    switch (this) {
      case Tipo.bien:
        return Icons.sentiment_satisfied_alt;
      case Tipo.regular:
        return Icons.sentiment_neutral;
      case Tipo.disgusto:
        return Icons.sentiment_very_dissatisfied;
      case Tipo.alerta:
        return Icons.warning_amber_rounded;
      case Tipo.movimiento:
        return Icons.directions_walk;
    }
  }

  bool get esEmocion => index <= 2;

  /// 3 = bien, 2 = más o menos, 1 = disgusto
  int get puntaje => this == Tipo.bien ? 3 : (this == Tipo.regular ? 2 : 1);

  /// Número que usa el llavero en /e?c=
  int get codigo => index + 1;
}

class Evento {
  Evento({required this.tipo, required this.ts, this.lat, this.lon, this.origen = 'app'});

  final Tipo tipo;
  final DateTime ts;
  final double? lat;
  final double? lon;
  final String origen;

  factory Evento.fromDoc(QueryDocumentSnapshot<Map<String, dynamic>> d) {
    final m = d.data();
    return Evento(
      tipo: Tipo.values.firstWhere((t) => t.name == m['tipo'], orElse: () => Tipo.movimiento),
      ts: (m['ts'] as Timestamp).toDate(),
      lat: (m['lat'] as num?)?.toDouble(),
      lon: (m['lon'] as num?)?.toDouble(),
      origen: (m['origen'] as String?) ?? 'app',
    );
  }
}
