// Generate an app-compatible draft vocabulary pack in one batch.
// Pass multiple existing pack paths after the count to prevent cross-level duplicates.
// Keep OPENAI_API_KEY in the local/server environment; never commit it.
const [levelArg = "A2", countArg = "50", ...excludePaths] = Deno.args;
const level = levelArg.toUpperCase();
const count = Number(countArg);
if (!["A1", "A2", "B1", "B2", "C1", "C2"].includes(level)) {
  throw new Error("Unsupported CEFR level. Use A1, A2, B1, B2, C1 or C2.");
}
if (!Number.isInteger(count) || count < 10 || count > 100) {
  throw new Error("Count must be an integer from 10 to 100.");
}
const apiKey = Deno.env.get("OPENAI_API_KEY");
if (!apiKey) throw new Error("Set OPENAI_API_KEY in the local environment.");
const model = Deno.env.get("OPENAI_MODEL") ?? "gpt-4.1-mini";
let excluded = new Set<string>();
for (const excludePath of excludePaths) {
  const existing = JSON.parse(await Deno.readTextFile(excludePath));
  if (!Array.isArray(existing.words)) {
    throw new Error(`Exclude file must be a content pack with a words array: ${excludePath}`);
  }
  for (const item of existing.words) {
    if (item && typeof item.word === "string" && item.word.trim()) {
      excluded.add(item.word.trim().toLowerCase());
    }
  }
}
const categories = [
  "people_family", "home", "food_drink", "daily_actions", "education",
  "communication", "time", "colors", "feelings", "descriptions", "transport",
  "places", "weather", "body_health", "clothing", "shopping", "work",
  "technology", "nature",
];
const prompt = `Create exactly ${count} useful English vocabulary entries for CEFR ${level}, with Turkish explanations. Prioritize high-frequency words appropriate to ${level}; avoid trivial A1 words in higher levels. Return only JSON object {"words":[...]}. Each item must contain: word, meaning, partOfSpeech, category, example, translation. Use category IDs only from: ${categories.join(", ")}. For nouns add countability ("countable" or "uncountable") and pluralForm for countable nouns. For verbs add verbForms with thirdPersonSingular, pastSimple and pastParticiple. Examples must be natural, grammatical and suitable for ${level}; Turkish translations must accurately translate the example. Do not repeat headwords. Do not use any of these existing headwords: ${[...excluded].join(", ") || "none supplied"}. Do not add markdown or commentary.`;
const response = await fetch("https://api.openai.com/v1/chat/completions", {
  method: "POST",
  headers: { "Authorization": `Bearer ${apiKey}`, "Content-Type": "application/json" },
  body: JSON.stringify({
    model, temperature: 0.2, max_tokens: 9000,
    response_format: { type: "json_object" },
    messages: [
      { role: "system", content: "You are a rigorous bilingual English lexicographer. Never invent grammar forms or translations. Output valid JSON only." },
      { role: "user", content: prompt },
    ],
  }),
});
if (!response.ok) {
  throw new Error(`OpenAI request failed (${response.status}): ${(await response.text()).slice(0, 500)}`);
}
const payload = await response.json();
const raw = payload.choices?.[0]?.message?.content;
if (typeof raw !== "string") throw new Error("Model returned no JSON content.");
const parsed = JSON.parse(raw);
if (!Array.isArray(parsed.words) || parsed.words.length !== count) {
  throw new Error(`Expected ${count} words; received ${parsed.words?.length ?? "invalid"}.`);
}
const allowed = new Set(categories);
const seen = new Set<string>();
const slug = (value: string) => value.toLowerCase().normalize("NFKD")
  .replace(/[\u0300-\u036f]/g, "").replace(/[^a-z0-9]+/g, "-").replace(/^-|-$/g, "");
const words = parsed.words.map((item: Record<string, unknown>, index: number) => {
  for (const field of ["word", "meaning", "partOfSpeech", "category", "example", "translation"]) {
    if (typeof item[field] !== "string" || !(item[field] as string).trim()) {
      throw new Error(`Entry ${index + 1}: invalid ${field}.`);
    }
  }
  const word = (item.word as string).trim();
  const normalized = word.toLowerCase();
  if (seen.has(normalized)) throw new Error(`Duplicate headword: ${word}`);
  if (excluded.has(normalized)) throw new Error(`Headword already exists in the exclusion pack: ${word}`);
  seen.add(normalized);
  if (!allowed.has(item.category as string)) throw new Error(`Unsupported category: ${item.category}`);
  const partOfSpeech = (item.partOfSpeech as string).trim().toLowerCase();
  const entry: Record<string, unknown> = {
    id: `en-${level.toLowerCase()}-generated-${String(index + 1).padStart(3, "0")}-${slug(word)}`,
    word,
    meaning: (item.meaning as string).trim(),
    example: (item.example as string).trim(),
    translation: (item.translation as string).trim(),
    partOfSpeech,
    category: item.category,
  };
  if (partOfSpeech === "noun") {
    if (!["countable", "uncountable"].includes(item.countability as string)) {
      throw new Error(`Noun countability missing: ${word}`);
    }
    entry.countability = item.countability;
    if (item.countability === "countable") {
      if (typeof item.pluralForm !== "string" || !item.pluralForm.trim()) {
        throw new Error(`Plural form missing: ${word}`);
      }
      entry.pluralForm = item.pluralForm.trim();
    }
  }
  if (partOfSpeech === "verb") {
    const forms = item.verbForms as Record<string, unknown> | undefined;
    if (!forms || !["thirdPersonSingular", "pastSimple", "pastParticiple"]
      .every((key) => typeof forms[key] === "string" && (forms[key] as string).trim())) {
      throw new Error(`Verb forms incomplete: ${word}`);
    }
    entry.verbForms = forms;
  }
  return entry;
});
// Output matches mobile/assets/data/content/*.json and can be reviewed/imported directly.
console.log(JSON.stringify({
  contentId: `en-tr-${level.toLowerCase()}-generated-v1`,
  learningLanguage: "en",
  explanationLanguage: "tr",
  level,
  status: "prototype_draft",
  reviewRequiredBeforePublication: true,
  words,
}, null, 2));
