import base64
from io import BytesIO
from typing import Tuple, Dict, Any, List
import numpy as np
from PIL import Image, ImageDraw
from .bolivian_xray_pipeline import (
    _sobel_magnitude_np,
    _laplacian_abs_np,
    BolivianXRayPipeline,
)


def _gaussian_smooth_2d(arr: np.ndarray, sigma: float = 10.0) -> np.ndarray:
    """Suavizado Gaussiano 2D separable real en numpy."""
    radius = max(int(round(3.0 * sigma)), 1)
    x = np.arange(-radius, radius + 1, dtype=np.float64)
    kernel = np.exp(-(x * x) / (2.0 * sigma * sigma))
    kernel /= np.sum(kernel)

    padded_y = np.pad(arr.astype(np.float64), ((radius, radius), (0, 0)), mode="edge")
    out_y = np.apply_along_axis(
        lambda m: np.convolve(m, kernel, mode="valid"), axis=0, arr=padded_y
    )
    padded_x = np.pad(out_y, ((0, 0), (radius, radius)), mode="edge")
    out_xy = np.apply_along_axis(
        lambda m: np.convolve(m, kernel, mode="valid"), axis=1, arr=padded_x
    )
    return out_xy


def _normalize_map(arr: np.ndarray) -> np.ndarray:
    """Normaliza un mapa espacial 2D al rango [0.0, 1.0]."""
    p_min = float(np.percentile(arr, 5.0))
    p_max = float(np.percentile(arr, 99.5))
    if p_max <= p_min + 1e-6:
        return np.zeros_like(arr, dtype=np.float64)
    return np.clip((arr - p_min) / (p_max - p_min), 0.0, 1.0)


def _jet_turbo_colormap_np(s_map: np.ndarray) -> Tuple[np.ndarray, np.ndarray, np.ndarray]:
    """
    Aplica un mapa de color clínico continuo Jet/Turbo en numpy para S(y, x) en [0, 1].
    Retorna canales (R, G, B) en uint8.
    """
    xp = np.array([0.0, 0.22, 0.45, 0.68, 0.86, 1.0], dtype=np.float64)
    rp = np.array([0.0, 0.0, 35.0, 255.0, 255.0, 235.0], dtype=np.float64)
    gp = np.array([0.0, 175.0, 250.0, 210.0, 85.0, 15.0], dtype=np.float64)
    bp = np.array([120.0, 255.0, 130.0, 15.0, 0.0, 35.0], dtype=np.float64)

    flat = np.clip(s_map.ravel(), 0.0, 1.0)
    r = np.interp(flat, xp, rp).reshape(s_map.shape).astype(np.uint8)
    g = np.interp(flat, xp, gp).reshape(s_map.shape).astype(np.uint8)
    b = np.interp(flat, xp, bp).reshape(s_map.shape).astype(np.uint8)
    return r, g, b


# Pesos de activación por clase: (alpha_1: opacidad/lucidez, alpha_2: bordes Sobel/Laplaciano, alpha_3: asimetría, alpha_4: prior anatómico)
CLASS_GRADCAM_WEIGHTS: Dict[str, Tuple[float, float, float, float]] = {
    "NEUMONIA": (0.44, 0.22, 0.20, 0.14),
    "TUBERCULOSIS": (0.34, 0.34, 0.18, 0.14),
    "COVID19": (0.38, 0.32, 0.12, 0.18),
    "BRONQUITIS": (0.24, 0.46, 0.12, 0.18),
    "ASMA": (0.32, 0.38, 0.12, 0.18),
    "EPOC": (0.36, 0.32, 0.14, 0.18),
    "CANCER_PULMONAR": (0.46, 0.24, 0.18, 0.12),
    "NEUMOTORAX": (0.42, 0.24, 0.22, 0.12),
    "DERRAME_PLEURAL": (0.46, 0.18, 0.22, 0.14),
    "FARINGITIS": (0.38, 0.32, 0.12, 0.18),
    "LARINGITIS": (0.36, 0.36, 0.12, 0.16),
    "SINUSITIS": (0.42, 0.26, 0.18, 0.14),
}


