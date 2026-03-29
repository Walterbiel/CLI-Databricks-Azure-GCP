#!/bin/bash
# =============================================================
# 05_dataflow.sh
# GCP CLI — Google Cloud Dataflow
#
# Objetivo: Criar e gerenciar jobs Dataflow via CLI.
#
# O que é o Dataflow?
#   Serviço gerenciado para pipelines de dados baseado no
#   Apache Beam. Suporta batch e streaming.
#
# Conceitos:
#   Job:      Um pipeline em execução
#   Template: Pipeline pré-empacotado (Classic ou Flex Template)
#   Worker:   Máquina que processa os dados
#   Pipeline: Sequência de transformações nos dados
# =============================================================

PROJETO=$(gcloud config get-value project 2>/dev/null)
REGIAO="southamerica-east1"
BUCKET="${PROJETO}-temp-jobs"

echo "=== Google Cloud Dataflow ==="
echo "Projeto: $PROJETO"

# =============================================================
# PARTE 1 — LISTAR E MONITORAR JOBS
# =============================================================

echo ""
echo "=== Listando jobs Dataflow ==="

# Listar todos os jobs na região
gcloud dataflow jobs list \
  --region=$REGIAO \
  --project=$PROJETO \
  --format="table(id, name, currentState, startTime, type)" 2>/dev/null || \
  echo "Sem jobs ou autenticação necessária."

# -------------------------------------------------------
# Filtrar por status
# Status possíveis: JOB_STATE_RUNNING, JOB_STATE_DONE, JOB_STATE_FAILED
# -------------------------------------------------------
# gcloud dataflow jobs list \
#   --region=$REGIAO \
#   --filter="currentState=JOB_STATE_RUNNING" \
#   --format="table(id, name, startTime)"

# =============================================================
# PARTE 2 — EXECUTAR JOB COM TEMPLATE CLÁSSICO
# =============================================================
# Os Classic Templates são pipelines pré-construídos pelo Google.
# Úteis para operações comuns sem precisar escrever código.

echo ""
echo "=== Templates Dataflow disponíveis (exemplos) ==="

cat << 'TEMPLATES'
TEMPLATES CLÁSSICOS MAIS USADOS PARA DADOS:

1. GCS Text to BigQuery
   gs://dataflow-templates/latest/GCS_Text_to_BigQuery
   → CSV/JSON do GCS para tabela BigQuery

2. BigQuery to Cloud Storage
   gs://dataflow-templates/latest/BigQuery_to_GCS
   → Exportar tabela BigQuery para GCS

3. GCS Avro to BigQuery
   gs://dataflow-templates/latest/GCS_Avro_to_BigQuery
   → Arquivos Avro do GCS para BigQuery

4. Pub/Sub to BigQuery (Streaming)
   gs://dataflow-templates/latest/PubSub_to_BigQuery
   → Mensagens do Pub/Sub para BigQuery em tempo real

5. GCS Text to Cloud Spanner
   gs://dataflow-templates/latest/GCS_Text_to_Cloud_Spanner
   → CSV para Cloud Spanner

6. JDBC to BigQuery
   gs://dataflow-templates/latest/Jdbc_to_BigQuery
   → Banco de dados JDBC para BigQuery
TEMPLATES

# -------------------------------------------------------
# Executar template: GCS CSV → BigQuery
# -------------------------------------------------------
executar_csv_para_bigquery() {
    local JOB_NAME="carga-vendas-bq-$(date +%Y%m%d%H%M%S)"

    echo ""
    echo "Iniciando job: $JOB_NAME"

    gcloud dataflow jobs run $JOB_NAME \
      --gcs-location "gs://dataflow-templates/latest/GCS_Text_to_BigQuery" \
      --region $REGIAO \
      --project $PROJETO \
      --staging-location "gs://${BUCKET}/staging/" \
      --parameters \
javascriptTextTransformGcsPath="",\
javascriptTextTransformFunctionName="",\
JSONPath="gs://${BUCKET}/schemas/vendas_schema.json",\
inputFilePattern="gs://${PROJETO}-datalake/raw/vendas/*.csv",\
outputTable="${PROJETO}:raw_data.vendas_dataflow",\
bigQueryLoadingTemporaryDirectory="gs://${BUCKET}/tmp/" \
      2>/dev/null

    echo "Job iniciado!"
}

# =============================================================
# PARTE 3 — EXECUTAR FLEX TEMPLATE (mais moderno)
# =============================================================
# Flex Templates são containers Docker — mais flexíveis que os Classic.
# Você pode criar seu próprio Flex Template com código Apache Beam.

executar_flex_template() {
    echo ""
    echo "=== Executar Flex Template ==="

    # Usando um Flex Template do Google (Pub/Sub para BigQuery)
    gcloud dataflow flex-template run "ingestao-pubsub-bq-$(date +%Y%m%d%H%M)" \
      --template-file-gcs-location "gs://dataflow-templates/latest/flex/PubSub_to_BigQuery" \
      --region=$REGIAO \
      --project=$PROJETO \
      --parameters \
inputTopic="projects/${PROJETO}/topics/topico-eventos",\
outputTableSpec="${PROJETO}:raw_data.eventos_streaming" \
      2>/dev/null
}

