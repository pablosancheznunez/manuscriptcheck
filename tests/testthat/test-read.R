sample_txt <- function() system.file("extdata", "sample_manuscript.txt", package = "manuscriptcheck")
sample_html <- function() system.file("extdata", "sample_manuscript.html", package = "manuscriptcheck")

test_that("plain text is split into body and references", {
  ms <- mc_read(sample_txt())
  expect_s3_class(ms, "mc_manuscript")
  expect_equal(ms$format, "text")
  expect_equal(ms$title, "Effects of sleep on recall: an invented example")
  expect_length(ms$references, 2)
  expect_match(ms$references[1], "^Hirsch")
  expect_false(any(grepl("^References$", ms$lines)))
  expect_true("Data availability" %in% ms$lines)
  expect_match(ms$md5, "^[0-9a-f]{32}$")
  expect_output(print(ms), "References: 2")
})

test_that("text can be given directly", {
  ms <- mc_read(text = c("A title", "Methods", "We used R.", "Bibliography", "Doe, J. (2020). A work. J, 1, 1-2."))
  expect_equal(ms$lines, c("A title", "Methods", "We used R."))
  expect_equal(ms$references, "Doe, J. (2020). A work. J, 1, 1-2.")
  expect_true(is.na(ms$path))
  ms2 <- mc_read(text = "One paragraph\nAnother paragraph")
  expect_length(ms2$references, 0)
  expect_error(mc_read(), "either")
  expect_error(mc_read(sample_txt(), text = "x"), "either")
  expect_error(mc_read("nope.txt"), "does not exist")
  f <- tempfile(fileext = ".odt"); writeLines("x", f)
  expect_error(mc_read(f), "Unsupported")
})

test_that("HTML keeps paragraphs, figures and references apart", {
  ms <- mc_read(sample_html())
  expect_equal(ms$format, "html")
  expect_equal(ms$title, "Reading speed and screen size: an invented example")
  expect_true("Figure 2. Participants by age group." %in% ms$lines)
  expect_match(ms$lines[3], "Seabold & Perktold")
  expect_length(ms$references, 1)
  expect_false(any(grepl("<|&amp;", ms$lines)))
})

test_that("JATS references come from the ref-list, with their DOI", {
  f <- tempfile(fileext = ".xml")
  writeLines(c(
    "<article><front><article-meta><title-group><article-title>A JATS &amp; test</article-title></title-group>",
    "<abstract><p>Short abstract.</p></abstract></article-meta></front>",
    "<body><sec><title>Methods</title><p>We used R&#xA0;4.3 and caf&#233;.</p></sec></body>",
    "<back><ref-list><title>References</title>",
    "<ref id=\"r1\"><label>1</label><element-citation><person-group><name><surname>Doe</surname>",
    "<given-names>J</given-names></name></person-group><article-title>A study</article-title>",
    "<source>J Test</source><year>2020</year><pub-id pub-id-type=\"doi\">10.1/xyz</pub-id></element-citation></ref>",
    "</ref-list></back></article>"), f)
  ms <- mc_read(f)
  expect_equal(ms$format, "jats")
  expect_equal(ms$title, "A JATS & test")
  expect_true("Methods" %in% ms$lines)
  expect_true(any(ms$lines == "We used R 4.3 and caf\u00e9."))
  expect_length(ms$references, 1)
  expect_match(ms$references, "Doe J A study J Test 2020 https://doi.org/10.1/xyz")
})

test_that("JATS metadata statements are written out as sections", {
  f <- tempfile(fileext = ".xml")
  writeLines(c(
    "<article><front><article-meta><title-group><article-title>T</article-title></title-group>",
    "<contrib-group><contrib contrib-type=\"author\"><name><surname>Doe</surname><given-names>Ann</given-names></name>",
    "<role content-type=\"http://credit.niso.org/contributor-roles/methodology/\">Methodology</role>",
    "<role>Writing - original draft</role></contrib>",
    "<contrib contrib-type=\"editor\"><name><surname>Ed</surname></name><role>Editor</role></contrib></contrib-group>",
    "<author-notes><fn fn-type=\"COI-statement\"><p><bold>Competing Interests: </bold>None exist.</p></fn></author-notes>",
    "<abstract><p>The abstract.</p></abstract>",
    "<funding-group><funding-statement>Funded by the ERC.</funding-statement></funding-group>",
    "<custom-meta-group><custom-meta><meta-name>Data Availability</meta-name><meta-value>Data on OSF.</meta-value>",
    "</custom-meta></custom-meta-group></article-meta></front>",
    "<body><p>Body text.</p></body>",
    "<sub-article><body><p>Reviewer comments.</p></body></sub-article></article>"), f)
  ms <- mc_read(f)
  expect_equal(ms$lines, c("The abstract.", "Body text.", "Data availability", "Data on OSF.", "Funding",
                           "Funded by the ERC.", "Competing interests", "None exist.", "Author contributions",
                           "Ann Doe: Methodology, Writing - original draft."))
})

test_that("Word files are read paragraph by paragraph", {
  skip_if(!nzchar(Sys.which(Sys.getenv("R_ZIPCMD", "zip"))), "no zip program")
  dir <- tempfile("docx"); dir.create(file.path(dir, "word"), recursive = TRUE)
  writeLines(paste0("<?xml version=\"1.0\"?><w:document xmlns:w=\"x\"><w:body>",
                    "<w:p><w:r><w:t>Title of the paper</w:t></w:r></w:p>",
                    "<w:p><w:r><w:t>Funding</w:t></w:r></w:p>",
                    "<w:p><w:r><w:t xml:space=\"preserve\">Funded by </w:t></w:r><w:r><w:t>the ERC.</w:t></w:r></w:p>",
                    "<w:p><w:r><w:t>References</w:t></w:r></w:p>",
                    "<w:p><w:r><w:t>Doe, J. (2020). A work.</w:t></w:r></w:p></w:body></w:document>"),
             file.path(dir, "word", "document.xml"))
  f <- file.path(tempdir(), "paper.docx")
  old <- setwd(dir); on.exit(setwd(old), add = TRUE)
  utils::zip(f, "word/document.xml", flags = "-q")
  setwd(old)
  ms <- mc_read(f)
  expect_equal(ms$format, "docx")
  expect_equal(ms$lines, c("Title of the paper", "Funding", "Funded by the ERC."))
  expect_equal(ms$references, "Doe, J. (2020). A work.")
})

test_that("PDF files need pdftools", {
  f <- tempfile(fileext = ".pdf"); writeLines("x", f)
  local_mocked_bindings(has_pkg = function(pkg) FALSE)
  expect_error(mc_read(f), "pdftools")
})

test_that("PDF lines are joined within sentences", {
  expect_equal(manuscriptcheck:::pdf_lines(c("Results\nThe effect was large\nand robust.\nNext para")),
               c("Results", "The effect was large and robust.", "Next para"))
})

test_that("sections are found under headings or inline", {
  lines <- c("Title", "Author contributions", "AB designed the study.", "CD analysed the data.", "Funding",
             "None.")
  expect_equal(manuscriptcheck:::find_section(lines, "author contributions"),
               "AB designed the study. CD analysed the data.")
  expect_equal(manuscriptcheck:::find_section(c("Intro.", "**Author contributions:** AB did it."),
                                              "author contributions"), "AB did it.")
  expect_true(is.na(manuscriptcheck:::find_section(lines, "ethics")))
  s <- manuscriptcheck:::split_references(c("Body.", "References", "Ref 1.", "Ref 2.", "Appendix A", "Table."))
  expect_equal(s$references, c("Ref 1.", "Ref 2."))
})
