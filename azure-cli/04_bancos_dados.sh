#!/bin/bash
# =============================================================
# 04_bancos_dados.sh
# Azure CLI — Bancos de Dados no Azure
#
# Objetivo: Criar e gerenciar bancos de dados relacionais e NoSQL
#           no Azure via CLI, focando em casos de uso de dados.
#
# Serviços cobertos:
#   - Azure SQL Database (SQL Server gerenciado)
#   - Azure Database for PostgreSQL (PostgreSQL gerenciado)
#   - Azure Cosmos DB (NoSQL multi-modelo)
# =============================================================

# =============================================================
# VARIÁVEIS DE CONFIGURAÇÃO
# =============================================================
RESOURCE_GROUP="meu-grupo-dados"
LOCATION="brazilsouth"

# Credenciais do administrador (use variáveis de ambiente em produção!)
ADMIN_USER="adminuser"
ADMIN_PASSWORD="${DB_PASSWORD:-MinhaSenhaForte@2024}"   # Lê do env ou usa padrão

# =============================================================
# PARTE 1 — AZURE SQL DATABASE
# =============================================================
# Azure SQL Database é o SQL Server totalmente gerenciado na nuvem.
# Ideal para dados transacionais e cargas analíticas moderadas.

echo "=== Azure SQL Database ==="

SQL_SERVER_NAME="servidor-sql-dados"
SQL_DB_NAME="banco-vendas"

# -------------------------------------------------------
# Criar o servidor SQL lógico
# O servidor SQL é o "container" que agrupa os bancos de dados
# Ele não é uma VM — é totalmente gerenciado pela Microsoft
# -------------------------------------------------------
az sql server create \
  --name $SQL_SERVER_NAME \
  --resource-group $RESOURCE_GROUP \
  --location $LOCATION \
  --admin-user $ADMIN_USER \
  --admin-password $ADMIN_PASSWORD \
  --output table

echo "Servidor SQL criado: $SQL_SERVER_NAME"

# -------------------------------------------------------
# Criar regra de firewall para permitir acesso
# 0.0.0.0 a 0.0.0.0 = permite apenas serviços Azure (IPs internos)
# Para acesso externo, especifique o IP da sua máquina
# -------------------------------------------------------
az sql server firewall-rule create \
  --resource-group $RESOURCE_GROUP \
  --server $SQL_SERVER_NAME \
  --name "AllowAzureServices" \
  --start-ip-address 0.0.0.0 \
  --end-ip-address 0.0.0.0

# Liberar seu IP local (substitua pelo seu IP real)
# MY_IP=$(curl -s https://api.ipify.org)
# az sql server firewall-rule create \
#   --resource-group $RESOURCE_GROUP \
#   --server $SQL_SERVER_NAME \
#   --name "MeuIP" \
#   --start-ip-address $MY_IP \
#   --end-ip-address $MY_IP

# -------------------------------------------------------
# Criar banco de dados dentro do servidor
# --service-objective: define o tier de performance
#   Basic:       Baixo custo, para dev/test
#   S0, S1, S2:  Standard — apps leves
#   P1, P2:      Premium — alta performance
#   GP_Gen5_2:   General Purpose com 2 vCores (serverless)
# -------------------------------------------------------
az sql db create \
  --resource-group $RESOURCE_GROUP \
  --server $SQL_SERVER_NAME \
  --name $SQL_DB_NAME \
  --service-objective S1 \
  --output table

echo "Banco de dados criado: $SQL_DB_NAME"

# Listar bancos de dados no servidor
az sql db list \
  --resource-group $RESOURCE_GROUP \
  --server $SQL_SERVER_NAME \
  --output table

# -------------------------------------------------------
# Consultar informações do banco
# -------------------------------------------------------
az sql db show \
  --resource-group $RESOURCE_GROUP \
  --server $SQL_SERVER_NAME \
  --name $SQL_DB_NAME \
  --output table

# -------------------------------------------------------
# Escalar o banco de dados (mudar tier de performance)
# Útil para ajustar custos — escala para cima na carga, para baixo depois
# -------------------------------------------------------
# az sql db update \
#   --resource-group $RESOURCE_GROUP \
#   --server $SQL_SERVER_NAME \
#   --name $SQL_DB_NAME \
#   --service-objective S2      # Subiu de S1 para S2

# -------------------------------------------------------
# Criar backup manual (o Azure faz backups automáticos,
# mas você pode forçar um backup manual)
# -------------------------------------------------------
# az sql db export \
#   --resource-group $RESOURCE_GROUP \
#   --server $SQL_SERVER_NAME \
#   --name $SQL_DB_NAME \
#   --admin-user $ADMIN_USER \
#   --admin-password $ADMIN_PASSWORD \
#   --storage-key $ACCOUNT_KEY \
#   --storage-key-type StorageAccessKey \
#   --storage-uri "https://minhastorage.blob.core.windows.net/backups/banco.bacpac"

# -------------------------------------------------------
# String de conexão para usar em aplicações Python/pandas
# -------------------------------------------------------
echo ""
echo "String de conexão (ODBC):"
echo "Server=tcp:${SQL_SERVER_NAME}.database.windows.net,1433;"
echo "Database=${SQL_DB_NAME};"
echo "User ID=${ADMIN_USER};"
echo "Password=${ADMIN_PASSWORD};"
echo "Encrypt=yes;TrustServerCertificate=no;"

# =============================================================
# PARTE 2 — AZURE DATABASE FOR POSTGRESQL
# =============================================================
# PostgreSQL gerenciado no Azure — ideal para quem prefere
# banco open-source com recursos avançados.

echo ""
echo "=== Azure Database for PostgreSQL ==="

