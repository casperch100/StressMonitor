"""Phase 4 source/config checks. iOS runtime validation is tracked separately."""

from pathlib import Path
import plistlib
import re
import sys

ROOT = Path(__file__).resolve().parents[1]
SOURCES = ROOT / "Sources"


def read(path):
    return (ROOT / path).read_text()


def main():
    info = plistlib.loads((ROOT / "iPhone/Info.plist").read_bytes())
    entitlement = plistlib.loads((ROOT / "iPhone/StressMonitor.entitlements").read_bytes())
    healthkit = read("Sources/StressInfrastructure/HealthKitProvider.swift")
    store = read("Sources/StressInfrastructure/LocalStore.swift")
    application = read("Sources/StressApplication/MVPService.swift")
    views = read("Sources/StressUI/RootView.swift")
    modules = ["StressDomain", "StressApplication", "StressInfrastructure", "StressUI", "StressWatchUI", "StressPresentation"]
    runtime = "\n".join(path.read_text() for name in modules for path in (SOURCES / name).rglob("*.swift"))
    package = read("Package.swift")
    swift_files = [path for folder in (SOURCES, ROOT / "iPhone", ROOT / "Watch") for path in folder.rglob("*.swift")]
    connection_path = SOURCES / "StressInfrastructure/WatchDemoConnection.swift"
    connection = connection_path.read_text()
    summary = read("Sources/StressApplication/WatchDemoSummary.swift")
    connectivity_users = {path for path in swift_files if re.search(r"\b(WatchConnectivity|WCSession)\b", path.read_text())}
    synthetic_providers = {
        path for path in swift_files
        if re.search(r"provenance\s*:\s*DataProvenance\s*\{\s*\.synthetic\s*\}", path.read_text())
    }

    # M2. One list of HealthKit read types: what the adapter requests must match what the person is told.
    read_identifiers = {"heartRateVariabilitySDNN", "heartRate", "restingHeartRate", "stepCount", "respiratoryRate", "oxygenSaturation", "sleepAnalysis"}
    requested = set(re.findall(r"identifier = \.(\w+)", healthkit)) | set(re.findall(r"forIdentifier: \.(\w+)", healthkit))
    read_names = ["HRV", "心率", "靜息心率", "心跳序列", "步數", "呼吸率", "血氧", "睡眠"]
    settings_lines = [line for line in views.splitlines() if "僅請求讀取" in line]
    usage = str(info.get("NSHealthShareUsageDescription", ""))
    policy = (ROOT.parent / "docs/release/03-privacy-policy.md").read_text()
    read_types_consistent = (
        requested == read_identifiers
        and "HKSeriesType.heartbeat()" in healthkit
        and len(settings_lines) == 1
        and all(name in settings_lines[0] for name in read_names)
        and all(name in usage for name in read_names)
        # The policy names HRV in full ("心率變異性 SDNN").
        and all(("心率變異性" if name == "HRV" else name) in policy for name in read_names)
    )

    evidence_reader = read(SOURCES / "StressInfrastructure/SDNNEvidenceReader.swift")
    evidence_summary = read(SOURCES / "StressApplication/SDNNContextEvidence.swift")
    feeling_store = read("Sources/StressInfrastructure/LocalFeelingStore.swift")
    feeling_log = read("Sources/StressApplication/FeelingLog.swift")
    checks = [
        ("Read-only HealthKit usage and entitlement", (
            read_types_consistent and
            entitlement == {"com.apple.developer.healthkit": True}
            and bool(info.get("NSHealthShareUsageDescription"))
            and "NSHealthUpdateUsageDescription" not in info
            and "UIBackgroundModes" not in info
            and "requestAuthorization(toShare: [], read: types)" in healthkit
            and all(x in healthkit for x in (
                ".heartRateVariabilitySDNN", ".heartRate", ".restingHeartRate", "HKSeriesType.heartbeat()", ".stepCount", ".respiratoryRate", ".oxygenSaturation"
            ))
            and "steps" not in application.split("public struct Snapshot")[1].split("public protocol SnapshotStore")[0].lower()
            and not re.search(r"\bstore\.(save|delete|add|enableBackgroundDelivery)\b", healthkit)
        )),
        ("No runtime telemetry, network, cloud or export integration found", (
            not re.search(r"\b(URLSession|NWConnection|CloudKit|OSLog|Logger|os_log|ShareLink|StoreKit|WKWebView)\b", runtime)
            and not re.search(r"\b(print|debugPrint|NSLog)\s*\(", runtime)
            and not re.search(r"https?://", runtime)
            and ".package(" not in package
        )),
        ("Explicit Apple Health selection and separate local directories", (
            "var mode: Mode = .synthetic" in views
            and 'appDirectory(for: "synthetic")' in views
            and 'appDirectory(for: "healthkit")' in views
            and "mode == .appleHealth" in views
            and "applicationSupportDirectory" in store
        )),
        ("Backup exclusion, protected atomic writes and limited series summaries", (
            "resources.isExcludedFromBackup = true" in store
            and "isExcludedFromBackup == true" in store
            and "[.atomic, .completeFileProtection]" in store
            and "var series: SeriesEvidence?" in application
            and not re.search(r"\b(var|let)\s+\w*(offsets|beats)\s*:\s*\[", application, re.IGNORECASE)
        )),
        ("Clear pauses and invalidates in-flight results", (
            "var next = Snapshot()" in application
            and "next.paused = true" in application
            and "state?.revision == snapshot.revision" in application
        )),
        ("WatchConnectivity carries only the whitelisted summary to the paired Watch (ADR-011)", (
            connectivity_users == {connection_path}
            and not re.search(r"\b(transferUserInfo|transferCurrentComplicationUserInfo|transferFile|sendMessage|sendMessageData)\b", connection)
            and len(re.findall(r"\bupdateApplicationContext\(", connection)) == 1
            and "updateApplicationContext(context)" in connection
            and "[WatchDemoSummary.contextKey: data]" in connection
            and "[WatchDemoSummary.retractedKey: true]" in connection
            and set(re.findall(r"WatchDemoSummary\.(\w+Key)", connection)) == {"contextKey", "retractedKey"}
            and "func publish(_ summary: WatchDemoSummary)" in connection
            and "JSONEncoder().encode(summary)" in connection
            and "dashboard.provenance == .synthetic" in summary
            and "guard !dashboard.paused else { return nil }" in summary
            and not re.search(r"respiratory|oxygen|feeling|Feeling|heartbeat|series|sleep|Sleep", summary.split("public struct WatchDemoSummary")[1].split("public static func decode")[0])
            and "watchDemo.retract()" in views
            and synthetic_providers == {SOURCES / "StressInfrastructure/MockHealthDataProvider.swift"}
            and bool(re.search(r"provenance\s*:\s*DataProvenance\s*\{\s*\.health\s*\}", healthkit))
        )),
        ("SDNN evidence (ADR-009) stays Debug-only, counts-only and on the device", (
            # Reader and screen exist only inside #if DEBUG, and the counting helper cannot store or send anything.
            evidence_reader.lstrip().startswith("#if DEBUG && os(iOS)")
            and evidence_reader.rstrip().endswith("#endif")
            and bool(re.search(r"#if DEBUG && os\(iOS\)\n(?:///.*\n)*private struct SDNNEvidenceSection", views))
            and "#if DEBUG && os(iOS)\n            if model.mode == .appleHealth" in views
            and not re.search(r"\b(FileManager|LocalStore|URLSession|URLRequest|UserDefaults|NSUbiquitousKeyValueStore|print|NSLog|Logger|os_log|JSONEncoder)\b", evidence_reader + evidence_summary)
            and not re.search(r"\b(toShare|HKQuantitySample\(|save\(|delete\()", evidence_reader)
            and "SDNNEvidenceReader" not in re.sub(r"#if DEBUG.*?#endif", "", views, flags=re.S)
            and "SDNNContextEvidence" not in "".join(
                read(path) for path in SOURCES.rglob("*.swift")
                if path.name not in {"SDNNContextEvidence.swift", "SDNNEvidenceReader.swift", "RootView.swift", "main.swift"}
                and "MVPUnitChecks" not in str(path))
        )),
        ("Feelings stay on the iPhone (BR-25, ADR-010)", (
            ".completeFileProtection" in feeling_store and "isExcludedFromBackup = true" in feeling_store
            and not re.search(r"Feeling|feeling", connection + healthkit + summary)
            and not re.search(r"import\s+(HealthKit|WatchConnectivity)|\bHK[A-Z]\w+|\bWCSession\b|\bURLSession\b", feeling_log + feeling_store)
            and "feelingLog.clear()" in views
        )),
        ("Inactive scene concealment hook", (
            "if scenePhase != .active" in views
            and ".accessibilityHidden(scenePhase != .active)" in views
        )),
    ]
    for label, passed in checks:
        print(f"{'PASS' if passed else 'FAIL'} {label}")
    passed = sum(result for _, result in checks)
    print(f"{passed}/{len(checks)} source/config privacy checks passed")
    return 0 if passed == len(checks) else 1


if __name__ == "__main__":
    sys.exit(main())
