#!/bin/bash
# =============================================================
# 05_data_factory.sh
# Azure CLI — Azure Data Factory (ADF)
#
# Objetivo: Criar e gerenciar pipelines de dados no Azure
#           Data Factory via CLI.
#
# Conceitos:
#   - ADF: Serviço de integração de dados (ETL/ELT) do Azure
#   - Pipeline: Conjunto de atividades de dados
#   - Linked Service: Conexão com fontes/destinos (Storage, SQL, etc.)
#   - Dataset: Representação dos dados (arquivo, tabela, etc.)
#   - Trigger: Gatilho que aciona o pipeline (agendamento, evento)
#   - Run: Uma execução específica de um pipeline
# =============================================================

# =============================================================
# VARIÁVEIS
# =============================================================
RESOURCE_GROUP="meu-grupo-dados"
LOCATION="brazilsouth"
ADF_NAME="adf-pipeline-dados"

echo "=== Azure Data Factory ==="
echo "Factory: $ADF_NAME"

# =============================================================
# PARTE 1 — CRIAR O DATA FACTORY
# =============================================================

# -------------------------------------------------------
# Criar a instância do Azure Data Factory
# É necessário ter a extensão 'datafactory' instalada:
# az extension add --name datafactory
# -------------------------------------------------------
az datafactory create \
  --factory-name $ADF_NAME \
  --resource-group $RESOURCE_GROUP \
  --location $LOCATION \
  --output table

echo "Data Factory criado: $ADF_NAME"

# Verificar o factory criado
az datafactory show \
  --factory-name $ADF_NAME \
  --resource-group $RESOURCE_GROUP \
  --output table

# =============================================================
# PARTE 2 — LINKED SERVICES (Conexões com fontes de dados)
# =============================================================
# Um Linked Service é como uma "connection string" no ADF.
# Define como o ADF se conecta a uma fonte ou destino de dados.

echo ""
echo "=== Criando Linked Services ==="

# -------------------------------------------------------
# Criar Linked Service para Azure Blob Storage
# O ADF precisa desta conexão para ler/escrever no Storage
# -------------------------------------------------------
cat > /tmp/ls_storage.json << 'EOF'
{
  "type": "AzureBlobStorage",
  "typeProperties": {
    "connectionString": "DefaultEndpointsProtocol=https;AccountName=meudatalake;AccountKey=MINHA_CHAVE;EndpointSuffix=core.windows.net"
  }
}
EOF

az datafactory linked-service create \
  --factory-name $ADF_NAME \
  --resource-group $RESOURCE_GROUP \
  --linked-service-name "ls-blob-storage" \
  --properties @/tmp/ls_storage.json

# -------------------------------------------------------
# Criar Linked Service para Azure SQL Database
# -------------------------------------------------------
cat > /tmp/ls_sql.json << 'EOF'
{
  "type": "AzureSqlDatabase",
  "typeProperties": {
    "connectionString": "Server=tcp:meu-servidor.database.windows.net,1433;Database=banco-vendas;User ID=admin;Password=Senha@123;Encrypt=yes;TrustServerCertificate=no"
  }
}
EOF

az datafactory linked-service create \
  --factory-name $ADF_NAME \
  --resource-group $RESOURCE_GROUP \
  --linked-service-name "ls-azure-sql" \
  --properties @/tmp/ls_sql.json

# Listar linked services criados
echo ""
echo "Linked Services disponíveis:"
az datafactory linked-service list \
  --factory-name $ADF_NAME \
  --resource-group $RESOURCE_GROUP \
  --output table

# =============================================================
# PARTE 3 — DATASETS (Definição dos dados)
# =============================================================
# Um Dataset representa os dados específicos que serão processados:
# um arquivo CSV, uma tabela SQL, uma coleção NoSQL, etc.

echo ""
echo "=== Criando Datasets ==="

# Dataset de origem — arquivo CSV no Blob Storage
cat > /tmp/ds_origem.json << 'EOF'
{
  "type": "DelimitedText",
  "linkedServiceName": {
    "referenceName": "ls-blob-storage",
    "type": "LinkedServiceReference"
  },
  "typeProperties": {
    "location": {
      "type": "AzureBlobStorageLocation",
      "container": "raw",
      "folderPath": "vendas/2024",
      "fileName": "vendas_2024.csv"
    },
    "columnDelimiter": ",",
    "firstRowAsHeader": true,
    "encodingName": "UTF-8"
  }
}
EOF

az datafactory dataset create \
  --factory-name $ADF_NAME \
  --resource-group $RESOURCE_GROUP \
  --dataset-name "ds-vendas-csv" \
  --properties @/tmp/ds_origem.json

# Dataset de destino — tabela SQL
cat > /tmp/ds_destino.json << 'EOF'
{
  "type": "AzureSqlTable",
  "linkedServiceName": {
    "referenceName": "ls-azure-sql",
    "type": "LinkedServiceReference"
  },
  "typeProperties": {
    "schema": "dbo",
    "table": "vendas_processadas"
  }
}
EOF

az datafactory dataset create \
  --factory-name $ADF_NAME \
  --resource-group $RESOURCE_GROUP \
  --dataset-name "ds-vendas-sql" \
  --properties @/tmp/ds_destino.json

# =============================================================
# PARTE 4 — PIPELINE (Definição do fluxo de dados)
# =============================================================
# O Pipeline é o fluxo de trabalho que conecta as atividades.
# Uma atividade "Copy Data" copia dados de origem para destino.

