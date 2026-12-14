"""Decode original, untrimmed Pixel footage. Requires numpy and opencv-python.

python decode_camera.py clip.mp4 frames.csv --capture-fps 240
Use the sensor rate, not slow-motion playback fps. Times assume each captured
sample occurs once in the file. Check for retiming, interpolation and gaps.
"""
import argparse
import csv
from pathlib import Path

import cv2
import numpy as np


def read_target(image):
    """Locate the white surround and read a thin strip across its centre."""
    height, width = image.shape[:2]
    scale = min(1., 960 / max(width, height))
    if scale < 1:
        image = cv2.resize(image, None, fx=scale, fy=scale)
    grey = cv2.cvtColor(image, cv2.COLOR_BGR2GRAY)
    threshold, mask = cv2.threshold(grey, 0, 255, cv2.THRESH_OTSU)
    contours = cv2.findContours(mask, cv2.RETR_LIST, cv2.CHAIN_APPROX_SIMPLE)[0]
    for contour in sorted(contours, key=cv2.contourArea, reverse=True):
        if cv2.contourArea(contour) < grey.size * .012:
            break
        quad = cv2.approxPolyDP(contour, .012 * cv2.arcLength(contour, True), True)
        if len(quad) != 4 or not cv2.isContourConvex(quad):
            continue
        points = quad.reshape(4, 2).astype(np.float32)
        edges = np.linalg.norm(np.roll(points, -1, axis=0) - points, axis=1)
        if not 4 < edges.max() / edges.min() < 9:
            continue
        points = np.roll(points, -edges.argmax(), axis=0)
        dst = np.float32([[0, 0], [720, 0], [720, 120], [0, 120]])
        transform = cv2.getPerspectiveTransform(points, dst)
        strip = cv2.warpPerspective(grey, transform, (720, 120))
        cells = strip[55:65, 40:680].reshape(10, 32, 20)
        levels = cells[:, :, 6:14].mean(axis=(0, 2))
        contrast = levels[::2] - levels[1::2]
        strength = np.abs(contrast)
        if strength.min() < max(22, .32 * np.median(strength)):
            continue
        if contrast[0] < 0:
            contrast = -contrast[::-1]
        if contrast[-1] < 0:
            continue
        bits = contrast > 0
        # The XOR of the Gray bits must equal the alternating parity cell.
        binary = np.logical_xor.accumulate(bits[1:14])
        if binary[-1] != bits[14]:
            continue
        code = int(binary @ (1 << np.arange(12, -1, -1)))
        return code, round(float(strength.min()), 1)
    return None, None


def decode(video, log, capture_fps, output):
    with log.open(encoding="utf-8-sig", newline="") as src:
        rows = list(csv.DictReader(src))
    observed = {int(r["Code"]): [] for r in rows}
    if not rows or len(observed) != len(rows):
        raise ValueError("Expected one unique Code per presenter request.")
    movie = cv2.VideoCapture(str(video))
    if not movie.isOpened() or not np.isfinite(capture_fps) or capture_fps <= 0:
        raise ValueError("Check input video and sensor frame rate.")
    output.mkdir(parents=True, exist_ok=False)
    n = 0
    last = -1
    reversals = 0
    with (output / "samples.csv").open("w", newline="") as dst:
        writer = csv.writer(dst)
        writer.writerow(["Sample", "FileTimeMs", "Code", "Contrast", "Status"])
        while True:
            ok, image = movie.read()
            if not ok:
                break
            code, contrast = read_target(image)
            if code in observed:
                status = "read"
                if code < last:
                    status = "backwards"
                    reversals += 1
                observed[code].append(n)
                last = code
            elif code in (0, 4096):
                status = "ready"
            else:
                status = "unreadable" if code is None else "outside log"
            writer.writerow([n, movie.get(cv2.CAP_PROP_POS_MSEC), code, contrast, status])
            n += 1
            if n % 500 == 0:
                print(f"{n} camera samples", flush=True)
    movie.release()

    # Missing codes are not proof of dropped frames. Keep ambiguous gaps
    # visible instead of interpolating them or filling from the PTB log.
    with (output / "matched.csv").open("w", newline="") as dst:
        writer = csv.writer(dst)
        writer.writerow(list(rows[0]) + ["FirstSample", "LastSample", "Samples",
                                         "Contiguous", "SampledDurationMs"])
        for row in rows:
            hits = observed[int(row["Code"])]
            extra = ["", "", 0, "", ""]
            if hits:
                contiguous = hits[-1] - hits[0] + 1 == len(hits)
                duration = len(hits) * 1000 / capture_fps if contiguous else ""
                extra = [hits[0], hits[-1], len(hits), contiguous, duration]
            writer.writerow(list(row.values()) + extra)
    print(f"{n} samples at assumed {capture_fps:g} fps, {reversals} reversals")
    for mode in ("blocking", "immediate"):
        codes = [int(r["Code"]) for r in rows if r["Condition"] == mode]
        found = [c for c in codes if observed[c]]
        print(f"{mode}: {len(found)}/{len(codes)} codes seen")
        if len(found) > 1:
            span = observed[found[-1]][0] - observed[found[0]][0]
            if span > 0 and not reversals:
                rate = (found[-1] - found[0]) * capture_fps / span
                print(f"  Counter advanced at {rate:.2f} IDs/s (not unique displayed fps)")
    if not any(observed.values()):
        raise ValueError("No matching frames. Check framing, orientation and log.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("video", type=Path)
    parser.add_argument("log", type=Path)
    parser.add_argument("--capture-fps", required=True, type=float)
    parser.add_argument("--output", type=Path, default=Path("camera-results"))
    args = parser.parse_args()
    decode(args.video, args.log, args.capture_fps, args.output)
