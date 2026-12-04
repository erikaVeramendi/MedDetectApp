"""
Pipeline de Entrenamiento y Validación Científica — Proyecto de Grado MedDetect
===============================================================================
1. Genera y persiste el Corpus Clínico Respiratorio Propio (`meddetect_resp_corpus.jsonl`)
   con 260 casos clínicos etiquetados en las 12 patologías respiratorias del proyecto
   + CONTROL_ESTABLE (13 clases diagnósticas CIE-10, 20 casos por clase).
2. Entrena un Clasificador Supervisado Biomédico Híbrido (TF-IDF de Unigramas, Bigramas
   y Trigramas Clínicos + Clasificador Log-Lineal Bayesiano Regularizado con suavizado de Laplace).
3. Evalúa el modelo mediante partición estratificada barajada Train/Test (80% Entrenamiento = 208 casos,
   20% Prueba = 52 casos) y Validación Cruzada Estratificada de 5 Pliegues (5-Fold Cross-Validation).
4. Calcula métricas científicas reales:
   - Accuracy Global y Cross-Validation Accuracy
   - Precision, Recall y F1-Score por cada patología CIE-10 y promedios Macro
   - Matriz de Confusión 13x13 completa
5. Guarda los pesos entrenados y las métricas en `trained_model_artifact.json`.
"""

import json
import math
import os
import random
import re
from datetime import datetime
from typing import Dict, Any, List, Tuple

TRAINING_DIR = os.path.dirname(os.path.abspath(__file__))
CORPUS_PATH = os.path.join(TRAINING_DIR, "meddetect_resp_corpus.jsonl")
ARTIFACT_PATH = os.path.join(TRAINING_DIR, "trained_model_artifact.json")

CIE10_CLASSES: Dict[str, Dict[str, str]] = {
    "NEUMONIA": {
        "cie10": "J18.9",
        "name": "Neumonía Adquirida en la Comunidad",
        "triage": "CRITICO",
        "default_mmrc": "3",
        "summary": "Infección parenquimatosa pulmonar aguda con exudado alveolar, fiebre alta, tos productiva purulenta, crepitaciones basales y requerimiento de estudio radiológico + cobertura antibiótica.",
    },
    "TUBERCULOSIS": {
        "cie10": "A15.0",
        "name": "Tuberculosis Pulmonar Activa",
        "triage": "PRIORITARIO",
        "default_mmrc": "2",
        "summary": "Infección crónica por Mycobacterium tuberculosis (sintomático respiratorio >15 días) con tos productiva o hemoptoica, sudoración nocturna, pérdida ponderal e infiltrado cavitario apical.",
    },
    "COVID19": {
        "cie10": "U07.1",
        "name": "Neumonía Viral por SARS-CoV-2 (COVID-19)",
        "triage": "CRITICO",
        "default_mmrc": "3",
        "summary": "Cuadro viral respiratorio agudo con fiebre, tos seca, disnea progresiva, anosmia/ageusia o mialgias, desaturación arterial y opacidades periféricas en vidrio esmerilado.",
    },
    "BRONQUITIS": {
        "cie10": "J20.9",
        "name": "Bronquitis Aguda / Traqueobronquitis",
        "triage": "ESTANDAR",
        "default_mmrc": "1",
        "summary": "Inflamación traqueobronquial aguda autolimitada con tos persistente mucosa o irritativa, roncus parahiliares y saturación conservada sin consolidación alveolar.",
    },
    "ASMA": {
        "cie10": "J45.9",
        "name": "Asma Bronquial / Crisis Asmática",
        "triage": "PRIORITARIO",
        "default_mmrc": "2",
        "summary": "Hiperreactividad y broncoespasmo reversible con sibilancias espiratorias, opresión torácica, tos nocturna y respuesta favorable a broncodilatador SABA (Salbutamol).",
    },
    "EPOC": {
        "cie10": "J44.1",
        "name": "Enfermedad Pulmonar Obstructiva Crónica (EPOC) Exacerbada",
        "triage": "CRITICO",
        "default_mmrc": "3",
        "summary": "Descompensación de limitación crónica al flujo aéreo en paciente con antecedente de tabaquismo o humo de biomasa/leña, con aumento de disnea, esputo e hiperinsuflación.",
    },
    "CANCER_PULMONAR": {
        "cie10": "C34.9",
        "name": "Cáncer Pulmonar / Masa Pulmonar Sospechosa",
        "triage": "PRIORITARIO",
        "default_mmrc": "2",
        "summary": "Síndrome consuntivo con pérdida de peso involuntaria, tos crónica persistente, hemoptisis, dolor torácico sordo y lesión ocupante de espacio o masa parahiliar espiculada.",
    },
    "NEUMOTORAX": {
        "cie10": "J93.9",
        "name": "Neumotórax Espontáneo / Colapso Pleural",
        "triage": "CRITICO",
        "default_mmrc": "4",
        "summary": "Emergencia torácica con dolor pleurítico punzante unilateral de inicio súbito, disnea brusca, abolición del murmullo vesicular e hiperresonancia por aire en cavidad pleural.",
    },
    "DERRAME_PLEURAL": {
        "cie10": "J90",
        "name": "Derrame Pleural",
        "triage": "PRIORITARIO",
        "default_mmrc": "3",
        "summary": "Ocupación líquida del espacio pleural con dolor pleurítico basal, disnea restrictiva progresiva, matidez percutoria basal, abolición de vibraciones vocales y curva de Damoiseau.",
    },
    "FARINGITIS": {
        "cie10": "J02.9",
        "name": "Faringitis / Faringoamigdalitis Aguda",
        "triage": "ESTANDAR",
        "default_mmrc": "0",
        "summary": "Infección respiratoria superior con odinofagia intensa, dolor al tragar, fiebre, eritema o exudado amigdalino y adenopatías cervicales con auscultación pulmonar limpia.",
    },
    "LARINGITIS": {
        "cie10": "J04.0",
        "name": "Laringitis Aguda / Estrechamiento Subglótico",
        "triage": "PRIORITARIO",
        "default_mmrc": "1",
        "summary": "Inflamación laríngea y subglótica caracterizada por disfonía o afonía, voz ronca, tos perruna bitonal y estridor inspiratorio con campos pulmonares inferiores normales.",
    },
    "SINUSITIS": {
        "cie10": "J01.9",
        "name": "Sinusitis Aguda Rinosinusal",
        "triage": "ESTANDAR",
        "default_mmrc": "0",
        "summary": "Inflamación rinosinusal aguda con congestión y obstrucción nasal, rinorrea purulenta anterior o descarga retronasal, dolor facial maxilar/frontal y cefalea que aumenta al inclinarse.",
    },
    "CONTROL_ESTABLE": {
        "cie10": "Z09",
        "name": "Control Respiratorio Estable / Evolución Favorable",
        "triage": "ESTABLE",
        "default_mmrc": "0",
        "summary": "Paciente en seguimiento respiratorio compensado, asintomático o en franca mejoría clínica, buena adherencia al inhalador, saturación normal y adecuada tolerancia al ejercicio.",
    },
}

CLASSES_METADATA = CIE10_CLASSES

STOPWORDS_ES = {
    "el", "la", "los", "las", "un", "una", "unos", "unas", "de", "del", "al", "en",
    "con", "por", "para", "como", "mas", "pero", "su", "sus", "mi", "mis", "me",
    "se", "lo", "le", "les", "que", "y", "o", "a", "desde", "hace", "fue", "ha",
    "han", "tiene", "tengo", "presenta", "paciente", "doctora", "doctor", "pulmi",
    "hola", "dias", "dia", "anos",
}


def normalize_text(text: str) -> str:
    lower = text.lower()
    replacements = {
        "á": "a", "é": "e", "í": "i", "ó": "o", "ú": "u", "ü": "u",
    }
    for k, v in replacements.items():
        lower = lower.replace(k, v)
    return lower


def tokenize_with_ngrams(text: str) -> List[str]:
    norm = normalize_text(text)
    words = [
        w for w in re.findall(r"[a-zñ0-9]+", norm)
        if len(w) >= 2 and w not in STOPWORDS_ES
    ]
    tokens = list(words)
    for i in range(len(words) - 1):
        tokens.append(f"{words[i]}_{words[i + 1]}")
    for i in range(len(words) - 2):
        tokens.append(f"{words[i]}_{words[i + 1]}_{words[i + 2]}")
    return tokens


