# Blue-Green Deployment on AWS

A complete infrastructure as code solution for implementing blue-green deployments on AWS using Terraform, GitHub Actions, CodeDeploy, ALB, and CloudWatch.

## Architecture Overview

```
┌─────────────────────────────────────────────────────────────────────────────┐
│                              AWS Cloud                                       │
│                                                                              │
│   ┌─────────────┐                                                           │
│   │   GitHub    │                                                           │
│   │   Actions   │                                                           │
│   └──────┬──────┘                                                           │
│          │                                                                   │
│          ▼                                                                   │
│   ┌─────────────┐     ┌─────────────┐                                        │
│   │ CodeDeploy  │────▶│    ALB      │                                        │
│   └─────────────┘     └──────┬──────┘                                        │
│                              │                                               │
│              ┌──────────────┴──────────────┐                                │
│              │                             │                                │
│              ▼                             ▼                                │
│     ┌─────────────────┐           ┌─────────────────┐                      │
│     │  Blue Target    │           │  Green Target   │                      │
│     │    Group       │           │    Group        │                      │
│     └────────┬────────┘           └────────┬────────┘                      │
│              │                             │                                │
│              ▼                             ▼                                │
│     ┌─────────────────┐           ┌─────────────────┐                      │
│     │   Blue ASG      │           │   Green ASG     │                      │
│     │  (Production)   │           │  (New Version) │                      │
│     └────────┬────────┘           └────────┬────────┘                      │
│              │                             │                                │
│              ▼                             ▼                                │
│     ┌─────────────────┐           ┌─────────────────┐                      │
│     │  Blue Instances │           │ Green Instances │                      │
│     │   (Backup)     │           │  (Active)       │                      │
│     └─────────────────┘           └─────────────────┘                      │
│                                                                              │
│   ┌─────────────────────────────────────────────────────────────┐           │
│   │                    CloudWatch Monitoring                     │           │
│   │  • Error Rate • Latency • Healthy Host Count • Auto-Rollback │           │
│   └─────────────────────────────────────────────────────────────┘           │
└─────────────────────────────────────────────────────────────────────────────┘
```

## Features

- **Zero Downtime Deployments** - Traffic shifts gradually from Blue to Green
- **Automatic Rollback** - CloudWatch alarms trigger instant rollback on failure
- **Traffic Shifting** - 10% → 50% → 100% with monitoring at each stage
- **Blue Environment Backup** - Kept running for 30 minutes post-deployment
- **Manual Approval Gate** - Optional approval before traffic shift
- **Full Monitoring** - CloudWatch dashboards and SNS alerts

## Prerequisites

- AWS Account with appropriate permissions
- GitHub repository
- Terraform >= 1.0
- AWS CLI configured

## Project Structure

```
├── .github/
│   └── workflows/
│       └── deploy.yml           # GitHub Actions CI/CD pipeline
├── lambda/
│   ├── rollback.js              # Lambda auto-rollback function
│   └── package.json
├── scripts/
│   ├── application_stop.sh      # CodeDeploy hook
│   ├── before_install.sh        # CodeDeploy hook
│   ├── install.sh               # CodeDeploy hook
│   ├── after_install.sh         # CodeDeploy hook
│   ├── application_start.sh      # CodeDeploy hook
│   └── validate.sh              # CodeDeploy hook (health check)
├── appspec.yml                  # CodeDeploy specification
├── main.tf                      # ALB and target groups
├── codedeploy.tf                # CodeDeploy configuration
├── monitoring.tf                # CloudWatch alarms and Lambda
├── variables.tf                 # Terraform variables
├── outputs.tf                   # Terraform outputs
├── terraform.tfvars.example     # Example variables
└── traffic-shift.sh             # Manual traffic shift script
```

## Setup Instructions

### 1. Configure Terraform Variables

```bash
cp terraform.tfvars.example terraform.tfvars
```

Edit `terraform.tfvars` with your values:

```hcl
environment = "prod"
region      = "us-east-1"
vpc_id      = "vpc-xxxxxxxx"
subnet_ids  = ["subnet-xxxxxxxx", "subnet-yyyyyyyy"]
security_groups = ["sg-xxxxxxxx"]
ami_id       = "ami-xxxxxxxxxxx"
instance_type = "t3.micro"
alert_email  = "alerts@example.com"
```

### 2. Initialize and Apply Terraform

```bash
terraform init
terraform plan
terraform apply
```

### 3. Configure GitHub Secrets

Add these secrets in your GitHub repository settings:

| Secret | Description |
|--------|-------------|
| `AWS_ACCESS_KEY_ID` | AWS Access Key |
| `AWS_SECRET_ACCESS_KEY` | AWS Secret Key |

### 4. Deploy Lambda Function

```bash
cd lambda
npm install
zip -r rollback.zip rollback.js package.json
aws lambda update-function-code \
  --function-name prod-auto-rollback \
  --zip-file fileb://rollback.zip
```

