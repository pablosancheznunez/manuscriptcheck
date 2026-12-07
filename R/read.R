#' Read a manuscript
#'
#' Reads a manuscript into the form that [mc_check()] works on: its text,
#' one line per paragraph or heading, with the reference list kept apart.
#'
#' Plain text (`.txt`), Markdown (`.md`, `.qmd`, `.Rmd`), HTML (`.html`,
#' `.htm`), JATS XML (`.xml`, `.nxml`) and Word (`.docx`) files are read
#' with base R. PDF files need the 'pdftools' package, and their text
#' depends on how the PDF was made: two-column layouts, headers and
#' footnotes can interleave. A source format is always preferable to a PDF.
#'
#' The reference list is the part after the last heading that reads
#' "References", "Bibliography", "Works cited", "Literature cited",
#' "Referencias" or "Bibliografia"; in JATS, the `<ref-list>`.
#'
#' @param path Path to the manuscript file.
#' @param text Alternatively, the manuscript as a character vector (one
#'   element per paragraph, or a single string with line breaks).
#' @return An object of class `mc_manuscript`: a list with `title`,
#'   `lines` (the body, one paragraph or heading per element, without the
#'   reference list), `references` (one reference per element), `format`,
#'   `path` and `md5` (a checksum of the file, recorded in the report).
#' @examples
#' f <- system.file("extdata", "sample_manuscript.txt", package = "manuscriptcheck")
#' ms <- mc_read(f)
#' ms
#' head(ms$lines)
#' ms$references
#' @export
mc_read <- function(path = NULL, text = NULL) {
  if (is.null(path) == is.null(text)) stop("Give either `path` or `text`.", call. = FALSE)
  if (!is.null(text)) {
    lines <- unlist(strsplit(as.character(text), "\r?\n"))
    format <- "text"
    md5 <- NA_character_
    path <- NA_character_
    refs <- NULL
    title <- NULL
  } else {
    if (length(path) != 1L || !file.exists(path)) stop("File does not exist: ", path, call. = FALSE)
    ext <- tolower(tools::file_ext(path))
    format <- switch(ext, txt = , text = "text", md = , qmd = , rmd = "markdown", html = , htm = , xhtml = "html",
                     xml = , nxml = "jats", docx = "docx", pdf = "pdf",
                     stop("Unsupported file type: .", ext, call. = FALSE))
    md5 <- unname(tools::md5sum(path))
    refs <- NULL
    title <- NULL
    if (format %in% c("text", "markdown")) {
      lines <- read_text_lines(path)
    } else if (format %in% c("html", "jats")) {
      raw <- paste(read_text_lines(path), collapse = "\n")
      title <- markup_title(raw, format)
      if (format == "jats") refs <- jats_refs(raw)
      lines <- markup_lines(raw, format)
    } else if (format == "docx") {
      lines <- docx_lines(path)
    } else {
      if (!has_pkg("pdftools")) stop("Reading PDF files needs the 'pdftools' package.", call. = FALSE)
      pages <- fn("pdftools", "pdf_text")(path)
      lines <- pdf_lines(pages)
    }
  }
  lines <- squish(gsub("\u00a0", " ", lines, fixed = TRUE))
  if (format == "markdown") lines <- sub("^#+\\s*", "", gsub("\\*\\*|__", "", lines))
  lines <- lines[nzchar(lines)]
  if (length(refs)) {
    # JATS gives the reference list apart; a leftover heading is dropped so
    # that nothing after it is taken for references.
    split <- list(body = lines[!grepl(ref_heading, trimws(lines), ignore.case = TRUE, perl = TRUE)])
  } else {
    split <- split_references(lines)
    refs <- split$references
  }
  structure(list(title = title %||% (lines[1] %||% NA_character_), lines = split$body, references = refs,
                 format = format, path = path, md5 = md5), class = "mc_manuscript")
}