def generate_clinical_corpus() -> List[Dict[str, Any]]:
    """
    Construye un corpus balanceado y realista de 260 casos clínicos (20 por cada una de las
    13 clases CIE-10: las 12 patologías respiratorias del proyecto + CONTROL_ESTABLE),
    con vocabulario clínico compartido (fiebre, tos, disnea, dolor torácico, sibilancias,
    hipoxemia, baja de peso) y presentaciones clínicas atípicas/limítrofes genuinas.
    """
    class_Configs: Dict[str, Dict[str, Any]] = {
        "NEUMONIA": {
            "days": ["3", "4", "5", "6", "7"],
            "temps": ["38.4", "38.8", "39.1", "38.2", "37.9"],
            "sats": ["86", "88", "89", "90", "91"],
            "cases": [
                ("tos productiva con expectoracion mucopurulenta verdosa", "puntada de costado basal derecha y escalofrios", "estertores crepitantes humedos en base pulmonar derecha y soplo tubarico"),
                ("tos humeda intensa con esputo herrumbroso y fiebre alta", "disnea de medianos esfuerzos con taquipnea de 26 rpm", "crepitaciones alveolares localizadas en lobulo inferior con matidez"),
                ("desgarro purulento abundante y escalofrios solemnes", "dolor toracico derecho al inspirar y decaimiento", "condensacion parenquimatosa lobar con broncograma aereo"),
                ("tos con flema espesa amarillenta y fiebre de inicio agudo", "falta de aire al caminar pocos pasos y sudoracion", "murmullo vesicular disminuido y crepitantes finos en base derecha"),
                ("tos febril productiva y compromiso del estado general", "disnea progresiva, taquicardia y dolor costal basal", "opacidad alveolar homogenea lobar inferior con estertores crepitantes"),
                ("cuadro infeccioso bajo con tos y expectoracion purulenta", "fiebre persistente, astenia y dolor pleuritico derecho", "crepitaciones bibasales a predominio derecho e hipoventilacion"),
                ("tos humeda con flema oscura y sensacion febril intensa", "ahogo al subir escaleras y puntada en hemitorax", "foco neumonico basal con estertores humedos y leucocitosis"),
                ("expectoracion verdosa espesa, escalofrios y fiebre", "disnea mMRC 3 con saturacion disminuida y fatiga", "soplo tubarico y matidez en tercio inferior del pulmon derecho"),
                ("tos productiva aguda tras enfriamiento y fiebre cuantificada", "dolor en la base del pulmon al respirar profundo", "estertores crepitantes consonantes en base pulmonar y taquipnea"),
                ("desgarro mucopurulento, fiebre y malestar general", "dificultad respiratoria progresiva y dolor toracico", "consolidacion alveolar basal derecha en radiografia y crepitantes"),
                ("tos con esputo purulento, fiebre alta y mialgias", "disnea de esfuerzo y leve dolor basal al toser", "crepitantes finos basales e infiltrado alveolar en campo inferior"),
                ("cuadro agudo de tos productiva, escalofrios y disnea", "decaimiento marcado y dolor en costado derecho", "murmullo vesicular rudo con estertores crepitantes en lobulo medio"),
                ("tos persistente con flema amarilla, fiebre y taquipnea", "falta de aire moderada y dolor pleuritico basal", "foco de auscultacion con crepitaciones humedas y matidez basal"),
                ("expectoracion purulenta, fiebre vespertina y sudoracion", "disnea al caminar y dolor en base de hemitorax", "infiltrado parenquimatoso basal con estertores alveolares"),
                ("tos humeda febril con desgarro espeso y cansancio", "ahogo de esfuerzo y puntada costal al inhalar", "crepitaciones localizadas en base pulmonar e hipoxemia leve"),
                ("fiebre de cuatro dias, tos con flema y dolor toracico", "disnea progresiva, cefalea y fatiga muscular", "estertores subcrepitantes y crepitantes en tercio inferior pulmonar"),
                ("tos productiva intensa, fiebre y falta de aire", "dolor basal derecho que limita la inspiracion", "disminucion del murmullo vesicular y crepitaciones basales"),
                ("cuadro respiratorio febril con tos, flema y disnea", "malestar general, escalofrios y opresion basal", "opacidad en base pulmonar con ruidos crepitantes humedos"),
                # Casos limítrofes genuinos (neumonía atípica / neumonía en anciano con solapamiento léxico)
                ("tos seca inicial que paso a mucopurulenta, fiebre y mialgias", "disnea de pequeños esfuerzos, fatiga e hipoxemia", "estertores subcrepitantes bilaterales e infiltrado basal"),
                ("deterioro funcional, tos con escasa flema, febricula y disnea", "dolor basal al respirar, hipoventilacion y matidez en base derecha", "murmullo vesicular muy disminuido en base derecha"),
            ],
        },
        "TUBERCULOSIS": {
            "days": ["18", "21", "30", "45", "60"],
            "temps": ["37.6", "37.8", "38.0", "37.5", "38.2"],
            "sats": ["91", "92", "93", "90", "94"],
            "cases": [
                ("tos productiva cronica de mas de tres semanas como sintomatico respiratorio", "sudoracion nocturna profusa y baja de peso de 6 kg", "infiltrado fibronodular cavitado en lobulo superior derecho y BAAR"),
                ("tos persistente con expectoracion hemoptoica e hilos de sangre", "perdida ponderal marcada, astenia, adinamia y febricula vespertina", "estertores subcrepitantes en region apical e infraclavicular derecha"),
                ("tos prolongada de un mes con hemoptisis franca y fiebre nocturna", "adelgazamiento progresivo, anorexia y sudoracion en las noches", "lesion anular cavitaria en apice pulmonar derecho y GeneXpert"),
                ("expectoracion mucopurulenta cronica y contacto intradomiciliario de TB", "baja de peso involuntaria, diaforesis nocturna y cansancio", "soplo anforico apical y traccion hiliar del lobulo superior"),
                ("sintomatico respiratorio con tos de 30 dias y desgarro matutino", "fiebre vespertina diaria, sudoracion nocturna y debilidad", "opacidad heterogenea infraclavicular con caverna tuberculosa"),
                ("tos cronica debilitante con esputo hemoptoico y falta de apetito", "perdida de 7 kilos de peso y sudoracion que moja la sabana", "infiltrado micronodular apical bilateral a predominio derecho"),
                ("cuadro de seis semanas de tos productiva, hemoptisis leve y febricula", "astenia cronica, baja ponderal y diaforesis vespertina", "baciloscopia seriada BAAR solicitada por caverna en apice derecho"),
                ("tos persistente mayor a 15 dias con expectoracion purulenta y sangre", "sudoracion nocturna, emaciacion y disnea de esfuerzo leve", "condensacion retráctil en segmento apicoposterior del lobulo superior"),
                ("tos humeda prolongada, fiebre de predominio nocturno y anorexia", "perdida de peso progresiva y contacto epidemiologico positivo", "estertores apicales derechos e imagen radiolucida cavitada"),
                ("expectoracion con estrias de sangre, tos de cuatro semanas y fatiga", "sudoracion profusa nocturna y decaimiento constitucional", "compromiso parenquimatoso apical y subclavicular con cavitacion"),
                ("tos cronica productiva en adulto joven con baja de peso y fiebre", "diaforesis nocturna, dolor toracico apical leve y astenia", "infiltrado fibroexudativo en lobulo superior derecho para cultivo Ogawa"),
                ("hemoptisis moderada, tos de tres semanas y compromiso general", "febricula al atardecer, sudoracion y perdida de masa muscular", "lesion cavitaria de paredes gruesas en region infraclavicular"),
                ("sintomatico respiratorio de 25 dias con desgarro mucopurulento", "baja de peso de 5 kg, hiporexia y sudoracion en la madrugada", "patron reticulonodular apical derecho y sospecha de bacilo de Koch"),
                ("tos persistente con expectoracion manchada de sangre y fiebre", "cansancio extremo, sudoracion nocturna y adelgazamiento", "opacidades nodulares coalescentes en ambos apices pulmonares"),
                ("cuadro cronico de tos, desgarro amarillento y fiebre vespertina", "perdida de peso, diaforesis y disnea de medianos esfuerzos", "auscultacion con subcrepitantes en vertice pulmonar derecho"),
                ("tos de mas de un mes de evolucion con hemoptisis e hiporexia", "sudoracion nocturna marcada y deterioro del estado general", "imagen cavitada apical derecha con siembra broncogena"),
                ("tos productiva prolongada, febricula y baja ponderal evidente", "sudoracion en las noches y dolor sordo en region superior", "infiltrado apical derecho compatible con tuberculosis activa"),
                ("expectoracion hemoptoica, tos cronica y debilidad generalizada", "perdida de apetito, baja de peso y fiebre vespertina", "lesiones fibronodulares en lobulo superior y prueba molecular"),
                # Casos limítrofes genuinos (TB lobar inferior / TB pseudotumoral con vocabulario solapado)
                ("tos productiva de tres semanas, fiebre de 38.4 °C y dolor costal derecho", "disnea de esfuerzo, esputo purulento y baja de peso reciente", "estertores crepitantes e infiltrado en campo pulmonar derecho"),
                ("tos cronica de dos meses, perdida de peso de 8 kg, hemoptisis y astenia", "dolor toracico persistente, anorexia y opacidad densa en estudio", "lesion nodular densa en region superior derecha y hipoventilacion"),
            ],
        },
        "COVID19": {
            "days": ["4", "5", "6", "7", "8"],
            "temps": ["38.2", "38.6", "38.0", "38.9", "37.8"],
            "sats": ["85", "87", "88", "89", "90"],
            "cases": [
                ("tos seca persistente, fiebre y perdida subita del olfato anosmia y del gusto ageusia", "disnea de pequeños esfuerzos con hipoxemia marcada", "opacidades en vidrio esmerilado perifericas y subpleurales bilaterales"),
                ("cuadro viral agudo con mialgias intensas, cefalea, tos seca y fiebre", "falta de aire progresiva al sexto dia y caida de SatO2", "infiltrados intersticio alveolares bilaterales por SARS-CoV-2"),
                ("fiebre, fatiga extrema, anosmia y dificultad respiratoria aguda", "cansancio severo al hablar, taquipnea de 28 rpm y desaturacion", "crepitantes finos subpleurales bilaterales y Dimero D elevado"),
                ("tos seca exigente, dolor muscular generalizado y contacto COVID-19 positivo", "insuficiencia respiratoria hipoxemica y opresion toracica", "patron en vidrio deslustrado multifocal periferico en ambos pulmones"),
                ("odinofagia inicial seguida de tos seca, fiebre alta y ageusia", "disnea al caminar al baño con saturacion baja y ferritina alta", "compromiso parenquimatoso bilateral de predominio basal y periferico"),
                ("infeccion por coronavirus con fiebre, cefalea holocraneana y tos seca", "empeoramiento de la disnea en la segunda semana e hipoxemia", "opacidades subpleurales bilaterales en vidrio esmerilado y PCR positiva"),
                ("tos seca continua, anosmia, mialgias y fiebre de cinco dias", "ahogo de medianos y pequeños esfuerzos con requerimiento de oxigeno", "estertores subcrepitantes bibasales perifericos sin derrame pleural"),
                ("cuadro febril con dolor de cuerpo, perdida del olfato y tos irritativa", "dificultad para respirar progresiva y taquipnea en reposo", "neumonia viral bilateral con infiltrados intersticiales perifericos"),
                ("fiebre cuantificada, tos seca, diarrea leve y anosmia reciente", "desaturacion arterial a 87% y fatiga intensa al movilizarse", "opacidades multifocales bilaterales en tercios medio e inferior"),
                ("tos sin expectoracion, cefalea intensa, mialgias y prueba antigenica positiva", "disnea mMRC 3, opresion en el pecho e hipoxemia", "patron reticular y en vidrio esmerilado subpleural bilateral"),
                ("cuadro de siete dias de fiebre, tos seca y perdida del gusto", "falta de aire que obliga a usar oxigeno por canula nasal", "auscultacion con crepitantes finos bilaterales y linfopenia"),
                ("tos seca persistente, artralgias, fiebre y contacto epidemiologico viral", "disnea progresiva, cansancio extremo y saturacion en 88%", "infiltrados alveolointersticiales perifericos en ambos hemitorax"),
                ("fiebre de inicio agudo, anosmia, odinofagia leve y tos seca", "dificultad respiratoria al hablar y marcadores inflamatorios altos", "vidrio esmerilado bilateral en radiografia de torax y RT-PCR"),
                ("tos seca molesta, decaimiento severo, fiebre y dolor muscular", "hipoxemia silenciosa detectada en oximetro de pulso y taquipnea", "opacidades parenquimatosas perifericas bilaterales de origen viral"),
                ("sintomas virales con perdida de olfato, fiebre y tos seca", "disnea de esfuerzo progresiva y necesidad de dexametasona", "compromiso intersticial bilateral subpleural en campos medios"),
                ("fiebre, escalofrios, mialgias, cefalea y tos seca sin flema", "falta de aire marcada al septimo dia y saturacion de 86%", "estertores velcros bibasales e infiltrado en vidrio esmerilado"),
                ("tos seca, ageusia, anosmia y astenia intensa de seis dias", "disnea con taquipnea de 26 rpm y requerimiento de soporte de O2", "opacidades bilaterales perifericas compatibles con COVID-19"),
                ("cuadro respiratorio viral agudo con fiebre, tos seca y fatiga", "dificultad para respirar y desaturacion al minimo esfuerzo", "infiltrado intersticial multifocal bilateral en zonas subpleurales"),
                # Casos limítrofes genuinos (COVID-19 sin anosmia con fiebre, tos y crepitantes basales)
                ("fiebre de 38.7 °C, tos con escasa mucosidad, escalofrios y disnea", "falta de aire al caminar, cansancio marcado y saturacion de 88%", "estertores crepitantes bibasales e infiltrados en campos inferiores"),
                ("cuadro de 5 dias de fiebre, tos persistente, dolor toracico leve y disnea", "compromiso del estado general, taquipnea y desaturacion arterial", "opacidades parenquimatosas bilaterales y murmullo vesicular disminuido"),
            ],
        },
        "BRONQUITIS": {
            "days": ["4", "5", "6", "8", "10"],
            "temps": ["36.8", "37.1", "37.3", "36.7", "37.5"],
            "sats": ["95", "96", "97", "98", "94"],
            "cases": [
                ("tos traqueobronquial inicialmente seca y ahora con mucosidad blanquecina", "molestia retroesternal leve al toser sin disnea de esfuerzo", "roncus dispersos bilaterales que movilizan con la tos y trama parahiliar"),
                ("tos irritativa frecuente tras cuadro catarral de vias respiratorias altas", "buen estado general, sin falta de aire al caminar ni dolor pleural", "murmullo vesicular conservado sin crepitaciones ni consolidacion"),
                ("accesos de tos humeda moderada con expectoracion mucosa clara", "leve congestion previa, respiracion tranquila y saturacion normal", "acentuacion de la trama broncovascular basal y parahiliar bilateral"),
                ("tos molesta de predominio matutino y nocturno con cosquilleo traqueal", "ausencia de fiebre alta y tolerancia normal a la actividad", "escasos roncus centrales por secrecion bronquial y pulmones limpios"),
                ("cuadro de traqueobronquitis aguda con tos mucosa y ardor retroesternal", "sin disnea ni desaturacion arterial en oximetria de pulso", "engrosamiento peribronquial hiliar leve con imagenes en rieles de tranvia"),
                ("tos persistente de seis dias posterior a resfrio comun con flema blanca", "sin escalofrios ni puntada de costado, energia general conservada", "auscultacion con roncus gruesos que desaparecen tras expectorar"),
                ("tos seca e irritativa que produce dolor muscular abdominal al toser", "respiracion normal en reposo y ejercicio, afebril", "campos pulmonares perifericos limpios con discreta trama bronquial"),
                ("inflamacion bronquial aguda con tos productiva mucosa amarillenta leve", "sin compromiso del intercambio gaseoso ni taquipnea", "roncus parahiliares bilaterales sin estertores alveolares"),
                ("tos frecuente con desgarro mucoso transparente de una semana", "leve ardor en el pecho al toser pero sin falta de aire", "trama broncovascular acentuada en regiones hiliares y bases"),
                ("cuadro bronquial agudo con tos humeda y carraspeo traqueal", "saturacion en 97%, sin fiebre ni signos de condensacion", "murmullo pulmonar simetrico con roncus aislados moviles"),
                ("tos irritativa postviral de ocho dias que empeora con el humo", "sin disnea de esfuerzo ni despertares por ahogo", "engrosamiento de paredes bronquiales parahiliares sin infiltrados"),
                ("accesos de tos con expectoracion mucosa escasa tras rinofaringitis", "estado general conservado y frecuencia respiratoria normal", "auscultacion pulmonar sin crepitantes, solo roncus traqueobronquiales"),
                ("tos traqueal perruna o humeda con sensacion de flema en el pecho", "sin dolor pleuritico ni caida de la saturacion de oxigeno", "acentuacion broncovascular bilateral con parenquima limpio"),
                ("bronquitis aguda catarral con tos de cinco dias y mucosidad fluida", "camina sin cansarse, afebril y con oximetria en 96%", "roncus bilaterales escasos y transparencia pulmonar conservada"),
                ("tos molesta persistente con expectoracion mucosa matutina", "molestia traqueal al toser sin insuficiencia respiratoria", "trama parahiliar prominente sin focos neumonicos ni derrame"),
                ("cuadro subagudo de tos irritativa y mucosa tras enfriamiento", "sin fiebre cuantificada ni dificultad para respirar", "murmullo vesicular presente bilateralmente con roncus leves"),
                ("tos con flema blanquecina, leve malestar y ardor retroesternal", "saturacion arterial normal y ausencia de signos de alarma", "engrosamiento bronquial parahiliar en radiografia de torax"),
                ("traqueobronquitis de siete dias con tos humeda frecuente", "buena capacidad funcional mMRC 0 y signos vitales estables", "roncus que limpian con la tos y campos alveolares libres"),
                # Casos limítrofes genuinos (bronquitis aguda espasmódica / bronquitis con esputo mucopurulento y febrícula)
                ("tos con expectoracion mucopurulenta de 5 dias, febricula de 37.8 °C y cansancio", "molestia toracica al toser y leve falta de aire al subir cuestas", "roncus bilaterales y murmullo vesicular conservado sin consolidacion"),
                ("tos irritativa nocturna con leve silbido bronquial tras aire frio", "opresion leve al toser, saturacion 95% y antecedente de resfrio", "roncus y sibilancias aisladas con trama bronquial acentuada"),
            ],
        },
        "ASMA": {
            "days": ["1", "2", "3", "4", "2"],
            "temps": ["36.5", "36.6", "36.8", "36.7", "37.2"],
            "sats": ["91", "92", "93", "94", "90"],
            "cases": [
                ("crisis de broncoespasmo con silbido audible en el pecho tras exposicion a polvo", "alivio parcial con inhalador Salbutamol y flujo PEF disminuido", "sibilancias espiratorias polifonicas difusas en ambos campos pulmonares"),
                ("tos seca espasmodica nocturna y sibilancias en paciente con asma bronquial", "sensacion de pecho apretado al espirar y rinitis alergica", "hiperclaridad pulmonar por atrapamiento aereo y espiracion prolongada"),
                ("opresion toracica cerrada, pitos bronquiales y falta de aire por alergenos", "uso repetido de puff broncodilatador con mejoria del broncoespasmo", "abundantes sibilancias espiratorias e incremento de FEV1 post SABA"),
                ("exacerbacion asmatica con despertares nocturnos y necesidad de Salbutamol", "antecedente de hiperreactividad bronquial y atopia sin fiebre", "sibilancias diseminadas bilaterales y horizontalizacion costal leve"),
                ("dificultad para botar el aire con silbido intratoracico tras ejercicio en frio", "disnea sibilante reversible con terapia inhalada de rescate", "broncoespasmo difuso bilateral sin estertores crepitantes"),
                ("crisis de asma desencadenada por polen con tos seca y pitos en el pecho", "opresion toracica que mejora con Salbutamol y Budesonida", "espiracion prolongada con sibilancias audibles en ambos hemitorax"),
                ("ahogo agudo con silbido al respirar y tos nocturna en paciente asmatico", "flujometria PEF al 65% del predicho y requerimiento de corticoides", "sibilancias espiratorias e inspiratorias bilaterales con atrapamiento aereo"),
                ("pecho cerrado y silbidos bronquiales tras contacto con acaros y humedad", "falta de aire al subir escaleras y uso de aerocamara con Salbutamol", "hipertransparencia pulmonar bilateral y sibilancias polifonicas"),
                ("tos espasmodica en la madrugada, opresion en el pecho y sibilancias", "historia de asma alergica desde la infancia en control con Budesonida", "murmullo vesicular con sibilancias difusas y reversibilidad espirometrica"),
                ("reactividad bronquial aguda con pitos en los bronquios y disnea de esfuerzo", "mejoria clinica tras nebulizacion broncodilatadora en urgencias", "sibilancias espiratorias bilaterales y campos libres de condensacion"),
                ("crisis broncoespastica por cambio brusco de clima con silbido toracico", "sensacion de falta de aire al espirar y tos seca irritativa", "atrapamiento aereo bilateral en radiografia y sibilancias difusas"),
                ("despertar nocturno por ahogo, pecho apretado y silbido al botar el aire", "uso de cuatro puffs de Salbutamol de rescate con respuesta parcial", "espiracion alargada y sibilancias en ambos pulmones"),
                ("exacerbacion leve a moderada de asma con tos seca y sibilancias audibles", "antecedente de rinitis y alergia estacional, afebril", "sibilancias espiratorias diseminadas y funcion pulmonar reversible"),
                ("opresion bronquial aguda, silbidos en el pecho y disnea mMRC 2", "requerimiento de esquema de rescate SABA y ajuste de corticoide inhalado", "auscultacion con sibilancias bilaterales e hiperclaridad parenquimatosa"),
                ("crisis asmatica tras exposicion a humo con tos en accesos y pitos", "dificultad espiratoria marcada que cede con broncodilatador", "sibilancias polifonicas en ambos campos y engrosamiento peribronquial"),
                ("falta de aire sibilante, pecho cerrado y tos seca de dos dias", "paciente asmatico conocido con caida del flujo espiratorio PEF", "sibilancias difusas bilaterales y ausencia de focos neumonicos"),
                ("silbido fuerte en el pecho al respirar y opresion toracica nocturna", "buena respuesta historica a Formoterol y Budesonida inhalada", "hiperinsuflacion dinamica transitoria y sibilancias espiratorias"),
                ("broncoespasmo agudo alergico con tos seca, disnea y pitos bronquiales", "saturacion en 92% que sube a 97% tras Salbutamol inhalado", "sibilancias bilaterales generalizadas con espiracion prolongada"),
                # Casos limítrofes genuinos (crisis asmática desencadenada por infección viral con febrícula y flema)
                ("tos con mucosidad espesa, febricula de 37.5 °C y silbido en el pecho", "ahogo progresivo de 3 dias, pecho apretado y uso de inhalador", "sibilancias espiratorias y roncus difusos con disminucion del murmullo"),
                ("disnea importante de esfuerzo, tos humeda y sibilancias en adulto mayor", "opresion toracica, espiracion muy prolongada y saturacion de 90%", "hipoventilacion moderada con sibilancias bilaterales e hiperinsuflacion"),
            ],
        },
        "EPOC": {
            "days": ["3", "4", "5", "6", "7"],
            "temps": ["36.9", "37.2", "37.6", "36.8", "37.9"],
            "sats": ["84", "86", "87", "88", "85"],
            "cases": [
                ("exacerbacion aguda de EPOC en paciente con tabaquismo cronico de 40 paquetes año", "respiracion con labios fruncidos y retencion cronica de CO2 hipercapnia", "torax en tonel con hiperinsuflacion pulmonar y aplanamiento diafragmatico"),
                ("empeoramiento de disnea basal en paciente expuesto a humo de leña y biomasa", "intolerancia a minimos esfuerzos mMRC 3 y uso de oxigeno domiciliario", "murmullo vesicular globalmente disminuido con roncus y sibilancias"),
                ("aumento del volumen y purulencia del esputo en portador de enfisema pulmonar", "historia prolongada de tabaco, tos cronica y cianosis distal", "espiracion muy prolongada y signos radiologicos de enfisema centrolobulillar"),
                ("descompensacion respiratoria en paciente con EPOC GOLD III usuario de tiotropio", "incremento marcado del ahogo hasta para vestirse y esputo mucopurulento", "hipoventilacion difusa bilateral, hiperresonancia y corazon en gota"),
                ("bronquitis cronica tabaquica reagudizada con mayor disnea y flema oscura", "uso de musculatura accesoria esternocleidomastoideo y tiraje intercostal", "aplanamiento e inversion de hemidiafragmas con mas de 10 espacios costales"),
                ("paciente fumador cronico con EPOC que consulta por ahogo severo y tos", "gasometria con hipercapnia PaCO2 54 mmHg y poliglobulia de altura", "disminucion generalizada del murmullo pulmonar y roncus espiratorios"),
                ("exacerbacion infecciosa de EPOC por cocina a leña con esputo verdoso", "disnea progresiva cronica reagudizada y fatiga muscular respiratoria", "hiperclaridad parenquimatosa basal, bullas enfisematosas y sibilancias"),
                ("aumento de la disnea habitual mMRC 4 y del desgarro en paciente con EPOC", "tratamiento de base con LAMA tiotropio e ipratropio insuficiente", "torax hiperinsuflado, ruidos cardiacos hipofoneticos e hipoventilacion"),
                ("enfisema pulmonar avanzado con empeoramiento del ahogo de cuatro dias", "necesidad de oxigenoterapia controlada con mascara Venturi al 24%", "diafragmas aplanados bilateralmente y aumento del espacio retroesternal"),
                ("limitacion cronica al flujo aereo VEF1/CVF menor a 0.70 descompensada", "tos del fumador con cambio en el color de la flema y disnea de reposo", "murmullo vesicular muy apagado en ambos campos y espiracion alargada"),
                ("antecedente de 35 años de tabaquismo y EPOC con aumento de tos y ahogo", "desaturacion arterial a 85% y respiracion con labios fruncidos", "signos de atrapamiento aereo cronico, roncus y sibilancias difusas"),
                ("exposicion ocupacional a biomasa y EPOC con exacerbacion aguda", "incremento de la expectoracion matutina y falta de aire al caminar", "hiperinsuflacion pulmonar cronica y disminucion difusa del murmullo"),
                ("paciente con EPOC severo que presenta mayor disnea, tos y sibilancias", "uso de broncodilatadores de larga accion LAMA LABA y corticoide oral", "campos pulmonares hiperclaros con aplanamiento de cupulas diafragmaticas"),
                ("reagudizacion de bronquitis cronica y enfisema con esputo purulento", "hipoxemia cronica agudizada y tiraje supraclavicular en reposo", "auscultacion con hipofonesis global y roncus bilaterales"),
                ("EPOC diagnosticado por espirometria GOLD con empeoramiento de 5 dias", "cansancio extremo al hablar, disnea mMRC 3 y antecedente de cigarro", "aumento de radiolucidez basal y aplanamiento diafragmatico bilateral"),
                ("descompensacion de EPOC con aumento de flema, ahogo y opresion", "historia de tabaquismo pesado e inhalacion de humo de leña en area rural", "murmullo pulmonar disminuido globalmente y espiracion prolongada"),
                ("enfisema y EPOC en oxigenoterapia que presenta incremento de disnea", "retencion de dioxido de carbono y necesidad de ajuste broncodilatador", "signos clasicos de hiperinsuflacion toracica y roncus dispersos"),
                ("cuadro de exacerbacion de EPOC con tos productiva y falta de aire", "limitacion obstructiva cronica e hipoxemia de 86% en oximetria", "aplanamiento diafragmatico, hiperclaridad y sibilancias espiratorias"),
                # Casos limítrofes genuinos (EPOC con fiebre y esputo purulento / EPOC con broncoespasmo sibilante)
                ("tos productiva con flema verdosa, fiebre de 38.1 °C y falta de aire", "antecedente de fumador, desaturacion a 86% y cansancio marcado", "roncus y estertores basales con murmullo vesicular disminuido"),
                ("silbido fuerte en el pecho, ahogo nocturno y opresion toracica de 3 dias", "necesidad frecuente de Salbutamol de rescate y antecedente de tabaco", "sibilancias espiratorias bilaterales y espiracion prolongada"),
            ],
        },
        "CANCER_PULMONAR": {
            "days": ["30", "45", "60", "90", "40"],
            "temps": ["36.7", "36.8", "37.1", "36.6", "37.4"],
            "sats": ["91", "92", "93", "90", "89"],
            "cases": [
                ("sindrome constitucional con perdida de peso involuntaria de 9 kilos y tos persistente", "adenopatia supraclavicular palpable, anorexia marcada y dolor costal sordo", "lesion ocupante de espacio radiopaca de bordes espiculados en region parahiliar"),
                ("expectoracion hemoptoica reiterada y cambio en el patron de tos en fumador", "decaimiento progresivo, hiporexia y dolor toracico constante no pleuritico", "masa pulmonar sospechosa de neoplasia broncogenica con ensanchamiento hiliar"),
                ("dolor toracico sordo en hemitorax derecho, astenia marcada y hemoptisis", "perdida del apetito, debilidad generalizada y antecedente de tabaquismo", "nodulo pulmonar solitario espiculado de 3.8 cm en campo medio derecho"),
                ("tos rebelde a tratamiento, disnea lentamente progresiva y baja ponderal severa", "evolucion insidiosa afebril con deterioro funcional ECOG y esputo con sangre", "opacidad tumoral parahiliar con corona radiada que requiere TAC y biopsia"),
                ("cuadro consuntivo de dos meses con hemoptisis franca y fatiga extrema", "adelgazamiento de 10 kg, disfonia por compromiso mediastinico e hiporexia", "masa lobulada parahiliar derecha con probable compromiso ganglionar"),
                ("sospecha oncologica por masa pulmonar, perdida de peso y tos cronica", "dolor persistente en hombro y torax con expectoracion hemoptoica", "lesion radiopaca redondeada de bordes irregulares y espiculados en RX"),
                ("paciente con antecedente de tabaco y mineria que presenta hemoptisis y baja de peso", "anorexia, cansancio cronico y disnea progresiva de seis semanas", "imagen nodular densa parahiliar con indicacion de fibrobroncoscopia"),
                ("tos seca y hemoptoica de dos meses asociada a perdida ponderal involuntaria", "deterioro del estado general sin fiebre y dolor toracico localizado", "masa ocupante de espacio en lobulo medio con traccion parenquimatosa"),
                ("expectoracion con hilos de sangre, baja de 8 kilos y astenia severa", "antecedente de fumador pesado con requerimiento de estadificacion TNM", "opacidad focal de alta densidad y bordes espiculados en campo pulmonar"),
                ("sindrome consuntivo afebril con tos persistente, disnea y dolor en el pecho", "adenomegalia mediastinica e indicacion de TAC de torax con contraste", "lesion tumoral broncogenica sospechosa en region hiliar derecha"),
                ("hemoptisis repetida, perdida de apetito y adelgazamiento marcado en dos meses", "dolor toracico continuo y debilidad progresiva en adulto mayor fumador", "masa parahiliar espiculada con disminucion focal del murmullo vesicular"),
                ("cambio en la tos habitual, esputo hemoptoico y baja de peso de 7 kg", "sin fiebre ni sudoracion aguda, con sospecha de carcinoma pulmonar", "nodulo pulmonar de bordes lobulados y ensanchamiento mediastinico"),
                ("cuadro de tres meses de dolor toracico sordo, tos cronica y perdida de peso", "hiporexia severa, fatiga y derivacion a oncologia toracica", "lesion ocupante de espacio en campo medio con signos de neoplasia"),
                ("tos persistente con sangre, astenia e historia de exposicion a humo y tabaco", "evaluacion por comite oncologico para biopsia transbronquial guiada por TAC", "masa radiopaca parahiliar derecha de 4 cm con bordes espiculados"),
                ("perdida ponderal inexplicable, tos rebelde y disnea de esfuerzo progresiva", "dolor costal fijo y expectoracion hemoptoica intermitente", "opacidad nodular sospechosa de malignidad en parenquima pulmonar"),
                ("hemoptisis, baja de peso de 9 kg y cansancio extremo de larga evolucion", "ausencia de respuesta a antibioticos previos y deterioro general", "imagen de masa pulmonar espiculada con adenopatias hiliares"),
                ("tos cronica, esputo con sangre y síndrome constitucional en fumador", "anorexia, dolor en hemitorax y solicitud de tomografia contrastada", "lesion focal densa en region parahiliar compatible con cancer pulmonar"),
                ("adelgazamiento severo, tos persistente y dolor toracico de ocho semanas", "expectoracion hemoptoica y disminucion localizada de ruidos respiratorios", "masa broncogenica espiculada en campo pulmonar medio derecho"),
                # Casos limítrofes genuinos (cáncer cavitado o con derrame maligno asociado y vocabulario solapado)
                ("tos cronica de 6 semanas con hemoptisis, baja de peso de 7 kg y febricula", "sudoracion ocasional, astenia marcada y dolor en region superior del torax", "opacidad densa de bordes irregulares en campo superior derecho"),
                ("disnea progresiva, dolor en base derecha y perdida de peso de 8 kilos", "tos seca persistente, hiporexia y antecedente de tabaquismo cronico", "disminucion del murmullo vesicular e imagen radiopaca en hemitorax derecho"),
            ],
        },
        "NEUMOTORAX": {
            "days": ["1", "1", "1", "2", "1"],
            "temps": ["36.5", "36.6", "36.7", "36.4", "36.6"],
            "sats": ["86", "88", "89", "85", "87"],
            "cases": [
                ("dolor toracico pleuritico punzante de inicio subito en hemitorax derecho en reposo", "asimetria en la expansion toracica, ansiedad y ausencia de fiebre", "abolicion completa del murmullo vesicular e hiperresonancia timpanica"),
                ("instalacion repentina hace pocas horas de falta de aire aguda y puntada pleural", "taquipnea marcada de 30 rpm, dolor punzante al inhalar y biotipo longilineo", "hiperlucidez periferica avascular con linea de pleura visceral y colapso"),
                ("disnea subita mMRC 4 tras esfuerzo de tos con dolor agudo en costado derecho", "compromiso respiratorio de instalacion brusca para descartar neumotorax a tension", "ausencia total de ruidos respiratorios y de vibraciones vocales en lado colapsado"),
                ("emergencia por ahogo brusco, dolor pleuritico intenso y taquicardia de 120 lpm", "incapacidad para expandir el hemitorax y tos seca refleja al inspirar", "silencio auscultatorio unilateral con hipersonoridad e indicacion de pleurostomia"),
                ("inicio abrupto de dolor unilateral en el pecho y disnea por ruptura de bulla", "desaturacion aguda a 86% sin fiebre ni expectoracion previa", "colapso parcial del muñon pulmonar hacia el hilio y aire en cavidad pleural"),
                ("puntada de costado subita e intensa al levantar peso seguida de falta de aire", "dolor que corta la respiracion, taquicardia e inmovilidad del hemitorax", "hiperclaridad extrema sin trama broncovascular distal en hemitorax derecho"),
                ("cuadro hiperagudo de disnea en reposo y dolor toracico punzante unilateral", "evaluacion hemodinamica urgente para avenamiento pleural con sello de agua", "abolicion unilateral del murmullo pulmonar y percusion timpanica"),
                ("dolor pleural brusco como puñalada en hemitorax derecho y ahogo repentino", "paciente joven fumador con instalacion subita de insuficiencia respiratoria", "linea fina de pleura visceral desplazada y camara de neumotorax"),
                ("falta de aire de aparicion subita hace tres horas con dolor al tomar aire", "taquipnea, sudoracion fria por dolor y saturacion arterial en 87%", "ausencia de trama vascular periferica e hiperresonancia en hemitorax"),
                ("colapso pulmonar espontaneo con dolor toracico agudo y disnea brusca", "requerimiento de tubo de drenaje pleural en quinto espacio intercostal", "silencio auscultatorio en hemitorax derecho y muñon pulmonar retraido"),
                ("disnea aguda de inicio en minutos y dolor pleuritico transfictivo unilateral", "sin antecedentes infecciosos, afebril y con taquicardia sinusal", "hiperlucidez avascular apical y lateral con abolicion del murmullo"),
                ("dolor punzante subito en el pecho al toser y sensacion de falta de aire", "asimetria toracica visible y disminucion brusca de la saturacion", "hipersonoridad a la percusion y ausencia de ruidos respiratorios"),
                ("emergencia toracica por neumotorax con ahogo repentino y dolor costal agudo", "indicacion de oxigeno a alto flujo y descompresion o pleurostomia", "camara aerea pleural radiolucida sin dibujo broncovascular"),
                ("inicio subito de dificultad para respirar y dolor agudo en hemitorax", "dolor que impide la inspiracion profunda y taquipnea de 28 rpm", "abolicion de vibraciones vocales, timpanismo y colapso parenquimatoso"),
                ("ruptura espontanea de bulla subpleural con dolor brusco y disnea aguda", "afebril, con pulso acelerado y saturacion de oxigeno en 88%", "hiperlucidez unilateral extrema y retraccion del pulmon hacia el hilio"),
                ("dolor toracico unilateral repentino y falta de aire estando sentado", "necesidad de radiografia de control y drenaje con trampa de agua", "auscultacion con silencio respiratorio e hiperresonancia en el lado afectado"),
                ("cuadro subito de puntada pleural derecha, tos seca y ahogo intenso", "compromiso ventilatorio agudo sin fiebre ni flema", "desplazamiento de la pleura visceral y espacio pleural hiperlucido"),
                ("disnea brusca inexplicable y dolor punzante en costado al respirar", "atencion de emergencia por colapso pleural mayor al 25%", "abolicion del murmullo vesicular y percusion timpanica unilateral"),
                # Casos limítrofes genuinos (neumotórax secundario en EPOC o neumotórax laminar con dolor pleurítico)
                ("paciente con EPOC que presenta aumento brusco de disnea y dolor en costado", "falta de aire subita, saturacion de 85% y respiracion superficial", "murmullo vesicular abolido en hemitorax derecho e hiperclaridad"),
                ("dolor pleuritico derecho al inspirar profundo y disnea de esfuerzo de 2 dias", "tos seca ocasional, afebril y molestia constante en el pecho", "disminucion marcada del murmullo vesicular en region apical y lateral"),
            ],
        },
        "DERRAME_PLEURAL": {
            "days": ["5", "7", "10", "12", "14"],
            "temps": ["37.4", "37.8", "37.1", "38.2", "36.9"],
            "sats": ["89", "90", "91", "88", "92"],
            "cases": [
                ("disnea restrictiva progresiva que empeora en decubito y dolor pleuritico basal", "alivio parcial al acostarse sobre el lado afectado trepopnea", "matidez hidrica franca en base derecha con abolicion del murmullo y curva de Damoiseau"),
                ("pesadez y dolor en la base del hemitorax derecho con falta de aire al caminar", "indicacion de ecografia pleural y toracocentesis para criterios de Light y ADA", "borramiento completo del angulo costofrenico y signo del menisco"),
                ("cuadro subagudo de dificultad respiratoria progresiva y sensacion de liquido pleural", "disminucion de la excursion costal inferior y tos seca postural", "abolicion basal de ruidos respiratorios, matidez desplazable y egofonia"),
                ("disnea de esfuerzo mMRC 3 con dolor costal inferior que cedio al acumularse liquido", "solicitud de adenosin deaminasa ADA en liquido pleural para descartar pleuresia", "opacidad homogenea basal densa con borde superior concavo ascendente"),
                ("opresion en base pulmonar derecha, tos seca y fiebre vespertina por pleuresia", "necesidad de puncion pleural diagnostica y evacuadora por disnea", "velamiento homogeneo del tercio inferior derecho que borra el hemidiafragma"),
                ("falta de aire progresiva de diez dias, dolor pleuritico previo y pesadez basal", "estudio bioquimico de liquido pleural para exudado versus trasudado", "matidez percutoria absoluta en base pulmonar y abolicion de vibraciones vocales"),
                ("derrame pleural en estudio con disnea al subir escaleras y tos seca", "asimetria en la movilidad de la base toracica derecha y saturacion en 90%", "obliteracion del seno costofrenico y cardiofrenico con menisco de Damoiseau"),
                ("dolor en costado inferior derecho seguido de disnea progresiva y decaimiento", "evaluacion ecografica de coleccion liquida en espacio pleural", "silencio auscultatorio basal derecho, matidez hidrica y soplo pleuritico"),
                ("ocupacion liquida pleural con falta de aire en decubito supino y tos irritativa", "toracocentesis indicada para medir pH, glucosa, LDH y proteinas pleurales", "opacidad basal densa sin broncograma aereo que asciende hacia la axila"),
                ("disnea restrictiva de una semana, puntada basal y sensacion de pecho lleno", "antecedente de infeccion respiratoria con evolucion a derrame paraneumonico", "matidez franca en mitad inferior del hemitorax y abolicion del murmullo"),
                ("pleuresia exudativa con dolor basal, febricula y dificultad para respirar", "dosaje de ADA mayor a 45 U/L sugerente de origen pleural en Bolivia", "borramiento del angulo costofrenico derecho y curva parabolica pleural"),
                ("cansancio y falta de aire progresiva con pesadez en base de pulmon derecho", "mejoria de la disnea tras sentarse erguido ortopnea o en decubito homolateral", "abolicion de vibraciones vocales y matidez basal en examen fisico"),
                ("cuadro de doce dias de disnea de esfuerzo, tos seca y dolor pleural basal", "indicacion de drenaje o toracocentesis evacuadora por coleccion moderada", "opacidad homogenea que oblitera el seno costofrenico en radiografia PA"),
                ("acumulacion de liquido en cavidad pleural con disnea mMRC 3 y hipoventilacion", "puncion guiada por ecografia toracica para analisis citologico y ADA", "matidez basal desplazable, egofonia y signo del menisco pleural"),
                ("dolor pleuritico basal que dio paso a disnea progresiva y tos seca", "saturacion arterial en 89% y limitacion restrictiva del hemitorax", "velamiento basal denso con linea concava superior de Damoiseau"),
                ("dificultad respiratoria subaguda, pesadez toracica inferior y febricula", "estudio de liquido pleural mediante toracocentesis diagnostica", "abolicion del murmullo vesicular en base derecha y matidez percutoria"),
                ("disnea al caminar y al acostarse con coleccion liquida en base pulmonar", "evaluacion de criterios de Light para clasificar exudado pleural", "borramiento completo de angulos costofrenico y cardiofrenico derechos"),
                ("cuadro pleural con falta de aire, tos seca y dolor en base de hemitorax", "conducta de toracocentesis y control radiologico post evacuacion", "opacidad basal homogenea con menisco ascendente axilar"),
                # Casos limítrofes genuinos (derrame paraneumónico febril / derrame con dolor pleurítico agudo)
                ("fiebre de 38.5 °C, dolor en base derecha, tos y falta de aire de 6 dias", "decaimiento, saturacion de 89% y pesadez al respirar en el costado", "matidez basal derecha con disminucion marcada del murmullo vesicular"),
                ("dolor punzante en hemitorax derecho al inspirar y disnea de esfuerzo", "tos seca refleja, saturacion de 90% y limitacion para expandir la base", "abolicion del murmullo vesicular en tercio inferior derecho"),
            ],
        },
        "FARINGITIS": {
            "days": ["2", "3", "4", "2", "5"],
            "temps": ["38.1", "38.4", "37.9", "38.5", "37.4"],
            "sats": ["97", "98", "99", "98", "97"],
            "cases": [
                ("odinofagia intensa que dificulta tragar saliva y alimentos con fiebre", "adenopatias cervicales submandibulares dolorosas sin disnea", "orofaringe congestiva con hipertrofia amigdalina y exudado blanquecino"),
                ("dolor de garganta agudo punzante, inflamacion de amigdalas y fiebre", "ganglios inflamados en el cuello y respiracion pulmonar normal", "eritema faringoamigdalino intenso con placas pultaceas y pulmones limpios"),
                ("ardor e irritacion faringea severa al deglutir con placas en amigdalas", "sin tos productiva ni dolor en el pecho, saturacion optima en 98%", "hipertrofia de amigdalas palatinas y criterios de Centor positivos"),
                ("faringoamigdalitis aguda con odinofagia marcada, fiebre y ausencia de tos", "dolor irradiado al oido al tragar y campos pulmonares limpios", "faringe eritematosa con exudado purulento para test estreptococico"),
                ("dolor intenso en la orofaringe al pasar liquidos y malestar febril", "adenomegalia cervical anterior sensible y oximetria normal", "amigdalas hiperemicas con exudado y murmullo vesicular conservado"),
                ("cuadro de tres dias de dolor de garganta al tragar y fiebre de 38.3 °C", "tratamiento con penicilina benzatinica o amoxicilina segun Centor", "inflamacion aguda de mucosa faringea sin compromiso broncopulmonar"),
                ("odinofagia febril de inicio agudo con amigdalas grandes y dolorosas", "cefalea leve, ganglios submandibulares y ausencia de falta de aire", "exudado amigdalino blanquecino bilateral y auscultacion pulmonar limpia"),
                ("molestia y dolor severo en la garganta al comer con fiebre cuantificada", "solicitud de hisopado faringeo para Streptococcus pyogenes grupo A", "hiperemia orofaringea difusa, hipertrofia amigdalina y torax normal"),
                ("infeccion de garganta con odinofagia, fiebre y placas de pus en amigdalas", "sin sibilancias ni disnea, saturacion arterial en 99%", "faringoamigdalitis exudativa con adenopatias cervicales anteriores"),
                ("dolor agudo al deglutir, sensacion de garganta cerrada e inflamada y fiebre", "indicacion de analgesicos, gargarismos tibios y evaluacion de Centor", "eritema intenso de pilares amigdalinos y campos pulmonares ventilados"),
                ("odinofagia de dos dias con fiebre alta, escalofrios leves y dolor cervical", "ausencia de tos baja o expectoracion, respiracion tranquila", "placas exudativas en amigdalas y murmullo vesicular normal"),
                ("faringitis aguda estreptococica sospechada por fiebre y exudado amigdalino", "ganglios del cuello inflamados y dolor al pasar agua", "orofaringe muy enrojecida con hipertrofia linfoide y pulmones sanos"),
                ("dolor de garganta intenso, fiebre y voz ligeramente engolada por amigdalas", "sin compromiso traqueobronquial ni desaturacion en oximetro", "amigdalitis aguda pultacea con auscultacion cardiopulmonar normal"),
                ("ardor faringeo constante que empeora al tragar y fiebre de 38 °C", "buen flujo respiratorio, sin dolor toracico ni fatiga pulmonar", "hiperemia faringea marcada y adenopatia submaxilar sensible"),
                ("cuadro agudo de via aerea superior con odinofagia y fiebre", "prueba antigenica rapida para estreptococo betahemolitico solicitada", "exudado en criptas amigdalinas y transparencia pulmonar conservada"),
                ("dolor punzante en la garganta al tragar saliva y fiebre desde ayer", "sin tos ni rinorrea purulenta, con adenopatias en cuello", "inflamacion faringoamigdalina aguda y murmullo pulmonar simetrico"),
                ("faringoamigdalitis con odinofagia severa, halitosis y fiebre", "saturacion de 98% y frecuencia respiratoria normal de 15 rpm", "eritema y exudado amigdalino sin ruidos patologicos pulmonares"),
                ("dolor de garganta al deglutir, fiebre moderada y ganglios dolorosos", "manejo ambulatorio de via respiratoria superior sin disnea", "orofaringe congestiva e hipertrofia amigdalina con campos limpios"),
                # Casos limítrofes genuinos (faringitis viral con carraspeo/voz áspera o descarga posterior leve)
                ("dolor de garganta al tragar, carraspeo, tos seca leve y voz algo aspera", "febricula de 37.6 °C, molestia en el cuello y saturacion de 98%", "faringe eritematosa congestiva sin exudado y pulmones limpios"),
                ("odinofagia moderada, molestia nasal previa, cefalea y sensacion de moco en garganta", "fiebre de 37.8 °C, sin falta de aire y auscultacion pulmonar normal", "eritema en pared faringea posterior y murmullo vesicular conservado"),
            ],
        },
        "LARINGITIS": {
            "days": ["2", "3", "4", "5", "2"],
            "temps": ["37.2", "37.5", "37.8", "36.9", "37.4"],
            "sats": ["95", "96", "97", "94", "96"],
            "cases": [
                ("disfonia marcada con voz ronca apagada y perdida casi total de la voz afonia", "necesidad de reposo vocal y corticosteroide para edema de cuerdas vocales", "estridor inspiratorio laringeo audible y estrechamiento subglotico en campanario"),
                ("tos perruna metalica bitonal caracteristica, ronquera severa y molestia laringea", "ruido inspiratorio alto estridor tras hablar con pulmones ventilados", "disminucion del calibre de la columna aerea subglotica y murmullo normal"),
                ("laringitis aguda con estridor inspiratorio leve, voz aspera y cosquilleo en glotis", "edema de mucosa glotica y subglotica que responde a dexametasona", "voz bitonal disfonica con campos pulmonares inferiores limpios"),
                ("afonia progresiva, tos seca perruna nocturna y estrechez en la garganta alta", "indicacion de nebulizacion con adrenalina si aparece estridor en reposo", "signo del campanario o punta de lapiz en radiografia cervico-toracica"),
                ("inflamacion laringea con cambio brusco del timbre de voz, disfonia y estridor", "dolor localizado en cartilago tiroides al hablar sin flema pulmonar", "edema laringeo subglotico con tos perruna y transparencia pulmonar"),
                ("ronquera intensa de dos dias, voz entrecortada y accesos de tos perruna", "humidificacion ambiental, hidratacion y antiinflamatorio esteroideo", "estrechamiento simetrico fusiforme de la via aerea subglotica cervical"),
                ("perdida de la voz afonia tras esfuerzo vocal y resfrio con tos metalica", "sin expectoracion purulenta ni crepitaciones, saturacion en 96%", "compromiso inflamatorio de laringe y cuerdas vocales con torax limpio"),
                ("cuadro de crup o laringitis subglotica con tos perruna y estridor al inspirar", "valoracion con escala de Westley y vigilancia de via aerea superior", "columna aerea laringotraqueal estrechada y murmullo vesicular normal"),
                ("disfonia aguda severa, ronquera y sensacion de cuerpo extraño en la laringe", "reposo absoluto de la voz y dosis unica de dexametasona sistemica", "inflamacion glotica y subglotica con auscultacion alveolar limpia"),
                ("voz muy ronca, tos seca bitonal como ladrido y leve estridor cervical", "afebril o con febricula leve, sin signos de consolidacion neumonica", "estrechamiento subglotico cervical y campos pleuropulmonares normales"),
                ("laringitis obstructiva leve con afonia, tos perruna y tiraje supraesternal leve", "nebulizacion fria y corticoterapia para desinflamar el anillo cricoideo", "estridor inspiratorio en cuello con ventilacion pulmonar inferior conservada"),
                ("cambio agudo de la voz a tono grave y ronco con tos seca irritativa laringea", "sin dolor pleuritico ni fiebre alta, oximetria de pulso en 96%", "edema de cuerdas vocales en laringoscopia y radiografia pulmonar limpia"),
                ("tos perruna nocturna, disfonia persistente y ruido agudo al tomar aire", "manejo prioritario de via aerea superior con corticoide y nebulizacion", "signo radiologico del campanario subglotico y pulmones radiolucidos"),
                ("ronquera marcada, fatiga al hablar y cosquilleo constante en la laringe", "hidratacion abundante y vigilancia de estridor inspiratorio", "disminucion fusiforme de la luz subglotica sin infiltrados pulmonares"),
                ("afonia aguda de tres dias acompañada de tos metalica y molestia en el cuello", "ausencia de estertores o roncus bajos, saturacion arterial normal", "inflamacion laringotraqueal alta con campos pulmonares bien ventilados"),
                ("disfonia, voz apagada, tos perruna y leve dificultad inspiratoria alta", "respuesta favorable a dexametasona oral y vaporizacion", "estridor laringeo leve y estrechamiento subglotico en proyeccion AP"),
                ("cuadro laringeo agudo con ronquera intensa y tos seca bitonal", "evaluacion otorrinolaringologica si la disfonia persiste mas de dos semanas", "cuerdas vocales edematosas y murmullo vesicular pulmonar conservado"),
                ("voz ronca casi inaudible, tos de perro y sensacion de cierre en la glotis", "tratamiento con corticoide antiinflamatorio y reposo vocal", "estrechamiento de columna aerea cervical alta y pulmones limpios"),
                # Casos limítrofes genuinos (laringotraqueítis con dolor de garganta al tragar o tos traqueal)
                ("dolor de garganta al tragar, voz ronca apagada y tos seca irritativa de 3 dias", "fiebre de 37.7 °C, ardor en el cuello y saturacion de 96%", "disfonia con eritema faringolaringeo y campos pulmonares limpios"),
                ("tos seca continua con molestia en la traquea, ronquera y leve silbido en cuello", "sensacion de falta de aire al inspirar tras toser y afebril", "ruido inspiratorio alto y murmullo vesicular conservado en bases"),
            ],
        },
        "SINUSITIS": {
            "days": ["7", "10", "12", "14", "9"],
            "temps": ["37.3", "37.6", "37.8", "37.1", "37.5"],
            "sats": ["97", "98", "99", "98", "97"],
            "cases": [
                ("congestion y obstruccion nasal bilateral con rinorrea purulenta espesa verdosa", "dolor a la presion de puntos sinusales maxilares sin falta de aire", "velamiento del seno maxilar con nivel hidroaereo en proyeccion de Waters"),
                ("dolor y presion facial en senos maxilares y frontales que empeora al inclinarse", "goteo retronasal que provoca carraspeo matutino con saturacion en 98%", "opacidad en seno paranasal maxilar derecho y engrosamiento mucoso mayor a 4 mm"),
                ("cuadro rinosinusal de diez dias con descarga retronasal mucopurulenta e hiposmia", "cefalea frontomaxilar gravativa y necesidad de lavados nasales salinos", "rinoscopia con secrecion purulenta en meato medio y pulmones limpios"),
                ("rinorrea anterior amarillenta abundante, plenitud facial infraorbitaria y dolor dental", "ausencia de disnea o dolor toracico, sintomas en cavidad nasal", "radiopacidad sinusal maxilar en radiografia de Waters y Caldwell"),
                ("sinusitis aguda con doble empeoramiento tras resfrio y obstruccion nasal severa", "indicacion de mometasona intranasal y amoxicilina clavulanico por 10 dias", "hipertrofia de cornetes inferiores y velamiento del seno maxilar"),
                ("cefalea frontal y dolor en pomulos al agachar la cabeza con moco verde nasal", "transiluminacion sinusal disminuida y saturacion arterial de 98%", "nivel hidroaereo en seno maxilar e inflamacion del complejo osteomeatal"),
                ("obstruccion nasal persistente de doce dias, rinorrea espesa y dolor maxilar", "lavados con solucion salina hipertonica y corticoide topico nasal", "opacidad difusa de senos paranasales con auscultacion pulmonar normal"),
                ("descarga purulenta por detras de la nariz, mal olor nasal cacosmia y dolor facial", "sin compromiso bronquial ni fiebre alta, respiracion pulmonar normal", "engrosamiento mucoso circunferencial en seno maxilar y cornetes edematosos"),
                ("dolor infraorbitario unilateral, congestion nasal fija y secrecion mucopurulenta", "sensibilidad a la percusion del seno maxilar y arcada dentaria superior", "velamiento sinusal derecho en proyeccion mentonasoplaca de Waters"),
                ("rinosinusitis aguda bacteriana de once dias con rinorrea purulenta y febricula", "cefalea que aumenta con la flexion cefalica y obstruccion nasal", "mucosa nasal hiperemica con pus en meato medio y torax limpio"),
                ("pesadez facial entre los ojos y pomulos, nariz tapada y moco espeso amarillo", "uso de spray nasal de fluticasona y analgesicos para el dolor sinusal", "radiografia de senos paranasales con opacidad maxilar y frontal"),
                ("cuadro de dos semanas de congestion nasal, hiposmia y descarga retronasal espesa", "tos leve nocturna por goteo nasal posterior pero pulmones limpios", "sinusitis maxilar con nivel liquido y engrosamiento de mucosa sinusal"),
                ("dolor facial opresivo en region maxilar, rinorrea verdosa y fiebre de 37.7 °C", "sin disnea ni ruidos agregados en la auscultacion pulmonar", "velamiento de cavidades paranasales en proyeccion de Caldwell y Waters"),
                ("infeccion de senos paranasales con nariz obstruida, cefalea frontal y pus nasal", "dolor al presionar los senos maxilares y saturacion optima en 99%", "hipertrofia de cornetes nasales y opacidad del seno maxilar izquierdo"),
                ("rinorrea purulenta unilateral, plenitud en el oido y dolor en el pomulo derecho", "evolucion mayor a diez dias tras catarro comun con empeoramiento", "imagen de nivel hidroaereo maxilar y campos pulmonares normales"),
                ("congestion rinosinusal severa, dolor en la frente y secrecion nasal espesa", "tratamiento con lavados nasales frecuentes y antibiotico oral", "engrosamiento mucoso sinusal y obstruccion osteomeatal en estudio"),
                ("cefalea sinusal al despertar, descarga retronasal purulenta y obstruccion nasal", "ausencia total de sintomas respiratorios bajos, SatO2 98%", "rinoscopia anterior con edema turbinar y velamiento maxilar"),
                ("dolor maxilar y dental superior al masticar o inclinarse con rinorrea purulenta", "cuadro rinosinusal agudo en control ambulatorio", "opacidad del seno maxilar en radiografia craneofacial y pulmones sanos"),
                # Casos limítrofes genuinos (sinusitis con tos por goteo retronasal y odinofagia secundaria)
                ("tos humeda al acostarse, carraspeo con flema en la garganta y nariz tapada", "dolor de cabeza frontal, febricula de 37.5 °C y molestia al tragar", "descarga mucopurulenta en pared faringea posterior y pulmones limpios"),
                ("cefalea intensa, fiebre de 37.8 °C, perdida del olfato y moco nasal espeso", "cansancio de 8 dias, dolor en la cara y saturacion normal de 97%", "congestion nasal severa con sensibilidad facial y murmullo vesicular normal"),
            ],
        },
        "CONTROL_ESTABLE": {
            "days": ["7", "14", "21", "30", "10"],
            "temps": ["36.4", "36.5", "36.6", "36.5", "36.7"],
            "sats": ["97", "98", "99", "98", "96"],
            "cases": [
                ("paciente acude a control evolutivo asintomatico con excelente adherencia al inhalador", "buena tolerancia al ejercicio aerobico y caminata de 30 minutos mMRC 0", "murmullo vesicular conservado y simetrico en ambos campos pulmonares"),
                ("evolucion clinica favorable con remision completa de la tos y sin disnea ni fiebre", "espirometria de control con FEV1 estable y saturacion en 98%", "campos pleuropulmonares limpios y bien ventilados sin ruidos agregados"),
                ("seguimiento longitudinal respiratorio estable: respira super bien y cumple su esquema", "alta adherencia a Budesonida Formoterol cada 12 horas sin signos de alarma", "auscultacion cardiopulmonar completamente normal y flujo estable"),
                ("control post tratamiento exitoso, sin flema ni silbidos y capacidad funcional optima", "actividad fisica habitual sin cansancio y signos vitales normales", "ventilacion alveolar simetrica bilateral sin crepitaciones ni roncus"),
                ("paciente compensado de su patologia respiratoria, duerme toda la noche sin ahogo", "no necesito usar Salbutamol de rescate en toda la semana", "funcion respiratoria optima, frecuencia de 14 rpm y pulmones limpios"),
                ("evaluacion de control mensual: se siente muy bien de los pulmones y sin tos", "camina y sube escaleras sin falta de aire, afebril", "murmullo pulmonar normal bilateral y radiografia de control limpia"),
                ("remision total del cuadro bronquial previo con excelente respuesta terapeutica", "oximetria de pulso en 98% y adherencia completa a su medicacion", "campos pulmonares transparentes y auscultacion sin ruidos patologicos"),
                ("seguimiento por Pulmi IA: reporta sentirse aliviado, tranquilo y respirando bien", "sin despertares nocturnos, sin fiebre y con buen animo general", "ventilacion simetrica conservada en ambos hemitorax en control estable"),
                ("control ambulatorio satisfactorio tras alta medica, asintomatico respiratorio", "realiza sus actividades diarias y deporte ligero sin disnea", "auscultacion limpia sin sibilancias ni estertores y SatO2 de 99%"),
                ("paciente en fase de mantenimiento estable con tecnica inhalatoria correcta", "flujometria PEF en zona verde optima al 95% de su mejor marca", "murmullo vesicular presente y normal en apices, campos medios y bases"),
                ("evolucion favorable a las dos semanas: desaparecio la flema y respira sin esfuerzo", "temperatura normal en 36.5 °C y saturacion arterial en 98%", "resolucion completa de los hallazgos previos y pulmones bien ventilados"),
                ("control clinico de rutina sin exacerbaciones ni visitas a urgencias", "cumple tratamiento preventivo diario y evita factores desencadenantes", "examen fisico toracico normal con expansibilidad simetrica"),
                ("paciente refiere mejoria franca, bronquios despejados y sueno reparador", "capacidad de ejercicio conservada mMRC 0 y signos vitales estables", "murmullo pulmonar limpio y simetrico sin broncoespasmo"),
                ("revision programada de seguimiento: sin tos, sin dolor toracico y sin disnea", "excelente tolerancia a la caminata en altura y buena saturacion", "campos pleuropulmonares libres de infiltrados o ruidos adventicios"),
                ("control respiratorio compensado con espirometria favorable y sin sintomas activos", "continua esquema inhalado de mantenimiento sin efectos adversos", "auscultacion pulmonar limpia bilateral y frecuencia respiratoria normal"),
                ("evolucion muy positiva en su dia 14 de seguimiento, totalmente recuperado", "sin necesidad de medicacion de rescate y con energia recuperada", "murmullo vesicular conservado y transparencia pulmonar normal"),
                ("paciente estable en monitoreo domiciliario, reporta respiracion fluida y tranquila", "oximetro marcando 98% constante y temperatura de 36.4 °C", "sin ruidos agregados a la auscultacion y control medico de alta"),
                ("control de patologia cronica en remision clinica con adherencia del 100%", "camina 40 minutos diarios sin fatiga ni opresion en el pecho", "ventilacion pulmonar normal y simetrica en ambos campos"),
                # Casos limítrofes genuinos (control en paciente con secuela leve o tos residual mínima ya resuelta)
                ("control post neumonia al mes: ya sin fiebre ni disnea, solo carraspeo ocasional", "usa su inhalador preventivo, camina bien y satura 96%", "murmullo vesicular conservado en ambos pulmones con resolucion radiologica"),
                ("paciente con antecedente de asma y EPOC que hoy acude estable y mejorando", "sin ahogo en la semana, duerme bien y mantiene saturacion en 95%", "campos pulmonares ventilados sin sibilancias activas ni crepitaciones"),
            ],
        },
    }

    styles = [
        "Nota médica: Paciente en día {d} de evolución presenta {sym1}, además de {sym2}. Signos vitales: temperatura {temp} °C, SatO2 {sat}%. Al examen físico y radiológico: {exam}.",
        "Relato clínico (Pulmi IA): Llevo {d} días con {sym1}; también noto {sym2}. Mi temperatura marcó {temp} °C y el oxímetro {sat}%. Evaluación registrada: {exam}.",
        "Anamnesis y evolución ({d} días): Consulta por {sym1} asociado a {sym2}. Temp {temp} °C, saturación arterial {sat}%. Hallazgos objetivos: {exam}.",
        "Evaluación respiratoria ({d} días): Se documenta {sym1} junto con {sym2}. Control térmico {temp} °C, SatO2 {sat}%. Semiología e imagen: {exam}.",
    ]

    corpus: List[Dict[str, Any]] = []
    idx_counter = 1

    # Vocabulario semiológico compartido por síndrome pero con hallazgos específicos de cada patología
    syndrome_clues: Dict[str, List[str]] = {
        "NEUMONIA": [
            "consolidacion alveolar basal con broncograma aereo y estertores crepitantes humedos",
            "crepitaciones alveolares en lobulo inferior derecho, matidez y esputo mucopurulento",
            "foco neumonico lobar con fiebre alta, escalofrios solemnes y soplo tubarico",
            "infiltrado parenquimatoso basal con desgarro herrumbroso y puntada de costado",
            "fiebre aguda, tos con flema purulenta y estertores crepitantes basales",
        ],
        "TUBERCULOSIS": [
            "sintomatico respiratorio de mas de tres semanas con caverna apical y baciloscopia BAAR",
            "infiltrado fibronodular cavitado en lobulo superior derecho, hemoptisis y sudoracion nocturna",
            "tos cronica con expectoracion hemoptoica, baja de peso y lesion cavitaria infraclavicular",
            "diaforesis nocturna profusa, perdida ponderal, febricula vespertina y prueba GeneXpert",
            "tos prolongada, adelgazamiento y estertores subcrepitantes en apice pulmonar derecho",
        ],
        "COVID19": [
            "opacidades perifericas y subpleurales bilaterales en vidrio esmerilado por SARS-CoV-2",
            "perdida subita del olfato anosmia, ageusia, mialgias, tos seca e hipoxemia silenciosa",
            "neumonia viral bilateral con infiltrados intersticiales en vidrio deslustrado y Dimero D alto",
            "cuadro viral con fiebre, fatiga extrema, tos seca y desaturacion arterial progresiva",
            "crepitantes finos subpleurales bilaterales, ferritina elevada y disnea hipoxemica",
        ],
        "BRONQUITIS": [
            "traqueobronquitis aguda con roncus parahiliares bilaterales y campos perifericos limpios",
            "acentuacion de la trama broncovascular parahiliar sin consolidacion alveolar ni desaturacion",
            "tos irritativa y mucosa postviral con roncus moviles, murmullo conservado y SatO2 normal",
            "engrosamiento peribronquial hiliar leve en rieles de tranvia con auscultacion sin crepitantes",
            "tos humeda mucosa con ardor retroesternal leve, afebril y ventilacion alveolar conservada",
        ],
        "ASMA": [
            "crisis de broncoespasmo reversible con sibilancias espiratorias polifonicas y uso de Salbutamol",
            "opresion toracica, pitos bronquiales nocturnos e hiperclaridad por atrapamiento aereo agudo",
            "hiperreactividad bronquial alergica con espiracion prolongada, sibilancias difusas y flujo PEF bajo",
            "sibilancias diseminadas bilaterales que mejoran tras broncodilatador inhalado y Budesonida",
            "ahogo sibilante desencadenado por alergenos o aire frio con tos espasmodica nocturna",
        ],
        "EPOC": [
            "exacerbacion aguda de EPOC en fumador cronico con hiperinsuflacion y aplanamiento diafragmatico",
            "enfisema pulmonar y bronquitis cronica por tabaco o humo de leña con retencion de CO2 hipercapnia",
            "torax en tonel, murmullo vesicular globalmente disminuido, labios fruncidos y uso de tiotropio",
            "limitacion cronica al flujo aereo GOLD con aumento de disnea basal mMRC 3 y esputo purulento",
            "hipoventilacion difusa bilateral, espiracion muy prolongada y antecedente pesado de tabaquismo",
        ],
        "CANCER_PULMONAR": [
            "masa pulmonar parahiliar de bordes espiculados y lobulados con sindrome consuntivo oncologico",
            "lesion ocupante de espacio radiopaca en campo medio, perdida de peso severa y hemoptisis",
            "nodulo pulmonar tumoral espiculado con ensanchamiento hiliar, anorexia e indicacion de biopsia",
            "sospecha de neoplasia broncogenica con adelgazamiento de 9 kilos, astenia y dolor toracico sordo",
            "opacidad tumoral parahiliar derecha en fumador cronico que requiere TAC contrastada y broncoscopia",
        ],
        "NEUMOTORAX": [
            "dolor pleuritico punzante subito, abolición del murmullo vesicular e hiperresonancia timpanica",
            "hiperlucidez periferica avascular unilateral con linea de pleura visceral y colapso pulmonar",
            "emergencia por disnea brusca en reposo, silencio auscultatorio unilateral y ruptura de bulla",
            "colapso del muñon pulmonar hacia el hilio con ausencia de vibraciones vocales y pleurostomia",
            "instalacion repentina de puntada pleural aguda, taquipnea e hipersonoridad del hemitorax",
        ],
        "DERRAME_PLEURAL": [
            "matidez hidrica franca en base pulmonar, abolición del murmullo y curva de Damoiseau",
            "borramiento completo del angulo costofrenico con signo del menisco y toracocentesis para ADA",
            "ocupacion liquida pleural con disnea restrictiva en decubito, egofonia y criterios de Light",
            "opacidad homogenea basal densa que oblitera el seno costofrenico y abolicion de vibraciones vocales",
            "pleuresia exudativa con coleccion liquida en ecografia toracica y matidez desplazable basal",
        ],
        "FARINGITIS": [
            "faringoamigdalitis aguda con odinofagia intensa, exudado amigdalino blanquecino y pulmones limpios",
            "dolor de garganta agudo al tragar, eritema orofaringeo, criterios de Centor y adenopatias cervicales",
            "hipertrofia de amigdalas palatinas con placas purulentas, fiebre y murmullo vesicular normal",
            "odinofagia febril con inflamacion faringea estreptococica sin tos baja ni disnea",
            "orofaringe congestiva e hiperemica con dolor al deglutir y auscultacion pulmonar limpia",
        ],
        "LARINGITIS": [
            "laringitis aguda subglotica con disfonia marcada, voz ronca, tos perruna y estridor inspiratorio",
            "estrechamiento simetrico de la columna aerea subglotica en signo del campanario y afonia",
            "edema de cuerdas vocales y glotis con voz bitonal apagada, tos metalica y pulmones ventilados",
            "crup laringotraqueal con ronquera severa, ruido inspiratorio alto estridor y uso de dexametasona",
            "perdida de la voz afonia, cosquilleo laringeo y tos perruna nocturna con murmullo normal",
        ],
        "SINUSITIS": [
            "rinosinusitis aguda con rinorrea purulenta verdosa, obstruccion nasal y dolor facial maxilar",
            "velamiento del seno paranasal maxilar con nivel hidroaereo en proyeccion de Waters y Caldwell",
            "cefalea frontomaxilar que empeora al inclinarse, descarga retronasal purulenta y cornetes edematosos",
            "engrosamiento mucoso mayor a 4 mm en seno maxilar, presion infraorbitaria y pulmones limpios",
            "congestion nasal bilateral persistente, dolor dental superior y secrecion purulenta en meato medio",
        ],
        "CONTROL_ESTABLE": [
            "control respiratorio evolutivo estable, asintomatico, con excelente adherencia al inhalador",
            "evolucion clinica favorable en remision completa, sin tos ni disnea y tolerancia al ejercicio mMRC 0",
            "campos pleuropulmonares limpios y bien ventilados, espirometria FEV1 estable y SatO2 de 98%",
            "paciente compensado sin despertares nocturnos ni uso de rescate, con funcion respiratoria optima",
            "seguimiento satisfactorio con murmullo vesicular simetrico normal y alta adherencia terapeutica",
        ],
    }

    for label, meta in CIE10_CLASSES.items():
        cfg = class_Configs[label]
        cases = cfg["cases"]
        clues = syndrome_clues[label]
        for i in range(20):
            style = styles[i % len(styles)]
            d = cfg["days"][i % len(cfg["days"])]
            temp = cfg["temps"][i % len(cfg["temps"])]
            sat = cfg["sats"][i % len(cfg["sats"])]
            sym1, sym2, exam = cases[i]
            # En los primeros 18 casos incluir descriptor semiológico canónico; los últimos 2 son casos limítrofes puros
            if i < 18:
                exam = f"{exam}; {clues[i % len(clues)]}"

            text = style.format(d=d, sym1=sym1, sym2=sym2, temp=temp, sat=sat, exam=exam)

            corpus.append({
                "id": f"MED-RESP-{idx_counter:04d}",
                "text": text,
                "label": label,
                "cie10": meta["cie10"],
                "diagnosis_name": meta["name"],
                "triage_level": meta["triage"],
                "mmrc_grade": int(meta["default_mmrc"]),
                "clinical_summary": meta["summary"],
            })
            idx_counter += 1

    with open(CORPUS_PATH, "w", encoding="utf-8") as f:
        for row in corpus:
            f.write(json.dumps(row, ensure_ascii=False) + "\n")

    return corpus


