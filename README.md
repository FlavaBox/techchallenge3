# Tech Challenge 3: Hello World with Terraform and Ansible

This project builds a small web server on AWS and puts a "Hello, World!" page on it, using only code.

- **Terraform** creates the infrastructure: a network, a security group, an IAM role, an S3 bucket and an EC2 instance.
- **Ansible** sets up the server: it installs Nginx, adds the web page and checks that the page works.

Ansible connects through AWS Systems Manager Session Manager. There are no SSH keys, and the SSH port is never open. The only port open to the internet is port 80, for the web page.

**Note on the live page:** The AWS resources for this project were torn down after the work was documented, so the page is no longer online. Follow this README to build your own copy.

## Contents

- [Architecture](#architecture)
- [Repository structure](#repository-structure)
- [Tools and versions](#tools-and-versions)
- [Set up your environment](#set-up-your-environment)
  - [1. Install the Windows tools](#1-install-the-windows-tools)
  - [2. Get the code](#2-get-the-code)
  - [3. Sign in to AWS from PowerShell](#3-sign-in-to-aws-from-powershell)
  - [4. Install the AWS tools in Ubuntu](#4-install-the-aws-tools-in-ubuntu)
  - [5. Install Ansible](#5-install-ansible)
- [Deploy](#deploy)
  - [1. Create the state bucket](#1-create-the-state-bucket)
  - [2. Connect Terraform to the bucket](#2-connect-terraform-to-the-bucket)
  - [3. Create the infrastructure](#3-create-the-infrastructure)
  - [4. Check the connection](#4-check-the-connection)
  - [5. Set up the web server](#5-set-up-the-web-server)
  - [6. Open the page](#6-open-the-page)
  - [Change the page](#change-the-page)
- [How the Terraform code works](#how-the-terraform-code-works)
- [How the Ansible code works](#how-the-ansible-code-works)
- [Security notes](#security-notes)
- [Cost](#cost)
- [Teardown](#teardown)
  - [1. Delete what Terraform built](#1-delete-what-terraform-built)
  - [2. Check that nothing is left](#2-check-that-nothing-is-left)
  - [3. Delete the state bucket](#3-delete-the-state-bucket)
- [Troubleshooting](#troubleshooting)
- [Author](#author)

## Architecture

![Terraform builds the AWS infrastructure, Ansible configures the server through Systems Manager, and visitors reach Nginx on port 80](docs/architecture.png)

1. The code is pushed to GitHub.
2. Terraform keeps its state, which is its record of what it built, in a private S3 bucket.
3. Terraform creates the AWS resources.
4. Ansible finds the server by its tags and opens a private session through Systems Manager. The agent on the server makes the connection outward on port 443, so no incoming port is needed.
5. Ansible passes its temporary files to the server through a second private S3 bucket.
6. Visitors open the page over HTTP on port 80.

## Repository structure

```text
techchallenge3/
├── README.md
├── .gitattributes               # Linux line endings for every text file
├── .gitignore                   # Keeps state, secrets and private values out of Git
├── docs/
│   └── architecture.png
├── terraform/
│   ├── versions.tf              # Terraform and provider versions, S3 backend
│   ├── providers.tf             # AWS Region and default tags
│   ├── variables.tf             # Settings and their default values
│   ├── network.tf               # VPC, subnet, internet gateway, routes
│   ├── security.tf              # Security group rules
│   ├── iam.tf                   # Role for the server
│   ├── s3.tf                    # Bucket for Ansible's temporary files
│   ├── compute.tf               # EC2 instance
│   ├── outputs.tf               # Instance ID, page address, bucket name
│   ├── backend.hcl.example      # Copy to backend.hcl and add your bucket name
│   └── .terraform.lock.hcl      # Exact provider version
└── ansible/
    ├── site.yml                 # The playbook you run
    ├── ansible.cfg              # Ansible settings
    ├── requirements.txt         # Pinned Python tools
    ├── setup.sh                 # Prepares each new Ubuntu terminal
    ├── inventory/
    │   ├── aws_ec2.yml          # Finds the server by its tags
    │   └── group_vars/web.yml   # Connects through Session Manager
    └── roles/web/
        ├── defaults/main.yml    # Page message and website folder
        ├── tasks/main.yml       # Installs and configures Nginx
        ├── handlers/main.yml    # Tests and reloads Nginx after a change
        └── templates/           # Web page and Nginx site settings
```

## Tools and versions

| Tool | Version | Used for |
| --- | --- | --- |
| Terraform | 1.11 or newer, below 2.0 | Creating the AWS resources |
| AWS provider for Terraform | 6.75 or newer 6.x | Connecting Terraform to AWS |
| AWS CLI | 2.32 or newer | Signing in to AWS and running checks |
| Session Manager plugin | Latest | Letting Ansible connect without SSH |
| Python | 3.13 | Running Ansible |
| uv | 0.14.0 | Installing Python and the Ansible tools |
| Ansible | 15.1.0 (ansible-core 2.22.1) | Configuring the server |
| ansible-lint | 26.11.1 | Checking the Ansible code |
| Server | Amazon Linux 2023 on a t3.micro | Running Nginx |

## Set up your environment

These steps are for Windows. You use two terminals:

- **PowerShell** for Git and Terraform.
- **Ubuntu** on WSL (Windows Subsystem for Linux) for Ansible, because Ansible doesn't run directly on Windows.

Each has its own AWS sign-in. On macOS or Linux, use one terminal for everything. Install the AWS CLI and Session Manager plugin versions made for your system.

You also need an AWS account and a user (not the root user) that can manage EC2, VPC, IAM, S3 and Systems Manager. To sign in with `aws login`, the user needs the AWS managed policy `SignInLocalDevelopmentAccess` or the same permissions.

### 1. Install the Windows tools

In PowerShell:

```powershell
winget install Git.Git
winget install Hashicorp.Terraform
winget install Amazon.AWSCLI
wsl --install -d Ubuntu
```

Skip anything you already have. Restart your PC if Windows asks, then open Ubuntu once and create a username and password. Open a new PowerShell window and check the versions:

```powershell
git --version
terraform version
aws --version
```

### 2. Get the code

In PowerShell, from the folder where you keep your projects:

```powershell
git clone https://github.com/FlavaBox/techchallenge3.git
cd techchallenge3
```

Don't create a `techchallenge3` folder first. `git clone` makes it for you.

### 3. Sign in to AWS from PowerShell

```powershell
aws configure set region us-east-1
aws login
aws sts get-caller-identity
```

The last command shows your account number and user. It should not end in `:root`.

### 4. Install the AWS tools in Ubuntu

In PowerShell, still in the `techchallenge3` folder, open Ubuntu:

```powershell
wsl -d Ubuntu
```

Ubuntu opens in the same folder. Install the tools:

```bash
sudo apt update && sudo apt install -y curl unzip pipx
```

Install the AWS CLI and the Session Manager plugin. These downloads are for 64-bit Intel and AMD computers. The brackets make the commands run in a temporary folder:

```bash
(
  cd "$(mktemp -d)"
  curl "https://awscli.amazonaws.com/awscli-exe-linux-x86_64.zip" -o awscliv2.zip
  unzip -q awscliv2.zip
  sudo ./aws/install --update
  curl "https://s3.amazonaws.com/session-manager-downloads/plugin/latest/ubuntu_64bit/session-manager-plugin.deb" -o session-manager-plugin.deb
  sudo dpkg -i session-manager-plugin.deb
)
```

Sign in to AWS. Open the address it prints in your browser, sign in, and paste the code back into Ubuntu:

```bash
aws configure set region us-east-1
aws login --remote
```

Then check that it shows the same account as PowerShell:

```bash
aws sts get-caller-identity
```

### 5. Install Ansible

In Ubuntu:

```bash
pipx install uv==0.14.0
pipx ensurepath
```

Type `exit`, then run `wsl -d Ubuntu` again so that Ubuntu finds `uv`. In the `techchallenge3` folder:

```bash
uv venv --python 3.13 ~/.venvs/tc3
source ~/.venvs/tc3/bin/activate
uv pip install -r ansible/requirements.txt
ansible --version
```

You should see `ansible [core 2.22.1]`. Keep the folder name `~/.venvs/tc3`, because `ansible/setup.sh` uses it.

## Deploy

### 1. Create the state bucket

Terraform needs this bucket before its first run, so you create it by hand. In PowerShell, in the `techchallenge3` folder:

```powershell
$STATE_BUCKET = "tc3-tfstate-$(Get-Random -Minimum 100000 -Maximum 999999)"
aws s3api create-bucket --bucket $STATE_BUCKET --region us-east-1
aws s3api put-bucket-versioning --bucket $STATE_BUCKET --versioning-configuration Status=Enabled
aws s3api put-public-access-block --bucket $STATE_BUCKET --public-access-block-configuration "BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true"
$STATE_BUCKET
```

The last line prints the bucket name. Versioning keeps older copies of the state file, in case one is damaged.

### 2. Connect Terraform to the bucket

```powershell
Copy-Item terraform/backend.hcl.example terraform/backend.hcl
```

Open `terraform/backend.hcl` and replace `<YOUR_STATE_BUCKET_NAME>` with your bucket name. Keep the quotes. Git ignores this file, so the name stays on your PC. Then start Terraform:

```powershell
terraform -chdir=terraform init "-backend-config=backend.hcl"
```

You should see `Terraform has been successfully initialized!`

### 3. Create the infrastructure

```powershell
terraform -chdir=terraform plan "-out=tfplan"
terraform -chdir=terraform apply tfplan
```

The plan should say `15 to add`. Read it before you run the second command, which starts the [costs](#cost). When it finishes, wait until the server has started:

```powershell
$INSTANCE_ID = terraform -chdir=terraform output -raw instance_id
aws ec2 wait instance-status-ok --instance-ids $INSTANCE_ID
aws ssm describe-instance-information --filters "Key=InstanceIds,Values=$INSTANCE_ID" --query "InstanceInformationList[].PingStatus" --output text
```

The last command should print `Online`. If it prints nothing, wait two minutes and try again.

### 4. Check the connection

In Ubuntu, in the `techchallenge3` folder. Run the first line again whenever you open a new Ubuntu terminal:

```bash
source ansible/setup.sh
ansible-inventory --graph
ansible web -m ansible.builtin.ping
```

You should see `Ready. Ansible bucket found.`, then `techchallenge3-web` under `@web`, then `ping: pong`.

### 5. Set up the web server

```bash
ansible-playbook ansible/site.yml
```

The first run ends with `ok=9 changed=6 unreachable=0 failed=0`. Run the same command again and you should see `ok=7 changed=0`. Nothing changes, because the server is already set up correctly.

### 6. Open the page

In PowerShell:

```powershell
terraform -chdir=terraform output web_url
```

Open that address in your browser, without the quotes. Use `http://`, because the server has no HTTPS. You should see **Hello, World!**

### Change the page

Edit `web_message` in `ansible/roles/web/defaults/main.yml`, then run the playbook again. Only the page changes.

To check the code before you run it:

```bash
ansible-playbook ansible/site.yml --syntax-check
(cd ansible && ansible-lint --offline)
```

## How the Terraform code works

| File | What it does |
| --- | --- |
| `versions.tf` | Sets the allowed Terraform and AWS provider versions. Stores the state in S3, encrypted, with a lock that stops two runs from changing it at the same time. The bucket name is left out and comes from `backend.hcl`. |
| `providers.tf` | Works in us-east-1 and adds the tags `Project`, `Environment` and `ManagedBy` to every resource that supports tags. |
| `variables.tf` | Holds the settings, such as the Region, network ranges and server size, so each one is changed in one place. |
| `network.tf` | Creates the VPC (a private network), one public subnet, an internet gateway and the route between them. It picks an Availability Zone that offers the chosen server size. |
| `security.tf` | Allows HTTP in on port 80, and HTTPS out on port 443 for Systems Manager, S3 and package downloads. Everything else is blocked. |
| `iam.tf` | Creates a role that only EC2 can use, with the AWS managed policy that Systems Manager needs. |
| `s3.tf` | Creates the private bucket Ansible uses to pass files to the server. Files left in it are deleted after one day. |
| `compute.tf` | Creates the EC2 instance from the current Amazon Linux 2023 image, with an encrypted disk. The `Role = web` tag is how Ansible finds it. `ignore_changes` stops a newer image from replacing a running server. |
| `outputs.tf` | Prints the instance ID, the page address and the bucket name. |

## How the Ansible code works

| File | What it does |
| --- | --- |
| `ansible.cfg` | Points to the inventory and makes the output easier to read. |
| `inventory/aws_ec2.yml` | A dynamic inventory. It asks AWS for running servers with the tag `Project = techchallenge3` and puts those with `Role = web` in the `web` group. No ID or IP address is written in the code. |
| `inventory/group_vars/web.yml` | Tells Ansible to connect through Session Manager and which bucket to use. |
| `setup.sh` | Turns on the Python environment and finds the bucket name, so the name isn't stored in Git. |
| `site.yml` | Runs the `web` role as root, then opens the page on the server and fails if the message isn't there. |

The `web` role does the work, in this order:

1. Install Nginx.
2. Create the website folder, `/var/www/techchallenge3`.
3. Add the web page from the template `index.html.j2`, with `web_message` filled in.
4. Add the Nginx settings from the template `site.conf.j2`. They serve the page on port 80 and hide the Nginx version.
5. Start Nginx now and at every boot.

If the Nginx settings change, two handlers run. The first tests the new settings and the second reloads Nginx. If the test fails, the reload doesn't happen, so a working site stays up.

## Security notes

- **No SSH.** There is no key pair and port 22 is closed. Access to the server is controlled by AWS sign-ins.
- **Limited role.** The server's role has only the AWS managed policy `AmazonSSMManagedInstanceCore`. It has no access of its own to the S3 buckets. Ansible gives it temporary links to the files it needs.
- **Temporary sign-ins.** `aws login` gives short-lived credentials, so no access keys are saved.
- **Private storage.** Both buckets block public access, and S3 encrypts what they hold.
- **Safer server settings.** The disk is encrypted, and the server requires IMDSv2, the safer way for programs on the server to read its AWS credentials.
- **Nothing private in Git.** State, saved plans, `backend.hcl`, `*.tfvars` and key files are ignored. Never commit an account ID, IP address or bucket name.

This is a learning project. A company would usually also:

- Use HTTPS with a domain name and a certificate.
- Put a load balancer in front of several servers, in private subnets.
- Run Terraform and Ansible from a pipeline, with a review before each change. The Ansible project doesn't support WSL for production use.

## Cost

In us-east-1, this costs about **$0.40 a day** while the server exists, before any free credits:

| Item | About, per day |
| --- | --- |
| t3.micro server | $0.25 |
| Public IPv4 address | $0.12 |
| 8 GB disk | $0.02 |
| S3 storage and requests | Less than $0.01 |

Prices can change. The network, security group, IAM role and Session Manager add no cost.

## Teardown

### 1. Delete what Terraform built

In PowerShell, in the `techchallenge3` folder:

```powershell
terraform -chdir=terraform destroy
```

Check the list, then type `yes`. You should see `Destroy complete! Resources: 15 destroyed.`

### 2. Check that nothing is left

```powershell
aws ec2 describe-instances --filters "Name=tag:Project,Values=techchallenge3" --query "Reservations[].Instances[].State.Name" --output text
aws ec2 describe-vpcs --filters "Name=tag:Project,Values=techchallenge3" --query "Vpcs[].VpcId" --output text
aws s3api list-buckets --prefix techchallenge3-ansible- --query "Buckets[].Name" --output text
```

The first command prints `terminated` or nothing. A deleted server stays in the list for about an hour and costs nothing. The other two print nothing, or `None`.

### 3. Delete the state bucket

Do this only after step 1 has finished, because Terraform needs the state to know what to delete. The bucket keeps old versions, so empty it first:

1. In the AWS console, open **S3** and select your state bucket.
2. Choose **Empty**, type `permanently delete`, and choose **Empty**.
3. Go back to the bucket list, select the bucket and choose **Delete**. Type its name and choose **Delete bucket**.

Check AWS Billing the next day to confirm that the charges stopped.

## Troubleshooting

### Setup

| Problem | Cause and fix |
| --- | --- |
| `terraform` or `aws` isn't recognized after you install it | The terminal was open before the install. Close PowerShell and open it again. |
| There is a `techchallenge3` folder inside another one | The repository was cloned inside a folder with the same name. Delete the extra copy and clone again from the parent folder. |
| You forgot your Ubuntu password | In PowerShell, run `wsl -d Ubuntu -u root passwd <YOUR_UBUNTU_USERNAME>` to set a new one. |
| `uv` isn't found in Ubuntu | `pipx ensurepath` works only in a new terminal. Type `exit`, then run `wsl -d Ubuntu` again. |
| `aws login` isn't a valid command | The AWS CLI is older than 2.32. Install the current version. |
| `aws login` says access denied | The AWS user needs the managed policy `SignInLocalDevelopmentAccess`. |
| An AWS command says the session has expired | Run `aws login` in PowerShell or `aws login --remote` in Ubuntu. Each has its own sign-in. |

### Terraform

| Problem | Cause and fix |
| --- | --- |
| `terraform init` says `No positional arguments are expected` | PowerShell splits the option at the dot unless it is in quotes. Type it as `"-backend-config=backend.hcl"`. |
| `terraform init` says the bucket doesn't exist or access is denied | Check the bucket name in `terraform/backend.hcl`, and that you're signed in to the account that owns the bucket. |
| `terraform apply` stops partway | Read the error and fix the cause, then run plan and apply again. Terraform remembers what it already created. |
| Terraform says the saved plan is stale | Something changed after you saved the plan. Run the plan command again, then apply. |

### Ansible and the web page

| Problem | Cause and fix |
| --- | --- |
| `setup.sh` says `Ansible bucket not found` | Check that Ubuntu is signed in to the same AWS account as PowerShell, and that `terraform apply` finished. |
| Ansible finds no servers, or ignores `ansible.cfg` | Run `source ansible/setup.sh` in this terminal. On a Windows drive, Ansible skips `ansible.cfg` unless its location is set, and the script does that. |
| Ansible can't connect to the server | A new server needs a few minutes. Check that Systems Manager shows it as `Online`, as in [Create the infrastructure](#3-create-the-infrastructure). |
| Warnings about DSA or deprecated callbacks | They come from Ansible's own tools and are harmless. |
| The page doesn't load | Use `http://`, not `https://`. If the server was stopped and started, its IP address changed. Run `terraform -chdir=terraform apply -refresh-only`, type `yes`, then get the address again. |

## Author

Steven Burney (GitHub: [FlavaBox](https://github.com/FlavaBox))
