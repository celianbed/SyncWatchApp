// Petits formats français — évite d'embarquer intl pour si peu.

const _mois = [
  'janv.', 'févr.', 'mars', 'avr.', 'mai', 'juin',
  'juil.', 'août', 'sept.', 'oct.', 'nov.', 'déc.',
];

const _joursSemaine = [
  'lundi', 'mardi', 'mercredi', 'jeudi', 'vendredi', 'samedi', 'dimanche',
];

String formatDateCourte(DateTime date) =>
    '${date.day} ${_mois[date.month - 1]}';

/// « mardi 21 juil. » — avec Aujourd'hui / Demain pour les dates proches.
String formatJourLong(DateTime date) {
  final aujourdHui = DateTime.now();
  final difference = DateTime(date.year, date.month, date.day)
      .difference(DateTime(aujourdHui.year, aujourdHui.month, aujourdHui.day))
      .inDays;
  if (difference == 0) return 'Aujourd’hui';
  if (difference == 1) return 'Demain';
  return '${_joursSemaine[date.weekday - 1]} ${formatDateCourte(date)}';
}

String formatRelatif(DateTime date) {
  final ecart = DateTime.now().difference(date.toLocal());
  if (ecart.inMinutes < 1) return 'à l’instant';
  if (ecart.inHours < 1) return 'il y a ${ecart.inMinutes} min';
  if (ecart.inHours < 24) return 'il y a ${ecart.inHours} h';
  if (ecart.inDays < 2) return 'hier';
  return formatDateCourte(date.toLocal());
}

String formatDuree(int minutes) {
  final h = minutes ~/ 60, min = minutes % 60;
  if (h == 0) return '$min min';
  return min == 0 ? '$h h' : '$h h ${min.toString().padLeft(2, '0')}';
}

/// « 45 min », « 5 h 20 », puis « 3 j 14 h » : pour les cumuls, où des
/// centaines d'heures ne disent plus rien.
String formatDureeLongue(int minutes) {
  if (minutes < 24 * 60) return formatDuree(minutes);
  final heures = (minutes / 60).round();
  final j = heures ~/ 24, h = heures % 24;
  return h == 0 ? '$j j' : '$j j $h h';
}

/// « 7,8 », « 7 » : une décimale au plus, à la française.
String formatDecimal(double valeur) => valeur
    .toStringAsFixed(1)
    .replaceFirst(RegExp(r'\.0$'), '')
    .replaceFirst('.', ',');

/// « lundi » pour 1, « dimanche » pour 7.
String nomJour(int jourSemaine) => _joursSemaine[jourSemaine - 1];

/// « janv. » pour 1, « déc. » pour 12.
String nomMoisCourt(int mois) => _mois[mois - 1];
