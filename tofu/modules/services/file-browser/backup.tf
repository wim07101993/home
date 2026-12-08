output "backup" {
  value = {
    paths = concat(
      # data directories, but only thw ones on rafiki, not the ones on samson
      [for s in var.shares : s.source if startswith(coalesce(s.source, "-"), "/mnt/rafiki/")],
      # config directory
      var.data_path == null ? [] : [var.data_path],
    )
  }
}
