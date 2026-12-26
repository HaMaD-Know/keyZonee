#!/usr/bin/env python3
"""Builds KeyZonee's offline language and emoji resources.

Usage: python3 Scripts/build_data.py [--cache DIR]

The generated files are committed under KeyboardExtension/Resources, so neither the
Xcode build nor GitHub Actions needs the network. Re-run this only to update the data.

Sources (see THIRD_PARTY_NOTICES.md):
  * Unicode emoji-test.txt and CLDR English annotations  (Unicode License v3)
  * gemoji short codes and tags                           (MIT)
  * SymSpell unigram and bigram frequency lists           (MIT)
"""
import argparse
import io
import json
import math
import re
import struct
import tarfile
import urllib.request
import zipfile
from collections import OrderedDict, defaultdict
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
DATA = ROOT / "Scripts" / "data"
OUT = ROOT / "KeyboardExtension" / "Resources"

EMOJI_VERSION = "18.0"
CLDR_VERSION = "49.1.0"
GEMOJI_VERSION = "8.1.0"
SYMSPELL_VERSION = "6.10.2"

NPM = "https://registry.npmjs.org/{name}/-/{name}-{version}.tgz"


def fetch(url, cache):
    target = cache / re.sub(r"[^A-Za-z0-9._-]+", "_", url)
    if not target.exists():
        print("downloading", url)
        with urllib.request.urlopen(url) as response:
            target.write_bytes(response.read())
    return target.read_bytes()


def npm_file(name, version, member, cache):
    blob = fetch(NPM.format(name=name, version=version), cache)
    with tarfile.open(fileobj=io.BytesIO(blob)) as archive:
        return archive.extractfile(member).read().decode("utf-8")


def symspell_file(member, cache):
    meta = json.loads(fetch(f"https://pypi.org/pypi/symspellpy/{SYMSPELL_VERSION}/json", cache))
    wheel = next(u["url"] for u in meta["urls"] if u["packagetype"] == "bdist_wheel")
    with zipfile.ZipFile(io.BytesIO(fetch(wheel, cache))) as archive:
        return archive.read(f"symspellpy/{member}").decode("utf-8-sig")


def data_lines(name):
    for line in (DATA / name).read_text("utf-8").splitlines():
        if line.strip() and not line.startswith("#"):
            yield line


# --------------------------------------------------------------------------- emoji

CATEGORY = {
    "Smileys & Emotion": "smileys",
    "People & Body": "people",
    "Animals & Nature": "animals",
    "Food & Drink": "food",
    "Travel & Places": "travel",
    "Activities": "activities",
    "Objects": "objects",
    "Symbols": "symbols",
    "Flags": "flags",
}
TONES = {chr(c) for c in range(0x1F3FB, 0x1F400)}
VS16 = "\ufe0f"


def strip(emoji):
    """Key that ignores skin tones and variation selectors."""
    return "".join(c for c in emoji if c not in TONES and c != VS16)


# Unicode writes these toned sequences with different code points from the untoned emoji
# (person + joiner + person instead of one couple character), so map them back by hand.
TONED_BASE = {
    "\U0001F9D1\u200d\U0001F91D\u200d\U0001F9D1": "\U0001F9D1\u200d\U0001F91D\u200d\U0001F9D1",
    "\U0001F469\u200d\U0001F91D\u200d\U0001F469": "\U0001F46D",
    "\U0001F469\u200d\U0001F91D\u200d\U0001F468": "\U0001F46B",
    "\U0001F468\u200d\U0001F91D\u200d\U0001F468": "\U0001F46C",
    "\U0001F9D1\u200d\u2764\u200d\U0001F48B\u200d\U0001F9D1": "\U0001F48F",
    "\U0001F9D1\u200d\u2764\u200d\U0001F9D1": "\U0001F491",
    "\U0001FAF1\u200d\U0001FAF2": "\U0001F91D",
    "\U0001F468\u200d\U0001F430\u200d\U0001F468": "\U0001F46F\u200d\u2642",
    "\U0001F469\u200d\U0001F430\u200d\U0001F469": "\U0001F46F\u200d\u2640",
    "\U0001F9D1\u200d\U0001F430\u200d\U0001F9D1": "\U0001F46F",
    "\U0001F468\u200d\U0001FAEF\u200d\U0001F468": "\U0001F93C\u200d\u2642",
    "\U0001F469\u200d\U0001FAEF\u200d\U0001F469": "\U0001F93C\u200d\u2640",
    "\U0001F9D1\u200d\U0001FAEF\u200d\U0001F9D1": "\U0001F93C",
}


