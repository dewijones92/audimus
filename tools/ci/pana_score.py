import json
import sys

MINIMUM_POINTS = 140


def main():
    report = json.load(open(sys.argv[1], encoding="utf-8"))
    scores = report["scores"]
    granted = scores["grantedPoints"]
    maximum = scores["maxPoints"]
    for section in report.get("report", {}).get("sections", []):
        print(f"{section['title']}: {section['grantedPoints']}/{section['maxPoints']} ({section['status']})")
    print(f"total: {granted}/{maximum}, required at least {MINIMUM_POINTS}")
    if granted < MINIMUM_POINTS:
        print(f"pana score {granted} is below the minimum of {MINIMUM_POINTS}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
