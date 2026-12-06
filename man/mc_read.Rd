% Generated from the roxygen comments in R/read.R: edit those, not this file.
\name{mc_read}
\alias{mc_read}
\title{Read a manuscript}
\usage{
mc_read(path = NULL, text = NULL)
}
\arguments{
\item{path}{Path to the manuscript file.}
\item{text}{Alternatively, the manuscript as a character vector (one
  element per paragraph, or a single string with line breaks).}
}
\value{
An object of class \code{mc_manuscript}: a list with \code{title},
  \code{lines} (the body, one paragraph or heading per element, without the
  reference list), \code{references} (one reference per element), \code{format},
  \code{path} and \code{md5} (a checksum of the file, recorded in the report).
}
\description{
Reads a manuscript into the form that \code{\link[=mc_check]{mc_check()}} works on: its text,
one line per paragraph or heading, with the reference list kept apart.

Plain text (\code{.txt}), Markdown (\code{.md}, \code{.qmd}, \code{.Rmd}), HTML (\code{.html},
\code{.htm}), JATS XML (\code{.xml}, \code{.nxml}) and Word (\code{.docx}) files are read
with base R. PDF files need the 'pdftools' package, and their text
depends on how the PDF was made: two-column layouts, headers and
footnotes can interleave. A source format is always preferable to a PDF.

The reference list is the part after the last heading that reads
"References", "Bibliography", "Works cited", "Literature cited",
"Referencias" or "Bibliografia"; in JATS, the \code{<ref-list>}.
}
\examples{
f <- system.file("extdata", "sample_manuscript.txt", package = "manuscriptcheck")
ms <- mc_read(f)
ms
head(ms$lines)
ms$references
}
