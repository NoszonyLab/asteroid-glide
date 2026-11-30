#!/usr/bin/env python3
"""build-dict.py <AOSP word list .combined.gz> <Leipzig corpus .tar.gz> <output .gld>

Makes a dictionary: the words and their frequencies come from the word list,
the pairs of words that follow each other from the corpus. The format is the
one of glissando, see third_party/glissando/glissando-lang/src/dict.rs; what is
taken and how it is weighted follows its tools/build-dicts.py.
"""
import gzip
import math
import struct
import sys
import tarfile
from collections import defaultdict

SUCCESSORS = 16
MIN_COUNT = 40


def is_word(word):
    return (any(c.isalpha() for c in word) and not any(c.isdigit() for c in word)
            and len(word) <= 40 and " " not in word)


def read_words(path):
    words = {}
    with gzip.open(path, "rt", encoding="utf-8") as lines:
        for line in lines:
            line = line.strip()
            if not line.startswith("word="):
                continue
            fields = dict(part.split("=", 1) for part in line.split(",") if "=" in part)
            if fields.get("not_a_word") == "true" or fields.get("possibly_offensive") == "true":
                continue
            frequency = int(fields.get("f", "0"))
            if frequency > 0:
                words[fields["word"]] = max(words.get(fields["word"], 0), frequency)
    return words


def read_corpus(path):
    words, pairs = {}, []
    with tarfile.open(path) as archive:
        for member in archive.getmembers():
            if member.name.endswith("-words.txt"):
                for line in archive.extractfile(member).read().decode("utf-8").splitlines():
                    parts = line.split("\t")
                    if len(parts) >= 3:
                        words[int(parts[0])] = (parts[1], int(parts[2]))
            elif member.name.endswith("-co_n.txt"):
                for line in archive.extractfile(member).read().decode("utf-8").splitlines():
                    parts = line.split("\t")
                    if len(parts) >= 3:
                        pairs.append((int(parts[0]), int(parts[1]), int(parts[2])))
    return words, pairs


def add_frequent(words, corpus):
    """Words the list is too old for."""
    total = sum(count for _, count in corpus.values()) or 1
    lower = {word.lower() for word in words}
    for word, count in corpus.values():
        if count < MIN_COUNT or not is_word(word) or word in words:
            continue
        if word[0].isupper() and word.lower() in lower:
            continue  # only the capital of a sentence
        words[word] = int(max(1, min(200, 255 + 16 * math.log10(count / total) + 40)))


def successors(words, corpus, pairs):
    def form(word):
        if word in words:
            return word
        return word.lower() if word.lower() in words else None

    found = defaultdict(list)
    for first, second, count in pairs:
        if count < 3 or first not in corpus or second not in corpus:
            continue
        a, b = form(corpus[first][0]), form(corpus[second][0])
        if a and b and is_word(a) and is_word(b):
            found[a.lower()].append((b, count))
    for first, followers in found.items():
        total = sum(count for _, count in followers)
        followers.sort(key=lambda follower: -follower[1])
        seen = set()
        for second, count in followers[:SUCCESSORS]:
            if second not in seen:
                seen.add(second)
                yield first, second, int(max(1, min(255, 255 + 48 * math.log10(count / total))))


class Node:
    __slots__ = ("char", "frequency", "children", "best", "id", "parent")

    def __init__(self, char):
        self.char, self.frequency, self.children = char, 0, {}
        self.best = self.id = self.parent = 0


def build(words, pairs):
    root = Node("\0")
    for word, frequency in words.items():
        node = root
        for char in word:
            node = node.children.setdefault(char, Node(char))
        node.frequency = max(node.frequency, frequency)
    # Breadth first, so that the children of a node are next to each other.
    nodes = [root]
    for node in nodes:
        for child in (node.children[char] for char in sorted(node.children)):
            child.id, child.parent = len(nodes), node.id
            nodes.append(child)
    for node in reversed(nodes):
        node.best = max([node.frequency, *(child.best for child in node.children.values())])

    def find(word):
        node = root
        for char in word:
            node = node.children.get(char)
            if node is None:
                return None
        return node.id if node.frequency else None

    links = {}
    for first, second, frequency in pairs:
        a, b = find(first), find(second)
        if a is not None and b is not None:
            links[a, b] = max(links.get((a, b), 0), frequency)
    links = sorted((a, -frequency, b) for (a, b), frequency in links.items())

    out = [b"GLDICT01", struct.pack("<4I", len(nodes), len(links), len(words), 0)]
    for node in nodes:
        first = min((child.id for child in node.children.values()), default=0)
        out.append(struct.pack("<3IHBB", ord(node.char), first, node.parent,
                               len(node.children), node.frequency, node.best))
    for a, frequency, b in links:
        out.append(struct.pack("<2IB3x", a, b, -frequency))
    return b"".join(out)


def main():
    if len(sys.argv) != 4:
        sys.exit(__doc__)
    words = read_words(sys.argv[1])
    corpus, pairs = read_corpus(sys.argv[2])
    add_frequent(words, corpus)
    data = build(words, successors(words, corpus, pairs))
    with open(sys.argv[3], "wb") as output:
        output.write(data)
    print(f"{sys.argv[3]}: {len(words)} words, {len(data)} bytes")


if __name__ == "__main__":
    main()
