import 'dart:async';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'modelos.dart';
import 'serial.dart';

class Aviso {
  Aviso(this.texto, {this.esAlerta = false, this.lat, this.lon});
  final String texto;
  final bool esAlerta;
  final double? lat;
  final double? lon;
}

/// Un solo controlador para toda la app (suficiente para un proyecto escolar).
final ctrl = Controlador();

class Controlador extends ChangeNotifier {
  CollectionReference<Map<String, dynamic>> get _col =>
      FirebaseFirestore.instance.collection('eventos');

  // ---- Ajustes ----
  String contacto = ''; // número del contacto de emergencia
  int intervaloSeg = 1800; // 30 s para la presentación, 86400 (1 día) para uso real

  // ---- Estado ----
  bool reposo = false;
  bool autoConectar = true;
  bool conectado = false;
  String estadoBt = 'Empareja el llavero en Ajustes > Bluetooth y elígelo aquí';
  String? ultimaDireccion; // llavero elegido por el usuario
  String? ultimoNombre;
  List<Map<String, String>> emparejados = [];
  bool alertaActiva = false;
  bool pideEmocion = false;
  List<Evento> eventos = [];

  /// Ultimas lineas que mando el llavero (para ver en Ajustes si llegan datos).
  final List<String> bitacora = [];

  void _log(String t) {
    final h = DateTime.now();
    String d(int n) => n.toString().padLeft(2, '0');
    bitacora.insert(0, '${d(h.hour)}:${d(h.minute)}:${d(h.second)}  $t');
    if (bitacora.length > 12) bitacora.removeLast();
  }

  DateTime _ultimoRegistro = DateTime.now();
  final _avisos = StreamController<Aviso>.broadcast();
  Stream<Aviso> get avisos => _avisos.stream;

  // Bluetooth clásico (SPP) con código nativo en MainActivity.kt
  static const _canal = MethodChannel('llavero/bt');
  static const _canalEventos = EventChannel('llavero/bt_eventos');

  Timer? _timerBt;
  Timer? _timerRecordatorio;
  StreamSubscription? _subEventos;
  StreamSubscription? _subBt;
  StreamSubscription? _subReposo;
  bool _ocupado = false;

  Future<void> iniciar() async {
    final p = await SharedPreferences.getInstance();
    reposo = p.getBool('reposo') ?? false;
    autoConectar = p.getBool('autoConectar') ?? true;
    contacto = p.getString('contacto') ?? '';
    ultimaDireccion = p.getString('btDireccion');
    ultimoNombre = p.getString('btNombre');
    if (ultimaDireccion != null) estadoBt = 'Buscando tu llavero...';
    intervaloSeg = p.getInt('intervalo') ?? intervaloSeg;

    final ahora = DateTime.now();
    _subEventos = _col
        .where('ts', isGreaterThanOrEqualTo: Timestamp.fromDate(DateTime(ahora.year, ahora.month, 1)))
        .orderBy('ts', descending: true)
        .snapshots()
        .listen((s) {
      eventos = s.docs.map(Evento.fromDoc).toList();
      _avisarAlertasSos(s);
      notifyListeners();
    });

    _subReposo = FirebaseFirestore.instance.doc('config/reposo').snapshots().listen((d) async {
      final v = d.data()?['activo'];
      if (v is bool && v != reposo) {
        reposo = v;
        (await SharedPreferences.getInstance()).setBool('reposo', v);
        notifyListeners();
      }
    }, onError: (_) {});

    if (!kIsWeb) {
      // En el celular: Bluetooth clásico con código nativo. En web se conecta con el botón.
      _subBt = _canalEventos.receiveBroadcastStream().listen(_llegoDelLlavero, onError: (_) {});
      _timerBt = Timer.periodic(const Duration(seconds: 6), (_) => _reconectar());
      _iniciarServicio(); // pide permisos, arranca el servicio en segundo plano y luego reconecta
    }
    _timerRecordatorio = Timer.periodic(const Duration(seconds: 1), (_) => _revisarRecordatorio());
  }

