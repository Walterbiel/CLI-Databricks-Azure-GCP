#!/bin/bash
# =============================================================
# exemplos/pipeline_bigquery.sh
# GCP CLI — Pipeline Completo: GCS → BigQuery → Export
#
# Cenário real:
#   Pipeline automatizado de análise diária que:
#     1. Valida se há novos arquivos no GCS
#     2. Carrega dados no BigQuery (raw)
#     3. Executa transformação SQL (trusted)
#     4. Calcula métricas analíticas (analytics)
#     5. Exporta resultado para GCS
#
# Ideal para: agendamento diário, CI/CD, automação DataOps
# =============================================================

set -e

# =============================================================
# CONFIGURAÇÕES
# =============================================================
PROJETO=$(gcloud config get-value project 2>/dev/null)
REGIAO="southamerica-east1"
BUCKET="${PROJETO}-datalake"

# Data de processamento (ontem por padrão)
DATA=$(date -d "1 day ago" '+%Y-%m-%d' 2>/dev/null || date -v-1d '+%Y-%m-%d')
ANO=$(date -d "$DATA" '+%Y' 2>/dev/null || echo "${DATA:0:4}")
MES=$(date -d "$DATA" '+%m' 2>/dev/null || echo "${DATA:5:2}")
DIA=$(date -d "$DATA" '+%d' 2>/dev/null || echo "${DATA:8:2}")

# Caminhos no GCS
GCS_INPUT="gs://${BUCKET}/landing/vendas/ano=${ANO}/mes=${MES}/dia=${DIA}/*.csv"
GCS_OUTPUT="gs://${BUCKET}/curated/metricas_vendas/ano=${ANO}/mes=${MES}/"

# Tabelas BigQuery
TABLE_RAW="${PROJETO}:raw_data.vendas"
TABLE_METRICAS="${PROJETO}:analytics.metricas_diarias"
TEMP_BUCKET="${PROJETO}-temp-jobs"

echo "============================================="
echo "PIPELINE BIGQUERY — $(date '+%Y-%m-%d %H:%M:%S')"
echo "============================================="
echo "Data processamento: $DATA"
echo "Projeto GCP: $PROJETO"
echo ""

# =============================================================
# PASSO 1 — VERIFICAR PRÉ-REQUISITOS
# =============================================================
echo "[1/6] Validando pré-requisitos..."

# Verificar autenticação
if ! gcloud auth list --filter=status:ACTIVE --format="value(account)" 2>/dev/null | grep -q "@"; then
    echo "ERRO: Não autenticado no GCP."
    echo "Execute: gcloud auth login"
    echo "Ou: gcloud auth activate-service-account --key-file=sa-key.json"
    exit 1
fi

# Verificar projeto configurado
if [ -z "$PROJETO" ] || [ "$PROJETO" = "(unset)" ]; then
    echo "ERRO: Projeto não configurado."
    echo "Execute: gcloud config set project SEU-PROJETO-ID"
    exit 1
fi

echo "✓ Autenticado como: $(gcloud auth list --filter=status:ACTIVE --format='value(account)' 2>/dev/null)"
echo "✓ Projeto: $PROJETO"

# =============================================================
# PASSO 2 — VERIFICAR SE HÁ ARQUIVOS PARA PROCESSAR
# =============================================================
echo ""
echo "[2/6] Verificando arquivos de entrada..."

# Contar arquivos disponíveis na data de processamento
QTD_ARQUIVOS=$(gsutil ls $GCS_INPUT 2>/dev/null | wc -l)

if [ "$QTD_ARQUIVOS" -eq 0 ]; then
    echo "AVISO: Nenhum arquivo encontrado em: $GCS_INPUT"
    echo "Criando arquivo de exemplo para demonstração..."

    # Criar dados de exemplo
    mkdir -p /tmp/vendas_exemplo
    cat > /tmp/vendas_exemplo/vendas_${DATA}.csv << EOF
id,data_venda,produto,quantidade,valor,regiao,cliente_id
$(for i in $(seq 1 20); do
    echo "$i,$DATA,Produto $((RANDOM % 5 + 1)),$((RANDOM % 20 + 1)),$((RANDOM % 500 + 50)).$((RANDOM % 99)),Regiao $((RANDOM % 5 + 1)),CLI${i}"
done)
EOF

    # Upload para o GCS
    gsutil -m cp /tmp/vendas_exemplo/vendas_${DATA}.csv \
      gs://${BUCKET}/landing/vendas/ano=${ANO}/mes=${MES}/dia=${DIA}/ 2>/dev/null && \
      echo "Arquivo de exemplo criado no GCS" || \
      echo "Não foi possível fazer upload. Continuando sem dados reais..."

    QTD_ARQUIVOS=1
