import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/jcv_api.dart';
import '../ui/componentes.dart';
import '../ui/tema.dart';
import 'account_page.dart';
import 'dimension_page.dart';
import 'donations_page.dart';
import 'participa_page.dart';
import 'preguntas_page.dart';

export '../ui/componentes.dart' show mostrarAviso;
export '../ui/tema.dart' show Marca, estilo;

// ------------------------------------------------------------
// FILTROS Y RESULTADOS DE LA ENCUESTA
// ------------------------------------------------------------

enum Fuente { amg, tec, comparar }

extension FuenteNombre on Fuente {
  String get nombre {
    switch (this) {
      case Fuente.amg:
        return 'AMG';
      case Fuente.tec:
        return 'Tec';
      case Fuente.comparar:
        return 'Comparar';
    }
  }
}

class Filtros {
  final Fuente fuente;
  final String edad;

  const Filtros({this.fuente = Fuente.amg, this.edad = 'Todos'});

  Filtros copyWith({Fuente? fuente, String? edad}) =>
      Filtros(fuente: fuente ?? this.fuente, edad: edad ?? this.edad);

  String get edadVisible => edad == 'Todos' ? '15–29 años' : '$edad años';
}

/// Dimensiones de la encuesta, con su código en la base y un ícono propio.
const dimensiones = [
  ('Bienestar subjetivo', null, Icons.sentiment_satisfied_alt_outlined),
  ('Educación y trabajo', 'educacion_trabajo', Icons.school_outlined),
  ('Salud', 'salud', Icons.favorite_outline),
  ('Seguridad', 'seguridad', Icons.shield_outlined),
  ('Tiempo libre', 'tiempo_libre', Icons.sports_soccer_outlined),
  ('Hogar y familia', 'hogar_familia', Icons.home_outlined),
  ('Comunidad', 'comunidad', Icons.groups_outlined),
  ('Transporte', 'transporte', Icons.directions_bus_outlined),
];

/// Encabezado con el logo y el acceso a la cuenta.
PreferredSizeWidget cabecera(BuildContext context, {bool volver = false}) {
  return AppBar(
    automaticallyImplyLeading: volver,
    toolbarHeight: 64,
    titleSpacing: volver ? 0 : Espacio.xl,
    title: const LogoJcv(alto: 34),
    actions: [
      Padding(
        padding: const EdgeInsets.only(right: Espacio.m),
        child: IconButton(
          tooltip: 'Perfil',
          icon: const Icon(Icons.account_circle_outlined, size: 28),
          color: Marca.azul,
          onPressed: () => Navigator.of(
            context,
          ).push(MaterialPageRoute<void>(builder: (_) => const AccountPage())),
        ),
      ),
    ],
  );
}

String _miles(int n) =>
    n.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',');

class NotaDatos extends StatelessWidget {
  final Indicadores indicadores;
  const NotaDatos({super.key, required this.indicadores});

  @override
  Widget build(BuildContext context) {
    return Text(
      '${indicadores.ponderado ? 'Resultados ponderados' : 'Respuestas de participantes'}'
      '${indicadores.conteosPublicables ? ' · ${_miles(indicadores.nMuestra)} cuestionarios' : ''}'
      ' · Porcentajes sobre el total, incluyendo NS/NC.'
      '${indicadores.tieneMuestraInsuficiente ? ' —: muestra insuficiente para publicar este porcentaje.' : ''}',
      style: estilo(13, color: Marca.secundario),
    );
  }
}

// ------------------------------------------------------------
// INICIO
// ------------------------------------------------------------

