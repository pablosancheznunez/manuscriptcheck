# Validation of manuscriptcheck against publisher metadata.
#
# Corpus: a random sample of research articles published in PLOS ONE in 2024,
# downloaded as JATS XML from Europe PMC. The reference standard is the
# structured metadata that the publisher deposits, which the checks do not
# use as such:
#
# * Funding: whether the article has at least one <award-group> naming a
#   funder (structured), compared with the classification of the free-text
#   funding statement by the `statements` check.
# * Competing interests: whether the statement is PLOS's standard text for
#   no competing interests, compared with the category of the `statements`
#   check.
# * Author contributions: the CRediT role of each author, tagged with the
#   CRediT identifier (structured), compared with the roles that the
#   `credit` check reads from the contribution statement.
# * Tortured phrases: published articles that passed peer review; every
#   finding is counted as a false positive.
# * References: references with a DOI in the metadata are real works; the
#   same references with the title of another reference are fabricated. The
#   DOI is removed from both before verification.
#
# Run from the package directory with an installed manuscriptcheck and the
# packages of the checks. Needs the internet. Usage:
#   Rscript validation/validate.R [cache directory]

library(manuscriptcheck)
set.seed(2026)
args <- commandArgs(TRUE)
cache <- if (length(args)) args[1] else file.path(tempdir(), "mc-validation")
dir.create(file.path(cache, "xml"), recursive = TRUE, showWarnings = FALSE)
out <- "validation/results"
dir.create(out, showWarnings = FALSE)
n_articles <- 100L
n_refs <- 100L
`%||%` <- function(a, b) if (is.null(a)) b else a

get_json <- function(u) {
  for (i in 1:3) {
    r <- tryCatch(jsonlite::fromJSON(u, simplifyVector = FALSE), error = function(e) NULL)
    if (!is.null(r)) return(r)
    Sys.sleep(2)
  }
  NULL
}

# 1. Corpus -----------------------------------------------------------------
corpus_file <- "validation/corpus.csv"
if (!file.exists(corpus_file)) {
  q <- utils::URLencode(paste('JOURNAL:"PLoS One" AND OPEN_ACCESS:y AND PUB_TYPE:"research-article"',
                              "AND FIRST_PDATE:[2024-01-01 TO 2024-12-31]"), reserved = TRUE)
  ids <- character(); cursor <- "*"
  while (length(ids) < 1000) {
    j <- get_json(paste0("https://www.ebi.ac.uk/europepmc/webservices/rest/search?query=", q,
                         "&format=json&pageSize=1000&resultType=lite&cursorMark=", cursor))
    if (is.null(j) || !length(j$resultList$result)) break
    ids <- c(ids, vapply(j$resultList$result, function(r) r$pmcid %||% NA_character_, ""))
    cursor <- j$nextCursorMark
  }
  ids <- unique(ids[!is.na(ids)])
  utils::write.csv(data.frame(pmcid = sort(sample(ids, n_articles))), corpus_file, row.names = FALSE)
}
pmcids <- utils::read.csv(corpus_file)$pmcid
files <- file.path(cache, "xml", paste0(pmcids, ".xml"))
for (i in seq_along(pmcids)) {
  if (file.exists(files[i])) next
  u <- paste0("https://www.ebi.ac.uk/europepmc/webservices/rest/", pmcids[i], "/fullTextXML")
  tryCatch(utils::download.file(u, files[i], quiet = TRUE, mode = "wb"), error = function(e) NULL)
  Sys.sleep(0.2)
}
ok <- file.exists(files) & file.size(files) > 1000
pmcids <- pmcids[ok]; files <- files[ok]
cat("Articles:", length(files), "\n")

