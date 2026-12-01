import 'package:flutter_test/flutter_test.dart';
import 'package:jalisco_como_vamos/data/tec_survey_api.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'borrador breve cubre las ocho dimensiones sin datos personales libres',
    () async {
      final draft = await TecInstrument.draft();
      expect(draft.questions.length, inInclusiveRange(10, 15));
      expect(
        draft.questions.map((q) => q.id).toSet().length,
        draft.questions.length,
      );
      expect(
        draft.questions.map((q) => q.dimension).toSet(),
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
        draft.questions.where((q) => q.type == 'integer').map((q) => q.id),
        ['Q_72'],
      );
      expect(draft.questions.where((q) => !q.required).map((q) => q.id), [
        'Q_71',
      ]);
      for (final question in draft.questions.where((q) => q.type == 'single')) {
        expect(question.options, isNotEmpty);
        expect(
          question.options.map((o) => o.code).toSet().length,
          question.options.length,
        );
      }
      expect(draft.consentVersion.toLowerCase(), contains('borrador'));
    },
  );
}
