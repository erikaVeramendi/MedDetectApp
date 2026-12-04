import 'dart:typed_data';
import 'package:flutter/material.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_typography.dart';

class GradCamViewer extends StatefulWidget {
  final double initialOpacity;
  final bool showBoundingBox;
  final String pathologyKey;
  final String roiLabel;
  final List<double> roiBox; // [left, top, right, bottom] normalized 0..1
  final List<double>? detectedRoiBox; // [x1, y1, x2, y2] real from backend
  final List<double>? secondaryRoiBox;
  final Uint8List? uploadedPngBytes;
  final Uint8List? gradcamOverlayBytes;
  final String? imageUrl;
  final String? gradcamUrl;
  final String? badgeTitle;
  final VoidCallback? onUploadTap;

  const GradCamViewer({
    super.key,
    this.initialOpacity = 0.65,
    this.showBoundingBox = true,
    this.pathologyKey = 'NEUMONIA',
    this.roiLabel = 'ROI: Lóbulo Inferior Der.',
    this.roiBox = const [0.19, 0.48, 0.46, 0.76],
    this.detectedRoiBox,
    this.secondaryRoiBox,
    this.uploadedPngBytes,
    this.gradcamOverlayBytes,
    this.imageUrl,
    this.gradcamUrl,
    this.badgeTitle,
    this.onUploadTap,
  });

  @override
  State<GradCamViewer> createState() => _GradCamViewerState();
}

class _GradCamViewerState extends State<GradCamViewer> {
  late double _opacity;
  late bool _showRoi;
  bool _invertColors = false;
  bool _bolivianClaheEnabled = true;

  @override
  void initState() {
    super.initState();
    _opacity = widget.initialOpacity;
    _showRoi = widget.showBoundingBox;
  }

  String _resolveUrl(String url) {
    if (url.startsWith('http://') || url.startsWith('https://') || url.startsWith('data:')) {
      return url;
    }
    return 'http://localhost:8000${url.startsWith('/') ? '' : '/'}$url';
  }

