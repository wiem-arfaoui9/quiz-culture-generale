import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../format.dart';
import '../models.dart';
import '../session.dart';
import '../session_refresh.dart';
import '../theme.dart';
import '../widgets.dart';
import 'admin_categories_page.dart';
import 'auth_layout.dart';
import 'history_page.dart';

class ProfileTab extends StatefulWidget {
  const ProfileTab({super.key});
  @override
  State<ProfileTab> createState() => _ProfileTabState();
}

class _ProfileTabState extends State<ProfileTab> with SessionRefresh<ProfileTab> {
  ProfileStats? _stats;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void onDataChanged() => _load();

  Future<void> _load() async {
    try {
      final s = await context.read<Session>().api.stats();
      if (mounted) {
        setState(() {
          _stats = s;
          _error = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = errorText(e));
    }
  }

  Future<void> _logout() async {
    final ok = await confirm(context, title: 'Se déconnecter ?', message: 'Tu devras saisir à nouveau ton mot de passe.', action: 'Se déconnecter');
    if (ok && mounted) await context.read<Session>().logout();
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<Session>();
    final user = session.user;
    final s = _stats;
    if (user == null) return const SizedBox.shrink();
    if (s == null) {
      return SafeArea(child: _error != null ? ErrorView(_error!, onRetry: _load) : const LoadingView());
    }
    final c = context.colors;

    return SafeArea(
      child: RefreshIndicator(
        onRefresh: _load,
        child: ListView(padding: const EdgeInsets.fromLTRB(20, 20, 20, 32), children: [
          Constrained(
            maxWidth: 720,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                Container(
                  padding: const EdgeInsets.all(3),
                  decoration: const BoxDecoration(shape: BoxShape.circle, gradient: Palette.goldGradient),
                  child: Avatar(user.initials, size: 70, highlight: true),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(user.username, style: context.text.headlineMedium),
                    const SizedBox(height: 2),
                    Text(
                      [
                        user.isAdmin ? 'Administrateur' : 'Joueur',
                        if (user.createdAt != null) 'inscrit en ${formatMonthYear(user.createdAt)}',
                      ].join(', '),
                      style: TextStyle(color: c.muted),
                    ),
                  ]),
                ),
              ]),
              const SizedBox(height: 24),
              StatRow([
                Stat('${s.games}', s.games > 1 ? 'parties' : 'partie', icon: Icons.sports_esports_rounded),
                Stat(formatPoints(s.totalPoints), 'points cumulés', icon: Icons.star_rounded),
                Stat(formatPoints(s.bestScore), 'meilleur score', icon: Icons.military_tech_rounded),
              ]),
              const SizedBox(height: 12),
              StatRow([
                Stat(s.globalRank == null ? '–' : '${s.globalRank}e', 'au classement', icon: Icons.emoji_events_rounded),
                Stat(s.accuracy == null ? '–' : '${s.accuracy} %', 'de réussite',
                    icon: Icons.signal_cellular_alt_rounded, iconColor: c.success),
                Stat(s.playTimeSec == 0 ? '–' : formatDuration(s.playTimeSec), 'de jeu', icon: Icons.timer_outlined),
              ]),
              const SizedBox(height: 24),
              const SectionTitle('Progression', icon: Icons.trending_up_rounded),
              _ProgressChart(recent: s.recent),
              const SizedBox(height: 24),
              const SectionTitle('Par catégorie', icon: Icons.grid_view_rounded),
              if (s.categories.isEmpty)
                Text('Aucune catégorie pour le moment.', style: TextStyle(color: c.muted))
              else
                Panel(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                  child: Column(children: [
                    for (var i = 0; i < s.categories.length; i++) ...[
                      if (i > 0) const Divider(),
                      _CategoryProgress(stat: s.categories[i]),
                    ],
                  ]),
                ),
              const SizedBox(height: 24),
              Panel(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Column(children: [
                  ListTile(
                    leading: const Icon(Icons.history_rounded, color: Palette.gold),
                    title: const Text('Historique des parties'),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const HistoryPage())),
                  ),
                  ListTile(
                    leading: const Icon(Icons.lock_reset_rounded, color: Palette.gold),
                    title: const Text('Changer le mot de passe'),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => showDialog<void>(context: context, builder: (_) => const _PasswordDialog()),
                  ),
                  if (user.isAdmin)
                    ListTile(
                      leading: const Icon(Icons.admin_panel_settings_outlined, color: Palette.gold),
                      title: const Text('Gérer les catégories et les questions'),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AdminCategoriesPage())),
                    ),
                  ListTile(
                    leading: Icon(Icons.logout_rounded, color: c.danger),
                    title: Text('Se déconnecter', style: TextStyle(color: c.danger)),
                    onTap: _logout,
                  ),
                ]),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// Points des 10 dernières parties, de la plus ancienne à la plus récente.
class _ProgressChart extends StatelessWidget {
  final List<RecentGame> recent;
  const _ProgressChart({required this.recent});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (recent.isEmpty) {
      return Text('Joue quelques parties pour voir ta progression.', style: TextStyle(color: c.muted));
    }
    final max = recent.fold<int>(1, (m, g) => g.points > m ? g.points : m);
    const chartHeight = 120.0;
    return Panel(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Points de tes ${plural(recent.length, 'dernière partie', 'dernières parties')}',
            style: TextStyle(color: c.muted, fontSize: 13)),
        const SizedBox(height: 12),
        SizedBox(
          height: chartHeight + 20,
          child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            for (var i = 0; i < recent.length; i++)
              Expanded(
                child: Tooltip(
                  message: '${recent[i].category}, ${formatDate(recent[i].playedAt)} : ${recent[i].points} pts',
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                      Text('${recent[i].points}', style: TextStyle(fontSize: 10, color: c.muted, fontFeatures: tabular)),
                      const SizedBox(height: 4),
                      Container(
                        height: (recent[i].points / max * chartHeight).clamp(3.0, chartHeight),
                        decoration: BoxDecoration(
                          gradient: i == recent.length - 1
                              ? Palette.goldGradient
                              : const LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [Color(0xFF8B5CF6), Color(0xFF4F46E5)],
                                ),
                          borderRadius: BorderRadius.circular(6),
                        ),
                      ),
                    ]),
                  ),
                ),
              ),
          ]),
        ),
      ]),
    );
  }
}

