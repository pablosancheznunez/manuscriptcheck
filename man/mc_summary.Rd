% Generated from the roxygen comments in R/report.R: edit those, not this file.
\name{mc_summary}
\alias{mc_summary}
\title{Summarise a report}
\usage{
mc_summary(report)
}
\arguments{
\item{report}{An \code{mc_report} from \code{\link[=mc_check]{mc_check()}}.}
}
\value{
A data frame with one row per check that ran and one column per
  status, plus \code{signals} (findings with an evidence level).
}
\description{
Counts the findings of each check by status. The counts describe the
report; they are not a score and should not be added across checks.
}
\examples{
f <- system.file("extdata", "sample_manuscript.txt", package = "manuscriptcheck")
mc_summary(mc_check(f))
}