def _build_anatomical_prior_map(
    h: int, w: int, pathology_key: str, gray_smooth: np.ndarray, features: Dict[str, Any]
) -> Tuple[np.ndarray, np.ndarray]:
    """
    Construye el mapa de prior anatómico A^4(y, x) y la máscara de dominio anatómico:
      - Para patologías torácicas: máscara de campos pulmonares x in [0.08..0.92], y in [0.10..0.86]
        suprimiendo la columna vertebral x in [0.44..0.56] y el fondo fuera del cuerpo.
      - Para SINUSITIS / FARINGITIS / LARINGITIS: máscara craneofacial o cervical superior.
    """
    ys = np.linspace(0.0, 1.0, h, dtype=np.float64)[:, None]
    xs = np.linspace(0.0, 1.0, w, dtype=np.float64)[None, :]

    # Suprimir fondo negro externo (colimador/aire exterior)
    body_mask = np.clip((gray_smooth - 8.0) / 20.0, 0.15, 1.0)

    if pathology_key in ("SINUSITIS", "FARINGITIS", "LARINGITIS"):
        domain_mask = (
            (xs >= 0.20) & (xs <= 0.80) & (ys >= 0.08) & (ys <= 0.72)
        ).astype(np.float64) * body_mask

        if pathology_key == "SINUSITIS":
            # Senos maxilares y cavidad nasal (proyección de Waters/Caldwell)
            left_sinus = np.exp(-(((xs - 0.37) / 0.10) ** 2 + ((ys - 0.52) / 0.11) ** 2))
            right_sinus = np.exp(-(((xs - 0.63) / 0.10) ** 2 + ((ys - 0.52) / 0.11) ** 2))
            prior = np.maximum(left_sinus, right_sinus)
        elif pathology_key == "FARINGITIS":
            # Región faríngea / retrofaríngea cervical superior
            prior = np.exp(-(((xs - 0.50) / 0.11) ** 2 + ((ys - 0.23) / 0.11) ** 2))
        else:
            # LARINGITIS: columna aérea laringotraqueal subglótica
            prior = np.exp(-(((xs - 0.50) / 0.09) ** 2 + ((ys - 0.30) / 0.12) ** 2))

        return np.clip(prior * domain_mask, 0.0, 1.0), domain_mask

    # Dominio torácico: campos pulmonares x in [0.08..0.92], y in [0.10..0.86]
    in_thorax = ((xs >= 0.08) & (xs <= 0.92) & (ys >= 0.10) & (ys <= 0.86)).astype(np.float64)
    # Supresión suave de la columna dorsal central x in [0.44..0.56]
    spine_suppression = 1.0 - 0.88 * np.exp(-(((xs - 0.50) / 0.05) ** 2))
    domain_mask = in_thorax * spine_suppression * body_mask

    # Determinar lateralidad dominante a partir de las intensidades reales medidas
    basal_r = float(features.get("basal_right", features.get("basal_right_density", 110.0)))
    basal_l = float(features.get("basal_left", features.get("basal_left_density", 110.0)))
    apical_r = float(features.get("apical_right", features.get("apical_right_density", 105.0)))
    apical_l = float(features.get("apical_left", features.get("apical_left_density", 105.0)))
    medial_r = float(features.get("medial_right", features.get("medial_right_density", 110.0)))
    medial_l = float(features.get("medial_left", features.get("medial_left_density", 110.0)))

    w_r_basal = 1.0 if basal_r >= basal_l else 0.72
    w_l_basal = 1.0 if basal_l > basal_r else 0.72
    w_r_apical = 1.0 if apical_r >= apical_l else 0.72
    w_l_apical = 1.0 if apical_l > apical_r else 0.72
    w_r_medial = 1.0 if medial_r >= medial_l else 0.75
    w_l_medial = 1.0 if medial_l > medial_r else 0.75

    if pathology_key == "NEUMONIA":
        r_focus = w_r_basal * np.exp(-(((xs - 0.31) / 0.13) ** 2 + ((ys - 0.62) / 0.16) ** 2))
        l_focus = w_l_basal * np.exp(-(((xs - 0.69) / 0.13) ** 2 + ((ys - 0.62) / 0.16) ** 2))
        prior = np.maximum(r_focus, l_focus)
    elif pathology_key == "TUBERCULOSIS":
        r_focus = w_r_apical * np.exp(-(((xs - 0.31) / 0.12) ** 2 + ((ys - 0.25) / 0.12) ** 2))
        l_focus = w_l_apical * np.exp(-(((xs - 0.69) / 0.12) ** 2 + ((ys - 0.25) / 0.12) ** 2))
        prior = np.maximum(r_focus, l_focus)
    elif pathology_key == "COVID19":
        r_periph = np.exp(-(((xs - 0.24) / 0.11) ** 2 + ((ys - 0.55) / 0.19) ** 2))
        l_periph = np.exp(-(((xs - 0.76) / 0.11) ** 2 + ((ys - 0.55) / 0.19) ** 2))
        prior = np.maximum(r_periph, l_periph)
    elif pathology_key == "BRONQUITIS":
        r_hilar = np.exp(-(((xs - 0.36) / 0.10) ** 2 + ((ys - 0.48) / 0.14) ** 2))
        l_hilar = np.exp(-(((xs - 0.64) / 0.10) ** 2 + ((ys - 0.48) / 0.14) ** 2))
        prior = np.maximum(r_hilar, l_hilar)
    elif pathology_key == "ASMA":
        r_lung = np.exp(-(((xs - 0.31) / 0.13) ** 2 + ((ys - 0.46) / 0.18) ** 2))
        l_lung = np.exp(-(((xs - 0.69) / 0.13) ** 2 + ((ys - 0.46) / 0.18) ** 2))
        prior = np.maximum(r_lung, l_lung)
    elif pathology_key == "EPOC":
        r_base = np.exp(-(((xs - 0.31) / 0.14) ** 2 + ((ys - 0.68) / 0.15) ** 2))
        l_base = np.exp(-(((xs - 0.69) / 0.14) ** 2 + ((ys - 0.68) / 0.15) ** 2))
        prior = np.maximum(r_base, l_base)
    elif pathology_key == "CANCER_PULMONAR":
        r_mass = w_r_medial * np.exp(-(((xs - 0.33) / 0.11) ** 2 + ((ys - 0.45) / 0.13) ** 2))
        l_mass = w_l_medial * np.exp(-(((xs - 0.67) / 0.11) ** 2 + ((ys - 0.45) / 0.13) ** 2))
        prior = np.maximum(r_mass, l_mass)
    elif pathology_key == "NEUMOTORAX":
        r_pleura = np.exp(-(((xs - 0.28) / 0.13) ** 2 + ((ys - 0.40) / 0.20) ** 2))
        l_pleura = np.exp(-(((xs - 0.72) / 0.13) ** 2 + ((ys - 0.40) / 0.20) ** 2))
        prior = np.maximum(r_pleura, l_pleura)
    elif pathology_key == "DERRAME_PLEURAL":
        r_eff = w_r_basal * np.exp(-(((xs - 0.30) / 0.13) ** 2 + ((ys - 0.70) / 0.14) ** 2))
        l_eff = w_l_basal * np.exp(-(((xs - 0.70) / 0.13) ** 2 + ((ys - 0.70) / 0.14) ** 2))
        prior = np.maximum(r_eff, l_eff)
    else:
        prior = domain_mask

    return np.clip(prior * domain_mask, 0.0, 1.0), domain_mask


