sample_ms <- function() mc_read(system.file("extdata", "sample_manuscript.txt", package = "manuscriptcheck"))

# Stand-ins for the optional packages, with the output shapes they document.
fakes <- list(
  extract_statements = function(x) data.frame(doc_id = "1", type = c("data_availability", "funding"),
                                              heading = c("Data availability", "Funding"),
                                              statement = c("Data at https://osf.io/abcde/.", "Funded by the ERC."),
                                              line = c(1L, 2L), stringsAsFactors = FALSE),
  disclosure_profile = function(x) data.frame(doc_id = "1", has_data_availability = TRUE, has_funding = TRUE,
                                              has_ethics = FALSE, data_availability = "repository",
                                              repositories = "OSF", funded = TRUE,
                                              funders = "European Research Council", grant_ids = "101012345",
                                              competing_interests = NA, n_credit_roles = 0L),
  rr_detect = function(text) data.frame(id = "1", data_shared = "yes", data_shared_evidence = "Data at OSF.",
                                        code_shared = "no", code_shared_evidence = NA, preregistered = "unclear",
                                        stringsAsFactors = FALSE),
  air_detect_disclosure = function(text) data.frame(id = "1", ai_mentioned = "yes", disclosure_statement = "yes",
                                                    use_declared = "yes", non_use_declared = "no",
                                                    oversight_stated = "no", tools = "ChatGPT",
                                                    purposes = "language_editing", evidence = "We used ChatGPT.",
                                                    stringsAsFactors = FALSE),
  find_software = function(text) data.frame(software = c("R", "SPSS"), sentence = c("R 4.3.", "SPSS."),
                                            stringsAsFactors = FALSE),
  assess_citations = function(m) cbind(m, has_version = c(TRUE, FALSE), has_identifier = FALSE,
                                       has_creator = c(TRUE, FALSE), has_citation = c(TRUE, FALSE),
                                       mention_type = c("formal citation", "name only"),
                                       reproducible = c(TRUE, FALSE)),
  parse_credit = function(statement) data.frame(article = "1", author = c("J.S.", "J.S.", "M.L."),
                                                role = c("Conceptualization", "Methodology", "Formal analysis"),
                                                degree = c(NA, "lead", NA), stringsAsFactors = FALSE),
  fs_tortured_phrases = function() data.frame(tortured = c("profound learning", "colossal information", "bosom peril"),
                                              expected = c("deep learning", "big data", "breast cancer"),
                                              source = "Cabanac et al. 2021", stringsAsFactors = FALSE),
  alt_text_audit = function(path) data.frame(image = c("a/fig1.png", "fig2.png"), alt = c("A chart of x.", NA),
                                             caption = NA, status = c("ok", "missing"), chars = c(13L, NA),
                                             stringsAsFactors = FALSE),
  parse_refs = function(x) data.frame(ref_id = paste0("ref", seq_along(x)), raw = x, stringsAsFactors = FALSE),
  verify_refs = function(refs, mailto = NULL, ...) {
    refs$status <- c("verified", "not_found")[seq_len(nrow(refs))]
    refs$reasons <- NA_character_
    refs
  }
)

with_fakes <- function(env = parent.frame()) {
  local_mocked_bindings(has_pkg = function(pkg) TRUE, pkg_version = function(pkg) "9.9.9",
                        fn = function(pkg, name) fakes[[name]], .env = env)
}

test_that("the list of checks shows packages and installation", {
  ch <- mc_checks()
  expect_equal(ch$id, c("statements", "open_science", "ai_use", "software", "credit", "tortured_phrases",
                        "figures", "references"))
  expect_type(ch$installed, "logical")
  expect_equal(ch$online, ch$id == "references")
})

test_that("checks whose package is missing are skipped with the reason", {
  local_mocked_bindings(has_pkg = function(pkg) FALSE)
  r <- mc_check(sample_ms())
  expect_s3_class(r, "mc_report")
  expect_equal(nrow(r), 0)
  log <- attr(r, "checks")
  expect_false(any(log$ran))
  expect_match(log$reason[1], "'disclosures' is not installed")
  expect_output(print(r), "not run")
  expect_equal(nrow(mc_summary(r)), 0)
})

