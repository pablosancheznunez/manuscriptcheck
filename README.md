# manuscriptcheck

Pre-submission integrity checks for one scientific manuscript, in one report.

Authors, editors and research integrity officers who want to check a
manuscript before submission or review today run a separate tool for each
question: are the disclosure statements there, is the software cited, are
the references real, is the use of AI declared? `manuscriptcheck` reads the
manuscript once and runs all of these checks, each one carried out by a
specialised package, and returns a single report with the evidence behind
every finding.

| Check | What it looks at | Carried out by |
|---|---|---|
| `statements` | Data and code availability, funding, competing interests, author contributions, ethics and AI use statements | [disclosures](https://github.com/pablosancheznunez/disclosures) |
| `open_science` | Data, code and materials shared; preregistration | [reproducibility](https://github.com/pablosancheznunez/reproducibility) |
| `ai_use` | AI tools and purposes declared; human oversight | [AIRes](https://github.com/pablosancheznunez/AIRes) |
| `software` | Software named, with version, identifier, creator and reference | [softcite](https://github.com/pablosancheznunez/softcite) |
| `credit` | Author roles in the CRediT taxonomy | [contribroles](https://github.com/pablosancheznunez/contribroles) |
| `tortured_phrases` | Phrases that replace established terms in paper-mill texts | [FoSci](https://github.com/pablosancheznunez/FoSci) |
| `figures` | Alternative text of images (HTML, JATS, Word) | [altcheck](https://github.com/pablosancheznunez/altcheck) |
| `references` | Each reference looked up in Crossref and OpenAlex | [ghostref](https://github.com/pablosancheznunez/ghostref) |

None of these packages is a dependency: a check whose package is not
installed is skipped, and the report says so and why.

## Installation

```r
# install.packages("remotes")
remotes::install_github("pablosancheznunez/manuscriptcheck")

# The packages that carry out the checks (install the ones you need):
remotes::install_github(paste0("pablosancheznunez/", c("disclosures", "reproducibility", "AIRes", "softcite",
                                                       "contribroles", "FoSci", "altcheck", "ghostref")))
```

## Use

```r
library(manuscriptcheck)

mc_checks()                                  # which checks can run here

ms <- mc_read("manuscript.docx")             # .txt, .md, .html, .xml (JATS), .docx, .pdf
refs <- mc_collect_references(ms, mailto = "you@example.org")   # the only step online
report <- mc_check(ms, references = refs)

report                                        # findings, check by check
mc_summary(report)                            # counts by status
mc_report(report, "manuscript-check.html")    # self-contained HTML report

mc_app()                                      # the same in the browser (needs shiny)
```

If the team records contributions in a
[tenzing](https://github.com/marton-balazs-kovacs/tenzing) contributors
table, the `credit` check also compares the manuscript's statement with it
and lists, for each author, the roles that only one of them records:

```r
mc_check(ms, contributors = "contributors.csv")
```

A sample manuscript (invented) is included:

```r
mc_check(system.file("extdata", "sample_manuscript.txt", package = "manuscriptcheck"))
```

## Reading the report

Every finding has a **status** and the **evidence** it rests on (the
sentence or statement of the manuscript):

* `reported`: the check found the item.
* `absent_in_sources`: the check did not find it in a form it recognises.
  This is never proof that the practice does not exist.
* `unverifiable`: the result cannot be established (for example a
  reference with neither title nor DOI, or a catalogue that did not
  answer).
* `not_applicable`: the check does not apply (alternative text in a plain
  text file).

Findings that depart from what is expected (a tortured phrase, a
reference whose DOI belongs to another work) are marked as a **signal**:
worth a closer look, with many innocent explanations, and never evidence of
misconduct. The report never adds findings up into a score, because a
missing statement, an unusual phrase and an unmatched reference mean
different things and call for different follow-up.

The AI check reports only what the authors declare. It does not try to
detect machine-written text, which current detectors cannot do reliably.

## Limits

* Statements are found by their headings and wording; unusual headings or
  statements placed in the acknowledgements may be missed.
* PDF text depends on how the PDF was made; a source format (Word, JATS,
  HTML, Markdown) gives better results.
* Reference verification covers what Crossref and OpenAlex index. Books,
  grey literature, very recent works and non-English sources are often
  missing, so a reference that is not found needs checking by hand.

## Validation

`validation/validate.R` runs the checks on 100 research articles published
in PLOS ONE in 2024 (random sample, JATS XML from Europe PMC) and compares
them with the structured metadata that the publisher deposits. Full
results are in `validation/results.md`.

| Item | Result |
|---|---|
| Data availability, funding, competing interests and contribution statements found | 93/93 articles each (100%) |
| Funded or not, against the funders tagged in the metadata | 42/45 agree (93%); of the 3 disagreements, 2 are inconsistencies in the metadata itself |
| No competing interests declared | 91/93 agree (98%); 2 short statements ("None reported") classed as unclear |
| CRediT roles of each author | 1109/1109 roles of 241 authors read exactly |
| Tortured phrases in published articles (false positives) | 0 in 100 articles |
| Real references verified (DOI removed) | 76/100; the other 24 were `discrepant` (7) or `not_found` (17), which is why a reference that is not found needs checking by hand |
| Fabricated references (real reference with another title) verified | 0/100 |

The validation covers one journal and one year, in which the statements
come from submission forms; free-form statements in other journals vary
more. See the limits in `validation/results.md`.

## Status

Maturity: **implemented**. The checks are implemented, tested and
validated as described above; the report is a screening aid for people who
read the manuscript, not a substitute for them. `manuscriptcheck` belongs to the
[metascience](https://github.com/pablosancheznunez/metascience) ecosystem
and follows its standards (shared statuses and levels of evidence, network
access only in `*_collect` functions, no hard dependency on packages that
are not on CRAN). It will be added to the metascience catalogue and
interface at metascience's next release.

## Citation

See `CITATION.cff`. A software paper is in preparation (`paper/`).

## Licence

MIT
