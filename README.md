# EKS 클러스터 구성

이 Terraform 코드는 AWS EKS 클러스터를 외부에서 접근 가능하도록 구성하고, 지정된 요구사항에 맞게 인프라를 구축합니다.

## 구성 요소

### 네트워크 인프라
- **VPC**: 10.20.0.0/16 CIDR 블록
- **퍼블릭 서브넷**: 2개 (10.20.1.0/24, 10.20.2.0/24)
- **프라이빗 서브넷**: 2개 (10.20.10.0/24, 10.20.11.0/24)
- **NAT 게이트웨이**: 각 AZ에 하나씩 2개
- **인터넷 게이트웨이**: 퍼블릭 액세스용

### EKS 클러스터
- **클러스터 이름**: my-eks-cluster (변경 가능)
- **Kubernetes 버전**: 1.29 (1.28에서 단계적 업그레이드)
- **노드 그룹**: t3.small 인스턴스
  - 최소: 2개 노드
  - 최대: 4개 노드
  - 원하는 수: 2개 노드

### IAM 구성
- **클러스터 관리자**: oolralra 사용자
- **권한**: system:masters 그룹 (클러스터 관리자 권한)
- **AWS Load Balancer Controller**: IRSA 역할 구성

### 추가 구성 요소
- **AWS Load Balancer Controller**: Helm 차트로 설치
- **외부 접근**: 퍼블릭 엔드포인트 활성화

## 배포 방법

1. **사전 요구사항**
   ```bash
   # AWS CLI 설치 및 구성
   aws configure
   
   # Terraform 설치
   # kubectl 설치
   # Helm 설치
   ```

2. **Terraform 초기화**
   ```bash
   terraform init
   ```

3. **배포 계획 확인**
   ```bash
   terraform plan
   ```

4. **인프라 배포**
   ```bash
   terraform apply
   ```

5. **kubectl 구성**
   ```bash
   # Terraform 출력에서 명령어 확인
   terraform output kubectl_config_command
   
   # 예시:
   aws eks update-kubeconfig --region ap-northeast-2 --name my-eks-cluster
   ```

## 외부 접근 설정

### kubectl 구성 (외부 환경)
```bash
# 기존 oolralra 사용자의 액세스 키로 AWS CLI 구성
aws configure --profile oolralra
# 기존에 가지고 있는 Access Key ID와 Secret Access Key 사용
# Region: ap-northeast-2

# kubectl 구성
aws eks update-kubeconfig --region ap-northeast-2 --name my-eks-cluster --profile oolralra

# 클러스터 접근 테스트
kubectl get nodes
kubectl get pods -A
```

## Load Balancer Controller 확인

```bash
# AWS Load Balancer Controller 파드 확인
kubectl get pods -n kube-system | grep aws-load-balancer-controller

# 서비스 어카운트 확인
kubectl get sa -n kube-system aws-load-balancer-controller
```

## 테스트 애플리케이션 배포 예시

```yaml
# test-app.yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: nginx-deployment
spec:
  replicas: 2
  selector:
    matchLabels:
      app: nginx
  template:
    metadata:
      labels:
        app: nginx
    spec:
      containers:
      - name: nginx
        image: nginx:latest
        ports:
        - containerPort: 80
---
apiVersion: v1
kind: Service
metadata:
  name: nginx-service
spec:
  selector:
    app: nginx
  ports:
  - port: 80
    targetPort: 80
  type: LoadBalancer
```

```bash
kubectl apply -f test-app.yaml
kubectl get svc nginx-service
```

## 정리

```bash
# 인프라 삭제
terraform destroy
```

## 주의사항

- IAM 사용자의 액세스 키는 안전하게 보관하세요
- 프로덕션 환경에서는 보안 그룹 규칙을 더 제한적으로 설정하세요
- 비용 최적화를 위해 사용하지 않는 리소스는 정리하세요
## AWS Secrets Manager 및 CSI 드라이버 테스트

### 구성 요소
- **AWS Secrets Manager**: id=test, password=1234 저장
- **Secrets Store CSI Driver**: Kubernetes에서 시크릿 마운트
- **AWS Provider**: Secrets Manager와 CSI 드라이버 연결
- **Test Nginx Pod**: 시크릿을 환경변수와 파일로 사용

### 배포 후 테스트 방법

1. **CSI 드라이버 상태 확인**
   ```bash
   kubectl get pods -n kube-system | grep secrets-store
   ```

