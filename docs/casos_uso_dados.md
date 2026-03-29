# Casos de Uso Reais em Dados

> Guia prático de quando e como usar cada CLI em cenários reais de engenharia de dados.

---

## Sumário

- [Por Perfil de Profissional](#por-perfil-de-profissional)
- [Por Tipo de Tarefa](#por-tipo-de-tarefa)
- [Cenários Comuns no Dia a Dia](#cenários-comuns-no-dia-a-dia)
- [Pipelines de Dados por Plataforma](#pipelines-de-dados-por-plataforma)
- [Automação e CI/CD](#automação-e-cicd)

---

## Por Perfil de Profissional

### Engenheiro de Dados

O engenheiro de dados usa a CLI principalmente para **automação de pipelines** e **gestão de infraestrutura**.

**Tarefas mais comuns:**

```bash
# 1. Fazer upload automático de arquivos para o Data Lake
gsutil -m cp -r /dados/diarios/ gs://empresa-datalake/landing/

# 2. Disparar pipeline após chegada de dados
az datafactory pipeline create-run --factory-name adf-producao \
  --pipeline-name pipeline-ingestao

# 3. Criar e executar job Databricks no CI/CD
databricks jobs run-now --job-id 456

# 4. Verificar status de cluster Spark antes de submeter job
gcloud dataproc clusters describe meu-cluster \
  --region southamerica-east1 \
  --format="value(status.state)"
```

---

### Analista de Dados

O analista usa a CLI para **explorar dados**, **executar queries** e **exportar resultados**.

**Tarefas mais comuns:**

```bash
# 1. Listar tabelas disponíveis no projeto
bq ls --project_id=empresa-analytics analytics

# 2. Executar query rápida e ver resultado no terminal
bq query --use_legacy_sql=false \
  "SELECT regiao, SUM(valor) AS total FROM dataset.vendas GROUP BY 1 ORDER BY 2 DESC"

# 3. Exportar resultado de query para CSV local
bq query --use_legacy_sql=false --format=csv \
  "SELECT * FROM dataset.metricas WHERE data = '2024-01-15'" > resultado.csv

# 4. Baixar arquivo do Data Lake para análise local
gsutil cp gs://empresa-datalake/curated/vendas/*.csv ./dados-locais/
```

---

### Cientista de Dados

O cientista usa a CLI para **gerenciar recursos computacionais**, **acessar dados** e **fazer deploy de modelos**.

**Tarefas mais comuns:**

```bash
# 1. Criar cluster Spark com ML libs para treinamento
databricks clusters create --json '{
  "cluster_name": "cluster-ml-treinamento",
  "spark_version": "13.3.x-cpu-ml-scala2.12",
  "node_type_id": "Standard_DS4_v2",
  "num_workers": 4,
  "autotermination_minutes": 120
}'

# 2. Fazer upload de dataset para o DBFS
databricks fs cp --recursive ./datasets/ dbfs:/FileStore/ml-datasets/

# 3. Executar notebook de treinamento via job
databricks jobs run-now --job-id 789 \
  --notebook-params '{"experimento": "v2", "max_iter": "100"}'

# 4. Monitorar execução de treinamento
databricks runs get --run-id 1234

# 5. Baixar modelo treinado
databricks fs cp dbfs:/FileStore/modelos/modelo_v2.pkl ./modelos/
```

---

### DevOps / DataOps

O DevOps usa a CLI para **provisionamento de infraestrutura** e **automação de deploys**.

**Tarefas mais comuns:**

```bash
# 1. Criar toda a infraestrutura de dados via script
az group create --name rg-dados-producao --location brazilsouth
az storage account create --name datalakeproducao --resource-group rg-dados-producao
az datafactory create --factory-name adf-producao --resource-group rg-dados-producao

# 2. Deploy automático de notebooks no Databricks
databricks repos update --repo-id 12345 --branch main

# 3. Atualizar segredos em produção
databricks secrets put --scope producao --key db-password

# 4. Criar Service Account e configurar permissões no GCP
gcloud iam service-accounts create sa-pipeline-prod \
  --display-name "Pipeline Produção"
gcloud projects add-iam-policy-binding empresa-prod \
  --member="serviceAccount:sa-pipeline-prod@empresa-prod.iam.gserviceaccount.com" \
  --role="roles/bigquery.dataEditor"
```

---

## Por Tipo de Tarefa

### Ingestão de Dados

```bash
# ----- AZURE -----
# Ingerir arquivo CSV para ADLS Gen2
az storage blob upload \
  --account-name datalake \
  --container-name landing-zone \
  --file ./dados/vendas_hoje.csv \
  --name "vendas/$(date +%Y/%m/%d)/vendas_$(date +%Y%m%d).csv"

# ----- GCP -----
# Ingerir arquivo para GCS com organização por data
gsutil cp ./dados/vendas_hoje.csv \
  gs://empresa-datalake/landing/vendas/$(date +%Y/%m/%d)/

# Carregar diretamente no BigQuery
bq load --source_format=CSV --skip_leading_rows=1 --autodetect \
  empresa:raw.vendas gs://empresa-datalake/landing/vendas/$(date +%Y/%m/%d)/*.csv

# ----- DATABRICKS -----
# Upload para DBFS e processar com Spark
databricks fs cp ./dados/vendas_hoje.csv dbfs:/FileStore/ingestao/
databricks jobs run-now --job-id 100
```

---

### Transformação e Processamento

```bash
# ----- DATABRICKS (Spark) -----
# Executar job de transformação Bronze → Silver
databricks jobs run-now --job-id 200 \
  --notebook-params '{"camada_origem": "raw", "camada_destino": "trusted", "data": "2024-01-15"}'

# ----- GCP (Dataproc) -----
# Executar job PySpark de transformação
gcloud dataproc jobs submit pyspark \
  gs://empresa-scripts/transformar_vendas.py \
  --cluster cluster-etl \
  --region southamerica-east1 \
  -- "2024-01-15"

# ----- AZURE (Synapse) -----
# Executar pipeline de transformação no Synapse
az synapse pipeline create-run \
  --workspace-name meu-synapse \
  --pipeline-name pipeline-transformacao \
  --parameters '{"data_ref": "2024-01-15"}'
```

---

### Análise e Consulta

```bash
# ----- BIGQUERY (GCP) -----
# Análise de vendas por região
bq query --use_legacy_sql=false "
  SELECT
    regiao,
    DATE_TRUNC(data_venda, MONTH) AS mes,
    SUM(valor * quantidade) AS receita,
    COUNT(DISTINCT cliente_id) AS clientes_unicos
  FROM empresa.raw.vendas
  WHERE data_venda BETWEEN '2024-01-01' AND '2024-03-31'
  GROUP BY 1, 2
  ORDER BY 3 DESC
"

# ----- AZURE SQL -----
# Query no Azure SQL
az sql db query \
  --server meu-servidor \
  --database banco-analytics \
  --resource-group rg-dados \
  --query-text "
    SELECT TOP 10 produto, SUM(valor) AS total
    FROM dbo.vendas
    WHERE CAST(data AS DATE) = CAST(GETDATE()-1 AS DATE)
    GROUP BY produto ORDER BY total DESC
  "
```

---

### Exportação e Consumo

```bash
# ----- GCP -----
# Exportar tabela BigQuery para GCS (relatório mensal)
bq extract \
  --destination_format=CSV \
  --print_header=true \
  empresa:analytics.metricas_mensais \
  "gs://empresa-reports/$(date +%Y/%m)/metricas_*.csv"

# ----- AZURE -----
# Download de relatório do ADLS
az storage blob download \
  --account-name datalake \
  --container-name curated \
  --name "relatorios/2024/01/relatorio_jan.csv" \
  --file ./relatorio_jan.csv

# ----- DATABRICKS -----
# Baixar resultado de job para análise local
databricks fs cp dbfs:/FileStore/resultados/relatorio_jan.csv ./
```

---

## Cenários Comuns no Dia a Dia

### Cenário 1: "Preciso processar os dados de ontem"

```bash
#!/bin/bash
ONTEM=$(date -d "1 day ago" '+%Y-%m-%d')

echo "Processando dados de: $ONTEM"

# 1. Verificar se os dados chegaram
QTD=$(gsutil ls "gs://empresa-datalake/landing/vendas/$(date -d "$ONTEM" '+%Y/%m/%d')/" 2>/dev/null | wc -l)
echo "Arquivos encontrados: $QTD"

# 2. Carregar no BigQuery
bq load --source_format=CSV --skip_leading_rows=1 --autodetect \
  empresa:raw.vendas \
  "gs://empresa-datalake/landing/vendas/$(date -d "$ONTEM" '+%Y/%m/%d')/*.csv"

# 3. Executar transformação
bq query --use_legacy_sql=false "
  INSERT INTO empresa.trusted.vendas_tratadas
  SELECT *, CURRENT_TIMESTAMP() as processado_em
  FROM empresa.raw.vendas
  WHERE data_venda = '$ONTEM'
"

echo "Processamento concluído!"
```

---

### Cenário 2: "Preciso fazer reprocessamento histórico"

```bash
#!/bin/bash
DATA_INICIO="2024-01-01"
DATA_FIM="2024-03-31"

# Gerar lista de datas para reprocessar
python3 -c "
from datetime import date, timedelta
start = date.fromisoformat('$DATA_INICIO')
end = date.fromisoformat('$DATA_FIM')
delta = timedelta(days=1)
while start <= end:
    print(start.isoformat())
    start += delta
" | while read DATA; do
    echo "Reprocessando: $DATA"

    # Executar job Databricks para cada data
    RUN_ID=$(databricks jobs run-now \
      --job-id 200 \
      --notebook-params "{\"data_ref\": \"$DATA\"}" \
      2>/dev/null | python3 -c "import sys,json; print(json.load(sys.stdin).get('run_id',''))")

    echo "  Run ID: $RUN_ID"
    sleep 2  # Evita criar muitos jobs ao mesmo tempo
done
```

---

### Cenário 3: "Preciso verificar se o pipeline está saudável"

```bash
#!/bin/bash
echo "=== Verificação de saúde do pipeline ==="
echo "Data: $(date)"
echo ""

# Verificar último job Databricks
ULTIMO_RUN=$(databricks runs list --limit 5 --output JSON 2>/dev/null | \
  python3 -c "
import sys, json
runs = json.load(sys.stdin).get('runs', [])
if runs:
    r = runs[0]
    print(f'Último run: {r.get(\"run_id\")} | Status: {r.get(\"state\",{}).get(\"result_state\",\"N/A\")} | Job: {r.get(\"run_name\",\"N/A\")}')
")
echo "Databricks: $ULTIMO_RUN"

# Verificar tamanho da tabela BigQuery
TAMANHO_TABELA=$(bq show --format=json empresa:raw.vendas 2>/dev/null | \
  python3 -c "
import sys, json
data = json.load(sys.stdin)
rows = data.get('numRows', 'N/A')
size_mb = int(data.get('numBytes', 0)) / 1024 / 1024
print(f'{rows} linhas ({size_mb:.1f} MB)')
" 2>/dev/null)
echo "BigQuery raw.vendas: $TAMANHO_TABELA"

# Verificar jobs ADF em execução
JOBS_ADF=$(az datafactory pipeline-run query-by-factory \
  --factory-name adf-producao \
  --resource-group rg-dados \
  --last-updated-after "$(date -d '1 hour ago' -u '+%Y-%m-%dT%H:%M:%SZ')" \
  --output json 2>/dev/null | \
  python3 -c "
import sys, json
runs = json.load(sys.stdin).get('value', [])
running = [r for r in runs if r.get('status') == 'InProgress']
print(f'{len(running)} em execução de {len(runs)} total')
" 2>/dev/null)
echo "ADF últimas hora: $JOBS_ADF"
```

---

## Pipelines de Dados por Plataforma

### Pipeline Azure (ADF + ADLS + Synapse)

```
[Fonte externa] → [ADLS Landing] → [ADF Pipeline] → [ADLS Raw] → [Synapse Spark] → [ADLS Curated] → [Power BI]
     |                  |                |               |              |                   |
  API/SFTP          az blob          az datafactory   az blob       az synapse         az blob
                    upload           pipeline         list          spark job          download
                                     create-run                     submit
```

### Pipeline GCP (GCS + Dataflow + BigQuery)

```
[Fonte] → [GCS Landing] → [Dataflow/Dataproc] → [BigQuery Raw] → [BigQuery SQL] → [BigQuery Curated] → [Looker]
   |            |                  |                   |               |                  |
 gsutil cp   gsutil cp       gcloud dataflow       bq load         bq query            bq extract
              -m rsync          jobs run             --autodetect    --destination       (export)
```

### Pipeline Databricks (ADLS + Databricks + Delta Lake)

```
[ADLS] → [Databricks Job] → [Delta Table Bronze] → [Databricks Job] → [Delta Table Silver] → [Delta Table Gold] → [BI]
   |            |                    |                     |                   |                      |
databricks   databricks          databricks           databricks           databricks             databricks
fs cp        jobs run-now         repos update         jobs run-now         jobs run-now           (acesso direto)
```

---

## Automação e CI/CD

### GitHub Actions — Pipeline Multi-Cloud

```yaml
# .github/workflows/pipeline-dados.yml
name: Pipeline de Dados Diário

on:
  schedule:
    - cron: '0 3 * * *'  # Todo dia às 03:00 UTC (00:00 BRT)
  workflow_dispatch:       # Permite executar manualmente

jobs:
  pipeline:
    runs-on: ubuntu-latest

    steps:
      - uses: actions/checkout@v4

      # ---- Setup das CLIs ----
      - name: Instalar Azure CLI
        run: pip install azure-cli

      - name: Instalar Databricks CLI
        run: pip install databricks-cli

      - name: Instalar GCP CLI
        uses: google-github-actions/setup-gcloud@v1

      # ---- Autenticação ----
      - name: Login Azure
        run: |
          az login --service-principal \
            --username ${{ secrets.AZURE_CLIENT_ID }} \
            --password ${{ secrets.AZURE_CLIENT_SECRET }} \
            --tenant ${{ secrets.AZURE_TENANT_ID }}

      - name: Configurar Databricks
        run: |
          databricks configure --token <<EOF
          ${{ secrets.DATABRICKS_HOST }}
          ${{ secrets.DATABRICKS_TOKEN }}
          EOF

      - name: Autenticar GCP
        uses: google-github-actions/auth@v1
        with:
          credentials_json: ${{ secrets.GCP_SA_KEY }}

      # ---- Execução do Pipeline ----
      - name: Ingestão (Azure → ADLS)
        run: bash azure-cli/exemplos/pipeline_ingestao.sh

      - name: Processamento (Databricks)
        run: bash databricks-cli/exemplos/pipeline_completo.sh

      - name: Analytics (BigQuery)
        run: bash gcp-cli/exemplos/pipeline_bigquery.sh

      - name: Notificação de sucesso
        if: success()
        run: echo "Pipeline concluído com sucesso em $(date)"

      - name: Notificação de falha
        if: failure()
        run: |
          echo "FALHA no pipeline de dados!"
          # Enviar alerta (Slack, email, etc.)
```