# 2. Reference standard from the metadata ------------------------------------
squish <- function(x) trimws(gsub("\\s+", " ", gsub("<[^>]+>", " ", x)))
one <- function(x, p) { m <- regmatches(x, regexpr(p, x, perl = TRUE)); if (length(m)) m else NA_character_ }
truth <- lapply(seq_along(files), function(i) {
  raw <- paste(readLines(files[i], warn = FALSE, encoding = "UTF-8"), collapse = " ")
  raw <- gsub("(?s)<sub-article.*?</sub-article>", " ", raw, perl = TRUE)
  front <- one(raw, "(?s)<front>.*?</front>")
  funders <- regmatches(front, gregexpr("(?s)<award-group[^>]*>.*?<funding-source", front, perl = TRUE))[[1]]
  coi <- squish(one(front, "(?s)<fn [^>]*fn-type=\"COI-statement\"[^>]*>.*?</fn>"))
  if (is.na(coi)) coi <- squish(one(front, "(?si)<fn(?:\\s[^>]*)?>\\s*<p>\\s*<bold>\\s*competing interests?:.*?</fn>"))
  contribs <- regmatches(front, gregexpr("(?s)<contrib [^>]*contrib-type=\"author\"[^>]*>.*?</contrib>", front,
                                         perl = TRUE))[[1]]
  roles <- do.call(rbind, lapply(contribs, function(cb) {
    r <- regmatches(cb, gregexpr("credit\\.niso\\.org/contributor-roles/[a-z-]+", cb, perl = TRUE))[[1]]
    if (!length(r)) return(NULL)
    name <- squish(paste(one(cb, "(?s)<given-names[^>]*>.*?</given-names>"), one(cb, "(?s)<surname[^>]*>.*?</surname>")))
    data.frame(pmcid = pmcids[i], author = name, role = sub(".*/", "", r), stringsAsFactors = FALSE)
  }))
  refs <- regmatches(raw, gregexpr("(?s)<ref[ >].*?</ref>", raw, perl = TRUE))[[1]]
  refs <- refs[grepl("pub-id-type=\"doi\"", refs) & grepl("<article-title", refs) & grepl("<year", refs)]
  ref_tab <- if (length(refs)) data.frame(
    pmcid = pmcids[i],
    title = vapply(refs, function(r) squish(one(r, "(?s)<article-title[^>]*>.*?</article-title>")), ""),
    text = vapply(refs, function(r) {
      r <- gsub("(?s)<pub-id.*?</pub-id>|<ext-link.*?</ext-link>|<comment.*?</comment>|<label>.*?</label>", " ", r,
                perl = TRUE)
      # Mixed citations carry their own punctuation: strip the tags without adding spaces.
      r <- gsub("</surname>\\s*<given-names", "</surname> <given-names", r, perl = TRUE)
      x <- trimws(gsub("\\s+", " ", gsub("<[^>]+>", "", r)))
      x <- gsub("&amp;", "&", gsub("&lt;", "<", gsub("&gt;", ">", gsub("&quot;", "\"", x, fixed = TRUE),
                                                    fixed = TRUE), fixed = TRUE), fixed = TRUE)
      x
    }, ""), stringsAsFactors = FALSE, row.names = NULL) else NULL
  list(article = data.frame(pmcid = pmcids[i], funded = length(funders) > 0, coi_text = coi,
                            structured_funding = grepl("<funding-group", front, fixed = TRUE),
                            has_da = grepl("Data Availability", raw, fixed = TRUE),
                            has_fund = grepl("<funding-statement|>Funding Statement<", raw, perl = TRUE),
                            has_coi = !is.na(coi), has_roles = grepl("<role", front, fixed = TRUE),
                            coi_none = grepl("declared that no competing interests exist", coi, fixed = TRUE),
                            stringsAsFactors = FALSE),
       roles = roles, refs = ref_tab)
})
articles <- do.call(rbind, lapply(truth, `[[`, "article"))
roles_true <- do.call(rbind, lapply(truth, `[[`, "roles"))
refs_all <- do.call(rbind, lapply(truth, `[[`, "refs"))
# Statements that are not PLOS's standard sentence were read and labelled by
# the developer (validation/coi_labels.csv).
labels <- utils::read.csv("validation/coi_labels.csv", stringsAsFactors = FALSE)
lab <- labels$label[match(articles$pmcid, labels$pmcid)]
articles$coi_none[!is.na(lab)] <- lab[!is.na(lab)] == "none"

