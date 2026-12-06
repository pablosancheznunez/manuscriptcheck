% Generated from the roxygen comments in R/checks.R: edit those, not this file.
\name{mc_collect_references}
\alias{mc_collect_references}
\title{Verify the reference list online}
\usage{
mc_collect_references(x, mailto = getOption("ghostref.mailto"), ...)
}
\arguments{
\item{x}{An \code{mc_manuscript} from \code{\link[=mc_read]{mc_read()}}, or a path to a manuscript.}
\item{mailto}{Contact e-mail sent to Crossref and OpenAlex, which gives
  faster and more reliable access. Defaults to the option
  \code{ghostref.mailto}.}
\item{...}{Further arguments passed to \code{ghostref::verify_refs()}, such as
  \code{delay} or \code{timeout}.}
}
\value{
A data frame with one row per reference and the columns of
  \code{ghostref::verify_refs()} (among them \code{status} and \code{reasons}), or
  \code{NULL} if the references could not be verified.
}
\description{
Looks each reference of the manuscript up in Crossref and OpenAlex with
the 'ghostref' package. This is the only part of the report that needs
the internet; pass its result to \code{\link[=mc_check]{mc_check()}} as \code{references}.

If a catalogue cannot be reached, the references concerned are returned
as \code{unverifiable}, and if 'ghostref' fails altogether the function gives
a message and returns \code{NULL}; it never stops with an error.
}
\examples{
\donttest{
f <- system.file("extdata", "sample_manuscript.txt", package = "manuscriptcheck")
ch <- mc_checks()
if (ch$installed[ch$id == "references"]) {
  refs <- mc_collect_references(f)
  refs[, c("ref_id", "status")]
}
}
}
