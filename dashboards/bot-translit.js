// Telegram_BOT dagi bot/transliterate.py qoidalarining JavaScript varianti (jadvallar: bot-data.js)
const Translit = (() => {
  const B = "(?<![\\p{L}\\p{N}_])"; // so'z boshi (kirill uchun ham ishlaydi)
  const A = "(?![\\p{L}\\p{N}_])";
  const any = keys => keys.join("|");
  const COMPOUNDS = { sh: "ш", Sh: "Ш", SH: "Ш", ch: "ч", Ch: "Ч", CH: "Ч", yo: "ё", Yo: "Ё", YO: "Ё",
    yu: "ю", Yu: "Ю", YU: "Ю", ya: "я", Ya: "Я", YA: "Я", ye: "е", Ye: "Е", YE: "Е" };
  const E_RULES = { ye: "е", Ye: "Е", YE: "Е", e: "э", E: "Э" };
  const EXCEPTIONS = { s: "ц", S: "Ц", ts: "ц", Ts: "Ц", TS: "Ц", e: "э", E: "э", sh: "сҳ", Sh: "Сҳ", SH: "СҲ",
    yo: "йо", Yo: "Йо", YO: "ЙО", yu: "йу", Yu: "Йу", YU: "ЙУ", ya: "йа", Ya: "Йа", YA: "ЙА" };
  const soft = Object.keys(TR.soft).map(w => [new RegExp(B + "(" + w + ")", "gu"), TR.soft[w]]);
  const exceptions = TR.ts.concat(TR.e).map(w => new RegExp(B + "(" + w + ")", "dgu"));

  function toCyrillic(text) {
    text = text.normalize("NFC");
    const old = { o: "ö", O: "Ö", g: "ğ", G: "Ğ" };
    text = text.replace(/([oOgG])['’‘ʻʼ`](?=\p{L})|(?<![\p{L}\p{N}_])([oOgG])['’‘ʻʼ`](?![\p{L}\p{N}_])/gu, (m, a, b) => old[a || b]);
    text = text.replace(/(?<=\p{L})['’‘ʻ`](?=\p{L})/gu, "ʼ");
    for (const [re, to] of soft) text = text.replace(re, to);
    for (const re of exceptions) {
      re.lastIndex = 0;
      let out = "", end = 0, m;
      while ((m = re.exec(text))) {
        const [from, till] = m.indices[2];
        out += text.slice(end, from) + (EXCEPTIONS[m[2]] ?? m[2]);
        end = till;
      }
      if (end) text = out + text.slice(end);
    }
    text = text.replace(new RegExp("(" + any(Object.keys(COMPOUNDS)) + ")", "gu"), k => COMPOUNDS[k]);
    text = text.replace(new RegExp(B + "(" + any(Object.keys(E_RULES)) + ")", "gu"), k => E_RULES[k]);
    text = text.replace(new RegExp("(" + any(TR.latinVowels) + ")(" + any(Object.keys(E_RULES)) + ")", "gu"), (m, v, e) => v + E_RULES[e]);
    return text.replace(new RegExp("(" + any(Object.keys(TR.l2c)) + ")", "gu"), k => TR.l2c[k]);
  }

  function toLatin(text) {
    const begin = { "ц": "s", "Ц": "S", "е": "ye", "Е": "Ye" };
    const after = { "ц": "ts", "Ц": "Ts", "е": "ye", "Е": "Ye" };
    text = text.replace(/(сент|окт)([яЯ])(бр)/giu, (m, a, ya, b) => a + (ya === "я" ? "a" : "A") + b);
    text = text.replace(new RegExp(B + "(" + any(Object.keys(begin)) + ")", "gu"), k => begin[k]);
    text = text.replace(new RegExp("(" + any(TR.cyrVowels) + ")(" + any(Object.keys(after)) + ")", "gu"), (m, v, c) => v + after[c]);
    return text.replace(new RegExp("(" + any(Object.keys(TR.c2l)) + ")", "gu"), k => TR.c2l[k]);
  }

  // Ismlar va joy nomlari lug'ati
  const names = new Map();
  for (const [latin, cyrillic, newLatin, aliases] of TR.names) {
    for (const spelling of [latin, ...aliases])
      for (const apostrophe of ["'", "‘", "’", "ʻ", "ʼ", "`"])
        names.set(spelling.replace(/['‘’ʻʼ`]/g, apostrophe), cyrillic);
    const canonical = newLatin || toLatin(cyrillic);
    names.delete(canonical);
    names.set(canonical, cyrillic);
  }
  const matchCase = (source, to) => {
    if (source === source.toUpperCase() && source !== source.toLowerCase()) return to.toUpperCase();
    return source[0] !== source[0].toLowerCase() ? to[0].toUpperCase() + to.slice(1) : to;
  };

  function convert(text) {
    const cyr = /[А-Яа-яЁёЎўҚқҒғҲҳ]/.test(text);
    const pairs = new Map();
    for (const [latin, cyrillic] of names)
      pairs.set((cyr ? cyrillic : latin).toLowerCase(), cyr ? latin : cyrillic);
    const terms = [...pairs.keys()].sort((a, b) => b.length - a.length)
      .map(t => t.replace(/[.*+?^${}()|[\]\\]/g, "\\$&"));
    const re = new RegExp(B + "(?:" + terms.join("|") + ")" + A, "giu");
    const plain = cyr ? toLatin : toCyrillic;
    let out = "", end = 0, m;
    while ((m = re.exec(text))) {
      out += plain(text.slice(end, m.index)) + matchCase(m[0], pairs.get(m[0].toLowerCase()));
      end = m.index + m[0].length;
    }
    return { text: out + plain(text.slice(end)), toLatin: cyr };
  }
  return { convert, toCyrillic, toLatin };
})();
