import 'package:flutter/material.dart';
import 'api.dart';
import 'theme.dart';

void snack(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(message),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ));
}

String errorText(Object e) => e is ApiException ? e.message : 'Une erreur inattendue est survenue.';

/// Vrai si l'utilisateur a demandé de réduire les animations.
bool reduceMotion(BuildContext context) => MediaQuery.maybeOf(context)?.disableAnimations ?? false;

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
      backgroundColor: c.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24), side: BorderSide(color: c.line)),
      title: Text(title),
      content: Text(message, style: TextStyle(color: c.muted)),
      actions: [
        TextButton(
          style: TextButton.styleFrom(foregroundColor: c.muted),
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('Annuler'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            minimumSize: const Size(0, 46),
            backgroundColor: destructive ? c.danger : Palette.violet,
          ),
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(action),
        ),
      ],
    ),
  );
  return r ?? false;
}

/// Fond bleu nuit avec deux halos violets discrets (écrans principaux).
class AppBackground extends StatelessWidget {
  final Widget child;
  const AppBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Palette.night, Palette.night, Palette.nightDeep],
          ),
        ),
        child: Stack(children: [
          const Positioned(top: -140, right: -120, child: _Glow(size: 340, color: Color(0x553D2CC9))),
          const Positioned(bottom: -160, left: -140, child: _Glow(size: 380, color: Color(0x40512BD4))),
          Positioned.fill(child: child),
        ]),
      );
}

class _Glow extends StatelessWidget {
  final double size;
  final Color color;
  const _Glow({required this.size, required this.color});

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(colors: [color, color.withAlpha(0)]),
          ),
        ),
      );
}

/// Contenu centré à largeur maximale (lisible sur tablette et ordinateur).
class Constrained extends StatelessWidget {
  final Widget child;
  final double maxWidth;
  const Constrained({super.key, required this.child, this.maxWidth = 960});

  @override
  Widget build(BuildContext context) => Align(
        alignment: Alignment.topCenter,
        heightFactor: 1, // prend la hauteur du contenu (sinon tout l'espace, ex. dans une barre du bas)
        child: ConstrainedBox(constraints: BoxConstraints(maxWidth: maxWidth), child: child),
      );
}

/// Léger enfoncement au toucher : confirme l'appui sans masquer le contenu.
class PressScale extends StatefulWidget {
  final Widget child;
  final bool enabled;
  const PressScale({super.key, required this.child, this.enabled = true});
  @override
  State<PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<PressScale> {
  bool _down = false;

  void _set(bool v) {
    if (widget.enabled && _down != v) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) => Listener(
        onPointerDown: (_) => _set(true),
        onPointerUp: (_) => _set(false),
        onPointerCancel: (_) => _set(false),
        child: AnimatedScale(
          scale: _down && !reduceMotion(context) ? 0.97 : 1,
          duration: const Duration(milliseconds: 110),
          child: widget.child,
        ),
      );
}

/// Carte arrondie sur fond nuit. [onTap] la rend cliquable.
class Panel extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color? color;
  final Color? borderColor;
  final double radius;
  final Gradient? gradient;
  const Panel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
    this.color,
    this.borderColor,
    this.radius = 22,
    this.gradient,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(radius),
      side: BorderSide(color: borderColor ?? c.line.withAlpha(140)),
    );
    final card = DecoratedBox(
      decoration: ShapeDecoration(
        shape: shape,
        color: gradient == null ? (color ?? c.surface.withAlpha(235)) : null,
        gradient: gradient,
      ),
      child: Material(
        type: MaterialType.transparency,
        shape: shape,
        clipBehavior: Clip.antiAlias,
        child: InkWell(onTap: onTap, child: Padding(padding: padding, child: child)),
      ),
    );
    return onTap == null ? card : PressScale(child: card);
  }
}

/// Titre de section, avec icône dorée et action optionnelle.
class SectionTitle extends StatelessWidget {
  final String title;
  final IconData? icon;
  final String? action;
  final VoidCallback? onAction;
  const SectionTitle(this.title, {super.key, this.icon, this.action, this.onAction});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 8, bottom: 12),
        child: Row(children: [
          if (icon != null) ...[
            Icon(icon, color: Palette.gold, size: 22),
            const SizedBox(width: 10),
          ],
          Expanded(child: Text(title, style: context.text.titleLarge)),
          if (action != null)
            TextButton(
              onPressed: onAction,
              style: TextButton.styleFrom(foregroundColor: context.colors.brand, padding: const EdgeInsets.symmetric(horizontal: 8)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Text(action!),
                const SizedBox(width: 2),
                const Icon(Icons.chevron_right_rounded, size: 20),
              ]),
            ),
        ]),
      );
}

/// Pastille de niveau : vert, ambre, rose.
class LevelBadge extends StatelessWidget {
  final int level;
  final bool compact;
  const LevelBadge(this.level, {super.key, this.compact = false});