class DashboardPage extends StatefulWidget {
  final JcvApi? api;
  const DashboardPage({super.key, this.api});

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  Filtros _filtros = const Filtros();
  late final JcvApi _api;
  CatalogosJcv? _catalogos;
  late Future<ResumenEncuesta> _consulta;
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _api = widget.api ?? JcvApi(Supabase.instance.client);
    _consulta = _cargar(_filtros);
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<ResumenEncuesta> _cargar(Filtros filtros) async {
    final catalogos =
        _catalogos ?? CatalogosJcv.fromJson(await _api.catalogos());
    // Esta caché pertenece exclusivamente al dashboard de la sesión actual.
    if (!mounted) return const ResumenEncuesta();
    _catalogos = catalogos;
    final grupoEdad = filtros.edad == 'Todos'
        ? null
        : catalogos.codigoEdad(filtros.edad);

    Future<Indicadores> consultar(String fuente) async => Indicadores(
      await _api.resumen(fuente: fuente, municipio: null, grupoEdad: grupoEdad),
    );
    // Si el servidor aún no publica resultados Tec, Tec se muestra "sin datos"
    // y nunca como 0 %. Un error de permisos sí se informa.
    Future<Indicadores?> consultarTec() async {
      try {
        return await consultar('TEC');
      } on PostgrestException catch (error) {
        if (error.code == '42501') rethrow;
        return null;
      }
    }

    if (filtros.fuente == Fuente.comparar) {
      final resultados = await Future.wait([consultar('AMG'), consultarTec()]);
      return ResumenEncuesta(amg: resultados[0], tec: resultados[1]);
    }
    if (filtros.fuente == Fuente.tec) {
      return ResumenEncuesta(tec: await consultarTec());
    }
    return ResumenEncuesta(amg: await consultar('AMG'));
  }

  void _actualizar(Filtros filtros) {
    setState(() {
      _filtros = filtros;
      _consulta = _cargar(filtros);
    });
  }

  Future<void> _abrirFiltros() async {
    final catalogos = _catalogos;
    if (catalogos == null) {
      mostrarAviso(
        context,
        'Filtros',
        'Espera a que carguen los resultados. Si ocurrió un error, pulsa Reintentar.',
      );
      return;
    }
    final resultado = await mostrarPanel<Filtros>(
      context,
      titulo: 'Filtros',
      contenido: (_) => PanelFiltros(
        inicial: _filtros,
        catalogos: catalogos,
        conFuente: _filtros.fuente != Fuente.comparar,
      ),
    );
    if (!mounted || resultado == null) return;
    _actualizar(resultado);
  }

