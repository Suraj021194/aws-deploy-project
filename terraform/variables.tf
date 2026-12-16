variable "subnet" {
    type = map(object({
        cidr = string
        az_index = number
    }))
    default = {
        a = { cidr = "10.0.0.0/24", az_index=0 }
        b = { cidr = "10.0.1.0/24", az_index=1 }
    }
}