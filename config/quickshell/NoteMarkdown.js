.pragma library
// Markdown for the notes panel's view (NotesPanel.qml). Plain JS, no Qt.
//
// A note is someone's own file, but it can hold anything pasted into it, and QML
// Text renders Markdown through QTextDocument, which also renders raw HTML (an
// <img> there loads from the network) and has no switch to turn that off. So a
// note goes through render() before any Text sees it, and this is the only way
// Markdown gets shown (every other Text is PlainText):
//
//   - Every "<" gets a backslash in front, so md4c never sees an HTML block, an
//     inline tag or an autolink. Inside a code span the span is closed around it
//     ("`a`\<`b`"): whatever md4c makes of the line, a "<" can't reach it bare.
//   - "![" gets the same treatment, so Markdown never loads an image itself. An
//     inline image becomes a link to it.
//   - Fenced code blocks (``` or ~~~) are cut out and shown as plain text.
//   - An image alone on its line becomes an image segment, shown by an Image
//     item, when imageSource() allows it. Otherwise it's a link.
//   - Task items ("- [ ]", "* [x]", "1. [ ]") become links to "task:<line>",
//     which the panel turns into a toggle of that line in the source.
//   - Links ("[text](url)" and bare URLs, outside code spans) become "<a>" tags
//     written here, the only raw HTML that gets through. The Markdown importer
//     colors links from the application palette and ignores linkColor, so the
//     theme's color can only come in as an inline style. The URL in the tag is
//     limited to characters that can't leave the attribute ("&" goes in as an
//     entity). Not in indented code, which would show the tag as text.
//
// Links are only opened through linkTarget(): http(s), mailto, file, and paths
// relative to the note's folder. The editor's text itself is never rewritten.
//
//   render(text, { dir, remoteImages, colors: { link, box, boxDone } })
//                                         [{ kind: "md" | "code" | "image", ... }]
//   linkTarget(link, dir)                 { task: line } | { url } | null
//   toggleTask(text, line)                the text with that box flipped, or null
//   imageSource(src, dir, remoteImages)   a URL for an Image, or ""

var IMAGE_EXTENSIONS = ["png", "jpg", "jpeg", "webp", "gif", "avif"];
var BOX_OPEN = "\u{F0131}";   // nf-md-checkbox_blank_outline
var BOX_DONE = "\u{F0135}";   // nf-md-checkbox_marked_outline
var MAX_URL = 2048;