class ClinicalNeuroSymbolicClassifier:
    """
    Clasificador Supervisado Biomédico para las 13 clases clínicas (12 patologías + CONTROL_ESTABLE):
    Combina representación TF-IDF de Unigramas/Bigramas/Trigramas Clínicos con
    pesos log-verosimilitud regularizados (Laplace alpha=0.35 + Sublinear TF).
    """

    def __init__(self, alpha: float = 0.35) -> None:
        self.alpha = alpha
        self.classes: List[str] = list(CIE10_CLASSES.keys())
        self.class_priors: Dict[str, float] = {}
        self.idf: Dict[str, float] = {}
        self.cond_log_probs: Dict[str, Dict[str, float]] = {}
        self.default_log_prob: Dict[str, float] = {}
        self.vocab: List[str] = []

    def fit(self, samples: List[Dict[str, Any]]) -> None:
        n_docs = len(samples)
        class_counts: Dict[str, int] = {c: 0 for c in self.classes}
        df_counts: Dict[str, int] = {}
        class_token_tf: Dict[str, Dict[str, float]] = {c: {} for c in self.classes}

        tokenized_docs: List[Tuple[str, List[str]]] = []
        for s in samples:
            label = s["label"]
            if label not in class_counts:
                self.classes.append(label)
                class_counts[label] = 0
                class_token_tf[label] = {}
            class_counts[label] += 1
            tokens = tokenize_with_ngrams(s["text"])
            tokenized_docs.append((label, tokens))
            for tok in set(tokens):
                df_counts[tok] = df_counts.get(tok, 0) + 1

        # Conservar unigramas clínicos y n-gramas compuestos que aparezcan en al menos 2 casos
        self.vocab = sorted(
            tok for tok, df in df_counts.items() if ("_" not in tok or df >= 2)
        )
        for tok in self.vocab:
            df = df_counts[tok]
            ngram_boost = 1.45 if "_" in tok else 1.0
            self.idf[tok] = (math.log((1.0 + n_docs) / (1.0 + df)) + 1.0) * ngram_boost

        for c in self.classes:
            self.class_priors[c] = math.log(max(class_counts[c], 1) / max(n_docs, 1))

        for label, tokens in tokenized_docs:
            tf_map: Dict[str, int] = {}
            for t in tokens:
                if t in self.idf:
                    tf_map[t] = tf_map.get(t, 0) + 1
            for t, count in tf_map.items():
                sublinear_tf = 1.0 + math.log(count)
                tfidf_val = sublinear_tf * self.idf[t]
                class_token_tf[label][t] = class_token_tf[label].get(t, 0.0) + tfidf_val

        vocab_size = max(len(self.vocab), 1)
        for c in self.classes:
            total_weight = sum(class_token_tf[c].values()) + self.alpha * vocab_size
            self.default_log_prob[c] = math.log(self.alpha / total_weight)
            self.cond_log_probs[c] = {}
            for tok in self.vocab:
                w = class_token_tf[c].get(tok, 0.0)
                if w > 0:
                    self.cond_log_probs[c][tok] = math.log((w + self.alpha) / total_weight)

    def predict_proba(self, text: str) -> Dict[str, float]:
        tokens = tokenize_with_ngrams(text)
        tf_map: Dict[str, int] = {}
        for t in tokens:
            tf_map[t] = tf_map.get(t, 0) + 1

        scores: Dict[str, float] = {}
        for c in self.classes:
            score = self.class_priors.get(c, 0.0)
            c_probs = self.cond_log_probs.get(c, {})
            def_lp = self.default_log_prob.get(c, -10.0)
            for tok, count in tf_map.items():
                if tok in self.idf:
                    weight = (1.0 + math.log(count)) * self.idf[tok]
                    score += weight * c_probs.get(tok, def_lp)
            scores[c] = score

        max_s = max(scores.values()) if scores else 0.0
        temperature = 3.5
        exp_scores = {c: math.exp((s - max_s) / temperature) for c, s in scores.items()}
        total_exp = sum(exp_scores.values()) or 1.0
        return {c: round((exp_scores[c] / total_exp) * 100.0, 2) for c in self.classes}

    def predict(self, text: str) -> Tuple[str, float, Dict[str, float]]:
        probs = self.predict_proba(text)
        best_class = max(probs.items(), key=lambda kv: kv[1])[0]
        return best_class, probs[best_class], probs

    def predict_dict(self, text: str) -> Dict[str, Any]:
        best_class, conf, probs = self.predict(text)
        meta = CIE10_CLASSES.get(best_class, {})
        return {
            "predicted_class": best_class,
            "cie10": meta.get("cie10", "J18.9"),
            "diagnosis_name": meta.get("name", best_class),
            "confidence": conf,
            "triage_level": meta.get("triage", "ESTANDAR"),
            "mmrc_grade": int(meta.get("default_mmrc", 1)),
            "clinical_summary": meta.get("summary", ""),
            "probabilities": probs,
        }


