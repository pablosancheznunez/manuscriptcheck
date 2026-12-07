check_table <- data.frame(
  id = c("statements", "open_science", "ai_use", "software", "credit", "tortured_phrases", "figures", "references"),
  title = c("Disclosure statements", "Open science practices", "Declared use of AI", "Software citation",
            "Author contributions (CRediT)", "Tortured phrases", "Alternative text of figures",
            "Reference verification"),
  package = c("disclosures", "reproducibility", "AIRes", "softcite", "contribroles", "FoSci", "altcheck", "ghostref"),
  online = c(FALSE, FALSE, FALSE, FALSE, FALSE, FALSE, FALSE, TRUE),
  description = c(
    "Data and code availability, funding, competing interests, author contributions, ethics and AI use statements.",
    "Statements that data, code or materials are shared, and that the study was preregistered.",
    "AI tools and purposes the authors declare, and whether human oversight is stated. Never infers AI authorship.",
    "Software named in the text, and whether each mention gives a version, an identifier, the creator and a reference.",
    "Roles of each author in the contribution statement, in the CRediT taxonomy.",
    "Phrases that the literature on paper mills has found replacing established terms.",
    "Alternative text of the images of HTML, JATS and Word manuscripts.",
    "Each reference looked up in Crossref and OpenAlex (needs the internet; see mc_collect_references())."),
  stringsAsFactors = FALSE)

#' Checks available
#'
#' Lists the checks that [mc_check()] can run, the package that carries
#' out each one and whether that package is installed. A check whose
#' package is not installed is skipped, and the report says so.
#'
#' @return A data frame with the columns `id`, `title`, `package`,
#'   `installed`, `version`, `online` (needs the internet) and
#'   `description`.
#' @examples
#' mc_checks()[, c("id", "package", "installed")]
#' @export
mc_checks <- function() {
  x <- check_table
  x$installed <- vapply(x$package, has_pkg, logical(1), USE.NAMES = FALSE)
  x$version <- vapply(x$package, pkg_version, "", USE.NAMES = FALSE)
  x[c("id", "title", "package", "installed", "version", "online", "description")]
}

finding <- function(check, item, status, finding, evidence = NA_character_, evidence_level = NA_character_) {
  n <- max(length(item), length(status), length(finding))
  data.frame(check = rep(check, n), item = rep_len(as.character(item), n), status = rep_len(status, n),
             evidence_level = rep_len(as.character(evidence_level), n),
             finding = rep_len(as.character(finding), n), evidence = rep_len(shorten(evidence), n),
             stringsAsFactors = FALSE)
}

no_findings <- function() {
  data.frame(check = character(), item = character(), status = character(), evidence_level = character(),
             finding = character(), evidence = character(), stringsAsFactors = FALSE)
}

body_text <- function(ms) paste(ms$lines, collapse = "\n")

yes_no_status <- function(v) {
  ifelse(is.na(v), "unverifiable", ifelse(v %in% c("yes", "TRUE"), "reported",
                                          ifelse(v %in% c("no", "FALSE"), "absent_in_sources", "unverifiable")))
}

statement_labels <- c(data_availability = "Data availability", code_availability = "Code availability",
                      funding = "Funding", competing_interests = "Competing interests",
                      author_contributions = "Author contributions", ethics = "Ethics approval",
                      ai_use = "Use of AI")

run_statements <- function(ms) {
  txt <- body_text(ms)
  st <- fn("disclosures", "extract_statements")(txt)
  prof <- fn("disclosures", "disclosure_profile")(txt)
  types <- sub("^has_", "", grep("^has_", names(prof), value = TRUE))
  rows <- lapply(types, function(t) {
    label <- statement_labels[t]
    if (is.na(label)) label <- gsub("_", " ", t)
    present <- isTRUE(prof[[paste0("has_", t)]][1])
    if (!present) {
      return(finding("statements", label, "absent_in_sources",
                     "No statement found under a heading the check recognises."))
    }
    s <- st[st$type == t, , drop = FALSE]
    detail <- switch(t,
      data_availability = paste0("Category: ", prof$data_availability[1],
                                 if (!is.na(prof$repositories[1]) && nzchar(prof$repositories[1]))
                                   paste0("; repositories: ", prof$repositories[1])),
      funding = if (isTRUE(prof$funded[1])) {
        paste0("Funded", if (!is.na(prof$funders[1]) && nzchar(prof$funders[1])) paste0(" by ", prof$funders[1]),
               if (!is.na(prof$grant_ids[1]) && nzchar(prof$grant_ids[1])) paste0("; grants: ", prof$grant_ids[1]))
      } else "Statement present; no funding declared or no funder recognised",
      competing_interests = paste0("Category: ", prof$competing_interests[1]),
      author_contributions = paste0(prof$n_credit_roles[1], " CRediT role(s) named"),
      "Statement present")
    finding("statements", label, "reported", paste0(detail, " (heading: \"", s$heading[1], "\")."),
            evidence = s$statement[1])
  })
  do.call(rbind, rows)
}

