import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/jcv_api.dart';
import '../ui/componentes.dart';
import '../ui/tema.dart';
import 'distribucion_chart.dart';

/// Preguntas de una dimensión con la distribución de sus respuestas.
class DimensionContenido extends StatefulWidget {
  final JcvApi api;
  final String dimension;
  final String fuente;
  final int? municipio;
  final int? grupoEdad;

  const DimensionContenido({
    super.key,
    required this.api,
    required this.dimension,
    required this.fuente,
    this.municipio,
    this.grupoEdad,
  });

  @override
  State<DimensionContenido> createState() => _DimensionContenidoState();
}

class _DimensionContenidoState extends State<DimensionContenido> {
  static const _nombresDimension = <String, String>{
    'bienestar_subjetivo': 'Bienestar subjetivo',
    'educacion_trabajo': 'Educación y trabajo',
    'salud': 'Salud',
    'seguridad': 'Seguridad',
    'tiempo_libre': 'Tiempo libre',
    'hogar_familia': 'Hogar y familia',
    'comunidad': 'Comunidad',
    'transporte': 'Transporte',
  };

  late Future<List<DimensionDetalle>> _consulta;

  @override
  void initState() {
    super.initState();
    _consulta = _cargar();
  }

  String _nombreVisible(DimensionDetalle detalle) =>
      _nombresDimension[detalle.nombre] ?? detalle.nombre;

  Future<DimensionDetalle> _consultarFuente(String fuente) async {
    try {
      return await widget.api.dimension(
        dimension: widget.dimension,
        fuente: fuente,
        municipio: widget.municipio,
        grupoEdad: widget.grupoEdad,
      );
    } on PostgrestException catch (error) {
      if (fuente == 'TEC' &&
          widget.fuente == 'COMPARAR' &&
          (error.code == 'PGRST202' || error.code == '42883')) {
        return DimensionDetalle(
          id: widget.dimension,
          nombre: _nombresDimension[widget.dimension] ?? widget.dimension,
          fuente: 'TEC',
          preguntas: const [],
        );
      }
      rethrow;
    }
  }

  Future<List<DimensionDetalle>> _cargar() => Future.wait(
    (widget.fuente == 'COMPARAR' ? ['AMG', 'TEC'] : [widget.fuente]).map(
      _consultarFuente,
    ),
  );