class _CategoryProgress extends StatelessWidget {
  final CategoryStat stat;
  const _CategoryProgress({required this.stat});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(children: [
        CategoryIcon(stat.icon, size: 40, seed: stat.id),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(stat.name, style: const TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: (stat.accuracy ?? 0) / 100,
                minHeight: 6,
                backgroundColor: Palette.cardHigh,
                color: Palette.gold,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              stat.games == 0
                  ? 'Pas encore jouée'
                  : '${plural(stat.games, 'partie')}${stat.accuracy == null ? '' : ', ${stat.accuracy} % de réussite'}',
              style: TextStyle(color: c.muted, fontSize: 12),
            ),
          ]),
        ),
        const SizedBox(width: 12),
        Text(stat.best > 0 ? formatPoints(stat.best) : '–',
            style: TextStyle(fontWeight: FontWeight.w800, fontFeatures: tabular, color: c.ink)),
      ]),
    );
  }
}

class _PasswordDialog extends StatefulWidget {
  const _PasswordDialog();
  @override
  State<_PasswordDialog> createState() => _PasswordDialogState();
}

class _PasswordDialogState extends State<_PasswordDialog> {
  final _form = GlobalKey<FormState>();
  final _current = TextEditingController();
  final _next = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await context.read<Session>().api.changePassword(_current.text, _next.text);
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      Navigator.of(context).pop();
      messenger.showSnackBar(const SnackBar(content: Text('Mot de passe modifié.')));
    } catch (e) {
      if (mounted) setState(() => _error = errorText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Changer le mot de passe'),
        content: SizedBox(
          width: 380,
          child: Form(
            key: _form,
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              PasswordField(
                controller: _current,
                label: 'Mot de passe actuel',
                action: TextInputAction.next,
                validator: (v) => (v ?? '').isEmpty ? 'Saisis ton mot de passe actuel.' : null,
              ),
              const SizedBox(height: 12),
              PasswordField(
                controller: _next,
                label: 'Nouveau mot de passe',
                validator: validateNewPassword,
                autofill: const [AutofillHints.newPassword],
                onSubmitted: _save,
              ),
              if (_error != null) ...[const SizedBox(height: 12), FormMessage(_error!)],
            ]),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Annuler')),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
            onPressed: _busy ? null : _save,
            child: const Text('Enregistrer'),
          ),
        ],
      );
}
