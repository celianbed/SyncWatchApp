// Notifications — liste, pastille non-lu, « Tout marquer lu ».
// Wireframe W5 · Notifications.
import 'package:flutter/material.dart';

import '../api/client_api.dart';
import '../widgets/squelette.dart';
import '../modeles/modeles.dart';
import '../theme.dart';
import '../util/format.dart';
import '../widgets/notifications.dart';

class EcranNotifications extends StatefulWidget {
  const EcranNotifications({super.key});

  @override
  State<EcranNotifications> createState() => _EcranNotificationsState();
}

class _EcranNotificationsState extends State<EcranNotifications> {
  List<NotificationPublique>? _notifications;
  String? _erreur;

  @override
  void initState() {
    super.initState();
    _charger();
  }

  Future<void> _charger() async {
    try {
      final donnees = await api.get('/notifications') as List;
      if (!mounted) return;
      setState(() => _notifications = [
            for (final n in donnees)
              NotificationPublique.depuisJson(n as Map<String, dynamic>)
          ]);
    } catch (e) {
      if (mounted) setState(() => _erreur = e.toString());
    }
  }

  Future<void> _marquerLue(NotificationPublique notification) async {
    if (notification.lue) return;
    setState(() => notification.lue = true); // optimiste
    if (nonLues.value > 0) nonLues.value--;
    try {
      await api.patch('/notifications/${notification.idNotification}/lue');
    } on ExceptionApi {
      if (mounted) setState(() => notification.lue = false);
      actualiserNonLues();
    }
  }

  /// Tap : marque lu et ouvre ce que la notification désigne (collection,
  /// fiche, ou profil de la personne à l'origine).
  void _ouvrir(NotificationPublique notification) {
    _marquerLue(notification); // en arrière-plan (optimiste)
    final ecran = ecranDeNotification(
        cible: notification.cible,
        referenceTmdb: notification.referenceTmdb,
        idCollection: notification.idCollection,
        idActeur: notification.idActeur);
    if (ecran != null) {
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => ecran));
    }
  }

  /// Une seule requête : un PATCH par notification coûtait autant
  /// d'allers-retours que de non lues.
  Future<void> _toutMarquerLu() async {
    final aMarquer = _notifications?.where((n) => !n.lue).toList() ?? [];
    if (aMarquer.isEmpty) return;
    setState(() {
      for (final n in aMarquer) {
        n.lue = true;
      }
    });
    // seulement ce qui est affiché : une notification arrivée entre-temps
    // n'a pas été vue (les ids croissent avec le temps)
    final jusqua = aMarquer
        .map((n) => n.idNotification)
        .reduce((a, b) => a > b ? a : b);
    nonLues.value = 0;
    try {
      await api.post('/notifications/lues?jusqua=$jusqua');
    } on ExceptionApi catch (e) {
      if (mounted) {
        setState(() {
          for (final n in aMarquer) {
            n.lue = false;
          }
        });
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
      actualiserNonLues();
    }
  }

  @override
  Widget build(BuildContext context) {
    final typo = Theme.of(context).textTheme;
    final notifications = _notifications;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications'),
        actions: [
          if (notifications != null && notifications.any((n) => !n.lue))
            TextButton(
                onPressed: _toutMarquerLu, child: const Text('Tout marquer lu')),
          const SizedBox(width: 8),
        ],
      ),
      body: _erreur != null
          ? Center(
              child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(_erreur!,
                      style: typo.bodySmall, textAlign: TextAlign.center)))
          : notifications == null
              ? const SqueletteListe(nombre: 6, hauteur: 64)
              : notifications.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.notifications_none,
                              size: 48, color: CouleursSW.texteSecondaire),
                          const SizedBox(height: 12),
                          Text('Rien pour l’instant.', style: typo.bodySmall),
                        ],
                      ),
                    )
                  : RefreshIndicator(
                      onRefresh: _charger,
                      child: ListView.separated(
                        padding: const EdgeInsets.all(24),
                        itemCount: notifications.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (_, i) =>
                            _CarteNotification(
                                notification: notifications[i],
                                surTape: () => _ouvrir(notifications[i])),
                      ),
                    ),
    );
  }
}

class _CarteNotification extends StatelessWidget {
  final NotificationPublique notification;
  final VoidCallback surTape;

  const _CarteNotification({required this.notification, required this.surTape});

  @override
  Widget build(BuildContext context) {
    final typo = Theme.of(context).textTheme;
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: surTape,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: CouleursSW.accent.withValues(alpha: .15),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(iconeNotification(notification),
                    color: CouleursSW.accent, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(notification.contenu,
                        style: typo.bodyMedium?.copyWith(
                            fontWeight: notification.lue
                                ? FontWeight.w400
                                : FontWeight.w600),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis),
                    const SizedBox(height: 4),
                    Text(formatRelatif(notification.dateEnvoi),
                        style: typo.bodySmall),
                  ],
                ),
              ),
              if (!notification.lue) ...[
                const SizedBox(width: 8),
                Container(
                  width: 8,
                  height: 8,
                  decoration: const BoxDecoration(
                      color: CouleursSW.accentSecondaire,
                      shape: BoxShape.circle),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// L'icône d'une notification, selon ce qu'elle annonce.
IconData iconeNotification(NotificationPublique notification) =>
    switch (notification.type) {
      'abonnement' => Icons.person_add_alt_1_outlined,
      'like_collection' => Icons.favorite_border,
      'recommandation' => Icons.recommend_outlined,
      _ => notification.idFilm != null || notification.cible == 'film'
          ? Icons.movie_outlined
          : Icons.live_tv_outlined,
    };