test_that("findings of each package are translated into one report", {
  with_fakes()
  r <- mc_check(sample_ms())
  log <- attr(r, "checks")
  expect_equal(log$ran, c(rep(TRUE, 7), FALSE))
  expect_match(log$reason[8], "mc_collect_references")
  expect_true(all(r$status %in% c("reported", "absent_in_sources", "unverifiable", "not_applicable")))

  s <- r[r$check == "statements", ]
  expect_equal(s$item, c("Data availability", "Funding", "Ethics approval"))
  expect_equal(s$status, c("reported", "reported", "absent_in_sources"))
  expect_match(s$finding[1], "repositories: OSF")
  expect_match(s$finding[2], "Funded by European Research Council; grants: 101012345")

  o <- r[r$check == "open_science", ]
  expect_equal(o$status, c("reported", "absent_in_sources", "unverifiable"))

  a <- r[r$check == "ai_use", ]
  expect_equal(a$status, c("reported", "reported", "absent_in_sources"))
  expect_match(a$finding[2], "Tools: ChatGPT; purposes: language_editing")

  sw <- r[r$check == "software", ]
  expect_equal(sw$item, c("R", "SPSS"))
  expect_match(sw$finding[2], "name only")

  cr <- r[r$check == "credit", ]
  expect_equal(cr$item, c("J.S.", "M.L."))
  expect_match(cr$finding[1], "2 role\\(s\\): Conceptualization; Methodology \\(lead\\)")

  tp <- r[r$check == "tortured_phrases", ]
  expect_equal(tp$item, c("profound learning", "colossal information"))
  expect_equal(tp$evidence_level, c("signal", "signal"))
  expect_match(tp$evidence[1], "profound learning")

  expect_equal(r$status[r$check == "figures"], "not_applicable")
  expect_true(all(is.na(r$evidence_level[r$check != "tortured_phrases"])))
})

test_that("the contribution statement is compared with a tenzing table", {
  with_fakes()
  fakes$credit_from_tenzing <- function(x) data.frame(author = c("Jo Smith", "Mo Lee"), role = "Software")
  fakes$credit_compare <- function(statement, reference) {
    data.frame(author = c("Jo Smith", "Jo Smith", "Mo Lee", "Al Ray"),
               role = c("Conceptualization", "Software", "Software", "Methodology"),
               in_statement = c(TRUE, FALSE, TRUE, FALSE), in_reference = c(FALSE, TRUE, TRUE, TRUE),
               status = c("statement only", "reference only", "both", "reference only"), stringsAsFactors = FALSE)
  }
  local_mocked_bindings(fn = function(pkg, name) fakes[[name]], has_tenzing = function() TRUE)
  r <- mc_check(sample_ms(), checks = "credit", contributors = "team.csv")
  v <- r[grepl("contributors table", r$item), ]
  expect_equal(v$item, c("Jo Smith (vs contributors table)", "Al Ray (vs contributors table)"))
  expect_equal(v$finding[1], paste("In the statement only: Conceptualization.",
                                   "In the contributors table only: Software."))
  expect_equal(v$finding[2], "Not in the statement. In the contributors table only: Methodology.")

  fakes$credit_compare <- function(statement, reference) {
    data.frame(author = "Jo Smith", role = "Software", in_statement = TRUE, in_reference = TRUE, status = "both")
  }
  local_mocked_bindings(fn = function(pkg, name) fakes[[name]])
  r <- mc_check(sample_ms(), checks = "credit", contributors = "team.csv")
  expect_match(r$finding[r$item == "Contributors table"], "same authors and roles")

  local_mocked_bindings(has_tenzing = function() FALSE)
  r <- mc_check(sample_ms(), checks = "credit", contributors = "team.csv")
  expect_match(attr(r, "checks")$reason, "newer version of 'contribroles'")
})

test_that("figures are audited in HTML manuscripts", {
  with_fakes()
  r <- mc_check(system.file("extdata", "sample_manuscript.html", package = "manuscriptcheck"), checks = "figures")
  expect_equal(r$item, c("fig1.png", "fig2.png"))
  expect_equal(r$finding[2], "No alternative text.")
})

test_that("absent statements and empty results are reported as absent", {
  with_fakes()
  ms <- mc_read(text = c("Title", "Methods", "We measured things carefully."))
  fakes$air_detect_disclosure <- function(text) data.frame(id = "1", ai_mentioned = "no")
  fakes$find_software <- function(text) data.frame(software = character())
  local_mocked_bindings(fn = function(pkg, name) fakes[[name]])
  r <- mc_check(ms, checks = c("ai_use", "software", "credit", "tortured_phrases"))
  expect_equal(r$status, rep("absent_in_sources", 4))
  expect_match(r$finding[r$check == "tortured_phrases"], "None of the 3")
})

test_that("verified references are mapped onto statuses", {
  with_fakes()
  ms <- sample_ms()
  refs <- mc_collect_references(ms)
  expect_equal(refs$status, c("verified", "not_found"))
  refs$status <- c("doi_mismatch", "unverifiable")
  refs$reasons <- c("the DOI belongs to another work", NA)
  r <- mc_check(ms, checks = "references", references = refs)
  expect_equal(r$status, c("reported", "unverifiable"))
  expect_equal(r$evidence_level, c("signal", NA))
  expect_match(r$finding[1], "different work: the DOI belongs to another work")
  expect_equal(nrow(mc_check(ms, "references", references = refs[0, ])), 1)
})