  void _abrirDimension(String nombre, String? codigo) {
    if (codigo == null) {
      _scroll.animateTo(
        0,
        duration: Movimiento.medio,
        curve: Movimiento.entrada,
      );
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => DimensionPage(
          api: _api,
          nombre: nombre,
          dimension: codigo,
          fuente: _filtros.fuente == Fuente.tec ? 'TEC' : 'AMG',
          edadVisible: _filtros.edadVisible,
          grupoEdad: _filtros.edad == 'Todos' || _catalogos == null
              ? null
              : _catalogos!.codigoEdad(_filtros.edad),
        ),
      ),
    );
  }

  Widget _resultados() {
    return FutureBuilder<ResumenEncuesta>(
      // Impide mostrar resultados de filtros anteriores durante una nueva consulta.
      key: ObjectKey(_consulta),
      future: _consulta,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const _EsqueletoIndicadores();
        }
        if (snapshot.hasError) {
          final error = snapshot.error;
          final sinPermiso =
              error is PostgrestException && error.code == '42501';
          return EstadoPantalla(
            icono: sinPermiso ? Icons.lock_outline : Icons.cloud_off_outlined,
            titulo: sinPermiso
                ? 'Tu cuenta aún no tiene acceso'
                : 'No se pudieron cargar los resultados',
            mensaje: sinPermiso
                ? 'La sesión está iniciada, pero esta cuenta necesita autorización para consultar la encuesta.'
                : 'Revisa tu conexión y vuelve a intentarlo.',
            accion: 'Reintentar',
            alPulsar: () => _actualizar(_filtros),
          );
        }
        final resumen = snapshot.data!;
        if (_filtros.fuente == Fuente.comparar) {
          return ComparacionContenido(resumen: resumen);
        }
        final tec = _filtros.fuente == Fuente.tec;
        final indicadores = tec ? resumen.tec : resumen.amg!;
        if (indicadores == null || indicadores.nMuestra == 0) {
          return EstadoPantalla(
            icono: Icons.hourglass_empty,
            titulo: tec
                ? 'Todavía no hay datos Tec para esta selección'
                : 'Sin respuestas para esta selección',
            mensaje: tec
                ? 'Los resultados Tec aparecerán cuando existan respuestas disponibles. Mientras tanto, consulta el total AMG.'
                : 'Prueba con otro grupo de edad.',
            accion: 'Cambiar filtros',
            alPulsar: _abrirFiltros,
          );
        }
        return ResumenContenido(indicadores: indicadores);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final comparar = _filtros.fuente == Fuente.comparar;
    final tec = _filtros.fuente == Fuente.tec;

    return Scaffold(
      appBar: cabecera(context),
      body: RefreshIndicator(
        color: Marca.azul,
        onRefresh: () async {
          _actualizar(_filtros);
          await _consulta.catchError((_) => const ResumenEncuesta());
        },
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: ListView(
              controller: _scroll,
              padding: const EdgeInsets.fromLTRB(
                Espacio.xl,
                Espacio.s,
                Espacio.xl,
                Espacio.xxl,
              ),
              children: [
                Text(
                  comparar
                      ? 'AMG Y COMUNIDAD TEC'
                      : 'ENCUESTA DE BIENESTAR · ${tec ? 'TEC' : 'AMG'} 2026',
                  style: estilo(
                    12,
                    peso: FontWeight.w700,
                    color: Marca.secundario,
                  ).copyWith(letterSpacing: 1),
                ),
                const SizedBox(height: Espacio.s),
                Text(
                  comparar
                      ? 'Dos miradas, un mismo territorio'
                      : tec
                      ? '¿Cómo vive la comunidad Tec?'
                      : '¿Cómo viven las juventudes del AMG?',
                  style: estilo(28, peso: FontWeight.w800),
                ),
                const SizedBox(height: Espacio.l),
                _BarraFiltros(filtros: _filtros, alPulsar: _abrirFiltros),
                if (tec) ...[
                  const SizedBox(height: Espacio.m),
                  Text(
                    'Tec: muestra voluntaria sin ponderar. En 15–19 años, Tec solo incluye edades 18–19.',
                    style: estilo(13, color: Marca.secundario),
                  ),
                ],
                const SizedBox(height: Espacio.xl),
                AnimatedSwitcher(
                  duration: Movimiento.medio,
                  switchInCurve: Movimiento.entrada,
                  layoutBuilder: (actual, previos) => Stack(
                    alignment: Alignment.topLeft,
                    children: [...previos, ?actual],
                  ),
                  child: KeyedSubtree(
                    key: ObjectKey(_consulta),
                    child: _resultados(),
                  ),
                ),
                if (!comparar) ...[
                  const SizedBox(height: Espacio.xl),
                  _AccesoPreguntas(
                    alPulsar: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const PreguntasPage(),
                      ),
                    ),
                  ),
                  const SizedBox(height: Espacio.xxl),
                  Text(
                    'Explora las dimensiones',
                    style: estilo(20, peso: FontWeight.w800),
                  ),
                  const SizedBox(height: Espacio.m),
                  _RejillaDimensiones(alElegir: _abrirDimension),
                ],
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: DecoratedBox(
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: Marca.borde)),
        ),
        child: NavigationBar(
          selectedIndex: comparar ? 1 : 0,
          onDestinationSelected: (index) {
            switch (index) {
              case 0:
                if (comparar) {
                  _actualizar(_filtros.copyWith(fuente: Fuente.amg));
                }
              case 1:
                if (!comparar) {
                  _actualizar(_filtros.copyWith(fuente: Fuente.comparar));
                }
              case 2:
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const ParticipaPage(),
                  ),
                );
              case 3:
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const DonationsPage(),
                  ),
                );
            }
          },
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.home_outlined),
              selectedIcon: Icon(Icons.home),
              label: 'Inicio',
            ),
            NavigationDestination(
              icon: Icon(Icons.bar_chart_outlined),
              selectedIcon: Icon(Icons.bar_chart),
              label: 'Comparar',
            ),
            NavigationDestination(
              icon: Icon(Icons.assignment_outlined),
              selectedIcon: Icon(Icons.assignment),
              label: 'Participa',
            ),
            NavigationDestination(
              icon: Icon(Icons.favorite_border),
              selectedIcon: Icon(Icons.favorite),
              label: 'Apoya',
            ),
          ],
        ),
      ),
    );
  }
}

