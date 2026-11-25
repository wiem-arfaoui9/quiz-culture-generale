import 'package:flutter/material.dart';
import 'api.dart';
import 'theme.dart';

void snack(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

String errorText(Object e) => e is ApiException ? e.message : 'Une erreur inattendue est survenue.';

Future<bool> confirm(
  BuildContext context, {
  required String title,
  required String message,
  required String action,
  bool destructive = false,
}) async {
  final c = context.colors;
  final r = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annuler')),
        FilledButton(
          style: FilledButton.styleFrom(
            minimumSize: const Size(0, 44),
            backgroundColor: destructive ? c.danger : null,
            foregroundColor: destructive ? Colors.white : null,
          ),
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(action),
        ),
      ],
    ),
  );
  return r ?? false;
}

/// Contenu centré à largeur maximale (lisible sur grand écran).
class Constrained extends StatelessWidget {
  final Widget child;
  final double maxWidth;
  const Constrained({super.key, required this.child, this.maxWidth = 960});

  @override
  Widget build(BuildContext context) => Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(constraints: BoxConstraints(maxWidth: maxWidth), child: child),
      );
}

/// Surface blanche bordée. [onTap] la rend cliquable.
class Panel extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color? color;
  final Color? borderColor;
  final double radius;
  const Panel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
    this.color,
    this.borderColor,
    this.radius = 16,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(radius),
      side: BorderSide(color: borderColor ?? c.line),
    );
    return Material(
      color: color ?? c.surface,
      shape: shape,
      clipBehavior: Clip.antiAlias,
      child: InkWell(onTap: onTap, child: Padding(padding: padding, child: child)),
    );
  }
}

/// Titre de section, avec action optionnelle à droite.
class SectionTitle extends StatelessWidget {
  final String title;
  final String? action;
  final VoidCallback? onAction;
  const SectionTitle(this.title, {super.key, this.action, this.onAction});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 8, bottom: 10),
        child: Row(children: [
          Expanded(child: Text(title, style: context.text.titleLarge)),
          if (action != null) TextButton(onPressed: onAction, child: Text(action!)),
        ]),
      );
}

/// Pastille de niveau : vert, ambre, rouge.
class LevelBadge extends StatelessWidget {
  final int level;
  final bool compact;
  const LevelBadge(this.level, {super.key, this.compact = false});

  static (Color, Color) colorsFor(BuildContext context, int level) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return switch (level) {
      1 => dark ? (const Color(0xFF173B2A), const Color(0xFF3DD68C)) : (const Color(0xFFDDF5E6), const Color(0xFF0E7A3D)),
      2 => dark ? (const Color(0xFF3D2F10), const Color(0xFFFFC94D)) : (const Color(0xFFFFF1CC), const Color(0xFF8A5A00)),
      _ => dark ? (const Color(0xFF45202A), const Color(0xFFFF8A8E)) : (const Color(0xFFFDE5E6), const Color(0xFFB4232A)),
    };
  }

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = colorsFor(context, level);
    final label = switch (level) { 1 => 'facile', 2 => 'moyen', _ => 'difficile' };
    return Container(
      padding: EdgeInsets.symmetric(horizontal: compact ? 8 : 10, vertical: compact ? 3 : 4),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(8)),
      child: Text(compact ? 'Niv. $level' : 'Niveau $level, $label',
          style: TextStyle(color: fg, fontSize: 12, fontWeight: FontWeight.w700)),
    );
  }
}

/// Chiffre clé + libellé.
class Stat extends StatelessWidget {
  final String value;
  final String label;
  final Color? valueColor;
  const Stat(this.value, this.label, {super.key, this.valueColor});

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        Text(value,
            style: context.text.headlineSmall?.copyWith(
                fontWeight: FontWeight.w800, color: valueColor ?? context.colors.ink, fontFeatures: tabular)),
        const SizedBox(height: 2),
        Text(label, style: context.text.bodySmall),
      ]);
}

/// Grille de chiffres clés séparés par des filets.
class StatRow extends StatelessWidget {
  final List<Stat> stats;
  const StatRow(this.stats, {super.key});

