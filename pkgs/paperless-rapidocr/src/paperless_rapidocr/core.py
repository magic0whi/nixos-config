"""RapidOCR (PaddleOCR PP-OCRv6, ONNX) document OCR.

Pure helpers with no Django/Paperless imports, so they can be exercised
standalone. The parser plugin in :mod:`paperless_rapidocr.parser` is a thin
Paperless integration around :func:`ocr_document`.
"""

from __future__ import annotations

import logging
import os
import re
from dataclasses import dataclass
from pathlib import Path

import pymupdf
from PIL import Image
from PIL import ImageOps

try:
    from pillow_heif import register_heif_opener
except ImportError:
    pass
else:
    register_heif_opener()

logger = logging.getLogger("paperless.parsing.rapidocr")

WORD_RE = re.compile(r"\w", re.UNICODE)
# Glyphs with no usable ToUnicode mapping extract as U+FFFF (MuPDF) or U+FFFD
# (poppler). A layer made only of these is not text at all.
JUNK_CHAR_RE = re.compile("[\ufffd\ufffe\uffff]")

CJK_FONT = "china-s"  # MuPDF built-in Droid Sans Fallback (covers zh-Hans/zh-Hant)
DEFAULT_DPI = 300
# RapidOCR's Global.max_side_len defaults to 2000; elongated images (e.g. tall
# mobile screenshots or long receipts) get crushed along the short axis unless
# tiled into overlapping strips first.
TILE_MAX_SIDE = 2000
TILE_OVERLAP = 240
TILE_ASPECT_RATIO = 2.0

_engine = None
_TRUTHY = {"1", "true", "yes", "on", "auto"}


def _gpu_requested() -> bool:
    """CUDA is used by default when available; set the env var to 0 to force CPU."""
    value = os.environ.get("PAPERLESS_RAPIDOCR_GPU", "auto").strip().lower()
    return value in _TRUTHY


def _cuda_available() -> bool:
    try:
        import onnxruntime as ort

        return "CUDAExecutionProvider" in ort.get_available_providers()
    except Exception:
        return False


_MODELS_DIR = Path(__file__).resolve().parent / "models"


def _patch_rapidocr_ort() -> None:
    """Patch RapidOCR's ONNX Runtime session setup.

    1. RapidOCR requires ``onnxruntime.get_device() == "GPU"``, but Nix builds
       enable OpenVINO alongside CUDA so ``get_device()`` returns
       ``"GPU-OPENVINO_CPU"`` and RapidOCR silently falls back to CPU. Trust
       the provider list instead.
    2. Disable ``enable_mem_pattern``: OCR text crops have variable widths per
       batch, so caching fixed-shape memory plans bloats VRAM and slows down
       inference.
    """
    from rapidocr.inference_engine.onnxruntime import main as ort_main
    from rapidocr.inference_engine.onnxruntime import provider_config as pc

    if getattr(pc.ProviderConfig, "_paperless_ort_patch", False):
        return

    def _is_cuda_available(self) -> bool:
        if not self.cfg_use_cuda:
            return False
        if pc.EP.CUDA_EP.value in self.had_providers:
            return True
        logger.warning(
            "RapidOCR: CUDAExecutionProvider missing (%s); using %s",
            self.had_providers,
            self.default_provider,
        )
        return False

    orig_init_sess_opts = ort_main.OrtInferSession._init_sess_opts

    def _init_sess_opts(cfg):
        sess_opt = orig_init_sess_opts(cfg)
        sess_opt.enable_mem_pattern = False
        return sess_opt

    pc.ProviderConfig.is_cuda_available = _is_cuda_available
    ort_main.OrtInferSession._init_sess_opts = staticmethod(_init_sess_opts)
    pc.ProviderConfig._paperless_ort_patch = True