def tokens(text):
    text = text.lower().replace("’", "'").replace("'", "")
    return [t for t in re.split(r"[^0-9a-zà-öø-ÿ]+", text) if t]


def build_emoji(cache):
    source = fetch(f"https://www.unicode.org/Public/{EMOJI_VERSION}.0/emoji/emoji-test.txt", cache).decode("utf-8")
    assert f"# Version: {EMOJI_VERSION}" in source
    categories, by_key, orphans = OrderedDict((c, []) for c in CATEGORY.values()), {}, []
    category, total = None, 0
    pattern = re.compile(r"^([0-9A-F ]+?)\s*; fully-qualified\s*# \S+ E(\d+\.\d+) (.+)$")
    toned_rows = []
    for line in source.splitlines():
        if line.startswith("# group:"):
            category = CATEGORY.get(line.split(":", 1)[1].strip())
            continue
        match = pattern.match(line)
        if not match:
            continue
        total += 1
        emoji = "".join(chr(int(c, 16)) for c in match.group(1).split())
        version, name = match.group(2), match.group(3)
        if any(c in TONES for c in emoji):
            toned_rows.append((emoji, version, name))
            continue
        item = {"emoji": emoji, "name": name, "version": version, "variants": []}
        categories[category].append(item)
        by_key[strip(emoji)] = item
    for emoji, version, name in toned_rows:
        key = strip(emoji)
        base = by_key.get(TONED_BASE.get(key, key).replace(VS16, "")) or by_key.get(key)
        if base is None:
            orphans.append((emoji, name))
            continue
        base["variants"].append((emoji, version))
    assert not orphans, f"toned sequences without a base emoji: {orphans[:10]}"

    written = 0
    for name, items in categories.items():
        rows = []
        for item in items:
            # Variants carry their own version only when it differs from the base emoji.
            variants = " ".join(
                e if v == item["version"] else f"{e}|{v}" for e, v in item["variants"])
            rows.append("\t".join([item["emoji"], item["version"], item["name"], variants]))
            written += 1 + len(item["variants"])
        (OUT / f"emoji_{name}.tsv").write_text("\n".join(rows) + "\n", "utf-8")
    assert written == total, (written, total)

    # Search index: token -> [(emoji index, weight)], sorted so the app can binary search it.
    annotations = json.loads(npm_file(
        "cldr-annotations-full", CLDR_VERSION, "package/annotations/en/annotations.json", cache))
    derived = json.loads(npm_file(
        "cldr-annotations-derived-full", CLDR_VERSION, "package/annotationsDerived/en/annotations.json", cache))
    cldr = {}
    for table in (annotations["annotations"]["annotations"], derived["annotationsDerived"]["annotations"]):
        for emoji, entry in table.items():
            cldr.setdefault(emoji.replace(VS16, ""), entry)
    gemoji_source = npm_file("gemoji", GEMOJI_VERSION, "package/index.js", cache)
    gemoji = {}
    entry_pattern = re.compile(
        r"emoji: '([^']+)',\s*names: \[([^\]]*)\],\s*tags: \[([^\]]*)\]", re.S)
    for emoji, names, tags in entry_pattern.findall(gemoji_source):
        unquote = lambda s: re.findall(r"'((?:[^'\\]|\\.)*)'", s)
        gemoji[emoji.replace(VS16, "")] = (unquote(names), unquote(tags))
    assert len(gemoji) > 1500, len(gemoji)

    index, flat = defaultdict(dict), []
    stop = {"with", "and", "of", "the", "a", "in", "on", "s"}
    for category, items in categories.items():
        for item in items:
            number = len(flat)
            flat.append((item["emoji"], category))
            key = item["emoji"].replace(VS16, "")
            entry = cldr.get(key, {})
            names, tags = gemoji.get(key, ([], []))
            weights = {}

            def add(words, weight):
                for word in words:
                    if word not in stop:
                        weights[word] = max(weights.get(word, 0), weight)

            for keyword in entry.get("default", []):
                add(tokens(keyword), 2)
            for tag in tags:
                add(tokens(tag), 3)
            name_tokens = tokens(item["name"])
            add(name_tokens, 4)
            add([t for tts in entry.get("tts", []) for t in tokens(tts)], 4)
            for alias in names:
                parts = tokens(alias)
                add(parts, 9 if len(parts) == 1 else 3)
                # "thumbs_up" is also findable as "thumbsup".
                if len(parts) > 1:
                    add(["".join(parts)], 3)
            if len(name_tokens) == 1:
                add(name_tokens, 9)
            for token, weight in weights.items():
                index[token][number] = weight
    lines = [str(len(flat))]
    lines += [f"{emoji}\t{category}" for emoji, category in flat]
    for token in sorted(index):
        postings = sorted(index[token].items(), key=lambda p: (-p[1], p[0]))
        lines.append(token + "\t" + " ".join(f"{n}:{w}" for n, w in postings))
    (OUT / "emoji_search.tsv").write_text("\n".join(lines) + "\n", "utf-8")
    (OUT / "emoji_meta.json").write_text(json.dumps({
        "emojiVersion": EMOJI_VERSION,
        "cldrVersion": CLDR_VERSION,
        "sequenceCount": total,
        "categories": {name: len(items) for name, items in categories.items()},
    }, indent=2) + "\n", "utf-8")
    print(f"emoji: {len(flat)} base, {total} sequences, {len(index)} search tokens")


