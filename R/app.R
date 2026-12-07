#' Check a manuscript in the browser
#'
#' Opens a 'shiny' interface: upload a manuscript (or use the sample),
#' choose the checks, optionally verify the references online, read the
#' findings and download the HTML report. The interface calls the same
#' functions as the console ([mc_read()], [mc_collect_references()],
#' [mc_check()], [mc_report()]), so both give the same results.
#'
#' @param ... Passed to [shiny::shinyApp()] options, such as `port` or
#'   `launch.browser`.
#' @return A 'shiny' app object; printing it (or calling the function at the
#'   console) starts the app.
#' @examples
#' if (interactive() && requireNamespace("shiny", quietly = TRUE)) {
#'   mc_app()
#' }
#' @export
mc_app <- function(...) {
  if (!has_pkg("shiny")) stop("The interface needs the 'shiny' package.", call. = FALSE)
  shiny::shinyApp(app_ui(), app_server, options = list(...))
}

app_ui <- function() {
  ch <- mc_checks()
  labels <- paste0(ch$title, " (", ch$package, ")",
                   ifelse(ch$installed, "", " - not installed"))
  choices <- stats::setNames(ch$id, labels)
  css <- paste(
    "body{font-family:system-ui,-apple-system,'Segoe UI',sans-serif;}",
    ".mc-note{background:#f6f6f6;padding:.7rem .9rem;border-radius:.4rem;font-size:.88rem;margin-bottom:1rem}",
    ".mc-skip{color:#666;font-size:.88rem} table{font-size:.88rem} h4{margin-top:1.4rem}")
  shiny::fluidPage(
    shiny::tags$head(shiny::tags$style(shiny::HTML(css))),
    shiny::titlePanel("Manuscript check", windowTitle = "manuscriptcheck"),
    shiny::sidebarLayout(
      shiny::sidebarPanel(
        shiny::fileInput("file", "Manuscript", accept = c(".txt", ".md", ".qmd", ".Rmd", ".html", ".htm", ".xml",
                                                          ".nxml", ".docx", ".pdf")),
        shiny::checkboxInput("sample", "Use the sample manuscript instead", value = FALSE),
        shiny::fileInput("contributors", "Contributors table (tenzing, optional)", accept = c(".csv", ".tsv")),
        shiny::checkboxGroupInput("checks", "Checks", choices = choices,
                                  selected = ch$id[ch$installed & !ch$online]),
        shiny::checkboxInput("online", "Verify references in Crossref and OpenAlex (needs the internet)", FALSE),
        shiny::conditionalPanel("input.online", shiny::textInput("mailto", "Contact e-mail for the catalogues",
                                                                 placeholder = "optional")),
        shiny::actionButton("run", "Check", class = "btn-primary"),
        shiny::br(), shiny::br(),
        shiny::downloadButton("download", "Download HTML report")
      ),
      shiny::mainPanel(
        shiny::div(class = "mc-note", paste(
          "The report is descriptive. 'absent_in_sources' means the check did not find the item in a form it",
          "recognises, never that the practice does not exist. A signal is worth a closer look and is not",
          "evidence of misconduct. Findings are not added up into a score.")),
        shiny::uiOutput("manuscript"),
        shiny::tableOutput("summary"),
        shiny::uiOutput("details")
      )
    )
  )
}

app_server <- function(input, output, session) {
  report <- shiny::eventReactive(input$run, {
    path <- if (isTRUE(input$sample)) {
      system.file("extdata", "sample_manuscript.txt", package = "manuscriptcheck")
    } else {
      shiny::validate(shiny::need(!is.null(input$file), "Upload a manuscript or use the sample."))
      # Keep the extension: the reader relies on it.
      p <- file.path(dirname(input$file$datapath), input$file$name)
      file.copy(input$file$datapath, p, overwrite = TRUE)
      p
    }
    shiny::validate(shiny::need(length(input$checks) > 0, "Choose at least one check."))
    ms <- tryCatch(mc_read(path), error = function(e) e)
    shiny::validate(shiny::need(!inherits(ms, "error"), if (inherits(ms, "error")) conditionMessage(ms)))
    refs <- NULL
    if (isTRUE(input$online) && "references" %in% input$checks) {
      shiny::withProgress(message = "Verifying references", value = 0.5, {
        mail <- if (nzchar(input$mailto %||% "")) input$mailto else getOption("ghostref.mailto")
        refs <- mc_collect_references(ms, mailto = mail)
      })
    }
    contrib <- if (!is.null(input$contributors)) {
      p <- file.path(dirname(input$contributors$datapath), input$contributors$name)
      file.copy(input$contributors$datapath, p, overwrite = TRUE)
      p
    }
    mc_check(ms, checks = input$checks, references = refs, contributors = contrib)
  })

  output$manuscript <- shiny::renderUI({
    m <- attr(report(), "manifest")
    shiny::tags$p(shiny::tags$b(m$title), shiny::br(),
                  sprintf("%s, %d paragraphs, %d references.", m$format, m$paragraphs, m$references))
  })

  output$summary <- shiny::renderTable(mc_summary(report()), digits = 0)

  output$details <- shiny::renderUI({
    r <- report()
    log <- attr(r, "checks")
    blocks <- lapply(seq_len(nrow(log)), function(i) {
      l <- log[i, ]
      if (!l$ran) {
        return(shiny::tagList(shiny::h4(l$title), shiny::p(class = "mc-skip", paste("Not run.", l$reason))))
      }
      f <- as.data.frame(unclass(r[r$check == l$check, c("status", "evidence_level", "item", "finding", "evidence")]),
                         stringsAsFactors = FALSE)
      shiny::tagList(shiny::h4(l$title), shiny::p(class = "mc-skip", paste("Carried out by", l$package, l$version)),
                     shiny::HTML(table_html(f)))
    })
    do.call(shiny::tagList, blocks)
  })

  output$download <- shiny::downloadHandler(
    filename = function() "manuscript-check.html",
    content = function(file) mc_report(report(), file)
  )
}

table_html <- function(d) {
  head <- paste0("<tr>", paste0("<th>", html_escape(names(d)), "</th>", collapse = ""), "</tr>")
  body <- vapply(seq_len(nrow(d)), function(i) {
    paste0("<tr>", paste0("<td>", html_escape(unlist(d[i, ])), "</td>", collapse = ""), "</tr>")
  }, "")
  paste0("<table class=\"table table-condensed\"><thead>", head, "</thead><tbody>", paste(body, collapse = ""),
         "</tbody></table>")
}