def get_engine():
    """Return a process-wide RapidOCR engine (model load is expensive)."""
    global _engine
    if _engine is None:
        from rapidocr import ModelType
        from rapidocr import OCRVersion
        from rapidocr import RapidOCR

        # Paperless exports OMP_NUM_THREADS=1 for the Tesseract pipeline; set
        # the ONNX Runtime pool explicitly so OCR is not single-threaded.
        try:
            threads = int(os.environ.get("PAPERLESS_RAPIDOCR_THREADS", "0"))
        except ValueError:
            threads = 0
        if threads <= 0:
            threads = min(4, os.cpu_count() or 1)

        _patch_rapidocr_ort()

        params: dict[str, object] = {
            "EngineConfig.onnxruntime.intra_op_num_threads": threads,
            "Det.ocr_version": OCRVersion.PPOCRV6,
            "Det.model_type": ModelType.SMALL,
        }
        rec_medium = _MODELS_DIR / "PP-OCRv6_rec_medium.onnx"
        if rec_medium.is_file():
            params.update(
                {
                    "Rec.ocr_version": OCRVersion.PPOCRV6,
                    "Rec.model_type": ModelType.MEDIUM,
                    "Rec.model_path": str(rec_medium),
                }
            )
        cls_v5 = _MODELS_DIR / "ch_PP-LCNet_x0_25_textline_ori_cls_mobile.onnx"
        if cls_v5.is_file():
            params.update(
                {
                    "Cls.ocr_version": OCRVersion.PPOCRV5,
                    "Cls.model_type": ModelType.MOBILE,
                    "Cls.model_path": str(cls_v5),
                }
            )

        if _gpu_requested():
            if _cuda_available():
                params.update(
                    {
                        "EngineConfig.onnxruntime.use_cuda": True,
                        "EngineConfig.onnxruntime.cuda_ep_cfg.arena_extend_strategy": "kSameAsRequested",
                        "EngineConfig.onnxruntime.cuda_ep_cfg.cudnn_conv_algo_search": "HEURISTIC",
                    }
                )
                logger.info("RapidOCR: using CUDAExecutionProvider")
            else:
                logger.info(
                    "RapidOCR: GPU requested but CUDAExecutionProvider is unavailable, using CPU",
                )
        _engine = RapidOCR(params=params)
    return _engine


@dataclass
class OcrResult:
    text: str
    letters: int
    pages: int


@dataclass
class PdfProfile:
    """Cheap summary of a PDF's existing text layer.

    *text_chars* only counts extractable characters: replacement and unmapped
    glyphs are ignored, so a broken text layer (Type 3 fonts, missing
    ToUnicode) does not count as text.

    *invisible_text* is true when the layer was added by OCR (glyphs painted
    with text render mode 3), as opposed to a born-digital PDF where the text
    is the visible content itself.
    """

    pages: int
    text_chars: int
    invisible_text: bool

    @property
    def has_text(self) -> bool:
        return self.text_chars >= 64


def _extractable_chars(page: "pymupdf.Page") -> int:
    """Length of *page*'s text layer without whitespace or unmapped glyphs."""
    return len(JUNK_CHAR_RE.sub("", re.sub(r"\s+", "", page.get_text())))


def _is_invisible_text(page: "pymupdf.Page") -> bool:
    """True when every glyph on *page* is drawn in render mode 3 (OCR layer)."""
    try:
        spans = page.get_texttrace()
    except Exception:
        return False
    return bool(spans) and all(span.get("type") == 3 for span in spans)


def pdf_profile(path: Path, *, pages: int = 3) -> PdfProfile:
    """Summarise the text layer of the first *pages* pages."""
    try:
        with pymupdf.open(path) as doc:
            if not doc.is_pdf:
                return PdfProfile(pages=0, text_chars=0, invisible_text=False)
            limit = min(pages, doc.page_count)
            chars = 0
            with_text = 0
            invisible = 0
            for index in range(limit):
                page = doc[index]
                page_chars = _extractable_chars(page)
                chars += page_chars
                if page_chars:
                    with_text += 1
                    invisible += _is_invisible_text(page)
    except Exception:
        return PdfProfile(pages=0, text_chars=0, invisible_text=False)
    return PdfProfile(
        pages=limit,
        text_chars=chars,
        invisible_text=with_text > 0 and invisible == with_text,
    )


