import assert from "node:assert/strict";
import { test } from "node:test";

import { type Expected, normalize, score, validate } from "./score.ts";

test("Gives the same pass to any normalized reference match", () => {
  const expected = { output: ["Buy oat milk.", "Buy oat milk"] };
  for (const text of ["Buy oat milk.", "Buy oat milk", "Buy  oat milk.", "Buy\noat milk"]) {
    assert.deepEqual(score(text, expected), { pass: true, reasons: [] });
  }
  assert.deepEqual(score("Buy almond milk.", expected), {
    pass: false,
    reasons: ['differs from "Buy oat milk."', 'differs from "Buy oat milk"'],
  });
});

test("Accepts typographic quotes, extra spaces and different line endings", () => {
  const expected = { output: ['Here\'s the "final" plan.\n\nSend it today.'] };
  const result = score("  Here’s  the\t“final” plan. \r\n\r\n Send it today.  ", expected);
  assert.deepEqual(result, { pass: true, reasons: [] });
  assert.equal(normalize("One.\n\n\nTwo."), "One. Two.");
});

test("Accepts an ellipsis as one character or three periods", () => {
  const single = "She brought friends… lots of friends.";
  const triple = "She brought friends... lots of friends.";
  assert.ok(score(triple, { output: [single] }).pass);
  assert.ok(score(single, { output: [triple] }).pass);

  // Require all three periods
  for (const output of ["She brought friends. lots of friends.", "She brought friends.. lots of friends."]) {
    assert.equal(score(output, { output: [single] }).pass, false);
  }
});

test("Accepts a dash with or without spaces around it", () => {
  const expected = { output: ["I packed everything—except my passport."] };
  for (const output of ["I packed everything — except my passport.", "I packed everything —except my passport."]) {
    assert.ok(score(output, expected).pass);
  }

  // Keep a hyphen and a full stop apart from a dash
  for (const output of ["I packed everything - except my passport.", "I packed everything. Except my passport."]) {
    assert.equal(score(output, expected).pass, false);
  }
});

test("Ignores the case of the first letter in a quotation only", () => {
  const expected = { output: ['I kept rehearsing "¿Dónde está la estación?" on the bus.'] };
  assert.ok(score('I kept rehearsing "¿dónde está la estación?" on the bus.', expected).pass);
  assert.ok(score("I kept rehearsing “¿dónde está la estación?” on the bus.", expected).pass);
  assert.ok(score('He said "fine." Then he left.', { output: ['He said "Fine." Then he left.'] }).pass);

  // Keep the case of every other letter
  for (const output of [
    'I kept rehearsing "¿Dónde Está la estación?" on the bus.',
    'i kept rehearsing "¿Dónde está la estación?" on the bus.',
    'I kept rehearsing "¿Dónde está la estación?" On the bus.',
  ]) {
    assert.equal(score(output, expected).pass, false);
  }
});

test("Ignores commas and paragraph layout on both sides of a comparison", () => {
  for (const [first, second] of [
    ["No, more changes.", "No more changes."],
    ["Yesterday, we ordered bread, milk and eggs.", "Yesterday we ordered bread milk, and eggs."],
    ["Send 1,200 copies.", "Send 1200 copies."],
    ["One. Two.\n\nThree.", "One.\nTwo. Three."],
    ["See you\r\n\r\ntomorrow.", "See you tomorrow."],
    ["Monday,\n\nJanuary 15th, at 7:00 a.m.", "Monday January 15 at 7 am."],
  ] as const) {
    assert.ok(score(first, { output: [second] }).pass);
    assert.ok(score(second, { output: [first] }).pass);
  }
});

test("Accepts correct ordinals only on named calendar dates", () => {
  for (const day of ["1st", "2nd", "3rd", "4th", "11th", "12th", "13th", "15th", "21st", "22nd", "23rd", "31st"]) {
    const date = `January ${day.slice(0, -2)}`;
    const ordinal = `January ${day}`;
    assert.equal(score(date, { output: [ordinal] }).pass, true);
    assert.equal(score(ordinal, { output: [date] }).pass, true);
  }

  for (const text of ["January 11st", "January 22th", "January 0th", "May 32nd", "June 1965th", "Room 15th"]) {
    assert.equal(normalize(text), text);
  }
});

