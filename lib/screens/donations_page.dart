import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_stripe/flutter_stripe.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import '../auth/login_page.dart';
import '../data/donations_api.dart';
import '../ui/componentes.dart';
import '../ui/tema.dart';

class DonationsPage extends StatefulWidget {
  const DonationsPage({super.key, this.api, this.stripeKey});

  // Solo para pruebas: por defecto usa Supabase y la clave de --dart-define.
  final DonationsApi? api;
  final String? stripeKey;

  @override
  State<DonationsPage> createState() => _DonationsPageState();
}

class _DonationsPageState extends State<DonationsPage> {
  late String _stripeKey =
      widget.stripeKey ??
      const String.fromEnvironment('STRIPE_PUBLISHABLE_KEY');
  late final DonationsApi _api =
      widget.api ?? DonationsApi(Supabase.instance.client);
  final _custom = TextEditingController();
  int? _selected = 200;
  bool _receipt = false;
  bool _busy = false;
  String? _notice;
  late Future<List<DonationRecord>> _history;

  bool get _requiereSesion =>
      widget.api == null && Supabase.instance.client.auth.currentSession == null;

  @override
  void initState() {
    super.initState();
    _history = _requiereSesion ? Future.value(const []) : _api.history();
    if (!_requiereSesion && _stripeKey.isEmpty) {
      _loadStripeKey();
    }
  }

  Future<void> _abrirLogin() async {
    final entro = await Navigator.of(
      context,
    ).push<bool>(MaterialPageRoute<bool>(builder: (_) => const LoginPage()));
    if (!mounted) return;
    if (entro == true || !_requiereSesion) {
      setState(() {
        _notice = null;
        _history = _api.history();
      });
      if (_stripeKey.isEmpty) {
        _loadStripeKey();
      }
    }
  }

  Future<void> _loadStripeKey() async {
    try {
      final key = await _api.publishableKey();
      if (mounted && key != null && key.startsWith('pk_test_')) {
        setState(() => _stripeKey = key);
      }
    } catch (_) {
      // Se mantiene el aviso de configuración pendiente si no está disponible.
    }
  }

  @override
  void dispose() {
    _custom.dispose();
    super.dispose();
  }

  void _refresh() => setState(
    () => _history = _requiereSesion ? Future.value(const []) : _api.history(),
  );

