import json, re, sys
from datetime import datetime, timezone

MIB = 1024 * 1024
MIN_HOME_MIB = 50    # newest gradle-home warm-cache entry must be at least this big
SMALL_HOME_MIB = 10  # gradle-home entries below this are junk

def parse_ts(value):
    m = re.fullmatch(r"(\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2})(\.\d+)?(Z|[+-]00:00)", value or "")
    if not m:
        raise ValueError("unexpected timestamp: %r" % value)
    return datetime.strptime(m.group(1), "%Y-%m-%dT%H:%M:%S").replace(tzinfo=timezone.utc)

def family(key, extra_prefixes=()):
    """Cache family: for gradle- keys the key without the bracketed hash and the
    trailing hex hash/sha; for keys starting with an extra prefix, that prefix."""
    if not key.startswith("gradle-"):
        for prefix in extra_prefixes:
            if key.startswith(prefix):
                return prefix
        return None
    fam = re.sub(r"\[[0-9a-f]+\]", "[]", key)
    return re.sub(r"-[0-9a-f]{32,}$", "", fam)

def main(listing, cutoff_raw, out_plan, ref, extra_raw=""):
    extra_prefixes = tuple(p.strip() for p in extra_raw.split(",") if p.strip())
    with open(listing) as fh:
        entries = json.load(fh)
    if not isinstance(entries, list):
        raise ValueError("cache list is not a JSON array")
    if cutoff_raw:
        cutoff = parse_ts(cutoff_raw)
    else:
        cutoff = datetime.now(timezone.utc)
    rows = []
    for e in entries:
        if e["ref"] != ref:
            continue
        fam = family(e["key"], extra_prefixes)
        if fam is None:
            continue
        rows.append({"id": int(e["id"]), "key": e["key"], "size": int(e["sizeInBytes"]),
                     "ts": parse_ts(e["createdAt"]), "fam": fam})

    print("Cutoff (entries must be older): %s" % cutoff.strftime("%Y-%m-%dT%H:%M:%SZ"))
    print("Gradle and extra-prefix entries on %s: %d" % (ref, len(rows)))

    homes = [r for r in rows if r["fam"].startswith("gradle-home-v1|") and "warm-cache[" in r["fam"]]
    newest_home = max(homes, key=lambda r: r["ts"], default=None)
    if newest_home is None or newest_home["size"] < MIN_HOME_MIB * MIB:
        print("SAFETY GUARD: newest gradle-home warm-cache entry is missing or < %d MiB. Nothing deleted." % MIN_HOME_MIB)
        open(out_plan, "w").close()
        return

    families = {}
    for r in rows:
        families.setdefault(r["fam"], []).append(r)
    plan = {}
    for fam, items in sorted(families.items()):
        items.sort(key=lambda r: (r["ts"], r["id"]), reverse=True)
        keep = items[0]
        print("family %s: keep id=%d, %d older" % (fam, keep["id"], len(items) - 1))
        for r in items[1:]:
            if r["ts"] < cutoff:
                plan[r["id"]] = (r, "superseded")
    for r in rows:
        if r["key"].startswith("gradle-home-v1") and r["size"] < SMALL_HOME_MIB * MIB and r["ts"] < cutoff:
            plan.setdefault(r["id"], (r, "small gradle-home"))

    with open(out_plan, "w") as fh:
        for r, reason in sorted(plan.values(), key=lambda x: x[0]["id"]):
            fh.write("%d\t%d\t%s\t%s\n" % (r["id"], r["size"], reason, r["key"]))
    print("Planned deletions: %d" % len(plan))

if __name__ == "__main__":
    main(*sys.argv[1:6])
