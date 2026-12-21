import Anthropic from "@anthropic-ai/sdk";

export type Model = {
  name: string;
  id: string;
  thinking?: Anthropic.ThinkingConfigParam;
};

export type Input = {
  transcript: string;
  appName?: string;
  windowTitle?: string;
  textBefore?: string;
  textAfter?: string;
};

export type Generation = { output: string; ms: number } | { failure: string; ms: number };

// Match Sotto's output limits
const minOutputTokens = 256;
const maxOutputTokens = 8192;

// Define Anthropic models
export const models: Model[] = [
  { name: "claude-haiku-5-5", id: "claude-haiku-5-5", thinking: { type: "disabled" } },
  { name: "claude-haiku-5-5-thinking", id: "claude-haiku-5-5", thinking: { type: "adaptive" } },
  { name: "claude-haiku-4-5", id: "claude-haiku-4-5" },
  { name: "claude-haiku-4-5-thinking", id: "claude-haiku-4-5", thinking: { type: "enabled", budget_tokens: 1024 } },
  { name: "claude-sonnet-5-5", id: "claude-sonnet-5-5", thinking: { type: "between_tools" } },
  { name: "claude-sonnet-5-5-thinking", id: "claude-sonnet-5-5", thinking: { type: "adaptive" } },
  { name: "claude-sonnet-5", id: "claude-sonnet-5", thinking: { type: "disabled" } },
  { name: "claude-sonnet-5-thinking", id: "claude-sonnet-5", thinking: { type: "adaptive" } },
  { name: "claude-sonnet-4-6", id: "claude-sonnet-4-6" },
  { name: "claude-sonnet-4-6-thinking", id: "claude-sonnet-4-6", thinking: { type: "adaptive" } },
  { name: "claude-opus-5", id: "claude-opus-5", thinking: { type: "disabled" } },
  { name: "claude-opus-5-thinking", id: "claude-opus-5", thinking: { type: "adaptive" } },
  { name: "claude-opus-4-8", id: "claude-opus-4-8" },
  { name: "claude-opus-4-8-thinking", id: "claude-opus-4-8", thinking: { type: "adaptive" } },
  { name: "claude-opus-4-7", id: "claude-opus-4-7" },
  { name: "claude-opus-4-7-thinking", id: "claude-opus-4-7", thinking: { type: "adaptive" } },
  { name: "claude-opus-4-6", id: "claude-opus-4-6" },
  { name: "claude-opus-4-6-thinking", id: "claude-opus-4-6", thinking: { type: "adaptive" } },
];

/**
 * Creates a client that behaves like the app, which never retries and gives up after 15 seconds.
 *
 * The SDK finds the credentials in the environment, so no key is passed here.
 *
 * @returns the client every request in a run shares
 */
export function client(): Anthropic {
  return new Anthropic({
    maxRetries: 0,
    timeout: 15_000,
  });
}

/**
 * Generates one model's output for one input, and times it.
 *
 * The request matches the one the app sends, except that a model with thinking on gets the highest
 * output limit. A reply the app would reject is a failure here too.
 * That covers a reply that stopped early, a reply without the `<text>` tags, a timeout, and any
 * error from the API. No fallback model is set, so a refusal counts against the model that refused.
 *
 * @param anthropic the client from `client()`
 * @param model the model and its request settings
 * @param system the system prompt
 * @param input the transcript and what surrounded the cursor
 * @returns the output or the reason there is none, with the time the request took
 */
export async function generate(anthropic: Anthropic, model: Model, system: string, input: Input): Promise<Generation> {
  // Allow more tokens for longer transcripts
  const fitted = Math.min(maxOutputTokens, Math.max(minOutputTokens, input.transcript.length));

  // Leave room for thinking, which counts toward the limit
  const thinks = model.thinking?.type === "adaptive" || model.thinking?.type === "enabled";
  const maxTokens = thinks ? maxOutputTokens : fitted;

  // Start the timer
  const started = performance.now();

  try {
    // Send the request
    const response = await anthropic.messages.create({
      model: model.id,
      max_tokens: maxTokens,
      system,
      messages: [{ role: "user", content: message(input) }],
      ...(model.thinking && { thinking: model.thinking }),
    });

    // Stop the timer
    const ms = Math.round(performance.now() - started);

    // Fail if the model stopped early
    if (response.stop_reason !== "end_turn") return { failure: `stopped with ${response.stop_reason}`, ms };

    // Join the text blocks
    const reply = response.content.map((block) => (block.type === "text" ? block.text : "")).join("");

    // Fail if the reply has no output
    const output = extract(reply);
    return output === null ? { failure: "no output in the reply", ms } : { output, ms };
  } catch (error) {
    // Stop the timer
    const ms = Math.round(performance.now() - started);

    // Report API errors as failures
    if (error instanceof Anthropic.APIConnectionTimeoutError) return { failure: "timed out", ms };
    if (error instanceof Anthropic.APIConnectionError) return { failure: "no connection", ms };
    if (error instanceof Anthropic.APIError) return { failure: `status ${error.status}`, ms };

    // Rethrow anything else
    throw error;
  }
}

/**
 * Builds the user message from the parts of the input that are known, ending with the transcript.
 *
 * The app builds the same message in `Anthropic.message`, in
 * Sources/SottoCore/Cleaner/Anthropic.swift. Change both together.
 *
 * @param input the transcript and what surrounded the cursor, with missing parts left out
 * @returns the message, with each part in its own tags
 */
export function message(input: Input): string {
  const parts: string[] = [];

  // Add each part that is known
  if (input.appName) parts.push(`<app>${input.appName}</app>`);
  if (input.windowTitle) parts.push(`<window>${input.windowTitle}</window>`);
  if (input.textBefore) parts.push(`<text_before_cursor>\n${input.textBefore}\n</text_before_cursor>`);
  if (input.textAfter) parts.push(`<text_after_cursor>\n${input.textAfter}\n</text_after_cursor>`);

  // End with the transcript
  parts.push(`<dictation>\n${input.transcript}\n</dictation>`);

  return parts.join("\n");
}

/**
 * Extracts the output from the model's reply.
 *
 * The app reads the reply the same way in `Anthropic.correction`. A reply that is missing the
 * `<text>` tags, or has nothing between them, has no output.
 *
 * @param reply all the text the model returned
 * @returns the trimmed text between the tags, or null when there is none
 */
export function extract(reply: string): string | null {
  // Find the tags
  const open = reply.indexOf("<text>");
  const close = reply.lastIndexOf("</text>");

  // Require both tags, in order
  if (open === -1 || close === -1 || open + "<text>".length > close) return null;

  // Take the text between them
  const output = reply.slice(open + "<text>".length, close).trim();

  // Treat blank text as no output
  return output === "" ? null : output;
}