# 3. Offline checks on every article -----------------------------------------
reports <- lapply(seq_along(files), function(i) {
  r <- mc_check(mc_read(files[i]), checks = c("statements", "credit", "tortured_phrases"))
  r$pmcid <- pmcids[i]
  as.data.frame(unclass(r)[c("pmcid", "check", "item", "status", "evidence_level", "finding")],
                stringsAsFactors = FALSE)
})
rep_all <- do.call(rbind, reports)
utils::write.csv(rep_all, file.path(out, "findings.csv"), row.names = FALSE)

st <- rep_all[rep_all$check == "statements", ]
found <- function(item) tapply(st$status[st$item == item] == "reported", st$pmcid[st$item == item], any)
articles$fund_found <- found("Funding")[articles$pmcid] %in% TRUE
articles$coi_found <- found("Competing interests")[articles$pmcid] %in% TRUE
articles$da_found <- found("Data availability")[articles$pmcid] %in% TRUE
articles$credit_found <- found("Author contributions")[articles$pmcid] %in% TRUE
fin <- function(item) { f <- st[st$item == item, ]; stats::setNames(f$finding, f$pmcid) }
articles$fund_pred <- grepl("^Funded", fin("Funding")[articles$pmcid])
articles$coi_pred_none <- grepl("none_declared", fin("Competing interests")[articles$pmcid])
tp <- rep_all[rep_all$check == "tortured_phrases" & rep_all$status == "reported", ]

# CRediT: compare role sets per author.
norm_role <- function(x) {
  x <- tolower(gsub("[^A-Za-z]+", "-", x))
  sub("-+$", "", sub("^-+", "", x))
}
cr <- rep_all[rep_all$check == "credit" & rep_all$status == "reported", ]
roles_pred <- do.call(rbind, lapply(seq_len(nrow(cr)), function(k) {
  r <- sub("\\.$", "", sub("^\\d+ role\\(s\\): ", "", cr$finding[k]))
  r <- sub(" \\((lead|equal|supporting)\\)$", "", strsplit(r, "; ")[[1]])
  data.frame(pmcid = cr$pmcid[k], author = cr$item[k], role = norm_role(r), stringsAsFactors = FALSE)
}))
roles_true$role <- norm_role(roles_true$role)
key <- function(d) paste(d$pmcid, d$author, d$role, sep = "|")
# Only articles whose roles carry CRediT identifiers have a reference standard.
roles_pred <- roles_pred[roles_pred$pmcid %in% roles_true$pmcid, ]
role_tp <- sum(key(roles_pred) %in% key(roles_true))
authors_true <- unique(paste(roles_true$pmcid, roles_true$author))
author_exact <- vapply(authors_true, function(a) {
  t <- sort(roles_true$role[paste(roles_true$pmcid, roles_true$author) == a])
  p <- sort(roles_pred$role[paste(roles_pred$pmcid, roles_pred$author) == a])
  identical(t, p)
}, logical(1))

# 4. References (online) ------------------------------------------------------
refs <- refs_all[sample(nrow(refs_all), min(n_refs, nrow(refs_all))), ]
fake <- refs
shift <- c(2:nrow(fake), 1L)
fake$text <- mapply(function(t, old, new) sub(old, new, t, fixed = TRUE), fake$text, fake$title, refs$title[shift])
verify <- function(texts) {
  ms <- mc_read(text = c("Article", "References", texts))
  v <- mc_collect_references(ms, delay = 0.2, progress = FALSE)
  v$status
}
real_status <- verify(refs$text)
fake_status <- verify(fake$text)
utils::write.csv(data.frame(kind = rep(c("real", "fabricated"), each = nrow(refs)),
                            status = c(real_status, fake_status), reference = c(refs$text, fake$text)),
                 file.path(out, "references.csv"), row.names = FALSE)

