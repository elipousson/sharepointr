# Options for the whole test run. Helpers live in helper-*.R files so they are
# also available after `devtools::load_all()`.
withr::local_options(
  list(
    sharepointr.cache = FALSE,
    sharepointr.refresh = FALSE,
    sharepointr.cache_dir = fs::path_temp()
  ),
  .local_envir = teardown_env()
)
