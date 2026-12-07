#' Check a manuscript
#'
#' Runs the checks on one manuscript and gathers their findings into a
#' single report. Each check is carried out by its own package (see
#' [mc_checks()]); a check whose package is not installed, or that fails,
#' is skipped and recorded with the reason, so that the report is always
#' produced. No check needs the internet: reference verification is done
#' beforehand by [mc_collect_references()].
#'
#' The report is descriptive and has no overall score; see
#' [manuscriptcheck-package] for the meaning of the statuses and of the
#' level of evidence.
#'
#' @param x An `mc_manuscript` from [mc_read()], or a path to a manuscript.
#' @param checks Identifiers of the checks to run; see [mc_checks()].
#'   Defaults to all of them.
#' @param references Verified references from [mc_collect_references()],
#'   needed by the `references` check.
#' @param contributors Optional 'tenzing' contributors table of the team
#'   (a path to a CSV file or a data frame). The `credit` check then also
#'   compares the contribution statement with it and reports, for each
#'   author, the roles that only one of them records. Needs 'contribroles'
#'   0.1.0 or later with `credit_from_tenzing()`.
#' @return An object of class `mc_report`: a data frame with one row per
#'   finding and the columns `check`, `item` (what the finding is about:
#'   a statement, a software, an author, a reference), `status`,
#'   `evidence_level`, `finding` and `evidence` (the text of the manuscript
#'   the finding rests on). The attribute `"checks"` records, for each
#'   check, whether it ran, the package and version that carried it out and
#'   the reason when it did not run; the attribute `"manifest"` records the
#'   manuscript (file name, format, MD5 checksum) and when the report was
#'   produced.
#' @examples
#' f <- system.file("extdata", "sample_manuscript.txt", package = "manuscriptcheck")
#' r <- mc_check(f)
#' r
#' attr(r, "checks")[, c("check", "ran", "reason")]
#' @export
mc_check <- function(x, checks = check_table$id, references = NULL, contributors = NULL) {
  ms <- as_manuscript(x)
  bad <- setdiff(checks, check_table$id)
  if (length(bad)) stop("Unknown checks: ", paste(bad, collapse = ", "), ". See mc_checks().", call. = FALSE)
  out <- list()
  log <- lapply(checks, function(id) {
    pkg <- check_table$package[check_table$id == id]
    reason <- NA_character_
    res <- NULL
    if (!has_pkg(pkg)) {
      reason <- paste0("Package '", pkg, "' is not installed.")
    } else if (id == "references" && is.null(references)) {
      reason <- "References are verified online by mc_collect_references(); pass its result as `references`."
    } else {
      res <- tryCatch(if (id == "references") run_references(ms, references)
                      else if (id == "credit") run_credit(ms, contributors)
                      else get(paste0("run_", id), mode = "function")(ms),
                      error = function(e) {
                        reason <<- paste0("The check failed: ", conditionMessage(e))
                        NULL
                      })
    }
    if (!is.null(res)) out[[id]] <<- res
    data.frame(check = id, title = check_table$title[check_table$id == id], package = pkg,
               version = pkg_version(pkg), ran = !is.null(res), findings = if (is.null(res)) 0L else nrow(res),
               reason = reason, stringsAsFactors = FALSE)
  })
  log <- do.call(rbind, log)
  res <- do.call(rbind, c(list(no_findings()), unname(out)))
  rownames(res) <- NULL
  structure(res, class = c("mc_report", "data.frame"), checks = log,
            manifest = list(title = ms$title, file = if (is.na(ms$path)) NA_character_ else basename(ms$path),
                            format = ms$format, md5 = ms$md5, paragraphs = length(ms$lines),
                            references = length(ms$references), generated_at = utc_now(),
                            manuscriptcheck = as.character(utils::packageVersion("manuscriptcheck"))))
}

