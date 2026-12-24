policytest {
  targets = ["flexible_orchestration_vm_scale_sets.policy.hcl"]
}

# What the module builds for a Linux scale set when only the required inputs are given.
resource "azurerm_orchestrated_virtual_machine_scale_set" "module_defaults" {
  attrs = {
    os_profile = [{
      linux_configuration   = [{ disable_password_authentication = true }]
      windows_configuration = []
    }]
  }
}

# And for a Windows one. The module leaves patch_mode out, which azurerm makes AutomaticByOS.
resource "azurerm_orchestrated_virtual_machine_scale_set" "windows_module_defaults" {
  attrs = {
    os_profile = [{
      linux_configuration = []
      windows_configuration = [{
        automatic_updates_enabled = true
        patch_mode                = "AutomaticByOS"
      }]
    }]
  }
}

# Azure installs the updates, so Windows Update need not.
resource "azurerm_orchestrated_virtual_machine_scale_set" "windows_patched_by_azure" {
  attrs = {
    os_profile = [{
      linux_configuration = []
      windows_configuration = [{
        automatic_updates_enabled = false
        patch_mode                = "AutomaticByPlatform"
      }]
    }]
  }
}

# A scale set that only groups existing VMs has no os_profile.
resource "azurerm_orchestrated_virtual_machine_scale_set" "no_os_profile" {
  attrs = {
    os_profile = []
  }
}

resource "azurerm_orchestrated_virtual_machine_scale_set" "linux_passwords_allowed" {
  expect_failure = true
  attrs = {
    os_profile = [{
      linux_configuration   = [{ disable_password_authentication = false }]
      windows_configuration = []
    }]
  }
}

resource "azurerm_orchestrated_virtual_machine_scale_set" "windows_patched_by_hand" {
  expect_failure = true
  attrs = {
    os_profile = [{
      linux_configuration = []
      windows_configuration = [{
        automatic_updates_enabled = false
        patch_mode                = "Manual"
      }]
    }]
  }
}