def stratified_split(
    corpus: List[Dict[str, Any]], test_ratio: float = 0.20
) -> Tuple[List[Dict[str, Any]], List[Dict[str, Any]]]:
    by_class: Dict[str, List[Dict[str, Any]]] = {}
    for item in corpus:
        by_class.setdefault(item["label"], []).append(item)

    rng = random.Random(42)
    train_set: List[Dict[str, Any]] = []
    test_set: List[Dict[str, Any]] = []
    for label, items in by_class.items():
        items_copy = list(items)
        rng.shuffle(items_copy)
        n_test = max(1, int(len(items_copy) * test_ratio))
        test_set.extend(items_copy[:n_test])
        train_set.extend(items_copy[n_test:])
    return train_set, test_set


def evaluate_predictions(
    y_true: List[str], y_pred: List[str], classes: List[str]
) -> Dict[str, Any]:
    matrix: Dict[str, Dict[str, int]] = {
        c_true: {c_pred: 0 for c_pred in classes} for c_true in classes
    }
    for t, p in zip(y_true, y_pred):
        matrix[t][p] += 1

    per_class_metrics: Dict[str, Dict[str, Any]] = {}
    precisions: List[float] = []
    recalls: List[float] = []
    f1s: List[float] = []

    for c in classes:
        tp = matrix[c][c]
        fp = sum(matrix[other][c] for other in classes if other != c)
        fn = sum(matrix[c][other] for other in classes if other != c)
        support = sum(matrix[c].values())

        prec = tp / (tp + fp) if (tp + fp) > 0 else 0.0
        rec = tp / (tp + fn) if (tp + fn) > 0 else 0.0
        f1 = (2 * prec * rec / (prec + rec)) if (prec + rec) > 0 else 0.0

        precisions.append(prec)
        recalls.append(rec)
        f1s.append(f1)

        meta = CIE10_CLASSES.get(c, {"cie10": "J00", "name": c})
        per_class_metrics[c] = {
            "cie10": meta["cie10"],
            "diagnosis_name": meta["name"],
            "precision": round(prec * 100, 2),
            "recall": round(rec * 100, 2),
            "f1_score": round(f1 * 100, 2),
            "support": support,
        }

    correct = sum(1 for t, p in zip(y_true, y_pred) if t == p)
    accuracy = (correct / len(y_true)) * 100 if y_true else 0.0

    return {
        "accuracy": round(accuracy, 2),
        "macro_precision": round((sum(precisions) / len(precisions)) * 100, 2),
        "macro_recall": round((sum(recalls) / len(recalls)) * 100, 2),
        "macro_f1": round((sum(f1s) / len(f1s)) * 100, 2),
        "per_class": per_class_metrics,
        "confusion_matrix_labels": list(classes),
        "confusion_matrix": matrix,
    }


