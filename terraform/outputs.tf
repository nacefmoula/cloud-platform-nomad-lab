# ==========================================================
# Virtual Machines
# ==========================================================

output "virtual_machines" {

  description = "Information about all virtual machines."

  value = {

    for name, vm in module.vm :

    name => {

      hostname    = vm.hostname
      domain_id   = vm.domain_id
      volume_id   = vm.volume_id
      volume_name = vm.volume_name

    }

  }

}