  static (Color, Color) colorsFor(BuildContext context, int level) => switch (level) {
        1 => (const Color(0xFF123A2B), const Color(0xFF4ADE80)),
        2 => (const Color(0xFF3D2F10), const Color(0xFFFFC93C)),
        _ => (const Color(0xFF431A2C), const Color(0xFFFF7A93)),
      };

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = colorsFor(context, level);
    final label = switch (level) { 1 => 'facile', 2 => 'moyen', _ => 'difficile' };
    return Container(
      padding: EdgeInsets.symmetric(horizontal: compact ? 8 : 10, vertical: compact ? 3 : 5),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(10)),
      child: Text(compact ? 'Niv. $level' : 'Niveau $level, $label',
          style: TextStyle(color: fg, fontSize: 12, fontWeight: FontWeight.w700)),
    );
  }
}

/// Chiffre clé, avec icône facultative au-dessus (tableau de bord).
class Stat extends StatelessWidget {
  final String value;
  final String label;
  final Color? valueColor;
  final IconData? icon;
  final Color? iconColor;
  const Stat(this.value, this.label, {super.key, this.valueColor, this.icon, this.iconColor});

  @override
  Widget build(BuildContext context) => Column(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) ...[
          Icon(icon, color: iconColor ?? Palette.gold, size: 26),
          const SizedBox(height: 8),
        ],
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(value,
              style: TextStyle(
                  fontSize: 24, fontWeight: FontWeight.w800, color: valueColor ?? context.colors.ink, fontFeatures: tabular)),
        ),
        const SizedBox(height: 4),
        Text(label,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: context.colors.muted, fontSize: 12.5, height: 1.25)),
      ]);
}

/// Bandeau de chiffres clés séparés par des filets verticaux. 2 par ligne sur très petit écran.
class StatRow extends StatelessWidget {
  final List<Stat> stats;
  const StatRow(this.stats, {super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Panel(
      padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 6),
      child: LayoutBuilder(builder: (context, box) {
        final perRow = box.maxWidth < 330 && stats.length > 2 ? 2 : stats.length;
        final rows = <List<Stat>>[];
        for (var i = 0; i < stats.length; i += perRow) {
          rows.add(stats.sublist(i, i + perRow > stats.length ? stats.length : i + perRow));
        }
        return Column(children: [
          for (var r = 0; r < rows.length; r++) ...[
            if (r > 0) const SizedBox(height: 16),
            IntrinsicHeight(
              child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                for (var i = 0; i < rows[r].length; i++) ...[
                  if (i > 0) VerticalDivider(width: 1, color: c.line.withAlpha(160)),
                  Expanded(child: Padding(padding: const EdgeInsets.symmetric(horizontal: 6), child: rows[r][i])),
                ],
              ]),
            ),
          ],
        ]);
      }),
    );
  }
}

/// Avatar rond en dégradé violet avec les initiales.
class Avatar extends StatelessWidget {
  final String initials;
  final double size;
  final bool highlight;
  const Avatar(this.initials, {super.key, this.size = 44, this.highlight = false});

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: highlight ? Palette.brandGradient : null,
          color: highlight ? null : Palette.violetSoft,
          border: highlight ? Border.all(color: Colors.white.withAlpha(40), width: 2) : null,
        ),
        child: Text(initials,
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: size * 0.34)),
      );
}

/// Icône (emoji) d'une catégorie dans une tuile en dégradé. [seed] choisit la couleur.
class CategoryIcon extends StatelessWidget {
  final String icon;
  final double size;
  final int? seed;
  const CategoryIcon(this.icon, {super.key, this.size = 52, this.seed});

  @override
  Widget build(BuildContext context) {
    final gradient = Palette.tileGradient(seed ?? icon.hashCode);
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        gradient: gradient,
        borderRadius: BorderRadius.circular(size * 0.3),
        boxShadow: [BoxShadow(color: gradient.colors.last.withAlpha(70), blurRadius: 14, offset: const Offset(0, 6))],
      ),
      child: Text(icon, style: TextStyle(fontSize: size * 0.48)),
    );
  }
}

/// Pastille de points violette (« 30 pts »).
class PointsPill extends StatelessWidget {
  final int points;
  final bool gold;
  const PointsPill(this.points, {super.key, this.gold = false});

  @override
  Widget build(BuildContext context) {
    final text = points.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ' ');
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: BoxDecoration(
        color: gold ? null : Palette.violetSoft,
        gradient: gold ? Palette.goldGradient : null,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text('$text pts',
          style: TextStyle(
              color: gold ? Palette.night : Colors.white, fontWeight: FontWeight.w800, fontSize: 14, fontFeatures: tabular)),
    );
  }
}

/// Rang au classement : or, argent, bronze pour le podium.
class RankBadge extends StatelessWidget {
  final int rank;
  final double size;
  const RankBadge(this.rank, {super.key, this.size = 34});