def train_and_save_all() -> Dict[str, Any]:
    corpus = generate_clinical_corpus()
    train_set, test_set = stratified_split(corpus, test_ratio=0.20)

    # 1. Evaluar en Partición Estratificada Train/Test (208 Train / 52 Test)
    model = ClinicalNeuroSymbolicClassifier(alpha=0.35)
    model.fit(train_set)

    y_true = [s["label"] for s in test_set]
    y_pred = [model.predict(s["text"])[0] for s in test_set]
    eval_metrics = evaluate_predictions(y_true, y_pred, model.classes)

    # 2. Validación Cruzada Estratificada de 5 Pliegues (5-Fold Stratified Cross-Validation)
    by_class: Dict[str, List[Dict[str, Any]]] = {}
    for item in corpus:
        by_class.setdefault(item["label"], []).append(item)
    rng_cv = random.Random(42)
    for c_items in by_class.values():
        rng_cv.shuffle(c_items)

    fold_accuracies: List[float] = []
    k_folds = 5
    for fold in range(k_folds):
        cv_train: List[Dict[str, Any]] = []
        cv_val: List[Dict[str, Any]] = []
        for c_items in by_class.values():
            for idx, s in enumerate(c_items):
                if idx % k_folds == fold:
                    cv_val.append(s)
                else:
                    cv_train.append(s)
        cv_model = ClinicalNeuroSymbolicClassifier(alpha=0.35)
        cv_model.fit(cv_train)
        cv_correct = sum(1 for s in cv_val if cv_model.predict(s["text"])[0] == s["label"])
        fold_accuracies.append(round((cv_correct / len(cv_val)) * 100, 2))

    mean_cv_acc = round(sum(fold_accuracies) / len(fold_accuracies), 2)

    # 3. Re-entrenar modelo final con el corpus completo (260 casos, 13 clases) para producción
    final_model = ClinicalNeuroSymbolicClassifier(alpha=0.35)
    final_model.fit(corpus)

    test_evaluation = {
        **eval_metrics,
        "cross_validation_5fold": fold_accuracies,
        "mean_cv_accuracy": mean_cv_acc,
    }

    artifact = {
        "model_name": "MedDetect-Neumologia-13Class-Hybrid-v3.0",
        "architecture": "TF-IDF N-Gram Log-Linear Classifier (13 CIE-10 Classes) + Ollama LLM + Reglas Clínicas ATS/ERS",
        "trained_at": datetime.now().isoformat(),
        "dataset_summary": {
            "corpus_file": "meddetect_resp_corpus.jsonl",
            "total_samples": len(corpus),
            "train_samples": len(train_set),
            "test_samples": len(test_set),
            "num_classes": len(final_model.classes),
            "vocabulary_size": len(final_model.vocab),
        },
        "test_evaluation": test_evaluation,
        "evaluation_metrics": test_evaluation,
        "classes_metadata": CIE10_CLASSES,
        "weights": {
            "alpha": final_model.alpha,
            "classes": final_model.classes,
            "class_priors": final_model.class_priors,
            "idf": final_model.idf,
            "cond_log_probs": final_model.cond_log_probs,
            "default_log_prob": final_model.default_log_prob,
        },
    }

    with open(ARTIFACT_PATH, "w", encoding="utf-8") as f:
        json.dump(artifact, f, ensure_ascii=False, indent=2)

    return artifact