#' @export
print.mc_manuscript <- function(x, ...) {
  cat("<mc_manuscript> ", x$format, if (!is.na(x$path)) paste0(" (", basename(x$path), ")"), "\n", sep = "")
  cat("Title:      ", shorten(x$title, 70), "\n", sep = "")
  cat("Paragraphs: ", length(x$lines), "\n", sep = "")
  cat("References: ", length(x$references), "\n", sep = "")
  invisible(x)
}

read_text_lines <- function(path) {
  x <- readLines(path, warn = FALSE, encoding = "UTF-8")
  if (length(x)) x[1] <- sub("^\ufeff", "", x[1])
  x
}

unescape <- function(x) {
  num <- function(x, pattern, base) {
    m <- gregexpr(pattern, x, perl = TRUE)
    regmatches(x, m) <- lapply(regmatches(x, m), function(e) {
      if (!length(e)) return(e)
      code <- strtoi(gsub("[&#x;]", "", e, ignore.case = TRUE), base)
      vapply(code, function(k) if (is.na(k) || k == 0) "" else intToUtf8(k), "")
    })
    x
  }
  x <- num(x, "&#[xX][0-9a-fA-F]+;", 16L)
  x <- num(x, "&#[0-9]+;", 10L)
  ent <- c("&nbsp;" = " ", "&lt;" = "<", "&gt;" = ">", "&quot;" = "\"", "&apos;" = "'", "&ndash;" = "-",
           "&mdash;" = "-", "&rsquo;" = "'", "&lsquo;" = "'", "&ldquo;" = "\"", "&rdquo;" = "\"",
           "&hellip;" = "...", "&amp;" = "&")
  for (e in names(ent)) x <- gsub(e, ent[[e]], x, fixed = TRUE)
  x
}

strip_tags <- function(x) unescape(gsub("<[^>]+>", " ", x))

markup_title <- function(raw, format) {
  tag <- if (format == "jats") "article-title" else "title"
  m <- regmatches(raw, regexpr(paste0("(?s)<", tag, "[^>]*>.*?</", tag, ">"), raw, perl = TRUE))
  if (!length(m)) return(NULL)
  t <- squish(strip_tags(m))
  if (nzchar(t)) t else NULL
}

jats_refs <- function(raw) {
  m <- regmatches(raw, gregexpr("(?s)<ref[ >].*?</ref>", raw, perl = TRUE))[[1]]
  if (!length(m)) return(NULL)
  # Pull the DOI out of <pub-id> so that it survives as text.
  m <- gsub("(?s)<pub-id[^>]*pub-id-type=\"doi\"[^>]*>(.*?)</pub-id>", " https://doi.org/\\1 ", m, perl = TRUE)
  m <- gsub("(?s)<label>.*?</label>", " ", m, perl = TRUE)
  squish(strip_tags(m))
}

markup_lines <- function(raw, format) {
  x <- gsub("(?is)<(script|style|head|noscript)[^>]*>.*?</\\1>", " ", raw, perl = TRUE)
  x <- gsub("(?s)<!--.*?-->", " ", x, perl = TRUE)
  statements <- character()
  if (format == "jats") {
    # Peer review reports and decision letters published with the article
    # are not part of the manuscript.
    x <- gsub("(?s)<sub-article.*?</sub-article>", " ", x, perl = TRUE)
    x <- gsub("(?s)<ref-list.*?</ref-list>", "\n", x, perl = TRUE)
    front <- regmatches(x, regexpr("(?s)<front>.*?</front>", x, perl = TRUE))
    if (length(front)) {
      statements <- jats_statements(front)
      abstracts <- regmatches(front, gregexpr("(?s)<abstract[^>]*>.*?</abstract>", front, perl = TRUE))[[1]]
      x <- sub("(?s)<front>.*?</front>", paste0("<front>", paste(abstracts, collapse = " "), "</front>"), x,
               perl = TRUE)
    }
  }
  x <- gsub("[\r\n\t]+", " ", x)
  blocks <- paste0("(?i)</?(?:p|h[1-6]|title|li|tr|div|section|sec|caption|fig|table-wrap|br|label|",
                   "abstract|back|ack|fn|notes|blockquote|ul|ol|table|article-title|figure|figcaption)\\b[^>]*>")
  x <- gsub(blocks, "\n", x, perl = TRUE)
  c(strip_tags(unlist(strsplit(x, "\n", fixed = TRUE))), statements)
}

