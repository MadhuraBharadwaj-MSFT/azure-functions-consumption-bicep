# Azure Functions Consumption Plan (Y1) — Bicep + azd

A tried-and-tested Bicep template for deploying an Azure Function App on a **Linux Consumption Plan (Y1 Dynamic)** with **identity-based storage** (no shared keys).

## Why this template?

In organizations where Azure Policy enforces `allowSharedKeyAccess: false` on storage accounts, the standard `az functionapp create` CLI command **fails** because it internally uses shared keys to create file shares. This template bypasses that limitation by:

1. Creating storage with `allowSharedKeyAccess: false` (policy-compliant)
2. Using a **SystemAssigned managed identity** on the function app
3. Assigning **4 RBAC roles** on the storage account so the function runtime can operate via identity
4. Using `AzureWebJobsStorage__accountName` instead of a connection string

## Architecture

| Resource | Details |
|----------|---------|
| **Storage Account** | StorageV2, Standard_LRS, `allowSharedKeyAccess: false`, TLS 1.2 |
| **App Service Plan** | Y1 Dynamic (Linux Consumption) |
| **Function App** | `kind: functionapp,linux`, Node.js 22, SystemAssigned identity |
| **RBAC** | Storage Blob Data Owner, Storage Account Contributor, Storage Queue Data Contributor, Storage Table Data Contributor |

## Prerequisites

- [Azure Developer CLI (azd)](https://learn.microsoft.com/azure/developer/azure-developer-cli/install-azd)
- [Azure CLI](https://learn.microsoft.com/cli/azure/install-azure-cli)
- [Node.js 22+](https://nodejs.org/)
- An Azure subscription

## Quick Start

```bash
# Clone this repo
git clone https://github.com/madhurabharadwaj-msft/azure-functions-consumption-bicep.git
cd azure-functions-consumption-bicep

# Install function dependencies
cd src && npm install && cd ..

# Login to Azure
azd auth login

# Initialize environment and deploy infrastructure
azd env new my-func-app
azd provision
```

> **Note on code deployment:** `azd deploy` may exclude `node_modules` from the zip package, causing functions not to register. Use [Azure Functions Core Tools](https://learn.microsoft.com/azure/azure-functions/functions-run-local) for code deployment:
>
> ```bash
> cd src
> func azure functionapp publish <function-app-name> --javascript
> ```
>
> If `func publish` also fails (identity-based storage blocking blob upload), deploy via the Azure Portal's **Advanced Tools (Kudu)** or use `az rest` to push a zip containing `node_modules`.

## Project Structure

```
├── azure.yaml                  # azd project configuration
├── infra/
│   ├── main.bicep              # Subscription-scoped orchestrator
│   ├── main.parameters.json    # Parameter file (references azd env vars)
│   └── modules/
│       ├── storage.bicep       # Storage account (no shared keys)
│       ├── appserviceplan.bicep # Y1 Dynamic Linux plan
│       ├── functionapp.bicep   # Function app with managed identity
│       └── rbac.bicep          # 4 RBAC role assignments
└── src/
    ├── host.json               # Functions host configuration
    ├── package.json            # Node.js dependencies
    └── src/functions/
        └── greeting.js         # Sample HTTP trigger function
```

## Key App Settings

The function app uses only 4 app settings (matching the minimal working pattern):

| Setting | Value | Purpose |
|---------|-------|---------|
| `AzureWebJobsStorage__accountName` | `<storage-name>` | Identity-based storage connection |
| `FUNCTIONS_EXTENSION_VERSION` | `~4` | Functions runtime version |
| `FUNCTIONS_WORKER_RUNTIME` | `node` | Runtime language |
| `WEBSITE_NODE_DEFAULT_VERSION` | `~22` | Node.js version |

## Known Limitations

- **East US** may have zero Dynamic VM quota — use **East US 2** or another region
- `az functionapp create` CLI will fail in orgs with `allowSharedKeyAccess: false` policy
- `WEBSITE_RUN_FROM_PACKAGE=1` requires `WEBSITE_CONTENTAZUREFILECONNECTIONSTRING` which needs shared keys — don't use it
- Oryx remote build (`ENABLE_ORYX_BUILD`, `SCM_DO_BUILD_DURING_DEPLOYMENT`) doesn't work reliably on Consumption without shared key storage

## Lessons Learned

This template was developed through extensive trial-and-error. See the [NOTES.md](./NOTES.md) file for a detailed account of what was tried, what failed, and why.

## License

MIT
