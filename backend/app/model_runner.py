import argparse
import hashlib
import json
import math
import time
from pathlib import Path
from typing import Any


RESULT_PREFIX = "CAMPUSFLOW_MODEL_RESULT="
TARGET_CLASS_NAMES = {"bike", "bicycle"}
IMAGE_SIZE = 640
ANNOTATION_MAX_SIDE = 1600
ANNOTATION_JPEG_QUALITY = 88


def _sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as stream:
        for chunk in iter(lambda: stream.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def _elapsed_ms(started: float) -> int:
    return max(0, round((time.perf_counter() - started) * 1000))


def _select_device() -> str:
    import torch

    return "cuda:0" if torch.cuda.is_available() else "cpu"


def _warm_up(model: Any, device: str) -> None:

    try:
        import numpy as np

        blank = np.zeros((64, 64, 3), dtype=np.uint8)
        model.predict(
            source=blank,
            conf=0.5,
            imgsz=64,
            device=0 if device.startswith("cuda:") else device,
            half=device.startswith("cuda:"),
            verbose=False,
        )
    except Exception:

        pass


def load_model(weights: Path, *, timings: dict[str, int] | None = None) -> tuple[Any, str, str, int]:
    started = time.perf_counter()
    from ultralytics import YOLO

    device = _select_device()
    imported = time.perf_counter()
    model = YOLO(str(weights))
    loaded = time.perf_counter()
    _warm_up(model, device)
    warmed = time.perf_counter()
    model_load_ms = _elapsed_ms(started)
    model_version = f"ultralytics:{weights.name}:sha256:{_sha256(weights)}"
    if timings is not None:
        timings.update(dependency_import_ms=round((imported - started) * 1000), weight_load_ms=round((loaded - imported) * 1000), warmup_ms=round((warmed - loaded) * 1000), weight_hash_ms=_elapsed_ms(warmed))
    return model, model_version, device, model_load_ms


def _image_dimensions(results: list[Any]) -> tuple[int, int]:
    if not results:
        raise RuntimeError("模型未返回图像尺寸")
    shape = getattr(results[0], "orig_shape", None)
    if shape is None or len(shape) < 2:
        raise RuntimeError("模型未返回有效图像尺寸")
    height = int(shape[0])
    width = int(shape[1])
    if width <= 0 or height <= 0:
        raise RuntimeError("模型返回的图像尺寸无效")
    return width, height


def _save_annotation(results: list[Any], output: Path) -> None:
    if not results:
        raise RuntimeError("模型未返回可标注图像")
    import cv2

    output.parent.mkdir(parents=True, exist_ok=True)
    annotated = results[0].plot()
    height, width = annotated.shape[:2]
    longest_side = max(height, width)
    if longest_side > ANNOTATION_MAX_SIDE:
        scale = ANNOTATION_MAX_SIDE / longest_side
        resized = (max(1, round(width * scale)), max(1, round(height * scale)))
        annotated = cv2.resize(annotated, resized, interpolation=cv2.INTER_AREA)
    if output.suffix.lower() in {".jpg", ".jpeg"}:
        saved = cv2.imwrite(str(output), annotated, [cv2.IMWRITE_JPEG_QUALITY, ANNOTATION_JPEG_QUALITY])
    else:
        saved = cv2.imwrite(str(output), annotated)
    if not saved:
        raise RuntimeError("标注图保存失败")


def run(
    weights: Path,
    image: Path,
    confidence: float,
    output: Path | None = None,
    *,
    model: Any = None,
    model_version: str | None = None,
    device: str | None = None,
    model_load_ms: int | None = None,
) -> dict[str, Any]:
    provider_started = time.perf_counter()
    if output is not None and output.resolve() == image.resolve():
        raise ValueError("标注图输出不能覆盖原图")
    if model is None:
        model, resolved_version, resolved_device, resolved_load_ms = load_model(weights)
    else:
        resolved_version = model_version or f"ultralytics:{weights.name}:sha256:{_sha256(weights)}"
        resolved_device = device or _select_device()
        resolved_load_ms = model_load_ms if model_load_ms is not None else 0
    predict_device = 0 if resolved_device.startswith("cuda:") else resolved_device
    decode_started: float | None = None
    decode_ms: int | None = None

    def on_predict_start(_: Any) -> None:
        nonlocal decode_started
        decode_started = time.perf_counter()

    def on_batch_start(_: Any) -> None:
        nonlocal decode_ms
        if decode_started is not None and decode_ms is None:
            decode_ms = _elapsed_ms(decode_started)

    callbacks = getattr(model, "callbacks", {}) or {}
    predict_hooks = [(event, hook) for event, hook in (("on_predict_start", on_predict_start), ("on_predict_batch_start", on_batch_start)) if isinstance(callbacks.get(event), list)]
    for event, hook in predict_hooks:
        callbacks[event].append(hook)
    started = time.perf_counter()
    try:
        results = model.predict(
            source=str(image),
            conf=confidence,
            iou=0.5,
            imgsz=IMAGE_SIZE,
            device=predict_device,
            half=resolved_device.startswith("cuda:"),
            verbose=False,
        )
    finally:
        for event, hook in predict_hooks:
            callbacks[event].remove(hook)
    inference_ms = _elapsed_ms(started)
    image_width, image_height = _image_dimensions(results)
    detections: list[dict[str, Any]] = []
    confidences: list[float] = []
    for result in results:
        names = getattr(result, "names", {})
        boxes = getattr(result, "boxes", None)
        if boxes is None:
            continue
        for box in boxes:
            class_id = int(box.cls[0].item())
            class_name = str(names.get(class_id, class_id) if isinstance(names, dict) else names[class_id]).strip().lower()
            if class_name not in TARGET_CLASS_NAMES:
                continue
            score = float(box.conf[0].item())
            coordinates = [round(float(value), 4) for value in box.xyxy[0].tolist()]
            detections.append({"class_id": class_id, "class_name": class_name, "confidence": score, "bbox_xyxy": coordinates})
            confidences.append(score)
    annotation_ms: int | None = None
    if output is not None:
        annotation_started = time.perf_counter()
        _save_annotation(results, output)
        annotation_ms = _elapsed_ms(annotation_started)
    valid_confidences = [score for score in confidences if math.isfinite(score) and 0 <= score <= 1]
    average_confidence = round(sum(valid_confidences) / len(valid_confidences), 6) if valid_confidences else None
    timings = {"predict_including_decode_ms": inference_ms}
    if decode_ms is not None:
        timings["decode_batch_ms"] = decode_ms
    if annotation_ms is not None:
        timings["annotation_ms"] = annotation_ms
    speed = getattr(results[0], "speed", {}) or {}
    for phase in ("preprocess", "inference", "postprocess"):
        value = speed.get(phase)
        if isinstance(value, (int, float)) and math.isfinite(value) and value >= 0:
            timings[f"{phase}_ms"] = round(value)
    return {
        "count": len(detections),
        "confidence": average_confidence,
        "quality_status": "VALID",
        "model_version": resolved_version,
        "model_load_ms": resolved_load_ms,
        "inference_ms": inference_ms,
        "timings_ms": timings,
        "annotation_ms": annotation_ms,
        "provider_elapsed_ms": _elapsed_ms(provider_started),
        "image_width": image_width,
        "image_height": image_height,
        "device": resolved_device,
        "imgsz": IMAGE_SIZE,
        "detections": detections,
        "raw_output": {"frames": len(results), "target_class_names": sorted(TARGET_CLASS_NAMES), "detections": detections},
    }


def main() -> None:
    parser = argparse.ArgumentParser(description="CampusFlow 受控本地单车计数进程")
    parser.add_argument("--weights", required=True, type=Path)
    parser.add_argument("--image", required=True, type=Path)
    parser.add_argument("--confidence", required=True, type=float)
    parser.add_argument("--output", type=Path)
    arguments = parser.parse_args()
    if arguments.output is None:
        result = run(arguments.weights.resolve(), arguments.image.resolve(), arguments.confidence)
    else:
        result = run(arguments.weights.resolve(), arguments.image.resolve(), arguments.confidence, arguments.output.resolve())
    print(RESULT_PREFIX + json.dumps(result, ensure_ascii=False, separators=(",", ":")))


if __name__ == "__main__":
    main()