def pdf_native_text(path: Path) -> str:
    """Extract a PDF's own text layer, dropping unmapped glyphs."""
    parts: list[str] = []
    with pymupdf.open(path) as doc:
        for page in doc:
            parts.append(JUNK_CHAR_RE.sub("", page.get_text()))
    return "\n".join(part for part in parts if part.strip())


def _reading_order(lines: list) -> list:
    """Sort RapidOCR boxes top-to-bottom, left-to-right."""
    if not lines:
        return []
    heights = [abs(box[3][1] - box[0][1]) for box, _text, _conf in lines if box]
    tol = max(8.0, (sum(heights) / len(heights)) * 0.6) if heights else 12.0
    return sorted(
        lines,
        key=lambda item: (
            round(min(pt[1] for pt in item[0]) / tol),
            min(pt[0] for pt in item[0]),
        ),
    )


def _insert_text_layer(page: "pymupdf.Page", lines: list, pix: "pymupdf.Pixmap") -> None:
    sx = page.rect.width / pix.width
    sy = page.rect.height / pix.height
    for box, text, _conf in lines:
        if not text.strip():
            continue
        xs = [pt[0] for pt in box]
        ys = [pt[1] for pt in box]
        x0, x1 = min(xs), max(xs)
        y0, y1 = min(ys), max(ys)
        size = max(4.0, min(48.0, (y1 - y0) * sy * 0.8))
        origin = pymupdf.Point(x0 * sx, y1 * sy)
        box_w = max(1.0, (x1 - x0) * sx)
        text_w = pymupdf.get_text_length(text, fontname=CJK_FONT, fontsize=size)
        # CJK fallback metrics render Latin glyphs wider than proportional fonts;
        # compress horizontally to the detected box so lines do not clip at the
        # right page edge.
        morph = (origin, pymupdf.Matrix(box_w / text_w, 1.0)) if text_w > box_w else None
        page.insert_text(
            origin,
            text,
            fontname=CJK_FONT,
            fontsize=size,
            render_mode=3,  # invisible, text layer only
            morph=morph,
        )


def _load_as_pdf(
    src: Path,
    tmpdir: Path,
    dpi: int,
    *,
    mime_type: str | None = None,
) -> tuple["pymupdf.Document", int]:
    """Open *src* as a PDF document. Images are normalised (EXIF) first."""
    if mime_type is None or mime_type == "application/pdf":
        try:
            doc = pymupdf.open(src)
        except pymupdf.FileDataError:
            if mime_type == "application/pdf":
                raise
        else:
            if doc.is_pdf:
                return doc, dpi
            doc.close()

    with Image.open(src) as im:
        im = ImageOps.exif_transpose(im).convert("RGB")
        img_dpi = im.info.get("dpi", (dpi, dpi))[0]
        img_dpi = int(img_dpi) if isinstance(img_dpi, (int, float)) and img_dpi > 0 else dpi
        png = tmpdir / "image-page.png"
        im.save(png, dpi=(img_dpi, img_dpi))
    with pymupdf.open(png) as img_doc:
        pdf_bytes = img_doc.convert_to_pdf()
    return pymupdf.open("pdf", pdf_bytes), img_dpi


def _tile_ranges(
    total: int,
    tile_len: int = TILE_MAX_SIDE,
    overlap: int = TILE_OVERLAP,
) -> list[tuple[int, int, float, float]]:
    """Return ``(start, end, own_start, own_end)`` strips partitioning ``[0, total)``."""
    if total <= tile_len:
        return [(0, total, 0.0, float(total))]
    step = max(1, tile_len - overlap)
    starts = list(range(0, max(1, total - overlap), step))
    if starts[-1] + tile_len < total:
        starts.append(max(0, total - tile_len))
    if len(starts) >= 2 and starts[-1] == starts[-2]:
        starts.pop()
    ranges: list[tuple[int, int, float, float]] = []
    for idx, start in enumerate(starts):
        end = min(total, start + tile_len)
        own_start = (
            0.0
            if idx == 0
            else (min(total, starts[idx - 1] + tile_len) + start) / 2.0
        )
        own_end = (
            float(total)
            if idx == len(starts) - 1
            else (end + starts[idx + 1]) / 2.0
        )
        ranges.append((start, end, own_start, own_end))
    return ranges


