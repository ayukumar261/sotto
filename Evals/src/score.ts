export type Expected = { output: string[] };

export type Score = { pass: boolean; reasons: string[] };

// Match dates like January 15th
const months = "January|February|March|April|May|June|July|August|September|October|November|December";
const date = new RegExp("\\b(" + months + ") ([12]\\d|3[01]|[1-9])(st|nd|rd|th)\\b", "g");

// Match times with am or pm
const time = /(?<![\w.:$])((?:1[0-2]|[1-9])(?::[0-5]\d)?) ?([ap])(?:m\b|\.m\.(?![\w.]))/gi;

/**
 * Checks for a normalized exact match with any complete reference answer.
 *
 * @param output the corrected dictation between the tags
 * @param expected the complete answers for this case
 * @returns whether the reply matches and any failure reasons
 */
export function score(output: string, expected: Expected): Score {
  // Normalize the reply
  const texts = readings(output);

  // Check each normalized answer
  const pass = expected.output.some((answer) => readings(answer).some((text) => texts.includes(text)));
  return { pass, reasons: pass ? [] : expected.output.map((answer) => `differs from "${answer}"`) };
}

/**
 * Reads the full stop after a dotted time both ways, as in "3 p.m. Friday" and "3 p.m. Bring a coat".
 *
 * @param text an answer or a model's output
 * @returns the text with that full stop ending the sentence, then with it belonging to the time
 */
function readings(text: string): string[] {
  return [normalize(text), normalize(text, false)];
}

/**
 * Checks that every answer contains text and the case uses only supported fields.
 *
 * @param expected the expectations read from a case file
 * @throws an error if the case cannot be scored as written
 */
export function validate(expected: Expected): void {
  // Require at least one answer
  if (!Array.isArray(expected?.output) || !expected.output.length) {
    throw new Error("Provide at least one full answer in expected.output.");
  }

  // Reject empty answers after normalization
  if (expected.output.some((answer) => typeof answer !== "string" || !normalize(answer))) {
    throw new Error("Expected an array of nonempty strings in expected.output.");
  }

  // Keep each answer on one line
  if (expected.output.some((answer) => /[\r\n]/.test(answer))) {
    throw new Error("Write each answer in expected.output on one line.");
  }

  // Reject unknown fields
  for (const key of Object.keys(expected)) {
    if (key !== "output") throw new Error(`Unknown field expected.${key}.`);
  }
}

/**
 * Normalizes formatting the same way for every case.
 *
 * A dotted time such as "6 p.m." can end a sentence with its own full stop. That is unclear at the
 * end of the text and before a capital letter, so `sentence` picks a reading.
 *
 * @param text an answer or a model's output
 * @param sentence whether the full stop after a dotted time ends the sentence, where that is unclear
 * @returns the text with commas removed and standard quotes, ellipses, dashes, spacing, dates and times
 */
export function normalize(text: string, sentence = true): string {
  return (
    text
      // Straighten single quotes
      .replace(/[‘’]/g, "'")

      // Straighten double quotes
      .replace(/[“”]/g, '"')

      // Write an ellipsis as three periods
      .replaceAll("…", "...")

      // Remove commas
      .replaceAll(",", "")

      // Collapse whitespace to one space
      .replace(/\s+/g, " ")

      // Trim both ends
      .trim()

      // Close up the spaces around a dash
      .replace(/ ?— ?/g, "—")

      // Lowercase the first letter of a quotation
      .replace(/(^|[\s(])"([¿¡]?)(\p{L})/gu, (_, before, mark, letter) => `${before}"${mark}${letter.toLowerCase()}`)

      // Drop valid date suffixes
      .replace(date, (match, month, day, suffix) => {
        const n = Number(day);

        // Use "th" for 11, 12 and 13
        const ordinal = n >= 11 && n <= 13 ? "th" : ["th", "st", "nd", "rd"][n % 10] ?? "th";
        return suffix === ordinal ? `${month} ${day}` : match;
      })

      // Standardize times like 7 am
      .replace(time, (match, clock, half, offset, source) => {
        // Keep sentence-ending periods
        const rest = source.slice(offset + match.length);
        const period = sentence && match.endsWith(".") && /^(?:$| [A-Z])/.test(rest);

        // Omit zero minutes
        const value = clock.replace(/:00$/, "");

        // Write am or pm in lowercase
        return `${value} ${half.toLowerCase()}m${period ? "." : ""}`;
      })
  );
}
