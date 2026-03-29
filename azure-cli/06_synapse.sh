#!/bin/bash
# =============================================================
# 06_synapse.sh
# Azure CLI — Azure Synapse Analytics
#
# Objetivo: Criar e gerenciar workspaces Synapse, SQL Pools,
#           Spark Pools e pipelines analíticos via CLI.
#
# Conceitos:
#   - Synapse Workspace: Ambiente central de analytics
#   - Dedicated SQL Pool: Data Warehouse gerenciado (alto desempenho)
#   - Serverless SQL Pool: SQL sob demanda (paga por query)
#   - Apache Spark Pool: Cluster Spark gerenciado para big data
#   - Synapse Link: Conexão direta com Cosmos DB, Dataverse, etc.
# =============================================================

# =============================================================
# VARIÁVEIS
# =============================================================
RESOURCE_GROUP="meu-grupo-dados"
LOCATION="brazilsouth"
STORAGE_ACCOUNT="meudatalakegen2"    # Precisa ser ADLS Gen2
FILE_SYSTEM="synapse-fs"              # Container/filesystem no ADLS
SYNAPSE_WORKSPACE="meu-synapse-ws"
SQL_POOL_NAME="sql-pool-dw"
SPARK_POOL_NAME="spark-pool-etl"
ADMIN_USER="adminsynapse"
ADMIN_PASSWORD="${SYNAPSE_PASSWORD:-SenhaForte@2024}"

echo "=== Azure Synapse Analytics ==="

# =============================================================
# PARTE 1 — PRÉ-REQUISITOS
# =============================================================

# O Synapse precisa de um ADLS Gen2 como storage base
# Criando o ADLS Gen2 (se ainda não existir)
az storage account create \
  --name $STORAGE_ACCOUNT \
  --resource-group $RESOURCE_GROUP \
  --location $LOCATION \
  --sku Standard_LRS \
  --kind StorageV2 \
  --enable-hierarchical-namespace true \   # <-- ESSENCIAL para ADLS Gen2
  --output table

# Criar o filesystem (container raiz) para o Synapse
az storage fs create \
  --name $FILE_SYSTEM \
  --account-name $STORAGE_ACCOUNT \
  --output table

# =============================================================
# PARTE 2 — CRIAR SYNAPSE WORKSPACE
# =============================================================

echo ""
echo "=== Criando Synapse Workspace ==="

# -------------------------------------------------------
# O workspace é o ambiente central que agrupa:
# - SQL Pools (Dedicated e Serverless)
# - Spark Pools
# - Linked Services
# - Notebooks e Scripts SQL
# - Pipelines (similar ao ADF)
# -------------------------------------------------------
az synapse workspace create \
  --name $SYNAPSE_WORKSPACE \
  --resource-group $RESOURCE_GROUP \
  --storage-account $STORAGE_ACCOUNT \
  --file-system $FILE_SYSTEM \
  --sql-admin-login-user $ADMIN_USER \
  --sql-admin-login-password $ADMIN_PASSWORD \
  --location $LOCATION \
  --output table

echo "Synapse Workspace criado: $SYNAPSE_WORKSPACE"

# Aguardar criação (pode demorar alguns minutos)
az synapse workspace show \
  --name $SYNAPSE_WORKSPACE \
  --resource-group $RESOURCE_GROUP \
  --output table

# -------------------------------------------------------
# Configurar regras de firewall do workspace
# -------------------------------------------------------
az synapse workspace firewall-rule create \
  --workspace-name $SYNAPSE_WORKSPACE \
  --resource-group $RESOURCE_GROUP \
  --name "AllowAllIPs" \
  --start-ip-address 0.0.0.0 \
  --end-ip-address 255.255.255.255

# =============================================================
# PARTE 3 — DEDICATED SQL POOL (Data Warehouse)
# =============================================================
# O SQL Pool Dedicado é um Data Warehouse de alto desempenho.
# Os dados são armazenados em colunas (columnstore) para analytics.
# O custo é baseado nas DWUs (Data Warehouse Units) — escala manual.

echo ""
echo "=== Criando Dedicated SQL Pool ==="

# -------------------------------------------------------
# --performance-level: DWUs disponíveis
#   DW100c: O menor (bom para testes — mais barato)
#   DW500c, DW1000c, DW2000c: Para cargas maiores
# -------------------------------------------------------
az synapse sql pool create \
  --workspace-name $SYNAPSE_WORKSPACE \
  --resource-group $RESOURCE_GROUP \
  --name $SQL_POOL_NAME \
  --performance-level DW100c \
  --output table

echo "SQL Pool criado: $SQL_POOL_NAME"

# -------------------------------------------------------
# Pausar o SQL Pool quando não está em uso (IMPORTANTE!)
# O SQL Pool dedicado cobra por hora — pause para economizar
# -------------------------------------------------------
# az synapse sql pool pause \
#   --workspace-name $SYNAPSE_WORKSPACE \
#   --resource-group $RESOURCE_GROUP \
#   --name $SQL_POOL_NAME

# Retomar o SQL Pool
# az synapse sql pool resume \
#   --workspace-name $SYNAPSE_WORKSPACE \
#   --resource-group $RESOURCE_GROUP \
#   --name $SQL_POOL_NAME