  Future<void> _donate() async {
    if (_busy) return;
    final amount = _selected ?? int.tryParse(_custom.text);
    if (amount == null || amount < 20 || amount > 10000) {
      setState(() => _notice = r'Elige un monto entre $20 y $10,000 MXN.');
      return;
    }
    if (!_stripeKey.startsWith('pk_test_')) {
      setState(() => _notice = 'Donativos de prueba no configurados todavía.');
      return;
    }
    setState(() {
      _busy = true;
      _notice = null;
    });
    final attemptId = const Uuid().v4();
    try {
      Stripe.publishableKey = _stripeKey;
      Stripe.urlScheme = 'jcvstripe';
      await Stripe.instance.applySettings();
      if (!mounted) return;
      final clientSecret = await _api.createIntent(
        attemptId: attemptId,
        amountMxn: amount,
        sendReceipt: _receipt,
      );
      if (!mounted) return;
      await Stripe.instance.initPaymentSheet(
        paymentSheetParameters: SetupPaymentSheetParameters(
          merchantDisplayName: 'Jalisco Cómo Vamos',
          paymentIntentClientSecret: clientSecret,
          returnURL: 'jcvstripe://redirect',
          googlePay: const PaymentSheetGooglePay(
            merchantCountryCode: 'MX',
            currencyCode: 'MXN',
            testEnv: true,
          ),
        ),
      );
      if (!mounted) return;
      await Stripe.instance.presentPaymentSheet();
      if (!mounted) return;
      var status = await _api.status(attemptId);
      for (var i = 0; i < 3 && status != 'succeeded'; i++) {
        await Future<void>.delayed(const Duration(seconds: 2));
        status = await _api.status(attemptId);
      }
      if (!mounted) return;
      setState(
        () => _notice = status == 'succeeded'
            ? 'Donativo confirmado. ¡Gracias por apoyar!'
            : 'Pago enviado. La confirmación está pendiente; consulta el estado en tu historial.',
      );
    } on StripeException {
      if (mounted) {
        setState(
          () => _notice =
              'El pago se canceló o no se completó. Revisa el historial antes de volver a intentar.',
        );
      }
    } on FunctionException catch (error) {
      if (mounted) {
        setState(
          () => _notice = error.status == 401
              ? 'Tu sesión expiró. Vuelve a iniciar sesión para continuar.'
              : error.status == 503
              ? 'El servicio de donativos no está configurado o disponible en este momento.'
              : 'No se pudo preparar el donativo. Revisa el historial antes de intentar de nuevo.',
        );
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _notice =
              'No se pudo completar la operación. Revisa el historial antes de intentar de nuevo.',
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _history = _api.history();
        });
      }
    }
  }

  TipoAviso get _tipoAviso {
    final aviso = _notice ?? '';
    if (aviso.startsWith('Donativo confirmado')) return TipoAviso.exito;
    if (aviso.startsWith('Pago enviado')) return TipoAviso.info;
    return TipoAviso.error;
  }

  Widget _montoGrande() {
    final monto = _selected ?? int.tryParse(_custom.text);
    return AnimatedSwitcher(
      duration: Movimiento.corto,
      transitionBuilder: (hijo, animacion) => FadeTransition(
        opacity: animacion,
        child: SlideTransition(
          position: Tween(
            begin: const Offset(0, 0.15),
            end: Offset.zero,
          ).animate(animacion),
          child: hijo,
        ),
      ),
      child: Text(
        monto == null ? r'$—' : '\$${_miles(monto)}',
        key: ValueKey(monto),
        style: estiloNumero(56, color: Marca.azul),
      ),
    );
  }

  static String _miles(int n) => n.toString().replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (_) => ',',
  );

  Widget _historial() => FutureBuilder<List<DonationRecord>>(
    future: _history,
    builder: (context, snapshot) {
      if (!snapshot.hasData && !snapshot.hasError) {
        return const EsqueletoLista(lineas: 2);
      }
      if (snapshot.hasError) {
        return EstadoPantalla(
          icono: Icons.cloud_off_outlined,
          titulo: 'No se pudo cargar el historial',
          mensaje: 'Revisa tu conexión y vuelve a intentarlo.',
          accion: 'Reintentar',
          alPulsar: _refresh,
        );
      }
      final records = snapshot.data!;
      if (records.isEmpty) {
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: Espacio.m),
          child: Text(
            _requiereSesion
                ? 'Inicia sesión para consultar tus donativos.'
                : 'Todavía no hay donativos en esta cuenta.',
            style: estilo(15, color: Marca.secundario),
          ),
        );
      }
      return Column(
        children: [
          for (final (i, record) in records.indexed)
            Aparecer(
              orden: i,
              child: ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(switch (record.status) {
                  'succeeded' => Icons.check_circle_outline,
                  'failed' => Icons.error_outline,
                  'refunded' => Icons.undo,
                  _ => Icons.schedule,
                }, color: record.status == 'failed' ? Marca.error : Marca.azul),
                title: Text(
                  '\$${_miles(record.amountMxn)} MXN',
                  style: estilo(16, peso: FontWeight.w700),
                ),
                subtitle: Text(
                  '${_statusLabel(record.status)} · ${record.createdAt.day}/${record.createdAt.month}/${record.createdAt.year}',
                  style: estilo(13, color: Marca.secundario),
                ),
              ),
            ),
        ],
      );
    },
  );

  @override
  Widget build(BuildContext context) {
    final pruebaLista = _stripeKey.startsWith('pk_test_');
    return Scaffold(
      appBar: AppBar(title: const Text('Apoya')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              Espacio.xl,
              Espacio.s,
              Espacio.xl,
              Espacio.xxl,
            ),
            children: [
              Text(
                'Ayuda a que más personas conozcan los datos de Jalisco',
                style: estilo(26, peso: FontWeight.w800),
              ),
              const SizedBox(height: Espacio.s),
              Text(
                'Donativo único en pesos mexicanos.',
                style: estilo(15, color: Marca.secundario),
              ),
              const SizedBox(height: Espacio.l),
              AvisoEnLinea(
                tipo: TipoAviso.info,
                icono: Icons.science_outlined,
                titulo: 'Modo de prueba: no se realiza ningún cobro real',
                mensaje: _requiereSesion
                    ? 'Inicia sesión para realizar un donativo de prueba y ver tu historial.'
                    : pruebaLista
                    ? null
                    : 'Pagos en modo de prueba pendientes de configurar; no se realizará ningún cobro.',
              ),
              const SizedBox(height: Espacio.xl),
              Center(child: _montoGrande()),
              const SizedBox(height: Espacio.l),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: Espacio.s,
                children: [
                  for (final value in [100, 200, 500])
                    ChoiceChip(
                      label: Text('\$$value'),
                      selected: _selected == value,
                      labelStyle: estilo(
                        15,
                        peso: FontWeight.w700,
                        color: _selected == value ? Colors.white : Marca.azul,
                      ),
                      onSelected: _busy
                          ? null
                          : (_) => setState(() {
                              _selected = value;
                              _custom.clear();
                            }),
                    ),
                ],
              ),
              const SizedBox(height: Espacio.l),
              const EtiquetaCampo('Otro monto (de \$20 a \$10,000 MXN)'),
              TextField(
                controller: _custom,
                enabled: !_busy,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                style: estilo(16),
                decoration: const InputDecoration(prefixText: '\$ '),
                onChanged: (_) => setState(() => _selected = null),
              ),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                value: _receipt,
                onChanged: _busy
                    ? null
                    : (value) => setState(() => _receipt = value ?? false),
                title: Text(
                  'Enviarme recibo',
                  style: estilo(15, peso: FontWeight.w600),
                ),
                subtitle: Text(
                  'Stripe lo enviará al correo de tu cuenta.',
                  style: estilo(13, color: Marca.secundario),
                ),
              ),
              if (_notice != null) ...[
                const SizedBox(height: Espacio.s),
                AvisoEnLinea(tipo: _tipoAviso, titulo: _notice!),
              ],
              const SizedBox(height: Espacio.l),
              FilledButton(
                onPressed: _busy
                    ? null
                    : _requiereSesion
                    ? _abrirLogin
                    : _donate,
                child: _busy
                    ? const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          ),
                          SizedBox(width: Espacio.m),
                          Text('Procesando…'),
                        ],
                      )
                    : Text(
                        _requiereSesion
                            ? 'Iniciar sesión para donar'
                            : 'Continuar al pago',
                      ),
              ),
              const SizedBox(height: Espacio.m),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(
                    Icons.lock_outline,
                    size: 16,
                    color: Marca.secundario,
                  ),
                  const SizedBox(width: Espacio.xs),
                  Flexible(
                    child: Text(
                      'El pago se realiza con Stripe; la app no guarda datos de tu tarjeta.',
                      textAlign: TextAlign.center,
                      style: estilo(13, color: Marca.secundario),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: Espacio.xxl),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Mis donativos',
                      style: estilo(20, peso: FontWeight.w800),
                    ),
                  ),
                  IconButton(
                    onPressed: _refresh,
                    tooltip: 'Actualizar estado',
                    icon: const Icon(Icons.refresh, color: Marca.azul),
                  ),
                ],
              ),
              _historial(),
            ],
          ),
        ),
      ),
    );
  }

  String _statusLabel(String status) => switch (status) {
    'succeeded' => 'Confirmado',
    'failed' => 'Fallido',
    'refunded' => 'Reembolsado',
    _ => 'Pendiente',
  };
}