# 5. Results ------------------------------------------------------------------
pct <- function(a, b) sprintf("%d/%d (%.0f%%)", a, b, 100 * a / b)
acc <- function(truth, pred) {
  c(tp = sum(truth & pred), fp = sum(!truth & pred), fn = sum(truth & !pred), tn = sum(!truth & !pred))
}
fs <- articles[articles$structured_funding & articles$fund_found, ]
fa <- acc(fs$funded, fs$fund_pred)
cs <- articles[articles$has_coi & articles$coi_found, ]
ca <- acc(cs$coi_none, cs$coi_pred_none)
n <- nrow(articles)
tab_status <- function(s) paste(names(table(s)), table(s), sep = ": ", collapse = "; ")
lines <- c(
  "# Validation results", "",
  paste0("Produced by `validation/validate.R` on ", format(Sys.Date()), " with manuscriptcheck ",
         utils::packageVersion("manuscriptcheck"), "."), "",
  paste0("Corpus: ", n, " research articles published in PLOS ONE in 2024 (random sample, seed 2026; ",
         "identifiers in `validation/corpus.csv`), read from JATS XML."), "",
  "## Statements recovered", "",
  "Share of the articles that contain each statement (in the metadata or as a section) in which the check found it.", "",
  "| Statement | Found |", "|---|---|",
  paste0("| Data availability | ", pct(sum(articles$da_found & articles$has_da), sum(articles$has_da)), " |"),
  paste0("| Funding | ", pct(sum(articles$fund_found & articles$has_fund), sum(articles$has_fund)), " |"),
  paste0("| Competing interests | ", pct(sum(articles$coi_found & articles$has_coi), sum(articles$has_coi)), " |"),
  paste0("| Author contributions | ", pct(sum(articles$credit_found & articles$has_roles), sum(articles$has_roles)),
         " |"), "",
  paste0("Funding is compared on the ", nrow(fs), " articles whose funders are tagged in the metadata; competing ",
         "interests on the ", nrow(cs), " articles whose statement was found."), "",
  "## Classification against structured metadata", "",
  "| Item | Reference standard | Agreement | Sensitivity | Specificity |", "|---|---|---|---|---|",
  paste0("| Funded | award group with a funder | ", pct(fa[["tp"]] + fa[["tn"]], nrow(fs)), " | ",
         pct(fa[["tp"]], fa[["tp"]] + fa[["fn"]]), " | ", pct(fa[["tn"]], fa[["tn"]] + fa[["fp"]]), " |"),
  paste0("| No competing interests | PLOS standard sentence or reading | ", pct(ca[["tp"]] + ca[["tn"]], nrow(cs)), " | ",
         pct(ca[["tp"]], ca[["tp"]] + ca[["fn"]]), " | ", pct(ca[["tn"]], ca[["tn"]] + ca[["fp"]]), " |"), "",
  "## CRediT roles", "",
  paste0("Authors with tagged roles: ", length(authors_true), ". Authors whose roles were all read exactly: ",
         pct(sum(author_exact), length(authors_true)), "."),
  paste0("Roles: precision ", pct(role_tp, nrow(roles_pred)), ", recall ", pct(role_tp, nrow(roles_true)), "."),
  "", "## Tortured phrases", "",
  paste0("Findings in published, peer-reviewed articles (all counted as false positives): ", nrow(tp),
         " in ", length(unique(tp$pmcid)), " of ", n, " articles",
         if (nrow(tp)) paste0(" (", paste(unique(tp$item), collapse = ", "), ")"), "."),
  "", "## Reference verification", "",
  paste0(nrow(refs), " references with a DOI, verified without it, and the same references with the title of ",
         "another one."), "",
  paste0("* Real references verified: ", pct(sum(real_status == "verified"), nrow(refs)), ". All statuses: ",
         tab_status(real_status), "."),
  paste0("* Fabricated references verified (false verifications): ", pct(sum(fake_status == "verified"), nrow(refs)),
         ". All statuses: ", tab_status(fake_status), "."), "",
  "## Limits of this validation", "",
  paste("* One journal and one year. PLOS ONE requires the statements and places them in the metadata;",
        "manuscripts from other publishers, and statements written by authors without a form, vary more."),
  paste("* The contribution statement is written out by the reader from the CRediT tags, so the CRediT",
        "result measures the reading of a clean statement, not of the free wording that authors use."),
  paste("* The reference standard for competing interests is PLOS's standard sentence or, for other wordings,",
        "the developer's reading (`validation/coi_labels.csv`); declared interests are not split into kinds and",
        "there are few of them."),
  paste("* CRediT roles are compared only on articles whose roles carry CRediT identifiers; newer PLOS files",
        "list roles without them."),
  "* The fabricated references keep real authors, journals and years; wholly invented references are easier to spot."
)
writeLines(lines, "validation/results.md")
cat(lines, sep = "\n")
