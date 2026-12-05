"""Verify both implementations against shared, independently specified fixture expectations."""

import json
import math
from pathlib import Path
import subprocess
import sys

ROOT = Path(__file__).resolve().parent
FIXTURES = ROOT / "fixtures.json"
ABS_TOLERANCE = 1e-9
REL_TOLERANCE = 1e-12
FLOAT_KEYS = {"observationMs", "lowerMs", "medianMs", "upperMs", "rawSI", "modalCenterMs"}


def verify_equal(actual, expected, path, *, subset=False):
    if type(expected) in (float, int):
        if type(actual) in (float, int):
            equal = actual == expected if path.rsplit(".", 1)[-1] not in FLOAT_KEYS else math.isclose(
                actual, expected, abs_tol=ABS_TOLERANCE, rel_tol=REL_TOLERANCE
            )
            if equal:
                return
    elif isinstance(expected, dict) and isinstance(actual, dict):
        if not subset and actual.keys() != expected.keys():
            raise ValueError(f"{path}: unexpected keys ({actual.keys() ^ expected.keys()})")
        for key, value in expected.items():
            if key not in actual:
                raise ValueError(f"{path}: missing {key}")
            verify_equal(actual[key], value, f"{path}.{key}", subset=subset)
        return
    elif isinstance(expected, list) and isinstance(actual, list) and len(expected) == len(actual):
        for index, (left, right) in enumerate(zip(actual, expected)):
            verify_equal(left, right, f"{path}[{index}]", subset=subset)
        return
    elif type(actual) is type(expected) and actual == expected:
        return
    raise ValueError(f"{path}: expected {expected!r}, got {actual!r}")


def execute(command):
    first = subprocess.check_output([*command, str(FIXTURES)])
    second = subprocess.check_output([*command, str(FIXTURES)])
    if first != second:
        raise ValueError(f"{command[0]}: repeated runs emitted different results")
    return json.loads(first)


def assert_rejects_nonsynthetic(command):
    fixture_input = json.loads(FIXTURES.read_text())
    fixture_input["synthetic"] = False
    result = subprocess.run(
        [*command, "-"], input=json.dumps(fixture_input), capture_output=True, text=True
    )
    if result.returncode == 0 or "synthetic" not in result.stderr.lower() or result.stdout:
        raise ValueError(f"{command[0]}: expected no results for a non-synthetic input")


def main():
    if len(sys.argv) != 2:
        raise SystemExit("Usage: python3 compare.py PATH_TO_SWIFT_POC")
    commands = {
        "Python": [sys.executable, str(ROOT / "reference.py")],
        "Swift": [str(Path(sys.argv[1]).resolve())],
    }
    cases = json.loads(FIXTURES.read_text())["cases"]
    expected_ids = [case["id"] for case in cases]
    if len(expected_ids) != len(set(expected_ids)):
        raise ValueError("Fixture IDs must be unique")

    outputs = {label: execute(command) for label, command in commands.items()}
    for label, rows in outputs.items():
        verify_equal([row["id"] for row in rows], expected_ids, f"{label} case IDs")
        for case, row in zip(cases, rows):
            verify_equal(
                row, {**case["expect"], "model": case["model"], "synthetic": True, "score": None},
                f"{label} {case['id']}", subset=True,
            )
            if row["score"] is not None:
                raise ValueError(f"{label} {case['id']}: scoring is disabled")
        assert_rejects_nonsynthetic(commands[label])

    for case, python, swift in zip(cases, outputs["Python"], outputs["Swift"]):
        verify_equal(swift, python, case["id"])
        print(f"PASS {case['id']}")
    print(f"{len(cases)}/{len(cases)} shared cases matched expectations and cross-language results")
    print("Repeat-run determinism and non-synthetic input rejection: PASS (Python and Swift)")
    print("Every result contained score: null")


if __name__ == "__main__":
    try:
        main()
    except (OSError, KeyError, ValueError, subprocess.CalledProcessError) as error:
        raise SystemExit(f"Verification failed: {error}") from error