2. **Nginx 파드 로그 확인** (시크릿 값이 출력됨)
   ```bash
   kubectl logs deployment/test-nginx
   ```

3. **환경변수로 시크릿 확인**
   ```bash
   kubectl exec deployment/test-nginx -- env | grep DB_
   ```

4. **마운트된 파일로 시크릿 확인**
   ```bash
   kubectl exec deployment/test-nginx -- cat /mnt/secrets/username
   kubectl exec deployment/test-nginx -- cat /mnt/secrets/password
   ```

5. **Kubernetes 시크릿 확인**
   ```bash
   kubectl get secret test-credentials -o yaml
   ```

6. **SecretProviderClass 확인**
   ```bash
   kubectl get secretproviderclass test-credentials-spc -o yaml
   ```

### 시크릿 접근 방식
- **환경변수**: `DB_USERNAME`, `DB_PASSWORD`
- **마운트된 파일**: `/mnt/secrets/username`, `/mnt/secrets/password`
- **Kubernetes 시크릿**: `test-credentials` (자동 생성됨)
## Kafka 클러스터 및 테스트 앱

### 구성 요소
- **Zookeeper**: Kafka 클러스터 코디네이션
- **Kafka Broker**: 메시지 브로커 (1개 인스턴스)
- **Producer App**: 10초마다 메시지를 자동 생성
- **Consumer App**: 메시지를 실시간으로 소비
- **Kafka UI**: 웹 기반 Kafka 모니터링 도구
- **Test Client**: 수동 테스트용 클라이언트 파드

### 배포 후 테스트 방법

1. **Kafka 클러스터 상태 확인**
   ```bash
   kubectl get pods -n kafka
   kubectl get svc -n kafka
   ```

2. **Producer/Consumer 로그 확인**
   ```bash
   # Producer 로그 (메시지 전송 확인)
   kubectl logs -f deployment/kafka-producer -n kafka
   
   # Consumer 로그 (메시지 수신 확인)
   kubectl logs -f deployment/kafka-consumer -n kafka
   ```

3. **Kafka UI 접근**
   ```bash
   # LoadBalancer URL 확인
   kubectl get svc kafka-ui-service -n kafka
   
   # 브라우저에서 External IP로 접근
   ```

4. **수동 테스트**
   ```bash
   # 테스트 클라이언트 접속
   kubectl exec -it kafka-test-client -n kafka -- bash
   
   # 토픽 목록 확인
   kafka-topics --bootstrap-server kafka:9092 --list
   
   # 수동으로 메시지 전송
   kafka-console-producer --bootstrap-server kafka:9092 --topic test-topic
   
   # 수동으로 메시지 수신
   kafka-console-consumer --bootstrap-server kafka:9092 --topic test-topic --from-beginning
   ```

5. **새 토픽 생성 및 테스트**
   ```bash
   # 새 토픽 생성
   kubectl exec -it kafka-test-client -n kafka -- kafka-topics --bootstrap-server kafka:9092 --create --topic my-topic --partitions 3 --replication-factor 1
   
   # 토픽 상세 정보 확인
   kubectl exec -it kafka-test-client -n kafka -- kafka-topics --bootstrap-server kafka:9092 --describe --topic my-topic
   ```

### 자동 테스트 시나리오
- **Producer**: 10초마다 타임스탬프가 포함된 메시지 자동 생성
- **Consumer**: 실시간으로 모든 메시지 소비 및 출력
- **Topic**: `test-topic` (3개 파티션, 복제 팩터 1)

### 모니터링
- **Kafka UI**: 웹 인터페이스로 토픽, 파티션, 컨슈머 그룹 모니터링
- **Pod 로그**: kubectl logs로 실시간 메시지 플로우 확인
## 자동 Kubeconfig 설정

Terraform이 EKS 클러스터를 생성한 후 자동으로 kubeconfig를 업데이트합니다.

### 수동 설정이 필요한 경우
```bash
# AWS CLI 프로필 설정 (oolralra 사용자)
aws configure --profile oolralra

# kubeconfig 업데이트
aws eks update-kubeconfig --region ap-northeast-2 --name my-eks-cluster --profile oolralra

# 클러스터 접근 테스트
kubectl get nodes
kubectl get pods -A
```

### 다른 사용자가 접근하는 경우
```bash
# 다른 AWS 계정/사용자로 접근
aws configure --profile [your-profile]
aws eks update-kubeconfig --region ap-northeast-2 --name my-eks-cluster --profile [your-profile]
```