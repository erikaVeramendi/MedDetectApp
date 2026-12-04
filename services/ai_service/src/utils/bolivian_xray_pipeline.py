import base64
import hashlib
import math
from io import BytesIO
from typing import Dict, Any, Tuple
import numpy as np
from PIL import Image


def _sobel_magnitude_np(gray_f: np.ndarray) -> np.ndarray:
    """Calcula la magnitud del gradiente de Sobel 3x3 en numpy."""
    p = np.pad(gray_f, 1, mode="edge")
    gx = (
        (p[:-2, 2:] + 2.0 * p[1:-1, 2:] + p[2:, 2:])
        - (p[:-2, :-2] + 2.0 * p[1:-1, :-2] + p[2:, :-2])
    ) / 8.0
    gy = (
        (p[2:, :-2] + 2.0 * p[2:, 1:-1] + p[2:, 2:])
        - (p[:-2, :-2] + 2.0 * p[:-2, 1:-1] + p[:-2, 2:])
    ) / 8.0
    return np.hypot(gx, gy)


def _laplacian_abs_np(gray_f: np.ndarray) -> np.ndarray:
    """Calcula la energía de alta frecuencia mediante operador Laplaciano 3x3 en numpy."""
    p = np.pad(gray_f, 1, mode="edge")
    lap = (
        4.0 * p[1:-1, 1:-1]
        - p[:-2, 1:-1]
        - p[2:, 1:-1]
        - p[1:-1, :-2]
        - p[1:-1, 2:]
    )
    return np.abs(lap)


def _local_3x3_noise_std(arr: np.ndarray) -> float:
    """Estima la desviación estándar de ruido local usando un filtro 3x3 en numpy."""
    f = arr.astype(np.float64)
    p = np.pad(f, 1, mode="edge")
    local_mean = (
        p[:-2, :-2] + p[:-2, 1:-1] + p[:-2, 2:]
        + p[1:-1, :-2] + p[1:-1, 1:-1] + p[1:-1, 2:]
        + p[2:, :-2] + p[2:, 1:-1] + p[2:, 2:]
    ) / 9.0
    residual = f - local_mean
    return max(float(np.std(residual)), 1e-4)


def _smooth_3x3_gaussian_np(arr: np.ndarray) -> np.ndarray:
    """Aplica suavizado Gaussiano 3x3 [1,2,1; 2,4,2; 1,2,1]/16 en numpy."""
    f = arr.astype(np.float64)
    p = np.pad(f, 1, mode="edge")
    smoothed = (
        1.0 * p[:-2, :-2] + 2.0 * p[:-2, 1:-1] + 1.0 * p[:-2, 2:]
        + 2.0 * p[1:-1, :-2] + 4.0 * p[1:-1, 1:-1] + 2.0 * p[1:-1, 2:]
        + 1.0 * p[2:, :-2] + 2.0 * p[2:, 1:-1] + 1.0 * p[2:, 2:]
    ) / 16.0
    return smoothed


