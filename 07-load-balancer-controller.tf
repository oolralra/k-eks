# EKS 클러스터 인증 정보 가져오기
data "aws_eks_cluster_auth" "this" {
  name = aws_eks_cluster.main.name
}

# 로컬 변수 선언
locals {
  lb_controller_iam_role_name        = "eks-aws-lb-ctrl"
  lb_controller_service_account_name = "aws-load-balancer-controller"
}

# IAM ROLE 생성 및 OIDC를 통해 EKS의 SA와 연결
module "lb_controller_role" {
  source  = "terraform-aws-modules/iam/aws//modules/iam-assumable-role-with-oidc"
  version = "~> 5.0"

  create_role = true
  role_name   = local.lb_controller_iam_role_name
  role_path   = "/"
  role_description = "Used by AWS Load Balancer Controller for EKS"

  provider_url = replace(aws_iam_openid_connect_provider.eks.url, "https://", "")
  
  oidc_fully_qualified_subjects = [
    "system:serviceaccount:kube-system:${local.lb_controller_service_account_name}"
  ]
  oidc_fully_qualified_audiences = ["sts.amazonaws.com"]

  depends_on = [aws_eks_cluster.main]
}

# AWS Load Balancer Controller IAM 정책 가져오기
data "http" "iam_policy" {
  url = "https://raw.githubusercontent.com/kubernetes-sigs/aws-load-balancer-controller/v2.6.2/docs/install/iam_policy.json"
}

# IAM 정책을 역할에 연결
resource "aws_iam_role_policy" "controller" {
  name_prefix = "AWSLoadBalancerControllerIAMPolicy"
  policy      = data.http.iam_policy.response_body
  role        = module.lb_controller_role.iam_role_name
}

# AWS Load Balancer Controller Helm 릴리스
resource "helm_release" "lbc" {
  name       = "aws-load-balancer-controller"
  chart      = "aws-load-balancer-controller"
  repository = "https://aws.github.io/eks-charts"
  namespace  = "kube-system"
  version    = "1.6.2"

  # 스키마 검증 비활성화 (EKS 확장 메트릭 API 서버 충돌 방지)
  disable_openapi_validation = true
  wait                       = true
  timeout                    = 600

  dynamic "set" {
    for_each = {
      "clusterName"           = aws_eks_cluster.main.name
      "serviceAccount.create" = "true"
      "serviceAccount.name"   = local.lb_controller_service_account_name
      "region"               = var.aws_region
      "vpcId"                = aws_vpc.main.id
      "image.repository"     = "602401143452.dkr.ecr.ap-northeast-2.amazonaws.com/amazon/aws-load-balancer-controller"
      "serviceAccount.annotations.eks\\.amazonaws\\.com/role-arn" = module.lb_controller_role.iam_role_arn
    }
    content {
      name  = set.key
      value = set.value
    }
  }

  depends_on = [
    aws_iam_role_policy.controller,
    aws_eks_node_group.main
  ]
}