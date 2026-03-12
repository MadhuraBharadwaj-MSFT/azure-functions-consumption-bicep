# Development Notes — What Worked, What Didn't

## The Problem

Creating a Linux Consumption Plan (Y1) Azure Function App with Node.js 22 in an organization that enforces `allowSharedKeyAccess: false` on all storage accounts.

## Approaches Tried

### 1. Azure CLI Script (❌ Failed)

Based on the [Azure Samples CLI script](https://github.com/Azure-Samples/azure-cli-samples/blob/master/azure-functions/create-function-app-consumption/create-function-app-consumption.sh).

**Issues with the original script:**
1. Uses deprecated `--functions-version 4` (should be `--functions-version 2` for runtime v4)
2. Wrong `--runtime-version` for Node.js 22
3. Missing `--os-type Linux`
4. No handling for org policy blocking `allowSharedKeyAccess`
5. CLI uses shared keys internally → 403 Forbidden when creating file shares

**Attempted fixes:**
- Creating storage separately with `--allow-shared-key-access false` → CLI's `az functionapp create` still uses shared keys internally to create the content share → **403**
- Using `--deployment-storage-auth-type SystemAssignedIdentity` → Only works with Flex Consumption plan, not Y1

### 2. Flex Consumption Plan (⏭️ Skipped)

The `--deployment-storage-auth-type SystemAssignedIdentity` flag only works with Flex Consumption. User opted to stay with Y1 Consumption.

### 3. azd + Bicep (✅ Infrastructure Provisioned Successfully)

Reverse-engineered a working Y1 consumption app deployed by azd in the same subscription, then replicated the pattern:
- ARM/Bicep bypasses the CLI's internal shared-key operations
- Managed identity + RBAC roles replace connection strings
- Only 4 app settings needed

### 4. Code Deployment Challenges

| Method | Result |
|--------|--------|
| `azd deploy` | ❌ Excludes `node_modules` from zip → functions don't register |
| `azd deploy` + Oryx build settings | ❌ Oryx needs content share → needs shared keys → fails silently |
| `azd deploy` + `WEBSITE_RUN_FROM_PACKAGE=1` | ❌ Requires `WEBSITE_CONTENTAZUREFILECONNECTIONSTRING` → shared keys |
| `func azure functionapp publish` | ❌ "Error creating a Blob container reference" — needs shared key storage |
| `az functionapp deploy --type zip` | ❌ "This API isn't available in this environment yet!" (OneDeploy not available on Consumption) |
| `az functionapp deployment source config-zip` | ❌ "Azure CLI does not support this deployment path" |
| Kudu zipdeploy REST API | ❌ 400 Bad Request |

**Root cause:** All standard deployment mechanisms assume either shared key access or `WEBSITE_RUN_FROM_PACKAGE` (which itself needs shared keys for the content share).

## What Works for Infrastructure

The Bicep template in this repo reliably provisions all infrastructure. The key insight is that ARM/Bicep creates resources declaratively without the client-side shared-key operations that the CLI performs.

## Deployment Workarounds

For code deployment in a `allowSharedKeyAccess: false` environment, consider:
1. **Temporarily enable shared keys** → deploy → disable (if org policy allows exemptions)
2. **Azure Portal upload** via Advanced Tools (Kudu)
3. **GitHub Actions / Azure Pipelines** with the Azure Functions Action (uses publish profile or RBAC)
4. **Wait for tooling updates** — Azure Functions team is working on first-class identity-based deployment

## Region Notes

- East US had **zero Dynamic VM quota** (`InternalSubscriptionIsOverQuotaForSku`)
- East US 2 worked fine
- Always check quota before deploying: `az vm list-usage --location <region> -o table | findstr Dynamic`