class _BarraFiltros extends StatelessWidget {
  final Filtros filtros;
  final VoidCallback alPulsar;
  const _BarraFiltros({required this.filtros, required this.alPulsar});

  @override
  Widget build(BuildContext context) {
    final resumen = [
      if (filtros.fuente != Fuente.comparar) filtros.fuente.nombre,
      'Todos los municipios',
      filtros.edadVisible,
    ].join(' · ');
    return Material(
      color: Marca.superficie,
      borderRadius: bordeRedondo,
      child: InkWell(
        borderRadius: bordeRedondo,
        onTap: alPulsar,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: Espacio.l,
            vertical: Espacio.m,
          ),
          child: Row(
            children: [
              const Icon(Icons.tune, color: Marca.azul, size: 20),
              const SizedBox(width: Espacio.m),
              Expanded(
                child: Text(
                  resumen,
                  style: estilo(14, peso: FontWeight.w600),
                  semanticsLabel: 'Filtros: $resumen. Cambiar filtros',
                ),
              ),
              const Icon(Icons.expand_more, color: Marca.secundario),
            ],
          ),
        ),
      ),
    );
  }
}

class _EsqueletoIndicadores extends StatelessWidget {
  const _EsqueletoIndicadores();

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Cargando resultados',
    child: const Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Esqueleto(ancho: 160, alto: 14),
        SizedBox(height: Espacio.m),
        Esqueleto(ancho: 180, alto: 56),
        SizedBox(height: Espacio.m),
        Esqueleto(alto: 10),
        SizedBox(height: Espacio.xl),
        Row(
          children: [
            Expanded(child: Esqueleto(alto: 96)),
            SizedBox(width: Espacio.l),
            Expanded(child: Esqueleto(alto: 96)),
          ],
        ),
      ],
    ),
  );
}

// ------------------------------------------------------------
// INDICADORES
// ------------------------------------------------------------

class ResumenContenido extends StatelessWidget {
  final Indicadores indicadores;

  const ResumenContenido({super.key, required this.indicadores});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Aparecer(
          child: _IndicadorPrincipal(
            valor: indicadores.satisfaccion,
            descripcion: indicadores.filas[0].etiquetaPositiva,
          ),
        ),
        const SizedBox(height: Espacio.xl),
        const Divider(),
        const SizedBox(height: Espacio.xl),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Aparecer(
                  orden: 1,
                  child: TarjetaIndicador(
                    titulo: 'Felicidad',
                    valor: indicadores.felicidad,
                    descripcion: indicadores.filas[1].etiquetaPositiva,
                    nValidas: indicadores.filas[1].nValidas,
                    acento: Marca.amarillo,
                  ),
                ),
              ),
              const VerticalDivider(width: Espacio.xxl),
              Expanded(
                child: Aparecer(
                  orden: 2,
                  child: TarjetaIndicador(
                    titulo: 'Salud mental',
                    valor: indicadores.saludMental,
                    descripcion: indicadores.filas[2].etiquetaPositiva,
                    nValidas: indicadores.filas[2].nValidas,
                    acento: Marca.rojo,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: Espacio.xl),
        NotaDatos(indicadores: indicadores),
      ],
    );
  }
}

