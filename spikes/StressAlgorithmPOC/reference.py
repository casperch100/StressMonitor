"""Phase 2 research reference. Evaluate explicitly marked synthetic cases only."""

from collections import Counter
import json
import math
from pathlib import Path
import sys

DAY_SECONDS = 86_400
MAX_TIMESTAMP = 253_402_300_799
VERSION = "phase2-poc-v1"
MODELS = ("M01", "M02", "M03")


class InvalidObservation(ValueError):
    """A sample is ineligible for the requested model."""


def valid_timestamp(timestamp):
    return type(timestamp) is int and 0 <= timestamp <= MAX_TIMESTAMP


def valid_dates(sample):
    start, end, observed = (sample[name] for name in ("startAt", "endAt", "observedAt"))
    return all(map(valid_timestamp, (start, end, observed))) and start <= end <= observed


def validate_policy(policy):
    integers = (
        "lookbackDays", "minSamples", "minDays", "freshnessSeconds", "rmssdMinPairs",
        "siBinWidthMs", "siMinIntervals",
    )
    if any(type(policy[key]) is not int or policy[key] <= 0 for key in integers):
        raise ValueError("Invalid positive fixture policy parameter")
    if policy["lookbackDays"] > MAX_TIMESTAMP // DAY_SECONDS:
        raise ValueError("Fixture lookback cannot be represented as Unix seconds")
    if type(policy["siBinOriginMs"]) is not int or not 0 <= policy["siBinOriginMs"] < policy["siBinWidthMs"]:
        raise ValueError("Fixture histogram origin must be within the first bin width")
    lower, upper = policy["lowerQuantile"], policy["upperQuantile"]
    if any(type(q) not in (int, float) for q in (lower, upper)) or not 0 <= lower < 0.5 < upper <= 1:
        raise ValueError("Fixture quantiles must enclose the median")


def validate_case_input(case):
    if case["model"] not in MODELS:
        raise ValueError("Unsupported Phase 2 model")
    as_of, known_by = case["asOf"], case["knownBy"]
    if not (valid_timestamp(known_by) and valid_timestamp(as_of) and known_by <= as_of):
        raise ValueError("Fixture clock and snapshot cutoff are inconsistent")


def sdnn(sample):
    value = sample.get("sdnnMs")
    if value is None:
        raise InvalidObservation("missingSDNN")
    if type(value) not in (int, float) or not math.isfinite(value) or value < 0:
        raise InvalidObservation("invalidSDNN")
    return value


def intervals(sample):
    segments = sample.get("nnSegmentsMs")
    if not segments:
        raise InvalidObservation("missingIntervals")
    if sample.get("seriesComplete") is not True:
        raise InvalidObservation("incompleteSeries")
    if any(not segment or any(type(value) is not int or value <= 0 for value in segment) for segment in segments):
        raise InvalidObservation("invalidIntervals")
    return segments


def adjacent_pair_count(segments):
    return sum(len(segment) - 1 for segment in segments)


def rmssd(segments, pair_count):
    squares = (
        (next_interval - current_interval) ** 2
        for segment in segments
        for current_interval, next_interval in zip(segment, segment[1:])
    )
    return math.sqrt(sum(squares) / pair_count)


