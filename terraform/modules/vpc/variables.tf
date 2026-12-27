variable "subnet" {
  type = map(object({
    cidr     = string
    az_index = number
  }))
}

variable "vpc_cidr" {
  type = string
}