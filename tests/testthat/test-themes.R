test_that("resolve_theme finds a built-in theme by name", {
  path <- resolve_theme("default")
  expect_true(file.exists(path))
  expect_match(path, "default\\.typ$")
})

test_that("resolve_theme falls back to a path when the name isn't built-in", {
  tmp <- tempfile(fileext = ".typ")
  writeLines("#let theme = (brand-blue: rgb(\"#000000\"))", tmp)
  on.exit(unlink(tmp))
  path <- resolve_theme(tmp)
  expect_identical(normalizePath(path), normalizePath(tmp))
})

test_that("resolve_theme errors when no registry name or file matches", {
  expect_error(resolve_theme("does-not-exist"), "not a built-in theme")
})

test_that("resolve_theme errors clearly when theme_path doesn't exist", {
  expect_error(
    resolve_theme("default", theme_path = "does/not/exist.typ"),
    "theme_path does not exist"
  )
})

test_that("theme_path overrides theme entirely", {
  tmp <- tempfile(fileext = ".typ")
  writeLines("#let theme = (brand-blue: rgb(\"#000000\"))", tmp)
  on.exit(unlink(tmp))
  path <- resolve_theme("uk", theme_path = tmp)
  expect_identical(normalizePath(path), normalizePath(tmp))
})

test_that("list_themes returns the built-in theme names", {
  expect_setequal(list_themes(), c("default", "kdph", "uk"))
})

test_that("resolve_template finds a built-in template by name", {
  path <- resolve_template("cohort_summary")
  expect_true(file.exists(path))
  expect_match(path, "cohort_summary.*template\\.typ$")
})

test_that("resolve_template errors clearly for an unknown template", {
  expect_error(resolve_template("does-not-exist"), "not a built-in template")
})

test_that("list_templates returns the built-in template names", {
  expect_setequal(
    list_templates(),
    c(
      "cohort_summary",
      "trend_snapshot",
      "overdose_spike_alert",
      "syndromic_alert",
      "county_choropleth"
    )
  )
})

test_that("check_theme passes both built-in themes against their own schema", {
  skip_if_no_typst_eval()
  for (built_in in list_themes()) {
    result <- check_theme(built_in)
    expect_true(
      result$ok,
      info = paste(
        "theme",
        built_in,
        "failed:",
        paste(capture.output(str(result)), collapse = "\n")
      )
    )
    expect_null(result$error)
    expect_length(result$missing, 0)
    expect_length(result$missing_grad, 0)
    expect_identical(nrow(result$type_mismatches), 0L)
    expect_identical(nrow(result$type_mismatches_grad), 0L)
  }
})

test_that("check_theme reports every missing key for an empty theme", {
  skip_if_no_typst_eval()
  tmp <- tempfile(fileext = ".typ")
  writeLines(c("#let theme = (:)", "#let theme-grad = (:)"), tmp)
  on.exit(unlink(tmp))

  result <- suppressMessages(check_theme(theme_path = tmp))
  expect_false(result$ok)
  expect_null(result$error)
  schema <- onepagr_theme_schema()
  expect_setequal(result$missing, names(schema$theme))
  expect_setequal(result$missing_grad, names(schema$theme_grad))
})

test_that("check_theme reports wrong-type values instead of erroring", {
  skip_if_no_typst_eval()
  tmp <- tempfile(fileext = ".typ")
  writeLines(
    c(
      "#let theme = (",
      "  brand-blue: \"not-a-color\",",
      "  body-font: 12pt,",
      "  radius-card: 4pt,",
      ")",
      "#let theme-grad = (card-bg-grad: gradient.linear(red, blue))"
    ),
    tmp
  )
  on.exit(unlink(tmp))

  result <- suppressMessages(check_theme(theme_path = tmp))
  expect_false(result$ok)
  expect_null(result$error)

  mismatch_for <- function(key) {
    result$type_mismatches[result$type_mismatches$key == key, ]
  }
  expect_identical(mismatch_for("brand-blue")$expected, "color")
  expect_identical(mismatch_for("brand-blue")$actual, "str")
  expect_identical(mismatch_for("body-font")$expected, "str|array")
  expect_identical(mismatch_for("body-font")$actual, "length")
  expect_identical(mismatch_for("radius-card")$expected, "dictionary")
  expect_identical(mismatch_for("radius-card")$actual, "length")
  # radius-card wasn't a real dictionary, so its sub-keys are never
  # separately reported as missing/mismatched; already covered above.
  expect_length(result$radius_card_missing, 0)
  expect_identical(nrow(result$radius_card_type_mismatches), 0L)
})