  @override
  void didUpdateWidget(covariant DimensionContenido oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.api != oldWidget.api ||
        widget.dimension != oldWidget.dimension ||
        widget.fuente != oldWidget.fuente ||
        widget.municipio != oldWidget.municipio ||
        widget.grupoEdad != oldWidget.grupoEdad) {
      _consulta = _cargar();
    }
  }

  void _reintentar() => setState(() => _consulta = _cargar());

  String get _notaLectura =>
      'Cada barra es la parte del total seleccionado que eligió esa respuesta. '
      'El total incluye No sabe/No contestó. AMG utiliza el factor de expansión '
      'de la encuesta; Tec cuenta a cada participante igual. '
      '${widget.dimension == 'educacion_trabajo' ? 'Las actividades de estudio y trabajo pueden coincidir en una persona. No aplica también permanece en el denominador. ' : ''}'
      '${widget.dimension == 'seguridad' ? 'Estos resultados describen percepciones, no tasas reales de delitos. ' : ''}'
      '${widget.dimension == 'transporte' ? 'No se desplaza se conserva como una categoría visible del tiempo de traslado. ' : ''}'
      'No se calcula un índice ni se muestran respuestas individuales.';

  @override
  Widget build(BuildContext context) => FutureBuilder<List<DimensionDetalle>>(
    key: ObjectKey(_consulta),
    future: _consulta,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return const Padding(
          padding: EdgeInsets.symmetric(vertical: Espacio.l),
          child: EsqueletoLista(),
        );
      }
      if (snapshot.hasError) {
        final error = snapshot.error;
        final sinPermiso = error is PostgrestException && error.code == '42501';
        final sinInstalar =
            error is PostgrestException && error.code == 'PGRST202';
        return EstadoPantalla(
          icono: sinPermiso ? Icons.lock_outline : Icons.cloud_off_outlined,
          titulo: sinPermiso
              ? 'Tu cuenta aún no tiene acceso'
              : sinInstalar
              ? 'Esta dimensión aún no está conectada'
              : 'No se pudieron cargar los resultados',
          mensaje: sinPermiso
              ? 'La cuenta necesita autorización para consultar la encuesta.'
              : sinInstalar
              ? 'Esta dimensión estará disponible cuando se complete su configuración.'
              : 'Revisa tu conexión y vuelve a intentarlo.',
          accion: 'Reintentar',
          alPulsar: _reintentar,
        );
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final detalle in snapshot.data!) ...[
            Padding(
              padding: const EdgeInsets.only(bottom: Espacio.m),
              child: Text(
                '${_nombreVisible(detalle)} · ${detalle.fuente == 'TEC' ? 'Tec' : 'AMG'}',
                style: estilo(
                  14,
                  peso: FontWeight.w700,
                  color: detalle.fuente == 'TEC'
                      ? Marca.serieTec
                      : Marca.serieAmg,
                ),
              ),
            ),
            if (detalle.preguntas.isEmpty ||
                detalle.preguntas.every((p) => p.estado == 'sin_datos'))
              Padding(
                padding: const EdgeInsets.only(bottom: Espacio.xl),
                child: AvisoEnLinea(
                  tipo: TipoAviso.info,
                  icono: Icons.hourglass_empty,
                  titulo: detalle.fuente == 'TEC'
                      ? 'Todavía no hay datos Tec de ${_nombreVisible(detalle)}'
                      : 'Sin respuestas para esta selección',
                  mensaje: detalle.fuente == 'TEC'
                      ? 'Aparecerán cuando existan respuestas de la encuesta Tec.'
                      : 'Prueba con otros filtros.',
                ),
              )
            else
              for (final (i, pregunta) in detalle.preguntas.indexed)
                Aparecer(
                  orden: i,
                  child: _TarjetaPregunta(pregunta: pregunta),
                ),
          ],
          if (widget.fuente == 'COMPARAR')
            Padding(
              padding: const EdgeInsets.only(bottom: Espacio.m),
              child: Text(
                'Tec describe a quienes participan. No equivale a una muestra representativa del AMG.',
                style: estilo(13, color: Marca.secundario),
              ),
            ),
          Theme(
            data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
            child: ExpansionTile(
              tilePadding: EdgeInsets.zero,
              childrenPadding: const EdgeInsets.only(bottom: Espacio.l),
              expandedAlignment: Alignment.centerLeft,
              iconColor: Marca.azul,
              collapsedIconColor: Marca.azul,
              title: Text(
                'Cómo leer estos datos',
                style: estilo(15, peso: FontWeight.w700, color: Marca.azul),
              ),
              children: [
                Text(_notaLectura, style: estilo(14, color: Marca.secundario)),
              ],
            ),
          ),
        ],
      );
    },
  );
}

class _TarjetaPregunta extends StatelessWidget {
  final PreguntaDistribucion pregunta;
  const _TarjetaPregunta({required this.pregunta});

  void _comoSeCalcula(BuildContext context) => mostrarAviso(
    context,
    pregunta.titulo,
    'Variable: ${pregunta.variable} · Fuente: ${pregunta.fuente} · '
    'Versión: ${pregunta.versionMetodologia}\n\n'
    '${pregunta.denominador}\n\n'
    '${pregunta.ponderado ? 'Cada categoría suma FACTOR y divide entre el peso total seleccionado.' : 'Cada respuesta tiene peso 1.'}\n\n'
    'Se requieren al menos ${pregunta.minimoValidas} respuestas válidas. '
    'Este umbral inicial no garantiza anonimato ni precisión estadística.',
  );

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.only(bottom: Espacio.xl, top: Espacio.s),
      margin: const EdgeInsets.only(bottom: Espacio.l),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: Marca.borde)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: Espacio.m),
                  child: Text(
                    pregunta.titulo,
                    style: estilo(16, peso: FontWeight.w700),
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Cómo se calcula: ${pregunta.titulo}',
                icon: const Icon(Icons.info_outline, size: 20),
                color: Marca.secundario,
                onPressed: () => _comoSeCalcula(context),
              ),
            ],
          ),
          const SizedBox(height: Espacio.s),
          if (!pregunta.publicable)
            AvisoEnLinea(
              tipo: TipoAviso.info,
              icono: Icons.visibility_off_outlined,
              titulo: pregunta.estado == 'muestra_insuficiente'
                  ? 'Muestra insuficiente: no se publican porcentajes con menos de ${pregunta.minimoValidas} respuestas válidas.'
                  : 'Sin respuestas disponibles.',
            )
          else ...[
            DistribucionChart(
              categorias: pregunta.categorias,
              vista: VistaDistribucion.barras,
            ),
            const SizedBox(height: Espacio.m),
            Text(
              '${pregunta.nMuestra} cuestionarios · ${pregunta.nValidas} respuestas válidas',
              style: estilo(13, color: Marca.secundario),
            ),
          ],
        ],
      ),
    );
  }
}
