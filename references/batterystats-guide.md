# dumpsys batterystats Field Guide

Detailed explanation of the fields in `dumpsys batterystats` output, with interpretation guidance and red flags.

---

## Top-Level Statistics

### Statistics since last charge vs since last reset

```
Statistics since last charge:
  ...
Statistics since last reset:
  ...
```

- **Since last charge**: Covers the entire period since the device was last unplugged from power. This is the primary analysis window for battery drain.
- **Since last reset**: Covers the period since `adb shell dumpsys batterystats --reset` was called. May be shorter or longer than "since last charge."

**Use "since last charge"** for overall drain analysis. Use "since last reset" only if the user explicitly reset stats before a test.

---

## Estimated Power Use

```
Estimated power use (mAh):
  Capacity: 5000, Computed drain: 320
  ...
  idle: 0.45 (0.1%)
  screen: 120 (38%)
  phone: 15 (4.7%)
  wifi: 8.2 (2.6%)
  com.example.app: 45 (14%)
  ...
```

### Fields

| Field | Meaning |
|---|---|
| `Capacity` | Battery capacity in mAh (milliamp-hours). Total energy available. |
| `Computed drain` | Total drain computed for the statistics period, in mAh. |
| `idle` | Power consumed by the device in deep sleep (baseline). |
| `screen` | Power consumed by the display. Usually the largest single consumer during active use. |
| `phone` | Power consumed by the cellular radio (calls, data). |
| `wifi` | Power consumed by the WiFi radio. |
| `bluetooth` | Power consumed by Bluetooth. |
| `<package>` | Per-package estimated power consumption. |

### Interpretation

- **Normal distribution**: `screen` 30–50%, `phone`/`wifi` 5–15%, `idle` <5%, individual apps <10%.
- **Red flag**: Any single app >20% of total (excluding `screen`, `phone`, `idle`).
- **Red flag**: `Computed drain` >80% of `Capacity` in <12 hours suggests excessive drain.

---

## Per-UID Sections

```
Uid u0a123 (com.example.app):
  Apk com.example.app:
    (nothing executed)
  Total running time: 1h 23m 45s
  Total cpu time: 12m 34s
  Network: 15.2MB received, 3.4MB sent
  Wifi: 12.1MB received, 2.8MB sent
  Mobile: 3.1MB received, 0.6MB sent
  Wake lock *alarm* realtime: 2h 15m 0s (partial)
  Alarm *wakeup*: 45 times
  Sync: 12 times, 45m 0s total
  Job: 8 times, 12m 0s total
  GPS: 5m 0s realtime
  Sensor: 20m 0s realtime
  Foreground activities: 45m 0s realtime (23 times)
  Top: 1h 0m 0s realtime (15 times)
```

### Fields

| Field | Meaning | Red Flag Threshold |
|---|---|---|
| `Total running time` | Wall-clock time the app had any active component | — |
| `Total cpu time` | Actual CPU time consumed | >30% of running time suggests busy loops |
| `Network received/sent` | Data transferred over all networks | >100MB/day without user interaction |
| `Wifi received/sent` | Data over WiFi specifically | — |
| `Mobile received/sent` | Data over cellular specifically | High mobile data with screen off |
| `Wake lock *xxx*` | Time a wakelock was held (type in parens: partial/full) | Partial >1h, or any full wakelock without foreground activity |
| `Alarm *wakeup*` | Number of wakeup alarms fired | >100/day from non-system apps |
| `Sync` | Sync adapter invocations and total duration | >50/day, or >1h total |
| `Job` | JobScheduler jobs and total duration | >100/day, or >30min total |
| `GPS` | GPS usage duration | >30min without foreground location activity |
| `Sensor` | Sensor usage duration | — |
| `Foreground activities` | Time app had a foreground activity (visible) | — |
| `Top` | Time app was the top (focused) activity | — |

### Wakelock Types

| Type | Meaning | Impact |
|---|---|---|
| `partial` | Keeps CPU running; screen may be off | Most common; red flag if held excessively |
| `full` | Keeps screen + CPU on | Very high drain; should only be used by video players, navigation |
| `doze` | Allowed to run during Doze mode | Red flag if non-essential app uses this |

---