class _IndicadorPrincipal extends StatelessWidget {
  final double? valor;
  final String descripcion;
  const _IndicadorPrincipal({required this.valor, required this.descripcion});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Flexible(
              child: Text(
                'Satisfacción con la vida',
                style: estilo(16, peso: FontWeight.w700),
              ),
            ),
            IconButton(
              tooltip: 'Acerca del indicador',
              icon: const Icon(Icons.info_outline, size: 20),
              color: Marca.secundario,
              onPressed: () => mostrarAviso(
                context,
                'Satisfacción con la vida',
                'Respuestas Algo o Muy satisfecha/o (códigos 4 y 5). El porcentaje se '
                    'calcula sobre el total seleccionado, incluyendo NS/NC. AMG utiliza '
                    'el factor de expansión de la encuesta.',
              ),
            ),
          ],
        ),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: PorcentajeAnimado(
            valor: valor,
            decimales: 2,
            estiloTexto: estiloNumero(64, color: Marca.azul),
          ),
        ),
        const SizedBox(height: Espacio.xs),
        Text(
          valor == null ? 'Porcentaje no disponible' : descripcion,
          style: estilo(15, color: Marca.secundario),
        ),
        const SizedBox(height: Espacio.l),
        BarraAnimada(valor: valor, color: Marca.amarillo, alto: 12),
      ],
    );
  }
}

class TarjetaIndicador extends StatelessWidget {
  final String titulo;
  final double? valor;
  final int nValidas;
  final String descripcion;
  final Color acento;

  const TarjetaIndicador({
    super.key,
    required this.titulo,
    required this.valor,
    required this.descripcion,
    required this.nValidas,
    required this.acento,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(color: acento, shape: BoxShape.circle),
            ),
            const SizedBox(width: Espacio.s),
            Expanded(
              child: Text(titulo, style: estilo(14, peso: FontWeight.w700)),
            ),
          ],
        ),
        const SizedBox(height: Espacio.s),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: PorcentajeAnimado(
            valor: valor,
            decimales: 2,
            estiloTexto: estiloNumero(36),
          ),
        ),
        const SizedBox(height: Espacio.xs),
        Text(descripcion, style: estilo(14, color: Marca.secundario)),
        Text(
          valor == null
              ? 'Porcentaje no disponible'
              : '${_miles(nValidas)} respuestas válidas',
          style: estilo(13, color: Marca.secundario),
        ),
      ],
    );
  }
}

/// Acceso al chat de IA. Es una imagen con su propia sombra y márgenes
/// transparentes (1380 × 384); el texto va dentro del arte, por eso se declara
/// una etiqueta de accesibilidad equivalente.
class _AccesoPreguntas extends StatefulWidget {
  final VoidCallback alPulsar;
  const _AccesoPreguntas({required this.alPulsar});

  @override
  State<_AccesoPreguntas> createState() => _AccesoPreguntasState();
}

class _AccesoPreguntasState extends State<_AccesoPreguntas> {
  static const _ancho = 1380.0;
  static const _alto = 384.0;
  // Ancho del rectángulo visible: el resto es margen para la sombra.
  static const _anchoVisible = 1260.0;
  bool _presionado = false;

  void _marcar(bool valor) {
    if (_presionado != valor) setState(() => _presionado = valor);
  }