echo ""
echo "=== Criando Pipeline ==="

cat > /tmp/pipeline_copia.json << 'EOF'
{
  "activities": [
    {
      "name": "CopiarVendasCSVparaSQL",
      "type": "Copy",
      "typeProperties": {
        "source": {
          "type": "DelimitedTextSource",
          "storeSettings": {
            "type": "AzureBlobStorageReadSettings",
            "recursive": false
          }
        },
        "sink": {
          "type": "AzureSqlSink",
          "writeBehavior": "insert",
          "tableOption": "autoCreate"
        }
      },
      "inputs": [
        {
          "referenceName": "ds-vendas-csv",
          "type": "DatasetReference"
        }
      ],
      "outputs": [
        {
          "referenceName": "ds-vendas-sql",
          "type": "DatasetReference"
        }
      ]
    }
  ]
}
EOF

az datafactory pipeline create \
  --factory-name $ADF_NAME \
  --resource-group $RESOURCE_GROUP \
  --pipeline-name "pipeline-vendas-csv-para-sql" \
  --pipeline @/tmp/pipeline_copia.json

echo "Pipeline criado!"

# Listar pipelines disponíveis
echo ""
echo "Pipelines disponíveis:"
az datafactory pipeline list \
  --factory-name $ADF_NAME \
  --resource-group $RESOURCE_GROUP \
  --output table

# =============================================================
# PARTE 5 — EXECUTAR E MONITORAR PIPELINES
# =============================================================

echo ""
echo "=== Executando e monitorando Pipeline ==="

# -------------------------------------------------------
# Executar um pipeline manualmente
# O comando retorna um run-id para acompanhar a execução
# -------------------------------------------------------
RUN_ID=$(az datafactory pipeline create-run \
  --factory-name $ADF_NAME \
  --resource-group $RESOURCE_GROUP \
  --pipeline-name "pipeline-vendas-csv-para-sql" \
  --query "runId" \
  --output tsv)

echo "Pipeline iniciado! Run ID: $RUN_ID"

# -------------------------------------------------------
# Monitorar o status da execução
# Status possíveis: Queued, InProgress, Succeeded, Failed, Cancelled
# -------------------------------------------------------
sleep 5   # Aguarda alguns segundos para o pipeline iniciar

az datafactory pipeline-run show \
  --factory-name $ADF_NAME \
  --resource-group $RESOURCE_GROUP \
  --run-id $RUN_ID \
  --output table

# -------------------------------------------------------
# Aguardar e verificar até o pipeline finalizar (polling)
# -------------------------------------------------------
# while true; do
#   STATUS=$(az datafactory pipeline-run show \
#     --factory-name $ADF_NAME \
#     --resource-group $RESOURCE_GROUP \
#     --run-id $RUN_ID \
#     --query "status" \
#     --output tsv)
#
#   echo "Status atual: $STATUS"
#
#   if [[ "$STATUS" == "Succeeded" || "$STATUS" == "Failed" || "$STATUS" == "Cancelled" ]]; then
#     echo "Pipeline finalizado com status: $STATUS"
#     break
#   fi
#
#   sleep 10   # Verifica a cada 10 segundos
# done

# Listar execuções de um pipeline
# az datafactory pipeline-run query-by-factory \
#   --factory-name $ADF_NAME \
#   --resource-group $RESOURCE_GROUP \
#   --last-updated-after "2024-01-01T00:00:00Z" \
#   --last-updated-before "2024-12-31T23:59:59Z" \
#   --output table

# =============================================================
# PARTE 6 — TRIGGERS (Agendamento de pipelines)
# =============================================================
# Um Trigger define quando o pipeline é executado automaticamente.
# Pode ser por horário (schedule), por evento (chegada de arquivo) ou tumbling window.

echo ""
echo "=== Criando Trigger de Agendamento ==="

# -------------------------------------------------------
# Trigger de agendamento — executa o pipeline diariamente às 02:00
# recurrence.frequency: Minute, Hour, Day, Week, Month
# recurrence.interval: A cada N unidades da frequência escolhida
# -------------------------------------------------------
cat > /tmp/trigger_diario.json << 'EOF'
{
  "type": "ScheduleTrigger",
  "typeProperties": {
    "recurrence": {
      "frequency": "Day",
      "interval": 1,
      "startTime": "2024-01-01T02:00:00",
      "timeZone": "E. South America Standard Time"
    }
  },
  "pipelines": [
    {
      "pipelineReference": {
        "referenceName": "pipeline-vendas-csv-para-sql",
        "type": "PipelineReference"
      }
    }
  ]
}
EOF

az datafactory trigger create \
  --factory-name $ADF_NAME \
  --resource-group $RESOURCE_GROUP \
  --trigger-name "trigger-diario-2h" \
  --properties @/tmp/trigger_diario.json

# Ativar o trigger (por padrão ele é criado parado)
az datafactory trigger start \
  --factory-name $ADF_NAME \
  --resource-group $RESOURCE_GROUP \
  --trigger-name "trigger-diario-2h"

echo "Trigger criado e ativado!"

# Listar triggers
az datafactory trigger list \
  --factory-name $ADF_NAME \
  --resource-group $RESOURCE_GROUP \
  --output table

echo ""
echo "========================================="
echo "Data Factory configurado com sucesso!"
echo "Próximo passo: execute 06_synapse.sh"
echo "========================================="
