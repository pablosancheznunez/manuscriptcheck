% Generated from the roxygen comments in R/manuscriptcheck-package.R: edit those, not this file.
\docType{package}
\name{manuscriptcheck-package}
\alias{manuscriptcheck}
\alias{manuscriptcheck-package}
\title{manuscriptcheck: pre-submission integrity checks for scientific manuscripts}
\description{
Reads one manuscript with \code{\link[=mc_read]{mc_read()}}, runs a set of descriptive checks
on it with \code{\link[=mc_check]{mc_check()}} and gathers the findings into a single report,
which can be summarised with \code{\link[=mc_summary]{mc_summary()}}, written to a self-contained
HTML file with \code{\link[=mc_report]{mc_report()}} or explored in a browser with \code{\link[=mc_app]{mc_app()}}.
}
\section{Checks and the packages that carry them out}{
Each check is carried out by a specialised package. \code{manuscriptcheck}
does not depend on them: a check whose package is not installed is
skipped and the report says so (see \code{\link[=mc_checks]{mc_checks()}}). The checks are:

\itemize{
\item \code{statements} ('disclosures'): data and code availability, funding, competing interests, author contributions, ethics and AI use statements, and how each one is worded.
\item \code{open_science} ('reproducibility'): sharing of data, code and materials, and preregistration.
\item \code{ai_use} ('AIRes'): declared use of artificial intelligence tools, their purposes and human oversight. Only declared use is reported; the check never infers that a text was written by a machine.
\item \code{software} ('softcite'): software mentioned in the text and whether each mention gives what the Software Citation Principles ask for.
\item \code{credit} ('contribroles'): author contributions in the CRediT taxonomy.
\item \code{tortured_phrases} ('FoSci'): phrases known from the literature on paper mills to replace established terms.
\item \code{figures} ('altcheck'): alternative text of the figures of HTML, JATS and Word manuscripts.
\item \code{references} ('ghostref'): each reference looked up in Crossref and OpenAlex. This is the only check that needs the internet, so it runs in \code{\link[=mc_collect_references]{mc_collect_references()}} and its results are passed to \code{\link[=mc_check]{mc_check()}}.
}
}
\section{Statuses and levels of evidence}{
Every finding has a \code{status}, with the same identifiers as the shared
vocabulary of the 'metascience' ecosystem:

\itemize{
\item \code{reported}: the check found something, given with its evidence.
\item \code{absent_in_sources}: the check looked and found nothing. This is never proof that the practice does not exist, only that this manuscript does not state it in a form the check recognises.
\item \code{unverifiable}: the result cannot be established (for example, a reference with neither title nor DOI). Never read as zero or as no.
\item \code{not_applicable}: the check does not apply (for example, alternative text in a plain-text manuscript).
}

Findings that depart from what is expected carry an \code{evidence_level}.
Every such finding produced here is a \code{signal}: worth a closer look, with
many innocent explanations, and never evidence of misconduct.

The report is descriptive. It never adds findings up into a score or a
verdict, because a missing statement, an unusual phrase and an unmatched
reference mean different things and need different follow-up.
}
\keyword{internal}