test_that("check_theme surfaces the raw Typst error when eval fails", {
  skip_if_no_typst_eval()
  tmp <- tempfile(fileext = ".typ")
  # No theme-grad export at all: an unresolved-import error at the
  # `import ...: theme, theme-grad` line itself, not a missing-key result.
  writeLines("#let theme = (brand-blue: rgb(\"#000000\"))", tmp)
  on.exit(unlink(tmp))

  result <- suppressMessages(check_theme(theme_path = tmp))
  expect_false(result$ok)
  expect_match(result$error, "unresolved import")
  expect_length(result$missing, 0)
})

test_that("check_theme errors clearly when Quarto is not found", {
  testthat::local_mocked_bindings(
    quarto_path = function() NULL,
    .package = "quarto"
  )
  expect_error(check_theme("default"), "Quarto was not found")
})

test_that("check_theme errors clearly when typst eval isn't supported", {
  skip_if_no_onepagr_typst()
  testthat::local_mocked_bindings(
    typst_eval_supported = function(quarto_bin) FALSE
  )
  expect_error(check_theme("default"), "needs a Typst build that supports")
})

test_that("check_theme reports theme-grad and radius-card sub-key problems", {
  skip_if_no_typst_eval()
  tmp <- tempfile(fileext = ".typ")
  # Exercises every remaining branch of the problem-report message: a
  # theme-grad key present with the wrong type (card-bg-grad, a string
  # instead of a gradient), a radius-card sub-key present with the wrong
  # type (top-right, a color instead of a length), and a radius-card
  # sub-key missing entirely (bottom-right).
  writeLines(
    c(
      "#let theme = (",
      "  radius-card: (top-right: rgb(\"#000000\")),",
      ")",
      "#let theme-grad = (card-bg-grad: \"not-a-gradient\")"
    ),
    tmp
  )
  on.exit(unlink(tmp))

  result <- suppressMessages(check_theme(theme_path = tmp))
  expect_false(result$ok)
  expect_null(result$error)

  expect_identical(result$type_mismatches_grad$key, "card-bg-grad")
  expect_identical(result$type_mismatches_grad$expected, "gradient")
  expect_identical(result$type_mismatches_grad$actual, "str")

  expect_identical(result$radius_card_missing, "bottom-right")
  expect_identical(result$radius_card_type_mismatches$key, "top-right")
  expect_identical(result$radius_card_type_mismatches$expected, "length")
  expect_identical(result$radius_card_type_mismatches$actual, "color")
})

test_that("check_theme accepts a font fallback list for body-font", {
  skip_if_no_typst_eval()
  lines <- readLines(resolve_theme("default"), warn = FALSE)
  lines <- sub(
    "body-font: \"Liberation Sans\",",
    "body-font: (\"Calibri\", \"Carlito\", \"Liberation Sans\"),",
    lines,
    fixed = TRUE
  )
  expect_true(any(grepl("Carlito", lines, fixed = TRUE)))
  tmp <- tempfile(fileext = ".typ")
  writeLines(lines, tmp)
  on.exit(unlink(tmp))

  result <- suppressMessages(check_theme(theme_path = tmp))
  expect_true(result$ok)
  expect_identical(nrow(result$type_mismatches), 0L)
})

test_that("check_theme flags an extra key as unknown without failing ok", {
  skip_if_no_typst_eval()
  default_path <- resolve_theme("default")
  lines <- readLines(default_path, warn = FALSE)
  lines <- sub(
    "^#let theme = \\(",
    "#let theme = (my-custom-extra-key: rgb(\"#123456\"),",
    lines
  )
  tmp <- tempfile(fileext = ".typ")
  writeLines(lines, tmp)
  on.exit(unlink(tmp))

  result <- suppressMessages(check_theme(theme_path = tmp))
  expect_true(result$ok)
  expect_true("my-custom-extra-key" %in% result$unknown)
})

test_that("legible-ramp keeps every SVI label at 4.5:1 or better for each theme", {
  skip_if_no_typst_eval()
  quarto_bin <- quarto::quarto_path()
  expr <- paste0(
    "{import \"/theme.typ\": theme;",
    "import \"/components.typ\": legible-ramp, contrast-ratio;",
    "legible-ramp(theme.brand-blue, theme.brand-midnight)",
    ".map(r => contrast-ratio(r.fill, r.text))}"
  )
  for (built_in in list_themes()) {
    dir <- tempfile()
    dir.create(dir)
    file.copy(resolve_theme(built_in), file.path(dir, "theme.typ"))
    file.copy(
      system.file("typst/components.typ", package = "onepagr"),
      file.path(dir, "components.typ")
    )
    out <- system2(
      quarto_bin,
      c(
        "typst",
        "eval",
        shQuote(expr),
        "--format",
        "json",
        "--root",
        shQuote(dir)
      ),
      stdout = TRUE,
      stderr = TRUE
    )
    ratios <- jsonlite::fromJSON(paste(out, collapse = ""))
    expect_length(ratios, 4)
    expect_true(all(ratios >= 4.5), info = paste("theme", built_in))
    unlink(dir, recursive = TRUE)
  }
})

