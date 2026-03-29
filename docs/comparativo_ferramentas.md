# Comparativo das CLIs — Azure, Databricks e GCP

> Tabela de referência rápida para quem trabalha com múltiplas plataformas.

---

## Comparativo Geral

| Característica | Azure CLI (`az`) | Databricks CLI | GCP CLI (`gcloud`) |
|---|---|---|---|
| **Instalação** | `pip` ou instalador | `pip` | Instalador SDK |
| **Autenticação principal** | `az login` | Token PAT | `gcloud auth login` |
| **Autenticação automação** | Service Principal | Service Principal | Service Account |
| **Arquivo de config** | `~/.azure/` | `~/.databrickscfg` | `~/.config/gcloud/` |
| **Múltiplos ambientes** | Subscriptions | Profiles | Configurations |
| **Formato de saída padrão** | JSON | JSON | YAML/JSON |
| **Filtros de saída** | `--query` (JMESPath) | N/A | `--format` / `--filter` |
| **Linguagem do cliente** | Python (legado) | Python / Go | Python |
| **Extensões** | `az extension add` | Não aplicável | `gcloud components` |

---

## Comparativo de Storage

| Operação | Azure CLI | GCP CLI (gsutil) | Databricks (DBFS) |
|---|---|---|---|
| **Criar bucket/container** | `az storage container create` | `gsutil mb gs://bucket/` | `databricks fs mkdirs dbfs:/` |
| **Upload de arquivo** | `az storage blob upload --file` | `gsutil cp arquivo gs://` | `databricks fs cp arquivo dbfs:/` |
| **Download de arquivo** | `az storage blob download` | `gsutil cp gs:// arquivo` | `databricks fs cp dbfs:/ arquivo` |
| **Listar arquivos** | `az storage blob list` | `gsutil ls gs://` | `databricks fs ls dbfs:/` |
| **Upload em lote** | `az storage blob upload-batch` | `gsutil -m cp -r pasta/ gs://` | `databricks fs cp --recursive` |
| **Deletar arquivo** | `az storage blob delete` | `gsutil rm gs://arquivo` | `databricks fs rm dbfs:/arquivo` |
| **Sincronizar** | `azcopy sync` | `gsutil -m rsync -r` | N/A |
| **Acesso temporário** | SAS Token | Signed URL | N/A |

---

## Comparativo de Computação / Clusters

| Operação | Azure (Synapse) | Databricks | GCP (Dataproc) |
|---|---|---|---|
| **Criar cluster** | `az synapse spark pool create` | `databricks clusters create` | `gcloud dataproc clusters create` |
| **Iniciar cluster** | `az synapse spark pool update` | `databricks clusters start` | N/A (já inicia ao criar) |
| **Parar cluster** | `az synapse sql pool pause` | `databricks clusters delete` | `gcloud dataproc clusters delete` |
| **Listar clusters** | `az synapse spark pool list` | `databricks clusters list` | `gcloud dataproc clusters list` |
| **Executar job** | `az synapse spark job submit` | `databricks jobs run-now` | `gcloud dataproc jobs submit pyspark` |
| **Ver status** | `az synapse spark job show` | `databricks runs get` | `gcloud dataproc jobs describe` |
| **Auto-scaling** | Configurado no pool | `autoscale.min/max_workers` | `--autoscaling-policy` |
| **Pausa automática** | Configurada no pool | `autotermination_minutes` | `--max-idle` |

---

## Comparativo de Bancos de Dados / Analytics

| Recurso | Azure | GCP | Databricks |
|---|---|---|---|
| **Data Warehouse** | Azure Synapse (SQL Pool) | BigQuery | SQL Warehouse |
| **Spark SQL** | Synapse Spark Pool | Dataproc | Cluster Spark |
| **Serverless SQL** | Synapse Serverless | BigQuery on-demand | SQL Warehouse |
| **Streaming** | Event Hubs + ADF | Pub/Sub + Dataflow | Delta Live Tables |
| **Delta Lake** | Synapse + ADLS | BigLake + GCS | Nativo |
| **ETL gerenciado** | Azure Data Factory | Cloud Composer / Dataflow | Jobs + DLT |

---

## Comparativo de Autenticação por Cenário

| Cenário | Azure CLI | GCP CLI | Databricks CLI |
|---|---|---|---|
| **Desenvolvimento local** | `az login` | `gcloud auth login` | `databricks configure --token` |
| **CI/CD Pipeline** | Service Principal + `az login --service-principal` | Service Account + `gcloud auth activate-service-account` | Token via variável de ambiente |
| **Container/Docker** | Managed Identity ou Service Principal | Workload Identity ou Service Account | Token via variável de ambiente |
| **GitHub Actions** | `azure/login@v1` action | `google-github-actions/auth@v1` | Variável de ambiente `DATABRICKS_TOKEN` |
| **Dentro do Azure** | Managed Identity (sem senha!) | N/A | N/A |
| **Dentro do GCP** | N/A | Workload Identity (sem senha!) | N/A |

