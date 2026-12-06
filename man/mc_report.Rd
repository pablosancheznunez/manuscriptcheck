% Generated from the roxygen comments in R/report.R: edit those, not this file.
\name{mc_report}
\alias{mc_report}
\title{Write a report to an HTML file}
\usage{
mc_report(report, file, title = "Manuscript check")
}
\arguments{
\item{report}{An \code{mc_report} from \code{\link[=mc_check]{mc_check()}}.}
\item{file}{Path of the HTML file to write.}
\item{title}{Title of the page.}
}
\value{
The path of the file, invisibly.
}
\description{
Writes a self-contained HTML page with every finding, its evidence, the
checks that did not run and why, and the manuscript's checksum.
}
\examples{
f <- system.file("extdata", "sample_manuscript.txt", package = "manuscriptcheck")
out <- mc_report(mc_check(f), tempfile(fileext = ".html"))
file.exists(out)
}