def _ocr_image(engine, img: Image.Image) -> list:
    """Run RapidOCR on *img*, tiling elongated images to avoid severe downscaling."""
    width, height = img.size
    long_side = max(width, height)
    short_side = max(1, min(width, height))
    if long_side <= TILE_MAX_SIDE or long_side / short_side <= TILE_ASPECT_RATIO:
        output = engine(img)
        if output.boxes is None or output.txts is None or output.scores is None:
            return []
        return list(zip(output.boxes.tolist(), output.txts, output.scores))

    vertical = height >= width
    strips = _tile_ranges(height if vertical else width)
    logger.info(
        "RapidOCR: tiling %dx%d page into %d %s strips",
        width,
        height,
        len(strips),
        "vertical" if vertical else "horizontal",
    )
    kept: list = []
    for start, end, own_start, own_end in strips:
        crop = (
            img.crop((0, start, width, end))
            if vertical
            else img.crop((start, 0, end, height))
        )
        output = engine(crop)
        if output.boxes is None or output.txts is None or output.scores is None:
            continue
        for box, text, score in zip(output.boxes.tolist(), output.txts, output.scores):
            if vertical:
                shifted = [[pt[0], pt[1] + start] for pt in box]
                center = (
                    min(pt[1] for pt in shifted) + max(pt[1] for pt in shifted)
                ) / 2.0
            else:
                shifted = [[pt[0] + start, pt[1]] for pt in box]
                center = (
                    min(pt[0] for pt in shifted) + max(pt[0] for pt in shifted)
                ) / 2.0
            if own_start <= center < own_end:
                kept.append((shifted, text, score))
    return kept


def ocr_document(
    src: Path,
    dst: Path | None,
    *,
    dpi: int = DEFAULT_DPI,
    max_pages: int | None = None,
    strip_text: bool = False,
    mime_type: str | None = None,
    tmpdir: Path,
) -> OcrResult:
    """OCR *src* (PDF or image) and optionally write a searchable PDF to *dst*.

    Text is added as an invisible layer, so page images are left untouched.
    With *strip_text* the existing text layer is removed first (a scan that
    already carries OCR); images and vector art are preserved.
    """
    engine = get_engine()
    doc, page_dpi = _load_as_pdf(src, tmpdir, dpi, mime_type=mime_type)
    all_text: list[str] = []
    try:
        limit = doc.page_count if max_pages is None else min(max_pages, doc.page_count)

        if strip_text and doc.is_pdf:
            for index in range(limit):
                page = doc[index]
                page.add_redact_annot(page.rect)
                page.apply_redactions(
                    images=pymupdf.PDF_REDACT_IMAGE_NONE,
                    graphics=pymupdf.PDF_REDACT_LINE_ART_NONE,
                    text=pymupdf.PDF_REDACT_TEXT_REMOVE,
                )

        for index in range(limit):
            page = doc[index]
            pix = page.get_pixmap(dpi=page_dpi, colorspace=pymupdf.csRGB, alpha=False)
            page_img = Image.frombytes("RGB", (pix.width, pix.height), pix.samples)
            raw_lines = _ocr_image(engine, page_img)
            lines = _reading_order(raw_lines)
            all_text.extend(text for _box, text, _conf in lines)
            _insert_text_layer(page, lines, pix)

        text = "\n".join(t for t in all_text if t.strip())
        if dst is not None:
            doc.save(dst, garbage=3, deflate=True)
    finally:
        doc.close()

    letters = len(WORD_RE.findall(text))
    return OcrResult(
        text=text,
        letters=letters,
        pages=limit,
    )