run_open_science <- function(ms) {
  d <- fn("reproducibility", "rr_detect")(body_text(ms))
  items <- c(data_statement = "Data availability statement", data_shared = "Data shared",
             code_shared = "Code shared", materials_shared = "Materials shared", preregistered = "Preregistration")
  items <- items[names(items) %in% names(d)]
  rows <- lapply(names(items), function(k) {
    v <- d[[k]][1]
    ev <- d[[paste0(k, "_evidence")]][1] %||% NA_character_
    status <- yes_no_status(v)
    msg <- switch(status, reported = "Stated in the manuscript.",
                  absent_in_sources = "Not stated in a form the check recognises.",
                  paste0("Could not be established (", v, ")."))
    finding("open_science", items[[k]], status, msg, evidence = ev)
  })
  do.call(rbind, rows)
}

run_ai_use <- function(ms) {
  d <- fn("AIRes", "air_detect_disclosure")(body_text(ms))
  if (!identical(d$ai_mentioned[1], "yes")) {
    return(finding("ai_use", "AI use", "absent_in_sources",
                   "No AI tool and no statement on AI use found. This says nothing about whether AI was used."))
  }
  val <- function(k) if (k %in% names(d)) d[[k]][1] else NA_character_
  tools <- val("tools"); purposes <- val("purposes")
  rbind(
    finding("ai_use", "Disclosure statement", yes_no_status(val("disclosure_statement")),
            if (identical(val("disclosure_statement"), "yes")) "An AI use statement is present."
            else "AI tools are mentioned, but there is no statement on their use.", evidence = val("evidence")),
    finding("ai_use", "Declared use", yes_no_status(val("use_declared")),
            if (identical(val("use_declared"), "yes"))
              paste0("Tools: ", tools %||% "not named", "; purposes: ", if (is.na(purposes) || !nzchar(purposes))
                "not stated" else purposes, ".")
            else if (identical(val("non_use_declared"), "yes")) "The authors declare that no AI tool was used."
            else "No use declared."),
    finding("ai_use", "Human oversight", yes_no_status(val("oversight_stated")),
            if (identical(val("oversight_stated"), "yes")) "The authors state that they reviewed the output."
            else "No statement that the authors reviewed the output.")
  )
}

run_software <- function(ms) {
  m <- fn("softcite", "find_software")(body_text(ms))
  if (!nrow(m)) return(finding("software", "Software", "absent_in_sources", "No software mention recognised."))
  a <- fn("softcite", "assess_citations")(m)
  yn <- function(v) ifelse(v, "yes", "no")
  msg <- paste0("Version: ", yn(a$has_version), "; identifier: ", yn(a$has_identifier), "; creator: ",
                yn(a$has_creator), "; reference: ", yn(a$has_citation), " (", a$mention_type, ")",
                ifelse(a$reproducible, ". Enough to find the exact software again.",
                       ". Not enough to find the exact software again."))
  finding("software", a$software, "reported", msg, evidence = a$sentence)
}

credit_heading <- paste0("author(?:s'?|'s)? contributions?|contributions?|contributorship|credit(?: author)? statement|",
                         "author statement|contribuci(?:o|\\x{f3})n de (?:los )?autores")

