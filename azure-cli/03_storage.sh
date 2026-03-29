#!/bin/bash
# =============================================================
# 03_storage.sh
# Azure CLI — Azure Storage (Blob Storage e ADLS Gen2)
#
# Objetivo: Gerenciar armazenamento de dados no Azure via CLI.
#           Cobre Blob Storage (genérico) e ADLS Gen2 (Data Lake).
#
# Conceitos:
#   - Storage Account: A "conta" que agrupa seus armazenamentos
#   - Container: Como uma "pasta raiz" dentro da conta
#   - Blob: Qualquer arquivo armazenado (CSV, Parquet, JSON, imagem...)
#   - ADLS Gen2: Azure Data Lake Storage Gen2 — Storage Account com
#                hierarquia de pastas ativada (ideal para Data Lake)
#   - SAS Token: Assinatura temporária para acesso sem credenciais completas
# =============================================================

# =============================================================
# CONFIGURAÇÃO DE VARIÁVEIS (substitua pelos seus valores)
# =============================================================

# Dados da sua conta Azure
RESOURCE_GROUP="meu-grupo-dados"
LOCATION="brazilsouth"
STORAGE_ACCOUNT="meudatalake$(date +%s)"  # Nome único (letras minúsculas + números)

# Nome dos containers que vamos criar
CONTAINER_LANDING="landing-zone"     # Dados brutos recém chegados
CONTAINER_RAW="raw"                  # Dados brutos validados
CONTAINER_PROCESSED="processed"      # Dados transformados
CONTAINER_CURATED="curated"          # Dados prontos para consumo

echo "=== Configuração ==="
echo "Resource Group: $RESOURCE_GROUP"
echo "Location: $LOCATION"
echo "Storage Account: $STORAGE_ACCOUNT"

# =============================================================
# PARTE 1 — CRIAÇÃO DO RESOURCE GROUP E STORAGE ACCOUNT
# =============================================================

echo ""
echo "=== Criando Resource Group e Storage Account ==="

# Criar resource group (se não existir)
az group create \
  --name $RESOURCE_GROUP \
  --location $LOCATION \
  --output table

# -------------------------------------------------------
# Criar Storage Account padrão (Blob Storage)
# --sku Standard_LRS: Localmente redundante (mais barato para dev/test)
# --kind StorageV2: Versão mais atual do Storage
# -------------------------------------------------------
az storage account create \
  --name $STORAGE_ACCOUNT \
  --resource-group $RESOURCE_GROUP \
  --location $LOCATION \
  --sku Standard_LRS \
  --kind StorageV2 \
  --output table

echo "Storage Account criada: $STORAGE_ACCOUNT"

# -------------------------------------------------------
# Para criar ADLS Gen2 (Data Lake com hierarquia de pastas):
# A única diferença é o parâmetro --enable-hierarchical-namespace
# -------------------------------------------------------
# az storage account create \
#   --name meudatalakegen2 \
#   --resource-group $RESOURCE_GROUP \
#   --location $LOCATION \
#   --sku Standard_LRS \
#   --kind StorageV2 \
#   --enable-hierarchical-namespace true \   # <-- Ativa o Data Lake Gen2
#   --output table

# =============================================================
# PARTE 2 — OBTER CREDENCIAIS DE ACESSO
# =============================================================

echo ""
echo "=== Obtendo credenciais ==="

# Obter a chave de acesso da Storage Account
# --query "[0].value": pega o valor da primeira chave (existem 2 chaves)
# --output tsv: retorna apenas o valor, sem formatação JSON
ACCOUNT_KEY=$(az storage account keys list \
  --account-name $STORAGE_ACCOUNT \
  --resource-group $RESOURCE_GROUP \
  --query "[0].value" \
  --output tsv)

echo "Chave de acesso obtida (primeiros 10 chars): ${ACCOUNT_KEY:0:10}..."

# Obter a connection string completa (contém conta + chave juntas)
# Útil para ferramentas que precisam da connection string completa
CONNECTION_STRING=$(az storage account show-connection-string \
  --name $STORAGE_ACCOUNT \
  --resource-group $RESOURCE_GROUP \
  --query connectionString \
  --output tsv)

# =============================================================
# PARTE 3 — GERENCIAR CONTAINERS
# =============================================================

echo ""
echo "=== Criando containers ==="