# ------------------------------------------------------------------------ language

TERMINAL, CAPITALIZE, NEVER_SUGGEST, LAST_SIBLING = 1, 2, 4, 8


class Node:
    __slots__ = ("children", "frequency", "flags", "best", "index")

    def __init__(self):
        self.children, self.frequency, self.flags, self.best, self.index = {}, 0, 0, 0, 0


def build_language(cache):
    words = {}
    for line in symspell_file("frequency_dictionary_en_82_765.txt", cache).splitlines():
        parts = line.split()
        if len(parts) == 2 and re.fullmatch(r"[a-z']{1,24}", parts[0]):
            words[parts[0]] = int(parts[1])
    # A corpus of scanned books contains stray single letters; only two are words.
    for letter in "bcdefghjklmnopqrstuvwxyz":
        words.pop(letter, None)
    for name in ("contractions.tsv", "extra_words.tsv"):
        for line in data_lines(name):
            word, count = line.split("\t")
            words[word] = int(count)
    capitalized = {w for line in data_lines("capitalized_words.txt") for w in line.split()}
    capitalized |= {w for w in words if re.match(r"i'(m|ve|ll|d)$", w)}
    for word in capitalized:
        words.setdefault(word, 5_000_000)
    section = None
    for line in data_lines("known_words.txt"):
        if line.startswith("["):
            section = line.strip()
            continue
        for word in line.split():
            words.setdefault(word, 400_000)
            if section == "[capitalized]":
                capitalized.add(word)

    never = [w for line in data_lines("never_suggest.txt") for w in line.split()]
    never_exact = {w for w in never if not w.endswith("*")}
    never_prefix = tuple(w[:-1] for w in never if w.endswith("*"))

    def blocked(word):
        return word in never_exact or word.startswith(never_prefix)

    low, high = math.log(min(words.values())), math.log(max(words.values()))
    quantize = lambda count: max(1, round(255 * (math.log(count) - low) / (high - low)))

    root = Node()
    for word, count in words.items():
        node = root
        for character in word:
            node = node.children.setdefault(character, Node())
        node.frequency = quantize(count)
        node.flags = (TERMINAL | (CAPITALIZE if word in capitalized else 0)
                      | (NEVER_SUGGEST if blocked(word) else 0))

    def score(node):
        own = node.frequency if not node.flags & NEVER_SUGGEST else 0
        node.best = max([own] + [score(child) for child in node.children.values()])
        return node.best

    score(root)

    # Breadth-first order keeps every sibling group contiguous, most frequent first.
    order, queue, records = [("", root, True)], [root], []
    for node in queue:
        siblings = sorted(node.children.items(), key=lambda kv: (-kv[1].best, kv[0]))
        for position, (character, child) in enumerate(siblings):
            child.index = len(order)
            order.append((character, child, position == len(siblings) - 1))
            queue.append(child)
    for character, node, last in order:
        first = min((c.index for c in node.children.values()), default=0)
        records.append(struct.pack(
            "<BBBBI", ord(character) if character else 0,
            node.flags | (LAST_SIBLING if last else 0), node.frequency, node.best, first))
    (OUT / "lexicon_en.bin").write_bytes(
        b"KZL1" + struct.pack("<II", len(order), len(words)) + b"".join(records))

    def terminal(word):
        node = root
        for character in word:
            node = node.children.get(character)
            if node is None:
                return None
        return node if node.flags & TERMINAL else None

    # Next-word table: previous word's trie index -> up to six likely successors.
    bigrams = defaultdict(list)
    for line in symspell_file("frequency_bigramdictionary_en_243_342.txt", cache).splitlines():
        parts = line.split()
        if len(parts) != 3:
            continue
        first, second, count = parts[0], parts[1], int(parts[2])
        if terminal(first) and terminal(second) and not blocked(first) and not blocked(second):
            bigrams[first].append((count, second))
    vocabulary, successor_ids, entries, successors = [], {}, [], []
    for first in sorted(bigrams, key=lambda w: terminal(w).index):
        ranked = [w for _, w in sorted(bigrams[first], key=lambda p: (-p[0], p[1]))[:6]]
        entries.append((terminal(first).index, len(successors), len(ranked)))
        for word in ranked:
            if word not in successor_ids:
                successor_ids[word] = len(vocabulary)
                vocabulary.append(word)
            successors.append(successor_ids[word])
    assert len(vocabulary) < 65536
    display = lambda w: w[0].upper() + w[1:] if w in capitalized else w
    blob = bytearray(b"KZB1" + struct.pack("<III", len(entries), len(successors), len(vocabulary)))
    for node_index, start, count in entries:
        blob += struct.pack("<II", node_index, start << 3 | count)
    for identifier in successors:
        blob += struct.pack("<H", identifier)
    offset, strings = 0, bytearray()
    if len(blob) % 4:
        blob += b"\0" * (4 - len(blob) % 4)
    for word in vocabulary:
        blob += struct.pack("<I", offset)
        encoded = display(word).encode()
        strings += encoded
        offset += len(encoded)
    blob += struct.pack("<I", offset) + strings
    (OUT / "nextword_en.bin").write_bytes(blob)
    print(f"lexicon: {len(words)} words, {len(order)} nodes; next word: {len(entries)} contexts, "
          f"{len(successors)} successors, {len(vocabulary)} distinct")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--cache", type=Path, default=ROOT / ".data-cache")
    arguments = parser.parse_args()
    arguments.cache.mkdir(parents=True, exist_ok=True)
    OUT.mkdir(parents=True, exist_ok=True)
    build_emoji(arguments.cache)
    build_language(arguments.cache)