  @override
  Widget build(BuildContext context) => Panel(
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 4),
        child: LayoutBuilder(builder: (context, box) {
          final perRow = box.maxWidth < 360 ? 2 : stats.length;
          final w = box.maxWidth / perRow;
          return Wrap(runSpacing: 16, children: [
            for (final s in stats) SizedBox(width: w, child: Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: s)),
          ]);
        }),
      );
}

class Avatar extends StatelessWidget {
  final String initials;
  final double size;
  final bool highlight;
  const Avatar(this.initials, {super.key, this.size = 44, this.highlight = false});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: highlight ? c.brand : c.brandSoft, borderRadius: BorderRadius.circular(size / 3)),
      child: Text(initials,
          style: TextStyle(
              color: highlight ? Colors.white : c.onBrandSoft, fontWeight: FontWeight.w800, fontSize: size * 0.36)),
    );
  }
}

/// Icône (emoji) d'une catégorie dans un carré teinté.
class CategoryIcon extends StatelessWidget {
  final String icon;
  final double size;
  const CategoryIcon(this.icon, {super.key, this.size = 52});

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: context.colors.brandSoft, borderRadius: BorderRadius.circular(size * 0.3)),
        child: Text(icon, style: TextStyle(fontSize: size * 0.5)),
      );
}

class LoadingView extends StatelessWidget {
  const LoadingView({super.key});
  @override
  Widget build(BuildContext context) => const Center(child: Padding(padding: EdgeInsets.all(32), child: CircularProgressIndicator()));
}

/// Erreur avec explication et bouton pour réessayer.
class ErrorView extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;
  const ErrorView(this.message, {super.key, required this.onRetry});

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.cloud_off_rounded, size: 40, color: context.colors.muted),
              const SizedBox(height: 12),
              Text(message, textAlign: TextAlign.center, style: context.text.bodyLarge),
              const SizedBox(height: 16),
              FilledButton.tonal(onPressed: onRetry, child: const Text('Réessayer')),
            ]),
          ),
        ),
      );
}

/// Écran vide : explique et propose l'action suivante.
class EmptyView extends StatelessWidget {
  final IconData icon;
  final String title;
  final String message;
  final String? action;
  final VoidCallback? onAction;
  const EmptyView({super.key, required this.icon, required this.title, required this.message, this.action, this.onAction});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 24),
        child: Column(children: [
          Icon(icon, size: 40, color: context.colors.muted),
          const SizedBox(height: 12),
          Text(title, style: context.text.titleMedium, textAlign: TextAlign.center),
          const SizedBox(height: 6),
          Text(message, style: TextStyle(color: context.colors.muted), textAlign: TextAlign.center),
          if (action != null) ...[
            const SizedBox(height: 16),
            FilledButton(onPressed: onAction, child: Text(action!)),
          ],
        ]),
      );
}

/// Bouton principal avec indicateur de chargement.
class BusyButton extends StatelessWidget {
  final String label;
  final bool busy;
  final VoidCallback? onPressed;
  const BusyButton({super.key, required this.label, required this.busy, required this.onPressed});

  @override
  Widget build(BuildContext context) => FilledButton(
        onPressed: busy ? null : onPressed,
        child: busy
            ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2.4))
            : Text(label),
      );
}

/// Logo : un « Q » dont la queue est une coche.
class BrandMark extends StatelessWidget {
  final double size;
  final bool onDark;
  const BrandMark({super.key, this.size = 56, this.onDark = false});

  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size,
        child: CustomPaint(painter: _BrandPainter(onDark ? Colors.white : Palette.indigo, Palette.mimosa)),
      );
}

class _BrandPainter extends CustomPainter {
  final Color ring;
  final Color tick;
  _BrandPainter(this.ring, this.tick);

  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width;
    final stroke = w * 0.13;
    final ringPaint = Paint()
      ..color = ring
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    final center = Offset(w * 0.46, w * 0.46);
    canvas.drawArc(Rect.fromCircle(center: center, radius: w * 0.34), 0.9, 5.2, false, ringPaint);
    final tickPaint = Paint()
      ..color = tick
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final path = Path()
      ..moveTo(w * 0.42, w * 0.62)
      ..lineTo(w * 0.60, w * 0.80)
      ..lineTo(w * 0.92, w * 0.42);
    canvas.drawPath(path, tickPaint);
  }

  @override
  bool shouldRepaint(covariant _BrandPainter old) => old.ring != ring || old.tick != tick;
}
