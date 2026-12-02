import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/jcv_api.dart';
import 'distribucion_chart.dart';

/// Se integra en el dashboard; conserva su cabecera, filtros y navegación.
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
  VistaDistribucion _vista = VistaDistribucion.barras;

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

  @override
  Widget build(BuildContext context) => FutureBuilder<List<DimensionDetalle>>(
    key: ObjectKey(_consulta),
    future: _consulta,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return const Padding(
          padding: EdgeInsets.all(32),
          child: Center(child: CircularProgressIndicator()),
        );
      }
      if (snapshot.hasError) {
        final error = snapshot.error;
        final sinPermiso = error is PostgrestException && error.code == '42501';
        final sinInstalar =
            error is PostgrestException && error.code == 'PGRST202';
        return _Mensaje(
          titulo: sinPermiso
              ? 'Tu cuenta aún no tiene acceso'
              : sinInstalar
              ? 'Esta dimensión aún no está conectada'
              : 'No se pudieron cargar los resultados',
          texto: sinPermiso
              ? 'La cuenta necesita autorización para consultar la encuesta.'
              : sinInstalar
              ? 'Esta dimensión estará disponible cuando se complete su configuración.'
              : 'Revisa tu conexión y vuelve a intentarlo.',
          reintentar: _reintentar,
        );
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(spacing: 8, children: VistaDistribucion.values.map((vista) => ChoiceChip(
            label: Text(vista.name), selected: _vista == vista,
            onSelected: (_) => setState(() => _vista = vista),
          )).toList()),
          const SizedBox(height: 12),
          for (final detalle in snapshot.data!) ...[
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                '${_nombreVisible(detalle)} · ${detalle.fuente == 'TEC' ? 'Tec' : 'AMG'}',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  color: Theme.of(context).colorScheme.primary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            if (detalle.preguntas.isEmpty ||
                detalle.preguntas.every((p) => p.estado == 'sin_datos'))
              _Mensaje(
                titulo: detalle.fuente == 'TEC'
                    ? 'Todavía no hay datos Tec de ${_nombreVisible(detalle)}'
                    : 'Sin respuestas para esta selección',
                texto: 'Prueba con otros filtros o consulta los resultados del AMG.',
              )
            else
              for (final pregunta in detalle.preguntas)
                _TarjetaPregunta(pregunta: pregunta, vista: _vista),
            const SizedBox(height: 12),
          ],
          Text(
            'Los porcentajes incluyen No sabe/No contestó. '
                'AMG utiliza el factor de expansión de la encuesta. '
                '${widget.dimension == 'educacion_trabajo'
                ? 'Las actividades de estudio y trabajo pueden coincidir en una persona. No aplica también permanece en el denominador. '
                : ''}'
                '${widget.dimension == 'seguridad'
                ? 'Estos resultados describen percepciones, no tasas reales de delitos. '
                : ''}'
                '${widget.dimension == 'transporte'
                ? 'No se desplaza se conserva como una categoría visible del tiempo de traslado. '
                : ''}'
                'No se calcula un índice ni se muestran respuestas individuales.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          if (widget.fuente == 'COMPARAR')
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text(
                'Tec describe a quienes participan. No equivale a una muestra representativa del AMG.',
              ),
            ),
        ],
      );
    },
  );
}

class _TarjetaPregunta extends StatelessWidget {
  final PreguntaDistribucion pregunta;
  final VistaDistribucion vista;
  const _TarjetaPregunta({required this.pregunta, required this.vista});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  pregunta.titulo,
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    color: scheme.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Cómo se calcula: ${pregunta.titulo}',
                icon: Icon(Icons.info_outline, size: 19, color: scheme.primary),
                onPressed: () => showDialog<void>(
                  context: context,
                  useRootNavigator: false,
                  builder: (context) => AlertDialog(
                    title: Text(pregunta.titulo),
                    content: SingleChildScrollView(
                      child: Text(
                        'Variable: ${pregunta.variable}\n'
                            'Fuente: ${pregunta.fuente}\n'
                            'Versión: ${pregunta.versionMetodologia}\n\n'
                            '${pregunta.denominador}\n\n'
                            '${pregunta.ponderado ? 'Cada categoría suma FACTOR y divide entre el peso total seleccionado.' : 'Cada respuesta tiene peso 1.'}\n\n'
                            'Se requieren al menos ${pregunta.minimoValidas} respuestas válidas. '
                            'Este umbral inicial no garantiza anonimato ni precisión estadística.',
                      ),
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('Cerrar'),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          if (!pregunta.publicable)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(
                pregunta.estado == 'muestra_insuficiente'
                    ? 'Muestra insuficiente: no se publican porcentajes con menos de ${pregunta.minimoValidas} respuestas válidas.'
                    : 'Sin respuestas disponibles.',
              ),
            )
          else
            DistribucionChart(categorias: pregunta.categorias, vista: vista),
          const SizedBox(height: 14),
          if (pregunta.publicable)
            Text(
              '${pregunta.nMuestra} cuestionarios · ${pregunta.nValidas} respuestas válidas',
              style: Theme.of(context).textTheme.bodySmall,
            ),
        ],
      ),
    );
  }
}

class _Mensaje extends StatelessWidget {
  final String titulo;
  final String texto;
  final VoidCallback? reintentar;
  const _Mensaje({required this.titulo, required this.texto, this.reintentar});

  @override
  Widget build(BuildContext context) => Card(
    elevation: 0,
    child: Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(titulo, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          Text(texto),
          if (reintentar != null)
            TextButton(onPressed: reintentar, child: const Text('Reintentar')),
        ],
      ),
    ),
  );
}
