resource "kubernetes_namespace" "flight_project" {
  metadata {
    name = var.namespace
  }
}

resource "kubernetes_namespace" "monitoring" {
  metadata {
    name = var.namespace_monitoring
  }
}
