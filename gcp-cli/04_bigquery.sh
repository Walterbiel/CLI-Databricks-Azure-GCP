#!/bin/bash
# =============================================================
# 04_bigquery.sh
# GCP CLI — BigQuery
#
# Objetivo: Criar datasets, carregar dados, executar queries
#           e gerenciar tabelas no BigQuery via CLI.
#
# Ferramentas:
#   bq     → CLI dedicada ao BigQuery (mais usada)
#   gcloud → Gerenciamento via gcloud bigquery (alternativa)
#
# Conceitos:
#   Project:  Projeto GCP que contém tudo
#   Dataset:  "Banco de dados" ou "schema" — agrupa tabelas
#   Table:    Tabela de dados (pode ser nativa, externa ou view)
#   Job:      Operação assíncrona (query, load, export, copy)
#   Slot:     Unidade de capacidade computacional do BigQuery
# =============================================================

# =============================================================
# VARIÁVEIS
# =============================================================
PROJETO=$(gcloud config get-value project 2>/dev/null)
REGIAO_BQ="southamerica-east1"    # Região do BigQuery (Brasil)
BUCKET="${PROJETO}-datalake"      # Bucket GCS para carga/exportação

echo "=== BigQuery CLI ==="
echo "Projeto: $PROJETO"
echo "Região: $REGIAO_BQ"

# =============================================================
# PARTE 1 — GERENCIAR DATASETS
# =============================================================

echo ""
echo "=== Criando datasets ==="

# -------------------------------------------------------
# Criar dataset (equivalente ao "schema" em bancos relacionais)
# --location: onde os dados ficam armazenados fisicamente
# --default-table-expiration: expiração automática das tabelas (em segundos)
# -------------------------------------------------------

# Dataset para dados brutos (landing/raw)
bq mk \
  --dataset \
  --location=$REGIAO_BQ \
  --description "Dados brutos ingeridos das fontes" \
  ${PROJETO}:raw_data 2>/dev/null && \
  echo "Dataset 'raw_data' criado!" || \
  echo "Dataset 'raw_data' já existe."

# Dataset para dados transformados (silver/trusted)
bq mk \
  --dataset \
  --location=$REGIAO_BQ \
  --description "Dados tratados e enriquecidos" \
  ${PROJETO}:trusted_data 2>/dev/null && \
  echo "Dataset 'trusted_data' criado!"

# Dataset para dados analíticos (gold/curated)
bq mk \
  --dataset \
  --location=$REGIAO_BQ \
  --description "Dados prontos para análise e dashboards" \
  ${PROJETO}:analytics 2>/dev/null && \
  echo "Dataset 'analytics' criado!"

# Dataset temporário — tabelas expiram em 24h (86400 segundos)
bq mk \
  --dataset \
  --location=$REGIAO_BQ \
  --default-table-expiration=86400 \
  --description "Dataset temporário — tabelas expiram em 24h" \
  ${PROJETO}:temp_jobs 2>/dev/null && \
  echo "Dataset 'temp_jobs' criado!"

# -------------------------------------------------------
# Listar datasets do projeto
# -------------------------------------------------------
echo ""
echo "Datasets no projeto $PROJETO:"
bq ls --project_id=$PROJETO 2>/dev/null

# Ver informações detalhadas de um dataset
# bq show ${PROJETO}:raw_data

# =============================================================
# PARTE 2 — CRIAR TABELAS
# =============================================================

echo ""
echo "=== Criando tabelas ==="

# -------------------------------------------------------
# Criar tabela com schema definido manualmente
# Tipos suportados: STRING, INTEGER, FLOAT, NUMERIC, BOOLEAN,
#                   TIMESTAMP, DATE, TIME, DATETIME, BYTES,
#                   RECORD (STRUCT), GEOGRAPHY, JSON
# -------------------------------------------------------
bq mk \
  --table \
  --description "Tabela de vendas brutas" \
  --time_partitioning_field data_venda \
  --time_partitioning_type DAY \
  --clustering_fields produto,regiao \
  ${PROJETO}:raw_data.vendas \
  "id:INTEGER,data_venda:DATE,produto:STRING,quantidade:INTEGER,valor:FLOAT,regiao:STRING,cliente_id:STRING,criado_em:TIMESTAMP" \
  2>/dev/null && \
  echo "Tabela 'raw_data.vendas' criada!" || \
  echo "Tabela já existe."

