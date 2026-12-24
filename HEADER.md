<!--
  Keep the title and badges OUTSIDE the centered <div>: the Terraform Registry's markdown renderer
  does not parse markdown inside an HTML block, so a # heading or [![badge]] in the div renders as
  literal text on the registry. Only the logo (HTML) goes in the div.
-->
<div align="center">
  <a href="https://libredevops.org">
    <picture>
      <source media="(prefers-color-scheme: dark)" srcset="https://libredevops.org/assets/libre-devops-white.png">
      <img alt="Libre DevOps" src="https://libredevops.org/assets/libre-devops-black.png" width="300">
    </picture>
  </a>
</div>

# Terraform Azure Flexible Orchestration VM Scale Sets

Flexible-orchestration virtual machine scale sets, Linux or Windows per entry, with the image
catalog, Spot capacity, mixed-size sku profiles, and rolling upgrades first-class.

[![CI](https://github.com/libre-devops/terraform-azurerm-flexible-orchestration-vm-scale-sets/actions/workflows/ci.yml/badge.svg)](https://github.com/libre-devops/terraform-azurerm-flexible-orchestration-vm-scale-sets/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/libre-devops/terraform-azurerm-flexible-orchestration-vm-scale-sets?sort=semver&label=release)](https://github.com/libre-devops/terraform-azurerm-flexible-orchestration-vm-scale-sets/releases/latest)
[![Terraform Registry](https://img.shields.io/badge/registry-libre--devops-7B42BC?logo=terraform&logoColor=white)](https://registry.terraform.io/namespaces/libre-devops)
[![License](https://img.shields.io/github/license/libre-devops/terraform-azurerm-flexible-orchestration-vm-scale-sets)](./LICENSE)

---

## Overview

Flexible-orchestration scale sets (`azurerm_orchestrated_virtual_machine_scale_set`) keyed by name.
Each entry is Linux or Windows by which `os_profile` configuration it sets; for the uniform
orchestration mode use the
[`uniform-linux`](https://github.com/libre-devops/terraform-azurerm-linux-uniform-orchestration-vm-scale-sets)
/ [`uniform-windows`](https://github.com/libre-devops/terraform-azurerm-windows-uniform-orchestration-vm-scale-sets)
siblings.

What the module adds over the bare resource:

- **Sensible secure defaults**: SSH-only Linux (password auth is an explicit, checked opt-out),
  zone-redundant with `platform_fault_domain_count = 1` (max spreading, the recommended flexible
  value), and managed boot diagnostics. No identity by default: Azure takes user-assigned
  identities only on a flexible orchestration scale set, so `identity` takes
  `{ type = "UserAssigned", identity_ids = [...] }` and refuses `SystemAssigned`.
- **The image catalog**: `source_image_simple = "Ubuntu2404"` instead of a
  publisher/offer/sku hunt, marketplace-verified entries for both OSes, with plans (Rocky) flowing
  into the `plan` block and `accept_marketplace_agreement` handling the terms, deduplicated across
  scale sets. `source_image_reference` and `source_image_id` remain first-class.
- **Ergonomics with full coverage**: single NIC and single ip configuration are primary
  automatically; `user_data` is base64-encoded for you; a mixed-size `sku_profile` forces
  `sku_name = "Mix"` as Azure demands. Spot (with `priority_mix`), rolling upgrades, automatic
  instance repair, extensions, Key Vault secrets, and private-link-era NIC options are all exposed.
- **Plan-time truth**: exactly one OS configuration, exactly one image source, `sku_name` XOR
  `sku_profile`, Spot-only fields on Spot, SSH keys on SSH-only Linux, and unambiguous primary
  NICs are all validated; `check` blocks flag password-auth opt-ins and instance repair without an
  Application Health extension.

The resource group is passed by id and parsed. Note the orchestrated resource does not expose
Trusted Launch settings in the current provider; the uniform siblings default secure boot and vTPM
on.

## Usage

```hcl
module "flex_vmss" {
  source  = "libre-devops/flexible-orchestration-vm-scale-sets/azurerm"
  version = "~> 5.0"

  resource_group_id = module.rg.ids["rg-ldo-uks-prd-001"]
  location          = "uksouth"
  tags              = module.tags.tags

  scale_sets = {
    "vmssldouksprd001" = {
      sku_name  = "Standard_D2lds_v6"
      instances = 2

      source_image_simple = "Ubuntu2404"

      os_profile = {
        linux = {
          admin_username = "azureuser"
          admin_ssh_keys = [{ public_key = var.admin_public_key }]
        }
      }

      network_interfaces = {
        "nic" = {
          ip_configurations = {
            "internal" = {
              subnet_id                              = module.network.subnet_ids["snet-app-vnet-ldo-uks-prd-001"]
              load_balancer_backend_address_pool_ids = [module.private_lb.backend_pool_ids["lbi-ldo-uks-prd-001/app"]]
            }
          }
        }
      }
    }
  }
}
```

## Upgrading from 5.0.x to 5.1.0

**Identity.** `identity` takes the same shape as in the other libre-devops modules. A flexible
orchestration scale set takes user-assigned identities only, so there is still no identity by
default and nothing changes for a scale set that leaves `identity` unset. When `identity` is set,
`type` is now required: a 5.0.x call that set only `identity_ids` adds this line to it:

```hcl
type = "UserAssigned"
```

`identity_ids` is a list rather than a set, `identity = { type = "None" }` is accepted and means no
identity, and the plan refuses `SystemAssigned`, a `UserAssigned` type without `identity_ids`, and
`identity_ids` with `None`.

## Upgrading from 4.x

This release needs azurerm `>= 5.0.0, < 6.0.0`. azurerm 5 registers no resource providers by
default, so the calling stack's provider block should list what it needs, for example
`resource_providers_to_register = ["Microsoft.Compute", "Microsoft.Network"]`.

azurerm 5 renamed three arguments of the orchestrated scale set that this module exposes, and two
input keys follow them:

| 4.x | 5.x |
|-----|-----|
| `os_profile.windows.enable_automatic_updates` | `os_profile.windows.automatic_updates_enabled`, still `true` by default |
| `data_disks[*].ultra_ssd_disk_iops_read_write` | `data_disks[*].disk_iops_read_write` |
| `data_disks[*].ultra_ssd_disk_mbps_read_write` | `data_disks[*].disk_mbps_read_write` |

Terraform would normally drop an object key the type does not declare without an error, so a scale
set still setting an old key would quietly lose it. The module therefore still declares the old
keys, only to fail the plan with a message naming the new one when one is set. The network
interface keys were already `accelerated_networking_enabled` and `ip_forwarding_enabled`; they now
reach the provider arguments of the same names.

## Examples

- [`examples/minimal`](./examples/minimal) - one Linux scale set, one instance, catalog image,
  module defaults.
- [`examples/complete`](./examples/complete) - a Linux set on a private load balancer pool with an
  Application Health extension, automatic instance repair, termination notification, a data disk,
  and user_data, plus a Windows set. Spot and mixed-size sku profiles are covered by the mocked
  tests (legal to apply, hostage to capacity in a short-lived E2E).

## Terraform policy

[`policies`](./policies) holds [Terraform policies](https://developer.hashicorp.com/terraform/policy) for
the resources this module manages. In an HCP Terraform or Terraform Enterprise policy set they check
every plan, whichever module or resource block a resource comes from.

| Policy | Resource | What it asks for |
|--------|----------|------------------|
| `linux_ssh_keys_only` | `azurerm_orchestrated_virtual_machine_scale_set` | Set `disable_password_authentication` to true in `linux_configuration` and use `admin_ssh_key`, so that nobody can get in by guessing a password. |
| `windows_automatic_updates_on` | `azurerm_orchestrated_virtual_machine_scale_set` | Set `automatic_updates_enabled` to true and `patch_mode` to AutomaticByOS or AutomaticByPlatform in `windows_configuration`, so that security updates are installed without anybody asking. Ignore this if you patch the instances another way. |

They warn and never stop a run, and the module works the same without them. To use them, copy the
folder at a release tag into the repository behind your policy set, and raise `enforcement_level` on
the ones that should stop a run. They need Terraform 1.17 or later. `just policy` checks them with
[`tfpolicy`](https://developer.hashicorp.com/terraform/policy/install), and the
[Terraform policy standards](https://libredevops.org/docs/documents/terraform-policy-standards) say how
they are written.

## Developing

Local work needs **PowerShell 7+** and **[`just`](https://github.com/casey/just)**, because the recipes
wrap the [LibreDevOpsHelpers](https://www.powershellgallery.com/packages/LibreDevOpsHelpers)
PowerShell module (the same engine the `libre-devops/terraform-azure` action runs in CI). Install
just with `brew install just`, or `uv tool add rust-just` then `uv run just <recipe>`.

Run `just` to list recipes: `just update-ldo-pwsh` (install or force-update LibreDevOpsHelpers from
PSGallery), `just validate`, `just scan` (Trivy only), `just pwsh-analyze` (PSScriptAnalyzer only),
`just plan`, `just apply`, `just destroy`, `just e2e`, `just test`, `just policy` (the Terraform
policies and their tests; needs tfpolicy), and `just docs` (the plan/apply/destroy recipes mirror
the action, including the storage firewall dance; `just e2e` applies an example then always
destroys it, defaulting to `minimal`, so nothing is left running). Releasing is also `just`:
`just increment-release [patch|minor|major]` bumps, tags, and publishes a GitHub release, and the
Terraform Registry picks up the tag.

## Security scan exceptions

This module is scanned with [Trivy](https://github.com/aquasecurity/trivy); HIGH and CRITICAL
findings fail the build. Any waiver is a deliberate, reviewed decision, never a way to quiet a
finding that should be fixed. Waivers live in [`.trivyignore.yaml`](./.trivyignore.yaml) (the
machine-applied source of truth, passed to Trivy with `--ignorefile`) and are mirrored in the table
below so the reason is auditable.

| Trivy ID | Resource | Finding | Justification |
|----------|----------|---------|---------------|
| _None_   |          |         |               |

To add an exception: add an entry to `.trivyignore.yaml` (`id`, optional `paths` to scope it, and a
`statement` recording why), then add a matching row here. Where the finding is out of this module's
scope, point the justification at the Libre DevOps module that does address it (for example the
private-endpoint module). Both the file and this table are reviewed in the pull request.

## Reference

The Requirements, Providers, Inputs, Outputs, and Resources below are generated by `terraform-docs`.