#' @export
print.mc_report <- function(x, ...) {
  m <- attr(x, "manifest")
  log <- attr(x, "checks")
  if (is.null(m) || is.null(log)) {
    print(as.data.frame(unclass(x), stringsAsFactors = FALSE), ...)
    return(invisible(x))
  }
  cat("<mc_report> ", shorten(m$title, 70), "\n", sep = "")
  for (i in seq_len(nrow(log))) {
    l <- log[i, ]
    if (!l$ran) {
      cat(sprintf("\n- %s: not run. %s\n", l$title, l$reason))
      next
    }
    f <- x[x$check == l$check, , drop = FALSE]
    cat(sprintf("\n- %s (%s %s)\n", l$title, l$package, l$version))
    for (j in seq_len(nrow(f))) {
      flag <- if (!is.na(f$evidence_level[j])) paste0(" [", f$evidence_level[j], "]") else ""
      cat(sprintf("    %-18s %s: %s%s\n", f$status[j], shorten(f$item[j], 30), shorten(f$finding[j], 110), flag))
    }
  }
  cat("\nStatuses are descriptive; `absent_in_sources` is never proof of absence, and a signal is never",
      "\nevidence of misconduct. There is no overall score.\n")
  invisible(x)
}

#' Summarise a report
#'
#' Counts the findings of each check by status. The counts describe the
#' report; they are not a score and should not be added across checks.
#'
#' @param report An `mc_report` from [mc_check()].
#' @return A data frame with one row per check that ran and one column per
#'   status, plus `signals` (findings with an evidence level).
#' @examples
#' f <- system.file("extdata", "sample_manuscript.txt", package = "manuscriptcheck")
#' mc_summary(mc_check(f))
#' @export
mc_summary <- function(report) {
  if (!inherits(report, "mc_report")) stop("`report` must come from mc_check().", call. = FALSE)
  log <- attr(report, "checks")
  ran <- log[log$ran, , drop = FALSE]
  rows <- lapply(ran$check, function(id) {
    f <- report[report$check == id, , drop = FALSE]
    counts <- vapply(statuses, function(s) sum(f$status == s), integer(1))
    data.frame(check = id, title = ran$title[ran$check == id], t(counts), signals = sum(!is.na(f$evidence_level)),
               stringsAsFactors = FALSE, check.names = FALSE)
  })
  out <- do.call(rbind, rows)
  if (is.null(out)) {
    out <- data.frame(check = character(), title = character(), reported = integer(), absent_in_sources = integer(),
                      unverifiable = integer(), not_applicable = integer(), signals = integer())
  }
  rownames(out) <- NULL
  out
}

html_escape <- function(x) {
  x <- ifelse(is.na(x), "", as.character(x))
  x <- gsub("&", "&amp;", x, fixed = TRUE)
  x <- gsub("<", "&lt;", x, fixed = TRUE)
  x <- gsub(">", "&gt;", x, fixed = TRUE)
  gsub("\"", "&quot;", x, fixed = TRUE)
}

status_labels <- c(reported = "Reported", absent_in_sources = "Not found", unverifiable = "Unverifiable",
                   not_applicable = "Not applicable")