test("Accepts common time styles and keeps the time and part of day intact", () => {
  assert.equal(score("3 p.m.", { output: ["3 PM"] }).pass, true);
  assert.equal(normalize("3 pm"), normalize("3 PM"));
  const expected = { output: ["From 3 pm to 11:05 pm."] };
  for (const output of [
    "From 3 PM to 11:05 PM.",
    "From 3pm to 11:05pm.",
    "From 3 p.m. to 11:05 p.m.",
    "From 3\u202fP.M. to 11:05 P.M.",
  ]) {
    assert.ok(score(output, expected).pass);
  }

  for (const output of [
    "From 3 am to 11:05 pm.",
    "From 3 to 11:05 pm.",
    "From 3 pm to 11:50 pm.",
    "From 3 pm to 11:05 p.m..",
  ]) {
    assert.equal(score(output, expected).pass, false);
  }
  assert.equal(normalize("Meet at 6 p.m. Bring a coat."), "Meet at 6 pm. Bring a coat.");
  assert.equal(normalize("Ready by 8:30 a.m.?"), "Ready by 8:30 am?");
  assert.equal(normalize("I AM ready."), "I AM ready.");
});

test("Reads the full stop after a dotted time as the sentence's or the time's", () => {
  // Require the final full stop after a time
  const end = { output: ["Call me before 5 pm."] };
  assert.equal(score("Call me before 5 p.m.", end).pass, true);
  assert.equal(score("Call me before 5 PM.", end).pass, true);
  assert.equal(score("Call me before 5 pm", end).pass, false);
  assert.equal(score("Call me before 5 p.m..", end).pass, false);

  // Accept a dotted time where the answer ends without a full stop
  assert.equal(score("Call me before 5 p.m.", { output: ["Call me before 5 pm"] }).pass, true);

  // Accept a dotted time in the middle of a sentence
  const middle = { output: ["Meet at 3 pm Friday."] };
  assert.equal(score("Meet at 3 p.m. Friday.", middle).pass, true);
  assert.equal(score("Meet at 3 pm. Friday.", middle).pass, false);

  // Require the full stop between two sentences
  const two = { output: ["Meet at 6 pm. Bring a coat."] };
  assert.equal(score("Meet at 6 p.m. Bring a coat.", two).pass, true);
  assert.equal(score("Meet at 6 pm Bring a coat.", two).pass, false);
});

test("Accepts zero minutes only for a clock time with am or pm", () => {
  for (const output of ["7:00 am", "7:00AM", "7:00 a.m."]) {
    assert.ok(score(output, { output: ["7 am"] }).pass);
  }
  assert.ok(score("12 pm", { output: ["12:00 pm"] }).pass);
  for (const output of ["7:01 am", "7:00 pm", "7:00", "7:00:00 am"]) {
    assert.equal(score(output, { output: ["7 am"] }).pass, false);
  }
  assert.equal(score("7:00", { output: ["7"] }).pass, false);
});

test("Fails if words, numbers or significant punctuation change", () => {
  const expected = { output: ["No, don't change version 2.10."] };
  for (const output of [
    "No, don't change version 2.10. Done!",
    "No, change version 2.10.",
    "No, don't change version 2.1.",
    "No don't change version 2.10!",
    "No, dont change version 2.10.",
    "no, don't change version 2.10.",
  ]) {
    assert.equal(score(output, expected).pass, false);
  }

  // Keep a dash and a hyphen apart
  assert.equal(score("Everything-except my passport.", { output: ["Everything—except my passport."] }).pass, false);

  // Keep the day of a date
  assert.equal(score("See you on April 16th.", { output: ["See you on April 6."] }).pass, false);
});

test("Rejects incomplete answers, line breaks and obsolete case settings", () => {
  for (const invalid of [
    undefined,
    {},
    { output: [] },
    { output: [" "] },
    { output: [",,,"] },
    { output: ["Yes.", 1] },
    { output: ["One.\n\nTwo."] },
    { output: ["One.\r\nTwo."] },
    { includes: ["Yes"] },
    { output: ["Yes."], excludes: ["No"] },
    { output: ["One, two."], optionalCommas: ["One, two"] },
    { output: ["One. Two."], optionalBreaks: ["Two."] },
  ]) {
    assert.throws(() => validate(invalid as Expected));
  }
});