var TASK_RE = /^(\s*(?:[-*+]|\d{1,9}[.)])\s+)\[([ xX])\](?=\s|$)/;
var LIST_RE = /^ {0,3}(?:[-*+]|\d{1,9}[.)])(?:\s|$)/;
var FENCE_RE = /^( {0,3})(`{3,}|~{3,})(.*)$/;
var IMAGE_LINE_RE = /^\s*!\[([^\[\]]*)\]\(\s*(<[^<>\n]*>|[^\s()<>]+)(?:\s+"[^"]*")?\s*\)\s*$/;
var INLINE_IMAGE_RE = /!\[([^\[\]]*)\]\(\s*(<[^<>\n]*>|[^\s()<>]+)(?:\s+"[^"]*")?\s*\)/g;

// A URL from outside (Util.validUrl's rules): the scheme, a length cap, no
// whitespace or control characters. http(s) needs a host, file an absolute path.
function validUrl(url, schemes) {
  if (typeof url !== "string" || url.length === 0 || url.length > MAX_URL) return false;
  if (/[\s\x00-\x1f\x7f]/.test(url)) return false;
  var m = url.match(/^([a-z]+):\/\/(.*)$/i);
  if (!m || schemes.indexOf(m[1].toLowerCase()) < 0) return false;
  return m[1].toLowerCase() === "file" ? m[2].charAt(0) === "/" : /^[^\/?#]+/.test(m[2]);
}

function stripAngles(s) {
  return s.length > 1 && s.charAt(0) === "<" && s.charAt(s.length - 1) === ">" ? s.slice(1, -1) : s;
}

function withoutQuery(s) { return s.replace(/[?#].*$/, ""); }

function hasImageExtension(path) {
  var m = withoutQuery(path).match(/\.([A-Za-z0-9]+)$/);
  return !!m && IMAGE_EXTENSIONS.indexOf(m[1].toLowerCase()) >= 0;
}

// "a/./b/../c" -> "a/c" on an absolute path. ".." stops at the root.
function normalizePath(path) {
  var out = [];
  var parts = path.split("/");
  for (var i = 0; i < parts.length; i++) {
    var p = parts[i];
    if (p === "" || p === ".") continue;
    if (p === "..") out.pop();
    else out.push(p);
  }
  return "/" + out.join("/");
}

function decode(s) {
  try { return decodeURIComponent(s); } catch (e) { return s; }
}

function fileUrl(path) {
  return "file://" + path.split("/").map(encodeURIComponent).join("/");
}

// A link or image path from a note as an absolute file URL: absolute paths,
// file:// URLs, and paths relative to the note's folder. "" for anything else.
function localUrl(src, dir) {
  if (/^file:\/\//i.test(src)) return validUrl(src, ["file"]) ? src : "";
  if (/^[a-z][a-z0-9+.-]*:/i.test(src) || src.indexOf("\\") >= 0) return "";
  var path = decode(withoutQuery(src));
  if (path === "" || /[\x00-\x1f\x7f]/.test(path)) return "";
  if (path.charAt(0) !== "/") {
    if (!dir) return "";
    path = dir + "/" + path;
  }
  var url = fileUrl(normalizePath(path));
  return validUrl(url, ["file"]) ? url : "";
}

function imageSource(src, dir, remoteImages) {
  src = stripAngles(String(src || "").trim());
  if (!hasImageExtension(src)) return "";
  if (/^https:\/\//i.test(src)) return remoteImages && validUrl(src, ["https"]) ? src : "";
  return localUrl(src, dir);
}

function linkTarget(link, dir) {
  link = String(link || "");
  var task = link.match(/^task:(\d{1,9})$/);
  if (task) return { task: parseInt(task[1], 10) };
  if (validUrl(link, ["http", "https"])) return { url: link };
  // mailto: an address, nothing that could pass for an option or a path.
  if (/^mailto:[^\s\/\\<>"'`-][^\s\/\\<>"'`]*@[^\s\/\\<>"'`]+$/i.test(link) && link.length <= MAX_URL)
    return { url: link };
  var url = localUrl(link, dir);
  return url ? { url: url } : null;
}

function toggleTask(text, line) {
  var lines = String(text).split("\n");
  if (line < 0 || line >= lines.length) return null;
  var m = lines[line].match(TASK_RE);
  if (!m) return null;
  var box = m[2] === " " ? "x" : " ";
  lines[line] = m[1] + "[" + box + "]" + lines[line].slice(m[0].length);
  return lines.join("\n");
}

// Backslashes right before position i in s.
function backslashesBefore(s, i) {
  var n = 0;
  while (i - n - 1 >= 0 && s.charAt(i - n - 1) === "\\") n++;
  return n;
}

function isDangerous(s, i) {
  var c = s.charAt(i);
  return c === "<" || (c === "!" && s.charAt(i + 1) === "[");
}

// Text outside code spans: a backslash before "<" and "![" unless one is there.
function escapePlain(s) {
  var out = "";
  for (var i = 0; i < s.length; i++) {
    if (isDangerous(s, i) && backslashesBefore(s, i) % 2 === 0) out += "\\";
    out += s.charAt(i);
  }
  return out;
}

// A color for an inline style: "#rgb", "#rrggbb" or "#aarrggbb" only.
function cssColor(c) {
  c = String(c || "");
  return /^#(?:[0-9a-f]{3}|[0-9a-f]{6}|[0-9a-f]{8})$/i.test(c) ? c : "";
}

