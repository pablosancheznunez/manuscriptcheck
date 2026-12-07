% Generated from the roxygen comments in R/report.R: edit those, not this file.
\name{mc_check}
\alias{mc_check}
\title{Check a manuscript}
\usage{
mc_check(x, checks = check_table$id, references = NULL, contributors = NULL)
}
\arguments{
\item{x}{An \code{mc_manuscript} from \code{\link[=mc_read]{mc_read()}}, or a path to a manuscript.}
\item{checks}{Identifiers of the checks to run; see \code{\link[=mc_checks]{mc_checks()}}.
  Defaults to all of them.}
\item{references}{Verified references from \code{\link[=mc_collect_references]{mc_collect_references()}},
  needed by the \code{references} check.}
\item{contributors}{Optional 'tenzing' contributors table of the team
  (a path to a CSV file or a data frame). The \code{credit} check then also
  compares the contribution statement with it and reports, for each
  author, the roles that only one of them records. Needs 'contribroles'
  0.1.0 or later with \code{credit_from_tenzing()}.}
}
\value{
An object of class \code{mc_report}: a data frame with one row per
  finding and the columns \code{check}, \code{item} (what the finding is about:
  a statement, a software, an author, a reference), \code{status},
  \code{evidence_level}, \code{finding} and \code{evidence} (the text of the manuscript
  the finding rests on). The attribute \code{"checks"} records, for each
  check, whether it ran, the package and version that carried it out and
  the reason when it did not run; the attribute \code{"manifest"} records the
  manuscript (file name, format, MD5 checksum) and when the report was
  produced.
}
\description{
Runs the checks on one manuscript and gathers their findings into a
single report. Each check is carried out by its own package (see
\code{\link[=mc_checks]{mc_checks()}}); a check whose package is not installed, or that fails,
is skipped and recorded with the reason, so that the report is always
produced. No check needs the internet: reference verification is done
beforehand by \code{\link[=mc_collect_references]{mc_collect_references()}}.

The report is descriptive and has no overall score; see
\link{manuscriptcheck-package} for the meaning of the statuses and of the
level of evidence.
}
\examples{
f <- system.file("extdata", "sample_manuscript.txt", package = "manuscriptcheck")
r <- mc_check(f)
r
attr(r, "checks")[, c("check", "ran", "reason")]
}