  @override
  Widget build(BuildContext context) {
    final Gradient? podium = switch (rank) {
      1 => Palette.goldGradient,
      2 => const LinearGradient(colors: [Color(0xFFE7E9F5), Color(0xFFA9AEC9)]),
      3 => const LinearGradient(colors: [Color(0xFFF0B98A), Color(0xFFC57A43)]),
      _ => null,
    };
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        gradient: podium,
        color: podium == null ? Palette.cardHigh : null,
        borderRadius: BorderRadius.circular(size * 0.32),
      ),
      child: Text('$rank',
          style: TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: size * 0.42,
            fontFeatures: tabular,
            color: podium == null ? context.colors.muted : Palette.night,
          )),
    );
  }
}

/// Petit cercle avec chevron (cartes cliquables).
class ChevronDot extends StatelessWidget {
  const ChevronDot({super.key});
  @override
  Widget build(BuildContext context) => Container(
        width: 30,
        height: 30,
        decoration: BoxDecoration(color: Palette.violetSoft, shape: BoxShape.circle),
        child: const Icon(Icons.chevron_right_rounded, color: Colors.white, size: 20),
      );
}

class LoadingView extends StatelessWidget {
  const LoadingView({super.key});
  @override
  Widget build(BuildContext context) =>
      const Center(child: Padding(padding: EdgeInsets.all(32), child: CircularProgressIndicator(color: Palette.gold)));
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
              Icon(Icons.wifi_off_rounded, size: 44, color: context.colors.muted),
              const SizedBox(height: 14),
              Text(message, textAlign: TextAlign.center, style: context.text.bodyLarge),
              const SizedBox(height: 18),
              OutlinedButton.icon(onPressed: onRetry, icon: const Icon(Icons.refresh_rounded), label: const Text('Réessayer')),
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
        padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 24),
        child: Column(children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(color: Palette.violetSoft, borderRadius: BorderRadius.circular(24)),
            child: Icon(icon, size: 34, color: Palette.gold),
          ),
          const SizedBox(height: 16),
          Text(title, style: context.text.titleMedium, textAlign: TextAlign.center),
          const SizedBox(height: 6),
          Text(message, style: TextStyle(color: context.colors.muted), textAlign: TextAlign.center),
          if (action != null) ...[
            const SizedBox(height: 18),
            GradientButton(label: action!, onPressed: onAction, expand: false),
          ],
        ]),
      );
}

/// Bouton principal en dégradé violet, avec icône et état de chargement.
class GradientButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool busy;
  final bool gold;
  final bool expand;
  const GradientButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.busy = false,
    this.gold = false,
    this.expand = true,
  });

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null && !busy;
    final fg = gold ? Palette.night : Colors.white;
    final gradient = gold ? Palette.goldGradient : Palette.brandGradient;
    final content = Row(mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
      if (busy)
        SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.6, color: fg))
      else ...[
        if (icon != null) ...[Icon(icon, color: fg, size: 22), const SizedBox(width: 10)],
        Flexible(
          child: Text(label,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: fg, fontSize: 16.5, fontWeight: FontWeight.w800)),
        ),
      ],
    ]);
    return Semantics(
      button: true,
      enabled: enabled,
      child: PressScale(
        enabled: enabled,
        child: Opacity(
          opacity: enabled || busy ? 1 : 0.45,
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: gradient,
              borderRadius: BorderRadius.circular(20),
              boxShadow: enabled
                  ? [BoxShadow(color: gradient.colors.last.withAlpha(90), blurRadius: 20, offset: const Offset(0, 8))]
                  : null,
            ),
            child: Material(
              type: MaterialType.transparency,
              child: InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: enabled ? onPressed : null,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 58),
                  child: Padding(padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14), child: Center(widthFactor: 1, child: content)),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Bouton principal avec indicateur de chargement (conservé : utilisé par les formulaires).
class BusyButton extends StatelessWidget {
  final String label;
  final bool busy;
  final VoidCallback? onPressed;
  final IconData? icon;
  const BusyButton({super.key, required this.label, required this.busy, required this.onPressed, this.icon});

  @override
  Widget build(BuildContext context) => GradientButton(label: label, busy: busy, onPressed: onPressed, icon: icon);
}

/// Logo : un « Q » dont la queue est une coche dorée.
class BrandMark extends StatelessWidget {
  final double size;
  final bool onDark;
  const BrandMark({super.key, this.size = 56, this.onDark = true});

  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size,
        child: CustomPaint(painter: _BrandPainter(Colors.white, Palette.gold)),
      );
}

/// Logo complet : marque + « Quiz » blanc + « Master » doré.
class Wordmark extends StatelessWidget {
  final double size;
  final bool showMark;
  const Wordmark({super.key, this.size = 28, this.showMark = true});

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        if (showMark) ...[BrandMark(size: size * 1.45), SizedBox(width: size * 0.35)],
        Text.rich(
          TextSpan(children: [
            const TextSpan(text: 'Quiz', style: TextStyle(color: Colors.white)),
            const TextSpan(text: 'Master', style: TextStyle(color: Palette.gold)),
          ]),
          style: TextStyle(fontSize: size, fontWeight: FontWeight.w800, letterSpacing: -0.6),
        ),
      ]);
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
