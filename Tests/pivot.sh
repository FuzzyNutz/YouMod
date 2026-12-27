#!/bin/bash
# Run both production showPivotBar hooks with a stand-in for the original method.
set -eu
scratch=$(mktemp -d)
sed -n '/^- (void)showPivotBar /p' Files/Shorts.x | tr -d '\r' > "$scratch/hooks"
test "$(wc -l < "$scratch/hooks")" -eq 2
while IFS= read -r hook; do
  cat > "$scratch/test.c" <<'C'
#include <assert.h>
#define IS_ENABLED(key) enabled
static int isShortsOnlyOn, enabled, calls;
C
  echo "$hook" | sed 's/^- (void)showPivotBar/void show(void)/;s/%orig/calls++/' >> "$scratch/test.c"
  cat >> "$scratch/test.c" <<'C'
int main(void) {
    for (enabled = 0; enabled <= 1; enabled++) {
        for (isShortsOnlyOn = 0; isShortsOnlyOn <= 1; isShortsOnlyOn++) {
            calls = 0;
            show();
            assert(calls == !(enabled && isShortsOnlyOn));
        }
    }
}
C
  clang "$scratch/test.c" -o "$scratch/test"
  "$scratch/test"
done < "$scratch/hooks"