# JATS keeps the data availability, funding, competing interests and
# contribution statements in the metadata of <front>. They are written out
# as sections, as they would appear in a submitted manuscript.
jats_statements <- function(front) {
  first <- function(pattern) {
    m <- regmatches(front, regexpr(pattern, front, perl = TRUE))
    if (length(m)) squish(strip_tags(m)) else NA_character_
  }
  da <- first(paste0("(?s)(?<=<meta-name>Data Availability</meta-name>)\\s*<meta-value>.*?</meta-value>"))
  if (is.na(da)) {
    da <- first("(?s)(?<=<title>Data Availability</title>).*?(?=</notes>)")
  }
  fund <- first("(?s)<funding-statement>.*?</funding-statement>")
  coi <- first("(?s)<fn [^>]*fn-type=\"(?:COI-statement|conflict)\"[^>]*>.*?</fn>")
  if (is.na(coi)) {
    coi <- first("(?si)<fn(?:\\s[^>]*)?>\\s*<p>\\s*(?:<bold>)?\\s*(?:competing interests?|conflicts? of interests?)\\s*:.*?</fn>")
  }
  coi <- sub("^(?:competing interests?|conflicts? of interests?)\\s*:\\s*", "", coi, ignore.case = TRUE, perl = TRUE)
  # Authors: contributors typed as authors, or untyped ones in a group of
  # authors; editors and reviewers are left out.
  authors_only <- gsub("(?s)<contrib-group[^>]*content-type=\"(?:editor|reviewer)[^\"]*\"[^>]*>.*?</contrib-group>",
                       " ", front, perl = TRUE)
  contribs <- regmatches(authors_only, gregexpr("(?s)<contrib(?:\\s[^>]*)?>.*?</contrib>", authors_only,
                                                perl = TRUE))[[1]]
  contribs <- contribs[!grepl("^<contrib[^>]*contrib-type=\"(?!author)", contribs, perl = TRUE)]
  credit <- vapply(contribs, function(cb) {
    roles <- regmatches(cb, gregexpr("(?s)<role[^>]*>.*?</role>", cb, perl = TRUE))[[1]]
    if (!length(roles)) return(NA_character_)
    given <- regmatches(cb, regexpr("(?s)<given-names[^>]*>.*?</given-names>", cb, perl = TRUE))
    sur <- regmatches(cb, regexpr("(?s)<surname[^>]*>.*?</surname>", cb, perl = TRUE))
    name <- squish(strip_tags(paste(given, sur)))
    paste0(name, ": ", paste(squish(strip_tags(roles)), collapse = ", "), ".")
  }, "", USE.NAMES = FALSE)
  credit <- credit[!is.na(credit)]
  out <- character()
  add <- function(heading, text) if (length(text) && !is.na(text[1]) && nzchar(text[1])) out <<- c(out, heading, text)
  add("Data availability", da)
  add("Funding", fund)
  add("Competing interests", coi)
  if (length(credit)) add("Author contributions", paste(credit, collapse = " "))
  out
}