PG_SERVER_NAME="servidor-postgres-dados"
PG_DB_NAME="banco-analytics"
PG_VERSION="14"  # Versão do PostgreSQL

# -------------------------------------------------------
# Criar servidor PostgreSQL Flexible (versão mais moderna e recomendada)
# --tier: Burstable (dev), GeneralPurpose (produção), MemoryOptimized (analytics)
# --sku-name: Define CPU e memória
#   Standard_B1ms: 1 vCore, 2GB RAM (dev/test)
#   Standard_D2s_v3: 2 vCores, 8GB RAM (produção leve)
# -------------------------------------------------------
az postgres flexible-server create \
  --resource-group $RESOURCE_GROUP \
  --name $PG_SERVER_NAME \
  --location $LOCATION \
  --admin-user $ADMIN_USER \
  --admin-password $ADMIN_PASSWORD \
  --tier Burstable \
  --sku-name Standard_B1ms \
  --version $PG_VERSION \
  --storage-size 32 \
  --output table

echo "Servidor PostgreSQL criado: $PG_SERVER_NAME"

# Criar banco de dados no servidor
az postgres flexible-server db create \
  --resource-group $RESOURCE_GROUP \
  --server-name $PG_SERVER_NAME \
  --database-name $PG_DB_NAME

# Listar bancos de dados
az postgres flexible-server db list \
  --resource-group $RESOURCE_GROUP \
  --server-name $PG_SERVER_NAME \
  --output table

# -------------------------------------------------------
# Configurar parâmetros do PostgreSQL via CLI
# Útil para ajustar performance para cargas analíticas
# -------------------------------------------------------
# az postgres flexible-server parameter set \
#   --resource-group $RESOURCE_GROUP \
#   --server-name $PG_SERVER_NAME \
#   --name max_connections \
#   --value 200

# az postgres flexible-server parameter set \
#   --resource-group $RESOURCE_GROUP \
#   --server-name $PG_SERVER_NAME \
#   --name work_mem \
#   --value "65536"   # 64MB por conexão — bom para queries analíticas

# -------------------------------------------------------
# Executar uma query diretamente via CLI
# Útil para automação e verificações rápidas
# -------------------------------------------------------
# az postgres flexible-server execute \
#   --resource-group $RESOURCE_GROUP \
#   --name $PG_SERVER_NAME \
#   --admin-user $ADMIN_USER \
#   --admin-password $ADMIN_PASSWORD \
#   --database-name $PG_DB_NAME \
#   --querytext "SELECT version();"

# -------------------------------------------------------
# String de conexão para psycopg2 ou SQLAlchemy
# -------------------------------------------------------
echo ""
echo "String de conexão (PostgreSQL):"
echo "postgresql://${ADMIN_USER}:${ADMIN_PASSWORD}@${PG_SERVER_NAME}.postgres.database.azure.com:5432/${PG_DB_NAME}?sslmode=require"

# =============================================================
# PARTE 3 — AZURE COSMOS DB (NoSQL)
# =============================================================
# Cosmos DB é um banco NoSQL multi-modelo: documentos (MongoDB API),
# chave-valor, colunar e grafo — tudo em uma plataforma.
# Ideal para dados semi-estruturados e alta escala.

echo ""
echo "=== Azure Cosmos DB ==="

COSMOS_ACCOUNT="cosmos-dados-$(date +%s)"
COSMOS_DB="banco-eventos"
COSMOS_CONTAINER="eventos-clickstream"

# -------------------------------------------------------
# Criar conta Cosmos DB
# --kind GlobalDocumentDB: API SQL (recomendada para novos projetos)
# --kind MongoDB: API compatível com MongoDB
# --locations regionName: onde os dados ficam armazenados
# -------------------------------------------------------
az cosmosdb create \
  --resource-group $RESOURCE_GROUP \
  --name $COSMOS_ACCOUNT \
  --kind GlobalDocumentDB \
  --locations regionName=$LOCATION failoverPriority=0 isZoneRedundant=False \
  --output table

echo "Conta Cosmos DB criada: $COSMOS_ACCOUNT"

# Criar banco de dados dentro do Cosmos
az cosmosdb sql database create \
  --resource-group $RESOURCE_GROUP \
  --account-name $COSMOS_ACCOUNT \
  --name $COSMOS_DB

# -------------------------------------------------------
# Criar container (collection) com partition key
# partition-key-path: campo usado para distribuir os dados
# É essencial para performance — escolha com base nas suas queries
# throughput: RU/s (Request Units) — capacidade de processamento
# -------------------------------------------------------
az cosmosdb sql container create \
  --resource-group $RESOURCE_GROUP \
  --account-name $COSMOS_ACCOUNT \
  --database-name $COSMOS_DB \
  --name $COSMOS_CONTAINER \
  --partition-key-path "/usuario_id" \
  --throughput 400

echo "Container Cosmos criado: $COSMOS_CONTAINER"

# Obter a connection string do Cosmos DB
az cosmosdb keys list \
  --resource-group $RESOURCE_GROUP \
  --name $COSMOS_ACCOUNT \
  --type connection-strings \
  --output table

# =============================================================
# RESUMO DOS RECURSOS CRIADOS
# =============================================================
echo ""
echo "========================================="
echo "Bancos de dados criados:"
echo "  Azure SQL:    ${SQL_SERVER_NAME}.database.windows.net"
echo "  PostgreSQL:   ${PG_SERVER_NAME}.postgres.database.azure.com"
echo "  Cosmos DB:    ${COSMOS_ACCOUNT}.documents.azure.com"
echo ""
echo "Para deletar todos os recursos:"
echo "az group delete --name $RESOURCE_GROUP --yes --no-wait"
echo ""
echo "Próximo passo: execute 05_data_factory.sh"
echo "========================================="