def raw_baevsky(segments, policy):
    if len(segments) != 1:
        raise InvalidObservation("researchIndexRequiresContinuousSegment")
    (nn,) = segments
    if len(nn) < max(2, policy["siMinIntervals"]):
        raise InvalidObservation("tooFewIntervals")
    span_ms = max(nn) - min(nn)
    if span_ms == 0:
        raise InvalidObservation("zeroIntervalRange")

    width, origin = policy["siBinWidthMs"], policy["siBinOriginMs"]
    counts = Counter((interval - origin) // width for interval in nn)
    modal_count = max(counts.values())
    modal_bin = min(index for index, count in counts.items() if count == modal_count)
    modal_center_ms = origin + (modal_bin + 0.5) * width
    if modal_center_ms <= 0:
        raise InvalidObservation("nonpositiveModalCenter")
    amplitude_percent = 100 * modal_count / len(nn)
    index = amplitude_percent / (2 * (modal_center_ms / 1000) * (span_ms / 1000))
    return index, modal_center_ms


def quantile(sorted_values, percentile):
    position = percentile * (len(sorted_values) - 1)
    index = math.floor(position)
    lower = sorted_values[index]
    upper = sorted_values[min(index + 1, len(sorted_values) - 1)]
    return lower + (position - index) * (upper - lower)


def eligible_history(suite, case, target, model, policy):
    oldest_end = target["startAt"] - policy["lookbackDays"] * DAY_SECONDS
    profile = suite["profiles"][target["profile"]]
    candidates = []
    for sample_id in set(suite["histories"][case["history"]]) - {case.get("target")}:
        sample = suite["samples"][sample_id]
        if (suite["profiles"][sample["profile"]] != profile or not valid_dates(sample)
                or not oldest_end <= sample["endAt"] < target["startAt"]
                or sample["observedAt"] > case["knownBy"]):
            continue

        try:
            if model == "M01":
                value = sdnn(sample)
            else:
                segments = intervals(sample)
                pairs = adjacent_pair_count(segments)
                if pairs < policy["rmssdMinPairs"]:
                    continue
                value = rmssd(segments, pairs)
        except InvalidObservation:
            continue
        candidates.append((sample["endAt"], sample_id, value))

    return sorted(candidates)


def evaluate(suite, case):
    validate_case_input(case)
    model, policy_id = case["model"], case.get("policy")
    policy = suite["policies"][policy_id] if policy_id is not None else None
    output = {
        "id": case["id"], "model": model, "synthetic": True,
        "specVersion": VERSION, "fixtureVersion": suite["fixtureVersion"],
        "policyId": policy_id, "calculatedAt": case["asOf"], "knownBy": case["knownBy"],
        "measuredAt": None, "observedAt": None, "observationMs": None, "intervalCount": None,
        "pairCount": None, "historyIds": [], "historyDayCount": 0, "baseline": None, "comparison": None,
        "rawSI": None, "modalCenterMs": None, "score": None,
    }

    def conclude(status, reason):
        return {**output, "status": status, "reason": reason}

    target_id = case.get("target")
    if target_id is None:
        return conclude("noVisibleSamples", "noTarget")

    target = suite["samples"][target_id]
    if not valid_dates(target):
        return conclude("invalidData", "invalidTime")
    if target["observedAt"] > case["knownBy"]:
        return conclude("noVisibleSamples", "targetNotVisible")
    output["measuredAt"], output["observedAt"] = target["endAt"], target["observedAt"]

    try:
        if model == "M01":
            output["observationMs"] = sdnn(target)
        else:
            series = intervals(target)
            output["intervalCount"] = sum(map(len, series))
            if model == "M02":
                pairs = adjacent_pair_count(series)
                output["pairCount"] = pairs
                required_pairs = policy["rmssdMinPairs"] if policy else 1
                if pairs < required_pairs:
                    raise InvalidObservation("tooFewAdjacentPairs")
                output["observationMs"] = rmssd(series, pairs)
    except InvalidObservation as error:
        return conclude("invalidData", str(error))

    profile = suite["profiles"][target["profile"]]
    if profile["context"] != "rest":
        return conclude("contextExcluded", "nonRestContext")
    if any(not profile.get(key) for key in ("person", "source", "protocol", "durationGroup")):
        return conclude("contextExcluded", "missingProvenance")
    if policy is None:
        return conclude("policyUnavailable", "missingFixturePolicy")
    if case["asOf"] - target["endAt"] > policy["freshnessSeconds"]:
        return conclude("stale", "fixtureFreshnessExceeded")

    if model == "M03":
        try:
            output["rawSI"], output["modalCenterMs"] = raw_baevsky(series, policy)
        except InvalidObservation as error:
            return conclude("invalidData", str(error))
        return conclude("researchIndexOnly", "rawBaevskyIndex")

    history = eligible_history(suite, case, target, model, policy)
    output["historyIds"] = [sample_id for _, sample_id, _ in history]
    output["historyDayCount"] = len({end // DAY_SECONDS for end, _, _ in history})
    if len(history) < policy["minSamples"] or output["historyDayCount"] < policy["minDays"]:
        return conclude("buildingBaseline", "insufficientHistory")

    sorted_values = sorted(value for _, _, value in history)
    lower = quantile(sorted_values, policy["lowerQuantile"])
    median = quantile(sorted_values, 0.5)
    upper = quantile(sorted_values, policy["upperQuantile"])
    output["baseline"] = {"lowerMs": lower, "medianMs": median, "upperMs": upper}
    if lower == upper:
        return conclude("buildingBaseline", "flatReference")

    measured = output["observationMs"]
    comparison = "below" if measured < lower else "above" if measured > upper else "within"
    output["comparison"] = comparison
    return conclude("comparisonOnly", f"{comparison}Reference")


def evaluate_suite(suite):
    if suite.get("synthetic") is not True or suite.get("schemaVersion") != 1:
        raise ValueError("Expected an explicitly synthetic schema version 1 fixture")
    for policy in suite["policies"].values():
        validate_policy(policy)
    return [evaluate(suite, case) for case in suite["cases"]]


def main():
    if len(sys.argv) != 2:
        raise SystemExit("Usage: python3 reference.py FIXTURES_JSON or - for stdin")
    contents = sys.stdin.read() if sys.argv[1] == "-" else Path(sys.argv[1]).read_text()
    print(json.dumps(evaluate_suite(json.loads(contents)), sort_keys=True, allow_nan=False))


if __name__ == "__main__":
    try:
        main()
    except (OSError, KeyError, TypeError, ValueError) as error:
        raise SystemExit(f"Phase 2 POC: {error}") from error
