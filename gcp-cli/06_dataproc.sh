#!/bin/bash
# =============================================================
# 06_dataproc.sh
# GCP CLI — Google Cloud Dataproc
#
# Objetivo: Criar clusters Spark gerenciados e executar
#           jobs PySpark via CLI.
#
# O que é o Dataproc?
#   Serviço gerenciado de Hadoop/Spark no GCP.
#   Você cria um cluster, executa seus jobs e deleta o cluster.
#   Muito mais barato que manter cluster permanente.
#
# Conceitos:
#   Cluster: Grupo de VMs executando Spark/Hadoop
#   Job:     Script PySpark, Spark SQL, Hive, Pig, etc.
#   Workflow: Sequência de jobs orquestrados
# =============================================================

PROJETO=$(gcloud config get-value project 2>/dev/null)
REGIAO="southamerica-east1"
ZONA="${REGIAO}-a"
BUCKET="${PROJETO}-datalake"
BUCKET_TEMP="${PROJETO}-temp-jobs"
CLUSTER_NAME="cluster-spark-dados"

echo "=== Google Cloud Dataproc ==="
echo "Projeto: $PROJETO"
echo "Cluster: $CLUSTER_NAME"

# =============================================================
# PARTE 1 — LISTAR CLUSTERS
# =============================================================

echo ""
echo "=== Clusters Dataproc ==="

gcloud dataproc clusters list \
  --region=$REGIAO \
  --project=$PROJETO \
  --format="table(clusterName, status.state, config.masterConfig.machineTypeUri, config.workerConfig.numInstances)" \
  2>/dev/null || echo "Sem clusters ou autenticação necessária."

# =============================================================
# PARTE 2 — CRIAR CLUSTER SPARK
# =============================================================

echo ""
echo "=== Criando cluster Spark ==="

# -------------------------------------------------------
# Cluster básico para desenvolvimento
# --num-workers: número de nós worker (mínimo 2)
# --worker-machine-type: tipo de VM (CPU e RAM)
#   n1-standard-2:  2 vCPUs, 7.5 GB RAM
#   n1-standard-4:  4 vCPUs, 15 GB RAM (bom balanço)
#   n1-standard-8:  8 vCPUs, 30 GB RAM
#   n1-highmem-4:   4 vCPUs, 26 GB RAM (mais RAM para Spark)
#
# --image-version: versão do Spark/Hadoop
#   2.1-debian11: Spark 3.3, Hadoop 3.3 (mais recente)
#   2.0-debian10: Spark 3.1, Hadoop 3.2 (estável)
# -------------------------------------------------------
gcloud dataproc clusters create $CLUSTER_NAME \
  --region=$REGIAO \
  --zone=$ZONA \
  --project=$PROJETO \
  --master-machine-type=n1-standard-4 \
  --master-boot-disk-size=100 \
  --num-workers=2 \
  --worker-machine-type=n1-standard-4 \
  --worker-boot-disk-size=100 \
  --image-version=2.1-debian11 \
  --temp-bucket=$BUCKET_TEMP \
  --enable-component-gateway \   # Ativa URLs para Spark UI, YARN, etc.
  --optional-components=JUPYTER \  # Instala Jupyter no cluster
  --metadata "PIP_PACKAGES=pandas==2.0.0 pyarrow==12.0.0 google-cloud-bigquery" \
  --initialization-actions gs://goog-dataproc-initialization-actions-${REGIAO}/python/pip-install.sh \
  2>/dev/null && \
  echo "Cluster criado: $CLUSTER_NAME" || \
  echo "Cluster já existe ou erro na criação."

# -------------------------------------------------------
# Cluster com auto-scaling (ajusta workers automaticamente)
# -------------------------------------------------------
criar_cluster_autoscaling() {
    # Primeiro cria a política de auto-scaling
    gcloud dataproc autoscaling-policies import minha-politica \
      --region=$REGIAO \
      --project=$PROJETO \
      --source=/dev/stdin << 'EOF'
workerConfig:
  maxInstances: 10
  minInstances: 2
  weight: 1
secondaryWorkerConfig:
  maxInstances: 20
  weight: 1
basicAlgorithm:
  cooldownPeriod: 4m
  yarnConfig:
    scaleUpFactor: 1.0
    scaleDownFactor: 1.0
    scaleUpMinWorkerFraction: 0.0
    scaleDownMinWorkerFraction: 0.0
    gracefulDecommissionTimeout: 3600s
EOF

    # Cria cluster com a política de auto-scaling
    gcloud dataproc clusters create "${CLUSTER_NAME}-autoscale" \
      --region=$REGIAO \
      --project=$PROJETO \
      --autoscaling-policy=minha-politica \
      --master-machine-type=n1-standard-4 \
      --worker-machine-type=n1-standard-4 \
      --num-workers=2 \
      --image-version=2.1-debian11 \
      2>/dev/null
}

