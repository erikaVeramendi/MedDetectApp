import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meddetect_web/app/app.dart';

void main() {
  testWidgets('MedDetect web smoke test (Desktop 1280x800)', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    await tester.pumpWidget(const MedDetectWebApp());
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(MedDetectWebApp), findsOneWidget);
  });

  testWidgets('MedDetect web smoke test (Compact 800x600)', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    await tester.pumpWidget(const MedDetectWebApp());
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(MedDetectWebApp), findsOneWidget);
  });

  testWidgets('MedDetect laboratory role switch and navigation test', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    await tester.pumpWidget(const MedDetectWebApp());
    await tester.pump(const Duration(milliseconds: 500));

    // Tap Lab switcher button in sidebar
    final labButton = find.text('Lab');
    expect(labButton, findsOneWidget);
    await tester.tap(labButton);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));

    // Verify Laboratory Dashboard is displayed with clean labels
    expect(find.text('Panel de Control de Laboratorio'), findsOneWidget);
    expect(find.text('Solicitudes pendientes'), findsOneWidget);
    expect(find.text('Estudios en proceso'), findsOneWidget);
    expect(find.text('Por validar'), findsOneWidget);
    expect(find.text('Con incidencias'), findsOneWidget);

    // Verify exact metric figures
    expect(find.text('12'), findsWidgets);
    expect(find.text('8'), findsWidgets);
    expect(find.text('5'), findsWidgets);
    expect(find.text('2'), findsWidgets);
  });

  testWidgets('MedDetect patient role switch and navigation test', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    await tester.pumpWidget(const MedDetectWebApp());
    await tester.pump(const Duration(milliseconds: 500));

    // Tap Paciente switcher button in sidebar
    final patientButton = find.text('Paciente');
    expect(patientButton, findsOneWidget);
    await tester.tap(patientButton);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));

    // Verify Patient Home Screen is displayed
    expect(find.text('Portal del Paciente'), findsWidgets);
    expect(find.text('Mis estudios'), findsWidgets);
    expect(find.text('Mi evolución'), findsWidgets);
    expect(find.text('Mis documentos'), findsWidgets);
    expect(find.text('Mis consultas'), findsWidgets);

    // Verify MedDetect Assistant button is present
    expect(find.text('Asistente'), findsOneWidget);

    // Verify Mi Avatar option is present and can navigate
    expect(find.text('Mi Avatar'), findsWidgets);
    await tester.tap(find.text('Mi Avatar').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('Tu compañero interactivo de salud respiratoria y bienestar'), findsOneWidget);
    expect(find.text('Pulmi'), findsWidgets);
    expect(find.text('Respira conmigo'), findsOneWidget);

    // Unmount cleanly to cancel timers
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('MedDetect administrator role switch and navigation test', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    await tester.pumpWidget(const MedDetectWebApp());
    await tester.pump(const Duration(milliseconds: 500));

    // Tap Admin switcher button in sidebar
    final adminButton = find.text('Admin');
    expect(adminButton, findsOneWidget);
    await tester.tap(adminButton);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));

    // Verify Admin Dashboard is displayed with clean labels (no numbers like "01.", "02.")
    expect(find.text('Panel de Control Institucional'), findsOneWidget);
    expect(find.text('Usuarios en Plataforma'), findsOneWidget);
    expect(find.text('Componentes Técnicos'), findsOneWidget);
    expect(find.text('Procesamiento de IA'), findsOneWidget);
    // Verify admin options in sidebar (no numbers)
    expect(find.text('Panel de Control'), findsWidgets);
    expect(find.text('Gestión de Usuarios'), findsWidgets);
    expect(find.text('Roles y Permisos'), findsWidgets);
    expect(find.text('Instituciones y Centros'), findsWidgets);

    // Tap Gestión de Usuarios
    await tester.tap(find.text('Gestión de Usuarios').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('Gestión de Cuentas y Control de Accesos'), findsOneWidget);
    expect(find.text('Registrar Nuevo Usuario'), findsOneWidget);
  });
}

