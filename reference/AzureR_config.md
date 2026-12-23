# List or delete files from the AzureR configuration directory

`AzureR_config_ls()` uses
[`rappdirs::user_data_dir()`](https://rappdirs.r-lib.org/reference/user_data_dir.html)
and [`fs::dir_ls()`](https://fs.r-lib.org/reference/dir_ls.html) to list
files from the AzureR configuration directory. `AzureR_config_delete()`
uses [`fs::file_delete()`](https://fs.r-lib.org/reference/delete.html)
to remove the "graph_logins.json" configuration file if needed. Use this
function with caution but it may be an option to address a "Unable to
refresh token" error.

## Usage

``` r
AzureR_config_ls(path = NULL, glob = "*.json")

AzureR_config_delete(
  path = NULL,
  filename = "graph_logins.json",
  backup = TRUE
)
```

## Arguments

- path:

  Path to configuration directory for AzureR package where the JSON file
  for graph_logins is stored. If `NULL`, the directory AzureR uses is
  found: the `R_AZURE_DATA_DIR` environment variable if it is set, or
  `rappdirs::user_data_dir("AzureR", appauthor = "", roaming = FALSE)`.

- glob:

  A wildcard aka globbing pattern (e.g. `*.csv`) passed on to
  [`grep()`](https://rdrr.io/r/base/grep.html) to filter paths.

- filename:

  Filename to delete from configuration directory. Defaults to
  "graph_logins.json". Set to `NULL` if path contains a file name.

- backup:

  If `TRUE` (default), copy the file to the same directory with a time
  stamp added to the file name (e.g.
  "graph_logins.json.20261222-101500.bak") before deleting it.

## Value

For `AzureR_config_ls()`, a character vector of file paths matching
`glob` in the AzureR configuration directory. For
`AzureR_config_delete()`, invisibly returns the path to the deleted
file. If a backup was made, its path is the "backup" attribute.

## Details

The file is deleted permanently (it does not go to the trash or recycle
bin), so by default a backup copy is saved next to it first. The file
only lists the cached logins: the cached token files in the same
directory are not deleted. Use
[`AzureAuth::clean_token_directory()`](https://rdrr.io/pkg/AzureAuth/man/get_azure_token.html)
to delete those.