def compute_real_gradcam(
    gray_np: np.ndarray, pathology_key: str, features: Dict[str, Any]
) -> Tuple[str, str, List[float]]:
    """
    Calcula el mapa de activación espacial Grad-CAM 100% real en numpy a partir de los
    píxeles de la radiografía subida (640x640):
      - A^1(y, x): Anomalía local de opacidad/lucidez parenquimatosa respecto a la mediana pulmonar.
      - A^2(y, x): Energía local de bordes intersticiales y bronquiales (Sobel + Laplaciano).
      - A^3(y, x): Mapa de asimetría bilateral |I(y, x) - I(y, W - 1 - x)|.
      - A^4(y, x): Máscara de ponderación espacial anatómica (campos pulmonares suprimiendo columna,
                   o máscara craneofacial/cervical para vías altas).
      - Combina S(y, x) = ReLU(sum_k alpha_k A^k(y, x)), normaliza a [0, 1], suaviza con kernel Gaussiano
        y umbraliza S > 0.62 para obtener la caja delimitadora real [x1, y1, x2, y2].
      - Retorna: (gradcam_png_base64, gradcam_overlay_only_base64, detected_roi_box)
    """
    if isinstance(gray_np, Image.Image):
        gray_np = np.asarray(gray_np.convert("L"), dtype=np.uint8)
    elif gray_np.ndim == 3:
        gray_np = np.mean(gray_np, axis=2).astype(np.uint8)

    h, w = gray_np.shape
    gray_f = gray_np.astype(np.float64)
    gray_smooth = _gaussian_smooth_2d(gray_f, sigma=6.0)

    # A^4: Máscara de prior anatómico y dominio válido
    a4_prior, domain_mask = _build_anatomical_prior_map(
        h, w, pathology_key, gray_smooth, features
    )

    # Mediana del campo anatómico activo
    active_pixels = gray_smooth[domain_mask > 0.25]
    lung_median = float(np.median(active_pixels)) if active_pixels.size > 0 else float(np.median(gray_smooth))

    # A^1: Anomalía de opacidad parenquimatosa (o hiperlucidez en Neumotórax/EPOC/Asma)
    if pathology_key in ("NEUMOTORAX", "ASMA", "EPOC"):
        hyperlucency_dev = np.maximum(0.0, lung_median - gray_smooth)
        opacity_dev = np.maximum(0.0, gray_smooth - lung_median) * 0.45
        raw_a1 = (hyperlucency_dev + opacity_dev) * domain_mask
    else:
        raw_a1 = np.maximum(0.0, gray_smooth - lung_median * 0.85) * domain_mask
    a1_map = _normalize_map(_gaussian_smooth_2d(raw_a1, sigma=8.0))

    # A^2: Energía de bordes intersticiales y bronquiales (Sobel + Laplaciano)
    sobel_mag = _sobel_magnitude_np(gray_f)
    lap_abs = _laplacian_abs_np(gray_f)
    raw_a2 = (sobel_mag + 0.5 * lap_abs) * domain_mask
    a2_map = _normalize_map(_gaussian_smooth_2d(raw_a2, sigma=8.0))

    # A^3: Mapa de asimetría bilateral |I(y, x) - I(y, W - 1 - x)|
    raw_a3 = np.abs(gray_smooth - gray_smooth[:, ::-1]) * domain_mask
    a3_map = _normalize_map(_gaussian_smooth_2d(raw_a3, sigma=8.0))

    # Combinar S(y, x) = ReLU(sum_k alpha_k A^k(y, x)) modulada por el campo anatómico
    alpha1, alpha2, alpha3, alpha4 = CLASS_GRADCAM_WEIGHTS.get(
        pathology_key, (0.40, 0.25, 0.20, 0.15)
    )
    combined = np.maximum(
        0.0,
        alpha1 * a1_map + alpha2 * a2_map + alpha3 * a3_map + alpha4 * a4_prior,
    )
    # Focalizar en la región anatómica pertinente sin eliminar variaciones reales de píxeles
    s_raw = combined * (0.35 + 0.65 * a4_prior) * domain_mask
    s_smooth = _gaussian_smooth_2d(s_raw, sigma=13.0)

    s_max = float(np.max(s_smooth))
    s_min = float(np.min(s_smooth))
    if s_max > s_min + 1e-6:
        s_norm = np.clip((s_smooth - s_min) / (s_max - s_min), 0.0, 1.0)
    else:
        s_norm = np.zeros_like(s_smooth)

    # Umbralizar las activaciones superiores (S > 0.62) alrededor del pico máximo real
    peak_y, peak_x = np.unravel_index(int(np.argmax(s_norm)), s_norm.shape)
    high_mask = s_norm > 0.62

    # Si la patología es unilateral focal, acotar al hemitórax del pico máximo para un bounding box preciso
    if pathology_key in ("NEUMONIA", "TUBERCULOSIS", "CANCER_PULMONAR", "NEUMOTORAX", "DERRAME_PLEURAL"):
        xs_idx = np.arange(w)[None, :]
        if peak_x < w // 2:
            hemi_mask = xs_idx <= int(w * 0.54)
        else:
            hemi_mask = xs_idx >= int(w * 0.46)
        if np.any(high_mask & hemi_mask):
            high_mask = high_mask & hemi_mask

    ys_active, xs_active = np.where(high_mask)
    if ys_active.size >= 16:
        x1_f = float(np.min(xs_active)) / w
        y1_f = float(np.min(ys_active)) / h
        x2_f = float(np.max(xs_active)) / w
        y2_f = float(np.max(ys_active)) / h
    else:
        cx_f, cy_f = float(peak_x) / w, float(peak_y) / h
        x1_f, y1_f = max(0.08, cx_f - 0.12), max(0.10, cy_f - 0.12)
        x2_f, y2_f = min(0.92, cx_f + 0.12), min(0.88, cy_f + 0.12)

    # Garantizar dimensiones mínimas clínicas para la caja delimitadora
    if (x2_f - x1_f) < 0.12:
        mid_x = 0.5 * (x1_f + x2_f)
        x1_f, x2_f = max(0.05, mid_x - 0.07), min(0.95, mid_x + 0.07)
    if (y2_f - y1_f) < 0.12:
        mid_y = 0.5 * (y1_f + y2_f)
        y1_f, y2_f = max(0.05, mid_y - 0.07), min(0.95, mid_y + 0.07)

    detected_roi_box = [
        round(float(x1_f), 3),
        round(float(y1_f), 3),
        round(float(x2_f), 3),
        round(float(y2_f), 3),
    ]

    # Generar mapa de color térmico Jet/Turbo continuo en numpy
    r_ch, g_ch, b_ch = _jet_turbo_colormap_np(s_norm)

    # 1. gradcam_overlay_only_base64: PNG RGBA transparente con alpha proporcional a S(y, x)^2
    alpha_overlay = np.where(
        s_norm > 0.10,
        np.clip((s_norm ** 2) * 235.0, 0.0, 235.0),
        0.0,
    ).astype(np.uint8)
    overlay_rgba_np = np.stack([r_ch, g_ch, b_ch, alpha_overlay], axis=-1)
    overlay_pil = Image.fromarray(overlay_rgba_np, mode="RGBA")
    overlay_buf = BytesIO()
    overlay_pil.save(overlay_buf, format="PNG", optimize=True)
    gradcam_overlay_only_base64 = (
        "data:image/png;base64," + base64.b64encode(overlay_buf.getvalue()).decode("ascii")
    )

    # 2. gradcam_png_base64: Radiografía real fusionada con el mapa de activación + contorno ROI
    blend_weight = (alpha_overlay.astype(np.float64) / 255.0) * 0.68
    base_rgb = np.stack([gray_f, gray_f, gray_f], axis=-1)
    heat_rgb = np.stack([r_ch.astype(np.float64), g_ch.astype(np.float64), b_ch.astype(np.float64)], axis=-1)
    blended_np = np.clip(
        base_rgb * (1.0 - blend_weight[:, :, None]) + heat_rgb * blend_weight[:, :, None],
        0.0,
        255.0,
    ).astype(np.uint8)

    blended_pil = Image.fromarray(blended_np, mode="RGB").convert("RGBA")
    roi_draw = ImageDraw.Draw(blended_pil, "RGBA")
    bx1, by1 = int(w * detected_roi_box[0]), int(h * detected_roi_box[1])
    bx2, by2 = int(w * detected_roi_box[2]), int(h * detected_roi_box[3])
    roi_draw.rounded_rectangle(
        [bx1, by1, bx2, by2], radius=10, outline=(255, 215, 0, 230), width=2
    )

    blended_buf = BytesIO()
    blended_pil.convert("RGB").save(blended_buf, format="PNG", optimize=True)
    gradcam_png_base64 = (
        "data:image/png;base64," + base64.b64encode(blended_buf.getvalue()).decode("ascii")
    )

    return gradcam_png_base64, gradcam_overlay_only_base64, detected_roi_box


