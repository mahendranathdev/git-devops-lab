terraform {
  required_version = ">= 1.3.0"
}

variable "subnet_numbers" {
  type    = map(number)
  default = { public_a = 1, public_b = 2, app_a = 11, app_b = 12, db_a = 21, db_b = 22 }

  validation {
    condition = (
      length(var.subnet_numbers) == 6 &&
      length(distinct(values(var.subnet_numbers))) == 6 &&
      alltrue([for n in values(var.subnet_numbers) : n >= 0 && n < 256 && floor(n) == n])
    )
    error_message = "Supply six distinct integers from 0 through 255."
  }
}

output "subnets" {
  value = { for name, n in var.subnet_numbers : name => cidrsubnet("10.20.0.0/16", 8, n) }
}
