# Validation results

Produced by `validation/validate.R` on 2026-12-07 with manuscriptcheck 0.1.0.

Corpus: 100 research articles published in PLOS ONE in 2024 (random sample, seed 2026; identifiers in `validation/corpus.csv`), read from JATS XML.

## Statements recovered

Share of the articles that contain each statement (in the metadata or as a section) in which the check found it.

| Statement | Found |
|---|---|
| Data availability | 93/93 (100%) |
| Funding | 93/93 (100%) |
| Competing interests | 93/93 (100%) |
| Author contributions | 93/93 (100%) |

Funding is compared on the 45 articles whose funders are tagged in the metadata; competing interests on the 93 articles whose statement was found.

## Classification against structured metadata

| Item | Reference standard | Agreement | Sensitivity | Specificity |
|---|---|---|---|---|
| Funded | award group with a funder | 42/45 (93%) | 14/16 (88%) | 28/29 (97%) |
| No competing interests | PLOS standard sentence or reading | 91/93 (98%) | 88/90 (98%) | 3/3 (100%) |

## CRediT roles

Authors with tagged roles: 241. Authors whose roles were all read exactly: 241/241 (100%).
Roles: precision 1109/1109 (100%), recall 1109/1109 (100%).

## Tortured phrases

Findings in published, peer-reviewed articles (all counted as false positives): 0 in 0 of 100 articles.

## Reference verification

100 references with a DOI, verified without it, and the same references with the title of another one.

* Real references verified: 76/100 (76%). All statuses: discrepant: 7; not_found: 17; verified: 76.
* Fabricated references verified (false verifications): 0/100 (0%). All statuses: discrepant: 70; not_found: 30.

## Limits of this validation

* One journal and one year. PLOS ONE requires the statements and places them in the metadata; manuscripts from other publishers, and statements written by authors without a form, vary more.
* The contribution statement is written out by the reader from the CRediT tags, so the CRediT result measures the reading of a clean statement, not of the free wording that authors use.
* The reference standard for competing interests is PLOS's standard sentence or, for other wordings, the developer's reading (`validation/coi_labels.csv`); declared interests are not split into kinds and there are few of them.
* CRediT roles are compared only on articles whose roles carry CRediT identifiers; newer PLOS files list roles without them.
* The fabricated references keep real authors, journals and years; wholly invented references are easier to spot.