report_html <- function(report, title) {
  m <- attr(report, "manifest")
  log <- attr(report, "checks")
  sections <- vapply(seq_len(nrow(log)), function(i) {
    l <- log[i, ]
    head <- paste0("<h2>", html_escape(l$title), "</h2>")
    if (!l$ran) return(paste0(head, "<p class=\"skip\">Not run. ", html_escape(l$reason), "</p>"))
    f <- report[report$check == l$check, , drop = FALSE]
    rows <- paste0("<tr><td><span class=\"st ", f$status, "\">", status_labels[f$status], "</span>",
                   ifelse(is.na(f$evidence_level), "", paste0(" <span class=\"sig\">", f$evidence_level, "</span>")),
                   "</td><td>", html_escape(f$item), "</td><td>", html_escape(f$finding),
                   ifelse(is.na(f$evidence) | !nzchar(f$evidence), "",
                          paste0("<blockquote>", html_escape(f$evidence), "</blockquote>")), "</td></tr>",
                   collapse = "\n")
    paste0(head, "<p class=\"by\">Carried out by ", html_escape(l$package), " ", html_escape(l$version), "</p>",
           "<table><thead><tr><th>Status</th><th>Item</th><th>Finding</th></tr></thead><tbody>", rows,
           "</tbody></table>")
  }, "")
  css <- paste(
    "body{font-family:system-ui,-apple-system,'Segoe UI',sans-serif;max-width:60rem;margin:2rem auto;padding:0 1rem;",
    "color:#1d1d1f;line-height:1.45}h1{font-size:1.5rem}h2{font-size:1.15rem;margin-top:2rem;border-bottom:1px solid",
    "#ddd;padding-bottom:.3rem}table{border-collapse:collapse;width:100%;font-size:.9rem}th,td{text-align:left;",
    "vertical-align:top;padding:.4rem .5rem;border-bottom:1px solid #eee}th{background:#f6f6f6}blockquote{margin:.3rem",
    "0 0;padding-left:.6rem;border-left:3px solid #ddd;color:#555;font-size:.85rem}.st{display:inline-block;",
    "padding:.05rem .45rem;border-radius:.6rem;font-size:.8rem;white-space:nowrap}.reported{background:#e3f1e6;",
    "color:#1f5130}.absent_in_sources{background:#eef0f3;color:#3a4250}.unverifiable{background:#fdf1dc;color:#6b4a0c}",
    ".not_applicable{background:#f3f3f3;color:#666}.sig{display:inline-block;padding:.05rem .45rem;border-radius:.6rem;",
    "font-size:.8rem;background:#fde8e4;color:#7a2617}.skip,.by{color:#666;font-size:.85rem}.meta td{border:0;",
    "padding:.1rem .5rem .1rem 0}.note{background:#f6f6f6;padding:.8rem 1rem;border-radius:.4rem;font-size:.88rem}")
  meta <- paste0("<table class=\"meta\"><tr><td>Manuscript</td><td>", html_escape(m$title), "</td></tr>",
                 "<tr><td>File</td><td>", html_escape(m$file), " (", html_escape(m$format), ", MD5 ",
                 html_escape(m$md5), ")</td></tr><tr><td>Produced</td><td>", html_escape(m$generated_at),
                 " with manuscriptcheck ", html_escape(m$manuscriptcheck), "</td></tr></table>")
  note <- paste0("<p class=\"note\">This report is descriptive. <b>Not found</b> means that the check did not ",
                 "find the item in a form it recognises, never that the practice does not exist. A <b>signal</b> ",
                 "is worth a closer look and has many innocent explanations; it is not evidence of misconduct. ",
                 "The findings are not added up into a score.</p>")
  paste0("<!DOCTYPE html>\n<html lang=\"en\"><head><meta charset=\"utf-8\"><title>", html_escape(title),
         "</title><style>", css, "</style></head><body><h1>", html_escape(title), "</h1>", meta, note,
         paste(sections, collapse = "\n"), "</body></html>\n")
}

#' Write a report to an HTML file
#'
#' Writes a self-contained HTML page with every finding, its evidence, the
#' checks that did not run and why, and the manuscript's checksum.
#'
#' @param report An `mc_report` from [mc_check()].
#' @param file Path of the HTML file to write.
#' @param title Title of the page.
#' @return The path of the file, invisibly.
#' @examples
#' f <- system.file("extdata", "sample_manuscript.txt", package = "manuscriptcheck")
#' out <- mc_report(mc_check(f), tempfile(fileext = ".html"))
#' file.exists(out)
#' @export
mc_report <- function(report, file, title = "Manuscript check") {
  if (!inherits(report, "mc_report")) stop("`report` must come from mc_check().", call. = FALSE)
  con <- file(file, open = "w", encoding = "UTF-8")
  on.exit(close(con))
  writeLines(report_html(report, title), con, useBytes = FALSE)
  invisible(file)
}

#' @export
`[.mc_report` <- function(x, ...) {
  # A subset is no longer the whole report: it becomes a plain data frame.
  y <- NextMethod()
  if (is.data.frame(y)) {
    attr(y, "checks") <- NULL
    attr(y, "manifest") <- NULL
    class(y) <- "data.frame"
  }
  y
}
