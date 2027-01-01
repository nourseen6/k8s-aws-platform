# Running the platform on AWS

One session, from nothing to a public URL and back to nothing. Run every command from the root of the repo.

> **Status:** the Terraform code is validated, and its plan is tested against a mocked AWS provider. It has not been applied to a real account yet.

**Cost:** roughly $0.30 per hour while it runs (EKS control plane, two `t3.medium` nodes, NAT gateway, RDS, and the load balancer). This is an estimate; check the [AWS pricing calculator](https://calculator.aws/). **Destroy everything at the end of the session.**

**Tools:** `terraform` (1.11 or newer), `aws` (v2), `kubectl`, `helm`, and `jq`.

## 1. Account safety (once, in the AWS console)

- [ ] Turn on MFA for the root user, and make sure it has no access keys.
- [ ] Create a separate admin identity for daily work, also with MFA.
- [ ] Sign in with the AWS CLI as that identity. This must **not** show `root`:

```bash
aws sts get-caller-identity
```

## 2. State bucket and budget alert (once)

```bash
cp terraform/bootstrap/terraform.tfvars.example terraform/bootstrap/terraform.tfvars   # set your email
terraform -chdir=terraform/bootstrap init
terraform -chdir=terraform/bootstrap apply

cp terraform/backend.hcl.example terraform/backend.hcl                                 # set the bucket name from the output
terraform -chdir=terraform init -backend-config=backend.hcl
```

## 3. Create the infrastructure (about 20 minutes)

```bash
cp terraform/terraform.tfvars.example terraform/terraform.tfvars   # set your public IP
terraform -chdir=terraform plan -out=tfplan
terraform -chdir=terraform apply tfplan
```

Read the plan before applying it. Then connect `kubectl`:

```bash
aws eks update-kubeconfig --region "$(terraform -chdir=terraform output -raw region)" --name "$(terraform -chdir=terraform output -raw cluster_name)"
kubectl get nodes
```

## 4. Install the platform add-ons

The order matters: Traefik needs the load balancer controller to get a public address, and the Prometheus CRDs for its `ServiceMonitor`.

```bash
helm repo add eks https://aws.github.io/eks-charts
helm repo add metrics-server https://kubernetes-sigs.github.io/metrics-server/
helm repo add prometheus-community https://prometheus-community.github.io/helm-charts
helm repo add traefik https://traefik.github.io/charts

helm upgrade --install aws-load-balancer-controller eks/aws-load-balancer-controller --version 3.8.0 \
  -n kube-system --wait \
  --set clusterName="$(terraform -chdir=terraform output -raw cluster_name)" \
  --set region="$(terraform -chdir=terraform output -raw region)" \
  --set vpcId="$(terraform -chdir=terraform output -raw vpc_id)" \
  --set serviceAccount.name=aws-load-balancer-controller

# No values file: the local one turns off kubelet certificate checks.
helm upgrade --install metrics-server metrics-server/metrics-server --version 3.14.0 -n kube-system

kubectl create namespace monitoring
kubectl create secret generic grafana-admin -n monitoring \
  --from-literal=admin-user=admin --from-literal=admin-password="$(openssl rand -hex 16)"
helm upgrade --install monitoring prometheus-community/kube-prometheus-stack --version 92.22.0 -n monitoring \
  -f platform/kube-prometheus-stack-values.yaml -f platform/eks/kube-prometheus-stack-values.yaml

helm upgrade --install traefik traefik/traefik --version 42.3.1 -n traefik --create-namespace \
  -f platform/traefik-values.yaml -f platform/eks/traefik-values.yaml
```

## 5. Deploy the app

RDS generated the password and stored it in AWS Secrets Manager. Copy it into the Kubernetes Secret the chart reads. `@uri` percent-encodes it, because the chart puts it inside a database URL and RDS passwords can contain characters such as `#` and `?`.

```bash
DB_PASSWORD="$(aws secretsmanager get-secret-value \
  --region "$(terraform -chdir=terraform output -raw region)" \
  --secret-id "$(terraform -chdir=terraform output -raw database_secret_arn)" \
  --query SecretString --output text | jq -r '.password | @uri')"

kubectl create namespace dev
kubectl create secret generic postgres-credentials -n dev \
  --from-literal=POSTGRES_USER=shortener --from-literal=POSTGRES_PASSWORD="$DB_PASSWORD" --from-literal=POSTGRES_DB=shortener
unset DB_PASSWORD

helm upgrade --install url-shortener charts/url-shortener -n dev --wait \
  -f charts/url-shortener/values-eks.yaml \
  --set postgres.externalHost="$(terraform -chdir=terraform output -raw database_host)"
```

RDS rotates this password every 7 days. For a cluster that lives longer than a session, sync it with the External Secrets Operator instead of copying it.

## 6. Check it

```bash
URL="http://$(kubectl get svc traefik -n traefik -o jsonpath='{.status.loadBalancer.ingress[0].hostname}')"
curl "$URL/api/health"
```

A new load balancer takes a few minutes to answer. Then check that nothing else is public:

- [ ] `kubectl get svc -A` shows only Traefik with an external address.
- [ ] Connecting to the database host on port 5432 from your laptop times out.

The URL is plain HTTP. HTTPS needs a domain name and a certificate from AWS Certificate Manager.

## 7. Destroy everything

Remove Traefik **first**. Its load balancer was created by the controller, not by Terraform, so Terraform doesn't know about it, and it would block deleting the VPC.

```bash
helm uninstall url-shortener -n dev
helm uninstall traefik -n traefik --wait
aws elbv2 describe-load-balancers --region "$(terraform -chdir=terraform output -raw region)" --query 'LoadBalancers[].LoadBalancerName'   # wait for []

terraform -chdir=terraform destroy
```

The state bucket and the budget alert stay; they cost close to nothing.
