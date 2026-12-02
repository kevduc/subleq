import { afterEach, describe, expect, it, vi } from 'vitest';
import { askGemini, listGeminiModels, readReply, splitReply } from './gemini';

afterEach(() => vi.unstubAllGlobals());

describe('Gemini client', () => {
  it('sends the key in a header (not the URL) and returns the reply text', async () => {
    const fetchMock = vi.fn(async () =>
      new Response(JSON.stringify({ candidates: [{ content: { parts: [{ text: 'Hi ' }, { text: 'there' }] } }] }))
    );
    vi.stubGlobal('fetch', fetchMock);
    const reply = await askGemini({ apiKey: 'k-123', model: 'gemini-x', system: 'sys', turns: [{ role: 'user', text: 'q' }] });
    expect(reply).toBe('Hi there');
    const [url, init] = fetchMock.mock.calls[0] as unknown as [string, RequestInit];
    expect(url).toBe('https://generativelanguage.googleapis.com/v1beta/models/gemini-x:generateContent');
    expect(url).not.toContain('k-123');
    expect((init.headers as Record<string, string>)['x-goog-api-key']).toBe('k-123');
    expect(JSON.parse(init.body as string).systemInstruction.parts[0].text).toBe('sys');
  });

  it('explains common failures', async () => {
    vi.stubGlobal('fetch', vi.fn(async () => new Response('{}', { status: 429 })));
    await expect(askGemini({ apiKey: 'k', model: 'm', system: '', turns: [] })).rejects.toThrow(/rate limit/);
    await expect(askGemini({ apiKey: ' ', model: 'm', system: '', turns: [] })).rejects.toThrow(/Settings/);
    expect(() => readReply({ candidates: [{ finishReason: 'SAFETY' }] })).toThrow(/SAFETY/);
  });

  it('lists only chat-capable models, and rejects a bad key', async () => {
    vi.stubGlobal(
      'fetch',
      vi.fn(async () =>
        new Response(
          JSON.stringify({
            models: [
              { name: 'models/gemini-b', displayName: 'B', supportedGenerationMethods: ['generateContent'] },
              { name: 'models/embed-x', displayName: 'Embed', supportedGenerationMethods: ['embedContent'] },
              { name: 'models/gemini-a', displayName: 'A', supportedGenerationMethods: ['generateContent', 'countTokens'] },
            ],
          })
        )
      )
    );
    expect(await listGeminiModels('k')).toEqual([
      { id: 'gemini-a', displayName: 'A' },
      { id: 'gemini-b', displayName: 'B' },
    ]);
    vi.stubGlobal(
      'fetch',
      vi.fn(async () => new Response(JSON.stringify({ error: { message: 'API key not valid.' } }), { status: 400 }))
    );
    await expect(listGeminiModels('bad')).rejects.toThrow(/rejected/);
  });

  it('splits replies into text and code blocks', () => {
    const parts = splitReply('Here:\n```asm\nZ, Z, HALT\n```\nDone.');
    expect(parts).toEqual([
      { kind: 'text', content: 'Here:\n' },
      { kind: 'code', content: 'Z, Z, HALT\n' },
      { kind: 'text', content: '\nDone.' },
    ]);
  });
});