  /// Pide permisos (Bluetooth y notificaciones) y arranca el servicio en primer plano
  /// que mantiene la app viva para que la alarma suene aunque no estés en ella.
  Future<void> _iniciarServicio() async {
    _ocupado = true;
    try {
      await _canal.invokeMethod<bool>('permiso');
      await _canal.invokeMethod<bool>('permisoNotif');
      await _canal.invokeMethod('servicio', {'activo': true});
    } catch (e) {
      debugPrint('Servicio: $e');
    } finally {
      _ocupado = false;
    }
    _reconectar();
  }

  /// Hace sonar la alarma (notificación de pantalla completa) aunque la app esté en segundo plano.
  Future<void> _alarma(String titulo, String texto) async {
    if (kIsWeb) return;
    try {
      await _canal.invokeMethod('alarma', {'titulo': titulo, 'texto': texto});
    } catch (e) {
      debugPrint('Alarma: $e');
    }
  }

  Future<void> _alarmaOff() async {
    if (kIsWeb) return;
    try {
      await _canal.invokeMethod('alarmaOff');
    } catch (_) {}
  }

  /// Alertas que manda la app sos_alertas (origen "sos_alertas"): muestra el aviso con la ubicación.
  final _alertasSosVistas = <String>{};

  void _avisarAlertasSos(QuerySnapshot<Map<String, dynamic>> s) {
    for (final c in s.docChanges) {
      if (c.type != DocumentChangeType.added) continue;
      final d = c.doc.data();
      if (d == null || d['tipo'] != 'alerta' || d['origen'] != 'sos_alertas') continue;
      if (!_alertasSosVistas.add(c.doc.id)) continue;
      final ts = (d['ts'] as Timestamp?)?.toDate();
      if (ts == null || DateTime.now().difference(ts).inMinutes.abs() >= 5) continue; // solo alertas recientes
      HapticFeedback.vibrate();
      final simulacro = d['simulacro'] == true;
      _alarma(
        simulacro ? 'SOS (simulacro)' : '¡SOS!',
        simulacro ? 'Se envió una alerta de simulacro' : 'Se envió una alerta. Abre la app para ver la ubicación.',
      );
      _avisos.add(Aviso(
        simulacro ? 'SOS (simulacro): se envió una alerta' : '¡SOS! Se envió una alerta',
        esAlerta: true,
        lat: (d['lat'] as num?)?.toDouble(),
        lon: (d['lon'] as num?)?.toDouble(),
      ));
    }
  }

  @override
  void dispose() {
    _timerBt?.cancel();
    _subBt?.cancel();
    _timerRecordatorio?.cancel();
    _subEventos?.cancel();
    _subReposo?.cancel();
    super.dispose();
  }

  // ---------- Ajustes ----------
  Future<void> guardarContacto(String v) async {
    contacto = v.replaceAll(RegExp(r'[^0-9]'), '');
    (await SharedPreferences.getInstance()).setString('contacto', contacto);
    notifyListeners();
  }

  Future<void> guardarIntervalo(int seg) async {
    intervaloSeg = seg;
    _ultimoRegistro = DateTime.now();
    pideEmocion = false;
    (await SharedPreferences.getInstance()).setInt('intervalo', seg);
    notifyListeners();
  }

  Future<void> setReposo(bool v) async {
    reposo = v;
    notifyListeners();
    (await SharedPreferences.getInstance()).setBool('reposo', v);
    FirebaseFirestore.instance.doc('config/reposo').set({'activo': v}).catchError((_) {});
  }

  Future<void> setAutoConectar(bool v) async {
    autoConectar = v;
    notifyListeners();
    (await SharedPreferences.getInstance()).setBool('autoConectar', v);
    if (!v) await desconectar();
  }