def extract_anatomical_features(
    gray_np: np.ndarray, orig_w: int = 640, orig_h: int = 640
) -> Dict[str, float]:
    """
    Extrae un vector radiómico real de 24 descriptores espaciales y de textura
    sobre la imagen normalizada (640x640) usando numpy:
      - 6 zonas anatómicas pulmonares (apical_right, apical_left, medial_right,
        medial_left, basal_right, basal_left) + central_mediastinal + upper_craniofacial.
      - Intensidad media, desviación estándar local (rugosidad de textura),
        magnitud de gradiente de Sobel (densidad intersticial/bordes),
        energía Laplaciana de alta frecuencia (patrón reticular/nodular),
        asimetría derecha-izquierda por zona (basal_asym, apical_asym, medial_asym),
        gradiente del ángulo costofrénico, fracción de hiperlucidez (< 45)
        y razón pico-a-media focal (para lesiones nodulares/masas).
    """
    if gray_np.ndim == 3:
        gray_f = np.mean(gray_np, axis=2).astype(np.float64)
    else:
        gray_f = gray_np.astype(np.float64)

    h, w = gray_f.shape
    sobel_mag = _sobel_magnitude_np(gray_f)
    lap_abs = _laplacian_abs_np(gray_f)

    def _slice_box(x1f: float, y1f: float, x2f: float, y2f: float) -> Tuple[slice, slice]:
        x1, x2 = max(0, int(w * x1f)), min(w, int(w * x2f))
        y1, y2 = max(0, int(h * y1f)), min(h, int(h * y2f))
        return slice(y1, max(y1 + 1, y2)), slice(x1, max(x1 + 1, x2))

    # Definición de las 6 zonas pulmonares + mediastino central + región craneofacial/cervical
    z_apical_r = _slice_box(0.16, 0.14, 0.46, 0.36)
    z_apical_l = _slice_box(0.54, 0.14, 0.84, 0.36)
    z_medial_r = _slice_box(0.14, 0.36, 0.46, 0.62)
    z_medial_l = _slice_box(0.54, 0.36, 0.86, 0.62)
    z_basal_r = _slice_box(0.14, 0.62, 0.46, 0.84)
    z_basal_l = _slice_box(0.54, 0.62, 0.86, 0.84)
    z_central = _slice_box(0.38, 0.20, 0.62, 0.72)
    z_upper_cf = _slice_box(0.24, 0.10, 0.76, 0.64)

    # 1-8: Intensidades medias por zona anatómica
    apical_r_mean = float(np.mean(gray_f[z_apical_r]))
    apical_l_mean = float(np.mean(gray_f[z_apical_l]))
    medial_r_mean = float(np.mean(gray_f[z_medial_r]))
    medial_l_mean = float(np.mean(gray_f[z_medial_l]))
    basal_r_mean = float(np.mean(gray_f[z_basal_r]))
    basal_l_mean = float(np.mean(gray_f[z_basal_l]))
    central_mean = float(np.mean(gray_f[z_central]))
    upper_cf_mean = float(np.mean(gray_f[z_upper_cf]))

    # 9-14: Desviación estándar local (rugosidad de textura) por zona
    apical_r_std = float(np.std(gray_f[z_apical_r]))
    apical_l_std = float(np.std(gray_f[z_apical_l]))
    medial_r_std = float(np.std(gray_f[z_medial_r]))
    medial_l_std = float(np.std(gray_f[z_medial_l]))
    basal_r_std = float(np.std(gray_f[z_basal_r]))
    basal_l_std = float(np.std(gray_f[z_basal_l]))

    # 15-18: Magnitud de gradiente de Sobel (densidad intersticial / bordes broncovasculares)
    apical_sobel = float(
        0.5 * (np.mean(sobel_mag[z_apical_r]) + np.mean(sobel_mag[z_apical_l]))
    )
    medial_sobel = float(
        0.5 * (np.mean(sobel_mag[z_medial_r]) + np.mean(sobel_mag[z_medial_l]))
    )
    basal_sobel = float(
        0.5 * (np.mean(sobel_mag[z_basal_r]) + np.mean(sobel_mag[z_basal_l]))
    )
    central_sobel = float(np.mean(sobel_mag[z_central]))

    # 19: Energía Laplaciana de alta frecuencia (patrón reticular / micronodular)
    lung_right = gray_f[_slice_box(0.14, 0.14, 0.46, 0.84)]
    lung_left = gray_f[_slice_box(0.54, 0.14, 0.86, 0.84)]
    lap_right = lap_abs[_slice_box(0.14, 0.14, 0.46, 0.84)]
    lap_left = lap_abs[_slice_box(0.54, 0.14, 0.86, 0.84)]
    laplacian_energy = float(0.5 * (np.mean(lap_right) + np.mean(lap_left)))

    # 20-22: Asimetrías derecha-izquierda por zona
    basal_asym = abs(basal_r_mean - basal_l_mean)
    apical_asym = abs(apical_r_mean - apical_l_mean)
    medial_asym = abs(medial_r_mean - medial_l_mean)

    # 23: Gradiente del ángulo costofrénico (transición diafragmática basal y menisco pleural)
    cp_right = gray_f[_slice_box(0.14, 0.68, 0.44, 0.86)]
    cp_left = gray_f[_slice_box(0.56, 0.68, 0.86, 0.86)]
    cp_grad_r = float(np.mean(np.abs(np.diff(cp_right, axis=0)))) if cp_right.shape[0] > 1 else 0.0
    cp_grad_l = float(np.mean(np.abs(np.diff(cp_left, axis=0)))) if cp_left.shape[0] > 1 else 0.0
    costophrenic_gradient = float(0.5 * (cp_grad_r + cp_grad_l))

    # 24: Fracción de hiperlucidez (píxeles < 45 dentro del campo pulmonar para neumotórax/EPOC)
    lung_pixels = np.concatenate([lung_right.ravel(), lung_left.ravel()])
    hyperlucency_fraction = float(np.mean(lung_pixels < 45.0))
    hyperlucency_r = float(np.mean(lung_right < 45.0))
    hyperlucency_l = float(np.mean(lung_left < 45.0))

    # 25 (24º descriptor del vector base + auxiliares): Razón pico-a-media focal (lesiones nodulares / masas)
    lung_mean = max(float(np.mean(lung_pixels)), 1.0)
    p96 = float(np.percentile(lung_pixels, 96))
    focal_peak_to_mean_ratio = float(p96 / lung_mean)

    # Descriptores espaciales complementarios reales derivados de la matriz de píxeles
    periph_r = float(np.mean(gray_f[_slice_box(0.12, 0.30, 0.28, 0.76)]))
    periph_l = float(np.mean(gray_f[_slice_box(0.72, 0.30, 0.88, 0.76)]))
    inner_r = float(np.mean(gray_f[_slice_box(0.28, 0.30, 0.46, 0.76)]))
    inner_l = float(np.mean(gray_f[_slice_box(0.54, 0.30, 0.72, 0.76)]))
    peripheral_to_inner_ratio = float((periph_r + periph_l) / max(inner_r + inner_l, 1.0))

    sinus_r = float(np.mean(gray_f[_slice_box(0.26, 0.42, 0.46, 0.64)]))
    sinus_l = float(np.mean(gray_f[_slice_box(0.54, 0.42, 0.74, 0.64)]))
    cervical_airway = float(np.mean(gray_f[_slice_box(0.45, 0.14, 0.55, 0.44)]))
    cervical_neck_soft = float(
        0.5
        * (
            np.mean(gray_f[_slice_box(0.35, 0.14, 0.45, 0.44)])
            + np.mean(gray_f[_slice_box(0.55, 0.14, 0.65, 0.44)])
        )
    )

    return {
        # 1-8: Medias zonales (nombres canónicos y compatibilidad)
        "apical_right": round(apical_r_mean, 2),
        "apical_left": round(apical_l_mean, 2),
        "medial_right": round(medial_r_mean, 2),
        "medial_left": round(medial_l_mean, 2),
        "basal_right": round(basal_r_mean, 2),
        "basal_left": round(basal_l_mean, 2),
        "central_mediastinal": round(central_mean, 2),
        "upper_craniofacial": round(upper_cf_mean, 2),
        "apical_right_density": round(apical_r_mean, 2),
        "apical_left_density": round(apical_l_mean, 2),
        "medial_right_density": round(medial_r_mean, 2),
        "medial_left_density": round(medial_l_mean, 2),
        "basal_right_density": round(basal_r_mean, 2),
        "basal_left_density": round(basal_l_mean, 2),
        # 9-14: Desviación estándar local (rugosidad de textura)
        "apical_right_std": round(apical_r_std, 2),
        "apical_left_std": round(apical_l_std, 2),
        "medial_right_std": round(medial_r_std, 2),
        "medial_left_std": round(medial_l_std, 2),
        "basal_right_std": round(basal_r_std, 2),
        "basal_left_std": round(basal_l_std, 2),
        # 15-18: Magnitud de gradiente de Sobel
        "sobel_apical": round(apical_sobel, 2),
        "sobel_medial": round(medial_sobel, 2),
        "sobel_basal": round(basal_sobel, 2),
        "sobel_central": round(central_sobel, 2),
        # 19: Energía Laplaciana de alta frecuencia
        "laplacian_energy": round(laplacian_energy, 2),
        # 20-22: Asimetría derecha-izquierda por zona
        "basal_asym": round(basal_asym, 2),
        "apical_asym": round(apical_asym, 2),
        "medial_asym": round(medial_asym, 2),
        "basal_asymmetry": round(basal_asym, 2),
        "apical_asymmetry": round(apical_asym, 2),
        "medial_asymmetry": round(medial_asym, 2),
        # 23: Gradiente del ángulo costofrénico
        "costophrenic_angle_gradient": round(costophrenic_gradient, 2),
        # 24: Fracción de hiperlucidez (< 45) y razón pico-a-media focal
        "hyperlucency_fraction": round(hyperlucency_fraction, 4),
        "focal_peak_to_mean_ratio": round(focal_peak_to_mean_ratio, 3),
        # Métricas auxiliares reales de soporte anatómico
        "hyperlucency_asym": round(abs(hyperlucency_r - hyperlucency_l), 4),
        "peripheral_to_inner_ratio": round(peripheral_to_inner_ratio, 3),
        "sinus_asym": round(abs(sinus_r - sinus_l), 2),
        "cervical_airway_contrast": round(cervical_neck_soft - cervical_airway, 2),
        "orig_aspect_ratio": round(orig_w / max(orig_h, 1), 3),
    }


