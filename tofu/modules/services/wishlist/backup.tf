output "backup" {
  value = {
    # the SQLite database and the uploaded item images.
    paths = [var.data_path]
  }
}
