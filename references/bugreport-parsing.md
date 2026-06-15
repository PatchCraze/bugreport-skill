# Bugreport Parsing Guide

How to navigate and extract power-relevant sections from an Android bugreport.

---

## Bugreport Structure

A bugreport zip contains:

```
bugreport-<device>-<build>-<date>.txt   ← main dump (50–200MB)
dumpstate_board.txt                       ← board-specific dumps
proto/                                    ← protobuf-encoded stats
  incident.proto
  batterystats.proto
bugreport-<device>-<build>-<date>.txt     ← sometimes nested
```

The main `.txt` file is the primary analysis target. It is organized as:

```
========================================================
== dumpstate: <date>
...
DUMP OF SERVICE <service_name>:
<service output>
...
DUMP OF SERVICE <next_service>:
...
```

Each service section is delimited by `DUMP OF SERVICE <name>:` headers.

---

## Key Sections for Battery Analysis

### 1. batterystats (most important)

**Anchor**: `DUMP OF SERVICE batterystats:`

**Extract command**:
```bash
sed -n '/^DUMP OF SERVICE batterystats:/,/^DUMP OF SERVICE /p' bugreport-*.txt | head -n -1 > /tmp/batterystats.txt
```

**Contains**:
- `Statistics since last charge`: aggregate stats since last unplug
- `Statistics since last reset`: stats since `dumpsys batterystats --reset`
- `Estimated power use (mAh)`: per-UID and per-component power breakdown
- Per-UID sections: `Uid <uid>:` with wakelocks, network, GPS, sensor usage
- `Alarm Stats`: per-package alarm counts and types

**Size**: typically 5–50MB extracted. Use grep/awk for targeted extraction.

### 2. power

**Anchor**: `DUMP OF SERVICE power:`

**Extract command**:
```bash
sed -n '/^DUMP OF SERVICE power:/,/^DUMP OF SERVICE /p' bugreport-*.txt | head -n -1 > /tmp/power.txt
```

**Contains**:
- Active wake locks list (with holding process/package)
- Suspend blockers
- Display power state
- Doze mode state
- Power save mode state

### 3. alarm

**Anchor**: `DUMP OF SERVICE alarm:`

**Extract command**:
```bash
sed -n '/^DUMP OF SERVICE alarm:/,/^DUMP OF SERVICE /p' bugreport-*.txt | head -n -1 > /tmp/alarm.txt
```

**Contains**:
- Pending alarms with target package, trigger time, type (wakeup/non-wakeup)
- Alarm statistics (batch counts, rebalance info)
- Per-package alarm frequency

### 4. battery

**Anchor**: `DUMP OF SERVICE battery:`

**Extract command**:
```bash
sed -n '/^DUMP OF SERVICE battery:/,/^DUMP OF SERVICE /p' bugreport-*.txt | head -n -1 > /tmp/battery.txt
```

**Contains**:
- Current battery level, voltage, temperature, charge counter
- Charging status (AC/USB/wireless/none)
- Battery health, technology

### 5. appops

**Anchor**: `DUMP OF SERVICE appops:`

**Extract command**:
```bash
sed -n '/^DUMP OF SERVICE appops:/,/^DUMP OF SERVICE /p' bugreport-*.txt | head -n -1 > /tmp/appops.txt
```

**Contains**:
- Per-package operation permissions (location, camera, microphone, etc.)
- Op usage counts and reject counts

### 6. wifi

**Anchor**: `DUMP OF SERVICE wifi:`

**Extract command**:
```bash
sed -n '/^DUMP OF SERVICE wifi:/,/^DUMP OF SERVICE /p' bugreport-*.txt | head -n -1 > /tmp/wifi.txt
```

**Contains**:
- Wifi connection state, signal strength history
- Wifi scan frequency
- Wifi wakelock usage

---

## Targeted Extraction Commands

### Top 20 power consumers
```bash
grep -A 50 "Estimated power use" /tmp/batterystats.txt | \
  grep -E "Capacity|^[[:space:]]+[a-z]" | \
  sort -t: -k2 -n -r | head -20
```

### All wakelocks with duration
```bash
grep -E "wake.*lock.*duration|partial.*lock|full.*lock" /tmp/batterystats.txt | \
  sort -t= -k2 -n -r | head -30
```

### Alarms by package (count)
```bash
grep -E "^[[:space:]]+[a-z].*: [0-9]+ running" /tmp/batterystats.txt | \
  sort -t: -k2 -n -r | head -20
```

### Network usage by package
```bash
grep -E "Network|mobile|wifi" /tmp/batterystats.txt | \
  grep -i "mah\|power\|rx\|tx" | head -30
```

### GPS / location usage
```bash
grep -E "GPS|gps|location|Location" /tmp/batterystats.txt | \
  grep -i "mah\|power\|duration\|count" | head -20
```

### Process CPU time
```bash
grep -E "cpu.*time|Total.*cpu|Foreground.*cpu" /tmp/batterystats.txt | head -30
```

---

## Protobuf Sections (if available)

Newer Android versions include `proto/batterystats.proto` in the bugreport zip. This is a structured binary format. To decode:

```bash
# If protoc is available
protoc --decode_raw < proto/batterystats.proto > /tmp/batterystats_decoded.txt

# Or use the battery-historian tool which handles protobuf natively
historian -a bugreport-*.zip
```

The protobuf format contains the same data as the text dump but in a more structured, parseable format.

---

## Tips for Large Bugreports

- **Never read the full bugreport txt** — it is 50–200MB. Always extract specific sections first.
- **Use `head -n`** when grepping to avoid flooding the context with huge outputs.
- **Process sections incrementally**: extract → grep for summary → then grep for specific packages if needed.
- **Compare "since last charge" vs "since last reset"**: the former covers the full discharge cycle; the latter may be a shorter window.
