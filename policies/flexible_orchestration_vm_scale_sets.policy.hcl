# The secure defaults of this module's scale sets, Linux and Windows. In an HCP Terraform or Terraform
# Enterprise policy set they check every azurerm_orchestrated_virtual_machine_scale_set in a plan,
# whichever module or resource block it comes from.
policy {
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = ">= 5.0.0, < 6.0.0"
    }
  }
}

resource_policy "azurerm_orchestrated_virtual_machine_scale_set" "linux_ssh_keys_only" {
  enforcement_level = "advisory"

  locals {
    # A Windows scale set has no linux_configuration, so there is nothing to judge and it passes.
    keys_only = core::alltrue([
      for profile in attrs.os_profile : core::alltrue([
        for linux in profile.linux_configuration : linux.disable_password_authentication == true
      ])
    ])
  }

  enforce {
    condition     = local.keys_only
    error_message = "Set disable_password_authentication to true in linux_configuration and use admin_ssh_key, so that nobody can get in by guessing a password."
  }
}

resource_policy "azurerm_orchestrated_virtual_machine_scale_set" "windows_automatic_updates_on" {
  enforcement_level = "advisory"

  locals {
    # A Linux scale set has no windows_configuration, so there is nothing to judge and it passes.
    updates_on = core::alltrue([
      for profile in attrs.os_profile : core::alltrue([
        for windows in profile.windows_configuration : windows.automatic_updates_enabled == true || windows.patch_mode == "AutomaticByPlatform"
      ])
    ])
  }

  enforce {
    condition     = local.updates_on
    error_message = "Set automatic_updates_enabled to true and patch_mode to AutomaticByOS or AutomaticByPlatform in windows_configuration, so that security updates are installed without anybody asking. Ignore this if you patch the instances another way."
  }
}
