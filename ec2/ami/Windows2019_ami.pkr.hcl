packer {
  required_plugins {
    amazon = {
      version = "1.7.0"
      source  = "github.com/hashicorp/amazon"
    }
  }
}

variable "region" {
  type        = string
  description = "Region."
}
variable "vpc_net_id" {
  type        = string
  description = "VPC network identifier."
}
variable "vpc_sn_id" {
  type        = string
  description = "VPC subnet identifier."
}
variable "vpc_sg_id" {
  type        = string
  description = "VPC security group identifier."
}
variable "ec2_key_pair_name" {
  type        = string
  description = "EC2 key pair name."
}
variable "kms_key_id" {
  type        = string
  description = "KMS key identifier."
}

source "amazon-ebs" "ec2_windows_ami" {
  ami_name                   = "sloopstash-windows-ami-{{timestamp}}"
  region                     = var.region
  vpc_id                     = var.vpc_net_id
  subnet_id                  = var.vpc_sn_id
  security_group_id          = var.vpc_sg_id

  # >>> YOUR REQUESTED AMI <<<
  source_ami                 = "ami-0e4a35fed5861133f"

  instance_type              = "t3.medium"
  associate_public_ip_address = true
  ami_virtualization_type    = "hvm"
  force_deregister           = true
  force_delete_snapshot      = true
  encrypt_boot               = true
  kms_key_id                 = var.kms_key_id
  shutdown_behavior          = "terminate"
  tenancy                    = "default"

  communicator               = "winrm"
  winrm_username             = "Administrator"
  winrm_use_ssl              = false
  winrm_insecure             = true
  winrm_port                 = 5985
  winrm_timeout              = "20m"

  aws_polling {
    max_attempts  = 80
    delay_seconds = 15
  }

  tags = {
    Name         = "sloopstash-windows-ami"
    Region       = var.region
    Organization = "sloopstash"
  }
}

build {
  name    = "ec2_windows_ami_build"
  sources = ["source.amazon-ebs.ec2_windows_ami"]

  provisioner "powershell" {
    only = ["source.amazon-ebs.ec2_windows_ami"]
    inline = [

      "Write-Host '=== Installing Visual C++ Redistributables ==='",
      "$vcx64 = 'https://aka.ms/vs/17/release/vc_redist.x64.exe'",
      "$vcx86 = 'https://aka.ms/vs/17/release/vc_redist.x86.exe'",
      "Invoke-WebRequest -Uri $vcx64 -OutFile C:\\Windows\\Temp\\vc_redist.x64.exe -UseBasicParsing",
      "Invoke-WebRequest -Uri $vcx86 -OutFile C:\\Windows\\Temp\\vc_redist.x86.exe -UseBasicParsing",
      "Start-Process C:\\Windows\\Temp\\vc_redist.x64.exe -ArgumentList '/install','/quiet','/norestart' -Wait",
      "Start-Process C:\\Windows\\Temp\\vc_redist.x86.exe -ArgumentList '/install','/quiet','/norestart' -Wait",

      "Write-Host '=== Installing .NET Framework 4.8 if missing ==='",
      "$regPath = 'HKLM:\\SOFTWARE\\Microsoft\\NET Framework Setup\\NDP\\v4\\Full'",
      "if (Test-Path $regPath) { $rel=(Get-ItemProperty -Path $regPath -Name Release -ErrorAction SilentlyContinue).Release } else { $rel=$null }",
      "if (-not $rel -or $rel -lt 528040) {",
      "  $dotnet48 = 'https://download.microsoft.com/download/9/8/1/9810D4F8-FC0B-4C5B-9A7A-6F31B6B4A8A8/ndp48-web.exe'",
      "  Invoke-WebRequest -Uri $dotnet48 -OutFile C:\\Windows\\Temp\\ndp48-web.exe -UseBasicParsing",
      "  Start-Process C:\\Windows\\Temp\\ndp48-web.exe -ArgumentList '/q','/norestart' -Wait",
      "} else { Write-Host '.NET 4.8 already present.' }",

      "Write-Host '=== Installing .NET 6, 7, 8 runtimes ==='",
      "Invoke-WebRequest -Uri 'https://dot.net/v1/dotnet-install.ps1' -OutFile C:\\Windows\\Temp\\dotnet-install.ps1 -UseBasicParsing",
      "New-Item -Path 'C:\\Program Files\\dotnet' -ItemType Directory -Force | Out-Null",

      "function Install-DotNet { param($channel) & C:\\Windows\\Temp\\dotnet-install.ps1 -Channel $channel -Runtime 'aspnetcore' -InstallDir 'C:\\Program Files\\dotnet' -NoPath -Verbose }",
      "Install-DotNet -channel '6.0'",
      "Install-DotNet -channel '7.0'",
      "Install-DotNet -channel '8.0'",

      "Write-Host '=== Updating PATH for dotnet ==='",
      "$path = [Environment]::GetEnvironmentVariable('Path','Machine')",
      "if ($path -notlike '*C:\\Program Files\\dotnet*') {",
      "  [Environment]::SetEnvironmentVariable('Path', $path + ';C:\\Program Files\\dotnet', 'Machine')",
      "}",

      "Write-Host '=== Disabling Windows Firewall for Domain Profile ==='",
      "Set-NetFirewallProfile -Profile Domain -Enabled False -Confirm:$false",

      "Write-Host 'Cleaning up...'",
      "Remove-Item C:\\Windows\\Temp\\* -Recurse -Force -ErrorAction SilentlyContinue",

      "Write-Host 'Rebooting to finalize installation...'",
      "Restart-Computer -Force"
    ]
  }
}