test_that("check_theme reports a missing type and spacing key", {
  skip_if_no_typst_eval()
  lines <- readLines(resolve_theme("default"), warn = FALSE)
  lines <- lines[!grepl("^\\s*font-scale:", lines)]
  tmp <- tempfile(fileext = ".typ")
  writeLines(lines, tmp)
  on.exit(unlink(tmp))

  result <- suppressMessages(check_theme(theme_path = tmp))
  expect_false(result$ok)
  expect_true("font-scale" %in% result$missing)
})

test_that("check_theme accepts an integer scale factor", {
  skip_if_no_typst_eval()
  lines <- readLines(resolve_theme("default"), warn = FALSE)
  lines <- sub("font-scale: 1.0,", "font-scale: 1,", lines, fixed = TRUE)
  expect_true(any(grepl("font-scale: 1,", lines, fixed = TRUE)))
  tmp <- tempfile(fileext = ".typ")
  writeLines(lines, tmp)
  on.exit(unlink(tmp))

  result <- suppressMessages(check_theme(theme_path = tmp))
  expect_true(result$ok)
  expect_identical(nrow(result$type_mismatches), 0L)
})

default_theme_lines <- function() {
  readLines(resolve_theme("default"), warn = FALSE)
}

test_that("a theme that inlines the gradient colors still passes check_theme", {
  skip_if_no_typst_eval()
  src <- default_theme_lines()
  src <- src[!grepl("^[[:space:]]*brand-sky:", src)]
  src <- sub("theme.brand-sky,", 'rgb("#9EC5FE"),', src, fixed = TRUE)
  src <- sub(
    "theme.brand-sky.darken",
    'rgb("#9EC5FE").darken',
    src,
    fixed = TRUE
  )
  path <- tempfile(fileext = ".typ")
  writeLines(src, path)
  on.exit(unlink(path))
  expect_true(suppressMessages(check_theme(theme_path = path))$ok)
})

test_that("check_theme reports a misspelled theme-grad key as unknown", {
  skip_if_no_typst_eval()
  src <- sub(
    "brand-sky-grad:",
    "brand-sky-grd: gradient.linear(red, blue), brand-sky-grad:",
    default_theme_lines(),
    fixed = TRUE
  )
  path <- tempfile(fileext = ".typ")
  writeLines(src, path)
  on.exit(unlink(path))
  result <- suppressMessages(check_theme(theme_path = path))
  expect_true("brand-sky-grd" %in% result$unknown_grad)
  expect_true(result$ok)
})

test_that("the shipped themes define exactly the keys onepagr knows", {
  skip_if_no_typst_eval()
  for (built_in in list_themes()) {
    result <- check_theme(built_in)
    expect_length(result$unknown, 0)
    expect_length(result$unknown_grad, 0)
    expect_true(
      any(grepl(
        "^[[:space:]]*callout-text:",
        readLines(resolve_theme(built_in))
      )),
      info = built_in
    )
  }
})

test_that("an optional theme key of the wrong type is reported", {
  skip_if_no_typst_eval()
  src <- sub(
    "callout-text:",
    "callout-text: 12pt, unused-callout-text:",
    default_theme_lines(),
    fixed = TRUE
  )
  path <- tempfile(fileext = ".typ")
  writeLines(src, path)
  on.exit(unlink(path))
  result <- suppressMessages(check_theme(theme_path = path))
  expect_false(result$ok)
  expect_identical(result$type_mismatches$key, "callout-text")
})

test_that("a theme without callout-text still renders a callout", {
  skip_if_no_onepagr_typst()
  src <- default_theme_lines()
  src <- src[!grepl("^[[:space:]]*callout-text:", src)]
  path <- tempfile(fileext = ".typ")
  writeLines(src, path)
  out <- tempfile(fileext = ".pdf")
  on.exit(unlink(
    c(path, out, sub(".pdf", "_typst", out, fixed = TRUE)),
    recursive = TRUE
  ))
  render_onepager(
    example_data("cohort_summary"),
    "cohort_summary",
    theme_path = path,
    output = out
  )
  expect_true(file.exists(out))
})