# =============================================================
# PARTE 3 — EXECUTAR JOBS PYSPARK
# =============================================================

echo ""
echo "=== Executando jobs PySpark ==="

# -------------------------------------------------------
# Criar script PySpark de exemplo
# -------------------------------------------------------
cat > /tmp/processar_vendas.py << 'PYEOF'
"""
processar_vendas.py
Script PySpark para processar dados de vendas no Dataproc.
Lê do GCS, transforma e salva de volta no GCS como Parquet.
"""

import sys
from pyspark.sql import SparkSession
from pyspark.sql.functions import col, sum as spark_sum, avg, count, to_date, year, month

def main():
    # Lê argumentos da linha de comando
    # Isso permite parametrizar o job ao executar pela CLI
    input_path = sys.argv[1] if len(sys.argv) > 1 else "gs://MEU-PROJETO-datalake/raw/vendas/*.csv"
    output_path = sys.argv[2] if len(sys.argv) > 2 else "gs://MEU-PROJETO-datalake/trusted/vendas_agregadas/"

    print(f"Lendo de: {input_path}")
    print(f"Salvando em: {output_path}")

    # Inicializa SparkSession
    spark = SparkSession.builder \
        .appName("ProcessarVendas") \
        .config("spark.sql.sources.partitionOverwriteMode", "dynamic") \
        .getOrCreate()

    spark.sparkContext.setLogLevel("WARN")

    # Lê os dados CSV do GCS
    df = spark.read \
        .option("header", "true") \
        .option("inferSchema", "true") \
        .csv(input_path)

    print(f"Registros lidos: {df.count()}")

    # Transformações
    df_transformado = df \
        .withColumn("data_venda", to_date(col("data_venda"), "yyyy-MM-dd")) \
        .withColumn("ano", year(col("data_venda"))) \
        .withColumn("mes", month(col("data_venda")))

    # Agregação por produto e região
    df_agregado = df_transformado.groupBy("produto", "regiao", "ano", "mes").agg(
        spark_sum("quantidade").alias("total_quantidade"),
        spark_sum(col("valor") * col("quantidade")).alias("total_valor"),
        avg("valor").alias("ticket_medio"),
        count("*").alias("qtd_transacoes")
    )

    print(f"Partições calculadas: {df_agregado.count()}")

    # Salva como Parquet particionado por ano e mês
    df_agregado.write \
        .mode("overwrite") \
        .partitionBy("ano", "mes") \
        .parquet(output_path)

    print("Processamento concluído!")
    spark.stop()

if __name__ == "__main__":
    main()
PYEOF

# Upload do script para o GCS
gsutil cp /tmp/processar_vendas.py \
  gs://${BUCKET}/scripts/processar_vendas.py 2>/dev/null && \
  echo "Script enviado para o GCS"

# -------------------------------------------------------
# Executar o job PySpark no cluster Dataproc
# --cluster: nome do cluster
# --py-files: scripts Python adicionais (helpers, etc.)
# --properties: configurações do Spark
# --: separador — tudo depois são argumentos do script
# -------------------------------------------------------
JOB_ID=$(gcloud dataproc jobs submit pyspark \
  gs://${BUCKET}/scripts/processar_vendas.py \
  --cluster=$CLUSTER_NAME \
  --region=$REGIAO \
  --project=$PROJETO \
  --properties "spark.executor.memory=4g,spark.driver.memory=2g" \
  -- \
  "gs://${BUCKET}/raw/vendas/*.csv" \
  "gs://${BUCKET}/trusted/vendas_agregadas/" \
  2>/dev/null | grep "Job ID" | awk '{print $NF}' || echo "")

echo "Job PySpark submetido! ID: $JOB_ID"

# -------------------------------------------------------
# Executar Spark SQL diretamente
# -------------------------------------------------------
# gcloud dataproc jobs submit sparksql \
#   --cluster=$CLUSTER_NAME \
#   --region=$REGIAO \
#   --project=$PROJETO \
#   -- \
#   "SELECT produto, SUM(valor) FROM vendas GROUP BY produto ORDER BY 2 DESC"

