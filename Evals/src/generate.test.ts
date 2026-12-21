import assert from "node:assert/strict";
import { test } from "node:test";

import { extract, message, models } from "./generate.ts";

test("Gives each model a name of its own", () => {
  const names = models.map((model) => model.name);
  assert.ok(names.length > 0);
  assert.deepEqual(names, [...new Set(names)]);
});

test("Lists the known parts of the input in order, ending with the transcript", () => {
  const input = {
    transcript: "the launch",
    appName: "Notes",
    windowTitle: "Corbyn AI",
    textBefore: "Ask Corbyn about",
    textAfter: "tomorrow.",
  };
  assert.equal(
    message(input),
    [
      "<app>Notes</app>",
      "<window>Corbyn AI</window>",
      "<text_before_cursor>",
      "Ask Corbyn about",
      "</text_before_cursor>",
      "<text_after_cursor>",
      "tomorrow.",
      "</text_after_cursor>",
      "<dictation>",
      "the launch",
      "</dictation>",
    ].join("\n"),
  );
});

test("Sends only the transcript when nothing else is known", () => {
  assert.equal(message({ transcript: "Hello." }), "<dictation>\nHello.\n</dictation>");
});

test("Extracts the trimmed text between the tags", () => {
  assert.equal(extract("<text>\n  Let's meet Wednesday.\n</text>"), "Let's meet Wednesday.");
});

test("Finds no output in a reply without usable tags", () => {
  for (const reply of ["Let's meet Wednesday.", "<text>   </text>", "</text>Let's meet Wednesday.<text>"]) {
    assert.equal(extract(reply), null);
  }
});