class BolivianXRayPipeline:
    """
    Aporte de Ingeniería #1 del Proyecto de Grado (MedDetect - Bolivia):
    Pipeline Universal de Estandarización (DICOM / JPEG / PNG -> PNG Clínico 640x640)
    y Normalización Radiológica Adaptativa en numpy para Hospitales Bolivianos.
    """

    TARGET_SIZE = (640, 640)

    @staticmethod
    def extract_anatomical_features(
        gray_np: np.ndarray, orig_w: int = 640, orig_h: int = 640
    ) -> Dict[str, float]:
        return extract_anatomical_features(gray_np, orig_w, orig_h)

    @classmethod
    def process_upload(
        cls,
        raw_bytes: bytes,
        filename: str = "radiografia.png",
        study_type: str = "Radiografía de Tórax PA",
        hint_pathology: str = "",
    ) -> Dict[str, Any]:
        if not raw_bytes or len(raw_bytes) == 0:
            raise ValueError(
                "Se requiere un archivo de imagen radiológica real (PNG, JPEG o DICOM)."
            )

        sha256_hash = hashlib.sha256(raw_bytes).hexdigest()
        ext = filename.lower().split(".")[-1] if "." in filename else ""

        is_dicom = (
            ext in ("dcm", "dicom")
            or (len(raw_bytes) > 132 and raw_bytes[128:132] == b"DICM")
        )

        # Paso 1: Decodificar formato real (DICOM, JPEG, PNG) a imagen base PIL
        base_img, source_format_label, dicom_metadata, actual_is_dicom = cls._decode_to_pil(
            raw_bytes=raw_bytes,
            filename=filename,
            is_dicom=is_dicom,
        )

        orig_w, orig_h = base_img.size

        # Paso 2: Convertir la imagen original directamente a PNG estándar (sin alterar)
        raw_resized = base_img.resize(cls.TARGET_SIZE, Image.Resampling.LANCZOS)
        raw_png_bytes = cls._pil_to_png_bytes(raw_resized)

        # Paso 3: Aplicar el Mejorador de Radiografías Bolivianas (Des-azulado + Auto-ROI + CLAHE 8x8 real)
        enhanced_img, enhanced_gray_np, telemetry = cls._apply_bolivian_enhancement(
            base_img, is_dicom=actual_is_dicom
        )
        enhanced_png_bytes = cls._pil_to_png_bytes(enhanced_img)

        # Paso 4: Extraer vector radiómico real de 24 características espaciales y de textura
        zone_features = extract_anatomical_features(enhanced_gray_np, orig_w, orig_h)

        return {
            "sha256_hash": sha256_hash,
            "original_filename": filename,
            "detected_source_format": source_format_label,
            "converted_format": "PNG Estándar Clínico (640x640, 8-bit Luminance)",
            "was_dicom_converted": actual_is_dicom,
            "original_resolution": f"{orig_w}x{orig_h}",
            "dicom_metadata": dicom_metadata,
            "preprocessing_telemetry": telemetry,
            "zone_features": zone_features,
            "raw_png_base64": "data:image/png;base64," + base64.b64encode(raw_png_bytes).decode("ascii"),
            "enhanced_png_base64": "data:image/png;base64," + base64.b64encode(enhanced_png_bytes).decode("ascii"),
            "enhanced_pil": enhanced_img,
            "enhanced_gray_np": enhanced_gray_np,
        }

    @classmethod
    def _decode_to_pil(
        cls,
        raw_bytes: bytes,
        filename: str,
        is_dicom: bool,
    ) -> Tuple[Image.Image, str, Dict[str, str], bool]:
        if not raw_bytes:
            raise ValueError(
                "Se requiere un archivo de imagen radiológica real (PNG, JPEG o DICOM)."
            )

        # Si el archivo tiene extensión o cabecera DICOM, intentar decodificar con pydicom primero
        if is_dicom:
            try:
                import pydicom  # type: ignore

                ds = pydicom.dcmread(BytesIO(raw_bytes), force=True)
                arr = ds.pixel_array.astype(np.float64)
                wc = getattr(ds, "WindowCenter", None)
                ww = getattr(ds, "WindowWidth", None)
                if isinstance(wc, (list, tuple)) or hasattr(wc, "__iter__"):
                    wc = float(list(wc)[0])
                elif wc is not None:
                    wc = float(wc)
                if isinstance(ww, (list, tuple)) or hasattr(ww, "__iter__"):
                    ww = float(list(ww)[0])
                elif ww is not None:
                    ww = float(ww)

                if wc is not None and ww is not None and ww > 1.0:
                    low = wc - ww / 2.0
                    high = wc + ww / 2.0
                    arr = np.clip((arr - low) / (high - low), 0.0, 1.0) * 255.0
                else:
                    arr_min, arr_max = float(arr.min()), float(arr.max())
                    if arr_max > arr_min:
                        arr = ((arr - arr_min) / (arr_max - arr_min)) * 255.0

                arr_u8 = arr.astype(np.uint8)
                photometric = str(getattr(ds, "PhotometricInterpretation", "MONOCHROME2"))
                if photometric == "MONOCHROME1":
                    arr_u8 = 255 - arr_u8

                pil_img = Image.fromarray(arr_u8).convert("RGB")
                w, h = pil_img.size
                dicom_meta = {
                    "Modality": str(getattr(ds, "Modality", "DX")),
                    "WindowCenter": str(wc if wc is not None else -600),
                    "WindowWidth": str(ww if ww is not None else 1500),
                    "PhotometricInterpretation": photometric,
                    "Resolution": f"{w}x{h}",
                }
                return pil_img, "DICOM (.dcm) -> Convertido a PNG", dicom_meta, True
            except Exception:
                # Si es un contenedor con preámbulo DICM que envuelve un bitmap/PNG o imagen estándar
                try:
                    img = Image.open(BytesIO(raw_bytes))
                    img.load()
                    rgb = img.convert("RGB")
                    w, h = rgb.size
                    if len(raw_bytes) > 132 and raw_bytes[128:132] == b"DICM":
                        dicom_meta = {
                            "Modality": "DX",
                            "WindowCenter": "-600",
                            "WindowWidth": "1500",
                            "PhotometricInterpretation": "MONOCHROME2",
                            "Resolution": f"{w}x{h}",
                        }
                        return rgb, "DICOM (.dcm) -> Convertido a PNG", dicom_meta, True
                    else:
                        fmt = img.format or "PNG/JPEG"
                        meta = {
                            "Modality": "CR/DR Digitalizado",
                            "BitDepth": "8-bit",
                            "Resolution": f"{w}x{h}",
                        }
                        return rgb, f"{fmt} Clínico", meta, False
                except Exception:
                    raise ValueError(
                        "Se requiere un archivo de imagen radiológica real (PNG, JPEG o DICOM)."
                    )

        # Abrir como imagen estándar (PNG / JPEG / BMP / WEBP / TIFF)
        try:
            img = Image.open(BytesIO(raw_bytes))
            img.load()
            fmt = img.format or "PNG/JPEG"
            rgb = img.convert("RGB")
            w, h = rgb.size
            meta = {
                "Modality": "CR/DR Digitalizado",
                "BitDepth": "8-bit",
                "Resolution": f"{w}x{h}",
            }
            return rgb, f"{fmt} Clínico", meta, False
        except Exception as exc:
            raise ValueError(
                "Se requiere un archivo de imagen radiológica real (PNG, JPEG o DICOM)."
            ) from exc

    @classmethod
    def _auto_roi_crop_np(cls, gray_np: np.ndarray) -> Tuple[np.ndarray, Dict[str, Any]]:
        """
        Recorte automático de bordes (Auto-ROI Border Cropping) en numpy:
        Inspecciona los perfiles de intensidad de filas y columnas para recortar
        bordes oscuros de colimador (< 12) o bordes blancos/cian saturados de
        negatoscopio (> 245) hasta un máximo de 12% por lado.
        """
        h, w = gray_np.shape
        max_top = int(h * 0.12)
        max_bottom = int(h * 0.12)
        max_left = int(w * 0.12)
        max_right = int(w * 0.12)

        row_means = np.mean(gray_np, axis=1)
        col_means = np.mean(gray_np, axis=0)

        top = 0
        while top < max_top and (row_means[top] < 12.0 or row_means[top] > 245.0):
            top += 1

        bottom = h
        while (h - bottom) < max_bottom and bottom > top + 32 and (
            row_means[bottom - 1] < 12.0 or row_means[bottom - 1] > 245.0
        ):
            bottom -= 1

        left = 0
        while left < max_left and (col_means[left] < 12.0 or col_means[left] > 245.0):
            left += 1

        right = w
        while (w - right) < max_right and right > left + 32 and (
            col_means[right - 1] < 12.0 or col_means[right - 1] > 245.0
        ):
            right -= 1

        cropped = gray_np[top:bottom, left:right]
        orig_area = max(h * w, 1)
        new_area = max(cropped.shape[0] * cropped.shape[1], 1)
        cropped_pct = round(((orig_area - new_area) / orig_area) * 100.0, 2)

        crop_info = {
            "top_px": int(top),
            "bottom_px": int(h - bottom),
            "left_px": int(left),
            "right_px": int(w - right),
            "cropped_area_percent": cropped_pct,
            "summary": (
                f"Recorte Auto-ROI aplicado ({cropped_pct:.1f}% de bordes colimador/negatoscopio)"
                if cropped_pct > 0.0
                else "Sin bordes parásitos detectados (0.0%)"
            ),
        }
        return cropped, crop_info

    @classmethod
    def _clahe_8x8_numpy(
        cls,
        gray_u8: np.ndarray,
        clip_limit: float = 2.2,
        grid_size: Tuple[int, int] = (8, 8),
    ) -> np.ndarray:
        """
        Implementación genuina en numpy de CLAHE (Contrast Limited Adaptive Histogram Equalization)
        basado en una grilla de 8x8 bloques (tiles), recorte de histograma de 256 bins con
        clip_limit=2.2, redistribución uniforme del exceso e interpolación bilineal entre centros de bloques.
        """
        h, w = gray_u8.shape
        ny, nx = grid_size
        th = h // ny
        tw = w // nx

        # 1. Estirar el rango dinámico base entre percentiles 1% y 99% para aprovechar los 256 bins
        p1, p99 = np.percentile(gray_u8, [1.0, 99.0])
        if p99 > p1 + 1.0:
            norm_u8 = np.clip((gray_u8.astype(np.float64) - p1) / (p99 - p1) * 255.0, 0, 255).astype(np.uint8)
        else:
            norm_u8 = gray_u8.copy()

        # 2. Construir tablas de transformación (LUTs) de 256 niveles para cada uno de los 8x8 tiles
        luts = np.zeros((ny, nx, 256), dtype=np.float64)
        for ty in range(ny):
            y0 = ty * th
            y1 = h if ty == ny - 1 else (ty + 1) * th
            for tx in range(nx):
                x0 = tx * tw
                x1 = w if tx == nx - 1 else (tx + 1) * tw
                tile = norm_u8[y0:y1, x0:x1]
                n_pixels = max(tile.size, 1)

                hist = np.bincount(tile.ravel(), minlength=256).astype(np.float64)
                limit = max(clip_limit * (n_pixels / 256.0), 1.0)

                excess = float(np.sum(np.maximum(hist - limit, 0.0)))
                hist = np.minimum(hist, limit)
                hist += excess / 256.0

                cdf = np.cumsum(hist)
                nonzero = cdf[cdf > 0]
                cdf_min = float(nonzero[0]) if nonzero.size > 0 else 0.0
                denom = max(n_pixels - cdf_min, 1.0)
                luts[ty, tx, :] = np.clip(((cdf - cdf_min) / denom) * 255.0, 0.0, 255.0)

        # 3. Interpolación bilineal exacta entre los centros de los 8x8 tiles para cada píxel (y, x)
        ys = (np.arange(h, dtype=np.float64) + 0.5) / th - 0.5
        xs = (np.arange(w, dtype=np.float64) + 0.5) / tw - 0.5

        ty0 = np.clip(np.floor(ys).astype(np.int32), 0, ny - 1)
        ty1 = np.clip(ty0 + 1, 0, ny - 1)
        wy = np.clip(ys - ty0, 0.0, 1.0)

        tx0 = np.clip(np.floor(xs).astype(np.int32), 0, nx - 1)
        tx1 = np.clip(tx0 + 1, 0, nx - 1)
        wx = np.clip(xs - tx0, 0.0, 1.0)

        TY0 = ty0[:, None]
        TY1 = ty1[:, None]
        WY = wy[:, None]
        TX0 = tx0[None, :]
        TX1 = tx1[None, :]
        WX = wx[None, :]

        v00 = luts[TY0, TX0, norm_u8]
        v01 = luts[TY0, TX1, norm_u8]
        v10 = luts[TY1, TX0, norm_u8]
        v11 = luts[TY1, TX1, norm_u8]

        top_interp = (1.0 - WX) * v00 + WX * v01
        bot_interp = (1.0 - WX) * v10 + WX * v11
        clahe_f = (1.0 - WY) * top_interp + WY * bot_interp

        # Suavizado Gaussiano 3x3 ligero para atenuar ruido de alta frecuencia de cuantización
        denoised_f = _smooth_3x3_gaussian_np(clahe_f)
        return np.clip(np.round(denoised_f), 0, 255).astype(np.uint8)

    @classmethod
    def _apply_bolivian_enhancement(
        cls, img: Image.Image, is_dicom: bool
    ) -> Tuple[Image.Image, np.ndarray, Dict[str, Any]]:
        """
        Aplica el pipeline de mejora real en numpy para radiografías bolivianas:
          1. Medición real de dominante azulada/cian de negatoscopio (blue_cast_delta).
          2. Recorte inteligente de bordes oscuros (<12) o saturados (>245) hasta 12% por lado.
          3. CLAHE real basado en grilla 8x8 con clip_limit=2.2 e interpolación bilineal.
          4. Telemetría real de ganancia de contraste RMS y mejora de SNR en dB.
        """
        rgb_np = np.asarray(img.convert("RGB"), dtype=np.float64)
        mean_r = float(np.mean(rgb_np[:, :, 0]))
        mean_g = float(np.mean(rgb_np[:, :, 1]))
        mean_b = float(np.mean(rgb_np[:, :, 2]))
        blue_cast_delta = float(mean_b - mean_r)

        negatoscope_cast_removed = bool(blue_cast_delta > 3.5)
        blue_cast_index_db = round(max(0.0, float(blue_cast_delta)), 2)

        # Conversión a luminancia calibrada (suprimiendo el canal azul si existe dominante de negatoscopio)
        if negatoscope_cast_removed:
            gray_orig = 0.36 * rgb_np[:, :, 0] + 0.52 * rgb_np[:, :, 1] + 0.12 * rgb_np[:, :, 2]
        else:
            gray_orig = 0.299 * rgb_np[:, :, 0] + 0.587 * rgb_np[:, :, 1] + 0.114 * rgb_np[:, :, 2]
        gray_orig_u8 = np.clip(np.round(gray_orig), 0, 255).astype(np.uint8)

        # Auto-ROI Border Cropping real
        cropped_u8, crop_info = cls._auto_roi_crop_np(gray_orig_u8)

        # Redimensionar a 640x640
        cropped_pil = Image.fromarray(cropped_u8, mode="L").resize(
            cls.TARGET_SIZE, Image.Resampling.LANCZOS
        )
        before_np = np.asarray(cropped_pil, dtype=np.uint8)

        # Aplicar CLAHE 8x8 real con clip_limit=2.2
        after_np = cls._clahe_8x8_numpy(before_np, clip_limit=2.2, grid_size=(8, 8))

        # Calcular ganancia real de contraste RMS
        std_before = float(np.std(before_np.astype(np.float64)))
        std_after = float(np.std(after_np.astype(np.float64)))
        gain = ((std_after - std_before) / max(std_before, 1.0)) * 100.0
        contrast_gain_percent = f"{gain:+.1f}%"

        # Calcular mejora real de SNR en dB usando estimación de ruido local 3x3
        mean_before = max(float(np.mean(before_np.astype(np.float64))), 1e-4)
        mean_after = max(float(np.mean(after_np.astype(np.float64))), 1e-4)
        std_noise_before = _local_3x3_noise_std(before_np)
        std_noise_after = _local_3x3_noise_std(after_np)

        snr_before = max(mean_before / std_noise_before, 1e-4)
        snr_after = max(mean_after / std_noise_after, 1e-4)
        snr_db = 20.0 * math.log10(max(snr_after / snr_before, 1e-6))
        snr_improvement_db = f"{snr_db:+.2f} dB"

        final_enhanced_rgb = Image.fromarray(after_np, mode="L").convert("RGB")

        telemetry = {
            "negatoscope_cast_removed": negatoscope_cast_removed,
            "blue_cast_index_db": blue_cast_index_db,
            "auto_roi_crop_applied": crop_info["summary"],
            "auto_roi_crop_details": crop_info,
            "clahe_clip_limit": 2.2,
            "clahe_tile_grid": "8x8 (Interpolación Bilineal)",
            "contrast_gain_percent": contrast_gain_percent,
            "snr_improvement_db": snr_improvement_db,
            "std_before": round(std_before, 2),
            "std_after": round(std_after, 2),
            "final_png_resolution": f"{cls.TARGET_SIZE[0]}x{cls.TARGET_SIZE[1]} px",
        }
        return final_enhanced_rgb, after_np, telemetry

    @staticmethod
    def _pil_to_png_bytes(img: Image.Image) -> bytes:
        buf = BytesIO()
        img.save(buf, format="PNG", optimize=True)
        return buf.getvalue()
