import { mkdirSync, readdirSync, readFileSync, writeFileSync } from "node:fs";

import Anthropic from "@anthropic-ai/sdk";

import { client, generate, type Input, models } from "./generate.ts";
import { type Expected, score, validate } from "./score.ts";

export type Case = { id: string; input: Input; expected: Expected };

type Result = { id: string; pass: boolean; ms: number; output?: string; failure?: string };

// Run the eval only when this file is started directly
if (import.meta.main) await main();

async function main(): Promise<void> {
  // Note when the run started
  const date = new Date().toISOString();

  // Load the system prompt
  const file = readFileSync(new URL("../prompt.txt", import.meta.url), "utf8");

  // Drop the trailing newline
  const system = file.replace(/\n+$/, "");

  // Read model names from the command line
  const names = process.argv.slice(2);

  // Reject unknown names
  const unknown = names.filter((name) => !models.some((model) => model.name === name));
  if (unknown.length > 0) {
    console.error(`Unknown model: ${unknown.join(", ")}. Choose from ${models.map((model) => model.name).join(", ")}.`);
    process.exit(1);
  }

  // Default to every model
  const chosen = names.length > 0 ? models.filter((model) => names.includes(model.name)) : models;

  // Line up the model names
  const width = Math.max(...chosen.map((model) => model.name.length));

  // Keep each model's results
  const runs = chosen.map((model) => ({ model, results: [] as Result[] }));

  // Check every case before sending a request
  const cases = load();
  const anthropic = client();
  try {
    for (const each of cases) {
      console.log(each.id);

      // Run each model on the case
      for (const run of runs) {
        const generation = await generate(anthropic, run.model, system, each.input);

        // Fail a case that has no output
        const result =
          "output" in generation
            ? score(generation.output, each.expected)
            : { pass: false, reasons: [generation.failure] };
        run.results.push({ id: each.id, pass: result.pass, ...generation });

        // Print the verdict and the time
        const verdict = result.pass ? "PASS" : "FAIL";
        console.log(`  ${run.model.name.padEnd(width)} ${verdict}  ${String(generation.ms).padStart(5)} ms`);

        // Print the output
        if ("output" in generation) console.log(`    ${generation.output}`);

        // Print why it failed
        for (const reason of result.reasons) console.log(`    ${reason}`);
      }
    }
  } catch (error) {
    // Rethrow unexpected errors
    if (!(error instanceof Anthropic.CredentialsError)) throw error;

    // Explain missing credentials
    console.error("No Anthropic credentials found. Sign in with `ant auth login`, or set ANTHROPIC_API_KEY.");
    process.exit(1);
  }

  // Compare models on both metrics
  console.log(`\n  ${"".padEnd(width)}  Normalized Exact Match  Median Latency`);
  const summary = runs.map(({ model, results }) => {
    const passed = results.filter((result) => result.pass).length;
    const latency = median(results.map((result) => result.ms));
    const match = rate(passed, results.length).padStart(22);
    console.log(`  ${model.name.padEnd(width)}  ${match}  ${`${latency} ms`.padStart(14)}`);
    return { ...model, normalizedExactMatch: passed / results.length, medianLatencyMs: latency, results };
  });

  // Name the file after the start time
  const name = `${date.slice(0, 19).replaceAll(":", "-")}.json`;
  const folder = new URL("../results/", import.meta.url);
  mkdirSync(folder, { recursive: true });

  // Save the run without replacing an earlier one
  writeFileSync(new URL(name, folder), `${JSON.stringify({ date, models: summary }, null, 2)}\n`, { flag: "wx" });
  console.log(`\nSaved to Evals/results/${name}`);
}

/**
 * Loads every case in the cases folder, in order of ID.
 *
 * @returns the cases
 * @throws an error if there are no cases or a case is invalid
 */
export function load(): Case[] {
  const folder = new URL("../cases/", import.meta.url);

  // List the case files in order
  const files = readdirSync(folder)
    .filter((name) => name.endsWith(".json"))
    .sort();
  if (files.length === 0) throw new Error("No cases found in Evals/cases.");

  return files.map((name) => {
    try {
      const each: Case = JSON.parse(readFileSync(new URL(name, folder), "utf8"));

      // Require the ID to match the file name
      if (`${each.id}.json` !== name) throw new Error(`Expected the file name to match "${each.id}".`);

      // Reject incomplete expectations
      validate(each.expected);
      return each;
    } catch (error) {
      // Identify the file that needs fixing
      throw new Error(`${name}: ${error instanceof Error ? error.message : error}`, { cause: error });
    }
  });
}

/**
 * Formats a model's normalized exact match rate.
 *
 * @param passed the number of cases the model passed
 * @param total the number of cases run, including failed requests
 * @returns the percentage, then the passes out of the total
 */
export function rate(passed: number, total: number): string {
  const percent = Math.round((100 * passed) / total);
  return `${String(percent).padStart(3)}% (${passed}/${total})`;
}

/**
 * Finds a model's median latency, which one slow request can't skew.
 *
 * @param times how long each request took in milliseconds, including failed requests
 * @returns the middle time, or the mean of the two middle times, as a whole number
 */
export function median(times: number[]): number {
  const sorted = times.toSorted((first, second) => first - second);

  // Take the middle pair, or the middle time twice
  const lower = sorted[Math.floor((sorted.length - 1) / 2)] ?? 0;
  const upper = sorted[Math.floor(sorted.length / 2)] ?? 0;
  return Math.round((lower + upper) / 2);
}