docx_lines <- function(path) {
  dir <- tempfile("mc_docx")
  on.exit(unlink(dir, recursive = TRUE), add = TRUE)
  ok <- tryCatch({
    utils::unzip(path, files = "word/document.xml", exdir = dir)
    TRUE
  }, error = function(e) FALSE, warning = function(w) FALSE)
  f <- file.path(dir, "word", "document.xml")
  if (!ok || !file.exists(f)) stop("Could not read the Word file: ", path, call. = FALSE)
  raw <- paste(readLines(f, warn = FALSE, encoding = "UTF-8"), collapse = "")
  raw <- gsub("<w:tab/>", " ", raw, fixed = TRUE)
  raw <- gsub("</w:p>", "\n", raw, fixed = TRUE)
  strip_tags(unlist(strsplit(raw, "\n", fixed = TRUE)))
}

pdf_lines <- function(pages) {
  x <- unlist(strsplit(paste(pages, collapse = "\n"), "\n"))
  # Join the lines of a paragraph: a line break that follows a lower-case
  # letter or a comma, and precedes a lower-case letter, is inside a sentence.
  out <- character()
  for (l in squish(x)) {
    n <- length(out)
    if (n && nzchar(l) && nzchar(out[n]) && grepl("[a-z,;-]$", out[n]) && grepl("^[a-z(]", l)) {
      out[n] <- paste(sub("-$", "", out[n]), l)
    } else {
      out <- c(out, l)
    }
  }
  out
}

ref_heading <- paste0("^(?:\\d+(?:\\.\\d+)*\\.?\\s*)?(?:references?(?: cited)?|bibliography|works cited|",
                      "literature cited|reference list|referencias(?: bibliogr\\x{e1}ficas)?|",
                      "bibliograf(?:i|\\x{ed})a)\\s*:?$")

split_references <- function(lines) {
  h <- which(grepl(ref_heading, trimws(lines), ignore.case = TRUE, perl = TRUE))
  if (!length(h)) return(list(body = lines, references = character()))
  h <- max(h)
  refs <- lines[seq_len(length(lines) - h) + h]
  # Stop at a following section that is not a reference (appendix, tables).
  stop_at <- which(grepl("^(?:appendix|supplementary|tables?|figures?|figure legends)\\b", refs,
                         ignore.case = TRUE) & nchar(refs) < 60)
  if (length(stop_at)) refs <- refs[seq_len(stop_at[1] - 1L)]
  list(body = lines[seq_len(h - 1L)], references = refs)
}

# A heading: a short line that does not end as a sentence.
is_heading <- function(x) {
  nchar(x) <= 80 & !grepl("[.;,?!]$", x) & grepl("^[[:upper:][:digit:]]", x) &
    lengths(strsplit(x, "\\s+")) <= 10
}

normalise_heading <- function(x) {
  trimws(sub("^(?:\\d+(?:\\.\\d+)*\\.?|[IVX]+\\.)\\s+", "", gsub("[*_#:]+", "", x), perl = TRUE))
}

# Text of the section whose heading matches `pattern`: the paragraphs that
# follow it up to the next heading. Statements written as "Heading: text" on
# one line are also found.
find_section <- function(lines, pattern, max_paragraphs = 5L) {
  clean <- normalise_heading(lines)
  hit <- which(is_heading(lines) & grepl(paste0("^(?:", pattern, ")$"), clean, ignore.case = TRUE, perl = TRUE))
  if (length(hit)) {
    i <- hit[1]
    after <- lines[seq_len(min(max_paragraphs, length(lines) - i)) + i]
    end <- which(is_heading(after))
    if (length(end)) after <- after[seq_len(end[1] - 1L)]
    if (length(after)) return(paste(after, collapse = " "))
  }
  plain <- trimws(gsub("[*_#]+", "", lines))
  inline <- grep(paste0("^(?:", pattern, ")\\s*[:.]\\s+\\S"), plain, ignore.case = TRUE, perl = TRUE)
  if (length(inline)) {
    return(sub(paste0("^(?:", pattern, ")\\s*[:.]\\s+"), "", plain[inline[1]], ignore.case = TRUE, perl = TRUE))
  }
  NA_character_
}
