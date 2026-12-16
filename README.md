# AWS Web Server with Terraform

A small Infrastructure as Code project. Terraform builds a complete public network on AWS and launches an EC2 web server in it. A single `terraform destroy` removes everything.

Region: `ap-south-1` (Mumbai) | Terraform provider: `hashicorp/aws` 6.75.0

## What it builds

| Resource | Terraform type | Purpose |
|---|---|---|
| VPC `10.0.0.0/16` | `aws_vpc` | The private network |
| Public subnet `10.0.0.0/24` | `aws_subnet` | One availability zone, public IPs on launch |
| Internet gateway | `aws_internet_gateway` | The VPC's door to the internet |
| Route table | `aws_route_table` | Route `0.0.0.0/0` to the internet gateway |
| Route table association | `aws_route_table_association` | Makes the subnet public |
| Security group | `aws_security_group` | Firewall for the server |
| Ingress rule | `aws_vpc_security_group_ingress_rule` | HTTP (port 80) from anywhere |
| Egress rule | `aws_vpc_security_group_egress_rule` | All outbound traffic |
| EC2 instance | `aws_instance` | `t3.micro` Ubuntu server that installs nginx on first boot |

Two data sources look up existing information (they create nothing):

- `aws_availability_zones` picks the availability zone.
- `aws_ami` finds the newest Ubuntu 24.04 image from Canonical.

## Architecture

```
Internet
   |
   v
Internet gateway
   |
   v
Route table  (0.0.0.0/0 -> internet gateway)
   |  associated with
   v
VPC 10.0.0.0/16
   |
   +-- Public subnet 10.0.0.0/24 (ap-south-1a)
          |
          +-- EC2 t3.micro (Ubuntu 24.04 + nginx)
                 |
                 +-- Security group: port 80 in from anywhere, all traffic out
```

For a request to reach the server, four things must all allow it: the route, a public IP on the instance, the security group, and the network ACL (the VPC default, which allows all).

## Inputs and outputs

| Name | Kind | Description |
|---|---|---|
| `instance_type` | variable | EC2 instance size, default `t3.micro` |
| `output_value` | output | Public IP address of the web server |

## Prerequisites

- Terraform installed (tested with 1.17.2)
- AWS CLI v2, configured with `aws configure`
- An AWS IAM user with permission to manage EC2 and VPC resources
- **No credentials are stored in this repository.** They live only in `~/.aws/credentials` on your machine.

## Usage

Run all commands inside the `terraform/` folder.

```bash
terraform init      # download the AWS provider
terraform plan      # preview what will be created
terraform apply     # build it (type yes after reading the plan)
terraform output    # print the public IP
terraform destroy   # remove everything
```

After `apply`, wait about a minute for the first boot to finish, then open `http://<public ip>` in a browser. You should see the nginx welcome page.

## Screenshots

![nginx welcome page served from the EC2 instance](images/nginx-page.png)

![terraform apply output with the public IP](images/terraform-apply.png)
: Re-running apply on an unchanged setup changes nothing, and prints the public IP.

![VPC resource map](images/vpc-details-sanitized.jpg), Resource map of the VPC created by Terraform.".

## Cost and cleanup

A `t3.micro` instance is billed while it runs. Run `terraform destroy` when you finish. It removes all nine resources, including the instance's disk.

## Security notes

- The security group allows only HTTP in. There is no SSH rule and no key pair.
- `terraform.tfstate`, `.terraform/`, `*.tfvars`, `*.pem` and saved plan files are excluded by `.gitignore`. The state file can contain sensitive values and must never be committed.
- `.terraform.lock.hcl` is committed so everyone uses the same provider version.

## What I learned

- Read `terraform plan` before every `apply`. `+` creates, `~` changes in place, `-` destroys, and `-/+` destroys and recreates.
- Some changes force replacement (a VPC's CIDR block, a subnet's availability zone), while others, like tags, are updated in place.
- Terraform works out the build order from references such as `aws_vpc.aws_vpc_lab.id`.
- The state file is Terraform's memory. It only manages what it created, and leaves other resources alone.
- A `data` block reads existing information, and a `resource` block creates something.
- User data runs only once, at first boot, so the script must be right before the first apply.
- A passing `plan` does not prove AWS will accept every value, because some errors only appear at `apply`.

## Problems I hit and fixed

| Problem | Cause | Fix |
|---|---|---|
| `Reference to undeclared resource` | Used an example's resource name instead of my own | Reference the local name from my own file |
| Security group not accepted for the instance | Used `security_groups` (names) in a custom VPC | Use `vpc_security_group_ids` with the group's ID |
| nginx not installed | Install ran before `apt-get update`, and `update` was given an argument | Run `apt-get update` first, with no arguments |
| `instance_type` rejected | Wrote the variable reference in quotes | References are written without quotes |
| `terraform destroy` did nothing | Ran it in the parent folder | Run Terraform in the folder with the `.tf` files |

## Next steps

- Move the Terraform state to an S3 bucket with locking
- Split the code into reusable modules
- Deploy an application automatically from GitHub Actions

## CI: Terraform plan on every push

A GitHub Actions workflow (`.github/workflows/terraform-plan.yml`) runs on every push to `main`, and can also be started manually. It checks the Terraform code and shows what would change in AWS. It never applies anything.

Steps: checkout, assume an AWS role, `terraform fmt -check`, `init`, `validate`, `plan`.

![GitHub Actions run: all steps green, AWS identity shown as the assumed role](images/github-actions-plan.png)

*A successful run. The "Who am I" step shows the job is using the `github-terraform-plan-role` role, not a stored access key. The account number is hidden.*

## How the pipeline logs in to AWS (OIDC)
- No AWS access keys are stored in GitHub. GitHub gives each run a short-lived identity token, and AWS exchanges it for temporary credentials.
- The role's trust policy only accepts tokens from this repository's `main` branch.
- The role is deliberately limited (least privilege): it can read EC2 information and read and write the Terraform state in S3, but it cannot create or delete resources. A mistake in the workflow cannot change the infrastructure.
- The plan takes the S3 state lock while it runs and releases it afterwards, so it cannot collide with a plan or apply from my laptop.

## Remote state: S3 bucket, versioning and locking

Terraform state is stored in S3 instead of on my laptop, so a second machine or the CI pipeline sees the same state.

- **Bucket:** `suraj-tfstate-bucket` (Mumbai), created by hand in the console, not by Terraform. The state bucket has to exist before Terraform can use it, so it can't be built by the same configuration.
- **State key:** `aws-deploy-project/terraform.tfstate`.
- **Versioning:** turned on, so every change to the state keeps an older copy that can be restored if the file is damaged or overwritten.
- **Locking:** `use_lockfile = true` makes Terraform create a `.tflock` object in the bucket while a run is in progress, so two runs can't change the state at the same time. The lock object disappears when the run ends.
- **Delete behaviour:** in a versioned bucket a normal delete only adds a *delete marker*. The old versions remain. Removing a version permanently needs its version ID.
- **Security:** public access is blocked, the bucket is encrypted, and the state file is never committed to Git because it can contain secrets.
- **Access:** my IAM user and the CI role get only the S3 permissions they need: list the bucket, and read, write and delete objects in it.

![S3 versions: state file versions, a lock file and a delete marker](images/s3-versions.png)

*S3 with "Show versions" on: older state versions, the lock file and a delete marker.*