# -------------------------------------------------------
# Criar tabela com schema em arquivo JSON (melhor para schemas complexos)
# -------------------------------------------------------
cat > /tmp/schema_vendas.json << 'EOF'
[
  {"name": "id", "type": "INTEGER", "mode": "REQUIRED", "description": "ID único da venda"},
  {"name": "data_venda", "type": "DATE", "mode": "REQUIRED", "description": "Data da venda"},
  {"name": "produto", "type": "STRING", "mode": "REQUIRED", "description": "Nome do produto"},
  {"name": "quantidade", "type": "INTEGER", "mode": "NULLABLE", "description": "Quantidade vendida"},
  {"name": "valor", "type": "NUMERIC", "mode": "NULLABLE", "description": "Valor unitário"},
  {"name": "regiao", "type": "STRING", "mode": "NULLABLE", "description": "Região de venda"},
  {
    "name": "endereco",
    "type": "RECORD",
    "mode": "NULLABLE",
    "description": "Endereço do cliente",
    "fields": [
      {"name": "cidade", "type": "STRING"},
      {"name": "estado", "type": "STRING"},
      {"name": "cep", "type": "STRING"}
    ]
  },
  {"name": "criado_em", "type": "TIMESTAMP", "mode": "REQUIRED", "description": "Timestamp de criação"}
]
EOF

# bq mk \
#   --table \
#   --time_partitioning_field data_venda \
#   ${PROJETO}:raw_data.vendas_detalhadas \
#   /tmp/schema_vendas.json

# =============================================================
# PARTE 3 — CARREGAR DADOS (LOAD)
# =============================================================

echo ""
echo "=== Carregando dados no BigQuery ==="

# -------------------------------------------------------
# Criar CSV de exemplo para carregar
# -------------------------------------------------------
cat > /tmp/vendas.csv << 'EOF'
id,data_venda,produto,quantidade,valor,regiao
1,2024-01-15,Produto A,10,150.00,Sul
2,2024-01-15,Produto B,5,89.90,Sudeste
3,2024-01-16,Produto C,20,45.00,Norte
4,2024-01-16,Produto A,3,150.00,Centro-Oeste
5,2024-01-17,Produto D,8,220.00,Nordeste
6,2024-01-17,Produto B,12,89.90,Sul
7,2024-01-18,Produto C,7,45.00,Sudeste
8,2024-01-18,Produto E,1,550.00,Norte
EOF

# -------------------------------------------------------
# Carga de CSV LOCAL para BigQuery
# --autodetect: detecta o schema automaticamente
# --skip_leading_rows: pular linha de cabeçalho
# --source_format: CSV, NEWLINE_DELIMITED_JSON, AVRO, PARQUET, ORC
# -------------------------------------------------------
bq load \
  --source_format=CSV \
  --skip_leading_rows=1 \
  --autodetect \
  ${PROJETO}:raw_data.vendas \
  /tmp/vendas.csv 2>/dev/null && \
  echo "Dados carregados de CSV local!" || \
  echo "Erro ao carregar. Verifique a autenticação."

# -------------------------------------------------------
# Carga de arquivo no GCS para BigQuery
# Muito mais eficiente para arquivos grandes!
# -------------------------------------------------------
# bq load \
#   --source_format=CSV \
#   --skip_leading_rows=1 \
#   --autodetect \
#   ${PROJETO}:raw_data.vendas \
#   gs://${BUCKET}/raw/vendas/2024/*.csv

# -------------------------------------------------------
# Carga de Parquet (mais eficiente que CSV para analytics)
# -------------------------------------------------------
# bq load \
#   --source_format=PARQUET \
#   ${PROJETO}:raw_data.vendas_parquet \
#   gs://${BUCKET}/raw/vendas/*.parquet

# -------------------------------------------------------
# Carga incremental (APPEND) em vez de sobrescrever
# --replace: sobrescreve (WRITE_TRUNCATE) — padrão
# --noreplace: adiciona novos registros (WRITE_APPEND)
# -------------------------------------------------------
# bq load \
#   --source_format=CSV \
#   --skip_leading_rows=1 \
#   --noreplace \
#   ${PROJETO}:raw_data.vendas \
#   gs://${BUCKET}/raw/vendas/2024/02/*.csv

# =============================================================
# PARTE 4 — EXECUTAR QUERIES
# =============================================================

echo ""
echo "=== Executando queries ==="

