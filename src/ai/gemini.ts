/** Minimal Gemini API client (bring-your-own key, called straight from the browser). */

export const DEFAULT_GEMINI_MODEL = 'gemini-2.5-flash';
export const GEMINI_KEY_URL = 'https://aistudio.google.com/apikey';

export interface GeminiTurn {
  role: 'user' | 'model';
  text: string;
}

export interface GeminiRequest {
  apiKey: string;
  model: string;
  system: string;
  turns: GeminiTurn[];
  signal?: AbortSignal;
}

export class GeminiError extends Error {}

/** The models endpoint lists methods, but it does not list output modalities. */
export function isMediaModel(name: string): boolean {
  return /(?:^|[-\s_/])(?:image|imagen\d*|banana|audio|tts|live|veo\d*|video|omni|lyria|transcribe|robotics)(?:$|[-\s_/])/i.test(name);
}

/** Turns a Gemini error response into a short, readable message. */
function describeError(status: number, body: unknown): string {
  const apiMessage =
    body && typeof body === 'object' && 'error' in body
      ? String((body as { error?: { message?: unknown } }).error?.message ?? '')
      : '';
  if (status === 400 && /api key/i.test(apiMessage)) return 'The Gemini API key was rejected. Check it in Settings.';
  if (status === 403) return 'This API key is not allowed to use the Gemini API (403).';
  if (status === 404) return 'Model not found. Check the model name in Settings.';
  if (status === 429) return 'Gemini rate limit reached (free tier). Wait a moment and try again.';
  return apiMessage ? `Gemini error ${status}: ${apiMessage}` : `Gemini error ${status}.`;
}

/** Extracts the reply text from a generateContent response. */
export function readReply(body: unknown): string {
  const candidates = (body as { candidates?: Array<{ content?: { parts?: Array<{ text?: string }> }; finishReason?: string }> })
    ?.candidates;
  const first = candidates?.[0];
  const text = first?.content?.parts?.map((p) => p.text ?? '').join('') ?? '';
  if (!text.trim()) {
    const reason = first?.finishReason ? ` (${first.finishReason})` : '';
    throw new GeminiError(`Gemini returned no text${reason}.`);
  }
  return text;
}

export async function askGemini({ apiKey, model, system, turns, signal }: GeminiRequest): Promise<string> {
  if (!apiKey.trim()) throw new GeminiError('Add your Gemini API key in Settings first.');
  if (isMediaModel(model.trim())) throw new GeminiError('Choose a text chat model in Settings.');
  const url = `https://generativelanguage.googleapis.com/v1beta/models/${encodeURIComponent(
    model.trim() || DEFAULT_GEMINI_MODEL
  )}:generateContent`;
  let response: Response;
  try {
    response = await fetch(url, {
      method: 'POST',
      // The key goes in a header, never in the URL
      headers: { 'Content-Type': 'application/json', 'x-goog-api-key': apiKey.trim() },
      body: JSON.stringify({
        systemInstruction: { parts: [{ text: system }] },
        contents: turns.map((t) => ({ role: t.role, parts: [{ text: t.text }] })),
        generationConfig: { temperature: 0.4 },
      }),
      signal,
    });
  } catch (err) {
    if ((err as Error)?.name === 'AbortError') throw err;
    throw new GeminiError('Could not reach the Gemini API (network error).');
  }
  const body: unknown = await response.json().catch(() => null);
  if (!response.ok) throw new GeminiError(describeError(response.status, body));
  return readReply(body);
}

export interface GeminiModel {
  id: string;
  displayName: string;
}

/**
 * Lists the models this key can use for chat (generateContent). Also serves as the key check:
 * an invalid key rejects with a GeminiError.
 */
export async function listGeminiModels(apiKey: string, signal?: AbortSignal): Promise<GeminiModel[]> {
  if (!apiKey.trim()) throw new GeminiError('No API key.');
  let response: Response;
  try {
    response = await fetch('https://generativelanguage.googleapis.com/v1beta/models?pageSize=1000', {
      headers: { 'x-goog-api-key': apiKey.trim() },
      signal,
    });
  } catch (err) {
    if ((err as Error)?.name === 'AbortError') throw err;
    throw new GeminiError('Could not reach the Gemini API (network error).');
  }
  const body: unknown = await response.json().catch(() => null);
  if (!response.ok) throw new GeminiError(describeError(response.status, body));
  const models =
    (body as { models?: Array<{ name?: string; displayName?: string; supportedGenerationMethods?: string[] }> })?.models ?? [];
  return models
    .filter((m) =>
      m.name &&
      m.supportedGenerationMethods?.includes('generateContent') &&
      !isMediaModel(m.name) &&
      !isMediaModel(m.displayName ?? '')
    )
    .map((m) => ({ id: m.name!.replace(/^models\//, ''), displayName: m.displayName ?? m.name! }))
    .sort((a, b) => a.id.localeCompare(b.id));
}

/** Splits a reply into text and fenced code blocks, so code can be offered as "Use this code". */
export function splitReply(text: string): Array<{ kind: 'text' | 'code'; content: string }> {
  const parts: Array<{ kind: 'text' | 'code'; content: string }> = [];
  const fence = /```[^\n]*\n([\s\S]*?)```/g;
  let last = 0;
  let m: RegExpExecArray | null;
  while ((m = fence.exec(text)) !== null) {
    if (m.index > last) parts.push({ kind: 'text', content: text.slice(last, m.index) });
    parts.push({ kind: 'code', content: m[1].replace(/\s+$/, '') + '\n' });
    last = fence.lastIndex;
  }
  if (last < text.length) parts.push({ kind: 'text', content: text.slice(last) });
  return parts.filter((p) => p.content.trim());
}