test_that("reference verification never stops with an error", {
  with_fakes()
  fakes$verify_refs <- function(...) stop("catalogue down")
  local_mocked_bindings(fn = function(pkg, name) fakes[[name]])
  expect_message(x <- mc_collect_references(sample_ms()), "could not be verified: catalogue down")
  expect_null(x)
  local_mocked_bindings(has_pkg = function(pkg) FALSE)
  expect_message(mc_collect_references(sample_ms()), "needs the 'ghostref'")
})

test_that("a failing check is recorded and the others still run", {
  with_fakes()
  fakes$rr_detect <- function(text) stop("broken")
  local_mocked_bindings(fn = function(pkg, name) fakes[[name]])
  r <- mc_check(sample_ms(), checks = c("open_science", "software"))
  log <- attr(r, "checks")
  expect_equal(log$ran, c(FALSE, TRUE))
  expect_match(log$reason[1], "The check failed: broken")
  expect_error(mc_check(sample_ms(), checks = "nope"), "Unknown checks")
  expect_error(mc_check(42), "mc_manuscript")
})

test_that("summaries count statuses without a score", {
  with_fakes()
  s <- mc_summary(mc_check(sample_ms()))
  expect_equal(names(s), c("check", "title", "reported", "absent_in_sources", "unverifiable", "not_applicable",
                           "signals"))
  expect_equal(s$signals[s$check == "tortured_phrases"], 2L)
  expect_false(any(grepl("score", names(s))))
  expect_error(mc_summary(data.frame()), "mc_check")
})

test_that("HTML reports are self-contained and escaped", {
  with_fakes()
  fakes$find_software <- function(text) data.frame(software = "<script>", sentence = "a <b> & c",
                                                   stringsAsFactors = FALSE)
  fakes$assess_citations <- function(m) cbind(m, has_version = FALSE, has_identifier = FALSE, has_creator = FALSE,
                                              has_citation = FALSE, mention_type = "name only", reproducible = FALSE)
  local_mocked_bindings(fn = function(pkg, name) fakes[[name]])
  r <- mc_check(sample_ms(), checks = c("software", "references"))
  f <- mc_report(r, tempfile(fileext = ".html"), title = "Check & report")
  h <- paste(readLines(f, encoding = "UTF-8"), collapse = "\n")
  expect_match(h, "<title>Check &amp; report</title>", fixed = TRUE)
  expect_match(h, "&lt;script&gt;", fixed = TRUE)
  expect_false(grepl("<script>", h, fixed = TRUE))
  expect_match(h, "Not run. References are verified online", fixed = TRUE)
  expect_match(h, attr(r, "manifest")$md5, fixed = TRUE)
  expect_error(mc_report(data.frame(), tempfile()), "mc_check")
})

test_that("subsets of a report print as data frames", {
  with_fakes()
  r <- mc_check(sample_ms(), checks = "software")
  expect_output(print(r[1, ]), "software")
  expect_output(print(r), "Software citation")
})

test_that("the app is built when shiny is installed", {
  skip_if_not_installed("shiny")
  app <- mc_app()
  expect_s3_class(app, "shiny.appobj")
})

test_that("the real contribroles compares the sample with a tenzing table", {
  skip_if_not_installed("contribroles")
  skip_if_not("credit_from_tenzing" %in% getNamespaceExports("contribroles"))
  f <- tempfile(fileext = ".csv")
  writeLines(c("Firstname,Surname,Conceptualization,Methodology,Formal analysis,Writing - original draft",
               "Jane,Smith,TRUE,TRUE,FALSE,TRUE", "Mark,Lopez,FALSE,FALSE,TRUE,FALSE"), f)
  r <- mc_check(sample_ms(), checks = "credit", contributors = f)
  v <- r[grepl("contributors table", r$item), ]
  expect_equal(v$item, "Mark Lopez (vs contributors table)")
  expect_match(v$finding, "In the statement only: Writing \u2013 review & editing")
})

test_that("the real packages give a report on the sample", {
  for (p in c("disclosures", "reproducibility", "AIRes", "softcite", "contribroles", "FoSci")) skip_if_not_installed(p)
  r <- mc_check(sample_ms())
  expect_true(all(attr(r, "checks")$ran[1:7]))
  expect_true("profound learning" %in% r$item)
  expect_true("Funding" %in% r$item[r$status == "reported"])
})