# -------------------------------------------------------
# Query simples — retorno imediato no terminal
# --use_legacy_sql=false: sempre use SQL padrão (não Legacy SQL)
# --nouse_legacy_sql: atalho para o mesmo
# -------------------------------------------------------
bq query \
  --use_legacy_sql=false \
  --project_id=$PROJETO \
  "SELECT produto, regiao, SUM(quantidade) as total_qtd, SUM(valor * quantidade) as total_valor
   FROM \`${PROJETO}.raw_data.vendas\`
   GROUP BY produto, regiao
   ORDER BY total_valor DESC
   LIMIT 10" 2>/dev/null || \
  echo "Tabela ainda não tem dados ou autenticação necessária."

# -------------------------------------------------------
# Query com resultado salvo em tabela (CREATE TABLE AS)
# Ideal para criar tabelas derivadas ou materialized views
# --destination_table: salva resultado em uma tabela
# --replace: sobrescreve se existir
# -------------------------------------------------------
# bq query \
#   --use_legacy_sql=false \
#   --destination_table="${PROJETO}:analytics.vendas_por_regiao" \
#   --replace \
#   --project_id=$PROJETO \
#   "SELECT
#     regiao,
#     COUNT(*) as qtd_vendas,
#     SUM(valor * quantidade) as total_valor,
#     AVG(valor) as ticket_medio
#   FROM \`${PROJETO}.raw_data.vendas\`
#   GROUP BY regiao"

# -------------------------------------------------------
# Query com arquivo SQL externo
# Útil para queries longas ou que estão versionadas no Git
# -------------------------------------------------------
# bq query \
#   --use_legacy_sql=false \
#   --project_id=$PROJETO \
#   < ./queries/calcular_metricas.sql

# -------------------------------------------------------
# Query com parâmetros (evita SQL injection)
# -------------------------------------------------------
# bq query \
#   --use_legacy_sql=false \
#   --parameter='regiao:STRING:Sul' \
#   "SELECT * FROM \`${PROJETO}.raw_data.vendas\` WHERE regiao = @regiao"

# =============================================================
# PARTE 5 — EXPORTAR DADOS (EXTRACT)
# =============================================================

echo ""
echo "=== Exportando dados ==="

# -------------------------------------------------------
# Exportar tabela para GCS como CSV
# --destination_format: CSV, NEWLINE_DELIMITED_JSON, AVRO, PARQUET
# Use * no nome para gerar múltiplos arquivos (sharding)
# -------------------------------------------------------
# bq extract \
#   --destination_format=CSV \
#   --print_header=true \
#   ${PROJETO}:raw_data.vendas \
#   gs://${BUCKET}/exports/vendas/vendas_export_*.csv

# Exportar como Parquet (muito mais eficiente para analytics)
# bq extract \
#   --destination_format=PARQUET \
#   ${PROJETO}:analytics.vendas_por_regiao \
#   gs://${BUCKET}/exports/analytics/vendas_regiao_*.parquet

# =============================================================
# PARTE 6 — GERENCIAR TABELAS
# =============================================================

echo ""
echo "=== Gerenciando tabelas ==="

# Listar tabelas de um dataset
echo "Tabelas em raw_data:"
bq ls ${PROJETO}:raw_data 2>/dev/null

# Ver schema de uma tabela
# bq show --schema ${PROJETO}:raw_data.vendas

# Ver informações detalhadas (linhas, tamanho, etc.)
# bq show ${PROJETO}:raw_data.vendas

# Copiar tabela para outro dataset
# bq cp ${PROJETO}:raw_data.vendas ${PROJETO}:trusted_data.vendas_backup

# Deletar tabela (IRREVERSÍVEL!)
# bq rm -f ${PROJETO}:raw_data.tabela_antiga

# Deletar dataset inteiro (IRREVERSÍVEL!)
# bq rm -r -f ${PROJETO}:dataset_antigo

# =============================================================
# PARTE 7 — TABELAS PARTICIONADAS E CLUSTERIZADAS
# =============================================================

echo ""
echo "=== Boas práticas: particionamento e clusterização ==="

cat << 'BOAS_PRATICAS'
=================================================================
PARTICIONAMENTO — Divide a tabela em "pedaços" por coluna/tempo
  Benefício: Queries só leem as partições relevantes
  Economia: Pode reduzir custo em 90%+ para queries filtradas

  Exemplo de query otimizada:
  SELECT * FROM tabela WHERE data_venda = '2024-01-15'
  → Lê APENAS a partição de 2024-01-15 (não a tabela inteira!)

CLUSTERIZAÇÃO — Ordena os dados dentro da partição
  Benefício: Ainda mais eficiente para filtros em múltiplas colunas
  Geralmente usado junto com particionamento

  Recomendação:
  - Partição: coluna de data/timestamp
  - Cluster: colunas usadas em filtros WHERE e JOINs frequentes

Criar tabela com partição + cluster:
  bq mk --table \
    --time_partitioning_field data_venda \
    --time_partitioning_type DAY \
    --clustering_fields produto,regiao \
    projeto:dataset.tabela \
    "id:INTEGER,data_venda:DATE,produto:STRING,regiao:STRING,valor:FLOAT"
=================================================================
BOAS_PRATICAS

echo ""
echo "========================================="
echo "Script de BigQuery concluído!"
echo "Próximo passo: execute 05_dataflow.sh"
echo "========================================="
