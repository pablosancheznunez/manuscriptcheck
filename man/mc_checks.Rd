% Generated from the roxygen comments in R/checks.R: edit those, not this file.
\name{mc_checks}
\alias{mc_checks}
\title{Checks available}
\usage{
mc_checks()
}
\value{
A data frame with the columns \code{id}, \code{title}, \code{package},
  \code{installed}, \code{version}, \code{online} (needs the internet) and
  \code{description}.
}
\description{
Lists the checks that \code{\link[=mc_check]{mc_check()}} can run, the package that carries
out each one and whether that package is installed. A check whose
package is not installed is skipped, and the report says so.
}
\examples{
mc_checks()[, c("id", "package", "installed")]
}
