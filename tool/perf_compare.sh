#!/usr/bin/env bash
# One emulator session, two builds, the same probe on each.
#
# The probe's numbers are only comparable when the machine is the same for both
# halves. Separate runs kept landing on different machines - on 31 December the
# blank-screen floor was 13.24 ms on one run and 56.61 ms on the next, four
# times apart on a screen that draws nothing of ours - so the deltas measured
# nothing but the host. Here both builds are probed inside one session, and the
# floor is taken between them.
#
# The order is balanced on purpose. Each build is probed twice: once as a
# warm-up pass that is thrown away, then once as the measured pass, and the two
# measured passes run in the opposite order to the warm-ups (old, new, new,
# old). Without that, whichever build goes second is measured on a warmer
# emulator and always looks better, and the comparison would be measuring the
# order rather than the builds.
#
# Usage: tool/perf_compare.sh OLD_TREE NEW_TREE
#   OLD_TREE and NEW_TREE are checkouts that each carry integration_test/perf_probe_test.dart
#   and test_driver/perf_driver.dart (the same instrument in both).
set -u
OUT=${OUT:-out}
OLD=${1:?the old tree is required}
NEW=${2:?the new tree is required}
DEVICE=${DEVICE:-emulator-5554}
mkdir -p "$OUT"

note() { echo "$*" | tee -a "$OUT/summary.txt"; echo "::notice title=emulator::$*"; [ -n "${GITHUB_STEP_SUMMARY:-}" ] && echo "- $*" >> "$GITHUB_STEP_SUMMARY"; true; }

probe() { # $1 = tree, $2 = pass name
  local tree="$1" name="$2" log="$OUT/perf_compare_$2.log"
  adb uninstall com.egyqirsh >/dev/null 2>&1 || true
  note "PERFCOMPARE pass $name: probing $tree"
  ( cd "$tree" && timeout 900 flutter drive --driver=test_driver/perf_driver.dart \
      --target=integration_test/perf_probe_test.dart -d "$DEVICE" --profile --no-pub ) \
    > "$log" 2>&1 || true
  if ! grep -q "PERF " "$log"; then
    note "PERFCOMPARE pass $name: the probe printed no summary; see $log"
    return 1
  fi
  grep "PERF " "$log" | sed 's/^.*\(PERF \)/\1/' > "$OUT/perf_compare_$2.txt"
  while IFS= read -r line; do note "PERFCOMPARE $name $line"; done < "$OUT/perf_compare_$2.txt"
}

# A pass that prints no summary is a broken instrument, not a slow build: it
# must not end as a green step with half a comparison in it. The numbers are
# never a gate; a missing half is.
BROKEN=0
# Warm-ups first, one per build, in the order old then new.
probe "$OLD" old_warm || BROKEN=1
probe "$NEW" new_warm || BROKEN=1
# Measured passes, in the opposite order: new then old.
probe "$NEW" new_measured || BROKEN=1
probe "$OLD" old_measured || BROKEN=1
if [ "$BROKEN" != "0" ]; then
  note "PERFCOMPARE: at least one pass printed no summary, so this run proves nothing about either build"
  exit 1
fi

# The floors, side by side, and whether they agree. A floor is the blank screen:
# it draws nothing of the app, so it measures the machine.
floor() { grep -m1 "PERF 00_blank" "$OUT/perf_compare_$1.txt" 2>/dev/null | sed -nE 's/.*raster_avg=([0-9.]+)ms.*/\1/p'; }
OLD_FLOOR=$(floor old_measured)
NEW_FLOOR=$(floor new_measured)
note "PERFCOMPARE floors: old(199) ${OLD_FLOOR:-none} ms, new ${NEW_FLOOR:-none} ms"
if [ -z "${OLD_FLOOR:-}" ] || [ -z "${NEW_FLOOR:-}" ]; then
  note "PERFCOMPARE: one of the two halves did not print a floor, so there is nothing to compare"
elif awk -v a="$OLD_FLOOR" -v b="$NEW_FLOOR" 'BEGIN { exit ( (a > b ? a - b : b - a) <= 2.0 ) ? 0 : 1 }'; then
  note "PERFCOMPARE: the floors agree within 2 ms, so the per-screen deltas below are a comparison"
else
  note "PERFCOMPARE: the floors differ by more than 2 ms, so the deltas below are NOT a comparison - the machine moved inside the session"
fi

# Per-screen, old measured against new measured, raster average and p90.
for screen in 00_blank 01_home 02_transactions 03_entry_card 03b_entry_card_settled 04_accounts_deck 05_analysis 06_wrapped; do
  o=$(grep -m1 "PERF $screen " "$OUT/perf_compare_old_measured.txt" 2>/dev/null)
  n=$(grep -m1 "PERF $screen " "$OUT/perf_compare_new_measured.txt" 2>/dev/null)
  [ -n "$o" ] && [ -n "$n" ] || continue
  or=$(echo "$o" | sed -nE 's/.*raster_avg=([0-9.]+)ms.*/\1/p')
  nr=$(echo "$n" | sed -nE 's/.*raster_avg=([0-9.]+)ms.*/\1/p')
  op=$(echo "$o" | sed -nE 's/.*p90=([0-9.]+)ms.*/\1/p')
  np=$(echo "$n" | sed -nE 's/.*p90=([0-9.]+)ms.*/\1/p')
  note "PERFCOMPARE $screen raster_avg old=${or} new=${nr} p90 old=${op} new=${np}"
done
