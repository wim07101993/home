output "backup" {
  value = {
    # uploaded photos of recipes and households.
    paths = var.data_path == null ? [] : [var.data_path]
  }
}