# -------------------------------------------------------
# Executar arquivo SQL
# -------------------------------------------------------
# gcloud dataproc jobs submit sparksql \
#   --cluster=$CLUSTER_NAME \
#   --region=$REGIAO \
#   --file="gs://${BUCKET}/queries/calcular_metricas.sql"

# =============================================================
# PARTE 4 — MONITORAR JOBS
# =============================================================

echo ""
echo "=== Monitorando jobs ==="

# Listar jobs no cluster
gcloud dataproc jobs list \
  --cluster=$CLUSTER_NAME \
  --region=$REGIAO \
  --project=$PROJETO \
  --format="table(reference.jobId, status.state, jobType, statusHistory[0].stateStartTime)" \
  2>/dev/null

# Aguardar conclusão de um job
# gcloud dataproc jobs wait $JOB_ID \
#   --region=$REGIAO \
#   --project=$PROJETO

# Cancelar um job em execução
# gcloud dataproc jobs kill $JOB_ID \
#   --region=$REGIAO \
#   --project=$PROJETO

# =============================================================
# PARTE 5 — DELETAR CLUSTER (IMPORTANTE PARA CUSTOS!)
# =============================================================

echo ""
echo "=== Gerenciamento de custos ==="

cat << 'CUSTOS'
=================================================================
IMPORTANTE: Dataproc cobra por hora de cluster ligado!

Boas práticas para economizar:
  1. Delete o cluster assim que o job terminar
  2. Use --max-age para deletar automaticamente
  3. Use --max-idle para desligar quando inativo

Opções de criação para economia automática:
  --max-age=4h           → Deleta após 4 horas independente do estado
  --max-idle=30m         → Deleta após 30 minutos sem jobs rodando
  --expiration-time=...  → Deleta em uma data/hora específica

Exemplo de cluster efêmero (cria, executa, deleta):
=================================================================
CUSTOS

# Deletar cluster manualmente
deletar_cluster() {
    echo "Deletando cluster $CLUSTER_NAME..."
    gcloud dataproc clusters delete $CLUSTER_NAME \
      --region=$REGIAO \
      --project=$PROJETO \
      --quiet \   # Não pede confirmação
      2>/dev/null && \
      echo "Cluster deletado!" || \
      echo "Cluster não encontrado ou erro."
}

# -------------------------------------------------------
# Criar cluster efêmero — cria, executa job e deleta automaticamente
# Esse é o padrão IDEAL para pipelines de produção
# -------------------------------------------------------
criar_e_executar_efemero() {
    local CLUSTER_EFEMERO="cluster-efemero-$(date +%Y%m%d%H%M%S)"

    echo ""
    echo "=== Cluster efêmero (cria → executa → deleta) ==="
    echo "Cluster: $CLUSTER_EFEMERO"

    # Passo 1: Criar o cluster com expiração automática
    gcloud dataproc clusters create $CLUSTER_EFEMERO \
      --region=$REGIAO \
      --project=$PROJETO \
      --master-machine-type=n1-standard-2 \
      --num-workers=2 \
      --worker-machine-type=n1-standard-2 \
      --image-version=2.1-debian11 \
      --max-idle=30m \     # Deleta automaticamente após 30min inativo
      --temp-bucket=$BUCKET_TEMP \
      --quiet 2>/dev/null

    echo "Cluster criado: $CLUSTER_EFEMERO"

    # Passo 2: Executar o job e aguardar
    gcloud dataproc jobs submit pyspark \
      gs://${BUCKET}/scripts/processar_vendas.py \
      --cluster=$CLUSTER_EFEMERO \
      --region=$REGIAO \
      --project=$PROJETO \
      --async \   # Não aguarda no terminal
      2>/dev/null

    echo "Job submetido!"

    # Passo 3: Deletar o cluster (o max-idle também faria isso)
    gcloud dataproc clusters delete $CLUSTER_EFEMERO \
      --region=$REGIAO \
      --project=$PROJETO \
      --quiet 2>/dev/null

    echo "Cluster efêmero deletado!"
}

echo ""
echo "Para deletar o cluster quando terminar:"
echo "gcloud dataproc clusters delete $CLUSTER_NAME --region=$REGIAO --quiet"
echo ""
echo "========================================="
echo "Script de Dataproc concluído!"
echo "Veja os exemplos em: gcp-cli/exemplos/"
echo "========================================="
