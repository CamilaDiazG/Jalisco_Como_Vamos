import 'package:flutter_test/flutter_test.dart';
import 'package:jalisco_como_vamos/data/tec_survey_api.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'instrumento breve cubre las ocho dimensiones y está listo para publicar',
    () async {
      final instrument = await TecInstrument.draft();
      expect(instrument.questions, hasLength(14));
      expect(
        instrument.questions.map((q) => q.id).toSet().length,
        instrument.questions.length,
      );
      expect(
        instrument.questions.map((q) => q.dimension).toSet(),
        containsAll({
          'bienestar_subjetivo',
          'educacion_trabajo',
          'salud',
          'seguridad',
          'tiempo_libre',
          'hogar_familia',
          'comunidad',
          'transporte',
        }),
      );
      expect(
        instrument.questions.where((q) => q.type == 'integer').map((q) => q.id),
        ['Q_72'],
      );
      expect(instrument.questions.where((q) => !q.required).map((q) => q.id), [
        'Q_71',
      ]);
      for (final question
          in instrument.questions.where((q) => q.type == 'single')) {
        expect(question.options, isNotEmpty);
        expect(
          question.options.map((o) => o.code).toSet().length,
          question.options.length,
        );
      }
      expect(instrument.consentVersion.toLowerCase(), isNot(contains('borrador')));
      expect(instrument.consentVersion.toLowerCase(), isNot(contains('draft')));
      expect(instrument.consentText, isNot(contains('[')));
      expect(instrument.privacyNotice, isNot(contains('[')));
    },
  );
}
