#!/bin/bash
# =============================================================
# exemplos/pipeline_ingestao.sh
# Azure CLI — Exemplo Prático: Pipeline Completo de Ingestão
#
# Cenário real:
#   Um sistema ERP gera arquivos CSV diariamente com dados de vendas.
#   Este script automatiza o processo de:
#     1. Criar a infraestrutura necessária (uma única vez)
#     2. Fazer upload dos arquivos CSV para o Data Lake
#     3. Mover os dados para a camada processada
#     4. Disparar o pipeline do Data Factory
#     5. Verificar o resultado
#
# Ideal para: rodar em CI/CD, cron job ou scheduler
# =============================================================

set -e   # Para a execução se qualquer comando falhar
# set -x   # Descomente para ver cada comando executado (debug)

# =============================================================
# CONFIGURAÇÕES (adapte para seu ambiente)
# =============================================================
RESOURCE_GROUP="rg-pipeline-producao"
LOCATION="brazilsouth"
STORAGE_ACCOUNT="datalakeproducao"
CONTAINER_LANDING="landing-zone"
CONTAINER_RAW="raw"
ADF_NAME="adf-pipeline-vendas"
PIPELINE_NAME="pipeline-ingestao-diaria"

# Data de hoje para organizar os arquivos por partição
DATA_HOJE=$(date +"%Y/%m/%d")
ARQUIVO_LOCAL="./dados/vendas_$(date +%Y%m%d).csv"

echo "============================================="
echo "PIPELINE DE INGESTÃO — $(date '+%Y-%m-%d %H:%M:%S')"
echo "============================================="
echo "Data de processamento: $DATA_HOJE"
echo "Arquivo a ingerir: $ARQUIVO_LOCAL"
echo ""

# =============================================================
# PASSO 1 — VALIDAR PRÉ-REQUISITOS
# =============================================================
echo "[1/6] Validando pré-requisitos..."

# Verificar se está autenticado no Azure
if ! az account show &> /dev/null; then
    echo "ERRO: Não autenticado na Azure CLI."
    echo "Execute: az login --service-principal ..."
    exit 1
fi

# Verificar se o arquivo existe
if [ ! -f "$ARQUIVO_LOCAL" ]; then
    echo "AVISO: Arquivo não encontrado: $ARQUIVO_LOCAL"
    echo "Criando arquivo de exemplo para demonstração..."

    mkdir -p ./dados
    cat > "$ARQUIVO_LOCAL" << 'CSVEOF'
id_venda,data,produto,quantidade,valor,regiao
1,2024-01-15,Produto A,10,150.00,Sul
2,2024-01-15,Produto B,5,89.90,Sudeste
3,2024-01-15,Produto C,20,45.00,Norte
4,2024-01-15,Produto A,3,150.00,Centro-Oeste
5,2024-01-15,Produto D,8,220.00,Nordeste
CSVEOF
    echo "Arquivo de exemplo criado em: $ARQUIVO_LOCAL"
fi

echo "✓ Pré-requisitos validados"

# =============================================================
# PASSO 2 — OBTER CREDENCIAIS DO STORAGE
# =============================================================
echo ""
echo "[2/6] Obtendo credenciais..."

# Obtém a chave de acesso — evita ter que passar --account-key toda hora
ACCOUNT_KEY=$(az storage account keys list \
  --account-name $STORAGE_ACCOUNT \
  --resource-group $RESOURCE_GROUP \
  --query "[0].value" \
  --output tsv 2>/dev/null)

if [ -z "$ACCOUNT_KEY" ]; then
    echo "ERRO: Não foi possível obter a chave do Storage Account."
    echo "Verifique se $STORAGE_ACCOUNT existe em $RESOURCE_GROUP"
    exit 1
fi

echo "✓ Credenciais obtidas"

# =============================================================
# PASSO 3 — UPLOAD PARA A LANDING ZONE
# =============================================================
echo ""
echo "[3/6] Upload do arquivo para a Landing Zone..."