// An "<a>" tag. href holds only URL characters that can't close the attribute
// or start a tag ("\"", "'", "<", ">", "\\" and whitespace never match, "&" is
// written as "&amp;"). Parentheses only in pairs, so the one around a link stays out.
var URL_CHAR = "[^\\s<>\"'\\\\()\\[\\]`]";
var URL_CHARS = "(?:" + URL_CHAR + "|\\(" + URL_CHAR + "*\\))";
function anchor(href, label, color, plain) {
  var style = [];
  if (cssColor(color)) style.push("color:" + cssColor(color));
  if (plain) style.push("text-decoration:none");
  return "<a href=\"" + href.replace(/&/g, "&amp;") + "\"" + (style.length ? " style=\"" + style.join(";") + "\"" : "") + ">"
    + label + "</a>";
}

// "[label](url)", and bare http(s)://, www. and e-mail addresses (md4c would
// link those itself, in the palette's color), as colored "<a>" tags. Runs on
// text escapePlain() already made safe, so a label can't hold a bare "<".
var LINK_RE = new RegExp(
  // "(url)" or "(<url>)", whose "<" escapePlain() already escaped.
  "(\\\\*)\\[([^\\[\\]]*)\\]\\((?:(" + URL_CHARS + "+)|\\\\<(" + URL_CHARS + "+)>)\\)"
  + "|\\b(https?://" + URL_CHARS + "+|www\\." + URL_CHARS + "+)"
  + "|\\b([A-Za-z0-9._%+-]+@[A-Za-z0-9-]+(?:\\.[A-Za-z0-9-]+)+)", "g");
function linkify(s, color) {
  if (!cssColor(color)) return s;
  return s.replace(LINK_RE, function (all, slashes, label, url, angled, bare, mail, at) {
    if (angled !== undefined) url = angled;
    // Inside "[label](url ...)" in a form not matched above: md4c's own link.
    if (url === undefined && /\]\((?:\\<)?$/.test(s.slice(0, at))) return all;
    // After an escaping backslash the tag would show as text: leave it plain.
    if (url === undefined && backslashesBefore(s, at) % 2 === 1) return all;
    if (url !== undefined) {
      // "\\[x](u)" is literal text.
      if (slashes.length % 2 === 1) return all;
      return slashes + anchor(url, label, color, false);
    }
    if (mail !== undefined) return anchor("mailto:" + mail, mail, color, false);
    // Trailing punctuation ends a sentence, not the URL.
    var tail = bare.match(/[.,:;!?*_~]+$/);
    tail = tail ? tail[0] : "";
    var link = bare.slice(0, bare.length - tail.length);
    var href = /^www\./i.test(link) ? "http://" + link : link;
    // The label can't be a URL md4c would link again, or hold emphasis: as entities.
    var label = link.replace(/[:.&_*~]/g, function (c) { return "&#" + c.charCodeAt(0) + ";"; });
    return anchor(href, label, color, false) + tail;
  });
}

// A code span's content: the dangerous characters go outside the span, escaped.
function escapeSpan(content, fence) {
  var out = "";
  var piece = "";
  function flush() {
    if (piece === "") return;
    var pad = /^`|`$/.test(piece) ? " " : "";
    out += fence + pad + piece + pad + fence;
    piece = "";
  }
  for (var i = 0; i < content.length; i++) {
    if (isDangerous(content, i)) {
      flush();
      out += "\\" + content.charAt(i);
    } else {
      piece += content.charAt(i);
    }
  }
  flush();
  return out;
}

