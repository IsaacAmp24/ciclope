import 'dart:math';

import '../data/database.dart';
import 'agenda.dart';

/// Cómo le fue a uno con una tarjeta.
enum ReviewRating {
  otraVez('Otra vez'),
  dificil('Difícil'),
  bien('Bien'),
  facil('Fácil');

  const ReviewRating(this.label);
  final String label;
}

/// Cuándo vuelve a tocar una tarjeta y con qué parámetros.
class CardSchedule {
  const CardSchedule({
    required this.ease,
    required this.intervalDays,
    required this.repetitions,
    required this.lapses,
    required this.due,
  });

  final double ease;
  final int intervalDays;
  final int repetitions;
  final int lapses;
  final DateTime due;
}

const minEase = 1.3;
const maxIntervalDays = 365;

/// Si no te la sabías, vuelve en unos minutos (en la misma sesión).
const relearnDelay = Duration(minutes: 10);

/// Las nuevas siempre tocan. Las de un día o más tocan desde que empieza su
/// día (como en Anki: no hay que esperar a la hora exacta); las que vuelven a
/// los 10 minutos tras un "Otra vez", a la hora justa.
bool isDue(Flashcard card, DateTime now) {
  final due = card.due;
  if (due == null || !due.isAfter(now)) return true;
  if (card.intervalDays < 1) return false;
  return !DateTime(due.year, due.month, due.day).isAfter(now);
}

/// Repaso espaciado al estilo SM-2 (el de Anki, simplificado):
/// cada acierto alarga el intervalo según la facilidad de la tarjeta, y
/// cada olvido lo reinicia y la vuelve un poco más "difícil".
///
/// Si se pasa [examDay] (el próximo examen del curso), la tarjeta no se
/// programa para después del examen: vuelve como tarde el día anterior.
CardSchedule scheduleReview(
  Flashcard card,
  ReviewRating rating,
  DateTime now, {
  DateTime? examDay,
}) {
  var ease = card.ease;
  var reps = card.repetitions;
  var lapses = card.lapses;
  final prev = card.intervalDays;
  int interval;

  // Los tres botones siempre dan intervalos distintos y crecientes
  // (Difícil < Bien < Fácil) una vez que la tarjeta ya se vio; si no, con
  // intervalos cortos el redondeo los empataría.
  final hard = max(prev + 1, (prev * 1.2).round());
  final good = switch (reps) {
    0 => 1,
    1 => max(3, hard + 1),
    _ => max(hard + 1, (prev * ease).round()),
  };
  final easy = reps == 0
      ? 4
      : max(good + 1, (prev * (ease + 0.15) * 1.3).round());

  switch (rating) {
    case ReviewRating.otraVez:
      return CardSchedule(
        ease: max(minEase, ease - 0.2),
        intervalDays: 0,
        repetitions: 0,
        lapses: reps > 0 ? lapses + 1 : lapses,
        due: now.add(relearnDelay),
      );
    case ReviewRating.dificil:
      // Una nueva que costó vuelve en un rato, sin castigar su facilidad.
      if (reps == 0) {
        return CardSchedule(
          ease: ease,
          intervalDays: 0,
          repetitions: 0,
          lapses: lapses,
          due: now.add(relearnDelay),
        );
      }
      ease = max(minEase, ease - 0.15);
      interval = hard;
    case ReviewRating.bien:
      interval = good;
    case ReviewRating.facil:
      ease += 0.15;
      interval = easy;
  }
  reps += 1;
  interval = min(interval, maxIntervalDays);

  final today = dateOnly(now);
  var due = today.add(Duration(days: interval));
  if (examDay != null) {
    final exam = dateOnly(examDay);
    final dayBefore = exam.subtract(const Duration(days: 1));
    if (exam.isAfter(today) && due.isAfter(dayBefore)) {
      due = dayBefore.isAfter(today)
          ? dayBefore
          : today.add(const Duration(days: 1));
      interval = due.difference(today).inDays;
    }
  }
  return CardSchedule(
    ease: ease,
    intervalDays: interval,
    repetitions: reps,
    lapses: lapses,
    due: due,
  );
}

/// "10 min", "1 día", "3 días", "2 sem", "1 mes", "4 meses".
String describeInterval(CardSchedule s, DateTime now) {
  if (s.intervalDays == 0) {
    final m = s.due.difference(now).inMinutes;
    return m < 60 ? '$m min' : '${(m / 60).round()} h';
  }
  final d = s.intervalDays;
  if (d < 14) return d == 1 ? '1 día' : '$d días';
  if (d < 60) return '${(d / 7).round()} sem';
  final months = (d / 30).round();
  if (months < 12) return months == 1 ? '1 mes' : '$months meses';
  return '1 año';
}