# Criar os containers para as camadas do Data Lake
# O padrão medallion: Landing -> Bronze/Raw -> Silver/Processed -> Gold/Curated

for container in $CONTAINER_LANDING $CONTAINER_RAW $CONTAINER_PROCESSED $CONTAINER_CURATED; do
    echo "Criando container: $container"

    az storage container create \
      --name $container \
      --account-name $STORAGE_ACCOUNT \
      --account-key $ACCOUNT_KEY \
      --output table
done

# Listar todos os containers criados
echo ""
echo "Containers disponíveis:"
az storage container list \
  --account-name $STORAGE_ACCOUNT \
  --account-key $ACCOUNT_KEY \
  --output table

# =============================================================
# PARTE 4 — UPLOAD DE ARQUIVOS (BLOB UPLOAD)
# =============================================================

echo ""
echo "=== Fazendo upload de arquivos ==="

# -------------------------------------------------------
# Upload de um único arquivo
# --file: caminho do arquivo local
# --name: caminho/nome dentro do container (pode ter subpastas)
# -------------------------------------------------------
# az storage blob upload \
#   --account-name $STORAGE_ACCOUNT \
#   --account-key $ACCOUNT_KEY \
#   --container-name $CONTAINER_RAW \
#   --file "./dados/vendas_2024.csv" \
#   --name "vendas/2024/vendas_2024.csv" \
#   --output table

# -------------------------------------------------------
# Upload de múltiplos arquivos de uma pasta (batch upload)
# --source: pasta local com os arquivos
# --destination-path: pasta destino no container
# --pattern: filtro por extensão (*.csv, *.parquet, *.json)
# -------------------------------------------------------
# az storage blob upload-batch \
#   --account-name $STORAGE_ACCOUNT \
#   --account-key $ACCOUNT_KEY \
#   --source "./dados/vendas/" \
#   --destination $CONTAINER_RAW \
#   --destination-path "vendas/2024/" \
#   --pattern "*.csv" \
#   --output table

# -------------------------------------------------------
# Upload com sobrescrita — útil para arquivos de referência
# --overwrite true: sobrescreve se já existir
# -------------------------------------------------------
# az storage blob upload \
#   --account-name $STORAGE_ACCOUNT \
#   --account-key $ACCOUNT_KEY \
#   --container-name $CONTAINER_RAW \
#   --file "./dados/referencia.csv" \
#   --name "ref/tabela_referencia.csv" \
#   --overwrite true

# =============================================================
# PARTE 5 — LISTAR E NAVEGAR NOS BLOBS
# =============================================================

echo ""
echo "=== Listando blobs ==="

# Listar todos os blobs de um container
az storage blob list \
  --account-name $STORAGE_ACCOUNT \
  --account-key $ACCOUNT_KEY \
  --container-name $CONTAINER_RAW \
  --output table

# -------------------------------------------------------
# Listar apenas blobs em uma "pasta" específica
# No Blob Storage não existem pastas reais — o "/" no nome
# do blob simula a hierarquia de pastas
# -------------------------------------------------------
# az storage blob list \
#   --account-name $STORAGE_ACCOUNT \
#   --account-key $ACCOUNT_KEY \
#   --container-name $CONTAINER_RAW \
#   --prefix "vendas/2024/" \             # Filtra por "pasta"
#   --output table

# Listar apenas os nomes dos arquivos (útil em scripts)
# az storage blob list \
#   --account-name $STORAGE_ACCOUNT \
#   --account-key $ACCOUNT_KEY \
#   --container-name $CONTAINER_RAW \
#   --query "[].name" \
#   --output tsv

# =============================================================
# PARTE 6 — DOWNLOAD DE ARQUIVOS
# =============================================================

echo ""
echo "=== Download de arquivos ==="

# Download de um blob específico
# az storage blob download \
#   --account-name $STORAGE_ACCOUNT \
#   --account-key $ACCOUNT_KEY \
#   --container-name $CONTAINER_RAW \
#   --name "vendas/2024/vendas_2024.csv" \
#   --file "./downloads/vendas_2024_baixado.csv"

# Download de múltiplos blobs de uma "pasta"
# az storage blob download-batch \
#   --account-name $STORAGE_ACCOUNT \
#   --account-key $ACCOUNT_KEY \
#   --source $CONTAINER_RAW \
#   --destination "./downloads/" \
#   --pattern "vendas/2024/*.csv"

