#' Export a built-in template for customization
#'
#' Copies a template's full self-contained folder (`template.typ` plus
#' the resolved `theme.typ`, `components.typ`, and assets it needs to
#' compile independently) into `dest`, before any real data exists, for
#' exploration, hand-editing, or handing to an AI coding assistant to
#' extend. That last case is a deliberate design goal, not an
#' afterthought: `render_onepager()` also never hides the `.typ` source
#' it compiles from by default, precisely so a real, readable, working
#' template is always sitting somewhere an AI assistant (or a
#' collaborator) can be pointed at to build a variation of it. Once
#' exported, the copy is the user's own; nothing in onepagr
#' auto-regenerates over it. Compile an exported template directly with
#' [compile_typst()].
#'
#' @inheritParams example_data
#' @param dest Character. Directory to copy the template into. Created
#'   recursively if it doesn't exist.
#' @param theme Character. A built-in theme name, or a path to a custom
#'   theme .typ file, to resolve and copy in as `theme.typ`. Default
#'   `"default"`.
#' @param theme_path Character or `NULL`. Explicit theme file path override,
#'   as in [render_onepager()]; when supplied, `theme` is ignored.
#' @param overwrite Logical. If `dest` already holds any file the export would
#'   write (a template, `theme.typ`, `components.typ` or an asset), `FALSE`
#'   (the default) stops with an error so hand edits are not lost; `TRUE`
#'   replaces the files.
#' @return Character, `dest`, invisibly.
#' @examples
#' dest <- file.path(tempdir(), "my-cohort-summary")
#' export_template("cohort_summary", dest, theme = "uk")
#' list.files(dest)
#' unlink(dest, recursive = TRUE)
#' @export
export_template <- function(
  template,
  dest,
  theme = "default",
  theme_path = NULL,
  overwrite = FALSE
) {
  template_path <- resolve_template(template)
  theme_src <- resolve_theme(theme, theme_path)

  assets <- system.file("typst", "assets", package = "onepagr")
  files <- c(
    list.files(dirname(template_path)),
    "theme.typ",
    "components.typ",
    file.path("assets", list.files(assets, recursive = TRUE))
  )
  if (!overwrite && any(file.exists(file.path(dest, files)))) {
    stop(
      "\"",
      dest,
      "\" already contains a file this export would replace. Use ",
      "overwrite = TRUE to replace it (your edits will be lost).",
      call. = FALSE
    )
  }
  if (!dir.exists(dest)) {
    dir.create(dest, recursive = TRUE)
  }
  stage_template_files(template_path, theme_src, dest)
  invisible(dest)
}
