import 'package:flutter/material.dart';
import '../theme.dart';
import '../widgets.dart';
import 'categories_tab.dart';
import 'home_tab.dart';
import 'leaderboard_tab.dart';
import 'profile_tab.dart';

/// Navigation principale : barre du bas sur mobile, rail latéral sur grand écran.
class HomeShell extends StatefulWidget {
  final int initialTab;
  const HomeShell({super.key, this.initialTab = 0});
  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  late int _tab = widget.initialTab;
  late final Set<int> _opened = {widget.initialTab}; // les onglets se chargent à la première visite

  static const _items = [
    (Icons.home_outlined, Icons.home_rounded, 'Accueil'),
    (Icons.grid_view_outlined, Icons.grid_view_rounded, 'Catégories'),
    (Icons.leaderboard_outlined, Icons.leaderboard_rounded, 'Classement'),
    (Icons.person_outline_rounded, Icons.person_rounded, 'Profil'),
  ];

  void _select(int i) => setState(() {
        _tab = i;
        _opened.add(i);
      });

  Widget _page(int i) {
    if (!_opened.contains(i)) return const SizedBox.shrink();
    return switch (i) {
      0 => HomeTab(onOpenTab: _select),
      1 => const CategoriesTab(),
      2 => LeaderboardTab(onPlay: () => _select(1)),
      _ => const ProfileTab(),
    };
  }

  @override
  Widget build(BuildContext context) {
    final stack = IndexedStack(index: _tab, children: [for (var i = 0; i < _items.length; i++) _page(i)]);
    return LayoutBuilder(builder: (context, box) {
      if (box.maxWidth >= 900) {
        return Scaffold(
          body: Row(children: [
            NavigationRail(
              selectedIndex: _tab,
              onDestinationSelected: _select,
              extended: box.maxWidth >= 1200,
              minExtendedWidth: 220,
              labelType: box.maxWidth >= 1200 ? NavigationRailLabelType.none : NavigationRailLabelType.all,
              leading: Padding(
                padding: const EdgeInsets.symmetric(vertical: 20),
                child: box.maxWidth >= 1200
                    ? Row(mainAxisSize: MainAxisSize.min, children: [
                        const BrandMark(size: 32),
                        const SizedBox(width: 10),
                        Text('QuizMaster', style: context.text.titleLarge),
                      ])
                    : const BrandMark(size: 32),
              ),
              destinations: [
                for (final (icon, selected, label) in _items)
                  NavigationRailDestination(icon: Icon(icon), selectedIcon: Icon(selected), label: Text(label)),
              ],
            ),
            const VerticalDivider(width: 1),
            Expanded(child: stack),
          ]),
        );
      }
      return Scaffold(
        body: stack,
        bottomNavigationBar: NavigationBar(
          selectedIndex: _tab,
          onDestinationSelected: _select,
          destinations: [
            for (final (icon, selected, label) in _items)
              NavigationDestination(icon: Icon(icon), selectedIcon: Icon(selected), label: label),
          ],
        ),
      );
    });
  }
}
