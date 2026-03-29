# Azure CLI — Guia Completo para Dados

> Referência prática da Azure CLI (`az`) focada em serviços de dados: Storage, SQL, Cosmos DB, Data Factory e Synapse Analytics.

---

## Sumário

- [O que é a Azure CLI](#o-que-é-a-azure-cli)
- [Instalação](#instalação)
- [Autenticação e Configuração](#autenticação-e-configuração)
- [Conceitos Fundamentais do Azure](#conceitos-fundamentais-do-azure)
- [Azure Storage — Blob e ADLS](#azure-storage--blob-e-adls)
- [Bancos de Dados no Azure](#bancos-de-dados-no-azure)
- [Azure Data Factory](#azure-data-factory)
- [Azure Synapse Analytics](#azure-synapse-analytics)
- [Dicas e Boas Práticas](#dicas-e-boas-práticas)
- [Referências](#referências)

---

## O que é a Azure CLI

A **Azure CLI** é uma ferramenta de linha de comando multiplataforma para gerenciar recursos do Microsoft Azure diretamente do terminal.

**Por que usar a CLI em vez do portal web?**

| Portal Web (GUI) | Azure CLI (Terminal) |
|---|---|
| Clique a clique, lento | Comandos rápidos e scriptáveis |
| Difícil de automatizar | Fácil de usar em pipelines CI/CD |
| Sem histórico de ações | Versionável no Git |
| Bom para exploração | Ideal para produção e automação |

**Estrutura de um comando Azure CLI:**

```
az  [grupo]  [subgrupo]  [comando]  --parametro valor
 |      |        |           |
 |      |        |           └── Parâmetros específicos do recurso
 |      |        └── Ação (create, list, show, delete, update...)
 |      └── Recurso específico (storage, sql, datafactory...)
 └── Programa principal
```

**Exemplo real:**
```bash
az storage blob upload --account-name minha-conta --container-name dados --file arquivo.csv --name pasta/arquivo.csv
#   |        |    |         |                           |                     |                  |
#   az    storage blob    upload             conta de storage              container           arquivo local
```

---

## Instalação

Consulte o script completo: [01_instalacao_configuracao.sh](01_instalacao_configuracao.sh)

**Instalação rápida por sistema operacional:**

```bash
# Ubuntu / Debian
curl -sL https://aka.ms/InstallAzureCLIDeb | sudo bash

# macOS (Homebrew)
brew update && brew install azure-cli

# Windows (PowerShell — como Administrador)
# Baixar o instalador MSI em: https://aka.ms/installazurecliwindows

# Via pip (Python) — qualquer sistema
pip install azure-cli

# Verificar instalação
az --version
```

---

## Autenticação e Configuração

Consulte o script completo: [02_autenticacao.sh](02_autenticacao.sh)

```bash
# Login interativo (abre o navegador)
az login

# Login com Service Principal (para automação / pipelines)
az login --service-principal \
  --username $APP_ID \
  --password $APP_SECRET \
  --tenant $TENANT_ID

# Definir subscription padrão
az account set --subscription "Nome ou ID da subscription"

# Ver qual subscription está ativa
az account show

# Definir padrões para evitar repetição
az configure --defaults group=meu-rg location=brazilsouth
```

---

## Conceitos Fundamentais do Azure

Antes de usar a CLI para dados, você precisa entender:

```
Subscription (Assinatura)
└── Resource Group (Grupo de Recursos) — "pasta" lógica para organizar recursos
    ├── Storage Account (Conta de armazenamento)
    │   ├── Container (como uma "pasta raiz")
    │   │   └── Blobs (arquivos)
    │   └── File Share
    ├── Azure SQL Server
    │   └── Azure SQL Database
    ├── Data Factory
    └── Synapse Workspace
```

**Criando um Resource Group:**
```bash
# Resource Group é obrigatório — tudo precisa estar dentro de um
az group create \
  --name meu-grupo-dados \
  --location brazilsouth

# Listar resource groups
az group list --output table
```

---

## Azure Storage — Blob e ADLS

Consulte o script completo: [03_storage.sh](03_storage.sh)

### Storage Account (Conta de Armazenamento)

```bash
# Criar Storage Account padrão (Blob)
az storage account create \
  --name meudatalake \
  --resource-group meu-grupo-dados \
  --location brazilsouth \
  --sku Standard_LRS \
  --kind StorageV2

# Criar Storage Account com hierarquia (ADLS Gen2 — Data Lake)
az storage account create \
  --name meudatalakegen2 \
  --resource-group meu-grupo-dados \
  --location brazilsouth \
  --sku Standard_LRS \
  --kind StorageV2 \
  --enable-hierarchical-namespace true   # <-- Isso ativa o ADLS Gen2
```

### Containers e Blobs

```bash
# Criar container
az storage container create \
  --name landing-zone \
  --account-name meudatalake

# Upload de arquivo
az storage blob upload \
  --account-name meudatalake \
  --container-name landing-zone \
  --file dados/vendas_2024.csv \
  --name raw/vendas/vendas_2024.csv

# Listar arquivos em um container
az storage blob list \
  --account-name meudatalake \
  --container-name landing-zone \
  --output table

# Download de arquivo
az storage blob download \
  --account-name meudatalake \
  --container-name landing-zone \
  --name raw/vendas/vendas_2024.csv \
  --file local/vendas_baixado.csv
```

---

## Bancos de Dados no Azure

Consulte o script completo: [04_bancos_dados.sh](04_bancos_dados.sh)

### Azure SQL Database

```bash
# Criar servidor SQL
az sql server create \
  --name meu-servidor-sql \
  --resource-group meu-grupo-dados \
  --location brazilsouth \
  --admin-user adminuser \
  --admin-password "MinhaS3nhaF0rte!"

# Criar banco de dados
az sql db create \
  --resource-group meu-grupo-dados \
  --server meu-servidor-sql \
  --name banco-producao \
  --service-objective S1

# Executar query via CLI
az sql db query \
  --server meu-servidor-sql \
  --database banco-producao \
  --resource-group meu-grupo-dados \
  --query-text "SELECT TOP 10 * FROM vendas"
```

---

## Azure Data Factory

Consulte o script completo: [05_data_factory.sh](05_data_factory.sh)

```bash
# Criar Data Factory
az datafactory create \
  --factory-name minha-adf \
  --resource-group meu-grupo-dados \
  --location brazilsouth

# Listar pipelines existentes
az datafactory pipeline list \
  --factory-name minha-adf \
  --resource-group meu-grupo-dados \
  --output table

# Executar um pipeline
az datafactory pipeline create-run \
  --factory-name minha-adf \
  --resource-group meu-grupo-dados \
  --pipeline-name pipeline-ingestao-vendas

# Verificar status da execução
az datafactory pipeline-run show \
  --factory-name minha-adf \
  --resource-group meu-grupo-dados \
  --run-id "ID-da-execucao"
```

---

## Azure Synapse Analytics

Consulte o script completo: [06_synapse.sh](06_synapse.sh)

```bash
# Criar workspace Synapse
az synapse workspace create \
  --name meu-synapse \
  --resource-group meu-grupo-dados \
  --storage-account meudatalakegen2 \
  --file-system synapse-fs \
  --sql-admin-login-user adminuser \
  --sql-admin-login-password "MinhaS3nhaF0rte!" \
  --location brazilsouth

# Listar SQL Pools (banco de dados analítico)
az synapse sql pool list \
  --workspace-name meu-synapse \
  --resource-group meu-grupo-dados \
  --output table

# Executar query no Synapse
az synapse sql ad-admin show \
  --workspace-name meu-synapse \
  --resource-group meu-grupo-dados
```

---

## Dicas e Boas Práticas

```bash
# 1. Use --output para controlar o formato da resposta
az group list --output table     # Visual, para leitura humana
az group list --output json      # Para scripts e parsing
az group list --output tsv       # Para pipes no terminal

# 2. Use --query para filtrar com JMESPath
az storage account list \
  --query "[].{Nome:name, Local:location, Tipo:kind}" \
  --output table

# 3. Use variáveis para evitar repetição
RG="meu-grupo-dados"
LOCATION="brazilsouth"
az group create --name $RG --location $LOCATION

# 4. Use az configure para definir padrões
az configure --defaults group=$RG location=$LOCATION

# 5. Ative o modo debug para resolver problemas
az storage blob list --debug 2>&1 | head -50

# 6. Use --dry-run onde disponível para testar sem executar
az storage copy --dry-run ...

# 7. Sempre use --output tsv com --query em scripts
ACCOUNT_KEY=$(az storage account keys list \
  --account-name meudatalake \
  --query "[0].value" \
  --output tsv)
```

---

## Referências

- [Documentação oficial Azure CLI](https://learn.microsoft.com/cli/azure/)
- [Referência de comandos az storage](https://learn.microsoft.com/cli/azure/storage)
- [Referência de comandos az sql](https://learn.microsoft.com/cli/azure/sql)
- [Referência de comandos az datafactory](https://learn.microsoft.com/cli/azure/datafactory)
- [JMESPath Query — filtrar saída da CLI](https://jmespath.org/)
