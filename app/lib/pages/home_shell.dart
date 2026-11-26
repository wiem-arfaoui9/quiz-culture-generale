import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../session.dart';
import '../theme.dart';
import '../widgets.dart';
import 'admin_categories_page.dart';
import 'categories_tab.dart';
import 'history_page.dart';
import 'home_tab.dart';
import 'leaderboard_tab.dart';
import 'profile_tab.dart';

/// Onglets principaux.
class Tabs {
  static const home = 0;
  static const leaderboard = 1;
  static const play = 2; // catégories
  static const profile = 3;
}

/// Navigation principale : barre du bas avec bouton « Jouer » central sur mobile et tablette,
/// rail latéral sur ordinateur.
class HomeShell extends StatefulWidget {
  final int initialTab;
  const HomeShell({super.key, this.initialTab = Tabs.home});
  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  late int _tab = widget.initialTab;
  late final Set<int> _opened = {widget.initialTab}; // un onglet se charge à sa première visite

  void _select(int i) => setState(() {
        _tab = i;
        _opened.add(i);
      });

  Widget _page(int i) {
    if (!_opened.contains(i)) return const SizedBox.shrink();
    return switch (i) {
      Tabs.home => HomeTab(onOpenTab: _select),
      Tabs.leaderboard => LeaderboardTab(onPlay: () => _select(Tabs.play)),
      Tabs.play => const CategoriesTab(),
      _ => const ProfileTab(),
    };
  }

  /// Menu « Plus » : accès rapide aux écrans secondaires.
  void _more() {
    final session = context.read<Session>();
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Palette.card,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (sheet) {
        void go(Widget page) {
          Navigator.of(sheet).pop();
          Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
        }

        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              _SheetItem(icon: Icons.grid_view_rounded, label: 'Catégories', onTap: () {
                Navigator.of(sheet).pop();
                _select(Tabs.play);
              }),
              _SheetItem(icon: Icons.history_rounded, label: 'Historique des parties', onTap: () => go(const HistoryPage())),
              if (session.isAdmin)
                _SheetItem(
                  icon: Icons.admin_panel_settings_outlined,
                  label: 'Gérer les catégories et les questions',
                  onTap: () => go(const AdminCategoriesPage()),
                ),
              _SheetItem(
                icon: Icons.logout_rounded,
                label: 'Se déconnecter',
                danger: true,
                onTap: () async {
                  Navigator.of(sheet).pop();
                  final ok = await confirm(context,
                      title: 'Se déconnecter ?', message: 'Tu devras saisir à nouveau ton mot de passe.', action: 'Se déconnecter');
                  if (ok) await session.logout();
                },
              ),
            ]),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final stack = IndexedStack(index: _tab, children: [for (var i = 0; i < 4; i++) _page(i)]);
    return LayoutBuilder(builder: (context, box) {
      if (box.maxWidth >= 900) return _desktop(box.maxWidth, stack);
      return Scaffold(
        backgroundColor: Palette.night,
        extendBody: true,
        body: AppBackground(child: stack),
        bottomNavigationBar: _BottomBar(current: _tab, onSelect: _select, onMore: _more),
      );
    });
  }

  Widget _desktop(double width, Widget stack) {
    final extended = width >= 1200;
    const items = [
      (Icons.home_outlined, Icons.home_rounded, 'Accueil'),
      (Icons.leaderboard_outlined, Icons.leaderboard_rounded, 'Classement'),
      (Icons.play_circle_outline_rounded, Icons.play_circle_rounded, 'Jouer'),
      (Icons.person_outline_rounded, Icons.person_rounded, 'Profil'),
    ];
    return Scaffold(
      body: Row(children: [
        NavigationRail(
          selectedIndex: _tab,
          onDestinationSelected: _select,
          extended: extended,
          minExtendedWidth: 230,
          labelType: extended ? NavigationRailLabelType.none : NavigationRailLabelType.all,
          leading: Padding(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: extended ? const Wordmark(size: 22) : const BrandMark(size: 34),
          ),
          trailing: Padding(
            padding: const EdgeInsets.only(top: 12),
            child: IconButton(tooltip: 'Plus', onPressed: _more, icon: const Icon(Icons.more_horiz_rounded)),
          ),
          destinations: [
            for (final (icon, selected, label) in items)
              NavigationRailDestination(icon: Icon(icon), selectedIcon: Icon(selected), label: Text(label)),
          ],
        ),
        VerticalDivider(width: 1, color: Palette.line.withAlpha(120)),
        Expanded(child: AppBackground(child: stack)),
      ]),
    );
  }
}

class _SheetItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool danger;
  const _SheetItem({required this.icon, required this.label, required this.onTap, this.danger = false});

  @override
  Widget build(BuildContext context) {
    final color = danger ? context.colors.danger : Palette.ink;
    return ListTile(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      leading: Icon(icon, color: danger ? color : Palette.gold),
      title: Text(label, style: TextStyle(color: color, fontWeight: FontWeight.w600)),
      onTap: onTap,
    );
  }
}

/// Barre du bas : 4 destinations + bouton « Jouer » central en relief.
class _BottomBar extends StatelessWidget {
  final int current;
  final void Function(int) onSelect;
  final VoidCallback onMore;
  const _BottomBar({required this.current, required this.onSelect, required this.onMore});

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).padding.bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(12, 0, 12, bottom > 0 ? bottom : 12),
      child: Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Container(
            height: 72,
            decoration: BoxDecoration(
              color: Palette.card.withAlpha(245),
              borderRadius: BorderRadius.circular(28),
              border: Border.all(color: Palette.line.withAlpha(150)),
              boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 24, offset: Offset(0, 10))],
            ),
            child: Row(children: [
              _NavItem(icon: Icons.home_rounded, label: 'Accueil', selected: current == Tabs.home, onTap: () => onSelect(Tabs.home)),
              _NavItem(
                icon: Icons.bar_chart_rounded,
                label: 'Classement',
                selected: current == Tabs.leaderboard,
                onTap: () => onSelect(Tabs.leaderboard),
              ),
              Expanded(child: Center(child: _PlayButton(selected: current == Tabs.play, onTap: () => onSelect(Tabs.play)))),
              _NavItem(icon: Icons.person_rounded, label: 'Profil', selected: current == Tabs.profile, onTap: () => onSelect(Tabs.profile)),
              _NavItem(icon: Icons.more_horiz_rounded, label: 'Plus', selected: false, onTap: onMore),
            ]),
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _NavItem({required this.icon, required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final color = selected ? Colors.white : Palette.muted;
    return Expanded(
      child: Semantics(
        selected: selected,
        button: true,
        label: label,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: Center(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                gradient: selected ? Palette.brandGradient : null,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Icon(icon, color: color, size: 24),
                const SizedBox(height: 2),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(label,
                      style: TextStyle(color: color, fontSize: 11, fontWeight: selected ? FontWeight.w700 : FontWeight.w500)),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

class _PlayButton extends StatelessWidget {
  final bool selected;
  final VoidCallback onTap;
  const _PlayButton({required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        selected: selected,
        label: 'Jouer',
        child: PressScale(
          child: GestureDetector(
            onTap: onTap,
            child: Container(
              width: 60,
              height: 60,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: Palette.brandGradient,
                border: Border.all(color: selected ? Palette.gold : Colors.white.withAlpha(50), width: 2.5),
                boxShadow: const [BoxShadow(color: Color(0x997C4DFF), blurRadius: 18, offset: Offset(0, 6))],
              ),
              child: const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 34),
            ),
          ),
        ),
      );
}
