# Dictionaries

`build-dict.py` makes a dictionary of a language from two files:

| Language | Words and frequencies | Pairs of words |
|---|---|---|
| English | `en_US_wordlist.combined.gz` | `eng_news_2024_300K` |
| Polish | `pl_wordlist.combined.gz` | `pol_news_2024_300K` |

The word lists are those of Android, © The Android Open Source Project, Apache License 2.0, as
distributed by [OpenBoard](https://github.com/openboard-team/openboard/tree/v1.4.5/dictionaries). The
corpora are from the Leipzig Corpora Collection, [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/): D. Goldhahn, T. Eckart, U. Quasthoff (2012):
Building Large Monolingual Dictionaries at the Leipzig Corpora Collection: From 100 to 200 Languages.

For another language in the Latin script, add both of its files to
`layer/recipes-glide/glide-dict/glide-dict_git.bb`, and a package.
