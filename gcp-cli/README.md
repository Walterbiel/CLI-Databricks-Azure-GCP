# GCP CLI — Guia Completo para Dados

> Referência prática do Google Cloud SDK (`gcloud`, `gsutil`, `bq`) focada em serviços de dados: GCS, BigQuery, Dataflow e Dataproc.

---

## Sumário

- [O que é o Google Cloud SDK](#o-que-é-o-google-cloud-sdk)
- [Instalação](#instalação)
- [Autenticação e Configuração](#autenticação-e-configuração)
- [Conceitos Fundamentais do GCP](#conceitos-fundamentais-do-gcp)
- [Google Cloud Storage (GCS)](#google-cloud-storage-gcs)
- [BigQuery](#bigquery)
- [Dataflow](#dataflow)
- [Dataproc — Spark Gerenciado](#dataproc--spark-gerenciado)
- [Dicas e Boas Práticas](#dicas-e-boas-práticas)
- [Referências](#referências)

---

## O que é o Google Cloud SDK

O **Google Cloud SDK** é o conjunto de ferramentas de linha de comando para gerenciar recursos do Google Cloud Platform (GCP):

| Ferramenta | Propósito | Uso Principal em Dados |
|---|---|---|
| `gcloud` | Gerenciamento geral de recursos GCP | IAM, projetos, VMs, APIs, etc. |
| `gsutil` | Google Cloud Storage | Upload, download, sync de arquivos |
| `bq` | BigQuery | Queries SQL, carregamento de dados |

**Estrutura de um comando `gcloud`:**
```
gcloud  [grupo]  [subgrupo]  [comando]  --flag valor
  |        |         |           |
  |        |         |           └── Parâmetros específicos
  |        |         └── Ação (create, list, describe, delete...)
  |        └── Serviço (storage, bigquery, dataflow, dataproc...)
  └── CLI principal
```

---

## Instalação

Consulte o script completo: [01_instalacao_configuracao.sh](01_instalacao_configuracao.sh)

```bash
# Linux (Debian/Ubuntu)
curl https://sdk.cloud.google.com | bash
exec -l $SHELL

# macOS (Homebrew)
brew install --cask google-cloud-sdk

# Windows
# Baixe o instalador em: https://cloud.google.com/sdk/docs/install

# Verificar instalação
gcloud --version
gsutil --version
bq --version
```

---

## Autenticação e Configuração

Consulte o script completo: [02_autenticacao.sh](02_autenticacao.sh)

```bash
# Login interativo (abre o navegador)
gcloud auth login

# Definir projeto padrão
gcloud config set project MEU-PROJETO-ID

# Login com Service Account (para automação)
gcloud auth activate-service-account \
  --key-file=service-account-key.json

# Ver configuração atual
gcloud config list
```

---

## Conceitos Fundamentais do GCP

```
Organização (empresa)
└── Projetos (environments — dev, hml, prd)
    ├── Cloud Storage Buckets (armazenamento de objetos)
    │   └── Objects (arquivos: CSV, Parquet, JSON...)
    ├── BigQuery
    │   ├── Dataset (schema/namespace)
    │   │   └── Tables (tabelas físicas e views)
    │   └── Jobs (queries, loads, exports)
    ├── Dataflow Jobs (pipelines Apache Beam)
    └── Dataproc Clusters (Hadoop/Spark gerenciado)
```

**IAM — Roles comuns para dados:**

| Role | Acesso |
|---|---|
| `roles/storage.objectViewer` | Leitura em GCS |
| `roles/storage.objectAdmin` | Leitura/escrita em GCS |
| `roles/bigquery.dataViewer` | Leitura em BigQuery |
| `roles/bigquery.dataEditor` | Leitura/escrita em BigQuery |
| `roles/bigquery.jobUser` | Executar jobs/queries |
| `roles/dataflow.developer` | Criar/gerenciar jobs Dataflow |

---

## Google Cloud Storage (GCS)

Consulte o script completo: [03_gcs_storage.sh](03_gcs_storage.sh)

```bash
# Criar bucket
gsutil mb -p MEU-PROJETO -l southamerica-east1 gs://meu-datalake-dados/

# Upload de arquivo
gsutil cp dados.csv gs://meu-datalake-dados/raw/dados.csv

# Upload de pasta inteira (recursivo)
gsutil -m cp -r ./dados/ gs://meu-datalake-dados/landing/

# Listar arquivos
gsutil ls gs://meu-datalake-dados/raw/

# Download
gsutil cp gs://meu-datalake-dados/raw/dados.csv ./local/

# Sincronizar pasta local com bucket
gsutil -m rsync -r ./dados/ gs://meu-datalake-dados/dados/

# Deletar arquivo
gsutil rm gs://meu-datalake-dados/raw/arquivo_antigo.csv
```

---

## BigQuery

Consulte o script completo: [04_bigquery.sh](04_bigquery.sh)

```bash
# Criar dataset
bq mk --dataset --location=southamerica-east1 MEU-PROJETO:meu_dataset

# Criar tabela a partir de CSV
bq load --source_format=CSV \
  --autodetect \
  MEU-PROJETO:meu_dataset.tabela_vendas \
  gs://meu-datalake/raw/vendas.csv

# Executar uma query
bq query --use_legacy_sql=false \
  "SELECT produto, SUM(valor) FROM meu_dataset.tabela_vendas GROUP BY 1"

# Exportar tabela para GCS
bq extract \
  MEU-PROJETO:meu_dataset.tabela_vendas \
  gs://meu-datalake/exports/vendas_*.csv

# Listar tabelas
bq ls MEU-PROJETO:meu_dataset
```

---

## Dataflow

Consulte o script completo: [05_dataflow.sh](05_dataflow.sh)

```bash
# Executar job Dataflow a partir de template
gcloud dataflow jobs run meu-job-etl \
  --gcs-location gs://dataflow-templates/latest/GCS_Text_to_BigQuery \
  --region southamerica-east1 \
  --parameters inputFilePattern=gs://bucket/dados/*.csv,\
outputTable=projeto:dataset.tabela

# Listar jobs Dataflow
gcloud dataflow jobs list --region southamerica-east1

# Ver status de um job
gcloud dataflow jobs describe JOB-ID --region southamerica-east1

# Cancelar job
gcloud dataflow jobs cancel JOB-ID --region southamerica-east1
```

---

## Dataproc — Spark Gerenciado

Consulte o script completo: [06_dataproc.sh](06_dataproc.sh)

```bash
# Criar cluster Spark
gcloud dataproc clusters create meu-cluster-spark \
  --region southamerica-east1 \
  --num-workers 2 \
  --worker-machine-type n1-standard-4 \
  --image-version 2.1-debian11

# Executar job PySpark
gcloud dataproc jobs submit pyspark gs://meu-bucket/scripts/processar.py \
  --cluster meu-cluster-spark \
  --region southamerica-east1

# Deletar cluster (economizar!)
gcloud dataproc clusters delete meu-cluster-spark \
  --region southamerica-east1 --quiet
```

---

## Dicas e Boas Práticas

```bash
# 1. Sempre defina o projeto padrão
gcloud config set project MEU-PROJETO-ID
# Evita ter que passar --project em todo comando

# 2. Use --format para controlar a saída
gcloud bigquery datasets list --format="table(datasetReference.datasetId)"
gcloud bigquery datasets list --format="json"
gcloud bigquery datasets list --format="csv"

# 3. Use --filter para filtrar resultados
gcloud dataproc clusters list --region southamerica-east1 \
  --filter="status.state=RUNNING"

# 4. Para gsutil em larga escala, use -m (multi-threading)
gsutil -m cp -r ./pasta-grande/ gs://bucket/destino/

# 5. Service Account para produção — nunca use gcloud auth login em CI/CD
gcloud auth activate-service-account --key-file=sa-key.json

# 6. Verifique permissões antes de criar recursos
gcloud projects get-iam-policy MEU-PROJETO
```

---

## Referências

- [Documentação oficial gcloud](https://cloud.google.com/sdk/gcloud/reference)
- [Referência gsutil](https://cloud.google.com/storage/docs/gsutil)
- [Referência bq (BigQuery CLI)](https://cloud.google.com/bigquery/docs/bq-command-line-tool)
- [Templates Dataflow](https://cloud.google.com/dataflow/docs/guides/templates/provided-templates)
- [Dataproc Quickstart](https://cloud.google.com/dataproc/docs/quickstarts)
