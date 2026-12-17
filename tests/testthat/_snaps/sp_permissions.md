# list_sp_permissions() checks item_id

    Code
      list_sp_permissions(sp_list, item_id = c(1, 2))
    Condition
      Error in `list_sp_permissions()`:
      ! `item_id` must be a single list item id, not a double vector.
    Code
      list_sp_permissions(sp_list, item_id = NA)
    Condition
      Error in `list_sp_permissions()`:
      ! `item_id` must be a single list item id, not `NA`.
    Code
      list_sp_permissions(sp_list, item_id = TRUE)
    Condition
      Error in `list_sp_permissions()`:
      ! `item_id` must be a single list item id, not `TRUE`.