# Caminho de destino com particionamento por data
# Esse padrão facilita queries no Synapse e Data Factory
BLOB_DESTINO="vendas/ano=$(date +%Y)/mes=$(date +%m)/dia=$(date +%d)/$(basename $ARQUIVO_LOCAL)"

az storage blob upload \
  --account-name $STORAGE_ACCOUNT \
  --account-key $ACCOUNT_KEY \
  --container-name $CONTAINER_LANDING \
  --file $ARQUIVO_LOCAL \
  --name $BLOB_DESTINO \
  --overwrite true \
  --output none

echo "✓ Upload concluído: $CONTAINER_LANDING/$BLOB_DESTINO"

# =============================================================
# PASSO 4 — VALIDAR O ARQUIVO ENVIADO
# =============================================================
echo ""
echo "[4/6] Validando arquivo enviado..."

# Verificar se o blob foi criado com o tamanho correto
BLOB_INFO=$(az storage blob show \
  --account-name $STORAGE_ACCOUNT \
  --account-key $ACCOUNT_KEY \
  --container-name $CONTAINER_LANDING \
  --name $BLOB_DESTINO \
  --output json)

BLOB_SIZE=$(echo $BLOB_INFO | python3 -c "import sys,json; print(json.load(sys.stdin)['properties']['contentLength'])")
echo "✓ Blob validado — Tamanho: $BLOB_SIZE bytes"

# =============================================================
# PASSO 5 — DISPARAR PIPELINE DO DATA FACTORY
# =============================================================
echo ""
echo "[5/6] Disparando pipeline do Data Factory..."

# Passa parâmetros para o pipeline (data do processamento, caminho do arquivo)
RUN_ID=$(az datafactory pipeline create-run \
  --factory-name $ADF_NAME \
  --resource-group $RESOURCE_GROUP \
  --pipeline-name $PIPELINE_NAME \
  --parameters "{\"data_processamento\":\"$DATA_HOJE\",\"blob_origem\":\"$BLOB_DESTINO\"}" \
  --query "runId" \
  --output tsv 2>/dev/null)

echo "Pipeline iniciado — Run ID: $RUN_ID"

# =============================================================
# PASSO 6 — MONITORAR EXECUÇÃO DO PIPELINE
# =============================================================
echo ""
echo "[6/6] Monitorando execução..."

MAX_TENTATIVAS=30       # Máximo de 30 verificações
INTERVALO=20            # A cada 20 segundos
TENTATIVA=0

while [ $TENTATIVA -lt $MAX_TENTATIVAS ]; do
    TENTATIVA=$((TENTATIVA + 1))

    STATUS=$(az datafactory pipeline-run show \
      --factory-name $ADF_NAME \
      --resource-group $RESOURCE_GROUP \
      --run-id $RUN_ID \
      --query "status" \
      --output tsv 2>/dev/null)

    echo "  Tentativa $TENTATIVA/$MAX_TENTATIVAS — Status: $STATUS — $(date '+%H:%M:%S')"

    case $STATUS in
        "Succeeded")
            echo ""
            echo "============================================="
            echo "✓ PIPELINE CONCLUÍDO COM SUCESSO!"
            echo "============================================="
            echo "Run ID:         $RUN_ID"
            echo "Arquivo:        $ARQUIVO_LOCAL"
            echo "Destino:        $CONTAINER_LANDING/$BLOB_DESTINO"
            echo "Processamento:  $DATA_HOJE"
            echo ""
            exit 0
            ;;
        "Failed")
            echo ""
            echo "============================================="
            echo "✗ PIPELINE FALHOU!"
            echo "============================================="
            echo "Run ID: $RUN_ID"
            echo "Verifique o portal do Azure Data Factory para detalhes."
            exit 1
            ;;
        "Cancelled")
            echo "Pipeline foi cancelado."
            exit 1
            ;;
        *)
            # Ainda rodando — aguarda e tenta de novo
            sleep $INTERVALO
            ;;
    esac
done

echo "TIMEOUT: Pipeline ainda rodando após $((MAX_TENTATIVAS * INTERVALO)) segundos."
echo "Verifique manualmente: Run ID = $RUN_ID"
exit 2