---

## Comparativo de Pipelines de Dados

| Serviço | Azure | GCP | Databricks |
|---|---|---|---|
| **Orquestração** | Azure Data Factory | Cloud Composer (Airflow) | Databricks Workflows |
| **Streaming** | Event Hubs + Stream Analytics | Pub/Sub + Dataflow | Delta Live Tables (DLT) |
| **Batch** | ADF Pipelines | Dataflow Batch | Jobs |
| **Triggers** | Time + Event | Cloud Scheduler + Pub/Sub | Schedule + File Arrival |
| **Monitoramento** | Azure Monitor | Cloud Monitoring | Databricks Observability |
| **Alertas** | Azure Alerts | Cloud Alerting | Alerts + Webhooks |

---

## Custo: Quando usar cada serviço

### Storage

| Plataforma | Use quando... | Custo base |
|---|---|---|
| Azure Blob / ADLS | Ecossistema Microsoft, integração com ADF | ~$0.018/GB/mês |
| GCS | Ecossistema Google, BigQuery como destino | ~$0.020/GB/mês |
| DBFS | Arquivos temporários de jobs Spark | Incluso no cluster |

### Analytics

| Plataforma | Use quando... | Modelo de cobrança |
|---|---|---|
| Azure Synapse | Precisa de Data Warehouse dedicado + Spark | Por hora de pool ligado |
| BigQuery | Queries ad-hoc, custo variável, analytics | Por TB processado |
| Databricks | Spark em escala, Delta Lake, MLflow | Por DBU (Databricks Unit) |

---

## Cheatsheet de Comandos por Tarefa

### "Preciso fazer upload de um arquivo grande"

```bash
# Azure — upload batch com verificação
az storage blob upload-batch \
  --source ./dados/ \
  --destination container-name \
  --account-name minha-conta

# GCP — upload paralelo (muito mais rápido para múltiplos arquivos)
gsutil -m cp -r ./dados/ gs://meu-bucket/destino/

# Databricks — upload para DBFS
databricks fs cp --recursive ./scripts/ dbfs:/FileStore/scripts/
```

### "Preciso executar uma query SQL"

```bash
# Azure SQL
az sql db query \
  --server meu-servidor \
  --database meu-banco \
  --resource-group meu-rg \
  --query-text "SELECT TOP 10 * FROM vendas"

# BigQuery (GCP)
bq query --use_legacy_sql=false \
  "SELECT * FROM projeto.dataset.tabela LIMIT 10"

# Databricks (via job)
databricks jobs run-now --job-id 123
```

### "Preciso executar um job Spark"

```bash
# Azure Synapse
az synapse spark job submit \
  --workspace-name meu-synapse \
  --spark-pool-name meu-pool \
  --main-definition-file "abfss://main@storage.dfs.core.windows.net/script.py"

# GCP Dataproc
gcloud dataproc jobs submit pyspark \
  gs://bucket/scripts/processar.py \
  --cluster meu-cluster \
  --region southamerica-east1

# Databricks
databricks jobs run-now --job-id 123
```

### "Preciso verificar o status de um pipeline"

```bash
# Azure Data Factory
az datafactory pipeline-run show \
  --factory-name minha-adf \
  --resource-group meu-rg \
  --run-id "RUN-ID"

# GCP Dataflow
gcloud dataflow jobs describe JOB-ID \
  --region southamerica-east1 \
  --format="value(currentState)"

# Databricks
databricks runs get --run-id 456
```

---

## Referências Oficiais

| Ferramenta | Documentação | Referência CLI |
|---|---|---|
| Azure CLI | [learn.microsoft.com/cli/azure](https://learn.microsoft.com/cli/azure/) | [Referência completa](https://learn.microsoft.com/cli/azure/reference-index) |
| Databricks CLI | [docs.databricks.com/dev-tools/cli](https://docs.databricks.com/dev-tools/cli/index.html) | [API REST](https://docs.databricks.com/api/workspace/introduction) |
| GCP CLI | [cloud.google.com/sdk](https://cloud.google.com/sdk/docs) | [gcloud reference](https://cloud.google.com/sdk/gcloud/reference) |
| gsutil | [cloud.google.com/storage/docs/gsutil](https://cloud.google.com/storage/docs/gsutil) | [gsutil help](https://cloud.google.com/storage/docs/gsutil/commands/help) |
| bq | [cloud.google.com/bigquery/docs/bq-command-line-tool](https://cloud.google.com/bigquery/docs/bq-command-line-tool) | [bq reference](https://cloud.google.com/bigquery/docs/reference/bq-cli-reference) |
