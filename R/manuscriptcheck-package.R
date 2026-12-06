#' manuscriptcheck: pre-submission integrity checks for scientific manuscripts
#'
#' Reads one manuscript with [mc_read()], runs a set of descriptive checks
#' on it with [mc_check()] and gathers the findings into a single report,
#' which can be summarised with [mc_summary()], written to a self-contained
#' HTML file with [mc_report()] or explored in a browser with [mc_app()].
#'
#' # Checks and the packages that carry them out
#'
#' Each check is carried out by a specialised package. `manuscriptcheck`
#' does not depend on them: a check whose package is not installed is
#' skipped and the report says so (see [mc_checks()]). The checks are:
#'
#' * `statements` ('disclosures'): data and code availability, funding,
#'   competing interests, author contributions, ethics and AI use
#'   statements, and how each one is worded.
#' * `open_science` ('reproducibility'): sharing of data, code and
#'   materials, and preregistration.
#' * `ai_use` ('AIRes'): declared use of artificial intelligence tools,
#'   their purposes and human oversight. Only declared use is reported; the
#'   check never infers that a text was written by a machine.
#' * `software` ('softcite'): software mentioned in the text and whether
#'   each mention gives what the Software Citation Principles ask for.
#' * `credit` ('contribroles'): author contributions in the CRediT
#'   taxonomy.
#' * `tortured_phrases` ('FoSci'): phrases known from the literature on
#'   paper mills to replace established terms.
#' * `figures` ('altcheck'): alternative text of the figures of HTML, JATS
#'   and Word manuscripts.
#' * `references` ('ghostref'): each reference looked up in Crossref and
#'   OpenAlex. This is the only check that needs the internet, so it runs
#'   in [mc_collect_references()] and its results are passed to
#'   [mc_check()].
#'
#' # Statuses and levels of evidence
#'
#' Every finding has a `status`, with the same identifiers as the shared
#' vocabulary of the 'metascience' ecosystem:
#'
#' * `reported`: the check found something, given with its evidence.
#' * `absent_in_sources`: the check looked and found nothing. This is never
#'   proof that the practice does not exist, only that this manuscript does
#'   not state it in a form the check recognises.
#' * `unverifiable`: the result cannot be established (for example, a
#'   reference with neither title nor DOI). Never read as zero or as no.
#' * `not_applicable`: the check does not apply (for example, alternative
#'   text in a plain-text manuscript).
#'
#' Findings that depart from what is expected carry an `evidence_level`.
#' Every such finding produced here is a `signal`: worth a closer look, with
#' many innocent explanations, and never evidence of misconduct.
#'
#' The report is descriptive. It never adds findings up into a score or a
#' verdict, because a missing statement, an unusual phrase and an unmatched
#' reference mean different things and need different follow-up.
#'
#' @keywords internal
"_PACKAGE"

`%||%` <- function(a, b) if (is.null(a) || length(a) == 0L) b else a

statuses <- c("reported", "absent_in_sources", "unverifiable", "not_applicable")

# Calls a function of an optional package by name, so that none of them
# becomes a dependency of manuscriptcheck.
has_pkg <- function(pkg) requireNamespace(pkg, quietly = TRUE)
fn <- function(pkg, name) getExportedValue(pkg, name)

pkg_version <- function(pkg) {
  if (has_pkg(pkg)) as.character(utils::packageVersion(pkg)) else NA_character_
}

squish <- function(x) trimws(gsub("\\s+", " ", x))

shorten <- function(x, n = 300) {
  x <- squish(x)
  ifelse(!is.na(x) & nchar(x) > n, paste0(substr(x, 1, n - 3), "..."), x)
}

utc_now <- function() format(Sys.time(), "%Y-%m-%dT%H:%M:%SZ", tz = "UTC")