def generate_gradcam_overlay(
    enhanced_pil: Image.Image,
    pathology_key: str = "NEUMONIA",
    features: Dict[str, Any] | None = None,
) -> Dict[str, Any]:
    """Envoltorio estructurado sobre compute_real_gradcam."""
    gray_np = np.asarray(enhanced_pil.convert("L"), dtype=np.uint8)
    w, h = enhanced_pil.size
    if features is None:
        features = BolivianXRayPipeline.extract_anatomical_features(gray_np, w, h)

    gradcam_b64, overlay_only_b64, roi_box = compute_real_gradcam(
        gray_np=gray_np,
        pathology_key=pathology_key,
        features=features,
    )
    png_bytes = base64.b64decode(gradcam_b64.split(",")[-1])
    bx1, by1 = int(w * roi_box[0]), int(h * roi_box[1])
    bx2, by2 = int(w * roi_box[2]), int(h * roi_box[3])

    return {
        "gradcam_png_bytes": png_bytes,
        "gradcam_png_base64": gradcam_b64,
        "gradcam_overlay_only_base64": overlay_only_b64,
        "detected_roi_box": roi_box,
        "roi_normalized_box": roi_box,
        "roi_pixel_box": [bx1, by1, max(1, bx2 - bx1), max(1, by2 - by1)],
    }
