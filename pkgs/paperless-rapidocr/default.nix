# TODO: human review
# RapidOCR parser plugin. Runtime knobs are environment variables; set them
# with `services.paperless.settings`
#   PAPERLESS_RAPIDOCR_DISABLED = 1      # disable RapidOCR, Tesseract only
#   PAPERLESS_RAPIDOCR_GPU = 0           # force CPU (CUDA is used when available)
#   PAPERLESS_RAPIDOCR_DPI = 300         # OCR/text-layer render DPI
#   PAPERLESS_RAPIDOCR_THREADS = 4       # ONNX intra-op threads (default min(4, cpus))
{
  lib,
  fetchurl,
  pythonPackages,
}:
pythonPackages.buildPythonPackage {
  pname = "paperless-rapidocr";
  version = "0.5.0";
  format = "pyproject";

  src = ./.;

  nativeBuildInputs = [ pythonPackages.setuptools ];

  propagatedBuildInputs = with pythonPackages; [
    pillow
    pillow-heif
    pymupdf
    rapidocr
  ];

  # nixpkgs' rapidocr pre-bundles PP-OCRv6_det_small, v4 cls, and PP-OCRv6_rec_small.
  # Bundle PP-OCRv6_rec_medium (preserves English word spaces and Traditional Chinese)
  # and PP-OCRv5 cls (avoids falsely flipping upright English lines 180°) hermetically.
  postInstall = ''
    modelsDir="$out/${pythonPackages.python.sitePackages}/paperless_rapidocr/models"
    mkdir -p "$modelsDir"
    ln -s ${
      fetchurl {
        url = "https://www.modelscope.cn/models/RapidAI/RapidOCR/resolve/v3.9.2/onnx/PP-OCRv6/rec/PP-OCRv6_rec_medium.onnx";
        hash = "sha256-7vREgp274Y1/6lmj9ut1ZHUY0rOpVo0nyS5ClAIEiUs=";
      }
    } "$modelsDir/PP-OCRv6_rec_medium.onnx"
    ln -s ${
      fetchurl {
        url = "https://www.modelscope.cn/models/RapidAI/RapidOCR/resolve/v3.9.2/onnx/PP-OCRv5/cls/ch_PP-LCNet_x0_25_textline_ori_cls_mobile.onnx";
        hash = "sha256-VDea5RdNAmeAIV/HSKfzGRDe42gY5j1J4X3FmOzILfc=";
      }
    } "$modelsDir/ch_PP-LCNet_x0_25_textline_ori_cls_mobile.onnx"
  '';

  # Imports need a configured Django/Paperless environment.
  doCheck = false;

  meta = {
    description = "Paperless-ngx parser plugin using RapidOCR (PaddleOCR PP-OCRv6, ONNX)";
    homepage = "https://github.com/RapidAI/RapidOCR";
    license = lib.licenses.asl20;
    platforms = lib.platforms.linux;
  };
}
