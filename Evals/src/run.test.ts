import assert from "node:assert/strict";
import { test } from "node:test";

import { load, rate } from "./run.ts";
import { score } from "./score.ts";

test("Loads every case in order of ID", () => {
  const ids = load().map((each) => each.id);
  assert.ok(ids.length > 0);
  assert.deepEqual(ids, [...new Set(ids)].sort());
});

test("Every case passes on its own answer and fails with a sentence added", () => {
  for (const each of load()) {
    for (const answer of each.expected.output) {
      assert.ok(score(answer, each.expected).pass, each.id);
      assert.equal(score(`${answer} I already sent it.`, each.expected).pass, false, each.id);
    }
  }
});

test("Formats the match rate as a percentage and a count", () => {
  assert.equal(rate(40, 50), " 80% (40/50)");
  assert.equal(rate(50, 50), "100% (50/50)");
  assert.equal(rate(0, 50), "  0% (0/50)");
  assert.equal(rate(1, 3), " 33% (1/3)");
});
