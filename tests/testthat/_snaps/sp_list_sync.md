# compare_sp_list finds added, updated, deleted, and blocked columns

    Code
      print(changes[c("name", "action", "property", "method", "data_loss", "note")])
    Output
                 name     action                property method data_loss
      1         Notes     update             displayName  graph     FALSE
      2         Notes     update text.allowMultipleLines   rest     FALSE
      3        Status     update          choice.choices  graph     FALSE
      4        Status     update        choice.displayAs   rest     FALSE
      5        Amount    blocked                    type   <NA>     FALSE
      6          Link unverified                    type   <NA>     FALSE
      7       NewFlag        add                    <NA>  graph     FALSE
      8     Validated        add                    <NA>  graph     FALSE
      9  NewThumbnail        add                    <NA>  graph     FALSE
      10    OldColumn     delete                    <NA>   <NA>      TRUE
                                                          note
      1                                                   <NA>
      2                                                   <NA>
      3                                                   <NA>
      4                                                   <NA>
      5                      The column type can't be changed.
      6  The Graph API doesn't return the current column type.
      7                                                   <NA>
      8    Validation is applied with the SharePoint REST API.
      9                                                   <NA>
      10  The column values are deleted and can't be restored.

# compare_sp_list errors for data frame metadata

    Code
      compare_sp_list(list(create_text_column("A")), sp_list = data.frame(name = "A"))
    Condition
      Error in `compare_sp_list()`:
      ! `sp_list` must be a <ms_list> object or a list of column metadata from `get_sp_list_metadata(as_data_frame = FALSE)`.

# print_changes summarizes planned changes

    Code
      print_changes(changes, list_name = "Test")
    Message
      Planned changes for list "Test":
      * update Notes text.allowMultipleLines: FALSE -> TRUE [REST]
      x blocked Amount type: "number" -> "text" (The column type can't be changed.)
      * add NewFlag (boolean)
      ! delete Status (The column values are deleted and can't be restored.)
      x blocked Link (The Graph API doesn't return the column type. Add it to the
        definitions or use `delete_sp_list_column()`.)
      ! delete OldColumn (The column values are deleted and can't be restored.)
      Set `delete = TRUE` to delete columns and views.
      Set `allow_data_loss = TRUE` to apply changes that may cause data loss.
      Dry run: no changes made. Set `dry_run = FALSE` to apply.

# get_definition_sp_list uses and checks the definition id

    Code
      get_definition_sp_list(definition, sp_list = new_ms_list("list-2", "Other"))
    Condition
      Error:
      ! The list doesn't match the definition id.
      i Definition id: "list-1".
      i List "Other" id: "list-2".
      i Remove id from a definition copied from another list.

# view_change_rows finds added, updated, and deleted views

    Code
      print(rows[c("name", "id", "action", "property", "note")])
    Output
           name   id action   property note
      1 Working   v2 update      Title <NA>
      2 Working   v2 update ViewFields <NA>
      3  Active <NA>    add       <NA> <NA>
      4     Old   v3 delete       <NA> <NA>

# compare_sp_list explains how to skip views if they can't be read

    Code
      compare_sp_list(definition, sp_list = sp_list)
    Condition
      Error in `compare_sp_list()`:
      ! Can't read the list views to compare them with the definition.
      i Use `views = FALSE` to skip views.
      Caused by error in `list_sp_list_views()`:
      ! No REST token.

# folder_change_rows adds missing folders and blocks files

    Code
      print_changes(changes, list_name = "Test")
    Message
      Planned changes for list "Test":
      * add folder "Contracts"
      x blocked folder "Reports/2026" (A file with the same path exists.)
      Dry run: no changes made. Set `dry_run = FALSE` to apply.

