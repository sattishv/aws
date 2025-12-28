region                = "ap-south-1"

# VPC configuration
vpc_net_id            = "vpc-06bf9d46bc2a9904e"
vpc_sn_id             = "subnet-08e96c8b5fd1c88bd"
vpc_sg_id             = "sg-0545bd49a72bb8faf"

# EC2 key pair (optional but recommended for troubleshooting RDP)
ec2_key_pair_name     = "ec2-rsa-kp"
ec2_source_ami_id     = "ami-02b8269d5e85954ef"
ssh_private_key_path  = "~/sloopstash-stg-ssh-key"

# KMS key for AMI encryption
# MUST be a customer-managed KMS key ARN, not alias/aws/ebs
kms_key_id            = "alias/aws/ebs"

# These are Linux-only variables; include only if your template still defines them
# Remove if unused
