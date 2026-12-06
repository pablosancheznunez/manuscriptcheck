% Generated from the roxygen comments in R/app.R: edit those, not this file.
\name{mc_app}
\alias{mc_app}
\title{Check a manuscript in the browser}
\usage{
mc_app(...)
}
\arguments{
\item{...}{Passed to [shiny::shinyApp()] options, such as \code{port} or
  \code{launch.browser}.}
}
\value{
A 'shiny' app object; printing it (or calling the function at the
  console) starts the app.
}
\description{
Opens a 'shiny' interface: upload a manuscript (or use the sample),
choose the checks, optionally verify the references online, read the
findings and download the HTML report. The interface calls the same
functions as the console (\code{\link[=mc_read]{mc_read()}}, \code{\link[=mc_collect_references]{mc_collect_references()}},
\code{\link[=mc_check]{mc_check()}}, \code{\link[=mc_report]{mc_report()}}), so both give the same results.
}
\examples{
if (interactive() && requireNamespace("shiny", quietly = TRUE)) {
  mc_app()
}
}
