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
    modules = ["StressDomain", "StressApplication", "StressInfrastructure", "StressUI", "StressWatchUI"]
    runtime = "\n".join(path.read_text() for name in modules for path in (SOURCES / name).rglob("*.swift"))
    package = read("Package.swift")

    checks = [
        ("Read-only HealthKit usage and entitlement", (
            entitlement == {"com.apple.developer.healthkit": True}
            and bool(info.get("NSHealthShareUsageDescription"))
            and "NSHealthUpdateUsageDescription" not in info
            and "UIBackgroundModes" not in info
            and "requestAuthorization(toShare: [], read: types)" in healthkit
            and all(x in healthkit for x in (
                ".heartRateVariabilitySDNN", ".heartRate", ".restingHeartRate", "HKSeriesType.heartbeat()"
            ))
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