run_credit <- function(ms, contributors = NULL) {
  s <- find_section(ms$lines, credit_heading)
  if (is.na(s)) {
    return(finding("credit", "Contribution statement", "absent_in_sources",
                   "No author contribution statement found."))
  }
  x <- fn("contribroles", "parse_credit")(s)
  if (!nrow(x)) {
    return(finding("credit", "Contribution statement", "reported",
                   "A contribution statement is present, but it names no CRediT role.", evidence = s))
  }
  authors <- unique(x$author)
  rows <- lapply(authors, function(a) {
    r <- x[x$author == a, , drop = FALSE]
    deg <- if ("degree" %in% names(r)) ifelse(is.na(r$degree), "", paste0(" (", r$degree, ")")) else ""
    finding("credit", if (is.na(a)) "Unnamed author" else a, "reported",
            paste0(nrow(r), " role(s): ", paste0(r$role, deg, collapse = "; "), "."), evidence = s)
  })
  out <- do.call(rbind, rows)
  if (!is.null(contributors)) out <- rbind(out, compare_contributors(x, contributors))
  out
}

has_tenzing <- function() "credit_from_tenzing" %in% getNamespaceExports("contribroles")

# Compares the statement with the team's tenzing contributors table.
compare_contributors <- function(x, contributors) {
  if (!has_tenzing()) {
    stop("Comparing with a contributors table needs a newer version of 'contribroles'.", call. = FALSE)
  }
  ref <- fn("contribroles", "credit_from_tenzing")(contributors)
  if (!nrow(ref)) {
    return(finding("credit", "Contributors table", "unverifiable", "The contributors table records no roles."))
  }
  cmp <- fn("contribroles", "credit_compare")(x, ref)
  diff <- cmp[cmp$status != "both", , drop = FALSE]
  if (!nrow(diff)) {
    return(finding("credit", "Contributors table", "reported",
                   "The statement records the same authors and roles as the contributors table."))
  }
  rows <- lapply(unique(diff$author), function(a) {
    d <- diff[diff$author == a, , drop = FALSE]
    st_only <- d$role[d$status == "statement only"]
    ref_only <- d$role[d$status == "reference only"]
    msg <- paste0(
      if (!any(cmp$author == a & cmp$in_statement)) "Not in the statement. "
      else if (!any(cmp$author == a & cmp$in_reference)) "Not in the contributors table. ",
      if (length(st_only)) paste0("In the statement only: ", paste(st_only, collapse = "; "), ". "),
      if (length(ref_only)) paste0("In the contributors table only: ", paste(ref_only, collapse = "; "), "."))
    finding("credit", paste0(a, " (vs contributors table)"), "reported", trimws(msg))
  })
  do.call(rbind, rows)
}

sentence_with <- function(text, phrase) {
  sents <- unlist(strsplit(text, "(?<=[.!?])\\s+|\n", perl = TRUE))
  hit <- sents[grepl(phrase, tolower(sents), fixed = TRUE)]
  if (length(hit)) hit[1] else NA_character_
}

run_tortured_phrases <- function(ms) {
  p <- fn("FoSci", "fs_tortured_phrases")()
  txt <- body_text(ms)
  low <- paste0(" ", gsub("[^a-z0-9]+", " ", tolower(txt)), " ")
  key <- paste0(" ", gsub("[^a-z0-9]+", " ", tolower(p$tortured)), " ")
  hit <- which(vapply(key, function(k) grepl(k, low, fixed = TRUE), logical(1)))
  if (!length(hit)) {
    return(finding("tortured_phrases", "Phrases", "absent_in_sources",
                   paste0("None of the ", nrow(p), " listed phrases found.")))
  }
  ev <- vapply(p$tortured[hit], function(ph) sentence_with(txt, tolower(ph)), "")
  finding("tortured_phrases", p$tortured[hit], "reported",
          paste0("\"", p$tortured[hit], "\" where the established term is \"", p$expected[hit], "\" (",
                 p$source[hit], "). A signal to check the wording, not evidence of misconduct."),
          evidence = ev, evidence_level = "signal")
}

alt_messages <- c(ok = "Alternative text present.", missing = "No alternative text.",
                  decorative = "Empty alternative text: the image is marked as decorative.",
                  `file name` = "The alternative text is a file name.",
                  generic = "The alternative text is generic (for example \"figure\").",
                  `too short` = "The alternative text is very short.",
                  `too long` = "The alternative text is long; a long description may belong in the text.",
                  `repeats caption` = "The alternative text repeats the caption.")