  @override
  Widget build(BuildContext context) {
    final sinAnimacion = MediaQuery.disableAnimationsOf(context);
    return Semantics(
      button: true,
      label: 'Pregúntale a los datos. Consulta por texto o voz',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.alPulsar,
        onTapDown: (_) => _marcar(true),
        onTapUp: (_) => _marcar(false),
        onTapCancel: () => _marcar(false),
        child: ExcludeSemantics(
          child: LayoutBuilder(
            builder: (context, restricciones) {
              // La imagen se agranda para que el borde azul coincida con el contenido.
              final ancho = restricciones.maxWidth * _ancho / _anchoVisible;
              return AnimatedScale(
                scale: _presionado ? 0.98 : 1,
                duration: sinAnimacion ? Duration.zero : Movimiento.corto,
                curve: Movimiento.entrada,
                child: SizedBox(
                  height: ancho * _alto / _ancho,
                  child: OverflowBox(
                    minWidth: ancho,
                    maxWidth: ancho,
                    child: Image.asset(
                      'assets/images/ask_data_banner.png',
                      width: ancho,
                      fit: BoxFit.fitWidth,
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _RejillaDimensiones extends StatelessWidget {
  final void Function(String nombre, String? codigo) alElegir;
  const _RejillaDimensiones({required this.alElegir});

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final ancho = (constraints.maxWidth - Espacio.m) / 2;
      return Wrap(
        spacing: Espacio.m,
        runSpacing: Espacio.m,
        children: [
          for (final (i, (nombre, codigo, icono)) in dimensiones.indexed)
            SizedBox(
              width: ancho,
              child: Aparecer(
                orden: i,
                child: Material(
                  color: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: bordeRedondo,
                    side: const BorderSide(color: Marca.borde),
                  ),
                  child: InkWell(
                    borderRadius: bordeRedondo,
                    onTap: () => alElegir(nombre, codigo),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 96),
                      child: Padding(
                        padding: const EdgeInsets.all(Espacio.l),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(icono, color: Marca.azul),
                            const SizedBox(height: Espacio.m),
                            Text(
                              nombre,
                              style: estilo(14, peso: FontWeight.w700),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      );
    },
  );
}

// ------------------------------------------------------------
// COMPARACIÓN AMG–TEC
// ------------------------------------------------------------

class ComparacionContenido extends StatelessWidget {
  final ResumenEncuesta resumen;
  const ComparacionContenido({super.key, required this.resumen});

  @override
  Widget build(BuildContext context) {
    const titulos = ['Satisfacción con la vida', 'Felicidad', 'Salud mental'];
    final amg = resumen.amg!;
    final tec = resumen.tec;
    final tecSinDatos = tec == null || tec.nMuestra == 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Row(
          children: [
            Leyenda(nombre: 'AMG', color: Marca.serieAmg),
            SizedBox(width: Espacio.xl),
            Leyenda(nombre: 'Tec', color: Marca.serieTec),
          ],
        ),
        const SizedBox(height: Espacio.xl),
        for (var i = 0; i < titulos.length; i++) ...[
          Aparecer(
            orden: i,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(titulos[i], style: estilo(16, peso: FontWeight.w700)),
                const SizedBox(height: Espacio.m),
                BarraDato(
                  fuente: 'AMG',
                  valor: amg.valores[i],
                  color: Marca.serieAmg,
                ),
                const SizedBox(height: Espacio.s),
                BarraDato(
                  fuente: 'Tec',
                  valor: tecSinDatos ? null : tec.valores[i],
                  color: Marca.serieTec,
                  sinDatos: tecSinDatos,
                ),
              ],
            ),
          ),
          const SizedBox(height: Espacio.xl),
        ],
        Text(
          'AMG: ${amg.conteosPublicables ? '${_miles(amg.nMuestra)} cuestionarios' : 'conteo no publicable'} · '
          'Tec: ${tecSinDatos
              ? 'sin datos'
              : tec.conteosPublicables
              ? '${_miles(tec.nMuestra)} cuestionarios'
              : 'conteo no publicable'}',
          style: estilo(13, color: Marca.secundario),
        ),
        if ((tec?.tieneMuestraInsuficiente ?? false) ||
            amg.tieneMuestraInsuficiente) ...[
          const SizedBox(height: Espacio.xs),
          Text(
            '—: muestra insuficiente para publicar el porcentaje.',
            style: estilo(13, color: Marca.secundario),
          ),
        ],
        const SizedBox(height: Espacio.l),
        const AvisoEnLinea(
          tipo: TipoAviso.info,
          titulo: 'Compara con contexto',
          mensaje:
              'AMG usa porcentajes ponderados. Tec describe a quienes participan y no '
              'equivale a una muestra representativa de toda la comunidad. Ambos incluyen NS/NC en el total.',
        ),
      ],
    );
  }
}

class Leyenda extends StatelessWidget {
  final String nombre;
  final Color color;

  const Leyenda({super.key, required this.nombre, required this.color});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(width: Espacio.s),
        Text(nombre, style: estilo(14, peso: FontWeight.w600)),
      ],
    );
  }
}

class BarraDato extends StatelessWidget {
  final String fuente;
  final double? valor;
  final Color color;
  final bool sinDatos;

  const BarraDato({
    super.key,
    required this.fuente,
    required this.valor,
    required this.color,
    this.sinDatos = false,
  });

  @override
  Widget build(BuildContext context) {
    final texto = sinDatos ? 'Sin datos' : porcentaje(valor);
    return Semantics(
      label:
          '$fuente: ${valor == null ? (sinDatos ? 'sin datos' : 'porcentaje no disponible') : porcentaje(valor)}',
      child: ExcludeSemantics(
        child: Row(
          children: [
            SizedBox(width: 40, child: Text(fuente, style: estilo(13))),
            Expanded(
              child: BarraAnimada(valor: valor, color: color),
            ),
            const SizedBox(width: Espacio.m),
            SizedBox(
              width: 76,
              child: Text(
                texto,
                textAlign: TextAlign.right,
                style: estilo(
                  14,
                  peso: FontWeight.w700,
                  color: sinDatos ? Marca.secundario : Marca.tinta,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ------------------------------------------------------------
// PANEL DE FILTROS
// Los cambios se aplican únicamente al pulsar "Aplicar".
// ------------------------------------------------------------

class PanelFiltros extends StatefulWidget {
  final Filtros inicial;
  final CatalogosJcv catalogos;
  final bool conFuente;

  const PanelFiltros({
    super.key,
    required this.inicial,
    required this.catalogos,
    this.conFuente = true,
  });

  @override
  State<PanelFiltros> createState() => _PanelFiltrosState();
}

class _PanelFiltrosState extends State<PanelFiltros> {
  late Filtros _borrador = widget.inicial;

  Widget _chips<T>(
    List<(T, String)> opciones,
    T actual,
    ValueChanged<T> alElegir,
  ) => Wrap(
    spacing: Espacio.s,
    runSpacing: Espacio.s,
    children: [
      for (final (valor, nombre) in opciones)
        ChoiceChip(
          label: Text(nombre),
          selected: valor == actual,
          labelStyle: estilo(
            14,
            peso: FontWeight.w600,
            color: valor == actual ? Colors.white : Marca.azul,
          ),
          onSelected: (_) => setState(() => alElegir(valor)),
        ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final edades = [
      ('Todos', '15–29 años'),
      for (final opcion in widget.catalogos.gruposEdad)
        (opcion.nombre.replaceFirst(' años', ''), opcion.nombre),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.conFuente) ...[
          const EtiquetaCampo('Fuente'),
          _chips(
            [(Fuente.amg, 'AMG'), (Fuente.tec, 'Tec')],
            _borrador.fuente,
            (v) => _borrador = _borrador.copyWith(fuente: v),
          ),
          const SizedBox(height: Espacio.xl),
        ],
        const EtiquetaCampo('Municipio'),
        Text(
          'Todos los municipios del AMG. Los resultados por municipio aún no están disponibles.',
          style: estilo(14, color: Marca.secundario),
        ),
        const SizedBox(height: Espacio.xl),
        const EtiquetaCampo('Edad'),
        _chips(
          edades,
          _borrador.edad,
          (v) => _borrador = _borrador.copyWith(edad: v),
        ),
        const SizedBox(height: Espacio.xl),
        const AvisoEnLinea(
          tipo: TipoAviso.info,
          titulo: 'Solo resultados agregados',
          mensaje: 'Nunca se muestran respuestas individuales.',
        ),
        const SizedBox(height: Espacio.xl),
        Row(
          children: [
            TextButton(
              onPressed: () => setState(
                () => _borrador = Filtros(
                  fuente: widget.conFuente ? Fuente.amg : widget.inicial.fuente,
                ),
              ),
              child: const Text('Limpiar'),
            ),
            const SizedBox(width: Espacio.m),
            Expanded(
              child: FilledButton(
                onPressed: () => Navigator.pop(context, _borrador),
                child: const Text('Aplicar'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