# Escalar o SQL Pool (aumentar/diminuir DWUs)
# az synapse sql pool update \
#   --workspace-name $SYNAPSE_WORKSPACE \
#   --resource-group $RESOURCE_GROUP \
#   --name $SQL_POOL_NAME \
#   --performance-level DW500c

# Listar SQL Pools do workspace
az synapse sql pool list \
  --workspace-name $SYNAPSE_WORKSPACE \
  --resource-group $RESOURCE_GROUP \
  --output table

# =============================================================
# PARTE 4 — APACHE SPARK POOL
# =============================================================
# O Spark Pool é um cluster Spark gerenciado para big data.
# Ideal para transformações em larga escala, ML e streaming.
# O cluster auto-escala e pode ser desligado automaticamente.

echo ""
echo "=== Criando Apache Spark Pool ==="

# -------------------------------------------------------
# Tamanhos disponíveis para os nós do Spark:
#   Small:   4 vCores, 32GB RAM por nó
#   Medium:  8 vCores, 64GB RAM por nó
#   Large:   16 vCores, 128GB RAM por nó
#
# --min-executors e --max-executors: auto-scaling range
# --auto-pause-delay: pausa após N minutos sem uso
# -------------------------------------------------------
az synapse spark pool create \
  --workspace-name $SYNAPSE_WORKSPACE \
  --resource-group $RESOURCE_GROUP \
  --name $SPARK_POOL_NAME \
  --node-size Small \
  --min-executors 1 \
  --max-executors 4 \
  --node-count 3 \
  --spark-version 3.3 \
  --enable-auto-scale true \
  --enable-auto-pause true \
  --auto-pause-delay 15 \
  --output table

echo "Spark Pool criado: $SPARK_POOL_NAME"

# Listar Spark Pools
az synapse spark pool list \
  --workspace-name $SYNAPSE_WORKSPACE \
  --resource-group $RESOURCE_GROUP \
  --output table

# =============================================================
# PARTE 5 — EXECUTAR QUERIES NO SERVERLESS SQL POOL
# =============================================================
# O Serverless SQL Pool não precisa ser criado — já vem com o workspace!
# Você paga apenas pelos dados processados nas queries.
# Excelente para explorar dados diretamente no ADLS Gen2.

echo ""
echo "=== Serverless SQL Pool ==="

# Obter o endpoint serverless do workspace
SERVERLESS_ENDPOINT=$(az synapse workspace show \
  --name $SYNAPSE_WORKSPACE \
  --resource-group $RESOURCE_GROUP \
  --query "connectivityEndpoints.sqlOnDemand" \
  --output tsv)

echo "Endpoint Serverless SQL: $SERVERLESS_ENDPOINT"

# -------------------------------------------------------
# Exemplo de query SQL no Serverless Pool
# Lê diretamente do ADLS Gen2 sem importar dados!
# -------------------------------------------------------
# sqlcmd -S $SERVERLESS_ENDPOINT -d master -U $ADMIN_USER -P $ADMIN_PASSWORD -Q "
# SELECT TOP 10 *
# FROM OPENROWSET(
#   BULK 'https://meudatalake.dfs.core.windows.net/raw/vendas/*.parquet',
#   FORMAT = 'PARQUET'
# ) AS dados
# "

# =============================================================
# PARTE 6 — LINKED SERVICES E INTEGRAÇÃO
# =============================================================

echo ""
echo "=== Linked Services do Synapse ==="

# Listar linked services (conexões) do workspace
az synapse linked-service list \
  --workspace-name $SYNAPSE_WORKSPACE \
  --output table

# -------------------------------------------------------
# Criar linked service para o ADLS Gen2 do próprio workspace
# -------------------------------------------------------
# cat > /tmp/ls_adls.json << 'EOF'
# {
#   "type": "AzureBlobFS",
#   "typeProperties": {
#     "url": "https://meudatalakegen2.dfs.core.windows.net",
#     "accountKey": {
#       "type": "SecureString",
#       "value": "MINHA_CHAVE_ADLS"
#     }
#   }
# }
# EOF
#
# az synapse linked-service create \
#   --workspace-name $SYNAPSE_WORKSPACE \
#   --name "ls-adls-gen2" \
#   --properties @/tmp/ls_adls.json

# =============================================================
# PARTE 7 — INFORMAÇÕES FINAIS
# =============================================================

echo ""
echo "========================================="
echo "Synapse Analytics configurado!"
echo ""
echo "Recursos criados:"
echo "  Workspace:      $SYNAPSE_WORKSPACE"
echo "  SQL Pool DW:    $SQL_POOL_NAME (DW100c)"
echo "  Spark Pool:     $SPARK_POOL_NAME (Small, 1-4 nós)"
echo ""
echo "Endpoints:"
DEDICATED_ENDPOINT=$(az synapse workspace show \
  --name $SYNAPSE_WORKSPACE \
  --resource-group $RESOURCE_GROUP \
  --query "connectivityEndpoints.sql" \
  --output tsv)
echo "  SQL Dedicado:   $DEDICATED_ENDPOINT"
echo "  SQL Serverless: $SERVERLESS_ENDPOINT"
echo ""
echo "ATENÇÃO: Pause o SQL Pool dedicado quando não usar!"
echo "az synapse sql pool pause --workspace-name $SYNAPSE_WORKSPACE --resource-group $RESOURCE_GROUP --name $SQL_POOL_NAME"
echo ""
echo "Próximo passo: veja os exemplos em azure-cli/exemplos/"
echo "========================================="
