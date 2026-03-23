import 'package:flutter/material.dart';

/// Calcule l'alignement pour le crop du viewport
///
/// Cette méthode détermine quelle portion du contenu afficher
/// en fonction de la position de cet écran dans la grille.
///
/// Exemple pour une grille 2x2:
///
/// Position (0,0) → Alignment(-1, -1) → topLeft
/// Position (0,1) → Alignment(1, -1)  → topRight
/// Position (1,0) → Alignment(-1, 1)  → bottomLeft
/// Position (1,1) → Alignment(1, 1)   → bottomRight
///
/// Formule mathématique:
/// - x = -1 à gauche, +1 à droite
/// - y = -1 en haut, +1 en bas
///
/// Pour col=0 sur 2 colonnes: x = (2 * 0 / 1) - 1 = -1 (gauche)
/// Pour col=1 sur 2 colonnes: x = (2 * 1 / 1) - 1 = +1 (droite)

class ScreenPositionModel {
  final int row;
  final int col;
  final int position;

  ScreenPositionModel({
    required this.row,
    required this.col,
    required this.position,
  });

  factory ScreenPositionModel.fromJson(Map<String, dynamic> json) {
    return ScreenPositionModel(
      row: json['row'] ?? 0,
      col: json['col'] ?? 0,
      position: json['position'] ?? 0,
    );
  }

  Alignment getAlignment(int totalRows, int totalCols) {
    // Cas spréciaux: une seule ligne ou une seule colonne

    double x = 0;
    double y = 0;

    // Position horizontale 'x'
    // unse seule colonne = centré

    if (totalCols > 1) {
      x = (2 * col / (totalCols - 1)) - 1;
    }

    // Position verticale 'y'
    // une seule ligne = centré

    if (totalRows > 1) {
      y = (2 * row / (totalRows - 1)) - 1;
    }

    return Alignment(x, y);
  }
}
