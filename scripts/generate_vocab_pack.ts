// Bulk vocabulary authoring helper. Run with Deno; never commit API keys.
const [level = "A2", countArg = "50"] = Deno.args;
const count = Number(countArg);
if (!["A1", "A2", "B1", "B2", "C1", "C2"].includes(level)) throw new Error("Unsupported CEFR level.");
if (!Number.isInteger(count) || count < 10 || count > 100) throw new Error("Count must be an integer from 10 to 100.");
const apiKey = Deno.env.get("OPENAI_API_KEY");
if (!apiKey) throw new Error("Set OPENAI_API_KEY in the local environment.");
const model = Deno.env.get("OPENAI_MODEL") ?? "gpt-4.1-mini";
const prompt = `Create exactly ${count} useful English vocabulary entries for CEFR ${level}, with Turkish explanations. Prioritize high-frequency, level-appropriate words and avoid trivial A1 words in higher levels. Return only JSON object { "words": [...] }. Each item must have: word, meaning, partOfSpeech, category, example, translation. For nouns add countability ("countable" or "uncountable") and pluralForm for countable nouns. For verbs add verbForms with thirdPersonSingular, pastSimple, pastParticiple. Use category IDs from: people_family, home, food_drink, daily_actions, education, communication, time, colors, feelings, descriptions, transport, places, weather, body_health, clothing, shopping, work, technology, nature. Examples must be natural, grammatical and suitable for the requested CEFR level. Turkish translations must accurately translate the example. Do not repeat headwords.`;
const response = await fetch("https://api.openai.com/v1/chat/completions", {
  method: "POST",
  headers: { "Authorization": `Bearer ${apiKey}`, "Content-Type": "application/json" },
  body: JSON.stringify({
    model, temperature: 0.2, max_tokens: 7000, response_format: { type: "json_object" },
    messages: [
      { role: "system", content: "You are a rigorous bilingual English lexicographer. Never invent grammar forms or translations. Output valid JSON only." },
      { role: "user", content: prompt },
    ],
  }),
});
if (!response.ok) throw new Error(`OpenAI request failed (${response.status}): ${(await response.text()).slice(0, 500)}`);
const payload = await response.json();
const raw = payload.choices?.[0]?.message?.content;
if (typeof raw !== "string") throw new Error("Model returned no JSON content.");
const parsed = JSON.parse(raw);
if (!Array.isArray(parsed.words) || parsed.words.length !== count) throw new Error(`Expected ${count} words; received ${parsed.words?.length ?? "invalid"}.`);
const allowed = new Set(["people_family","home","food_drink","daily_actions","education","communication","time","colors","feelings","descriptions","transport","places","weather","body_health","clothing","shopping","work","technology","nature"]);
const seen = new Set<string>();
for (const [index, item] of parsed.words.entries()) {
  for (const field of ["word","meaning","partOfSpeech","category","example","translation"]) {
    if (typeof item[field] !== "string" || !item[field].trim()) throw new Error(`Entry ${index + 1}: invalid ${field}.`);
  }
  const normalized = item.word.trim().toLowerCase();
  if (seen.has(normalized)) throw new Error(`Duplicate headword: ${item.word}`);
  seen.add(normalized);
  if (!allowed.has(item.category)) throw new Error(`Unsupported category: ${item.category}`);
  if (item.partOfSpeech === "noun" && !["countable","uncountable"].includes(item.countability)) throw new Error(`Noun countability missing: ${item.word}`);
  if (item.partOfSpeech === "verb" && !["thirdPersonSingular","pastSimple","pastParticiple"].every((key) => typeof item.verbForms?.[key] === "string" && item.verbForms[key].trim())) throw new Error(`Verb forms incomplete: ${item.word}`);
}
console.log(JSON.stringify({ level, generatedAt: new Date().toISOString(), model, words: parsed.words }, null, 2));