# =============================================================
# PARTE 7 — COPIAR E MOVER BLOBS (entre containers ou contas)
# =============================================================

echo ""
echo "=== Copiando blobs entre containers ==="

# -------------------------------------------------------
# Copiar blob de um container para outro (dentro da mesma conta)
# Isso é uma operação server-side — rápida e sem custo de rede
# Muito útil para mover dados entre camadas (raw -> processed)
# -------------------------------------------------------
# az storage blob copy start \
#   --account-name $STORAGE_ACCOUNT \
#   --destination-container $CONTAINER_PROCESSED \
#   --destination-blob "vendas/2024/vendas_processado.csv" \
#   --source-account-name $STORAGE_ACCOUNT \
#   --source-container $CONTAINER_RAW \
#   --source-blob "vendas/2024/vendas_2024.csv"

# -------------------------------------------------------
# Usar azcopy para transferências em massa de alta performance
# azcopy é uma ferramenta separada, otimizada para transferências grandes
# -------------------------------------------------------
# azcopy copy \
#   "https://$STORAGE_ACCOUNT.blob.core.windows.net/$CONTAINER_RAW/*" \
#   "https://outra-conta.blob.core.windows.net/destino/" \
#   --recursive

# =============================================================
# PARTE 8 — SAS TOKEN (Acesso temporário sem credenciais completas)
# =============================================================

echo ""
echo "=== Gerando SAS Token ==="

# -------------------------------------------------------
# SAS = Shared Access Signature
# É uma URL com permissões e prazo de validade embutidos.
# Ideal para compartilhar acesso temporário a arquivos específicos
# sem expor as chaves da conta.
# -------------------------------------------------------

# Gerar SAS para um blob específico (válido por 1 hora)
SAS_TOKEN=$(az storage blob generate-sas \
  --account-name $STORAGE_ACCOUNT \
  --account-key $ACCOUNT_KEY \
  --container-name $CONTAINER_RAW \
  --name "vendas/2024/vendas_2024.csv" \
  --permissions r \          # r=read, w=write, d=delete, l=list
  --expiry $(date -u -d "1 hour" '+%Y-%m-%dT%H:%MZ') \
  --output tsv)

echo "SAS Token gerado: $SAS_TOKEN"

# URL completa com o SAS token para compartilhar
SAS_URL="https://${STORAGE_ACCOUNT}.blob.core.windows.net/${CONTAINER_RAW}/vendas/2024/vendas_2024.csv?${SAS_TOKEN}"
echo "URL com acesso temporário: $SAS_URL"

# Gerar SAS para um container inteiro
# az storage container generate-sas \
#   --account-name $STORAGE_ACCOUNT \
#   --account-key $ACCOUNT_KEY \
#   --name $CONTAINER_RAW \
#   --permissions rl \        # r=read, l=list
#   --expiry "2024-12-31T23:59Z" \
#   --output tsv

# =============================================================
# PARTE 9 — GERENCIAR METADADOS E PROPRIEDADES
# =============================================================

echo ""
echo "=== Metadados e propriedades ==="

# Ver propriedades de um blob (tamanho, tipo, data, etc.)
# az storage blob show \
#   --account-name $STORAGE_ACCOUNT \
#   --account-key $ACCOUNT_KEY \
#   --container-name $CONTAINER_RAW \
#   --name "vendas/2024/vendas_2024.csv" \
#   --output table

# Adicionar metadados customizados a um blob
# Útil para rastrear origem, versão, data de processamento, etc.
# az storage blob metadata update \
#   --account-name $STORAGE_ACCOUNT \
#   --account-key $ACCOUNT_KEY \
#   --container-name $CONTAINER_RAW \
#   --name "vendas/2024/vendas_2024.csv" \
#   --metadata "origem=sistema-erp" "versao=v1.2" "responsavel=time-dados"

# =============================================================
# PARTE 10 — LIMPEZA (deletar recursos de teste)
# =============================================================

echo ""
echo "=== Recursos criados ==="
echo "Storage Account: $STORAGE_ACCOUNT"
echo "Resource Group: $RESOURCE_GROUP"
echo ""
echo "Para deletar todos os recursos de teste:"
echo "az group delete --name $RESOURCE_GROUP --yes --no-wait"
echo ""
echo "========================================="
echo "Script de Storage concluído!"
echo "Próximo passo: execute 04_bancos_dados.sh"
echo "========================================="