## Alarm Stats (per package)

```
com.example.app:
  45 wakeup alarms
  12 non-wakeup alarms
  Alarms:
    *walarm*:com.example.app/.MyReceiver type=0 when=+1h0m0s window=0 repeatInterval=3600000
    *walarm*:com.example.app/.SyncReceiver type=0 when=+30m0s window=0 repeatInterval=1800000
```

### Alarm Types

| Type | Value | Meaning |
|---|---|---|
| `type=0` | `RTC_WAKEUP` | Wakes device at specified wall-clock time |
| `type=1` | `RTC` | Fires at wall-clock time, doesn't wake |
| `type=2` | `ELAPSED_REALTIME_WAKEUP` | Wakes device after elapsed time |
| `type=3` | `ELAPSED_REALTIME` | Fires after elapsed time, doesn't wake |

### Interpretation

- **wakeup alarms** force the device out of deep sleep — each one costs power.
- `repeatInterval` < 60000ms (1 minute) is aggressive and usually unnecessary.
- Alarms with `window=0` are exact alarms (`setExact`, `setExactAndAllowWhileIdle`) — more expensive than inexact.
- **Red flag**: >100 wakeup alarms/day from a non-system package.
- **Red flag**: `repeatInterval` < 900000ms (15 min) from a background app on Android 8+.

---

## Global Statistics

### Capacity and Drain

```
Battery History (0% is the estimated battery capacity at the start):
  ...
```

Look for:
- **Total drain**: `Computed drain` / `Capacity` = percentage used.
- **Drain rate**: drain / time = mA average. Compare to expected baseline:
  - Screen-off idle: 5–20 mA
  - Screen-on light use: 200–500 mA
  - Heavy use (gaming, video): 800–2000 mA

### Screen On/Off Time

```
Screen on: 3h 45m 0s
Screen off: 20h 15m 0s
```

- **Red flag**: Screen-on >8h without corresponding high drain suggests measurement issue.
- **Red flag**: Screen-off drain >5% per hour suggests background wakelock/network activity.

### Doze Mode Stats

```
Doze mode: 18h 0m 0s
Doze light idle: 2h 0m 0s
Doze deep: 16h 0m 0s
```

- If doze time is low relative to screen-off time, something is preventing the device from entering doze.
- Check for apps with `REQUEST_IGNORE_BATTERY_OPTIMIZATIONS` permission.

---

## Common Patterns

### Pattern 1: Background App Excessive Wakelock

```
Uid u0a456 (com.badapp.example):
  Wake lock *MyWakelock* realtime: 5h 30m 0s (partial)
  Alarm *wakeup*: 200 times
```

**Diagnosis**: App holds a partial wakelock for 5+ hours and fires 200 wakeup alarms. This prevents deep sleep.

**Recommendation**: Restrict battery optimizations for this app, or uninstall if not essential.

### Pattern 2: Network Drain

```
Uid u0a789 (com.streaming.app):
  Network: 2.3GB received, 50MB sent
  Wifi: 2.3GB received, 50MB sent
  Wake lock *streaming* realtime: 4h 0m 0s (partial)
```

**Diagnosis**: App is streaming/downloading large amounts of data in background with a held wakelock.

**Recommendation**: Check if app has background data restriction enabled. Use WorkManager for large downloads.

### Pattern 3: GPS Drain

```
Uid u0a101 (com.tracker.app):
  GPS: 2h 30m 0s realtime
  Total cpu time: 1h 45m 0s
  Foreground activities: 0m 0s realtime (0 times)
```

**Diagnosis**: App uses GPS for 2.5 hours but was never in foreground — pure background location tracking.

**Recommendation**: Check app permissions, consider restricting location to "while using the app."

### Pattern 4: Alarm Storm

```
Uid u0a202 (com.chatty.app):
  Alarm *wakeup*: 500 times
  Alarm *non-wakeup*: 1200 times
  Sync: 80 times, 2h 0m 0s total
```

**Diagnosis**: App fires 500 wakeup alarms and 80 sync operations in the stats period — aggressive background scheduling.

**Recommendation**: Consolidate syncs using WorkManager with batching. Avoid `setExactAndAllowWhileIdle` for non-critical alarms.
