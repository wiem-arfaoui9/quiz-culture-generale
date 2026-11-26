import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../format.dart';
import '../models.dart';
import '../session.dart';
import '../theme.dart';
import '../widgets.dart';
import 'review_page.dart';

/// Toutes les parties terminées, de la plus récente à la plus ancienne (chargement par pages).
class HistoryPage extends StatefulWidget {
  const HistoryPage({super.key});
  @override
  State<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends State<HistoryPage> {
  static const _pageSize = 20;
  final _scroll = ScrollController();
  final List<HistoryItem> _items = [];
  int _total = 0;
  bool _loading = true;
  bool _loadingMore = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_scroll.position.pixels > _scroll.position.maxScrollExtent - 300) _loadMore();
    });
    _reload();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _reload() async {
    try {
      final page = await context.read<Session>().api.history(limit: _pageSize);
      if (!mounted) return;
      setState(() {
        _items
          ..clear()
          ..addAll(page.items);
        _total = page.total;
        _error = null;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = errorText(e);
        _loading = false;
      });
    }
  }

  Future<void> _loadMore() async {
    if (_loadingMore || _loading || _items.length >= _total) return;
    setState(() => _loadingMore = true);
    try {
      final page = await context.read<Session>().api.history(limit: _pageSize, offset: _items.length);
      if (!mounted) return;
      setState(() {
        _items.addAll(page.items);
        _total = page.total;
      });
    } catch (e) {
      if (mounted) snack(context, errorText(e));
    } finally {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    Widget body;
    if (_loading) {
      body = const LoadingView();
    } else if (_error != null) {
      body = ErrorView(_error!, onRetry: _reload);
    } else if (_items.isEmpty) {
      body = const EmptyView(
        icon: Icons.history_rounded,
        title: 'Aucune partie pour le moment',
        message: 'Termine une partie : elle apparaîtra ici avec sa correction.',
      );
    } else {
      body = RefreshIndicator(
        onRefresh: _reload,
        child: ListView.builder(
          controller: _scroll,
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
          itemCount: _items.length + 1,
          itemBuilder: (context, i) {
            if (i == _items.length) {
              return Padding(
                padding: const EdgeInsets.all(16),
                child: Center(
                  child: _loadingMore
                      ? const CircularProgressIndicator(color: Palette.gold)
                      : Text(plural(_total, 'partie au total', 'parties au total'), style: TextStyle(color: context.colors.muted)),
                ),
              );
            }
            final item = _items[i];
            return Constrained(
              maxWidth: 720,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: HistoryTile(item: item, onTap: () => openReview(context, item)),
              ),
            );
          },
        ),
      );
    }
    return Scaffold(
      backgroundColor: Palette.night,
      appBar: AppBar(title: const Text('Historique des parties')),
      body: AppBackground(child: body),
    );
  }
}

class HistoryTile extends StatelessWidget {
  final HistoryItem item;
  final VoidCallback onTap;
  const HistoryTile({super.key, required this.item, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Panel(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(children: [
        CategoryIcon(item.category.icon, size: 46, seed: item.category.id),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(item.category.name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5), maxLines: 1, overflow: TextOverflow.ellipsis),
            const SizedBox(height: 2),
            Text('${item.modeLabel}, ${formatDate(item.playedAt)}',
                style: TextStyle(color: c.muted, fontSize: 13), maxLines: 1, overflow: TextOverflow.ellipsis),
          ]),
        ),
        const SizedBox(width: 8),
        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          PointsPill(item.points),
          if (item.correct != null && item.total != null) ...[
            const SizedBox(height: 4),
            Text('${item.correct}/${item.total} justes', style: TextStyle(color: c.muted, fontSize: 12, fontFeatures: tabular)),
          ],
        ]),
      ]),
    );
  }
}