  // ---------- Firestore ----------
  // OJO: no usamos "await" en add(): sin internet la escritura se guarda local
  // y se sincroniza después, pero el Future solo termina cuando hay servidor.
  void agregar(Tipo t, {double? lat, double? lon, String origen = 'app', DateTime? ts}) {
    _col.add({
      'tipo': t.name,
      'ts': Timestamp.fromDate(ts ?? DateTime.now()),
      'origen': origen,
      if (lat != null) 'lat': lat,
      if (lon != null) 'lon': lon,
    }).then((_) {}, onError: (e) => debugPrint('Firestore: $e'));
  }

  // ---------- Emociones ----------
  void registrarEmocion(Tipo t, {String origen = 'app', DateTime? ts}) {
    agregar(t, origen: origen, ts: ts);
    _ultimoRegistro = DateTime.now();
    pideEmocion = false;
    alertaActiva = false; // en el llavero, anotar una emoción cancela la alerta
    _alarmaOff();
    notifyListeners();
  }

  void emocionDesdeApp(Tipo t) {
    registrarEmocion(t);
    comando(t.codigo); // prende la luz del llavero si está conectado
  }

  void _revisarRecordatorio() {
    final vencido = DateTime.now().difference(_ultimoRegistro).inSeconds >= intervaloSeg;
    if (vencido && !pideEmocion) {
      pideEmocion = true;
      HapticFeedback.heavyImpact();
      notifyListeners();
    }
  }

  // ---------- Alerta ----------
  Future<void> alertaDesdeApp() async {
    if (alertaActiva) return;
    comando(4);
    await procesarAlerta('app');
  }

  Future<void> procesarAlerta(String origen) async {
    if (alertaActiva && origen == 'llavero') return;
    alertaActiva = true;
    notifyListeners();
    HapticFeedback.vibrate();
    if (origen == 'llavero') {
      _alarma('¡ALERTA MÁXIMA!', 'El llavero mandó una alerta. Abre la app para ver la ubicación.');
    }
    final pos = await _ubicacion();
    agregar(Tipo.alerta, lat: pos?.latitude, lon: pos?.longitude, origen: origen);
    _avisos.add(Aviso('¡ALERTA MÁXIMA!', esAlerta: true, lat: pos?.latitude, lon: pos?.longitude));
  }

  void cancelarAlerta() {
    alertaActiva = false;
    comando(9);
    _alarmaOff();
    notifyListeners();
  }