## Deployment Pipeline

### GitHub Actions Workflow

```
Push to main
    │
    ▼
┌─────────┐
│  Build  │ ─── Build Docker image, push to ECR
└────┬────┘
     │
     ▼
┌─────────────┐
│ Push Artifact│ ─── Upload to S3 for CodeDeploy
└──────┬──────┘
       │
       ▼
┌─────────────┐
│ Deploy Green│ ─── Deploy new version to Green ASG
└──────┬──────┘
       │
       ▼
┌─────────────┐
│Health Checks│ ─── Wait for ALB health, verify instances
└──────┬──────┘
       │
       ▼
┌─────────────┐
│ Smoke Tests │ ─── Homepage, API, version, response time
└──────┬──────┘
       │
       ▼
┌─────────────────┐
│ CloudWatch Setup│ ─── Create monitoring alarms
└──────┬──────────┘
       │
       ▼
┌─────────────┐
│  Approval   │ ─── Optional manual approval gate
└──────┬──────┘
       │
       ▼
┌─────────────────┐
│Shift 10% Traffic│ ─── Monitor errors for 5 min
└──────┬──────────┘
       │
       ▼
┌─────────────────┐
│Shift 50% Traffic│ ─── Monitor errors for 5 min
└──────┬──────────┘
       │
       ▼
┌─────────────────┐
│Shift 100% Traffic│ ─── Complete traffic shift
└──────┬──────────┘
       │
       ▼
┌─────────────────┐
│ Keep Blue Backup│ ─── Run for 30 min for rollback
└─────────────────┘
```

### Traffic Shifting Strategy

| Stage | Blue | Green | Monitoring |
|-------|------|-------|------------|
| Stage 1 | 90% | 10% | 5 minutes |
| Stage 2 | 50% | 50% | 5 minutes |
| Stage 3 | 0% | 100% | Complete |

## Monitoring & Alerts

### CloudWatch Alarms

| Alarm | Metric | Threshold | Action |
|-------|--------|-----------|--------|
| `green-high-error-rate` | HTTPCode_Target_5XX_Count | > 10 | Auto-rollback |
| `green-high-latency` | TargetResponseTime | > 2s | Auto-rollback |
| `green-unhealthy-hosts` | HealthyHostCount | < 1 | Alert |

### Auto-Rollback Flow

```
CloudWatch Alarm Triggered
         │
         ▼
Lambda Function Invoked
         │
         ▼
Traffic → Blue (100%)
         │
         ▼
SNS Alert Sent
         │
         ▼
Manual Review Required
```

## Manual Operations

### Shift Traffic Manually

```bash
./traffic-shift.sh 90 10   # 90% Blue, 10% Green
./traffic-shift.sh 50 50   # 50% Blue, 50% Green
./traffic-shift.sh 0 100    # 100% Green
```

### Rollback to Blue

```bash
aws elbv2 modify-listener \
  --listener-arn <listener-arn> \
  --default-actions "type=forward,targetGroupArn=<blue-tg-arn>"
```

### Clean Up Old Environment

After 30 minutes stability:

```bash
aws autoscaling update-auto-scaling-group \
  --auto-scaling-group-name <blue-asg> \
  --desired-capacity 0
```

## Deployment Options

### Via GitHub Actions (Recommended)

1. Push to `main` branch
2. Or use `workflow_dispatch` with options:
   - Environment selection
   - Skip approval flag
   - Blue cooldown period

### Via Terraform Variable

```hcl
# In terraform.tfvars
active_environment = "green"  # or "blue"
```

Then:
```bash
terraform apply
```

## Rollback Procedures

### Automatic Rollback

Triggered by CloudWatch alarms when:
- Error rate exceeds threshold
- Latency exceeds threshold
- No healthy hosts

### Manual Rollback

```bash
# Via GitHub Actions
# Run workflow with "rollback" option

# Via CLI
./traffic-shift.sh 100 0  # Route 100% to Blue
```

## Cost Optimization

- Blue ASG scaled to 0 after 30-minute cooldown
- Green ASG handles production load
- ALB with minimal idle cost
- CloudWatch free tier usage

## Security Considerations

- IAM roles with least privilege
- Security groups restrict traffic
- Secrets stored in GitHub Actions
- No credentials in code

## Troubleshooting

### Deployment Fails

1. Check CodeDeploy console for errors
2. Review instance logs: `/var/log/aws/codedeploy-agent/`
3. Verify IAM permissions

### Traffic Not Shifting

1. Check ALB listener rules
2. Verify target group health
3. Review CloudWatch metrics

### Auto-Rollback Not Working

1. Verify Lambda function exists
2. Check CloudWatch event rule
3. Confirm SNS topic subscriptions

## Contributing

1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Submit a pull request

## License

MIT License - See LICENSE file for details