# =============================================================
# PARTE 4 — MONITORAR E GERENCIAR JOBS
# =============================================================

echo ""
echo "=== Monitorando jobs ==="

monitorar_job() {
    local JOB_ID=$1

    echo "Monitorando job: $JOB_ID"

    while true; do
        STATUS=$(gcloud dataflow jobs describe $JOB_ID \
          --region=$REGIAO \
          --project=$PROJETO \
          --format="value(currentState)" 2>/dev/null)

        echo "  [$(date '+%H:%M:%S')] Status: $STATUS"

        case $STATUS in
            "JOB_STATE_DONE")
                echo "✓ Job concluído com sucesso!"
                return 0
                ;;
            "JOB_STATE_FAILED"|"JOB_STATE_CANCELLED")
                echo "✗ Job finalizado com problema: $STATUS"
                # Ver mensagens de erro
                gcloud dataflow jobs describe $JOB_ID \
                  --region=$REGIAO \
                  --format="value(currentStateTime)" 2>/dev/null
                return 1
                ;;
        esac

        sleep 30
    done
}

# Ver detalhes completos de um job
# gcloud dataflow jobs describe JOB-ID-AQUI \
#   --region=$REGIAO \
#   --project=$PROJETO

# Cancelar job em execução
# gcloud dataflow jobs cancel JOB-ID-AQUI \
#   --region=$REGIAO \
#   --project=$PROJETO

# Drenar job de streaming (finaliza processando mensagens pendentes)
# gcloud dataflow jobs drain JOB-ID-AQUI \
#   --region=$REGIAO \
#   --project=$PROJETO

# =============================================================
# PARTE 5 — EXEMPLO COMPLETO: PIPELINE APACHE BEAM
# =============================================================

echo ""
echo "=== Exemplo de pipeline Apache Beam (código Python) ==="

cat << 'BEAM_EXEMPLO'
# ============================================================
# pipeline_vendas.py
# Pipeline Apache Beam para processar vendas
# Execute localmente ou no Dataflow
# ============================================================

import apache_beam as beam
from apache_beam.options.pipeline_options import PipelineOptions
from apache_beam.io.gcp.bigquery import WriteToBigQuery

# Opções do pipeline
options = PipelineOptions(
    project='MEU-PROJETO',
    region='southamerica-east1',
    job_name='pipeline-vendas-processamento',
    temp_location='gs://meu-projeto-temp-jobs/temp/',
    staging_location='gs://meu-projeto-temp-jobs/staging/',
    runner='DataflowRunner',       # 'DirectRunner' para rodar local
    setup_file='./setup.py'
)

def normalizar_regiao(elemento):
    """Padroniza o nome das regiões para análise."""
    regiao_map = {
        'sp': 'Sudeste', 'rj': 'Sudeste', 'mg': 'Sudeste',
        'pr': 'Sul', 'sc': 'Sul', 'rs': 'Sul'
    }
    sigla = elemento.get('uf', '').lower()
    elemento['regiao_normalizada'] = regiao_map.get(sigla, 'Outras')
    return elemento

# Schema da tabela destino no BigQuery
SCHEMA_DESTINO = {
    'fields': [
        {'name': 'id', 'type': 'INTEGER'},
        {'name': 'produto', 'type': 'STRING'},
        {'name': 'valor', 'type': 'FLOAT'},
        {'name': 'regiao_normalizada', 'type': 'STRING'},
        {'name': 'processado_em', 'type': 'TIMESTAMP'},
    ]
}

# Construir e executar o pipeline
with beam.Pipeline(options=options) as pipeline:
    (
        pipeline
        | 'Ler CSV do GCS' >> beam.io.ReadFromText(
            'gs://meu-projeto-datalake/raw/vendas/*.csv',
            skip_header_lines=1
        )
        | 'Parsear CSV' >> beam.Map(lambda linha: {
            campo: valor for campo, valor in zip(
                ['id', 'data', 'produto', 'quantidade', 'valor', 'uf'],
                linha.split(',')
            )
        })
        | 'Normalizar regiões' >> beam.Map(normalizar_regiao)
        | 'Filtrar valores válidos' >> beam.Filter(
            lambda x: float(x.get('valor', 0)) > 0
        )
        | 'Salvar no BigQuery' >> WriteToBigQuery(
            table='MEU-PROJETO:analytics.vendas_processadas',
            schema=SCHEMA_DESTINO,
            write_disposition=beam.io.BigQueryDisposition.WRITE_APPEND
        )
    )

print("Pipeline executado!")

# Para rodar no Dataflow:
# python pipeline_vendas.py \
#   --runner=DataflowRunner \
#   --project=MEU-PROJETO \
#   --region=southamerica-east1
BEAM_EXEMPLO

echo ""
echo "========================================="
echo "Script de Dataflow concluído!"
echo "Próximo passo: execute 06_dataproc.sh"
echo "========================================="
