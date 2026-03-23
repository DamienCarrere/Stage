import 'package:flutter/material.dart';

/// Widget qui affiche une portion du contenu selon la position dans le wall.
///
/// Principe: le child est rendu à la taille du viewport (pas du wall entier),
/// puis mis à l'échelle et translaté visuellement via Transform.
/// Ainsi le GPU ne crée qu'une surface viewport (ex: 1920×1080), pas full-wall
/// (ex: 5760×1080), ce qui est essentiel pour les vidéos sur hardware limité.
class WallViewportWrapper extends StatelessWidget {
  final int rows;
  final int columns;
  final Alignment alignment;
  final Widget child;

  const WallViewportWrapper({
    super.key,
    required this.rows,
    required this.columns,
    required this.alignment,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final viewportWidth = constraints.maxWidth;
        final viewportHeight = constraints.maxHeight;

        final fullWidth = viewportWidth * columns;
        final fullHeight = viewportHeight * rows;

        // Décalage pour montrer la bonne portion du wall après mise à l'échelle.
        // alignment.x ∈ [-1, 1] → translateX ∈ [0, -(fullWidth - viewportWidth)]
        final translateX =
            -(alignment.x + 1) / 2 * (fullWidth - viewportWidth);
        final translateY =
            -(alignment.y + 1) / 2 * (fullHeight - viewportHeight);

        return ClipRect(
          child: Transform.translate(
            offset: Offset(translateX, translateY),
            child: Transform.scale(
              scaleX: columns.toDouble(),
              scaleY: rows.toDouble(),
              alignment: Alignment.topLeft,
              child: SizedBox(
                width: viewportWidth,
                height: viewportHeight,
                child: child,
              ),
            ),
          ),
        );
      },
    );
  }
}
