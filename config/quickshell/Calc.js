.pragma library

// The launcher's calculator: turns what was typed into an expression for qalc
// (libqalculate), or "" when it isn't one.
//
// It's calculated while typing, and qalc has functions that run programs and
// read and write files (command, load, export, plot). So only known characters
// and words get through: no quotes, and no name that isn't listed here. That
// also keeps app names with a digit in them out of it.

// The words, any case, and how qalc spells them ("typed" or "typed:qalc's"). It
// takes a wrong spelling for something else without an error: "Kb" is kelvin times
// barn, "lbs" pound-seconds. So check a new one with qalc before adding it.
const words = {};
for (const w of (
  // Functions and constants
  "sqrt cbrt root abs exp ln log sin cos tan asin acos atan sinh cosh tanh round floor ceil min max mod gcd lcm " +
  "pi e to of hex bin oct dec:decimal fraction " +
  // Length, area, volume
  "nm um mm cm dm m km in inch inches:inch ft foot:ft feet:ft yd yard:yd yards:yd mi mile:mi miles:mi nmi " +
  "ha hectare:ha hectares:ha acre acres:acre " +
  "ml:mL cl:cL dl:dL l:L liter:L liters:L litre:L litres:L gal gallon:gal gallons:gal " +
  "cup cups:cup tbsp tsp floz " +
  // Mass
  "mg g gram:g grams:g kg t tonne:t tonnes:t lb lbs:lb pound:lb pounds:lb oz ounce:oz ounces:oz stone " +
  // Time and speed
  "ns us ms s sec:s second:s seconds:s minute:min minutes:min h hour:h hours:h d day:d days:d " +
  "week weeks:week month months:month year years:year mph kph knot knots:knot " +
  // Temperature, energy, pressure, electricity, angle, frequency
  "k:K kelvin:K celsius fahrenheit j:J kj:kJ mj:MJ cal kcal wh:Wh kwh:kWh mwh:mWh gwh:GWh " +
  "w:W kw:kW mw:mW gw:GW hp n:N kn:kN pa:Pa hpa:hPa kpa:kPa mpa:MPa bar atm psi mmhg:mmHg " +
  "v:V mv:mV kv:kV a:A ma:mA ah:Ah mah:mAh ohm deg degree:deg degrees:deg rad hz:Hz khz:kHz mhz:MHz ghz:GHz"
).split(" ")) {
  const [typed, name] = w.split(":");
  words[typed] = name || typed;
}
// Where the case says which one is meant.
const exact = ["MW", "MWh", "mJ"];

// Data sizes: B or byte is bytes. Kb, Mb, Gb are bits, and so is a "kb" next to
// one of them. All in small letters ("135 mb to gb") it's bytes.
function dataUnit(word, bits) {
  const m = /^([kmgtp]?)(i?)(bits?|bytes?|b)$/i.exec(word);
  if (!m || m[2] && !m[1]) return "";
  const bit = /^bit/i.test(m[3]) || m[3] === "b" && (bits || /^[KMGTP]/.test(m[1]));
  const prefix = m[2] ? m[1].toUpperCase() + "i" : m[1].toLowerCase() === "k" ? "k" : m[1].toUpperCase();
  return prefix + (bit ? "bit" : "B");
}

// One word as qalc spells it, "" for one that isn't known.
function spelled(word, bits) {
  if (exact.includes(word)) return word;
  const w = word.toLowerCase().replace("µ", "u");
  return Object.prototype.hasOwnProperty.call(words, w) ? words[w] : dataUnit(word, bits);
}

function expression(query) {
  let q = String(query).trim().replace(/\s+/g, " ");
  if (q === "" || q.length > 120 || !/^[0-9a-z\s.,+\-*\/^()%!°²³µ×÷]+$/i.test(q) || !/\d/.test(q)) return "";
  // Unfinished, or a date.
  if (/([+\-*\/^(,×÷]|\s(to|of|mod)|(?<!\sto)\s+in)$/i.test(q) || /\d{4}-\d{1,2}-\d{1,2}/.test(q)) return "";

  // 1,234,567 is thousands, 1,5 a decimal comma. In a function call it separates.
  if (!/[a-z]\d*\s*\(/i.test(q)) {
    q = q.replace(/(^|[^\d.,])([1-9]\d{0,2}(?:,\d{3})+)(?![\d,])/g, (m, before, n) => before + n.replace(/,/g, ""));
    if (/\d,\d+,/.test(q)) return "";
    q = q.replace(/(\d),(\d)/g, "$1.$2");
    if (q.includes(",")) return "";
  }
  // 3x4, but not 0x1f.
  q = q.replace(/(\b0x[0-9a-f]+\b)|(\d)\s*x\s*(?=\d)/gi, (m, hex, digit) => hex || digit + "*");
  q = q.replace(/%\s*of\s+/gi, "%*");
  // "20 C to F", "10 cm in inches".
  q = q.replace(/^(.*\d.*?[a-z²³)])\s+in\s+([a-z°²³\/]+)$/i, "$1 to $2");
  const degrees = u => /c$/i.test(u) ? "celsius" : "fahrenheit";
  q = q.replace(/^(-?[\d.]+)\s*(°?[cf])\s+to\s+(°?[cf])$/i, (m, n, from, to) => `${n} ${degrees(from)} to ${degrees(to)}`);

  // Every word but the digits of 0xff and the e of 1e3.
  const bits = /(^|[^a-z])[KMGTP]i?b(?![a-zA-Z])/.test(q);
  let known = true, names = 0;
  q = q.replace(/\b0(?:x[0-9a-f]+|b[01]+|o[0-7]+)\b|\de[+\-]?\d|[a-zµ]+/gi, m => {
    if (/^\d/.test(m)) return m;
    const name = spelled(m, bits);
    if (name === "") known = false;
    names++;
    return name;
  });
  if (!known) return "";
  // Something to calculate, not only a number.
  if (names === 0 && !/\b0[xbo]/i.test(q) && !/[\d)%!²³]\s*[+\-*\/^×÷]\s*[\d(.+\-]|[%!²³]/.test(q)) return "";
  return q;
}

// qalc's output as an answer, "" when there is none or it only repeats the question.
function answer(out, expr) {
  const lines = String(out).trim().split("\n");
  const result = lines[lines.length - 1].replace(/−/g, "-").trim();
  const bare = s => s.toLowerCase().replace(/[\s*×·]/g, "");
  if (result === "" || result.length > 100 || bare(result) === bare(expr)) return "";
  return result;
}