run_figures <- function(ms) {
  if (!ms$format %in% c("html", "jats", "docx") || is.na(ms$path)) {
    return(finding("figures", "Figures", "not_applicable",
                   paste0("Alternative text cannot be read from ", ms$format, " files.")))
  }
  a <- fn("altcheck", "alt_text_audit")(ms$path)
  if (!nrow(a)) return(finding("figures", "Figures", "absent_in_sources", "No images found."))
  msg <- alt_messages[a$status]
  msg[is.na(msg)] <- a$status[is.na(msg)]
  finding("figures", basename(a$image), "reported", unname(msg), evidence = a$alt)
}

ref_messages <- c(verified = "A catalogue record matches the title, year and first author.",
                  discrepant = "A record matches the title, but the year or first author differ",
                  doi_mismatch = "The DOI exists but belongs to a different work",
                  not_found = paste0("No catalogue record resembles it. Books, grey literature and recent works ",
                                     "are often missing; this is not proof that the work does not exist."),
                  unverifiable = "Cannot be looked up: no title or DOI could be read, or the catalogues did not answer.")

run_references <- function(ms, verified) {
  if (!nrow(verified)) return(finding("references", "References", "absent_in_sources", "No reference list found."))
  st <- verified$status
  status <- ifelse(st == "not_found", "absent_in_sources", ifelse(st == "unverifiable", "unverifiable", "reported"))
  level <- ifelse(st %in% c("discrepant", "doi_mismatch"), "signal", NA_character_)
  msg <- unname(ref_messages[st])
  msg[is.na(msg)] <- st[is.na(msg)]
  reasons <- if ("reasons" %in% names(verified)) verified$reasons else NA_character_
  msg <- ifelse(!is.na(reasons) & st %in% c("discrepant", "doi_mismatch"), paste0(msg, ": ", reasons, "."), msg)
  item <- if ("ref_id" %in% names(verified)) verified$ref_id else paste0("ref", seq_len(nrow(verified)))
  raw <- if ("raw" %in% names(verified)) verified$raw else if ("reference" %in% names(verified)) verified$reference
         else NA_character_
  finding("references", item, status, msg, evidence = raw, evidence_level = level)
}

#' Verify the reference list online
#'
#' Looks each reference of the manuscript up in Crossref and OpenAlex with
#' the 'ghostref' package. This is the only part of the report that needs
#' the internet; pass its result to [mc_check()] as `references`.
#'
#' If a catalogue cannot be reached, the references concerned are returned
#' as `unverifiable`, and if 'ghostref' fails altogether the function gives
#' a message and returns `NULL`; it never stops with an error.
#'
#' @param x An `mc_manuscript` from [mc_read()], or a path to a manuscript.
#' @param mailto Contact e-mail sent to Crossref and OpenAlex, which gives
#'   faster and more reliable access. Defaults to the option
#'   `ghostref.mailto`.
#' @param ... Further arguments passed to `ghostref::verify_refs()`, such as
#'   `delay` or `timeout`.
#' @return A data frame with one row per reference and the columns of
#'   `ghostref::verify_refs()` (among them `status` and `reasons`), or
#'   `NULL` if the references could not be verified.
#' @examples
#' \donttest{
#' f <- system.file("extdata", "sample_manuscript.txt", package = "manuscriptcheck")
#' ch <- mc_checks()
#' if (ch$installed[ch$id == "references"]) {
#'   refs <- mc_collect_references(f)
#'   refs[, c("ref_id", "status")]
#' }
#' }
#' @export
mc_collect_references <- function(x, mailto = getOption("ghostref.mailto"), ...) {
  ms <- as_manuscript(x)
  if (!has_pkg("ghostref")) {
    message("Verifying references needs the 'ghostref' package.")
    return(NULL)
  }
  if (!length(ms$references)) return(data.frame(ref_id = character(), raw = character(), status = character()))
  tryCatch({
    refs <- fn("ghostref", "parse_refs")(ms$references)
    fn("ghostref", "verify_refs")(refs, mailto = mailto, ...)
  }, error = function(e) {
    message("The references could not be verified: ", conditionMessage(e))
    NULL
  })
}

as_manuscript <- function(x) {
  if (inherits(x, "mc_manuscript")) return(x)
  if (is.character(x) && length(x) == 1L && file.exists(x)) return(mc_read(x))
  stop("`x` must be an mc_manuscript from mc_read() or the path to a manuscript.", call. = FALSE)
}