  @override
  Widget build(BuildContext context) {
    final hasRealImage = widget.uploadedPngBytes != null ||
        (widget.imageUrl != null && widget.imageUrl!.trim().isNotEmpty);
    final hasRealGradCam = widget.gradcamOverlayBytes != null ||
        (widget.gradcamUrl != null && widget.gradcamUrl!.trim().isNotEmpty);
    final activeRoiBox = (widget.detectedRoiBox != null && widget.detectedRoiBox!.length == 4)
        ? widget.detectedRoiBox!
        : widget.roiBox;

    ColorFilter? activeColorFilter;
    if (_invertColors) {
      activeColorFilter = const ColorFilter.matrix(<double>[
        -1, 0, 0, 0, 255,
        0, -1, 0, 0, 255,
        0, 0, -1, 0, 255,
        0, 0, 0, 1, 0,
      ]);
    } else if (_bolivianClaheEnabled) {
      activeColorFilter = const ColorFilter.matrix(<double>[
        1.25, 0, 0, 0, -18,
        0, 1.25, 0, 0, -18,
        0, 0, 1.15, 0, -25,
        0, 0, 0, 1, 0,
      ]);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Barra Superior Fuera del Stack Radiológico (nunca cubre los vértices pulmonares)
        Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: const Color(0xFF0F172A),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFF334155)),
          ),
          child: Row(
            children: [
              Icon(
                hasRealImage ? Icons.verified_rounded : Icons.cloud_upload_outlined,
                color: hasRealImage ? const Color(0xFF38BDF8) : const Color(0xFF94A3B8),
                size: 16,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  hasRealImage
                      ? (widget.badgeTitle ??
                          (_bolivianClaheEnabled
                              ? 'PNG Estándar • Filtro CLAHE Boliviano Activo'
                              : 'PNG Estándar • Placa Original Sin Filtro'))
                      : 'Visor Radiológico MedDetect • Esperando archivo real (PNG, JPEG o DICOM)',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    fontFamily: AppTypography.fontFamily,
                  ),
                ),
              ),
              if (hasRealGradCam)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0D9488).withValues(alpha: 0.25),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFF2DD4BF)),
                  ),
                  child: const Text(
                    'Grad-CAM Píxel Real',
                    style: TextStyle(
                      color: Color(0xFF2DD4BF),
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
            ],
          ),
        ),

        // Visor Radiológico PNG Estándar + CLAHE Boliviano + Grad-CAM Real
        Expanded(
          child: Container(
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: const Color(0xFF070B14),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFF1E293B), width: 1.5),
            ),
            child: !hasRealImage
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(28),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(18),
                            decoration: BoxDecoration(
                              color: const Color(0xFF1E293B),
                              shape: BoxShape.circle,
                              border: Border.all(color: const Color(0xFF334155), width: 1.5),
                            ),
                            child: const Icon(
                              Icons.add_photo_alternate_outlined,
                              size: 42,
                              color: Color(0xFF38BDF8),
                            ),
                          ),
                          const SizedBox(height: 16),
                          const Text(
                            'Suba o seleccione una radiografía real (PNG, JPEG o DICOM) para ejecutar la inferencia y el mapa Grad-CAM',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: Color(0xFFE2E8F0),
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              height: 1.45,
                            ),
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            'El motor de visión IA (:8001) aplicará normalización CLAHE Boliviano, calculará las probabilidades de las 12 patologías respiratorias y generará el mapa térmico Grad-CAM sobre los píxeles reales.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: Color(0xFF94A3B8),
                              fontSize: 12,
                              height: 1.4,
                            ),
                          ),
                          if (widget.onUploadTap != null) ...[
                            const SizedBox(height: 18),
                            ElevatedButton.icon(
                              onPressed: widget.onUploadTap,
                              icon: const Icon(Icons.upload_file_rounded, size: 18),
                              label: const Text('Seleccionar Radiografía Ahora'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF0D9488),
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  )
                : LayoutBuilder(
                    builder: (context, constraints) {
                      final w = constraints.maxWidth;
                      final h = constraints.maxHeight;
                      final roiLeft = w * activeRoiBox[0].clamp(0.0, 0.95);
                      final roiTop = h * activeRoiBox[1].clamp(0.0, 0.95);
                      final roiWidth = (w * (activeRoiBox[2] - activeRoiBox[0])).clamp(24.0, w - roiLeft);
                      final roiHeight = (h * (activeRoiBox[3] - activeRoiBox[1])).clamp(24.0, h - roiTop);

                      Widget baseImageWidget;
                      if (widget.uploadedPngBytes != null) {
                        baseImageWidget = Image.memory(
                          widget.uploadedPngBytes!,
                          fit: BoxFit.contain,
                        );
                      } else {
                        baseImageWidget = Image.network(
                          _resolveUrl(widget.imageUrl!),
                          fit: BoxFit.contain,
                          errorBuilder: (ctx, err, st) => const Center(
                            child: Text(
                              'No se pudo cargar la imagen desde el servidor (:8000)',
                              style: TextStyle(color: Color(0xFF94A3B8), fontSize: 12),
                            ),
                          ),
                        );
                      }

                      if (activeColorFilter != null) {
                        baseImageWidget = ColorFiltered(
                          colorFilter: activeColorFilter,
                          child: baseImageWidget,
                        );
                      }

                      return Stack(
                        fit: StackFit.expand,
                        children: [
                          // 1. Radiografía Real (Bytes en memoria o URL de PostgreSQL/Core API)
                          baseImageWidget,

                          // 2. Mapa de Activación Píxel a Píxel Real Grad-CAM (:8001 / :8000)
                          if (_opacity > 0.01 && hasRealGradCam)
                            Opacity(
                              opacity: _opacity,
                              child: widget.gradcamOverlayBytes != null
                                  ? Image.memory(
                                      widget.gradcamOverlayBytes!,
                                      fit: BoxFit.contain,
                                    )
                                  : Image.network(
                                      _resolveUrl(widget.gradcamUrl!),
                                      fit: BoxFit.contain,
                                      errorBuilder: (_, _, _) => const SizedBox.shrink(),
                                    ),
                            ),

                          // 3. Recuadro Delimitador ROI Detectado por el Backend
                          if (_showRoi && (widget.detectedRoiBox != null || hasRealImage))
                            Positioned(
                              left: roiLeft,
                              top: roiTop,
                              width: roiWidth,
                              height: roiHeight,
                              child: IgnorePointer(
                                child: Container(
                                  decoration: BoxDecoration(
                                    border: Border.all(color: const Color(0xFFFACC15), width: 2),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Align(
                                    alignment: Alignment.topLeft,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                                      decoration: const BoxDecoration(
                                        color: Color(0xFFFACC15),
                                        borderRadius: BorderRadius.only(
                                          topLeft: Radius.circular(7),
                                          bottomRight: Radius.circular(7),
                                        ),
                                      ),
                                      child: Text(
                                        widget.roiLabel,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w800,
                                          color: Color(0xFF0F172A),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      );
                    },
                  ),
          ),
        ),

        const SizedBox(height: 12),

        // Barra de Controles Radiológicos (100% Responsive sin overflow)
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.borderLight),
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final isCompact = constraints.maxWidth < 560;
              final sliderRow = Row(
                children: [
                  const Icon(Icons.layers_rounded, size: 18, color: AppColors.primary),
                  const SizedBox(width: 8),
                  const Text(
                    'Grad-CAM:',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                  Expanded(
                    child: SliderTheme(
                      data: SliderTheme.of(context).copyWith(
                        trackHeight: 4,
                        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
                        overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
                      ),
                      child: Slider(
                        value: _opacity,
                        min: 0.0,
                        max: 1.0,
                        activeColor: AppColors.primary,
                        onChanged: (val) => setState(() => _opacity = val),
                      ),
                    ),
                  ),
                  Text(
                    '${(_opacity * 100).toInt()}%',
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
                  ),
                ],
              );

              final chipsRow = Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  FilterChip(
                    label: const Text('CLAHE Bolivia', style: TextStyle(fontSize: 11.5)),
                    selected: _bolivianClaheEnabled,
                    visualDensity: VisualDensity.compact,
                    onSelected: (val) => setState(() => _bolivianClaheEnabled = val),
                  ),
                  FilterChip(
                    label: const Text('Región ROI', style: TextStyle(fontSize: 11.5)),
                    selected: _showRoi,
                    visualDensity: VisualDensity.compact,
                    onSelected: (val) => setState(() => _showRoi = val),
                  ),
                  IconButton(
                    icon: Icon(
                      _invertColors ? Icons.invert_colors : Icons.invert_colors_off,
                      size: 19,
                      color: AppColors.textSecondaryLight,
                    ),
                    constraints: const BoxConstraints(),
                    padding: const EdgeInsets.all(6),
                    tooltip: 'Invertir Polaridad Radiológica',
                    onPressed: () => setState(() => _invertColors = !_invertColors),
                  ),
                ],
              );

              if (isCompact) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    sliderRow,
                    const SizedBox(height: 6),
                    chipsRow,
                  ],
                );
              }

              return Row(
                children: [
                  Expanded(child: sliderRow),
                  const SizedBox(width: 12),
                  chipsRow,
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}
