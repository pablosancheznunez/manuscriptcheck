---
title: 'manuscriptcheck: descriptive pre-submission integrity checks for scientific manuscripts in R'
tags:
  - R
  - research integrity
  - metascience
  - open science
  - peer review
  - software citation
authors:
  - name: Pablo Sánchez-Núñez
    orcid: 0000-0001-7845-9506
    affiliation: 1
affiliations:
  - name: Universidad Carlos III de Madrid, Spain
    index: 1
date: 6 December 2026
bibliography: paper.bib
---

# Summary

`manuscriptcheck` is an R package that reads one scientific manuscript
(plain text, Markdown, HTML, JATS XML, Word or PDF) and returns a single
report on the elements that journals, funders and research integrity
officers increasingly expect to find in it: disclosure statements, open
science practices, declared use of artificial intelligence, the citation
of software, author contributions in the CRediT taxonomy [@brand2015],
problematic wording, the alternative text of figures and the existence of
the cited works. Each check is carried out by a specialised package, and
`manuscriptcheck` turns their outputs into one table in which every finding
has a status, the text of the manuscript it rests on and, where it departs
from what is expected, a level of evidence. The report can be printed,
summarised, written to a self-contained HTML file or explored in a 'shiny'
interface.

# Statement of need

Checking a manuscript before submission or during editorial screening
currently means running separate tools, each with its own input format and
output: text-mining tools for data and code sharing statements
[@riedel2020; @serghiou2021], screening tools for methods reporting
[@menke2020], lists of tortured phrases [@cabanac2021], reference checkers
that have become necessary since language models began to produce
plausible but non-existent references [@walters2023], and guidance on
software citation [@smith2016; @howison2016]. The effort of combining them
falls on authors, editors and integrity staff, and results from different
tools are hard to compare because each one reports in its own terms.

Tools that combine several indicators often collapse them into a single
score. This is convenient but misleading: a missing data availability
statement, an unusual phrase and a reference that a catalogue does not
index call for different follow-up, and a score hides the evidence needed
to decide which. Responsible use of research indicators requires that each
one be shown with its evidence and limits [@hicks2015].

`manuscriptcheck` addresses both problems. It gives one entry point and one
report for checks that already exist as separate, independently tested
packages, and it keeps the findings descriptive: there is no overall score
and no verdict.

# Design

The package reads the manuscript once (`mc_read()`), separating the body
from the reference list, and passes it to each check (`mc_check()`). The
checks and the packages that carry them out are:

| Check | Package |
|---|---|
| Disclosure statements (data, code, funding, competing interests, contributions, ethics, AI use) | disclosures |
| Data, code and materials sharing; preregistration | reproducibility |
| Declared use of AI tools, purposes and human oversight | AIRes |
| Software mentions and their citation | softcite |
| Author contributions in the CRediT taxonomy | contribroles |
| Tortured phrases | FoSci |
| Alternative text of figures | altcheck |
| Verification of references in Crossref and OpenAlex [@hendricks2020; @priem2022] | ghostref |

Three design decisions follow from the aim of combining tools without
coupling them.

First, none of these packages is a dependency. Each is called by name only
when it is installed; a missing package, or a check that fails, is
recorded in the report with the reason, and the remaining checks still
run. Users install only the checks they need, and each package can be
released on its own schedule.

Second, all findings share one vocabulary, taken from the `metascience`
ecosystem to which the packages belong. A finding is `reported` (found,
with its evidence), `absent_in_sources` (not found in a form the check
recognises, which is never proof that the practice does not exist),
`unverifiable` (cannot be established) or `not_applicable`. Findings that
depart from what is expected, such as a tortured phrase or a DOI that
belongs to another work, carry the evidence level `signal`: worth a closer
look and not evidence of misconduct. The check on artificial intelligence
reports only what the authors declare and never tries to infer machine
authorship, which current detectors cannot do reliably
[@weberwulff2023].

Third, only one step uses the internet. Reference verification runs in
`mc_collect_references()`, whose result is passed to `mc_check()`; every
other check works offline, so the report can be reproduced from the same
file and recorded package versions. A failure of a web service makes the
affected references `unverifiable` instead of stopping the analysis. Each
report records the manuscript's MD5 checksum, the version of every package
that produced a finding and the time it was made.

# Example

```r
library(manuscriptcheck)
f <- system.file("extdata", "sample_manuscript.txt", package = "manuscriptcheck")
ms <- mc_read(f)
report <- mc_check(ms, references = mc_collect_references(ms))
mc_summary(report)
mc_report(report, "manuscript-check.html")
mc_app()   # the same in the browser
```

On the included (invented) sample, the report lists the data
availability, funding, competing interests, contribution and AI use
statements with their content, notes that no code availability or ethics
statement was found, rates each of the five software mentions against the
software citation principles, lists each author's CRediT roles, flags two
tortured phrases as signals, and finds one of the two references in
Crossref while reporting the other, invented one as not found.

# Validation

The package includes a reproducible validation (`validation/validate.R`)
on a random sample of 100 research articles published in PLOS ONE in 2024,
read from JATS XML. The reference standard is the structured metadata that
the publisher deposits, which the checks do not use as such. Every
article that contained a data availability, funding, competing interests
or contribution statement had it found (93 of 93 for each). Whether an
article was funded agreed with the funders tagged in the metadata in 42 of
45 articles; two of the three disagreements were inconsistencies within
the metadata. The absence of competing interests was classified correctly
in 91 of 93 statements, and all 1109 CRediT roles of 241 authors were read
exactly. No tortured phrase was flagged in any of the 100 articles. Of 100
real references, verified after removing their DOI, 76 were matched to
their record; none of 100 fabricated references (real references given the
title of another one) was. The validation also exposed two ways in which
PLOS's JATS files differ between years, which the reader now handles.

# Limitations

The checks rely on headings and wording. Statements under unusual headings
or inside the acknowledgements may be missed, and text extracted from PDF
files is less reliable than source formats. Reference verification covers
what Crossref and OpenAlex index, so books, grey literature, recent works
and non-English sources are often not found; a quarter of the real
references in the validation were not matched. The validation covers one
journal and one year, whose statements come from submission forms, and the
contribution statements it reads are generated from tagged roles; free
wording in other journals varies more. The report is therefore a screening
aid for people who read the manuscript, not a substitute for them.

# AI usage disclosure

Generative AI (Claude, Anthropic) was used to help write the code, tests
and documentation of the package and a first draft of this paper. The
author reviewed, tested and edited all of it and takes full responsibility
for its content.

# Acknowledgements

The author thanks the maintainers of Crossref and OpenAlex for open
metadata, and the authors of the tortured phrases list for making it
public.

# References