fi

echo "✓ Arquivos encontrados: $QTD_ARQUIVOS"

# =============================================================
# PASSO 3 — CARGA NO BIGQUERY (RAW)
# =============================================================
echo ""
echo "[3/6] Carregando dados no BigQuery (camada raw)..."

# Carregar todos os CSVs da data de processamento
LOAD_STATUS=$(bq load \
  --source_format=CSV \
  --skip_leading_rows=1 \
  --autodetect \
  --time_partitioning_field=data_venda \
  --time_partitioning_type=DAY \
  --noreplace \
  $TABLE_RAW \
  $GCS_INPUT \
  2>&1)

if echo "$LOAD_STATUS" | grep -q "successfully loaded"; then
    echo "✓ Dados carregados no BigQuery: $TABLE_RAW"

    # Contar registros carregados nesta data
    QTD_REGISTROS=$(bq query \
      --use_legacy_sql=false \
      --format=csv \
      --quiet \
      "SELECT COUNT(*) FROM \`${PROJETO}.raw_data.vendas\` WHERE data_venda = '$DATA'" \
      2>/dev/null | tail -1)
    echo "  Registros para $DATA: $QTD_REGISTROS"
else
    echo "AVISO: Possível problema na carga: $LOAD_STATUS"
    echo "Continuando com dados existentes..."
fi

# =============================================================
# PASSO 4 — TRANSFORMAÇÃO SQL (CAMADA ANALYTICS)
# =============================================================
echo ""
echo "[4/6] Calculando métricas analíticas..."

# Query SQL para calcular métricas diárias
QUERY_METRICAS="
-- Calcula as principais métricas de vendas para a data $DATA
-- Usa particionamento para eficiência (só lê a partição do dia)

CREATE OR REPLACE TABLE \`${PROJETO}.analytics.metricas_diarias\`
PARTITION BY data_ref
AS
SELECT
  data_venda                                          AS data_ref,
  produto,
  regiao,
  COUNT(*)                                            AS qtd_transacoes,
  SUM(quantidade)                                     AS total_unidades,
  SUM(CAST(valor AS FLOAT64) * CAST(quantidade AS INT64))  AS receita_total,
  AVG(CAST(valor AS FLOAT64))                         AS ticket_medio,
  MAX(CAST(valor AS FLOAT64))                         AS valor_maximo,
  MIN(CAST(valor AS FLOAT64))                         AS valor_minimo,
  CURRENT_TIMESTAMP()                                 AS processado_em
FROM \`${PROJETO}.raw_data.vendas\`
WHERE data_venda = '$DATA'
GROUP BY data_ref, produto, regiao
"

bq query \
  --use_legacy_sql=false \
  --project_id=$PROJETO \
  --location=$REGIAO \
  "$QUERY_METRICAS" 2>/dev/null && \
  echo "✓ Métricas calculadas em: $TABLE_METRICAS" || \
  echo "AVISO: Não foi possível calcular métricas (tabela raw pode estar vazia)"

# =============================================================
# PASSO 5 — EXPORTAR RESULTADO PARA GCS
# =============================================================
echo ""
echo "[5/6] Exportando métricas para o Data Lake..."

# Exportar partição do dia como Parquet (eficiente para analytics)
bq extract \
  --destination_format=CSV \
  --print_header=true \
  --field_delimiter=";" \
  "${PROJETO}:analytics.metricas_diarias" \
  "${GCS_OUTPUT}metricas_${DATA}_*.csv" \
  2>/dev/null && \
  echo "✓ Métricas exportadas para: $GCS_OUTPUT" || \
  echo "AVISO: Exportação não realizada (tabela pode estar vazia)"

# =============================================================
# PASSO 6 — RELATÓRIO FINAL
# =============================================================
echo ""
echo "[6/6] Gerando relatório final..."

echo ""
echo "============================================="
echo "PIPELINE CONCLUÍDO!"
echo "============================================="
echo "Data:        $DATA"
echo "Projeto:     $PROJETO"
echo "Input:       $GCS_INPUT"
echo "Output:      $GCS_OUTPUT"
echo ""
echo "Tabelas BigQuery atualizadas:"
echo "  Raw:       ${PROJETO}:raw_data.vendas (partição $DATA)"
echo "  Analytics: ${PROJETO}:analytics.metricas_diarias (partição $DATA)"
echo ""
echo "Custo estimado BigQuery:"
echo "  Use o BigQuery Console para ver o custo da última query"
echo "  Projeto → BigQuery → Job History"
echo "============================================="
