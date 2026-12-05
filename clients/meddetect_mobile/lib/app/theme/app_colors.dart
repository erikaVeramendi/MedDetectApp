import 'package:flutter/material.dart';

/// Paleta de colores oficial de MedDetect — Estética Clínica Innovadora
class AppColors {
  AppColors._();

  // ---------------------------------------------------------------------------
  // Paleta Oficial Definida (Refinada para Alto Contraste y Estética Moderna)
  // ---------------------------------------------------------------------------

  // Fondos armonizados con el Logo Oficial de MedDetect (#24CFCF -> #004D8D)
  static const Color background = Color(0xFFF0F7FA);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color surfaceBlue = Color(0xFFE6F4F9);

  // Azules y turquesas del Logo Oficial MedDetect
  static const Color skyBlue = Color(0xFFD0EDF7);
  static const Color pastelBlue = Color(0xFFA7DDF0);
  static const Color aqua = Color(0xFF24CFCF); // Turquesa pulmón izquierdo del logo

  // Colores interactivos principales (Azul clínico pulmón derecho y Cian-Turquesa)
  static const Color secondary = Color(0xFF00A8B5);
  static const Color primary = Color(0xFF005F9E); // Azul clínico profundo del logo

  // Textos
  static const Color heading = Color(0xFF0F172A);
  static const Color textSecondary = Color(0xFF475569);

  // Bordes
  static const Color border = Color(0xFFD5E6F0);

  // ---------------------------------------------------------------------------
  // Aliases y Extensiones Clínicas Armonizadas
  // ---------------------------------------------------------------------------

  // Variaciones de Primario y Secundario
  static const Color primaryDark = Color(0xFF004D8D); // Azul exacto pulmón derecho del logo
  static const Color primaryLight = pastelBlue;
  static const Color primarySubtle = surfaceBlue;

  static const Color secondaryDark = Color(0xFF005F9E);
  static const Color secondaryLight = skyBlue;
  static const Color secondarySubtle = surfaceBlue;

  // Superficies y Bordes (Aliases semánticos)
  static const Color backgroundLight = background;
  static const Color surfaceLight = surface;
  static const Color surfaceCardLight = surface;
  static const Color borderLight = border;

  // Textos (Aliases semánticos)
  static const Color textPrimaryLight = heading;
  static const Color textSecondaryLight = textSecondary;
  static const Color textMutedLight = Color(0xFF64748B);

  // Estados Clínicos y Triage
  static const Color critical = Color(0xFFE11D48); // Alerta crítica
  static const Color criticalSubtle = Color(0xFFFFF1F2);
  static const Color warning = Color(0xFFD97706); // Alerta preventiva
  static const Color warningSubtle = Color(0xFFFFFBEB);
  static const Color success = Color(0xFF0D9488); // Validación conforme / Normal
  static const Color successSubtle = Color(0xFFF0FDFA);
  static const Color info = primary;
  static const Color infoSubtle = surfaceBlue;

  // Dark Mode Surfaces (Deep Slate Navy)
  static const Color backgroundDark = Color(0xFF0F172A);
  static const Color surfaceDark = Color(0xFF1E293B);
  static const Color surfaceCardDark = Color(0xFF334155);
  static const Color borderDark = Color(0xFF475569);

  static const Color textPrimaryDark = Color(0xFFF8FAFC);
  static const Color textSecondaryDark = Color(0xFF94A3B8);
  static const Color textMutedDark = Color(0xFF64748B);

  // Grad-CAM Explicabilidad Térmica
  static const Color camHigh = Color(0xFFE11D48);
  static const Color camMedium = Color(0xFFF59E0B);
  static const Color camLow = aqua;
}