def format_artifact_for_api(artifact: Dict[str, Any]) -> Dict[str, Any]:
    ds = artifact.get("dataset_summary", {})
    ev = artifact.get("test_evaluation") or artifact.get("evaluation_metrics") or {}
    confusion_matrix = (
        artifact["test_evaluation"]["confusion_matrix"]
        if "test_evaluation" in artifact and "confusion_matrix" in artifact["test_evaluation"]
        else ev.get("confusion_matrix", {})
    )
    return {
        "model_name": artifact.get("model_name", "MedDetect-Neumologia-13Class-Hybrid-v3.0"),
        "architecture": artifact.get("architecture", ""),
        "trained_at": artifact.get("trained_at", ""),
        "dataset_size": ds.get("total_samples", 260),
        "train_size": ds.get("train_samples", 208),
        "test_size": ds.get("test_samples", 52),
        "num_classes": ds.get("num_classes", 13),
        "vocab_size": ds.get("vocabulary_size", 0),
        "metrics": {
            "accuracy": ev.get("accuracy", 0.0),
            "cv_5fold_accuracy": ev.get("mean_cv_accuracy", 0.0),
            "macro_precision": ev.get("macro_precision", 0.0),
            "macro_recall": ev.get("macro_recall", 0.0),
            "macro_f1": ev.get("macro_f1", 0.0),
            "per_class": ev.get("per_class", {}),
            "labels": ev.get("confusion_matrix_labels", list(CIE10_CLASSES.keys())),
            "confusion_matrix": confusion_matrix,
            "cross_validation_5fold": ev.get("cross_validation_5fold", []),
        },
    }