// One line of Markdown, made safe. Code spans are found on the line alone: one
// that md4c sees across lines only shows extra backslashes, it can't let a "<" in.
function escapeLine(line, colors) {
  var linkColor = colors ? colors.link : "";
  line = line.replace(INLINE_IMAGE_RE, function (all, alt, src) {
    var label = alt.trim() !== "" ? alt.trim() : "image";
    return "[\u{F02E9} " + label + "](" + src + ")";   // nf-md-image
  });
  var out = "";
  var i = 0;
  var plainStart = 0;
  while (i < line.length) {
    if (line.charAt(i) !== "`") { i++; continue; }
    var j = i;
    while (j < line.length && line.charAt(j) === "`") j++;
    var fence = line.slice(i, j);
    if (backslashesBefore(line, i) % 2 === 1) { i = j; continue; }
    // The closing run: exactly as long as the opening one.
    var k = j;
    var close = -1;
    while (k < line.length) {
      if (line.charAt(k) !== "`") { k++; continue; }
      var e = k;
      while (e < line.length && line.charAt(e) === "`") e++;
      if (e - k === fence.length) { close = k; break; }
      k = e;
    }
    if (close < 0) { i = j; continue; }
    out += linkify(escapePlain(line.slice(plainStart, i)), linkColor) + escapeSpan(line.slice(j, close), fence);
    i = close + fence.length;
    plainStart = i;
  }
  return out + linkify(escapePlain(line.slice(plainStart)), linkColor);
}

function render(text, opts) {
  opts = opts || {};
  var lines = String(text || "").split("\n");
  var segments = [];
  var md = [];
  var code = null;   // { fence, indent, lines }
  // For indented code: four spaces after a blank line, but not inside a list,
  // where that's the item's own text.
  var blank = true;
  var indented = false;
  var inList = false;

  function flushMd() {
    if (md.length > 0 && md.join("").trim() !== "") segments.push({ kind: "md", text: md.join("\n") });
    md = [];
    // The next segment is a document of its own.
    blank = true;
    indented = inList = false;
  }

  for (var n = 0; n < lines.length; n++) {
    var line = lines[n].replace(/\r$/, "");
    if (code) {
      var closing = line.match(/^( {0,3})(`{3,}|~{3,})\s*$/);
      if (closing && closing[2].charAt(0) === code.fence.charAt(0) && closing[2].length >= code.fence.length) {
        segments.push({ kind: "code", text: code.lines.join("\n") });
        code = null;
        continue;
      }
      code.lines.push(line.slice(Math.min(code.indent, line.length - line.replace(/^ +/, "").length)));
      continue;
    }
    var f = line.match(FENCE_RE);
    if (f && !(f[2].charAt(0) === "`" && f[3].indexOf("`") >= 0)) {
      flushMd();
      code = { fence: f[2], indent: f[1].length, lines: [] };
      continue;
    }
    var img = line.match(IMAGE_LINE_RE);
    if (img) {
      var src = stripAngles(img[2]);
      var url = imageSource(src, opts.dir, opts.remoteImages);
      var target = linkTarget(src, opts.dir);
      if (url) {
        flushMd();
        segments.push({ kind: "image", source: url, alt: img[1].trim(), link: target ? target.url || "" : "" });
        continue;
      }
      // Not shown: a link instead, through the inline rewrite below.
    }
    var wasBlank = blank;
    blank = line.trim() === "";
    if (LIST_RE.test(line)) inList = true;
    else if (wasBlank && /^ ?\S/.test(line)) inList = false;
    indented = !blank && !inList && (wasBlank || indented) && /^(?: {4}| {0,3}\t)/.test(line);
    if (indented) {
      md.push(escapeLine(line));
      continue;
    }
    var task = line.match(TASK_RE);
    if (task) {
      var done = task[2] !== " ";
      var colors = opts.colors || {};
      var box = cssColor(done ? colors.boxDone : colors.box)
        ? anchor("task:" + n, done ? BOX_DONE : BOX_OPEN, done ? colors.boxDone : colors.box, true)
        : "[" + (done ? BOX_DONE : BOX_OPEN) + "](task:" + n + ")";
      md.push(task[1] + box + escapeLine(line.slice(task[0].length), opts.colors));
    } else {
      md.push(escapeLine(line, opts.colors));
    }
  }
  // An unclosed fence runs to the end, as in Markdown.
  if (code) segments.push({ kind: "code", text: code.lines.join("\n") });
  flushMd();
  return segments;
}
