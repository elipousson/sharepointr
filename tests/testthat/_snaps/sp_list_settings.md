# sp_list_settings() errors for invalid options

    Code
      sp_list_settings(item_write = "read")
    Condition
      Error in `sp_list_settings()`:
      ! `item_write` must be one of "all", "own", or "none", not "read".
    Code
      sp_list_settings(item_read = "none")
    Condition
      Error in `sp_list_settings()`:
      ! `item_read` must be one of "all" or "own", not "none".
    Code
      sp_list_settings("members")
    Condition
      Error in `sp_list_settings()`:
      ! `...` must be empty.
      x Problematic argument:
      * ..1 = "members"
      i Did you forget to name an argument?

# sp_list_settings() prints the settings

    Code
      print(sp_list_settings(item_write = "none"))
    Message
      <sp_list_settings>
      * item_write: none
    Code
      print(sp_list_settings())
    Message
      <sp_list_settings>
      No changes

# update_sp_list() checks settings

    Code
      update_sp_list(sp_list = new_fake_ms_list(), settings = "read only")
    Condition
      Error in `update_sp_list()`:
      ! `settings` must be created with `sp_list_settings()`, not a string.
    Code
      update_sp_list(sp_list = library, settings = sp_list_settings(item_write = "none"))
    Condition
      Error in `update_sp_list()`:
      ! `item_read` and `item_write` can't be set for a document library.
      i SharePoint only offers item-level permissions for lists.