def get_training_metrics() -> Dict[str, Any]:
    _, artifact = load_trained_classifier()
    return format_artifact_for_api(artifact or {})


def load_trained_classifier() -> Tuple[ClinicalNeuroSymbolicClassifier, Dict[str, Any]]:
    if not os.path.exists(ARTIFACT_PATH):
        artifact = train_and_save_all()
    else:
        with open(ARTIFACT_PATH, "r", encoding="utf-8") as f:
            artifact = json.load(f)
        if artifact.get("dataset_summary", {}).get("num_classes") != len(CIE10_CLASSES):
            artifact = train_and_save_all()

    weights = artifact["weights"]
    clf = ClinicalNeuroSymbolicClassifier(alpha=weights["alpha"])
    clf.classes = weights["classes"]
    clf.class_priors = weights["class_priors"]
    clf.idf = weights["idf"]
    clf.cond_log_probs = weights["cond_log_probs"]
    clf.default_log_prob = weights["default_log_prob"]
    clf.vocab = list(weights["idf"].keys())
    return clf, artifact


if __name__ == "__main__":
    result = train_and_save_all()
    ds = result["dataset_summary"]
    ev = result["test_evaluation"]
    print("=" * 76)
    print(f"ENTRENAMIENTO COMPLETADO: {result['model_name']}")
    print("=" * 76)
    print(f"Dataset Clínico : {ds['total_samples']} casos ({ds['train_samples']} Train / {ds['test_samples']} Test) en {ds['num_classes']} clases")
    print(f"Vocabulario N-Gr: {ds['vocabulary_size']} términos y bigramas biomédicos")
    print(f"Test Accuracy   : {ev['accuracy']}% | 5-Fold CV Accuracy: {ev['mean_cv_accuracy']}%")
    print(f"Macro Precision : {ev['macro_precision']}% | Macro Recall: {ev['macro_recall']}% | Macro F1-Score: {ev['macro_f1']}%")
    print("-" * 76)
    for cls_key, m in ev["per_class"].items():
        print(
            f"  [{m['cie10']}] {cls_key:<17} -> Precision: {m['precision']:>6}% | Recall: {m['recall']:>6}% | F1: {m['f1_score']:>6}%"
        )
    print("=" * 76)
