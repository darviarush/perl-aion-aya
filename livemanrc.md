# OPTIONS

Test harness: `prove` or `yath` (`-p`/`--prove` and `-y`/`--yath`).

* [x] harhess: prove

Extra command line options for the harness (`-O`/`--options`).

* [ ] harness-options

Adds version to `requires` by outputting `-D`/`--cpanfile` and `-d`/`--diff-cpanfile`.

* [ ] with-version

Generate tests without `String::Diff`/`Data::Dumper`/`Term::ANSIColor` helpers. Assertions use plain `Test::More` (`is`, `like`, `ok`) without diff diagnostics.

* [ ] without-diff
