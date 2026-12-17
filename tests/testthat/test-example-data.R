test_that("example_data returns a working list for every built-in template", {
  for (t in list_templates()) {
    expect_true(
      validate_template_data(resolve_template(t), example_data(t)),
      info = t
    )
  }
})

test_that("example_data is shared between cohort_summary and trend_snapshot", {
  expect_identical(
    example_data("cohort_summary"),
    example_data("trend_snapshot")
  )
})

test_that("example_data errors clearly on an unknown template", {
  expect_error(example_data("no_such_template"), "not a built-in template")
})

test_that("template_data defaults to every token, required and optional", {
  for (t in list_templates()) {
    info <- template_tokens(t)
    data <- template_data(t)
    expect_setequal(names(data), info$token)
    expect_setequal(attr(data, "required"), info$token[info$required])
  }
})

test_that("template_data with tokens = \"required\" returns only those", {
  info <- template_tokens("cohort_summary")
  data <- template_data("cohort_summary", "required")
  # Every token with no default of its own: the ones used in the body, plus
  # the ones only a default refers to, which the starter list needs so its
  # default wording renders.
  expect_setequal(names(data), info$token[is.na(info$default)])
  expect_setequal(attr(data, "required"), info$token[info$required])
  # Values come from the same example a user would otherwise have to
  # read out of a test fixture or the vignette by hand.
  expect_identical(data$n_decedents, example_data("cohort_summary")$n_decedents)
})

test_that("template_data with tokens = \"optional\" returns those at default", {
  info <- template_tokens("cohort_summary")
  data <- template_data("cohort_summary", "optional")
  optional_names <- info$token[!is.na(info$default)]
  expect_setequal(names(data), optional_names)
  expect_length(attr(data, "required"), 0)
  expect_identical(
    data$heading_disclaimer,
    info$default[info$token == "heading_disclaimer"]
  )
})

test_that("template_data rejects an unrecognized tokens argument", {
  expect_error(
    template_data("cohort_summary", "everything"),
    "should be one of"
  )
})

test_that("template_data's optional defaults carry no leftover {{{ markup", {
  # A default can reference another token, e.g.
  # `// optional-token: heading = Results (N = {{{n_total}}})`. That
  # reference must be resolved against the real required values
  # template_data() already collected, not handed back as raw text --
  # otherwise a user who renders template_data()'s own output straight
  # (exactly what its docs and @examples tell them to do) gets literal
  # "{{{n_total}}}" in the PDF instead of a number.
  for (t in list_templates()) {
    data <- template_data(t)
    unresolved <- vapply(
      data,
      function(v) grepl("{{{", v, fixed = TRUE),
      logical(1)
    )
    bad <- toString(names(data)[unresolved])
    expect_false(any(unresolved), info = paste(t, ":", bad))
  }
})

test_that("the five example maps ship with the package", {
  maps <- system.file("extdata", "maps", package = "onepagr")
  expect_true(nzchar(maps))
  expect_setequal(
    list.files(maps, pattern = "[.]png$"),
    sprintf("map%d.png", 0:4)
  )
})

test_that("a user can render the county_choropleth example from the package", {
  skip_if_no_onepagr_typst()
  maps <- list.files(
    system.file("extdata", "maps", package = "onepagr"),
    pattern = "^map[0-4][.]png$",
    full.names = TRUE
  )
  out <- tempfile(fileext = ".pdf")
  on.exit(unlink(out), add = TRUE)
  render_onepager(
    example_data("county_choropleth"),
    "county_choropleth",
    output = out,
    keep_typst = FALSE,
    extra_assets = maps
  )
  expect_true(file.exists(out))
})

test_that("template_data alone is enough to render every built-in template", {
  skip_if_no_onepagr_typst()
  out_dir <- tempfile()
  dir.create(out_dir)
  on.exit(unlink(out_dir, recursive = TRUE))

  extra_assets_for <- list(county_choropleth = example_maps())

  for (t in list_templates()) {
    out_pdf <- file.path(out_dir, paste0(t, ".pdf"))
    assets <- extra_assets_for[[t]]
    if (is.null(assets)) {
      assets <- character(0)
    }
    render_onepager(
      template_data(t),
      template = t,
      theme = "default",
      output = out_pdf,
      keep_typst = FALSE,
      extra_assets = assets
    )
    expect_true(file.exists(out_pdf), info = t)
    expect_gt(file.info(out_pdf)$size, 5000, label = t)
    if (requireNamespace("pdftools", quietly = TRUE)) {
      text <- paste(pdftools::pdf_text(out_pdf), collapse = " ")
      expect_false(grepl("{{{", text, fixed = TRUE), info = t)
    }
  }
})

test_that("example_data names the missing file when a template has no example", {
  testthat::local_mocked_bindings(
    resolve_template = function(template) "unused",
    .package = "onepagr"
  )
  expect_error(example_data("no_such_template"), "No example data")
  expect_error(example_data("no_such_template"), "no_such_template.R")
})

test_that("example_data finds every built-in template's example by name", {
  for (t in list_templates()) {
    expect_type(example_data(t), "list")
  }
})
