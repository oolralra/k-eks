# Update kubeconfig after cluster creation
resource "null_resource" "update_kubeconfig" {
  provisioner "local-exec" {
    command = "aws eks update-kubeconfig --region ${var.aws_region} --name ${aws_eks_cluster.main.name}"
  }

  depends_on = [
    aws_eks_cluster.main,
    aws_eks_node_group.main
  ]

  triggers = {
    cluster_name = aws_eks_cluster.main.name
    endpoint     = aws_eks_cluster.main.endpoint
  }
}