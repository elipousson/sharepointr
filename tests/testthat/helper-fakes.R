# Mock exported functions and their internal dot-prefixed versions (used by
# other package functions to pass on `call`), e.g.
# `local_mocked_bindings(!!!mock_sp_fn(get_sp_site = function(...) NULL))`
mock_sp_fn <- function(...) {
  fns <- rlang::list2(...)
  c(fns, rlang::set_names(fns, paste0(".", names(fns))))
}

# A fake `ms_list` object for tests. `properties` mimics the Graph API list
# resource (use `NULL` for none) and `...` sets other fields, e.g. a
# `do_operation` method.
new_fake_ms_list <- function(
  id = "list-1",
  display_name = "Projects",
  properties = list(id = id, displayName = display_name),
  ...
) {
  sp_list <- structure(new.env(), class = c("ms_list", "ms_object"))
  sp_list$properties <- properties
  fields <- rlang::list2(...)

  for (nm in names(fields)) {
    assign(nm, fields[[nm]], envir = sp_list)
  }

  sp_list
}