  Future<Position?> _ubicacion() async {
    try {
      var permiso = await Geolocator.checkPermission();
      if (permiso == LocationPermission.denied) {
        permiso = await Geolocator.requestPermission();
      }
      if (permiso == LocationPermission.denied || permiso == LocationPermission.deniedForever) {
        return null;
      }
      return await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 10),
        ),
      );
    } catch (_) {
      try {
        return await Geolocator.getLastKnownPosition();
      } catch (_) {
        return null;
      }
    }
  }

  // ---------- Comunicación con el llavero (ESP32) por Bluetooth clásico ----------
  void _estado(String t, {bool? con}) {
    estadoBt = t;
    if (con != null) conectado = con;
    notifyListeners();
  }

  /// Pide permiso y revisa que el Bluetooth esté encendido.
  Future<bool> _preparar() async {
    try {
      final permiso = await _canal.invokeMethod<bool>('permiso') ?? false;
      if (!permiso) {
        _estado('Faltan permisos: activa "Dispositivos cercanos" para la app');
        return false;
      }
      final encendido = await _canal.invokeMethod<bool>('encendido') ?? false;
      if (!encendido) {
        _estado('Bluetooth apagado: enciéndelo');
        return false;
      }
      return true;
    } catch (e) {
      debugPrint('BT preparar: $e');
      _estado('Error de Bluetooth: $e');
      return false;
    }
  }

  /// Lista los dispositivos ya emparejados en los Ajustes del celular.
  Future<void> cargarEmparejados() async {
    if (!await _preparar()) return;
    try {
      final lista = await _canal.invokeMethod<List<dynamic>>('emparejados') ?? [];
      emparejados = [
        for (final e in lista)
          {
            'nombre': ((e as Map)['nombre'] ?? '').toString(),
            'direccion': (e['direccion'] ?? '').toString(),
          }
      ];
      if (emparejados.isEmpty) {
        _estado('No hay dispositivos emparejados: empareja "Llavero" en Ajustes > Bluetooth');
      } else if (!conectado) {
        _estado('Toca tu llavero en la lista');
      }
      notifyListeners();
    } catch (e) {
      _estado('Error al leer emparejados: $e');
    }
  }

  Future<void> abrirAjustesBt() async {
    try {
      await _canal.invokeMethod('ajustes');
    } catch (_) {}
  }

  /// El usuario tocó un dispositivo de la lista (o es la reconexión automática).
  Future<void> conectarA(String direccion, String nombre) async {
    if (conectado || _ocupado) return;
    _ocupado = true;
    try {
      if (!await _preparar()) return;
      _estado('Conectando con $nombre...');
      await _canal.invokeMethod('conectar', {'direccion': direccion});
      ultimaDireccion = direccion;
      ultimoNombre = nombre;
      final p = await SharedPreferences.getInstance();
      p.setString('btDireccion', direccion);
      p.setString('btNombre', nombre);
      _estado('Llavero conectado', con: true);
      await _enviar('R'); // "app lista": el llavero manda lo que pasó mientras no estábamos
    } on PlatformException catch (e) {
      debugPrint('BT conectar: $e');
      _estado('No se pudo conectar: ${e.message ?? e.code} (¿está encendido y cerca?)');
    } catch (e) {
      _estado('Error al conectar: $e');
    } finally {
      _ocupado = false;
    }
  }

  /// Se reconecta sola al llavero elegido (cada 6 s mientras no haya conexión).
  Future<void> _reconectar() async {
    if (!autoConectar) return;
    if (conectado || _ocupado) return;
    final d = ultimaDireccion;
    if (d == null) return;
    await conectarA(d, ultimoNombre ?? 'llavero');
  }

  /// SOLO WEB: abre la lista de puertos del navegador (Chrome/Edge) y conecta
  /// con el puerto COM Bluetooth del llavero que crea Windows al emparejarlo.
  Future<void> conectarWeb() async {
    if (conectado || _ocupado) return;
    _ocupado = true;
    try {
      _estado('Elige el puerto del llavero en la ventana del navegador...');
      await serialWeb.conectar(
        alLinea: _llegoDelLlavero,
        alCerrar: () => _llegoDelLlavero('#DESCONECTADO'),
      );
      _estado('Llavero conectado', con: true);
      await _enviar('R'); // "app lista"
    } catch (e) {
      debugPrint('Web Serial: $e');
      _estado('No se pudo conectar: $e');
    } finally {
      _ocupado = false;
    }
  }

  Future<void> desconectar() async {
    try {
      if (kIsWeb) {
        await serialWeb.cerrar();
      } else {
        await _canal.invokeMethod('desconectar');
      }
    } catch (_) {}
    _estado('Llavero desconectado', con: false);
  }

  Future<void> olvidarLlavero() async {
    await desconectar();
    ultimaDireccion = null;
    ultimoNombre = null;
    final p = await SharedPreferences.getInstance();
    p.remove('btDireccion');
    p.remove('btNombre');
    _estado('Elige tu llavero en la lista', con: false);
  }

  Future<bool> _enviar(String t) async {
    if (kIsWeb) return serialWeb.enviar('$t\n');
    try {
      return await _canal.invokeMethod<bool>('enviar', {'texto': '$t\n'}) ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Líneas que manda el llavero: "E1,seg" "E2,seg" "E3,seg" "A,seg" "M,seg"
  void _llegoDelLlavero(dynamic v) {
    final l = v.toString().trim();
    if (l == '#DESCONECTADO') {
      _log('(llavero desconectado)');
      _estado('Llavero desconectado, buscando...', con: false);
      return;
    }
    // Acepta basura al inicio/fin de la línea (espacios, caracteres raros).
    final m = RegExp(r'^\W*(E[123]|A|M)(?:\s*,\s*(\d+))?\W*$').firstMatch(l);
    if (m == null) {
      _log('texto: $l'); // mensajes de depuración del ESP32
      notifyListeners();
      return;
    }
    final hace = int.tryParse(m.group(2) ?? '') ?? 0;
    final Tipo t = switch (m.group(1)) {
      'E1' => Tipo.bien,
      'E2' => Tipo.regular,
      'E3' => Tipo.disgusto,
      'A' => Tipo.alerta,
      _ => Tipo.movimiento,
    };
    _log('$l  →  ${t.nombre}');
    _alLlegar(t, DateTime.now().subtract(Duration(seconds: hace)));
    notifyListeners();
  }

  void _alLlegar(Tipo t, DateTime cuando) {
    if (t.esEmocion) {
      registrarEmocion(t, origen: 'llavero', ts: cuando);
    } else if (t == Tipo.alerta) {
      procesarAlerta('llavero');
    } else if (t == Tipo.movimiento && reposo) {
      agregar(Tipo.movimiento, origen: 'llavero', ts: cuando);
      HapticFeedback.heavyImpact();
      _avisos.add(Aviso('Movimiento detectado por el llavero'));
    }
  }

  /// Manda una orden al llavero: 1-3 luz de emoción, 4 alerta, 9 cancelar.
  Future<bool> comando(int c) async {
    if (!conectado) return false;
    return _enviar('$c');
  }

  // ---------- Mensaje a una persona ----------
  String get _numero => contacto.length == 10 ? '52$contacto' : contacto; // México por defecto

  String mensajeAyuda(double? lat, double? lon) => lat == null
      ? '¡AYUDA! Necesito ayuda urgente. (No pude obtener mi ubicación.)'
      : '¡AYUDA! Necesito ayuda urgente. Mi ubicación: https://www.google.com/maps?q=$lat,$lon';

  Future<bool> enviarWhatsApp(String msg) => launchUrl(
    Uri.parse('https://wa.me/$_numero?text=${Uri.encodeComponent(msg)}'),
    mode: LaunchMode.externalApplication,
  );

  Future<bool> enviarSms(String msg) =>
      launchUrl(Uri.parse('sms:$_numero?body=${Uri.encodeComponent(msg)}'));

  // ---------- Datos de ejemplo (para la presentación) ----------
  void cargarEjemplo() {
    final r = Random(7);
    final hoy = DateTime.now();
    for (var dia = 1; dia <= hoy.day; dia++) {
      final n = 4 + r.nextInt(5);
      for (var i = 0; i < n; i++) {
        final hora = 7 + r.nextInt(15);
        if (dia == hoy.day && hora > hoy.hour) continue;
        final x = r.nextDouble();
        final pDisgusto = hora >= 18 ? 0.35 : 0.12; // más disgusto por la noche
        final t = x < pDisgusto ? Tipo.disgusto : (x < pDisgusto + 0.3 ? Tipo.regular : Tipo.bien);
        agregar(t, origen: 'ejemplo', ts: DateTime(hoy.year, hoy.month, dia, hora, r.nextInt(60)));
      }
      if (r.nextDouble() < 0.15) {
        agregar(Tipo.alerta,
            lat: 24.0277, lon: -104.6532, origen: 'ejemplo', ts: DateTime(hoy.year, hoy.month, dia, 12, 30));
      }
      if (r.nextDouble() < 0.3) {
        agregar(Tipo.movimiento, origen: 'ejemplo', ts: DateTime(hoy.year, hoy.month, dia, 3, 15));
      }
    }
  }

  Future<void> borrarTodo() async {
    final s = await _col.get(const GetOptions(source: Source.cache));
    final b = FirebaseFirestore.instance.batch();
    for (final d in s.docs) {
      b.delete(d.reference);
    }
    b.commit(); // sin await (ver nota de agregar)
  }
}